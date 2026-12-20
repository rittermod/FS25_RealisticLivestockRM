--[[
    AnimalReproduction.lua
    Reproduction, fertility, and insemination logic extracted from Animal.lua.

    Provides helper functions for pregnancy creation, birth processing,
    fertility management, and insemination. Animal.lua retains one-liner
    delegates that route to this module.

    Sourced BEFORE RealisticLivestock_Animal.lua (same pattern as AnimalHorse).

    NOTE: Serialization (writeStream/readStream) and XML load/save remain
    in Animal.lua. Reproduction state fields are initialized in the constructor
    and serialized as part of the MP protocol.
]]

AnimalReproduction = {}

local Log = RmLogging.getLogger("RLRM")


-- =============================================================================
-- LOCAL HELPERS (not exposed on module table)
-- =============================================================================

--- Overflow sale order: lowest sale price first, so a full pen keeps its most valuable newborns.
--- @param a table Entry { index, sellPrice }
--- @param b table Entry { index, sellPrice }
--- @return boolean aFirst Whether a sorts before b
local function sortCheapestFirst(a, b)
    return a.sellPrice < b.sellPrice
end


--- Broadcast an insemination result for a pen animal; a detached animal has no pen to name.
--- @param animal table Animal instance
--- @param success boolean whether the insemination took
--- @return nil
local function broadcastInseminationResult(animal, success)
    if animal.clusterSystem == nil then
        Log:trace("resolveInsemination: animal=%s detached, no result broadcast (success=%s)",
            tostring(animal.uniqueId), tostring(success))
        return
    end
    g_server:broadcastEvent(AnimalInseminationResultEvent.new(animal.clusterSystem.owner, animal, success))
end


--- Resolve a pending insemination from stored semen and broadcast the result; always clears it.
--- @param animal table Animal instance
--- @param day number Current calendar day
--- @param month number Current month
--- @param year number Current year
local function resolveInsemination(animal, day, month, year)
    local insemination = animal.insemination

    if insemination == nil or g_server == nil then
        Log:trace("resolveInsemination: animal=%s nothing to resolve (insemination=%s, server=%s)",
            tostring(animal.uniqueId), tostring(insemination ~= nil), tostring(g_server ~= nil))
        animal.insemination = nil
        return
    end

    Log:trace("resolveInsemination: animal=%s insemination from %s/%s",
        animal.uniqueId or "?", tostring(insemination.farmId), tostring(insemination.uniqueId))

    local fertility = AnimalReproduction.getConceptionFertility(animal)
    local childNum = animal:generateRandomOffspring()

    if childNum > 0
        and math.random() >= (2 - fertility) * 0.25
        and math.random() <= insemination.success * (math.random(80, 120) / 100)
    then
        animal:addMessage("INSEMINATION_SUCCESS")
        broadcastInseminationResult(animal, true)

        animal:createPregnancy(childNum, month, year, {
            ["uniqueId"] = string.format("%s %s %s",
                RLConstants.AREA_CODES[insemination.country].code,
                insemination.farmId, insemination.uniqueId),
            ["metabolism"] = insemination.genetics.metabolism,
            ["quality"] = insemination.genetics.quality,
            ["health"] = insemination.genetics.health,
            ["fertility"] = insemination.genetics.fertility,
            ["productivity"] = insemination.genetics.productivity,
        }, day)

        Log:trace("  insemination success, pregnancy created (fertility=%s)", tostring(fertility))
    else
        animal:addMessage("INSEMINATION_FAIL")
        broadcastInseminationResult(animal, false)

        Log:trace("  insemination failed (childNum=%d, fertility=%s)", childNum, tostring(fertility))
    end

    animal.insemination = nil
end


--- Set a pregnancy's meter from its dates and give birth once due, or attempt natural conception.
--- @param animal table Animal instance
--- @param spec table|nil Husbandry spec (for getMaxNumOfAnimals, getNumOfAnimals); nil for a pool animal
--- @param day number Current calendar day
--- @param month number Current month
--- @param year number Current year
--- @param isSaleAnimal boolean Whether this is a sale animal
--- @param currentDayInPeriod number Today's day within the period
--- @param daysPerPeriod number Days per period
--- @return number children Count of offspring born
--- @return number deadAnimals 1 if parent died during birth, 0 otherwise
--- @return number childrenSold Count of offspring auto-sold (no space)
--- @return number childrenSoldAmount Total money from auto-sold offspring
local function advancePregnancy(animal, spec, day, month, year, isSaleAnimal, currentDayInPeriod, daysPerPeriod)
    local children = 0
    local deadAnimals = 0
    local childrenSold = 0
    local childrenSoldAmount = 0

    if not isSaleAnimal and animal.clusterSystem == nil then
        Log:trace("advancePregnancy: animal=%s detached, skipped", tostring(animal.uniqueId))
        return children, deadAnimals, childrenSold, childrenSoldAmount
    end

    -- A pregnant flag or a meter with no usable pregnancy data is cleared through the shared
    -- four-field helper; orphanReason names which subcondition fired.
    if (animal.reproduction > 0 or animal.isPregnant)
        and (animal.pregnancy == nil or animal.pregnancy.pregnancies == nil) then
        local orphanReason = (animal.pregnancy == nil) and "pregnancy-nil" or "pregnancies-nil"
        AnimalReproduction._clearOrphanedPregnancy(animal, orphanReason)
    end

    if animal.isPregnant then
        animal.reproduction = RLGestation.getProgress(animal.pregnancy, day, month, year)

        Log:trace("advancePregnancy: animal=%s pregnant, reproduction=%.2f (server=%s spec=%s)",
            tostring(animal.uniqueId), animal.reproduction, tostring(g_server ~= nil), tostring(spec ~= nil))

        if g_server ~= nil and animal.pregnancy ~= nil and spec ~= nil
            and RLGestation.isDue(animal.pregnancy.expected, day, month, year, currentDayInPeriod, daysPerPeriod)
        then
            -- Fill in missing impregnatedBy data (defensive)
            if animal.impregnatedBy == nil then
                animal.impregnatedBy = {
                    uniqueId = "-1",
                    metabolism = animal.genetics.metabolism,
                    quality = animal.genetics.quality,
                    health = animal.genetics.health,
                    fertility = animal.genetics.fertility,
                    productivity = animal.genetics.productivity or 1.0,
                }
            end

            if animal.impregnatedBy.uniqueId == nil then animal.impregnatedBy.uniqueId = "-1" end
            if animal.impregnatedBy.metabolism == nil then animal.impregnatedBy.metabolism = animal.genetics.metabolism end
            if animal.impregnatedBy.quality == nil then animal.impregnatedBy.quality = animal.genetics.quality end
            if animal.impregnatedBy.health == nil then animal.impregnatedBy.health = animal.genetics.health end
            if animal.impregnatedBy.fertility == nil then animal.impregnatedBy.fertility = animal.genetics.fertility end
            if animal.impregnatedBy.productivity == nil then
                animal.impregnatedBy.productivity = animal.genetics.productivity or 1.0
                Log:trace("advancePregnancy: backfilled impregnatedBy.productivity for animal %s (genetics.productivity was %s)",
                    animal.uniqueId or "?", tostring(animal.genetics.productivity))
            end

            animal.isPregnant = false

            local parentDied = false
            children, parentDied, childrenSold, childrenSoldAmount =
                animal:reproduce(spec, day, month, year, isSaleAnimal)

            animal.reproduction = 0

            if parentDied then deadAnimals = 1 end
            animal.impregnatedBy = nil
            animal.pregnancy = nil

            Log:trace("  birth complete: children=%d parentDied=%s sold=%d",
                children, tostring(parentDied), childrenSold)
        else
            Log:trace("advancePregnancy: animal=%s no birth today", tostring(animal.uniqueId))
        end

    elseif g_server ~= nil and not isSaleAnimal and animal:getCanReproduce() then
        -- Natural conception attempt
        local fertility = AnimalReproduction.getConceptionFertility(animal)
        local childNum = animal:generateRandomOffspring()

        Log:trace("advancePregnancy: animal=%s natural conception attempt fertility=%.2f childNum=%d",
            animal.uniqueId or "?", fertility, childNum)

        if math.random() >= (2 - fertility) * 0.5 and childNum > 0 then
            animal:createPregnancy(childNum, month, year, nil, day)
            Log:trace("  natural conception success")
        else
            Log:trace("  natural conception failed (roll missed or no offspring)")
        end
    else
        Log:trace("advancePregnancy: animal=%s not pregnant, no conception attempt", tostring(animal.uniqueId))
    end

    return children, deadAnimals, childrenSold, childrenSoldAmount
