--[[
    RLDiseaseVaccination.lua
    What a disease's vaccine block does to a record. A dose on a healthy animal makes it immune, a
    dose on an immune one tops the protection up and never shortens it, and a dose on an infected
    one is wasted: charged by the caller, nothing changes. Every dose takes. At birth, each newborn
    takes the block's maternal months for every disease its dam holds at RECOVERED. `isDue` and
    `isAtRisk` say whether a dose is worth giving (the herdsman task and the saved-filter condition),
    never whether it is allowed. `entersDueWindow` says when a record's countdown makes it due.

    Pure: no setting, no g_*, no GUI. Callers log the outcome.
]]

RLDiseaseVaccination = {}

local Log = RmLogging.getLogger("RLRM")

--- Why `check` refuses. READ-ONLY by contract.
RLDiseaseVaccination.REASON = {
    DEAD = "DEAD",
    NOT_VACCINABLE = "NOT_VACCINABLE",
}

--- What `apply` did to the record. READ-ONLY by contract.
RLDiseaseVaccination.OUTCOME = {
    CREATED = "CREATED",
    TOPPED_UP = "TOPPED_UP",
    WASTED = "WASTED",
}


--- Whether an animal may be vaccinated against a disease: alive, and the disease carries a vaccine.
---@param animal table The animal to test.
---@param model table The disease's registry entry.
---@return boolean ok True when the dose is allowed.
---@return string|nil reason A `REASON` value when refused, nil when allowed.
function RLDiseaseVaccination.check(animal, model)
    if animal.isDead or animal:getNumAnimals() <= 0 then
        Log:trace("RLDiseaseVaccination.check: refused, reason=DEAD (title=%s farmId=%s uniqueId=%s isDead=%s "
            .. "numAnimals=%s)", tostring(model.title), tostring(animal.farmId), tostring(animal.uniqueId),
            tostring(animal.isDead), tostring(animal.numAnimals))
        return false, RLDiseaseVaccination.REASON.DEAD
    end

    if model.vaccine == nil then
        Log:trace("RLDiseaseVaccination.check: refused, reason=NOT_VACCINABLE (title=%s farmId=%s uniqueId=%s)",
            tostring(model.title), tostring(animal.farmId), tostring(animal.uniqueId))
        return false, RLDiseaseVaccination.REASON.NOT_VACCINABLE
    end

    Log:trace("RLDiseaseVaccination.check: allowed (title=%s farmId=%s uniqueId=%s)", tostring(model.title),
        tostring(animal.farmId), tostring(animal.uniqueId))
    return true, nil
end


-- The epsilon absorbs save quantisation, so a counter reloaded a hair above the threshold stays due.
--- The months left at or under which protection is due: a month, capped at half a short vaccine's.
---@param model table The disease's registry entry, carrying `vaccine`.
---@return number window
local function dueWindow(model)
    return math.min(1, model.vaccine.protectionMonths / 2) + RLDiseaseProgression.COMPLETION_EPSILON
end


--- Whether a tick moved an immune record's protection into the due window.
---@param stateBefore string The record's state before the tick.
---@param monthsBefore number Its immunityMonthsRemaining before the tick.
---@param record table The record after the tick.
---@param model table The disease's registry entry.
---@return boolean enters True only on the crossing tick, and only for a disease with a vaccine.
function RLDiseaseVaccination.entersDueWindow(stateBefore, monthsBefore, record, model)
    local RECOVERED = RLDiseaseRecord.STATE.RECOVERED

    if stateBefore ~= RECOVERED or record.state ~= RECOVERED or model.vaccine == nil then
        return false
    end

    local window = dueWindow(model)
    local enters = monthsBefore > window and not (record.immunityMonthsRemaining > window)

    Log:trace("RLDiseaseVaccination.entersDueWindow: title=%s months %s -> %s window=%s enters=%s",
        tostring(record.title), tostring(monthsBefore), tostring(record.immunityMonthsRemaining),
        tostring(window), tostring(enters))

    return enters
end


--- Whether a dose is due: no record, protection in its renewal window, or an illness the player can't see.
---@param record table|nil The animal's record of the disease, nil when it holds none.
---@param model table The disease's registry entry, carrying `vaccine`.
---@return boolean due True when a dose should be given.
function RLDiseaseVaccination.isDue(record, model)
    if record == nil then
        return true
    end

    if record.state == RLDiseaseRecord.STATE.RECOVERED then
        -- Inverted so a NaN counter is due too.
        return not (record.immunityMonthsRemaining > dueWindow(model))
    end

    return not Disease.isVisibleToPlayer(record)
end


--- Whether a dose buys anything: a positive chance, and for a lactation disease a pregnant or lactating animal.
---@param animal table The live animal.
---@param chance number The per-month infection chance at the animal's age or the next month's.
---@param needsLactation boolean True when the disease's prerequisites ask for a lactating animal.
---@return boolean atRisk
function RLDiseaseVaccination.isAtRisk(animal, chance, needsLactation)
    if not (chance > 0) then
        return false
    end

    return not needsLactation or animal.isPregnant == true or animal.isLactating == true
end


