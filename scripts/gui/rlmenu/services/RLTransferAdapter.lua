--[[
    RLTransferAdapter.lua
    The counterpart-adapter seam for the Transfer frame. One frame serves every trailer
    placement; what varies - where the other side's animals come from, what the action
    button says, what a confirmed transfer does - lives behind this data-in/data-out seam.

    Contract, each method taking self via `:`: getDisplayData() -> { name, used, total };
    enumerate(context) -> list items, where context.counterpartHandle is the engine ref to
    enumerate; actionLabel(direction) -> an i18n KEY; dispatch(direction, animals, context)
    -> true only when the transfer was performed, and the frame leaves all state unchanged
    on false. DIR_INTO_TRAILER is counterpart -> trailer. Purity (the headless dual-run
    boundary): no g_*, GUI, engine class or getText at load or in any function - a display
    NAME is an engine string for a concrete adapter and an i18n KEY for NULL, which the
    FRAME resolves.
]]

RLTransferAdapter = {}

local Log = RmLogging.getLogger("RLRM")

-- =============================================================================
-- Constants
-- =============================================================================

-- Source-picker sides. The sidebar holds exactly two entries: the counterpart
-- and the trailer.
RLTransferAdapter.SIDE_COUNTERPART = "counterpart"
RLTransferAdapter.SIDE_TRAILER     = "trailer"

-- Transfer directions, derived from the selected side. Counterpart side selected
-- means loading the trailer; trailer side selected means unloading it.
RLTransferAdapter.DIR_INTO_TRAILER   = "into_trailer"
RLTransferAdapter.DIR_OUT_OF_TRAILER = "out_of_trailer"

-- i18n KEYS the frame resolves (kept here as keys, never getText'd, so the seam
-- stays pure). COUNTERPART_NAME_KEY is the NULL adapter's display name; the
-- load/unload keys are the footer action labels.
RLTransferAdapter.COUNTERPART_NAME_KEY = "rl_menu_transfer_counterpart"
RLTransferAdapter.LOAD_LABEL_KEY       = "rl_menu_transfer_load"
RLTransferAdapter.UNLOAD_LABEL_KEY     = "rl_menu_transfer_unload"

-- Shop action-label keys for the trailer move buttons. A concrete adapter
-- overrides the generic load/unload keys above with these so it needs no new
-- translation key (these keys ship in every locale).
RLTransferAdapter.MOVE_TO_TRAILER_KEY     = "shop_moveToTrailer"
RLTransferAdapter.MOVE_TO_FARM_KEY        = "shop_moveToFarm"
-- The world counterpart unloads rideables back to their spawn place, so its
-- unload label reads the base-game "move to spawn place" string instead of the
-- pen's "move to farm" (it ships in every locale, so no new translation key).
RLTransferAdapter.MOVE_TO_SPAWN_PLACE_KEY = "shop_moveToSpawnPlace"

-- The world counterpart's sidebar display name (free rideables in the trigger
-- zone). The world adapter is in-game tier, so it getTexts this key itself and
-- returns an engine string; this constant just names the key in one place.
RLTransferAdapter.WORLD_NAME_KEY = "rl_menu_transfer_world"

-- The butcher is a pure sink, so this reads "Deliver" rather than the pen's or world's
-- label. A NEW translation key - the verb has no base-game analog - seeded in every locale.
RLTransferAdapter.DELIVER_LABEL_KEY = "rl_menu_transfer_deliver"

-- =============================================================================
-- Pure helpers (dual-run boundary)
-- =============================================================================

--- The transfer direction implied by the selected source side. Trailer side
--- selected -> unload (out of trailer); any other side (counterpart) -> load.
--- @param side string  SIDE_COUNTERPART | SIDE_TRAILER
--- @return string direction  DIR_INTO_TRAILER | DIR_OUT_OF_TRAILER
function RLTransferAdapter.directionForSide(side)
    if side == RLTransferAdapter.SIDE_TRAILER then
        return RLTransferAdapter.DIR_OUT_OF_TRAILER
    end
    return RLTransferAdapter.DIR_INTO_TRAILER
end