end


-- =============================================================================
-- PREGNANCY STATE CLEANUP
-- =============================================================================

--- Clear the four pregnancy-state fields on an animal that landed in the
--- orphaned state (a pregnant flag or a meter with no usable pregnancy data).
--- Mirrors the canonical post-birth clear at AnimalBirthEvent's parent-clear
--- block: pregnancy + impregnatedBy + isPregnant + reproduction reset together.
---
--- Restoring the invariant `isPregnant <=> pregnancy ~= nil` at the source
--- prevents the MP wire-side compound-bool guard
--- (streamWriteBool(streamId, animal.isPregnant and animal.pregnancy ~= nil))
--- from ever needing to defend against the orphaned state. Receiver and sender
--- agree on isPregnant because the orphaned window no longer exists.
---
--- Module-level on purpose: called from this file's local advancePregnancy
--- (one consumer in-file) AND from RLAnimalFactory.build (the
--- second consumer in another file). Both call sites delegate; no inline
--- four-field assignment remains anywhere in the codebase.
---
--- The orphanReason parameter is forwarded to the debug log untouched (the
--- helper does not re-evaluate which subcondition fired); callers compute it
--- from the cleanup-condition branch they took. Keeps the helper signature
--- minimal (animal, orphanReason) so unit tests stay simple.
--- @param animal table Animal instance with the four pregnancy-state fields
--- @param orphanReason string Triage tag for which subcondition fired
---   ("pregnancy-nil" | "pregnancies-nil" | call-site-specific variant)
function AnimalReproduction._clearOrphanedPregnancy(animal, orphanReason)
    local wasPregnant = animal.isPregnant
    local wasImpregnatedByPresent = animal.impregnatedBy ~= nil

    animal.pregnancy = nil
    animal.reproduction = 0
    animal.isPregnant = false
    animal.impregnatedBy = nil

    Log:debug("AnimalReproduction._clearOrphanedPregnancy: cleared orphaned pregnancy state for animal farmId=%s uniqueId=%s country=%s isPregnantWasTrue=%s orphanReason=%s impregnatedByPresent=%s",
        tostring(animal.farmId),
        tostring(animal.uniqueId),
        tostring(animal.birthday and animal.birthday.country),
        tostring(wasPregnant),
        tostring(orphanReason),
        tostring(wasImpregnatedByPresent))
end


-- =============================================================================
-- FERTILITY GETTERS/SETTERS (from Animal.lua)
-- =============================================================================

--- Get reproduction progress as a 0-1 factor.
--- @param animal table Animal instance
--- @return number factor Reproduction progress (0.0-1.0)
function AnimalReproduction.getReproductionFactor(animal)
    return animal.reproduction / 100
end

-- Read by the two (2 - fertility) conception rolls only. The offspring draw, the age curve, the
-- sterility gates and the sire keep the genetic value; a sick sire changes nothing.
--- The fertility a conception roll reads: the genetic value times the disease fertility multiplier.
--- @param animal table Animal instance (the female whose roll this is)
--- @return number fertility The genetic fertility, scaled while the animal holds a symptomatic record
function AnimalReproduction.getConceptionFertility(animal)
    local genetic = animal.genetics.fertility
    local multipliers, contributors = animal:getDiseaseMultipliers("conception")

    if multipliers == nil then return genetic end

    local fertility = genetic * multipliers.fertility

    if contributors > 0 then
        Log:trace("getConceptionFertility: animal=%s/%s genetic=%s disease fertility=%s -> %s (contributors=%s)",
            tostring(animal.farmId), tostring(animal.uniqueId), tostring(genetic),
            tostring(multipliers.fertility), tostring(fertility), tostring(contributors))
    end

    return fertility
end

--- Check if this animal's subtype supports reproduction.
--- @param animal table Animal instance
--- @return boolean supportsReproduction
function AnimalReproduction.getSupportsReproduction(animal)
    return animal:getSubType().supportsReproduction
end

--- Check if this animal can naturally reproduce.
--- Requires: female gender, not castrated, sufficient age, health above threshold,
--- male of compatible type in same pen, and past recovery period.
--- @param animal table Animal instance
--- @return boolean canReproduce
function AnimalReproduction.getCanReproduce(animal)
    if animal.gender ~= "female" then return false end

    if animal.isPregnant or animal.pregnancy ~= nil then return true end

    local subType = animal:getSubType()

    if not subType.supportsReproduction or animal.clusterSystem == nil then return false end

    local canReproduce = RealisticLivestock.hasMaleAnimalInPen(
        animal.clusterSystem.owner.spec_husbandryAnimals, animal.subType, animal)
        and (animal.monthsSinceLastBirth > 2 or not animal.isParent)

    if animal:getHealthFactor() >= subType.reproductionMinHealth then
        canReproduce = canReproduce and animal.age >= subType.reproductionMinAgeMonth
    else
        canReproduce = false
    end

    return canReproduce
