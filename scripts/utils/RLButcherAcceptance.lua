--[[
    RLButcherAcceptance.lua
    The herdsman's rule for whether a butcher takes an animal: inside the butcher's age window for the
    animal's type, then not sick (RLDiseaseSaleGate). The herdsman planner asks it when it picks a
    butcher move, and the executor asks it again at delivery, so the two cannot disagree.

    `window` is a table carrying `minimumAge` / `maximumAge` in months. Both bounds are inclusive; an
    absent bound reads 0 and 999. Pure: no setting, no g_*, TRACE only per call.
]]

RLButcherAcceptance = {}

local Log = RmLogging.getLogger("RLRM")

--- Minimum age in months when a window omits `minimumAge`.
RLButcherAcceptance.DEFAULT_MIN_AGE = 0
--- Maximum age in months when a window omits `maximumAge`.
RLButcherAcceptance.DEFAULT_MAX_AGE = 999

--- Why `check` refuses. READ-ONLY by contract.
RLButcherAcceptance.REASON = {
    AGE = "AGE",
    SICK = "SICK",
}


--- The window's bounds with the defaults applied.
---@param window table carries `minimumAge` / `maximumAge` (months), either may be absent
---@return number minAge inclusive lower bound
---@return number maxAge inclusive upper bound
function RLButcherAcceptance.ageWindow(window)
    local minAge = window.minimumAge or RLButcherAcceptance.DEFAULT_MIN_AGE
    local maxAge = window.maximumAge or RLButcherAcceptance.DEFAULT_MAX_AGE
    return minAge, maxAge
end


--- Whether an animal's age lies inside the window, both ends included. A missing age reads 0.
---@param animal table the animal to test
---@param window table carries `minimumAge` / `maximumAge` (months)
---@return boolean inWindow
function RLButcherAcceptance.isInAgeWindow(animal, window)
    local minAge, maxAge = RLButcherAcceptance.ageWindow(window)
    local age = animal.age or 0
    return age >= minAge and age <= maxAge
end


--- Whether a butcher with this window takes the animal: age first, then the sale gate.
---@param animal table the animal to test
---@param window table carries `minimumAge` / `maximumAge` (months)
---@return boolean ok true when the butcher takes it
---@return string|nil reason a `REASON` value when refused, nil when taken
function RLButcherAcceptance.check(animal, window)
    if not RLButcherAcceptance.isInAgeWindow(animal, window) then
        local minAge, maxAge = RLButcherAcceptance.ageWindow(window)
        Log:trace("RLButcherAcceptance.check: refused, reason=AGE (uniqueId=%s age=%s window=%s-%s)",
            tostring(animal.uniqueId), tostring(animal.age), tostring(minAge), tostring(maxAge))
        return false, RLButcherAcceptance.REASON.AGE
    end

    -- Read at call time: main.lua sources the sale gate after this module.
    if not RLDiseaseSaleGate.check(animal) then
        Log:trace("RLButcherAcceptance.check: refused, reason=SICK (uniqueId=%s)", tostring(animal.uniqueId))
        return false, RLButcherAcceptance.REASON.SICK
    end

    Log:trace("RLButcherAcceptance.check: taken (uniqueId=%s)", tostring(animal.uniqueId))
    return true, nil
end


Log:debug("RLButcherAcceptance loaded")
