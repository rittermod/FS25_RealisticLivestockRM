local Log = RmLogging.getLogger("RLRM")

RealisticLivestockFrame = {}

local realisticLivestockFrame_mt = Class(RealisticLivestockFrame, TabbedMenuFrameElement)


function RealisticLivestockFrame.new()

	local self = RealisticLivestockFrame:superClass().new(nil, realisticLivestockFrame_mt)
	
	self.name = "RealisticLivestockFrame"
	self.husbandrySystem = g_currentMission.husbandrySystem

	return self

end


function RealisticLivestockFrame:delete()
	RealisticLivestockFrame:superClass().delete(self)
end


function RealisticLivestockFrame:initialize()

	self.backButtonInfo = {
		["inputAction"] = InputAction.MENU_BACK
	}

	self.nextPageButtonInfo = {
		["inputAction"] = InputAction.MENU_PAGE_NEXT,
		["text"] = g_i18n:getText("ui_ingameMenuNext"),
		["callback"] = self.onPageNext
	}

	self.prevPageButtonInfo = {
		["inputAction"] = InputAction.MENU_PAGE_PREV,
		["text"] = g_i18n:getText("ui_ingameMenuPrev"),
		["callback"] = self.onPagePrevious
	}

	self.changeMonitorsButtonInfo = {
		["inputAction"] = InputAction.MENU_ACTIVATE,
		["text"] = g_i18n:getText("rl_ui_applyAllMonitor"),
		["callback"] = function()
			self:onClickChangeMonitors()
		end,
		["profile"] = "buttonSelect"
	}
	
end


function RealisticLivestockFrame:onGuiSetupFinished()
	RealisticLivestockFrame:superClass().onGuiSetupFinished(self)
end


function RealisticLivestockFrame:onFrameOpen()
	RealisticLivestockFrame:superClass().onFrameOpen(self)
	self:updateContent()
	self:resetButtonStates()
	self:updateMenuButtons()
	self.husbandryList:reloadData()
end


function RealisticLivestockFrame:onFrameClose()
	RealisticLivestockFrame:superClass().onFrameClose(self)
end


--- Rebuild one row per owned pen: monitored animals' per-hour inputs and outputs summed, and the product's unit.
function RealisticLivestockFrame:updateContent()

	self.currentBalanceText:setText(g_i18n:formatMoney(g_currentMission:getMoney(), 2, true, true))

	self.data = {}
	self.selectedRow = nil

	if g_localPlayer == nil then return end

	local placeables = self.husbandrySystem:getPlaceablesByFarm()
	
	for _, placeable in pairs(placeables) do

		local animals = placeable:getClusters()
		local numMonitored = 0
		local animalTypeIndex = placeable:getAnimalTypeIndex()
		local farmland = placeable:getFarmlandId()
		local numAnimals = #animals

		local data = {
			["placeable"] = placeable,
			["name"] = placeable:getName(),
			["totalAnimals"] = numAnimals,
			["farmland"] = farmland,
			["animalTypeIndex"] = animalTypeIndex,
			["hasActiveMonitors"] = false,
			["fee"] = 0,
			["food"] = 0,
			["water"] = 0,
			["straw"] = 0,
			["product"] = 0,
			["manure"] = 0,
			["liquidManure"] = 0
		}

		for _, animal in pairs(animals) do

			if not animal.monitor.active and not animal.monitor.removed then continue end

			numMonitored = numMonitored + 1

			if animal.monitor.active then data.hasActiveMonitors = true end

			for fillType, amount in pairs(animal.input) do

				data[fillType] = data[fillType] + amount

			end

			for fillType, amount in pairs(animal.output) do

				local target = (fillType == "pallets" or fillType == "milk") and "product" or fillType

				data[target] = data[target] + amount

				-- The row shows one product unit: the first summed animal's.
				if target == "product" and data.productUnit == nil then
					data.productUnit = RLAnimalDisplayHelper.getOutputUnit(animal:getSubType(), fillType)
				end

			end

			data.fee = data.fee + animal.monitor.fee

		end

		data.totalMonitored = numMonitored
		data.percentMonitored = numAnimals == 0 and 0 or (numMonitored / numAnimals)

		Log:trace("RealisticLivestockFrame:updateContent: pen '%s' monitored=%d product unit='%s'",
			tostring(data.name), numMonitored, tostring(data.productUnit))

		table.insert(self.data, data)

	end

end