end


--- Whether the animal is past breeding age: a hen past her laying end, else her type's fertility curve at 0.
--- @param animal table Animal instance
--- @param subType table the animal's subtype
--- @return boolean isPast false when the type has no fertility curve
local function isAnimalPastBreedingAge(animal, subType)
    local animalSystem = g_currentMission.animalSystem
    local animalType = animalSystem.types[animal.animalTypeIndex]
    if animalType == nil or animalType.fertility == nil then
        Log:trace("AnimalReproduction: no fertility curve for type %s, not past breeding age",
            tostring(animal.animalTypeIndex))
        return false
    end
    local valueData = RLValueData.get(subType, animalSystem)
    local layingEndMonth = valueData ~= nil and valueData.herd ~= nil and valueData.herd.layingEndMonth or nil
    return RLAnimalValue.isPastBreedingAge(animalType.fertility, animal.age, animal.gender ~= "male",
        subType.reproductionMinAgeMonth, layingEndMonth)
end


--- Why a female cannot breed now, or nil when nothing blocks her; the pane and the Animals page info rows share it.
--- @param animal table Animal instance (a female of a reproducing subtype)
--- @param inPen boolean true in a pen, where the no-male arm is evaluated
--- @param withLimit boolean|nil false skips building the limit text (the HUD shows the reason alone); nil means true
--- @return string|nil reasonKey an l10n key, nil when nothing blocks her
--- @return string|nil thresholdText the limit the reason names, nil when it names none
function AnimalReproduction.getBreedingBlockReason(animal, inPen, withLimit)
    withLimit = withLimit ~= false
    local subType = animal:getSubType()
    local reasonKey, thresholdText = nil, nil

    if animal:getIsInfertile() then
        reasonKey = "rl_ui_valueReason_INFERTILE"
    elseif isAnimalPastBreedingAge(animal, subType) then
        reasonKey = "rl_ui_valueReason_PAST_BREEDING_AGE"
    elseif animal.age < subType.reproductionMinAgeMonth then
        reasonKey = "rl_ui_tooYoung"
        if withLimit then thresholdText = g_i18n:formatNumMonth(subType.reproductionMinAgeMonth) end
    elseif animal.isParent and animal.monthsSinceLastBirth <= 2 then
        reasonKey = "rl_ui_recoveringLastBirth"
        if withLimit then thresholdText = g_i18n:formatNumMonth(3 - animal.monthsSinceLastBirth) end
    elseif inPen and not RealisticLivestock.hasMaleAnimalInPen(animal.clusterSystem, subType.name, animal)
        and animal.reproduction == 0 and not animal.isPregnant then
        reasonKey = "rl_ui_noMaleAnimal"
    elseif animal:getHealthFactor() < subType.reproductionMinHealth then
        reasonKey = "rl_ui_unhealthy"
        if withLimit then thresholdText = string.format("%d %%", math.floor(subType.reproductionMinHealth * 100 + 0.5)) end
    end

    if Log.level >= RmLogging.LOG_LEVEL.TRACE then
        Log:trace("AnimalReproduction.getBreedingBlockReason: farmId=%s uniqueId=%s inPen=%s -> %s (%s)",
            tostring(animal.farmId), tostring(animal.uniqueId), tostring(inPen), tostring(reasonKey),
            tostring(thresholdText))
    end
    return reasonKey, thresholdText
end

--- The breeding state of a female for the look-at box: pregnant first, then inseminated, then the reason she cannot breed, else nil.
--- @param animal table Animal instance (a female of a reproducing subtype)
--- @param inPen boolean true in a pen, where the no-male arm is evaluated
--- @return string|nil statusKey an l10n key, nil when she can breed
function AnimalReproduction.getBreedingStatus(animal, inPen)
    if animal.isPregnant then
        return "rl_ui_pregnant"
    end

    if animal.insemination ~= nil then
        return "rl_ui_inseminated"
    end

    local reasonKey = AnimalReproduction.getBreedingBlockReason(animal, inPen, false)
    return reasonKey
end


--- The oldest age at which an intact male still sires: the bridge's value for his subtype, else his type's limit.
--- @param animal table Animal instance (a male)
--- @param subType table the animal's subtype
--- @return number maxAge age in months
local function getSireMaxAge(animal, subType)
    local typeIndex = animal.animalTypeIndex
    local maxAge = RLMapBridge.getMaxFertilityAge(subType.name)
        or (typeIndex == AnimalType.COW and 132)
        or (typeIndex == AnimalType.SHEEP and 72)
        or (typeIndex == AnimalType.HORSE and 300)
        or (typeIndex == AnimalType.CHICKEN and 72)
        or (typeIndex == AnimalType.PIG and 48)
        or 120
    Log:trace("AnimalReproduction: sire max age %s for %s", tostring(maxAge), tostring(subType.name))
    return maxAge
end


--- Why an intact male cannot sire now, or nil when he is ready; animal-local, so no pen or female is read.
--- @param animal table Animal instance (an intact male)
--- @return string|nil reasonKey an l10n key, nil when he is ready
--- @return string|nil thresholdText the limit the reason names, nil when it names none
function AnimalReproduction.getSiringBlockReason(animal)
    local subType = animal:getSubType()
    local reasonKey, thresholdText = nil, nil

    if animal:getIsInfertile() then
        reasonKey = "rl_ui_valueReason_INFERTILE"
    elseif animal.age < subType.reproductionMinAgeMonth then
        reasonKey = "rl_ui_tooYoung"
        thresholdText = g_i18n:formatNumMonth(subType.reproductionMinAgeMonth)
    elseif animal.age >= getSireMaxAge(animal, subType) then
        reasonKey = "rl_ui_valueReason_PAST_BREEDING_AGE"
    end

    Log:trace("AnimalReproduction.getSiringBlockReason: farmId=%s uniqueId=%s -> %s (%s)", tostring(animal.farmId),
        tostring(animal.uniqueId), tostring(reasonKey), tostring(thresholdText))
    return reasonKey, thresholdText
end


-- =============================================================================
-- CORE REPRODUCTION METHODS (from Animal.lua)
-- =============================================================================

