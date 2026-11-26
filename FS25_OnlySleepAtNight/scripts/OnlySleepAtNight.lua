-- OnlySleepAtNight: blocks sleeping during the day, admin-configurable, multiplayer-safe.

OnlySleepAtNight = {}
OnlySleepAtNight.MOD_NAME = g_currentModName or "FS25_OnlySleepAtNight"

OnlySleepAtNight.DEFAULT_ENABLED = true
OnlySleepAtNight.DEFAULT_START_HOUR = 7
OnlySleepAtNight.DEFAULT_END_HOUR = 20

OnlySleepAtNight.enabled = OnlySleepAtNight.DEFAULT_ENABLED
OnlySleepAtNight.startHour = OnlySleepAtNight.DEFAULT_START_HOUR
OnlySleepAtNight.endHour = OnlySleepAtNight.DEFAULT_END_HOUR

local function osanText(key, fallback, ...)
    local text = (g_i18n:hasText(key, OnlySleepAtNight.MOD_NAME) and g_i18n:getText(key, OnlySleepAtNight.MOD_NAME)) or fallback
    if select("#", ...) > 0 then
        return string.format(text, ...)
    end
    return text
end

function OnlySleepAtNight.formatHour(hour)
    return string.format("%02d:00", hour)
end

function OnlySleepAtNight.getCurrentHour()
    local env = g_currentMission ~= nil and g_currentMission.environment or nil
    if env == nil then
        return nil
    end
    return env.currentHour
end

function OnlySleepAtNight.isDayTime()
    local hour = OnlySleepAtNight.getCurrentHour()
    if hour == nil then
        return false
    end
    local startHour = OnlySleepAtNight.startHour
    local endHour = OnlySleepAtNight.endHour
    if startHour == endHour then
        return false
    end
    if startHour < endHour then
        return hour >= startHour and hour < endHour
    end
    return hour >= startHour or hour < endHour
end

function OnlySleepAtNight.isSleepBlocked()
    return OnlySleepAtNight.enabled and OnlySleepAtNight.isDayTime()
end

function OnlySleepAtNight.getBlockedMessage()
    return osanText(
        "ui_onlySleepAtNight_blocked",
        "You can only sleep between %s and %s.",
        OnlySleepAtNight.formatHour(OnlySleepAtNight.endHour),
        OnlySleepAtNight.formatHour(OnlySleepAtNight.startHour)
    )
end

--- Applies the given settings locally and, unless noEventSend is true, syncs them
--- across the network (client requests go through the server, which enforces the
--- admin check in OnlySleepAtNightSettingsEvent before applying/rebroadcasting).
function OnlySleepAtNight.setSettings(enabled, startHour, endHour, noEventSend)
    enabled = enabled == true
    startHour = math.clamp(math.floor(startHour or OnlySleepAtNight.startHour), 0, 23)
    endHour = math.clamp(math.floor(endHour or OnlySleepAtNight.endHour), 0, 23)

    OnlySleepAtNight.enabled = enabled
    OnlySleepAtNight.startHour = startHour
    OnlySleepAtNight.endHour = endHour

    if noEventSend ~= true then
        OnlySleepAtNightSettingsEvent.sendEvent(enabled, startHour, endHour)
    end
end

-- ============================================================================
-- Sleep gating: SleepManager:getCanSleep() is checked both client-side (to show
-- the sleep dialog) and server-side (SleepManager:startSleepRequest(), the
-- authoritative check), so overriding it alone blocks daytime sleep for every
-- player and cannot be bypassed by a client that ignores the local UI check.
-- ============================================================================

local osanBaseGetCanSleep = SleepManager.getCanSleep
function SleepManager:getCanSleep()
    if not osanBaseGetCanSleep(self) then
        return false
    end
    return not OnlySleepAtNight.isSleepBlocked()
end

local osanBaseShowDialog = SleepManager.showDialog
function SleepManager:showDialog()
    if OnlySleepAtNight.isSleepBlocked() and osanBaseGetCanSleep(self) then
        InfoDialog.cancel()
        InfoDialog.show(OnlySleepAtNight.getBlockedMessage(), nil, nil, DialogElement.TYPE_WARNING)
        return
    end
    osanBaseShowDialog(self)
end

-- ============================================================================
-- Savegame persistence: stored alongside the other career settings inside
-- careerSavegame.xml under a mod-namespaced key.
-- ============================================================================

