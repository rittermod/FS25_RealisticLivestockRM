--[[
    RLDealerAsk.lua
    The one dealer asking price: the animal's sale price times the markup the caller passes in, and the part its
    best value is. The price reads getSellPrice, so a mod that wraps it moves the ask and the sale price alike.
    A male that is not castrated is priced at the higher of his price now and his price castrated, so castrating
    him right after the purchase never pays.
    No settings and no dealer-quality read; the caller resolves the markup.
]]

RLDealerAsk = {}

local Log = RmLogging.getLogger("RLRM")


--- What the animal would sell for castrated; its castration flag is put back before this returns or raises.
--- @param animal table Animal instance
--- @return number price
local function castratedSellPrice(animal)
    local flag = animal.isCastrated
    animal.isCastrated = true
    local ok, result = pcall(animal.getSellPrice, animal)
    animal.isCastrated = flag
    if not ok then
        Log:trace("RLDealerAsk: farmId=%s uniqueId=%s the castrated price read raised", tostring(animal.farmId),
            tostring(animal.uniqueId))
        error(result, 0)
    end
    return result or 0
end


--- The asking price of one animal at a markup, and the part its best value is.
--- @param animal table Animal instance
--- @param markup number the dealer markup
--- @return number price the sale price x markup; for a male that is not castrated, the higher of now and castrated
--- @return string|nil part "meat", "breeding" or "production", of the animal as it is
function RLDealerAsk.price(animal, markup)
    local sellPrice = animal:getSellPrice() or 0
    if animal.gender == "male" and not animal.isCastrated then
        local castrated = castratedSellPrice(animal)
        Log:trace("RLDealerAsk.price: farmId=%s uniqueId=%s intact=%s castrated=%s, the %s price sets the ask",
            tostring(animal.farmId), tostring(animal.uniqueId), tostring(sellPrice), tostring(castrated),
            castrated > sellPrice and "castrated" or "intact")
        if castrated > sellPrice then sellPrice = castrated end
    end

    local price = sellPrice * markup
    local part = animal:getValues().best.part
    Log:trace("RLDealerAsk.price: farmId=%s uniqueId=%s markup=%s -> %s (%s)", tostring(animal.farmId),
        tostring(animal.uniqueId), tostring(markup), tostring(price), tostring(part))
    return price, part
end


Log:debug("RLDealerAsk: loaded")
