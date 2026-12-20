AnimalAIDialog = {}

local AnimalAIDialog_mt = Class(AnimalAIDialog, MessageDialog)
local modDirectory = g_currentModDirectory

function AnimalAIDialog.register()
    local dialog = AnimalAIDialog.new()
    g_gui:loadGui(modDirectory .. "gui/AnimalAIDialog.xml", "AnimalAIDialog", dialog)
    AnimalAIDialog.INSTANCE = dialog
end


function AnimalAIDialog.new(target, customMt)
    local dialog = MessageDialog.new(target, customMt or AnimalAIDialog_mt)
    dialog.children = {}
    return dialog
end


function AnimalAIDialog.createFromExistingGui(gui)

    AnimalAIDialog.register()
    AnimalAIDialog.show()

end


function AnimalAIDialog.show(object, farmId, animalTypeIndex, animal, onCloseCallback, onCloseTarget)

    if AnimalAIDialog.INSTANCE == nil then AnimalAIDialog.register() end

    local dialog = AnimalAIDialog.INSTANCE

    dialog.object, dialog.farmId, dialog.animalTypeIndex, dialog.animal = object, farmId, animalTypeIndex, animal
    dialog.onCloseCallback = onCloseCallback
    dialog.onCloseTarget = onCloseTarget

    dialog:updateDewars()

    g_gui:showDialog("AnimalAIDialog")

end


function AnimalAIDialog:onCreate()
    AnimalAIDialog:superClass().onCreate(self)
    self:setDialogType(DialogElement.Type_INFO)
end


--- Fire optional close callback so the parent screen can refresh.
function AnimalAIDialog:onClose()
    AnimalAIDialog:superClass().onClose(self)

    if self.onCloseCallback ~= nil then
        Log:trace("AnimalAIDialog:onClose: firing close callback")
        self.onCloseCallback(self.onCloseTarget)
    end
end


function AnimalAIDialog:onClickOk()

    Log:debug("AnimalAIDialog:onClickOk: farmId=%s animalTypeIndex=%s selectedIndex=%s",
        tostring(self.farmId), tostring(self.animalTypeIndex), tostring(self.dewarList.selectedIndex))

    local farmDewars = g_dewarManager:getDewarsByFarm(self.farmId)
    local selectedDewar = self.dewars[self.dewarList.selectedIndex]

    if farmDewars == nil or farmDewars[self.animalTypeIndex] == nil or selectedDewar == nil then
        Log:trace("AnimalAIDialog:onClickOk: no dewars / stale selection - nothing to do")
        return
    end

    local uniqueId = selectedDewar:getUniqueId()

    -- selectedDewar is a table.clone snapshot (see updateDewars); re-find the LIVE dewar in the
    -- manager so the event carries the real node object, not a detached copy.
    for _, dewar in pairs(farmDewars[self.animalTypeIndex]) do

        if dewar:getUniqueId() == uniqueId then

            -- The OK button is only refreshed on a selection change, so a second press (or a
            -- stale button) must be checked here: no straw is spent on an animal that cannot take it.
            if not self.animal:getCanBeInseminatedByAnimal(dewar.animal) then
                Log:trace("AnimalAIDialog:onClickOk: animal not eligible, nothing spent")
                break
            end

            -- Pattern A dialog leg: pre-mutate locally, then dispatch the live dewar node object.
            dewar:changeStraws(-1)
            self.animal:setInsemination(dewar.animal)
            AIAnimalInseminationEvent.sendEvent(self.object, { { animal = self.animal, dewar = dewar } })
            Log:info("AnimalAIDialog:onClickOk: inseminated uniqueId=%s via dewar=%s",
                tostring(self.animal.uniqueId), tostring(uniqueId))
            break

        end

    end

    self:updateDewars()

end


function AnimalAIDialog:onClickBack()

    self:close()

end


function AnimalAIDialog:updateDewars()

    local farmDewars = g_dewarManager:getDewarsByFarm(self.farmId)
    self.dewars = farmDewars and table.clone(farmDewars[self.animalTypeIndex], 5) or {}

    self:resetButtonStates()
    self.dewarList:reloadData()
    self:updateOkButton()

end


--- Recompute OK for the selected row. reloadData only re-fires the selection callback when the
--- selected section became empty, so the button must be refreshed after every dewar update.
function AnimalAIDialog:updateOkButton()

    local dewar = self.dewars[self.dewarList.selectedIndex]

    if dewar == nil or dewar.animal == nil or self.animal == nil then
        self.okButton:setDisabled(true)
        return
    end

    self.okButton:setDisabled(not self.animal:getCanBeInseminatedByAnimal(dewar.animal))

end


-- SmoothListElement fires (list, section, index); the previous (list, index) signature
-- silently captured the section (always 1) and recomputed the OK button against dewars[1]
-- on every click.
function AnimalAIDialog:onListSelectionChanged(list, section, index)

    local dewar = self.dewars[index]

    if dewar == nil then return end

    local canInseminate, reason = self.animal:getCanBeInseminatedByAnimal(dewar.animal)
    Log:trace("AnimalAIDialog:onListSelectionChanged: index=%s canInseminate=%s reason=%s", tostring(index), tostring(canInseminate), tostring(reason))

    self.okButton:setDisabled(not canInseminate)

end


function AnimalAIDialog:getNumberOfSections()

	if self.dewars == nil or #self.dewars == 0 then return 0 end

	return 1