--- The i18n KEY for the footer action label of a direction. OUT -> unload;
--- anything else (IN) -> load. Returns the KEY; the frame resolves it.
--- @param direction string  DIR_INTO_TRAILER | DIR_OUT_OF_TRAILER
--- @return string i18nKey
function RLTransferAdapter.actionLabelKey(direction)
    if direction == RLTransferAdapter.DIR_OUT_OF_TRAILER then
        return RLTransferAdapter.UNLOAD_LABEL_KEY
    end
    return RLTransferAdapter.LOAD_LABEL_KEY
end

--- Which source side to seed on open. An empty trailer biases toward the
--- counterpart side (the likely action is to load it); a loaded trailer biases
--- toward the trailer side (the likely action is to unload it). A nil / non-bool
--- emptiness (treated as "not known to be loaded") biases to the counterpart.
--- @param trailerIsEmpty boolean
--- @return string side  SIDE_COUNTERPART | SIDE_TRAILER
function RLTransferAdapter.initialSourceSide(trailerIsEmpty)
    if trailerIsEmpty == false then
        return RLTransferAdapter.SIDE_TRAILER
    end
    return RLTransferAdapter.SIDE_COUNTERPART
end

--- Compose a sidebar entry label as `name (used/total)`. Takes an ALREADY
--- RESOLVED name (engine string, or the frame-resolved NULL key text). Nil-safe:
--- a nil/empty name drops to a bare `(used/total)`; nil counts read as 0. Counts
--- render verbatim - `(0/0)` for an empty trailer and `used > total` are both
--- acceptable engine truths, not errors.
--- @param name string|nil  already-resolved display name
--- @param used number|nil
--- @param total number|nil
--- @return string label
function RLTransferAdapter.formatCapacityLabel(name, used, total)
    local safeUsed = used or 0
    local safeTotal = total or 0
    if name == nil or name == "" then
        return string.format("(%d/%d)", safeUsed, safeTotal)
    end
    return string.format("%s (%d/%d)", name, safeUsed, safeTotal)
end

--- The move plan for a direction: which side is source, which target, and the event's
--- moveType. Loading the trailer fires "SOURCE", unloading fires "TARGET". FAIL-CLOSED:
--- an unknown direction returns nil, and the caller no-ops rather than guess an endpoint.
--- @param direction string  DIR_INTO_TRAILER | DIR_OUT_OF_TRAILER
--- @return table|nil plan  { sourceSide, targetSide, moveType } or nil
function RLTransferAdapter.resolveMovePlan(direction)
    if direction == RLTransferAdapter.DIR_INTO_TRAILER then
        return {
            sourceSide = RLTransferAdapter.SIDE_COUNTERPART,
            targetSide = RLTransferAdapter.SIDE_TRAILER,
            moveType   = "SOURCE",
        }
    elseif direction == RLTransferAdapter.DIR_OUT_OF_TRAILER then
        return {
            sourceSide = RLTransferAdapter.SIDE_TRAILER,
            targetSide = RLTransferAdapter.SIDE_COUNTERPART,
            moveType   = "TARGET",
        }
    end
    return nil
end