local osanBaseLoadDefaults = FSCareerMissionInfo.loadDefaults
function FSCareerMissionInfo:loadDefaults()
    osanBaseLoadDefaults(self)
    -- Reset to defaults so a fresh/new savegame doesn't inherit values left over
    -- from a previously loaded savegame within the same running session.
    OnlySleepAtNight.enabled = OnlySleepAtNight.DEFAULT_ENABLED
    OnlySleepAtNight.startHour = OnlySleepAtNight.DEFAULT_START_HOUR
    OnlySleepAtNight.endHour = OnlySleepAtNight.DEFAULT_END_HOUR
end

local osanBaseLoadFromXML = FSCareerMissionInfo.loadFromXML
function FSCareerMissionInfo:loadFromXML(xmlFile)
    local ok = osanBaseLoadFromXML(self, xmlFile)
    if ok and self.isValid then
        local key = self.xmlKey
        OnlySleepAtNight.enabled = Utils.getNoNil(getXMLBool(xmlFile, key .. ".fs25OnlySleepAtNight#enabled"), OnlySleepAtNight.DEFAULT_ENABLED)
        OnlySleepAtNight.startHour = Utils.getNoNil(getXMLInt(xmlFile, key .. ".fs25OnlySleepAtNight#startHour"), OnlySleepAtNight.DEFAULT_START_HOUR)
        OnlySleepAtNight.endHour = Utils.getNoNil(getXMLInt(xmlFile, key .. ".fs25OnlySleepAtNight#endHour"), OnlySleepAtNight.DEFAULT_END_HOUR)
    end
    return ok
end

local osanBaseSaveToXMLFile = FSCareerMissionInfo.saveToXMLFile
function FSCareerMissionInfo:saveToXMLFile()
    osanBaseSaveToXMLFile(self)
    if self.xmlFile ~= nil and self.isValid then
        local key = self.xmlKey
        setXMLBool(self.xmlFile, key .. ".fs25OnlySleepAtNight#enabled", OnlySleepAtNight.enabled)
        setXMLInt(self.xmlFile, key .. ".fs25OnlySleepAtNight#startHour", OnlySleepAtNight.startHour)
        setXMLInt(self.xmlFile, key .. ".fs25OnlySleepAtNight#endHour", OnlySleepAtNight.endHour)
        saveXMLFile(self.xmlFile)
    end
end

-- ============================================================================
-- Join-sync: a client connecting mid-session needs the server's current
-- settings, not just the next change. FSBaseMission:onConnectionFinishedLoading
-- is where the base game sends this kind of one-shot state to a new connection.
-- ============================================================================

local osanBaseOnConnectionFinishedLoading = FSBaseMission.onConnectionFinishedLoading
function FSBaseMission:onConnectionFinishedLoading(connection, x, y, z, viewDistanceCoeff)
    osanBaseOnConnectionFinishedLoading(self, connection, x, y, z, viewDistanceCoeff)
    connection:sendEvent(OnlySleepAtNightSettingsEvent.new(OnlySleepAtNight.enabled, OnlySleepAtNight.startHour, OnlySleepAtNight.endHour))
end

-- ============================================================================
-- Settings UI: adds a checkbox + two hour pickers to the pause-menu General
-- Settings page, right where Traffic/Growth Mode/etc. already live. Those
-- vanilla controls are only visible/enabled for admins in multiplayer
-- (InGameMenuSettingsFrame.hasMasterRights), and our clones follow the same
-- rule, so non-admins never see them as editable.
-- ============================================================================

local function osanCloneSettingsRow(sourceControl, parentLayout)
    local sourceContainer = sourceControl.parent
    local newContainer = sourceContainer:clone(parentLayout)
    local control = newContainer.elements[1]
    local label = newContainer.elements[2]
    return control, label
end

local function osanFindSectionHeaderTemplate(layout)
    for _, element in ipairs(layout.elements) do
        if element.name == "sectionHeader" then
            return element
        end
    end
    return nil
end

-- BinaryOptionElement:copyAttributes() carries over the logical on/off state
-- but not sliderState/sliderMovingDirection, the counters that drive the
-- little slider handle's position. Left at their freshly-created defaults,
-- the cloned checkbox's handle can render out of sync with its actual value.
-- Force them back in line with the current state right after cloning.
local function osanResetBinaryOptionSlider(binaryOption)
    if binaryOption.sliderElement == nil or binaryOption.sliderDelta == nil then
        return
    end
    binaryOption.sliderMovingDirection = 0
    binaryOption.sliderState = binaryOption.state == BinaryOptionElement.STATE_RIGHT and BinaryOptionElement.NUM_SLIDER_STATES or 0
    binaryOption.sliderElement:setPosition(binaryOption.sliderDelta * binaryOption.sliderState)
end