end


function AnimalAIDialog:getNumberOfItemsInSection(list, section)

	return self.dewars == nil and 0 or #self.dewars

end


function AnimalAIDialog:getTitleForSectionHeader(list, section)

    return ""

end


--- Fill one dewar row: the straw animal's identity, straw count, success rate and genetics bands.
--- @param list table The SmoothList asking
--- @param section number Section index (single-section list)
--- @param index number 1-based row index into self.dewars
--- @param cell table The list cell to fill
function AnimalAIDialog:populateCellForItemInSection(list, section, index, cell)

	local dewar = self.dewars[index]

    if dewar == nil or dewar.animal == nil then
        Log:trace("AnimalAIDialog:populateCellForItemInSection: index=%s has no dewar animal, row left as is",
            tostring(index))
        return
    end

    local animal = dewar.animal
    local subType = g_currentMission.animalSystem:getSubTypeByIndex(animal.subTypeIndex)

    cell:getAttribute("name"):setText(animal.name)
    cell:getAttribute("identifier"):setText(string.format("%s %s %s", RLConstants.AREA_CODES[animal.country].code, animal.farmId, animal.uniqueId))
    cell:getAttribute("subType"):setText(g_fillTypeManager:getFillTypeTitleByIndex(subType.fillTypeIndex))
    cell:getAttribute("straws"):setText(dewar.straws)
    cell:getAttribute("success"):setText(string.format("%s%%", tostring(math.round(animal.success * 100))))

    -- Productivity is an optional genetic, so an animal without it keeps this dash; cells are recycled across rows.
    cell:getAttribute("productivity"):setText("-")

    for type, value in pairs(animal.genetics) do

		local valueText

		if value >= 1.65 then
            valueText = "extremelyHigh"
        elseif value >= 1.4 then
            valueText = "veryHigh"
        elseif value >= 1.1 then
            valueText = "high"
        elseif value >= 0.9 then
            valueText = "average"
        elseif value >= 0.7 then
            valueText = "low"
        elseif value >= 0.35 then
            valueText = "veryLow"
        else
            valueText = "extremelyLow"
        end

        cell:getAttribute(type):setText(g_i18n:getText("rl_ui_genetics_" .. valueText))

	end

    Log:trace("AnimalAIDialog:populateCellForItemInSection: index=%s uniqueId=%s productivity=%s", tostring(index),
        tostring(animal.uniqueId), animal.genetics.productivity ~= nil and "genetic" or "dash")

end


function AnimalAIDialog:resetButtonStates()

	self.buttonStates = {
		[self.nameButton] = { ["sorter"] = false, ["target"] = "animal|name", ["pos"] = "-5px" },
		[self.identifierButton] = { ["sorter"] = false, ["target"] = "identifier", ["pos"] = "12px" },
		[self.subTypeButton] = { ["sorter"] = false, ["target"] = "animal|subTypeIndex", ["pos"] = "35px" },
		[self.strawsButton] = { ["sorter"] = false, ["target"] = "straws", ["pos"] = "12px" },
		[self.successButton] = { ["sorter"] = false, ["target"] = "animal|success", ["pos"] = "12px" },
		[self.metabolismButton] = { ["sorter"] = false, ["target"] = "animal|genetics|metabolism", ["pos"] = "22px" },
		[self.qualityButton] = { ["sorter"] = false, ["target"] = "animal|genetics|quality", ["pos"] = "36px" },
		[self.healthButton] = { ["sorter"] = false, ["target"] = "animal|genetics|health", ["pos"] = "36px" },
		[self.fertilityButton] = { ["sorter"] = false, ["target"] = "animal|genetics|fertility", ["pos"] = "10px" },
		[self.productivityButton] = { ["sorter"] = false, ["target"] = "animal|genetics|productivity", ["pos"] = "20px" }
	}

	self.sortingIcon_true:setVisible(false)
	self.sortingIcon_false:setVisible(false)

end


function AnimalAIDialog:onClickSortButton(button)
	
	local buttonState = self.buttonStates[button]

	self["sortingIcon_" .. tostring(buttonState.sorter)]:setVisible(false)
	self["sortingIcon_" .. tostring(not buttonState.sorter)]:setVisible(true)
	self["sortingIcon_" .. tostring(not buttonState.sorter)]:setPosition(button.position[1] + GuiUtils.getNormalizedXValue(buttonState.pos), 0)

	buttonState.sorter = not buttonState.sorter
	
	local sorter = buttonState.sorter
	local target = buttonState.target
    local targetPaths = string.split(target, "|")

	table.sort(self.dewars, function(a, b)

        local aTarget, bTarget

        if target == "identifier" then

            aTarget = string.format("%s %s %s", RLConstants.AREA_CODES[a.animal.country].code, a.animal.farmId, a.animal.uniqueId)
            bTarget = string.format("%s %s %s", RLConstants.AREA_CODES[b.animal.country].code, b.animal.farmId, b.animal.uniqueId)

        else

            aTarget = a[targetPaths[1]]
            bTarget = b[targetPaths[1]]

            for i = 2, #targetPaths do

                aTarget = aTarget[targetPaths[i]]
                bTarget = bTarget[targetPaths[i]]

            end

        end

		if sorter then return aTarget > bTarget end

		return aTarget < bTarget

	end)

	self.dewarList:reloadData()

end