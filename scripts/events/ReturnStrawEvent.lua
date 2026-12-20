ReturnStrawEvent = {}

local ReturnStrawEvent_mt = Class(ReturnStrawEvent, Event)
InitEventClass(ReturnStrawEvent, "ReturnStrawEvent")


function ReturnStrawEvent.emptyNew()

    local self = Event.new(ReturnStrawEvent_mt)
    return self

end


function ReturnStrawEvent.new(object)

	local event = ReturnStrawEvent.emptyNew()

	event.object = object

	return event

end


function ReturnStrawEvent:readStream(streamId, connection)

	self.object = NetworkUtil.readNodeObject(streamId)

	self:run(connection)

end


function ReturnStrawEvent:writeStream(streamId, connection)

	NetworkUtil.writeNodeObject(streamId, self.object)

end


function ReturnStrawEvent:run(connection)

	if self.object == nil then return end

	-- Only the server judges a request. A client receiving the broadcast, and the host's own
	-- local return (no connection), are not requests from another farm.
	local mission = g_currentMission
	if mission:getIsServer() and connection ~= nil then
		local farmId = mission:getFarmId(connection)
		if not mission.accessHandler:canFarmAccess(farmId, self.object) then
			Log:warning("ReturnStrawEvent:run refused, farm %s cannot access dewar=%s",
				tostring(farmId), tostring(self.object:getUniqueId()))
			return
		end
	end

	self.object:changeStraws(1)

end