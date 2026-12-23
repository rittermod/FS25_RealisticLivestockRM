-- RLAnimalDisplayHelper.lua
-- Display helpers for the animal surfaces: the genetics name tag, the sort order, and the per-day and weight texts.

local Log = RmLogging.getLogger("RLRM")

RLAnimalDisplayHelper = {}

--- Apply the genetics name tag to a display name.
---
--- geneticsDisplay.state: 1 or nil off, 2 the compact `[NN]` average, 3 the full
--- `[NN-MM:HH:FF:QQ(:PP)]` per-stat tag. geneticsPosition.state 2 puts the tag after the
--- name, otherwise before.
---@param name string|nil display name to tag
---@param animal table|nil animal carrying a `genetics` sub-table
---@return string tagged name (or the original when tagging does not apply)
function RLAnimalDisplayHelper.formatDisplayName(name, animal)
    if animal == nil or animal.genetics == nil then return name end

    local displaySetting = RLSettings.SETTINGS.geneticsDisplay
    if displaySetting == nil or displaySetting.state == nil or displaySetting.state == 1 then return name end

    Log:trace("AnimalScreen: formatDisplayName mode=%d name='%s'", displaySetting.state, name or "")

    local genetics = animal.genetics
    if type(genetics) ~= "table" then return name end

    local total = 0
    local count = 0

    for _, value in pairs(genetics) do
        if value ~= nil then
            total = total + value
            count = count + 1
        end
    end

    if count == 0 then return name end

    local avg = total / count
    local tag

    if displaySetting.state == 2 then
        tag = string.format("[%02d]", RLScaleHelper.scaleToNinetyNine(avg))
    else
        local m = genetics.metabolism and RLScaleHelper.scaleToNinetyNine(genetics.metabolism) or 0
        local h = genetics.health and RLScaleHelper.scaleToNinetyNine(genetics.health) or 0
        -- Read at call time: this file is sourced before RLGenetics.
        local fertility = RLGenetics.effectiveFertility(genetics, animal.isCastrated)
        local f = fertility and RLScaleHelper.scaleToNinetyNine(fertility) or 0
        local q = genetics.quality and RLScaleHelper.scaleToNinetyNine(genetics.quality) or 0

        if genetics.productivity ~= nil then
            local p = RLScaleHelper.scaleToNinetyNine(genetics.productivity)
            tag = string.format("[%02d-%02d:%02d:%02d:%02d:%02d]", RLScaleHelper.scaleToNinetyNine(avg), m, h, f, q, p)
        else
            tag = string.format("[%02d-%02d:%02d:%02d:%02d]", RLScaleHelper.scaleToNinetyNine(avg), m, h, f, q)
        end
    end

    local positionSetting = RLSettings.SETTINGS.geneticsPosition
    local isPostfix = positionSetting ~= nil and positionSetting.state == 2

    if name == nil or name == "" then
        return tag
    elseif isPostfix then
        return name .. " " .. tag
    else
        return tag .. " " .. name
    end
end

--- Comparator for the animal list, for table.sort.
---
--- Operates on items shaped `{ cluster = <cluster>, cachedAvgGenetics = <n> }`, the cluster
--- exposing `getHasAnyDisease()`, `subTypeIndex` and `age`.
---@param a table list item carrying a `.cluster`
---@param b table list item carrying a `.cluster`
---@return boolean aBeforeB true when `a` sorts before `b`
function RLAnimalDisplayHelper.sortAnimals(a, b)

    if a.cluster == nil or b.cluster == nil then return false end

    local aDisease, bDisease = a.cluster:getHasAnyDisease(), b.cluster:getHasAnyDisease()

    if aDisease or bDisease then

        if aDisease and not bDisease then return true end
        if bDisease and not aDisease then return false end

    end

    if a.cluster.subTypeIndex ~= b.cluster.subTypeIndex then
        return a.cluster.subTypeIndex < b.cluster.subTypeIndex
    end

    local sortByGenetics = RLSettings.SETTINGS.sortByGenetics
    if sortByGenetics ~= nil and sortByGenetics.state == 2 then
        local aGen = a.cachedAvgGenetics or 0
        local bGen = b.cachedAvgGenetics or 0
        if aGen ~= bGen then return aGen > bGen end
    end

    return a.cluster.age < b.cluster.age

end

--- Decimals for a per-day amount: one below 1 a day so small rates do not read as 0, else none.
---@param amountPerDay number per-day amount
---@return number precision 1 or 0
function RLAnimalDisplayHelper.amountPerDayPrecision(amountPerDay)
    if amountPerDay > 0 and amountPerDay < 1 then return 1 end
    return 0
end

