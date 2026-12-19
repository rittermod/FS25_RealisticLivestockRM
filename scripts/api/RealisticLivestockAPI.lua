-- ============================================================================
-- RealisticLivestockAPI - the supported interface for other mods
-- ============================================================================
--
-- WHAT THIS IS
--
--   A small, stable set of functions another mod can call to work with
--   Realistic Livestock animals: look up animal types and subtypes, create an
--   animal, list the animals in a pen or a livestock trailer, read what an
--   animal is and what it is worth, and add or move animals between pens and
--   livestock trailers. Everything else in Realistic Livestock is internal and
--   may change in any release; only what is documented here is kept stable.
--
-- HOW TO REACH IT
--
--   The table is published on the game's shared global table. Look it up
--   after the mission has started, never at your file's load time: the table
--   is rebuilt on every map load, so a reference kept from an earlier load is
--   stale. `g_modIsLoaded["FS25_RealisticLivestockRM"]` tells you whether
--   Realistic Livestock is active at all.
--
--       local RL = RealisticLivestockAPI
--       if RL == nil or RL.API_VERSION < 1 or not RL.isReady() then
--           return   -- not active, too old, or no map loaded yet
--       end
--
--   isReady() turns true once the animal registry exists. A type another mod
--   or a DLC registers late may arrive after that; by the time the mission has
--   started every type is registered. Before the mission starts, the dealer
--   quality default and the disease settings still hold their start values,
--   not the savegame's.
--
-- VERSIONING
--
--   API_VERSION is a single integer. A new version only ADDS: functions,
--   options in an options table, trailing optional parameters, fields in a
--   returned table, reason strings. Nothing documented is removed or changes
--   meaning. A caller that needs something added in version N checks
--   `API_VERSION >= N` before using it.
--
-- KEYS, NOT INDEXES
--
--   Every animal type and subtype is named by its key as written in the
--   animals XML: types like "COW", "SHEEP", "PIG"; subtypes like "COW_ANGUS",
--   "BULL_ANGUS". Numeric indexes are load-order positions that shift with
--   maps, DLCs and other mods, so the API never takes or returns one.
--
-- ANIMAL HANDLES
--
--   Functions that take or return "an animal" use a handle: any Realistic
--   Livestock animal, whether createAnimal made it, getAnimalsIn listed it, or
--   it was loaded from a savegame. Treat a handle as opaque and read it only
--   through describeAnimal; its internal fields are not part of the API.
--
--   A handle refers to a live animal. Once the animal dies, is sold or moves,
--   an old handle no longer describes where it is. On a multiplayer client,
--   pen contents are replaced by every sync from the server, so list them
--   again with getAnimalsIn rather than keeping handles between frames.
--
-- ERRORS
--
--   No function raises on bad input. A function that can fail returns
--   `nil, reason` (or `false, reason`), where `reason` is one of the strings
--   in RealisticLivestockAPI.REASON. Compare against those constants, not
--   against literal text.
--
-- SERVER AND CLIENT
--
--   Reading works everywhere: the getters, getAnimalsIn, describeAnimal and
--   getAnimalValue run on the server and, read-only, on multiplayer clients.
--
--   Changing works on the server only (singleplayer, a listen host or a
--   dedicated server): createAnimal, addAnimalsTo and moveAnimals return
--   `nil / false, REASON.NOT_SERVER` on a multiplayer client. Changes made on
--   the server reach clients through Realistic Livestock's normal pen and
--   trailer sync; the caller sends nothing.
--
-- MONEY AND MESSAGES
--
--   No function moves money or posts a message to a pen. getAnimalValue tells
--   you what an animal is worth; any payment or notice involved is the calling
--   mod's to book. Book it with a money type of your own choosing; this API
--   promises no particular Finances row for it.
--
-- ============================================================================

local Log = RmLogging.getLogger("RLRM")

local _mt = getmetatable(_G)
local _realG = _mt and _mt.__index or _G

RealisticLivestockAPI = {}
_realG.RealisticLivestockAPI = RealisticLivestockAPI


--- The API version. See VERSIONING in the file header.
RealisticLivestockAPI.API_VERSION = 2


