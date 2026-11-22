-- RLFilterSerialization.lua
-- Recursive XML writer/reader for saveable filter records.
--
-- Canonical XML key contract:
--
--   rm_RlSettings.filters.filter(i)
--     @id, @name, @animalType, @farmId, @version
--     .group                       -- root group, exactly one
--       @op                        -- "AND" | "OR"
--       .condition(j)
--         @field, @cmp, @value     -- scalar (type per catalog)
--         .value(k)                -- list elements; also any a kept condition was saved with
--       .group(j)                  -- nested child group (recursive)
--
-- Value encoding is driven by RLFilterFieldCatalog entry.type:
--   number -> setFloat/getFloat
--   bool   -> setBool /getBool
--   enum   -> setString/getString
--   string -> setString/getString (same codec as enum; semantic split only)
--
-- animalType is stored as the STABLE STRING NAME, not the runtime int index, so it survives
-- AnimalType reordering across game versions or mod sets. The MP wire still carries the index.
--
-- A condition this module cannot read or type is KEPT as text under `raw` and written back as
-- that text, so it never leaves the filter; the evaluator makes such a filter match nothing.
-- A filter with no id, no `.group` or an unresolved animalType is skipped.

local Log = RmLogging.getLogger("RLRM")

RLFilterSerialization = {}

-- =============================================================================
-- Type codecs (driven by RLFilterFieldCatalog entry.type)
-- =============================================================================

--- Per-catalog-type XML read/write functions. Keyed by catalog `type` value.
---@type table<string, { write: fun(x:table, k:string, v:any), read: fun(x:table, k:string, d:any):any }>
local TYPE_CODECS = {
    number = {
        write = function(x, k, v) x:setFloat(k, v) end,
        read  = function(x, k, d) return x:getFloat(k, d) end,
    },
    bool = {
        write = function(x, k, v) x:setBool(k, v) end,
        read  = function(x, k, d) return x:getBool(k, d) end,
    },
    enum = {
        write = function(x, k, v) x:setString(k, v) end,
        read  = function(x, k, d) return x:getString(k, d) end,
    },
    string = {
        write = function(x, k, v) x:setString(k, v) end,
        read  = function(x, k, d) return x:getString(k, d) end,
    },
}

-- =============================================================================
-- AnimalType int <-> stable name (warn on silent drops)
-- =============================================================================

--- Per-process dedup for type resolution warnings: one per distinct bad input.
local _warnedTypeIndex = {}
local _warnedTypeName  = {}

--- Resolve an AnimalType int index back to its stable string name, or nil.
---
--- A failed resolution warns once per idx: a silent nil would demote a typed
--- filter to global scope on re-save.
---@param idx integer|nil
---@return string|nil name
local function animalTypeIndexToName(idx)
    if idx == nil then return nil end
    if _G.AnimalType == nil then
        if not _warnedTypeIndex[idx] then
            Log:warning("RLFilterSerialization.animalTypeIndexToName: _G.AnimalType is nil; cannot resolve idx=%s (scope will be silently dropped)",
                tostring(idx))
            _warnedTypeIndex[idx] = true
        end
        return nil
    end
    for name, i in pairs(_G.AnimalType) do
        if type(i) == "number" and i == idx then return name end
    end
    if not _warnedTypeIndex[idx] then
        Log:warning("RLFilterSerialization.animalTypeIndexToName: idx=%s not registered in AnimalType; filter scope will persist as global on next save",
            tostring(idx))
        _warnedTypeIndex[idx] = true
    end
    return nil
end

--- Resolve a stable AnimalType name back to its runtime int index, or nil; the caller warns on a miss.
---@param name string|nil
---@return integer|nil index
local function animalTypeNameToIndex(name)
    if name == nil or name == "" then return nil end
    if _G.AnimalType == nil then
        if not _warnedTypeName[name] then
            Log:warning("RLFilterSerialization.animalTypeNameToIndex: _G.AnimalType is nil; cannot resolve name=%s", tostring(name))
            _warnedTypeName[name] = true
        end
        return nil
    end
    local idx = _G.AnimalType[name]
    if type(idx) == "number" then return idx end
    Log:trace("RLFilterSerialization.animalTypeNameToIndex: name='%s' not registered in AnimalType", tostring(name))
    return nil
