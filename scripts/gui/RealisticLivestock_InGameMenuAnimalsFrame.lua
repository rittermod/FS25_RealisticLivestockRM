local Log = RmLogging.getLogger("RLRM")

RealisticLivestock_InGameMenuAnimalsFrame = {}

--- Rows the middle column can show: the page's own five plus clones of the first.
RealisticLivestock_InGameMenuAnimalsFrame.NUM_PANE_ROWS = 10

--- The profile the monitor note's label takes on this page: its text size and colour.
RealisticLivestock_InGameMenuAnimalsFrame.NOTE_PROFILE = "rlMenu_escPaneHint"

--- The profile every pool row takes: the page's row with a smaller gap, so ten rows clear the description.
RealisticLivestock_InGameMenuAnimalsFrame.ROW_PROFILE = "rlMenu_escPaneRow"

--- The list cards' status icon slots, left to right, as offsets from the card's bottom right corner.
RealisticLivestock_InGameMenuAnimalsFrame.ICON_SLOT_POSITIONS = {
    "-145px 26px", "-125px 26px", "-105px 26px", "-85px 26px", "-65px 26px", "-45px 26px",
}


local function computeAvgGenetics(animal)
    local genetics = animal.genetics
    if genetics == nil or type(genetics) ~= "table" then return 0 end
    local total = 0
    local count = 0
    for _, value in pairs(genetics) do
        if value ~= nil then
            total = total + value
            count = count + 1
        end
    end
    return count > 0 and (total / count) or 0
end


local function sortRawAnimals(a, b)
    local aDisease = a:getHasAnyDisease()
    local bDisease = b:getHasAnyDisease()
    if aDisease and not bDisease then return true end
    if bDisease and not aDisease then return false end

    local sortByGenetics = RLSettings.SETTINGS.sortByGenetics
    if sortByGenetics ~= nil and sortByGenetics.state == 2 then
        local aGen = computeAvgGenetics(a)
        local bGen = computeAvgGenetics(b)
        if aGen ~= bGen then return aGen > bGen end
    end

    return a.age < b.age
end


--- Resolve the animal object at the list's current selection indices.
--- Must be called while husbandrySubTypes/subTypeIndexToClusters still hold the
--- data that matches the list's selectedSectionIndex/selectedIndex.
local function getSelectedAnimal(frame)
    local list = frame.list
    local section = list.selectedSectionIndex
    local index = list.selectedIndex
    if section == nil or index == nil then return nil end

    local subTypes = frame.husbandrySubTypes
    if subTypes == nil or subTypes[section] == nil then return nil end

    local subType = subTypes[section]
    local animals = frame.subTypeIndexToClusters[subType]
    if animals == nil or animals[index] == nil then return nil end

    return animals[index]
end


--- Find an animal's (section, index) position in the current sorted data.
local function findAnimalPosition(frame, animal)
    if animal == nil then return nil, nil end

    for sectionIdx, subType in ipairs(frame.husbandrySubTypes) do
        local animals = frame.subTypeIndexToClusters[subType]
        if animals ~= nil then
            for animalIdx, candidate in ipairs(animals) do
                if RLAnimalUtil.compare(candidate, animal) then
                    return sectionIdx, animalIdx
                end
            end
        end
    end

    return nil, nil
end


--- Count the frame's HUSBANDRY_ANIMALS_CHANGED subscriptions: 1 while the page is open, 0 once closed.
--- @param frame table the in-game menu's Animals page
--- @return integer count
function RealisticLivestock_InGameMenuAnimalsFrame.countDataChangedSubscriptions(frame)
    local byType = g_messageCenter.subscribers or {}
    local count = 0
    for _, info in ipairs(byType[MessageType.HUSBANDRY_ANIMALS_CHANGED] or {}) do
        if info.callbackTarget == frame then
            count = count + 1
        end
    end
    return count
end


--- @param frame table the in-game menu's Animals page
--- @return boolean shown  true when the in-game menu is on screen with this page current
local function isShownPage(frame)
    return g_gui.currentGuiName == "InGameMenu" and g_inGameMenu ~= nil and g_inGameMenu.currentPage == frame
end


-- Per-call counter so consecutive reloadList fires can be distinguished in
-- the log when triaging menu-refresh churn (a single user action can fan out
-- to many reloads via the publish chain).
RealisticLivestock_InGameMenuAnimalsFrame._reloadListCount = 0


