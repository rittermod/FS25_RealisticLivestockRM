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

		self.price = streamReadFloat32(streamId)
		-- The fee is only ever taken off, whatever sign the client wrote.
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


--- Client: publish the reply code. Server: validate the whole batch, then remove it and pay the server's price.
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

		local clusterSystem = self.object:getClusterSystem()

		Log:trace("SellEvent:run selling %d animals", #self.animals)

		-- Pass 1: pre-validate all animals before removing any (prevents partial removal on
		-- blocked batch). Collect cluster references here so pass 2 doesn't repeat the
		-- getClusterById linear scan.
		local validatedClusters, listed = {}, {}
		local serverPrice = 0
		for i, identifier in pairs(self.animals) do
			local key = RLAnimalUtil.toKeyFromIdentifiers(identifier)
			Log:trace("SellEvent:run pass1 [%d] key=%s", i, tostring(key))
			local animal = key ~= nil and self.object:getClusterById(key) or nil
			if animal == nil then
				-- Another player can have sold or moved it while this client's confirmation was open.
				Log:warning("SellEvent:run refused, animal not found (uniqueId=%s farmId=%s userId=%s object=%s)",
					tostring(identifier.uniqueId), tostring(identifier.farmId), tostring(userId),
					tostring(self.object.getName ~= nil and self.object:getName() or self.object))
				connection:sendEvent(AnimalSellEvent.newServerToClient(AnimalSellEvent.SELL_ERROR_INVALID_CLUSTER))
				return
			end
			if listed[animal] then
				-- It would be paid for each time it is listed and removed once.
				Log:warning("SellEvent:run refused, animal listed twice (uniqueId=%s farmId=%s userId=%s)",
					tostring(animal.uniqueId), tostring(animal.farmId), tostring(userId))
				connection:sendEvent(AnimalSellEvent.newServerToClient(AnimalSellEvent.SELL_ERROR_INVALID_CLUSTER))
				return
			end
			listed[animal] = true
			if not animal:getCanBeSold() then
				Log:warning("SellEvent:run blocked sell of non-sellable animal (name=%s, uniqueId=%s, farmId=%s)",
					animal.name or "?", animal.uniqueId or "?", animal.farmId or "?")
				connection:sendEvent(AnimalSellEvent.newServerToClient(AnimalSellEvent.SELL_ERROR_CANNOT_BE_SOLD))
				return
			end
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
			serverPrice = serverPrice + animal:getSellPrice()
			Log:trace("SellEvent:run pass1 [%d] accepted uniqueId=%s farmId=%s, server price so far %.2f",
				i, tostring(animal.uniqueId), tostring(animal.farmId), serverPrice)
		end

		-- The client's price can be outdated, so it is only logged. It arrives as a Float32: compare with a margin.
		if math.abs(serverPrice - self.price) > 1 then
			Log:debug("SellEvent:run: client price %.2f differs from the server's %.2f, paying the server's",
				self.price, serverPrice)
		else
			Log:trace("SellEvent:run: client price agrees with the server's (%.2f)", serverPrice)
		end
		local total = serverPrice + self.transportPrice

		-- A NaN or infinite amount would reach addMoney and break the farm balance.
		if total ~= total or math.abs(total) == math.huge then
			Log:warning("SellEvent:run refused, amount not finite (price=%s fee=%s userId=%s)",
				tostring(serverPrice), tostring(self.transportPrice), tostring(userId))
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

		g_currentMission:addMoney(total, farmId, MoneyType.SOLD_ANIMALS, true, true)
		connection:sendEvent(AnimalSellEvent.newServerToClient(AnimalSellEvent.SELL_SUCCESS))

		-- Object may be a trailer on trailer-based dealer sales; only husbandry
		-- placeables carry addRLMoneyMessage.
		if self.object.addRLMoneyMessage ~= nil then
			local amount = math.abs(total)
			local money = g_i18n:formatMoney(amount, 2, true, true)
			if #validatedClusters == 1 then
				self.object:addRLMoneyMessage("SOLD_ANIMALS_SINGLE", nil, { money }, amount)
			elseif #validatedClusters > 0 then
				self.object:addRLMoneyMessage("SOLD_ANIMALS_MULTIPLE", nil, { #validatedClusters, money }, amount)
			end
		else
			Log:trace("SellEvent:run: skipping addRLMoneyMessage"
				.. " (object has no husbandryAnimals spec, likely trailer sale) N=%d", #validatedClusters)
		end

		Log:debug("SellEvent:run: sold %d animals farmId=%s total=%s",
			#validatedClusters, tostring(farmId), tostring(total))

	end)

end