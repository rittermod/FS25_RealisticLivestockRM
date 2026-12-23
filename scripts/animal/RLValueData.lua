--[[
    RLValueData.lua
    Value data for the meat and herd values: per-type tables (finish, cull classes, old age, herd curves,
    genetics-index weights) and per-subtype money anchors, read from the value* elements of an animals XML.
    One reader serves the bundle, map, map-bridge and pack layers; each layer merges onto the current data,
    and a refused value never overwrites. resolve() overlays type and subtype data for one subtype and
    derives a missing anchor from its sellPrice curve. meatFault() and herdFault() are the one completeness check:
    resolve() warns from it and RLAnimalValue refuses from it. Pure: no g_* reads; RLAnimCurveLoader and
    RLWeightCurve are read at call time.
]]

RLValueData = {}

local Log = RmLogging.getLogger("RLRM")

RLValueData.FAMILIES = { beef = true, dairy = true, pig = true, wool = true, layer = true }
RLValueData.SEXES = { female = true, male = true }
RLValueData.CLASS_MODES = { slide = true, status = true }
RLValueData.OLD_AGE_MODES = { window = true, step = true }
RLValueData.UPLIFT_MODES = { ramp = true, full = true }
RLValueData.INDEX_TRAITS = { "health", "fertility", "productivity", "metabolism", "quality" }

-- Attribute lists per element: name, and whether 0 is accepted (otherwise the value must be above 0).
local MEAT_ATTRS = { { "finishAgeMonth" }, { "youngExponent" }, { "meatAnchorShare" } }
local CLASS_ATTRS = { { "primeEndMonth" }, { "cullFromMonth" }, { "female" }, { "male" }, { "intactYoung" },
    { "bullFromMonth" } }
local OLD_AGE_ATTRS = { { "startMonth" }, { "endMonth" }, { "floor", true }, { "fromMonth" }, { "factor" } }
local HERD_ATTRS = { { "anchorAgeMonth" }, { "premium" }, { "openFromMonth" }, { "openYoung" }, { "openCowFromMonth" },
    { "openCow" }, { "openNoBidMonth" }, { "youngAtFootMonths" }, { "youngAtFoot" }, { "upliftFromMonth" },
    { "layingEndMonth" }, { "maleHerdScale" }, { "dairyMale" }, { "producerShare" } }
local ANCHOR_ATTRS = { "meat", "herd" }

-- Fields each mode's formula reads; a mode missing one cannot be priced.
local CLASS_FIELDS = {
    status = { "female", "male", "bullFromMonth" },
    slide = { "primeEndMonth", "cullFromMonth", "female", "male" }
}
local OLD_AGE_FIELDS = {
    step = { "fromMonth", "factor" },
    window = { "startMonth", "endMonth", "floor" }
}
local NO_MEAT_ANCHOR = "no meat anchor"


