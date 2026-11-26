-- Network event: syncs the OnlySleepAtNight settings (enabled/startHour/endHour).
-- Server-authoritative: a client-sent event is only applied/rebroadcast if the
-- sending connection belongs to an admin (master user) or is the server itself.

OnlySleepAtNightSettingsEvent = {}
local OnlySleepAtNightSettingsEvent_mt = Class(OnlySleepAtNightSettingsEvent, Event)

InitEventClass(OnlySleepAtNightSettingsEvent, "OnlySleepAtNightSettingsEvent")

function OnlySleepAtNightSettingsEvent.emptyNew()
    return Event.new(OnlySleepAtNightSettingsEvent_mt)
end

function OnlySleepAtNightSettingsEvent.new(enabled, startHour, endHour)
    local self = OnlySleepAtNightSettingsEvent.emptyNew()
    self.enabled = enabled
    self.startHour = startHour
    self.endHour = endHour
    return self
end

function OnlySleepAtNightSettingsEvent:writeStream(streamId, connection)
    streamWriteBool(streamId, self.enabled)
    streamWriteUIntN(streamId, self.startHour, 5)
    streamWriteUIntN(streamId, self.endHour, 5)
end

function OnlySleepAtNightSettingsEvent:readStream(streamId, connection)
    self.enabled = streamReadBool(streamId)
    self.startHour = streamReadUIntN(streamId, 5)
    self.endHour = streamReadUIntN(streamId, 5)
    self:run(connection)
end

function OnlySleepAtNightSettingsEvent:run(connection)
    if g_currentMission:getIsServer() then
        -- Received from a remote client: only admins are allowed to change the setting.
        if connection:getIsServer() or g_currentMission.userManager:getIsConnectionMasterUser(connection) then
            OnlySleepAtNight.setSettings(self.enabled, self.startHour, self.endHour, true)
            g_server:broadcastEvent(OnlySleepAtNightSettingsEvent.new(self.enabled, self.startHour, self.endHour), false, connection)
        end
        -- Silently ignored otherwise: a non-admin client cannot change the setting.
    else
        -- Received from the server: trust it and apply locally.
        OnlySleepAtNight.setSettings(self.enabled, self.startHour, self.endHour, true)
    end
end

function OnlySleepAtNightSettingsEvent.sendEvent(enabled, startHour, endHour)
    if g_server ~= nil then
        -- Singleplayer or the hosting player: apply directly and inform any clients.
        OnlySleepAtNight.setSettings(enabled, startHour, endHour, true)
        g_server:broadcastEvent(OnlySleepAtNightSettingsEvent.new(enabled, startHour, endHour), false)
    else
        -- Pure client: ask the server to validate and apply the change.
        g_client:getServerConnection():sendEvent(OnlySleepAtNightSettingsEvent.new(enabled, startHour, endHour))
    end
end
