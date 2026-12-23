--[[
    RLDetailPaneHelper.lua
    Shared rendering logic for the pen column + animal column detail pane. The animal pane below its
    header is one table: RLAnimalPaneRows.tableRows lays it out, renderPane fills the frame's pool rows.

    FS25 GUI XML has no <Include> mechanism, so each frame owns its own copy of the
    identical pen + animal column XML; this helper keeps the Lua rendering in one place.

    Every function takes the `frame` (a TabbedMenuFrameElement) that owns the auto-bound
    element IDs from that XML. Stateless - it reads element references off the frame and
    display data from RLAnimalInfoService.
]]

local Log = RmLogging.getLogger("RLRM")

RLDetailPaneHelper = {}

-- =============================================================================
-- Constants (shared across all frames that use the detail pane)
-- =============================================================================

RLDetailPaneHelper.GENETICS_COLOR_NEUTRAL = { 1.00, 1.00, 1.00, 1 }

--- The colour of a genetics tier (RLConstants.GENETICS_COLOR) in the given colour-blind mode; neutral when unknown.
--- @param colorKey string|nil RLGeneticsFormatter colour key
--- @param colorBlind boolean the colour-blind setting
--- @return table color {r, g, b, a}, shared and read-only
function RLDetailPaneHelper.geneticsColor(colorKey, colorBlind)
    local tier = RLConstants.GENETICS_COLOR[colorKey]
    local color = tier ~= nil and tier[colorBlind == true] or nil
    if color == nil then
        Log:trace("RLDetailPaneHelper.geneticsColor: no colour for key=%s, neutral", tostring(colorKey))
        return RLDetailPaneHelper.GENETICS_COLOR_NEUTRAL
    end
    return color
end

-- Pre-allocated pen box rows per stack
RLDetailPaneHelper.NUM_CONDITION_ROWS = 5
RLDetailPaneHelper.NUM_FOOD_ROWS      = 5

--- Pool rows in each frame's pane table; a longer table shows its first rows and logs a WARNING.
RLDetailPaneHelper.NUM_TABLE_ROWS = 27

-- Layout spike only: fills every pool row with placeholder text and logs its geometry. Never true in a commit.
RLDetailPaneHelper.DEV_FORCE_ALL_ROWS = false

--- The profile a note row's label takes on the pane: its text size and colour.
RLDetailPaneHelper.NOTE_PROFILE = "rlMenu_paneHint"


-- =============================================================================
-- Status bar helper
-- =============================================================================

--- Apply a 0-1 ratio, inverted-bar and disabled state to one status bar element.
--- @param statusBarElement table|nil
--- @param value number|nil ratio in [0..1]
--- @param invertedBar boolean|nil
--- @param disabled boolean|nil
function RLDetailPaneHelper.setStatusBarValue(statusBarElement, value, invertedBar, disabled)
    if statusBarElement == nil then return end
    value = math.max(0, math.min(1, value or 0))

    if statusBarElement.parent ~= nil and statusBarElement.parent.size ~= nil then
        local fullWidth = statusBarElement.parent.size[1] - (statusBarElement.margin and statusBarElement.margin[1] * 2 or 0)
        local minSize = 0
        if statusBarElement.startSize ~= nil then
            minSize = statusBarElement.startSize[1] + statusBarElement.endSize[1]
        end
        statusBarElement:setSize(math.max(minSize, fullWidth * math.min(1, value)), nil)
    end

    if statusBarElement.setDisabled ~= nil then
        statusBarElement:setDisabled(disabled or false)
    end
end


-- =============================================================================
-- Money display
-- =============================================================================

