--[[
    RLMessageAggregator.lua
    Message aggregation system for consolidating noisy individual messages
    (births, deaths, sales, purchases) into daily summaries per husbandry.
    Money totals sum the raw amount each producer hands queueMoneyMessage; the formatted
    money argument is display text only.
]]

RLMessageAggregator = {}

-- Pending messages per husbandry, keyed by placeable reference
RLMessageAggregator.pending = {}

-- Message types that should be aggregated and their categories
RLMessageAggregator.AGGREGATABLE = {
    PREGNANCY_SINGLE = "births",
    PREGNANCY_MULTIPLE = "births",
    PREGNANCY_SOLD = "overcrowding",  -- Separate category for visibility
    DEATH = "deaths",
    SOLD_ANIMALS_SINGLE = "sales",
    SOLD_ANIMALS_MULTIPLE = "sales",
    BOUGHT_ANIMALS_SINGLE = "purchases",
    BOUGHT_ANIMALS_MULTIPLE = "purchases",
    AI_MANAGER_SOLD_SINGLE = "sales",
    AI_MANAGER_SOLD_MULTIPLE = "sales",
    AI_MANAGER_BOUGHT_SINGLE = "purchases",
    AI_MANAGER_BOUGHT_MULTIPLE = "purchases",
    -- Herdsman count-only categories (M-Tick T5, decision 1b): castrate / named / inseminated /
    -- mark each fold into their own daily summary on the host (sold/bought already do via
    -- sales/purchases above). No money - the buckets carry a count only.
    AI_MANAGER_CASTRATED_SINGLE = "castrations",
    AI_MANAGER_CASTRATED_MULTIPLE = "castrations",
    AI_MANAGER_NAMED_SINGLE = "namings",
    AI_MANAGER_NAMED_MULTIPLE = "namings",
    AI_MANAGER_INSEMINATED_SINGLE = "inseminations",
    AI_MANAGER_INSEMINATED_MULTIPLE = "inseminations",
    AI_MANAGER_MARK_SELL_SINGLE = "markSales",
    AI_MANAGER_MARK_SELL_MULTIPLE = "markSales",
    AI_MANAGER_MARK_CASTRATE_SINGLE = "markCastrations",
    AI_MANAGER_MARK_CASTRATE_MULTIPLE = "markCastrations",
    AI_MANAGER_MARK_INSEMINATED_SINGLE = "markInseminations",
    AI_MANAGER_MARK_INSEMINATED_MULTIPLE = "markInseminations",
    -- Move op (count-only, net-new herdsman family - no legacy analog): same fold pattern, no money.
    AI_MANAGER_MOVED_SINGLE = "moves",
    AI_MANAGER_MOVED_MULTIPLE = "moves",
    AI_MANAGER_MARK_MOVE_SINGLE = "markMoves",
    AI_MANAGER_MARK_MOVE_MULTIPLE = "markMoves",
    -- Horse care (count-only, net-new, perform-only - no mark family exists for it).
    AI_MANAGER_HORSE_CARE_SINGLE = "horseCares",
    AI_MANAGER_HORSE_CARE_MULTIPLE = "horseCares",
    -- Vaccination (money, like purchases: the dose total; perform-only - no mark family).
    AI_MANAGER_VACCINATED_SINGLE = "vaccinations",
    AI_MANAGER_VACCINATED_MULTIPLE = "vaccinations",
    -- Cull (money, like sales: the salvage; perform-only - no mark family).
    AI_MANAGER_CULLED_SINGLE = "culls",
    AI_MANAGER_CULLED_MULTIPLE = "culls",
    -- Treatment (count-only, perform-only - no mark family).
    AI_MANAGER_TREATED_SINGLE = "treatments",
    AI_MANAGER_TREATED_MULTIPLE = "treatments"
}

