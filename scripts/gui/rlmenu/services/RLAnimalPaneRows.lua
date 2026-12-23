--[[
    RLAnimalPaneRows.lua
    The animal details pane's rows as plain descriptors, built from the facts RLAnimalInfoService.getPaneFacts
    gathers, and laid out by tableRows as one two-column table in paired bands.

    Pure: no g_*, no g_i18n, no GUI. Every text that needs translating arrives in the facts as plain text or
    leaves as an l10n key; RLDetailPaneHelper resolves keys and formats money.

    A cell (row descriptor): { labelKey | label, valueKey | valueText | money | valueParts, join, moreCount,
    colorKey }. colorKey is a severity level ("notice" / "warning"); a type row's levelRule and levelValue decide
    it. isOutput marks the output row, isTypeRow a row the animal's type module added.
    wideLabel: the label spans its half, the value hidden; labelColorKey colours it (a severity level).
    geneticsColorKey: label and value in the tier colour.
    A value part: { text } | { key } | { key, limit } ("<text> (< limit)") | { key, arg } (the key formatted with arg);
    parts join with `join`, default " - ".
    A table row: { kind = "header", left, right } (header keys; a side may instead hold the monitor note cell, drawn
    in the header slot) | { kind = "row", left, right } (cells) |
    { kind = "blank" } | { kind = "note", left } (one label across both halves); a nil side is empty.
]]

RLAnimalPaneRows = {}

local Log = RmLogging.getLogger("RLRM")

--- Blank table rows between two bands.
RLAnimalPaneRows.BAND_GAP_ROWS = 1

--- The value of a monitor-gated row on an unmonitored animal, distinct from the "-" of an empty cell.
RLAnimalPaneRows.UNMONITORED = "?"

--- The label key of the monitor note, shown while a row reads UNMONITORED; tableRows and pageRows place it.
RLAnimalPaneRows.MONITOR_NOTE_KEY = "rl_ui_pane_monitorHint"

--- The Per day lines, in display order: the animal's input or output table, its fill type key, the label key.
RLAnimalPaneRows.PER_DAY_LINES = {
    { source = "input", fillType = "food", labelKey = "rl_ui_input_food" },
    { source = "input", fillType = "water", labelKey = "rl_ui_input_water" },
    { source = "input", fillType = "straw", labelKey = "rl_ui_input_straw" },
    { source = "output", fillType = "manure", labelKey = "rl_ui_output_manure" },
    { source = "output", fillType = "liquidManure", labelKey = "rl_ui_output_liquidManure" },
}

--- The value block's part lines, in order: getValues cell name -> label key.
RLAnimalPaneRows.VALUE_LINES = {
    { cell = "meat", labelKey = "rl_ui_pane_meatValue" },
    { cell = "breeding", labelKey = "rl_ui_pane_breedingValue" },
    { cell = "production", labelKey = "rl_ui_pane_productionValue" },
}

--- A disease status label key -> the pane's level; a label not listed is uncoloured. READ-ONLY by contract.
RLAnimalPaneRows.DISEASE_STATUS_LEVELS = {
    rl_ui_notTreated = "warning",
    rl_ui_treatmentPaused = "notice",
    rl_ui_carrier = "notice",
    rl_ui_pane_vaccineDue = "notice",
}

--- Disease status label keys that need no action; the Disease row reads OK when every entry has one. READ-ONLY.
RLAnimalPaneRows.NO_ACTION_STATUS_KEYS = {
    rl_ui_vaccinated = true,
    rl_ui_immune = true,
}

--- The breeding block reasons the Breeding row shows in the notice colour. READ-ONLY by contract.
RLAnimalPaneRows.BREEDING_NOTICE_KEYS = {
    rl_ui_noMaleAnimal = true,
    rl_ui_unhealthy = true,
    rl_ui_valueReason_INFERTILE = true,
    rl_ui_valueReason_PAST_BREEDING_AGE = true,
}

