--[[
    RLAnimalValue.lua
    The values of one animal: its meat value, its breeding value and its production value, and the herd value
    (the higher of the two parts). Each part comes with a reason when it is missing. Takes a subtype's resolved
    value table (RLValueData.get) and a plain table of the animal's state; with no value table the meat value is
    the sale formula without its three bonuses (RLSellPrice) and there is no herd value. Horses and alpacas take
    their parts from the care values their addValueInputs hooks put in the inputs (inputs.careRole set): a horse's
    care value is its production (use) value, an alpaca's is its breeding value and its fleece its production value.
    The herd value names its winning part. Output is priced at the static fill-type price the caller passes in.
    Pure: no g_* reads, no XML, no settings. Returns nil, never raises, on incomplete value data; the sale formula
    fallback keeps the sale price's own preconditions.
    Disease is not folded here.
]]

RLAnimalValue = {}

local Log = RmLogging.getLogger("RLRM")

-- Meat value
RLAnimalValue.OVERWEIGHT_START = 1.10
RLAnimalValue.OVERWEIGHT_SLOPE = 0.5
RLAnimalValue.OVERWEIGHT_FLOOR = 0.5
RLAnimalValue.CONFORMATION_SPAN = 0.25
RLAnimalValue.PREGNANCY_FACTOR = 0.95
RLAnimalValue.MEAT_HEALTH_WEIGHT = 0.5
RLAnimalValue.OUT_OF_PRIME_BELOW = 0.95
RLAnimalValue.MIN_SIZE_SHARE = 1e-6
RLAnimalValue.DEFAULT_YOUNG_EXPONENT = 0.8

-- Breeding and production values
RLAnimalValue.GENETICS_SPAN = 1.0
RLAnimalValue.MALE_TOP_SPAN = 0.5
RLAnimalValue.MALE_GENETICS_MAX = 2.0
RLAnimalValue.PRODUCTION_HORIZON = 12
RLAnimalValue.RECONCEIVE_MONTHS = 3
RLAnimalValue.LACTATION_MONTHS = 10
RLAnimalValue.LACTATION_MEAN_FACTOR = 1.08
RLAnimalValue.PRODUCER_SHARE = 0.558
RLAnimalValue.MILK_FILL_TYPES = { MILK = true, BUFFALOMILK = true, GOATMILK = true }

-- Care values (horses and alpacas)
RLAnimalValue.BASE_SHARE = 0.3
RLAnimalValue.CARE_HEALTH_WEIGHT = 0.5
RLAnimalValue.FLOOR_SHARE = 0.05
RLAnimalValue.FLEECE_HAPPINESS_FLOOR = 0.5
RLAnimalValue.MAX_FLEECE = 100
RLAnimalValue.FLEECE_HORIZON = 12

--- Which part a type's care value is, keyed by type name.
RLAnimalValue.CARE_ROLE = { HORSE = "producer", ALPACA = "breeder" }

--- Why an animal has no breeding value.
RLAnimalValue.REASON = {
    CASTRATED = "CASTRATED",
    INFERTILE = "INFERTILE",
    PAST_BREEDING_AGE = "PAST_BREEDING_AGE"
}

--- Why an animal has no production value.
RLAnimalValue.PRODUCTION_REASON = {
    NO_OUTPUT = "NO_OUTPUT",
    NEVER_CALVED = "NEVER_CALVED",
    TOO_YOUNG = "TOO_YOUNG",
    NOT_LACTATING = "NOT_LACTATING",
    PAST_OUTPUT_END = "PAST_OUTPUT_END"
}

-- Fields each meat mode's formula reads; a mode missing one returns nil.
local CLASS_FIELDS = {
    status = { "female", "male", "bullFromMonth" },
    slide = { "primeEndMonth", "cullFromMonth", "female", "male" }
}
local OLD_AGE_FIELDS = {
    step = { "fromMonth", "factor" },
    window = { "startMonth", "endMonth", "floor" }
}


--- Clamp to [lo, hi] with explicit comparisons.
local function clamp(x, lo, hi)
    if x < lo then
        return lo
    elseif x > hi then
        return hi
    end
    return x
end


-- ============================================================
-- Meat value helpers
-- ============================================================

--- The first field of names that tbl lacks, or nil when it carries all of them.
local function firstMissing(tbl, names)
    for _, name in ipairs(names or {}) do
        if tbl[name] == nil then
            return name
        end
    end
    return nil
end


--- Size: the weight share to the young exponent below the finish weight, linear at or above it.
local function sizeTerm(wRel, exponent)
    if wRel < 1 then
        local share = wRel
        if share < RLAnimalValue.MIN_SIZE_SHARE then
            share = RLAnimalValue.MIN_SIZE_SHARE
        end
        return share ^ exponent
    end
    return wRel