--- Refresh the money box from the current farm balance. Hides the box when
--- the farm is missing or no farm context is available.
--- @param frame table Frame with moneyBox, moneyBoxBg, balanceText elements and farmId field
function RLDetailPaneHelper.updateMoneyDisplay(frame)
    if frame.moneyBox == nil and frame.balanceText == nil then return end

    local balance
    if frame.farmId ~= nil then
        balance = RLAnimalInfoService.getFarmBalance(frame.farmId)
    end

    Log:debug("RLDetailPaneHelper.updateMoneyDisplay: farmId=%s balance=%s",
        tostring(frame.farmId), tostring(balance))

    local visible = balance ~= nil
    if frame.moneyBox ~= nil and frame.moneyBox.setVisible ~= nil then
        frame.moneyBox:setVisible(visible)
    end
    if frame.moneyBoxBg ~= nil and frame.moneyBoxBg.setVisible ~= nil then
        frame.moneyBoxBg:setVisible(visible)
    end

    if not visible then return end

    if frame.balanceText ~= nil then
        frame.balanceText:setText(g_i18n:formatMoney(balance, 0, true, false))
        if balance < 0 and ShopMenu ~= nil and ShopMenu.GUI_PROFILE ~= nil then
            frame.balanceText:applyProfile(ShopMenu.GUI_PROFILE.SHOP_MONEY_NEGATIVE, nil, true)
        elseif ShopMenu ~= nil and ShopMenu.GUI_PROFILE ~= nil then
            frame.balanceText:applyProfile(ShopMenu.GUI_PROFILE.SHOP_MONEY, nil, true)
        end
    end

    if frame.moneyBox ~= nil and frame.moneyBox.invalidateLayout ~= nil then
        frame.moneyBox:invalidateLayout()
        -- Fit the background to the text plus 30px a side
        if frame.moneyBoxBg ~= nil and frame.moneyBox.flowSizes ~= nil then
            frame.moneyBoxBg:setSize(frame.moneyBox.flowSizes[1] + 60 * g_pixelSizeScaledX)
            Log:debug("RLDetailPaneHelper.updateMoneyDisplay: money box background fitted to %.1fpx",
                frame.moneyBoxBg.absSize[1] * 1920)
        else
            Log:trace("RLDetailPaneHelper.updateMoneyDisplay: no money box background or layout sizes to fit")
        end
    else
        Log:trace("RLDetailPaneHelper.updateMoneyDisplay: no money box layout, background left at its size")
    end
end


-- =============================================================================
-- Pen column rendering
-- =============================================================================

--- The pen count line: "current/max", with the young due this month and next (the rest of the current
--- month plus the whole next month) when there are any. The text stays short: the count profile is one
--- line cut at 270px.
--- The number is an upper bound: a dam can die at birth, and the pen can change before the day.
--- @param display table getHusbandryDisplay result
--- @return string text the line to show
--- @return boolean overflow true when more young are due than free places, the line is then drawn in the alert colour
function RLDetailPaneHelper.penCountLine(display)
    local young, free = display.dueYoung, display.freePlaces
    if young == nil or free == nil or young <= 0 then
        return display.countText, false
    end
    local due = string.format(g_i18n:getText("rl_menu_pen_due"), young, free)
    return display.countText .. "  " .. due, young > free
end


--- Write the pen count line on a Text element and colour it: the severity warning colour when more
--- young are due than free places, the element's own colour otherwise.
--- @param element table|nil Text element (penCountText)
--- @param display table getHusbandryDisplay result
function RLDetailPaneHelper.setPenCountText(element, display)
    if element == nil then return end

    local text, overflow = RLDetailPaneHelper.penCountLine(display)
    if element.rlPenBaseColor == nil then
        element.rlPenBaseColor = element.textColor ~= nil and { unpack(element.textColor) } or { 1, 1, 1, 1 }
    end
    local color = element.rlPenBaseColor
    if overflow then
        local _, alert = RLSeverityIcon.resolve("warning", RLSeverityIcon.readColorBlindMode())
        if alert ~= nil then color = alert end
    end
    element:setTextColor(unpack(color))
    element:setText(text)
end


