--[[
    RLAnimalInfoService.lua
    Display and mutation service for the RL Tabbed Menu Info tab.

    Read-only:
      * getHusbandryDisplay(husbandry, farmId) -> pen column payload
      * sumFoodTotals(foodInfos, meadowInfo)   -> store, meadow and total food litres
      * getPaneFacts(animal, husbandry, opts) -> the details pane facts RLAnimalPaneRows.build reads
      * getAnimalDisplay(animal, husbandry, opts) -> animal column payload
      * getFarmBalance(farmId)                 -> integer money or nil

    Mutations:
      * toggleMonitor(animal)         -> active, removed
      * renameAnimal(animal, newName) -> nil
]]

RLAnimalInfoService = {}

local Log = RmLogging.getLogger("RLRM")

-- =============================================================================
-- Internal helpers
-- =============================================================================

--- Return a reference to the animalSystem, or nil if the mission isn't ready.
--- @return table|nil
local function getAnimalSystem()
    if g_currentMission == nil then return nil end
    return g_currentMission.animalSystem
end

--- Build one pedigree row. Missing parents render as a localization key
--- the frame resolves to "unknown".
---
--- Treats both string `"-1"` / `""` and numeric `0` / `-1` as unknown so
--- migration anomalies that store the sentinel as a number don't render
--- a literal "(0)" or "(-1)".
--- @param labelKey string
--- @param id string|number|nil
--- @return table row
local function buildParentRow(labelKey, id)
    local hasId = id ~= nil
        and id ~= "-1" and id ~= ""
        and id ~= 0 and id ~= -1
    -- Explicit if/else: a `hasId and nil or "rl_ui_unknown"` ternary would
    -- always pick the right side because `(true and nil) or "..."` evaluates
    -- to the right side. Lua's `and/or` is not a ternary when the truthy
    -- branch is nil.
    local row = { labelKey = labelKey }
    if hasId then
        row.idText = tostring(id)
    else
        row.unknownKey = "rl_ui_unknown"
    end
    return row
end


