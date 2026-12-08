local addonName, addon = ...
local eventListenerFrame = CreateFrame("Frame", "UIErrorEventListenerFrame")

local lastGlobalSoundTime = 0
local RACE_ERROR_MAPS = {}
local IGNORED_SPELL_IDS = {
    [1297434] = true,
}
local lastIgnoredFailTime = -1

local IS_DRACTHYR = select(2, UnitRace("player")) == "Dracthyr"
local lastInVisage = false

-- Unlike the Visage aura, the alternate form state stays readable in combat
local function IsInVisage()
    if not IS_DRACTHYR then
        return false
    end

    local _, inAlternateForm = C_PlayerInfo.GetAlternateFormInfo()
    if issecretvalue and issecretvalue(inAlternateForm) then
        return lastInVisage
    end

    lastInVisage = inAlternateForm
    return inAlternateForm
end

-- Illusions and similar effects change the displayed model away from the character's own
local function IsTransformed()
    if not (C_PlayerInfo.GetDisplayID and C_PlayerInfo.GetNativeDisplayID) then
        return false
    end

    local displayID, nativeID = C_PlayerInfo.GetDisplayID(), C_PlayerInfo.GetNativeDisplayID()
    if issecretvalue and (issecretvalue(displayID) or issecretvalue(nativeID)) then
        return false
    end

    return displayID ~= nativeID
end

-- Lets the game voice the illusion's race through the CVar, restoring the previous value afterwards
function addon.UpdateIllusionCVar()
    local useGameVoice = addon.db.enabled and addon.db.illusionGameVoice and IsTransformed()

    if useGameVoice and addon.db.savedErrorSpeech == nil then
        addon.db.savedErrorSpeech = GetCVar("Sound_EnableErrorSpeech")
        SetCVar("Sound_EnableErrorSpeech", 1)
    elseif not useGameVoice and addon.db.savedErrorSpeech ~= nil then
        SetCVar("Sound_EnableErrorSpeech", addon.db.savedErrorSpeech)
        addon.db.savedErrorSpeech = nil
    end
end

setmetatable(RACE_ERROR_MAPS, {
    __index = function(t, key)
        local factoryFunc = addon.ERR_MAP_FACTORY[key]

        if factoryFunc then
            t[key] = factoryFunc()
            return t[key]
        end
        return nil
    end
})

local function GetErrorSoundIdFrom(errConst, raceName, gender)
    local raceMap = RACE_ERROR_MAPS[raceName]

    if not raceMap then
        return nil
    end

    local soundId = raceMap[errConst]

    if type(soundId) == "string" then
        return soundId
    elseif soundId then
        return soundId[gender]
    end

    return nil
end

local function HandleErrorMessage(soundId, errorTime)
    if lastIgnoredFailTime == errorTime then
        return
    end

    local currentTime = GetTime()
    if (currentTime - lastGlobalSoundTime) < addon.db.soundCooldown then
        return
    end
    lastGlobalSoundTime = currentTime

    if type(soundId) == "string" then
        PlaySoundFile(soundId, "Dialog")
    else
        PlaySound(soundId, "Dialog", true)
    end
end

local function OnEvent(self, event, ...)
    if event == "UNIT_MODEL_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
        if addon.db then
            addon.UpdateIllusionCVar()
        end
        return
    end

    if not addon.db.enabled then
        return
    end

    if event == "UNIT_SPELLCAST_FAILED" then
        local _, _, spellID = ...
        if IGNORED_SPELL_IDS[spellID] then
            lastIgnoredFailTime = GetTime()
        end
        return
    end

    local _, msg = ...
    if addon.db.eventToggles[msg] == false then
        return
    end

    if addon.db.illusionGameVoice and IsTransformed() then
        return
    end

    local race = IsInVisage() and addon.db.visageRace or addon.db.race
    local soundId = GetErrorSoundIdFrom(msg, race, addon.db.gender)
    if not soundId then
        return
    end

    local errorTime = GetTime()
    C_Timer.After(0, function()
        HandleErrorMessage(soundId, errorTime)
    end)
end

eventListenerFrame:RegisterEvent("UI_ERROR_MESSAGE")
eventListenerFrame:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
eventListenerFrame:RegisterUnitEvent("UNIT_MODEL_CHANGED", "player")
eventListenerFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventListenerFrame:SetScript("OnEvent", OnEvent)