--- Refresh the pen column from a husbandry display object. Hides the pen box
--- when display is nil.
--- @param frame table Frame with penBox, penNameText, penCountText, penIcon, conditionRow/Label/Value/StatusBar, foodRow/Label/Value/StatusBar etc.
--- @param husbandry table|nil The selected husbandry placeable
--- @param farmId number|nil The owning farm ID
function RLDetailPaneHelper.updatePenDisplay(frame, husbandry, farmId)
    if frame.penBox == nil then return end

    local display
    if husbandry ~= nil then
        display = RLAnimalInfoService.getHusbandryDisplay(husbandry, farmId)
    end

    if display == nil then
        frame.penBox:setVisible(false)
        Log:trace("RLDetailPaneHelper.updatePenDisplay: no husbandry, pen hidden")
        return
    end

    Log:debug("RLDetailPaneHelper.updatePenDisplay: husbandry='%s' count=%s",
        display.name, display.countText)
    frame.penBox:setVisible(true)

    if frame.penNameText ~= nil then frame.penNameText:setText(display.name) end
    RLDetailPaneHelper.setPenCountText(frame.penCountText, display)
    if frame.penIcon ~= nil then
        if display.penImageFilename ~= nil then
            frame.penIcon:setImageFilename(display.penImageFilename)
            frame.penIcon:setVisible(true)
        else
            frame.penIcon:setVisible(false)
        end
    end

    -- Conditions: show up to NUM_CONDITION_ROWS, hide unused
    if frame.conditionRow ~= nil then
        for index = 1, RLDetailPaneHelper.NUM_CONDITION_ROWS do
            local row = frame.conditionRow[index]
            local info = display.conditionInfos[index]
            if row ~= nil then row:setVisible(info ~= nil) end
            if info ~= nil and row ~= nil then
                local valueText = info.valueText
                if valueText == nil then
                    valueText = g_i18n:formatVolume(info.value or 0, 0, info.customUnitText)
                end
                if frame.conditionLabel and frame.conditionLabel[index] then
                    frame.conditionLabel[index]:setText(info.title or "")
                end
                if frame.conditionValue and frame.conditionValue[index] then
                    frame.conditionValue[index]:setText(valueText)
                end
                if frame.conditionStatusBar and frame.conditionStatusBar[index] then
                    RLDetailPaneHelper.setStatusBarValue(frame.conditionStatusBar[index], info.ratio, info.invertedBar, info.disabled)
                end
            end
        end
    end

    -- Food rows
    if frame.foodRow ~= nil then
        for index = 1, RLDetailPaneHelper.NUM_FOOD_ROWS do
            local row = frame.foodRow[index]
            local info = display.foodInfos[index]
            if row ~= nil then row:setVisible(info ~= nil) end
            if info ~= nil and row ~= nil then
                local valueText = g_i18n:formatVolume(info.value or 0, 0)
                if frame.foodLabel and frame.foodLabel[index] then
                    frame.foodLabel[index]:setText(info.title or "")
                end
                if frame.foodValue and frame.foodValue[index] then
                    frame.foodValue[index]:setText(valueText)
                end
                if frame.foodStatusBar and frame.foodStatusBar[index] then
                    RLDetailPaneHelper.setStatusBarValue(frame.foodStatusBar[index], info.ratio, info.invertedBar, info.disabled)
                end
            end
        end
    end

    -- Hide food chrome when this husbandry has no food mixes
    local hasFood = #display.foodInfos > 0
    if frame.foodRowTotal ~= nil then frame.foodRowTotal:setVisible(hasFood) end
    if frame.penFoodHeader ~= nil then frame.penFoodHeader:setVisible(hasFood) end

    if hasFood then
        -- Low-feed alert is driven by real DAYS of feed remaining, not months:
        -- a "month" is daysPerPeriod real days, so a month-count threshold fired
        -- far too early at 3/5+ days-per-period. Days are daysPerPeriod-stable.
        -- danger < DANGER_DAYS; warning < WARNING_DAYS; else normal.
        local days = display.foodDaysRemaining
        local alertState = "normal"
        if days ~= nil then
            if days < RLPenFeedForecast.DANGER_DAYS then
                alertState = "danger"
            elseif days < RLPenFeedForecast.WARNING_DAYS then
                alertState = "warning"
            end
        end
        local isAlert = alertState ~= "normal"
        -- Danger reads in the warning colour and warning in the notice colour, both for the colour-blind setting.
        local alertColor = nil
        if isAlert then
            local level = alertState == "danger" and "warning" or "notice"
            local _, color = RLSeverityIcon.resolve(level, RLSeverityIcon.readColorBlindMode())
            alertColor = color
        end

        if frame.foodRowTotalValue ~= nil then
            -- The base profile first, so a recovered pen loses the alert colour. The profile sets no textBold and a
            -- profile load keeps the current one, so bold is set both ways. setText below writes last.
            if frame.foodRowTotalValue.applyProfile ~= nil and days ~= nil then
                frame.foodRowTotalValue:applyProfile("fs25_animalRequirementsValue")
                frame.foodRowTotalValue.textBold = alertColor ~= nil
                if alertColor ~= nil then
                    frame.foodRowTotalValue:setTextColor(unpack(alertColor))
                end
                Log:trace("RLDetailPaneHelper.updatePenDisplay: total text state=%s coloured=%s", alertState,
                    tostring(alertColor ~= nil))
            end

            local baseText = g_i18n:formatVolume(display.foodTotalValue, 0)
            local suffix = nil
            if isAlert then
                -- In the alert band show a simple day-bound so the text agrees
                -- with the colour: danger "<1d", warning "<2d". (A months label
                -- would read misleadingly here, e.g. "<1m" with several real days
                -- left at 5 days-per-period.)
                suffix = (alertState == "danger") and " ( <1d )" or " ( <2d )"
                Log:trace("RLDetailPaneHelper.updatePenDisplay: days=%.2f state=%s -> label='%s'",
                    days, alertState, suffix)
            elseif display.foodMonthsRemaining ~= nil then
                local m = display.foodMonthsRemaining
                -- Range expresses forecast uncertainty: the sim proved `m` full
                -- months survive and busts mid-(m+1), so [m, m+1] is the honest
                -- bracket. m=0 collapses to "<1m"; the cap collapses to "12+m".
                if m >= RLPenFeedForecast.MAX_MONTHS then
                    suffix = " ( ~12+m )"
                elseif m <= 0 then
                    suffix = " ( <1m )"
                else
                    suffix = string.format(" ( ~%d-%dm )", m, m + 1)
                end
                Log:trace("RLDetailPaneHelper.updatePenDisplay: months=%d -> label='%s'",
                    m, suffix)
            end
            frame.foodRowTotalValue:setText(baseText .. (suffix or ""))
        end
        if frame.foodRowTotalStatusBar ~= nil then
            -- The base profile FIRST (it resets the size and the normal-state colour the tint writes in place), then
            -- setStatusBarValue so the proportional width wins.
            if frame.foodRowTotalStatusBar.applyProfile ~= nil and days ~= nil then
                frame.foodRowTotalStatusBar:applyProfile("fs25_animalSmallStatusBar")
                if alertColor ~= nil and frame.foodRowTotalStatusBar.setImageColor ~= nil then
                    frame.foodRowTotalStatusBar:setImageColor(GuiOverlay.STATE_NORMAL, unpack(alertColor))
                end
                Log:trace("RLDetailPaneHelper.updatePenDisplay: days=%s state=%s -> bar coloured=%s",
                    tostring(days), alertState, tostring(alertColor ~= nil))
            end
            RLDetailPaneHelper.setStatusBarValue(frame.foodRowTotalStatusBar, display.foodTotalRatio, false)
        end
        if frame.foodHeader ~= nil then
            frame.foodHeader:setText(string.format("%s (%s)",
                g_i18n:getText("ui_silos_totalCapacity"),
                g_i18n:getText("animals_foodMixEffectiveness")))
        end
    end

    if frame.penRequirementsLayout ~= nil and frame.penRequirementsLayout.invalidateLayout ~= nil then
        frame.penRequirementsLayout:invalidateLayout()
    end
