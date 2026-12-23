--[[
    RLWeightCurve.lua
    The one home of an animal's weight for its age on full feed: birth weight at age 0 to its own
    metabolism-scaled target at its fully grown age, flat after. A subtype's optional growth curve gives the
    share of the way at each age; without one the curve is a straight line. Growth, the sale price, the
    starvation floor, the health trim, dealer animals, newborns and the load-time weight cap all read it.
    Pure: no XML, no `g_*`.
]]

RLWeightCurve = {}

local Log = RmLogging.getLogger("RLRM")

-- Growth speed per unit of metabolism away from 1.0: speed = 1 + SPEED_SPAN * (metabolism - 1).
RLWeightCurve.SPEED_SPAN = 0.2
-- A castrated animal grows this much faster.
RLWeightCurve.CASTRATED_SPEED = 1.15
-- Share of the gap below the curve closed per month, capped at bodyPace of the current weight.
RLWeightCurve.CATCH_UP_SHARE = 0.5
-- kg a month per kg^0.75: a 700 kg animal moves 5% of its weight a month.
RLWeightCurve.BODY_PACE = 0.05 * 700 ^ 0.25
-- Health is trimmed while weight sits below this share of the curve.
RLWeightCurve.HEALTH_TRIM_FACTOR = 0.4
-- A normally grown animal's price weight factor.
RLWeightCurve.PRICE_WEIGHT_FACTOR = 1.25
-- Fully grown age without a growth curve: this times reproductionMinAgeMonth.
RLWeightCurve.FALLBACK_AGE_FACTOR = 1.5
-- kg a loaded weight may sit above maxWeight uncapped; sized across the savegame codec (%.6f text, float32
-- read), not in memory, so a capped weight is not capped again on the next load.
RLWeightCurve.LOAD_CAP_TOLERANCE = 0.001


--- How fast the animal moves along the curve's age axis.
---@param metabolism number the metabolism genetic
---@param isCastrated boolean|nil whether the animal is castrated
---@return number speed
local function speedOf(metabolism, isCastrated)
    local speed = 1 + RLWeightCurve.SPEED_SPAN * (metabolism - 1)
    if isCastrated then speed = speed * RLWeightCurve.CASTRATED_SPEED end
    return speed
end


