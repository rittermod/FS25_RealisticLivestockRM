--[[
    RLSellPrice.lua
    The sale-price formula every animal type shares, as plain data in and numbers out: no `g_*`, no XML, no
    setting. `Animal:getSellPrice` calls `basePrice`, folds the animal's diseases and offers the type's price
    hook the result, then calls `finalPrice` when no hook answers.
]]

RLSellPrice = {}

local Log = RmLogging.getLogger("RLRM")


--- The pre-disease price: the age curve value adjusted for meat quality, weight and castration.
--- @param subType table the animal's subtype (sellPrice curve, minWeight, targetWeight, weight-curve inputs)
--- @param age number whole age in months; an age below 0 reads the price curve at 0
--- @param weight number current weight
--- @param targetWeight number the animal's own metabolism-scaled target weight
--- @param quality number the meat quality genetic
--- @param isCastrated boolean|nil whether the animal is castrated
--- @param metabolism number|nil the metabolism genetic; nil reads 1
--- @param curveAge number|nil the age the weight curve reads, fractional for a live animal; nil reads `age`
--- @return number sellPrice the price before diseases and the final mix
--- @return number weightFactor the weight factor: PRICE_WEIGHT_FACTOR at the weight-for-age curve
function RLSellPrice.basePrice(subType, age, weight, targetWeight, quality, isCastrated, metabolism, curveAge)
    local curveValue = subType.sellPrice:get(age < 0 and 0 or age)

    local curveWeight = RLWeightCurve.weightAt(subType, targetWeight, curveAge or age, metabolism or 1, isCastrated)
    local weightFactor = RLWeightCurve.priceWeightFactor(weight, curveWeight)

    local meatTerm = curveValue * 0.25 * (quality - 1)
    local sellPrice = curveValue + meatTerm

    -- The meat-weight term divides by the subtype's raw target weight, while the weight factor above uses the
    -- animal's metabolism-scaled one; merging the two would move every price.
    local weightTerm = ((sellPrice * 0.6) / subType.targetWeight) * weight * (-1 + quality)
    sellPrice = math.max(sellPrice + weightTerm, 0.5)

    if isCastrated then sellPrice = sellPrice + sellPrice * 0.15 end

    Log:trace("RLSellPrice.basePrice: curve=%.4f curveWeight=%s weightFactor=%s quality=%.4f meatTerm=%.4f "
        .. "weightTerm=%.4f castrated=%d -> %.4f", curveValue, tostring(curveWeight), tostring(weightFactor), quality,
        meatTerm, weightTerm, isCastrated and 1 or 0, sellPrice)

    return sellPrice, weightFactor
end


--- The final price from the post-disease price: the weight and health mix, the lactation and pregnancy bonuses.
--- @param sellPrice number the price after basePrice and the disease fold
--- @param weightFactor number the weight factor basePrice returned
--- @param healthFactor number health over 100
--- @param isLactating boolean|nil whether the animal is lactating
--- @param isPregnant boolean|nil whether the animal is pregnant
--- @return number price the sale price, never below 5% of sellPrice
function RLSellPrice.finalPrice(sellPrice, weightFactor, healthFactor, isLactating, isPregnant)
    local fixedShare = sellPrice * 0.6
    local weightShare = sellPrice * 0.4 * weightFactor * (0.75 * healthFactor)
    local lactationBonus = sellPrice * (isLactating and 0.15 or 0)
    local pregnancyBonus = sellPrice * (isPregnant and 0.25 or 0)
    local price = math.max(fixedShare + weightShare + lactationBonus + pregnancyBonus, sellPrice * 0.05)

    Log:trace("RLSellPrice.finalPrice: base=%.4f fixed=%.4f weightShare=%.4f health=%.4f lactation=%.4f "
        .. "pregnancy=%.4f -> %.4f", sellPrice, fixedShare, weightShare, healthFactor, lactationBonus,
        pregnancyBonus, price)

    return price
end