end


-- =============================================================================
-- Animal column rendering
-- =============================================================================

--- The text of one value part: { text } | { key } | { key, limit } | { key, arg }.
--- @param part table
--- @return string text
local function renderPart(part)
    if part.key == nil then return part.text or "" end
    local text = g_i18n:getText(part.key)
    if part.arg ~= nil then return string.format(text, part.arg) end
    if part.limit ~= nil then return string.format("%s (< %s)", text, part.limit) end
    return text
end


--- The value text of one pane row descriptor (RLAnimalPaneRows), with its "(+N)" suffix.
--- @param row table row descriptor
--- @return string text
function RLDetailPaneHelper.renderRowValue(row)
    local text
    if row.money ~= nil then
        text = g_i18n:formatMoney(row.money, 0, true, true)
    elseif row.valueText ~= nil then
        text = row.valueText
    elseif row.valueKey ~= nil then
        text = g_i18n:getText(row.valueKey)
    elseif row.valueParts ~= nil then
        local parts = {}
        for i, part in ipairs(row.valueParts) do parts[i] = renderPart(part) end
        text = table.concat(parts, row.join or " - ")
    else
        text = ""
    end
    if row.moreCount ~= nil and row.moreCount > 0 then
        text = string.format(g_i18n:getText("rl_ui_pane_moreRows"), text, row.moreCount)
    end
    return text