-- The count-only herdsman summary categories in their FIXED emission order (decision 1b):
-- consolidateDay emits each non-empty bucket as one DAILY_*_SUMMARY with { count, husbandryName },
-- mirroring DAILY_BIRTHS_SUMMARY. Ordered (not pairs) so the daily messages append deterministically.
--
-- The array order IS the player-visible append order, so a new category is APPENDED and the existing
-- ones never move. Every `category` here must also appear as an AGGREGATABLE value and carry a
-- zero-init bucket in queueMessage: an AGGREGATABLE category missing from this list falls off the end
-- of queueMessage's if/elseif chain (which has no else) and the message is LOST silently, in SUMMARY
-- mode only; a missing bucket nil-indexes instead. Two omissions, two different failures.
RLMessageAggregator.HERDSMAN_SUMMARY_CATEGORIES = {
    { category = "castrations",       id = "DAILY_CASTRATIONS_SUMMARY" },
    { category = "namings",           id = "DAILY_NAMINGS_SUMMARY" },
    { category = "inseminations",     id = "DAILY_INSEMINATIONS_SUMMARY" },
    { category = "markSales",         id = "DAILY_MARK_SELL_SUMMARY" },
    { category = "markCastrations",   id = "DAILY_MARK_CASTRATE_SUMMARY" },
    { category = "markInseminations", id = "DAILY_MARK_INSEMINATE_SUMMARY" },
    -- Appended at the END so every already-shipped tuple keeps its deterministic append order.
    { category = "moves",             id = "DAILY_MOVES_SUMMARY" },
    { category = "markMoves",         id = "DAILY_MARK_MOVE_SUMMARY" },
    { category = "horseCares",        id = "DAILY_HORSE_CARE_SUMMARY" },
    { category = "treatments",        id = "DAILY_TREATMENTS_SUMMARY" }
}

-- Membership set derived from the ordered list above, so queueMessage routes the herdsman ids to
-- the shared count-only accumulate branch (kept in sync automatically - one source of truth).
RLMessageAggregator.HERDSMAN_SUMMARY_CATEGORY_SET = {}
for _, entry in ipairs(RLMessageAggregator.HERDSMAN_SUMMARY_CATEGORIES) do
    RLMessageAggregator.HERDSMAN_SUMMARY_CATEGORY_SET[entry.category] = true
end

local Log = RmLogging.getLogger("RLRM")


--- The raw amount a money message adds to its bucket, or 0 with a WARNING when it carries none.
---@param husbandry table the husbandry the message belongs to
---@param id string message id
---@param amount any the amount the producer passed, nil through queueMessage
---@return number value the amount to add
local function moneyValue(husbandry, id, amount)
    if type(amount) == "number" then
        return amount
    end
    Log:warning("RLMessageAggregator: money message %s at %s carries no numeric amount (%s) - adding 0",
        tostring(id), tostring(husbandry:getName()), tostring(amount))
    return 0
end


--- Log one money message's contribution to its day bucket.
---@param id string message id
---@param category string bucket category
---@param value number amount added
---@param bucket table the bucket after the add
---@return nil
local function traceMoney(id, category, value, bucket)
    Log:trace("RLMessageAggregator: queued %s -> %s amount=%.2f (day count %d, day total %.2f)",
        tostring(id), category, value, bucket.count, bucket.totalValue)
end


--- Emit one daily money summary for a non-empty bucket, its total formatted once here.
---@param husbandry table the husbandry the bucket belongs to
---@param husbandryName string the husbandry's display name
---@param id string summary message id
---@param bucket table { count, totalValue }
---@return nil
local function emitMoneySummary(husbandry, husbandryName, id, bucket)
    local moneyStr = g_i18n:formatMoney(bucket.totalValue, 2, true, true)
    husbandry:addRLMessageDirect(id, nil, { tostring(bucket.count), husbandryName, moneyStr })
    Log:debug("RLMessageAggregator: daily summary %s count=%d at %s total=%.2f",
        id, bucket.count, tostring(husbandryName), bucket.totalValue)
