-- HeaderStrapLockEvent
-- Author: PropaineX
--
-- Syncs the header strap lock state of a trailer in multiplayer.

HeaderStrapLockEvent = {}
local HeaderStrapLockEvent_mt = Class(HeaderStrapLockEvent, Event)

InitEventClass(HeaderStrapLockEvent, "HeaderStrapLockEvent")


function HeaderStrapLockEvent.emptyNew()
    return Event.new(HeaderStrapLockEvent_mt)
end


function HeaderStrapLockEvent.new(vehicle, isLocked)
    local self = HeaderStrapLockEvent.emptyNew()
    self.vehicle = vehicle
    self.isLocked = isLocked
    return self
end


function HeaderStrapLockEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.isLocked = streamReadBool(streamId)
    self:run(connection)
end


function HeaderStrapLockEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteBool(streamId, self.isLocked)
end


function HeaderStrapLockEvent:run(connection)
    if self.vehicle ~= nil and self.vehicle:getIsSynchronized() then
        self.vehicle:setHeaderStrapsLocked(self.isLocked, true)
        if not connection:getIsServer() then
            -- Validate the request on the server, then echo the accepted state to
            -- everyone, including a requester whose optimistic lock was rejected.
            local spec = self.vehicle[HeaderStrapLock.SPEC_NAME]
            g_server:broadcastEvent(HeaderStrapLockEvent.new(self.vehicle, spec.isLocked), false, nil, self.vehicle)
        end
    end
end


function HeaderStrapLockEvent.sendEvent(vehicle, isLocked, noEventSend)
    if noEventSend == nil or noEventSend == false then
        if g_server ~= nil then
            g_server:broadcastEvent(HeaderStrapLockEvent.new(vehicle, isLocked), nil, nil, vehicle)
        else
            g_client:getServerConnection():sendEvent(HeaderStrapLockEvent.new(vehicle, isLocked))
        end
    end
end