--- Step a fresh record to `to`; anything but APPLIED raises, so the caller charges nothing.
---@param record table The record addDisease just built.
---@param to string The destination state.
---@param title string The disease title, for the error text.
---@param caller string The public function stepping it, for the error text and the TRACE line.
local function step(record, to, title, caller)
    local outcome = RLDiseaseRecord.transition(record, to)

    if outcome ~= RLDiseaseRecord.APPLIED then
        error(string.format("%s: transition to %s returned %s (title=%s)",
            tostring(caller), tostring(to), tostring(outcome), tostring(title)))
    end

    Log:trace("%s: stepped to %s (title=%s)", tostring(caller), tostring(to), tostring(title))
end


--- Build a new record of `model` on an animal holding none: EXPOSED -> INFECTIOUS -> RECOVERED, never a state write.
---@param animal table The live animal; holds no record of the title.
---@param model table The disease's registry entry; never written.
---@param months number The protection to set as immunityMonthsRemaining.
---@param vaccinated boolean The record's vaccinated flag.
---@param caller string The public function building it, for the error text and the TRACE lines.
local function buildImmune(animal, model, months, vaccinated, caller)
    animal:addDisease(model)
    local record = animal:getDisease(model.title)

    if record == nil then
        error(string.format("%s: no record after addDisease (title=%s)", tostring(caller), tostring(model.title)))
    end

    step(record, RLDiseaseRecord.STATE.INFECTIOUS, model.title, caller)
    step(record, RLDiseaseRecord.STATE.RECOVERED, model.title, caller)
    record.immunityMonthsRemaining = months
    record.vaccinated = vaccinated
end


--- Apply one dose. Unguarded: a caller owes `check` and the diseases-on test - DiseaseVaccinateEvent.getRefusal.
---@param animal table The live animal.
---@param model table The disease's registry entry, carrying `vaccine`; never written.
---@return string outcome An `OUTCOME` value.
function RLDiseaseVaccination.apply(animal, model)
    local months = model.vaccine.protectionMonths
    local record = animal:getDisease(model.title)

    if record == nil then
        buildImmune(animal, model, months, true, "RLDiseaseVaccination.apply")

        Log:trace("RLDiseaseVaccination.apply: CREATED (title=%s farmId=%s uniqueId=%s months 0 -> %s)",
            tostring(model.title), tostring(animal.farmId), tostring(animal.uniqueId), tostring(months))
        return RLDiseaseVaccination.OUTCOME.CREATED
    end

    if record.state == RLDiseaseRecord.STATE.RECOVERED then
        local before = record.immunityMonthsRemaining
        -- Inverted so a NaN counter is replaced too.
        local raise = not (before >= months)

        animal:setDirty()

        if raise then
            record.immunityMonthsRemaining = months
        end
        record.vaccinated = true

        Log:trace("RLDiseaseVaccination.apply: TOPPED_UP (title=%s farmId=%s uniqueId=%s months %s -> %s)",
            tostring(model.title), tostring(animal.farmId), tostring(animal.uniqueId), tostring(before),
            tostring(record.immunityMonthsRemaining))
        return RLDiseaseVaccination.OUTCOME.TOPPED_UP
    end

    Log:trace("RLDiseaseVaccination.apply: WASTED (title=%s state=%s farmId=%s uniqueId=%s months %s -> %s)",
        tostring(model.title), tostring(record.state), tostring(animal.farmId), tostring(animal.uniqueId),
        tostring(record.immunityMonthsRemaining), tostring(record.immunityMonthsRemaining))
    return RLDiseaseVaccination.OUTCOME.WASTED
end


--- Give each newborn the maternal protection of every disease its dam holds at RECOVERED; the caller gates.
---@param dam table The mother, read at birth.
---@param children table Array of the surviving newborns.
---@return number created How many records were built across the litter.
function RLDiseaseVaccination.passMaternal(dam, children)
    local created = 0

    for _, damRecord in ipairs(dam.diseases) do
        local vaccine = damRecord.model.vaccine
        local reason = nil

        if damRecord.state ~= RLDiseaseRecord.STATE.RECOVERED then
            reason = "not RECOVERED"
        elseif vaccine == nil then
            reason = "no vaccine"
        elseif vaccine.maternalMonths == nil then
            reason = "no maternal months"
        end

        if reason ~= nil then
            Log:trace("RLDiseaseVaccination.passMaternal: skipped (title=%s state=%s reason=%s damFarmId=%s "
                .. "damUniqueId=%s)", tostring(damRecord.title), tostring(damRecord.state), reason,
                tostring(dam.farmId), tostring(dam.uniqueId))
        else
            local months = vaccine.maternalMonths

            Log:trace("RLDiseaseVaccination.passMaternal: qualifies (title=%s months=%s damFarmId=%s damUniqueId=%s "
                .. "children=%d)", tostring(damRecord.title), tostring(months), tostring(dam.farmId),
                tostring(dam.uniqueId), #children)

            for _, child in ipairs(children) do
                buildImmune(child, damRecord.model, months, false, "RLDiseaseVaccination.passMaternal")
                created = created + 1

                Log:trace("RLDiseaseVaccination.passMaternal: CREATED (title=%s farmId=%s uniqueId=%s months 0 -> %s "
                    .. "damFarmId=%s damUniqueId=%s)", tostring(damRecord.title), tostring(child.farmId),
                    tostring(child.uniqueId), tostring(months), tostring(dam.farmId), tostring(dam.uniqueId))
            end
        end
    end

    return created
end


Log:debug("RLDiseaseVaccination loaded")