end


function RLMessageAggregator.initialize()
    -- Subscribe to day change, defer consolidation to next frame
    -- Timer.createOneshot(0) ensures we run AFTER all day change operations
    g_messageCenter:subscribe(MessageType.DAY_CHANGED, function()
        if g_server ~= nil then
            Timer.createOneshot(0, RLMessageAggregator.consolidateDay)
        end
    end)
end


function RLMessageAggregator.isSummaryMode()
    local setting = RLSettings.SETTINGS.messageSummary
    if setting == nil then
        return false -- Default to individual mode if setting doesn't exist
    end
    return setting.state == 2 -- state 2 = "On" (Summary mode)
end


--- Shared body of queueMessage and queueMoneyMessage; amount is nil on the plain entry point.
---@param husbandry table the husbandry the message belongs to
---@param id string message id
---@param animal table|nil animal identifiers the message names
---@param args table|nil message arguments
---@param date string|nil message date, nil to stamp today
---@param amount number|nil raw amount a money message's argument displays
---@return nil
local function queue(husbandry, id, animal, args, date, amount)
    -- If summary mode disabled, pass through directly
    if not RLMessageAggregator.isSummaryMode() then
        husbandry:addRLMessageDirect(id, animal, args, date)
        return
    end

    local category = RLMessageAggregator.AGGREGATABLE[id]
    if category == nil then
        -- Non-aggregatable message, pass through
        husbandry:addRLMessageDirect(id, animal, args, date)
        return
    end

    -- Use husbandry as key directly (Lua tables can use any value as key)
    local pending = RLMessageAggregator.pending[husbandry]

    -- Initialize pending structure for this husbandry
    if pending == nil then
        pending = {
            husbandry = husbandry,
            births = { count = 0 },
            deaths = { count = 0, reasons = {} },
            sales = { count = 0, totalValue = 0 },
            purchases = { count = 0, totalValue = 0 },
            overcrowding = { count = 0, totalValue = 0 },
            -- Herdsman count-only buckets. MUST be initialized here or the first message of each
            -- category nil-indexes pending.<category>.count below. One entry per
            -- HERDSMAN_SUMMARY_CATEGORIES row.
            castrations = { count = 0 },
            namings = { count = 0 },
            inseminations = { count = 0 },
            markSales = { count = 0 },
            markCastrations = { count = 0 },
            markInseminations = { count = 0 },
            moves = { count = 0 },
            markMoves = { count = 0 },
            horseCares = { count = 0 },
            treatments = { count = 0 },
            -- Herdsman vaccination: a money bucket like purchases, not a count-only one above.
            vaccinations = { count = 0, totalValue = 0 },
            culls = { count = 0, totalValue = 0 }
        }
        RLMessageAggregator.pending[husbandry] = pending
    end

    -- Aggregate based on category
    if category == "births" then
        local count = 1
        if id == "PREGNANCY_MULTIPLE" and args ~= nil and args[1] ~= nil then
            count = tonumber(args[1]) or 1
        end
        pending.births.count = pending.births.count + count

    elseif category == "deaths" then
        pending.deaths.count = pending.deaths.count + 1
        local reason = (args ~= nil and args[1]) or "rl_ui_unknownCauses"
        pending.deaths.reasons[reason] = (pending.deaths.reasons[reason] or 0) + 1

    elseif category == "sales" then
        -- The _MULTIPLE ids carry the count in args[1]; a _SINGLE id is one animal.
        local count = 1
        if id == "SOLD_ANIMALS_MULTIPLE" or id == "AI_MANAGER_SOLD_MULTIPLE" then
            count = (args ~= nil and tonumber(args[1])) or 1
        end
        local value = moneyValue(husbandry, id, amount)

        pending.sales.count = pending.sales.count + count
        pending.sales.totalValue = pending.sales.totalValue + value
        traceMoney(id, category, value, pending.sales)

    elseif category == "overcrowding" then
        -- PREGNANCY_SOLD carries the count in args[1].
        local count = (args ~= nil and tonumber(args[1])) or 1
        local value = moneyValue(husbandry, id, amount)

        pending.overcrowding.count = pending.overcrowding.count + count
        pending.overcrowding.totalValue = pending.overcrowding.totalValue + value
        traceMoney(id, category, value, pending.overcrowding)

    elseif category == "purchases" then
        local count = 1
        if id == "BOUGHT_ANIMALS_MULTIPLE" or id == "AI_MANAGER_BOUGHT_MULTIPLE" then
            count = (args ~= nil and tonumber(args[1])) or 1
        end
        local value = moneyValue(husbandry, id, amount)

        pending.purchases.count = pending.purchases.count + count
        pending.purchases.totalValue = pending.purchases.totalValue + value
        traceMoney(id, category, value, pending.purchases)

    elseif category == "vaccinations" then
        local count = 1
        if id == "AI_MANAGER_VACCINATED_MULTIPLE" then
            count = (args ~= nil and tonumber(args[1])) or 1
        end
        local value = moneyValue(husbandry, id, amount)

        pending.vaccinations.count = pending.vaccinations.count + count
        pending.vaccinations.totalValue = pending.vaccinations.totalValue + value
        traceMoney(id, category, value, pending.vaccinations)

    elseif category == "culls" then
        local count = 1
        if id == "AI_MANAGER_CULLED_MULTIPLE" then
            count = (args ~= nil and tonumber(args[1])) or 1
        end
        local value = moneyValue(husbandry, id, amount)

        pending.culls.count = pending.culls.count + count
        pending.culls.totalValue = pending.culls.totalValue + value
        traceMoney(id, category, value, pending.culls)

    elseif RLMessageAggregator.HERDSMAN_SUMMARY_CATEGORY_SET[category] then
        -- Herdsman count-only categories: the _MULTIPLE ids carry the count in args[1], the _SINGLE
        -- ids carry none (+1). No money, so just accumulate the count. The suffix test below is why
        -- every per-op id MUST end in exactly _SINGLE / _MULTIPLE.
        local count = 1
        if string.sub(id, -9) == "_MULTIPLE" then
            count = (args ~= nil and tonumber(args[1])) or 1
        end
        pending[category].count = pending[category].count + count
        Log:trace("RLMessageAggregator: queued %s -> %s (+%d, day total %d)",
            tostring(id), category, count, pending[category].count)
    end