end


--- Status class: calved -> female cull, intact at or past bullFromMonth -> bull, intact below -> 1, else the steps.
---@return number class, number t, number intactYoungUntil
local function statusClass(class, age, intact, female, isParent)
    local calved = female and isParent == true
    local value
    if calved then
        value = class.female
    elseif intact and age >= class.bullFromMonth then
        value = class.male
    elseif intact then
        value = 1
    elseif class.primeSteps ~= nil then
        value = class.primeSteps:get(age)
    else
        value = 1
    end
    local outOfPrime = calved or (intact and age >= class.bullFromMonth) or value < RLAnimalValue.OUT_OF_PRIME_BELOW
    Log:trace("RLAnimalValue: status class calved=%s intact=%s class=%s outOfPrime=%s", tostring(calved),
        tostring(intact), tostring(value), tostring(outOfPrime))
    return value, outOfPrime and 1 or 0, class.bullFromMonth
end


--- Slide class: prime to primeEndMonth, then a straight slide to the cull class by cullFromMonth.
---@return number class, number t, number intactYoungUntil
local function slideClass(class, age, intact)
    local t = clamp((age - class.primeEndMonth) / (class.cullFromMonth - class.primeEndMonth), 0, 1)
    -- A castrate culls like a female.
    local cull = class.female
    if intact then
        cull = class.male
    end
    local value = 1 + (cull - 1) * t
    Log:trace("RLAnimalValue: slide class t=%s cull=%s class=%s", tostring(t), tostring(cull), tostring(value))
    return value, t, class.cullFromMonth
end


--- Old age: step multiplies from fromMonth; window lowers the class toward floor, never raises it.
local function oldAgeClass(oldAge, age, value)
    if oldAge.mode == "step" then
        if age >= oldAge.fromMonth then
            Log:trace("RLAnimalValue: old-age step x%s from %s", tostring(oldAge.factor), tostring(oldAge.fromMonth))
            return value * oldAge.factor
        end
        Log:trace("RLAnimalValue: old-age step not reached (age %s, from %s)", tostring(age),
            tostring(oldAge.fromMonth))
        return value
    elseif oldAge.mode == "window" then
        if oldAge.floor >= value then
            Log:trace("RLAnimalValue: old-age window skipped, class %s not above floor %s", tostring(value),
                tostring(oldAge.floor))
            return value
        end
        local tOld = clamp((age - oldAge.startMonth) / (oldAge.endMonth - oldAge.startMonth), 0, 1)
        Log:trace("RLAnimalValue: old-age window t=%s floor=%s", tostring(tOld), tostring(oldAge.floor))
        return value + (oldAge.floor - value) * tOld
    end
    Log:trace("RLAnimalValue: no old-age mode, no old-age term")
    return value
end


--- The reason incomplete value data cannot be priced for meat, or nil when it can.
local function meatRefusal(valueData)
    if valueData.meatAnchor == nil then
        return "no meat anchor"
    end
    if not (valueData.finishWeight ~= nil and valueData.finishWeight > 0) then
        return "finishWeight not above 0: " .. tostring(valueData.finishWeight)
    end
    local class, oldAge = valueData.class, valueData.oldAge
    local missing = firstMissing(class, CLASS_FIELDS[class.mode])
    if missing ~= nil then
        return "class mode " .. tostring(class.mode) .. " lacks " .. missing
    end
    if class.mode == "slide" and not (class.cullFromMonth - class.primeEndMonth > 0) then
        return "class span not above 0: cullFromMonth " .. tostring(class.cullFromMonth) .. " primeEndMonth "
            .. tostring(class.primeEndMonth)
    end
    missing = firstMissing(oldAge, OLD_AGE_FIELDS[oldAge.mode])
    if missing ~= nil then
        return "old-age mode " .. tostring(oldAge.mode) .. " lacks " .. missing
    end
    if oldAge.mode == "window" and not (oldAge.endMonth - oldAge.startMonth > 0) then
        return "old-age span not above 0: endMonth " .. tostring(oldAge.endMonth) .. " startMonth "
            .. tostring(oldAge.startMonth)
    end
    return nil
end


-- ============================================================
-- Breeding and production helpers
-- ============================================================

