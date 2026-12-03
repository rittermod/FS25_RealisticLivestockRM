--[[
    RLAnimCurveLoader.lua
    One home for an age curve read with float ages and values, and for the subtype growth curve read.
    The base animal curve loader reads keys as integers, which cuts a fractional value or age.
]]

RLAnimCurveLoader = {}

local Log = RmLogging.getLogger("RLRM")


--- A curve's keys as "[0m=0, 6m=0.5]" for a log line.
---@param curve table|nil AnimCurve, or nil
---@return string formatted "[]" for a nil curve or one without keyframes
function RLAnimCurveLoader.formatKeys(curve)
    if curve == nil or curve.keyframes == nil then
        Log:trace("RLAnimCurveLoader.formatKeys: no curve or no keyframes")
        return "[]"
    end

    local parts = {}
    for _, kf in ipairs(curve.keyframes) do
        table.insert(parts, tostring(kf.time) .. "m=" .. tostring(kf[1]))
    end
    return "[" .. table.concat(parts, ", ") .. "]"
end


--- Load an age curve whose key ages and values are floats; nil when the element is absent or loads no key.
---@param xmlFile table XMLFile handle
---@param key string XML path of the curve element, such as "<subType key>.input.food"
---@return table|nil curve AnimCurve with the readable keys, or nil
function RLAnimCurveLoader.loadFloat(xmlFile, key)
    Log:trace(">>> RLAnimCurveLoader.loadFloat(%s)", tostring(key))

    if not xmlFile:hasProperty(key) then
        Log:trace("<<< RLAnimCurveLoader.loadFloat = nil (absent)")
        return nil
    end

    local curve = AnimCurve.new(linearInterpolator1)
    local loaded = 0
    for _, keyPath in xmlFile:iterator(key .. ".key") do
        local ageMonth = xmlFile:getFloat(keyPath .. "#ageMonth")
        local value = xmlFile:getFloat(keyPath .. "#value")
        local failing = (ageMonth == nil and "ageMonth") or (value == nil and "value") or nil
        if failing ~= nil then
            Log:warning("RLAnimCurveLoader: '%s' curve key '%s' has no readable #%s, skipping the key",
                tostring(xmlFile.filename), tostring(keyPath), failing)
        else
            curve:addKeyframe({ value, time = ageMonth })
            loaded = loaded + 1
        end
    end

    if loaded == 0 then
        Log:warning("RLAnimCurveLoader: '%s' curve '%s' loaded no keys", tostring(xmlFile.filename), tostring(key))
        Log:trace("<<< RLAnimCurveLoader.loadFloat = nil (no keys)")
        return nil
    end

    Log:debug("RLAnimCurveLoader: float curve '%s' loaded %s keyframe(s)", tostring(key), tostring(loaded))
    Log:trace("<<< RLAnimCurveLoader.loadFloat = %s keyframe(s)", tostring(loaded))
    return curve
end


--- Load a subtype's growth curve and check it; nil when absent, empty or rejected.
---@param xmlFile table XMLFile handle
---@param key string XML path of the <growth> element
---@param subTypeName string|nil subtype name for the warning
---@return table|nil curve the accepted AnimCurve, or nil
function RLAnimCurveLoader.loadGrowth(xmlFile, key, subTypeName)
    local curve = RLAnimCurveLoader.loadFloat(xmlFile, key)
    if curve == nil then
        Log:trace("RLAnimCurveLoader.loadGrowth: '%s' has no growth curve at '%s'", tostring(subTypeName),
            tostring(key))
        return nil
    end

    local ok, reason = RLWeightCurve.checkGrowth(curve)
    if not ok then
        Log:warning("RLAnimCurveLoader: '%s' growth curve '%s' %s ignored (%s)", tostring(subTypeName),
            tostring(key), RLAnimCurveLoader.formatKeys(curve), tostring(reason))
        return nil
    end

    Log:debug("RLAnimCurveLoader: '%s' growth curve %s", tostring(subTypeName), RLAnimCurveLoader.formatKeys(curve))
    return curve
end

Log:debug("RLAnimCurveLoader: loaded")