--- Whether a growth curve is usable: two or more keys from (0, 0), rising ages, no falling share, ending at 1.
---@param curve table AnimCurve; reads keyframes[i].time and keyframes[i][1]
---@return boolean ok
---@return string|nil reason too-few-keys, first-not-zero, ages-not-increasing, values-decreasing or last-not-one
function RLWeightCurve.checkGrowth(curve)
    local keys = curve.keyframes
    if keys == nil or #keys < 2 then
        Log:trace("RLWeightCurve.checkGrowth: %s key(s), too few", tostring(keys ~= nil and #keys or nil))
        return false, "too-few-keys"
    end

    local first = keys[1]
    if not (first.time == 0 and first[1] == 0) then
        Log:trace("RLWeightCurve.checkGrowth: first key %s / %s is not (0, 0)", tostring(first.time),
            tostring(first[1]))
        return false, "first-not-zero"
    end

    for i = 2, #keys do
        local prev, key = keys[i - 1], keys[i]
        if not (key.time > prev.time) then
            Log:trace("RLWeightCurve.checkGrowth: key %d age %s not above %s", i, tostring(key.time),
                tostring(prev.time))
            return false, "ages-not-increasing"
        end
        if not (key[1] >= prev[1]) then
            Log:trace("RLWeightCurve.checkGrowth: key %d value %s below %s", i, tostring(key[1]), tostring(prev[1]))
            return false, "values-decreasing"
        end
    end

    local last = keys[#keys]
    if not (last[1] == 1) then
        Log:trace("RLWeightCurve.checkGrowth: last value %s is not 1", tostring(last[1]))
        return false, "last-not-one"
    end

    return true, nil
end


--- The animal's own target weight from its subtype's target and its metabolism.
---@param subTypeTarget number the subtype's targetWeight
---@param metabolism number the metabolism genetic
---@return number targetWeight
function RLWeightCurve.targetWeight(subTypeTarget, metabolism)
    return subTypeTarget + (((subTypeTarget * metabolism) - subTypeTarget) / 2.5)
end


--- The age in months at which the curve reaches the target: the growth curve's last key age, else the fallback.
---@param subType table reads growth (optional) and reproductionMinAgeMonth
---@param metabolism number the metabolism genetic
---@param isCastrated boolean|nil whether the animal is castrated
---@return number months
function RLWeightCurve.fullyGrownAge(subType, metabolism, isCastrated)
    local base
    local growth = subType.growth
    if growth ~= nil then
        local keys = growth.keyframes
        base = keys[#keys].time
        Log:trace("RLWeightCurve.fullyGrownAge: '%s' growth curve ends at %s", tostring(subType.name), tostring(base))
    else
        base = subType.reproductionMinAgeMonth * RLWeightCurve.FALLBACK_AGE_FACTOR
        Log:trace("RLWeightCurve.fullyGrownAge: '%s' no growth curve, fallback %s", tostring(subType.name),
            tostring(base))
    end

    return base / speedOf(metabolism, isCastrated)
end


--- Whether the curve has a real span: a target above birth weight and a positive fully grown age.
---@param minWeight number birth weight
---@param targetWeight number the animal's own target
---@param grownAge number the fully grown age
---@return boolean
local function hasSpan(minWeight, targetWeight, grownAge)
    return (targetWeight > minWeight) and (grownAge > 0)
end


--- The animal's weight on full feed at an age: along the growth curve's share when set, else a straight line.
---@param subType table reads minWeight, growth and the fully grown age inputs
---@param targetWeight number the animal's own (live) target weight
---@param age number age in months; fractional for a live animal
---@param metabolism number the metabolism genetic
---@param isCastrated boolean|nil whether the animal is castrated
---@return number weight
function RLWeightCurve.weightAt(subType, targetWeight, age, metabolism, isCastrated)
    local minWeight = subType.minWeight
    local grownAge = RLWeightCurve.fullyGrownAge(subType, metabolism, isCastrated)

    if not (targetWeight > minWeight) then
        Log:trace("RLWeightCurve.weightAt: target %s not above birth weight %s, flat at birth weight",
            tostring(targetWeight), tostring(minWeight))
        return minWeight
    end

    if not (grownAge > 0) then
        Log:trace("RLWeightCurve.weightAt: fully grown age %s not positive", tostring(grownAge))
        if age <= 0 then return minWeight end
        return targetWeight
    end

    if age <= 0 then return minWeight end
    if age >= grownAge then return targetWeight end

    local growth = subType.growth
    if growth ~= nil then
        local share = growth:get(age * speedOf(metabolism, isCastrated))
        Log:trace("RLWeightCurve.weightAt: '%s' age %s, growth share %s", tostring(subType.name), tostring(age),
            tostring(share))
        return minWeight + (targetWeight - minWeight) * share
    end

    return minWeight + (targetWeight - minWeight) * (age / grownAge)
end


--- The curve's own gain per month at an age: its local slope while growing, 0 once grown or on a flat curve.
---@param subType table
---@param targetWeight number the animal's own (live) target weight
---@param age number age in months
---@param metabolism number
---@param isCastrated boolean|nil
---@return number kgPerMonth
function RLWeightCurve.monthlyGain(subType, targetWeight, age, metabolism, isCastrated)
    local grownAge = RLWeightCurve.fullyGrownAge(subType, metabolism, isCastrated)
    if not hasSpan(subType.minWeight, targetWeight, grownAge) then return 0 end
    if age >= grownAge then return 0 end

    local growth = subType.growth
    if growth == nil then return (targetWeight - subType.minWeight) / grownAge end

    -- A key's own age belongs to the segment that starts there.
    local speed = speedOf(metabolism, isCastrated)
    local at = age * speed
    local keys = growth.keyframes
    if not (at >= keys[1].time) or not (at < keys[#keys].time) then
        Log:trace("RLWeightCurve.monthlyGain: '%s' curve age %s outside the keys, no gain", tostring(subType.name),
            tostring(at))
        return 0
    end

    local i = 1
    while keys[i + 1].time <= at do i = i + 1 end
    local from, to = keys[i], keys[i + 1]
    local slope = (to[1] - from[1]) / (to.time - from.time) * (targetWeight - subType.minWeight) * speed
    Log:trace("RLWeightCurve.monthlyGain: '%s' curve age %s in segment %s-%s, gain %s", tostring(subType.name),
        tostring(at), tostring(from.time), tostring(to.time), tostring(slope))
    return slope
end


--- The weight an animal can gain or lose in a month at its size: BODY_PACE x weight^0.75.
---@param weight number the current weight in kg
---@return number kg a month
function RLWeightCurve.bodyPace(weight)
    local pace = RLWeightCurve.BODY_PACE * weight ^ 0.75
    Log:trace("RLWeightCurve.bodyPace: weight %s, pace %s kg a month", tostring(weight), tostring(pace))
    return pace
end


--- How much of the fed gain a diet gives: (food - T) / (1 - T) above the health threshold T, 0 at or below.
---@param food number the pen's raw 0..1 food factor
---@param threshold number the subtype's healthThresholdFactor
---@return number factor
function RLWeightCurve.growthFoodFactor(food, threshold)
    if not (threshold >= 0) then
        Log:trace("RLWeightCurve.growthFoodFactor: threshold %s below 0 or not a number, read as 0",
            tostring(threshold))
        threshold = 0
    end

    if not (threshold < 1) then
        Log:trace("RLWeightCurve.growthFoodFactor: threshold %s at or above 1, growth only on full food",
            tostring(threshold))
        return (food >= 1) and 1 or 0
    end

    if not (food > threshold) then return 0 end

    return (food - threshold) / (1 - threshold)
end


--- How much of the starvation rate a diet loses: 1 - food / T below the health threshold T, 0 at or above it.
---@param food number the pen's raw 0..1 food factor
---@param threshold number the subtype's healthThresholdFactor
---@return number share
function RLWeightCurve.lossFoodShare(food, threshold)
    if not (threshold > 0) then
        Log:trace("RLWeightCurve.lossFoodShare: threshold %s not above 0, loss only at food 0 (food %s)",
            tostring(threshold), tostring(food))
        return (food == 0) and 1 or 0
    end

    if not (threshold < 1) then
        Log:trace("RLWeightCurve.lossFoodShare: threshold %s at or above 1, read as 1", tostring(threshold))
        threshold = 1
    end

    if not (food < threshold) then
        Log:trace("RLWeightCurve.lossFoodShare: food %s at or above threshold %s, no loss", tostring(food),
            tostring(threshold))
        return 0
    end

    local share = 1 - food / threshold
    Log:trace("RLWeightCurve.lossFoodShare: food %s below threshold %s, share %s", tostring(food),
        tostring(threshold), tostring(share))
    return share
end


--- The weight starvation stops at.
---@param curveWeight number the curve weight at the animal's age
---@return number weight
function RLWeightCurve.starvationFloor(curveWeight)
    return curveWeight * RLConstants.STARVATION_WEIGHT_FLOOR_FACTOR
end


--- The weight below which health is trimmed.
---@param curveWeight number the curve weight at the animal's age
---@return number weight
function RLWeightCurve.healthTrimWeight(curveWeight)
    return curveWeight * RLWeightCurve.HEALTH_TRIM_FACTOR
end


--- The health one hour takes off an animal under the trim weight; 0 at or above it, or on a zero curve.
---@param weight number current weight
---@param curveWeight number the curve weight at the animal's age
---@return number healthLoss
function RLWeightCurve.healthTrim(weight, curveWeight)
    local threshold = RLWeightCurve.healthTrimWeight(curveWeight)
    if not (threshold > 0) then return 0 end
    if not (weight < threshold) then return 0 end

    return ((threshold - weight) / threshold) * 0.2
end


--- The sale price's weight factor: PRICE_WEIGHT_FACTOR at the curve, scaled by weight over curve.
---@param weight number current weight
---@param curveWeight number the curve weight at the animal's age
---@return number factor
function RLWeightCurve.priceWeightFactor(weight, curveWeight)
    if not (curveWeight > 0) then
        Log:trace("RLWeightCurve.priceWeightFactor: curve weight %s not positive, factor 1", tostring(curveWeight))
        return 1
    end

    return RLWeightCurve.PRICE_WEIGHT_FACTOR * (weight / curveWeight)
end


--- Cap a weight read from a savegame at the subtype maximum; a weight within the tolerance is kept.
---@param weight number|nil the saved weight, nil when the save holds none
---@param maxWeight number the subtype maxWeight
---@return number|nil weight the weight to build the animal with
---@return boolean capped true when the saved weight was above maxWeight plus LOAD_CAP_TOLERANCE
function RLWeightCurve.capLoadedWeight(weight, maxWeight)
    if weight == nil then
        Log:trace("RLWeightCurve.capLoadedWeight: no saved weight")
        return nil, false
    end

    if weight > maxWeight + RLWeightCurve.LOAD_CAP_TOLERANCE then
        Log:trace("RLWeightCurve.capLoadedWeight: %s above max %s, capped", tostring(weight), tostring(maxWeight))
        return maxWeight, true
    end

    Log:trace("RLWeightCurve.capLoadedWeight: %s within max %s", tostring(weight), tostring(maxWeight))
    return weight, false
end


--- One hour of weight change toward the curve.
---@param p table subType, targetWeight, weight, age, metabolism, isCastrated, food, daysPerPeriod, lactation
---@param weightGainFn function|nil called only when there is positive gain; returns the disease gain multiplier
---@return number weight the new weight, never below 0.001
---@return table detail curve, slope, pace (bodyPace of the start weight, kg a month), catchUp, foodScale, gain,
---    correction, share, threshold, starvation, starvationOutcome
function RLWeightCurve.stepHour(p, weightGainFn)
    local subType = p.subType
    local targetWeight = p.targetWeight
    local weight = p.weight
    local hours = 24 * p.daysPerPeriod

    local curve = RLWeightCurve.weightAt(subType, targetWeight, p.age, p.metabolism, p.isCastrated)
    local slope = RLWeightCurve.monthlyGain(subType, targetWeight, p.age, p.metabolism, p.isCastrated)
    local pace = RLWeightCurve.bodyPace(weight)

    local catchUp = math.min(RLWeightCurve.CATCH_UP_SHARE * math.max(curve - weight, 0), pace)

    local foodScale = RLWeightCurve.growthFoodFactor(p.food, subType.healthThresholdFactor)
    local gain = (slope + catchUp) / hours * foodScale * p.lactation

    if gain > 0 and weightGainFn ~= nil then
        local weightGain = weightGainFn()
        if weightGain ~= nil then gain = gain * weightGain end
    end

    local correction = math.max(weight - curve, 0) / (p.metabolism * 25 * p.daysPerPeriod)

    local threshold = subType.healthThresholdFactor
    local share = RLWeightCurve.lossFoodShare(p.food, threshold)
    local starvation = 0
    local starvationOutcome = "fed"
    if share > 0 then
        local rate = pace / hours * p.metabolism * share
        local headroom = math.max(weight - RLWeightCurve.starvationFloor(curve), 0)
        starvation = math.min(rate, headroom)
        starvationOutcome = (headroom <= 0 and "under-floor") or (headroom < rate and "capped") or "full"
        Log:trace("RLWeightCurve.stepHour: share %s of the starvation rate at pace %s, loss %s (%s)",
            tostring(share), tostring(pace), tostring(starvation), starvationOutcome)
    end

    local newWeight = math.max(weight + gain - correction - starvation, 0.001)

    return newWeight, {
        curve = curve, slope = slope, pace = pace, catchUp = catchUp, foodScale = foodScale, gain = gain,
        correction = correction, share = share, threshold = threshold, starvation = starvation,
        starvationOutcome = starvationOutcome,
    }
end

Log:debug("RLWeightCurve: loaded")
