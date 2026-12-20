-- RLHerdsmanRulePresenter.lua
-- Pure view-model for the Herdsman rule menu frame: the single home for every list, detail,
-- visibility and validation decision the frame needs, so the frame `.lua` stays bind-only -
-- read element, call a presenter function, write the element.
--
-- PURITY CONTRACT (hard):
--   * Every function takes plain data, plus injected resolver / label deps, and returns plain
--     data: tables, strings, booleans.
--   * ZERO g_* globals, element refs, setText/setVisible/SmoothList, XML, RLFilterService or
--     placeableSystem. Game-state reads arrive through INJECTED resolvers.
--   * Sibling pure-module constants ARE referenced directly - they are pure constants and pure
--     functions rather than game state, and the planner needs the same canonical copies.
--
-- Dual-run: in-game and headless.

local Log = RmLogging.getLogger("RLRM")

RLHerdsmanRulePresenter = {}

-- =============================================================================
-- Constants
-- =============================================================================

--- Canonical run and visual order for rule sections - the two are the same order. OWNED
--- by RLHerdsmanRuleService, so the section sort and the planner's run order cannot
--- drift; re-exported here only so this module's callers keep one name.
RLHerdsmanRulePresenter.OPERATION_ORDER = RLHerdsmanRuleService.OPERATION_ORDER

--- operation -> rank, derived from the service's OPERATION_ORDER for O(1) section
--- placement and "is this one of the five orderable operations" membership.
local OPERATION_RANK = {}
for rank, op in ipairs(RLHerdsmanRuleService.OPERATION_ORDER) do
    OPERATION_RANK[op] = rank
end

--- Stable key order for the param-visibility map. Every getParamVisibility result
--- carries exactly these keys (defaulting false) so callers can key-test safely.
local PARAM_KEYS = { "filter", "maxAnimals", "budget", "mark", "convention", "previous", "semen", "destination" }

--- operation -> the set of VISIBLE detail-pane params. `filter` shows for every operation
--- except naming, and a param absent from a set defaults to hidden.
local PARAM_VISIBILITY = {
    sell      = { filter = true, maxAnimals = true, mark = true },
    move      = { filter = true, maxAnimals = true, mark = true, destination = true },
    buy       = { filter = true, maxAnimals = true, budget = true },
    cull      = { filter = true, maxAnimals = true },
    castrate  = { filter = true, mark = true },
    naming    = { convention = true, previous = true },
    ai        = { filter = true, maxAnimals = true, mark = true, semen = true },
    horseCare = { filter = true },
    vaccinate = { filter = true },
    treat     = { filter = true },
}

