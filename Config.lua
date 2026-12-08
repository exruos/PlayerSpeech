local addonName, addon = ...
_G[addonName] = addon

local RACE_FILE_TO_KEY = {
    NightElf = "Night Elf",
    Scourge = "Undead",
    BloodElf = "Blood Elf",
    HighmountainTauren = "Highmountain Tauren",
    VoidElf = "Void Elf",
    LightforgedDraenei = "Lightforged Draenei",
    MagharOrc = "Mag'har Orc",
    DarkIronDwarf = "Dark Iron Dwarf",
    KulTiran = "Kul Tiran",
    ZandalariTroll = "Zandalari Troll",
    EarthenDwarf = "Earthen",
    Harronir = "Haranir",
}

local _, raceFile = UnitRace("player")
local raceName = RACE_FILE_TO_KEY[raceFile] or raceFile
local defaultGender = UnitSex("player")
local DEFAULT_VISAGE_RACE = "Dracthyr (Visage)"

local category = Settings.RegisterVerticalLayoutCategory("PlayerSpeech")

local IS_RETAIL = WOW_PROJECT_ID == WOW_PROJECT_MAINLINE
local IS_FOREVER = WOW_PROJECT_CAMELOT ~= nil and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT
local IS_MISTS = WOW_PROJECT_MISTS_CLASSIC ~= nil and WOW_PROJECT_ID == WOW_PROJECT_MISTS_CLASSIC
local IS_TBC = WOW_PROJECT_BURNING_CRUSADE_CLASSIC ~= nil and WOW_PROJECT_ID == WOW_PROJECT_BURNING_CRUSADE_CLASSIC

local SHOWN_IN_CLIENT = {
    all = true,
    tbc = IS_TBC or IS_MISTS or IS_RETAIL,
    mists = IS_MISTS or IS_RETAIL,
    retail = IS_RETAIL,
    forever = IS_FOREVER,
}

local RACE_OPTIONS = {
    { "Human", "all" }, { "Gilnean", "mists" }, { "Dwarf", "all" }, { "Night Elf", "all" },
    { "Night Elf (DH)", "retail" }, { "Gnome", "all" }, { "Draenei", "tbc" }, { "Worgen", "mists" },
    { "Pandaren", "mists" }, { "Orc", "all" }, { "Undead", "all" }, { "Tauren", "all" }, { "Troll", "all" },
    { "Blood Elf", "tbc" }, { "Blood Elf (DH)", "retail" }, { "Goblin", "mists" }, { "Nightborne", "retail" },
    { "Highmountain Tauren", "retail" }, { "Void Elf", "retail" }, { "Lightforged Draenei", "retail" },
    { "Mag'har Orc", "retail" }, { "Dark Iron Dwarf", "retail" }, { "Kul Tiran", "retail" },
    { "Zandalari Troll", "retail" }, { "Mechagnome", "retail" }, { "Vulpera", "retail" }, { "Dracthyr", "retail" },
    { "Dracthyr (Visage)", "retail" }, { "Earthen", "retail" }, { "Haranir", "retail" }, { "Skyborne", "forever" },
}

local races = {}
for _, option in ipairs(RACE_OPTIONS) do
    if SHOWN_IN_CLIENT[option[2]] then
        table.insert(races, option[1])
    end
end

function addon.RegisterVoice(name, factory)
    assert(type(name) == "string", "PlayerSpeech.RegisterVoice: name must be a string")
    assert(type(factory) == "function", "PlayerSpeech.RegisterVoice: factory must be a function")
    assert(not addon.ERR_MAP_FACTORY[name], "PlayerSpeech.RegisterVoice: voice '" .. name .. "' already exists")

    addon.ERR_MAP_FACTORY[name] = factory
    table.insert(races, name)
end