end


--- Route a message by mode; a money id queued here has no amount, so it adds its count and 0.
---@param husbandry table the husbandry the message belongs to
---@param id string message id
---@param animal table|nil animal identifiers the message names
---@param args table|nil message arguments
---@param date string|nil message date, nil to stamp today
---@return nil
function RLMessageAggregator.queueMessage(husbandry, id, animal, args, date)
    queue(husbandry, id, animal, args, date)
end


--- Route a money message; Summary mode adds the raw amount its money argument displays.
---@param husbandry table the husbandry the message belongs to
---@param id string message id
---@param animal table|nil animal identifiers the message names
---@param args table message arguments, the money argument already formatted
---@param amount number raw amount the money argument displays
---@return nil
function RLMessageAggregator.queueMoneyMessage(husbandry, id, animal, args, amount)
    queue(husbandry, id, animal, args, nil, amount)
end


--- Deaths summary breakdown such as "old age (2), a disease (1)"; no connecting word to translate.
--- @param reasons table count per reason text key
--- @param translate function maps a reason key to its display text; nil falls back to the key
--- @return string breakdown comma-joined parts, in pairs() order
function RLMessageAggregator.formatDeathReasons(reasons, translate)
    local parts = {}
    for reason, count in pairs(reasons) do
        local reasonText = translate(reason) or reason
        table.insert(parts, string.format("%s (%d)", reasonText, count))
        Log:trace("RLMessageAggregator.formatDeathReasons: %s -> '%s' x%d", tostring(reason), reasonText, count)
    end
    return table.concat(parts, ", ")