--- Operations whose filter row warns when the filter has no conditions (it then matches every
--- animal). These are the operations with no built-in check of which animals need them. Cull is
--- NOT here: it only ever takes animals that show symptoms (RLDiseaseCull.check), and treat,
--- vaccinate and horseCare are meant to run on everything (the guide's starting-point filter).
--- A Mark only sell, move, castrate or ai task does not warn either: it performs nothing.
RLHerdsmanRulePresenter.EMPTY_FILTER_WARN_OPS = { sell = true, move = true, buy = true, castrate = true, ai = true }

--- Operations with a filter row that deliberately do NOT warn. Every operation whose PARAM_VISIBILITY
--- has `filter` must be in exactly one of these two tables, so a new operation has to decide.
RLHerdsmanRulePresenter.EMPTY_FILTER_NO_WARN_OPS = { cull = true, treat = true, vaccinate = true, horseCare = true }

--- operation -> allowed filter-usage set. Buy draws from the dealer pool, every
--- owned-herd operation from owned. Naming's entry is inert - its filter row is hidden
--- and validation requires a nil filterId - but is kept for completeness.
local ALLOWED_USAGES = {
    sell      = { [RLFilterUsage.ANY] = true, [RLFilterUsage.OWNED]  = true },
    move      = { [RLFilterUsage.ANY] = true, [RLFilterUsage.OWNED]  = true },
    buy       = { [RLFilterUsage.ANY] = true, [RLFilterUsage.DEALER] = true },
    cull      = { [RLFilterUsage.ANY] = true, [RLFilterUsage.OWNED]  = true },
    castrate  = { [RLFilterUsage.ANY] = true, [RLFilterUsage.OWNED]  = true },
    naming    = { [RLFilterUsage.ANY] = true, [RLFilterUsage.OWNED]  = true },
    ai        = { [RLFilterUsage.ANY] = true, [RLFilterUsage.OWNED]  = true },
    horseCare = { [RLFilterUsage.ANY] = true, [RLFilterUsage.OWNED]  = true },
    vaccinate = { [RLFilterUsage.ANY] = true, [RLFilterUsage.OWNED]  = true },
    treat     = { [RLFilterUsage.ANY] = true, [RLFilterUsage.OWNED]  = true },
}

--- Operation x animalType restrictions, declared by type NAME and OWNED by
--- RLHerdsmanRuleService - a one-sided declaration would bind the editor or the planner but
--- not both. Re-exported here only so this module's callers keep one name.
RLHerdsmanRulePresenter.OPERATION_ANIMAL_TYPES = RLHerdsmanRuleService.OPERATION_ANIMAL_TYPES

-- -----------------------------------------------------------------------------
-- Param value domains
-- -----------------------------------------------------------------------------
-- The widgets consume the *_VALUES arrays through the fresh-array accessors below;
-- validateParams checks membership through the derived *_SET tables.

--- Naming convention domain (binary: random | alphabetical).
local CONVENTION_VALUES = { "random", "alphabetical" }

--- Buy budget-type domain (binary: fixed | percentage).
local BUDGET_TYPE_VALUES = { "fixed", "percentage" }

--- Buy budget-percentage domain: the 28-value legacy whitelist. A percentage is
--- valid ONLY as a member of this list, never as a free numeric value.
local BUDGET_PERCENTAGE_VALUES = {
    0.5, 1, 1.5, 2, 2.5, 3, 4, 5, 6, 7, 8, 9, 10, 12.5, 15, 17.5, 20, 25, 30, 35,
    40, 45, 50, 60, 70, 80, 90, 100,
}

--- Derived O(1) membership sets. Single source of truth is the *_VALUES array;
--- the set is rebuilt from it so the two can never drift.
local CONVENTION_SET = {}
for _, value in ipairs(CONVENTION_VALUES) do CONVENTION_SET[value] = true end
local BUDGET_TYPE_SET = {}
for _, value in ipairs(BUDGET_TYPE_VALUES) do BUDGET_TYPE_SET[value] = true end
local BUDGET_PERCENTAGE_SET = {}
for _, value in ipairs(BUDGET_PERCENTAGE_VALUES) do BUDGET_PERCENTAGE_SET[value] = true end

--- maxAnimals integer bounds (inclusive); the serializer writes it as an Int.
RLHerdsmanRulePresenter.MAXANIMALS_MIN = 1
RLHerdsmanRulePresenter.MAXANIMALS_MAX = 9999

--- budget.fixed floor (inclusive). Named rather than inline because the detail pane formats the
--- player-facing bounds sentence with it: the message and the check that produced it read the same
--- constant, so they cannot say different numbers.
RLHerdsmanRulePresenter.BUDGET_FIXED_MIN = 0

--- The "any dewar" semen sentinel. The frame prepends this as its own option with an
--- i18n label; formatSemenOption (real dewars only) never emits it.
RLHerdsmanRulePresenter.SEMEN_ANY = "any"

-- =============================================================================
-- Internal helpers
-- =============================================================================

--- Process-lifetime flag: warn exactly once if RLHerdsmanRuleService (the canonical
--- operation-validity set) is unreachable, so a load-order regression is visible in
--- logs without spamming every validateEdit call.
local _warnedOperationsMissing = false

--- True when `operation` is a canonical rule operation. Prefers the service's own set,
--- falling back to OPERATION_RANK with a one-shot warning if that global is unloaded.
---@param operation any
---@return boolean
local function isKnownOperation(operation)
    if type(operation) ~= "string" then return false end
    if RLHerdsmanRuleService ~= nil and RLHerdsmanRuleService.OPERATIONS ~= nil then
        return RLHerdsmanRuleService.OPERATIONS[operation] == true
    end
    if not _warnedOperationsMissing then
        Log:warning("RLHerdsmanRulePresenter.isKnownOperation: RLHerdsmanRuleService.OPERATIONS unavailable; falling back to OPERATION_ORDER membership (check main.lua SECTION 11h load order)")
        _warnedOperationsMissing = true
    end
    return OPERATION_RANK[operation] ~= nil
end

--- Comparator for rules within a section, delegating to the service's own so the section
--- sort and the planner's run-order sort cannot drift: case-insensitive name, id tie-break.
---@param a table record with `name` + `id`
---@param b table record with `name` + `id`
---@return boolean
local function compareRulesByName(a, b)
    return RLHerdsmanRuleService.compareRulesByName(a, b)
end

-- =============================================================================
-- List model
-- =============================================================================

--- Group a farm's rules into ordered per-operation sections. Only an operation with at
--- least one rule produces a section, and an unknown operation is skipped and warned.
---@param rules table[]|nil array of rule records (farm-scoped by the caller)
---@return table[] sections array of `{ operation = string, rules = table[] }` in run order
function RLHerdsmanRulePresenter.buildSections(rules)
    local buckets = {}
    local count = 0
    if type(rules) == "table" then
        for _, rule in ipairs(rules) do
            local op = type(rule) == "table" and rule.operation or nil
            if op ~= nil and OPERATION_RANK[op] ~= nil then
                if buckets[op] == nil then buckets[op] = {} end
                table.insert(buckets[op], rule)
                count = count + 1
            else
                Log:warning("RLHerdsmanRulePresenter.buildSections: skipping rule with unknown operation '%s' (id=%s)",
                    tostring(op), tostring(type(rule) == "table" and rule.id or nil))
            end
        end
    end

    local sections = {}
    for _, op in ipairs(RLHerdsmanRulePresenter.OPERATION_ORDER) do
        local bucket = buckets[op]
        if bucket ~= nil and #bucket > 0 then
            table.sort(bucket, compareRulesByName)
            sections[#sections + 1] = { operation = op, rules = bucket }
        end
    end

    Log:trace("RLHerdsmanRulePresenter.buildSections: %d rule(s) -> %d section(s)", count, #sections)
    return sections
end

-- =============================================================================
-- Detail-pane param visibility
-- =============================================================================

--- Boolean visibility map for the detail-pane operation params. Every result carries
--- the full PARAM_KEYS set so callers can key-test without nil-checking. Unknown
--- operation -> all-false + warning.
---@param operation any rule operation key
---@return table map keyed by filter|maxAnimals|budget|mark|convention|previous|semen|destination (all boolean)
function RLHerdsmanRulePresenter.getParamVisibility(operation)
    local visible = PARAM_VISIBILITY[operation]
    if visible == nil then
        Log:warning("RLHerdsmanRulePresenter.getParamVisibility: unknown operation '%s'; all params hidden", tostring(operation))
    end

    local out = {}
    for _, key in ipairs(PARAM_KEYS) do
        out[key] = visible ~= nil and visible[key] == true
    end

    Log:trace("RLHerdsmanRulePresenter.getParamVisibility: operation=%s filter=%s maxAnimals=%s budget=%s mark=%s convention=%s previous=%s semen=%s destination=%s",
        tostring(operation), tostring(out.filter), tostring(out.maxAnimals), tostring(out.budget),
        tostring(out.mark), tostring(out.convention), tostring(out.previous), tostring(out.semen), tostring(out.destination))
    return out
end

-- =============================================================================
-- Detail-pane tooltip descriptors
-- =============================================================================

--- A binary editor row's selector is either state 1 or state 2; any other value means the
--- caller has no resolvable per-state tooltip key to build.
---@param state any
---@return boolean
local function isBinaryState(state)
    return state == 1 or state == 2
end

--- Build a `{ key, arg }` tooltip descriptor for ONE editor row, or nil when that row and
--- operation have no help text. PURE: the caller resolves the key and formats the live
--- value into the string's single `%s` per `arg`.
---@param operation any rule operation key
---@param field any row field token: operation|name|enabled|maxAnimals|mark|convention|"budget|type"|"budget|fixed"|"budget|percentage"|semen|filter|husbandries|destination
---@param state any the widget's 1-based selector state, for the state-keyed rows (enabled/mark/convention/budget|type)
---@param value any the live param value, for the value-keyed rows (semen: SEMEN_ANY vs a dewar uniqueId)
---@return table|nil descriptor `{ key = string, arg = nil|"number"|"money"|"percent"|"option" }`, or nil
function RLHerdsmanRulePresenter.getTooltipDescriptor(operation, field, state, value)
    if not isKnownOperation(operation) then
        Log:trace("RLHerdsmanRulePresenter.getTooltipDescriptor: unknown operation '%s' -> nil", tostring(operation))
        return nil
    end

    local key, arg

    if field == "operation" then
        key = "rl_menu_herdsman_operation_tooltip"
    elseif field == "name" then
        key = "rl_menu_herdsman_name_tooltip"
    elseif field == "enabled" then
        -- Move, cull, treat, horse care and vaccination have no carried-over string family, so they need
        -- their own branch: falling through would build a key that exists in no locale.
        if operation == "move" then
            key = "rl_menu_herdsman_enabled_move_tooltip"
        elseif operation == "cull" then
            key = "rl_menu_herdsman_enabled_cull_tooltip"
        elseif operation == "treat" then
            key = "rl_menu_herdsman_enabled_treat_tooltip"
        elseif operation == "horseCare" then
            key = "rl_menu_herdsman_enabled_horseCare_tooltip"
        elseif operation == "vaccinate" then
            key = "rl_menu_herdsman_enabled_vaccinate_tooltip"
        elseif isBinaryState(state) then
            key = string.format("rl_ui_herdsmanTooltip_%s_enabled_%d", tostring(operation), state)
        else
            Log:trace("RLHerdsmanRulePresenter.getTooltipDescriptor: enabled state '%s' out of {1,2} (operation=%s) -> nil",
                tostring(state), tostring(operation))
            return nil
        end
    elseif field == "maxAnimals" then
        -- Offered for exactly the operations whose maxAnimals row is visible (sell/buy/cull/ai/move).
        local vis = PARAM_VISIBILITY[operation]
        if vis == nil or vis.maxAnimals ~= true then
            Log:trace("RLHerdsmanRulePresenter.getTooltipDescriptor: maxAnimals not shown for operation '%s' -> nil", tostring(operation))
            return nil
        end
        key = string.format("rl_menu_herdsman_maxAnimals_%s_tooltip", tostring(operation))
        arg = "number"
    elseif field == "mark" then
        -- The Mark toggle is the Action selector (decision 2b): state 1 = Perform (mark=false),
        -- state 2 = Mark only (mark=true). Each state has its own explicit help string.
        if state == 1 then
            key = "rl_menu_herdsman_action_perform_tooltip"
        elseif state == 2 then
            key = "rl_menu_herdsman_action_markOnly_tooltip"
        else
            Log:trace("RLHerdsmanRulePresenter.getTooltipDescriptor: mark state '%s' out of {1,2} -> nil", tostring(state))
            return nil
        end
    elseif field == "convention" then
        if not isBinaryState(state) then
            Log:trace("RLHerdsmanRulePresenter.getTooltipDescriptor: convention state '%s' out of {1,2} -> nil", tostring(state))
            return nil
        end
        key = string.format("rl_ui_herdsmanTooltip_naming_convention_%d", state)
    elseif field == "budget|type" then
        if not isBinaryState(state) then
            Log:trace("RLHerdsmanRulePresenter.getTooltipDescriptor: budget|type state '%s' out of {1,2} -> nil", tostring(state))
            return nil
        end
        key = string.format("rl_ui_herdsmanTooltip_buy_budget|type_%d", state)
    elseif field == "budget|fixed" then
        key = "rl_menu_herdsman_budgetFixed_tooltip"
        arg = "money"
    elseif field == "budget|percentage" then
        key = "rl_menu_herdsman_budgetPercentage_tooltip"
        arg = "percent"
    elseif field == "semen" then
        -- Keyed on the VALUE (the "any" sentinel vs a real dewar), not a selector state. The
        -- any-string has no placeholder; a dewar reuses the legacy "%s" string (arg=option).
        if value == RLHerdsmanRulePresenter.SEMEN_ANY then
            key = "rl_ui_herdsmanTooltip_ai_semen_any"
        else
            key = "rl_ui_herdsmanTooltip_ai_semen"
            arg = "option"
        end
    elseif field == "filter" then
        key = "rl_menu_herdsman_filter_tooltip"
    elseif field == "husbandries" then
        key = "rl_menu_herdsman_husbandries_tooltip"
    elseif field == "destination" then
        key = "rl_menu_herdsman_destination_tooltip"
    else
        Log:trace("RLHerdsmanRulePresenter.getTooltipDescriptor: unknown field '%s' (operation=%s) -> nil",
            tostring(field), tostring(operation))
        return nil
    end

    Log:trace("RLHerdsmanRulePresenter.getTooltipDescriptor: operation=%s field=%s state=%s value=%s -> key=%s arg=%s",
        tostring(operation), tostring(field), tostring(state), tostring(value), tostring(key), tostring(arg))
    return { key = key, arg = arg }
end

-- =============================================================================
-- Detail-pane param value domains, defaults + validation
-- =============================================================================

--- Fresh ordered copy of the naming-convention domain (random | alphabetical). A new
--- array per call so the frame's MultiTextOption state list can never mutate the
--- module constant.
---@return string[]
function RLHerdsmanRulePresenter.getConventionValues()
    local out = {}
    for i, value in ipairs(CONVENTION_VALUES) do out[i] = value end
    return out
end

--- Fresh ordered copy of the buy budget-type domain (fixed | percentage).
---@return string[]
function RLHerdsmanRulePresenter.getBudgetTypeValues()
    local out = {}
    for i, value in ipairs(BUDGET_TYPE_VALUES) do out[i] = value end
    return out
end

--- Fresh ordered copy of the buy budget-percentage whitelist (28 values).
---@return number[]
function RLHerdsmanRulePresenter.getBudgetPercentageValues()
    local out = {}
    for i, value in ipairs(BUDGET_PERCENTAGE_VALUES) do out[i] = value end
    return out
end

--- Which budget sub-field the buy detail pane shows for a given budget type: a fixed
--- amount XOR a herd-value percentage. Exactly one true for a known type; both false
--- for an unknown / nil type (fail-closed, so the frame hides both rather than
--- guessing).
---@param budgetType any "fixed" | "percentage" | other
---@return table { fixed = boolean, percentage = boolean }
function RLHerdsmanRulePresenter.getBudgetFieldVisibility(budgetType)
    local out = { fixed = budgetType == "fixed", percentage = budgetType == "percentage" }
    Log:trace("RLHerdsmanRulePresenter.getBudgetFieldVisibility: budgetType=%s -> fixed=%s percentage=%s",
        tostring(budgetType), tostring(out.fixed), tostring(out.percentage))
    return out
end

--- Fresh per-operation default params, to reseed on an operation change. Naming carries
--- NO `previous` key - that is the tick's cursor, not a setting. Every call builds a new
--- table, nested ones included, so a caller may mutate the result freely.
---@param operation any rule operation key
---@return table params fresh default params table (empty for an unknown operation)
function RLHerdsmanRulePresenter.defaultParamsForOperation(operation)
    local params
    if operation == "sell" then
        params = { maxAnimals = 5, mark = false }
    elseif operation == "move" then
        -- No destinationHusbandry key: an inert draft (the dest is picked separately), mirroring a
        -- nil filterId. The cap + mark seed the same as sell; the planner caps a move on maxAnimals.
        params = { maxAnimals = 5, mark = false }
    elseif operation == "buy" then
        params = { maxAnimals = 5, budget = { type = "fixed", fixed = 5000, percentage = 1 } }
    elseif operation == "cull" then
        params = { maxAnimals = 5 }
    elseif operation == "castrate" then
        params = { mark = false }
    elseif operation == "naming" then
        params = { convention = "random" }
    elseif operation == "ai" then
        params = { maxAnimals = 5, mark = false, semen = RLHerdsmanRulePresenter.SEMEN_ANY }
    elseif operation == "horseCare" then
        -- Param-free by design: the rule is enabled or it is not. The explicit branch is what
        -- separates a REGISTERED param-free operation from an unregistered one - the fallback
        -- below returns the same empty table but warns, and it must keep warning.
        params = {}
    elseif operation == "vaccinate" then
        -- Param-free for the same reason as horse care; explicit so it does not hit the warning.
        params = {}
    elseif operation == "treat" then
        -- Param-free for the same reason as horse care; explicit so it does not hit the warning.
        params = {}
    else
        Log:warning("RLHerdsmanRulePresenter.defaultParamsForOperation: unknown operation '%s'; returning empty params", tostring(operation))
        return {}
    end

    Log:trace("RLHerdsmanRulePresenter.defaultParamsForOperation: operation=%s -> fresh defaults", tostring(operation))
    return params
end

--- Per-field value-domain checks. Each takes the raw param value and returns true only
--- when it is present AND in-domain (so an absent value is always false).

--- maxAnimals: an integer within [MAXANIMALS_MIN, MAXANIMALS_MAX].
---@param value any
---@return boolean
local function isValidMaxAnimals(value)
    return type(value) == "number" and value == math.floor(value)
        and value >= RLHerdsmanRulePresenter.MAXANIMALS_MIN
        and value <= RLHerdsmanRulePresenter.MAXANIMALS_MAX
end

--- mark: a boolean.
---@param value any
---@return boolean
local function isValidMark(value)
    return type(value) == "boolean"
end

--- convention: a member of the convention domain.
---@param value any
---@return boolean
local function isValidConvention(value)
    return type(value) == "string" and CONVENTION_SET[value] == true
end

--- budget.type: a member of the budget-type domain.
---@param value any
---@return boolean
local function isValidBudgetType(value)
    return type(value) == "string" and BUDGET_TYPE_SET[value] == true
end

--- budget.fixed: a whole number at or above the floor (serializer setInt). The floor is a named
--- constant because the player-facing bounds string is formatted with it - a literal copied into
--- the frame would let the sentence and the rule that rejects the value drift apart.
---@param value any
---@return boolean
local function isValidBudgetFixed(value)
    return type(value) == "number" and value == math.floor(value)
        and value >= RLHerdsmanRulePresenter.BUDGET_FIXED_MIN
end

--- budget.percentage: a member of the 28-value whitelist.
---@param value any
---@return boolean
local function isValidBudgetPercentage(value)
    return type(value) == "number" and BUDGET_PERCENTAGE_SET[value] == true
end

--- semen: a non-empty string ("any" sentinel or a real dewar uniqueId).
---@param value any
---@return boolean
local function isValidSemen(value)
    return type(value) == "string" and value ~= ""
end

--- Per-operation USED-param descriptors: the fields validateParams reports on, each with
--- how to read it and its domain check. The key set matches the serializer's required
--- fields, and buy's nested budget sub-fields flatten into separate result keys.
local PARAM_VALIDATORS = {
    sell = {
        { field = "maxAnimals", get = function(p) return p.maxAnimals end, check = isValidMaxAnimals },
        { field = "mark",       get = function(p) return p.mark end,       check = isValidMark },
    },
    move = {
        { field = "maxAnimals", get = function(p) return p.maxAnimals end, check = isValidMaxAnimals },
        { field = "mark",       get = function(p) return p.mark end,       check = isValidMark },
    },
    buy = {
        { field = "maxAnimals",       get = function(p) return p.maxAnimals end,                     check = isValidMaxAnimals },
        { field = "budgetType",       get = function(p) return p.budget and p.budget.type end,       check = isValidBudgetType },
        { field = "budgetFixed",      get = function(p) return p.budget and p.budget.fixed end,      check = isValidBudgetFixed },
        { field = "budgetPercentage", get = function(p) return p.budget and p.budget.percentage end, check = isValidBudgetPercentage },
    },
    cull = {
        { field = "maxAnimals", get = function(p) return p.maxAnimals end, check = isValidMaxAnimals },
    },
    castrate = {
        { field = "mark", get = function(p) return p.mark end, check = isValidMark },
    },
    naming = {
        { field = "convention", get = function(p) return p.convention end, check = isValidConvention },
    },
    ai = {
        { field = "maxAnimals", get = function(p) return p.maxAnimals end, check = isValidMaxAnimals },
        { field = "mark",       get = function(p) return p.mark end,       check = isValidMark },
        { field = "semen",      get = function(p) return p.semen end,      check = isValidSemen },
    },
    -- Param-free: no validators, so validateParams reports `ok = true` with an empty field map
    -- for ANY params table. The entry must exist all the same - an operation ABSENT from this
    -- table is an unknown one and fails closed.
    horseCare = {},
    -- Param-free like horseCare; the entry is what marks the operation as known.
    vaccinate = {},
    treat = {},
}

--- Process-lifetime flag: warn exactly once if validateParams is called with an unknown
--- operation. validateEdit calls this on every live draft validation, so a transient
--- invalid op in the editor must not spam the log (the spec's one-shot contract).
local _warnedValidateParamsUnknownOp = false

--- Validate an operation's params against their domains: one boolean per USED param, each
--- meaning present AND in-domain, so `ok` guarantees the rule is wire-writable. `previous`
--- is never a field, and the unknown-operation warning is one-shot.
---@param operation any rule operation key
---@param params table|nil operation params table
---@return table { ok = boolean, fields = table<string, boolean> }
function RLHerdsmanRulePresenter.validateParams(operation, params)
    local validators = isKnownOperation(operation) and PARAM_VALIDATORS[operation] or nil
    if validators == nil then
        if not _warnedValidateParamsUnknownOp then
            Log:warning("RLHerdsmanRulePresenter.validateParams: unknown operation '%s'; not ok (empty field map)", tostring(operation))
            _warnedValidateParamsUnknownOp = true
        end
        return { ok = false, fields = {} }
    end

    local p = type(params) == "table" and params or {}
    local fields = {}
    local parts = {}
    local ok = true
    for _, validator in ipairs(validators) do
        local fieldOk = validator.check(validator.get(p)) == true
        fields[validator.field] = fieldOk
        parts[#parts + 1] = string.format("%s=%s", validator.field, tostring(fieldOk))
        if not fieldOk then ok = false end
    end

    Log:trace("RLHerdsmanRulePresenter.validateParams: operation=%s %s -> ok=%s",
        tostring(operation), table.concat(parts, " "), tostring(ok))
    return { ok = ok, fields = fields }
end

--- Process-lifetime flag: warn exactly once if RLConstants.AREA_CODES is unreachable
--- (a load-order regression), so the area-code lookup degrading to "?" is visible in
--- logs without spamming every option formatted.
local _warnedAreaCodesMissing = false

--- Format ONE real dewar's AI semen option label in the legacy shape
--- `"<areaCode> <farmId> <uniqueId> (<straws> <strawLabel>)"`. Real dewars only - the frame
--- prepends the "any" sentinel as its own option. Unknown country -> a "?" area-code segment.
---@param country any animal country index into RLConstants.AREA_CODES
---@param farmId any owning farm id (rendered verbatim)
---@param uniqueId any dewar animal uniqueId (rendered verbatim)
---@param straws any straw count (drives singular/plural and rendered verbatim)
---@param labels table { strawSingular = string, strawPlural = string }
---@return string option
function RLHerdsmanRulePresenter.formatSemenOption(country, farmId, uniqueId, straws, labels)
    local areaCodes = RLConstants ~= nil and RLConstants.AREA_CODES or nil
    if areaCodes == nil and not _warnedAreaCodesMissing then
        Log:warning("RLHerdsmanRulePresenter.formatSemenOption: RLConstants.AREA_CODES unavailable; area codes will read '?' (check main.lua constants load order)")
        _warnedAreaCodesMissing = true
    end

    local entry = areaCodes ~= nil and areaCodes[country] or nil
    local code
    if entry ~= nil and type(entry.code) == "string" then
        code = entry.code
    else
        code = "?"
        Log:trace("RLHerdsmanRulePresenter.formatSemenOption: unknown country '%s' -> '?' area code", tostring(country))
    end

    local strawLabel = (straws == 1) and labels.strawSingular or labels.strawPlural
    local option = string.format("%s %s %s (%s %s)",
        code, tostring(farmId), tostring(uniqueId), tostring(straws), tostring(strawLabel))

    Log:trace("RLHerdsmanRulePresenter.formatSemenOption: country=%s farmId=%s uniqueId=%s straws=%s -> '%s'",
        tostring(country), tostring(farmId), tostring(uniqueId), tostring(straws), option)
    return option
end

-- =============================================================================
-- Filter-usage scoping
-- =============================================================================

--- Allowed filter-usage membership map for an operation (D7). Returns a fresh copy
--- (callers must not mutate the module table). Keys are RLFilterUsage constants;
--- callers key-test with `result[usage]`. Unknown operation -> empty map + warning.
---@param operation any rule operation key
---@return table membership map, e.g. { [RLFilterUsage.ANY] = true, [RLFilterUsage.DEALER] = true }
function RLHerdsmanRulePresenter.getAllowedFilterUsages(operation)
    local allowed = ALLOWED_USAGES[operation]
    if allowed == nil then
        Log:warning("RLHerdsmanRulePresenter.getAllowedFilterUsages: unknown operation '%s'; empty usage set", tostring(operation))
        return {}
    end

    local out = {}
    for usage, ok in pairs(allowed) do
        out[usage] = ok
    end

    Log:trace("RLHerdsmanRulePresenter.getAllowedFilterUsages: operation=%s any=%s owned=%s dealer=%s",
        tostring(operation), tostring(out[RLFilterUsage.ANY] == true),
        tostring(out[RLFilterUsage.OWNED] == true), tostring(out[RLFilterUsage.DEALER] == true))
    return out
end

--- True when `usage` is allowed for `operation` (D5: lets F4 clear a filter on
--- op-change when its usage no longer fits). Equivalent to membership in
--- getAllowedFilterUsages(operation). Unknown operation -> false + warning; nil
--- usage -> false.
---@param operation any rule operation key
---@param usage any RLFilterUsage value to test
---@return boolean
function RLHerdsmanRulePresenter.isFilterUsageAllowed(operation, usage)
    if usage == nil then
        Log:trace("RLHerdsmanRulePresenter.isFilterUsageAllowed: nil usage -> false (operation=%s)", tostring(operation))
        return false
    end

    local allowed = ALLOWED_USAGES[operation]
    if allowed == nil then
        Log:warning("RLHerdsmanRulePresenter.isFilterUsageAllowed: unknown operation '%s'; usage '%s' -> false",
            tostring(operation), tostring(usage))
        return false
    end

    local ok = allowed[usage] == true
    Log:trace("RLHerdsmanRulePresenter.isFilterUsageAllowed: operation=%s usage=%s -> %s",
        tostring(operation), tostring(usage), tostring(ok))
    return ok
end

--- The single usage to scope the filter PICKER by, derived from ALLOWED_USAGES so the two
--- cannot drift. nil means "do NOT open": passing a nil usage on would be a
--- list-everything wildcard.
---@param operation any rule operation key
---@return string|nil RLFilterUsage value to scope by, or nil when no picker applies
function RLHerdsmanRulePresenter.getFilterPickerUsage(operation)
    if operation == "naming" then
        Log:trace("RLHerdsmanRulePresenter.getFilterPickerUsage: naming has no filter row -> nil")
        return nil
    end

    local allowed = ALLOWED_USAGES[operation]
    if allowed == nil then
        Log:warning("RLHerdsmanRulePresenter.getFilterPickerUsage: unknown operation '%s'; nil scope", tostring(operation))
        return nil
    end

    local scope = nil
    for usage, ok in pairs(allowed) do
        if ok and usage ~= RLFilterUsage.ANY then
            if scope ~= nil then
                -- ALLOWED_USAGES entries are exactly { ANY, X }; a 2nd non-ANY member means the
                -- table drifted and the picker scope would be a pairs-order coin-flip. Fail loud.
                Log:warning("RLHerdsmanRulePresenter.getFilterPickerUsage: operation '%s' has >1 non-ANY usage (%s, %s); scope is ambiguous - expected exactly { ANY, X }",
                    tostring(operation), tostring(scope), tostring(usage))
            end
            scope = usage
        end
    end

    Log:trace("RLHerdsmanRulePresenter.getFilterPickerUsage: operation=%s -> %s", tostring(operation), tostring(scope))
    return scope
end

--- Order a filter list for the picker, through the same comparator the rule list uses so
--- the two order identically. Returns a SORTED COPY.
---@param filters table[]|nil array of filter records (each with `name` + `id`)
---@return table[] sorted shallow copy (empty table for nil / non-table input)
function RLHerdsmanRulePresenter.sortFiltersByName(filters)
    local out = {}
    if type(filters) == "table" then
        for i, f in ipairs(filters) do out[i] = f end
    end
    table.sort(out, compareRulesByName)
    Log:trace("RLHerdsmanRulePresenter.sortFiltersByName: %d filter(s) sorted", #out)
    return out
end

-- =============================================================================
-- AnimalType compatibility + husbandry targeting (F6)
-- =============================================================================

--- The union of every animal type NAME the declarations reference, owned by the service.
--- Delegation is a source-time VALUE copy, so a later reassignment on either side breaks
--- the aliasing silently.
RLHerdsmanRulePresenter.getDeclaredAnimalTypeNames = RLHerdsmanRuleService.getDeclaredAnimalTypeNames

--- The ONE operation x animalType predicate, shared by every gate so open-time listing and
--- rebind cleanup cannot drift. An unresolved name simply does not match, which makes
--- `allow` fail closed and `exclude` fail open with no special-casing.
RLHerdsmanRulePresenter.isOperationAnimalTypeCompatible = RLHerdsmanRuleService.isOperationAnimalTypeCompatible

--- Husbandry keep-gate shared by the picker and the revalidation, so listing and cleanup
--- cannot diverge. A husbandry is kept when its type is KNOWN - a nil-type one is excluded
--- outright - matches the filter scope, and is compatible with the operation.
---@param animalTypeIndex any husbandry animalType index
---@param filterAnimalType any filter scope animalType, or nil for ANY (all types)
---@param operation any rule operation key
---@param animalTypeIndexByName table|nil map of declared animal type NAME -> live animalType index
---@return boolean
local function keepHusbandryType(animalTypeIndex, filterAnimalType, operation, animalTypeIndexByName)
    if animalTypeIndex == nil then return false end
    if filterAnimalType ~= nil and animalTypeIndex ~= filterAnimalType then return false end
    return RLHerdsmanRuleService.isOperationAnimalTypeCompatible(operation, animalTypeIndex, animalTypeIndexByName)
end

--- Set-aware DESTINATION type gate: `typeSpec` is a scalar index for a husbandry, or an array
--- for an EPP butcher accepting several, admitted when the scalar gate passes for ANY member.
--- Destination axis only - the source picker and target revalidation keep the scalar gate.
---@param typeSpec any scalar animalType index, or an array of type indices (EPP)
---@param filterAnimalType any filter scope animalType, or nil for ANY
---@param operation any rule operation key (always "move" on the dest axis)
---@param animalTypeIndexByName table|nil map of declared animal type NAME -> live animalType index
---@return boolean
local function keepDestinationType(typeSpec, filterAnimalType, operation, animalTypeIndexByName)
    if type(typeSpec) == "table" then
        for _, at in ipairs(typeSpec) do
            if keepHusbandryType(at, filterAnimalType, operation, animalTypeIndexByName) then return true end
        end
        return false
    end
    return keepHusbandryType(typeSpec, filterAnimalType, operation, animalTypeIndexByName)
end

--- Comparator for husbandry descriptors: case-insensitive name, uniqueId tie-break. The
--- tie-break keeps duplicate display names in a stable, deterministic order.
---@param a table descriptor { uniqueId, animalType, name }
---@param b table descriptor
---@return boolean
local function compareHusbandriesByName(a, b)
    local an = string.lower(tostring(a.name or ""))
    local bn = string.lower(tostring(b.name or ""))
    if an ~= bn then return an < bn end
    return tostring(a.uniqueId) < tostring(b.uniqueId)
end

--- Narrow the filter-picker candidates to the operation's animalType scope, KEEPING every
--- ANY-type filter. Returns a NEW array; ordering stays the caller's job.
---@param filters table[]|nil candidate filter records (each with `animalType`)
---@param operation any rule operation key
---@param animalTypeIndexByName table|nil map of declared animal type NAME -> live animalType index
---@return table[] filtered shallow copy
function RLHerdsmanRulePresenter.filterCandidateFilters(filters, operation, animalTypeIndexByName)
    local out = {}
    local dropped = 0
    if type(filters) == "table" then
        for _, f in ipairs(filters) do
            local at = type(f) == "table" and f.animalType or nil
            if at == nil or RLHerdsmanRuleService.isOperationAnimalTypeCompatible(operation, at, animalTypeIndexByName) then
                out[#out + 1] = f
            else
                dropped = dropped + 1
            end
        end
    end
    Log:trace("RLHerdsmanRulePresenter.filterCandidateFilters: operation=%s -> %d kept, %d dropped (incompatible typed)",
        tostring(operation), #out, dropped)
    return out
end

--- Whether switching to `operation` must CLEAR the bound filter: nil keeps it, else the
--- cause. The reason is DIAGNOSTIC - every arm clears alike, so no caller may branch on it.
--- The animalType arm tests a NON-NIL filter type, or every ANY-type filter would clear;
--- an unresolvable binding is left for a rebind to repair.
---@param operation any the operation being switched TO
---@param filter table|nil the RESOLVED filter record `{ usage, animalType, ... }`, or nil
---@param animalTypeIndexByName table|nil map of declared animal type NAME -> live animalType index
---@return string|nil reason nil to keep the binding, else "naming" | "usage" | "animalType"
function RLHerdsmanRulePresenter.filterClearReasonForOperation(operation, filter, animalTypeIndexByName)
    if operation == "naming" then
        Log:trace("RLHerdsmanRulePresenter.filterClearReasonForOperation: operation=naming -> clear (reason=naming)")
        return "naming"
    end

    -- type() rather than a field read: this branch must never index `filter`, so a nil or scalar
    -- binding cannot raise here (a raise would cost an engine stack in the log).
    if type(filter) ~= "table" then
        Log:trace("RLHerdsmanRulePresenter.filterClearReasonForOperation: operation=%s filter unresolvable (%s) -> keep",
            tostring(operation), type(filter))
        return nil
    end

    if not RLHerdsmanRulePresenter.isFilterUsageAllowed(operation, filter.usage) then
        Log:trace("RLHerdsmanRulePresenter.filterClearReasonForOperation: operation=%s usage=%s not allowed -> clear (reason=usage)",
            tostring(operation), tostring(filter.usage))
        return "usage"
    end

    local at = filter.animalType
    if at ~= nil and not RLHerdsmanRuleService.isOperationAnimalTypeCompatible(operation, at, animalTypeIndexByName) then
        Log:trace("RLHerdsmanRulePresenter.filterClearReasonForOperation: operation=%s animalType=%s incompatible -> clear (reason=animalType)",
            tostring(operation), tostring(at))
        return "animalType"
    end

    Log:trace("RLHerdsmanRulePresenter.filterClearReasonForOperation: operation=%s usage=%s animalType=%s -> keep",
        tostring(operation), tostring(filter.usage), tostring(at))
    return nil
end

--- Gate and order the husbandry picker candidates: keep what the operation and filter
--- scope admit, then sort by name with a uniqueId tie-break. Returns a NEW array.
---@param husbandries table[]|nil descriptors { uniqueId, animalType, name }
---@param filterAnimalType any filter scope animalType, or nil for ANY (all types)
---@param operation any rule operation key
---@param animalTypeIndexByName table|nil map of declared animal type NAME -> live animalType index
---@return table[] sorted candidate descriptors
function RLHerdsmanRulePresenter.selectTargetableHusbandries(husbandries, filterAnimalType, operation, animalTypeIndexByName)
    local out = {}
    local excluded = 0
    if type(husbandries) == "table" then
        for _, h in ipairs(husbandries) do
            local at = type(h) == "table" and h.animalType or nil
            if keepHusbandryType(at, filterAnimalType, operation, animalTypeIndexByName) then
                out[#out + 1] = h
            else
                excluded = excluded + 1
            end
        end
    end
    table.sort(out, compareHusbandriesByName)
    Log:trace("RLHerdsmanRulePresenter.selectTargetableHusbandries: operation=%s filterType=%s -> %d candidate(s), %d excluded",
        tostring(operation), tostring(filterAnimalType), #out, excluded)
    return out
end

--- Gate and order the destination candidates for a MOVE rule, then drop any uid in
--- `excludeUids` - a source pen is never a valid destination. The SOURCE gate cannot be
--- reused: it is scalar-only and would drop every EPP butcher.
---@param husbandries table[]|nil descriptors { uniqueId, animalType|animalTypes, name, isEPP? }
---@param filterAnimalType any filter scope animalType, or nil for ANY (all types)
--- NOTE the argument POSITION: this function takes no `operation` (it applies "move"
--- internally), so the type map sits THIRD - one slot left of where it sits in the
--- source-side `selectTargetableHusbandries`.
---@param animalTypeIndexByName table|nil map of declared animal type NAME -> live animalType index
---@param excludeUids table|nil array of source uniqueId strings to exclude from the dest candidates
---@return table[] sorted candidate descriptors (sources removed)
function RLHerdsmanRulePresenter.selectDestinationHusbandries(husbandries, filterAnimalType, animalTypeIndexByName, excludeUids)
    local gated = {}
    local typeGated = 0
    if type(husbandries) == "table" then
        for _, h in ipairs(husbandries) do
            local typeSpec = type(h) == "table" and (h.animalTypes or h.animalType) or nil
            if type(h) == "table" and keepDestinationType(typeSpec, filterAnimalType, "move", animalTypeIndexByName) then
                gated[#gated + 1] = h
            else
                typeGated = typeGated + 1
            end
        end
    end
    table.sort(gated, compareHusbandriesByName)

    local excluded = {}
    if type(excludeUids) == "table" then
        for _, uid in ipairs(excludeUids) do excluded[uid] = true end
    end
    local out = {}
    local removed = 0
    for _, h in ipairs(gated) do
        if excluded[h.uniqueId] then
            removed = removed + 1
        else
            out[#out + 1] = h
        end
    end
    Log:trace("RLHerdsmanRulePresenter.selectDestinationHusbandries: filterType=%s -> %d candidate(s), %d type-gated, %d source(s) excluded",
        tostring(filterAnimalType), #out, typeGated, removed)
    return out
end

--- Revalidate a rule's stored targets after a filter rebind or an operation change. A uid
--- ABSENT from `typeByUid` is unresolvable and is PRESERVED, which protects the (missing)
--- repair affordance; only a type-incompatible RESOLVABLE target drops.
---@param targetHusbandries table|nil array of placeable uniqueId strings
---@param typeByUid table|nil map uniqueId -> animalType index for LIVE husbandries (non-nil types only)
---@param filterAnimalType any filter scope animalType, or nil for ANY
---@param operation any rule operation key
---@param animalTypeIndexByName table|nil map of declared animal type NAME -> live animalType index
---@return table kept array of surviving uniqueId strings (input order)
function RLHerdsmanRulePresenter.revalidateTargets(targetHusbandries, typeByUid, filterAnimalType, operation, animalTypeIndexByName)
    local kept = {}
    local dropped = 0
    local preserved = 0
    local types = type(typeByUid) == "table" and typeByUid or {}
    if type(targetHusbandries) == "table" then
        for _, uid in ipairs(targetHusbandries) do
            local at = types[uid]
            if at == nil then
                -- Unresolvable (deleted / transient / nil-type): PRESERVE.
                kept[#kept + 1] = uid
                preserved = preserved + 1
            elseif keepHusbandryType(at, filterAnimalType, operation, animalTypeIndexByName) then
                kept[#kept + 1] = uid
            else
                dropped = dropped + 1
            end
        end
    end
    Log:trace("RLHerdsmanRulePresenter.revalidateTargets: operation=%s filterType=%s -> %d kept (%d preserved-unresolvable), %d dropped",
        tostring(operation), tostring(filterAnimalType), #kept, preserved, dropped)
    return kept
end

--- The single-key twin of revalidateTargets, durable against BOTH gate axes. An unresolvable
--- dest is PRESERVED; a resolvable one drops to nil when its type leaves the scope or it
--- becomes one of `sourceUids`, source == dest being bad data to the executor.
---@param destinationHusbandry any the stored dest uniqueId string, or nil
---@param typeByUid table|nil map uniqueId -> animalType index (husbandry) or type-index set (EPP) for LIVE dests
---@param filterAnimalType any filter scope animalType, or nil for ANY
--- NOTE the argument POSITION: like `selectDestinationHusbandries` this takes no `operation`
--- (it applies "move" internally), so the type map sits FOURTH - one slot left of where it
--- sits in the source-side `revalidateTargets`.
---@param animalTypeIndexByName table|nil map of declared animal type NAME -> live animalType index
---@param sourceUids table|nil array of the rule's source target uniqueId strings
---@return any destinationHusbandry the surviving dest key, or nil
function RLHerdsmanRulePresenter.revalidateDestination(destinationHusbandry, typeByUid, filterAnimalType, animalTypeIndexByName, sourceUids)
    if destinationHusbandry == nil then
        Log:trace("RLHerdsmanRulePresenter.revalidateDestination: nil dest -> nil")
        return nil
    end
    local types = type(typeByUid) == "table" and typeByUid or {}
    local at = types[destinationHusbandry]
    if at == nil then
        -- Unresolvable (deleted / transient / nil-type): PRESERVE the (missing) repair affordance.
        Log:trace("RLHerdsmanRulePresenter.revalidateDestination: dest %s unresolvable -> preserved", tostring(destinationHusbandry))
        return destinationHusbandry
    end
    if not keepDestinationType(at, filterAnimalType, "move", animalTypeIndexByName) then
        Log:trace("RLHerdsmanRulePresenter.revalidateDestination: dest %s now type-incompatible -> dropped", tostring(destinationHusbandry))
        return nil
    end
    if type(sourceUids) == "table" then
        for _, uid in ipairs(sourceUids) do
            if uid == destinationHusbandry then
                Log:trace("RLHerdsmanRulePresenter.revalidateDestination: dest %s is now a source -> dropped", tostring(destinationHusbandry))
                return nil
            end
        end
    end
    Log:trace("RLHerdsmanRulePresenter.revalidateDestination: dest %s kept", tostring(destinationHusbandry))
    return destinationHusbandry
end

-- =============================================================================
-- Read-only summaries
-- =============================================================================

--- Human-readable husbandry summary: resolved names joined in list order, with an
--- unresolvable entry reading as `labels.missing` and an empty list as `labels.none`.
---@param targetHusbandries table|nil array of placeable uniqueId strings
---@param resolveName function|nil function(uid) -> name string|nil (frame wires the placeableSystem lookup)
---@param labels table { missing = string, none = string }
---@return string summary
function RLHerdsmanRulePresenter.getHusbandrySummary(targetHusbandries, resolveName, labels)
    if type(targetHusbandries) ~= "table" or #targetHusbandries == 0 then
        Log:trace("RLHerdsmanRulePresenter.getHusbandrySummary: empty/nil targets -> none")
        return labels.none
    end

    local names = {}
    local missing = 0
    for i, uid in ipairs(targetHusbandries) do
        local resolved = nil
        if resolveName ~= nil then resolved = resolveName(uid) end
        if type(resolved) == "string" and resolved ~= "" then
            names[i] = resolved
        else
            names[i] = labels.missing
            missing = missing + 1
        end
    end

    Log:trace("RLHerdsmanRulePresenter.getHusbandrySummary: %d target(s), %d unresolved", #targetHusbandries, missing)
    return table.concat(names, ", ")
end

--- Count-form label for the detail-pane husbandries BUTTON: none, the single resolved name
--- (`labels.missing` when unresolvable), else the count. Never a name-join, which overflows.
---@param targetHusbandries table|nil array of placeable uniqueId strings
---@param resolveName function|nil function(uid) -> name string|nil (frame wires the placeableSystem lookup)
---@param labels table { none = string, missing = string, selected = string (a "%d" format) }
---@return string label
function RLHerdsmanRulePresenter.formatHusbandryButtonLabel(targetHusbandries, resolveName, labels)
    local count = type(targetHusbandries) == "table" and #targetHusbandries or 0
    if count == 0 then
        Log:trace("RLHerdsmanRulePresenter.formatHusbandryButtonLabel: 0 targets -> none CTA")
        return labels.none
    end
    if count == 1 then
        local resolved = nil
        if resolveName ~= nil then resolved = resolveName(targetHusbandries[1]) end
        local label = (type(resolved) == "string" and resolved ~= "") and resolved or labels.missing
        Log:trace("RLHerdsmanRulePresenter.formatHusbandryButtonLabel: 1 target -> %q", tostring(label))
        return label
    end
    Log:trace("RLHerdsmanRulePresenter.formatHusbandryButtonLabel: %d targets -> selected form", count)
    return string.format(labels.selected, count)
end

--- Label for the destination BUTTON. A blank or whitespace-only key reads as `none`,
--- matching validation's present-but-blank rejection - unlike the husbandry button's
--- one-target branch, which shows `missing` for the same input.
---@param destinationHusbandry any the stored dest uniqueId string, or nil
---@param resolveName function|nil function(uid) -> name string|nil (frame wires the placeableSystem lookup)
---@param labels table { none = string, missing = string }
---@return string label
function RLHerdsmanRulePresenter.formatDestinationButtonLabel(destinationHusbandry, resolveName, labels)
    local hasKey = type(destinationHusbandry) == "string" and destinationHusbandry:gsub("%s", "") ~= ""
    if not hasKey then
        Log:trace("RLHerdsmanRulePresenter.formatDestinationButtonLabel: blank/absent dest -> none CTA")
        return labels.none
    end
    local resolved = nil
    if resolveName ~= nil then resolved = resolveName(destinationHusbandry) end
    local label = (type(resolved) == "string" and resolved ~= "") and resolved or labels.missing
    Log:trace("RLHerdsmanRulePresenter.formatDestinationButtonLabel: dest %s -> %q", tostring(destinationHusbandry), tostring(label))
    return label
end

--- Human-readable filter summary: the resolved filter's name, `labels.none` for an unset
--- id, and `labels.missing` for a non-nil id nothing resolves - a deleted filter.
---@param filterId any saved-filter id (string) or nil
---@param resolveFilter function|nil function(filterId) -> filter table|nil (frame wires RLFilterService:getById)
---@param labels table { missing = string, none = string }
---@return string summary
function RLHerdsmanRulePresenter.getFilterSummary(filterId, resolveFilter, labels)
    if filterId == nil then
        Log:trace("RLHerdsmanRulePresenter.getFilterSummary: nil filterId -> none")
        return labels.none
    end

    local filter = nil
    if resolveFilter ~= nil then filter = resolveFilter(filterId) end
    if type(filter) ~= "table" or type(filter.name) ~= "string" or filter.name == "" then
        Log:trace("RLHerdsmanRulePresenter.getFilterSummary: filterId=%s unresolved -> missing", tostring(filterId))
        return labels.missing
    end

    Log:trace("RLHerdsmanRulePresenter.getFilterSummary: filterId=%s -> '%s'", tostring(filterId), filter.name)
    return filter.name
end

-- =============================================================================
-- Edit validation (pre-submit; stricter than the service floor on targets)
-- =============================================================================

--- A reference field counts as PRESENT only when it is a non-blank string. Shared by
--- validateEdit's gates and rowIssues' markers so the two can never drift on what
--- "the player filled this in" means - a whitespace-only key is absent on both paths.
---@param value any
---@return boolean
local function isNonBlankString(value)
    -- `find("%S")` rather than a gsub-and-compare: identical semantics, no garbage string per call,
    -- and this runs once per husbandry target per render AND per keystroke.
    return type(value) == "string" and value:find("%S") ~= nil
end

--- A resolved filter is usable only when it carries a RENDERABLE NAME. Shared so the marker
--- and the button cannot disagree: a blank-named record renders exactly like an unset one,
--- and a mere table test would leave that row showing a CTA with no marker.
---@param filter any the resolved filter record, or nil
---@return boolean
local function isUsableFilter(filter)
    return type(filter) == "table" and isNonBlankString(filter.name)
end

--- The draft's bound filter id, present-tested. Callers that also need to tell "absent"
--- from "blank" read `draft.filterId` directly; this answers only the presence question.
---@param draft table
---@return boolean
local function filterIdPresent(draft)
    return isNonBlankString(draft.filterId)
end

--- The draft's move destination key, or nil. Split from the presence test because
--- validateEdit's disabled arm distinguishes an ABSENT dest (legal on a draft) from a
--- present-but-blank one (never legal).
---@param draft table
---@return any
local function destinationKey(draft)
    return type(draft.params) == "table" and draft.params.destinationHusbandry or nil
end

--- Whether the draft carries a usable move destination.
---@param draft table
---@return boolean
local function destinationPresent(draft)
    return isNonBlankString(destinationKey(draft))
end

--- Validate an in-progress rule draft for the detail pane: a per-field boolean breakdown plus
--- an overall `valid`. Deliberately STRICTER than the service's target floor - the service
--- accepts an empty target list, the editor requires >= 1. A non-table draft is all-false.
---@param draft table|nil { name, operation, enabled, filterId, targetHusbandries, params }
---@return table { valid, nameOk, operationOk, filterOk, filterRequired, husbandriesOk, paramsOk, destinationOk, destinationRequired } (all boolean)
function RLHerdsmanRulePresenter.validateEdit(draft)
    if type(draft) ~= "table" then
        Log:trace("RLHerdsmanRulePresenter.validateEdit: nil/non-table draft -> all false")
        return { valid = false, nameOk = false, operationOk = false, filterOk = false, filterRequired = false, husbandriesOk = false, paramsOk = false, destinationOk = false, destinationRequired = false }
    end

    local nameOk = type(draft.name) == "string" and draft.name:gsub("%s", "") ~= ""
    local operationOk = isKnownOperation(draft.operation)

    -- Enabled-conditional, the frame-side twin of the relaxed service floor: naming MUST carry
    -- a nil filterId, and a non-naming rule needs a filter only to be ENABLED, so an
    -- incomplete draft stays editable while inert.
    local filterRequired = draft.operation ~= "naming" and draft.enabled == true
    local filterOk
    if draft.operation == "naming" then
        filterOk = draft.filterId == nil
    else
        local present = filterIdPresent(draft)
        if draft.enabled == true then
            filterOk = present
        else
            filterOk = draft.filterId == nil or present
        end
    end

    local husbandriesOk = type(draft.targetHusbandries) == "table" and #draft.targetHusbandries >= 1

    -- Only a move rule has a destination, and it needs one only to be ENABLED - a disabled
    -- draft may carry nil, inert until picked. A present dest must be a non-blank string.
    local destinationRequired = draft.operation == "move" and draft.enabled == true
    local destinationOk
    if draft.operation == "move" then
        local dest = destinationKey(draft)
        local present = isNonBlankString(dest)
        if draft.enabled == true then
            destinationOk = present
        else
            destinationOk = dest == nil or present
        end
    else
        destinationOk = true
    end

    local paramsOk = RLHerdsmanRulePresenter.validateParams(draft.operation, draft.params).ok

    local valid = nameOk and operationOk and filterOk and husbandriesOk and paramsOk and destinationOk

    Log:trace("RLHerdsmanRulePresenter.validateEdit: nameOk=%s operationOk=%s filterOk=%s filterRequired=%s husbandriesOk=%s paramsOk=%s destinationOk=%s destinationRequired=%s -> valid=%s",
        tostring(nameOk), tostring(operationOk), tostring(filterOk), tostring(filterRequired), tostring(husbandriesOk), tostring(paramsOk), tostring(destinationOk), tostring(destinationRequired), tostring(valid))
    return { valid = valid, nameOk = nameOk, operationOk = operationOk, filterOk = filterOk, filterRequired = filterRequired, husbandriesOk = husbandriesOk, paramsOk = paramsOk, destinationOk = destinationOk, destinationRequired = destinationRequired }
end

--- The FLUSH gate: validateEdit with the husbandry requirement made ENABLED-CONDITIONAL,
--- so a disabled rule stays editable and persists with zero targets while enabling one is
--- blocked. The `*Required` flags are surfaced for the caller's enable-demote.
---@param draft table|nil merged rule record (includes `enabled`)
---@return table { ok, nameOk, operationOk, filterOk, filterRequired, paramsOk, husbandriesOk, husbandriesRequired, destinationOk, destinationRequired } (all boolean)
function RLHerdsmanRulePresenter.validateFlush(draft)
    local v = RLHerdsmanRulePresenter.validateEdit(draft)
    local husbandriesRequired = type(draft) == "table" and draft.enabled == true
    local ok = v.nameOk and v.operationOk and v.filterOk and v.paramsOk and v.destinationOk
        and (not husbandriesRequired or v.husbandriesOk)

    Log:trace("RLHerdsmanRulePresenter.validateFlush: nameOk=%s operationOk=%s filterOk=%s filterRequired=%s paramsOk=%s destinationOk=%s destinationRequired=%s husbandriesOk=%s husbandriesRequired=%s -> ok=%s",
        tostring(v.nameOk), tostring(v.operationOk), tostring(v.filterOk), tostring(v.filterRequired), tostring(v.paramsOk),
        tostring(v.destinationOk), tostring(v.destinationRequired), tostring(v.husbandriesOk), tostring(husbandriesRequired), tostring(ok))
    return {
        ok = ok,
        nameOk = v.nameOk, operationOk = v.operationOk, filterOk = v.filterOk, filterRequired = v.filterRequired,
        paramsOk = v.paramsOk, husbandriesOk = v.husbandriesOk,
        destinationOk = v.destinationOk, destinationRequired = v.destinationRequired,
        husbandriesRequired = husbandriesRequired,
    }
end

--- Every key `enableDemotionAxes` reads. validateFlush returns all ten as booleans, so a
--- non-boolean at any of them means the caller handed over something that is not a flush
--- breakdown - the one shape the predicate must refuse rather than interpret.
local DEMOTION_BREAKDOWN_KEYS = {
    "ok", "nameOk", "operationOk", "paramsOk",
    "filterOk", "filterRequired",
    "husbandriesOk", "husbandriesRequired",
    "destinationOk", "destinationRequired",
}

--- Which ENABLE-GATED axes stop this draft flushing - those that would come good if the rule
--- were not enabled - or nil to leave the enable alone. A blank name or bad param is NOT one:
--- demoting there would disable a rule the player can still repair. ORDER IS CONTRACT, the
--- frame rendering these into a log line pinned as an ordered sequence.
---@param g table|nil a RLHerdsmanRulePresenter.validateFlush breakdown
---@return table|nil axes array of "filter" | "husbandries" | "destination" in that order, or nil
function RLHerdsmanRulePresenter.enableDemotionAxes(g)
    if type(g) ~= "table" then
        Log:trace("RLHerdsmanRulePresenter.enableDemotionAxes: nil/non-table breakdown (%s) -> no demote", type(g))
        return nil
    end

    for _, key in ipairs(DEMOTION_BREAKDOWN_KEYS) do
        if type(g[key]) ~= "boolean" then
            Log:trace("RLHerdsmanRulePresenter.enableDemotionAxes: breakdown missing/non-boolean '%s' -> no demote", key)
            return nil
        end
    end

    if g.ok then
        Log:trace("RLHerdsmanRulePresenter.enableDemotionAxes: draft flushes clean -> no demote")
        return nil
    end

    if not (g.nameOk and g.operationOk and g.paramsOk) then
        Log:trace("RLHerdsmanRulePresenter.enableDemotionAxes: non-enable-gated failure (nameOk=%s operationOk=%s paramsOk=%s) -> no demote",
            tostring(g.nameOk), tostring(g.operationOk), tostring(g.paramsOk))
        return nil
    end

    local axes = {}
    if g.filterRequired and not g.filterOk then axes[#axes + 1] = "filter" end
    if g.husbandriesRequired and not g.husbandriesOk then axes[#axes + 1] = "husbandries" end
    if g.destinationRequired and not g.destinationOk then axes[#axes + 1] = "destination" end

    if #axes == 0 then
        Log:trace("RLHerdsmanRulePresenter.enableDemotionAxes: draft invalid but no required enable-gated axis failed -> no demote")
        return nil
    end

    Log:trace("RLHerdsmanRulePresenter.enableDemotionAxes: demotable on axes=[%s]", table.concat(axes, ","))
    return axes
end

--- Process-lifetime flag: warn exactly once when rowIssues meets an unknown operation.
--- The frame calls this on EVERY render, so a transient invalid op in the editor must not
--- spam the log (same one-shot contract as validateParams).
local _warnedRowIssuesUnknownOp = false

--- Which rows are required-but-empty, unusable or worth a warning, as field -> "required" | "invalid" | "empty" | nil.
---
--- Unusable is out of domain or an invalid filter. Driven by REQUIREMENT, never the enable-gated flush breakdown,
--- which reports clean on the post-demote draft a player sees. An unresolvable reference counts as absent;
--- husbandries mark only when EVERY target fails, unresolvable uids being deliberately preserved.
---@param draft table|nil the overlay-merged rule record
---@param resolveFilter function|nil function(filterId) -> filter table|nil
---@param resolveName function|nil function(uid) -> placeable name string|nil
---@return table issues map keyed by name|filter|husbandries|destination|maxAnimals|"budget|fixed"
function RLHerdsmanRulePresenter.rowIssues(draft, resolveFilter, resolveName)
    local out = {}

    if type(draft) ~= "table" then
        Log:trace("RLHerdsmanRulePresenter.rowIssues: nil/non-table draft (%s) -> no marks", type(draft))
        return out
    end

    local operation = draft.operation
    local vis = PARAM_VISIBILITY[operation]
    if vis == nil then
        if not _warnedRowIssuesUnknownOp then
            Log:warning("RLHerdsmanRulePresenter.rowIssues: unknown operation '%s'; no marks", tostring(operation))
            _warnedRowIssuesUnknownOp = true
        end
        return out
    end

    local params = type(draft.params) == "table" and draft.params or {}

    -- name: always required (the row is visible for every operation).
    if not isNonBlankString(draft.name) then
        out.name = "required"
    end

    -- husbandries: always required. Mark only when NOTHING resolves - see the doc block.
    local targets = draft.targetHusbandries
    if type(targets) ~= "table" or #targets == 0 then
        out.husbandries = "required"
    else
        local anyResolves = false
        if type(resolveName) == "function" then
            -- Indexed rather than ipairs: the presence guard one line above and
            -- formatHusbandryButtonLabel both measure this list with `#`, and ipairs stops at the
            -- first hole. A list whose index 1 is absent would otherwise read as "no target
            -- resolves" while the button beside it renders "N selected".
            for i = 1, #targets do
                if isNonBlankString(resolveName(targets[i])) then
                    anyResolves = true
                    break
                end
            end
        end
        if not anyResolves then
            out.husbandries = "required"
        end
    end

    -- filter: required exactly when its row is visible. Absent OR dangling both mark.
    if vis.filter == true then
        if not filterIdPresent(draft) then
            out.filter = "required"
        else
            local filter = nil
            if type(resolveFilter) == "function" then filter = resolveFilter(draft.filterId) end
            if not isUsableFilter(filter) then
                out.filter = "required"
            elseif RLFilterEvaluator.hasUnreadable(filter) then
                -- A marker only: validateFlush and the demote axes never see it, so the rule stays as stored.
                out.filter = "invalid"
                Log:trace("RLHerdsmanRulePresenter.rowIssues: filter=%s is invalid", tostring(draft.filterId))
            elseif RLHerdsmanRulePresenter.EMPTY_FILTER_WARN_OPS[operation] == true
                and params.mark ~= true
                and RLFilterEvaluator.matchesEverythingByConstruction(filter) then
                -- Also a marker only, same as "invalid": the rule is stored as is and a filter that matches
                -- every animal stays legal (the guide documents it). Mark only performs nothing, so it is quiet.
                out.filter = "empty"
                Log:trace("RLHerdsmanRulePresenter.rowIssues: filter=%s has no conditions", tostring(draft.filterId))
            end
        end
    end

    -- destination: the filter's twin on the move-only row.
    if vis.destination == true then
        if not destinationPresent(draft) then
            out.destination = "required"
        elseif type(resolveName) ~= "function" or not isNonBlankString(resolveName(destinationKey(draft))) then
            out.destination = "required"
        end
    end

    -- maxAnimals: empty is a PRESENCE failure, out-of-domain is a DOMAIN failure. The stash
    -- layer writes tonumber(typed), so unparseable text arrives as nil and reads as empty -
    -- accepted: nothing downstream can tell "" from "abc" once it is nil.
    if vis.maxAnimals == true then
        local value = params.maxAnimals
        if type(value) ~= "number" then
            out.maxAnimals = "required"
        elseif not isValidMaxAnimals(value) then
            out.maxAnimals = "invalid"
        end
    end

    -- budget|fixed: gated on the budget row being visible AND a budget table existing, so the
    -- `.type` read below can never index nil (the frame renders a buy rule with no budget table).
    if vis.budget == true and type(params.budget) == "table" then
        local bvis = RLHerdsmanRulePresenter.getBudgetFieldVisibility(params.budget.type)
        if bvis.fixed then
            local value = params.budget.fixed
            if type(value) ~= "number" then
                out["budget|fixed"] = "required"
            elseif not isValidBudgetFixed(value) then
                out["budget|fixed"] = "invalid"
            end
        end
    end

    Log:trace("RLHerdsmanRulePresenter.rowIssues: operation=%s name=%s filter=%s husbandries=%s destination=%s maxAnimals=%s budget|fixed=%s",
        tostring(operation), tostring(out.name), tostring(out.filter), tostring(out.husbandries),
        tostring(out.destination), tostring(out.maxAnimals), tostring(out["budget|fixed"]))
    return out
end

-- =============================================================================
-- Rule factory + name helpers (F7 lifecycle)
-- =============================================================================

--- A fresh "New rule" draft: disabled Sell, no filter, zero targets, default params. No id
--- or version - the service assigns those on create.
---@param farmId number the owning farm id
---@param name string the default rule name
---@return table rule a create-ready Sell draft record (no id/version)
function RLHerdsmanRulePresenter.buildNewRule(farmId, name)
    local rule = {
        name              = name,
        operation         = "sell",
        farmId            = farmId,
        enabled           = false,
        filterId          = nil,
        targetHusbandries = {},
        params            = RLHerdsmanRulePresenter.defaultParamsForOperation("sell"),
    }
    Log:trace("RLHerdsmanRulePresenter.buildNewRule: farmId=%s name=%q -> disabled sell draft (no filter, 0 targets)",
        tostring(farmId), tostring(name))
    return rule
end

--- Collision-free default rule name from the live names, with the base label passed in
--- rather than read from g_i18n. Tracks the MAX trailing "(N)", not the count, so sparse
--- names left by deletes never collide; the bare base counts as N=1.
---@param existingNames string[]|nil the current rule names on the farm
---@param baseLabel string the localized default-name base
---@return string name a non-colliding default rule name
function RLHerdsmanRulePresenter.computeDefaultRuleName(existingNames, baseLabel)
    local base = baseLabel or ""
    -- "<base> (N)" anchored end-to-end; %W escapes any pattern-special in the base label.
    local pattern = "^" .. base:gsub("(%W)", "%%%1") .. " %((%d+)%)$"
    local maxN = 0
    if existingNames ~= nil then
        for _, name in ipairs(existingNames) do
            local n = name or ""
            if n == base then
                if maxN < 1 then maxN = 1 end
            else
                local capture = n:match(pattern)
                if capture ~= nil then
                    local num = tonumber(capture)
                    if num ~= nil and num > maxN then
                        maxN = num
                    end
                end
            end
        end
    end
    local result = (maxN == 0) and base or string.format("%s (%d)", base, maxN + 1)
    Log:trace("RLHerdsmanRulePresenter.computeDefaultRuleName: base=%q maxN=%d -> %q", tostring(base), maxN, tostring(result))
    return result
end

--- Collision-free duplicate name from a source name and the live names, the localized
--- suffixes passed in since the numbered format carries the language's word order. Tracks
--- the MAX N, not the count, so sparse copies left by deletes never collide.
---@param sourceName string the source rule's (merged) name
---@param existingNames string[]|nil the current rule names on the farm
---@param suffixFirst string the localized first-duplicate suffix
---@param suffixNFmt string the localized numbered-duplicate format (carries one %d)
---@return string name a non-colliding duplicate name
function RLHerdsmanRulePresenter.computeDuplicateName(sourceName, existingNames, suffixFirst, suffixNFmt)
    local base = sourceName or ""
    local first = base .. suffixFirst
    -- Escape every Lua-pattern special in literal text so a translator's parens/punctuation
    -- are matched literally; lift the %d placeholder out first (it must stay a (%d+) capture).
    local function escapePattern(s)
        return (s:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"))
    end
    local placeholder = "\1"
    local templatePat = escapePattern((suffixNFmt:gsub("%%d", placeholder))):gsub(placeholder, "(%%d+)")
    local countPattern = "^" .. escapePattern(base) .. templatePat .. "$"
    local maxN = 0
    if existingNames ~= nil then
        for _, name in ipairs(existingNames) do
            local n = name or ""
            if n == first then
                if maxN < 1 then maxN = 1 end
            else
                local capture = n:match(countPattern)
                if capture ~= nil then
                    local num = tonumber(capture)
                    if num ~= nil and num > maxN then
                        maxN = num
                    end
                end
            end
        end
    end
    local result = (maxN == 0) and first or (base .. suffixNFmt:format(maxN + 1))
    Log:trace("RLHerdsmanRulePresenter.computeDuplicateName: base=%q maxN=%d -> %q", tostring(base), maxN, tostring(result))
    return result
end

Log:debug("RLHerdsmanRulePresenter: loaded (%d operations)", #RLHerdsmanRulePresenter.OPERATION_ORDER)