--- A per-day amount in the translated `rl_ui_amountPerDay` label, such as "0.2 l / day", or "12 / day" with no unit.
---@param amountPerDay number per-day amount
---@param unitText string|nil short unit shown after the number; nil or "" shows the number alone
---@return string text localised amount
function RLAnimalDisplayHelper.formatAmountPerDay(amountPerDay, unitText)
    local precision = RLAnimalDisplayHelper.amountPerDayPrecision(amountPerDay)
    -- formatNumber truncates at precision 0, so round first to keep 12.6 reading as 13.
    local rounded = MathUtil.round(amountPerDay, precision)
    local amountText = g_i18n:formatNumber(rounded, precision)
    if unitText ~= nil and unitText ~= "" then
        amountText = amountText .. " " .. unitText
    end
    local text = string.format(g_i18n:getText("rl_ui_amountPerDay"), amountText)
    Log:trace("RLAnimalDisplayHelper.formatAmountPerDay: %s unit '%s' -> '%s' (precision %d)",
        tostring(amountPerDay), tostring(unitText), text, precision)
    return text
end

--- Decimals for a weight in kg: two below 1 kg, one below 10 kg, else none, so chicks never read as 0 kg.
---@param kg number weight in kg
---@return number precision 2, 1 or 0
function RLAnimalDisplayHelper.weightPrecision(kg)
    local precision = 0
    if kg < 1 then
        precision = 2
    elseif kg < 10 then
        precision = 1
    end
    Log:trace("RLAnimalDisplayHelper.weightPrecision: %s kg -> %d decimals", tostring(kg), precision)
    return precision
end

--- A weight as localised text, such as "810 kg" or "2.4 kg".
---@param kg number weight in kg
---@return string text the rounded weight and " kg"
function RLAnimalDisplayHelper.formatWeight(kg)
    local precision = RLAnimalDisplayHelper.weightPrecision(kg)
    -- formatNumber truncates, so round first to keep 404.7 kg reading as 405.
    local text = g_i18n:formatNumber(MathUtil.round(kg, precision), precision) .. " kg"
    Log:trace("RLAnimalDisplayHelper.formatWeight: %s -> '%s' (precision %d)", tostring(kg), text, precision)
    return text
end

--- A weight against the normal weight for the animal's age, such as "810 kg (normal 404 kg)".
---@param weight number the animal's weight in kg
---@param normalWeight number|nil the normal weight for its live age in kg
---@return string text the translated pair, or the weight alone when the normal weight is not above 0
function RLAnimalDisplayHelper.formatWeightWithNormal(weight, normalWeight)
    local weightText = RLAnimalDisplayHelper.formatWeight(weight)
    if not (type(normalWeight) == "number" and normalWeight > 0) then
        Log:trace("RLAnimalDisplayHelper.formatWeightWithNormal: normal weight %s not above 0, weight alone",
            tostring(normalWeight))
        return weightText
    end
    local text = string.format(g_i18n:getText("rl_ui_weightWithNormal"), weightText,
        RLAnimalDisplayHelper.formatWeight(normalWeight))
    Log:trace("RLAnimalDisplayHelper.formatWeightWithNormal: %s / %s -> '%s'", tostring(weight),
        tostring(normalWeight), text)
    return text
end

--- The short unit an animal output is shown in: milk and pallets take their fill type's, manure the game's litre unit.
---@param subType table|nil the animal's subtype, whose `output` holds the milk and pallets fill types
---@param outputKey string the output's key in `animal.output` ("milk", "pallets", "manure", "liquidManure")
---@return string|nil unitText the unit, "" when the output declares none or its fill type is unknown
function RLAnimalDisplayHelper.getOutputUnit(subType, outputKey)
    local subTypeName = subType ~= nil and subType.name or nil

    if outputKey == "manure" or outputKey == "liquidManure" then
        local unit = g_i18n:getVolumeUnit()
        Log:trace("RLAnimalDisplayHelper.getOutputUnit: subType=%s output=%s -> litre unit '%s'",
            tostring(subTypeName), outputKey, tostring(unit))
        return unit
    end

    if outputKey ~= "milk" and outputKey ~= "pallets" then
        Log:trace("RLAnimalDisplayHelper.getOutputUnit: subType=%s output=%s -> no unit (unknown output)",
            tostring(subTypeName), tostring(outputKey))
        return ""
    end

    local entry = subType ~= nil and subType.output ~= nil and subType.output[outputKey] or nil
    if entry == nil or entry.fillType == nil then
        Log:trace("RLAnimalDisplayHelper.getOutputUnit: subType=%s output=%s -> no unit (no output fill type)",
            tostring(subTypeName), outputKey)
        return ""
    end

    local fillType = g_fillTypeManager:getFillTypeByIndex(entry.fillType)
    if fillType == nil or fillType.unitShort == nil then
        Log:trace("RLAnimalDisplayHelper.getOutputUnit: subType=%s output=%s fillType=%s -> no unit (unknown type)",
            tostring(subTypeName), outputKey, tostring(entry.fillType))
        return ""
    end

    Log:trace("RLAnimalDisplayHelper.getOutputUnit: subType=%s output=%s fillType=%s -> '%s'",
        tostring(subTypeName), outputKey, tostring(fillType.name), fillType.unitShort)
    return fillType.unitShort
end

Log:trace("RLAnimalDisplayHelper: loaded")