--- Reason strings returned beside a failed result. New reasons may be added in later versions.
RealisticLivestockAPI.REASON = {
    NOT_READY            = "notReady",            -- no map loaded yet, or the dealer data is not built yet
    NOT_SERVER           = "notServer",           -- a change called on a multiplayer client
    UNKNOWN_TYPE         = "unknownType",         -- type key not registered
    UNKNOWN_SUBTYPE      = "unknownSubType",      -- subtype key not registered, or none given
    UNKNOWN_QUALITY      = "unknownQuality",      -- quality key not one of getQualityPresets()
    UNKNOWN_OPTION       = "unknownOption",       -- an option name this API version does not know
    INVALID_OPTION       = "invalidOption",       -- an option of the wrong value type
    INVALID_AGE          = "invalidAge",          -- not a whole number >= 0, or no model at that age
    CANNOT_BE_PREGNANT   = "cannotBePregnant",    -- pregnant=true on a male, a non-breeding subtype, or an infertile age
    CANNOT_BE_CASTRATED  = "cannotBeCastrated",   -- castrated=true on a female
    INVALID_ANIMAL       = "invalidAnimal",       -- not a Realistic Livestock animal
    INVALID_TARGET       = "invalidTarget",       -- not a husbandry pen or a livestock trailer (target or source)
    WRONG_FARM           = "wrongFarm",           -- farmId is not a real farm, or does not own the target
    ANIMAL_NOT_SUPPORTED = "animalNotSupported",  -- the target does not take this subtype or type
    NOT_ENOUGH_SPACE     = "notEnoughSpace",      -- not room for the whole batch
    ANIMAL_NOT_IN_SOURCE = "animalNotInSource",   -- moveAnimals: an animal is not in the source
    ANIMAL_ALREADY_PLACED = "animalAlreadyPlaced", -- an animal already in a pen or trailer, or listed twice
    FAILED               = "failed",              -- an internal step failed after every check passed
}

local REASON = RealisticLivestockAPI.REASON

-- createAnimal's options and the value type each takes.
local OPTION_TYPES = {
    subType = "string", age = "number", quality = "string",
    name = "string", pregnant = "boolean", castrated = "boolean",
}


-- ----------------------------------------------------------------------------
-- Internal helpers (not part of the API)
-- ----------------------------------------------------------------------------

local function animalSystem()
    return g_currentMission ~= nil and g_currentMission.animalSystem or nil
end

local function nameOf(target)
    if type(target) ~= "table" or type(target.getName) ~= "function" then return tostring(target) end
    local ok, name = pcall(target.getName, target)
    return ok and tostring(name) or tostring(target)
end

-- One DEBUG line for a NOT_READY refusal.
local function notReady(fn)
    Log:debug("RealisticLivestockAPI.%s: refused reason=%s", fn, REASON.NOT_READY)
end

local function sortedNames(indexes, lookup)
    local names = {}
    for _, index in ipairs(indexes) do
        local entry = lookup(index)
        if entry ~= nil and entry.name ~= nil then table.insert(names, entry.name) end
    end
    table.sort(names)
    return names
end

-- The fertility curve's value at an age; 0 for a type without one.
local function fertilityAt(animalType, age)
    if animalType.fertility == nil then return 0 end
    return animalType.fertility:get(age) or 0
end

-- The first age from the subtype's breeding age up to `upTo` at which the type is fertile, or nil.
local function firstFertileAge(subType, animalType, upTo)
    for age = subType.reproductionMinAgeMonth or 0, upTo do
        if fertilityAt(animalType, age) > 0 then return age end
    end
    return nil
end


-- ----------------------------------------------------------------------------
-- Readiness
-- ----------------------------------------------------------------------------

--- Whether the animal registry exists. Every function that reads the registry returns REASON.NOT_READY
--- until it does; getQualityPresets needs no registry and always answers.
---@return boolean ready
function RealisticLivestockAPI.isReady()
    local system = animalSystem()
    return system ~= nil and type(system.types) == "table" and #system.types > 0
end


-- ----------------------------------------------------------------------------
-- Getters: animal types, subtypes, quality presets
-- ----------------------------------------------------------------------------

