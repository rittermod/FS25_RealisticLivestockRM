--[[
    RLDealerAsk.lua
    The one dealer asking price: the animal's sale price times the markup the caller passes in, and the part its
    best value is. The price reads getSellPrice, so a mod that wraps it moves the ask and the sale price alike.
    Pure: no settings and no dealer-quality read; the caller resolves the markup.
]]

RLDealerAsk = {}

local Log = RmLogging.getLogger("RLRM")


--- The asking price of one animal at a markup, and the part its best value is.
--- @param animal table Animal instance
--- @param markup number the dealer markup
--- @return number price (getSellPrice() or 0) x markup
--- @return string|nil part "meat", "breeding" or "production"
function RLDealerAsk.price(animal, markup)
    local price = (animal:getSellPrice() or 0) * markup
    local part = animal:getValues().best.part
    Log:trace("RLDealerAsk.price: farmId=%s uniqueId=%s markup=%s -> %s (%s)", tostring(animal.farmId),
        tostring(animal.uniqueId), tostring(markup), tostring(price), tostring(part))
    return price, part
end


Log:debug("RLDealerAsk: loaded")