local function InitializeSettings()
    -- SPEECH_ENABLED

    local enableAddonSetting = Settings.RegisterAddOnSetting(
        category,
        "SPEECH_ENABLED",
        "enabled",
        addon.db,
        type(true),
        "Enable Feature",
        true
    )
    Settings.CreateCheckbox(category, enableAddonSetting, "Enable Player Error Speech")

    -- SPEECH_RACE

    local function GetRaceValue()
        for i, race in next, races do
            if race == addon.db.race then
                return race
            end
        end
        return raceName
    end

    local function SetRaceValue(value)
        addon.db.race = value
    end

    local function GetRaceOptions()
        local container = Settings.CreateControlTextContainer()
        for i, race in next, races do
            container:Add(race, race)
        end
        return container:GetData()
    end

    local raceSetting = Settings.RegisterProxySetting(
        category,
        "SPEECH_RACE",
        Settings.VarType.String,
        "Race",
        "Dwarf",
        GetRaceValue,
        SetRaceValue
    )
    Settings.CreateDropdown(category, raceSetting, GetRaceOptions)


    -- SPEECH_GENDER

    local genders = { "Male", "Female" }

    local function GetGenderValue()
        return addon.db.gender or defaultGender
    end

    local function SetGenderValue(value)
        addon.db.gender = value
    end

    local function GetGenderOptions()
        local container = Settings.CreateControlTextContainer()
        for i, g in next, genders do
            container:Add(i + 1, g)
        end
        return container:GetData()
    end

    local genderSetting = Settings.RegisterProxySetting(
        category,
        "SPEECH_GENDER",
        "number",
        "Gender",
        2,
        GetGenderValue,
        SetGenderValue
    )
    Settings.CreateDropdown(category, genderSetting, GetGenderOptions)

    -- SPEECH_VISAGE_RACE

    if raceFile == "Dracthyr" then
        local visageRaceSetting = Settings.RegisterProxySetting(
            category,
            "SPEECH_VISAGE_RACE",
            Settings.VarType.String,
            "Visage Race",
            DEFAULT_VISAGE_RACE,
            function() return addon.db.visageRace end,
            function(value) addon.db.visageRace = value end
        )
        Settings.CreateDropdown(category, visageRaceSetting, GetRaceOptions,
            "Voice used while in Visage form. The Race setting is used in Dracthyr form.")
    end

    -- SPEECH_CVAR_TOGGLE

    local cvarSetting = Settings.RegisterProxySetting(
        category,
        "SPEECH_CVAR_TOGGLE",
        type(true),
        "Error Speech (CVar)",
        false,
        function() return GetCVar("Sound_EnableErrorSpeech") == "1" end,
        function(value) SetCVar("Sound_EnableErrorSpeech", value and 1 or 0) end
    )
    Settings.CreateCheckbox(category, cvarSetting,
        "Toggle Sound_EnableErrorSpeech as found in the default sound options. Should be disabled to prevent overlapping sounds.")

    -- SPEECH_ILLUSION_GAME_VOICE

    local illusionSetting = Settings.RegisterProxySetting(
        category,
        "SPEECH_ILLUSION_GAME_VOICE",
        type(true),
        "Game Voice for Illusions",
        false,
        function() return addon.db.illusionGameVoice end,
        function(value)
            addon.db.illusionGameVoice = value
            addon.UpdateIllusionCVar()
        end
    )
    Settings.CreateCheckbox(category, illusionSetting,
        "While an illusion changes your appearance, let the game play the voice of that race instead. Temporarily enables the CVar above and restores it once the illusion ends.")

    -- SPEECH_COOLDOWN_SLIDER

    do
        local defaultValue = 1.5
        if addon.db.soundCooldown == nil then
            addon.db.soundCooldown = defaultValue
        end

        local setting = Settings.RegisterProxySetting(category, "SPEECH_COOLDOWN", type(1.5), "Sound Cooldown",
            defaultValue,
            function() return addon.db.soundCooldown end,
            function(value) addon.db.soundCooldown = value end
        )

        local minValue, maxValue, step = 0.0, 10.0, 0.1
        local options = Settings.CreateSliderOptions(minValue, maxValue, step)
        options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
            return string.format("%.1f", value) .. "s"
        end)

        Settings.CreateSlider(category, setting, options,
            "Minimum time between playing error sounds. This is to prevent spam when multiple different events are triggered at once.")
    end

    -- SPEECH_EVENT_TOGGLES

    local subcategory, subLayout = Settings.RegisterVerticalLayoutSubcategory(category, "Event Toggles")
    subLayout:AddInitializer(CreateSettingsListSectionHeaderInitializer(
        "You can find the correct one by searching for the red error message\n" ..
        "displayed and entering it into the search box in the top-right corner."
    ))

    local factory = addon.ERR_MAP_FACTORY["Human"]

    if factory then
        local map = factory()

        local function SetAllEvents(state)
            for errConst, _ in pairs(map) do
                addon.db.eventToggles[errConst] = state
                local safeId = "SPEECH_EVENT_" .. tostring(errConst):gsub("%W", "_"):upper()
                local setting = Settings.GetSetting(safeId)
                if setting then
                    setting:SetValue(state)
                end
            end
        end

        local enableAllInit = CreateSettingsButtonInitializer(
            "",
            "Enable all",
            function() SetAllEvents(true) end,
            "Check all event boxes.",
            true
        )
        subLayout:AddInitializer(enableAllInit)

        local disableAllInit = CreateSettingsButtonInitializer(
            "",
            "Disable all",
            function() SetAllEvents(false) end,
            "Uncheck all event boxes.",
            true
        )
        subLayout:AddInitializer(disableAllInit)

        for errConst, _ in pairs(map) do
            local displayName = errConst
            if errConst == "%s" then
                displayName = "Out of Ammunition"
            end

            local safeId = "SPEECH_EVENT_" .. tostring(errConst):gsub("%W", "_"):upper()

            if not Settings.GetSetting(safeId) then
                if addon.db.eventToggles[errConst] == nil then
                    addon.db.eventToggles[errConst] = true
                end

                local currentErr = errConst
                local function GetEventValue() return addon.db.eventToggles[currentErr] end
                local function SetEventValue(value) addon.db.eventToggles[currentErr] = value end

                local eventSetting = Settings.RegisterProxySetting(
                    subcategory,
                    safeId,
                    type(true),
                    displayName,
                    true,
                    GetEventValue,
                    SetEventValue
                )
                Settings.CreateCheckbox(subcategory, eventSetting, displayName)
            end
        end
    end

    Settings.RegisterAddOnCategory(category)
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event, name)
    if event == "PLAYER_LOGIN" then
        -- Checked here since custom voices only register once their companion addon has loaded
        if not tContains(races, addon.db.race) then addon.db.race = raceName end
        if not tContains(races, addon.db.visageRace) then addon.db.visageRace = DEFAULT_VISAGE_RACE end
    elseif name == addonName then
        PlayerSpeechDB = PlayerSpeechDB or {}
        addon.db = PlayerSpeechDB

        -- Set Defaults
        if addon.db.enabled == nil then addon.db.enabled = true end
        if addon.db.race == nil then addon.db.race = raceName end
        if addon.db.gender == nil then addon.db.gender = defaultGender end
        if addon.db.visageRace == nil then addon.db.visageRace = DEFAULT_VISAGE_RACE end
        addon.db.visage = nil -- replaced by visageRace
        if addon.db.illusionGameVoice == nil then addon.db.illusionGameVoice = false end
        if addon.db.eventToggles == nil then addon.db.eventToggles = {} end

        InitializeSettings()
    end
end)
