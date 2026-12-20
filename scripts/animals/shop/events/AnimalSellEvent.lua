function AnimalSellEvent.new(object, animals, price, transportPrice)

	local event = AnimalSellEvent.emptyNew()

	event.object = object
	event.animals = animals
	event.price = price
	event.transportPrice = transportPrice

	return event

end


function AnimalSellEvent:readStream(streamId, connection)

	if connection:getIsServer() then

		self.errorCode = streamReadUIntN(streamId, 3)

	else

		self.object = NetworkUtil.readNodeObject(streamId)
		local numAnimals = streamReadUInt16(streamId)

		self.animals = {}

		for i = 1, numAnimals do

			local identifiers = RLAnimalUtil.readStreamIdentifiers(streamId, connection)
			table.insert(self.animals, identifiers)

		end

		-- Vanilla's sender writes both amounts with math.abs and the reader negates the fee.
		-- Forcing the signs is stricter than vanilla: the price is paid, the fee is taken off,
		-- whatever the client wrote.
		self.price = math.abs(streamReadFloat32(streamId))
		self.transportPrice = -math.abs(streamReadFloat32(streamId))

	end

	self:run(connection)

end


function AnimalSellEvent:writeStream(streamId, connection)

	if not connection:getIsServer() then
		streamWriteUIntN(streamId, self.errorCode, 3)
		return
	end

	NetworkUtil.writeNodeObject(streamId, self.object)

	streamWriteUInt16(streamId, #self.animals)

	for i, animal in pairs(self.animals) do
		RLAnimalUtil.writeStreamIdentifiers(animal, streamId, connection)
	end

	streamWriteFloat32(streamId, self.price)
	streamWriteFloat32(streamId, self.transportPrice)

end


local function isFiniteAmount(x)
	return type(x) == "number" and x == x and math.abs(x) ~= math.huge
end


--- Client: publish the reply code. Server: validate the whole batch, then remove and pay for it.
---@param connection table The sender's connection (a client when this runs on the server)
---@return nil
function AnimalSellEvent:run(connection)

	if connection:getIsServer() then

		g_messageCenter:publish(AnimalSellEvent, self.errorCode)
		return

	end

	RmSafeUtils.safeCall("AnimalSellEvent:run", function()

		if not g_currentMission:getHasPlayerPermission("tradeAnimals", connection) then

			connection:sendEvent(AnimalSellEvent.newServerToClient(AnimalSellEvent.SELL_ERROR_NO_PERMISSION))
			return

		end

		local userId = g_currentMission.userManager:getUniqueUserIdByConnection(connection)
		local farmId = g_farmManager:getFarmForUniqueUserId(userId).farmId

		-- A NaN or infinite amount would reach addMoney and break the farm balance.
		if not isFiniteAmount(self.price) or not isFiniteAmount(self.transportPrice) then
			Log:warning("SellEvent:run rejected batch: amount not finite (price=%s fee=%s userId=%s)",
				tostring(self.price), tostring(self.transportPrice), tostring(userId))
			connection:sendEvent(AnimalSellEvent.newServerToClient(AnimalSellEvent.SELL_ERROR_INVALID_CLUSTER))
			return
		end

		local clusterSystem = self.object:getClusterSystem()

		Log:trace("SellEvent:run selling %d animals", #self.animals)

		-- Pass 1: pre-validate all animals before removing any (prevents partial removal on
		-- blocked batch). Collect cluster references here so pass 2 doesn't repeat the
		-- getClusterById linear scan (S2 micro-opt from review).
		local validatedClusters = {}
		for i, identifier in pairs(self.animals) do
			local key = RLAnimalUtil.toKeyFromIdentifiers(identifier)
			Log:trace("SellEvent:run pass1 [%d] key=%s", i, tostring(key))
			if key ~= nil then
				local animal = self.object:getClusterById(key)
				Log:trace("SellEvent:run pass1 [%d] found=%s name=%s canBeSold=%s getCanBeSold=%s",
					i, tostring(animal ~= nil), animal and (animal.name or "?") or "nil",
					tostring(animal and animal.canBeSold), tostring(animal and animal:getCanBeSold()))
				if animal ~= nil and not animal:getCanBeSold() then
					Log:warning("SellEvent:run blocked sell of non-sellable animal (name=%s, uniqueId=%s, farmId=%s)",
						animal.name or "?", animal.uniqueId or "?", animal.farmId or "?")
					connection:sendEvent(AnimalSellEvent.newServerToClient(AnimalSellEvent.SELL_ERROR_CANNOT_BE_SOLD))
					return
				end
				if animal ~= nil then
					-- The client leaves sick animals out, but its disease view can be stale.
					local saleOk, saleReason = RLDiseaseSaleGate.check(animal)
					if not saleOk then
						Log:warning("SellEvent:run blocked sick animal (uniqueId=%s farmId=%s reason=%s userId=%s object=%s)",
							tostring(animal.uniqueId), tostring(animal.farmId), tostring(saleReason), tostring(userId),
							tostring(self.object.getName ~= nil and self.object:getName() or self.object))
						connection:sendEvent(AnimalSellEvent.newServerToClient(AnimalSellEvent.SELL_ERROR_CANNOT_BE_SOLD))
						return
					end
					table.insert(validatedClusters, animal)
				end
			end
		end

		-- The price covers every listed animal, so one that is not found (already sold,
		-- moved or dead) or listed twice rejects the whole batch. Nothing was removed yet.
		local distinct, numDistinct = {}, 0
		for _, cluster in ipairs(validatedClusters) do
			if not distinct[cluster] then distinct[cluster] = true; numDistinct = numDistinct + 1 end
		end
		if numDistinct == 0 or numDistinct ~= #self.animals then
			Log:warning("SellEvent:run rejected batch: found %d distinct of %d listed animals (userId=%s)",
				numDistinct, #self.animals, tostring(userId))
			connection:sendEvent(AnimalSellEvent.newServerToClient(AnimalSellEvent.SELL_ERROR_INVALID_CLUSTER))
			return
		end

		-- Pass 2: queue all validated animals for removal, single flush.
		local ok, err = pcall(function()
			for _, cluster in ipairs(validatedClusters) do
				clusterSystem:addPendingRemoveCluster(cluster)
			end
		end)
		local ok2, err2 = pcall(function() clusterSystem:updateNow() end)

		-- Transaction gate: skip money credit + success notification if anything failed.
		if not (ok and ok2) then
			Log:error("SellEvent:run: removal batch failed N=%d queue=%s flush=%s",
				#validatedClusters, tostring(err), tostring(err2))
			connection:sendEvent(AnimalSellEvent.newServerToClient(AnimalSellEvent.SELL_ERROR_OBJECT_DOES_NOT_EXIST))
			return
		end

		g_currentMission:addMoney(self.price + self.transportPrice, farmId, MoneyType.SOLD_ANIMALS, true, true)
		connection:sendEvent(AnimalSellEvent.newServerToClient(AnimalSellEvent.SELL_SUCCESS))

		-- Object may be a trailer on trailer-based dealer sales; only husbandry
		-- placeables carry addRLMoneyMessage.
		if self.object.addRLMoneyMessage ~= nil then
			local amount = math.abs(self.price + self.transportPrice)
			local money = g_i18n:formatMoney(amount, 2, true, true)
			if #self.animals == 1 then
				self.object:addRLMoneyMessage("SOLD_ANIMALS_SINGLE", nil, { money }, amount)
			elseif #self.animals > 0 then
				self.object:addRLMoneyMessage("SOLD_ANIMALS_MULTIPLE", nil, { #self.animals, money }, amount)
			end
		else
			Log:trace("SellEvent:run: skipping addRLMoneyMessage"
				.. " (object has no husbandryAnimals spec, likely trailer sale) N=%d", #self.animals)
		end

		Log:debug("SellEvent:run: sold %d animals farmId=%s total=%s",
			#validatedClusters, tostring(farmId), tostring(self.price + self.transportPrice))

	end)

end