end

-- =============================================================================
-- cmp validation (whitelist against catalog field.cmps)
-- =============================================================================

--- True when `cmp` appears in `field.cmps`, so a refused comparator is
--- kept as text at the I/O boundary.
---@param field table catalog entry
---@param cmp string
---@return boolean
local function isCmpAllowed(field, cmp)
    if field == nil or field.cmps == nil then return false end
    for _, allowed in ipairs(field.cmps) do
        if allowed == cmp then return true end
    end
    return false
end

-- =============================================================================
-- Condition (leaf) IO
-- =============================================================================

--- Why the typed writer cannot write this condition, or nil when it can.
---@param cond table|nil
---@return string|nil reason
local function getUntypeableReason(cond)
    if cond == nil or cond.field == nil or cond.cmp == nil then return "missing field or comparator" end
    local field = RLFilterFieldCatalog.get(cond.field)
    if field == nil then return "unknown field" end
    if not isCmpAllowed(field, cond.cmp) then return "comparator not allowed" end
    if TYPE_CODECS[field.type] == nil then return "unknown value type" end

    if cond.cmp == "in" or cond.cmp == "notin" then
        if type(cond.value) ~= "table" or #cond.value == 0 then return "no list values" end
        for i = 1, #cond.value do
            if cond.value[i] == nil or cond.value[i] == "" then return "empty list value" end
        end
    elseif cond.value == nil then
        return "missing value"
    end
    return nil
end

--- True for NaN and both infinities, which `!=` and `notin` would match.
---@param v any
---@return boolean
local function isNonFinite(v)
    return type(v) == "number" and (v ~= v or v == math.huge or v == -math.huge)
end

