-- RLHerdsmanMessages.lua
-- The player-notification readout for the herdsman day-tick. RLHerdsmanExecutor applies the planned
-- mutations and returns a per-action summary.results but emits no notifications; this module maps
-- those rows to AI_MANAGER_* messages, one per executed or marked op.
--
-- Two halves, split on the dual-run seam:
--   * buildMessages(results, formatMoney, nameOf) is PURE - no g_* reads, no input mutation, no logging.
--     It takes injected formatMoney and nameOf closures so money formatting and the task name are
--     testable without g_i18n or the rule service, and
--     returns { records, skips } so emit can emit the records and log every dropped row.
--   * emit(summary, ctx) is the thin in-game wiring: it reads g_i18n and g_server, groups the
--     records by husbandry in first-seen order, resolves each placeable via
--     ctx.husbandryPlaceablesById, and drives the server-local message sinks.
--
-- Message order follows PLAN order within a husbandry, and the multi-rule model can emit more than
-- one message per husbandry per op - both intended.
--
-- A money record goes through placeable:addRLMoneyMessage, the rest through addRLMessage;
-- RLMessageAggregator owns the individual-vs-summary fork. MP transport rides addRLMessageDirect's
-- incremental broadcast; emit builds no wire payload.
--
-- Server-only: emit is called from RLHerdsmanDayTick.run, which returns early when g_server is nil.

local Log = RmLogging.getLogger("RLRM")

RLHerdsmanMessages = {}

-- =============================================================================
-- Constants
-- =============================================================================

--- Greppable prefix on every message log line.
local LOG_PREFIX = "[herdsmanMessages]"

--- operation -> the AI_MANAGER_* id families. `exec` is the executed-op family and, for sell/buy,
--- names the money amount field; `mark` is the mark-mode family, count-only, and nil for the ops
--- that have none (a corrupt row carrying mark on one of those is WARNed and skipped before the id
--- lookup).
---
--- Every id here is one link of a three-link chain - ID_FAMILY -> RLMessage[id] ->
--- rl_message_<text> - and nothing in the runtime gates it: a break at the second link discards the
--- player's saved messages at load, a break at the third renders the missing-key fallback. The
--- registry cross-check in the dual-run suite walks this table and asserts both links.
local ID_FAMILY = {
    sell = {
        exec = { single = "AI_MANAGER_SOLD_SINGLE",   multiple = "AI_MANAGER_SOLD_MULTIPLE",   amountField = "amountGained" },
        mark = { single = "AI_MANAGER_MARK_SELL_SINGLE", multiple = "AI_MANAGER_MARK_SELL_MULTIPLE" },
    },
    buy = {
        exec = { single = "AI_MANAGER_BOUGHT_SINGLE", multiple = "AI_MANAGER_BOUGHT_MULTIPLE", amountField = "amountSpent" },
        mark = nil,
    },
    castrate = {
        exec = { single = "AI_MANAGER_CASTRATED_SINGLE",      multiple = "AI_MANAGER_CASTRATED_MULTIPLE" },
        mark = { single = "AI_MANAGER_MARK_CASTRATE_SINGLE",  multiple = "AI_MANAGER_MARK_CASTRATE_MULTIPLE" },
    },
    naming = {
        exec = { single = "AI_MANAGER_NAMED_SINGLE", multiple = "AI_MANAGER_NAMED_MULTIPLE" },
        mark = nil,
    },
    ai = {
        exec = { single = "AI_MANAGER_INSEMINATED_SINGLE",      multiple = "AI_MANAGER_INSEMINATED_MULTIPLE" },
        mark = { single = "AI_MANAGER_MARK_INSEMINATED_SINGLE", multiple = "AI_MANAGER_MARK_INSEMINATED_MULTIPLE" },
    },
    move = {
        exec = { single = "AI_MANAGER_MOVED_SINGLE",     multiple = "AI_MANAGER_MOVED_MULTIPLE" },   -- count-only, no amountField
        mark = { single = "AI_MANAGER_MARK_MOVE_SINGLE", multiple = "AI_MANAGER_MARK_MOVE_MULTIPLE" },
    },
    horseCare = {
        -- Count-only: the wage is charged by the executor, never reported here, and a
        -- buy/sell-template copy would read a nil amount field and emit a formatted 0. The count is
        -- the ARMED count - the care write defers and its callback re-validates membership, so this
        -- family alone is optimistic (@see RLHerdsmanExecutor._doHorseCare).
        exec = { single = "AI_MANAGER_HORSE_CARE_SINGLE", multiple = "AI_MANAGER_HORSE_CARE_MULTIPLE" },
        mark = nil,
    },
    vaccinate = {
        -- A money family like buy: the count is animals given at least one dose, the amount the
        -- doses' total, which the executor charges once per farm - so the player reads one line per
        -- pen instead of one money change per dose. The wage is the executor's and is not here.
        exec = { single = "AI_MANAGER_VACCINATED_SINGLE", multiple = "AI_MANAGER_VACCINATED_MULTIPLE", amountField = "amountSpent" },
        mark = nil,
    },
    cull = {
        -- A money family: the amount is the salvage, booked once per farm by the executor.
        exec = { single = "AI_MANAGER_CULLED_SINGLE", multiple = "AI_MANAGER_CULLED_MULTIPLE", amountField = "amountGained" },
        mark = nil,
    },
    treat = {
        -- Count-only: the count is animals given at least one course. The pen tick bills each course's
        -- fee and the executor the wage, so no amount is reported here.
        exec = { single = "AI_MANAGER_TREATED_SINGLE", multiple = "AI_MANAGER_TREATED_MULTIPLE" },
        mark = nil,
    },
}