local function osanSetupSettingsGui(self)
    if self.checkTraffic == nil or self.economicDifficulty == nil or self.gameSettingsLayout == nil then
        return
    end
    if self.checkOnlySleepAtNightEnabled ~= nil then
        return
    end

    local headerTemplate = osanFindSectionHeaderTemplate(self.gameSettingsLayout)
    if headerTemplate ~= nil then
        local header = headerTemplate:clone(self.gameSettingsLayout)
        header:setText(osanText("ui_onlySleepAtNight_sectionHeader", "Only Sleep At Night"))
    end

    local checkbox, checkboxLabel = osanCloneSettingsRow(self.checkTraffic, self.gameSettingsLayout)
    checkbox:setCallback("onClickCallback", "onClickOnlySleepAtNightEnabled")
    checkboxLabel:setText(osanText("ui_onlySleepAtNight_enabled", "Block Daytime Sleep"))
    osanResetBinaryOptionSlider(checkbox)
    self.checkOnlySleepAtNightEnabled = checkbox

    local hourTexts = {}
    for h = 0, 23 do
        table.insert(hourTexts, OnlySleepAtNight.formatHour(h))
    end

    local startHourControl, startHourLabel = osanCloneSettingsRow(self.economicDifficulty, self.gameSettingsLayout)
    startHourControl:setCallback("onClickCallback", "onClickOnlySleepAtNightStartHour")
    startHourControl:setTexts(hourTexts)
    startHourLabel:setText(osanText("ui_onlySleepAtNight_startHour", "Day Starts At"))
    self.multiOnlySleepAtNightStartHour = startHourControl

    local endHourControl, endHourLabel = osanCloneSettingsRow(self.economicDifficulty, self.gameSettingsLayout)
    endHourControl:setCallback("onClickCallback", "onClickOnlySleepAtNightEndHour")
    endHourControl:setTexts(hourTexts)
    endHourLabel:setText(osanText("ui_onlySleepAtNight_endHour", "Day Ends At"))
    self.multiOnlySleepAtNightEndHour = endHourControl

    self.gameSettingsLayout:invalidateLayout()
end

-- onGuiSetupFinished fires once when the menu's GUI tree is first built, which
-- happens during initial engine boot -- before mods are sourced for a session,
-- so hooking it alone would register too late to ever run. onFrameOpen fires
-- fresh every time this settings page is opened, long after everything is
-- loaded, so it's the reliable place to lazily create the controls.
local osanBaseOnGuiSetupFinished = InGameMenuSettingsFrame.onGuiSetupFinished
function InGameMenuSettingsFrame:onGuiSetupFinished()
    osanBaseOnGuiSetupFinished(self)
    osanSetupSettingsGui(self)
end

local osanBaseOnFrameOpen = InGameMenuSettingsFrame.onFrameOpen
function InGameMenuSettingsFrame:onFrameOpen(element)
    osanBaseOnFrameOpen(self, element)
    if self.checkOnlySleepAtNightEnabled == nil then
        osanSetupSettingsGui(self)
        self:updateGameSettings()
    end
end

local osanBaseUpdateGameSettings = InGameMenuSettingsFrame.updateGameSettings
function InGameMenuSettingsFrame:updateGameSettings()
    osanBaseUpdateGameSettings(self)
    if self.checkOnlySleepAtNightEnabled == nil then
        return
    end
    self.checkOnlySleepAtNightEnabled:setIsChecked(OnlySleepAtNight.enabled, self.isOpening)
    self.checkOnlySleepAtNightEnabled:setDisabled(not self.hasMasterRights)
    self.multiOnlySleepAtNightStartHour:setState(OnlySleepAtNight.startHour + 1)
    self.multiOnlySleepAtNightStartHour:setDisabled(not self.hasMasterRights)
    self.multiOnlySleepAtNightEndHour:setState(OnlySleepAtNight.endHour + 1)
    self.multiOnlySleepAtNightEndHour:setDisabled(not self.hasMasterRights)
end

function InGameMenuSettingsFrame:onClickOnlySleepAtNightEnabled(state, binaryElement)
    if self.hasMasterRights then
        OnlySleepAtNight.setSettings(binaryElement:getIsChecked(), OnlySleepAtNight.startHour, OnlySleepAtNight.endHour)
    end
end

function InGameMenuSettingsFrame:onClickOnlySleepAtNightStartHour(state)
    if self.hasMasterRights then
        OnlySleepAtNight.setSettings(OnlySleepAtNight.enabled, state - 1, OnlySleepAtNight.endHour)
    end
end

function InGameMenuSettingsFrame:onClickOnlySleepAtNightEndHour(state)
    if self.hasMasterRights then
        OnlySleepAtNight.setSettings(OnlySleepAtNight.enabled, OnlySleepAtNight.startHour, state - 1)
    end
end
