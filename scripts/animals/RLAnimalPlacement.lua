-- ============================================================================
-- RLAnimalPlacement - the checks and applies for adding animals to a pen or
-- livestock trailer and for moving them between the two.
--
-- Used by RealisticLivestockAPI and by the purchase and move events. The checks
-- return `true` or `false, reason`; the reason strings are the ones
-- RealisticLivestockAPI.REASON publishes. Every check reads the target and the
-- animals only; nothing here writes until add / applyMove is called.
-- ============================================================================

local Log = RmLogging.getLogger("RLRM")

RLAnimalPlacement = {}

local REASON_INVALID_TARGET = "invalidTarget"
local REASON_INVALID_ANIMAL = "invalidAnimal"
local REASON_WRONG_FARM = "wrongFarm"
local REASON_NOT_SUPPORTED = "animalNotSupported"
local REASON_NO_SPACE = "notEnoughSpace"
local REASON_NOT_IN_SOURCE = "animalNotInSource"
local REASON_ALREADY_PLACED = "animalAlreadyPlaced"


--- A target's name for a log line. Read under pcall: a target is any mod's object.
---@param target any
---@return string name
local function nameOf(target)
    if type(target) ~= "table" or type(target.getName) ~= "function" then
        return tostring(target)
    end
    local ok, name = pcall(target.getName, target)
    return ok and tostring(name) or tostring(target)
end


--- Log one refusal at DEBUG and hand back `false, reason`.
---@param fn string the checking function's name
---@param reason string
---@param farmId any
---@param target any
---@param detail string|nil
---@return boolean false
---@return string reason
local function refuse(fn, reason, farmId, target, detail)
    Log:debug("RLAnimalPlacement.%s: refused reason=%s farmId=%s target=%s%s", fn, reason, tostring(farmId),
        nameOf(target), detail ~= nil and (" " .. detail) or "")
    return false, reason
end


--- Whether a value is a Realistic Livestock animal carrying the fields every check reads.
---@param a any
---@return boolean isAnimal
function RLAnimalPlacement.isAnimal(a)
    return type(a) == "table" and a.isIndividual == true and type(a.getSellPrice) == "function"
        and a.farmId ~= nil and a.uniqueId ~= nil and type(a.birthday) == "table"
end


--- Whether a batch is a plain array. The pen and trailer add every entry, the checks only 1..#animals.
---@param animals table
---@return boolean dense
---@return number count the number of entries
local function isDenseArray(animals)
    local count = 0
    for _ in pairs(animals) do
        count = count + 1
    end
    return count == #animals, count
end


--- What kind of animal holder a target is: "pen", "trailer", or nil for anything else.
--- A target being deleted, or with no cluster system, is neither.
---@param target any a husbandry placeable or a livestock trailer vehicle
---@return string|nil kind
function RLAnimalPlacement.classifyTarget(target)
    if type(target) ~= "table" then
        Log:trace("RLAnimalPlacement.classifyTarget: not a table (%s)", type(target))
        return nil
    end

    if target.isDeleted == true or target.markedForDeletion == true or target.isDeleting == true then
        Log:trace("RLAnimalPlacement.classifyTarget: %s is being deleted", nameOf(target))
        return nil
    end

    local kind
    if target.spec_husbandryAnimals ~= nil then
        kind = "pen"
    elseif target.spec_livestockTrailer ~= nil then
        kind = "trailer"
    else
        Log:trace("RLAnimalPlacement.classifyTarget: %s is neither a pen nor a livestock trailer", nameOf(target))
        return nil
    end

    if type(target.getClusterSystem) ~= "function" or target:getClusterSystem() == nil then
        Log:trace("RLAnimalPlacement.classifyTarget: %s (%s) has no cluster system", nameOf(target), kind)
        return nil
    end

    Log:trace("RLAnimalPlacement.classifyTarget: %s is a %s", nameOf(target), kind)
    return kind
end