local function isFinite(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end


--- Read one numeric attribute; nil when absent, nil plus a WARNING when present but refused.
local function readNumber(xmlFile, path, allowZero, ctx)
    if not xmlFile:hasProperty(path) then
        Log:trace("ValueData: %s '%s' has no %s", ctx.kind, tostring(ctx.owner), path)
        return nil
    end
    local v = xmlFile:getFloat(path)
    local accepted = isFinite(v) and ((allowZero and v >= 0) or (not allowZero and v > 0))
    if not accepted then
        Log:warning("ValueData: %s '%s' refused %s=%s in '%s' (%s)", ctx.kind, tostring(ctx.owner), path,
            tostring(xmlFile:getString(path)), tostring(ctx.layer), allowZero and "need a finite number >= 0"
            or "need a finite number > 0")
        return nil
    end
    return v
end


--- Read one enumerated string attribute; nil when absent, nil plus a WARNING when not one of the allowed values.
local function readEnum(xmlFile, path, allowed, ctx)
    if not xmlFile:hasProperty(path) then
        Log:trace("ValueData: %s '%s' has no %s", ctx.kind, tostring(ctx.owner), path)
        return nil
    end
    local s = xmlFile:getString(path)
    if allowed[s] ~= true then
        Log:warning("ValueData: %s '%s' refused %s=%s in '%s' (not an accepted value)", ctx.kind,
            tostring(ctx.owner), path, tostring(s), tostring(ctx.layer))
        return nil
    end
    return s
end


--- Read the listed numeric attributes of one element into target; returns how many were applied.
local function readAttrs(xmlFile, elemKey, attrs, target, ctx)
    local applied = 0
    for _, attr in ipairs(attrs) do
        local v = readNumber(xmlFile, elemKey .. "#" .. attr[1], attr[2] == true, ctx)
        if v ~= nil then
            target[attr[1]] = v
            applied = applied + 1
        end
    end
    return applied
end


--- Read an element's <key> curve, refused whole when any key's age or value is unusable; nil when keyless.
local function readCurve(xmlFile, elemKey, ctx)
    if not xmlFile:hasProperty(elemKey .. ".key(0)") then
        Log:trace("ValueData: %s '%s' %s has no keys", ctx.kind, tostring(ctx.owner), elemKey)
        return nil
    end
    for _, keyPath in xmlFile:iterator(elemKey .. ".key") do
        local age = xmlFile:getFloat(keyPath .. "#ageMonth")
        local value = xmlFile:getFloat(keyPath .. "#value")
        if not (isFinite(age) and age >= 0 and isFinite(value) and value >= 0) then
            Log:warning("ValueData: %s '%s' refused curve '%s' in '%s' (key '%s' age %s value %s)", ctx.kind,
                tostring(ctx.owner), elemKey, tostring(ctx.layer), keyPath,
                tostring(xmlFile:getString(keyPath .. "#ageMonth")), tostring(xmlFile:getString(keyPath .. "#value")))
            return nil
        end
    end
    local curve = RLAnimCurveLoader.loadFloat(xmlFile, elemKey)
    Log:trace("ValueData: %s '%s' curve %s read", ctx.kind, tostring(ctx.owner), elemKey)
    return curve
end


--- Merge the family-tagged elements named elemName under key into data[elemName][tag].
local function readTagged(xmlFile, key, elemName, data, ctx, readOne)
    local applied = 0
    for _, elemKey in xmlFile:iterator(key .. "." .. elemName) do
        local familyPath = elemKey .. "#family"
        local family = readEnum(xmlFile, familyPath, RLValueData.FAMILIES, ctx)
        if family == nil and xmlFile:hasProperty(familyPath) then
            Log:trace("ValueData: %s '%s' skips %s (refused family)", ctx.kind, tostring(ctx.owner), elemKey)
        else
            local n = readOne(elemKey, family or "")
            applied = applied + n
            Log:trace("ValueData: %s '%s' %s family=%s applied %s value(s)", ctx.kind, tostring(ctx.owner),
                elemName, tostring(family), tostring(n))
        end
    end
    return applied
end


--- Record an element kind that applied n values, with its TRACE line; nothing when n is 0.
local function noteApplied(kinds, ctx, name, n)
    if n > 0 then
        table.insert(kinds, name)
        Log:trace("ValueData: %s '%s' %s applied %s value(s)", ctx.kind, tostring(ctx.owner), name, tostring(n))
    end
end


--- Read every value element of one type or subtype block onto data; shared by readType and readSubType.
local function readBlock(xmlFile, key, data, ctx)
    local kinds = {}

    data.valueMeat = data.valueMeat or {}
    local meatKey = key .. ".valueMeat"
    local nMeat = readAttrs(xmlFile, meatKey, MEAT_ATTRS, data.valueMeat, ctx)
    local family = readEnum(xmlFile, meatKey .. "#family", RLValueData.FAMILIES, ctx)
    if family ~= nil then
        data.valueMeat.family = family
        nMeat = nMeat + 1
    end
    noteApplied(kinds, ctx, "valueMeat", nMeat)

    data.valueClass = data.valueClass or {}
    local nClass = readTagged(xmlFile, key, "valueClass", data, ctx, function(elemKey, tag)
        local target = data.valueClass[tag] or {}
        local n = readAttrs(xmlFile, elemKey, CLASS_ATTRS, target, ctx)
        local mode = readEnum(xmlFile, elemKey .. "#mode", RLValueData.CLASS_MODES, ctx)
        if mode ~= nil then
            target.mode = mode
            n = n + 1
        end
        local steps = readCurve(xmlFile, elemKey, ctx)
        if steps ~= nil then
            target.primeSteps = steps
            n = n + 1
        end
        data.valueClass[tag] = target
        return n
    end)
    noteApplied(kinds, ctx, "valueClass", nClass)

    data.valueOldAge = data.valueOldAge or {}
    local oldKey = key .. ".valueOldAge"
    local nOld = readAttrs(xmlFile, oldKey, OLD_AGE_ATTRS, data.valueOldAge, ctx)
    local oldMode = readEnum(xmlFile, oldKey .. "#mode", RLValueData.OLD_AGE_MODES, ctx)
    if oldMode ~= nil then
        data.valueOldAge.mode = oldMode
        nOld = nOld + 1
    end
    noteApplied(kinds, ctx, "valueOldAge", nOld)

    data.valueHerdCurve = data.valueHerdCurve or {}
    data.valueHerdRef = data.valueHerdRef or {}
    local nCurve = readTagged(xmlFile, key, "valueHerdCurve", data, ctx, function(elemKey, tag)
        local sex = readEnum(xmlFile, elemKey .. "#sex", RLValueData.SEXES, ctx)
        if sex == nil then
            -- A refused sex has already warned in readEnum; only a missing one warns here.
            if not xmlFile:hasProperty(elemKey .. "#sex") then
                Log:warning("ValueData: %s '%s' valueHerdCurve '%s' in '%s' has no sex, skipped", ctx.kind,
                    tostring(ctx.owner), elemKey, tostring(ctx.layer))
            end
            Log:trace("ValueData: %s '%s' skips %s (no accepted sex)", ctx.kind, tostring(ctx.owner), elemKey)
            return 0
        end
        -- The reference is read before the curve, so a keyless layer can change the reference alone.
        local n = 0
        local reference = readNumber(xmlFile, elemKey .. "#reference", false, ctx)
        if reference ~= nil then
            data.valueHerdRef[tag .. "|" .. sex] = reference
            n = 1
        end
        local curve = readCurve(xmlFile, elemKey, ctx)
        if curve == nil then
            Log:trace("ValueData: %s '%s' %s keeps the current curve (no curve), reference %s", ctx.kind,
                tostring(ctx.owner), elemKey, tostring(reference))
            return n
        end
        data.valueHerdCurve[tag .. "|" .. sex] = curve
        return n + 1
    end)
    noteApplied(kinds, ctx, "valueHerdCurve", nCurve)

    data.valueIndex = data.valueIndex or {}
    local nIndex = 0
    for _, elemKey in xmlFile:iterator(key .. ".valueIndex") do
        local idxFamily = readEnum(xmlFile, elemKey .. "#family", RLValueData.FAMILIES, ctx)
        if idxFamily == nil then
            -- A refused family has already warned in readEnum; only a missing one warns here.
            if not xmlFile:hasProperty(elemKey .. "#family") then
                Log:warning("ValueData: %s '%s' valueIndex '%s' in '%s' has no family, skipped", ctx.kind,
                    tostring(ctx.owner), elemKey, tostring(ctx.layer))
            end
            Log:trace("ValueData: %s '%s' skips %s (no accepted family)", ctx.kind, tostring(ctx.owner), elemKey)
        else
            local target = data.valueIndex[idxFamily] or {}
            for _, trait in ipairs(RLValueData.INDEX_TRAITS) do
                local v = readNumber(xmlFile, elemKey .. "#" .. trait, true, ctx)
                if v ~= nil then
                    target[trait] = v
                    nIndex = nIndex + 1
                end
            end
            data.valueIndex[idxFamily] = target
        end
    end
    noteApplied(kinds, ctx, "valueIndex", nIndex)

    data.valueHerd = data.valueHerd or {}
    local herdKey = key .. ".valueHerd"
    local nHerd = readAttrs(xmlFile, herdKey, HERD_ATTRS, data.valueHerd, ctx)
    local uplift = readEnum(xmlFile, herdKey .. "#uplift", RLValueData.UPLIFT_MODES, ctx)
    if uplift ~= nil then
        data.valueHerd.uplift = uplift
        nHerd = nHerd + 1
    end
    noteApplied(kinds, ctx, "valueHerd", nHerd)

    return kinds
end


--- Read a type block's value elements onto typeData (the bundle, map or a bridge/pack layer).
---@param xmlFile table XMLFile holding the block
---@param key string XML key of the <animal> element
---@param typeData table|nil current value data of the type; a new table when nil
---@param layer string|nil the file or bridge/pack name, for the log lines
---@return table typeData the merged value data
function RLValueData.readType(xmlFile, key, typeData, layer)
    typeData = typeData or {}
    local ctx = { kind = "type", owner = xmlFile:getString(key .. "#type"), layer = layer }
    local kinds = readBlock(xmlFile, key, typeData, ctx)
    if #kinds > 0 then
        Log:debug("ValueData: type '%s' from '%s' applied %s", tostring(ctx.owner), tostring(layer),
            table.concat(kinds, ", "))
    else
        Log:trace("ValueData: type '%s' from '%s' carries no value data", tostring(ctx.owner), tostring(layer))
    end
    return typeData
end


--- Read a subtype block's value data; sellPrice with no accepted anchor marks that anchor for re-derivation.
---@param xmlFile table XMLFile holding the block
---@param key string XML key of the <subType> element
---@param subTypeData table|nil current value data of the subtype; a new table when nil
---@param layer string|nil the file or bridge/pack name, for the log lines
---@return table subTypeData the merged value data
function RLValueData.readSubType(xmlFile, key, subTypeData, layer)
    subTypeData = subTypeData or {}
    local ctx = { kind = "subtype", owner = xmlFile:getString(key .. "#subType"), layer = layer }
    local kinds = readBlock(xmlFile, key, subTypeData, ctx)

    subTypeData.anchors = subTypeData.anchors or {}
    local hasSellPrice = xmlFile:hasProperty(key .. ".sellPrice")
    local states = {}
    for _, name in ipairs(ANCHOR_ATTRS) do
        local v = readNumber(xmlFile, key .. ".valueAnchor#" .. name, false, ctx)
        if v ~= nil then
            subTypeData.anchors[name] = { value = v, state = "authored" }
            table.insert(states, name .. "=authored")
        elseif hasSellPrice then
            subTypeData.anchors[name] = { state = "derive" }
            table.insert(states, name .. "=derive")
        end
    end

    if #kinds > 0 or #states > 0 then
        Log:debug("ValueData: subtype '%s' from '%s' applied %s; anchors %s", tostring(ctx.owner),
            tostring(layer), #kinds > 0 and table.concat(kinds, ", ") or "-",
            #states > 0 and table.concat(states, ", ") or "unchanged")
    else
        Log:trace("ValueData: subtype '%s' from '%s' carries no value data", tostring(ctx.owner), tostring(layer))
    end
    return subTypeData
end


--- Overlay src's attributes on dst; a curve field is replaced only when src has one.
local function overlay(dst, src)
    for k, v in pairs(src or {}) do
        dst[k] = v
    end
end


--- The first field of names that tbl lacks, or nil when it carries all of them.
local function firstMissing(tbl, names)
    for _, name in ipairs(names or {}) do
        if tbl[name] == nil then
            return name
        end
    end
    return nil
end


--- Age of the first curve key whose value is at or above 1, or nil.
---@param curve table a herd curve
---@return number|nil ageMonth the key's age in months
function RLValueData.firstFullAge(curve)
    for _, key in ipairs(curve.keyframes) do
        if key[1] >= 1 then
            return key.time
        end
    end
    return nil
end


--- The first gap that stops a resolved table being priced for meat; RLAnimalValue refuses on it.
---@param r table the resolved table
---@return string|nil fault the element and field at fault, or nil when it can be priced
function RLValueData.meatFault(r)
    if r.meatAnchor == nil then
        return NO_MEAT_ANCHOR
    end
    if not (r.finishWeight ~= nil and r.finishWeight > 0) then
        return "finish weight not above 0: " .. tostring(r.finishWeight)
    end
    local class, oldAge = r.class, r.oldAge
    local missing = firstMissing(class, CLASS_FIELDS[class.mode])
    if missing ~= nil then
        return "valueClass mode " .. tostring(class.mode) .. " lacks " .. missing
    end
    if class.mode == "slide" and not (class.cullFromMonth - class.primeEndMonth > 0) then
        return "valueClass span not above 0: cullFromMonth " .. tostring(class.cullFromMonth) .. ", primeEndMonth "
            .. tostring(class.primeEndMonth)
    end
    missing = firstMissing(oldAge, OLD_AGE_FIELDS[oldAge.mode])
    if missing ~= nil then
        return "valueOldAge mode " .. tostring(oldAge.mode) .. " lacks " .. missing
    end
    if oldAge.mode == "window" and not (oldAge.endMonth - oldAge.startMonth > 0) then
        return "valueOldAge span not above 0: endMonth " .. tostring(oldAge.endMonth) .. ", startMonth "
            .. tostring(oldAge.startMonth)
    end
    return nil
end


--- The first gap that stops a resolved table being valued for breeding or production; RLAnimalValue refuses on it.
---@param r table the resolved table
---@param female boolean whether the animal is a female
---@return string|nil fault the element and field at fault, or nil when it can be valued
function RLValueData.herdFault(r, female)
    local herd = r.herd or {}
    if r.herdCurve == nil then
        return "no valueHerdCurve for its sex and family"
    end
    if r.herdReference == nil then
        return "valueHerdCurve lacks reference"
    end
    if female then
        if r.herdAnchor == nil then
            return "no herd anchor"
        end
        if r.herdAnchorAgeMonth == nil then
            return "valueHerd lacks anchorAgeMonth"
        end
        if herd.uplift ~= "full" then
            if r.meatAnchor == nil then
                return NO_MEAT_ANCHOR
            end
            if herd.upliftFromMonth == nil then
                return "valueHerd uplift ramp lacks upliftFromMonth"
            end
        end
    else
        if r.meatAnchor == nil then
            return NO_MEAT_ANCHOR
        end
        if herd.maleHerdScale ~= nil and RLValueData.firstFullAge(r.herdCurve) == nil then
            return "valueHerd maleHerdScale needs a valueHerdCurve key at or above 1"
        end
    end
    return nil
end


--- The faults resolve() warns about, leaving out a missing anchor, which has its own warning.
---@param r table the resolved table
---@param female boolean whether the subtype is a female
---@return string|nil meatFault the meat side's fault, or nil
---@return string|nil herdFault the herd side's fault, or nil
function RLValueData.reportableFaults(r, female)
    local meatFault = nil
    if r.meatAnchor ~= nil then
        meatFault = RLValueData.meatFault(r)
    end

    -- No herd curve is a gap only beside an authored herd anchor (a horse or an alpaca has neither).
    if r.herdCurve == nil and r.herdAnchorSource ~= "authored" then
        Log:trace("ValueData.reportableFaults: no herd curve and no authored herd anchor, herd side not checked")
        return meatFault, nil
    end
    if female and r.herdAnchor == nil then
        Log:trace("ValueData.reportableFaults: missing herd anchor already reported, herd side not checked")
        return meatFault, nil
    end
    local herdFault = RLValueData.herdFault(r, female)
    if herdFault == NO_MEAT_ANCHOR then
        Log:trace("ValueData.reportableFaults: herd side lacks only the meat anchor already reported")
        herdFault = nil
    end
    return meatFault, herdFault
end


--- Resolve one subtype (type data overlaid by subtype data); warns once per side when the merged data has a gap.
---@param subType table the subtype
---@param animalType table|nil its animal type
---@return table|nil resolved the resolved table, or nil when the type has no value data
function RLValueData.resolve(subType, animalType)
    local typeData = animalType ~= nil and animalType.valueData or nil
    local subData = subType.valueData or {}
    if typeData == nil then
        Log:trace("ValueData.resolve: '%s' type has no value data", tostring(subType.name))
        return nil
    end

    local meat = {}
    overlay(meat, typeData.valueMeat)
    overlay(meat, subData.valueMeat)
    if meat.finishAgeMonth == nil then
        Log:trace("ValueData.resolve: '%s' has no finish age", tostring(subType.name))
        return nil
    end
    local family = meat.family
    local sex = subType.gender == "male" and "male" or "female"

    local class = {}
    local typeClass, subClass = typeData.valueClass or {}, subData.valueClass or {}
    overlay(class, typeClass[""])
    if family ~= nil then overlay(class, typeClass[family]) end
    overlay(class, subClass[""])
    if family ~= nil then overlay(class, subClass[family]) end

    local oldAge = {}
    overlay(oldAge, typeData.valueOldAge)
    overlay(oldAge, subData.valueOldAge)

    local typeCurves, subCurves = typeData.valueHerdCurve or {}, subData.valueHerdCurve or {}
    local herdCurve = typeCurves["|" .. sex]
    if family ~= nil then herdCurve = typeCurves[family .. "|" .. sex] or herdCurve end
    herdCurve = subCurves["|" .. sex] or herdCurve
    if family ~= nil then herdCurve = subCurves[family .. "|" .. sex] or herdCurve end

    -- The reference resolves with the curve's precedence, whichever element supplied the curve.
    local typeRefs, subRefs = typeData.valueHerdRef or {}, subData.valueHerdRef or {}
    local herdReference = typeRefs["|" .. sex]
    if family ~= nil then herdReference = typeRefs[family .. "|" .. sex] or herdReference end
    herdReference = subRefs["|" .. sex] or herdReference
    if family ~= nil then herdReference = subRefs[family .. "|" .. sex] or herdReference end

    local index = nil
    if family ~= nil then
        local typeIndex, subIndex = typeData.valueIndex or {}, subData.valueIndex or {}
        if typeIndex[family] ~= nil or subIndex[family] ~= nil then
            index = {}
            overlay(index, typeIndex[family])
            overlay(index, subIndex[family])
        end
    end

    local herd = {}
    overlay(herd, typeData.valueHerd)
    overlay(herd, subData.valueHerd)

    local isMale = sex == "male"
    local finishAge = meat.finishAgeMonth
    local r = {
        family = family,
        finishAgeMonth = finishAge,
        finishWeight = RLWeightCurve.weightAt(subType, subType.targetWeight, finishAge, 1, isMale),
        youngExponent = meat.youngExponent,
        meatAnchorShare = meat.meatAnchorShare,
        class = class,
        oldAge = oldAge,
        herdCurve = herdCurve,
        herdReference = herdReference,
        herd = herd,
        index = index,
        herdAnchorAgeMonth = herd.anchorAgeMonth,
        herdPremium = herd.premium
    }

    local anchors = subData.anchors or {}
    local meatAnchor = anchors.meat
    if meatAnchor ~= nil and meatAnchor.state == "authored" and meatAnchor.value ~= nil then
        r.meatAnchor, r.meatAnchorSource = meatAnchor.value, "authored"
    else
        local curveValue = subType.sellPrice ~= nil and subType.sellPrice:get(finishAge) or nil
        local share = r.meatAnchorShare
        if isFinite(curveValue) and curveValue > 0 and share ~= nil then
            r.meatAnchor, r.meatAnchorSource = curveValue * share, "derived"
            Log:debug("ValueData: '%s' meat anchor derived: sellPrice(%s)=%s x share %s = %s", tostring(subType.name),
                tostring(finishAge), tostring(curveValue), tostring(share), tostring(r.meatAnchor))
        else
            Log:warning("ValueData: '%s' has no meat anchor (sellPrice(%s)=%s, share %s)", tostring(subType.name),
                tostring(finishAge), tostring(curveValue), tostring(share))
        end
    end

    if not isMale then
        local herdAnchor = anchors.herd
        if herdAnchor ~= nil and herdAnchor.state == "authored" and herdAnchor.value ~= nil then
            r.herdAnchor, r.herdAnchorSource = herdAnchor.value, "authored"
        elseif r.meatAnchor ~= nil and r.herdPremium ~= nil then
            r.herdAnchor, r.herdAnchorSource = r.meatAnchor * r.herdPremium, "derived"
            Log:debug("ValueData: '%s' herd anchor derived: meat anchor %s x premium %s = %s", tostring(subType.name),
                tostring(r.meatAnchor), tostring(r.herdPremium), tostring(r.herdAnchor))
        elseif herdCurve == nil then
            -- Meat data and no herd data (a horse or an alpaca): nothing to anchor, so nothing to warn about.
            Log:trace("ValueData.resolve: '%s' has no herd curve, so no herd anchor", tostring(subType.name))
        else
            Log:warning("ValueData: '%s' has no herd anchor (meat anchor %s, premium %s)", tostring(subType.name),
                tostring(r.meatAnchor), tostring(r.herdPremium))
        end
    end

    local meatFault, herdFault = RLValueData.reportableFaults(r, not isMale)
    if meatFault ~= nil then
        Log:warning("ValueData: '%s' has incomplete meat data (%s)", tostring(subType.name), meatFault)
    end
    if herdFault ~= nil then
        Log:warning("ValueData: '%s' has incomplete herd data (%s)", tostring(subType.name), herdFault)
    end

    Log:trace("ValueData.resolve: '%s' family=%s finish=%s m / %s kg, class %s, herd curve %s, "
        .. "reference %s, index %s, "
        .. "meat %s (%s), herd %s (%s)", tostring(subType.name), tostring(family), tostring(finishAge),
        tostring(r.finishWeight), tostring(class.mode), herdCurve ~= nil and "set" or "none", tostring(herdReference),
        index ~= nil and "set" or "none", tostring(r.meatAnchor), tostring(r.meatAnchorSource),
        tostring(r.herdAnchor), tostring(r.herdAnchorSource))
    return r
end


--- The animal type of a subtype, by index.
local function typeOf(subType, animalSystem)
    local types = animalSystem ~= nil and animalSystem.types or nil
    return types ~= nil and types[subType.typeIndex] or nil
end


--- Resolve every registered subtype, overwrite each memo and log one INFO summary.
---@param animalSystem table the animal system holding types and subTypes
function RLValueData.resolveAll(animalSystem)
    animalSystem.rlValueDataReported = {}
    local resolved, authored, derived, missing = 0, 0, 0, 0
    local noDataNames = {}

    for _, subType in ipairs(animalSystem.subTypes or {}) do
        local animalType = typeOf(subType, animalSystem)
        local r = RLValueData.resolve(subType, animalType)
        subType.rlValueMemo = { result = r }
        if r == nil then
            local typeName = animalType ~= nil and animalType.name or tostring(subType.typeIndex)
            if animalSystem.rlValueDataReported[typeName] == nil then
                animalSystem.rlValueDataReported[typeName] = true
                table.insert(noDataNames, typeName)
                Log:debug("ValueData: type '%s' has no value data; its subtypes resolve to nil", typeName)
            end
        else
            resolved = resolved + 1
            local sources = { r.meatAnchorSource or "none" }
            -- A female with no herd curve has no herd anchor to count, authored or missing.
            if subType.gender ~= "male" and (r.herdAnchorSource ~= nil or r.herdCurve ~= nil) then
                table.insert(sources, r.herdAnchorSource or "none")
            elseif subType.gender ~= "male" then
                Log:trace("ValueData.resolveAll: '%s' has no herd curve, herd anchor not counted",
                    tostring(subType.name))
            end
            for _, source in ipairs(sources) do
                if source == "authored" then
                    authored = authored + 1
                elseif source == "derived" then
                    derived = derived + 1
                else
                    missing = missing + 1
                end
            end
        end
    end

    table.sort(noDataNames)
    Log:info("ValueData: %s subtypes resolved; anchors %s authored, %s derived, %s without anchor; "
        .. "types without value data: %s", tostring(resolved), tostring(authored), tostring(derived),
        tostring(missing), #noDataNames > 0 and table.concat(noDataNames, ", ") or "none")
end


--- The resolved value table of a subtype, memoised; resolves lazily a subtype resolveAll did not reach.
---@param subType table the subtype
---@param animalSystem table the animal system the subtype belongs to
---@return table|nil resolved the resolved table, or nil when its type has no value data
function RLValueData.get(subType, animalSystem)
    local memo = subType.rlValueMemo
    if memo ~= nil then
        Log:trace("ValueData.get: '%s' from the memo", tostring(subType.name))
        return memo.result
    end
    local r = RLValueData.resolve(subType, typeOf(subType, animalSystem))
    subType.rlValueMemo = { result = r }
    Log:debug("ValueData: '%s' resolved lazily (meat %s, herd %s)", tostring(subType.name),
        r ~= nil and tostring(r.meatAnchorSource) or "no value data", r ~= nil and tostring(r.herdAnchorSource) or "-")
    return r
end


Log:debug("RLValueData: loaded")
