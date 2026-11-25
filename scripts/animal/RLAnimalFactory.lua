-- ============================================================================
-- RLAnimalFactory - builds one new animal the way the dealer generates stock.
--
-- The dealer (AnimalSystem:createNewSaleAnimal) and RealisticLivestockAPI both
-- call build. The caller picks the subtype; the factory picks the source
-- country and farm, takes or rolls the age, rolls parenthood and pregnancy,
-- draws and reshapes genetics, names, builds the animal, runs the genetic
-- disease pass and builds any unborn young. It stamps no sale and places the
-- animal nowhere. The random draws keep the dealer's order.
-- ============================================================================

local Log = RmLogging.getLogger("RLRM")

RLAnimalFactory = {}

--- Extra litter rolls a forced pregnancy takes when the first roll gives no young.
RLAnimalFactory.MAX_LITTER_REROLLS = 10

local warnedReshapeReturnedNil = false


--- Days in a calendar month, 1 when the month is unknown.
---@param month number
---@return number days
local function getDaysInMonth(month)
    local days = RLConstants.DAYS_PER_MONTH[month]
    if days == nil then
        Log:warning("RLAnimalFactory.build: no days defined for month %s, using 1", tostring(month))
        return 1
    end
    return days
end


--- Build one animal from a request.
---@param deps table `{ animalSystem, diseaseManager, nameSystem, environment }`
---@param request table `{ animalTypeIndex, subTypeIndex, age | ageRoll, presetIndex, name, isPregnant,
---       isCastrated, forcePregnancy }`; nil `isPregnant` and `name` are rolled
---@return table|nil animal the new animal, in no pen
---@return string|nil reason "noValidFarms", "noAge" or "noLitter"
---@return number|nil attempted countries tried, for "noValidFarms"
function RLAnimalFactory.build(deps, request)
    local animalSystem = deps.animalSystem
    local animalTypeIndex, subTypeIndex = request.animalTypeIndex, request.subTypeIndex
    local animalType = animalSystem:getTypeByIndex(animalTypeIndex)
    local subType = animalSystem:getSubTypeByIndex(subTypeIndex)

    local farmId, farmQuality, farmCountryIndex, lastAnimalId
    local attemptedCountryIndexes = {}

    while farmId == nil do

        if #attemptedCountryIndexes == #animalSystem.countries then
            Log:trace("RLAnimalFactory.build: no country keeps type %s (%d attempted)",
                tostring(animalType.name), #attemptedCountryIndexes)
            return nil, "noValidFarms", #attemptedCountryIndexes
        end

        local countryIndex
        local wasMapPick = false

        if #attemptedCountryIndexes == 0 and math.random() >= 0.12 then
            countryIndex = RealisticLivestock.getMapCountryIndex()
            wasMapPick = true
        else
            countryIndex = math.random(1, #animalSystem.countries)
            while table.find(attemptedCountryIndexes, countryIndex) ~= nil do
                countryIndex = math.random(1, #animalSystem.countries)
            end
        end

        table.insert(attemptedCountryIndexes, countryIndex)

        local country = animalSystem.countries[countryIndex]
        local validFarms = {}

        for i = 1, #country.farms do
            local farm = country.farms[i]
            if farm.ids[animalTypeIndex] ~= nil then table.insert(validFarms, i) end
        end

        if #validFarms == 0 then
            if wasMapPick then
                Log:debug("RLAnimalFactory.build: map/override country %d has no valid farms for animalTypeIndex=%d; cycling random countries", countryIndex, animalTypeIndex)
            end
            continue
        end

        local farmIndex = validFarms[math.random(1, #validFarms)]
        local farm = country.farms[farmIndex]

        farmId = farm.id
        farmQuality = farm.quality
        farmCountryIndex = countryIndex

        farm.ids[animalTypeIndex] = (farm.ids[animalTypeIndex] or 0) + 1
        lastAnimalId = farm.ids[animalTypeIndex]

    end

    local age = request.age
    if age == nil then
        age = request.ageRoll(subType, animalType)
        if age == nil then
            Log:trace("RLAnimalFactory.build: no age for subType=%s", tostring(subType.name))
            return nil, "noAge"
        end
    end

    local viableReproductionMonths = age - (subType.reproductionMinAgeMonth + subType.reproductionDurationMonth)
    local isParent, isPregnant, monthsSinceLastBirth = false, false, 12
    local animalGender = subType.gender

    if viableReproductionMonths >= 0 and math.random(0, 100) <= viableReproductionMonths then
        isParent = true
        monthsSinceLastBirth = math.random(0, viableReproductionMonths)
    end

    if type(request.isPregnant) == "boolean" then
        isPregnant = request.isPregnant
        Log:trace("RLAnimalFactory.build: pregnancy set by the caller to %s", tostring(isPregnant))
    elseif subType.supportsReproduction and animalGender == "female" and age - subType.reproductionMinAgeMonth >= 0 and math.random() >= 0.95 then
        isPregnant = true
        Log:debug("RLAnimalFactory.build: pregnant %s(%d) age=%d", subType.name or "?", subTypeIndex, age)
    end

    local uniqueId = RLAnimalUtil.generateUniqueId(farmId, lastAnimalId)

    -- Productivity is drawn only for the types that carry it.
    local traitKeys = (animalTypeIndex == AnimalType.COW or animalTypeIndex == AnimalType.SHEEP
        or animalTypeIndex == AnimalType.CHICKEN or animalTypeIndex == AnimalType.ALPACA)
        and RLGeneticsDraw.TRAITS_WITH_PRODUCTIVITY or RLGeneticsDraw.TRAITS_BASE

    local genetics = RLGeneticsDraw.draw(traitKeys)

    -- The reshape precedes the name draw, the stored-health roll and Animal.new: all read these
    -- genetics, and a non-standard preset draws from the shared random stream.
    local presetIndex = request.presetIndex
    local reshaped, wasOutlier = RLDealerQualityModel.reshapeGenetics(genetics, presetIndex)

    if reshaped ~= nil then
        genetics = reshaped
    elseif not warnedReshapeReturnedNil then
        warnedReshapeReturnedNil = true
        Log:warning("RLAnimalFactory.build: reshapeGenetics returned nil (preset=%s); keeping raw genetics",
            tostring(presetIndex))
    end

    local name = request.name
    if name == nil and math.random() >= 0.85 then name = deps.nameSystem:getRandomName(animalGender) end

    local storedHealth = math.clamp((math.random(650, 1000) / 10) * genetics.health, 0, 100)

    -- Level-guarded: the arguments would be built for every generated animal at every level.
    if Log.level >= RmLogging.LOG_LEVEL.DEBUG then
        Log:debug("RLAnimalFactory.build: reshaped genetics preset=%d(%s) outlier=%s met=%.3f qua=%.3f fer=%.3f hea=%.3f health=%.2f prd=%s",
            presetIndex, RLDealerQualityModel.getPreset(presetIndex).key, tostring(wasOutlier),
            genetics.metabolism, genetics.quality, genetics.fertility, genetics.health, storedHealth,
            genetics.productivity ~= nil and string.format("%.3f", genetics.productivity) or "-")
    end

    local animal = Animal.new({
        age = age,
        health = storedHealth,
        monthsSinceLastBirth = monthsSinceLastBirth,
        gender = animalGender,
        subTypeIndex = subTypeIndex,
        isParent = isParent,
        isPregnant = isPregnant,
        isLactating = RLAnimalTypeSupport.canLactate(animalType.name, subType.name, animalGender)
            and isParent and monthsSinceLastBirth < 10,
        isCastrated = request.isCastrated == true,
        name = name,
        genetics = genetics
    })

    animal.farmId = tostring(farmId)
    animal.uniqueId = uniqueId
    animal.birthday.country = farmCountryIndex

    Log:trace("RLAnimalFactory.build: uniqueId=%s subType=%s isParent=%s monthsSinceLastBirth=%s isLactating=%s",
        tostring(uniqueId), tostring(subType.name), tostring(isParent), tostring(monthsSinceLastBirth),
        tostring(animal.isLactating))

    local variations = animalSystem:getVisualByAge(subTypeIndex, age, animal).visualAnimal.variations
    local variationIndex = 1

    if #variations > 1 then variationIndex = math.random(1, #variations) end

    animal.variation = variationIndex

    local month, year = RLCalendar.getMonthAndYear(deps.environment)

    Log:trace("RLAnimalFactory.build: calendar month=%s year=%s (animalTypeIndex=%s)",
        tostring(month), tostring(year), tostring(animalTypeIndex))

    animal.diseases = {}

    deps.diseaseManager:setGeneticDiseasesForSaleAnimal(animal)

    if isPregnant then

        local childNum = animal:generateRandomOffspring()

        if childNum == 0 and request.forcePregnancy then
            for attempt = 1, RLAnimalFactory.MAX_LITTER_REROLLS do
                childNum = animal:generateRandomOffspring()
                Log:trace("RLAnimalFactory.build: forced litter re-roll %d -> %d", attempt, childNum)
                if childNum > 0 then break end
            end
            if childNum == 0 then
                Log:debug("RLAnimalFactory.build: no young after %d re-rolls for %s age=%d",
                    RLAnimalFactory.MAX_LITTER_REROLLS, tostring(subType.name), age)
                return nil, "noLitter"
            end
        end

        local children = {}

        Log:trace("RLAnimalFactory.build: generating %d offspring for %s(%d)",
            childNum, subType.name or "?", subTypeIndex)

        local minMetabolism, maxMetabolism = genetics.metabolism * 0.9, genetics.metabolism * 1.1
        local minMeat, maxMeat = genetics.quality * 0.9, genetics.quality * 1.1
        local minHealth, maxHealth = genetics.health * 0.9, genetics.health * 1.1
        local minFertility, maxFertility = genetics.fertility * 0.9, genetics.fertility * 1.1
        local minProductivity, maxProductivity

        if genetics.productivity ~= nil then minProductivity, maxProductivity = genetics.productivity * 0.9, genetics.productivity * 1.1 end

        local function getSubType(stIndex) return animalSystem:getSubTypeByIndex(stIndex) end

        for i = 1, childNum do

            local rolledGender = math.random() >= 0.5 and "male" or "female"
            local candidateIndex = subTypeIndex + (rolledGender == "male" and 1 or 0)

            -- The child's subtype always comes from the mother's type, and its gender from that subtype.
            local childSubTypeIndex, gender, reason = RLAnimalTypeSupport.resolveOffspringSubType(
                animalType.typeIndex, animalType.subTypes, getSubType, candidateIndex, subTypeIndex,
                subType.breed, rolledGender, math.random)

            if reason ~= "candidate" then
                Log:debug("RLAnimalFactory.build: child[%d] subtype %s: index %d -> %d, gender %s -> %s (type %s)",
                    i, reason, candidateIndex, childSubTypeIndex, rolledGender, gender, tostring(animalType.name))
            end

            local resolvedSubType = animalSystem:getSubTypeByIndex(childSubTypeIndex)
            local childBreed = resolvedSubType and resolvedSubType.breed or "?"
            local childSubTypeName = resolvedSubType and resolvedSubType.name or "?"
            Log:debug("RLAnimalFactory.build child[%d]: gender=%s, parent=%s(idx=%d) breed=%s -> child=%s(idx=%d) breed=%s",
                i, gender, subType.name, subTypeIndex, subType.breed or "?",
                childSubTypeName, childSubTypeIndex, childBreed)

            if childBreed ~= "?" and childBreed ~= (subType.breed or "") then
                Log:warning("Sale animal breed switch: parent=%s child got %s (idx=%d %s)",
                    subType.breed or "?", childBreed, childSubTypeIndex, childSubTypeName)
            end

            local child = Animal.new({
                age = -1, health = 100, gender = gender,
                subTypeIndex = childSubTypeIndex,
                motherId = animal:getIdentifiers()
            })

            local metabolism = math.random(minMetabolism * 100, maxMetabolism * 100) / 100
            local quality = math.random(minMeat * 100, maxMeat * 100) / 100
            local healthGenetics = math.random(minHealth * 100, maxHealth * 100) / 100
            local fertility = math.random(minFertility * 100, maxFertility * 100) / 100
            local productivity = nil

            if genetics.productivity ~= nil then productivity = math.clamp(math.random(minProductivity * 100, maxProductivity * 100) / 100, 0.25, 1.75) end

            child:setGenetics({
                ["metabolism"] = math.clamp(metabolism, 0.25, 1.75),
                ["quality"] = math.clamp(quality, 0.25, 1.75),
                ["health"] = math.clamp(healthGenetics, 0.25, 1.75),
                ["fertility"] = math.clamp(fertility, 0.25, 1.75),
                ["productivity"] = productivity
            })

            for _, disease in pairs(animal.diseases) do
                disease:affectReproduction(child)
            end

            table.insert(children, child)

        end

        local reproductionDuration = subType.reproductionDurationMonth

        if math.random() >= 0.99 then

            if math.random() >= 0.95 then
                reproductionDuration = reproductionDuration + (math.random() >= 0.75 and -2 or 2)
            else
                reproductionDuration = reproductionDuration + (math.random() >= 0.85 and -1 or 1)
            end

            reproductionDuration = math.clamp(reproductionDuration, 2, 12)
            Log:trace("RLAnimalFactory.build: varied pregnancy length %d (base %d)", reproductionDuration,
                subType.reproductionDurationMonth)

        end

        local expectedYear = year + math.floor(reproductionDuration / 12)
        local expectedMonth = month + (reproductionDuration % 12)

        while expectedMonth > 12 do
            expectedMonth = expectedMonth - 12
            expectedYear = expectedYear + 1
        end

        local expectedDay = math.random(1, getDaysInMonth(expectedMonth))

        if #children > 0 then

            animal.pregnancy = {
                ["duration"] = reproductionDuration,
                ["expected"] = {
                    ["day"] = expectedDay,
                    ["month"] = expectedMonth,
                    ["year"] = expectedYear
                },
                ["pregnancies"] = children
            }

        end

    end

    -- A pregnancy whose litter came out empty keeps no pregnant flag: isPregnant pairs with pregnancy data.
    if animal.isPregnant and (animal.pregnancy == nil or #animal.pregnancy.pregnancies == 0) then
        AnimalReproduction._clearOrphanedPregnancy(animal, "pregnancy-nil")
    end

    Log:trace("RLAnimalFactory.build: built type=%s subType=%s age=%d farmId=%s uniqueId=%s country=%s preset=%s",
        tostring(animalType.name), tostring(subType.name), age, tostring(animal.farmId), tostring(animal.uniqueId),
        tostring(farmCountryIndex), tostring(RLDealerQualityModel.getPreset(presetIndex).key))

    return animal
end


Log:debug("RLAnimalFactory loaded")