end


--- Restore a label's own size, bold, upper case, colour and width limit, then apply a note profile when named.
--- @param label table a text element
--- @param profileName string|nil the note profile, nil for an ordinary row
function RLDetailPaneHelper.applyNoteStyle(label, profileName)
    if label.rlBaseTextMaxWidth == nil then
        label.rlBaseTextMaxWidth = label.textMaxWidth or false
        label.rlBaseTextColor = label.textColor ~= nil and { unpack(label.textColor) } or false
        label.rlBaseTextSize = label.textSize
        label.rlBaseDefaultTextSize = label.defaultTextSize
        label.rlBaseTextBold = label.textBold == true
        label.rlBaseTextUpperCase = label.textUpperCase == true
    end
    label.textMaxWidth = label.rlBaseTextMaxWidth or nil
    -- setText resets the size to defaultTextSize, which a profile apply overwrites, so both go back.
    label.textSize = label.rlBaseTextSize
    label.defaultTextSize = label.rlBaseDefaultTextSize
    label.textBold = label.rlBaseTextBold
    label.textUpperCase = label.rlBaseTextUpperCase
    if label.rlBaseTextColor and label.setTextColor ~= nil then label:setTextColor(unpack(label.rlBaseTextColor)) end
    if profileName ~= nil and label.applyProfile ~= nil then
        label:applyProfile(profileName, true)
        Log:trace("RLDetailPaneHelper.applyNoteStyle: %s applied, text size %.1fpx", profileName,
            (label.textSize or 0) * 1080)
    end
end


--- Style a label before its setText (truncation runs there): a wide label spans to `spanTo` in its colour.
--- @param label table the label text element
--- @param spanTo table|nil the value text element a wide label spans to
--- @param wide boolean whether the row's label spans the value column
--- @param color table|nil the wide label's colour
--- @param noteProfile string|nil the note profile of a note row
local function applyLabelStyle(label, spanTo, wide, color, noteProfile)
    RLDetailPaneHelper.applyNoteStyle(label, noteProfile)
    if wide and spanTo ~= nil then
        label.textMaxWidth = spanTo.absPosition[1] - label.absPosition[1] + (spanTo.textMaxWidth or spanTo.absSize[1])
        Log:trace("RLDetailPaneHelper.applyLabelStyle: wide label to %.1fpx", label.textMaxWidth * 1920)
    end
    if wide and noteProfile == nil and color ~= nil and label.setTextColor ~= nil then
        label:setTextColor(unpack(color))
    end
end


--- The label text of one pane row descriptor (RLAnimalPaneRows): its label, else its label key's text.
--- @param row table row descriptor
--- @return string text
function RLDetailPaneHelper.renderRowLabel(row)
    return row.label or g_i18n:getText(row.labelKey)
end


--- The overall genetics text of a pane header: "<score> - <tier>".
--- @param genetics table the pane header's genetics { numericValue, valueKey, colorKey }
--- @return string text
function RLDetailPaneHelper.renderGeneticsText(genetics)
    return string.format("%d - %s", genetics.numericValue, g_i18n:getText(genetics.valueKey))
end


--- The value colour of one pane row: its genetics tier colour, else its severity level's colour, else neutral white.
--- @param row table row descriptor
--- @param colorBlind boolean the colour-blind setting
--- @return table color { r, g, b, a }
function RLDetailPaneHelper.rowValueColor(row, colorBlind)
    if row.geneticsColorKey ~= nil then
        return RLDetailPaneHelper.geneticsColor(row.geneticsColorKey, colorBlind)
    end
    if row.colorKey ~= nil then
        local _, severityColor = RLSeverityIcon.resolve(row.colorKey, colorBlind)
        if severityColor ~= nil then return severityColor end
        Log:trace("RLDetailPaneHelper.rowValueColor: level %s has no colour, neutral", tostring(row.colorKey))
    end
    return RLDetailPaneHelper.GENETICS_COLOR_NEUTRAL
