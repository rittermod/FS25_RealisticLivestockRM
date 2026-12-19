Animal = {}
local Animal_mt = Class(Animal)
local Log = RmLogging.getLogger("RLRM")

--- Resolves subType by index, with fallback to name lookup or default index 1
-- @param subTypeIndex number The initial subType index
-- @param subTypeName string|nil Optional subType name for fallback lookup
-- @return number resolvedIndex, table|nil subType, string resolvedName
function Animal.resolveSubType(subTypeIndex, subTypeName)
    local animalSystem = g_currentMission.animalSystem
    local subType = animalSystem:getSubTypeByIndex(subTypeIndex)

    -- Index resolved to a subtype whose name differs from the streamed name.
    -- Means the wire index came from a peer with a different subtype registry
    -- (typically MP DLC asymmetry: server registered Highland Cattle, client did not,
    -- so all later indices shift). Reject the index and let the name-based fallback
    -- below resolve to the client-local index. Without this guard, the bug is silent:
    -- subTypes[N] returns a valid-but-wrong subType (e.g. PIG_LANDRACE) and the animal
    -- renders as the wrong breed/species on the client.
    if subType ~= nil and subTypeName ~= nil and subTypeName ~= ""
            and subType.name ~= subTypeName then
        Log:warning("resolveSubType: subTypeIndex %d resolved to '%s' but stream named '%s' - using name lookup (DLC asymmetry?)",
            subTypeIndex, subType.name, subTypeName)
        subType = nil
    end

    -- Try name-based lookup if index failed and name provided
    if subType == nil and subTypeName ~= nil and subTypeName ~= "" then
        local mappedIndex = animalSystem:getSubTypeIndexByName(subTypeName)
        if mappedIndex ~= nil then
            subTypeIndex = mappedIndex
            subType = animalSystem:getSubTypeByIndex(subTypeIndex)
            Log:info("Resolved subType '%s' from name (index %d)", subTypeName, subTypeIndex)
        end
    end

    -- Final fallback to index 1
    if subType == nil then
        Log:warning("subTypeIndex %d not found, falling back to 1", subTypeIndex)
        subTypeIndex = 1
        subType = animalSystem:getSubTypeByIndex(subTypeIndex)
    end

    local resolvedName = (subType ~= nil and subType.name) or "UNKNOWN"
    return subTypeIndex, subType, resolvedName
end