end


--- Post the day's summaries for every husbandry with queued messages, then clear the buckets.
---@return nil
function RLMessageAggregator.consolidateDay()
    RmSafeUtils.safeCall("RLMessageAggregator.consolidateDay", function()
        for _, pending in pairs(RLMessageAggregator.pending) do
            local husbandry = pending.husbandry

            -- Verify husbandry is still valid
            if husbandry ~= nil and husbandry.addRLMessageDirect ~= nil then
                local husbandryName = husbandry:getName() or "Unknown"

                -- Args order matches translation format: "%s [action] at %s [details]"
                -- Format: [count, husbandryName, ...]
                if pending.births.count > 0 then
                    husbandry:addRLMessageDirect("DAILY_BIRTHS_SUMMARY", nil,
                        { tostring(pending.births.count), husbandryName })
                    Log:debug("RLMessageAggregator: daily summary DAILY_BIRTHS_SUMMARY count=%d at %s",
                        pending.births.count, tostring(husbandryName))
                end

                if pending.deaths.count > 0 then
                    local reasonsStr = RLMessageAggregator.formatDeathReasons(pending.deaths.reasons,
                        function(key) return g_i18n:getText(key) end)

                    husbandry:addRLMessageDirect("DAILY_DEATHS_SUMMARY", nil,
                        { tostring(pending.deaths.count), husbandryName, reasonsStr })
                    Log:debug("RLMessageAggregator: daily summary DAILY_DEATHS_SUMMARY count=%d at %s",
                        pending.deaths.count, tostring(husbandryName))
                end

                if pending.sales.count > 0 then
                    emitMoneySummary(husbandry, husbandryName, "DAILY_SALES_SUMMARY", pending.sales)
                end

                if pending.overcrowding.count > 0 then
                    emitMoneySummary(husbandry, husbandryName, "DAILY_OVERCROWDING_SUMMARY", pending.overcrowding)
                end

                if pending.purchases.count > 0 then
                    emitMoneySummary(husbandry, husbandryName, "DAILY_PURCHASES_SUMMARY", pending.purchases)
                end

                if pending.vaccinations.count > 0 then
                    emitMoneySummary(husbandry, husbandryName, "DAILY_VACCINATIONS_SUMMARY", pending.vaccinations)
                end

                if pending.culls.count > 0 then
                    emitMoneySummary(husbandry, husbandryName, "DAILY_CULLS_SUMMARY", pending.culls)
                end

                -- Herdsman count-only summaries: one DAILY_*_SUMMARY per non-empty bucket, args
                -- { count, husbandryName } (count FIRST, no money), in the fixed category order.
                for _, entry in ipairs(RLMessageAggregator.HERDSMAN_SUMMARY_CATEGORIES) do
                    local bucket = pending[entry.category]
                    if bucket ~= nil and bucket.count > 0 then
                        husbandry:addRLMessageDirect(entry.id, nil,
                            { tostring(bucket.count), husbandryName })
                        Log:debug("RLMessageAggregator: daily summary %s count=%d at %s",
                            entry.id, bucket.count, tostring(husbandryName))
                    end
                end
            end
        end

        -- Clear pending for next day
        RLMessageAggregator.pending = {}
    end)
end


-- Callback for setting changes (optional - mode affects next messages only)
function RLMessageAggregator.onSettingChanged(name, value)
    -- When switching from Summary to Individual mode, flush any pending messages
    -- as individual messages (they won't be consolidated)
    -- Note: 'name' param unused but required by callback signature
    if value == false and next(RLMessageAggregator.pending) ~= nil then
        -- Just clear pending - we can't reconstruct individual messages
        RLMessageAggregator.pending = {}
    end
end