end


--- Fill one half of a pool row. Every draw sets each element's visibility, text and colour.
--- @param header table the half's header text
--- @param label table the half's label text
--- @param value table the half's value text
--- @param kind string the table row kind: "header", "row", "note" or "blank"
--- @param side any the half's header key or note cell (header) or cell (row, note); nil leaves the half empty
--- @param colorBlind boolean the colour-blind setting
--- @param spanTo table|nil the value text a wide label spans to; nil is the half's own value
local function fillHalf(header, label, value, kind, side, colorBlind, spanTo)
    local isNote = kind == "note" and side ~= nil
    local cell = (kind == "row" or isNote) and side or nil
    local wide = cell ~= nil and (cell.wideLabel == true or isNote)
    local headerNote = kind == "header" and type(side) == "table"
    RLDetailPaneHelper.applyNoteStyle(header, headerNote and RLDetailPaneHelper.NOTE_PROFILE or nil)
    if headerNote then
        header.textMaxWidth = value.absPosition[1] - header.absPosition[1] + (value.textMaxWidth or value.absSize[1])
        Log:trace("RLDetailPaneHelper.fillHalf: monitor note in the header slot, to %.1fpx",
            header.textMaxWidth * 1920)
    end
    header:setVisible(kind == "header" and side ~= nil)
    local headerText = ""
    if headerNote then
        headerText = RLDetailPaneHelper.renderRowLabel(side)
    elseif kind == "header" and side ~= nil then
        headerText = g_i18n:getText(side)
    end
    header:setText(headerText)

    local labelColor, valueColor = nil, RLDetailPaneHelper.GENETICS_COLOR_NEUTRAL
    if wide then
        local _, severityColor = RLSeverityIcon.resolve(cell.labelColorKey, colorBlind)
        labelColor = severityColor or RLDetailPaneHelper.GENETICS_COLOR_NEUTRAL
    elseif cell ~= nil then
        valueColor = RLDetailPaneHelper.rowValueColor(cell, colorBlind)
    end
    Log:trace("RLDetailPaneHelper.fillHalf: %s cell wide=%s note=%s genetics=%s level=%s", kind, tostring(wide),
        tostring(isNote), tostring(cell ~= nil and cell.geneticsColorKey),
        tostring(cell ~= nil and (cell.labelColorKey or cell.colorKey)))
    applyLabelStyle(label, spanTo or value, wide, labelColor, isNote and RLDetailPaneHelper.NOTE_PROFILE or nil)
    if cell ~= nil and cell.geneticsColorKey ~= nil and label.setTextColor ~= nil then
        label:setTextColor(unpack(valueColor))
    end
    label:setVisible(cell ~= nil)
    label:setText(cell ~= nil and RLDetailPaneHelper.renderRowLabel(cell) or "")

    value:setVisible(cell ~= nil and not wide)
    value:setText(cell ~= nil and not wide and RLDetailPaneHelper.renderRowValue(cell) or "")
    if value.setTextColor ~= nil then value:setTextColor(unpack(valueColor)) end
end