--- The fertility onset (first key above 0, else 0) and end age (last key) of a fertility curve.
local function fertilityBounds(fertility)
    local keys = fertility.keyframes
    local onset = 0
    for _, key in ipairs(keys) do
        if key[1] > 0 then
            onset = key.time
            break
        end
    end
    return onset, keys[#keys].time
end


--- Genetics index: weighted mean of the traits the family weights; 1 with no weights or a weight sum not above 0.
local function geneticsIndex(index, genetics)
    if index == nil then
        Log:trace("RLAnimalValue: no index weights, index 1")
        return 1
    end
    local num, den = 0, 0
    for _, trait in ipairs(RLValueData.INDEX_TRAITS) do
        local w = index[trait]
        if w ~= nil then
            local g = genetics[trait]
            if g == nil then
                g = 1
            end
            num = num + w * g
            den = den + w
        end
    end
    if not (den > 0) then
        Log:trace("RLAnimalValue: index weight sum %s not above 0, index 1", tostring(den))
        return 1
    end
    return num / den
end


--- The herd curve at age; past its last key the value follows the fertility curve down (no tail for a hen).
local function curveAt(curve, fertility, age, noTail)
    local keys = curve.keyframes
    local last = keys[#keys]
    if noTail or age <= last.time then
        return curve:get(age)
    end
    local fertLast, fertAge = fertility:get(last.time), fertility:get(age)
    local ratio
    if fertLast > 0 then
        ratio = clamp(fertAge / fertLast, 0, 1)
    elseif fertAge > 0 then
        ratio = 1
    else
        ratio = 0
    end
    Log:trace("RLAnimalValue: tail past %s, fertility ratio %s", tostring(last.time), tostring(ratio))
    return last[1] * ratio
end


--- Age of the first curve key whose value is at or above 1, or nil.
local function firstFullAge(curve)
    for _, key in ipairs(curve.keyframes) do
        if key[1] >= 1 then
            return key.time
        end
    end
    return nil
end


--- Pregnant 1; young at foot; else the open ladder (each step needs its month and factor; no-bid only its month).
local function femaleFactor(h, inputs, age)
    if inputs.isPregnant == true then
        Log:trace("RLAnimalValue: pregnant, female factor 1")
        return 1
    end
    local msb = inputs.monthsSinceLastBirth
    if inputs.isParent == true and h.youngAtFootMonths ~= nil and h.youngAtFoot ~= nil and msb ~= nil
        and msb < h.youngAtFootMonths then
        Log:trace("RLAnimalValue: young at foot (%s months since birth)", tostring(msb))
        return h.youngAtFoot
    end
    local f = 1
    if h.openFromMonth ~= nil and h.openYoung ~= nil and age >= h.openFromMonth then
        f = h.openYoung
    end
    if h.openCowFromMonth ~= nil and h.openCow ~= nil and age >= h.openCowFromMonth then
        f = h.openCow
    end
    if h.openNoBidMonth ~= nil and age >= h.openNoBidMonth then
        f = 0
    end
    Log:trace("RLAnimalValue: open factor %s at %s months", tostring(f), tostring(age))
    return f
end


--- The sum over the horizon of output(age + m) x price; gate(m, month) decides whether month m counts.
local function outputSum(output, age, gate)
    local sum = 0
    for m = 1, RLAnimalValue.PRODUCTION_HORIZON do
        if gate == nil or gate(m, age + m) then
            sum = sum + output.curve:get(age + m) * output.pricePerLiter
        end
    end
    return sum
end


--- Own production premium: (productivity - 1) x a year's output; milk only in months it could lactate.
local function premiumOf(inputs, age, fertilityEndAge)
    local output, productivity = inputs.output, inputs.genetics.productivity
    if output == nil or productivity == nil then
        Log:trace("RLAnimalValue: no premium (output %s, productivity %s)", tostring(output ~= nil),
            tostring(productivity))
        return 0
    end
    local sum
    if RLAnimalValue.MILK_FILL_TYPES[output.fillTypeName] == true then
        local duration = inputs.reproductionDurationMonth
        local firstBirth = inputs.reproductionMinAgeMonth + duration
        sum = outputSum(output, age, function(_, month)
            return month >= firstBirth and month < fertilityEndAge
        end)
        local share = RLAnimalValue.LACTATION_MONTHS / (duration + RLAnimalValue.RECONCEIVE_MONTHS)
        if share > 1 then
            share = 1
        end
        sum = sum * share * RLAnimalValue.LACTATION_MEAN_FACTOR
    else
        sum = outputSum(output, age, nil)
    end
    return (productivity - 1) * sum
end


--- Producer value, and the path that zeroed its output sum (nil when the sum is above 0).
local function producerOf(h, inputs, age)
    local output = inputs.output
    if output == nil then
        Log:trace("RLAnimalValue: no output, no producer value")
        return 0, "noOutput"
    end
    local share = h.producerShare
    if share == nil then
        share = RLAnimalValue.PRODUCER_SHARE
    end
    local sum, zeroPath
    if RLAnimalValue.MILK_FILL_TYPES[output.fillTypeName] == true then
        local msb = inputs.monthsSinceLastBirth
        if inputs.isLactating ~= true or msb == nil then
            Log:trace("RLAnimalValue: %s not in lactation, no producer value", tostring(output.fillTypeName))
            return 0, "notInLactation"
        end
        sum = outputSum(output, age, function(m)
            return msb + m < RLAnimalValue.LACTATION_MONTHS
        end) * RLAnimalValue.LACTATION_MEAN_FACTOR
        zeroPath = "lactationWindow"
    else
        sum = outputSum(output, age, nil)
        zeroPath = "curve"
    end
    if sum > 0 then
        zeroPath = nil
    end
    local productivity = inputs.genetics.productivity
    if productivity == nil then
        productivity = 1
    end
    return share * sum * productivity * inputs.health / 100, zeroPath
end


--- True when the output curve has a key above 0 later than the horizon: an output curve not yet started.
local function curveStartsLater(curve, age)
    local horizonEnd = age + RLAnimalValue.PRODUCTION_HORIZON
    for _, key in ipairs(curve.keyframes) do
        if key.time > horizonEnd and key[1] > 0 then
            return true
        end
    end
    return false
end


--- The reason incomplete value data cannot be valued for breeding or production, or nil when it can.
local function herdRefusal(r, h, female, inputs)
    if r.herdCurve == nil then
        return "no herd curve"
    end
    if r.herdReference == nil then
        return "no herd reference"
    end
    if female then
        if r.herdAnchor == nil then
            return "no herd anchor"
        end
        if r.herdAnchorAgeMonth == nil then
            return "no herd anchor age"
        end
        if h.uplift ~= "full" then
            if r.meatAnchor == nil then
                return "no meat anchor"
            end
            if h.upliftFromMonth == nil then
                return "no upliftFromMonth in ramp mode"
            end
        end
        local atAnchor = r.herdReference * curveAt(r.herdCurve, inputs.fertility, r.herdAnchorAgeMonth,
            h.layingEndMonth ~= nil)
        if not (atAnchor > 0) then
            return "reference x curve at the anchor age not above 0: " .. tostring(atAnchor)
        end
    else
        if r.meatAnchor == nil then
            return "no meat anchor"
        end
        if h.maleHerdScale ~= nil and firstFullAge(r.herdCurve) == nil then
            return "maleHerdScale set but no curve key at or above 1"
        end
    end
    return nil
end


--- The herd table and sex of a livestock animal whose value data is complete, or nil after one TRACE line.
local function livestockData(valueData, inputs, caller)
    if valueData == nil then
        Log:trace("RLAnimalValue.%s: nil (no value data)", caller)
        return nil, nil
    end
    local h = valueData.herd or {}
    local female = inputs.gender ~= "male"
    local reason = herdRefusal(valueData, h, female, inputs)
    if reason ~= nil then
        Log:trace("RLAnimalValue.%s: nil (%s)", caller, reason)
        return nil, nil
    end
    return h, female
end


-- ============================================================
-- Care helpers (horses and alpacas)
-- ============================================================

--- The breeding part of a type whose care value is its breeding value, while it can breed.
local function careBreeding(inputs)
    if inputs.careRole ~= "breeder" then
        Log:trace("RLAnimalValue.getBreedingValue: nil (care role %s)", tostring(inputs.careRole))
        return nil, nil
    end
    if inputs.gender == "male" and inputs.isCastrated == true then
        Log:trace("RLAnimalValue.getBreedingValue: nil (castrated)")
        return nil, RLAnimalValue.REASON.CASTRATED
    end
    if inputs.isInfertile == true then
        Log:trace("RLAnimalValue.getBreedingValue: nil (infertile)")
        return nil, RLAnimalValue.REASON.INFERTILE
    end
    if inputs.fertilityEndMonth ~= nil and inputs.age >= inputs.fertilityEndMonth then
        Log:trace("RLAnimalValue.getBreedingValue: nil (age %s at or past the fertility end %s)",
            tostring(inputs.age), tostring(inputs.fertilityEndMonth))
        return nil, RLAnimalValue.REASON.PAST_BREEDING_AGE
    end
    if inputs.care == nil then
        Log:trace("RLAnimalValue.getBreedingValue: nil (no care value)")
        return nil, nil
    end
    return inputs.care, nil
end


--- The production part of a horse or alpaca: a horse's care (use) value, an alpaca's fleece value.
local function careProduction(inputs)
    if inputs.careRole == "producer" then
        if inputs.care == nil then
            Log:trace("RLAnimalValue.getProductionValue: nil (no care value)")
        end
        return inputs.care, nil
    end
    if inputs.fleece == nil then
        Log:trace("RLAnimalValue.getProductionValue: nil (no fleece value)")
        return nil, RLAnimalValue.PRODUCTION_REASON.NO_OUTPUT
    end
    return inputs.fleece, nil
end


-- ============================================================
-- Parts and the herd value
-- ============================================================

--- The livestock breeding part: the breeder value (premium inside), or nil plus a REASON code.
local function livestockBreeding(valueData, inputs)
    local h, female = livestockData(valueData, inputs, "getBreedingValue")
    if h == nil then
        return nil, nil
    end
    local r = valueData
    local age = inputs.age

    local hen = female and h.layingEndMonth ~= nil
    local _, fertilityEndAge = fertilityBounds(inputs.fertility)
    local curve = curveAt(r.herdCurve, inputs.fertility, age, hen)
    local index = geneticsIndex(r.index, inputs.genetics)

    local scale, factor, genFactor, reference = nil, 1, nil, r.herdReference
    if female then
        local b = r.herdAnchor / (r.herdReference * curveAt(r.herdCurve, inputs.fertility, r.herdAnchorAgeMonth, hen))
        if h.uplift == "full" then
            scale = b
        else
            local span = r.herdAnchorAgeMonth - h.upliftFromMonth
            if span < 1 then
                span = 1
            end
            scale = r.meatAnchor + (b - r.meatAnchor) * clamp((age - h.upliftFromMonth) / span, 0, 1)
        end
        factor = femaleFactor(h, inputs, age)
        genFactor = 1 + RLAnimalValue.GENETICS_SPAN * (index - 1)
    else
        if r.family == "dairy" and h.dairyMale ~= nil then
            reference = reference * h.dairyMale
        end
        if h.maleHerdScale ~= nil then
            local fullAge = firstFullAge(r.herdCurve)
            if fullAge < 1 then
                fullAge = 1
            end
            scale = r.meatAnchor + (h.maleHerdScale - r.meatAnchor) * clamp(age / fullAge, 0, 1)
            genFactor = 1 + RLAnimalValue.GENETICS_SPAN * (index - 1)
        else
            scale = r.meatAnchor
            genFactor = clamp((index - 1) / RLAnimalValue.MALE_TOP_SPAN, 0, RLAnimalValue.MALE_GENETICS_MAX)
        end
    end

    -- Eligibility, in order; the onset month qualifies although the fertility curve reads 0 there.
    local ineligible = nil
    if not female and inputs.isCastrated == true then
        ineligible = RLAnimalValue.REASON.CASTRATED
    elseif inputs.genetics.fertility == RLGenetics.INFERTILE_VALUE then
        ineligible = RLAnimalValue.REASON.INFERTILE
    elseif RLAnimalValue.isPastBreedingAge(inputs.fertility, age, female, inputs.reproductionMinAgeMonth,
        h.layingEndMonth) then
        ineligible = RLAnimalValue.REASON.PAST_BREEDING_AGE
    end
    if ineligible ~= nil then
        Log:trace("RLAnimalValue.getBreedingValue: nil (%s)", ineligible)
        return nil, ineligible
    end

    local base = scale * reference * curve * factor * genFactor * inputs.health / 100
    local premium = premiumOf(inputs, age, fertilityEndAge)
    local breeder = base + clamp(premium, -base, base)
    if breeder < 0 then
        breeder = 0
    end
    Log:trace("RLAnimalValue.getBreedingValue: age=%s gender=%s scale=%s reference=%s curve=%s factor=%s genetics=%s "
        .. "base=%s premium=%s", tostring(age), tostring(inputs.gender), tostring(scale), tostring(reference),
        tostring(curve), tostring(factor), tostring(genFactor), tostring(base), tostring(premium))
    return breeder, nil
end


--- The livestock production part: the producer value, or nil plus the PRODUCTION_REASON of the path that zeroed it.
local function livestockProduction(valueData, inputs)
    local h = livestockData(valueData, inputs, "getProductionValue")
    if h == nil then
        return nil, nil
    end
    local age = inputs.age
    local producer, zeroPath = producerOf(h, inputs, age)
    if zeroPath == nil then
        return producer, nil
    end
    local reason
    if zeroPath == "noOutput" then
        reason = RLAnimalValue.PRODUCTION_REASON.NO_OUTPUT
    elseif zeroPath == "notInLactation" then
        -- Has she ever given birth: never her age.
        if inputs.isParent ~= true then
            reason = RLAnimalValue.PRODUCTION_REASON.NEVER_CALVED
        else
            reason = RLAnimalValue.PRODUCTION_REASON.NOT_LACTATING
        end
    elseif zeroPath == "lactationWindow" then
        reason = RLAnimalValue.PRODUCTION_REASON.NOT_LACTATING
    elseif curveStartsLater(inputs.output.curve, age) then
        reason = RLAnimalValue.PRODUCTION_REASON.TOO_YOUNG
    else
        reason = RLAnimalValue.PRODUCTION_REASON.PAST_OUTPUT_END
    end
    Log:trace("RLAnimalValue.getProductionValue: nil (%s, path %s)", reason, zeroPath)
    return nil, reason
end


--- The herd value from the two parts: the one home of the max. Breeding wins a tie.
---@param breeding number|nil the breeding part
---@param breedingReason string|nil why the breeding part is missing
---@param production number|nil the production part
---@param careRole string|nil the care role ("producer" counts a production part of 0)
---@return number|nil value the herd value
---@return string|nil reason why there is no herd value
---@return string|nil part "breeding" | "production", nil with no herd value
local function composeHerd(breeding, breedingReason, production, careRole)
    if breeding ~= nil then
        if production ~= nil and production > breeding then
            Log:trace("RLAnimalValue: herd part production (%s above breeding %s)", tostring(production),
                tostring(breeding))
            return production, nil, "production"
        end
        Log:trace("RLAnimalValue: herd part breeding")
        return breeding, nil, "breeding"
    end
    if production ~= nil and (production > 0 or careRole == "producer") then
        Log:trace("RLAnimalValue: herd part production (no breeding part)")
        return production, nil, "production"
    end
    Log:trace("RLAnimalValue: no herd part (%s)", tostring(breedingReason))
    return nil, breedingReason, nil
end


-- ============================================================
-- Public functions
-- ============================================================

--- The herd value from the two parts (the local above): `Animal:getValues` recomposes it after a pack adjustment.
---@param breeding number|nil the breeding part
---@param breedingReason string|nil why the breeding part is missing
---@param production number|nil the production part
---@param careRole string|nil the care role ("producer" counts a production part of 0)
---@return number|nil value the herd value
---@return string|nil reason why there is no herd value
---@return string|nil part "breeding" | "production", nil with no herd value
RLAnimalValue.composeHerd = composeHerd

--- The meat value of one animal; nil when its value data is incomplete, or absent with no subtype in the inputs.
---@param valueData table|nil the subtype's resolved value table (RLValueData.get); nil prices the sale formula fallback
---@param inputs table age, weight, gender, isCastrated, isParent, isPregnant, genetics, health (0-100); subType,
---       targetWeight and curveAge (nil reads age) for the fallback
---@return number|nil value the meat value in money, or nil
---@return nil reason the meat value has no reason; nil always
function RLAnimalValue.getMeatValue(valueData, inputs)
    if valueData == nil then
        if inputs.subType == nil then
            Log:trace("RLAnimalValue.getMeatValue: nil (no value data, no subtype)")
            return nil, nil
        end
        local fallback = RLSellPrice.priceWithoutBonuses(inputs.subType, inputs.age, inputs.weight,
            inputs.targetWeight, inputs.genetics.quality, inputs.isCastrated, inputs.genetics.metabolism,
            inputs.curveAge, inputs.health / 100)
        Log:trace("RLAnimalValue.getMeatValue: no value data, sale formula fallback %s", tostring(fallback))
        return fallback, nil
    end

    local reason = meatRefusal(valueData)
    if reason ~= nil then
        Log:trace("RLAnimalValue.getMeatValue: nil (%s)", reason)
        return nil, nil
    end

    local age = inputs.age
    local wRel = inputs.weight / valueData.finishWeight
    local intact = inputs.gender == "male" and inputs.isCastrated ~= true
    local female = inputs.gender ~= "male"

    local exponent = valueData.youngExponent
    if exponent == nil then
        exponent = RLAnimalValue.DEFAULT_YOUNG_EXPONENT
        Log:trace("RLAnimalValue: no youngExponent, using %s", tostring(exponent))
    end
    local size = sizeTerm(wRel, exponent)

    local class = valueData.class
    local classValue, t, intactYoungUntil = 1, 0, nil
    if class.mode == "status" then
        classValue, t, intactYoungUntil = statusClass(class, age, intact, female, inputs.isParent)
    elseif class.mode == "slide" then
        classValue, t, intactYoungUntil = slideClass(class, age, intact)
    else
        Log:trace("RLAnimalValue: no class mode, class 1")
    end

    -- The overweight discount reads t from the class term, before old age moves the class.
    local over = wRel - RLAnimalValue.OVERWEIGHT_START
    if over < 0 then
        over = 0
    end
    size = size * clamp(1 - over * RLAnimalValue.OVERWEIGHT_SLOPE * (1 - t), RLAnimalValue.OVERWEIGHT_FLOOR, 1)

    local classBeforeOld = classValue
    classValue = oldAgeClass(valueData.oldAge, age, classValue)

    local intactFactor = 1
    if intact and intactYoungUntil ~= nil and age < intactYoungUntil then
        if class.intactYoung ~= nil then
            intactFactor = class.intactYoung
        else
            Log:trace("RLAnimalValue: no intactYoung, using 1")
        end
    end

    local conformation = 1 + RLAnimalValue.CONFORMATION_SPAN * (inputs.genetics.quality - 1)
    local pregnancy = 1
    if inputs.isPregnant == true then
        pregnancy = RLAnimalValue.PREGNANCY_FACTOR
    end
    local health = 1 - RLAnimalValue.MEAT_HEALTH_WEIGHT + RLAnimalValue.MEAT_HEALTH_WEIGHT * inputs.health / 100

    local value = valueData.meatAnchor * size * classValue * conformation * intactFactor * pregnancy * health
    Log:trace("RLAnimalValue.getMeatValue: wRel=%s size=%s t=%s class=%s->%s value=%s", tostring(wRel),
        tostring(size), tostring(t), tostring(classBeforeOld), tostring(classValue), tostring(value))
    return value, nil
end


--- The breeding value of one animal, or nil plus a REASON code when it cannot breed (nil, nil on missing data).
---@param valueData table|nil the subtype's resolved value table; unread when inputs.careRole is set
---@param inputs table the animal's state, fertility curve, reproduction ages, output path; or the care inputs
---@return number|nil value the breeding value in money, or nil
---@return string|nil reason a REASON code, or nil
function RLAnimalValue.getBreedingValue(valueData, inputs)
    local value, reason
    if inputs.careRole ~= nil then
        value, reason = careBreeding(inputs)
    else
        value, reason = livestockBreeding(valueData, inputs)
    end
    Log:trace("RLAnimalValue.getBreedingValue: %s, %s", tostring(value), tostring(reason))
    return value, reason
end


--- The production value of one animal, or nil plus a PRODUCTION_REASON code (nil, nil on missing data).
---@param valueData table|nil the subtype's resolved value table; unread when inputs.careRole is set
---@param inputs table the animal's state as for getBreedingValue; or the care inputs (careRole, care, fleece)
---@return number|nil value the production value in money (0 included), or nil
---@return string|nil reason a PRODUCTION_REASON code, or nil
function RLAnimalValue.getProductionValue(valueData, inputs)
    local value, reason
    if inputs.careRole ~= nil then
        value, reason = careProduction(inputs)
    else
        value, reason = livestockProduction(valueData, inputs)
    end
    Log:trace("RLAnimalValue.getProductionValue: %s, %s", tostring(value), tostring(reason))
    return value, reason
end


--- The herd value: the higher part; a lone production part counts only above 0, or at any value for a care producer.
---@param valueData table|nil the subtype's resolved value table; unread when inputs.careRole is set
---@param inputs table the getBreedingValue and getProductionValue inputs together
---@return number|nil value the herd value in money, or nil
---@return string|nil reason a REASON code when neither part counts, or nil
---@return string|nil part "breeding" or "production", the part the herd value is; nil with no herd value
function RLAnimalValue.getHerdValue(valueData, inputs)
    local breeding, breedingReason = RLAnimalValue.getBreedingValue(valueData, inputs)
    local production = RLAnimalValue.getProductionValue(valueData, inputs)
    local value, reason, part = composeHerd(breeding, breedingReason, production, inputs.careRole)
    Log:trace("RLAnimalValue.getHerdValue: breeding=%s production=%s -> %s, %s, %s", tostring(breeding),
        tostring(production), tostring(value), tostring(reason), tostring(part))
    return value, reason, part
end


--- Whether an animal is past breeding age: a hen at or past her laying end, else a fertility curve at 0 past its onset.
---@param fertility table the type's fertility AnimCurve
---@param age number age in months
---@param female boolean true for a female
---@param reproductionMinAgeMonth number|nil the subtype's minimum breeding age; a female must also be past it
---@param layingEndMonth number|nil a hen's laying end month (her value data); nil for every other animal
---@return boolean isPast
function RLAnimalValue.isPastBreedingAge(fertility, age, female, reproductionMinAgeMonth, layingEndMonth)
    local isPast
    if female and layingEndMonth ~= nil then
        isPast = age >= layingEndMonth
        Log:trace("RLAnimalValue.isPastBreedingAge: hen age %s, laying end %s -> %s", tostring(age),
            tostring(layingEndMonth), tostring(isPast))
        return isPast
    end
    local onset = fertilityBounds(fertility)
    -- At the onset month itself the curve can read 0 (a step key); the strict age > onset keeps it breedable.
    isPast = not (fertility:get(age) > 0) and age > onset
        and (not female or age > reproductionMinAgeMonth)
    Log:trace("RLAnimalValue.isPastBreedingAge: age %s, onset %s, female %s, min age %s -> %s", tostring(age),
        tostring(onset), tostring(female), tostring(reproductionMinAgeMonth), tostring(isPast))
    return isPast
end


--- Every value of one animal as a keyed table: meat, breeding, production and herd, each { value, reason }.
---@param valueData table|nil the subtype's resolved value table
---@param inputs table the meat, breeding and production inputs together
---@return table values a fresh { meat, breeding, production, herd } table; the herd cell also carries part
function RLAnimalValue.getAllValues(valueData, inputs)
    local meat, meatReason = RLAnimalValue.getMeatValue(valueData, inputs)
    local breeding, breedingReason = RLAnimalValue.getBreedingValue(valueData, inputs)
    local production, productionReason = RLAnimalValue.getProductionValue(valueData, inputs)
    local herd, herdReason, herdPart = composeHerd(breeding, breedingReason, production, inputs.careRole)
    Log:trace("RLAnimalValue.getAllValues: meat=%s breeding=%s production=%s herd=%s (%s)", tostring(meat),
        tostring(breeding), tostring(production), tostring(herd), tostring(herdPart))
    return {
        meat = { value = meat, reason = meatReason },
        breeding = { value = breeding, reason = breedingReason },
        production = { value = production, reason = productionReason },
        herd = { value = herd, reason = herdReason, part = herdPart }
    }
end


--- The care price: base x meat x weight x (0.3 + 0.5 health + each care term), floored at 5% of the base.
---@param base number base sell price
---@param meatFactor number meat quality genetics factor
---@param weightFactor number weight deviation factor
---@param healthFactor number health, 0-1
---@param terms table array of { weight, factor }, summed in array order
---@return number price
function RLAnimalValue.getCareValue(base, meatFactor, weightFactor, healthFactor, terms)
    local share = RLAnimalValue.BASE_SHARE + RLAnimalValue.CARE_HEALTH_WEIGHT * healthFactor
    for _, term in ipairs(terms) do
        share = share + term[1] * term[2]
    end
    local price = base * meatFactor * weightFactor * share
    local floor = base * RLAnimalValue.FLOOR_SHARE
    if price < floor then
        Log:trace("RLAnimalValue.getCareValue: %s below the floor, floored at %s", tostring(price), tostring(floor))
        price = floor
    end
    Log:trace("RLAnimalValue.getCareValue: base=%s meat=%s weight=%s health=%s share=%s -> %s", tostring(base),
        tostring(meatFactor), tostring(weightFactor), tostring(healthFactor), tostring(share), tostring(price))
    return price
end


--- The fleece value: a share of the next year's fleece at the static price, discounted by health.
---@param inputs table age, happiness, productivity, health, regrowthPerPeriod, fleeceAmount, price, share
---@return number|nil value nil without fleece data, a fleece amount, a price or a share
function RLAnimalValue.getFleeceValue(inputs)
    if inputs.regrowthPerPeriod == nil or inputs.fleeceAmount == nil or inputs.price == nil
        or inputs.share == nil then
        Log:trace("RLAnimalValue.getFleeceValue: nil (regrowth %s, fleece amount %s, price %s, share %s)",
            tostring(inputs.regrowthPerPeriod), tostring(inputs.fleeceAmount), tostring(inputs.price),
            tostring(inputs.share))
        return nil
    end
    local happinessShare = RLAnimalValue.FLEECE_HAPPINESS_FLOOR
        + (1 - RLAnimalValue.FLEECE_HAPPINESS_FLOOR) * inputs.happiness / 100
    local gain = inputs.regrowthPerPeriod * happinessShare
    -- One shearing a year: the fleece stops at its cap however fast it grows.
    local points = RLAnimalValue.FLEECE_HORIZON * gain
    if points > RLAnimalValue.MAX_FLEECE then
        points = RLAnimalValue.MAX_FLEECE
    end
    local amount = inputs.fleeceAmount
    if type(amount) ~= "number" then
        amount = amount:get(inputs.age + RLAnimalValue.FLEECE_HORIZON)
    end
    local productivity = inputs.productivity
    if productivity == nil then
        productivity = 1
    end
    local litres = points / 100 * amount
    local value = inputs.share * inputs.price * litres * productivity * inputs.health / 100
    Log:trace("RLAnimalValue.getFleeceValue: age=%s happiness=%s gain=%s points=%s litres=%s productivity=%s "
        .. "health=%s -> %s",
        tostring(inputs.age), tostring(inputs.happiness), tostring(gain), tostring(points), tostring(litres),
        tostring(productivity), tostring(inputs.health), tostring(value))
    return value
end


Log:debug("RLAnimalValue: loaded")