--- Rebuild the animal list in RLRM order, keeping the selected animal; a page not on screen skips it.
--- @param superFunc function the base reloadList
function RealisticLivestock_InGameMenuAnimalsFrame:reloadList(superFunc)
    RealisticLivestock_InGameMenuAnimalsFrame._reloadListCount =
        RealisticLivestock_InGameMenuAnimalsFrame._reloadListCount + 1
    local callId = RealisticLivestock_InGameMenuAnimalsFrame._reloadListCount

    -- The page rebuilds when it opens, so a rebuild while closed is wasted work - and a
    -- data-changed listener left behind by another mod calls this on every pen change.
    if not isShownPage(self) then
        Log:debug("InGameMenuAnimalsFrame:reloadList #%d skipped: page not shown (gui=%s, frame=%s)",
            callId, tostring(g_gui.currentGuiName), tostring(self))
        return
    end

    -- No printCallstack() here - it always emits an engine [ERROR] line, which
    -- would surface phantom ERRORs in support logs on this hot path.
    -- No safeCall wrap either: it would silence GUI errors AND leak the
    -- reloadData/soundDisabled mutations on throw (not finally-safe under xpcall).
    -- Errors propagate up as expected.
    Log:debug("InGameMenuAnimalsFrame:reloadList #%d enter: selectorState=%s, frame=%s",
        callId,
        tostring(self.subCategorySelector and self.subCategorySelector.getState and self.subCategorySelector:getState() or "?"),
        tostring(self))

    -- Save selected animal BEFORE superFunc rebuilds data in base order.
    -- After superFunc, the numeric selection index still points at the old
    -- position but a different animal may now occupy that slot.
    local selectedAnimal = getSelectedAnimal(self)

    -- Prevent superFunc from calling reloadData() with unsorted data.
    -- The base game's reloadList() seems to call list:reloadData() internally,
    -- which would scroll and fire selection events based on wrong order.
    local tSuperStart = getTimeSec()
    local origReloadData = self.list.reloadData
    self.list.reloadData = function() end
    superFunc(self)
    self.list.reloadData = origReloadData
    local tSuperMs = (getTimeSec() - tSuperStart) * 1000

    if self.husbandrySubTypes == nil or #self.husbandrySubTypes == 0 then
        self.list:reloadData()
        Log:debug("InGameMenuAnimalsFrame:reloadList #%d exit: empty (super=%.2fms)", callId, tSuperMs)
        return
    end

    local tSortStart = getTimeSec()
    if #self.husbandrySubTypes > 1 then
        table.sort(self.husbandrySubTypes)
    end

    for _, subTypeIndex in ipairs(self.husbandrySubTypes) do
        local animals = self.subTypeIndexToClusters[subTypeIndex]
        if animals ~= nil and #animals > 1 then
            table.sort(animals, sortRawAnimals)
        end
    end
    local tSortMs = (getTimeSec() - tSortStart) * 1000

    -- Pre-set list selection indices to the saved animal's new position BEFORE
    -- reloadData(). The list picks up these indices during reload, so we avoid
    -- a post-reload correction call and its scroll/selection-change side effects.
    local tFindStart = getTimeSec()
    local newSection, newIndex = findAnimalPosition(self, selectedAnimal)
    if newSection ~= nil then
        self.list.selectedSectionIndex = newSection
        self.list.selectedIndex = newIndex
        Log:trace("AnimalsFrame: pre-set selection to section %d index %d", newSection, newIndex)
    end
    local tFindMs = (getTimeSec() - tFindStart) * 1000

    -- Suppress click sound during reload.
    local tReloadDataStart = getTimeSec()
    self.list.soundDisabled = true
    self.list:reloadData()
    self.list.soundDisabled = false
    local tReloadDataMs = (getTimeSec() - tReloadDataStart) * 1000

    Log:debug("InGameMenuAnimalsFrame:reloadList #%d exit: subTypes=%d super=%.2fms sort=%.2fms find=%.2fms reloadData=%.2fms",
        callId,
        #self.husbandrySubTypes,
        tSuperMs, tSortMs, tFindMs, tReloadDataMs)

    Log:debug("AnimalsFrame: reloadList sorted %d subTypes", #self.husbandrySubTypes)
end

InGameMenuAnimalsFrame.reloadList = Utils.overwrittenFunction(
    InGameMenuAnimalsFrame.reloadList,
    RealisticLivestock_InGameMenuAnimalsFrame.reloadList
)


--- One row pool entry: an info row with its label, value and status bar.
--- @param row table an info row element (a text panel holding label and value, then the bar)
--- @return table entry { row, label, value, bar }
local function poolEntry(row)
    local textPanel = row.elements[1]
    return { row = row, label = textPanel.elements[1], value = textPanel.elements[2], bar = row.elements[2] }
end


--- The page's row pool, built on the first draw: the page's own info rows, then clones of the first.
--- @param frame table the Animals page
--- @return table pool the NUM_PANE_ROWS entries, top to bottom
local function ensureRowPool(frame)
    if frame.rlPaneRowPool ~= nil then
        return frame.rlPaneRowPool
    end
    local pool = {}
    for i, row in ipairs(frame.infoRow) do
        pool[i] = poolEntry(row)
    end
    local ownRows = #pool
    while #pool < RealisticLivestock_InGameMenuAnimalsFrame.NUM_PANE_ROWS do
        pool[#pool + 1] = poolEntry(frame.infoRow[1]:clone(frame.livestockAttributesLayout))
    end
    for _, entry in ipairs(pool) do
        entry.row:applyProfile(RealisticLivestock_InGameMenuAnimalsFrame.ROW_PROFILE, true)
    end
    Log:trace("InGameMenuAnimalsFrame: %d pool rows take %s, bottom margin %.1fpx", #pool,
        RealisticLivestock_InGameMenuAnimalsFrame.ROW_PROFILE, (pool[1].row.margin[4] or 0) * 1080)
    frame.rlPaneRowPool = pool
    frame.livestockAttributesLayout:invalidateLayout()
    Log:debug("InGameMenuAnimalsFrame: row pool built, %d page rows plus %d clones", ownRows, #pool - ownRows)
    return pool
end


--- The genetics line under the title, made on the first draw as a copy of the title text.
--- @param frame table the Animals page
--- @return table text the genetics text element
local function ensureGeneticsText(frame)
    if frame.rlGeneticsText ~= nil then
        return frame.rlGeneticsText
    end
    local title = frame.animalDetailTypeNameText
    local text = title:clone(title.parent)
    text:applyProfile("rl_escAnimalGenetics")
    frame.rlGeneticsText = text
    Log:debug("InGameMenuAnimalsFrame: genetics line built under the title")
    return text
end


--- Show the overall genetics in its tier colour under the title, or hide the line.
--- @param frame table the Animals page
--- @param genetics table|nil the pane header's genetics
--- @param colorBlind boolean the colour-blind setting
local function drawGenetics(frame, genetics, colorBlind)
    local text = ensureGeneticsText(frame)
    text:setVisible(genetics ~= nil)
    if genetics == nil then
        Log:trace("InGameMenuAnimalsFrame: no overall genetics, line hidden")
        text:setText("")
        return
    end
    text:setText(RLDetailPaneHelper.renderGeneticsText(genetics))
    text:setTextColor(unpack(RLDetailPaneHelper.geneticsColor(genetics.colorKey, colorBlind)))
end


--- Fill every pool row from the page rows, hide the rest, the status bars and the page's own Age row.
--- @param frame table the Animals page
--- @param animal table the drawn animal
--- @param rows table rows from RLAnimalPaneRows.pageRows
--- @param colorBlind boolean the colour-blind setting
local function drawRows(frame, animal, rows, colorBlind)
    local pool = ensureRowPool(frame)
    if #rows > #pool then
        Log:warning("InGameMenuAnimalsFrame: farmId=%s uniqueId=%s has %d rows, the page shows %d",
            tostring(animal.farmId), tostring(animal.uniqueId), #rows, #pool)
    end
    frame.animalAgeText.parent:setVisible(false)
    for i, entry in ipairs(pool) do
        local row = rows[i]
        entry.row:setVisible(row ~= nil)
        entry.bar:setVisible(false)
        local isNote = row ~= nil and row.isNote == true
        RLDetailPaneHelper.applyNoteStyle(entry.label,
            isNote and RealisticLivestock_InGameMenuAnimalsFrame.NOTE_PROFILE or nil)
        if isNote then Log:trace("InGameMenuAnimalsFrame: pool row %d is the monitor note", i) end
        entry.label:setText(row ~= nil and RLDetailPaneHelper.renderRowLabel(row) or "")
        entry.value:setText(row ~= nil and RLDetailPaneHelper.renderRowValue(row) or "")
        local color = row ~= nil and RLDetailPaneHelper.rowValueColor(row, colorBlind)
            or RLDetailPaneHelper.GENETICS_COLOR_NEUTRAL
        entry.value:setTextColor(unpack(color))
        Log:trace("InGameMenuAnimalsFrame: pool row %d %s", i, row ~= nil and tostring(row.labelKey or row.label)
            or "hidden")
    end
    Log:debug("InGameMenuAnimalsFrame: farmId=%s uniqueId=%s drew %d of %d rows", tostring(animal.farmId),
        tostring(animal.uniqueId), math.min(#rows, #pool), #pool)
end


--- Draw the middle column from the details pane: its title, overall genetics and page rows.
--- @param superFunc function the base displayCluster, never called
--- @param animal table the selected animal
--- @param husbandry table the selected pen
function RealisticLivestock_InGameMenuAnimalsFrame:displayCluster(superFunc, animal, husbandry)
    if not (g_currentMission.isRunning or Platform.isMobile) then
        Log:trace("InGameMenuAnimalsFrame:displayCluster: mission not running, nothing drawn")
        return
    end

    local visual = g_currentMission.animalSystem:getVisualByAge(animal:getSubTypeIndex(), animal:getAge(), animal)
    if visual == nil then
        Log:trace("InGameMenuAnimalsFrame:displayCluster: uniqueId=%s has no visual, nothing drawn",
            tostring(animal.uniqueId))
        return
    end

    local display = RLAnimalInfoService.getAnimalDisplay(animal, husbandry)
    local colorBlind = RLSeverityIcon.readColorBlindMode()
    self.animalDetailTypeNameText:setText(display.typeName)
    self.animalDetailTypeImage:setImageFilename(visual.store.imageFilename)
    drawGenetics(self, display.pane.header.genetics, colorBlind)
    drawRows(self, animal, RLAnimalPaneRows.pageRows(display.pane), colorBlind)
    self.detailDescriptionText:setText(husbandry:getAnimalDescription(animal))
end

InGameMenuAnimalsFrame.displayCluster = Utils.overwrittenFunction(InGameMenuAnimalsFrame.displayCluster,
    RealisticLivestock_InGameMenuAnimalsFrame.displayCluster)



--- Add the six status icon slots to a list card the first time it is filled, each with its own UV tables.
--- @param cell table the list card
local function ensureIconSlots(cell)
    if cell:getAttribute(RLAnimalQuery.SLOT_NAMES[1]) ~= nil then
        return
    end
    local profile = g_gui:getProfile("rlMenu_statusIcon")
    for i, name in ipairs(RLAnimalQuery.SLOT_NAMES) do
        local slot = BitmapElement.new()
        slot:loadProfile(profile, true)
        slot.name = name
        -- A profile-loaded bitmap shares its UV tables with every other one, so a slice set on one draws on all.
        for _, suffix in pairs(GuiOverlay.OVERLAY_STATE_SUFFIXES) do
            local uvs = slot.overlay["uvs" .. suffix]
            if uvs ~= nil then
                slot.overlay["uvs" .. suffix] = table.clone(uvs)
            end
        end
        cell:addElement(slot)
        local position = GuiUtils.getNormalizedScreenValues(
            RealisticLivestock_InGameMenuAnimalsFrame.ICON_SLOT_POSITIONS[i])
        slot:setPosition(position[1], position[2])
    end
    cell:findAllAttributes()
    Log:debug("InGameMenuAnimalsFrame: %d status icon slots added to a list card", #RLAnimalQuery.SLOT_NAMES)
end


--- Show the RLRM name line and the card's status icons; hide the count.
--- @param subTypeIndex integer the list section
--- @param animalIndex integer the animal's index in its section
--- @param cell table the list card
function RealisticLivestock_InGameMenuAnimalsFrame:populateCellForItemInSection(_, subTypeIndex, animalIndex, cell)
    local subType = self.husbandrySubTypes[subTypeIndex]
    local animal = self.subTypeIndexToClusters[subType][animalIndex]

    if g_currentMission.animalSystem:getVisualByAge(subType, animal:getAge(), animal) ~= nil then
        local baseName = animal.uniqueId .. (animal:getName() == "" and "" or (" (" .. animal:getName() .. ")"))
        cell:getAttribute("name"):setText(RLAnimalDisplayHelper.formatDisplayName(baseName, animal))
        cell:getAttribute("count"):setVisible(false)
    end

    ensureIconSlots(cell)
    local icons = RLAnimalQuery.resolveStatusIcons(RLAnimalQuery.formatAnimalRow({ cluster = animal }))
    RLAnimalQuery.applyStatusIconSlots(cell, RLAnimalQuery.SLOT_NAMES, icons)
    Log:trace("InGameMenuAnimalsFrame: card uniqueId=%s shows %d status icon(s)", tostring(animal.uniqueId), #icons)
end

InGameMenuAnimalsFrame.populateCellForItemInSection = Utils.appendedFunction(
InGameMenuAnimalsFrame.populateCellForItemInSection,
    RealisticLivestock_InGameMenuAnimalsFrame.populateCellForItemInSection)


-- RL_OPEN_ANIMAL_SCREEN is in NAV_ACTIONS only while the Animals page is open, so the R key
-- does not interfere with other frames (such as RemoveContract on the contracts page).

--- Add the R action to NAV_ACTIONS and log the page's data-changed subscription count.
function RealisticLivestock_InGameMenuAnimalsFrame:onFrameOpen()
    table.insert(Gui.NAV_ACTIONS, InputAction.RL_OPEN_ANIMAL_SCREEN)
    Log:debug("InGameMenuAnimalsFrame:onFrameOpen: frame=%s, dataChangedSubscriptions=%d",
        tostring(self), RealisticLivestock_InGameMenuAnimalsFrame.countDataChangedSubscriptions(self))
end

InGameMenuAnimalsFrame.onFrameOpen = Utils.appendedFunction(
    InGameMenuAnimalsFrame.onFrameOpen,
    RealisticLivestock_InGameMenuAnimalsFrame.onFrameOpen
)

--- Remove the R action from NAV_ACTIONS and log the page's data-changed subscription count.
function RealisticLivestock_InGameMenuAnimalsFrame:onFrameClose()
    for i = #Gui.NAV_ACTIONS, 1, -1 do
        if Gui.NAV_ACTIONS[i] == InputAction.RL_OPEN_ANIMAL_SCREEN then
            table.remove(Gui.NAV_ACTIONS, i)
            break
        end
    end
    Log:debug("InGameMenuAnimalsFrame:onFrameClose: frame=%s, dataChangedSubscriptions=%d",
        tostring(self), RealisticLivestock_InGameMenuAnimalsFrame.countDataChangedSubscriptions(self))
end

InGameMenuAnimalsFrame.onFrameClose = Utils.appendedFunction(
    InGameMenuAnimalsFrame.onFrameClose,
    RealisticLivestock_InGameMenuAnimalsFrame.onFrameClose
)


--- Drop Rename for a player without tradeAnimals, then add the RL Menu entry for the selected pen.
function RealisticLivestock_InGameMenuAnimalsFrame:onUpdateMenuButtons()
    -- By identity from a gapless array: other mods append to this hook, and a skipped slot stays visible.
    if not RLPermissionHelper.hasLocalPermission("tradeAnimals") then
        for i = #self.menuButtonInfo, 1, -1 do
            if self.menuButtonInfo[i] == self.renameButtonInfo then
                table.remove(self.menuButtonInfo, i)
                Log:trace("InGameMenuAnimalsFrame:onUpdateMenuButtons: Rename removed, no tradeAnimals permission")
                break
            end
        end
    end

    local selectedHusbandry = self.selectedHusbandry
    if selectedHusbandry == nil then
        Log:trace("InGameMenuAnimalsFrame:onUpdateMenuButtons: no selected husbandry, no RL Menu entry")
        return
    end

    table.insert(self.menuButtonInfo, {
        inputAction = InputAction.RL_OPEN_ANIMAL_SCREEN,
        text = g_i18n:getText("rl_ui_openAnimalScreen"),
        callback = function()
            -- Open the standalone RLMenu in MODE_FULL, anchored to this pen (page 4,
            -- the own-pen landing). Call openFromBridge DIRECTLY (not via the
            -- AnimalScreen.show parity seam) so this in-game-menu-originated open can
            -- carry the one-shot fromInGameMenu flag: it makes Esc/Back return to the
            -- in-game menu (Animals page) instead of closing to gameplay, restoring the
            -- affordance the vanilla animal screen had. The flag is consumed on Back and
            -- cleared on every other open path, so no other RLMenu open is affected.
            Log:debug("AnimalsFrame: opening RLMenu from in-game menu (fromInGameMenu=true, husbandry=%s)",
                tostring(selectedHusbandry))
            RLMenu.openFromBridge(4, RLMenu.MODE_FULL, { husbandry = selectedHusbandry, fromInGameMenu = true })
        end
    })
end

InGameMenuAnimalsFrame.updateMenuButtons = Utils.appendedFunction(
    InGameMenuAnimalsFrame.updateMenuButtons,
    RealisticLivestock_InGameMenuAnimalsFrame.onUpdateMenuButtons
)


--- Open the RL name dialog for the selected animal; the base rename dialog and event never run.
--- @param superFunc function the base onButtonRename, never called
--- @return nil
function RealisticLivestock_InGameMenuAnimalsFrame:onButtonRename(superFunc)
    if not Platform.gameplay.canRenameAnimals then
        Log:trace("InGameMenuAnimalsFrame:onButtonRename: platform cannot rename animals, nothing opens")
        return
    end

    if not RLPermissionHelper.hasLocalPermission("tradeAnimals") then
        Log:trace("InGameMenuAnimalsFrame:onButtonRename: no tradeAnimals permission, nothing opens")
        return
    end

    -- A pen switch clears selectedCluster, and re-selecting the highlighted row fires no event.
    local animal = self.selectedCluster
    if animal == nil then
        animal = getSelectedAnimal(self)
        Log:trace("InGameMenuAnimalsFrame:onButtonRename: no selected cluster, highlighted row animal=%s",
            tostring(animal ~= nil and animal.uniqueId or nil))
    end

    if animal == nil then
        Log:trace("InGameMenuAnimalsFrame:onButtonRename: no animal selected, nothing opens")
        return
    end

    local name = animal.name
    if name == nil and g_currentMission ~= nil and g_currentMission.animalNameSystem ~= nil then
        name = g_currentMission.animalNameSystem:getRandomName(animal.gender)
        Log:trace("InGameMenuAnimalsFrame:onButtonRename: no existing name, generated random: %s", tostring(name))
    end

    Log:debug("InGameMenuAnimalsFrame:onButtonRename: farmId=%s uniqueId=%s opening dialog, prefill=%s",
        tostring(animal.farmId), tostring(animal.uniqueId), tostring(name))
    NameInputDialog.show(RealisticLivestock_InGameMenuAnimalsFrame.onRenameDone, self, name, nil, 30, animal,
        animal.gender)
end


--- Name dialog callback: rename the animal the dialog opened for, then rebuild the list and, when a
--- cluster is selected, the detail header.
--- @param text string the entered name; empty clears it
--- @param clickOk boolean true when the player confirmed
--- @param animal table the animal the dialog opened for
--- @return nil
function RealisticLivestock_InGameMenuAnimalsFrame:onRenameDone(text, clickOk, animal)
    if not clickOk then
        Log:trace("InGameMenuAnimalsFrame:onRenameDone: dialog cancelled, name unchanged")
        return
    end

    RmSafeUtils.safeCall("InGameMenuAnimalsFrame:onRenameDone", function()
        Log:debug("InGameMenuAnimalsFrame:onRenameDone: farmId=%s uniqueId=%s newName=%s",
            tostring(animal and animal.farmId), tostring(animal and animal.uniqueId), tostring(text))
        RLAnimalInfoService.renameAnimal(animal, text)
    end)

    -- The list and header rebuild stay outside safeCall so a GUI error propagates.
    self:reloadList()
    if self.selectedCluster ~= nil and self.selectedHusbandry ~= nil then
        self:displayCluster(self.selectedCluster, self.selectedHusbandry)
    else
        Log:trace("InGameMenuAnimalsFrame:onRenameDone: no selected cluster or husbandry, header not refreshed")
    end
end

InGameMenuAnimalsFrame.onButtonRename = Utils.overwrittenFunction(
    InGameMenuAnimalsFrame.onButtonRename,
    RealisticLivestock_InGameMenuAnimalsFrame.onButtonRename
)