--- Rebuild the footer; a selected row adds the pen Monitor button, disabled without tradeAnimals.
function RealisticLivestockFrame:updateMenuButtons()

	self.menuButtonInfo = { self.backButtonInfo, self.nextPageButtonInfo, self.prevPageButtonInfo }

	if self.data ~= nil and self.selectedRow ~= nil then

		local allRemoving = self.selectedRow.percentMonitored == 1 and not self.selectedRow.hasActiveMonitors
		self.changeMonitorsButtonInfo.disabled = self.selectedRow.totalAnimals == 0 or allRemoving
			or not RLPermissionHelper.hasLocalPermission("tradeAnimals")

		if allRemoving then
			self.changeMonitorsButtonInfo.text = g_i18n:getText("rl_ui_removingAllMonitor")
		else
			self.changeMonitorsButtonInfo.text = g_i18n:getText("rl_ui_" .. (self.selectedRow.percentMonitored == 1 and "remove" or "apply") .. "AllMonitor")
		end

		Log:trace("RealisticLivestockFrame:updateMenuButtons: totalAnimals=%s allRemoving=%s disabled=%s",
			tostring(self.selectedRow.totalAnimals), tostring(allRemoving),
			tostring(self.changeMonitorsButtonInfo.disabled))

		table.insert(self.menuButtonInfo, self.changeMonitorsButtonInfo)

	else

		Log:trace("RealisticLivestockFrame:updateMenuButtons: no row selected, no pen Monitor button")

	end

	self:setMenuButtonInfoDirty()

end


function RealisticLivestockFrame:resetButtonStates()

	self.buttonStates = {
		[self.nameButton] = { ["sorter"] = false, ["target"] = "name", ["pos"] = "-5px" },
		[self.farmlandButton] = { ["sorter"] = false, ["target"] = "farmland", ["pos"] = "12px" },
		[self.animalTypeButton] = { ["sorter"] = false, ["target"] = "animalTypeIndex", ["pos"] = "35px" },
		[self.percentMonitoredButton] = { ["sorter"] = false, ["target"] = "percentMonitored", ["pos"] = "12px" },
		[self.feeButton] = { ["sorter"] = false, ["target"] = "fee", ["pos"] = "12px" },
		[self.foodButton] = { ["sorter"] = false, ["target"] = "food", ["pos"] = "22px" },
		[self.waterButton] = { ["sorter"] = false, ["target"] = "water", ["pos"] = "36px" },
		[self.strawButton] = { ["sorter"] = false, ["target"] = "straw", ["pos"] = "36px" },
		[self.productionButton] = { ["sorter"] = false, ["target"] = "product", ["pos"] = "10px" },
		[self.manureButton] = { ["sorter"] = false, ["target"] = "manure", ["pos"] = "20px" },
		[self.liquidManureButton] = { ["sorter"] = false, ["target"] = "liquidManure", ["pos"] = "20px" }
	}

	self.sortingIcon_true:setVisible(false)
	self.sortingIcon_false:setVisible(false)

end


function RealisticLivestockFrame:getNumberOfSections()

	if self.data == nil or #self.data == 0 then return 0 end

	return 1

end


function RealisticLivestockFrame:getNumberOfItemsInSection(list, section)

	return self.data == nil and 0 or #self.data

end


function RealisticLivestockFrame:getTitleForSectionHeader(list, section)

    return ""

end


--- Fill one husbandry row's cells and hook the cell's selection once.
---@param list table The husbandry list.
---@param section number The one section.
---@param index number The row index into `data`.
---@param cell table The row's pooled cell.
function RealisticLivestockFrame:populateCellForItemInSection(list, section, index, cell)

	local item = self.data[index]

	cell:getAttribute("name"):setText(item.name)
	cell:getAttribute("farmland"):setText(item.farmland)

	local animalType

	for animalName, animalIndex in pairs(AnimalType) do

		if animalIndex == item.animalTypeIndex then
			animalType = animalName:lower()
			break
		end

	end

	if animalType ~= nil then animalType = string.sub(animalType, 1, 1):upper() .. string.sub(animalType, 2) end

	cell:getAttribute("animalType"):setText(animalType)
	cell:getAttribute("percentMonitored"):setText(string.format("%s / %s", item.totalMonitored, item.totalAnimals))
	cell:getAttribute("fee"):setText(string.format(g_i18n:getText("rl_ui_feePerMonth"), g_i18n:formatMoney(item.fee, 2, true, true)))

	local daysPerMonth = g_currentMission.environment.daysPerPeriod
	local litreUnit = g_i18n:getVolumeUnit()
	local format = RLAnimalDisplayHelper.formatAmountPerDay

	cell:getAttribute("food"):setText(format((item.food * 24) / daysPerMonth, litreUnit))
	cell:getAttribute("water"):setText(format((item.water * 24) / daysPerMonth, litreUnit))
	cell:getAttribute("straw"):setText(format((item.straw * 24) / daysPerMonth, litreUnit))

	cell:getAttribute("product"):setText(format((item.product * 24) / daysPerMonth, item.productUnit))
	cell:getAttribute("manure"):setText(format((item.manure * 24) / daysPerMonth, litreUnit))
	cell:getAttribute("liquidManure"):setText(format((item.liquidManure * 24) / daysPerMonth, litreUnit))

	Log:trace("RealisticLivestockFrame:populateCellForItemInSection: row %d pen '%s' product unit='%s'",
		index, tostring(item.name), tostring(item.productUnit))
	
	-- Pooled cells outlive a reload, so the hook goes on once per cell, not once per populate.
	if not cell.rlFrameSelectHooked then
		cell.rlFrameSelectHooked = true
		cell.setSelected = Utils.appendedFunction(cell.setSelected, function(cell, selected)
			if selected then self:onClickListItem(cell) end
		end)
		Log:trace("RealisticLivestockFrame:populateCellForItemInSection: select hook installed (index=%s)", tostring(index))
	end