--- Create a pregnancy for an animal with the given number of offspring.
--- Selects a father from eligible males in pen (or uses defaults if father provided).
--- Creates child Animal objects with inherited genetics via BreedingMath.
--- Broadcasts AnimalPregnancyEvent to clients.
--- ASSUMES: called server-side (broadcasts events via g_server)
--- @param animal table Animal instance (female)
--- @param childNum number Number of offspring to create
--- @param month number Current month (1-12)
--- @param year number Current year
--- @param father table|nil Optional father data {uniqueId, metabolism, quality, health, fertility, productivity}.
---   The productivity field is coalesced to 1.0 at the impregnatedBy-assignment boundary regardless
---   of caller, covering both the eligible-father selection branch (where the selected pig/horse male
---   has genetics.productivity == nil) and resolveInsemination's explicit-father path (where AI-straw
---   semen for pigs/horses has insemination.genetics.productivity == nil) uniformly.
--- @param day number|nil Conception day; the due date is that day, the pregnancy's length on. Nil draws a random day.
function AnimalReproduction.createPregnancy(animal, childNum, month, year, father, day)

    local fertility = animal.genetics.fertility

    animal.isPregnant = true

    local fatherSubTypeIndex

    if father == nil then

        father = {
            uniqueId = "-1",
            metabolism = 1.0,
            quality = 1.0,
            health = 1.0,
            fertility = 1.0,
            productivity = 1.0,
        }

        local eligibleFathers = {}

        -- Collect all eligible fathers
        for _, otherAnimal in pairs(animal.clusterSystem:getAnimals()) do

            if otherAnimal.gender ~= "male" or otherAnimal.isCastrated or otherAnimal.genetics.fertility <= 0 or otherAnimal:getIdentifiers() == animal.fatherId then continue end

            if otherAnimal.subType == "BULL_WATERBUFFALO" and animal.subType ~= "COW_WATERBUFFALO" then continue end
            if otherAnimal.subType == "RAM_GOAT" and animal.subType ~= "GOAT" then continue end
            if animal.subType == "COW_WATERBUFFALO" and otherAnimal.subType ~= "BULL_WATERBUFFALO" then continue end
            if animal.subType == "GOAT" and otherAnimal.subType ~= "RAM_GOAT" then continue end

            -- Bridge breeding compatibility check
            if RLMapBridge.isBreedingCompatible(otherAnimal.subType, animal.subType) == false then
                Log:debug("createPregnancy: Bridge says '%s' incompatible with '%s', skipping father",
                    otherAnimal.subType, animal.subType)
                continue
            end

            local animalType = otherAnimal.animalTypeIndex

            local animalSubType = otherAnimal:getSubType()
            local bridgeMaxAge = RLMapBridge.getMaxFertilityAge(otherAnimal.subType)
            local maxFertilityMonth = bridgeMaxAge
                or (animalType == AnimalType.COW and 132)
                or (animalType == AnimalType.SHEEP and 72)
                or (animalType == AnimalType.HORSE and 300)
                or (animalType == AnimalType.CHICKEN and 72)
                or (animalType == AnimalType.PIG and 48)
                or 120

            -- Rooster siring is an absolute 72-month cap; the fertility multiplier
            -- must not lift a high-fertility rooster past it.
            if animalType ~= AnimalType.CHICKEN then
                maxFertilityMonth = maxFertilityMonth * otherAnimal.genetics.fertility
            end

            if animalSubType.reproductionMinAgeMonth ~= nil
                and otherAnimal:getAge() >= animalSubType.reproductionMinAgeMonth
                and otherAnimal:getAge() < maxFertilityMonth
            then
                table.insert(eligibleFathers, otherAnimal)
            end

        end

        -- Random selection from eligible fathers
        if #eligibleFathers > 0 then
            local selectedFather = eligibleFathers[math.random(1, #eligibleFathers)]

            fatherSubTypeIndex = selectedFather.subTypeIndex

            father.uniqueId = selectedFather:getIdentifiers()
            father.metabolism = selectedFather.genetics.metabolism
            father.quality = selectedFather.genetics.quality
            father.health = selectedFather.genetics.health
            father.fertility = selectedFather.genetics.fertility
            father.productivity = selectedFather.genetics.productivity
            father.animal = selectedFather

            Log:trace("createPregnancy: selected father %s (subType=%s) genetics m=%s q=%s h=%s f=%s p=%s",
                father.uniqueId, selectedFather.subType or "?",
                tostring(father.metabolism), tostring(father.quality), tostring(father.health),
                tostring(father.fertility), tostring(father.productivity))
        else
            Log:trace("createPregnancy: no eligible father found, using defaults")
        end

    end

    -- Coalesce productivity to 1.0 for paternal-snapshot field. genetics.productivity
    -- is nil for PIG and HORSE; without this both eligible-father selection and
    -- resolveInsemination's explicit-father path would assign nil here, crashing
    -- AnimalPregnancyEvent:writeStream's streamWriteFloat32 call.
    father.productivity = father.productivity or 1.0

    animal.impregnatedBy = father
    animal.reproduction = 0

    local genetics = animal.genetics

    local mDiseases, fDiseases = animal.diseases, father.animal ~= nil and father.animal.diseases or {}

    local diseases = {}

    for _, disease in pairs(mDiseases) do table.insert(diseases, { ["parent"] = father.animal, ["disease"] = disease }) end

    for _, disease in pairs(fDiseases) do

        local hasDisease = false

        for _, mDisease in pairs(mDiseases) do
            if mDisease.title == disease.title then
                hasDisease = true
                break
            end
        end

        if not hasDisease then table.insert(diseases, { ["parent"] = animal, ["disease"] = disease }) end

    end


    local children = {}
    local hasMale, hasFemale = false, false

    local animalSystem = g_currentMission.animalSystem
    local animalTypeObj = animalSystem:getTypeByIndex(animal.animalTypeIndex)
    local typeSubTypes = animalTypeObj ~= nil and animalTypeObj.subTypes or nil
    local function getSubType(stIndex) return animalSystem:getSubTypeByIndex(stIndex) end


    for i = 1, childNum do


        local rolledGender = math.random() >= 0.5 and "male" or "female"
        local candidateIndex

        if fatherSubTypeIndex ~= nil and math.random() >= 0.5 then

            candidateIndex = fatherSubTypeIndex + (rolledGender == "male" and 0 or -1)

        else

            candidateIndex = animal.subTypeIndex + (rolledGender == "male" and 1 or 0)

        end

        -- The child's subtype always comes from the mother's type, and its gender from that subtype.
        local subTypeIndex, gender, reason = RLAnimalTypeSupport.resolveOffspringSubType(
            animal.animalTypeIndex, typeSubTypes, getSubType, candidateIndex, animal.subTypeIndex,
            animal.breed, rolledGender, math.random)

        Log:debug("createPregnancy: offspring subtype %s: index %d -> %d, gender %s -> %s (type=%s)",
            reason, candidateIndex, subTypeIndex, rolledGender, gender,
            animalTypeObj ~= nil and tostring(animalTypeObj.name) or "?")

        local resolvedSubType = animalSystem:getSubTypeByIndex(subTypeIndex)
        local childBreed = resolvedSubType and resolvedSubType.breed or "?"
        local childSubTypeName = resolvedSubType and resolvedSubType.name or "?"
        local fatherBreed = father.animal and father.animal.breed or "?"
        local fatherSubTypeName = father.animal and father.animal.subType or "?"
        local fatherIdx = fatherSubTypeIndex or -1

        Log:debug("createPregnancy child[%d]: gender=%s, mother=%s(idx=%d) breed=%s, father=%s(idx=%d) breed=%s -> child=%s(idx=%d) breed=%s",
            i, gender,
            animal.subType, animal.subTypeIndex, animal.breed or "?",
            fatherSubTypeName, fatherIdx, fatherBreed,
            childSubTypeName, subTypeIndex, childBreed)

        -- Breed switch detection: warn if child breed differs from BOTH parents
        if childBreed ~= "?" and childBreed ~= (animal.breed or "") and childBreed ~= fatherBreed then
            Log:warning("Breed switch in offspring: mother=%s father=%s child got %s (idx=%d %s)",
                animal.breed or "?", fatherBreed, childBreed, subTypeIndex, childSubTypeName)
        end

        local child = Animal.new({
            age = -1, health = 100, gender = gender,
            subTypeIndex = subTypeIndex,
            motherId = animal:getIdentifiers(),
            fatherId = father.uniqueId,
        })

        -- Use BreedingMath for Gaussian genetic inheritance (allows offspring to exceed parent ranges)
        local metabolism = BreedingMath.breedOffspring(genetics.metabolism, father.metabolism, { sd = BreedingMath.SD_CONST })
        local quality = BreedingMath.breedOffspring(genetics.quality, father.quality, { sd = BreedingMath.SD_CONST })
        local healthGenetics = BreedingMath.breedOffspring(genetics.health, father.health, { sd = BreedingMath.SD_CONST })

        local childFertility = 0

        if math.random() > 0.001 then
            childFertility = BreedingMath.breedOffspring(genetics.fertility, father.fertility, { sd = BreedingMath.SD_CONST })
        end

        local productivity = nil

        if genetics.productivity ~= nil then
            productivity = BreedingMath.breedOffspring(genetics.productivity, father.productivity or 1, { sd = BreedingMath.SD_CONST })
        end


        child:setGenetics({
            ["metabolism"] = metabolism,
            ["quality"] = quality,
            ["health"] = healthGenetics,
            ["fertility"] = childFertility,
            ["productivity"] = productivity,
        })


        for _, disease in pairs(diseases) do

            disease.disease:affectReproduction(child, disease.parent)

        end


        table.insert(children, child)

        if gender == "male" then
            hasMale = true
        else
            hasFemale = true
        end

    end

    -- Freemartin condition: when a cow has mixed-gender twins, female calves
    -- have 97% chance of fertility=0 (biological detail)
    if animal.animalTypeIndex == AnimalType.COW and hasMale and hasFemale then

        for _, child in pairs(children) do

            if child.gender == "female" and math.random() >= 0.03 then
                child.genetics.fertility = 0
                Log:debug("createPregnancy: Freemartin condition applied to child %s (gender=%s, fertility set to 0)", child.uniqueId or "?", child.gender)
            end

        end

    end


    local reproductionDuration = animal:getSubType().reproductionDurationMonth

    if math.random() >= 0.99 then

        if math.random() >= 0.95 then
            reproductionDuration = reproductionDuration + (math.random() >= 0.75 and -2 or 2)
        else
            reproductionDuration = reproductionDuration + (math.random() >= 0.85 and -1 or 1)
        end

        reproductionDuration = math.clamp(reproductionDuration, 2, 12)

    end

    local expectedDay, expectedMonth, expectedYear

    if day ~= nil then
        expectedDay, expectedMonth, expectedYear = RLGestation.getDueDate(day, month, year, reproductionDuration)
        Log:trace("createPregnancy: animal=%s due date from conception day %s", tostring(animal.uniqueId),
            tostring(day))
    else
        expectedYear = year + math.floor(reproductionDuration / 12)
        expectedMonth = month + (reproductionDuration % 12)

        while expectedMonth > 12 do
            expectedMonth = expectedMonth - 12
            expectedYear = expectedYear + 1
        end

        expectedDay = math.random(1, RLConstants.DAYS_PER_MONTH[expectedMonth])
        Log:trace("createPregnancy: animal=%s no conception day, due day drawn", tostring(animal.uniqueId))
    end


    animal.pregnancy = {
        ["duration"] = reproductionDuration,
        ["expected"] = {
            ["day"] = expectedDay,
            ["month"] = expectedMonth,
            ["year"] = expectedYear,
        },
        ["pregnancies"] = children,
    }

    Log:trace("createPregnancy: animal=%s children=%d expected=%d/%d/%d duration=%d",
        animal.uniqueId or "?", childNum, expectedDay, expectedMonth, expectedYear, reproductionDuration)

    g_server:broadcastEvent(AnimalPregnancyEvent.new(
        animal.clusterSystem ~= nil and animal.clusterSystem.owner or nil, animal))

end


--- Generate random offspring count based on animal's fertility and type pregnancy data.
--- @param animal table Animal instance
--- @return number count Number of offspring (0 if fertility check fails)
function AnimalReproduction.generateRandomOffspring(animal)

    local animalSystem = g_currentMission.animalSystem
    local animalType = animalSystem:getTypeByIndex(animal.animalTypeIndex)

    local fertility = animal.genetics.fertility

    local fertilityValue = fertility * (animalType.fertility:get(animal.age) / 100)

    if math.random() >= fertilityValue then return 0 end

    local factor = 0.75 + fertility / 4

    if math.random() >= 0.25 then return animalType.pregnancy.average end

    local amount = animalType.pregnancy.get(math.random() * factor)

    return amount

end


--- Server-side birth: mortality, free slots, auto-sale, farm stats, parent death, the dam's maternal protection.
--- @param animal table Animal instance (mother)
--- @param spec table Husbandry spec (for getMaxNumOfAnimals, getNumOfAnimals, getOwnerFarmId)
--- @param day number Current day
--- @param month number Current month
--- @param year number Current year
--- @param isSaleAnimal boolean Whether this is a sale animal
--- @return number childNum Count of surviving offspring added to pen
--- @return boolean parentDied Whether the parent died during birth
--- @return number animalsToSell Count of offspring auto-sold
--- @return number totalAnimalPrice Total money from auto-sold offspring
function AnimalReproduction.reproduce(animal, spec, day, month, year, isSaleAnimal)

    if animal.pregnancy == nil or animal.pregnancy.pregnancies == nil then return 0, false, 0, 0 end

    local pregnancies = animal.pregnancy.pregnancies

    -- Sample the cluster-system pending queues so successive mothers in the
    -- same onDayChanged tick see each other's already-queued newborns.
    -- Without this, every mother reads the same pre-loop getNumOfAnimals()
    -- snapshot and the pen overflows past maxNumAnimals.
    local pendingAdds, pendingRemoves, pendingDelta = 0, 0, 0
    if not isSaleAnimal and animal.clusterSystem ~= nil
        and type(animal.clusterSystem.getPendingDelta) == "function" then
        pendingAdds, pendingRemoves, pendingDelta = animal.clusterSystem:getPendingDelta()
    end

    -- Capacity comes from the getter, not the field: a capacity mod may override only getMaxNumOfAnimals.
    local maxNumAnimals = (not isSaleAnimal) and spec:getMaxNumOfAnimals() or nil
    local freeSlots = isSaleAnimal and 100
        or (maxNumAnimals - (spec:getNumOfAnimals() + pendingDelta))
    local childNum = #pregnancies
    local animalsToSell = 0
    local subType = animal:getSubType()
    local animalType = animal:getAnimalTypeIndex()
    local parentDied = false

    if not isSaleAnimal then
        Log:trace("reproduce freeSlots: maxNum=%s (field=%s) numOf=%d pendingDelta=%d -> freeSlots=%d",
            tostring(maxNumAnimals), tostring(spec.maxNumAnimals), spec:getNumOfAnimals(), pendingDelta, freeSlots)
    end
    Log:trace("reproduce: animal=%s childNum=%d freeSlots=%d isSaleAnimal=%s",
        animal.uniqueId or "?", childNum, freeSlots, tostring(isSaleAnimal))

    if pendingDelta ~= 0 then
        local motherKey = RLAnimalUtil.toKey(
            animal.farmId or "?",
            animal.uniqueId or "?",
            (animal.birthday and animal.birthday.country) or "?")
        Log:debug("reproduce: pending-delta path active: motherKey=%s delta=%d",
            motherKey, pendingDelta)
    end

    -- Rate-gated overcap WARNING (once per pen per day-change). Legacy saves
    -- can enter the day-change already past maxNumAnimals; the clamp below
    -- prevents further childNum corruption. Gate is cleared at the start of
    -- PlaceableHusbandryAnimals:onDayChanged (spec.rlOvercapWarnedThisTick).
    if not isSaleAnimal
        and spec:getNumOfAnimals() > maxNumAnimals
        and spec.rlOvercapWarnedThisTick ~= true then
        spec.rlOvercapWarnedThisTick = true
        local penName = (animal.clusterSystem ~= nil
            and animal.clusterSystem.owner ~= nil
            and type(animal.clusterSystem.owner.getName) == "function")
            and animal.clusterSystem.owner:getName() or "?"
        local motherKey = RLAnimalUtil.toKey(
            animal.farmId or "?",
            animal.uniqueId or "?",
            (animal.birthday and animal.birthday.country) or "?")
        Log:warning("reproduce: pen %s entered day-change overcap (numOf=%d > max=%s) mother=%s; preventing further overflow",
            tostring(penName), spec:getNumOfAnimals(), tostring(maxNumAnimals),
            tostring(motherKey))
    end

    if freeSlots - childNum < 0 then
        animalsToSell = childNum - freeSlots
    end

    -- Clamp animalsToSell to [0, litterSize] so a negative freeSlots from a
    -- legacy-overshoot save cannot drive childNum negative (root cause for
    -- the negative accumulator symptom).
    local clampedSell = math.max(0, math.min(animalsToSell, #pregnancies))
    if clampedSell ~= animalsToSell then
        Log:debug("reproduce: animalsToSell clamped from %d to %d (litterSize=%d)",
            animalsToSell, clampedSell, #pregnancies)
    end
    animalsToSell = clampedSell

    animal.monthsSinceLastBirth = 0

    if childNum > 0 then
        animal.isParent = true
        if animalType == AnimalType.COW or animal.subType == "GOAT" then animal.isLactating = true end
    end

    childNum = childNum - animalsToSell


    local fatherFull

    if not isSaleAnimal and animal.impregnatedBy ~= nil and animal.impregnatedBy.uniqueId ~= nil and animal.impregnatedBy.uniqueId ~= "-1" then

        local placeables = g_currentMission.placeableSystem.placeables
        local motherTypeIndex = animal.animalTypeIndex
        local crossSpeciesSkips = 0

        for _, placeable in ipairs(placeables) do

            if placeable.spec_husbandryAnimals == nil and placeable.spec_livestockTrailer == nil then continue end

            local clusterSystem = nil

            if placeable.spec_husbandryAnimals ~= nil then
                clusterSystem = placeable.spec_husbandryAnimals.clusterSystem
            elseif placeable.spec_livestockTrailer ~= nil then
                clusterSystem = placeable.spec_livestockTrailer.clusterSystem
            end

            if clusterSystem == nil then continue end

            local animals = clusterSystem:getAnimals()
            for _, otherAnimal in ipairs(animals) do
                -- Identity guard: identifiers are not species-unique because
                -- FarmStats keeps per-species id counters, so the Nth sheep and the Nth
                -- chicken on the same farm can share the (country,farmId,uniqueId) triple.
                -- Skip cross-species matches before the identifier compare so the wrong
                -- species cannot be selected as fatherFull and absorb childInfo via the
                -- table.insert below.
                if otherAnimal.animalTypeIndex ~= motherTypeIndex then
                    if otherAnimal:getIdentifiers() == animal.impregnatedBy.uniqueId then
                        crossSpeciesSkips = crossSpeciesSkips + 1
                        Log:debug("reproduce: fatherFull lookup skipped cross-species collision (motherType=%s otherType=%s identifiers=%s)",
                            tostring(motherTypeIndex), tostring(otherAnimal.animalTypeIndex), tostring(animal.impregnatedBy.uniqueId))
                    end
                    continue
                end

                if otherAnimal:getIdentifiers() ~= animal.impregnatedBy.uniqueId then continue end

                fatherFull = otherAnimal
                break
            end

            if fatherFull ~= nil then break end

        end

        Log:trace("reproduce: fatherFull lookup result motherType=%s impregnatedBy=%s found=%s crossSpeciesSkips=%d",
            tostring(motherTypeIndex), tostring(animal.impregnatedBy.uniqueId),
            tostring(fatherFull ~= nil), crossSpeciesSkips)

    end

    if fatherFull ~= nil then fatherFull.isParent = true end


    local sellPrices = {}
    local childrenToRemove = {}
    local deadChildrenCount = 0
    local birthday = animal.pregnancy.expected
    local country = isSaleAnimal and animal.birthday.country or RealisticLivestock.getMapCountryIndex()


    for i, child in pairs(pregnancies) do

        local genetics = child.genetics
        local weightChance = math.random() * genetics.metabolism
        local childSubType = child:getSubType()
        local minWeight = childSubType.minWeight
        local weight = RLWeightCurve.weightAt(childSubType, child.targetWeight, 0, genetics.metabolism,
            child.isCastrated)

        if weightChance < 0.05 then
            weight = weight * (math.random(70, 90) / 100)
        elseif weightChance <= 0.95 then
            weight = weight * (math.random(90, 110) / 100)
        else
            weight = weight * (math.random(110, 130) / 100)
        end

        Log:trace("  child %d birth weight %s (birth weight %s, chance %s)", i, tostring(weight), tostring(minWeight),
            tostring(weightChance))

        if animal.deathEnabled and math.random() >= genetics.health * (weight / minWeight) * 1.15 then

            -- A stillborn newborn frees the place a pending auto-sale would have taken; only with no sale
            -- left does it lower the kept count, so each stillbirth is counted once.
            if animalsToSell > 0 then
                animalsToSell = animalsToSell - 1
            else
                childNum = childNum - 1
            end

            table.insert(childrenToRemove, i)
            deadChildrenCount = deadChildrenCount + 1

            child.isDead = true

            Log:trace("  child %d died at birth (weight=%.1f minWeight=%.1f) -> kept=%d toSell=%d",
                i, weight, minWeight, childNum, animalsToSell)

            continue

        end

        child.weight = weight
        child.age = 0

        child:setBirthday({["day"] = day, ["month"] = month, ["year"] = year, ["country"] = country, ["lastAgeMonth"] = month})

        if not isSaleAnimal then
            child:setClusterSystem(animal.clusterSystem)
            child:setUniqueId()
        else
            child:setUniqueId(animal.farmId)
        end

        local childInfo = {
            farmId = child.farmId,
            uniqueId = child.uniqueId,
        }

        table.insert(animal.children, childInfo)
        if fatherFull ~= nil then table.insert(fatherFull.children, childInfo) end


        table.insert(sellPrices, {
            ["index"] = i,
            ["sellPrice"] = child:getSellPrice(),
        })

    end

    if deadChildrenCount > 0 and math.random() >= 0.35 + animal.genetics.health * 1.25 then parentDied = true end


    table.sort(sellPrices, sortCheapestFirst)

    local totalAnimalPrice = 0


    for i = 1, animalsToSell do

        local childToSell = sellPrices[i]

        if childToSell == nil or pregnancies[childToSell.index] == nil then break end

        table.insert(childrenToRemove, childToSell.index)
        totalAnimalPrice = totalAnimalPrice + childToSell.sellPrice

        local soldChild = pregnancies[childToSell.index]
        Log:debug("reproduce: overflow sold newborn mother=%s/%s/%s child=%s/%s/%s price=%s (%d of %d)",
            tostring(animal.farmId), tostring(animal.uniqueId),
            tostring(animal.birthday and animal.birthday.country), tostring(soldChild.farmId),
            tostring(soldChild.uniqueId), tostring(soldChild.birthday and soldChild.birthday.country),
            tostring(childToSell.sellPrice), i, animalsToSell)

    end

    table.sort(childrenToRemove)

    for i = #childrenToRemove, 1, -1 do

        table.remove(pregnancies, childrenToRemove[i])

    end

    -- Its own containment: a raise here costs the maternal records, never the litter queued below.
    if g_diseaseManager ~= nil and g_diseaseManager.diseasesEnabled == true then
        local created = RmSafeUtils.safeAnimalCall(animal, "AnimalReproduction.passMaternal", function()
            return RLDiseaseVaccination.passMaternal(animal, pregnancies)
        end, { 0 })

        if created > 0 then
            Log:debug("reproduce: maternal protection mother=%s farmId=%s created=%d isSaleAnimal=%s",
                tostring(animal.uniqueId), tostring(animal.farmId), created, tostring(isSaleAnimal))
        end
    else
        Log:trace("reproduce: maternal protection skipped, diseases off (mother=%s farmId=%s)",
            tostring(animal.uniqueId), tostring(animal.farmId))
    end

    local animalSystem = g_currentMission.animalSystem
    local clusterSystem = animal.clusterSystem
    local clusterChildren = 0

    local ok, err = pcall(function()
        for _, child in pairs(pregnancies) do
            if isSaleAnimal then
                animalSystem:addExistingSaleAnimal(child)
            else
                clusterSystem:addPendingAddCluster(child)
                clusterChildren = clusterChildren + 1
            end
        end
    end)

    -- Birth queueing is unconditional. The per-pen tail flush in
    -- PlaceableHusbandryAnimals:onDayChanged commits the queue once per
    -- day-change, so HUSBANDRY_ANIMALS_CHANGED listeners see one batched
    -- update per pen instead of one per pregnant mother.
    if not ok then
        Log:error("AnimalReproduction: birth queue failed mother=%s farmId=%s queue=%s",
            tostring(animal.uniqueId), tostring(animal.farmId), tostring(err))
    end

    if clusterChildren > 0 then
        Log:trace("AnimalReproduction: birth queued mother=%s farmId=%s clusterChildren=%d totalPregnancies=%d (flush deferred to onDayChanged tail)",
            tostring(animal.uniqueId), tostring(animal.farmId),
            clusterChildren, #pregnancies)
    end

    Log:debug("AnimalReproduction: birth batch queued mother=%s farmId=%s clusterChildren=%d totalPregnancies=%d isSaleAnimal=%s",
        tostring(animal.uniqueId), tostring(animal.farmId),
        clusterChildren, #pregnancies, tostring(isSaleAnimal))

    -- Build scannable birth summary line
    local fatherId = animal.impregnatedBy and animal.impregnatedBy.uniqueId or "?"
    local fatherSubType = fatherFull and fatherFull.subType or "?"
    local fatherIdx = fatherFull and fatherFull.subTypeIndex or -1
    local fatherBreedName = fatherFull and fatherFull.breed or "?"

    local childSummary = {}
    for _, child in pairs(pregnancies) do
        local genderChar = child.gender == "male" and "M" or "F"
        table.insert(childSummary, string.format("%s(%s idx=%d/%s %s)",
            child.uniqueId or "?", child.subType or "?", child.subTypeIndex or -1,
            child.breed or "?", genderChar))
    end

    Log:info("BIRTH: mother=%s(%s idx=%d/%s) father=%s(%s idx=%d/%s) -> %d children [%s]",
        animal.uniqueId or "?", animal.subType, animal.subTypeIndex, animal.breed or "?",
        fatherId, fatherSubType, fatherIdx, fatherBreedName,
        #pregnancies, table.concat(childSummary, ", "))

    if not isSaleAnimal then

        local farmIndex = spec:getOwnerFarmId()

        if subType.statsBreedingName ~= nil then
            local total = g_farmManager:updateFarmStats(farmIndex, subType.statsBreedingName, childNum)
            Log:debug("AnimalReproduction: farm stat %s +%d farmId=%s total=%s mother=%s subType=%s",
                subType.statsBreedingName, childNum, tostring(farmIndex), tostring(total),
                tostring(animal.uniqueId), animal.subType)
        else
            Log:trace("AnimalReproduction: no farm stat for subType=%s", animal.subType)
        end

    end


    animal.impregnatedBy = nil

    g_server:broadcastEvent(AnimalBirthEvent.new(
        animal.clusterSystem ~= nil and animal.clusterSystem.owner or nil,
        animal, pregnancies, parentDied))

    if #pregnancies > 0 then

        if #pregnancies == 1 then
            animal:addMessage("PREGNANCY_SINGLE")
        else
            animal:addMessage("PREGNANCY_MULTIPLE", { #pregnancies })
        end

    end

    if animalsToSell > 0 then
        animal:addMoneyMessage("PREGNANCY_SOLD",
            { animalsToSell, g_i18n:formatMoney(totalAnimalPrice, 2, true, true) }, totalAnimalPrice)
    end

    if deadChildrenCount > 0 then animal:addMessage("PREGNANCY_DIED", { deadChildrenCount }) end

    if parentDied then animal:die("rl_death_pregnancy") end

    Log:trace("reproduce: result children=%d parentDied=%s sold=%d soldAmount=%.0f deadChildren=%d",
        childNum, tostring(parentDied), animalsToSell, totalAnimalPrice, deadChildrenCount)

    return childNum, parentDied, animalsToSell, totalAnimalPrice

end


-- =============================================================================
-- INSEMINATION METHODS (from Animal.lua)
-- =============================================================================

--- Check if this animal can be inseminated by the given straw/semen record.
--- Checks 7 rejection conditions: male gender, already pregnant, wrong animal type,
--- already inseminated, too young, recovering from birth, same father.
--- @param animal table Animal instance
--- @param otherAnimal table Straw/semen record with typeIndex, country, farmId, uniqueId
--- @return boolean canInseminate
--- @return string|nil reason Rejection reason i18n text (nil if can inseminate)
function AnimalReproduction.getCanBeInseminatedByAnimal(animal, otherAnimal)

    if animal.gender == "male" then return false, g_i18n:getText("rl_insemination_male") end

    if animal.pregnancy ~= nil or animal.isPregnant then return false, g_i18n:getText("rl_insemination_pregnant") end

    if animal.animalTypeIndex ~= otherAnimal.typeIndex then return false, g_i18n:getText("rl_insemination_animalType") end

    if animal.insemination ~= nil then return false, g_i18n:getText("rl_insemination_inseminated") end

    if animal.age < animal:getSubType().reproductionMinAgeMonth then return false, g_i18n:getText("rl_insemination_young") end

    if animal.isParent and animal.monthsSinceLastBirth <= 2 then return false, g_i18n:getText("rl_insemination_recovering") end

    if string.format("%s %s %s", RLConstants.AREA_CODES[otherAnimal.country].code, otherAnimal.farmId, otherAnimal.uniqueId) == animal.fatherId then return false, g_i18n:getText("rl_insemination_father") end

    return true

end


--- Store insemination data from a straw/semen record on this animal.
--- @param animal table Animal instance
--- @param strawAnimal table Straw record with country, farmId, uniqueId, genetics, name, subTypeIndex, success
function AnimalReproduction.setInsemination(animal, strawAnimal)

    animal.insemination = {
        ["country"] = strawAnimal.country,
        ["farmId"] = strawAnimal.farmId,
        ["uniqueId"] = strawAnimal.uniqueId,
        ["genetics"] = strawAnimal.genetics,
        ["name"] = strawAnimal.name,
        ["subTypeIndex"] = strawAnimal.subTypeIndex,
        ["success"] = strawAnimal.success,
    }

end


-- =============================================================================
-- DAILY PROCESSING (consolidated from Animal:onDayChanged)
-- =============================================================================

--- Process daily reproduction logic: insemination resolution, pregnancy
--- progression, and natural conception.
--- Called from Animal:onDayChanged after aging/horse updates, before death evaluation.
--- @param animal table Animal instance
--- @param spec table|nil Husbandry spec (for getMaxNumOfAnimals, getNumOfAnimals)
--- @param day number Current day
--- @param month number Current month
--- @param year number Current year
--- @param isSaleAnimal boolean Whether this is a sale animal
--- @param currentDayInPeriod number Today's day within the period
--- @param daysPerPeriod number Days per period
--- @return number children Count of offspring born
--- @return number deadAnimals 1 if parent died during birth, 0 otherwise
--- @return number childrenSold Count of offspring auto-sold (no space)
--- @return number childrenSoldAmount Total money from auto-sold offspring
function AnimalReproduction.processDaily(animal, spec, day, month, year, isSaleAnimal, currentDayInPeriod,
                                         daysPerPeriod)
    Log:trace("processDaily: animal=%s isPregnant=%s insemination=%s day=%s/%s/%s period day %s/%s",
        animal.uniqueId or "?", tostring(animal.isPregnant),
        animal.insemination ~= nil and "pending" or "none", tostring(day), tostring(month), tostring(year),
        tostring(currentDayInPeriod), tostring(daysPerPeriod))

    -- Sub-step 1: Resolve pending insemination (always clears insemination, may create pregnancy)
    resolveInsemination(animal, day, month, year)

    -- Sub-step 2: Advance pregnancy or attempt natural conception (always runs)
    local children, deadAnimals, childrenSold, childrenSoldAmount =
        advancePregnancy(animal, spec, day, month, year, isSaleAnimal, currentDayInPeriod, daysPerPeriod)

    return children, deadAnimals, childrenSold, childrenSoldAmount
end