--- The target-side clauses shared by checkAdd and checkMove: farm, owner, subtype, trailer type, room.
---@param fn string the calling check's name, for the log line
---@param target table a classified target
---@param kind string "pen" or "trailer"
---@param animals table the animals that would arrive
---@param farmId any
---@return boolean ok
---@return string|nil reason
local function checkTargetClauses(fn, target, kind, animals, farmId)
    if not RLPermissionHelper.isRealFarmId(farmId) then
        return refuse(fn, REASON_WRONG_FARM, farmId, target, "(not a real farm id)")
    end

    local owner = target:getOwnerFarmId()
    if owner ~= farmId then
        return refuse(fn, REASON_WRONG_FARM, farmId, target, string.format("(owner=%s)", tostring(owner)))
    end

    local batchTypeIndex
    for i, animal in ipairs(animals) do
        if not target:getSupportsAnimalSubType(animal.subTypeIndex) then
            return refuse(fn, REASON_NOT_SUPPORTED, farmId, target,
                string.format("(animal %d subTypeIndex=%s)", i, tostring(animal.subTypeIndex)))
        end

        if kind == "trailer" then
            if batchTypeIndex == nil then
                batchTypeIndex = animal.animalTypeIndex
            elseif animal.animalTypeIndex ~= batchTypeIndex then
                return refuse(fn, REASON_NOT_SUPPORTED, farmId, target,
                    string.format("(two types in one trailer batch: %s and %s)", tostring(batchTypeIndex),
                        tostring(animal.animalTypeIndex)))
            end
        end
    end

    if kind == "trailer" and batchTypeIndex ~= nil then
        local current = target:getCurrentAnimalType()
        if current ~= nil and current.typeIndex ~= batchTypeIndex then
            return refuse(fn, REASON_NOT_SUPPORTED, farmId, target,
                string.format("(trailer carries type %s, batch is %s)", tostring(current.typeIndex),
                    tostring(batchTypeIndex)))
        end
    end

    if #animals > 0 then
        local free = target:getNumOfFreeAnimalSlots(animals[1].subTypeIndex)
        if free < #animals then
            return refuse(fn, REASON_NO_SPACE, farmId, target,
                string.format("(free=%s needed=%d)", tostring(free), #animals))
        end
        Log:trace("RLAnimalPlacement.%s: room ok free=%s needed=%d", fn, tostring(free), #animals)
    end

    return true
end


--- Check that animals in no pen or trailer can be added to a target. Changes nothing.
---@param target any a husbandry placeable or a livestock trailer vehicle
---@param animals any array of animals
---@param farmId any the farm that receives the animals
---@return boolean ok
---@return string|nil reason one of RealisticLivestockAPI.REASON
function RLAnimalPlacement.checkAdd(target, animals, farmId)
    local kind = RLAnimalPlacement.classifyTarget(target)
    if kind == nil then
        return refuse("checkAdd", REASON_INVALID_TARGET, farmId, target)
    end

    if not RLPermissionHelper.isRealFarmId(farmId) then
        return refuse("checkAdd", REASON_WRONG_FARM, farmId, target, "(not a real farm id)")
    end
    local owner = target:getOwnerFarmId()
    if owner ~= farmId then
        return refuse("checkAdd", REASON_WRONG_FARM, farmId, target, string.format("(owner=%s)", tostring(owner)))
    end

    if type(animals) ~= "table" then
        return refuse("checkAdd", REASON_INVALID_ANIMAL, farmId, target,
            string.format("(animals is %s)", type(animals)))
    end
    local dense, count = isDenseArray(animals)
    if not dense then
        return refuse("checkAdd", REASON_INVALID_ANIMAL, farmId, target,
            string.format("(not a plain array: %d entries, length %d)", count, #animals))
    end

    local seen = {}
    for i = 1, #animals do
        local animal = animals[i]
        if not RLAnimalPlacement.isAnimal(animal) then
            return refuse("checkAdd", REASON_INVALID_ANIMAL, farmId, target, string.format("(animal %d)", i))
        end
        if animal.clusterSystem ~= nil then
            return refuse("checkAdd", REASON_ALREADY_PLACED, farmId, target,
                string.format("(animal %d uniqueId=%s is in a pen or trailer)", i, tostring(animal.uniqueId)))
        end
        if seen[animal] then
            return refuse("checkAdd", REASON_ALREADY_PLACED, farmId, target,
                string.format("(animal %d uniqueId=%s listed twice)", i, tostring(animal.uniqueId)))
        end
        seen[animal] = true
    end

    local ok, reason = checkTargetClauses("checkAdd", target, kind, animals, farmId)
    if not ok then return false, reason end

    Log:trace("RLAnimalPlacement.checkAdd: ok target=%s kind=%s animals=%d farmId=%s", nameOf(target), kind,
        #animals, tostring(farmId))
    return true
end


--- Add animals to a target. The caller has checked them; this is the purchase events' add step.
---@param target table a husbandry placeable or a livestock trailer vehicle
---@param animals table array of animals
function RLAnimalPlacement.add(target, animals)
    Log:trace("RLAnimalPlacement.add: target=%s animals=%d", nameOf(target), #animals)
    target:addAnimals(animals)
end


--- Check that animals can move from source to target, finding each in the source by identity.
---@param source any the husbandry placeable or livestock trailer the animals are in
---@param target any the husbandry placeable or livestock trailer to move them to
---@param animals any array of animals
---@param farmId any the farm that receives the animals
---@return boolean ok
---@return table|string transferListOrReason `{ animal, sourceCluster }` entries holding the source's objects
function RLAnimalPlacement.checkMove(source, target, animals, farmId)
    if RLAnimalPlacement.classifyTarget(source) == nil then
        return refuse("checkMove", REASON_INVALID_TARGET, farmId, source, "(source)")
    end
    local kind = RLAnimalPlacement.classifyTarget(target)
    if kind == nil then
        return refuse("checkMove", REASON_INVALID_TARGET, farmId, target, "(target)")
    end
    if source == target then
        return refuse("checkMove", REASON_INVALID_TARGET, farmId, target, "(source and target are the same)")
    end

    if type(animals) ~= "table" then
        return refuse("checkMove", REASON_INVALID_ANIMAL, farmId, target,
            string.format("(animals is %s)", type(animals)))
    end
    local dense, count = isDenseArray(animals)
    if not dense then
        return refuse("checkMove", REASON_INVALID_ANIMAL, farmId, target,
            string.format("(not a plain array: %d entries, length %d)", count, #animals))
    end
    for i = 1, #animals do
        if not RLAnimalPlacement.isAnimal(animals[i]) then
            return refuse("checkMove", REASON_INVALID_ANIMAL, farmId, target, string.format("(animal %d)", i))
        end
    end

    local sourceClusterSystem = source:getClusterSystem()
    local found, placed = {}, {}
    for i = 1, #animals do
        local animal = animals[i]
        local key = RLAnimalUtil.toKey(animal.farmId, animal.uniqueId, animal.birthday.country)
        local cluster = sourceClusterSystem:getClusterById(key)
        if cluster == nil then
            return refuse("checkMove", REASON_NOT_IN_SOURCE, farmId, source, string.format("(key=%s)", tostring(key)))
        end
        if placed[cluster] then
            return refuse("checkMove", REASON_ALREADY_PLACED, farmId, source,
                string.format("(key=%s listed twice)", tostring(key)))
        end
        placed[cluster] = true
        table.insert(found, cluster)
        Log:trace("RLAnimalPlacement.checkMove: animal %d found key=%s", i, tostring(key))
    end

    local ok, reason = checkTargetClauses("checkMove", target, kind, found, farmId)
    if not ok then return false, reason end

    local transferList = {}
    for _, cluster in ipairs(found) do
        table.insert(transferList, { animal = cluster, sourceCluster = cluster })
    end

    Log:trace("RLAnimalPlacement.checkMove: ok source=%s target=%s animals=%d farmId=%s", nameOf(source),
        nameOf(target), #transferList, tostring(farmId))
    return true, transferList
end


--- Move a checked transfer list from source to target; the caller has run its own checks.
---@param source table the source pen or trailer
---@param target table the target pen, trailer or production point
---@param transferList table `{ animal, sourceCluster }` entries; `animal` is what the target receives
---@return boolean okAll true when every step succeeded
---@return table deliveredList the entries the target accepted
---@return string|nil err1 source-queue error
---@return string|nil err2 source-flush error
---@return string|nil errTarget target-delivery error
---@return boolean isEPPTarget true when the target was a production point
function RLAnimalPlacement.applyMove(source, target, transferList)
    local clusterSystemSource = source:getClusterSystem()
    local targetClusterSystem = target:getClusterSystem()

    -- A pen or trailer target rewrites the shared animal's visual id on its flush, so the source
    -- removes first. A production point flushes no visuals, so it takes delivery first and the
    -- source removes only what it accepted.
    local isEPPTarget = target.animalsTypeData ~= nil
        and type(target.addCluster) == "function"
        and target.spec_husbandryAnimals == nil

    local ok1, err1, ok2, err2 = true, nil, true, nil
    local okTarget, errTarget, deliveredList = true, nil, transferList

    if isEPPTarget then
        okTarget, errTarget, deliveredList = AnimalMoveEvent._dispatchTargetDelivery(
            target, transferList, targetClusterSystem)

        ok1, err1 = pcall(function()
            AnimalMoveEvent._stageSourceFlushForDelivered(clusterSystemSource, deliveredList)
        end)
        AnimalMoveEvent._logVisualCountSnapshot("source", "before", clusterSystemSource)
        ok2, err2 = pcall(function() clusterSystemSource:updateNow() end)
        AnimalMoveEvent._logVisualCountSnapshot("source", "after", clusterSystemSource)

        -- A failed source flush after delivery leaves the animals in both places; name them.
        if (not ok1 or not ok2) and #deliveredList > 0 then
            local idList = {}
            for _, entry in ipairs(deliveredList) do
                table.insert(idList, string.format("farmId=%s uniqueId=%s",
                    tostring(entry.animal.farmId), tostring(entry.animal.uniqueId)))
            end
            Log:error("RLAnimalPlacement.applyMove: EPP source-flush FAILED after target credit; %d animal(s) duplicated (credited to target AND still in source): %s",
                #deliveredList, table.concat(idList, "; "))
        end
    else
        ok1, err1 = pcall(function()
            for _, entry in ipairs(transferList) do
                clusterSystemSource:addPendingRemoveCluster(entry.sourceCluster)
            end
        end)
        AnimalMoveEvent._logVisualCountSnapshot("source", "before", clusterSystemSource)
        ok2, err2 = pcall(function() clusterSystemSource:updateNow() end)
        AnimalMoveEvent._logVisualCountSnapshot("source", "after", clusterSystemSource)

        okTarget, errTarget, deliveredList = AnimalMoveEvent._dispatchTargetDelivery(
            target, transferList, targetClusterSystem)
    end

    local okAll = ok1 and ok2 and okTarget
    Log:trace("RLAnimalPlacement.applyMove: path=%s okAll=%s delivered=%d of %d", isEPPTarget and "epp" or "cluster",
        tostring(okAll), #deliveredList, #transferList)

    return okAll, deliveredList, err1, err2, errTarget, isEPPTarget
end


Log:debug("RLAnimalPlacement loaded")