--- Write a kept condition as the text it holds, through string setters only.
---@param xmlFile table XMLFile handle
---@param condKey string path prefix for this condition
---@param cond table|nil raw or untypeable condition
local function writeRawCondition(xmlFile, condKey, cond)
    local kept = RLFilterFieldCatalog.toRawCondition(cond)
    -- #field is always written, so the element exists and the next index stays reachable.
    xmlFile:setString(condKey .. "#field", kept.field or "")
    if kept.cmp ~= nil then xmlFile:setString(condKey .. "#cmp", kept.cmp) end
    if kept.raw.value ~= nil then xmlFile:setString(condKey .. "#value", kept.raw.value) end
    for k, text in ipairs(kept.raw.values) do
        xmlFile:setString(string.format("%s.value(%d)#value", condKey, k - 1), text)
    end
    Log:trace("RLFilterSerialization.writeRawCondition: %s field=%s cmp=%s kept as text, list#=%d",
        tostring(condKey), tostring(kept.field), tostring(kept.cmp), #kept.raw.values)
end

--- Write a single condition node into `condKey`: typed, or as text when it cannot be typed.
---@param xmlFile table XMLFile handle
---@param condKey string path prefix for this condition
---@param cond table|nil { field, cmp, value } or { field, cmp, raw }
local function writeCondition(xmlFile, condKey, cond)
    if cond ~= nil and cond.raw ~= nil then
        Log:trace("RLFilterSerialization.writeCondition: %s is already raw", tostring(condKey))
        writeRawCondition(xmlFile, condKey, cond)
        return
    end

    local reason = getUntypeableReason(cond)
    if reason ~= nil then
        Log:warning("RLFilterSerialization.writeCondition: %s at %s (field=%s cmp=%s); saving it as text",
            reason, tostring(condKey), tostring(cond and cond.field), tostring(cond and cond.cmp))
        writeRawCondition(xmlFile, condKey, cond)
        return
    end

    local codec = TYPE_CODECS[RLFilterFieldCatalog.get(cond.field).type]
    xmlFile:setString(condKey .. "#field", cond.field)
    xmlFile:setString(condKey .. "#cmp", cond.cmp)

    if cond.cmp == "in" or cond.cmp == "notin" then
        for k, v in ipairs(cond.value) do
            local vKey = string.format("%s.value(%d)", condKey, k - 1)
            codec.write(xmlFile, vKey .. "#value", v)
        end
        Log:trace("RLFilterSerialization.writeCondition: %s field=%s cmp=%s list#=%d",
            condKey, cond.field, cond.cmp, #cond.value)
    else
        codec.write(xmlFile, condKey .. "#value", cond.value)
        Log:trace("RLFilterSerialization.writeCondition: %s field=%s cmp=%s value=%s",
            condKey, cond.field, cond.cmp, tostring(cond.value))
    end
end

--- Read the typed value or list of a condition, or the reason it cannot be read.
---@param xmlFile table XMLFile handle
---@param condKey string path prefix for this condition
---@param fieldKey string|nil
---@param cmp string|nil
---@return any value
---@return string|nil reason
local function readTypedValue(xmlFile, condKey, fieldKey, cmp)
    if fieldKey == nil or cmp == nil then return nil, "missing field or comparator" end
    local field = RLFilterFieldCatalog.get(fieldKey)
    if field == nil then return nil, "unknown field" end
    if not isCmpAllowed(field, cmp) then return nil, "comparator not allowed" end
    local codec = TYPE_CODECS[field.type]
    if codec == nil then return nil, "unknown value type" end

    if cmp == "in" or cmp == "notin" then
        local values, reason = {}, nil
        xmlFile:iterate(condKey .. ".value", function(_, vKey)
            local v = codec.read(xmlFile, vKey .. "#value", nil)
            -- An empty element is unreadable for every type, string and enum included.
            if v == nil or v == "" or isNonFinite(v) then
                reason = "unreadable list value"
            else
                values[#values + 1] = v
            end
        end)
        if reason ~= nil then return nil, reason end
        if #values == 0 then return nil, "no list values" end
        return values, nil
    end

    -- Presence is the attribute's, so an empty string or enum value keeps its literal meaning.
    if not xmlFile:hasProperty(condKey .. "#value") then return nil, "missing value" end
    local v = codec.read(xmlFile, condKey .. "#value", nil)
    if v == nil or isNonFinite(v) then return nil, "unreadable value" end
    return v, nil
end

--- Read a condition. One that cannot be read comes back raw, with its saved text; never nil.
---@param xmlFile table XMLFile handle
---@param condKey string path prefix for this condition
---@return table condition { field, cmp, value } or { field, cmp, raw }
local function readCondition(xmlFile, condKey)
    local fieldKey = xmlFile:getString(condKey .. "#field")
    local cmp = xmlFile:getString(condKey .. "#cmp")
    if fieldKey == "" then fieldKey = nil end
    if cmp == "" then cmp = nil end

    local value, reason = readTypedValue(xmlFile, condKey, fieldKey, cmp)
    if reason == nil then
        if type(value) == "table" then
            Log:trace("RLFilterSerialization.readCondition: %s field=%s cmp=%s list#=%d",
                condKey, fieldKey, cmp, #value)
        else
            Log:trace("RLFilterSerialization.readCondition: %s field=%s cmp=%s value=%s",
                condKey, fieldKey, cmp, tostring(value))
        end
        return { field = fieldKey, cmp = cmp, value = value }
    end

    local kept = { values = {} }
    if xmlFile:hasProperty(condKey .. "#value") then
        kept.value = xmlFile:getString(condKey .. "#value", "")
    end
    xmlFile:iterate(condKey .. ".value", function(_, vKey)
        kept.values[#kept.values + 1] = xmlFile:getString(vKey .. "#value", "")
    end)

    Log:warning("RLFilterSerialization.readCondition: %s at %s (field=%s cmp=%s); kept, the filter is invalid",
        reason, tostring(condKey), tostring(fieldKey), tostring(cmp))
    return RLFilterFieldCatalog.toRawCondition({ field = fieldKey, cmp = cmp, raw = kept })
end

-- =============================================================================
-- Group (recursive) IO
-- =============================================================================

--- True when a node is shaped like a group; callers wrap bare conditions first.
---@param node table|nil
---@return boolean
local function isGroup(node)
    return node ~= nil and node.op ~= nil and node.children ~= nil
end

--- Write a group node (recursive). Children serialize conditions-first then
--- groups; cross-type order is not preserved, AND/OR being associative.
---@param xmlFile table
---@param groupKey string
---@param group table { op, children }
local function writeGroup(xmlFile, groupKey, group)
    xmlFile:setString(groupKey .. "#op", group.op or "AND")

    local children = group.children or {}
    local condIdx, groupIdx = 0, 0

    -- First pass: conditions. Every one is written, so the indices have no gaps.
    for _, child in ipairs(children) do
        if not isGroup(child) then
            local childKey = string.format("%s.condition(%d)", groupKey, condIdx)
            writeCondition(xmlFile, childKey, child)
            condIdx = condIdx + 1
        end
    end

    -- Second pass: nested groups.
    for _, child in ipairs(children) do
        if isGroup(child) then
            local childKey = string.format("%s.group(%d)", groupKey, groupIdx)
            writeGroup(xmlFile, childKey, child)
            groupIdx = groupIdx + 1
        end
    end

    Log:trace("RLFilterSerialization.writeGroup: %s op=%s conditions=%d groups=%d",
        groupKey, tostring(group.op), condIdx, groupIdx)
end

--- Read a group node (recursive). Load order is `conditions[] ++ groups[]`.
---@param xmlFile table
---@param groupKey string
---@param stats table { unreadable = number }, counted across the whole tree
---@return table group { op, children }
local function readGroup(xmlFile, groupKey, stats)
    local op = xmlFile:getString(groupKey .. "#op", "AND")
    local children = {}

    xmlFile:iterate(groupKey .. ".condition", function(_, condKey)
        local c = readCondition(xmlFile, condKey)
        if c.raw ~= nil then stats.unreadable = stats.unreadable + 1 end
        table.insert(children, c)
    end)

    xmlFile:iterate(groupKey .. ".group", function(_, childGroupKey)
        table.insert(children, readGroup(xmlFile, childGroupKey, stats))
    end)

    Log:trace("RLFilterSerialization.readGroup: %s op=%s #children=%d",
        groupKey, op, #children)
    return { op = op, children = children }
end

-- =============================================================================
-- Filter record IO (public)
-- =============================================================================

--- Write one filter record at `filterKey`. A nil scope attribute is OMITTED,
--- so "global" / "any type" needs no sentinel value.
---
--- A bare-condition `expression` is wrapped into a single-child AND group to
--- satisfy the "root group, exactly one" key contract, so the round-trip is
--- structurally equal for a group input and wrapped for a bare one.
---@param xmlFile table
---@param filterKey string
---@param filter table filter record
function RLFilterSerialization.writeFilter(xmlFile, filterKey, filter)
    xmlFile:setString(filterKey .. "#id", filter.id or "")
    xmlFile:setString(filterKey .. "#name", filter.name or "")

    local typeName = animalTypeIndexToName(filter.animalType)
    if typeName ~= nil then
        xmlFile:setString(filterKey .. "#animalType", typeName)
    end

    if filter.farmId ~= nil then
        xmlFile:setInt(filterKey .. "#farmId", filter.farmId)
    end

    -- Service-side normalisation means a stored record always carries a canonical
    -- usage string; the nil check keeps a service-bypassing caller from blowing up
    -- the writer.
    if filter.usage ~= nil then
        xmlFile:setString(filterKey .. "#usage", filter.usage)
    end

    xmlFile:setInt(filterKey .. "#version", filter.version or 1)

    local expression = filter.expression
    if expression == nil then
        Log:warning("RLFilterSerialization.writeFilter: filter %s has nil expression; writing empty AND group",
            tostring(filter.id))
        expression = { op = "AND", children = {} }
    elseif not isGroup(expression) then
        Log:warning("RLFilterSerialization.writeFilter: filter %s expression is bare condition; wrapping in AND group",
            tostring(filter.id))
        expression = { op = "AND", children = { expression } }
    end

    writeGroup(xmlFile, filterKey .. ".group", expression)

    Log:trace("RLFilterSerialization.writeFilter: %s id=%s name=%s animalType=%s farmId=%s usage=%s version=%s",
        filterKey, tostring(filter.id), tostring(filter.name),
        tostring(typeName), tostring(filter.farmId), tostring(filter.usage), tostring(filter.version))
end

--- Read one filter record, or nil when `id` or `.group` is absent or a present `animalType` does not resolve.
---@param xmlFile table
---@param filterKey string
---@return table|nil filter
function RLFilterSerialization.readFilter(xmlFile, filterKey)
    local id = xmlFile:getString(filterKey .. "#id")
    if id == nil or id == "" then
        Log:warning("RLFilterSerialization.readFilter: missing id at %s; skipping filter",
            tostring(filterKey))
        return nil
    end

    local name = xmlFile:getString(filterKey .. "#name", "")
    local typeName = nil
    local animalType = nil
    if xmlFile:hasProperty(filterKey .. "#animalType") then
        typeName = xmlFile:getString(filterKey .. "#animalType", "")
        animalType = animalTypeNameToIndex(typeName)
        if animalType == nil then
            Log:warning("RLFilterSerialization.readFilter: filter id=%s names animal type '%s', "
                .. "which is not registered; skipping filter", tostring(id), tostring(typeName))
            return nil
        end
        Log:debug("RLFilterSerialization.readFilter: filter id=%s animal type %s -> %s",
            tostring(id), tostring(typeName), tostring(animalType))
    else
        Log:trace("RLFilterSerialization.readFilter: filter id=%s has no animalType; any type", tostring(id))
    end
    local farmId = xmlFile:getInt(filterKey .. "#farmId")
    local version = xmlFile:getInt(filterKey .. "#version", 1)

    -- usage axis: absent attr is the legacy-save case (#4) - silent default
    -- to ANY. Present-but-unknown attr is a corrupt-save or version-skew
    -- case (#14 inbound boundary) - coerce to ANY + WARN via the validator.
    local usageRaw = xmlFile:getString(filterKey .. "#usage")
    local usage
    if usageRaw == nil then
        usage = RLFilterUsage.ANY
    else
        usage = RLFilterUsage.coerce(usageRaw)
    end

    -- A filter without a `.group` subtree is malformed XML (truncated
    -- save, incompatible mod version, etc.). Skip + warn so the corruption
    -- is visible in logs and does not silently persist as a match-all.
    local groupKey = filterKey .. ".group"
    if not xmlFile:hasProperty(groupKey) then
        Log:warning("RLFilterSerialization.readFilter: filter id=%s at %s has no .group subtree; skipping (corrupt save?)",
            tostring(id), tostring(filterKey))
        return nil
    end

    local stats = { unreadable = 0 }
    local expression = readGroup(xmlFile, groupKey, stats)
    if stats.unreadable > 0 then
        Log:debug("RLFilterSerialization.readFilter: filter id=%s farmId=%s holds %d unreadable condition(s); invalid",
            tostring(id), tostring(farmId), stats.unreadable)
    end

    Log:trace("RLFilterSerialization.readFilter: %s id=%s name=%s animalType=%s farmId=%s usage=%s version=%d",
        filterKey, id, tostring(name), tostring(typeName), tostring(farmId), tostring(usage), version)

    return {
        id = id,
        name = name,
        animalType = animalType,
        farmId = farmId,
        usage = usage,
        expression = expression,
        version = version,
    }
end

Log:trace("RLFilterSerialization: loaded")