--- operation -> skipReason -> the id of the refusal message. Not in ID_FAMILY: these rows are not
--- dispatched, and the ids are deliberately not aggregatable (exceptional and actionable).
local REFUSED_ID = {
    buy  = { ["no-money"] = "AI_MANAGER_BUY_REFUSED_MONEY", ["no-space"] = "AI_MANAGER_BUY_REFUSED_SPACE" },
    move = { ["no-space"] = "AI_MANAGER_MOVE_REFUSED_SPACE" },
}

-- =============================================================================
-- Internal helpers (pure)
-- =============================================================================

--- Finite-number guard: rejects nil / non-number / NaN / +-inf.
--- @see RLHerdsmanExecutor isFiniteNumber.
---@param v any
---@return boolean
local function isFiniteNumber(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

--- Shallow-copy an args array. In INDIVIDUAL mode both placeable sinks forward to
--- addRLMessageDirect, which tostring-coerces its args IN PLACE, so the record must keep its own
--- pristine table and the two sinks must never share one.
---@param args table
---@return table
local function copyArgs(args)
    local out = {}
    for i = 1, #args do out[i] = args[i] end
    return out
end

--- The trailing args a herdsman message carries: the task's name, then the wage the row cost. Each
--- is prefixed (RLConstants.MESSAGE_EXTRA) so RLMessageService finds it whatever the template. A
--- nil/empty name or a wage of 0 adds nothing, so a row without them keeps its old arg list.
---@param row table executor result row
---@param formatMoney fun(amount:number):string
---@param nameOf (fun(ruleId:any):string|nil)|nil
---@param withoutWage boolean|nil true for the skipped-age and skipped-sick records: the row's wage is shown once, on its main record
---@return table extras array of strings, possibly empty
local function extraArgs(row, formatMoney, nameOf, withoutWage)
    local extras = {}
    local name = nameOf ~= nil and nameOf(row.ruleId) or nil
    if type(name) == "string" and name ~= "" then
        extras[#extras + 1] = RLConstants.MESSAGE_EXTRA.TASK .. name
    end
    if not withoutWage and isFiniteNumber(row.wage) and row.wage > 0 then
        extras[#extras + 1] = RLConstants.MESSAGE_EXTRA.WAGE .. formatMoney(row.wage)
    end
    return extras
end

--- Append `extras` to `args` (in place) and return it.
local function appendExtras(args, extras)
    for i = 1, #extras do args[#args + 1] = extras[i] end
    return args
end

-- Exposed for the dual-run suite.
RLHerdsmanMessages._isFiniteNumber = isFiniteNumber
RLHerdsmanMessages._copyArgs       = copyArgs
RLHerdsmanMessages.ID_FAMILY       = ID_FAMILY
RLHerdsmanMessages.REFUSED_ID      = REFUSED_ID

-- =============================================================================
-- Pure builder (data in / data out - no g_*, no logging, no input mutation)
-- =============================================================================

--- Map the executor's summary.results rows to AI_MANAGER_* message records, in plan order. emit
--- consumes the return: `records` are emitted and logged in order, `skips` are logged so a dropped
--- row is never silent.
---
--- Predicate per row (mark precedence is load-bearing):
---   1. no husbandryId            -> skip (nowhere to emit)
---   2. unmapped / nil operation  -> skip (no nil-index)
---   3. mark == true              -> the MARK id family; a mark on an op with none -> skip
---   4. elseif dispatched == true -> the EXEC id family
---   5. else                      -> genuine skip (no record)
--- then count-normalize: n = tonumber(movedCount or count); nil/non-number or n < 1 -> skip;
--- floor(n) == 1 -> _SINGLE else _MULTIPLE. Args: sell/buy/vaccinate/cull exec carry money (SINGLE {money},
--- MULTIPLE {count,money}) and the raw `amount` that money formats; all others SINGLE {}, MULTIPLE
--- {count} and no amount; the count arg is a STRING while record.count stays numeric.
---
--- Independently of that chain, a move row (mark=false) with skippedAge>0 ALSO emits an
--- AI_MANAGER_MOVE_SKIPPED_AGE_* record, and one with skippedSick>0 an AI_MANAGER_MOVE_SKIPPED_SICK_*
--- record after it, regardless of `dispatched` - each can accompany the moved record or stand alone.
---@see RLHerdsmanExecutor._doSell
---@see RLHerdsmanExecutor._doBuy
---@param results table|nil executor summary.results (array of result rows)
---@param formatMoney fun(amount:number):string injected money formatter (g_i18n:formatMoney closure)
---@param nameOf (fun(ruleId:any):string|nil)|nil injected task-name lookup (ruleService:getById closure); nil adds no task name
---@return table built { records = {{husbandryId,id,args,mark,count,amount,warn}, ...},
---  skips = {{row,reason,level}, ...} }
function RLHerdsmanMessages.buildMessages(results, formatMoney, nameOf)
    local records, skips = {}, {}

    local function addSkip(row, reason, level)
        skips[#skips + 1] = { row = row, reason = reason, level = level }
    end

    for _, row in ipairs(results or {}) do
        local op = row.operation
        local family = op ~= nil and ID_FAMILY[op] or nil

        if row.husbandryId == nil then
            -- A nil group key would also crash emit's grouping.
            addSkip(row, "no-husbandryId", "warn")
        elseif family == nil then
            addSkip(row, "unmapped-operation:" .. tostring(op), "warn")
        else
            local mark = row.mark == true
            local idSet, isMoney

            if mark then
                if family.mark == nil then
                    -- Contract violation: the executor never sets mark on these ops. Skip BEFORE
                    -- the id lookup so there is no nil-index.
                    addSkip(row, "mark-on-no-mark-op:" .. tostring(op), "warn")
                else
                    idSet, isMoney = family.mark, false
                end
            elseif row.dispatched == true then
                idSet, isMoney = family.exec, (family.exec.amountField ~= nil)
            else
                -- Expected, so DEBUG: carries the executor's skipReason.
                addSkip(row, "genuine-skip:" .. tostring(row.skipReason), "debug")

                -- A buy or move the executor planned and the game refused for money or room is told
                -- to the player. Other skip reasons stay debug-only: "bad-data" and "missing-placeable"
                -- are reused for unrelated causes, so no honest text exists for them.
                local refusedId = REFUSED_ID[op] and REFUSED_ID[op][row.skipReason]
                if refusedId ~= nil then
                    records[#records + 1] = {
                        husbandryId = row.husbandryId,
                        id          = refusedId,
                        args        = appendExtras({}, extraArgs(row, formatMoney, nameOf)),
                        mark        = false,
                        count       = 0,
                        warn        = nil,
                    }
                end
            end

            if idSet ~= nil then
                -- movedCount when present (an EPP butcher move can dispatch fewer than planned after
                -- the delivery-time age filter); every other row falls back to count. A 0 movedCount
                -- never reaches here - such a row is dispatched=false - so `or` cannot mis-fall.
                local countSource = row.movedCount or row.count
                local n = tonumber(countSource)
                if n == nil then
                    addSkip(row, "count-not-a-number:" .. tostring(countSource), "warn")
                elseif n < 1 then
                    addSkip(row, "count-below-one:" .. tostring(countSource), "debug")
                else
                    local count = math.floor(n)         -- fractional (corrupt) -> floor; legacy counts are integers
                    local single = count == 1
                    local id = single and idSet.single or idSet.multiple
                    -- The count rides as a STRING, the canonical RL message arg type: readStream
                    -- reads strings, addRLMessageDirect tostring-coerces, the savegame uses setString.
                    local fmtCount = string.format("%d", count)
                    local args, amount, warn

                    if isMoney then
                        amount = row[family.exec.amountField]
                        if not isFiniteNumber(amount) then
                            -- The executor fail-closes a non-finite sell or buy amount before dispatch,
                            -- and a cull's salvage is a third of the animal's meat value, so this is defensive:
                            -- carry and format 0 and flag it for emit to WARN.
                            amount = 0
                            warn = "nil/non-number amount on dispatched " .. tostring(op)
                                .. " (husbandry=" .. tostring(row.husbandryId) .. ") - formatted 0"
                        end
                        local money = formatMoney(amount)
                        args = single and { money } or { fmtCount, money }
                    else
                        args = single and {} or { fmtCount }
                    end
                    appendExtras(args, extraArgs(row, formatMoney, nameOf))

                    records[#records + 1] = {
                        husbandryId = row.husbandryId,
                        id          = id,
                        args        = args,
                        mark        = mark,
                        count       = count,
                        amount      = amount,
                        warn        = warn,
                    }
                end
            end

            -- Skipped-for-age (EPP butcher move), independent of `dispatched`: it accompanies the
            -- moved record on a partial-age move, or stands alone when every candidate was
            -- age-ineligible. INDIVIDUAL only - these ids are deliberately not aggregatable.
            if op == "move" and not mark then
                local skippedAge = tonumber(row.skippedAge)
                if skippedAge ~= nil and skippedAge >= 1 then
                    local sa = math.floor(skippedAge)
                    local single = sa == 1
                    local id = single and "AI_MANAGER_MOVE_SKIPPED_AGE_SINGLE" or "AI_MANAGER_MOVE_SKIPPED_AGE_MULTIPLE"
                    records[#records + 1] = {
                        husbandryId = row.husbandryId,
                        id          = id,
                        args        = appendExtras(single and {} or { string.format("%d", sa) }, extraArgs(row, formatMoney, nameOf, true)),
                        mark        = false,
                        count       = sa,
                        warn        = nil,
                    }
                end

                -- Skipped-for-sickness, same shape, after the age record when both fire.
                local skippedSick = tonumber(row.skippedSick)
                if skippedSick ~= nil and skippedSick >= 1 then
                    local ss = math.floor(skippedSick)
                    local single = ss == 1
                    local id = single and "AI_MANAGER_MOVE_SKIPPED_SICK_SINGLE" or "AI_MANAGER_MOVE_SKIPPED_SICK_MULTIPLE"
                    records[#records + 1] = {
                        husbandryId = row.husbandryId,
                        id          = id,
                        args        = appendExtras(single and {} or { string.format("%d", ss) }, extraArgs(row, formatMoney, nameOf, true)),
                        mark        = false,
                        count       = ss,
                        warn        = nil,
                    }
                end
            end
        end
    end

    return { records = records, skips = skips }
end

-- =============================================================================
-- In-game wiring (reads g_* - the only non-dual-run layer)
-- =============================================================================

--- Emit the day-tick's records: a money record via placeable:addRLMoneyMessage, the rest via addRLMessage.
---@param summary table|nil executor summary ({ results = {...} }), never mutated
---@param ctx table executor ctx; only ctx.husbandryPlaceablesById and ctx.ruleService are read
---@return nil
function RLHerdsmanMessages.emit(summary, ctx)
    local results = (summary ~= nil and summary.results) or {}
    -- Bound to g_i18n so formatMoney keeps its `self`.
    local formatMoney = function(amount) return g_i18n:formatMoney(amount, 2, true, true) end

    -- The task's current name; a rename later does not rewrite the saved text.
    local ruleService = ctx ~= nil and ctx.ruleService or nil
    local nameCache = {}
    local nameOf = function(ruleId)
        if ruleService == nil or ruleId == nil then return nil end
        if nameCache[ruleId] == nil then
            local rule = ruleService:getById(ruleId)
            nameCache[ruleId] = (rule ~= nil and rule.name) or false
        end
        return nameCache[ruleId] or nil
    end

    local built = RLHerdsmanMessages.buildMessages(results, formatMoney, nameOf)
    Log:trace("%s built %d record(s), %d skip(s) from %d result row(s)",
        LOG_PREFIX, #built.records, #built.skips, #results)

    -- Log every dropped row so a missing message is never silent.
    for _, skip in ipairs(built.skips) do
        if skip.level == "warn" then
            Log:warning("%s skipped row: %s (rule=%s husbandry=%s op=%s)", LOG_PREFIX, skip.reason,
                tostring(skip.row.ruleId), tostring(skip.row.husbandryId), tostring(skip.row.operation))
        else
            Log:debug("%s skipped row: %s (rule=%s husbandry=%s op=%s)", LOG_PREFIX, skip.reason,
                tostring(skip.row.ruleId), tostring(skip.row.husbandryId), tostring(skip.row.operation))
        end
    end

    -- Group by husbandryId preserving first-seen (plan) order, NOT pairs(), which is
    -- nondeterministic.
    local order, groups = {}, {}
    for _, rec in ipairs(built.records) do
        if groups[rec.husbandryId] == nil then
            groups[rec.husbandryId] = {}
            order[#order + 1] = rec.husbandryId
        end
        local g = groups[rec.husbandryId]
        g[#g + 1] = rec
    end

    local placeablesById = (ctx ~= nil and ctx.husbandryPlaceablesById) or {}

    for _, husbandryId in ipairs(order) do
        local recs = groups[husbandryId]
        local placeable = placeablesById[husbandryId]

        if placeable == nil then
            Log:warning("%s husbandry '%s' not in ctx.husbandryPlaceablesById - %d message(s) dropped, no broadcast",
                LOG_PREFIX, tostring(husbandryId), #recs)
        elseif placeable.addRLMessage == nil or placeable.addRLMoneyMessage == nil then
            Log:warning("%s husbandry '%s' placeable lacks addRLMessage / addRLMoneyMessage (wrong-type object)"
                .. " - %d message(s) dropped, no broadcast",
                LOG_PREFIX, tostring(husbandryId), #recs)
        else
            for _, rec in ipairs(recs) do
                -- Server-local sinks only; copyArgs keeps the record's args pristine because the sink
                -- coerces in place.
                if rec.amount ~= nil then
                    placeable:addRLMoneyMessage(rec.id, nil, copyArgs(rec.args), rec.amount)
                else
                    placeable:addRLMessage(rec.id, nil, copyArgs(rec.args))
                end

                Log:debug("%s emit husbandry=%s id=%s count=%d mark=%s amount=%s",
                    LOG_PREFIX, tostring(husbandryId), rec.id, rec.count, tostring(rec.mark), tostring(rec.amount))
                if rec.warn ~= nil then
                    Log:warning("%s %s", LOG_PREFIX, rec.warn)
                end
            end
        end
    end
end