--- Create a new Animal instance.
--- @param config table|nil Config table with named fields, or nil for empty shell.
---   Fields: age, health, monthsSinceLastBirth, gender, subTypeIndex, reproduction,
---   isParent, isPregnant, isLactating, clusterSystem, uniqueId, motherId, fatherId,
---   pos, name, dirt, fitness, riding, farmId, weight, genetics, impregnatedBy,
---   variation, children, monitor, isCastrated, diseases, recentlyBoughtByAI, marks,
---   insemination. All fields optional; defaults applied for omitted fields.
--- @return table animal New Animal instance
function Animal.new(config)
    local cfg = config or {}
    local self = setmetatable({}, Animal_mt)

    self.input, self.output = {}, {}

    self.isCastrated = cfg.isCastrated or false

    self.clusterSystem = cfg.clusterSystem

    self.insemination = cfg.insemination

    self.recentlyBoughtByAI = cfg.recentlyBoughtByAI or false
    self.children = cfg.children or {}
    self.age = cfg.age or 0
    self.health = cfg.health or 0
    self.monthsSinceLastBirth = cfg.monthsSinceLastBirth or 0
    self.gender = cfg.gender or "female"
    local subType
    if config and not cfg.subTypeIndex then
        Log:debug("Animal.new: subTypeIndex missing from config, using default 1")
    end
    self.subTypeIndex, subType, self.subType = Animal.resolveSubType(cfg.subTypeIndex or 1, nil)
    self.reproduction = cfg.reproduction or 0
    self.isParent = cfg.isParent or false
    self.isPregnant = cfg.isPregnant or false
    self.isLactating = cfg.isLactating or false
    self.isDirty = false
    self.isIndividual = true
    self.name = nil
    self.isDead = false
    self.isSold = false
    self.canBeSold = cfg.canBeSold  -- nil = sellable (default); false = blocked by third-party mod at conversion
    self.weight = cfg.weight or nil
    self.marks = cfg.marks or self:getDefaultMarks()

    self.variation = cfg.variation or nil

    local genetics = cfg.genetics
    self.genetics = genetics
    self.impregnatedBy = cfg.impregnatedBy

    self.animalTypeIndex = g_currentMission.animalSystem:getTypeIndexBySubTypeIndex(self.subTypeIndex) or 1
    local targetWeight = subType ~= nil and subType.targetWeight or 0
    self.breed = (subType ~= nil and subType.breed) or "UNKNOWN"

    if genetics == nil then
        self.genetics = {}

        local healthChance = math.random()

        if healthChance < 0.05 then
            self.genetics.health = math.random(25, 35) / 100
        elseif healthChance < 0.25 then
            self.genetics.health = math.random(35, 90) / 100
        elseif healthChance > 0.95 then
            self.genetics.health = math.random(165, 175) / 100
        elseif healthChance > 0.75 then
            self.genetics.health = math.random(110, 165) / 100
        else
            self.genetics.health = math.random(90, 110) / 100
        end


        local fertilityChance = math.random()

        if fertilityChance < 0.001 then
            self.genetics.fertility = 0
        elseif fertilityChance < 0.05 then
            self.genetics.fertility = math.random(25, 35) / 100
        elseif fertilityChance < 0.25 then
            self.genetics.fertility = math.random(35, 90) / 100
        elseif fertilityChance > 0.95 then
            self.genetics.fertility = math.random(165, 175) / 100
        elseif fertilityChance > 0.75 then
            self.genetics.fertility = math.random(110, 165) / 100
        else
            self.genetics.fertility = math.random(90, 110) / 100
        end


        if self.animalTypeIndex == AnimalType.COW or self.animalTypeIndex == AnimalType.SHEEP or self.animalTypeIndex == AnimalType.CHICKEN
            or self.animalTypeIndex == AnimalType.ALPACA then
            local productivityChance = math.random()

            if productivityChance < 0.05 then
                self.genetics.productivity = math.random(25, 35) / 100
            elseif productivityChance < 0.25 then
                self.genetics.productivity = math.random(35, 90) / 100
            elseif productivityChance > 0.95 then
                self.genetics.productivity = math.random(165, 175) / 100
            elseif productivityChance > 0.75 then
                self.genetics.productivity = math.random(110, 165) / 100
            else
                self.genetics.productivity = math.random(90, 110) / 100
            end
            Log:trace("Animal.new: type=%s productivity drawn=%s", tostring(self.animalTypeIndex),
                tostring(self.genetics.productivity))
        end


        local meatQualityChance = math.random()

        if meatQualityChance < 0.05 then
            self.genetics.quality = math.random(25, 35) / 100
        elseif meatQualityChance < 0.25 then
            self.genetics.quality = math.random(35, 90) / 100
        elseif meatQualityChance > 0.95 then
            self.genetics.quality = math.random(165, 175) / 100
        elseif meatQualityChance > 0.75 then
            self.genetics.quality = math.random(110, 165) / 100
        else
            self.genetics.quality = math.random(90, 110) / 100
        end


        local metabolismChance = math.random()

        if metabolismChance < 0.05 then
            self.genetics.metabolism = math.random(25, 35) / 100
        elseif metabolismChance < 0.25 then
            self.genetics.metabolism = math.random(35, 90) / 100
        elseif metabolismChance > 0.95 then
            self.genetics.metabolism = math.random(165, 175) / 100
        elseif metabolismChance > 0.75 then
            self.genetics.metabolism = math.random(110, 165) / 100
        else
            self.genetics.metabolism = math.random(90, 110) / 100
        end
    end


    self.targetWeight = RLWeightCurve.targetWeight(targetWeight, self.genetics.metabolism)

    if self.weight == nil then
        local curveWeight = RLWeightCurve.weightAt(subType, self.targetWeight, self.age, self.genetics.metabolism,
            self.isCastrated)
        self.weight = math.clamp(curveWeight * (math.random(85, 115) / 100), subType.minWeight, subType.maxWeight)
        Log:trace("Animal.new: age=%s curve weight=%s -> weight=%s (target=%s)", tostring(self.age),
            tostring(curveWeight), tostring(self.weight), tostring(self.targetWeight))
    end

    local farmId = cfg.farmId
    self.farmId = farmId or nil

    local id = cfg.uniqueId

    if self.clusterSystem ~= nil then
        if id == nil then
            local ownerFarmId = self.clusterSystem.owner.ownerFarmId
            local farm = g_farmManager.farmIdToFarm[ownerFarmId]


            if farm == nil then
                id = "1"
            else
                id = farm.stats:getNextAnimalId(g_currentMission.animalSystem:getSubTypeByIndex(self.subTypeIndex)
                .typeIndex)

                local farmHerdId = farm.stats.statistics.farmId
                if farmHerdId == nil then
                    farmHerdId = math.random(100000, 999999)
                    farm.stats.statistics.farmId = farmHerdId
                end

                self.farmId = tostring(farmHerdId)

                id = RLAnimalUtil.generateUniqueId(farmHerdId, id)
            end
        end

        if farmId == nil then
            local farm = g_farmManager.farmIdToFarm[self.clusterSystem.owner.ownerFarmId]
            if farm == nil then
                self.farmId = "1"
            else
                local farmHerdId = farm.stats.statistics.farmId
                if farmHerdId == nil then
                    farmHerdId = math.random(100000, 999999)
                    farm.stats.statistics.farmId = farmHerdId
                end

                self.farmId = tostring(farmHerdId)
            end
        end
    end

    self.uniqueId = id
    self.id = "0-0"
    self.idFull = "0-0"

    self.motherId = cfg.motherId or "-1"
    self.fatherId = cfg.fatherId or "-1"


    -- for compatibility reasons with mods such as InfoDisplayExtension

    self.numAnimals = 1
    self.maxNumAnimals = 1

    local reproductionText = g_i18n:getText("statistic_reproduction")

    self.infoReproduction = {
        text = "",
        title = reproductionText,
        titleOrg = reproductionText
    }
    self.infoHealth = {
        text = "",
        title = g_i18n:getText("ui_horseHealth")
    }

    local name = cfg.name
    self.name = name or nil


    self.dirt = cfg.dirt or 0
    self.fitness = cfg.fitness or 0
    self.riding = cfg.riding or 0
    self.happiness = cfg.happiness or 0
    self.fleeceState = cfg.fleeceState or 0
    if name == "" then name = nil end
    local typeModule = self:getTypeModule()
    if name == nil and typeModule ~= nil and typeModule.getDefaultName ~= nil then
        self.name = typeModule.getDefaultName(self)
        Log:trace("Animal.new: default name %s from the type's hook (farmId=%s uniqueId=%s)", tostring(self.name),
            tostring(self.farmId), tostring(self.uniqueId))
    else
        self.name = name
    end


    self.pos = cfg.pos or nil


    if self.age >= 0 then
        local environment = g_currentMission.environment

        local currentMonth, currentYear = RLCalendar.getMonthAndYear(environment)
        local birthMonth, birthYear = RLCalendar.subtractMonths(currentMonth, currentYear, self.age)

        Log:trace("Animal.new: birthday derived %s/%s from %s/%s at age %s",
            tostring(birthMonth), tostring(birthYear), tostring(currentMonth), tostring(currentYear),
            tostring(self.age))

        local birthCountry = math.random() >= 0.01 and RealisticLivestock.getMapCountryIndex() or
        math.random(1, #RLConstants.AREA_CODES)

        self.birthday = {
            ["day"] = math.random(1, RLConstants.DAYS_PER_MONTH[birthMonth]),
            ["month"] = birthMonth,
            ["year"] = birthYear,
            ["country"] = birthCountry,
            ["lastAgeMonth"] = currentMonth
        }
    end

    self.diseases = cfg.diseases or {}

    self:updateInput()
    self:updateOutput(g_currentMission.environment.weather.temperatureUpdater.currentMin or 20)

    self.monitor = cfg.monitor or { ["active"] = false, ["removed"] = false, ["fee"] = 0 }

    -- Monitors are free until monitor pricing is reworked.
    self.monitor.fee = 0

    return self
end

function Animal:delete()
    local clusterSystem = self.clusterSystem or nil

    if clusterSystem ~= nil then
        for i, animal in pairs(clusterSystem.animals) do
            if animal == self then
                table.remove(clusterSystem.animals, i)
                break
            end
        end
    end

    self = nil
end

function Animal:setClusterSystem(clusterSystem)
    self.clusterSystem = clusterSystem
    if clusterSystem ~= nil then self.sale = nil end
end

function Animal:getSupportsMerging()
    return false
end

-- XML persistence delegates -> AnimalPersistence module
Animal.loadFromXMLFile = AnimalPersistence.loadFromXMLFile -- see scripts/animal/AnimalPersistence.lua

function Animal:saveToXMLFile(xmlFile, key) return AnimalPersistence.saveToXMLFile(self, xmlFile, key) end

-- Stream serialization delegates -> AnimalSerialization module
function Animal:writeStream(streamId, connection)
    return AnimalSerialization.writeStream(self, streamId, connection)
end

function Animal:readStream(streamId, connection)
    return AnimalSerialization.readStream(self, streamId, connection)
end

-- Delegates (backward compatibility - remove in future cleanup)
function Animal:writeStreamIdentifiers(streamId, connection)
    Log:trace("DELEGATE: Animal:writeStreamIdentifiers called - use RLAnimalUtil.writeStreamIdentifiers directly")
    return RLAnimalUtil.writeStreamIdentifiers(self, streamId, connection)
end

Animal.readStreamIdentifiers = function(streamId, connection)
    Log:trace("DELEGATE: Animal.readStreamIdentifiers called - use RLAnimalUtil.readStreamIdentifiers directly")
    return RLAnimalUtil.readStreamIdentifiers(streamId, connection)
end


function Animal:writeStreamUnborn(streamId, connection)
    return AnimalSerialization.writeStreamUnborn(self, streamId, connection)
end

function Animal:readStreamUnborn(streamId, connection)
    return AnimalSerialization.readStreamUnborn(self, streamId, connection)
end

function Animal:clone()
    local newAnimal = Animal.new({
        age = self.age,
        health = self.health,
        monthsSinceLastBirth = self.monthsSinceLastBirth,
        gender = self.gender,
        subTypeIndex = self.subTypeIndex,
        reproduction = self.reproduction,
        isParent = self.isParent,
        isPregnant = self.isPregnant,
        isLactating = self.isLactating,
        clusterSystem = self.clusterSystem,
        uniqueId = self.uniqueId,
        motherId = self.motherId,
        fatherId = self.fatherId,
        pos = self.pos,
        name = self.name,
        dirt = self.dirt,
        fitness = self.fitness,
        riding = self.riding,
        happiness = self.happiness,
        fleeceState = self.fleeceState,
        farmId = self.farmId,
        weight = self.weight,
        genetics = self.genetics,
        impregnatedBy = self.impregnatedBy,
        variation = self.variation,
        children = self.children,
        monitor = self.monitor,
        isCastrated = self.isCastrated,
        diseases = self.diseases,
        recentlyBoughtByAI = self.recentlyBoughtByAI,
        marks = self.marks,
        insemination = self.insemination,
        canBeSold = self.canBeSold,
    })

    newAnimal:setBirthday(self.birthday)

    if self.pregnancy ~= nil then newAnimal.pregnancy = self.pregnancy end

    return newAnimal
end

function Animal:setBirthday(birthday)
    if birthday ~= nil then self.birthday = birthday end
end

function Animal:getBirthday()
    return self.birthday
end

--- Replace the genetics and set the target weight from the new metabolism.
---@param genetics table genetics table, metabolism required
function Animal:setGenetics(genetics)
    self.genetics = genetics
    local subType = self:getSubType()
    local subTypeTarget = subType ~= nil and subType.targetWeight or 0
    self.targetWeight = RLWeightCurve.targetWeight(subTypeTarget, genetics.metabolism)
    Log:trace("setGenetics: farm=%s animal=%s subType=%s metabolism=%s subTypeTarget=%s -> targetWeight=%s",
        tostring(self.farmId), tostring(self.uniqueId), tostring(self.subType), tostring(genetics.metabolism),
        tostring(subTypeTarget), tostring(self.targetWeight))
end

function Animal:getGenetics()
    return self.genetics
end

function Animal:setUniqueId(farmId)
    if self.clusterSystem == nil then
        if farmId == nil then
            Log:trace("setUniqueId: no clusterSystem and no farmId arg, returning unchanged")
            return
        end

        if type(farmId) == "string" then farmId = tonumber(farmId) end

        local id = g_currentMission.animalSystem:getNextAnimalIdForFarm(self.birthday.country, self.animalTypeIndex,
            farmId)

        self.farmId = tostring(farmId)
        self.uniqueId = RLAnimalUtil.generateUniqueId(farmId, id)

        return
    end

    local ownerFarmId = self.clusterSystem.owner.ownerFarmId
    Log:trace("setUniqueId: ownerFarmId=%s, type=%s", tostring(ownerFarmId), type(ownerFarmId))

    if ownerFarmId == nil then
        Log:trace("setUniqueId: ownerFarmId is nil, fallback to 1/1")
        self.uniqueId, self.farmId = "1", "1"
        return
    end

    local farm = g_farmManager.farmIdToFarm[ownerFarmId]
    Log:trace("setUniqueId: farm lookup for ownerFarmId=%s -> %s", tostring(ownerFarmId), tostring(farm))

    if farm == nil then
        Log:trace("setUniqueId: farm is nil, fallback to 1/1")
        self.uniqueId, self.farmId = "1", "1"
    else
        id = farm.stats:getNextAnimalId(g_currentMission.animalSystem:getSubTypeByIndex(self.subTypeIndex).typeIndex)

        local farmHerdId = farm.stats.statistics.farmId
        if farmHerdId == nil then
            farmHerdId = math.random(100000, 999999)
            farm.stats.statistics.farmId = farmHerdId
        end

        self.farmId = tostring(farmHerdId)
        self.uniqueId = RLAnimalUtil.generateUniqueId(farmHerdId, id)
    end
end

-- Delegate (backward compatibility - remove in future cleanup)
function Animal:getHash()
    Log:trace("DELEGATE: Animal:getHash called - use RLAnimalUtil.getHash directly")
    return RLAnimalUtil.getHash(self)
end

function Animal:changeNumAnimals(delta)
    local oldNum = self.numAnimals
    self.numAnimals = math.clamp(math.floor(self.numAnimals + delta), 0, 1)
    self:setDirty()
    return delta - (self.numAnimals - oldNum)
end

function Animal:setDirty()
    self.isDirty = true
    if self.clusterSystem ~= nil then self.clusterSystem:setDirty() end
end

function Animal:getRidableFilename()
    return self:getSubType().rideableFilename or nil
end

function Animal:getNumAnimals()
    return self.numAnimals
end

function Animal:getSubTypeIndex()
    return self.subTypeIndex
end

function Animal:getSubType()
    return g_currentMission.animalSystem:getSubTypeByName(self.subType)
end

function Animal:increaseAge()
    self.age = self.age + 1
end

function Animal:getAge()
    return self.age
end

--- The visual for this animal's own subtype, age and fleece, or the type's getVisual hook's choice; nil when none.
--- @return table|nil visual
function Animal:getVisual()
    local subTypeIndex = self:getSubTypeIndex()
    local age = self:getAge()
    local visual = g_currentMission.animalSystem:getVisualByAge(subTypeIndex, age, self)

    local typeModule = self:getTypeModule()
    if typeModule ~= nil and typeModule.getVisual ~= nil then
        visual = typeModule.getVisual(self, visual) or visual
    end

    Log:trace("<<< Animal:getVisual = minAge %s (farmId=%s uniqueId=%s subType=%s (%s) age=%s)",
        tostring(visual and visual.minAge), tostring(self.farmId), tostring(self.uniqueId),
        tostring(self.subType), tostring(subTypeIndex), tostring(age))

    return visual
end

--- The most animals this record can hold: an RLRM animal is always exactly one animal.
--- @return integer maxNumAnimals
function Animal:getMaxNumAnimals()
    Log:trace("<<< Animal:getMaxNumAnimals = 1 (farmId=%s uniqueId=%s)", tostring(self.farmId),
        tostring(self.uniqueId))
    return 1
end

--- Store the world position and rotation this animal should spawn at when it next joins a pen.
--- @param x number world x
--- @param y number world y
--- @param z number world z
--- @param rx number world rotation x
--- @param ry number world rotation y
--- @param rz number world rotation z
function Animal:setPendingSpawnWorldPosition(x, y, z, rx, ry, rz)
    self.pendingSpawnX, self.pendingSpawnY, self.pendingSpawnZ = x, y, z
    self.pendingSpawnRX, self.pendingSpawnRY, self.pendingSpawnRZ = rx, ry, rz

    Log:trace(">>> Animal:setPendingSpawnWorldPosition(%s, %s, %s, %s, %s, %s) (farmId=%s uniqueId=%s)",
        tostring(x), tostring(y), tostring(z), tostring(rx), tostring(ry), tostring(rz),
        tostring(self.farmId), tostring(self.uniqueId))
end

--- The stored spawn position and rotation, or a single nil when none is set.
--- @return number|nil x
--- @return number|nil y
--- @return number|nil z
--- @return number|nil rx
--- @return number|nil ry
--- @return number|nil rz
function Animal:getPendingSpawnWorldPosition()
    if self.pendingSpawnX == nil then
        Log:trace("<<< Animal:getPendingSpawnWorldPosition = unset (farmId=%s uniqueId=%s)",
            tostring(self.farmId), tostring(self.uniqueId))
        return nil
    end

    Log:trace("<<< Animal:getPendingSpawnWorldPosition = set (farmId=%s uniqueId=%s)", tostring(self.farmId),
        tostring(self.uniqueId))
    return self.pendingSpawnX, self.pendingSpawnY, self.pendingSpawnZ,
        self.pendingSpawnRX, self.pendingSpawnRY, self.pendingSpawnRZ
end

--- Forget the stored spawn position and rotation.
function Animal:clearPendingSpawnWorldPosition()
    self.pendingSpawnX, self.pendingSpawnY, self.pendingSpawnZ = nil, nil, nil
    self.pendingSpawnRX, self.pendingSpawnRY, self.pendingSpawnRZ = nil, nil, nil

    Log:trace(">>> Animal:clearPendingSpawnWorldPosition: cleared (farmId=%s uniqueId=%s)", tostring(self.farmId),
        tostring(self.uniqueId))
end

function Animal:getName()
    return self.name or ""
end

function Animal:setName(name)
    self.name = name
end

function Animal:getTranportationFee(factor)
    return g_currentMission.animalSystem:getAnimalTransportFee(self.subTypeIndex, self.age) * factor
end

--- Whether this animal can be sold.
--- Checks both death state and the canBeSold flag captured from vanilla cluster
--- at conversion time. nil and true are treated as sellable; only explicit false blocks.
--- @return boolean
function Animal:getCanBeSold()
    return self.isDead == false and self.canBeSold ~= false
end

--- Populate the info rows for this animal.
--- @param infos table   Appended with stat rows (mutated in place).
--- @param forceShowAll? boolean  When true, unhide monitor-gated fields
---        (Health, Weight, Lactation) on an animal without a monitor.
---        Defaults to false: the monitor-gated rows stay hidden unless asked for.
function Animal:addInfos(infos, forceShowAll)
    local subType = self:getSubType()

    local hasMonitor = self.monitor.active or self.monitor.removed or forceShowAll == true
    local healthFactor = self:getHealthFactor()

    if hasMonitor then
        self.infoHealth.value = healthFactor
        self.infoHealth.ratio = healthFactor
        self.infoHealth.valueText = string.format("%d %%", g_i18n:formatNumber(healthFactor * 100, 0))

        table.insert(infos, self.infoHealth)
    end

    if self:getSupportsReproduction() then
        local reproductionFactor = self:getReproductionFactor()
        self.infoReproduction.value = reproductionFactor
        self.infoReproduction.ratio = reproductionFactor
        self.infoReproduction.valueText = string.format("%d %%", g_i18n:formatNumber(reproductionFactor * 100, 0))
        self.infoReproduction.disabled = not self:getCanReproduce()
        self.infoReproduction.title = self.infoReproduction.titleOrg

        if self.infoReproduction.disabled then
            local reasonKey, thresholdText = AnimalReproduction.getBreedingBlockReason(self, true)

            Log:trace("Animal:addInfos: animal=%s cannot reproduce, reason=%s (pregnant=%s reproduction=%s)",
                tostring(self.uniqueId), tostring(reasonKey), tostring(self.isPregnant), tostring(self.reproduction))

            if reasonKey ~= nil and thresholdText ~= nil then
                self.infoReproduction.valueText = string.format("%s (< %s)", g_i18n:getText(reasonKey), thresholdText)
            elseif reasonKey ~= nil then
                Log:trace("Animal:addInfos: animal=%s reason %s carries no limit", tostring(self.uniqueId),
                    reasonKey)
                self.infoReproduction.valueText = g_i18n:getText(reasonKey)
            end
        end

        table.insert(infos, self.infoReproduction)
    end

    if hasMonitor then
        if self.infoWeight == nil then
            self.infoWeight = {
                text = g_i18n:getText("rl_ui_weight"),
                title = g_i18n:getText("rl_ui_weight")
            }
        end


        -- The bar is the weight against the normal weight for its age, full at or above normal.
        local normalWeight = self:getNormalWeight()
        self.infoWeight.value = 1
        if normalWeight > 0 then
            self.infoWeight.ratio = math.min((self.weight or 0) / normalWeight, 1)
            Log:trace("Animal:addInfos: uniqueId=%s weight %s of normal %s, bar %s", tostring(self.uniqueId),
                tostring(self.weight), tostring(normalWeight), tostring(self.infoWeight.ratio))
        else
            Log:trace("Animal:addInfos: uniqueId=%s normal weight %s not above 0, full weight bar",
                tostring(self.uniqueId), tostring(normalWeight))
            self.infoWeight.ratio = 1
        end
        self.infoWeight.valueText = RLAnimalDisplayHelper.formatWeightWithNormal(self.weight or 0, normalWeight)

        table.insert(infos, self.infoWeight)
    end


    if self.gender ~= nil and self.gender == "female" then
        if self.infoPregnant == nil then
            self.infoPregnant = {
                text = g_i18n:getText("rl_ui_pregnant"),
                title = g_i18n:getText("rl_ui_pregnant")
            }
        end


        self.infoPregnant.value = 1
        self.infoPregnant.ratio = self.isPregnant and 1 or 0
        self.infoPregnant.valueText = self.isPregnant and g_i18n:getText("rl_ui_yes") or g_i18n:getText("rl_ui_no")

        table.insert(infos, self.infoPregnant)

        local pregnancy = self.pregnancy

        if pregnancy ~= nil and pregnancy.pregnancies and #pregnancy.pregnancies > 0 then
            if self.infoPregnancyExpecting == nil then
                self.infoPregnancyExpecting = {
                    text = g_i18n:getText("rl_ui_pregnancyExpecting"),
                    title = g_i18n:getText("rl_ui_pregnancyExpecting"),
                    value = 1,
                    ratio = 1
                }
            end

            if self.infoPregnancyExpected == nil then
                self.infoPregnancyExpected = {
                    text = g_i18n:getText("rl_ui_pregnancyExpected"),
                    title = g_i18n:getText("rl_ui_pregnancyExpected"),
                    value = 1,
                    ratio = 1
                }
            end

            self.infoPregnancyExpecting.valueText = string.format("%s %s", #pregnancy.pregnancies,
                g_i18n:getText("rl_ui_pregnancy" .. (#pregnancy.pregnancies == 1 and "Baby" or "Babies")))
            self.infoPregnancyExpected.valueText = string.format("%s/%s/%s", pregnancy.expected.day,
                pregnancy.expected.month, pregnancy.expected.year + RLConstants.START_YEAR.FULL)

            table.insert(infos, self.infoPregnancyExpecting)
            table.insert(infos, self.infoPregnancyExpected)
        end

        if self.isLactating ~= nil and hasMonitor and self.age > 12 and self.clusterSystem ~= nil and self.clusterSystem.owner.spec_husbandryMilk ~= nil then
            if self.infoLactation == nil then
                self.infoLactation = {
                    text = g_i18n:getText("rl_ui_lactating"),
                    title = g_i18n:getText("rl_ui_lactating")
                }
            end

            self.infoLactation.value = 1
            self.infoLactation.ratio = self.isLactating and 1 or 0
            self.infoLactation.valueText = self.isLactating and g_i18n:getText("rl_ui_yes") or g_i18n:getText("rl_ui_no")

            table.insert(infos, self.infoLactation)
        end
    end


    local typeModule = self:getTypeModule()
    if typeModule ~= nil and typeModule.addInfos ~= nil then
        Log:trace("Animal:addInfos: the type's info rows (farmId=%s uniqueId=%s)", tostring(self.farmId),
            tostring(self.uniqueId))
        typeModule.addInfos(self, infos)
    end
end

--- Add this animal's lines to a HUD info box.
--- @param box table HUD info box (addLine)
function Animal:showInfo(box)
    local index = self:getSubTypeIndex()
    local subType = self:getSubType()
    local name = subType.name

    local yesText = g_i18n:getText("rl_ui_yes")
    local noText = g_i18n:getText("rl_ui_no")

    local fillTypeTitle = g_fillTypeManager:getFillTypeTitleByIndex(subType.fillTypeIndex)

    box:addLine(g_i18n:getText("infohud_type"), fillTypeTitle)
    if self:getName() ~= "" then box:addLine(g_i18n:getText("infohud_name"), self:getName()) end
    box:addLine(g_i18n:getText("rl_ui_uniqueId"), self.uniqueId)
    box:addLine(g_i18n:getText("rl_ui_farmId"), self.farmId)
    box:addLine(g_i18n:getText("infohud_age"), RealisticLivestock.formatAge(self.age))

    if self.birthday ~= nil then
        local birthday = self.birthday
        box:addLine(g_i18n:getText("rl_ui_birthday"),
            string.format("%d/%d/%d", birthday.day, birthday.month, RLConstants.START_YEAR.FULL + birthday.year))
    end

    box:addLine(g_i18n:getText("rl_ui_gender"),
        self.gender == "male" and g_i18n:getText("rl_ui_male") or g_i18n:getText("rl_ui_female"))


    local typeModule = self:getTypeModule()
    if typeModule ~= nil and typeModule.showHudInfo ~= nil then
        Log:trace("Animal:showInfo: the type's HUD lines (farmId=%s uniqueId=%s)", tostring(self.farmId),
            tostring(self.uniqueId))
        typeModule.showHudInfo(self, box)
    end

    if self.gender ~= nil and self.gender == "female" and subType.supportsReproduction then
        box:addLine(g_i18n:getText("infohud_reproduction"), string.format("%d%%", self.reproduction))


        local pregnancy = self.pregnancy

        if pregnancy ~= nil and pregnancy.pregnancies and #pregnancy.pregnancies > 0 then
            box:addLine(g_i18n:getText("rl_ui_pregnancyExpecting"),
                string.format("%s %s", #pregnancy.pregnancies,
                    g_i18n:getText("rl_ui_pregnancy" .. (#pregnancy.pregnancies == 1 and "Baby" or "Babies"))))
            box:addLine(g_i18n:getText("rl_ui_pregnancyExpected"),
                string.format("%s/%s/%s", pregnancy.expected.day, pregnancy.expected.month,
                    pregnancy.expected.year + RLConstants.START_YEAR.FULL))
        end


        local healthFactor = self:getHealthFactor()
        local text = yesText

        if self.age < subType.reproductionMinAgeMonth then
            text = g_i18n:getText("rl_ui_tooYoung")
        elseif self.isParent and self.monthsSinceLastBirth <= 2 then
            text = g_i18n:getText("rl_ui_recoveringLastBirth")
        elseif self.clusterSystem ~= nil and not RealisticLivestock.hasMaleAnimalInPen(self.clusterSystem.owner.spec_husbandryAnimals, name, self) and not self.isPregnant then
            text = g_i18n:getText("rl_ui_noMaleAnimal")
        elseif healthFactor < subType.reproductionMinHealth then
            text = g_i18n:getText("rl_ui_unhealthy")
        end

        Log:trace("Animal:showInfo: Can reproduce line (farmId=%s uniqueId=%s value=%s)", tostring(self.farmId),
            tostring(self.uniqueId), text)
        box:addLine(g_i18n:getText("rl_ui_canReproduce"), text)

        if self.age >= subType.reproductionMinAgeMonth then box:addLine(g_i18n:getText("rl_ui_pregnant"),
                self.isPregnant and yesText or noText) end

        if self.isPregnant then box:addLine(g_i18n:getText("rl_ui_impregnatedBy"),
                (self.impregnatedBy ~= nil and self.impregnatedBy.uniqueId ~= "-1") and self.impregnatedBy.uniqueId or
                g_i18n:getText("rl_ui_unknown")) end
    elseif self.gender ~= nil and self.gender == "male" and subType.reproductionMinAgeMonth ~= nil and self.age >= subType.reproductionMinAgeMonth then
        if self:getIsInfertile() then
            Log:trace("Animal:showInfo: no impregnatable line for an infertile male (farmId=%s uniqueId=%s)",
                tostring(self.farmId), tostring(self.uniqueId))
        else
            local monotonicHour = g_currentMission.environment:getMonotonicHour()
            if self.numImpregnatableAnimals == nil or (self.lastNumImpregnatableAnimalsUpdate ~= nil and monotonicHour >= self.lastNumImpregnatableAnimalsUpdate + 1) then
                self.lastNumImpregnatableAnimalsUpdate = monotonicHour
                self.numImpregnatableAnimals = self:getNumberOfImpregnatableFemalesForMale()
            end

            box:addLine(g_i18n:getText("rl_ui_maleNumImpregnatable"), string.format("%s", self.numImpregnatableAnimals or 0))
        end
    end

    box:addLine(g_i18n:getText("rl_ui_value"), g_i18n:formatMoney(self:getSellPrice(), 2, true, true))

    if self.isCastrated then box:addLine(g_i18n:getText("rl_ui_castrated"), g_i18n:getText("rl_ui_yes")) end
end

--- Add the genetics lines to the look-at box: Overall on the raw genes, Fertility as the animal can use it.
--- @param box table info box taking addLine(label, value)
--- @return nil
function Animal:showGeneticsInfo(box)
    local genetics = self.genetics
    local metabolism = genetics.metabolism
    local typeIndex = self.animalTypeIndex


    local overallGenetics = metabolism + genetics.quality + genetics.health + genetics.fertility +
    (genetics.productivity ~= nil and genetics.productivity or 0)
    local bestGenetics = 1.75 + 1.75 + 1.75 + 1.75 + (genetics.productivity ~= nil and 1.75 or 0)
    local qualityText = "extremelyBad"
    local geneticsFactor = overallGenetics / bestGenetics

    if geneticsFactor >= 0.95 then
        qualityText = "extremelyGood"
    elseif geneticsFactor >= 0.8 then
        qualityText = "veryGood"
    elseif geneticsFactor >= 0.65 then
        qualityText = "good"
    elseif geneticsFactor >= 0.35 then
        qualityText = "average"
    elseif geneticsFactor >= 0.2 then
        qualityText = "bad"
    elseif geneticsFactor >= 0.05 then
        qualityText = "veryBad"
    end

    box:addLine("rl_ui_overall", "rl_ui_genetics_" .. qualityText)

    if metabolism >= 1.65 then
        qualityText = "extremelyHigh"
    elseif metabolism >= 1.4 then
        qualityText = "veryHigh"
    elseif metabolism >= 1.1 then
        qualityText = "high"
    elseif metabolism >= 0.9 then
        qualityText = "average"
    elseif metabolism >= 0.7 then
        qualityText = "low"
    elseif metabolism >= 0.35 then
        qualityText = "veryLow"
    else
        qualityText = "extremelyLow"
    end

    box:addLine(g_i18n:getText("rl_ui_metabolism"), "rl_ui_genetics_" .. qualityText)

    local health = genetics.health

    if health >= 1.65 then
        qualityText = "extremelyHigh"
    elseif health >= 1.4 then
        qualityText = "veryHigh"
    elseif health >= 1.1 then
        qualityText = "high"
    elseif health >= 0.9 then
        qualityText = "average"
    elseif health >= 0.7 then
        qualityText = "low"
    elseif health >= 0.35 then
        qualityText = "veryLow"
    else
        qualityText = "extremelyLow"
    end

    box:addLine(g_i18n:getText("rl_ui_health"), "rl_ui_genetics_" .. qualityText)

    local fertility = RLGenetics.effectiveFertility(genetics, self.isCastrated)
    Log:trace("Animal:showGeneticsInfo: uniqueId=%s castrated=%s fertility=%s",
        tostring(self.uniqueId), tostring(self.isCastrated), tostring(fertility))

    if fertility >= 1.65 then
        qualityText = "extremelyHigh"
    elseif fertility >= 1.4 then
        qualityText = "veryHigh"
    elseif fertility >= 1.1 then
        qualityText = "high"
    elseif fertility >= 0.9 then
        qualityText = "average"
    elseif fertility >= 0.7 then
        qualityText = "low"
    elseif fertility >= 0.35 then
        qualityText = "veryLow"
    elseif fertility > 0 then
        qualityText = "extremelyLow"
    else
        qualityText = "infertile"
    end

    box:addLine(g_i18n:getText("rl_ui_fertility"), "rl_ui_genetics_" .. qualityText)

    local meat = genetics.quality

    if meat >= 1.65 then
        qualityText = "extremelyHigh"
    elseif meat >= 1.4 then
        qualityText = "veryHigh"
    elseif meat >= 1.1 then
        qualityText = "high"
    elseif meat >= 0.9 then
        qualityText = "average"
    elseif meat >= 0.7 then
        qualityText = "low"
    elseif meat >= 0.35 then
        qualityText = "veryLow"
    else
        qualityText = "extremelyLow"
    end

    box:addLine(g_i18n:getText("rl_ui_meat"), "rl_ui_genetics_" .. qualityText)

    if genetics.productivity ~= nil then
        local productivity = genetics.productivity

        if productivity >= 1.65 then
            qualityText = "extremelyHigh"
        elseif productivity >= 1.4 then
            qualityText = "veryHigh"
        elseif productivity >= 1.1 then
            qualityText = "high"
        elseif productivity >= 0.9 then
            qualityText = "average"
        elseif productivity >= 0.7 then
            qualityText = "low"
        elseif productivity >= 0.35 then
            qualityText = "veryLow"
        else
            qualityText = "extremelyLow"
        end

        if typeIndex == AnimalType.COW then box:addLine(g_i18n:getText("rl_ui_milk"), "rl_ui_genetics_" .. qualityText) end
        if typeIndex == AnimalType.SHEEP then box:addLine(g_i18n:getText((self.subType == "GOAT" or self.subType == "RAM_GOAT") and "rl_ui_milk" or "rl_ui_wool"), "rl_ui_genetics_" .. qualityText) end
        if typeIndex == AnimalType.CHICKEN then box:addLine(g_i18n:getText("rl_ui_eggs"),
                "rl_ui_genetics_" .. qualityText) end
        if typeIndex == AnimalType.ALPACA then box:addLine(g_i18n:getText("rl_ui_fleece"),
                "rl_ui_genetics_" .. qualityText) end
        Log:trace("showGeneticsInfo: uniqueId=%s type=%s productivity row quality=%s", tostring(self.uniqueId),
            tostring(typeIndex), tostring(qualityText))
    end
end

--- Genetics rows for the animal info pane; the productivity row is titled by type (milk, wool, fleece or eggs).
--- @return table texts list of { title, text } rows, empty when the animal has no genetics
function Animal:addGeneticsInfo()
    local texts = {}

    local genetics = self.genetics
    if genetics == nil then return {} end

    local text = {}

    local metabolism = genetics.metabolism
    local overallGenetics = metabolism + genetics.quality + genetics.health + genetics.fertility +
    (genetics.productivity ~= nil and genetics.productivity or 0)
    local bestGenetics = 1.75 + 1.75 + 1.75 + 1.75 + (genetics.productivity ~= nil and 1.75 or 0)
    local qualityText = "extremelyBad"
    local geneticsFactor = overallGenetics / bestGenetics

    if geneticsFactor >= 0.95 then
        qualityText = "extremelyGood"
    elseif geneticsFactor >= 0.8 then
        qualityText = "veryGood"
    elseif geneticsFactor >= 0.6 then
        qualityText = "good"
    elseif geneticsFactor >= 0.4 then
        qualityText = "average"
    elseif geneticsFactor >= 0.2 then
        qualityText = "bad"
    elseif geneticsFactor >= 0.05 then
        qualityText = "veryBad"
    end

    text = {
        title = g_i18n:getText("rl_ui_overall"),
        text = "rl_ui_genetics_" .. qualityText
    }

    table.insert(texts, text)

    if metabolism >= 1.65 then
        qualityText = "extremelyHigh"
    elseif metabolism >= 1.4 then
        qualityText = "veryHigh"
    elseif metabolism >= 1.1 then
        qualityText = "high"
    elseif metabolism >= 0.9 then
        qualityText = "average"
    elseif metabolism >= 0.7 then
        qualityText = "low"
    elseif metabolism >= 0.35 then
        qualityText = "veryLow"
    else
        qualityText = "extremelyLow"
    end

    text = {
        title = g_i18n:getText("rl_ui_metabolism"),
        text = "rl_ui_genetics_" .. qualityText
    }

    table.insert(texts, text)

    local health = genetics.health

    if health >= 1.65 then
        qualityText = "extremelyHigh"
    elseif health >= 1.4 then
        qualityText = "veryHigh"
    elseif health >= 1.1 then
        qualityText = "high"
    elseif health >= 0.9 then
        qualityText = "average"
    elseif health >= 0.7 then
        qualityText = "low"
    elseif health >= 0.35 then
        qualityText = "veryLow"
    else
        qualityText = "extremelyLow"
    end

    text = {
        title = g_i18n:getText("rl_ui_health"),
        text = "rl_ui_genetics_" .. qualityText
    }

    table.insert(texts, text)

    local fertility = genetics.fertility

    if fertility >= 1.65 then
        qualityText = "extremelyHigh"
    elseif fertility >= 1.4 then
        qualityText = "veryHigh"
    elseif fertility >= 1.1 then
        qualityText = "high"
    elseif fertility >= 0.9 then
        qualityText = "average"
    elseif fertility >= 0.7 then
        qualityText = "low"
    elseif fertility >= 0.35 then
        qualityText = "veryLow"
    elseif fertility > 0 then
        qualityText = "extremelyLow"
    else
        qualityText = "infertile"
    end

    text = {
        title = g_i18n:getText("rl_ui_fertility"),
        text = "rl_ui_genetics_" .. qualityText
    }

    table.insert(texts, text)

    local meat = genetics.quality

    if meat >= 1.65 then
        qualityText = "extremelyHigh"
    elseif meat >= 1.4 then
        qualityText = "veryHigh"
    elseif meat >= 1.1 then
        qualityText = "high"
    elseif meat >= 0.9 then
        qualityText = "average"
    elseif meat >= 0.7 then
        qualityText = "low"
    elseif meat >= 0.35 then
        qualityText = "veryLow"
    else
        qualityText = "extremelyLow"
    end

    text = {
        title = g_i18n:getText("rl_ui_meat"),
        text = "rl_ui_genetics_" .. qualityText
    }

    table.insert(texts, text)

    if genetics.productivity ~= nil then
        local productivity = genetics.productivity

        if productivity >= 1.65 then
            qualityText = "extremelyHigh"
        elseif productivity >= 1.4 then
            qualityText = "veryHigh"
        elseif productivity >= 1.1 then
            qualityText = "high"
        elseif productivity >= 0.9 then
            qualityText = "average"
        elseif productivity >= 0.7 then
            qualityText = "low"
        elseif productivity >= 0.35 then
            qualityText = "veryLow"
        else
            qualityText = "extremelyLow"
        end

        local productivityTitle = ""
        if self.animalTypeIndex == AnimalType.COW then productivityTitle = g_i18n:getText("rl_ui_milk") end
        if self.animalTypeIndex == AnimalType.SHEEP then productivityTitle = g_i18n:getText((self.subType == "GOAT" or self.subType == "RAM_GOAT") and "rl_ui_milk" or "rl_ui_wool") end
        if self.animalTypeIndex == AnimalType.CHICKEN then productivityTitle = g_i18n:getText("rl_ui_eggs") end
        if self.animalTypeIndex == AnimalType.ALPACA then productivityTitle = g_i18n:getText("rl_ui_fleece") end
        Log:trace("addGeneticsInfo: uniqueId=%s type=%s productivity row title=%s", tostring(self.uniqueId),
            tostring(self.animalTypeIndex), tostring(productivityTitle))

        text = {
            title = productivityTitle,
            text = "rl_ui_genetics_" .. qualityText
        }

        table.insert(texts, text)
    end

    return texts
end

--- Add the monitor HUD lines (fee, health, weights, value, inputs, outputs) for a monitored animal.
---@param box table The HUD key/value box being filled.
function Animal:showMonitorInfo(box)
    if not self.monitor.active and not self.monitor.removed then return end

    local daysPerMonth = g_currentMission.environment.daysPerPeriod

    box:addLine(g_i18n:getText("rl_ui_monitorFee"),
        string.format(g_i18n:getText("rl_ui_feePerMonth"), g_i18n:formatMoney(self.monitor.fee, 2, true, true)))
    box:addLine(g_i18n:getText("infohud_health"), string.format("%d%%", self.health))

    if self.clusterSystem ~= nil and self.clusterSystem.owner.spec_husbandryMilk ~= nil and self.gender ~= nil and self.gender == "female" and self.age >= 12 then
        if self.isLactating ~= nil then box:addLine(g_i18n:getText("rl_ui_lactating"),
                self.isLactating and g_i18n:getText("rl_ui_yes") or g_i18n:getText("rl_ui_no")) end
    end

    box:addLine(g_i18n:getText("rl_ui_weight"),
        RLAnimalDisplayHelper.formatWeightWithNormal(self.weight or 0, self:getNormalWeight()))
    box:addLine(g_i18n:getText("rl_ui_valuePerKilo"),
        g_i18n:formatMoney(self:getSellPrice() / self.weight, 2, true, true))

    local litreUnit = g_i18n:getVolumeUnit()
    for fillType, amount in pairs(self.input) do
        box:addLine(g_i18n:getText("rl_ui_input_" .. fillType),
            RLAnimalDisplayHelper.formatAmountPerDay((amount * 24) / daysPerMonth, litreUnit))
    end

    local subType = self:getSubType()
    for fillType, amount in pairs(self.output) do
        local title

        if fillType == "pallets" then
            local pallets = subType ~= nil and subType.output ~= nil and subType.output.pallets or nil
            local fillTypeTitle = nil
            if pallets ~= nil and pallets.fillType ~= nil then
                fillTypeTitle = g_fillTypeManager:getFillTypeTitleByIndex(pallets.fillType)
            end
            local typeName = g_currentMission.animalSystem.typeIndexToName[self.animalTypeIndex]
            local text, isKey = RLAnimalTypeSupport.palletsOutputLabel(typeName, self.subType, fillTypeTitle)
            title = isKey and g_i18n:getText(text) or text
        else
            title = g_i18n:getText("rl_ui_output_" .. fillType)
        end

        local unit = RLAnimalDisplayHelper.getOutputUnit(subType, fillType)
        Log:trace("Animal:showMonitorInfo: uniqueId=%s output=%s unit='%s'",
            tostring(self.uniqueId), tostring(fillType), tostring(unit))
        box:addLine(title, RLAnimalDisplayHelper.formatAmountPerDay((amount * 24) / daysPerMonth, unit))
    end
end

--- The records a naming surface shows, as a fresh array in record order. Unlogged: the HUD calls it every frame.
---@return table visible A new array of the records `Disease.isVisibleToPlayer` admits; empty when none.
function Animal:getVisibleDiseases()
    local visible = {}

    if self.diseases == nil then return visible end

    for _, disease in ipairs(self.diseases) do
        if Disease.isVisibleToPlayer(disease) then table.insert(visible, disease) end
    end

    return visible
end

--- Add one HUD line per record a player may see. Unlogged: the HUD calls it every frame.
---@param box table The HUD key/value box being filled.
function Animal:showDiseasesInfo(box)
    for _, disease in ipairs(self:getVisibleDiseases()) do disease:showInfo(box) end
end

function Animal:getFillTypeTitle()
    return g_fillTypeManager:getFillTypeTitleByIndex(self:getSubType().fillTypeIndex)
end

function Animal:getHealthFactor() return AnimalHealth.getHealthFactor(self) end

-- Fertility/reproduction delegates -> AnimalReproduction module
function Animal:getReproductionFactor() return AnimalReproduction.getReproductionFactor(self) end

function Animal:getSupportsReproduction() return AnimalReproduction.getSupportsReproduction(self) end

function Animal:getCanReproduce() return AnimalReproduction.getCanReproduce(self) end

function Animal:updateHealth(foodFactor) AnimalHealth.updateHealth(self, foodFactor) end

--- The normal weight for this animal's live (fractional) age on its weight-for-age curve.
---@return number normalWeight kg; 0 or below only for a pack subtype whose target is not above its birth weight
function Animal:getNormalWeight()
    local liveAge = (self.age or 0) + RLCalendar.getMonthFraction(g_currentMission.environment, self.birthday)
    local normalWeight = RLWeightCurve.weightAt(self:getSubType(), self.targetWeight, liveAge,
        self.genetics.metabolism, self.isCastrated)
    Log:trace("Animal:getNormalWeight: farmId=%s uniqueId=%s age=%s -> %s", tostring(self.farmId),
        tostring(self.uniqueId), tostring(liveAge), tostring(normalWeight))
    return normalWeight
end

-- The disease multiplier scales positive gain only; the correction and starvation loss are never scaled.
--- One hour toward the weight-for-age curve, losing weight below the health threshold; then the health trim.
---@param foodFactor number The pen's raw 0..1 food factor
function Animal:updateWeight(foodFactor)
    local subType = self:getSubType()
    local environment = g_currentMission.environment
    local age = self.age + RLCalendar.getMonthFraction(environment, self.birthday)

    local inMilkPen = self.clusterSystem ~= nil and self.clusterSystem.owner ~= nil
        and self.clusterSystem.owner.spec_husbandryMilk ~= nil
    local lactation = (inMilkPen and self.isLactating) and 0.75 or 1

    local weight, detail = RLWeightCurve.stepHour({
        subType = subType, targetWeight = self.targetWeight, weight = self.weight, age = age,
        metabolism = self.genetics.metabolism, isCastrated = self.isCastrated, food = foodFactor,
        daysPerPeriod = environment.daysPerPeriod, lactation = lactation,
    }, function()
        local multipliers, contributors = self:getDiseaseMultipliers("updateWeight")
        if multipliers == nil then return nil end
        if contributors > 0 then
            Log:trace("updateWeight: animal=%s/%s disease weightGain=%s (contributors=%s)", tostring(self.farmId),
                tostring(self.uniqueId), tostring(multipliers.weightGain), tostring(contributors))
        end
        return multipliers.weightGain
    end)

    if detail.gain > 0 then
        Log:trace("updateWeight: animal=%s/%s gain=%s (slope=%s catchUp=%s pace=%s food=%s->%s lactation=%s) curve=%s",
            tostring(self.farmId), tostring(self.uniqueId), tostring(detail.gain), tostring(detail.slope),
            tostring(detail.catchUp), tostring(detail.pace), tostring(foodFactor), tostring(detail.foodScale),
            tostring(lactation), tostring(detail.curve))
    else
        Log:trace("updateWeight: animal=%s/%s no gain (slope=%s catchUp=%s pace=%s food=%s->%s) curve=%s",
            tostring(self.farmId), tostring(self.uniqueId), tostring(detail.slope), tostring(detail.catchUp),
            tostring(detail.pace), tostring(foodFactor), tostring(detail.foodScale), tostring(detail.curve))
    end

    if detail.correction > 0 then
        Log:trace("updateWeight: animal=%s/%s over curve, correction=%s (weight=%s curve=%s)",
            tostring(self.farmId), tostring(self.uniqueId), tostring(detail.correction), tostring(self.weight),
            tostring(detail.curve))
    end

    if detail.share > 0 then
        Log:trace("updateWeight: animal=%s/%s/%s typeIndex=%s starving (%s), food=%s threshold=%s share=%s"
            .. " weight=%s targetWeight=%s pace=%s loss=%s floor=%s", tostring(self.farmId), tostring(self.uniqueId),
            tostring(self.birthday.country), tostring(self.animalTypeIndex), detail.starvationOutcome,
            tostring(foodFactor), tostring(detail.threshold), tostring(detail.share), tostring(self.weight),
            tostring(self.targetWeight), tostring(detail.pace), tostring(detail.starvation),
            tostring(RLWeightCurve.starvationFloor(detail.curve)))
    end

    self.weight = weight

    local trim = RLWeightCurve.healthTrim(self.weight, detail.curve)
    if trim > 0 then
        local healthBefore = self.health
        self.health = math.clamp(self.health - trim, 0, 100)
        Log:trace("updateWeight: animal=%s/%s under the trim weight %s, health %s -> %s",
            tostring(self.farmId), tostring(self.uniqueId), tostring(RLWeightCurve.healthTrimWeight(detail.curve)),
            tostring(healthBefore), tostring(self.health))
    end
end

--- Advance post-birth recovery by one period: bump monthsSinceLastBirth and,
--- once it reaches the lactation cutoff, stop lactating. Pure and deterministic
--- -- reads/writes only these two fields, touches no game state and sets no
--- dirty flag -- so MP clients can run it locally in lockstep with the server,
--- the same property that lets aging run client-side. The isLactating flip is
--- one-directional at >= 10; re-enabling lactation is AnimalBirthEvent's job.
--- @see RealisticLivestock_PlaceableHusbandryAnimals.onPeriodChanged (client branch)
function Animal:advanceRecoveryPeriod()
    -- A legacy/corrupt savegame may carry a nil counter (Animal.new coerces it to
    -- 0); guard so the +1 cannot throw on a peer that bypassed those defaults.
    if self.monthsSinceLastBirth == nil then self.monthsSinceLastBirth = 0 end

    self.monthsSinceLastBirth = self.monthsSinceLastBirth + 1

    if self.isLactating and self.monthsSinceLastBirth >= 10 then
        self.isLactating = false
    end

    Log:trace("advanceRecoveryPeriod: uniqueId=%s monthsSinceLastBirth=%d isLactating=%s",
        tostring(self.uniqueId), self.monthsSinceLastBirth, tostring(self.isLactating))
end

--- Advance this animal's per-period state. Recovery only; disease runs on the daily tick.
function Animal:onPeriodChanged()
    self:advanceRecoveryPeriod()
end


-- ONE setDirty per animal per tick however many transitions land: the flag is per-container. A
-- countdown step does not flag, except the one that enters the due window, so clients answer due.
-- The flag leads every write this function makes; the driver's own writes precede it.
--- Advance each non-genetic record one daily tick, roll an affected genetic record's death, and apply the result.
---@param daysPerPeriod number The environment's configured days per period, 1..28.
---@return boolean died True when a record killed this animal on this tick.
---@return number treatmentCost The pen's share of this animal's treatment fees this tick.
function Animal:onDiseaseTick(daysPerPeriod)
    local INSTRUCTION = RLDiseaseProgression.INSTRUCTION
    local STATE = RLDiseaseRecord.STATE

    local totalTreatmentCost = 0
    local geneticSkips = 0
    local flagged = false
    local died = false

    -- Guarded so it cannot fire twice, and called BEFORE the write it protects.
    ---@return nil
    local function flagOnce()
        if not flagged then
            self:setDirty()
            flagged = true
        end
    end

    for i = #self.diseases, 1, -1 do
        local disease = self.diseases[i]

        -- The record's own copy, which is what every other SEIR consumer reads. A genetic record
        -- skips the driver, so its state never moves and it is never removed. GENETIC only: a
        -- `management` record rides along as SEIR like an infectious one.
        if disease.archetype == "genetic" then
            geneticSkips = geneticSkips + 1

            -- An affected record rolls its own death and a carrier never does; deaths off SKIPS the roll.
            if disease.isCarrier ~= true and self.deathEnabled then
                local result, hazard = RLDiseaseGenetics.rollAffectedDeath(disease.model, daysPerPeriod)

                if result == RLDiseaseGenetics.DEATH_RESULT.DIED then
                    flagOnce()
                    died = true

                    Log:debug("onDiseaseTick: an affected genetic record killed the animal (disease=%s "
                        .. "hazard=%s farmId=%s uniqueId=%s)", tostring(disease.title), tostring(hazard),
                        tostring(self.farmId), tostring(self.uniqueId))

                    self:die("rl_death_disease")

                    -- The fee accrued earlier in this loop is KEPT, as on the SEIR death exit below.
                    return died, totalTreatmentCost
                end

                Log:trace("onDiseaseTick: an affected genetic record survived its roll (disease=%s "
                    .. "hazard=%s farmId=%s uniqueId=%s)", tostring(disease.title), tostring(hazard),
                    tostring(self.farmId), tostring(self.uniqueId))
            elseif disease.isCarrier ~= true then
                Log:trace("onDiseaseTick: deaths off, skipping the affected genetic roll (disease=%s "
                    .. "farmId=%s uniqueId=%s)", tostring(disease.title), tostring(self.farmId),
                    tostring(self.uniqueId))
            else
                Log:trace("onDiseaseTick: a genetic carrier never rolls a death (disease=%s farmId=%s "
                    .. "uniqueId=%s)", tostring(disease.title), tostring(self.farmId), tostring(self.uniqueId))
            end
        else
            local stateBefore = disease.state
            local runningBefore = disease.treatmentRunning
            local counterBefore = disease.treatmentMonthsRemaining
            local immunityBefore = disease.immunityMonthsRemaining

            local instruction, treatmentCost, treatmentResult =
                disease:onDayChanged(self, self.deathEnabled, daysPerPeriod)

            -- No per-title switch: a client would be stale when the title is switched back on.
            if RLDiseaseVaccination.entersDueWindow(stateBefore, immunityBefore, disease, disease.model) then
                flagOnce()

                Log:debug("onDiseaseTick: protection entered the due window, flagged (disease=%s months %s -> %s "
                    .. "farmId=%s uniqueId=%s)", tostring(disease.title), tostring(immunityBefore),
                    tostring(disease.immunityMonthsRemaining), tostring(self.farmId), tostring(self.uniqueId))
            end

            totalTreatmentCost = totalTreatmentCost + treatmentCost

            -- A course is over exactly when a running counter reached 0, which is the one
            -- write `advanceTreatment` makes on every completion. A RELIEVED or FAILED
            -- completion leaves the state alone, so state alone cannot see it.
            local courseEnded = runningBefore == true and counterBefore ~= 0
                and disease.treatmentMonthsRemaining == 0

            -- Keyed on the record's state, not on the tick's outcome: a record that ENTERED
            -- already RECOVERED never reports a transition and must still be cleared, or it
            -- renders "Being treated" for its whole immunity window with no way to clear it.
            -- A DEAD record deliberately keeps its flag, as the death exit keeps its counters.
            if disease.treatmentRunning and (disease.state == STATE.RECOVERED or courseEnded) then
                flagOnce()
                disease.treatmentRunning = false

                Log:debug("onDiseaseTick: treatment course ended, flag cleared (disease=%s "
                    .. "state=%s farmId=%s uniqueId=%s)",
                    tostring(disease.title), tostring(disease.state),
                    tostring(self.farmId), tostring(self.uniqueId))

                -- Keyed on the driver's result: a failed cure and a completed relief look alike on
                -- the record. A failed course that recovers naturally on the same tick announces as
                -- a cure below instead.
                if treatmentResult == RLDiseaseRecord.TREATMENT_RESULT.FAILED
                    and disease.state == STATE.INFECTIOUS then
                    self:addMessage("DISEASE_TREATMENT_FAILED", { disease.model.name })

                    Log:debug("onDiseaseTick: treatment course failed, DISEASE_TREATMENT_FAILED posted "
                        .. "(disease=%s farmId=%s uniqueId=%s)", tostring(disease.title),
                        tostring(self.farmId), tostring(self.uniqueId))
                else
                    Log:trace("onDiseaseTick: course ended, no failure post (result=%s state=%s disease=%s "
                        .. "farmId=%s uniqueId=%s)", tostring(treatmentResult), tostring(disease.state),
                        tostring(disease.title), tostring(self.farmId), tostring(self.uniqueId))
                end
            end

            if disease.state ~= stateBefore then
                flagOnce()

                Log:debug("onDiseaseTick: record moved %s -> %s (disease=%s farmId=%s uniqueId=%s)",
                    tostring(stateBefore), tostring(disease.state), tostring(disease.title),
                    tostring(self.farmId), tostring(self.uniqueId))

                -- Symptom onset is when a player first learns of the disease, so the contraction
                -- message posts here. It posts in this record's own iteration, so it precedes a
                -- death that a record processed later in this loop causes.
                if stateBefore == STATE.EXPOSED and disease.state ~= STATE.EXPOSED then
                    self:addMessage("DISEASE_CONTRACTED", { disease.model.name })

                    Log:debug("onDiseaseTick: symptoms showed, contraction announced (disease=%s state=%s "
                        .. "farmId=%s uniqueId=%s)", tostring(disease.title), tostring(disease.state),
                        tostring(self.farmId), tostring(self.uniqueId))
                end

                -- Keyed on the transition, so an immune record announces once rather than every
                -- tick; a completed cure and a natural recovery both land here.
                if disease.state == STATE.RECOVERED then
                    self:addMessage("DISEASE_CURED", { disease.model.name })

                    Log:debug("onDiseaseTick: record recovered, DISEASE_CURED posted (disease=%s from=%s "
                        .. "farmId=%s uniqueId=%s)", tostring(disease.title), tostring(stateBefore),
                        tostring(self.farmId), tostring(self.uniqueId))
                end
            end

            if instruction == INSTRUCTION.REMOVE then
                flagOnce()
                -- BY INDEX: `removeDisease` walks pairs and takes the first title match, so a
                -- title-keyed dispatch from this reverse loop could remove a different record.
                table.remove(self.diseases, i)

                Log:debug("onDiseaseTick: immunity expired, record removed (disease=%s "
                    .. "farmId=%s uniqueId=%s remaining=%d)",
                    tostring(disease.title), tostring(self.farmId), tostring(self.uniqueId),
                    #self.diseases)

            elseif instruction == INSTRUCTION.DIED then
                flagOnce()
                died = true

                Log:debug("onDiseaseTick: record killed the animal (disease=%s farmId=%s "
                    .. "uniqueId=%s)", tostring(disease.title), tostring(self.farmId),
                    tostring(self.uniqueId))

                self:die("rl_death_disease")

                -- The fee accrued earlier in this loop is KEPT: those ticks were served.
                return died, totalTreatmentCost

            elseif instruction == INSTRUCTION.NONE then
                Log:trace("onDiseaseTick: nothing applied, the record stays attached "
                    .. "(disease=%s state=%s farmId=%s uniqueId=%s)",
                    tostring(disease.title), tostring(disease.state),
                    tostring(self.farmId), tostring(self.uniqueId))
            end
        end
    end

    if geneticSkips > 0 then
        Log:debug("onDiseaseTick: skipped %d genetic record(s) (farmId=%s uniqueId=%s)",
            geneticSkips, tostring(self.farmId), tostring(self.uniqueId))
    end

    Log:trace("onDiseaseTick: done (records=%d skipped=%d flagged=%s cost=%s farmId=%s uniqueId=%s)",
        #self.diseases, geneticSkips, tostring(flagged), tostring(totalTreatmentCost),
        tostring(self.farmId), tostring(self.uniqueId))

    return died, totalTreatmentCost
end

--- One day for this animal: aging, reproduction and death; a nil date reads today's calendar date.
---@param spec table|nil owning husbandry or trailer spec; nil for a pool animal
---@param isServer boolean whether this peer is the server
---@param day number|nil calendar day of the month, or nil to read the environment
---@param month number|nil calendar month
---@param year number|nil calendar year
---@param currentDayInPeriod number|nil environment day within the period
---@param daysPerPeriod number|nil environment days per period
---@param isSaleAnimal boolean|nil true for a sale or AI pool animal
---@return number children
---@return number deadAnimals
---@return number childrenSold
---@return number childrenSoldAmount
---@return number lowHealthDeath
---@return number oldDeath
---@return number randomDeath
---@return number randomDeathMoney
function Animal:onDayChanged(spec, isServer, day, month, year, currentDayInPeriod, daysPerPeriod, isSaleAnimal)
    self:setRecentlyBoughtByAI(false)

    local birthday = self.birthday

    if day == nil then
        local environment = g_currentMission.environment
        currentDayInPeriod = environment.currentDayInPeriod
        daysPerPeriod = environment.daysPerPeriod
        day, month, year = RLCalendar.getDate(environment)

        Log:trace("Animal:onDayChanged: no date passed, read %s/%s/%s (farmId=%s uniqueId=%s)",
            tostring(day), tostring(month), tostring(year), tostring(self.farmId), tostring(self.uniqueId))
    end


    if birthday ~= nil and birthday.lastAgeMonth ~= month then
        if birthday.day <= day or currentDayInPeriod == daysPerPeriod then
            self:increaseAge()
            self.birthday.lastAgeMonth = month
        end
    elseif birthday == nil and day == 1 then
        self:increaseAge()
    end


    self:onTypeDayChanged(isSaleAnimal)

    -- Reproduction: insemination resolution, pregnancy progression, natural conception
    local children, deadAnimals, childrenSold, childrenSoldAmount =
        AnimalReproduction.processDaily(self, spec, day, month, year, isSaleAnimal, currentDayInPeriod, daysPerPeriod)

    -- Death evaluation: low health -> old age -> random accidents (with AnimalDeathEvent broadcast)
    local lowHealthDeath, oldDeath, randomDeath, randomDeathMoney =
        AnimalHealth.evaluateDaily(self, spec, daysPerPeriod)

    return children, deadAnimals, childrenSold, childrenSoldAmount, lowHealthDeath, oldDeath, randomDeath,
        randomDeathMoney
end

--- Run the type's daily hook for this animal; a sale or AI pool animal skips it.
--- @param isSaleAnimal boolean|nil true for a sale or AI pool animal
function Animal:onTypeDayChanged(isSaleAnimal)
    if isSaleAnimal then
        Log:trace("Animal:onTypeDayChanged: sale animal, no daily hook (farmId=%s uniqueId=%s)", tostring(self.farmId),
            tostring(self.uniqueId))
        return
    end

    local typeModule = self:getTypeModule()
    if typeModule ~= nil and typeModule.onDayChanged ~= nil then
        Log:trace("Animal:onTypeDayChanged: the type's daily hook (farmId=%s uniqueId=%s)", tostring(self.farmId),
            tostring(self.uniqueId))
        typeModule.onDayChanged(self)
    end
end

--- The per-type behaviour entry for this animal's type name, or nil when its type has none.
--- @return table|nil typeModule
function Animal:getTypeModule()
    return RLAnimalTypeModules.get(g_currentMission.animalSystem.typeIndexToName[self.animalTypeIndex])
end

-- Reproduction delegates -> AnimalReproduction module
--- Make this female pregnant; `day` (the conception day) sets the due day, nil draws one.
--- @param childNum number offspring count
--- @param month number calendar month
--- @param year number calendar year
--- @param father table|nil father data, nil to pick a male in the pen
--- @param day number|nil conception day of the month
function Animal:createPregnancy(childNum, month, year, father, day)
    AnimalReproduction.createPregnancy(self, childNum, month, year, father, day)
end

function Animal:generateRandomOffspring() return AnimalReproduction.generateRandomOffspring(self) end

function Animal:reproduce(spec, day, month, year, isSaleAnimal) return AnimalReproduction.reproduce(self, spec, day,
        month, year, isSaleAnimal) end

function Animal:getAnimalTypeIndex()
    return g_currentMission.animalSystem:getTypeIndexBySubTypeIndex(self.subTypeIndex)
end

-- Health/death delegates -> AnimalHealth module
function Animal:die(reason) AnimalHealth.die(self, reason) end

function Animal:calculateLowHealthDailyAnimalDeaths() return AnimalHealth.calculateLowHealthDailyAnimalDeaths(self) end

function Animal:calculateOldAgeMonthlyAnimalDeaths(daysPerPeriod) return AnimalHealth.calculateOldAgeMonthlyAnimalDeaths(
        self, daysPerPeriod) end

function Animal:calculateRandomMonthlyAnimalDeaths(spec, daysPerPeriod) return AnimalHealth.calculateRandomMonthlyAnimalDeaths(
        self, spec, daysPerPeriod) end

-- ##################################
--             HORSES
-- (implementations in AnimalHorse.lua)
-- ##################################

--- Canonical horse type check. Use this instead of string-matching self.subType.
--- @return boolean true if this animal is a horse (any subtype: HORSE, STALLION, etc.)
function Animal:isHorse() return self.animalTypeIndex == AnimalType.HORSE end

--- The health change factor: the type's health hook when it answers (an alpaca with fleece data), else the horse's.
--- @param foodFactor number food factor, 0-1
--- @return number factor
function Animal:getHealthChangeFactor(foodFactor)
    local typeModule = self:getTypeModule()
    if typeModule ~= nil and typeModule.getHealthFoodFactor ~= nil then
        local factor = typeModule.getHealthFoodFactor(self, foodFactor)
        if factor ~= nil then
            Log:trace("Animal:getHealthChangeFactor: the type's health hook (farmId=%s uniqueId=%s) -> %s",
                tostring(self.farmId), tostring(self.uniqueId), tostring(factor))
            return factor
        end
    end
    return AnimalHorse.getHealthChangeFactor(self, foodFactor)
end

function Animal:getFitnessFactor() return AnimalHorse.getFitnessFactor(self) end

function Animal:changeFitness(delta) AnimalHorse.changeFitness(self, delta) end

function Animal:getRidingFactor() return AnimalHorse.getRidingFactor(self) end

function Animal:setRiding(riding) AnimalHorse.setRiding(self, riding) end

function Animal:resetRiding() AnimalHorse.resetRiding(self) end

function Animal:changeRiding(delta) AnimalHorse.changeRiding(self, delta) end

function Animal:getDirtFactor() return AnimalHorse.getDirtFactor(self) end

function Animal:changeDirt(delta) AnimalHorse.changeDirt(self, delta) end

-- ##################################
--             ALPACAS
-- (implementations in AnimalAlpaca.lua)
-- ##################################

--- @return number factor happiness as 0-1
function Animal:getHappinessFactor() return AnimalAlpaca.getHappinessFactor(self) end

--- @param delta number happiness points to add, clamped to 0-100
function Animal:changeHappiness(delta) AnimalAlpaca.changeHappiness(self, delta) end

--- @return number fleeceState the stored fleece state, 0-100
function Animal:getFleeceState() return AnimalAlpaca.getFleeceState(self) end

--- @param delta number fleece points to add, clamped to 0-100
function Animal:changeFleeceState(delta) AnimalAlpaca.changeFleeceState(self, delta) end

--- @return number|nil dailyHikingTime the subtype's daily hiking time in milliseconds
function Animal:getDailyHikingTime() return AnimalAlpaca.getDailyHikingTime(self) end

--- @return boolean canBeLed true when the leash may lead this animal (an alpaca old enough)
function Animal:getCanBeLed() return AnimalAlpaca.getCanBeLed(self) end

--- @return string|nil filename the led-alpaca vehicle file, nil for every animal the leash ignores
function Animal:getLeashableFilename() return AnimalAlpaca.getLeashableFilename(self) end

--- @return number timePerPoint walking milliseconds per happiness point, 0 without hiking data
function Animal:getHikingTimePerHappinessPoint() return AnimalAlpaca.getHikingTimePerHappinessPoint(self) end

--- A worker method's answer through the type's hook of that name: true only when the hook answers true.
--- @param animal table Animal instance
--- @param hookName string the worker method's name
--- @return boolean answer
local function workerAnswer(animal, hookName)
    local typeModule = animal:getTypeModule()
    local hook = typeModule ~= nil and typeModule[hookName] or nil
    if hook == nil then
        Log:trace("Animal:%s: no type hook -> false (farmId=%s uniqueId=%s)", hookName, tostring(animal.farmId),
            tostring(animal.uniqueId))
        return false
    end
    return hook(animal) == true
end

--- @return boolean supported true when the animal worker's riding or leading task can exercise this animal
function Animal:getSupportsExercise() return workerAnswer(self, "getSupportsExercise") end

--- @return boolean needed true when the riding or leading task has work on this animal
function Animal:getNeedsExercise() return workerAnswer(self, "getNeedsExercise") end

--- @return boolean applied true when the riding or leading task exercised this animal
function Animal:applyExercise() return workerAnswer(self, "applyExercise") end

--- @return boolean supported true when the animal worker's grooming task can groom this animal
function Animal:getSupportsGrooming() return workerAnswer(self, "getSupportsGrooming") end

--- @return boolean needed true when the grooming task has work on this animal
function Animal:getNeedsGrooming() return workerAnswer(self, "getNeedsGrooming") end

--- @return boolean applied true when the grooming task groomed this animal
function Animal:applyGrooming() return workerAnswer(self, "applyGrooming") end

--- @return boolean supported true when the animal worker's shearing task can shear this animal
function Animal:getSupportsShearing() return workerAnswer(self, "getSupportsShearing") end

--- @return boolean canBeSheared true when the shearing task has work on this animal
function Animal:getCanBeSheared() return workerAnswer(self, "getCanBeSheared") end

--- @return number amount the fleece a shearing yields from this animal, 0 without fleece data
function Animal:getFleeceAmount() return AnimalAlpaca.getFleeceAmount(self) end

--- @param state number the fleece state to set, clamped to 0-100
function Animal:setFleeceState(state) AnimalAlpaca.setFleeceState(self, state) end

--- Fold this animal's diseases into one value; nil stays nil.
--- @param animal table Animal instance
--- @param value number|nil the value
--- @return number|nil folded
local function foldDiseases(animal, value)
    if value == nil then return nil end
    for _, disease in ipairs(animal.diseases) do value = disease:modifyValue(value) end
    return value
end

--- The value env and inputs of this animal, built once through RLAnimalValueInputs.build.
--- @param animal table Animal instance
--- @return table env { subType, animalType, valueData, monthFraction, fillTypeManager, typeModule }
--- @return table inputs the value inputs
local function buildValueInputs(animal)
    local animalSystem = g_currentMission.animalSystem
    local subType = animal:getSubType()
    local env = {
        subType = subType,
        animalType = animalSystem.types[animal.animalTypeIndex],
        valueData = RLValueData.get(subType, animalSystem),
        monthFraction = RLCalendar.getMonthFraction(g_currentMission.environment, animal.birthday),
        fillTypeManager = g_fillTypeManager,
        typeModule = animal:getTypeModule()
    }
    return env, RLAnimalValueInputs.build(animal, env)
end

--- The sale formula fallback for an animal with no meat value, disease-folded.
--- @param animal table Animal instance
--- @param inputs table the value inputs from buildValueInputs
--- @return number|nil value
local function foldedFallback(animal, inputs)
    return foldDiseases(animal, (RLAnimalValue.getMeatValue(nil, inputs)))
end

local VALUE_PARTS = { "meat", "breeding", "production" }

-- Recursion guard: animals whose pack adjustment is running; a nested value read of one gets RLRM's own values.
local adjustingAnimals = setmetatable({}, { __mode = "k" })

-- One WARNING per cause per map load; later occurrences log at DEBUG.
local warnedAdjustment = {}

--- Log a pack-adjustment fault: WARNING the first time per cause, DEBUG after.
--- @param cause string "raised", "noTable" or "badPart"
--- @param format string the log format
--- @param ... any the format arguments
local function warnAdjustment(cause, format, ...)
    if warnedAdjustment[cause] then
        Log:debug(format, ...)
        return
    end
    warnedAdjustment[cause] = true
    Log:warning(format .. " (further ones at DEBUG)", ...)
end

--- True for a value a pack may return: a finite number, 0 or above (NaN fails every comparison).
--- @param value any
--- @return boolean
local function isAcceptedValue(value)
    return type(value) == "number" and value >= 0 and value < math.huge
end

--- Hand RLRM's unfolded parts to RealisticLivestockAPI.adjustAnimalValues and write back what it may change.
--- @param animal table Animal instance
--- @param values table the getAllValues table; its meat, breeding and production cells are updated in place
local function applyPackAdjustment(animal, values)
    local api = RealisticLivestockAPI
    if api == nil then
        Log:trace("Animal:getValues: farmId=%s uniqueId=%s no RealisticLivestockAPI, no pack adjustment",
            tostring(animal.farmId), tostring(animal.uniqueId))
        return
    end

    if adjustingAnimals[animal] then
        Log:trace("Animal:getValues: farmId=%s uniqueId=%s recursion guard: read inside a pack adjustment, no hook",
            tostring(animal.farmId), tostring(animal.uniqueId))
        return
    end

    adjustingAnimals[animal] = true
    local ok, result = pcall(function()
        local plain = { meat = values.meat.value, breeding = values.breeding.value,
            production = values.production.value }
        return api.adjustAnimalValues(animal, plain, api.describeAnimal(animal))
    end)
    adjustingAnimals[animal] = nil
    if not ok or type(result) ~= "table" then
        warnAdjustment(ok and "noTable" or "raised",
            "Animal:getValues: farmId=%s uniqueId=%s a value adjustment %s, RLRM's values kept: %s",
            tostring(animal.farmId), tostring(animal.uniqueId), ok and "returned no table" or "raised",
            tostring(result))
        return
    end

    local rejected = {}
    for _, part in ipairs(VALUE_PARTS) do
        local cell, given = values[part], result[part]
        if cell.value == nil then
            if given ~= nil then
                Log:debug("Animal:getValues: farmId=%s uniqueId=%s %s ignored, RLRM has no %s value (%s)",
                    tostring(animal.farmId), tostring(animal.uniqueId), tostring(given), part, tostring(cell.reason))
            end
        elseif isAcceptedValue(given) then
            if given ~= cell.value then
                Log:trace("Animal:getValues: farmId=%s uniqueId=%s %s %s -> %s by a pack", tostring(animal.farmId),
                    tostring(animal.uniqueId), part, tostring(cell.value), tostring(given))
            end
            cell.value = given
        else
            table.insert(rejected, string.format("%s=%s", part, tostring(given)))
        end
    end
    if #rejected > 0 then
        warnAdjustment("badPart",
            "Animal:getValues: farmId=%s uniqueId=%s a value adjustment returned %s, RLRM's kept for each",
            tostring(animal.farmId), tostring(animal.uniqueId), table.concat(rejected, " "))
    end
end

--- Every value of this animal after any pack adjustment, the herd recomposed, disease-folded, plus best.
--- @return table values { meat, breeding, production, herd, best }; each part disease-folded, nil kept nil
function Animal:getValues()
    local env, inputs = buildValueInputs(self)
    local values = RLAnimalValue.getAllValues(env.valueData, inputs)

    applyPackAdjustment(self, values)
    local herdValue, herdReason, herdPart = RLAnimalValue.composeHerd(values.breeding.value,
        values.breeding.reason, values.production.value, inputs.careRole)
    values.herd = { value = herdValue, reason = herdReason, part = herdPart }

    local meat = foldDiseases(self, values.meat.value)
    local herd = foldDiseases(self, values.herd.value)
    values.meat.value = meat
    values.herd.value = herd
    values.breeding.value = foldDiseases(self, values.breeding.value)
    values.production.value = foldDiseases(self, values.production.value)

    -- Herd beats meat only when strictly higher; a missing value is never compared.
    if meat == nil and herd == nil then
        values.best = { value = foldedFallback(self, inputs), part = "meat" }
        Log:trace("Animal:getValues: farmId=%s uniqueId=%s no meat or herd value, sale formula fallback %s",
            tostring(self.farmId), tostring(self.uniqueId), tostring(values.best.value))
    elseif meat == nil or (herd ~= nil and herd > meat) then
        values.best = { value = herd, part = values.herd.part }
    else
        values.best = { value = meat, part = "meat" }
    end

    Log:trace("Animal:getValues: farmId=%s uniqueId=%s meat=%s breeding=%s production=%s herd=%s (%s) -> best %s %s",
        tostring(self.farmId), tostring(self.uniqueId), tostring(meat), tostring(values.breeding.value),
        tostring(values.production.value), tostring(herd), tostring(values.herd.part),
        tostring(values.best.part), tostring(values.best.value))
    return values
end

--- The sale price: the best of the meat value and the herd value, each disease-folded (Animal:getValues).
--- @return number price
function Animal:getSellPrice()
    return self:getValues().best.value
end

--- The meat value, disease-folded; with no meat value the folded sale formula fallback, never the herd value.
--- @return number|nil value
function Animal:getMeatValue()
    local meat = self:getValues().meat.value
    if meat ~= nil then
        Log:trace("Animal:getMeatValue: farmId=%s uniqueId=%s meat %s", tostring(self.farmId),
            tostring(self.uniqueId), tostring(meat))
        return meat
    end

    local _, inputs = buildValueInputs(self)
    local fallback = foldedFallback(self, inputs)
    Log:trace("Animal:getMeatValue: farmId=%s uniqueId=%s no meat value, sale formula fallback %s",
        tostring(self.farmId), tostring(self.uniqueId), tostring(fallback))
    return fallback
end

function Animal:getDailyRidingTime() return AnimalHorse.getDailyRidingTime(self) end

--- Whether this animal has no usable fertility: a castrated male or a stored gene of 0.
--- @return boolean isInfertile
function Animal:getIsInfertile()
    local fertility = RLGenetics.effectiveFertility(self.genetics, self.isCastrated)
    return fertility ~= nil and fertility <= 0
end

--- How many females in this male's pen he could impregnate now; 0 for an infertile male.
--- @return number count
function Animal:getNumberOfImpregnatableFemalesForMale()
    if self.gender == "female" or self.clusterSystem == nil then return 0 end

    if self:getIsInfertile() then
        Log:trace("Animal:getNumberOfImpregnatableFemalesForMale: infertile, counts 0 (farmId=%s uniqueId=%s)",
            tostring(self.farmId), tostring(self.uniqueId))
        return 0
    end

    local subType = self:getSubType()
    local animalType = self.animalTypeIndex

    if (subType.reproductionMinAgeMonth ~= nil and subType.reproductionMinAgeMonth > self.age) or ((animalType == AnimalType.COW and self.age >= 132) or (animalType == AnimalType.SHEEP and self.age >= 72) or (animalType == AnimalType.HORSE and self.age >= 300) or (animalType == AnimalType.CHICKEN and self.age >= 72) or (animalType == AnimalType.PIG and self.age >= 48)) then
        Log:trace("Animal:getNumberOfImpregnatableFemalesForMale: out of breeding age (farmId=%s uniqueId=%s age=%s)",
            tostring(self.farmId), tostring(self.uniqueId), tostring(self.age))
        return 0
    end

    local i = 0
    local id = self:getIdentifiers()

    for _, animal in ipairs(self.clusterSystem:getAnimals()) do
        if animal.gender == "male" or (animal.fatherId ~= nil and id == animal.fatherId) or animal.isPregnant then continue end

        local s = animal:getSubType()
        if s.reproductionMinAgeMonth == nil or s.reproductionMinAgeMonth > animal.age then continue end

        if subType.name == "BULL_WATERBUFFALO" then
            if s.name == "COW_WATERBUFFALO" then i = i + 1 end
        elseif subType.name == "RAM_GOAT" then
            if s.name == "GOAT" then i = i + 1 end
        elseif s.name ~= "GOAT" and s.name ~= "COW_WATERBUFFALO" then
            i = i + 1
        end
    end

    return i
end

function Animal.onSettingChanged(name, state)
    Animal[name] = state
end

--- Pure daily-food formula extracted from Animal:updateInput so both the live
--- path and the pen feed forecast (RLPenFeedForecast) share one source of truth.
--- Mirrors the legacy `if fillType == "food"` branch verbatim.
---@param age number               Animal age in months (reserved; not used yet -- kept for symmetry with forecast scratch state).
---@param isLactating boolean      Lactation flag.
---@param reproduction number|nil  Reproduction counter [0, 100].
---@param numPregnancies number    Count of expected offspring; pass 0 when not pregnant.
---@param metabolism number|nil    Genetics metabolism multiplier.
---@param baseCurveValue number    `subType.input.food:get(age)` from the caller.
---@param foodScale number|nil     Global food-scale setting (`RealisticLivestock_PlaceableHusbandryFood.foodScale`); defaults to 1 when nil.
---@return number litersPerDay
function Animal._computeDailyFood(age, isLactating, reproduction, numPregnancies, metabolism, baseCurveValue, foodScale)
    local litersPerDay = baseCurveValue

    if isLactating then litersPerDay = litersPerDay * 1.25 end

    if reproduction ~= nil and reproduction > 0 and numPregnancies > 0 then
        litersPerDay = litersPerDay * math.min(math.pow(1 + ((reproduction / 100) / 5), numPregnancies), 2.0)
    end

    if metabolism ~= nil then litersPerDay = litersPerDay * metabolism end

    litersPerDay = litersPerDay * (foodScale or 1)

    return litersPerDay
end

function Animal:updateInput()
    local subType = self:getSubType()


    for fillType, input in pairs(subType.input) do
        local litersPerDay = input:get(self.age)

        if fillType == "food" then
            local numPregnancies = (self.pregnancy ~= nil and self.pregnancy.pregnancies ~= nil)
                and #self.pregnancy.pregnancies or 0
            litersPerDay = Animal._computeDailyFood(
                self.age,
                self.isLactating,
                self.reproduction,
                numPregnancies,
                self.genetics.metabolism,
                litersPerDay,
                RealisticLivestock_PlaceableHusbandryFood.foodScale
            )
        end

        if fillType == "water" then
            if self.isLactating then litersPerDay = litersPerDay * 1.5 end

            if self.reproduction ~= nil and self.reproduction > 0 and self.pregnancy ~= nil and self.pregnancy.pregnancies ~= nil then
                litersPerDay = litersPerDay * math.min(math.pow(1 + ((self.reproduction / 100) / 5), #self.pregnancy.pregnancies), 2.0)
            end
        end

        self.input[fillType] = litersPerDay / 24
    end

    if self.isLactating or self.isPregnant then
        local pregCount = (self.pregnancy ~= nil and self.pregnancy.pregnancies ~= nil) and #self.pregnancy.pregnancies or 0
        Log:trace("updateInput: animal=%s food/h=%.4f water/h=%.4f isLactating=%s isPregnant=%s reproduction=%d pregnancies=%d",
            tostring(self.uniqueId), self.input.food or 0, self.input.water or 0,
            tostring(self.isLactating), tostring(self.isPregnant), self.reproduction or 0, pregCount)
    end
end

-- The disease multipliers come from getDiseaseMultipliers once per call, above the fill-type loop;
-- it answers nil for an animal without records or with diseases off, and output then stays unscaled.
--- Recompute this animal's per-hour output for every fill type its subtype produces.
---@param temp number The day's minimum temperature, read by the wool cold gate.
---@return nil
function Animal:updateOutput(temp)
    local subType = self:getSubType()

    -- Resolved above the fill-type loop so every fill type reads the same multipliers.
    local multipliers, contributors = self:getDiseaseMultipliers("updateOutput")

    if multipliers ~= nil then
        if contributors > 0 then
            Log:trace("updateOutput: animal=%s/%s disease multipliers milk=%s pallets=%s manure=%s "
                .. "liquidManure=%s (contributors=%s)",
                tostring(self.farmId), tostring(self.uniqueId), tostring(multipliers.milk),
                tostring(multipliers.pallets), tostring(multipliers.manure),
                tostring(multipliers.liquidManure), tostring(contributors))
        else
            Log:trace("updateOutput: animal=%s/%s holds disease records but none contributes "
                .. "(none symptomatic or incubating, or an unregistered title), output unscaled",
                tostring(self.farmId), tostring(self.uniqueId))
        end
    end

    for fillType, output in pairs(subType.output) do
        local litersPerDay = 0

        if output.curve ~= nil then
            litersPerDay = output.curve:get(self.age)
        else
            litersPerDay = output:get(self.age)
        end

        if litersPerDay == nil then
            Log:warning("updateOutput: nil litersPerDay for '%s' output '%s' (age=%d, hasCurve=%s, subType='%s')",
                tostring(self.uniqueId), fillType, self.age, tostring(output.curve ~= nil), tostring(subType.name))
            litersPerDay = 0
        end

        if fillType == "pallets" then
            local fillTypeIndex = output.fillType
            local productivity = self.genetics.productivity or 1

            if fillTypeIndex == FillType.WOOL then
                if temp < 12 then litersPerDay = 0 end

                Log:trace("updateOutput[wool]: animal=%s/%s temp=%s coldGateClosed=%s",
                    tostring(self.farmId), tostring(self.uniqueId), tostring(temp), tostring(temp < 12))
            elseif fillTypeIndex == FillType.GOATMILK then
                local monthsSinceLastBirth = self.monthsSinceLastBirth or 12
                local factor = 0.8

                if monthsSinceLastBirth >= 10 or not self.isLactating or not self.isParent then
                    factor = 0
                elseif monthsSinceLastBirth <= 3 then
                    factor = factor + (monthsSinceLastBirth / 6)
                else
                    factor = factor + ((11 - monthsSinceLastBirth) / 15)
                end

                litersPerDay = litersPerDay * factor

                Log:trace("updateOutput[goatmilk]: animal=%s/%s months=%s isLactating=%s isParent=%s factor=%s",
                    tostring(self.farmId), tostring(self.uniqueId), tostring(monthsSinceLastBirth),
                    tostring(self.isLactating), tostring(self.isParent), tostring(factor))
            end

            litersPerDay = litersPerDay * productivity
        end

        -- Milk diagnostics: capture the gate breakdown here and log it AFTER the disease multiplier,
        -- because a disease zeroing milk and a lactation-gate failure both read 0 from the husbandry side.
        local isMilk = fillType == "milk"
        local milkCurve, milkFactor, milkProductivity, milkPreDisease

        if isMilk then
            local monthsSinceLastBirth = self.monthsSinceLastBirth or 12
            local factor = 0.8
            local productivity = self.genetics.productivity or 1
            local curveLitersPerDay = litersPerDay

            if monthsSinceLastBirth >= 10 or not self.isLactating or not self.isParent then
                factor = 0
            elseif monthsSinceLastBirth <= 3 then
                factor = factor + (monthsSinceLastBirth / 6)
            else
                factor = factor + ((11 - monthsSinceLastBirth) / 15)
            end

            litersPerDay = litersPerDay * factor * productivity

            milkCurve, milkFactor, milkProductivity, milkPreDisease = curveLitersPerDay, factor, productivity, litersPerDay
        end

        if multipliers ~= nil then litersPerDay = litersPerDay * multipliers[fillType] end

        if isMilk then
            -- litersPerDay is now the FINAL value (post lactation gate AND disease).
            -- TRACE the full breakdown for every cow every recompute; there is no
            -- debugger, so this is the only way to see why a lactating cow yields no milk.
            Log:trace("updateOutput[milk]: animal=%s/%s subType=%s age=%d curve(l/day)=%.3f isLactating=%s isParent=%s months=%s factor=%.3f productivity=%.3f diseases=%d diseaseMilk=%s -> preDisease l/h=%.4f final l/h=%.4f",
                tostring(self.farmId), tostring(self.uniqueId), tostring(subType.name), self.age or -1,
                milkCurve, tostring(self.isLactating), tostring(self.isParent),
                tostring(self.monthsSinceLastBirth), milkFactor, milkProductivity, #self.diseases,
                tostring(multipliers ~= nil and multipliers.milk or nil),
                milkPreDisease / 24, litersPerDay / 24)

            -- Smoking-gun DEBUG: client shows "lactating" but the FINAL server output is 0.
            -- reason= attributes it - "disease" (gate produced milk, a disease zeroed it)
            -- vs a specific gate term. Surfaces at the default dev level.
            if self.isLactating and litersPerDay <= 0 then
                local reason = (milkPreDisease > 0 and "disease")
                    or (milkCurve <= 0 and "curve=0(age?)")
                    or (not self.isParent and "notParent")
                    or ((self.monthsSinceLastBirth or 12) >= 10 and "months>=10")
                    or (milkProductivity <= 0 and "productivity=0")
                    or (milkFactor <= 0 and "factor=0")
                    or "unknown"
                Log:debug("updateOutput[milk]: animal=%s/%s is LACTATING but produces 0 milk (age=%d curve=%.3f isParent=%s months=%s productivity=%.3f diseases=%d preDisease l/h=%.4f) reason=%s",
                    tostring(self.farmId), tostring(self.uniqueId), self.age or -1, milkCurve,
                    tostring(self.isParent), tostring(self.monthsSinceLastBirth), milkProductivity,
                    #self.diseases, milkPreDisease / 24, reason)
            end
        end

        self.output[fillType] = litersPerDay / 24
    end
end

function Animal:getInput(inputType)
    return self.input[inputType] or 0
end

function Animal:getOutput(outputType)
    return self.output[outputType] or 0
end

function Animal:getHasName()
    return self.name ~= nil and self.name ~= ""
end

-- Silent by contract: a cured notification belongs to the transition that cures. Matching is
-- by title over an unordered walk, so two records of one title lose an UNSPECIFIED one - which
-- is why `Animal:onDiseaseTick`, with no production caller left here, removes by INDEX.
--- Detach the first record carrying `title`, silently.
---
--- The dirty flag LEADS `table.remove`, and only inside the match branch. Leading is the
--- contract: the flag is the sole cause of replication, so writing it last puts it behind the
--- statement that can raise and a mid-removal failure would leave the server holding a record
--- no client can see, with nothing scheduled to correct it. The asymmetry is what settles the
--- order - an under-flag is a silent divergence with no bound on how long it lasts, an
--- over-flag costs one extra pen broadcast. The no-match arm must NOT flag: it changes
--- nothing, and the flush it would buy ships the whole pen.
---@param title string Disease type title to remove.
function Animal:removeDisease(title)
    for i, disease in pairs(self.diseases) do
        -- The record carries its own title, so this no longer reaches through to the registry
        -- entry to ask what it is called.
        if disease.title == title then
            Log:trace("removeDisease: removing record (disease=%s farmId=%s uniqueId=%s remaining=%d)",
                tostring(title), tostring(self.farmId), tostring(self.uniqueId), #self.diseases - 1)

            -- Nothing between this and the removal: the flag is what makes the removal replicate,
            -- so anything placed in the gap is a statement that can raise between them.
            self:setDirty()
            table.remove(self.diseases, i)
            return
        end
    end

    Log:trace("removeDisease: no record carries that title, nothing removed (disease=%s uniqueId=%s)",
        tostring(title), tostring(self.uniqueId))
end

-- The flag leads the insert, for `removeDisease`'s reason; nothing between the two may flush the pen. Sale, dealer
-- and AI animals have no cluster system, so their flag goes nowhere. No message: the surfacing tick or `contractDisease` announces the record.
--- Attach a new disease record to this animal.
---@param model table Disease model entry from the disease manager's registry.
---@param isCarrier boolean|nil True for an asymptomatic carrier record.
---@param genes number|nil Count of affected genes inherited, 0 when not genetic.
function Animal:addDisease(model, isCarrier, genes)
    self:setDirty()

    Log:trace("addDisease: contracted, animal flagged dirty (disease=%s farmId=%s uniqueId=%s)",
        tostring(model.title), tostring(self.farmId), tostring(self.uniqueId))

    table.insert(self.diseases, Disease.new(model, isCarrier, genes))
end

function Animal:getDisease(title)
    for _, disease in pairs(self.diseases) do
        if disease.title == title then return disease end
    end

    return nil
end

function Animal:addMessage(id, args)
    if self.clusterSystem == nil or self.clusterSystem.owner == nil or self.clusterSystem.owner.addRLMessage == nil then return end

    self.clusterSystem.owner:addRLMessage(id, self:getIdentifiers(), args)
end

--- Post a money message to the animal's pen with the raw amount its formatted money argument displays.
---@param id string message id
---@param args table message arguments, the money argument already formatted
---@param amount number raw amount the money argument displays
---@return nil
function Animal:addMoneyMessage(id, args, amount)
    if self.clusterSystem == nil or self.clusterSystem.owner == nil
        or self.clusterSystem.owner.addRLMoneyMessage == nil then
        Log:trace("Animal:addMoneyMessage: %s not posted, no pen with a money message entry (uniqueId=%s farmId=%s)",
            tostring(id), tostring(self.uniqueId), tostring(self.farmId))
        return
    end

    self.clusterSystem.owner:addRLMoneyMessage(id, self:getIdentifiers(), args, amount)
end

function Animal:getIdentifiers()
    return string.format("%s %s %s", RLConstants.AREA_CODES[self.birthday.country].code, self.farmId, self.uniqueId)
end

function Animal:compareIdentifiers(identifiers)
    return self:getIdentifiers() == identifiers
end

function Animal:setRecentlyBoughtByAI(value)
    self.recentlyBoughtByAI = value
end

function Animal:getRecentlyBoughtByAI()
    return self.recentlyBoughtByAI or false
end

function Animal:getMarked(key)
    if key == nil then
        for _, mark in pairs(self.marks) do
            if mark.active then return true end
        end

        return false
    end

    return (self.marks[key].active) or false
end

--- Set or clear marks on this animal. key=nil targets all marks (clears herdsman marks too).
--- @param key string|nil Mark key ("PLAYER", "AI_MANAGER_SELL", etc.) or nil for all
--- @param active boolean
function Animal:setMarked(key, active)
    if key == nil then
        for markKey, mark in pairs(self.marks) do self.marks[markKey].active = active end
        Log:trace("setMarked: all marks set to %s for %s", tostring(active), tostring(self.uniqueId))
    else
        self.marks[key].active = active
        Log:trace("setMarked: key=%s active=%s for %s", key, tostring(active), tostring(self.uniqueId))
    end

    self:updateVisualMarker()
end

function Animal:getDefaultMarks()
    return table.clone(RLConstants.MARKS, 3)
end

function Animal:getHighestPriorityMark()
    local highest

    for key, mark in pairs(self.marks) do
        if not mark.active then continue end

        if highest == nil or highest.priority > mark.priority then highest = { ["key"] = key, ["priority"] = mark
            .priority } end
    end

    return highest.key
end

-- Insemination delegates -> AnimalReproduction module
function Animal:getCanBeInseminatedByAnimal(animal) return AnimalReproduction.getCanBeInseminatedByAnimal(self, animal) end

function Animal:setInsemination(animal) AnimalReproduction.setInsemination(self, animal) end

-- A GAMEPLAY predicate: the saved-filter field the herdsman sells on reads it, as do the list sorts
-- and the "Diseased Animals" grouping. The per-record rule's one home is RLDiseaseStatus.isDiseased.
--- Whether diseases are on and at least one record groups this animal as diseased. Unlogged: per-comparison callers.
---@return boolean hasActiveDisease A strict boolean; false with no manager, diseases off or no diseases table.
function Animal:getHasAnyDisease()
    if g_diseaseManager == nil or not g_diseaseManager.diseasesEnabled or self.diseases == nil then
        return false
    end

    for _, disease in ipairs(self.diseases) do
        if RLDiseaseStatus.isDiseased(disease) then
            return true
        end
    end

    return false
end

-- The one gate for every sub-lethal consumer (output, growth, conception) and the only resolve
-- caller. Silent for an animal without records - the hot path. The display predicates keep theirs.
-- A carrier's output profile folds in HERE, into the resolver's own table, so it shares this gate.
--- Resolve this animal's sub-lethal disease multipliers for one consumer, behind the diseases setting.
---@param caller string Label naming the consumer, used only by the refusal and fold TRACEs
---@return table|nil multipliers The resolver's table with carrier profiles folded; nil with no records or diseases off
---@return number|nil contributors Records resolved plus carrier records folded; nil alongside a nil table
function Animal:getDiseaseMultipliers(caller)
    if self.diseases == nil or next(self.diseases) == nil then return nil end

    if g_diseaseManager == nil or not g_diseaseManager.diseasesEnabled then
        Log:trace("getDiseaseMultipliers: animal=%s/%s caller=%s skipped, reason=%s",
            tostring(self.farmId), tostring(self.uniqueId), tostring(caller),
            g_diseaseManager == nil and "no disease manager" or "diseases off")

        return nil
    end

    local multipliers, contributors = RLDiseaseEffects.resolve(self.diseases, g_diseaseManager.diseases)
    local carrier, carriers = RLDiseaseGenetics.carrierOutputs(self.diseases, g_diseaseManager.diseases)

    if carriers > 0 then
        for _, name in ipairs(RLDiseaseEffects.OUTPUT_CHANNELS) do
            multipliers[name] = multipliers[name] * carrier[name]
        end

        Log:trace("getDiseaseMultipliers: animal=%s/%s caller=%s folded %s carrier record(s), milk=%s",
            tostring(self.farmId), tostring(self.uniqueId), tostring(caller), tostring(carriers),
            tostring(multipliers.milk))
    end

    return multipliers, contributors + carriers
end

-- Each record's token comes from RLDiseaseStatus.iconOf, the per-record rule's one home. The flags
-- OR across records, so a carrier running an active infection lights two icons.
--- Resolve the three display flags the animal-list cards render as status icons, behind the diseases gate.
---@return boolean untreated true iff at least one record's token is UNTREATED
---@return boolean treated true iff at least one record's token is TREATED
---@return boolean carrier true iff at least one record's token is CARRIER
function Animal:getDiseaseStatusFlags()
    if g_diseaseManager == nil or not g_diseaseManager.diseasesEnabled or self.diseases == nil then
        return false, false, false
    end

    local ICON = RLDiseaseStatus.ICON
    local untreated, treated, carrier = false, false, false

    for _, disease in ipairs(self.diseases) do
        local icon = RLDiseaseStatus.iconOf(disease)

        if icon == ICON.CARRIER then
            carrier = true
        elseif icon == ICON.TREATED then
            treated = true
        elseif icon == ICON.UNTREATED then
            untreated = true
        end
    end

    Log:trace("getDiseaseStatusFlags: uniqueId=%s untreated=%s treated=%s carrier=%s",
        tostring(self.uniqueId), tostring(untreated), tostring(treated), tostring(carrier))

    return untreated, treated, carrier
end

function Animal:createVisual(husbandryId, animalId)
    self.visualAnimal = VisualAnimal.new(self, husbandryId, animalId)
    self.visualAnimal:load()
end

function Animal:deleteVisual()
    if self.visualAnimal ~= nil then self.visualAnimal:delete() end

    self.visualAnimal = nil
end

function Animal:setVisualEarTagColours(leftTag, leftText, rightTag, rightText)
    if self.visualAnimal ~= nil then self.visualAnimal:setEarTagColours(leftTag, leftText, rightTag, rightText) end
end

function Animal:updateVisualRightEarTag()
    if self.visualAnimal ~= nil then self.visualAnimal:setRightEarTag() end
end

function Animal:updateVisualLeftEarTag()
    if self.visualAnimal ~= nil then self.visualAnimal:setLeftEarTag() end
end

function Animal:updateVisualMonitor()
    if self.visualAnimal ~= nil then self.visualAnimal:setMonitor() end
end

function Animal:updateVisualMarker()
    if self.visualAnimal ~= nil then self.visualAnimal:setMarker() end
end