end


function RealisticLivestockFrame:onClickSortButton(button)
	
	local buttonState = self.buttonStates[button]

	self["sortingIcon_" .. tostring(buttonState.sorter)]:setVisible(false)
	self["sortingIcon_" .. tostring(not buttonState.sorter)]:setVisible(true)
	self["sortingIcon_" .. tostring(not buttonState.sorter)]:setPosition(button.position[1] + GuiUtils.getNormalizedXValue(buttonState.pos), 0)

	buttonState.sorter = not buttonState.sorter
	
	local sorter = buttonState.sorter
	local target = buttonState.target

	table.sort(self.data, function(a, b)
		if sorter then return a[target] > b[target] end

		return a[target] < b[target]
	end)

	self.husbandryList:reloadData()

end


function RealisticLivestockFrame:onClickListItem(item)

	self.selectedRow = nil

	local index = item.indexInSection

	if self.data == nil or self.data[index] == nil then
		self:updateMenuButtons()
		return
	end

	self.selectedRow = self.data[index]

	self:updateMenuButtons()

end


--- Apply or remove monitors across the selected pen, then refresh the row totals and the footer.
function RealisticLivestockFrame:onClickChangeMonitors()

	local selectedRow = self.selectedRow

	if selectedRow == nil then
		Log:trace("RealisticLivestockFrame:onClickChangeMonitors: no row selected, early return")
		return
	end

	-- The footer flag goes stale if the permission is revoked while the page is open.
	if not RLPermissionHelper.hasLocalPermission("tradeAnimals") then
		Log:trace("RealisticLivestockFrame:onClickChangeMonitors: no tradeAnimals permission, early return")
		return
	end

	local animals = selectedRow.placeable:getClusters()

	if selectedRow.percentMonitored == 1 then

		Log:trace("RealisticLivestockFrame:onClickChangeMonitors: removing %d monitors", #animals)

		for _, animal in pairs(animals) do

			animal.monitor.active = false
			animal.monitor.removed = true

			AnimalMonitorEvent.sendEvent(selectedRow.placeable, animal, false, true)

		end

	else

		Log:trace("RealisticLivestockFrame:onClickChangeMonitors: applying %d monitors", #animals)

		for _, animal in pairs(animals) do

			animal.monitor.active = true
			animal.monitor.removed = false

			AnimalMonitorEvent.sendEvent(selectedRow.placeable, animal, true, false)

		end

	end

	selectedRow.food, selectedRow.water, selectedRow.straw, selectedRow.product, selectedRow.manure, selectedRow.liquidManure, selectedRow.fee, selectedRow.totalMonitored = 0, 0, 0, 0, 0, 0, 0, 0
	selectedRow.hasActiveMonitors = false
	selectedRow.productUnit = nil

	for _, animal in pairs(animals) do

		if not animal.monitor.active and not animal.monitor.removed then continue end

		selectedRow.totalMonitored = selectedRow.totalMonitored + 1

		if animal.monitor.active then selectedRow.hasActiveMonitors = true end

		for fillType, amount in pairs(animal.input) do

			selectedRow[fillType] = selectedRow[fillType] + amount

		end

		for fillType, amount in pairs(animal.output) do

			local target = (fillType == "pallets" or fillType == "milk") and "product" or fillType

			selectedRow[target] = selectedRow[target] + amount

			if target == "product" and selectedRow.productUnit == nil then
				selectedRow.productUnit = RLAnimalDisplayHelper.getOutputUnit(animal:getSubType(), fillType)
			end

		end

		selectedRow.fee = selectedRow.fee + animal.monitor.fee

	end

	selectedRow.percentMonitored = selectedRow.totalAnimals == 0 and 0 or (selectedRow.totalMonitored / selectedRow.totalAnimals)

	Log:trace("RealisticLivestockFrame:onClickChangeMonitors: pen '%s' monitored=%d product unit='%s'",
		tostring(selectedRow.name), selectedRow.totalMonitored, tostring(selectedRow.productUnit))

	self.husbandryList:reloadData()
	self:updateMenuButtons()

end