--- The ESC Animals page rows ahead of the type rows, in order; "production" is Lactating, else the output row.
RLAnimalPaneRows.PAGE_ROWS = {
    { column = "condition", labelKey = "ui_age" },
    { column = "condition", labelKey = "rl_ui_pane_health" },
    { column = "condition", labelKey = "rl_ui_weight" },
    { column = "condition", labelKey = "rl_ui_pane_disease" },
    { column = "production", labelKey = "rl_ui_pane_breeding" },
    { column = "production", production = true },
    { column = "condition", labelKey = "rl_ui_pane_offspring" },
}


--- The level of a value under a named rule of RLConstants.PANE_LEVEL_THRESHOLDS.
--- @param rule string|nil the rule name; nil or unknown reads no level
--- @param value number|nil the value the rule compares; a non-number reads no level
--- @return string|nil level "warning", "notice" or nil
function RLAnimalPaneRows.levelFor(rule, value)
    local threshold = rule ~= nil and RLConstants.PANE_LEVEL_THRESHOLDS[rule] or nil
    if threshold == nil or type(value) ~= "number" then
        Log:trace("RLAnimalPaneRows.levelFor: rule=%s value=%s -> no level", tostring(rule), tostring(value))
        return nil
    end
    if threshold.warningBelow ~= nil and value < threshold.warningBelow then
        Log:trace("RLAnimalPaneRows.levelFor: %s %s below %s -> warning", rule, tostring(value),
            tostring(threshold.warningBelow))
        return "warning"
    end
    if threshold.noticeBelow ~= nil and value < threshold.noticeBelow then
        Log:trace("RLAnimalPaneRows.levelFor: %s %s below %s -> notice", rule, tostring(value),
            tostring(threshold.noticeBelow))
        return "notice"
    end
    if threshold.noticeFrom ~= nil and value >= threshold.noticeFrom then
        Log:trace("RLAnimalPaneRows.levelFor: %s %s at or above %s -> notice", rule, tostring(value),
            tostring(threshold.noticeFrom))
        return "notice"
    end
    Log:trace("RLAnimalPaneRows.levelFor: %s %s -> no level", rule, tostring(value))
    return nil
end


--- The pane's level for a disease status label key.
--- @param statusKey string|nil the label key
--- @return string|nil level "warning", "notice" or nil
local function diseaseLevel(statusKey)
    local level = statusKey ~= nil and RLAnimalPaneRows.DISEASE_STATUS_LEVELS[statusKey] or nil
    Log:trace("RLAnimalPaneRows: disease status %s -> level %s", tostring(statusKey), tostring(level))
    return level
end


