--[[
    RLAnimalValueInputs.lua
    Builds the plain inputs table RLAnimalValue reads for one animal: its state, its type's fertility curve, its
    subtype's reproduction ages and one output path (milk, else pallets) priced at the static fill-type price. The
    type module's addValueInputs hook then adds the type's care values.
    Pure: every engine object arrives in env; no g_* reads, no settings.
]]

RLAnimalValueInputs = {}

local Log = RmLogging.getLogger("RLRM")


--- True when an output curve carries at least one key.
---@param curve table|nil the AnimCurve
---@return boolean hasKeys
local function hasKeys(curve)
    return curve ~= nil and curve.keyframes ~= nil and #curve.keyframes > 0
end


--- One output entry priced at its fill type's static price, or nil when it has no keys or its fill type does not
--- resolve.
---@param entry table|nil the subtype's output entry { fillType = index, curve = AnimCurve }
---@param pathName string "milk" or "pallets", for the log line
---@param fillTypeManager table the fill type manager
---@param subTypeName string|nil the subtype's name, for the log line
---@return table|nil output { curve, pricePerLiter, fillTypeName }
local function outputOf(entry, pathName, fillTypeManager, subTypeName)
    if entry == nil then
        return nil
    end
    if not hasKeys(entry.curve) then
        Log:trace("RLAnimalValueInputs: %s %s output has no keys, absent", tostring(subTypeName), pathName)
        return nil
    end
    local fillType = nil
    if entry.fillType ~= nil then
        fillType = fillTypeManager:getFillTypeByIndex(entry.fillType)
    end
    if fillType == nil then
        Log:trace("RLAnimalValueInputs: %s %s output fill type %s does not resolve, absent", tostring(subTypeName),
            pathName, tostring(entry.fillType))
        return nil
    end
    return { curve = entry.curve, pricePerLiter = fillType.pricePerLiter, fillTypeName = fillType.name }
end


--- The value inputs of one animal.
---@param animal table Animal instance
---@param env table { subType, animalType, valueData, monthFraction, fillTypeManager, typeModule }
---@return table inputs the flat inputs table getAllValues reads
function RLAnimalValueInputs.build(animal, env)
    local subType = env.subType
    local subTypeName = subType ~= nil and subType.name or nil

    local output = nil
    local outputs = subType ~= nil and subType.output or nil
    if outputs ~= nil then
        output = outputOf(outputs.milk, "milk", env.fillTypeManager, subTypeName)
        if output == nil then
            output = outputOf(outputs.pallets, "pallets", env.fillTypeManager, subTypeName)
        end
    end

    local inputs = {
        age = animal.age,
        curveAge = animal.age + (env.monthFraction or 0),
        weight = animal.weight,
        targetWeight = animal.targetWeight,
        gender = animal.gender,
        isCastrated = animal.isCastrated,
        isParent = animal.isParent,
        isPregnant = animal.isPregnant,
        isLactating = animal.isLactating,
        monthsSinceLastBirth = animal.monthsSinceLastBirth,
        genetics = animal.genetics,
        health = animal.health,
        subType = subType,
        fertility = env.animalType ~= nil and env.animalType.fertility or nil,
        reproductionMinAgeMonth = subType ~= nil and subType.reproductionMinAgeMonth or nil,
        reproductionDurationMonth = subType ~= nil and subType.reproductionDurationMonth or nil,
        output = output
    }

    local typeModule = env.typeModule
    if typeModule ~= nil and typeModule.addValueInputs ~= nil then
        Log:trace("RLAnimalValueInputs.build: the type's addValueInputs hook (farmId=%s uniqueId=%s)",
            tostring(animal.farmId), tostring(animal.uniqueId))
        typeModule.addValueInputs(animal, inputs, env)
    end

    Log:trace("RLAnimalValueInputs.build: farmId=%s uniqueId=%s subType=%s age=%s curveAge=%s output=%s careRole=%s",
        tostring(animal.farmId), tostring(animal.uniqueId), tostring(subTypeName), tostring(inputs.age),
        tostring(inputs.curveAge), output ~= nil and tostring(output.fillTypeName) or "none",
        tostring(inputs.careRole))
    return inputs
end


Log:debug("RLAnimalValueInputs: loaded")