--- Every registered animal type key, sorted. Includes types a map, DLC or other mod registered.
---
---     RealisticLivestockAPI.getAnimalTypes()  --> { "CHICKEN", "COW", "HORSE", "PIG", "SHEEP" }
---
---@return table|nil typeKeys array of strings
---@return string|nil reason REASON.NOT_READY
function RealisticLivestockAPI.getAnimalTypes()
    if not RealisticLivestockAPI.isReady() then notReady("getAnimalTypes") return nil, REASON.NOT_READY end
    local system = animalSystem()
    local names = {}
    for _, animalType in ipairs(system.types) do table.insert(names, animalType.name) end
    table.sort(names)
    Log:debug("RealisticLivestockAPI.getAnimalTypes: %d types", #names)
    return names
end

--- Every subtype key of one animal type, sorted.
---
---     RealisticLivestockAPI.getSubTypes("COW")  --> { "BULL_ANGUS", ..., "COW_ANGUS", ... }
---
---@param typeKey string an animal type key, such as "COW"
---@return table|nil subTypeKeys array of strings
---@return string|nil reason REASON.NOT_READY or REASON.UNKNOWN_TYPE
function RealisticLivestockAPI.getSubTypes(typeKey)
    if not RealisticLivestockAPI.isReady() then notReady("getSubTypes") return nil, REASON.NOT_READY end
    local system = animalSystem()
    local typeIndex = type(typeKey) == "string" and system.nameToTypeIndex[typeKey] or nil
    local animalType = typeIndex ~= nil and system:getTypeByIndex(typeIndex) or nil
    if animalType == nil then
        Log:debug("RealisticLivestockAPI.getSubTypes: refused reason=%s type=%s", REASON.UNKNOWN_TYPE,
            tostring(typeKey))
        return nil, REASON.UNKNOWN_TYPE
    end
    local names = sortedNames(animalType.subTypes, function(index) return system:getSubTypeByIndex(index) end)
    Log:debug("RealisticLivestockAPI.getSubTypes: type=%s subTypes=%d", typeKey, #names)
    return names
end

--- The animal type key a subtype belongs to.
---
---     RealisticLivestockAPI.getTypeOfSubType("BULL_ANGUS")  --> "COW"
---
---@param subTypeKey string
---@return string|nil typeKey
---@return string|nil reason REASON.NOT_READY or REASON.UNKNOWN_SUBTYPE
function RealisticLivestockAPI.getTypeOfSubType(subTypeKey)
    if not RealisticLivestockAPI.isReady() then notReady("getTypeOfSubType") return nil, REASON.NOT_READY end
    local system = animalSystem()
    local subTypeIndex = type(subTypeKey) == "string" and system.nameToSubTypeIndex[subTypeKey] or nil
    local subType = subTypeIndex ~= nil and system:getSubTypeByIndex(subTypeIndex) or nil
    if subType == nil then
        Log:debug("RealisticLivestockAPI.getTypeOfSubType: refused reason=%s subType=%s", REASON.UNKNOWN_SUBTYPE,
            tostring(subTypeKey))
        return nil, REASON.UNKNOWN_SUBTYPE
    end
    local typeName = system:getTypeByIndex(subType.typeIndex).name
    Log:debug("RealisticLivestockAPI.getTypeOfSubType: subType=%s type=%s", subTypeKey, tostring(typeName))
    return typeName
end

--- The gender of a subtype. To get a male, pick a male subtype ("BULL_ANGUS"); there is no gender option.
---
---     RealisticLivestockAPI.getSubTypeGender("BULL_ANGUS")  --> "male"
---
---@param subTypeKey string
---@return string|nil gender "male" or "female"
---@return string|nil reason REASON.NOT_READY or REASON.UNKNOWN_SUBTYPE
function RealisticLivestockAPI.getSubTypeGender(subTypeKey)
    if not RealisticLivestockAPI.isReady() then notReady("getSubTypeGender") return nil, REASON.NOT_READY end
    local system = animalSystem()
    local subTypeIndex = type(subTypeKey) == "string" and system.nameToSubTypeIndex[subTypeKey] or nil
    local subType = subTypeIndex ~= nil and system:getSubTypeByIndex(subTypeIndex) or nil
    if subType == nil then
        Log:debug("RealisticLivestockAPI.getSubTypeGender: refused reason=%s subType=%s", REASON.UNKNOWN_SUBTYPE,
            tostring(subTypeKey))
        return nil, REASON.UNKNOWN_SUBTYPE
    end
    Log:debug("RealisticLivestockAPI.getSubTypeGender: subType=%s gender=%s", subTypeKey, tostring(subType.gender))
    return subType.gender
end

--- The quality preset keys createAnimal accepts, lowest quality first - the dealer-quality setting's presets.
---
---     RealisticLivestockAPI.getQualityPresets()  --> { "budget", "standard", "premium" }
---
---@return table qualityKeys array of strings
function RealisticLivestockAPI.getQualityPresets()
    local keys = {}
    for _, preset in ipairs(RLDealerQualityModel.PRESETS) do table.insert(keys, preset.key) end
    return keys
end


-- ----------------------------------------------------------------------------
-- Creating, listing and describing animals
-- ----------------------------------------------------------------------------

--- Create one Realistic Livestock animal. Server only.
---
--- The animal is complete - identity, origin farm and country, birthday,
--- genetics, health, weight, look, genetic-disease pass, and unborn young when
--- pregnant - but it is in no pen or trailer yet. Pass it to addAnimalsTo to
--- place it, or drop it to discard it.
---
--- Any option left out is decided the way Realistic Livestock decides it for a
--- newly generated dealer animal (a random age, the usual genetics spread, a
--- chance of a name, a chance of being pregnant). It is not limited to what the
--- dealer stocks: any registered subtype at any age that has a model can be
--- created, whatever the dealer's for-sale settings say.
---
---     local animal, reason = RealisticLivestockAPI.createAnimal({
---         subType   = "COW_ANGUS",   -- required
---         age       = 24,            -- months; optional
---         quality   = "premium",     -- optional, one of getQualityPresets()
---         name      = "Bella",       -- optional
---         pregnant  = true,          -- optional; true / false / nil = random
---         castrated = nil,           -- optional; true / false / nil = not castrated
---     })
---
--- Options:
---   subType   (string, required)  subtype key, such as "COW_ANGUS"
---   age       (number, optional)  whole months, 0 or more, with a model at that age. nil = a random age.
---   quality   (string, optional)  quality preset key. nil = the server's current dealer-quality setting.
---   name      (string, optional)  the animal's name. nil = a random chance of a random name
---                                 (a horse or an alpaca is always named).
---   pregnant  (boolean, optional) true = pregnant, guaranteed: the subtype must be female and breeding,
---                                 and the animal at a fertile age; with no age, a fertile age is rolled.
---                                 false = not pregnant; nil = random.
---   castrated (boolean, optional) true = castrated (male only); false or nil = not castrated.
---
--- An option name this version does not know is refused with REASON.UNKNOWN_OPTION,
--- and an option of the wrong value type with REASON.INVALID_OPTION, so a mod written
--- for a later version never gets a silently different animal. An options value that
--- is not a table is refused with REASON.UNKNOWN_SUBTYPE.
---
---@param options table see above
---@return table|nil animal an animal handle
---@return string|nil reason one of REASON
function RealisticLivestockAPI.createAnimal(options)
    if not RealisticLivestockAPI.isReady() then
        Log:debug("RealisticLivestockAPI.createAnimal: refused reason=%s", REASON.NOT_READY)
        return nil, REASON.NOT_READY
    end
    if not RLPermissionHelper.isServer() then
        Log:debug("RealisticLivestockAPI.createAnimal: refused reason=%s", REASON.NOT_SERVER)
        return nil, REASON.NOT_SERVER
    end

    local system = animalSystem()

    local function refuse(reason, detail)
        Log:debug("RealisticLivestockAPI.createAnimal: refused reason=%s %s", reason, detail)
        return nil, reason
    end

    if type(options) ~= "table" then
        return refuse(REASON.UNKNOWN_SUBTYPE, string.format("(options is %s)", type(options)))
    end
    for key, _ in pairs(options) do
        if OPTION_TYPES[key] == nil then
            return refuse(REASON.UNKNOWN_OPTION, string.format("(option %s)", tostring(key)))
        end
    end
    for key, valueType in pairs(OPTION_TYPES) do
        if options[key] ~= nil and type(options[key]) ~= valueType then
            return refuse(REASON.INVALID_OPTION, string.format("(option %s is %s, not %s)", key, type(options[key]),
                valueType))
        end
    end

    local subTypeIndex = options.subType ~= nil and system.nameToSubTypeIndex[options.subType] or nil
    local subType = subTypeIndex ~= nil and system:getSubTypeByIndex(subTypeIndex) or nil
    if subType == nil then
        return refuse(REASON.UNKNOWN_SUBTYPE, string.format("(subType %s)", tostring(options.subType)))
    end
    local animalType = system:getTypeByIndex(subType.typeIndex)

    local presetIndex
    if options.quality ~= nil then
        for index, preset in ipairs(RLDealerQualityModel.PRESETS) do
            if preset.key == options.quality then presetIndex = index end
        end
        if presetIndex == nil then
            return refuse(REASON.UNKNOWN_QUALITY, string.format("(quality %s)", tostring(options.quality)))
        end
    else
        presetIndex = RLDealerQualityResolver.getActiveIndex()
    end

    local age = options.age
    if age ~= nil then
        if age ~= age or age == math.huge or age == -math.huge or age < 0 or age ~= math.floor(age) then
            return refuse(REASON.INVALID_AGE, string.format("(age %s)", tostring(age)))
        end
        if system:getVisualByAge(subTypeIndex, age) == nil then
            return refuse(REASON.INVALID_AGE, string.format("(no model for %s at age %s)", subType.name, tostring(age)))
        end
    end

    if options.castrated == true and subType.gender ~= "male" then
        return refuse(REASON.CANNOT_BE_CASTRATED, string.format("(%s is %s)", subType.name, tostring(subType.gender)))
    end

    local maxBuyAge = animalType.maxBuyAge or 60
    local minAge
    if options.pregnant == true then
        if subType.gender ~= "female" or not subType.supportsReproduction then
            return refuse(REASON.CANNOT_BE_PREGNANT, string.format("(%s cannot carry young)", subType.name))
        end
        if age ~= nil then
            if age < (subType.reproductionMinAgeMonth or 0) or fertilityAt(animalType, age) <= 0 then
                return refuse(REASON.CANNOT_BE_PREGNANT, string.format("(%s is not fertile at age %d)", subType.name, age))
            end
        else
            minAge = firstFertileAge(subType, animalType, maxBuyAge)
            if minAge == nil then
                return refuse(REASON.CANNOT_BE_PREGNANT, string.format("(%s has no fertile age up to %d)", subType.name,
                    maxBuyAge))
            end
            Log:trace("RealisticLivestockAPI.createAnimal: rolled age floored at the first fertile age %d", minAge)
        end
    end

    if type(system.countries) ~= "table" or #system.countries == 0 then
        return refuse(REASON.NOT_READY, "(no dealer countries yet)")
    end

    local animal, reason = RLAnimalFactory.build({
        animalSystem = system,
        diseaseManager = g_diseaseManager,
        nameSystem = g_currentMission.animalNameSystem,
        environment = g_currentMission.environment,
    }, {
        animalTypeIndex = subType.typeIndex,
        subTypeIndex = subTypeIndex,
        age = age,
        ageRoll = function(st, at)
            return system:_pickSaleAnimalAge(st, at.averageBuyAge or 12, maxBuyAge, nil, true, minAge)
        end,
        presetIndex = presetIndex,
        name = options.name,
        isPregnant = options.pregnant,
        isCastrated = options.castrated == true,
        forcePregnancy = options.pregnant == true,
    })

    if animal == nil then
        local mapped = (reason == "noLitter" or (reason == "noAge" and options.pregnant == true))
            and REASON.CANNOT_BE_PREGNANT or REASON.FAILED
        return refuse(mapped, string.format("(factory: %s)", tostring(reason)))
    end

    Log:debug("RealisticLivestockAPI.createAnimal: built subType=%s age=%s quality=%s farmId=%s uniqueId=%s pregnant=%s",
        subType.name, tostring(animal.age), RLDealerQualityModel.getPreset(presetIndex).key, tostring(animal.farmId),
        tostring(animal.uniqueId), tostring(animal.isPregnant))
    return animal
end

--- The animals currently in a husbandry pen or a livestock trailer, as handles - however they arrived.
---
--- Works on the server and, read-only, on multiplayer clients. On a client, call it
--- again after a change rather than keeping the returned handles.
---
---     local animals, reason = RealisticLivestockAPI.getAnimalsIn(placeable)
---
---@param target table a husbandry placeable or a livestock trailer vehicle
---@return table|nil animals a fresh array of animal handles (empty when the target holds none)
---@return string|nil reason REASON.NOT_READY or REASON.INVALID_TARGET
function RealisticLivestockAPI.getAnimalsIn(target)
    if not RealisticLivestockAPI.isReady() then notReady("getAnimalsIn") return nil, REASON.NOT_READY end
    if RLAnimalPlacement.classifyTarget(target) == nil then
        Log:debug("RealisticLivestockAPI.getAnimalsIn: refused reason=%s target=%s", REASON.INVALID_TARGET,
            nameOf(target))
        return nil, REASON.INVALID_TARGET
    end
    local animals = RLTrailerEndpointService.getContents(target)
    Log:debug("RealisticLivestockAPI.getAnimalsIn: target=%s animals=%d", nameOf(target), #animals)
    return animals
end

--- What an animal is, as a plain table - a fresh copy every call; changing it changes nothing.
---
---     local info = RealisticLivestockAPI.describeAnimal(animal)
---     -- info = {
---     --     id = {                    -- unique together; stable for the animal's life; all strings
---     --         type    = "COW",
---     --         country = "DE",       -- country of birth, as its area code
---     --         herd    = "214598",   -- herd (farm) the animal was born into
---     --         number  = "710041",   -- the animal's number within that herd
---     --     },
---     --     type = "COW", subType = "COW_ANGUS", gender = "female",
---     --     age = 24, name = "Bella",           -- months; name or nil
---     --     weight = 512.4, targetWeight = 702.0, health = 87,
---     --     normalWeight = 498.7,               -- kg, the normal weight for its age (API_VERSION 2)
---     --     pregnant = true, lactating = false, castrated = false,
---     --     diseased = false,                   -- shows symptoms of a disease right now
---     --     genetics = { health = 1.31, fertility = 1.22, metabolism = 1.40, quality = 1.18,
---     --                  productivity = 1.27 }, -- multipliers 0.25 .. 1.75; productivity only where the type has it
---     -- }
---
--- `genetics` are the stored genes: a castrated male still reports his fertility gene,
--- though he cannot sire (`castrated` says so). `diseased` is false whenever diseases
--- are switched off. An animal can move between pens while diseased; a caller that
--- should not accept a sick animal checks this field.
---
---@param animal table an animal handle
---@return table|nil info
---@return string|nil reason REASON.NOT_READY or REASON.INVALID_ANIMAL
function RealisticLivestockAPI.describeAnimal(animal)
    if not RealisticLivestockAPI.isReady() then notReady("describeAnimal") return nil, REASON.NOT_READY end
    if not RLAnimalPlacement.isAnimal(animal) then
        Log:debug("RealisticLivestockAPI.describeAnimal: refused reason=%s value=%s", REASON.INVALID_ANIMAL,
            tostring(animal))
        return nil, REASON.INVALID_ANIMAL
    end

    local system = animalSystem()
    local subType = system:getSubTypeByIndex(animal.subTypeIndex)
    local typeName = system.typeIndexToName[animal.animalTypeIndex]
    local area = RLConstants.AREA_CODES[animal.birthday.country]

    local genes = animal.genetics or {}
    local genetics = {
        health = genes.health, fertility = genes.fertility, metabolism = genes.metabolism, quality = genes.quality,
    }
    if genes.productivity ~= nil then genetics.productivity = genes.productivity end

    Log:trace("RealisticLivestockAPI.describeAnimal: type=%s farmId=%s uniqueId=%s", tostring(typeName),
        tostring(animal.farmId), tostring(animal.uniqueId))

    return {
        id = {
            type = typeName,
            country = area ~= nil and area.code or tostring(animal.birthday.country),
            herd = tostring(animal.farmId),
            number = tostring(animal.uniqueId),
        },
        type = typeName,
        subType = subType ~= nil and subType.name or nil,
        gender = animal.gender,
        age = animal.age,
        name = animal.name,
        weight = animal.weight,
        targetWeight = animal.targetWeight,
        normalWeight = animal:getNormalWeight(),
        health = animal.health,
        pregnant = animal.isPregnant == true,
        lactating = animal.isLactating == true,
        castrated = animal.isCastrated == true,
        diseased = animal:getHasAnyDisease() == true,
        genetics = genetics,
    }
end


-- ----------------------------------------------------------------------------
-- Value
-- ----------------------------------------------------------------------------

--- What the animal is worth: what a sale pays, with no dealer markup - the best of its meat value and its
--- breeding or production value, after any adjustAnimalValues override, disease-discounted. A raw amount in
--- the game's base currency, never converted. Moves no money.
---
---     local value = RealisticLivestockAPI.getAnimalValue(animal)  --> 2674.80
---
---@param animal table an animal handle
---@return number|nil value
---@return string|nil reason REASON.NOT_READY or REASON.INVALID_ANIMAL
function RealisticLivestockAPI.getAnimalValue(animal)
    if not RealisticLivestockAPI.isReady() then notReady("getAnimalValue") return nil, REASON.NOT_READY end
    if not RLAnimalPlacement.isAnimal(animal) then
        Log:debug("RealisticLivestockAPI.getAnimalValue: refused reason=%s value=%s", REASON.INVALID_ANIMAL,
            tostring(animal))
        return nil, REASON.INVALID_ANIMAL
    end
    local value = animal:getSellPrice()
    Log:debug("RealisticLivestockAPI.getAnimalValue: farmId=%s uniqueId=%s value=%s", tostring(animal.farmId),
        tostring(animal.uniqueId), tostring(value))
    return value
end

--- Override point for changing an animal's values (API_VERSION 2). Every value read calls it before the disease
--- discount, so a sale, the dealer ask, payouts and displays all see one change. Override it on every machine,
--- once per map load from your loadMap (the table is rebuilt before loadMap runs), and call superFunc first:
---
---     local function adjust(animal, superFunc, values, info)
---         values = superFunc(animal, values, info)
---         if values.breeding ~= nil and info.gender == "male" then values.breeding = values.breeding * 1.5 end
---         return values
---     end
---     RealisticLivestockAPI.adjustAnimalValues =
---         Utils.overwrittenFunction(RealisticLivestockAPI.adjustAnimalValues, adjust)
---
--- `values` is a fresh `{ meat, breeding, production }`, each a number or nil; `info` is describeAnimal's table.
--- Change only what is there: a nil stays nil, and a non-number, NaN, negative or infinite result keeps the
--- original value. The herd and best values are derived from what you return. An animal with no meat and no
--- herd value keeps its sale formula price. A value read of the same animal inside your override (a price cap,
--- say) gets the unadjusted values: a recursion guard stops the override calling itself.
---@param animal table an animal handle
---@param values table { meat, breeding, production }
---@param info table describeAnimal(animal)
---@return table values the values, unchanged
function RealisticLivestockAPI.adjustAnimalValues(animal, values, info)
    return values
end


-- ----------------------------------------------------------------------------
-- Adding and moving animals
-- ----------------------------------------------------------------------------

--- Put animals that are in no pen or trailer (from createAnimal) into a husbandry pen or a livestock
--- trailer. Server only. All or nothing: if any check fails, nothing is added.
---
--- Checks, in order: the target is a pen or a livestock trailer; farmId is a real farm (1 to 8) and owns
--- it (an unowned pen reports owner 0 or 15 and is refused); every entry is an animal in no pen or
--- trailer, listed once; the target takes every animal's subtype; a trailer takes one type, the type it
--- already carries; there is room for the whole batch. Moves no money and posts no message.
---
---     local ok, reason = RealisticLivestockAPI.addAnimalsTo(placeable, { animal1, animal2 }, farmId)
---
--- Book anything that depends on the animals arriving (a payment, a message) only after a successful
--- add. To move animals already in a pen or trailer, use moveAnimals.
---
---@param target table a husbandry placeable or a livestock trailer vehicle
---@param animals table array of animal handles
---@param farmId number the farm that receives the animals
---@return boolean ok
---@return string|nil reason one of REASON
function RealisticLivestockAPI.addAnimalsTo(target, animals, farmId)
    if not RealisticLivestockAPI.isReady() then notReady("addAnimalsTo") return false, REASON.NOT_READY end
    if not RLPermissionHelper.isServer() then
        Log:debug("RealisticLivestockAPI.addAnimalsTo: refused reason=%s target=%s", REASON.NOT_SERVER, nameOf(target))
        return false, REASON.NOT_SERVER
    end

    local ok, reason = RLAnimalPlacement.checkAdd(target, animals, farmId)
    if not ok then
        Log:debug("RealisticLivestockAPI.addAnimalsTo: refused reason=%s farmId=%s target=%s", tostring(reason),
            tostring(farmId), nameOf(target))
        return false, reason
    end

    RLAnimalPlacement.add(target, animals)
    Log:debug("RealisticLivestockAPI.addAnimalsTo: added %d animal(s) farmId=%s target=%s", #animals,
        tostring(farmId), nameOf(target))
    return true
end

--- Move animals from one husbandry pen or livestock trailer to another. Server only. Every check runs
--- before anything moves: if any check fails, nothing moves. REASON.FAILED means a step failed after
--- the checks passed; each animal may then be in the source, the target, both or neither, so list both
--- with getAnimalsIn before acting on it.
---
--- Checks, in order: source and target are each a pen or a livestock trailer, and not the same one;
--- every entry is an animal; every animal is in the source (matched by its id, so a handle from an
--- earlier getAnimalsIn still works while the animal is there), listed once; then the target checks of
--- addAnimalsTo. The source's owner is NOT checked: the source may belong to another farm or to no
--- farm, so animals can be taken out of any pen. The calling mod decides where animals may come from.
--- Sick animals move like any other; check describeAnimal's `diseased` first if that matters to you.
---
--- Moves no money and posts no message.
---
---     local ok, reason = RealisticLivestockAPI.moveAnimals(sourcePen, targetTrailer, { animal }, farmId)
---
---@param source table the husbandry placeable or livestock trailer the animals are in
---@param target table the husbandry placeable or livestock trailer to move them to
---@param animals table array of animal handles
---@param farmId number the farm that receives the animals (owner of the target)
---@return boolean ok
---@return string|nil reason one of REASON
function RealisticLivestockAPI.moveAnimals(source, target, animals, farmId)
    if not RealisticLivestockAPI.isReady() then notReady("moveAnimals") return false, REASON.NOT_READY end
    if not RLPermissionHelper.isServer() then
        Log:debug("RealisticLivestockAPI.moveAnimals: refused reason=%s target=%s", REASON.NOT_SERVER, nameOf(target))
        return false, REASON.NOT_SERVER
    end

    local ok, transferListOrReason = RLAnimalPlacement.checkMove(source, target, animals, farmId)
    if not ok then
        Log:debug("RealisticLivestockAPI.moveAnimals: refused reason=%s farmId=%s source=%s target=%s",
            tostring(transferListOrReason), tostring(farmId), nameOf(source), nameOf(target))
        return false, transferListOrReason
    end

    local okAll, deliveredList, err1, err2, errTarget = RLAnimalPlacement.applyMove(source, target,
        transferListOrReason)
    if not okAll then
        Log:warning("RealisticLivestockAPI.moveAnimals: move failed delivered=%d sourceQueue=%s sourceFlush=%s target=%s",
            #deliveredList, tostring(err1), tostring(err2), tostring(errTarget))
        return false, REASON.FAILED
    end

    Log:debug("RealisticLivestockAPI.moveAnimals: moved %d animal(s) farmId=%s source=%s target=%s", #deliveredList,
        tostring(farmId), nameOf(source), nameOf(target))
    return true
end


Log:debug("RealisticLivestockAPI: published, API_VERSION=%d", RealisticLivestockAPI.API_VERSION)