--- The Per day rows: each RLAnimalPaneRows.PER_DAY_LINES entry the animal has, in that order, per real day in litres.
--- @param animal table
--- @param daysPerPeriod number the period length the hourly amounts are spread over
--- @return table rows { labelKey, valueText } per line
local function buildPerDayRows(animal, daysPerPeriod)
    local rows = {}
    local litreUnit = g_i18n:getVolumeUnit()
    for _, line in ipairs(RLAnimalPaneRows.PER_DAY_LINES) do
        local amounts = animal[line.source]
        local amount = type(amounts) == "table" and amounts[line.fillType] or nil
        if amount ~= nil then
            rows[#rows + 1] = { labelKey = line.labelKey,
                valueText = RLAnimalDisplayHelper.formatAmountPerDay((amount * 24) / daysPerPeriod, litreUnit) }
            Log:trace("RLAnimalInfoService.buildPerDayRows: uniqueId=%s %s.%s=%s -> %s", tostring(animal.uniqueId),
                line.source, line.fillType, tostring(amount), rows[#rows].valueText)
        else
            Log:trace("RLAnimalInfoService.buildPerDayRows: uniqueId=%s no %s.%s, no row", tostring(animal.uniqueId),
                line.source, line.fillType)
        end
    end
    return rows
end

--- The label of an animal's pallets output row: a shipped key (by type, GOAT by subtype), else its fill type's title.
--- @param animal table
--- @return string title
local function getPalletsTitle(animal)
    local animalSystem = getAnimalSystem()
    local typeName = animalSystem ~= nil and animalSystem.typeIndexToName[animal.animalTypeIndex] or nil
    local subType = animal.getSubType ~= nil and animal:getSubType() or nil
    local pallets = subType ~= nil and subType.output ~= nil and subType.output.pallets or nil
    local fillTypeTitle = nil
    if pallets ~= nil and pallets.fillType ~= nil then
        fillTypeTitle = g_fillTypeManager:getFillTypeTitleByIndex(pallets.fillType)
    end
    local text, isKey = RLAnimalTypeSupport.palletsOutputLabel(typeName, animal.subType, fillTypeTitle)
    Log:trace("RLAnimalInfoService.getPalletsTitle: type=%s subType=%s -> %s (isKey=%s)",
        tostring(typeName), tostring(animal.subType), tostring(text), tostring(isKey))
    return isKey and g_i18n:getText(text) or text
end

--- The milk fill types a pallets output carries for an animal that lactates (Hof Bergmann cows milk as pallets).
local MILK_PALLET_FILL_TYPES = { "MILK", "BUFFALOMILK", "GOATMILK" }

--- Whether a pallets fill type index is one of the milk fill types.
--- @param fillTypeIndex number|nil
--- @return boolean isMilk
local function isMilkPallets(fillTypeIndex)
    if fillTypeIndex == nil then return false end
    for _, name in ipairs(MILK_PALLET_FILL_TYPES) do
        if g_fillTypeManager:getFillTypeIndexByName(name) == fillTypeIndex then return true end
    end
    return false
end

--- Whether a type has a female subtype that reproduces, so its intact males get a Breeding row.
--- @param animalSystem table
--- @param animalType table|nil
--- @return boolean hasBreedingFemales
local function hasBreedingFemales(animalSystem, animalType)
    if animalType == nil or animalType.subTypes == nil then return false end
    for _, subTypeIndex in ipairs(animalType.subTypes) do
        local subType = animalSystem:getSubTypeByIndex(subTypeIndex)
        if subType ~= nil and subType.gender ~= "male" and subType.supportsReproduction then return true end
    end
    return false
end

--- The pane's disease entries: visible records plus due vaccines, sorted as the Diseases dialog sorts them.
--- @param animal table
--- @return table entries { name, statusKey, statusText|nil }
local function buildPaneDiseaseEntries(animal)
    local entries = {}
    local rows = {}
    local visibleTitles = {}
    for _, record in ipairs(animal.diseases or {}) do
        if record ~= nil and record.model ~= nil and Disease.isVisibleToPlayer(record) then
            rows[#rows + 1] = { record = record, model = record.model }
            visibleTitles[record.model.title] = true
        end
    end
    for _, title in ipairs(g_diseaseManager:getDueVaccineTitles(animal)) do
        local model = g_diseaseManager:getDiseaseByTitle(title)
        if model ~= nil and not visibleTitles[title] then
            rows[#rows + 1] = { record = nil, model = model }
        end
    end

    for _, row in ipairs(RLDiseaseStatus.sortRows(rows)) do
        local entry = { name = row.model.name or "" }
        if row.record ~= nil then
            entry.statusKey = RLDiseaseStatus.resolve(row.record).statusKey
            local ok, statusText = pcall(function() return row.record:getStatus() end)
            if ok then entry.statusText = statusText end
        else
            entry.statusKey = "rl_ui_pane_vaccineDue"
        end
        entries[#entries + 1] = entry
    end
    Log:trace("RLAnimalInfoService.buildPaneDiseaseEntries: %d record row(s), %d entr(ies) (uniqueId=%s)",
        #rows, #entries, tostring(animal.uniqueId))
    return entries
end

-- =============================================================================
-- Husbandry display
-- =============================================================================

-- The meadow entry is matched by table identity, never by flag or title. Its capacity is 0 or
-- stale, so it stays out of the store capacity and ratio.
--- Sum a pen's food entries into store and meadow litres.
--- @param foodInfos table entries from getFoodInfos
--- @param meadowInfo table|nil the pen's meadow food entry
--- @return table totals { storeValue, storeCapacity, storeRatio, meadowValue, totalValue }
function RLAnimalInfoService.sumFoodTotals(foodInfos, meadowInfo)
    local storeValue = 0
    local storeCapacity = 0
    local meadowValue = 0
    for _, info in ipairs(foodInfos) do
        if meadowInfo ~= nil and info == meadowInfo then
            meadowValue = meadowValue + (info.value or 0)
        elseif not info.ignoreCapacity then
            storeCapacity = math.max(info.capacity or 0, storeCapacity)
            storeValue = storeValue + (info.value or 0)
        end
    end

    local storeRatio = 0
    if storeCapacity > 0 then
        storeRatio = storeValue / storeCapacity
    end
    local totalValue = storeValue + meadowValue

    Log:trace("RLAnimalInfoService.sumFoodTotals: store=%.2f storeCapacity=%.2f storeRatio=%.4f"
        .. " meadow=%.2f total=%.2f", storeValue, storeCapacity, storeRatio, meadowValue, totalValue)

    return {
        storeValue    = storeValue,
        storeCapacity = storeCapacity,
        storeRatio    = storeRatio,
        meadowValue   = meadowValue,
        totalValue    = totalValue,
    }
end

--- Build the pen-column payload for a husbandry.
---
--- Returns:
---   {
---     name              = string,              -- pen display name
---     countText         = string,              -- "current/max", or "current" if max unknown
---     penImageFilename  = string|nil,          -- nil -> frame hides icon
---     conditionInfos    = table (passed through from husbandry:getConditionInfos),
---     foodInfos         = table (passed through from husbandry:getFoodInfos),
---     foodTotalValue    = number,              -- store litres plus the pen's meadow litres
---     foodTotalCapacity = number,              -- store only
---     foodTotalRatio    = number,              -- store only
---   }
---
--- conditionInfos / foodInfos are pure pass-throughs (RL does not override
--- those husbandry methods); this builder adds the name/count composition and
--- takes the food totals from sumFoodTotals.
---
--- @param husbandry table|nil
--- @param farmId number|nil
--- @return table|nil display, nil if husbandry is nil
function RLAnimalInfoService.getHusbandryDisplay(husbandry, farmId)
    if husbandry == nil then
        Log:trace("RLAnimalInfoService.getHusbandryDisplay: nil husbandry")
        return nil
    end

    local name = ""
    if husbandry.getName ~= nil then
        local ok, result = pcall(function() return husbandry:getName() end)
        if ok and result ~= nil then name = result end
    end

    local current, max = 0, nil
    if husbandry.getNumOfAnimals ~= nil then
        local ok, n = pcall(function() return husbandry:getNumOfAnimals() end)
        if ok and type(n) == "number" then current = n end
    end
    if husbandry.getMaxNumOfAnimals ~= nil then
        local ok, n = pcall(function() return husbandry:getMaxNumOfAnimals(nil) end)
        if ok and type(n) == "number" then max = n end
    end
    local countText = (max ~= nil) and string.format("%d/%d", current, max) or string.format("%d", current)

    -- Young due this month and next against the places still free. The capacity is the getter's answer read
    -- above (a capacity mod may override only the getter); with no capacity there is nothing to compare, so
    -- both stay nil and the count line shows no due text.
    local dueYoung, freePlaces
    if max ~= nil and husbandry.spec_husbandryAnimals ~= nil and g_currentMission ~= nil
        and g_currentMission.environment ~= nil then
        local ok, young = pcall(function()
            local month, year = RLCalendar.getMonthAndYear(g_currentMission.environment)
            return RLGestation.countDueYoung(husbandry.spec_husbandryAnimals:getClusters(), month, year)
        end)
        if ok and type(young) == "number" then
            dueYoung = young
            freePlaces = math.max(0, max - current)
        else
            Log:debug("RLAnimalInfoService.getHusbandryDisplay: due young not counted: %s", tostring(young))
        end
    end

    local penImageFilename
    if husbandry.storeItem ~= nil then
        penImageFilename = husbandry.storeItem.imageFilename
    end

    local conditionInfos = {}
    if husbandry.getConditionInfos ~= nil then
        local ok, infos = pcall(function() return husbandry:getConditionInfos() end)
        if ok and type(infos) == "table" then conditionInfos = infos end
    end

    local foodInfos = {}
    if husbandry.getFoodInfos ~= nil then
        local ok, infos = pcall(function() return husbandry:getFoodInfos() end)
        if ok and type(infos) == "table" then foodInfos = infos end
    end

    -- The text, the alert colour and both forecasts count the meadow's grass; the bar
    -- (foodTotalRatio) measures the feed store only.
    local meadowInfo
    if husbandry.spec_husbandryMeadow ~= nil then
        meadowInfo = husbandry.spec_husbandryMeadow.foodInfo
    end
    local totals = RLAnimalInfoService.sumFoodTotals(foodInfos, meadowInfo)

    local foodMonthsRemaining
    if RLPenFeedForecast ~= nil and RLPenFeedForecast.getMonthsRemaining ~= nil then
        foodMonthsRemaining = RLPenFeedForecast.getMonthsRemaining(husbandry, totals.totalValue)
    end

    -- Real-days runway drives the low-feed colour alert (daysPerPeriod-stable);
    -- foodMonthsRemaining above still drives the at-a-glance months range label.
    local foodDaysRemaining
    if RLPenFeedForecast ~= nil and RLPenFeedForecast.getDaysRemaining ~= nil then
        foodDaysRemaining = RLPenFeedForecast.getDaysRemaining(husbandry, totals.totalValue)
    end

    Log:debug("RLAnimalInfoService.getHusbandryDisplay: farmId=%s husbandry='%s' count=%s"
        .. " store=%.2f meadow=%.2f total=%.2f",
        tostring(farmId), name, countText, totals.storeValue, totals.meadowValue, totals.totalValue)

    return {
        name                = name,
        countText           = countText,
        dueYoung            = dueYoung,
        freePlaces          = freePlaces,
        penImageFilename    = penImageFilename,
        conditionInfos      = conditionInfos,
        foodInfos           = foodInfos,
        foodTotalValue      = totals.totalValue,
        foodTotalCapacity   = totals.storeCapacity,
        foodTotalRatio      = totals.storeRatio,
        foodMonthsRemaining = foodMonthsRemaining,
        foodDaysRemaining   = foodDaysRemaining,
    }
end

-- =============================================================================
-- Animal display
-- =============================================================================

--- Whether the animal's pen or trailer belongs to the viewing farm; a detached, dealer or AI animal never does.
--- @param animal table the animal
--- @return boolean owned
local function isOwnedByViewingFarm(animal)
    local clusterSystem = animal.clusterSystem
    if clusterSystem == nil or clusterSystem.owner == nil then
        Log:trace("RLAnimalInfoService.isOwnedByViewingFarm: uniqueId=%s no cluster system owner",
            tostring(animal.uniqueId))
        return false
    end
    local viewing = RLAnimalInfoService.getCurrentFarmId()
    if not RLPermissionHelper.isRealFarmId(viewing) then
        Log:trace("RLAnimalInfoService.isOwnedByViewingFarm: uniqueId=%s viewing farm %s not a real farm",
            tostring(animal.uniqueId), tostring(viewing))
        return false
    end
    local ownerFarm = clusterSystem.owner:getOwnerFarmId()
    Log:trace("RLAnimalInfoService.isOwnedByViewingFarm: uniqueId=%s owner farm %s viewing farm %s -> %s",
        tostring(animal.uniqueId), tostring(ownerFarm), tostring(viewing), tostring(ownerFarm == viewing))
    return ownerFarm == viewing
end

--- Every fact the details pane's row builder reads, gathered from the animal; display text arrives translated.
--- `forceShowAll` is `husbandry == nil` (the Buy and AI tabs, the trailer-dealer Sell and the Transfer frame's
--- own side): there the monitor-gated rows show their values.
--- `sickCannotBeSold`: the viewing farm is a real farm that owns the pen or trailer, and the sale gate refuses
--- the animal.
--- @param animal table the animal
--- @param husbandry table|nil the selected pen; nil shows every monitor-gated row
--- @param opts table|nil { isDealer = true } on the Buy tab, which adds the asking price; elsewhere a sale price
---   another mod moved off the best value adds salePrice
--- @return table facts the input of RLAnimalPaneRows.build
function RLAnimalInfoService.getPaneFacts(animal, husbandry, opts)
    local animalSystem = g_currentMission.animalSystem
    local subType = animal:getSubType()
    local animalType = animalSystem.types[animal.animalTypeIndex]
    local typeName = animalSystem.typeIndexToName[animal.animalTypeIndex]
    local age = animal.age or 0
    local isDealer = opts ~= nil and opts.isDealer == true

    local name = g_fillTypeManager:getFillTypeTitleByIndex(subType.fillTypeIndex) or ""
    if animal.name ~= nil and animal.name ~= "" then name = animal.name end

    local hasMonitor = animal.monitor ~= nil and (animal.monitor.active or animal.monitor.removed)
    local healthFactor = animal:getHealthFactor()
    local isFemale = animal.gender == "female"
    local clusterSystem = animal.clusterSystem
    local inPen = clusterSystem ~= nil and clusterSystem.owner ~= nil and clusterSystem.owner.spec_husbandryAnimals ~= nil
    local daysPerPeriod = g_currentMission.environment.daysPerPeriod
    -- The row shows this whole percent, and its colour compares the same number.
    local healthPercent = math.floor(healthFactor * 100)
    local oldAgeOnset = AnimalHealth.getOldAgeRange(animal.animalTypeIndex)
    local geneticsRows = RLGeneticsFormatter.format(animal.genetics, animal.animalTypeIndex, animal.subType,
        animal.isCastrated)

    -- Weight is judged against the normal weight for the live (fractional) age, the curve the price reads.
    local weightShare = nil
    local normalWeight = animal:getNormalWeight()
    if normalWeight > 0 then
        weightShare = (animal.weight or 0) / normalWeight
        Log:trace("RLAnimalInfoService.getPaneFacts: uniqueId=%s normal weight %s, share %s",
            tostring(animal.uniqueId), tostring(normalWeight), tostring(weightShare))
    else
        Log:trace("RLAnimalInfoService.getPaneFacts: uniqueId=%s normal weight %s not above 0, no weight level",
            tostring(animal.uniqueId), tostring(normalWeight))
    end

    local facts = {
        name = name,
        gender = animal.gender,
        isCastrated = animal.isCastrated == true,
        ageText = g_i18n:formatNumMonth(age),
        ageMonths = age,
        oldAgeOnsetMonths = oldAgeOnset,
        geneticsRows = geneticsRows,
        geneticsOverall = geneticsRows[1],
        pedigreeMother = buildParentRow("rl_ui_mother", animal.motherId),
        pedigreeFather = buildParentRow("rl_ui_father", animal.fatherId),
        perDayRows = buildPerDayRows(animal, daysPerPeriod),
        monitored = hasMonitor or husbandry == nil,
        healthPercent = healthPercent,
        healthText = string.format("%d %%", healthPercent),
        weightShare = weightShare,
        weightText = RLAnimalDisplayHelper.formatWeightWithNormal(animal.weight or 0, normalWeight),
        childrenCount = type(animal.children) == "table" and #animal.children or 0,
        isParent = animal.isParent == true,
        isFemaleBreeder = isFemale and subType.supportsReproduction == true,
        isIntactMaleBreeder = not isFemale and animal.isCastrated ~= true and hasBreedingFemales(animalSystem, animalType),
        isPregnant = animal.isPregnant == true,
        reproductionPercent = math.floor(animal.reproduction or 0),
        diseasesEnabled = g_diseaseManager ~= nil and g_diseaseManager.diseasesEnabled == true,
        diseaseRows = {},
        values = animal:getValues(),
        typeCondition = {},
        typeProduction = {},
    }

    local pregnancy = animal.pregnancy
    if pregnancy ~= nil and pregnancy.pregnancies ~= nil and #pregnancy.pregnancies > 0 then
        facts.pregnancyCount = #pregnancy.pregnancies
        local babyKey = facts.pregnancyCount == 1 and "rl_ui_pregnancyBaby" or "rl_ui_pregnancyBabies"
        facts.litterText = string.format("%d %s", facts.pregnancyCount, g_i18n:getText(babyKey))
        facts.dueText = string.format("%s/%s/%s", pregnancy.expected.day, pregnancy.expected.month,
            pregnancy.expected.year + RLConstants.START_YEAR.FULL)
        Log:trace("RLAnimalInfoService.getPaneFacts: uniqueId=%s %d in litter (%s), due %s",
            tostring(animal.uniqueId), facts.pregnancyCount, babyKey, facts.dueText)
    end

    if facts.isFemaleBreeder and not facts.isPregnant then
        facts.breedingReasonKey, facts.breedingThresholdText = AnimalReproduction.getBreedingBlockReason(animal, inPen)
        if facts.breedingReasonKey == nil and inPen and not animal:getCanReproduce() then
            Log:trace("RLAnimalInfoService.getPaneFacts: uniqueId=%s no arm fired but cannot reproduce in pen",
                tostring(animal.uniqueId))
            facts.breedingReasonKey = "rl_ui_noMaleAnimal"
        end
    elseif facts.isIntactMaleBreeder then
        facts.breedingReasonKey, facts.breedingThresholdText = AnimalReproduction.getSiringBlockReason(animal)
    end

    -- Milk is output.milk, else a milk pallets output on an animal that lactates; never both summed.
    local output = type(animal.output) == "table" and animal.output or {}
    local pallets = subType.output ~= nil and subType.output.pallets or nil
    local canLactate = RLAnimalTypeSupport.canLactate(typeName, subType.name, animal.gender)
    local palletsAreMilk = canLactate and pallets ~= nil and isMilkPallets(pallets.fillType)
    facts.showsLactation = canLactate and age > 12
    facts.isLactating = animal.isLactating == true
    local milk = output.milk
    local milkKey = "milk"
    if milk == nil and palletsAreMilk then
        Log:trace("RLAnimalInfoService.getPaneFacts: uniqueId=%s milk from the pallets output",
            tostring(animal.uniqueId))
        milk = output.pallets
        milkKey = "pallets"
    end
    if milk ~= nil then
        local milkUnit = RLAnimalDisplayHelper.getOutputUnit(subType, milkKey)
        facts.milkPerDayText = RLAnimalDisplayHelper.formatAmountPerDay((milk * 24) / daysPerPeriod, milkUnit)
    end
    if output.pallets ~= nil and not palletsAreMilk then
        local palletsUnit = RLAnimalDisplayHelper.getOutputUnit(subType, "pallets")
        facts.outputLabel = getPalletsTitle(animal)
        facts.outputPerDayText = RLAnimalDisplayHelper.formatAmountPerDay((output.pallets * 24) / daysPerPeriod,
            palletsUnit)
    end

    if facts.diseasesEnabled then
        facts.diseaseRows = buildPaneDiseaseEntries(animal)
    end

    if isDealer then
        facts.askingPrice = RLAnimalBuyService.computeBuyPrice(animal)
    else
        -- Another mod's getSellPrice wrap is the only way the two differ; compared in whole units, as the pane shows.
        local sale = animal:getSellPrice()
        local best = facts.values.best.value
        if math.floor(sale) ~= math.floor(best) then
            facts.salePrice = sale
            Log:trace("RLAnimalInfoService.getPaneFacts: uniqueId=%s sale price %s differs from best value %s",
                tostring(animal.uniqueId), tostring(sale), tostring(best))
        else
            Log:trace("RLAnimalInfoService.getPaneFacts: uniqueId=%s sale price %s shows as best value %s, no line",
                tostring(animal.uniqueId), tostring(sale), tostring(best))
        end
    end

    facts.sickCannotBeSold = isOwnedByViewingFarm(animal) and not RLDiseaseSaleGate.check(animal)

    local typeModule = animal:getTypeModule()
    if typeModule ~= nil and typeModule.addPaneRows ~= nil then
        typeModule.addPaneRows(animal, facts.typeCondition, facts.typeProduction)
    end

    Log:debug("RLAnimalInfoService.getPaneFacts: farmId=%s uniqueId=%s type=%s monitored=%s inPen=%s dealer=%s"
        .. " breeding=%s lactating=%s output=%s diseases=%d sickCannotBeSold=%s health=%s age=%s onset=%s"
        .. " weightShare=%s genetics=%d monitor=%s perDay=%d salePrice=%s", tostring(animal.farmId),
        tostring(animal.uniqueId), tostring(typeName), tostring(facts.monitored), tostring(inPen), tostring(isDealer),
        tostring(facts.breedingReasonKey), tostring(facts.isLactating), tostring(facts.outputLabel),
        #facts.diseaseRows, tostring(facts.sickCannotBeSold), tostring(healthPercent), tostring(age),
        tostring(oldAgeOnset), tostring(weightShare), #facts.geneticsRows, tostring(hasMonitor == true),
        #facts.perDayRows, tostring(facts.salePrice))
    return facts
end

--- Build the animal-column payload for a cluster/animal.
---
--- Returns:
---   {
---     typeName             = string,      -- the name, else the breed
---     animalImageFilename  = string|nil,  -- nil -> frame hides image
---     pane                 = table,       -- RLAnimalPaneRows.build over getPaneFacts
---     diseaseRows          = table,       -- { {name, status}, ... } in the pane's sorted order
---   }
---
--- @param animal table|nil
--- @param husbandry table|nil
--- @param opts table|nil passed to getPaneFacts ({ isDealer = true } on the Buy tab)
--- @return table|nil display, nil if animal is nil
function RLAnimalInfoService.getAnimalDisplay(animal, husbandry, opts)
    if animal == nil then
        Log:trace("RLAnimalInfoService.getAnimalDisplay: nil animal")
        return nil
    end

    Log:debug("RLAnimalInfoService.getAnimalDisplay: farmId=%s uniqueId=%s animalType=%s",
        tostring(animal.farmId), tostring(animal.uniqueId), tostring(animal.animalTypeIndex))

    local animalSystem = getAnimalSystem()
    local subTypeIndex = nil
    if animal.getSubTypeIndex ~= nil then
        local ok, result = pcall(function() return animal:getSubTypeIndex() end)
        if ok then subTypeIndex = result end
    elseif animal.subTypeIndex ~= nil then
        subTypeIndex = animal.subTypeIndex
    end

    local subType
    if animalSystem ~= nil and subTypeIndex ~= nil and animalSystem.getSubTypeByIndex ~= nil then
        subType = animalSystem:getSubTypeByIndex(subTypeIndex)
    end

    local age = 0
    if animal.getAge ~= nil then
        local ok, result = pcall(function() return animal:getAge() end)
        if ok and type(result) == "number" then age = result end
    elseif type(animal.age) == "number" then
        age = animal.age
    end

    local visual
    if animalSystem ~= nil and subTypeIndex ~= nil and animalSystem.getVisualByAge ~= nil then
        visual = animalSystem:getVisualByAge(subTypeIndex, age, animal)
    end

    local animalImageFilename
    if visual ~= nil and visual.store ~= nil then
        animalImageFilename = visual.store.imageFilename
    else
        Log:trace("RLAnimalInfoService.getAnimalDisplay: no visual for subType=%s age=%d",
            tostring(subTypeIndex), age)
    end

    local typeName = ""
    if subType ~= nil and g_fillTypeManager ~= nil and g_fillTypeManager.getFillTypeTitleByIndex ~= nil then
        typeName = g_fillTypeManager:getFillTypeTitleByIndex(subType.fillTypeIndex) or ""
    end
    -- Animal custom name wins over species type name when present.
    if animal.getName ~= nil then
        local ok, customName = pcall(function() return animal:getName() end)
        if ok and customName ~= nil and customName ~= "" then typeName = customName end
    end

    local facts = RLAnimalInfoService.getPaneFacts(animal, husbandry, opts)
    local diseaseRows = {}
    for _, entry in ipairs(facts.diseaseRows) do
        diseaseRows[#diseaseRows + 1] = { name = entry.name, status = entry.statusText or g_i18n:getText(entry.statusKey) }
    end

    return {
        typeName             = typeName,
        animalImageFilename  = animalImageFilename,
        pane                 = RLAnimalPaneRows.build(facts),
        diseaseRows          = diseaseRows,
    }
end

-- =============================================================================
-- Farm balance
-- =============================================================================

--- Return the current player's farm id, or nil if no mission context exists.
--- @return number|nil farmId
function RLAnimalInfoService.getCurrentFarmId()
    if g_currentMission == nil or g_currentMission.getFarmId == nil then
        return nil
    end
    return g_currentMission:getFarmId()
end

--- Return the integer money balance for a farm, or nil if the farm is
--- missing (frame hides the money box on nil).
--- @param farmId number|nil
--- @return number|nil money
function RLAnimalInfoService.getFarmBalance(farmId)
    if farmId == nil or farmId == 0 then return nil end
    if g_farmManager == nil or g_farmManager.getFarmById == nil then return nil end

    local farm = g_farmManager:getFarmById(farmId)
    if farm == nil then
        Log:trace("RLAnimalInfoService.getFarmBalance: no farm for farmId=%s", tostring(farmId))
        return nil
    end

    Log:debug("RLAnimalInfoService.getFarmBalance: farmId=%s money=%s",
        tostring(farmId), tostring(farm.money))
    return farm.money
end

-- =============================================================================
-- Mutations
-- =============================================================================

--- Toggle monitor state, as the Info tab's Monitor button does.
--- @param animal table
--- @return boolean|nil active  New monitor.active, or nil if animal was nil
--- @return boolean|nil removed New monitor.removed
function RLAnimalInfoService.toggleMonitor(animal)
    if animal == nil then
        Log:trace("RLAnimalInfoService.toggleMonitor: nil animal, skipping")
        return nil, nil
    end

    local monitor = animal.monitor
    if monitor == nil then
        Log:trace("RLAnimalInfoService.toggleMonitor: nil monitor, skipping")
        return nil, nil
    end

    monitor.active = not monitor.active
    monitor.removed = not monitor.active

    if animal.updateVisualMonitor ~= nil then
        animal:updateVisualMonitor()
    end

    local owner = animal.clusterSystem and animal.clusterSystem.owner
    if owner ~= nil then
        AnimalMonitorEvent.sendEvent(owner, animal, monitor.active, monitor.removed)
    else
        Log:trace("RLAnimalInfoService.toggleMonitor: no clusterSystem.owner, event skipped")
    end

    Log:debug("RLAnimalInfoService.toggleMonitor: farmId=%s uniqueId=%s active=%s removed=%s",
        tostring(animal.farmId), tostring(animal.uniqueId),
        tostring(monitor.active), tostring(monitor.removed))
    return monitor.active, monitor.removed
end

--- Rename an animal (or clear its name).
--- Empty string is treated as nil (deletes the name).
--- @param animal table
--- @param newName string|nil
function RLAnimalInfoService.renameAnimal(animal, newName)
    if animal == nil then
        Log:trace("RLAnimalInfoService.renameAnimal: nil animal, skipping")
        return
    end

    local text = (newName ~= nil and newName ~= "") and newName or nil

    if text ~= nil or animal.name ~= nil then
        if text == nil then
            animal:addMessage("NAME_DELETED", { animal.name })
        elseif animal.name == nil then
            animal:addMessage("NAME_ADDED", { text })
        elseif animal.name ~= text then
            animal:addMessage("NAME_CHANGE", { animal.name, text })
        end
    end

    animal.name = text

    if animal.updateVisualRightEarTag ~= nil then
        animal:updateVisualRightEarTag()
    end

    local owner = animal.clusterSystem and animal.clusterSystem.owner
    if owner ~= nil then
        AnimalNameChangeEvent.sendEvent(owner, animal, text)
    else
        Log:trace("RLAnimalInfoService.renameAnimal: no clusterSystem.owner, event skipped")
    end

    Log:debug("RLAnimalInfoService.renameAnimal: farmId=%s uniqueId=%s name=%s",
        tostring(animal.farmId), tostring(animal.uniqueId), tostring(text))
end

--- Mark or unmark an animal, as the Info tab's Mark button does.
--- Pass key=nil, active=false to clear all marks (including Herdsman) -- by design.
--- @param animal table
--- @param key string|nil  Mark key ("PLAYER") or nil for clear-all
--- @param active boolean
function RLAnimalInfoService.markAnimal(animal, key, active)
    if animal == nil then
        Log:trace("RLAnimalInfoService.markAnimal: nil animal, skipping")
        return
    end

    animal:setMarked(key, active)

    local owner = animal.clusterSystem and animal.clusterSystem.owner
    if owner ~= nil then
        AnimalMarkEvent.sendEvent(owner, animal, key, active)
    else
        Log:trace("RLAnimalInfoService.markAnimal: no clusterSystem.owner, event skipped")
    end

    Log:debug("RLAnimalInfoService.markAnimal: farmId=%s uniqueId=%s key=%s active=%s",
        tostring(animal.farmId), tostring(animal.uniqueId), tostring(key), tostring(active))
end

--- Castrate an animal and send AnimalCastrateEvent when it belongs to a cluster system with an owner.
--- @param animal table|nil animal to castrate; nil is a no-op
--- @return nil
function RLAnimalInfoService.castrateAnimal(animal)
    if animal == nil then
        Log:trace("RLAnimalInfoService.castrateAnimal: nil animal, skipping")
        return
    end

    animal.isCastrated = true

    local owner = animal.clusterSystem and animal.clusterSystem.owner
    if owner ~= nil then
        AnimalCastrateEvent.sendEvent(owner, animal)
    else
        Log:trace("RLAnimalInfoService.castrateAnimal: no clusterSystem.owner, event skipped")
    end

    Log:debug("RLAnimalInfoService.castrateAnimal: farmId=%s uniqueId=%s",
        tostring(animal.farmId), tostring(animal.uniqueId))
end