--- Render the pane: the header, then the table rows into the frame's pool, top to bottom.
--- @param frame table Frame owning the pane element ids
--- @param pane table from RLAnimalPaneRows.build
--- @param animal table|nil the drawn animal, named by the overflow WARNING
function RLDetailPaneHelper.renderPane(frame, pane, animal)
    local colorBlind = RLSeverityIcon.readColorBlindMode()

    local subtitle = {}
    for i, part in ipairs(pane.header.subtitle) do subtitle[i] = renderPart(part) end
    local genetics = pane.header.genetics
    local subtitleText = table.concat(subtitle, ", ")
    if genetics ~= nil and subtitleText ~= "" then subtitleText = subtitleText .. "," end
    if frame.paneSubtitleText ~= nil then
        frame.paneSubtitleText:setText(subtitleText)
        frame.paneSubtitleText:setVisible(subtitleText ~= "")
    end
    if frame.paneGeneticsText ~= nil then
        frame.paneGeneticsText:setVisible(genetics ~= nil)
        local geneticsText, color = "", RLDetailPaneHelper.GENETICS_COLOR_NEUTRAL
        if genetics ~= nil then
            geneticsText = RLDetailPaneHelper.renderGeneticsText(genetics)
            color = RLDetailPaneHelper.geneticsColor(genetics.colorKey, colorBlind)
        end
        frame.paneGeneticsText:setText(geneticsText)
        if frame.paneGeneticsText.setTextColor ~= nil then frame.paneGeneticsText:setTextColor(unpack(color)) end
    end
    if frame.paneSubtitleRow ~= nil and frame.paneSubtitleRow.invalidateLayout ~= nil then
        frame.paneSubtitleRow:invalidateLayout()
    end

    local rows = RLAnimalPaneRows.tableRows(pane)
    local poolSize = RLDetailPaneHelper.NUM_TABLE_ROWS
    if #rows > poolSize then
        Log:warning("RLDetailPaneHelper.renderPane: farmId=%s uniqueId=%s has %d table rows, the pool holds %d;"
            .. " the rest are not shown", tostring(animal and animal.farmId), tostring(animal and animal.uniqueId),
            #rows, poolSize)
    end
    local counts = { header = 0, row = 0, blank = 0, note = 0 }
    for index = 1, poolSize do
        local row = rows[index]
        frame.paneRow[index]:setVisible(row ~= nil)
        local kind = row ~= nil and row.kind or "blank"
        if row ~= nil then counts[kind] = counts[kind] + 1 end
        if kind == "header" and type(row.right) == "table" then counts.note = counts.note + 1 end
        -- A note's left label spans both halves, to the right value's end.
        local spanTo = kind == "note" and frame.paneRightValue[index] or nil
        fillHalf(frame.paneLeftHeader[index], frame.paneLeftLabel[index], frame.paneLeftValue[index], kind,
            row ~= nil and row.left or nil, colorBlind, spanTo)
        fillHalf(frame.paneRightHeader[index], frame.paneRightLabel[index], frame.paneRightValue[index], kind,
            row ~= nil and row.right or nil, colorBlind)
        Log:trace("RLDetailPaneHelper.renderPane: pool row %d %s", index, row ~= nil and kind or "hidden")
    end
    if frame.animalScrollLayout ~= nil and frame.animalScrollLayout.invalidateLayout ~= nil then
        frame.animalScrollLayout:invalidateLayout()
    end

    Log:debug("RLDetailPaneHelper.renderPane: uniqueId=%s table=%d pool=%d headers=%d rows=%d blanks=%d notes=%d",
        tostring(animal and animal.uniqueId), #rows, poolSize, counts.header, counts.row, counts.blank, counts.note)
end


--- Refresh the animal column from a cluster/animal. Hides the animal box
--- when no animal is supplied.
--- @param frame table Frame with animalBox, animalDetailTypeImage, animalDetailTypeNameText and the pane pool
--- @param animal table|nil The animal cluster to display
--- @param husbandry table|nil The selected husbandry (for getAnimalDisplay context)
--- @param opts table|nil { isDealer = true } from the Buy tab: the value block adds the asking price
function RLDetailPaneHelper.updateAnimalDisplay(frame, animal, husbandry, opts)
    if frame.animalBox == nil then return end

    local display
    if animal ~= nil then
        display = RLAnimalInfoService.getAnimalDisplay(animal, husbandry, opts)
    end

    if display == nil then
        frame.animalBox:setVisible(false)
        Log:trace("RLDetailPaneHelper.updateAnimalDisplay: no animal, animal box hidden")
        return
    end

    Log:debug("RLDetailPaneHelper.updateAnimalDisplay: farmId=%s uniqueId=%s",
        tostring(animal.farmId), tostring(animal.uniqueId))
    frame.animalBox:setVisible(true)

    if frame.animalDetailTypeNameText ~= nil then
        frame.animalDetailTypeNameText:setText(display.typeName)
    end
    if frame.animalDetailTypeImage ~= nil then
        if display.animalImageFilename ~= nil then
            frame.animalDetailTypeImage:setImageFilename(display.animalImageFilename)
            frame.animalDetailTypeImage:setVisible(true)
        else
            frame.animalDetailTypeImage:setVisible(false)
        end
    end

    RLDetailPaneHelper.renderPane(frame, display.pane, animal)

    if RLDetailPaneHelper.DEV_FORCE_ALL_ROWS then
        RLDetailPaneHelper._devFillAllPaneSlots(frame)
    end
end


--- Layout spike: fill every pool row (header, label/value and wide cells in turn) with long text and log its geometry.
--- @param frame table Frame owning the pane element ids
function RLDetailPaneHelper._devFillAllPaneSlots(frame)
    if frame.paneRow == nil then
        Log:debug("PANE_GEOMETRY: no paneRow pool on this frame")
        return
    end
    local kinds = { "header", "row", "row", "wide", "blank", "row" }
    for index = 1, RLDetailPaneHelper.NUM_TABLE_ROWS do
        local kind = kinds[(index - 1) % #kinds + 1]
        local row = frame.paneRow[index]
        if row ~= nil then row:setVisible(true) end
        for _, side in ipairs({ "Left", "Right" }) do
            local header = frame["pane" .. side .. "Header"][index]
            local label = frame["pane" .. side .. "Label"][index]
            local value = frame["pane" .. side .. "Value"][index]
            header:setVisible(kind == "header")
            header:setText(side == "Left" and "Production stock value" or "Pedigree")
            label:setVisible(kind == "row" or kind == "wide")
            value:setVisible(kind == "row")
            if kind == "wide" then
                applyLabelStyle(label, value, true, RLDetailPaneHelper.GENETICS_COLOR_NEUTRAL)
                label:setText(side == "Left" and "Sick - cannot be sold" or "Father (UK 123456 789012)")
            else
                applyLabelStyle(label, value, false, nil)
                label:setText(side == "Left" and "Production value" or "Bovine respiratory disease")
            end
            value:setText(side == "Left" and "Too unhealthy (< 75 %)" or "Treatment paused (+2)")
        end
    end
    if frame.animalScrollLayout ~= nil and frame.animalScrollLayout.invalidateLayout ~= nil then
        frame.animalScrollLayout:invalidateLayout()
    end

    local function logGeometry(name, element)
        if element == nil then
            Log:debug("PANE_GEOMETRY %s: missing", name)
            return
        end
        local width = ""
        if element.textSize ~= nil and element.getText ~= nil then
            setTextBold(element.textBold or false)
            width = string.format(" textWidth=%.1fpx textMaxWidth=%s", getTextWidth(element.textSize,
                element:getText()) * 1920, element.textMaxWidth ~= nil
                and string.format("%.1fpx", element.textMaxWidth * 1920) or "nil")
        end
        Log:debug("PANE_GEOMETRY %s: visible=%s size=(%.1fpx,%.1fpx) absSize=(%.1fpx,%.1fpx) absPos=(%.1fpx,%.1fpx)%s",
            name, tostring(element:getIsVisible()), element.size[1] * 1920, element.size[2] * 1080,
            element.absSize[1] * 1920, element.absSize[2] * 1080, element.absPosition[1] * 1920,
            element.absPosition[2] * 1080, width)
    end

    logGeometry("animalScrollLayout", frame.animalScrollLayout)
    logGeometry("animalDetailTypeNameText", frame.animalDetailTypeNameText)
    for index = 1, RLDetailPaneHelper.NUM_TABLE_ROWS do
        logGeometry("paneRow[" .. index .. "]", frame.paneRow[index])
        for _, side in ipairs({ "Left", "Right" }) do
            for _, part in ipairs({ "Header", "Label", "Value" }) do
                local list = frame["pane" .. side .. part]
                logGeometry("pane" .. side .. part .. "[" .. index .. "]", list ~= nil and list[index] or nil)
            end
        end
    end
end


-- =============================================================================
-- Clear helpers
-- =============================================================================

--- Hide the pen and animal boxes. Header + money stay visible.
--- @param frame table Frame with penBox and animalBox elements
function RLDetailPaneHelper.clearDetail(frame)
    Log:trace("RLDetailPaneHelper.clearDetail")
    if frame.penBox ~= nil then frame.penBox:setVisible(false) end
    RLDetailPaneHelper.clearAnimalDetail(frame)
end

--- Hide just the animal box.
--- @param frame table Frame with animalBox element
function RLDetailPaneHelper.clearAnimalDetail(frame)
    Log:trace("RLDetailPaneHelper.clearAnimalDetail")
    if frame.animalBox ~= nil then frame.animalBox:setVisible(false) end
end