--- The i18n KEY for a pen transfer's footer action label. Loading
--- the trailer reads "move to trailer"; unloading reads "move to farm". Returns
--- the KEY (the frame resolves it); an unknown / nil direction defaults to the
--- move-to-trailer key (mirrors actionLabelKey's load default). Pure: dual-run.
--- @param direction string  DIR_INTO_TRAILER | DIR_OUT_OF_TRAILER
--- @return string i18nKey
function RLTransferAdapter.penActionLabelKey(direction)
    if direction == RLTransferAdapter.DIR_OUT_OF_TRAILER then
        return RLTransferAdapter.MOVE_TO_FARM_KEY
    end
    return RLTransferAdapter.MOVE_TO_TRAILER_KEY
end

--- Footer action-label KEY for a WORLD transfer. Unloading reads "move to spawn place",
--- distinct from the pen's "move to farm"; an unknown direction defaults to loading.
--- @param direction string  DIR_INTO_TRAILER | DIR_OUT_OF_TRAILER
--- @return string i18nKey
function RLTransferAdapter.worldActionLabelKey(direction)
    if direction == RLTransferAdapter.DIR_OUT_OF_TRAILER then
        return RLTransferAdapter.MOVE_TO_SPAWN_PLACE_KEY
    end
    return RLTransferAdapter.MOVE_TO_TRAILER_KEY
end

--- Footer action-label KEY for an EPP transfer. The butcher is a pure SINK, so the only
--- real action reads "Deliver" rather than mirroring the pen or world labels. The reverse
--- direction is dead here, but still returns a valid key so a stray read never resolves nil.
--- @param direction string  DIR_INTO_TRAILER | DIR_OUT_OF_TRAILER
--- @return string i18nKey
function RLTransferAdapter.eppActionLabelKey(direction)
    return RLTransferAdapter.DELIVER_LABEL_KEY
end

--- The animal type a side's list is filtered by: its first item's (a side holds one type).
--- @param items table|nil  list items carrying `.animal` or `.cluster`
--- @return number|nil animalTypeIndex  nil for a nil or empty list
function RLTransferAdapter.filterTypeIndexOf(items)
    if items == nil or #items == 0 then
        Log:trace("RLTransferAdapter.filterTypeIndexOf: empty list -> nil")
        return nil
    end
    local first = items[1]
    local animal = first.animal or first.cluster
    local typeIndex = animal ~= nil and animal.animalTypeIndex or nil
    Log:trace("RLTransferAdapter.filterTypeIndexOf: %d item(s) -> type %s", #items, tostring(typeIndex))
    return typeIndex
end

-- =============================================================================
-- NULL adapter (fallback) - empty display, empty enumeration, no-op dispatch
-- =============================================================================

--- Fallback for a counterpart with no registered adapter: lists nothing, never mutates.
RLTransferAdapter.NULL = {
    --- @param _context table|nil  { trailer, counterpart, counterpartHandle } (ignored)
    --- @return table display  { name = i18n KEY, used = 0, total = 0 }
    getDisplayData = function(_self, _context)
        return {
            name  = RLTransferAdapter.COUNTERPART_NAME_KEY,
            used  = 0,
            total = 0,
        }
    end,

    --- @param _context table  { trailer, counterpart, counterpartHandle } (ignored)
    --- @return table items  always empty
    enumerate = function(_self, _context)
        return {}
    end,

    --- @param direction string  DIR_INTO_TRAILER | DIR_OUT_OF_TRAILER
    --- @return string i18nKey  generic load/unload label key
    actionLabel = function(_self, direction)
        return RLTransferAdapter.actionLabelKey(direction)
    end,

    --- No-op dispatch: logs and returns false so the frame leaves state
    --- unchanged (no event, no list change). Never mutates.
    --- @param direction string
    --- @param animals table|nil  selected animals (counted only)
    --- @param _context table
    --- @return boolean handled  always false
    dispatch = function(_self, direction, animals, _context)
        Log:debug("RLTransferAdapter.NULL:dispatch: no-op (direction=%s, %d animal(s)) - no registered adapter, no transfer",
            tostring(direction), animals ~= nil and #animals or 0)
        return false
    end,
}

-- =============================================================================
-- Adapter selection
-- =============================================================================

-- Concrete adapters keyed by counterpart; the pen, world and EPP adapter files register here.
RLTransferAdapter._adapters = {}

--- The registered adapter for a counterpart, or NULL when none is (nil included).
--- @param counterpart string|nil  RLMenu.TRAILER_PEN / TRAILER_WORLD / ...
--- @return table adapter
function RLTransferAdapter.forCounterpart(counterpart)
    local adapter = RLTransferAdapter._adapters[counterpart]
    if adapter == nil then
        Log:trace("RLTransferAdapter.forCounterpart: counterpart=%s -> NULL (no concrete adapter)",
            tostring(counterpart))
        return RLTransferAdapter.NULL
    end
    Log:trace("RLTransferAdapter.forCounterpart: counterpart=%s -> concrete adapter", tostring(counterpart))
    return adapter
end

Log:debug("RLTransferAdapter: loaded")
