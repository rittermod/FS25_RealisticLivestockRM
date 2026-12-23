--[[
    AnimalHorse.lua
    Horse riding, fitness, dirt, sell price, info display, HUD display and XML
    save. The field accessors are reached through one-liner delegates in
    Animal.lua; the per-type behaviour (name, info rows, HUD, daily update,
    value inputs, save, dealer rows, worker tasks) through the HORSE entry of
    RLAnimalTypeModules. Animal.lua must be sourced AFTER this module.

    Serialization and XML load stay in Animal.lua: dirt/fitness/riding are
    initialized in the constructor and serialized unconditionally for ALL animal
    types, so they are part of the MP protocol and must not change without a
    protocol version bump.
]]

AnimalHorse = {}

local Log = RmLogging.getLogger("RLRM")


-- =============================================================================
-- PURE HORSE METHODS (delegated from Animal prototype)
-- =============================================================================

--- Calculate health change factor for horses, incorporating fitness and optionally dirt.
--- @param animal table Animal instance
--- @param foodFactor number Food factor (0.0-1.0)
--- @return number healthChangeFactor Weighted factor combining food, fitness, and dirt
-- NOTE: Currently unused - defined but no callers found. Candidate for removal.
function AnimalHorse.getHealthChangeFactor(animal, foodFactor)
    local fitnessFactor = AnimalHorse.getFitnessFactor(animal)

    if not Platform.gameplay.needHorseCleaning then
        return 0.6 * foodFactor + 0.4 * fitnessFactor
    end

    local dirtFactor = 1 - AnimalHorse.getDirtFactor(animal)
    return 0.5 * foodFactor + 0.4 * fitnessFactor + 0.1 * dirtFactor
end

--- Get fitness as a 0-1 factor.
--- @param animal table Animal instance
--- @return number fitness Factor (0.0-1.0)
function AnimalHorse.getFitnessFactor(animal)
    return animal.fitness / 100
end

--- Change fitness by delta, clamped to 0-100 and floored.
--- @param animal table Animal instance
--- @param delta number Amount to change fitness by
function AnimalHorse.changeFitness(animal, delta)
    animal.fitness = math.clamp(math.floor(animal.fitness + delta), 0, 100)
end

--- Get riding progress as a 0-1 factor.
--- @param animal table Animal instance
--- @return number riding Factor (0.0-1.0)
function AnimalHorse.getRidingFactor(animal)
    return animal.riding / 100
end

--- Set riding to an absolute value.
--- @param animal table Animal instance
--- @param riding number New riding value
function AnimalHorse.setRiding(animal, riding)
    animal.riding = math.clamp(math.floor(riding), 0, 100)
end

--- Reset riding to zero.
--- @param animal table Animal instance
function AnimalHorse.resetRiding(animal)
    animal.riding = 0
end

--- Change riding by delta, clamped to 0-100 and floored.
--- @param animal table Animal instance
--- @param delta number Amount to change riding by
function AnimalHorse.changeRiding(animal, delta)
    animal.riding = math.clamp(math.floor(animal.riding + delta), 0, 100)
end

--- Get dirt as a 0-1 factor.
--- @param animal table Animal instance
--- @return number dirt Factor (0.0-1.0)
function AnimalHorse.getDirtFactor(animal)
    return animal.dirt / 100
end

--- Change dirt by delta, clamped to 0-100 and floored.
--- @param animal table Animal instance
--- @param delta number Amount to change dirt by
function AnimalHorse.changeDirt(animal, delta)
    animal.dirt = math.clamp(math.floor(animal.dirt + delta), 0, 100)
end

--- Get the daily riding time constant (milliseconds).
--- @param animal table Animal instance
--- @return number ridingTime Daily riding time in milliseconds
function AnimalHorse.getDailyRidingTime(animal)
    return 300000
end