--- The Condition column's Disease row: None, OK when no entry needs action, else the first entry that does.
--- @param diseaseRows table the pane's disease entries, in the Diseases dialog's order
--- @return table row the Disease row descriptor
local function diseaseRow(diseaseRows)
    if #diseaseRows == 0 then
        Log:trace("RLAnimalPaneRows: Disease None")
        return { labelKey = "rl_ui_pane_disease", valueKey = "rl_ui_none" }
    end
    local needing = {}
    for _, entry in ipairs(diseaseRows) do
        if not RLAnimalPaneRows.NO_ACTION_STATUS_KEYS[entry.statusKey] then
            needing[#needing + 1] = entry
        end
    end
    if #needing == 0 then
        Log:trace("RLAnimalPaneRows: Disease OK (%d entries need no action)", #diseaseRows)
        return { labelKey = "rl_ui_pane_disease", valueKey = "rl_ui_pane_diseaseOk" }
    end
    local first = needing[1]
    Log:trace("RLAnimalPaneRows: Disease %s (+%d of %d entries need action)", tostring(first.statusKey),
        #needing - 1, #diseaseRows)
    return { labelKey = "rl_ui_pane_disease", valueKey = first.statusKey, moreCount = #needing - 1,
        colorKey = diseaseLevel(first.statusKey) }
end


--- Append a row to a column.
--- @param rows table the column's row descriptors, appended
--- @param row table the row descriptor
--- @param column string the column name, for the log line
local function addRow(rows, row, column)
    rows[#rows + 1] = row
    Log:trace("RLAnimalPaneRows: %s row %d %s", column, #rows, tostring(row.labelKey or row.label))
end


--- A monitor-gated row: its value, or "?" on an unmonitored animal.
--- @param labelKey string the row's label key
--- @param monitored boolean whether the gated value shows
--- @param row table the row descriptor carrying the value
--- @return table row the descriptor to add
local function gatedRow(labelKey, monitored, row)
    if monitored then
        row.labelKey = labelKey
        return row
    end
    Log:trace("RLAnimalPaneRows: %s unmonitored, value %s", labelKey, RLAnimalPaneRows.UNMONITORED)
    return { labelKey = labelKey, valueText = RLAnimalPaneRows.UNMONITORED }
end


--- The header: the name line, an empty subtitle and the overall genetics.
--- @param facts table from RLAnimalInfoService.getPaneFacts
--- @return table header { name, subtitle, genetics|nil }
local function buildHeader(facts)
    local subtitle = {}

    local genetics = nil
    if facts.geneticsOverall ~= nil then
        genetics = { numericValue = facts.geneticsOverall.numericValue, valueKey = facts.geneticsOverall.valueKey,
            colorKey = facts.geneticsOverall.colorKey }
    end
    return { name = facts.name, subtitle = subtitle, genetics = genetics }
end


--- The Condition column: Health, Age, Weight, Disease, Offspring, then the type's rows.
--- @param facts table from RLAnimalInfoService.getPaneFacts
--- @return table rows the column's row descriptors
local function buildCondition(facts)
    local rows = {}
    addRow(rows, gatedRow("rl_ui_pane_health", facts.monitored, { valueText = facts.healthText,
        colorKey = RLAnimalPaneRows.levelFor("health", facts.healthPercent) }), "condition")

    local ageLevel = nil
    if type(facts.ageMonths) == "number" and type(facts.oldAgeOnsetMonths) == "number"
        and facts.ageMonths >= facts.oldAgeOnsetMonths then
        ageLevel = "notice"
    end
    Log:trace("RLAnimalPaneRows: Age %s onset %s -> level %s", tostring(facts.ageMonths),
        tostring(facts.oldAgeOnsetMonths), tostring(ageLevel))
    addRow(rows, { labelKey = "ui_age", valueText = facts.ageText, colorKey = ageLevel }, "condition")
    addRow(rows, gatedRow("rl_ui_weight", facts.monitored, { valueText = facts.weightText,
        colorKey = RLAnimalPaneRows.levelFor("weight", facts.weightShare) }), "condition")

    if facts.diseasesEnabled then
        addRow(rows, diseaseRow(facts.diseaseRows), "condition")
    end

    local offspring
    if facts.childrenCount > 0 then
        offspring = { labelKey = "rl_ui_pane_offspring", valueText = tostring(facts.childrenCount) }
    elseif facts.isParent then
        Log:trace("RLAnimalPaneRows: Offspring has given birth, no children listed")
        offspring = { labelKey = "rl_ui_pane_offspring", valueKey = "rl_ui_pane_hasGivenBirth" }
    else
        Log:trace("RLAnimalPaneRows: Offspring 0")
        offspring = { labelKey = "rl_ui_pane_offspring", valueText = "0" }
    end
    addRow(rows, offspring, "condition")

    for _, row in ipairs(facts.typeCondition) do
        row.colorKey = RLAnimalPaneRows.levelFor(row.levelRule, row.levelValue)
        row.isTypeRow = true
        addRow(rows, row, "condition")
    end
    return rows
end


--- The Breeding row's value: the litter and due date, the stage alone, the block reason with its limit, or Ready.
--- @param facts table from RLAnimalInfoService.getPaneFacts
--- @return table row the Breeding row descriptor, without its label
local function breedingValue(facts)
    if facts.isPregnant then
        if facts.litterText == nil or facts.dueText == nil then
            Log:trace("RLAnimalPaneRows: Breeding stage %d%% (no pregnancy table)", facts.reproductionPercent)
            return { valueParts = { { text = string.format("%d%%", facts.reproductionPercent) } } }
        end
        Log:trace("RLAnimalPaneRows: Breeding %s, due %s", facts.litterText, facts.dueText)
        return { valueParts = { { text = facts.litterText }, { key = "rl_ui_pane_due", arg = facts.dueText } } }
    end
    if facts.breedingReasonKey == nil then
        Log:trace("RLAnimalPaneRows: Breeding Ready")
        return { valueKey = "rl_ui_ready" }
    end
    local level = RLAnimalPaneRows.BREEDING_NOTICE_KEYS[facts.breedingReasonKey] and "notice" or nil
    Log:trace("RLAnimalPaneRows: Breeding blocked by %s, level %s", facts.breedingReasonKey, tostring(level))
    return { valueParts = { { key = facts.breedingReasonKey, limit = facts.breedingThresholdText } },
        colorKey = level }
end


--- The Production column: Breeding, Lactating, the output, then the type's rows.
--- @param facts table from RLAnimalInfoService.getPaneFacts
--- @return table rows the column's row descriptors
local function buildProduction(facts)
    local rows = {}

    if facts.isFemaleBreeder or facts.isIntactMaleBreeder then
        local breeding = breedingValue(facts)
        breeding.labelKey = "rl_ui_pane_breeding"
        addRow(rows, breeding, "production")
    elseif facts.isCastrated then
        Log:trace("RLAnimalPaneRows: Breeding Castrated")
        addRow(rows, { labelKey = "rl_ui_pane_breeding", valueKey = "rl_ui_castrated" }, "production")
    end

    if facts.showsLactation then
        local lactating
        if not facts.isLactating then
            lactating = { valueKey = "rl_ui_no" }
        elseif facts.milkPerDayText ~= nil then
            lactating = { valueParts = { { key = "rl_ui_yes" }, { text = facts.milkPerDayText } } }
        else
            Log:trace("RLAnimalPaneRows: Lactating Yes without a milk amount")
            lactating = { valueKey = "rl_ui_yes" }
        end
        addRow(rows, gatedRow("rl_ui_lactating", facts.monitored, lactating), "production")
    end

    if facts.outputLabel ~= nil then
        local output = facts.monitored and { label = facts.outputLabel, valueText = facts.outputPerDayText }
            or { label = facts.outputLabel, valueText = RLAnimalPaneRows.UNMONITORED }
        output.isOutput = true
        Log:trace("RLAnimalPaneRows: output row %s (monitored=%s)", facts.outputLabel, tostring(facts.monitored))
        addRow(rows, output, "production")
    end

    for _, row in ipairs(facts.typeProduction) do
        row.colorKey = RLAnimalPaneRows.levelFor(row.levelRule, row.levelValue)
        row.isTypeRow = true
        addRow(rows, row, "production")
    end
    return rows
end


--- The value block: each part's money value, 0 where it has none, then the asking or sale price, then the sick note.
--- @param facts table from RLAnimalInfoService.getPaneFacts
--- @return table rows the value block's row descriptors
local function buildValues(facts)
    local rows = {}
    local values = facts.values or {}
    for _, line in ipairs(RLAnimalPaneRows.VALUE_LINES) do
        local cell = values[line.cell]
        local value = cell ~= nil and cell.value or nil
        if value == nil then
            Log:trace("RLAnimalPaneRows: %s has no value (reason %s), shows 0", line.cell,
                tostring(cell ~= nil and cell.reason or nil))
            value = 0
        end
        rows[#rows + 1] = { labelKey = line.labelKey, money = value }
    end
    if facts.askingPrice ~= nil then
        Log:trace("RLAnimalPaneRows: asking price line")
        rows[#rows + 1] = { labelKey = "rl_ui_pane_askingPrice", money = facts.askingPrice }
    end
    if facts.salePrice ~= nil then
        Log:trace("RLAnimalPaneRows: sale price line")
        rows[#rows + 1] = { labelKey = "rl_ui_pane_salePrice", money = facts.salePrice }
    end
    if facts.sickCannotBeSold == true then
        Log:trace("RLAnimalPaneRows: sick-cannot-be-sold note line")
        rows[#rows + 1] = { labelKey = "rl_ui_pane_sickCannotBeSold", valueText = "", wideLabel = true,
            labelColorKey = "notice" }
    end
    return rows
end


--- The disease column: one row per entry, a due vaccine as "<name> - Vaccine due", "None" when empty.
--- @param facts table from RLAnimalInfoService.getPaneFacts
--- @return table rows { name, statusText|statusKey, colorKey } per entry, or one { nameKey } None row
local function buildDiseaseColumn(facts)
    local rows = {}
    for _, entry in ipairs(facts.diseaseRows) do
        rows[#rows + 1] = { name = entry.name, statusText = entry.statusText, statusKey = entry.statusText == nil
            and entry.statusKey or nil, colorKey = diseaseLevel(entry.statusKey) }
    end
    if #rows == 0 then
        Log:trace("RLAnimalPaneRows: disease column None")
        rows[1] = { nameKey = "rl_ui_none" }
    end
    return rows
end


--- The Genetics cells: each formatter row as label and "<score> - <tier>", both in the tier colour.
--- @param facts table from RLAnimalInfoService.getPaneFacts
--- @return table cells one per formatter row, overall first
local function buildGenetics(facts)
    local cells = {}
    for _, row in ipairs(facts.geneticsRows) do
        local parts
        if row.numericValue ~= nil then
            parts = { { text = string.format("%d", row.numericValue) }, { key = row.valueKey } }
        else
            Log:trace("RLAnimalPaneRows: genetics %s has no score", tostring(row.labelKey))
            parts = { { key = row.valueKey } }
        end
        cells[#cells + 1] = { labelKey = row.labelKey, valueParts = parts, geneticsColorKey = row.colorKey }
    end
    return cells
end


--- The Pedigree cells: Mother then Father, the id or Unknown as the value. tableRows does not draw them.
--- @param facts table from RLAnimalInfoService.getPaneFacts
--- @return table cells the two parent cells
local function buildPedigree(facts)
    local cells = {}
    for _, parent in ipairs({ facts.pedigreeMother, facts.pedigreeFather }) do
        local cell = { labelKey = parent.labelKey }
        if parent.idText ~= nil then
            Log:trace("RLAnimalPaneRows: %s id %s", tostring(parent.labelKey), parent.idText)
            cell.valueText = parent.idText
        else
            Log:trace("RLAnimalPaneRows: %s unknown", tostring(parent.labelKey))
            cell.valueKey = parent.unknownKey
        end
        cells[#cells + 1] = cell
    end
    return cells
end


--- The Per day cells: each gathered row through the monitor gate, so an unmonitored pen animal reads "?".
--- @param facts table from RLAnimalInfoService.getPaneFacts
--- @return table rows the Per day row descriptors, in the gathered order
local function buildPerDay(facts)
    local rows = {}
    for _, row in ipairs(facts.perDayRows or {}) do
        addRow(rows, gatedRow(row.labelKey, facts.monitored, { valueText = row.valueText }), "perDay")
    end
    return rows
end


--- The monitor note cell when any of the given row lists holds a row reading UNMONITORED, else nil.
--- @param lists table the row lists to scan
--- @return table|nil note { labelKey, isNote }
local function monitorNote(lists)
    for _, rows in ipairs(lists) do
        for _, row in ipairs(rows) do
            if row.valueText == RLAnimalPaneRows.UNMONITORED then
                Log:trace("RLAnimalPaneRows: %s reads %s, monitor note shown", tostring(row.labelKey or row.label),
                    RLAnimalPaneRows.UNMONITORED)
                return { labelKey = RLAnimalPaneRows.MONITOR_NOTE_KEY, isNote = true }
            end
        end
    end
    Log:trace("RLAnimalPaneRows: no row reads %s, no monitor note", RLAnimalPaneRows.UNMONITORED)
    return nil
end


--- Build the pane's rows from the gathered facts.
--- @param facts table from RLAnimalInfoService.getPaneFacts
--- @return table pane { header, condition, production, productionEmptyKey, values, genetics, diseaseVisible,
---   diseaseRows, pedigree, perDay, monitorNote }
function RLAnimalPaneRows.build(facts)
    local production = buildProduction(facts)
    local pane = {
        header = buildHeader(facts),
        condition = buildCondition(facts),
        production = production,
        productionEmptyKey = #production == 0 and "rl_ui_pane_noProduction" or nil,
        values = buildValues(facts),
        genetics = buildGenetics(facts),
        diseaseVisible = facts.diseasesEnabled == true,
        diseaseRows = facts.diseasesEnabled and buildDiseaseColumn(facts) or {},
        pedigree = buildPedigree(facts),
        perDay = buildPerDay(facts),
    }
    pane.monitorNote = monitorNote({ pane.condition, pane.production, pane.perDay })
    Log:trace("RLAnimalPaneRows.build: condition=%d production=%d values=%d genetics=%d diseases=%d visible=%s"
        .. " perDay=%d pedigree=%d (not drawn) monitored=%s note=%s", #pane.condition, #pane.production, #pane.values,
        #pane.genetics, #pane.diseaseRows, tostring(pane.diseaseVisible), #pane.perDay, #pane.pedigree,
        tostring(facts.monitored), tostring(pane.monitorNote ~= nil))
    return pane
end


--- The first row of a column with this label key, or nil.
--- @param rows table a column's row descriptors
--- @param labelKey string the label key
--- @return table|nil row
local function findRow(rows, labelKey)
    for _, row in ipairs(rows) do
        if row.labelKey == labelKey then return row end
    end
    return nil
end


--- The Production row of the page: the Lactating row, else the output row, else nil.
--- @param production table the pane's Production column
--- @return table|nil row
local function pageProductionRow(production)
    local lactating = findRow(production, "rl_ui_lactating")
    if lactating ~= nil then
        Log:trace("RLAnimalPaneRows.pageRows: Production is Lactating")
        return lactating
    end
    for _, row in ipairs(production) do
        if row.isOutput then
            Log:trace("RLAnimalPaneRows.pageRows: Production is the output row %s", tostring(row.label))
            return row
        end
    end
    Log:trace("RLAnimalPaneRows.pageRows: no Production row")
    return nil
end


--- The ESC Animals page rows: PAGE_ROWS the pane built, then the Condition and Production type rows, as the pane's
--- own descriptors.
--- @param pane table from RLAnimalPaneRows.build
--- @return table rows the row descriptors, top to bottom
function RLAnimalPaneRows.pageRows(pane)
    local rows = {}
    for _, pick in ipairs(RLAnimalPaneRows.PAGE_ROWS) do
        local row
        if pick.production then
            row = pageProductionRow(pane.production)
        else
            row = findRow(pane[pick.column], pick.labelKey)
        end
        if row ~= nil then
            rows[#rows + 1] = row
        else
            Log:trace("RLAnimalPaneRows.pageRows: no %s row", tostring(pick.labelKey or "production"))
        end
    end
    for _, column in ipairs({ pane.condition, pane.production }) do
        for _, row in ipairs(column) do
            if row.isTypeRow then rows[#rows + 1] = row end
        end
    end
    if pane.monitorNote ~= nil then rows[#rows + 1] = pane.monitorNote end
    Log:trace("RLAnimalPaneRows.pageRows: %d rows, monitor note %s", #rows, tostring(pane.monitorNote ~= nil))
    return rows
end


--- A disease column entry as a table cell; the None entry is a label alone.
--- @param entry table from the pane's diseaseRows
--- @return table cell
local function diseaseCell(entry)
    local cell = { colorKey = entry.colorKey }
    if entry.name ~= nil then cell.label = entry.name else cell.labelKey = entry.nameKey end
    if entry.statusText ~= nil then
        cell.valueText = entry.statusText
    elseif entry.statusKey ~= nil then
        cell.valueKey = entry.statusKey
    end
    Log:trace("RLAnimalPaneRows: disease cell %s status %s level %s", tostring(entry.name or entry.nameKey),
        tostring(entry.statusText or entry.statusKey), tostring(entry.colorKey))
    return cell
end


--- Append one band: a header row when either side has a header, then max(#left, #right) rows.
--- @param out table the table rows, appended
--- @param name string the band name, for the log line
--- @param leftHeader string|nil the left header key
--- @param rightHeader string|table|nil the right header key, or the monitor note cell { labelKey, isNote }
--- @param left table the left side's cells
--- @param right table the right side's cells
local function addBand(out, name, leftHeader, rightHeader, left, right)
    if leftHeader ~= nil or rightHeader ~= nil then
        out[#out + 1] = { kind = "header", left = leftHeader, right = rightHeader }
    end
    local count = math.max(#left, #right)
    for i = 1, count do
        out[#out + 1] = { kind = "row", left = left[i], right = right[i] }
    end
    Log:trace("RLAnimalPaneRows.tableRows: band %s left=%d right=%d header=%s/%s rows=%d", name, #left, #right,
        tostring(leftHeader), tostring(rightHeader), count)
end


--- Lay the pane out as one two-column table: the bands with BAND_GAP_ROWS between them, then any monitor note.
--- @param pane table from RLAnimalPaneRows.build
--- @return table rows the table rows, top to bottom
function RLAnimalPaneRows.tableRows(pane)
    local bands = {}

    local right = pane.production
    if pane.productionEmptyKey ~= nil then
        right = { { wideLabel = true, labelKey = pane.productionEmptyKey } }
    end
    bands[#bands + 1] = { name = "condition", left = pane.condition, right = right }

    local perDayHeaderKey = #pane.perDay > 0 and "rl_ui_pane_perDay" or nil
    Log:trace("RLAnimalPaneRows.tableRows: Per day rows=%d header=%s", #pane.perDay, tostring(perDayHeaderKey))
    bands[#bands + 1] = { name = "value", leftHeader = "rl_ui_pane_valueAs",
        rightHeader = perDayHeaderKey, left = pane.values, right = pane.perDay }

    -- Diseases off leaves Genetics' right half empty, so the monitor note sits in its header slot instead of a row.
    local diseaseCells, rightHeader, noteRow = {}, nil, pane.monitorNote ~= nil
    if pane.diseaseVisible then
        rightHeader = "rl_menu_info_diseases_header"
        for i, entry in ipairs(pane.diseaseRows) do diseaseCells[i] = diseaseCell(entry) end
    elseif pane.monitorNote ~= nil then
        rightHeader, noteRow = pane.monitorNote, false
    end
    Log:trace("RLAnimalPaneRows.tableRows: diseases shown=%s, monitor note in %s", tostring(pane.diseaseVisible),
        pane.monitorNote == nil and "none" or (noteRow and "its own row" or "the Genetics header"))
    bands[#bands + 1] = { name = "genetics", leftHeader = "rl_menu_info_genetics_header",
        rightHeader = rightHeader, left = pane.genetics, right = diseaseCells }

    local out = {}
    for index, band in ipairs(bands) do
        if index > 1 then
            for _ = 1, RLAnimalPaneRows.BAND_GAP_ROWS do out[#out + 1] = { kind = "blank" } end
        end
        addBand(out, band.name, band.leftHeader, band.rightHeader, band.left, band.right)
    end
    if noteRow then
        for _ = 1, RLAnimalPaneRows.BAND_GAP_ROWS do out[#out + 1] = { kind = "blank" } end
        out[#out + 1] = { kind = "note", left = pane.monitorNote }
        Log:trace("RLAnimalPaneRows.tableRows: monitor note at row %d", #out)
    end
    Log:trace("RLAnimalPaneRows.tableRows: %d bands, %d rows", #bands, #out)
    return out
end


Log:trace("RLAnimalPaneRows: loaded")
