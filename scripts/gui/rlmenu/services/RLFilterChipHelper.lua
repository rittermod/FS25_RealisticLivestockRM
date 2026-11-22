-- Compositor for the filter chip state shown in the five RL Menu tabs
-- (Info / Buy / Sell / Move / Transfer). Resolves the combined Quick filter + saved
-- filter render branch into a flat result struct so each frame's
-- updateFilterChip wrapper duplicates no branch logic. composeChipState is pure;
-- setInvalidColour writes one element's colour and is the one home of the invalid orange.

local Log = RmLogging.getLogger("RLRM")

RLFilterChipHelper = {}

--- The orange of an invalid filter, on the chip and on the Filters banner.
RLFilterChipHelper.INVALID_COLOUR = { 0.8, 0.4, 0, 1 }

--- Paint a text element orange while invalid, else in its own colour.
---@param element table text element
---@param invalid boolean|nil
function RLFilterChipHelper.setInvalidColour(element, invalid)
    if element.rlOwnTextColour == nil then
        local c = element.textColor
        element.rlOwnTextColour = { c[1], c[2], c[3], c[4] }
    end
    local colour = element.rlOwnTextColour
    if invalid then colour = RLFilterChipHelper.INVALID_COLOUR end
    -- Colour only: applyProfile would discard the element's inline position.
    element:setTextColor(colour[1], colour[2], colour[3], colour[4])
    Log:trace("RLFilterChipHelper.setInvalidColour: element=%s invalid=%s", tostring(element.id), tostring(invalid == true))
end

--- Compose the chip render state from the per-frame Quick filter table
--- and the saved filter currently bound to the frame.
---
--- Branch table:
---   neither active -> { visible = false }
---   saved invalid  -> { visible = true, textKey = "rl_menu_filter_chip_invalid", invalid = true,
---                       savedName }, with or without a Quick filter
---   quick only     -> { visible = true, textKey = "rl_menu_filter_chip_quick" }
---   saved only     -> { visible = true, textKey = "rl_menu_filter_chip_active",
---                       savedName = <name or unnamed fallback> }
---   both active    -> { visible = true, textKey = "rl_menu_filter_chip_quick_plus_saved",
---                       savedName = <name or unnamed fallback> }
---
--- An empty-string saved name resolves to the unnamed fallback, not just a nil one, so it can
--- no longer render as "Filter: " with a trailing space.
---
--- No logging in this function; callers log the chosen branch at their own prefix.
---
---@param filters table|nil per-frame Quick filter table (self.filters)
---@param activeFilter table|nil saved filter record (self.activeFilter)
---@return table state { visible:boolean, textKey:string|nil, savedName:string|nil, invalid:boolean|nil }
function RLFilterChipHelper.composeChipState(filters, activeFilter)
    local quickActive = filters ~= nil and next(filters) ~= nil
    local savedActive = activeFilter ~= nil

    if not quickActive and not savedActive then
        return { visible = false }
    end

    local savedName = nil
    if savedActive then
        savedName = activeFilter.name
        if savedName == nil or savedName == "" then
            savedName = g_i18n:getText("rl_menu_filter_chip_unnamed")
        end
    end

    if savedActive and RLFilterEvaluator.hasUnreadable(activeFilter) then
        return { visible = true, textKey = "rl_menu_filter_chip_invalid", savedName = savedName, invalid = true }
    end

    if quickActive and not savedActive then
        return { visible = true, textKey = "rl_menu_filter_chip_quick" }
    elseif not quickActive and savedActive then
        return { visible = true, textKey = "rl_menu_filter_chip_active", savedName = savedName }
    else
        return { visible = true, textKey = "rl_menu_filter_chip_quick_plus_saved", savedName = savedName }
    end
end