-- =============================================================================
-- ANIMAL WORKER (the hired worker's riding and grooming tasks)
-- =============================================================================

--- Whether the riding task can exercise this horse: its subtype has a rideable.
--- @param animal table Animal instance
--- @return boolean supported
function AnimalHorse.getSupportsExercise(animal)
    local supported = animal:getRidableFilename() ~= nil
    Log:trace("AnimalHorse.getSupportsExercise: farmId=%s uniqueId=%s type=%s -> %s",
        tostring(animal.farmId), tostring(animal.uniqueId), tostring(animal.animalTypeIndex), tostring(supported))
    return supported
end

--- Whether the riding task has work on this animal: supported and riding below 100.
--- @param animal table Animal instance
--- @return boolean needed
function AnimalHorse.getNeedsExercise(animal)
    local needed = animal:getSupportsExercise() and animal.riding < 100
    Log:trace("AnimalHorse.getNeedsExercise: farmId=%s uniqueId=%s type=%s riding=%s -> %s",
        tostring(animal.farmId), tostring(animal.uniqueId), tostring(animal.animalTypeIndex),
        tostring(animal.riding), tostring(needed))
    return needed
end

--- Exercise the animal for the riding task: riding to 100 when needed.
--- @param animal table Animal instance
--- @return boolean applied true when the animal was exercised
function AnimalHorse.applyExercise(animal)
    if not animal:getNeedsExercise() then
        Log:trace("AnimalHorse.applyExercise: farmId=%s uniqueId=%s type=%s not needed",
            tostring(animal.farmId), tostring(animal.uniqueId), tostring(animal.animalTypeIndex))
        return false
    end
    local before = animal.riding
    -- The flag leads the write: a raise in the write still leaves the animal flagged for the pen flush.
    -- Accepted trade: a raise in setDirty writes nothing and ends the worker's run before it bills, so the
    -- horses that run already cared for go unbilled.
    animal:setDirty()
    animal:setRiding(100)
    Log:debug("AnimalHorse.applyExercise: farmId=%s uniqueId=%s type=%s riding %s -> %s",
        tostring(animal.farmId), tostring(animal.uniqueId), tostring(animal.animalTypeIndex),
        tostring(before), tostring(animal.riding))
    return true
end

--- Whether the grooming task can groom this horse: the platform needs horse cleaning.
--- @param animal table Animal instance
--- @return boolean supported
function AnimalHorse.getSupportsGrooming(animal)
    local supported = Platform.gameplay.needHorseCleaning == true
    Log:trace("AnimalHorse.getSupportsGrooming: farmId=%s uniqueId=%s type=%s -> %s",
        tostring(animal.farmId), tostring(animal.uniqueId), tostring(animal.animalTypeIndex), tostring(supported))
    return supported
end

--- Whether the grooming task has work on this animal: supported and dirt above 0.
--- @param animal table Animal instance
--- @return boolean needed
function AnimalHorse.getNeedsGrooming(animal)
    local needed = animal:getSupportsGrooming() and animal.dirt > 0
    Log:trace("AnimalHorse.getNeedsGrooming: farmId=%s uniqueId=%s type=%s dirt=%s -> %s",
        tostring(animal.farmId), tostring(animal.uniqueId), tostring(animal.animalTypeIndex),
        tostring(animal.dirt), tostring(needed))
    return needed
end

--- Groom the animal for the grooming task: dirt to 0 when needed.
--- @param animal table Animal instance
--- @return boolean applied true when the animal was groomed
function AnimalHorse.applyGrooming(animal)
    if not animal:getNeedsGrooming() then
        Log:trace("AnimalHorse.applyGrooming: farmId=%s uniqueId=%s type=%s not needed",
            tostring(animal.farmId), tostring(animal.uniqueId), tostring(animal.animalTypeIndex))
        return false
    end
    local before = animal.dirt
    -- The flag leads the write: a raise in the write still leaves the animal flagged for the pen flush.
    -- Accepted trade: a raise in setDirty writes nothing and ends the worker's run before it bills, so the
    -- horses that run already cared for go unbilled.
    animal:setDirty()
    animal:changeDirt(-100)
    Log:debug("AnimalHorse.applyGrooming: farmId=%s uniqueId=%s type=%s dirt %s -> %s",
        tostring(animal.farmId), tostring(animal.uniqueId), tostring(animal.animalTypeIndex),
        tostring(before), tostring(animal.dirt))
    return true
end

-- =============================================================================
-- EXTRACTED CONDITIONAL BLOCKS
-- =============================================================================

--- The HORSE daily hook: grade fitness from riding, reset riding, raise dirt (a sale animal skips it).
--- @param animal table Animal instance (HORSE type)
function AnimalHorse.processRidingUpdate(animal)
    local ridingFactor = AnimalHorse.getRidingFactor(animal)
    local ridingThresholdFactor = animal:getSubType().ridingThresholdFactor
    local factor, delta

    Log:trace("AnimalHorse.processRidingUpdate: riding=%.2f threshold=%.2f",
        ridingFactor, ridingThresholdFactor)

    if ridingThresholdFactor <= 0 then
        -- No threshold: skip fitness adjustment (avoids 0/0 division)
        factor = 0
        delta = 0
    elseif ridingThresholdFactor >= 1.0 then
        -- Threshold at/above max: use below-threshold formula (safe when denominator >= 1)
        factor = ridingFactor / ridingThresholdFactor - 1
        delta = 10
    elseif ridingThresholdFactor < ridingFactor then
        factor = (ridingFactor - ridingThresholdFactor) / (1 - ridingThresholdFactor)
        delta = 25
    else
        factor = ridingFactor / ridingThresholdFactor - 1
        delta = 10
    end

    Log:trace("  fitness delta=%.2f (base=%d factor=%.3f timeAdj=%.3f)",
        delta * factor * g_currentMission.environment.timeAdjustment,
        delta, factor, g_currentMission.environment.timeAdjustment)

    AnimalHorse.changeFitness(animal, delta * factor * g_currentMission.environment.timeAdjustment)
    AnimalHorse.resetRiding(animal)
    AnimalHorse.changeDirt(animal, 10)
end

--- Calculate horse-specific sell price.
--- Horses use a combined factor of health, riding, fitness, and dirt instead
--- of the standard livestock formula.
--- @param animal table Animal instance (HORSE type)
--- @param sellPrice number Base sell price after genetics adjustments, before castration and disease
--- @param meatFactor number Meat quality genetics factor
--- @param weightFactor number Weight deviation factor
--- @return number finalPrice Horse sell price (minimum 5% of base)
function AnimalHorse.getHorseSellPrice(animal, sellPrice, meatFactor, weightFactor)
    -- The term order is the price's evaluation order: a reorder can move a price by an ulp.
    local price = RLAnimalValue.getCareValue(sellPrice, meatFactor, weightFactor, animal:getHealthFactor(), {
        { 0.3, AnimalHorse.getRidingFactor(animal) },
        { 0.2, AnimalHorse.getFitnessFactor(animal) },
        { -0.2, AnimalHorse.getDirtFactor(animal) }
    })
    Log:trace("AnimalHorse.getHorseSellPrice: base=%.1f meat=%.2f weight=%.2f -> %.1f",
        sellPrice, meatFactor, weightFactor, price)
    return price
end

--- The HORSE addValueInputs hook: the care (use) value on the price base before any castration term.
--- @param animal table Animal instance (HORSE type)
--- @param inputs table the value inputs RLAnimalValueInputs.build made
--- @param env table the builder's env (subType)
function AnimalHorse.addValueInputs(animal, inputs, env)
    local quality = inputs.genetics.quality
    -- Both returns are captured first: a call in a non-final argument keeps only its first return.
    local base, weightFactor = RLSellPrice.basePriceBeforeCastration(env.subType, inputs.age, inputs.weight,
        inputs.targetWeight, quality, inputs.isCastrated, inputs.genetics.metabolism, inputs.curveAge)
    inputs.careRole = RLAnimalValue.CARE_ROLE.HORSE
    inputs.care = AnimalHorse.getHorseSellPrice(animal, base, quality, weightFactor)
    Log:trace("AnimalHorse.addValueInputs: farmId=%s uniqueId=%s base=%s weightFactor=%s care=%s",
        tostring(animal.farmId), tostring(animal.uniqueId), tostring(base), tostring(weightFactor),
        tostring(inputs.care))
end

--- Append the horse's details pane rows: Cleanliness to Condition, Daily riding and Fitness to Production.
--- @param animal table Animal instance (HORSE type)
--- @param condition table Condition column row descriptors, appended { label, valueText, levelRule, levelValue }
--- @param production table Production column row descriptors, appended { label, valueText, levelRule, levelValue }
function AnimalHorse.addPaneRows(animal, condition, production)
    -- One whole percent per row feeds both the text and the level, so the colour matches the number shown.
    --- A percent row from a 0..1 factor.
    --- @param label string the row's label text
    --- @param factor number the 0..1 factor the row shows as a whole percent
    --- @param levelRule string|nil the RLConstants.PANE_LEVEL_THRESHOLDS rule; nil leaves the row uncoloured
    --- @return table row { label, valueText, levelRule, levelValue }
    local function percentRow(label, factor, levelRule)
        local whole = math.floor(factor * 100)
        return { label = label, valueText = string.format("%d %%", whole), levelRule = levelRule, levelValue = whole }
    end

    local cleanliness = nil
    if Platform.gameplay.needHorseCleaning then
        cleanliness = percentRow(g_i18n:getText("statistic_cleanliness"), 1 - AnimalHorse.getDirtFactor(animal),
            "cleanliness")
        table.insert(condition, cleanliness)
    end
    table.insert(production, percentRow(g_i18n:getText("ui_horseDailyRiding"), AnimalHorse.getRidingFactor(animal)))
    local fitness = percentRow(g_i18n:getText("ui_horseFitness"), AnimalHorse.getFitnessFactor(animal), "fitness")
    table.insert(production, fitness)

    Log:trace("AnimalHorse.addPaneRows: farmId=%s uniqueId=%s cleanliness=%s fitness=%s condition=%d production=%d",
        tostring(animal.farmId), tostring(animal.uniqueId), tostring(cleanliness and cleanliness.levelValue),
        tostring(fitness.levelValue), #condition, #production)
end


--- Add horse-specific info rows (fitness, riding, cleanliness) to the info panel.
--- The HORSE entry's addInfos hook, reached from Animal:addInfos.
--- @param animal table Animal instance (HORSE type)
--- @param infos table Info rows array to append to
function AnimalHorse.addHorseInfos(animal, infos)
    if animal.infoFitness == nil then
        animal.infoFitness = {
            text = "",
            title = g_i18n:getText("ui_horseFitness")
        }
    end

    local fitness = AnimalHorse.getFitnessFactor(animal)
    animal.infoFitness.value = fitness
    animal.infoFitness.ratio = fitness
    animal.infoFitness.valueText = string.format("%d %%", g_i18n:formatNumber(fitness * 100, 0))
    table.insert(infos, animal.infoFitness)

    if animal.infoRiding == nil then
        animal.infoRiding = {
            text = "",
            title = g_i18n:getText("ui_horseDailyRiding")
        }
    end

    local riding = AnimalHorse.getRidingFactor(animal)
    animal.infoRiding.value = riding
    animal.infoRiding.ratio = riding
    animal.infoRiding.valueText = string.format("%d %%", g_i18n:formatNumber(riding * 100, 0))
    table.insert(infos, animal.infoRiding)

    if Platform.gameplay.needHorseCleaning then
        if animal.infoCleanliness == nil then
            animal.infoCleanliness = {
                text = "",
                title = g_i18n:getText("statistic_cleanliness")
            }
        end

        local cleanliness = 1 - AnimalHorse.getDirtFactor(animal)
        animal.infoCleanliness.value = cleanliness
        animal.infoCleanliness.ratio = cleanliness
        animal.infoCleanliness.valueText = string.format("%d %%", g_i18n:formatNumber(cleanliness * 100, 0))
        table.insert(infos, animal.infoCleanliness)
    end
end

--- Add horse-specific HUD info lines (riding, fitness, cleanliness).
--- The HORSE entry's showHudInfo hook, reached from Animal:showInfo.
--- @param animal table Animal instance (HORSE type)
--- @param box table HUD info box
function AnimalHorse.showHorseHudInfo(animal, box)
    box:addLine(g_i18n:getText("infohud_riding"), string.format("%d%%", animal.riding))
    box:addLine(g_i18n:getText("infohud_fitness"), string.format("%d%%", animal.fitness))
    if Platform.gameplay.needHorseCleaning then
        box:addLine(g_i18n:getText("statistic_cleanliness"), string.format("%d%%", 100 - animal.dirt))
    end
end

--- Save horse-specific fields (dirt, fitness, riding) to XML.
--- The HORSE entry's saveFields hook, reached from AnimalPersistence.saveToXMLFile.
--- @param animal table Animal instance (HORSE type)
--- @param xmlFile table XML file handle
--- @param key string XML key path for this animal
function AnimalHorse.saveHorseFields(animal, xmlFile, key)
    xmlFile:setFloat(key .. "#dirt", animal.dirt)
    xmlFile:setFloat(key .. "#fitness", animal.fitness)
    xmlFile:setFloat(key .. "#riding", animal.riding)
end

--- A random default name for a new horse; runs mid-constructor, with no birthday yet.
--- @param animal table Animal instance (HORSE type) under construction
--- @return string|nil name
function AnimalHorse.getDefaultName(animal)
    local name = g_currentMission.animalNameSystem:getRandomName(animal.gender)
    Log:trace("AnimalHorse.getDefaultName: farmId=%s uniqueId=%s gender=%s -> %s",
        tostring(animal.farmId), tostring(animal.uniqueId), tostring(animal.gender), tostring(name))
    return name
end

--- Add the horse rows (fitness, daily riding, cleanliness) to a dealer item stock's info list.
--- @param animal table Animal instance (HORSE type)
--- @param infos table the item stock's info rows, appended in place
function AnimalHorse.addDealerInfos(animal, infos)
    local before = #infos
    table.insert(infos, { ["title"] = g_i18n:getText("ui_horseFitness"),
        ["value"] = string.format("%.f%%", animal:getFitnessFactor() * 100) })
    table.insert(infos, { ["title"] = g_i18n:getText("ui_horseDailyRiding"),
        ["value"] = string.format("%.f%%", animal:getRidingFactor() * 100) })

    if Platform.gameplay.needHorseCleaning then
        table.insert(infos, { ["title"] = g_i18n:getText("statistic_cleanliness"),
            ["value"] = string.format("%.f%%", (1 - animal:getDirtFactor()) * 100) })
    end

    Log:trace("AnimalHorse.addDealerInfos: farmId=%s uniqueId=%s cleaning=%s -> %d rows added",
        tostring(animal.farmId), tostring(animal.uniqueId), tostring(Platform.gameplay.needHorseCleaning),
        #infos - before)
end
