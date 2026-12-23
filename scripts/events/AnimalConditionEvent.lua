--[[
    AnimalConditionEvent.lua
    The hourly weight and health update of one pen, server to clients. It carries only the animals whose
    weight or health changed since the last send, so neither the full pen stream nor a visual rebuild is
    needed. Each animal remembers what was last sent in syncedWeight and syncedHealth, in memory only: an
    animal without them counts as changed. A client that joins gets current values in the pen stream.
]]

AnimalConditionEvent = {}
local AnimalConditionEvent_mt = Class(AnimalConditionEvent, Event)
InitEventClass(AnimalConditionEvent, "AnimalConditionEvent")

local Log = RmLogging.getLogger("RLRM")


--- The name of a pen for a log line, the same on the server and on a client.
---@param object table|nil The pen
---@return string name
local function penName(object)
    return tostring(object ~= nil and object.getName ~= nil and object:getName() or object)
end


--- Build an empty event for the receiving side to read into.
---@return table event
function AnimalConditionEvent.emptyNew()
    return Event.new(AnimalConditionEvent_mt)
end


--- Build an update for some animals of one pen.
---@param object table The pen (husbandry placeable) holding the animals
---@param animals table The animals to send
---@return table event
function AnimalConditionEvent.new(object, animals)
    local self = AnimalConditionEvent.emptyNew()
    self.object = object
    self.animals = animals
    return self
end


--- Read the pen and each animal's identity, weight and health, then apply them.
---@param streamId number The network stream
---@param connection table The connection the event arrived on
function AnimalConditionEvent:readStream(streamId, connection)
    self.object = NetworkUtil.readNodeObject(streamId)
    self.animals = {}

    for i = 1, streamReadUInt16(streamId) do
        local entry = RLAnimalUtil.readStreamIdentifiers(streamId, connection)
        entry.weight = streamReadFloat32(streamId)
        entry.health = streamReadFloat32(streamId)
        self.animals[i] = entry
    end

    self:run(connection)
end


--- Write the pen and each animal's identity, weight and health.
---@param streamId number The network stream
---@param connection table The connection the event is sent on
function AnimalConditionEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.object)
    streamWriteUInt16(streamId, #self.animals)

    for _, animal in ipairs(self.animals) do
        RLAnimalUtil.writeStreamIdentifiers(animal, streamId, connection)
        streamWriteFloat32(streamId, animal.weight)
        streamWriteFloat32(streamId, animal.health)
    end
end


--- Client: write the received weight and health onto the pen's animals, without marking the pen changed.
---@param connection table The connection the event arrived on
function AnimalConditionEvent:run(connection)
    if RLPermissionHelper.isServer() then
        Log:warning("AnimalConditionEvent:run: received on the server, dropping (pen=%s)", penName(self.object))
        return
    end

    local clusterSystem = self.object ~= nil and self.object:getClusterSystem() or nil
    if clusterSystem == nil then
        Log:trace("AnimalConditionEvent:run: pen %s has no animals here yet, dropping %d entries",
            penName(self.object), #self.animals)
        return
    end

    -- One map per event: a search per entry would grow with the square of the pen size, every hour.
    local animalsByKey = {}
    for _, animal in ipairs(clusterSystem:getAnimals()) do
        animalsByKey[RLAnimalUtil.toKeyFromIdentifiers(animal)] = animal
    end

    local applied = 0
    for _, entry in ipairs(self.animals) do
        local animal = animalsByKey[RLAnimalUtil.toKeyFromIdentifiers(entry)]
        if animal ~= nil then
            Log:trace("AnimalConditionEvent:run: farmId=%s uniqueId=%s weight %s -> %s, health %s -> %s",
                tostring(entry.farmId), tostring(entry.uniqueId), tostring(animal.weight), tostring(entry.weight),
                tostring(animal.health), tostring(entry.health))
            animal.weight = entry.weight
            animal.health = entry.health
            applied = applied + 1
        else
            Log:trace("AnimalConditionEvent:run: farmId=%s uniqueId=%s is not in the pen, skipping",
                tostring(entry.farmId), tostring(entry.uniqueId))
        end
    end

    Log:debug("CONDITION: applied %d of %d animals in pen %s", applied, #self.animals, penName(self.object))
end


--- Collect the animals whose weight or health differs from what was last sent.
---@param animals table The pen's animals
---@return table changed
function AnimalConditionEvent.getChanged(animals)
    local changed = {}

    for _, animal in ipairs(animals) do
        if animal.weight ~= animal.syncedWeight or animal.health ~= animal.syncedHealth then
            changed[#changed + 1] = animal
        end
    end

    Log:trace("AnimalConditionEvent.getChanged: %d of %d animals changed", #changed, #animals)
    return changed
end


--- Server: send a pen's changed weights and health to every client. Nothing changed sends nothing.
---@param object table The pen (husbandry placeable) holding the animals
---@param animals table The pen's animals
function AnimalConditionEvent.broadcastChanged(object, animals)
    local changed = AnimalConditionEvent.getChanged(animals)

    if #changed == 0 then
        Log:trace("AnimalConditionEvent.broadcastChanged: nothing to send for pen %s", penName(object))
        return
    end

    g_server:broadcastEvent(AnimalConditionEvent.new(object, changed), nil, nil, object)

    for _, animal in ipairs(changed) do
        animal.syncedWeight = animal.weight
        animal.syncedHealth = animal.health
    end

    Log:debug("CONDITION: sent %d of %d animals in pen %s", #changed, #animals, penName(object))
end
