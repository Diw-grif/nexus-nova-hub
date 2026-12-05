local NX = {} -- overflow table for top-level variables (Luau limit: 200 locals per function)
    -- ================================================================
--  API-КЛЮЧИ — В КОДЕ НЕ ХРАНЯТСЯ
--  Каждый игрок вводит свои ключи один раз: Settings → API KEYS.
--  Они сохраняются в файле NEXUS_X_NOVA_keys.json на его устройстве.
-- ================================================================
NX.RSCRIPTS_API_KEY       = "" -- вводится в Settings → API KEYS и хранится только на устройстве
NX.RBX_SCRIPTS_API_KEY    = "" -- вводится в Settings → API KEYS
NX.OPENVERSE_ACCESS_TOKEN = "" -- вводится в Settings → API KEYS (необязательно)
-- Необязательные Roblox Audio Asset ID для кликов по темам (только разрешённые вами аудио).
NX.GOLDEN_CLICK_SOUND_ID  = "113397864512278"
NX.PHOENIX_CLICK_SOUND_ID = "18202483174"
NX.CARBON_CLICK_SOUND_ID  = "958120197"
NX.NEON_CLICK_SOUND_ID    = "100786921249491"
-- ScriptBlox is public; RScripts and RBX may use their configured API credentials.
-- ================================================================

--[[
    NEXUS X NOVA 6.1 PROTOTYPE • Unified Luau UI
    Two presentation modes over one shared data/settings model.

    Core systems:
      * NEXUS + NOVA navigation, remembered tabs and split-shutter transitions
      * 25 built-in visual themes, native textures and Creative Studio presets
      * Personal Library + Collections, favorites, tags, notes and version snapshots
      * Source viewer/editor and non-executing source inspector
      * Unified ScriptBlox, RScripts and RBX (rblxscripts.net) search with trending/filter support
      * Draggable edge Dock, responsive layout, command palette and session bookmarks
      * Bounded diagnostics, explicit loading actions and resource cleanup
      * Existing client HTTP/loadstring handoff retained; no injector or bypass added

    Persistence uses the environment's file functions when available.
    Remote code is never executed automatically; the user must press LOAD.
]]

NX.VERSION = "6.2 • MAILBOX + OPENVERSE TOKEN REMINDER"
NX.SETTINGS_FILE = "NEXUS_UI_settings.json"
NX.LOAD_TIMEOUT = 20 -- seconds
NX.MAX_LOG = 80
pcall(function() math.randomseed(os.time()) end)

------------------------------------------------------------------ services
local Players = game:GetService("Players")
NX.TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
NX.RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
NX.Stats = game:GetService("Stats")

local player = Players.LocalPlayer
if not player then return end
NX.playerGui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 10)
if not NX.playerGui then return end

-- single instance: clean the previous run
NX.okEnv, NX.genv = pcall(function() return getgenv() end)
local ENV = (NX.okEnv and type(NX.genv) == "table") and NX.genv or _G
-- Stage 17 shared runtime ownership: NEXUS and ONYX cannot leave two shells alive.
NX.STAGE17_SHARED_KEY = "__NEXUS_ONYX_STAGE17_CLEANUP"
NX.previousStage17Cleanup = ENV[NX.STAGE17_SHARED_KEY]
if type(NX.previousStage17Cleanup) == "function" then pcall(NX.previousStage17Cleanup) end
if type(ENV.__NEXUS_CLEANUP) == "function" then pcall(ENV.__NEXUS_CLEANUP) end
NX.oldGui = NX.playerGui:FindFirstChild("NEXUS_UI")
if NX.oldGui then NX.oldGui:Destroy() end

------------------------------------------------------------------ scripts DB
NX.SCRIPTS = {
    {name = "VORTEX HUB",      url = "https://pastefy.app/y5y0PmhU/raw"},
    {name = "LEVIUS",          url = "https://pastefy.app/3bpJ7dXo/raw"},
    {name = "RESONANCE v2.10", url = "https://raw.githubusercontent.com/kz6v/Resources-2.10/main/resonance-v2.10.lua"},
    {name = "XOCU",            url = "https://scriptblox.com/raw/Fling-Things-and-People-FTAP-Xocu-Hub-234093"},
    {name = "AIM MINI MENU",   note = "PC widget", url = "https://scriptblox.com/raw/Fling-Things-and-People-FTAP-aim-mini-menu-cheats-237004"},
    {name = "ENDORIS",         url = "https://raw.githubusercontent.com/huhhunter777-eng/Endoris/refs/heads/main/endoris.lua"},
    {name = "SIVATIRE",        note = "aka SAVITAR", url = "https://raw.githubusercontent.com/sixjdnesmsjnajsn-cmd/sivatire/refs/heads/main/sivatire.lua"},
    {name = "KENTO HUB",       url = "https://scriptblox.com/raw/Fling-Things-and-People-KentoHubToyMod-234110"},
    {name = "REVENGE",         url = "https://raw.githubusercontent.com/sixjdnesmsjnajsn-cmd/Revenge/refs/heads/main/revengeopensourse.lua"},
}
table.sort(NX.SCRIPTS, function(a, b) return a.name < b.name end)

------------------------------------------------------------------ settings
local S = {language = "EN", textureEnabled = true, textureStrength = 0.22, animations = true, compact = false, notifications = true, glow = true, lowEffects = false, accent = 1, theme = 27, nexusTheme = 27, favorites = {}, mode = "NEXUS", novaTheme = "Golden", collections = {}, customColor = "#8B5CF6", backgroundAsset = "", dockSide = "left", dockPreference = "left", dockOffset = 0.5, hiddenLibrary = {}, glowIntensity = 0.6,
    modePageNexus = "Home", modePageNova = "NOVA Creator", collectionHistory = {},
    themeHistory = {}, uiTransparency = 0, uiScale = 1, blur = 0, cornerRadius = 13,
    borderThickness = 1, animationSpeed = 1, font = "Gotham", reduceEffects = false,
    collectionSort = "Newest", collectionQuery = "", customThemes = {}, customGradient = {}, errorHistory = {}, deletedCollections = {},
    onboardingComplete = false, savedFixPrompts = {}, uiPreset = "Auto",
    messageCenter = {}, messageUnread = 0}
NX.canFS = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"

-- API keys: loaded from a file on this device, never stored in the script.
-- Only a setter/status API is exposed (no getter), via ENV.__NEXUS_KEYAPI.
do
    local KEYS_FILE = "NEXUS_X_NOVA_keys.json"
    local SLOTS = {rscripts = true, rbx = true, openverse = true}
    local stored = {}
    if NX.canFS then
        pcall(function()
            if isfile(KEYS_FILE) then
                local d = HttpService:JSONDecode(readfile(KEYS_FILE))
                if type(d) == "table" then
                    for slot in pairs(SLOTS) do
                        if type(d[slot]) == "string" then stored[slot] = d[slot] end
                    end
                end
            end
        end)
    end
    local function applyKeys()
        NX.RSCRIPTS_API_KEY = stored.rscripts or ""
        NX.RBX_SCRIPTS_API_KEY = stored.rbx or ""
        NX.OPENVERSE_ACCESS_TOKEN = stored.openverse or ""
    end
    applyKeys()
    ENV.__NEXUS_KEYAPI = {
        set = function(slot, value)
            if not SLOTS[slot] then return false, "unknown key slot" end
            value = tostring(value or ""):gsub("[%s\"']", "")
            if #value > 300 then return false, "key is too long" end
            local previous = stored[slot]
            stored[slot] = value ~= "" and value or nil
            applyKeys()
            local function ovHook() if slot == "openverse" and value ~= "" and NX.onOvTokenSaved then pcall(NX.onOvTokenSaved) end end
            if not NX.canFS then ovHook(); return true, "saved for this session only (no file API)" end
            local ok, encoded = pcall(function() return HttpService:JSONEncode(stored) end)
            local wrote = ok and pcall(function() writefile(KEYS_FILE, encoded) end)
            if not wrote then
                stored[slot] = previous; applyKeys()
                return false, "could not write the key file"
            end
            ovHook()
            return true
        end,
        status = function(slot)
            local v = stored[slot]
            if not v or v == "" then return "not set" end
            return "saved  ••••" .. v:sub(-4)
        end,
    }
end

function NX.jsonSafe(v, depth)
    depth = depth or 0
    local t = typeof(v)
    if t == "string" or t == "boolean" then return v end
    if t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return nil end
        return v
    end
    if t == "table" and depth < 8 then
        local out = {}
        if #v > 0 then
            for i = 1, #v do
                local sx = NX.jsonSafe(v[i], depth + 1)
                if sx ~= nil then out[#out + 1] = sx end
            end
        else
            for k, x in pairs(v) do
                if type(k) == "string" then
                    local sx = NX.jsonSafe(x, depth + 1)
                    if sx ~= nil then out[k] = sx end
                end
            end
        end
        return out
    end
    return nil
end

function NX.saveSettings()
    if not NX.canFS then return false end
    local ok, encoded = pcall(function() return HttpService:JSONEncode(NX.jsonSafe(S)) end)
    if not ok then return false end
    local wrote = pcall(function() writefile(NX.SETTINGS_FILE, encoded) end)
    if not wrote then return false end
    local verified, saved = pcall(function() return readfile(NX.SETTINGS_FILE) end)
    return verified and saved == encoded
end
NX.saveQueued = false
local function saveSoon()
    if NX.saveQueued then return end
    NX.saveQueued = true
    task.delay(1, function() NX.saveQueued = false; NX.saveSettings() end)
end
if NX.canFS then
    pcall(function()
        if isfile(NX.SETTINGS_FILE) then
            local data = HttpService:JSONDecode(readfile(NX.SETTINGS_FILE))
            if type(data) == "table" then
                for _, k in ipairs({"animations", "compact", "notifications", "glow", "lowEffects"}) do
                    if type(data[k]) == "boolean" then S[k] = data[k] end
                end
                if type(data.accent) == "number" then S.accent = data.accent end
                if type(data.theme) == "number" then S.theme = data.theme end
                if type(data.nexusTheme) == "number" then S.nexusTheme = data.nexusTheme end
                if type(data.favorites) == "table" then S.favorites = data.favorites end
                if data.mode == "NEXUS" or data.mode == "NOVA" then S.mode = data.mode end
                if type(data.onyxCoreEnabled) == "boolean" then S.onyxCoreEnabled = data.onyxCoreEnabled end
                if type(data.novaTheme) == "string" then S.novaTheme = data.novaTheme end
                if type(data.collections) == "table" then S.collections = data.collections end
                if type(data.customColor) == "string" then S.customColor = data.customColor end
                if type(data.backgroundAsset) == "string" then S.backgroundAsset = data.backgroundAsset end
                if data.dockSide == "left" or data.dockSide == "right" then S.dockSide = data.dockSide end
                if data.dockPreference == "left" or data.dockPreference == "right" or data.dockPreference == "random" then S.dockPreference = data.dockPreference end
                if type(data.hiddenLibrary) == "table" then S.hiddenLibrary = data.hiddenLibrary end
                if type(data.dockOffset) == "number" then S.dockOffset = math.clamp(data.dockOffset, 0.1, 0.9) end
                if type(data.glowIntensity) == "number" then S.glowIntensity = math.clamp(data.glowIntensity,0,1) end
                if type(data.modePageNexus) == "string" then S.modePageNexus = data.modePageNexus end
                if type(data.modePageNova) == "string" then S.modePageNova = data.modePageNova end
                if type(data.collectionHistory) == "table" then S.collectionHistory = data.collectionHistory end
                if type(data.themeHistory) == "table" then S.themeHistory = data.themeHistory end
                if type(data.uiTransparency) == "number" then S.uiTransparency = math.clamp(data.uiTransparency, 0, 0.45) end
                if type(data.uiScale) == "number" then S.uiScale = math.clamp(data.uiScale, 0.65, 1.15) end
                if type(data.menuAnimation) == "number" then S.menuAnimation = math.clamp(math.floor(data.menuAnimation), 1, 10) end
                if type(data.miniPositionX) == "number" then S.miniPositionX = math.clamp(data.miniPositionX, 0.02, 0.98) end
                if type(data.miniPositionY) == "number" then S.miniPositionY = math.clamp(data.miniPositionY, 0.05, 0.95) end
                if type(data.messageCenter) == "table" then S.messageCenter = data.messageCenter end
                if type(data.messageUnread) == "number" then S.messageUnread = math.clamp(math.floor(data.messageUnread), 0, 100) end
                if type(data.ovNextAlert) == "number" then S.ovNextAlert = data.ovNextAlert end
                if type(data.ovEmail) == "string" then S.ovEmail = data.ovEmail end
                for k, v in pairs(data) do
                    if type(k) == "string" and k:sub(1, 9) == "espStudio" and k ~= "espStudioEnabled"
                        and k ~= "espStudioTargets" and k ~= "espStudioTargetMode"
                        and (type(v) == "number" or type(v) == "boolean" or type(v) == "string") then
                        S[k] = v
                    end
                end
                if type(data.blur) == "number" then S.blur = math.clamp(data.blur, 0, 24) end
                if type(data.cornerRadius) == "number" then S.cornerRadius = math.clamp(data.cornerRadius, 4, 24) end
                if type(data.borderThickness) == "number" then S.borderThickness = math.clamp(data.borderThickness, 0, 3) end
                if type(data.animationSpeed) == "number" then S.animationSpeed = math.clamp(data.animationSpeed, 0.5, 1.5) end
                if type(data.font) == "string" then S.font = data.font end
                if type(data.reduceEffects) == "boolean" then S.reduceEffects = data.reduceEffects end
                if type(data.collectionSort) == "string" then S.collectionSort = data.collectionSort end
                if type(data.customThemes) == "table" then S.customThemes = data.customThemes end
                if type(data.customGradient) == "table" then S.customGradient = data.customGradient end
        if type(data.language) == "string" and ({EN=true,RU=true,UK=true,ES=true,FR=true,DE=true,PT=true,TR=true})[data.language] then S.language = data.language end
        if type(data.textureEnabled) == "boolean" then S.textureEnabled = data.textureEnabled end
        if type(data.textureStrength) == "number" then S.textureStrength = math.clamp(data.textureStrength, 0, 0.6) end
        if type(data.rivalsWorkspaceNote) == "string" then S.rivalsWorkspaceNote = data.rivalsWorkspaceNote end
                if type(data.errorHistory) == "table" then S.errorHistory = data.errorHistory end
                if type(data.deletedCollections) == "table" then S.deletedCollections = data.deletedCollections end
                if type(data.onboardingComplete) == "boolean" then S.onboardingComplete = data.onboardingComplete end
                if type(data.savedFixPrompts) == "table" then S.savedFixPrompts = data.savedFixPrompts end
            end
        end
    end)
end

------------------------------------------------------------------ theme
NX.ACCENTS = {
    {"Violet", Color3.fromRGB(151, 106, 255)},
    {"Blue",   Color3.fromRGB(88, 166, 255)},
    {"Mint",   Color3.fromRGB(100, 224, 166)},
    {"Rose",   Color3.fromRGB(255, 105, 160)},
    {"Amber",  Color3.fromRGB(255, 184, 82)},
    {"Cyan",   Color3.fromRGB(80, 220, 235)},
}

-- Ten built-in palettes. Backgrounds use native Roblox gradients/assets only.
NX.THEMES = {
    {"Midnight", Color3.fromRGB(14, 20, 34), Color3.fromRGB(23, 34, 54), Color3.fromRGB(33, 48, 73), Color3.fromRGB(238, 245, 255), Color3.fromRGB(145, 164, 190), Color3.fromRGB(105, 170, 255)},
    {"Nebula",   Color3.fromRGB(22, 15, 36), Color3.fromRGB(36, 25, 57), Color3.fromRGB(53, 36, 77), Color3.fromRGB(247, 239, 255), Color3.fromRGB(183, 162, 207), Color3.fromRGB(181, 125, 255)},
    {"Emerald",  Color3.fromRGB(13, 29, 26), Color3.fromRGB(21, 44, 38), Color3.fromRGB(30, 60, 51), Color3.fromRGB(231, 250, 241), Color3.fromRGB(143, 185, 164), Color3.fromRGB(75, 211, 151)},
    {"Crimson",  Color3.fromRGB(30, 15, 22), Color3.fromRGB(48, 22, 34), Color3.fromRGB(68, 31, 45), Color3.fromRGB(255, 239, 243), Color3.fromRGB(198, 151, 163), Color3.fromRGB(255, 91, 126)},
    {"Arctic",   Color3.fromRGB(13, 27, 35), Color3.fromRGB(20, 44, 56), Color3.fromRGB(29, 62, 77), Color3.fromRGB(232, 250, 255), Color3.fromRGB(145, 187, 200), Color3.fromRGB(73, 211, 235)},
    {"Golden",   Color3.fromRGB(32, 25, 14), Color3.fromRGB(50, 38, 20), Color3.fromRGB(70, 53, 27), Color3.fromRGB(255, 247, 225), Color3.fromRGB(194, 172, 129), Color3.fromRGB(255, 190, 75)},
    {"Sakura",   Color3.fromRGB(33, 19, 33), Color3.fromRGB(53, 29, 52), Color3.fromRGB(72, 39, 70), Color3.fromRGB(255, 240, 252), Color3.fromRGB(199, 157, 190), Color3.fromRGB(244, 139, 207)},
    {"Carbon",   Color3.fromRGB(18, 19, 22), Color3.fromRGB(31, 33, 38), Color3.fromRGB(44, 47, 54), Color3.fromRGB(242, 244, 247), Color3.fromRGB(157, 163, 174), Color3.fromRGB(176, 185, 199)},
    {"Sunset",   Color3.fromRGB(34, 21, 17), Color3.fromRGB(54, 31, 24), Color3.fromRGB(75, 42, 31), Color3.fromRGB(255, 242, 230), Color3.fromRGB(205, 164, 142), Color3.fromRGB(255, 139, 83)},
    {"Toxic",    Color3.fromRGB(18, 25, 15), Color3.fromRGB(29, 40, 23), Color3.fromRGB(41, 56, 30), Color3.fromRGB(242, 255, 225), Color3.fromRGB(165, 190, 140), Color3.fromRGB(167, 235, 65)},
    {"NOVA Golden", Color3.fromRGB(29, 23, 14), Color3.fromRGB(47, 37, 21), Color3.fromRGB(68, 52, 27), Color3.fromRGB(255, 244, 215), Color3.fromRGB(195, 171, 126), Color3.fromRGB(245, 190, 55)},
    {"NOVA Phoenix", Color3.fromRGB(32, 16, 17), Color3.fromRGB(54, 24, 25), Color3.fromRGB(78, 32, 30), Color3.fromRGB(255, 239, 226), Color3.fromRGB(211, 157, 139), Color3.fromRGB(255, 104, 55)},
    {"NOVA Carbon", Color3.fromRGB(17, 18, 21), Color3.fromRGB(32, 34, 39), Color3.fromRGB(48, 51, 58), Color3.fromRGB(244, 245, 247), Color3.fromRGB(161, 166, 176), Color3.fromRGB(195, 202, 214)},
    {"Abyss", Color3.fromRGB(10, 20, 33), Color3.fromRGB(15, 34, 53), Color3.fromRGB(23, 53, 75), Color3.fromRGB(228, 246, 255), Color3.fromRGB(133, 177, 201), Color3.fromRGB(55, 190, 225)},
    {"Amethyst", Color3.fromRGB(25, 15, 37), Color3.fromRGB(42, 24, 62), Color3.fromRGB(62, 35, 87), Color3.fromRGB(247, 235, 255), Color3.fromRGB(183, 155, 205), Color3.fromRGB(190, 120, 255)},
    {"Jade", Color3.fromRGB(13, 30, 24), Color3.fromRGB(21, 48, 36), Color3.fromRGB(30, 66, 48), Color3.fromRGB(232, 255, 241), Color3.fromRGB(147, 190, 164), Color3.fromRGB(91, 220, 145)},
    {"Inferno", Color3.fromRGB(34, 15, 11), Color3.fromRGB(56, 24, 15), Color3.fromRGB(81, 34, 19), Color3.fromRGB(255, 241, 225), Color3.fromRGB(207, 155, 128), Color3.fromRGB(255, 112, 52)},
    {"Glacier", Color3.fromRGB(14, 27, 41), Color3.fromRGB(21, 45, 66), Color3.fromRGB(30, 65, 88), Color3.fromRGB(235, 250, 255), Color3.fromRGB(157, 190, 207), Color3.fromRGB(105, 205, 255)},
    {"Aurora", Color3.fromRGB(13, 24, 33), Color3.fromRGB(22, 40, 53), Color3.fromRGB(34, 59, 73), Color3.fromRGB(234, 255, 250), Color3.fromRGB(151, 190, 183), Color3.fromRGB(88, 232, 196)},
    {"Obsidian", Color3.fromRGB(15, 15, 19), Color3.fromRGB(27, 27, 34), Color3.fromRGB(40, 41, 51), Color3.fromRGB(245, 245, 250), Color3.fromRGB(160, 162, 178), Color3.fromRGB(135, 145, 190)},
    {"Coral", Color3.fromRGB(34, 18, 22), Color3.fromRGB(54, 28, 34), Color3.fromRGB(77, 40, 47), Color3.fromRGB(255, 241, 239), Color3.fromRGB(204, 160, 157), Color3.fromRGB(255, 130, 130)},
    {"Titanium", Color3.fromRGB(21, 25, 30), Color3.fromRGB(34, 41, 49), Color3.fromRGB(48, 57, 67), Color3.fromRGB(239, 246, 252), Color3.fromRGB(157, 174, 190), Color3.fromRGB(133, 190, 218)},
    {"Electric", Color3.fromRGB(12, 17, 35), Color3.fromRGB(20, 28, 54), Color3.fromRGB(30, 42, 78), Color3.fromRGB(239, 244, 255), Color3.fromRGB(148, 166, 207), Color3.fromRGB(73, 127, 255)},
    {"Lavender", Color3.fromRGB(28, 22, 39), Color3.fromRGB(44, 34, 61), Color3.fromRGB(62, 48, 83), Color3.fromRGB(249, 242, 255), Color3.fromRGB(188, 170, 207), Color3.fromRGB(190, 150, 255)},
    {"Copper", Color3.fromRGB(32, 22, 17), Color3.fromRGB(52, 34, 25), Color3.fromRGB(73, 47, 33), Color3.fromRGB(255, 244, 231), Color3.fromRGB(202, 166, 137), Color3.fromRGB(224, 139, 83)},
    {"Polar Night", Color3.fromRGB(13, 22, 30), Color3.fromRGB(20, 34, 46), Color3.fromRGB(29, 48, 63), Color3.fromRGB(232, 247, 255), Color3.fromRGB(145, 177, 196), Color3.fromRGB(110, 211, 235)},
    {"Pearl Light", Color3.fromRGB(239, 243, 249), Color3.fromRGB(250, 252, 255), Color3.fromRGB(228, 235, 245), Color3.fromRGB(35, 45, 64), Color3.fromRGB(105, 118, 139), Color3.fromRGB(91, 126, 235)},
}
S.accent = math.clamp(math.floor(S.accent), 1, #NX.ACCENTS)

local C = {
    bg = Color3.fromRGB(12, 14, 22), panel = Color3.fromRGB(22, 25, 36), tile = Color3.fromRGB(30, 34, 48),
    text = Color3.fromRGB(240, 240, 248), muted = Color3.fromRGB(156, 161, 180),
    green = Color3.fromRGB(100, 224, 166), warn = Color3.fromRGB(255, 196, 90), error = Color3.fromRGB(235, 90, 100),
    accent = NX.ACCENTS[S.accent][2],
}

S.theme = math.clamp(math.floor(tonumber(S.theme) or 1), 1, #NX.THEMES)

local gui
local baseColor = setmetatable({}, {__mode = "k"})
NX.accentFns = {}
local function onAccent(fn) NX.accentFns[#NX.accentFns + 1] = fn; pcall(fn) end
function NX.bindAccent(obj, prop) onAccent(function() obj[prop] = C.accent end) end
function NX.setCustomAccent(color)
    local previousAccent = C.accent
    C.accent = color
    for obj, before in pairs(baseColor) do
        if before == previousAccent then
            baseColor[obj] = color
            pcall(function() obj.BackgroundColor3 = color end)
        end
    end
    if gui then
        for _,obj in ipairs(gui:GetDescendants()) do
            if obj:IsA("UIStroke") and obj:GetAttribute("NexusAccent") then obj.Color=color end
        end
    end
    for _,fn in ipairs(NX.accentFns) do pcall(fn) end
end

function NX.setAccent(i)
    S.accent = i
    NX.setCustomAccent(NX.ACCENTS[i][2])
    saveSoon()
end

NX.themeRefresh = nil
local refreshTexture
function NX.setTheme(i)
    i = math.clamp(math.floor(tonumber(i) or 1), 1, #NX.THEMES)
    local old = {bg = C.bg, panel = C.panel, tile = C.tile, text = C.text, muted = C.muted, accent = C.accent}
    local t = NX.THEMES[i]
    S.theme = i
    if S.mode ~= "NOVA" then S.nexusTheme = i end
    C.bg, C.panel, C.tile, C.text, C.muted, C.accent = t[2], t[3], t[4], t[5], t[6], t[7]
    for obj, before in pairs(baseColor) do
        for key, oldColor in pairs(old) do
            if before == oldColor then
                baseColor[obj] = C[key]
                pcall(function() obj.BackgroundColor3 = C[key] end)
                break
            end
        end
    end
    -- Recolor existing GUI objects by matching their previous palette values.
    if gui then
        for _, obj in ipairs(gui:GetDescendants()) do
            for _, prop in ipairs({"BackgroundColor3", "TextColor3", "ImageColor3", "Color"}) do
                local ok, value = pcall(function() return obj[prop] end)
                if ok and typeof(value) == "Color3" then
                    for key, before in pairs(old) do
                        if value == before then
                            local after = C[key]
                            pcall(function() obj[prop] = after end)
                            if prop == "BackgroundColor3" and baseColor then baseColor[obj] = after end
                            break
                        end
                    end
                end
            end
        end
    end
    if gui then for _,obj in ipairs(gui:GetDescendants()) do
        if obj:IsA("UIStroke") and obj:GetAttribute("NexusAccent") then obj.Color=C.accent end
    end end
    for _, fn in ipairs(NX.accentFns) do pcall(fn) end
    if NX.themeRefresh then pcall(NX.themeRefresh) end
    if refreshTexture then pcall(refreshTexture) end
    saveSoon()
end

------------------------------------------------------------------ lifecycle
local alive = true
local activeClickSound
NX.conns = {}
NX.stopNovaFxForMode = nil
local function track(c) NX.conns[#NX.conns + 1] = c; return c end
function NX.cleanup()
    if not alive then return end
    alive = false
    for _, c in ipairs(NX.conns) do pcall(function() c:Disconnect() end) end
    table.clear(NX.conns)
    if activeClickSound then pcall(function() activeClickSound:Stop(); activeClickSound:Destroy() end); activeClickSound=nil end
    if NX.stopNovaFxForMode then pcall(NX.stopNovaFxForMode) end
    pcall(function()
        local Lighting = game:GetService("Lighting")
        local blur = Lighting:FindFirstChild("NEXUS_NOVA_UIBlur")
        if blur then blur:Destroy() end
    end)
    if gui then pcall(function() gui:Destroy() end) end
    if ENV.__NEXUS_CLEANUP == NX.cleanup then ENV.__NEXUS_CLEANUP = nil end
end

------------------------------------------------------------------ helpers
local function make(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
        -- Keep text inside its own bounds on narrow phone/tablet layouts.
        if props.TextWrapped == nil then o.TextWrapped = true end
        -- Fixed TextSize is sharper than TextScaled on mobile. Let wrapping/truncation
        -- handle content; never shrink every label independently to an unreadable size.
        o.TextScaled = false
        -- Overlap guard: fixed-size text is cut with "…" instead of drawing over its neighbours.
        if props.TextTruncate == nil and props.AutomaticSize == nil and props.MultiLine ~= true
            and not (typeof(props.Size) == "UDim2" and props.Size.Y.Scale == 0 and props.Size.Y.Offset == 0) then
            o.TextTruncate = Enum.TextTruncate.AtEnd
        end
        local maxText = tonumber(props.TextSize) or 14
        local constraint = Instance.new("UITextSizeConstraint")
        constraint.MinTextSize = math.max(8, math.min(9, maxText))
        constraint.MaxTextSize = math.max(constraint.MinTextSize, maxText)
        constraint.Parent = o
    end
    o.Parent = parent
    return o
end
local function round(o, r)
    local x = Instance.new("UICorner"); x.CornerRadius = UDim.new(0, r); x.Parent = o; return x
end
local function stroke(o, color, tr, th)
    local s = Instance.new("UIStroke")
    s.Color = color; s.Transparency = tr; s.Thickness = th
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = o
    return s
end
local function accentStroke(o, tr, th)
    local s = stroke(o, C.accent, tr, th)
    pcall(function() s:SetAttribute("NexusAccent", true) end)
    return s
end
local function pad(o, l, r, t, b)
    local p = Instance.new("UIPadding")
    p.PaddingLeft = UDim.new(0, l or 0); p.PaddingRight = UDim.new(0, r or 0)
    p.PaddingTop = UDim.new(0, t or 0); p.PaddingBottom = UDim.new(0, b or 0)
    p.Parent = o
end
local function list(o, padding, dir)
    local l = Instance.new("UIListLayout")
    l.Padding = UDim.new(0, padding or 8); l.SortOrder = Enum.SortOrder.LayoutOrder
    if dir then l.FillDirection = dir end
    l.Parent = o
    return l
end
local function trim(s) return (tostring(s):gsub("^%s+", ""):gsub("%s+$", "")) end
local function short(s, n)
    s = tostring(s):match("^[^\n]*") or ""
    n = n or 70
    if #s > n then s = s:sub(1, n - 3) .. "..." end
    return s
end

local function tween(o, t, props, style, dir)
    if not S.animations or S.lowEffects then
        for k, v in pairs(props) do pcall(function() o[k] = v end) end
        return nil
    end
    local ok, tw = pcall(function()
        return NX.TweenService:Create(o, TweenInfo.new(t / math.max(0.5, tonumber(S.animationSpeed) or 1), style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
    end)
    if ok and tw then tw:Play(); return tw end
end

NX.orderN = 0
function NX.nextOrder() NX.orderN += 1; return NX.orderN end

------------------------------------------------------------------ gui root
gui = make("ScreenGui", {Name = "NEXUS_UI", ResetOnSpawn = false, IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 50}, NX.playerGui)
ENV.__NEXUS_CLEANUP = NX.cleanup
gui.AncestryChanged:Connect(function() if not gui.Parent then NX.cleanup() end end)

-- Electric Aurora loader: asynchronous task flow, draggable panel and compact corner state.
local executeOverlay, executePanel, executeStatus, executeTitle, executeBars = nil, nil, nil, nil, {}
NX.executeCompact, NX.executeMinimize, NX.executeRestore = nil, nil, nil
NX.executePanelPosition = UDim2.fromScale(.5,.5)
NX.executeDragging, NX.executeDragStart, NX.executeStartPosition = false, nil, nil
NX.executeDragInput = nil
function NX.ensureExecuteOverlay()
    if executeOverlay and executeOverlay.Parent then return end
    executeOverlay = make("Frame",{Name="ElectricAuroraLoading",Size=UDim2.fromScale(1,1),
        BackgroundColor3=Color3.fromRGB(7,13,25),BackgroundTransparency=.12,BorderSizePixel=0,
        Visible=false,ZIndex=300},gui)
    executePanel = make("Frame",{Name="LoaderPanel",AnchorPoint=Vector2.new(.5,.5),Position=NX.executePanelPosition,
        Size=UDim2.new(0,math.min(390,math.max(280,gui.AbsoluteSize.X-32)),0,190),
        BackgroundColor3=Color3.fromRGB(15,27,43),BackgroundTransparency=.04,BorderSizePixel=0,ZIndex=301},executeOverlay)
    round(executePanel,18); stroke(executePanel,Color3.fromRGB(80,210,210),.35,1.3)
    executeTitle = make("TextLabel",{BackgroundTransparency=1,Position=UDim2.new(0,18,0,22),
        Size=UDim2.new(1,-78,0,28),Text="NEXUS X NOVA",TextColor3=Color3.fromRGB(236,249,255),
        Font=Enum.Font.GothamBold,TextSize=19,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=302},executePanel)
    NX.executeMinimize = make("TextButton",{Name="MinimizeLoading",AnchorPoint=Vector2.new(1,0),
        Position=UDim2.new(1,-12,0,13),Size=UDim2.fromOffset(30,28),BackgroundColor3=Color3.fromRGB(35,58,75),
        Text="—",TextColor3=Color3.fromRGB(225,245,255),Font=Enum.Font.GothamBold,TextSize=17,
        BorderSizePixel=0,AutoButtonColor=false,ZIndex=303},executePanel)
    round(NX.executeMinimize,8)
    make("TextLabel",{BackgroundTransparency=1,Position=UDim2.new(0,18,0,51),
        Size=UDim2.new(1,-36,0,18),Text="ELECTRIC AURORA • COSMIC LOADING",TextColor3=Color3.fromRGB(103,225,207),
        Font=Enum.Font.GothamMedium,TextSize=9,ZIndex=302},executePanel)
    executeStatus = make("TextLabel",{BackgroundTransparency=1,Position=UDim2.new(0,18,0,83),
        Size=UDim2.new(1,-36,0,22),Text="Initializing...",TextColor3=Color3.fromRGB(196,213,229),
        Font=Enum.Font.Gotham,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=302},executePanel)
    for i=1,3 do
        local bar=make("Frame",{Position=UDim2.new(0,18+(i-1)*((math.min(390,math.max(280,gui.AbsoluteSize.X-32))-60)/3),0,126),
            Size=UDim2.new(0,(math.min(390,math.max(280,gui.AbsoluteSize.X-32))-72)/3,0,4),
            BackgroundColor3=({Color3.fromRGB(80,225,190),Color3.fromRGB(90,165,255),Color3.fromRGB(169,130,255)})[i],
            BorderSizePixel=0,ZIndex=302},executePanel)
        round(bar,3); executeBars[i]=bar
    end
    make("TextLabel",{BackgroundTransparency=1,Position=UDim2.new(0,18,0,145),
        Size=UDim2.new(1,-36,0,20),Text="Loading runs in the background • you can minimize this panel",
        TextColor3=Color3.fromRGB(117,145,164),Font=Enum.Font.Gotham,TextSize=9,ZIndex=302},executePanel)

    NX.executeCompact = make("TextButton",{Name="CompactLoadingIndicator",AnchorPoint=Vector2.new(0,0),
        Position=UDim2.new(0,14,0,14),Size=UDim2.fromOffset(174,38),BackgroundColor3=Color3.fromRGB(15,27,43),
        Text="LOADING…  •  SHOW",TextColor3=Color3.fromRGB(225,245,255),Font=Enum.Font.GothamMedium,
        TextSize=10,TextTruncate=Enum.TextTruncate.AtEnd,BorderSizePixel=0,AutoButtonColor=false,
        Visible=false,ZIndex=310},gui)
    round(NX.executeCompact,12); stroke(NX.executeCompact,Color3.fromRGB(80,210,210),.25,1.2)

    track(NX.executeMinimize.Activated:Connect(function()
        if not executeOverlay or not executeOverlay.Visible then return end
        executeOverlay.Visible=false
        NX.executeCompact.Visible=true
    end))
    track(NX.executeCompact.Activated:Connect(function()
        if not executeOverlay then return end
        NX.executeCompact.Visible=false
        executeOverlay.Visible=true
    end))
    -- Drag by the loader header; keep the panel within the visible viewport.
    track(executePanel.InputBegan:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            local y=input.Position.Y
            local panelTop=executePanel.AbsolutePosition.Y
            if y-panelTop<=68 then
                NX.executeDragging=true; NX.executeDragStart=input.Position; NX.executeStartPosition=executePanel.Position
                NX.executeDragInput=input
            end
        end
    end))
    track(executePanel.InputChanged:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch then
            NX.executeDragInput=input
        end
    end))
    track(UserInputService.InputChanged:Connect(function(input)
        if NX.executeDragging and NX.executeDragStart and (input==NX.executeDragInput or input.UserInputType==Enum.UserInputType.MouseMovement) then
            local delta=input.Position-NX.executeDragStart
            local vp=gui.AbsoluteSize
            local halfW=executePanel.AbsoluteSize.X*.5; local halfH=executePanel.AbsoluteSize.Y*.5
            local x=math.clamp(NX.executeStartPosition.X.Offset+delta.X+vp.X*.5,halfW+8,vp.X-halfW-8)
            local y=math.clamp(NX.executeStartPosition.Y.Offset+delta.Y+vp.Y*.5,halfH+8,vp.Y-halfH-8)
            executePanel.Position=UDim2.fromOffset(x-vp.X*.5,y-vp.Y*.5)
            NX.executePanelPosition=executePanel.Position
        end
    end))
    track(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            NX.executeDragging=false; NX.executeDragStart=nil; NX.executeDragInput=nil
        end
    end))
end
function NX.showExecuteOverlay(name,status)
    NX.ensureExecuteOverlay()
    NX.executeCompact.Visible=false
    executeOverlay.Visible=true
    executeOverlay.BackgroundTransparency=.12
    executeTitle.Text="NEXUS X NOVA • "..short(name or "SCRIPT",32)
    executeStatus.Text=status or "Downloading source..."
    for i,bar in ipairs(executeBars) do
        bar.Size=UDim2.new(0,0,0,4)
        tween(bar,.35,{Size=UDim2.new(0,(math.min(390,math.max(280,gui.AbsoluteSize.X-32))-72)/3,0,4)},Enum.EasingStyle.Quad)
    end
end
function NX.updateExecuteOverlay(status)
    if executeStatus then executeStatus.Text=short(status or "Working...",90) end
    if NX.executeCompact and NX.executeCompact.Visible then NX.executeCompact.Text=""..short(status or "LOADING",18).."  •  SHOW" end
end
function NX.hideExecuteOverlay()
    if executeOverlay and executeOverlay.Parent then
        local overlay=executeOverlay
        NX.executeCompact.Visible=false
        tween(overlay,.16,{BackgroundTransparency=1})
        task.delay(.18,function()
            if overlay and overlay.Parent then overlay.Visible=false; overlay.BackgroundTransparency=.12 end
        end)
    end
end

------------------------------------------------------------------ buttons
local function paint(b, color)
    baseColor[b] = color
    tween(b, .15, {BackgroundColor3 = color})
end
local function button(parent, text, size, pos, color, textSize)
    local b = make("TextButton", {Size = size, Position = pos or UDim2.new(), BackgroundColor3 = color or C.tile,
        Text = text, TextColor3 = C.text, Font = Enum.Font.GothamMedium, TextSize = textSize or 13,
        TextWrapped = false, TextScaled = false, TextTruncate = Enum.TextTruncate.AtEnd, BorderSizePixel = 0, AutoButtonColor = false}, parent)
    round(b, 10)
    baseColor[b] = color or C.tile
    b.MouseEnter:Connect(function() tween(b, .12, {BackgroundColor3 = baseColor[b]:Lerp(Color3.new(1, 1, 1), .1)}) end)
    b.MouseLeave:Connect(function() tween(b, .15, {BackgroundColor3 = baseColor[b]}) end)
    b.MouseButton1Down:Connect(function() tween(b, .08, {BackgroundColor3 = baseColor[b]:Lerp(Color3.new(0, 0, 0), .2)}) end)
    b.MouseButton1Up:Connect(function() tween(b, .12, {BackgroundColor3 = baseColor[b]}) end)
    return b
end

------------------------------------------------------------------ toasts
NX.toastHolder = make("Frame", {Name = "Toasts", BackgroundTransparency = 1, AnchorPoint = Vector2.new(.5, 1),
    Position = UDim2.new(.5, 0, 1, -150), Size = UDim2.new(0, 320, 0, 180), ZIndex = 50}, gui)
do
    local l = list(NX.toastHolder, 6)
    l.VerticalAlignment = Enum.VerticalAlignment.Bottom
    l.HorizontalAlignment = Enum.HorizontalAlignment.Center
end

NX.messageCenterRefresh = nil
local messageCenterItems = type(S.messageCenter) == "table" and S.messageCenter or {}
S.messageCenter = messageCenterItems
function NX.pruneMessages()
    local now = os.time()
    for i = #messageCenterItems, 1, -1 do
        local item = messageCenterItems[i]
        if type(item) ~= "table" or type(item.time) ~= "number" or (not item.sticky and now - item.time >= 3600) then
            table.remove(messageCenterItems, i)
        end
    end
    while #messageCenterItems > 100 do table.remove(messageCenterItems, 1) end
    S.messageUnread = math.clamp(math.floor(tonumber(S.messageUnread) or 0), 0, #messageCenterItems)
    if NX.messageCenterRefresh then pcall(NX.messageCenterRefresh) end
end
function NX.addCenterMessage(message, kind)
    NX.pruneMessages()
    messageCenterItems[#messageCenterItems + 1] = {
        text = tostring(message or "Notification"):sub(1, 220),
        kind = kind or "info",
        time = os.time()
    }
    while #messageCenterItems > 100 do table.remove(messageCenterItems, 1) end
    S.messageUnread = math.min(100, (tonumber(S.messageUnread) or 0) + 1)
    saveSoon()
    if NX.messageCenterRefresh then pcall(NX.messageCenterRefresh) end
end

function NX.addMail(def)
    NX.pruneMessages()
    if def.id then
        for i = #messageCenterItems, 1, -1 do
            if messageCenterItems[i].id == def.id then table.remove(messageCenterItems, i) end
        end
    end
    def.time = os.time(); def.kind = def.kind or "info"; def.read = false
    def.text = tostring(def.text or def.title or "Message"):sub(1, 220)
    messageCenterItems[#messageCenterItems + 1] = def
    while #messageCenterItems > 100 do table.remove(messageCenterItems, 1) end
    S.messageUnread = math.min(100, (tonumber(S.messageUnread) or 0) + 1)
    saveSoon()
    if NX.messageCenterRefresh then pcall(NX.messageCenterRefresh) end
    return def
end

local function toast(text, kind, action)
    if not S.notifications or not alive then return end
    NX.addCenterMessage(text, kind)
    local col = kind == "error" and C.error or kind == "ok" and C.green or kind == "warn" and C.warn or C.accent
    local kids = {}
    for _, c in ipairs(NX.toastHolder:GetChildren()) do if c:IsA("CanvasGroup") then kids[#kids + 1] = c end end
    if #kids >= 3 then kids[1]:Destroy() end
    local height = type(action)=="function" and 54 or 38
    local f = make("CanvasGroup", {Size = UDim2.new(0, 300, 0, height), BackgroundColor3 = C.panel, BorderSizePixel = 0,
        GroupTransparency = 1, LayoutOrder = NX.nextOrder()}, NX.toastHolder)
    round(f, 10); stroke(f, col, .5, 1)
    make("Frame", {Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = col, BorderSizePixel = 0}, f)
    make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.new(0, 14, 0, 2),
        Size = UDim2.new(1, type(action)=="function" and -105 or -22, 1, -4),
        Text = tostring(text), TextColor3 = C.text, Font = Enum.Font.GothamMedium, TextSize = 11,
        TextWrapped = true, TextScaled = false, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center}, f)
    if type(action)=="function" then
        local jump=make("TextButton",{Size=UDim2.new(0,82,0,27),Position=UDim2.new(1,-91,.5,-13),
            BackgroundColor3=C.accent,Text="SMART FIX",TextColor3=C.bg,Font=Enum.Font.GothamBold,
            TextSize=8,BorderSizePixel=0,ZIndex=4},f)
        round(jump,7)
        jump.Activated:Connect(function() pcall(action); if f.Parent then f:Destroy() end end)
    end
    tween(f, .25, {GroupTransparency = 0})
    task.delay(type(action)=="function" and 5 or 2.8, function()
        if f.Parent then
            tween(f, .25, {GroupTransparency = 1})
            task.delay(.3, function() f:Destroy() end)
        end
    end)
end

------------------------------------------------------------------ log
NX.logScroll = nil
NX.logItems = {}
NX.logCount = 0
local function addLog(kind, msg)
    if not NX.logScroll or not alive then return end
    local col = kind == "error" and C.error or kind == "ok" and C.green or kind == "warn" and C.warn or C.muted
    NX.logCount += 1
    local l = make("TextLabel", {BackgroundColor3 = C.tile, BackgroundTransparency = .25, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = NX.logCount,
        Text = string.format("[%s] %s", os.date("%H:%M:%S"), tostring(msg)), TextColor3 = col,
        Font = Enum.Font.Code, TextSize = 12, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left}, NX.logScroll)
    round(l, 8); pad(l, 8, 8, 5, 5)
    NX.logItems[#NX.logItems + 1] = l
    if #NX.logItems > NX.MAX_LOG then table.remove(NX.logItems, 1):Destroy() end
end

------------------------------------------------------------------ window
local root = make("Frame", {Name = "Window", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5),
    Size = UDim2.fromScale(.94, .88), BackgroundTransparency = 1}, gui)
NX.rootSizeConstraint = nil
do
    NX.rootSizeConstraint = Instance.new("UISizeConstraint")
    NX.rootSizeConstraint.MaxSize = Vector2.new(860, 640)
    NX.rootSizeConstraint.MinSize = Vector2.new(280, 240)
    NX.rootSizeConstraint.Parent = root
end
local winScale = Instance.new("UIScale"); winScale.Parent = root
local sidebar, pagesFrame, header, brand, versionLabel, modeBtn, modeNovaBtn, dockBtn, settingsTopBtn, messagesTopBtn, quickTopBtn, minBtn, closeBtn, messageBadge, tabs
NX.devicePreset = tostring(S.uiPreset or "Auto")
NX.activeDevice = "Tablet"
function NX.detectDevice(viewport)
    local touch = false
    pcall(function() touch = UserInputService.TouchEnabled end)
    if viewport.X <= 650 or (touch and viewport.X <= 900) then return "Phone" end
    if viewport.X <= 1100 or touch then return "Tablet" end
    return "PC"
end
function NX.applyDeviceLayout()
    if not gui or not gui.Parent then return end
    local camera = workspace.CurrentCamera
    local viewport = camera and camera.ViewportSize or Vector2.new(800,600)
    local preset = NX.devicePreset
    if preset == "Auto" then preset = NX.detectDevice(viewport) end
    NX.activeDevice = preset
    local width, height
    if preset == "Phone" then
        width, height = .94, .80
    elseif preset == "Tablet" then
        width, height = .86, .86
    else
        width, height = .78, .88
    end
    -- Keep comfortable margins; UISizeConstraint caps large desktop windows.
    root.Size = UDim2.fromScale(width, height)
    if NX.rootSizeConstraint then
        NX.rootSizeConstraint.MinSize = Vector2.new(preset == "Phone" and 260 or 280, 240)
    end
    local compactNav = preset == "Phone" or viewport.X < 520
    if sidebar and pagesFrame then
        local navWidth = compactNav and 54 or (preset == "Tablet" and 92 or 112)
        sidebar.Size = UDim2.new(0, navWidth, 1, 0)
        pagesFrame.Position = UDim2.new(0, navWidth + 12, 0, 0)
        pagesFrame.Size = UDim2.new(1, -(navWidth + 12), 1, 0)
        for _, entry in pairs(tabs or {}) do
            if entry.btn then entry.btn.Size = UDim2.new(1, 0, 0, compactNav and 42 or 40) end
            if entry.caption then
                entry.caption.Visible = not compactNav
                entry.caption.Size = compactNav and UDim2.new(0,0,1,0) or UDim2.new(1,-40,1,0)
            end
            if entry.iconRoot then
                entry.iconRoot.Position = compactNav and UDim2.new(.5,-11,.5,-11) or UDim2.fromOffset(8,10)
            end
        end
    end
    if header then
        local narrow = root.AbsoluteSize.X < 540
        if brand then brand.Size = UDim2.new(0, narrow and 78 or 132, 1, 0) end
        if versionLabel then versionLabel.Visible = not narrow end
        if dockBtn then dockBtn.Visible = not narrow end
        if modeBtn and modeNovaBtn and minBtn and closeBtn then
            modeBtn.Size = UDim2.new(0, narrow and 38 or 52, 0, 30)
            modeNovaBtn.Size = UDim2.new(0, narrow and 38 or 52, 0, 30)
            modeBtn.Position = UDim2.new(1, narrow and -292 or -370, .5, -15)
            modeNovaBtn.Position = UDim2.new(1, narrow and -252 or -314, .5, -15)
            if dockBtn then dockBtn.Position = UDim2.new(1, narrow and -210 or -258, .5, -15) end
            if settingsTopBtn then settingsTopBtn.Position = UDim2.new(1, narrow and -206 or -210, .5, -15) end
            if messagesTopBtn then messagesTopBtn.Position = UDim2.new(1, narrow and -166 or -168, .5, -15) end
            if quickTopBtn then quickTopBtn.Position = UDim2.new(1, narrow and -126 or -126, .5, -15) end
            if dockBtn then dockBtn.Visible = not narrow end
            minBtn.Position = UDim2.new(1, -86, .5, -17)
            closeBtn.Position = UDim2.new(1, -46, .5, -17)
            if settingsTopBtn then settingsTopBtn.Visible = not narrow end
            if messagesTopBtn then messagesTopBtn.Visible = true end
            if quickTopBtn then quickTopBtn.Visible = not narrow end
        end
    end
end
NX.viewportConnection = nil
function NX.bindViewport()
    if NX.viewportConnection then NX.viewportConnection:Disconnect(); NX.viewportConnection=nil end
    local camera=workspace.CurrentCamera
    if camera then
        NX.viewportConnection=track(camera:GetPropertyChangedSignal("ViewportSize"):Connect(NX.applyDeviceLayout))
    end
    NX.applyDeviceLayout()
end
track(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(NX.bindViewport))
NX.bindViewport()

make("ImageLabel", {BackgroundTransparency = 1, AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5),
    Size = UDim2.new(1, 50, 1, 50), Image = "rbxassetid://6014261993", ImageColor3 = Color3.new(0, 0, 0),
    ImageTransparency = .45, ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(49, 49, 450, 450), ZIndex = 0}, root)

local main = make("Frame", {Name = "Main", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.bg, BorderSizePixel = 0, ZIndex = 1}, root)
round(main, 18)
NX.mainStroke = accentStroke(main, .7, 1)
local mainGradient = Instance.new("UIGradient")
mainGradient.Rotation = 28
mainGradient.Color = ColorSequence.new(C.panel, C.bg)
mainGradient.Parent = main
-- The texture layer is created before the header/content so its pattern sits
-- above the main gradient but remains underneath every interactive control.
NX.textureLayer = make("Frame", {Name="NEXUS_ThemeTexture",BackgroundTransparency=1,
    Size=UDim2.fromScale(1,1),ZIndex=1,Active=false}, main)
onAccent(function()
    if mainGradient then mainGradient.Color = ColorSequence.new(C.panel, C.bg) end
end)

NX.glowTween = nil
function NX.applyGlow()
    if NX.glowTween then NX.glowTween:Cancel(); NX.glowTween = nil end
    if S.glow and not S.lowEffects then
        local intensity=math.clamp(tonumber(S.glowIntensity) or .6,0,1)
        NX.mainStroke.Thickness = 1 + intensity*1.5
        NX.mainStroke.Transparency = 1 - intensity*.4
        NX.glowTween = NX.TweenService:Create(NX.mainStroke, TweenInfo.new(1.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {Transparency = 1 - intensity*.85})
        NX.glowTween:Play()
    else
        NX.mainStroke.Thickness = 1; NX.mainStroke.Transparency = .75
    end
end

-- header
header = make("Frame", {Name = "Header", Size = UDim2.new(1, 0, 0, 58), BackgroundColor3 = C.panel, BorderSizePixel = 0, ClipsDescendants = true}, main)
round(header, 18)
make("Frame", {Position = UDim2.new(0, 0, 1, -18), Size = UDim2.new(1, 0, 0, 18), BackgroundColor3 = C.panel, BorderSizePixel = 0}, header)
do
    local line = make("Frame", {Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = C.accent, BorderSizePixel = 0}, header)
    NX.bindAccent(line, "BackgroundColor3")
    local g = Instance.new("UIGradient")
    g.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1)})
    g.Parent = line
end
brand = make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.new(0, 12, 0, 0), Size = UDim2.new(0, 132, 1, 0),
    Text = "NEXUS X NOVA", TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left}, header)
versionLabel = make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.new(0, 12, 1, -13), Size = UDim2.new(0, 112, 0, 10),
    Text = "TABLET  v" .. NX.VERSION, TextColor3 = C.accent, Font = Enum.Font.GothamBold, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Left}, header)
NX.bindAccent(versionLabel, "TextColor3")
modeBtn = button(header, "Nexus", UDim2.new(0, 54, 0, 30), UDim2.new(1, -264, .5, -15), C.tile, 10)
modeNovaBtn = button(header, "Nova", UDim2.new(0, 54, 0, 30), UDim2.new(1, -206, .5, -15), C.tile, 10)
dockBtn = button(header, "DOCK", UDim2.new(0, 48, 0, 30), UDim2.new(1, -258, .5, -15), C.tile, 9)
settingsTopBtn = button(header, "", UDim2.new(0, 34, 0, 34), UDim2.new(1, -210, .5, -17), C.tile, 10)
messagesTopBtn = button(header, "", UDim2.new(0, 34, 0, 34), UDim2.new(1, -168, .5, -17), C.tile, 10)
quickTopBtn = button(header, "", UDim2.new(0, 34, 0, 34), UDim2.new(1, -126, .5, -17), C.tile, 10)
settingsTopBtn.Name = "TopSettings"
messagesTopBtn.Name = "TopMessages"
quickTopBtn.Name = "TopQuickActions"
minBtn = button(header, "-", UDim2.new(0, 34, 0, 34), UDim2.new(1, -90, .5, -17), C.tile, 16)
closeBtn = button(header, "X", UDim2.new(0, 34, 0, 34), UDim2.new(1, -50, .5, -17), C.tile, 14)

-- body
NX.body = make("Frame", {BackgroundTransparency = 1, Position = UDim2.new(0, 12, 0, 70), Size = UDim2.new(1, -24, 1, -82), ClipsDescendants = true}, main)
sidebar = make("ScrollingFrame", {BackgroundColor3 = C.panel, Size = UDim2.new(0, 104, 1, 0),
    BorderSizePixel = 0, Active = true, ScrollBarThickness = 2, ScrollBarImageColor3 = C.accent,
    CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollingDirection = Enum.ScrollingDirection.Y}, NX.body)
round(sidebar, 14); list(sidebar, 6); pad(sidebar, 8, 8, 8, 8)
pagesFrame = make("Frame", {BackgroundTransparency = 1, Position = UDim2.new(0, 116, 0, 0), Size = UDim2.new(1, -116, 1, 0), Active = true}, NX.body)

------------------------------------------------------------------ pages / tabs
local pages, current = {}, nil
tabs = {}

local function page(name)
    local g = make("CanvasGroup", {Name = name, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false}, pagesFrame)
    local sf = make("ScrollingFrame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ScrollBarImageColor3 = C.accent, CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y}, g)
    NX.bindAccent(sf, "ScrollBarImageColor3")
    list(sf, 10); pad(sf, 0, 6, 0, 8)
    pages[name] = g
    return sf
end

function NX.refreshTabs()
    for name, t in pairs(tabs) do
        local sel = (name == current)
        paint(t.btn, sel and C.accent:Lerp(C.panel, .65) or C.panel)
        t.btn.TextColor3 = sel and C.text or C.muted
        if t.caption then t.caption.TextColor3 = sel and C.text or C.muted end
        for _, partObject in ipairs(t.iconParts or {}) do
            if partObject:IsA("Frame") then partObject.BackgroundColor3 = sel and C.accent or C.muted
            elseif partObject:IsA("UIStroke") then partObject.Color = sel and C.accent or C.muted
            elseif partObject:IsA("ImageLabel") then partObject.ImageColor3 = sel and C.accent or C.muted end
        end
        t.bar.Visible = sel
        t.bar.BackgroundColor3 = C.accent
    end
end

NX.switchToken = 0
local function switch(name)
    if not pages[name] or current == name then return end
    NX.switchToken += 1
    local myToken = NX.switchToken
    local old = pages[current]
    for pageName, pageObject in pairs(pages) do
        if pageName ~= name and pageName ~= current then
            pageObject.Visible = false
            pageObject.GroupTransparency = 1
        end
    end
    current = name
    if S.mode == "NOVA" then S.modePageNova = name else S.modePageNexus = name end
    local p = pages[name]
    if old then
        if S.animations and not S.lowEffects then
            tween(old, .12, {GroupTransparency = 1, Position = UDim2.fromOffset(-5, 0)}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
            task.delay(.13, function()
                if alive and NX.switchToken == myToken and old ~= p then old.Visible = false end
            end)
        else
            old.Visible = false
        end
    end
    p.Visible = true
    if S.animations and not S.lowEffects then
        p.GroupTransparency = 1; p.Position = UDim2.fromOffset(0, 8)
        tween(p, .22, {GroupTransparency = 0, Position = UDim2.new()}, Enum.EasingStyle.Quart)
    else
        p.GroupTransparency = 0; p.Position = UDim2.new()
    end
    NX.refreshTabs()
    -- Trends refresh only on explicit source selection/search; avoids duplicate HTTP calls.
end
ENV.__NEXUS_OPEN_SMARTFIX = function() if alive then switch("SMART FIX") end end

-- Legacy icon fallback is retained only for executors without custom image-asset support.
function NX.drawLegacyNavIcon(parent, kind, color, position, size)
    position = position or UDim2.fromOffset(8, 10)
    size = size or 22
    local rootIcon = make("Frame", {Name="VectorIcon_"..tostring(kind), BackgroundTransparency=1,
        Position=position, Size=UDim2.fromOffset(size,size)}, parent)
    local parts = {}
    local function part(x,y,w,h,rotation,radius,transparency)
        local f = make("Frame", {BackgroundColor3=color or C.muted, BackgroundTransparency=transparency or 0,
            BorderSizePixel=0, Position=UDim2.new(0,x,0,y), Size=UDim2.fromOffset(w,h), Rotation=rotation or 0}, rootIcon)
        if radius then round(f,radius) end
        parts[#parts+1]=f
        return f
    end
    local function outline(x,y,w,h,r)
        local f=make("Frame",{BackgroundTransparency=1,BorderSizePixel=0,Position=UDim2.new(0,x,0,y),Size=UDim2.fromOffset(w,h)},rootIcon)
        round(f,r or 3); local st=stroke(f,color or C.muted,0,1.5); parts[#parts+1]=f; parts[#parts+1]=st
        return f
    end
    local function line(x1,y1,x2,y2,thick)
        local dx,dy=x2-x1,y2-y1
        return part((x1+x2)/2-math.sqrt(dx*dx+dy*dy)/2,(y1+y2)/2-(thick or 2)/2,
            math.sqrt(dx*dx+dy*dy),thick or 2,math.deg(math.atan2(dy,dx)),2)
    end
    local function dot(x,y,d)
        local f=part(x,y,d,d,0,d/2); return f
    end
    if kind=="Home" then
        line(2,10,11,2,2.2); line(11,2,20,10,2.2); outline(5,9,12,11,2); part(10,14,3,6,0,1)
    elseif kind=="Library" then
        outline(3,3,16,17,3); line(11,4,11,19,1.5); line(5,7,9,7,1.3); line(13,7,17,7,1.3); line(5,11,9,11,1.3); line(13,11,17,11,1.3)
    elseif kind=="Trends" then
        line(3,18,3,4,1.5); line(3,18,20,18,1.5); line(5,15,9,11,2); line(9,11,13,13,2); line(13,13,19,5,2); dot(17,3,4)
    elseif kind=="Scripts" then
        line(5,3,5,19,2); line(5,3,15,3,2); line(5,11,15,11,2); line(5,19,15,19,2); line(15,3,19,7,2); line(15,11,19,15,2)
    elseif kind=="Performance" then
        line(3,18,19,18,1.5); line(4,17,5,11,2); line(5,11,9,6,2); line(9,6,14,6,2); line(14,6,18,11,2); line(18,11,19,17,2); line(11,16,16,9,2)
    elseif kind=="Settings" then
        dot(8,8,6); outline(6,6,10,10,5); line(11,1,11,5,2); line(11,17,11,21,2); line(1,11,5,11,2); line(17,11,21,11,2); line(4,4,7,7,2); line(15,15,18,18,2); line(18,4,15,7,2); line(7,15,4,18,2)
    elseif kind=="SMART FIX" then
        line(4,18,15,7,3); outline(12,2,7,7,4); line(14,4,18,8,2); dot(2,17,3)
    elseif kind=="Log" then
        outline(3,2,16,18,3); line(6,7,16,7,1.5); line(6,11,16,11,1.5); line(6,15,13,15,1.5)
    elseif kind=="NOVA Creator" or kind=="Visuals" then
        line(4,17,16,5,3); line(14,4,19,2,3); line(16,7,20,11,2); dot(2,17,3)
    elseif kind=="Collections" then
        outline(4,3,15,13,2); outline(2,6,15,13,2); line(6,10,13,10,1.4); line(6,14,13,14,1.4)
    elseif kind=="Walk FX" then
        dot(5,3,5); dot(13,13,5); part(3,8,5,8,-20,3); part(12,3,5,8,20,3)
    elseif kind=="World FX" then
        outline(2,2,18,18,10); line(2,11,20,11,1.4); line(11,2,11,20,1.4); line(5,4,8,18,1); line(17,4,14,18,1)
    elseif kind=="Nova Emotes" then
        line(11,1,13,8,2); line(13,8,20,11,2); line(20,11,13,13,2); line(13,13,11,21,2); line(11,21,9,13,2); line(9,13,2,11,2); line(2,11,9,8,2); line(9,8,11,1,2)
    elseif kind=="RBX Scripts" or kind=="RBX" then
        line(8,4,3,11,2); line(3,11,8,18,2); line(14,4,19,11,2); line(19,11,14,18,2); line(13,3,9,19,2)
    elseif kind=="NOVA Tools" or kind=="Quick Tools" then
        outline(2,2,8,8,2); outline(13,2,8,8,2); outline(2,13,8,8,2); outline(13,13,8,8,2)
    elseif kind=="NOVA CREATOR TUTORIAL" then
        outline(2,3,18,16,2); line(11,4,11,18,1.5); line(5,8,9,8,1.3); line(13,8,17,8,1.3); line(5,12,9,12,1.3); line(13,12,17,12,1.3)
    elseif kind=="NOVA LAB" then
        line(8,2,14,2,2); line(10,2,10,9,2); line(12,2,12,9,2); line(7,9,15,9,2); line(7,9,3,19,2); line(15,9,19,19,2); line(3,19,19,19,2); line(6,15,16,15,1.5)
    elseif kind=="OPENVERSE" then
        outline(2,3,18,16,3); dot(6,7,3); line(4,17,9,11,2); line(9,11,12,14,2); line(12,14,15,10,2); line(15,10,19,17,2)
    elseif kind=="Stash" then
        outline(3,7,16,12,2); line(3,7,7,3,2); line(7,3,15,3,2); line(15,3,19,7,2); line(8,11,14,11,2); line(11,8,11,15,2)
    elseif kind=="Console" then
        outline(2,3,18,16,3); line(5,8,9,11,2); line(9,11,5,14,2); line(11,14,16,14,2)
    elseif kind=="Session Info" then
        outline(2,4,18,14,3); dot(5,8,5); line(4,15,11,15,1.5); line(13,8,17,8,1.5); line(13,12,17,12,1.5)
    elseif kind=="RIVALS" then
        line(3,3,18,18,2.5); line(18,3,3,18,2.5); line(2,2,7,2,2); line(2,2,2,7,2); line(15,20,20,20,2); line(20,15,20,20,2)
    else
        outline(3,3,16,16,3); dot(9,9,4)
    end
    return rootIcon,parts
end


-- Stage 6: official Lucide icon assets replace the hand-built tab glyphs.
-- Roblox ImageLabel cannot render SVG directly, so the exact Lucide SVGs are
-- rasterized to transparent PNGs by an image proxy, cached with executor file
-- APIs, and displayed as tintable ImageLabels. Legacy vectors are only a
-- compatibility fallback when custom image assets are unavailable.
NX.LUCIDE_ICON_NAMES = {
    ["Home"] = "house",
    ["Library"] = "library",
    ["Trends"] = "chart-no-axes-combined",
    ["Scripts"] = "file-code",
    ["Performance"] = "gauge",
    ["Settings"] = "settings",
    ["Messages"] = "message-square",
    ["SMART FIX"] = "shield-check",
    ["Log"] = "scroll-text",
    ["NOVA Creator"] = "wand-sparkles",
    ["Collections"] = "folders",
    ["Visuals"] = "eye",
    ["Walk FX"] = "footprints",
    ["World FX"] = "globe",
    ["Nova Emotes"] = "smile",
    ["RBX Scripts"] = "code-xml",
    ["RBX"] = "code-xml",
    ["NOVA Tools"] = "grid-2x2",
    ["Quick Tools"] = "grid-2x2",
    ["NOVA CREATOR TUTORIAL"] = "book-open-check",
    ["NOVA LAB"] = "flask-conical",
    ["OPENVERSE"] = "images",
    ["MOVEMENT & ESP STUDIO"] = "move-3d",
    ["Stash"] = "archive",
    ["Console"] = "square-terminal",
    ["Session Info"] = "activity",
    ["RIVALS"] = "swords",
    ["MAIL_COPY"] = "copy",
    ["MAIL_EMAIL"] = "mail",
    ["MAIL_TOKEN"] = "key-round",
    ["MAIL_TUTORIAL"] = "book-open",
    ["MAIL_BACK"] = "arrow-left",
    ["WIDGET_IMAGE"] = "image",
    ["CC_HOME"] = "house", ["CC_COMMANDS"] = "command", ["CC_SEARCH"] = "search", ["CC_MUSIC"] = "music",
    ["CC_SOCIAL"] = "users", ["CC_SETTINGS"] = "settings", ["CC_FIX"] = "shield-check", ["CC_SAVE"] = "save",
    ["CC_COMPACT"] = "minimize-2", ["CC_ANIM"] = "sparkles", ["CC_RESTORE"] = "maximize-2",
    ["SPEC_PREV"] = "chevron-left", ["SPEC_NEXT"] = "chevron-right", ["SPEC_TP"] = "navigation",
    ["UI_CLOSE"] = "x", ["UI_KEY"] = "key-round",
}

NX.lucideAssetFn = getcustomasset or getsynasset
NX.lucideRequestFn = request or http_request or (syn and syn.request)
NX.lucideAssetCache = {}
NX.lucideImageQueue = {}
NX.lucideQueueWorkers = 0
NX.LUCIDE_CACHE_PREFIX = "NEXUS_Lucide_"

function NX.getLucideCachedAsset(iconName)
    if type(NX.lucideAssetFn) ~= "function" or type(isfile) ~= "function" then return nil end
    local path = NX.LUCIDE_CACHE_PREFIX .. iconName .. ".png"
    local exists = false
    pcall(function() exists = isfile(path) end)
    if not exists then return nil end
    local ok, asset = pcall(NX.lucideAssetFn, path)
    if ok and type(asset) == "string" and asset ~= "" then return asset end
    return nil
end

function NX.requestLucidePng(iconName)
    if (type(NX.lucideRequestFn) ~= "function" and type(game.HttpGet) ~= "function")
        or type(writefile) ~= "function" or type(NX.lucideAssetFn) ~= "function" then return nil end
    local path = NX.LUCIDE_CACHE_PREFIX .. iconName .. ".png"
    local cached = NX.getLucideCachedAsset(iconName)
    if cached then return cached end

    -- The Lucide set is addressed by its canonical icon names. The proxy only
    -- converts the source SVG to PNG; it does not redraw or substitute icons.
    -- White source strokes are required: ImageColor3 multiplies the PNG tint.
    local sourcePath = "api.iconify.design%2Flucide%2F" .. iconName .. ".svg%3Fcolor%3D%2523ffffff"
    local urls = {
        "https://images.weserv.nl/?url=" .. sourcePath .. "&w=48&h=48&fit=contain&output=png&bg=transparent",
        "https://wsrv.nl/?url=" .. sourcePath .. "&w=48&h=48&fit=contain&output=png&bg=transparent",
    }
    for _, url in ipairs(urls) do
        if not alive then return nil end
        local ok, response = pcall(function()
            if type(NX.lucideRequestFn) == "function" then
                return NX.lucideRequestFn({Url=url, Method="GET"})
            end
            return {Body=game:HttpGet(url), StatusCode=200, Success=true}
        end)
        local pngSignature = type(response) == "table" and type(response.Body) == "string"
            and response.Body:sub(1,8) == string.char(137) .. "PNG" .. string.char(13,10,26,10)
        if ok and pngSignature and #response.Body > 80
            and (response.Success or tonumber(response.StatusCode) == 200) then
            local saved = pcall(writefile, path, response.Body)
            if saved then
                local gotAsset, asset = pcall(NX.lucideAssetFn, path)
                if gotAsset and type(asset) == "string" and asset ~= "" then return asset end
            end
        end
    end
    return nil
end

NX.lucideQueued = {}
NX.lucideWaiters = {}
NX.startLucideQueueWorkers = nil

NX.startLucideQueueWorkers = function()
    while alive and #NX.lucideImageQueue > 0 and NX.lucideQueueWorkers < 3 do
        NX.lucideQueueWorkers += 1
        task.spawn(function()
            while alive do
                local item = table.remove(NX.lucideImageQueue, 1)
                if not item then break end
                local asset = NX.lucideAssetCache[item.name] or NX.requestLucidePng(item.name)
                if asset then NX.lucideAssetCache[item.name] = asset end
                local waiters = NX.lucideWaiters[item.name] or {}
                NX.lucideWaiters[item.name] = nil
                NX.lucideQueued[item.name] = nil
                for _, imageObject in ipairs(waiters) do
                    if imageObject and imageObject.Parent then
                        if asset then
                            imageObject.Image = asset
                            imageObject.Visible = true
                        else
                            imageObject.Visible = false
                        end
                    end
                end
                task.wait(.04)
            end
            NX.lucideQueueWorkers = math.max(0, NX.lucideQueueWorkers - 1)
            if alive and #NX.lucideImageQueue > 0 then NX.startLucideQueueWorkers() end
        end)
    end
end

function NX.enqueueLucideImage(iconName, imageObject)
    if not iconName or iconName == "" or not imageObject then return end
    local cached = NX.lucideAssetCache[iconName] or NX.getLucideCachedAsset(iconName)
    if cached then
        NX.lucideAssetCache[iconName] = cached
        imageObject.Image = cached
        imageObject.Visible = true
        return
    end
    if NX.lucideQueued[iconName] then
        NX.lucideWaiters[iconName][#NX.lucideWaiters[iconName]+1] = imageObject
        return
    end
    NX.lucideQueued[iconName] = true
    NX.lucideWaiters[iconName] = {imageObject}
    NX.lucideImageQueue[#NX.lucideImageQueue+1] = {name=iconName}
    NX.startLucideQueueWorkers()
end

function NX.drawNavIcon(parent, kind, color, position, size)
    local iconName = NX.LUCIDE_ICON_NAMES[kind]
    if type(NX.lucideAssetFn) ~= "function" then
        return NX.drawLegacyNavIcon(parent, kind, color, position, size)
    end
    position = position or UDim2.fromOffset(8, 10)
    size = size or 22
    local rootIcon = make("Frame", {Name="LucideIcon_"..tostring(iconName or "circle-help"),
        BackgroundTransparency=1, Position=position, Size=UDim2.fromOffset(size,size)}, parent)
    local image = make("ImageLabel", {Name="LucideAsset", BackgroundTransparency=1,
        BorderSizePixel=0, Size=UDim2.fromScale(1,1), Position=UDim2.fromScale(0,0),
        Image="", ImageColor3=color or C.muted, ScaleType=Enum.ScaleType.Fit,
        Visible=false}, rootIcon)
    NX.enqueueLucideImage(iconName or "circle-help", image)
    return rootIcon, {image}
end

-- Stage 6: header shortcuts share the same official Lucide asset renderer as tabs.
do
    local function mountHeaderIcon(target, kind)
        local iconRoot, parts = NX.drawNavIcon(target, kind, C.muted, UDim2.new(.5,-11,.5,-11), 22)
        target.Text = ""
        target.ClipsDescendants = true
        onAccent(function()
            for _, item in ipairs(parts) do
                if item:IsA("Frame") then item.BackgroundColor3 = C.muted
                elseif item:IsA("UIStroke") then item.Color = C.muted
                elseif item:IsA("ImageLabel") then item.ImageColor3 = C.muted end
            end
        end)
    end
    mountHeaderIcon(settingsTopBtn, "Settings")
    mountHeaderIcon(messagesTopBtn, "Log")
    mountHeaderIcon(quickTopBtn, "Quick Tools")
    messageBadge = make("TextLabel", {Name="MessageUnreadBadge", Size=UDim2.fromOffset(8,8),
        Position=UDim2.new(1,-8,0,3), BackgroundColor3=C.error, Text="",
        BorderSizePixel=0, Visible=false, ZIndex=12}, messagesTopBtn)
    round(messageBadge, 4)
    settingsTopBtn.Activated:Connect(function() switch("Settings") end)
    messagesTopBtn.Activated:Connect(function()
        NX.mailOpen = nil; NX.mailTokenOpen = false
        NX.pruneMessages()
        S.messageUnread = 0
        saveSoon()
        switch("Messages")
        if NX.messageCenterRefresh then NX.messageCenterRefresh() end
    end)
    quickTopBtn.Activated:Connect(function()
        if current == "Home" then switch("Log") else switch("Home") end
    end)
end

NX.TAB_ICON_COLOR = {}
NX.GLYPH_LUCIDE = {
    ["⌂"]="house", ["▦"]="layout-grid", ["♙"]="user", ["♫"]="music", ["</>"]="code", ["⚙"]="settings",
    ["✦"]="sparkles", ["⌘"]="command", ["▤"]="file-text", ["◎"]="users", ["◉"]="circle-user", ["⌁"]="activity",
    ["↗"]="arrow-up-right", ["↑"]="arrow-up", ["✈"]="plane", ["◌"]="ghost", ["∞"]="infinity", ["◇"]="diamond",
    ["☆"]="star", ["★"]="star", ["⌕"]="search", ["◁"]="skip-back", ["✧"]="sparkle", ["◈"]="palette", ["▣"]="save",
    ["✉"]="mail", ["⚒"]="wrench", ["↻"]="refresh-cw", ["⌨"]="keyboard", ["⚡"]="zap",
}
function NX.glyphIcon(parent, glyph, color, px, pos)
    local name = NX.GLYPH_LUCIDE[glyph]
    if not name then return false end
    local key = "GLYPH_" .. name
    NX.LUCIDE_ICON_NAMES[key] = name
    px = px or 18
    return pcall(NX.drawNavIcon, parent, key, color or C.text,
        pos or UDim2.new(.5, -math.floor(px / 2), .5, -math.floor(px / 2)), px)
end

local function tab(name, icon)
    local b = button(sidebar, "", UDim2.new(1, 0, 0, 42), nil, C.panel, 12)
    b.TextXAlignment = Enum.TextXAlignment.Left
    b.LayoutOrder = NX.nextOrder()
    local iconRoot, iconParts = NX.drawNavIcon(b, name, C.muted, UDim2.fromOffset(8,10), 22)
    local caption = make("TextLabel", {Name="TabCaption", BackgroundTransparency=1,
        Position=UDim2.new(0,36,0,0), Size=UDim2.new(1,-40,1,0), Text=name,
        TextColor3=C.muted, Font=Enum.Font.GothamMedium, TextSize=11,
        TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Center,
        TextWrapped=false, TextTruncate=Enum.TextTruncate.AtEnd}, b)
    local bar = make("Frame", {Position = UDim2.new(0, -12, .5, -9), Size = UDim2.new(0, 3, 0, 18), BackgroundColor3 = C.accent, BorderSizePixel = 0, Visible = false}, b)
    round(bar, 2)
    tabs[name] = {btn = b, bar = bar, caption=caption, iconParts=iconParts, iconRoot=iconRoot}
    b.Activated:Connect(function() switch(name) end)
end

-- Touch navigation: horizontal swipe over the page area moves between registered tabs.
NX.tabSequence = {}
NX.swipeStart = nil
function NX.rebuildTabSequence()
    NX.tabSequence = {}
    for name, entry in pairs(tabs) do
        NX.tabSequence[#NX.tabSequence+1] = {name=name, order=entry.btn.LayoutOrder}
    end
    table.sort(NX.tabSequence,function(a,b) return a.order < b.order end)
end
function NX.swipeNavigate(direction)
    if #NX.tabSequence < 2 or not current then return end
    local index = 1
    for i, entry in ipairs(NX.tabSequence) do if entry.name == current then index=i; break end end
    local nextIndex = math.clamp(index + direction,1,#NX.tabSequence)
    if nextIndex ~= index then switch(NX.tabSequence[nextIndex].name) end
end
pagesFrame.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch then NX.swipeStart = input.Position end
end)
pagesFrame.InputEnded:Connect(function(input)
    if input.UserInputType ~= Enum.UserInputType.Touch or not NX.swipeStart then return end
    local delta = input.Position - NX.swipeStart
    NX.swipeStart = nil
    if math.abs(delta.X) > 85 and math.abs(delta.X) > math.abs(delta.Y)*1.25 then
        NX.swipeNavigate(delta.X < 0 and 1 or -1)
    end
end)

------------------------------------------------------------------ Stage 8: detachable workspace cards / mini-windows.
NX.detachedCardWindows = {}
NX.detachedCardSerial = 0
S.detachedCards = type(S.detachedCards) == "table" and S.detachedCards or {}

function NX.detachWorkspaceCard(frame, title, originalHeight)
    if not alive or not frame or not frame.Parent then return end
    if NX.detachedCardWindows[frame] then return end
    local originalParent, originalOrder = frame.Parent, frame.LayoutOrder
    NX.detachedCardSerial += 1
    local key = tostring(title or "Workspace") .. "#" .. tostring(NX.detachedCardSerial)
    local saved = type(S.detachedCards[title]) == "table" and S.detachedCards[title] or {}
    local window = make("Frame", {Name="NexusMiniWindow", Size=UDim2.new(0, math.max(260, math.min(420, gui.AbsoluteSize.X-32)), 0, (originalHeight or 90)+42),
        Position=UDim2.new(tonumber(saved.xScale) or .5, tonumber(saved.xOffset) or -160, tonumber(saved.yScale) or .25, tonumber(saved.yOffset) or 0),
        BackgroundColor3=C.panel, BorderSizePixel=0, ZIndex=80}, gui)
    round(window, 14); accentStroke(window, .35, 1.2)
    local bar = make("Frame", {Size=UDim2.new(1,0,0,34), BackgroundColor3=C.tile, BorderSizePixel=0, ZIndex=81}, window)
    round(bar, 12)
    local caption = make("TextLabel", {BackgroundTransparency=1, Position=UDim2.fromOffset(11,0), Size=UDim2.new(1,-86,1,0),
        Text=tostring(title or "Workspace"), TextColor3=C.text, Font=Enum.Font.GothamBold, TextSize=11,
        TextXAlignment=Enum.TextXAlignment.Left, ZIndex=82}, bar)
    local restore = button(bar, "RETURN", UDim2.new(0,62,0,24), UDim2.new(1,-68,.5,-12), C.accent, 8)
    restore.ZIndex=83
    local content = make("Frame", {BackgroundTransparency=1, Position=UDim2.fromOffset(6,38),
        Size=UDim2.new(1,-12,1,-44), ZIndex=81}, window)
    frame.Parent=content
    frame.Position=UDim2.fromOffset(0,0)
    frame.Size=UDim2.new(1,0,0,originalHeight or frame.Size.Y.Offset)
    frame.LayoutOrder=1
    NX.detachedCardWindows[frame]={window=window,parent=originalParent,order=originalOrder,title=title,key=key,height=originalHeight}
    S.detachedCards[title]={xScale=window.Position.X.Scale,xOffset=window.Position.X.Offset,yScale=window.Position.Y.Scale,yOffset=window.Position.Y.Offset}
    saveSoon()
    local dragging, dragStart, startPos = false, nil, nil
    track(bar.InputBegan:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            dragging=true; dragStart=input.Position; startPos=window.Position
        end
    end))
    track(UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then
            local delta=input.Position-dragStart
            window.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+delta.X,startPos.Y.Scale,startPos.Y.Offset+delta.Y)
            S.detachedCards[title]={xScale=window.Position.X.Scale,xOffset=window.Position.X.Offset,yScale=window.Position.Y.Scale,yOffset=window.Position.Y.Offset}
        end
    end))
    track(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            if dragging then dragging=false; saveSoon() end
        end
    end))
    restore.Activated:Connect(function()
        local record=NX.detachedCardWindows[frame]
        if not record then return end
        NX.detachedCardWindows[frame]=nil
        if record.parent and record.parent.Parent then
            frame.Parent=record.parent; frame.LayoutOrder=record.order
            frame.Position=UDim2.new(0,0,0,0)
            frame.Size=UDim2.new(1,0,0,record.height or originalHeight or 90)
        else
            frame:Destroy()
        end
        window:Destroy()
        S.detachedCards[title]=nil
        saveSoon()
    end)
end

------------------------------------------------------------------ cards
local cards = {}
function NX.forgetCard(frame)
    for i = #cards, 1, -1 do
        if cards[i].f == frame then table.remove(cards, i) end
    end
end

local function card(parent, title, subtitle, h, rightPad)
    h = h or 80; rightPad = rightPad or 13
    local f = make("Frame", {Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = C.tile, BorderSizePixel = 0, LayoutOrder = NX.nextOrder()}, parent)
    round(f, 13); accentStroke(f, .78, 1)
    local t = make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.new(0, 13, 0, 5), Size = UDim2.new(1, -(13 + rightPad), 0, 20),
        Text = title, TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd}, f)
    local s = make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.new(0, 13, 0, 25), Size = UDim2.new(1, -(13 + rightPad), 0, 12),
        Text = subtitle or "", TextColor3 = C.muted, Font = Enum.Font.Gotham, TextSize = 10, TextWrapped = false,
        TextScaled = false, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd}, f)
    cards[#cards + 1] = {f = f, h = h}
    local pop = button(f, "", UDim2.fromOffset(25,22), UDim2.new(1,-31,0,7), C.panel, 11)
    NX.glyphIcon(pop, "↗", C.muted, 14)
    pop.Name = "DetachCardButton"
    pop.ZIndex = 5
    pop.Activated:Connect(function() NX.detachWorkspaceCard(f, title, h) end)
    if type(S.detachedCards[title]) == "table" then
        task.defer(function() if alive and f.Parent then NX.detachWorkspaceCard(f, title, h) end end)
    end
    return f, t, s
end

function NX.applyCompact()
    for _, c in ipairs(cards) do
        if c.f.Parent then
            local targetHeight = c.h
            if S.compact then
                local requiredHeight = 54
                for _, child in ipairs(c.f:GetChildren()) do
                    if child:IsA("GuiObject") and child.Visible then
                        local p, z = child.Position, child.Size
                        local bottom = p.Y.Scale * c.h + p.Y.Offset + z.Y.Scale * c.h + z.Y.Offset
                        requiredHeight = math.max(requiredHeight, bottom + 8)
                    end
                end
                targetHeight = math.min(c.h, math.max(54, math.min(c.h - 16, requiredHeight)))
            end
            tween(c.f, .2, {Size = UDim2.new(1, 0, 0, targetHeight)})
        end
    end
end

------------------------------------------------------------------ NEXUS SMART FIX state (add-on)
NX.smartFixHistory = {}
if type(S.errorHistory)=="table" then
    for i=1,math.min(12,#S.errorHistory) do
        if type(S.errorHistory[i])=="table" then NX.smartFixHistory[#NX.smartFixHistory+1]=S.errorHistory[i] end
    end
end
local smartFixLast = NX.smartFixHistory[1]
NX.smartFixStatusLabel, NX.smartFixDetailsLabel, NX.smartFixHistoryLabel = nil, nil, nil
NX.smartFixRefresh = nil
NX.searchRScripts = nil
NX.loadTrending = nil
NX.themeCard, NX.themeHolder, NX.themeGrid = nil, nil, nil

function NX.smartFixExplain(message, kind)
    local m = string.lower(tostring(message or ""))
    if kind == "compile" or m:find("compile",1,true) then
        return "Ошибка компиляции: загруженный текст не удалось превратить в Lua-функцию. Проверьте источник и совместимость скрипта."
    elseif kind == "runtime" or m:find("runtime",1,true) then
        return "Ошибка выполнения: скрипт начал запуск, но внутри него произошла ошибка. Повторная загрузка обычно не исправляет такую проблему."
    elseif m:find("404",1,true) or m:find("not found",1,true) then
        return "Ссылка не найдена: скрипт удалён, перемещён или URL указан неверно."
    elseif m:find("html",1,true) or m:find("empty script",1,true) then
        return "Вместо Lua-кода пришла веб-страница или пустой ответ. Нужна прямая ссылка на исходный код."
    elseif m:find("timeout",1,true) or m:find("timed out",1,true) then
        return "Истекло время ожидания. Возможна медленная сеть или недоступный сервер."
    elseif kind == "json" or m:find("json",1,true) then
        return "Ошибка JSON: сервер вернул повреждённые данные или структура ответа изменилась. Проверьте API-ответ и схему."
    elseif m:find("401",1,true) or m:find("unauthorized",1,true) then
        return "API отклонил авторизацию. Проверьте ключ, его срок действия и заголовок Authorization."
    elseif m:find("429",1,true) or m:find("rate limit",1,true) then
        return "Сработало ограничение частоты запросов. Подождите перед повторной попыткой и соблюдайте Retry-After."
    elseif m:find("403",1,true) then
        return "Сервер запретил запрос. Проверьте разрешения, область действия API-ключа и правила источника."
    elseif m:find("loadstring",1,true) then
        return "В этой среде недоступен loadstring. NEXUS не может скомпилировать загруженный код."
    elseif m:find("writefile",1,true) or m:find("filesystem",1,true) then
        return "Ошибка файловой системы среды. Проверьте поддержку чтения/записи и доступность файла настроек."
    elseif kind == "api" then
        return "Ошибка API: проверьте адрес сервиса, доступность сети, заголовки авторизации и текущие лимиты."
    elseif m:find("download",1,true) or m:find("http",1,true) or m:find("request",1,true) then
        return "Не удалось получить файл по сети. Проверьте соединение, доступность сайта и прямую ссылку."
    end
    return "Причина не определена автоматически. Скопируйте текст ошибки и проверьте его источник."
end

function NX.smartFixCategory(message, kind)
    local m=string.lower(tostring(message or ""))
    if m:find("unexpected symbol",1,true) or m:find("expected ')'",1,true) or m:find("expected '}'",1,true) or m:find("expected ']'",1,true) then
        return 1,"Bracket / block structure","Check matching (), {}, [] and the nearby block boundaries."
    elseif m:find("unfinished string",1,true) or m:find("unterminated",1,true) then
        return 2,"Unclosed string","Close the string with its matching quote and check escaped quotes."
    elseif m:find("expected 'end'",1,true) or m:find("end expected",1,true) then
        return 4,"Missing or misplaced end","Match each function, if, do and loop with the correct end."
    elseif kind=="compile" or m:find("syntax",1,true) or m:find("compile",1,true) then
        return 3,"Luau syntax","Inspect the reported line and nearby expressions; avoid rewriting unrelated code."
    elseif m:find("nil value",1,true) or m:find("unknown global",1,true) or m:find("not defined",1,true) then
        return 5,"Unknown variable","Check spelling, scope and initialization before use."
    elseif m:find("argument",1,true) or m:find("bad argument",1,true) then
        return 6,"Function arguments","Compare argument count and types with the function signature."
    elseif m:find("attempt to index",1,true) or (m:find("table",1,true) and m:find("nil",1,true)) then
        return 7,"Table access","Check that the table and requested key exist before indexing."
    elseif m:find("module",1,true) or m:find("require",1,true) then
        return 8,"Module loading","Verify the module reference and whether the current environment can load it."
    elseif m:find("404",1,true) or m:find("http",1,true) or m:find("download",1,true) or m:find("timeout",1,true) then
        return 9,"URL / network loading","Check for a direct source URL and confirm that the host is reachable."
    elseif m:find("not available",1,true) or m:find("unsupported",1,true) or m:find("environment",1,true) or kind=="environment" then
        return 10,"Environment compatibility","Check whether the required API exists in this execution environment."
    end
    return 0,"Unsupported / unknown","Smart Fix has no safe rule for this error. Search for a compatible alternative; do not modify code blindly."
end

local function smartFixRecord(name, message, kind, sourceCode)
    local fixId,fixName,fixAdvice=NX.smartFixCategory(message,kind)
    local item = {
        name = tostring(name or "Unknown script"),
        message = short(message or "Unknown error", 180),
        kind = kind or "unknown", fixId=fixId, fixName=fixName, fixAdvice=fixAdvice,
        explanation = NX.smartFixExplain(message, kind),
        time = os.date("%H:%M:%S"), source = type(sourceCode)=="string" and string.sub(sourceCode,1,100000) or nil
    }
    smartFixLast = item
    table.insert(NX.smartFixHistory, 1, item)
    while #NX.smartFixHistory > 12 do table.remove(NX.smartFixHistory) end
    S.errorHistory = S.errorHistory or {}
    local savedDiagnostic = {name=item.name,message=item.message,kind=item.kind,fixId=item.fixId,
        fixName=item.fixName,fixAdvice=item.fixAdvice,explanation=item.explanation,time=item.time}
    table.insert(S.errorHistory, 1, savedDiagnostic)
    while #S.errorHistory > 30 do table.remove(S.errorHistory) end
    saveSoon()
    if NX.smartFixRefresh then pcall(NX.smartFixRefresh) end
end

function NX.smartFixCopy()
    if not smartFixLast then
        toast("No errors to copy", "warn")
        return
    end
    local payload = smartFixLast.name .. " [" .. smartFixLast.kind .. "]\n"
        .. smartFixLast.message .. "\n" .. smartFixLast.explanation
    local copied = false
    if type(setclipboard) == "function" then
        copied = pcall(setclipboard, payload)
    end
    if not copied and type(toclipboard) == "function" then
        copied = pcall(toclipboard, payload)
    end
    if copied then
        toast("Error copied", "ok")
    else
        toast("Clipboard API unavailable in this executor", "warn")
        addLog("warn", "Clipboard API unavailable; error remains visible in SMART FIX")
    end
end

------------------------------------------------------------------ loader (safe)
function NX.httpGet(url)
    local ok, res = pcall(function() return game:HttpGet(url) end)
    if ok and type(res) == "string" and res ~= "" then return true, res end
    local firstErr = ok and "empty response" or short(res)
    local rOk, rRes = pcall(function()
        local fn = request or http_request or (syn and syn.request)
        if type(fn) ~= "function" then error("no http function", 0) end
        return fn({Url = url, Method = "GET"})
    end)
    if rOk and type(rRes) == "table" then
        local code = rRes.StatusCode
        if (rRes.Success or code == 200) and type(rRes.Body) == "string" then return true, rRes.Body end
        return false, "HTTP " .. tostring(code or "?")
    end
    return false, firstErr
end

-- Openverse helper: anonymous GET is supported; an optional Bearer token is sent when configured.
function NX.urlEncode(value)
    return (tostring(value or ""):gsub("([^%w%-_%.~])", function(ch)
        return string.format("%%%02X", string.byte(ch))
    end))
end

function NX.openverseGet(url)
    local token = trim(NX.OPENVERSE_ACCESS_TOKEN or "")
    local fn = request or http_request or (syn and syn.request)
    if token ~= "" and type(fn) == "function" then
        local ok, response = pcall(fn, {
            Url = url, Method = "GET",
            Headers = {Authorization = "Bearer " .. token, Accept = "application/json"}
        })
        if ok and type(response) == "table" then
            local code = tonumber(response.StatusCode) or 0
            if (response.Success or code == 200) and type(response.Body) == "string" then
                return true, response.Body
            end
            return false, "HTTP " .. tostring(code)
        end
        return false, short(response or "request failed")
    end
    return NX.httpGet(url)
end

function NX.validateBody(body)
    if type(body) ~= "string" or #trim(body) < 10 then return false, "empty script" end
    if #body > 2 * 1024 * 1024 then return false, "source exceeds the 2 MB safety limit" end
    local head = string.lower(string.sub(body, 1, 200))
    if head:find("<!doctype html", 1, true) or head:find("<html", 1, true) then return false, "link returned an HTML page" end
    if head:match("^%s*404") then return false, "404 not found" end
    return true
end

-- setState(state, msg): "LOADING" | "LOADED" | "ERROR"
function NX.runScript(entry, setState)
    setState = type(setState)=="function" and setState or function() end
    local name = entry.name
    if type(loadstring) ~= "function" then
        smartFixRecord(name, "loadstring is not available here", "environment")
        addLog("error", name .. ": loadstring is not available here")
        toast("loadstring is not available", "error")
        setState("ERROR", "loadstring unavailable")
        return
    end
    local done = false
    local sourceBody = nil
    local function fail(msg)
        if done then return end
        done = true
        if not alive then return end
        msg = short(msg)
        local lowerMsg = string.lower(tostring(msg))
        local failureKind = (lowerMsg:find("compile", 1, true) and "compile")
            or ((lowerMsg:find("runtime", 1, true) or lowerMsg:find("stack traceback", 1, true)) and "runtime")
            or "download"
        smartFixRecord(name, msg, failureKind, sourceBody)
        addLog("error", name .. ": " .. msg)
        toast(name .. ": " .. msg, "error", function() if type(ENV.__NEXUS_OPEN_SMARTFIX)=="function" then ENV.__NEXUS_OPEN_SMARTFIX() end end)
        warn("[NEXUS] " .. name .. ": " .. msg)
        setState("ERROR", msg)
        NX.hideExecuteOverlay()
    end

    setState("LOADING")
    NX.showExecuteOverlay(name,"Connecting to source...")
    addLog("info", "Loading " .. name .. " ...")
    task.delay(NX.LOAD_TIMEOUT, function() if alive and not done then fail("timed out") end end)

    task.spawn(function()
        -- Yield once before network work so the pressed button and loader can render.
        task.wait()
        if done or not alive then return end
        NX.updateExecuteOverlay("Downloading script source...")
        local ok, body = NX.httpGet(entry.url)
        sourceBody = type(body) == "string" and body or nil
        if done or not alive then done=true; return end
        if not ok then
            local networkMessage = string.lower(tostring(body or ""))
            local temporary = networkMessage:find("timeout", 1, true)
                or networkMessage:find("timed out", 1, true)
                or networkMessage:find("connection", 1, true)
                or networkMessage:find("network", 1, true)
                or networkMessage:find("tempor", 1, true)
                or networkMessage:find("429", 1, true)
                or networkMessage:find("500", 1, true)
                or networkMessage:find("502", 1, true)
                or networkMessage:find("503", 1, true)
                or networkMessage:find("504", 1, true)
            if temporary then
                NX.updateExecuteOverlay("Network delay • one retry...")
                addLog("warn", name .. ": temporary network issue; retrying once")
                toast("Network issue • retrying once", "warn")
                task.wait(1)
                if done or not alive then done=true; return end
                ok, body = NX.httpGet(entry.url)
                if done or not alive then done=true; return end
            end
            if not ok then return fail("download failed: " .. tostring(body)) end
        end
        if type(body) == "string" and body:match("^%s*{") then
            local jOk, jd = pcall(function() return HttpService:JSONDecode(body) end)
            if jOk and type(jd) == "table" then
                local inner = (type(jd.script) == "string" and jd.script)
                    or (type(jd.result) == "table" and type(jd.result.script) == "string" and jd.result.script) or nil
                if inner then body = inner end
            end
        end
        NX.updateExecuteOverlay("Validating source...")
        task.wait()
        if done or not alive then return end
        local vOk, vErr = NX.validateBody(body)
        if not vOk then return fail(vErr) end
        NX.updateExecuteOverlay("Compiling Luau source...")
        task.wait()
        if done or not alive then return end
        local cOk, fn, cErr = pcall(loadstring, body)
        if not cOk then return fail("compile: " .. tostring(fn)) end
        if type(fn) ~= "function" then return fail("compile: " .. tostring(cErr)) end

        done = true
        NX.updateExecuteOverlay("Starting script in Delta runtime...")
        task.wait()
        if not alive then NX.hideExecuteOverlay(); return end
        local syncDone, runErr = false, nil
        task.spawn(function()
            if not alive then return end
            local rOk, err = xpcall(fn, function(e) return debug.traceback(tostring(e), 2) end)
            if not rOk then
                runErr = err
                if syncDone and alive then -- error after the script yielded
                    smartFixRecord(name, "runtime error: " .. short(err), "runtime", body)
                    setState("ERROR", "runtime error: " .. short(err))
                    addLog("error", name .. ": runtime error: " .. short(err))
                    toast(name .. ": runtime error", "error")
                    warn("[NEXUS] " .. name .. " runtime error:\n" .. tostring(err))
                end
            end
        end)
        syncDone = true
        if runErr then
            smartFixRecord(name, short(runErr), "runtime", body)
            addLog("error", name .. ": " .. short(runErr))
            toast(name .. ": " .. short(runErr, 45), "error")
            warn("[NEXUS] " .. name .. " error:\n" .. tostring(runErr))
            setState("ERROR", short(runErr))
        else
            addLog("info", name .. " execution started")
            toast(name .. " execution started", "ok")
            setState("LOADED")
            NX.hideExecuteOverlay()
        end
    end)
end

function NX.sourceName(url)
    local h = string.lower(url:match("^https?://([^/]+)") or "")
    if h:find("github", 1, true) then return "GitHub"
    elseif h:find("pastefy", 1, true) then return "Pastefy"
    elseif h:find("scriptblox", 1, true) then return "ScriptBlox" elseif h:find("rscripts", 1, true) then return "RScripts" end
    return h ~= "" and h or "Link"
end

------------------------------------------------------------------ HOME page
NX.homeS = page("Home")
NX.libS = page("Library")
local trendS = page("Trends")
NX.scriptsS = page("Scripts")
NX.perfS = page("Performance")
local setS = page("Settings")
NX.messagesS = page("Messages")
do
    local layoutCard = card(setS, "DEVICE LAYOUT", "Choose a layout preset. Auto detects the current screen; the window keeps margins.", 140)
    local presetButtons = {}
    local presetDefs = {{"AUTO","Auto",0},{"PHONE","Phone",1},{"TABLET","Tablet",2},{"PC","PC",3}}
    for _, def in ipairs(presetDefs) do
        local b = button(layoutCard, def[1], UDim2.new(.25,-8,0,32),
            UDim2.new(def[3]/4, 6, 0, 48), C.panel, 9)
        local presetName = def[2]
        presetButtons[presetName] = b
        b.Activated:Connect(function()
            NX.devicePreset = presetName
            S.uiPreset = NX.devicePreset
            NX.applyDeviceLayout()
            for name, item in pairs(presetButtons) do
                paint(item, name == NX.devicePreset and C.accent or C.panel)
            end
            saveSoon()
            toast("Layout preset: " .. NX.devicePreset, "ok")
        end)
    end
    local scaleLabel = make("TextLabel",{BackgroundTransparency=1,Position=UDim2.new(0,12,0,82),
        Size=UDim2.new(.42,-8,0,18),Text="MANUAL SCALE",TextColor3=C.muted,
        Font=Enum.Font.GothamBold,TextSize=9,TextXAlignment=Enum.TextXAlignment.Left},layoutCard)
    local scaleValue = make("TextLabel",{BackgroundTransparency=1,Position=UDim2.new(.42,0,0,82),
        Size=UDim2.new(.58,-12,0,18),Text=string.format("%.2fx",math.clamp(tonumber(S.uiScale) or 1,.65,1.15)),
        TextColor3=C.text,Font=Enum.Font.Code,TextSize=11,TextXAlignment=Enum.TextXAlignment.Right},layoutCard)
    local scaleDown = button(layoutCard,"−",UDim2.new(0,38,0,26),UDim2.new(0,12,0,104),C.panel,14)
    local scaleUp = button(layoutCard,"+",UDim2.new(0,38,0,26),UDim2.new(0,56,0,104),C.panel,14)
    local function setManualScale(delta)
        S.uiScale=math.clamp((tonumber(S.uiScale) or 1)+delta,.65,1.15)
        winScale.Scale=S.uiScale
        scaleValue.Text=string.format("%.2fx",S.uiScale)
        saveSoon()
    end
    scaleDown.Activated:Connect(function() setManualScale(-.05) end)
    scaleUp.Activated:Connect(function() setManualScale(.05) end)
    for name, item in pairs(presetButtons) do paint(item, name == NX.devicePreset and C.accent or C.panel) end
end
NX.smartFixS = page("SMART FIX")
local novaStudioS = page("NOVA Creator")
NX.collectionsS = page("Collections")
NX.visualsS = page("Visuals")
NX.walkFxS = page("Walk FX")
NX.worldFxS = page("World FX")
NX.emotesS = page("Nova Emotes")
NX.novaToolsS = page("NOVA Tools")
NX.stashS = page("Stash")
NX.consoleS = page("Console")
NX.quickToolsS = page("Quick Tools")
NX.sessionInfoS = page("Session Info")
NX.openverseS = page("OPENVERSE")
NX.movementS = page("MOVEMENT & ESP STUDIO")
NX.logScroll = page("Log")

-- MAILBOX: rich messages (title, full text, code, buttons) + Openverse token reminder every 10 h.
-- No new top-level locals: everything lives in NX / this do-block (Luau 200-locals limit).
do
    NX.OV_TTL = 36000 -- Openverse access tokens live 10 hours
    NX.mailOpen, NX.mailTokenOpen = nil, false
    NX.MAIL = {
        pydroid = "https://play.google.com/store/apps/details?id=ru.iiec.pydroid3",
        ovdocs = "https://api.openverse.org/v1/#tag/auth",
        ovpyT = [===[# -*- coding: utf-8 -*-
# Openverse: получить Access Token (живёт 10 часов).
# Pydroid 3: только стандартные библиотеки, pip не нужен.
import json, os, sys
import urllib.request, urllib.parse, urllib.error

API = "https://api.openverse.org/v1/auth_tokens/"
FILE = os.path.join(os.path.expanduser("~"), "openverse_app.json")
EMAIL = "__EMAIL__"  # почта подставляется автоматически


def post(url, data, as_json=False):
    if as_json:
        body = json.dumps(data).encode("utf-8")
        ctype = "application/json"
    else:
        body = urllib.parse.urlencode(data).encode("utf-8")
        ctype = "application/x-www-form-urlencoded"
    req = urllib.request.Request(url, data=body, method="POST",
        headers={"Content-Type": ctype, "User-Agent": "NexusNova/1.0"})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return json.loads(r.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        print("Ошибка", e.code, e.read().decode("utf-8", "ignore")[:300])
    except Exception as e:
        print("Ошибка сети:", e)
    sys.exit(1)


def load():
    try:
        with open(FILE, encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return None


app = load()
if not app:
    print("Первый запуск: регистрация в Openverse")
    email = EMAIL or input("Ваш email: ").strip()
    name = "NexusNova_" + "".join(c for c in email.split("@")[0] if c.isalnum())
    app = post(API + "register/", {
        "name": name,
        "description": "Personal Roblox UI image search",
        "email": email}, True)
    with open(FILE, "w", encoding="utf-8") as f:
        json.dump(app, f)
    print("Сохранено. Если придёт письмо от Openverse - подтвердите email.")

tok = post(API + "token/", {
    "grant_type": "client_credentials",
    "client_id": app["client_id"],
    "client_secret": app["client_secret"]})

print()
print("ACCESS TOKEN (действует 10 часов):")
print()
print(tok["access_token"])]===],
        bodyRu = [==[Токен Openverse живёт 10 часов — пора получить новый.

1) Установите Pydroid 3 (кнопка «PYDROID 3»).
2) В Pydroid 3 создайте файл openverse_token.py и вставьте код (кнопка «КОПИРОВАТЬ PYTHON»). Библиотеки ставить не нужно.
3) Один раз нажмите «ВВЕСТИ ПОЧТУ» — она вставится в код автоматически и будет в каждом новом письме. Затем нажмите жёлтую кнопку ▶ (первый запуск регистрирует вас, дальше токен выдаётся сразу).
4) В консоли зажмите длинную строку ACCESS TOKEN и нажмите Copy.
5) Вернитесь сюда, нажмите «ВВЕСТИ ТОКЕН» и вставьте его.

Ключи RScripts и RBX это не затрагивает — они живут дольше.]==],
        bodyEn = [==[Your Openverse token lasts 10 hours — time to get a new one.

1) Install Pydroid 3 (button "PYDROID 3").
2) In Pydroid 3 create openverse_token.py and paste the code (button "COPY PYTHON"). No libraries to install.
3) Tap "ENTER EMAIL" once — it is inserted into the code and used in every new message. Then press the yellow ▶ button (the first run registers you, afterwards the token is issued right away).
4) In the console long-press the ACCESS TOKEN line and tap Copy.
5) Come back here, tap "ENTER TOKEN" and paste it.

RScripts and RBX keys are not affected — they last longer.]==],
    }

    function NX.mailText(ref)
        if ref == "ovpy" then
            local email = tostring(S.ovEmail or "")
            return (NX.MAIL.ovpyT:gsub("__EMAIL__", function() return email end))
        end
        return NX.MAIL[ref or ""]
    end

    function NX.mailCopy(text)
        local ok = false
        if type(setclipboard) == "function" then ok = pcall(setclipboard, text) end
        if not ok and type(toclipboard) == "function" then ok = pcall(toclipboard, text) end
        return ok
    end

    function NX.mailAction(a, item)
        local value = NX.mailText(a.ref) or a.value or ""
        if a.kind == "copy" then
            if NX.mailCopy(value) then toast("Copied", "ok") else toast("Clipboard API unavailable in this executor", "warn") end
        elseif a.kind == "url" then
            local opened = pcall(function() game:GetService("GuiService"):OpenBrowserWindow(value) end)
            local copied = NX.mailCopy(value)
            if opened then toast("Link opened" .. (copied and " • copied" or ""), "ok")
            elseif copied then toast("Link copied — paste it into your browser", "ok")
            else toast("Cannot open or copy the link", "warn") end
        elseif a.kind == "email" then
            NX.mailTokenOpen = "email"
            if NX.messageCenterRefresh then NX.messageCenterRefresh() end
        elseif a.kind == "token" then
            NX.mailTokenOpen = true
            if NX.messageCenterRefresh then NX.messageCenterRefresh() end
        end
    end

    function NX.renderMailDetail(parent, item)
        local color = item.kind == "error" and C.error or item.kind == "warn" and C.warn
            or item.kind == "ok" and C.green or C.accent
        local root = make("Frame", {BackgroundColor3 = C.tile, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1}, parent)
        round(root, 13); stroke(root, color, .5, 1); pad(root, 12, 12, 12, 12); list(root, 8)
        local order = 0
        local function nextO() order += 1; return order end
        local top = make("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 28), LayoutOrder = nextO()}, root)
        local back = button(top, "BACK", UDim2.new(0, 84, 0, 28), UDim2.new(), C.panel, 11)
        pad(back, 26, 4, 0, 0)
        pcall(NX.drawNavIcon, back, "MAIL_BACK", C.text, UDim2.new(0, 7, .5, -9), 18)
        back.Activated:Connect(function()
            NX.mailOpen = nil; NX.mailTokenOpen = false
            NX.messageCenterRefresh()
        end)
        make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.new(1, -70, 0, 5), Size = UDim2.new(0, 70, 0, 18),
            Text = string.upper(tostring(item.kind or "info")), TextColor3 = color, Font = Enum.Font.GothamBold,
            TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right}, top)
        make("TextLabel", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            Text = tostring(item.title or string.upper(tostring(item.kind or "info"))), TextColor3 = C.text,
            Font = Enum.Font.GothamBold, TextSize = 15, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = nextO()}, root)
        make("TextLabel", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 12),
            Text = os.date("%d %b • %H:%M:%S", item.time or os.time()), TextColor3 = C.muted, Font = Enum.Font.Code,
            TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = nextO()}, root)
        make("TextLabel", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            Text = tostring(item.body or item.text or ""), TextColor3 = C.text, Font = Enum.Font.Gotham, TextSize = 12,
            TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
            LayoutOrder = nextO()}, root)
        local code = item.codeRef and NX.mailText(item.codeRef)
        if code then
            make("TextLabel", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 14), Text = "PYTHON • Pydroid 3",
                TextColor3 = C.muted, Font = Enum.Font.GothamBold, TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = nextO()}, root)
            local cb = make("TextBox", {BackgroundColor3 = C.panel, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y, Text = code, TextColor3 = C.text, Font = Enum.Font.Code,
                TextSize = 10, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Top, MultiLine = true, ClearTextOnFocus = false,
                TextEditable = false, LayoutOrder = nextO()}, root)
            round(cb, 8); pad(cb, 8, 8, 8, 8)
        end
        if item.tokenInput and NX.mailTokenOpen == "email" then
            local ep = make("Frame", {BackgroundColor3 = C.panel, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 98),
                LayoutOrder = nextO()}, root)
            round(ep, 10)
            make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.new(0, 10, 0, 6), Size = UDim2.new(1, -20, 0, 16),
                Text = "YOUR EMAIL (inserted into the Python code)", TextColor3 = C.muted, Font = Enum.Font.GothamBold,
                TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left}, ep)
            local eb = make("TextBox", {Position = UDim2.new(0, 10, 0, 28), Size = UDim2.new(1, -20, 0, 28),
                BackgroundColor3 = C.tile, Text = "", PlaceholderText = (tostring(S.ovEmail or "") ~= "" and tostring(S.ovEmail)) or "name@example.com",
                TextColor3 = C.text, PlaceholderColor3 = C.muted, Font = Enum.Font.Code, TextSize = 12, TextWrapped = false,
                ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0}, ep)
            round(eb, 7)
            local es = button(ep, "SAVE EMAIL", UDim2.new(1, -20, 0, 30), UDim2.new(0, 10, 0, 62), C.accent, 12)
            es.Activated:Connect(function()
                local mail = eb.Text:gsub("%s", "")
                if mail ~= "" and (#mail > 100 or not mail:match("^[%w%._%%%+%-]+@[%w%.%-]+%.%a+$")) then
                    toast("Enter a valid email", "warn"); return
                end
                S.ovEmail = mail ~= "" and mail or nil
                saveSoon()
                NX.mailTokenOpen = false
                toast(mail ~= "" and "Email saved — Python code updated" or "Email cleared", "ok")
                NX.messageCenterRefresh()
            end)
        end
        if item.tokenInput and NX.mailTokenOpen == true then
            local keyApi = ENV.__NEXUS_KEYAPI
            local tp = make("Frame", {BackgroundColor3 = C.panel, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 98),
                LayoutOrder = nextO()}, root)
            round(tp, 10)
            make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.new(0, 10, 0, 6), Size = UDim2.new(1, -20, 0, 16),
                Text = "OPENVERSE TOKEN (only this key)", TextColor3 = C.muted, Font = Enum.Font.GothamBold, TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Left}, tp)
            local tb = make("TextBox", {Position = UDim2.new(0, 10, 0, 28), Size = UDim2.new(1, -20, 0, 28),
                BackgroundColor3 = C.tile, Text = "", PlaceholderText = (type(keyApi) == "table" and keyApi.status("openverse")) or "paste token",
                TextColor3 = C.text, PlaceholderColor3 = C.muted, Font = Enum.Font.Code, TextSize = 12, TextWrapped = false,
                ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0}, tp)
            round(tb, 7)
            local sv = button(tp, "SAVE TOKEN", UDim2.new(1, -20, 0, 30), UDim2.new(0, 10, 0, 62), C.accent, 12)
            sv.Activated:Connect(function()
                local text = tb.Text
                if text:gsub("%s", "") == "" then toast("Paste the token first", "warn"); return end
                if type(keyApi) ~= "table" then toast("Key storage unavailable", "error"); return end
                local ok, err = keyApi.set("openverse", text)
                tb.Text = ""
                if ok then
                    NX.mailTokenOpen = false
                    toast("OPENVERSE TOKEN: " .. (err or "saved"), err and "warn" or "ok")
                else
                    toast("OPENVERSE TOKEN: " .. tostring(err), "error")
                end
            end)
        end
        if type(item.actions) == "table" and #item.actions > 0 then
            local grid = make("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nextO()}, root)
            local gl = Instance.new("UIGridLayout")
            gl.CellSize = UDim2.new(.5, -4, 0, 34); gl.CellPadding = UDim2.fromOffset(8, 8)
            gl.SortOrder = Enum.SortOrder.LayoutOrder; gl.Parent = grid
            for i, a in ipairs(item.actions) do
                local b = button(grid, tostring(a.label or "ACTION"), UDim2.new(), UDim2.new(),
                    a.kind == "token" and C.accent or C.panel, 10)
                b.LayoutOrder = i
                if a.icon and NX.LUCIDE_ICON_NAMES[a.icon] then
                    pad(b, 30, 6, 0, 0)
                    pcall(NX.drawNavIcon, b, a.icon, C.text, UDim2.new(0, 8, .5, -9), 18)
                end
                b.Activated:Connect(function() NX.mailAction(a, item) end)
            end
        end
    end

    function NX.sendOvTokenMail(openNow)
        local ru = tostring(S.language) == "RU" or tostring(S.language) == "UK"
        local item = NX.addMail({
            id = "ov_token", sticky = true, kind = "warn", codeRef = "ovpy", tokenInput = true,
            title = ru and "Поменяйте токен Openverse" or "Replace your Openverse token",
            body = ru and NX.MAIL.bodyRu or NX.MAIL.bodyEn,
            actions = {
                {label = ru and "КОПИРОВАТЬ PYTHON" or "COPY PYTHON", kind = "copy", ref = "ovpy", icon = "MAIL_COPY"},
                {label = (tostring(S.ovEmail or "") ~= "" and "✓ " or "") .. (ru and "ВВЕСТИ ПОЧТУ" or "ENTER EMAIL"), kind = "email", icon = "MAIL_EMAIL"},
                {label = ru and "ВВЕСТИ ТОКЕН" or "ENTER TOKEN", kind = "token", icon = "MAIL_TOKEN"},
                {label = ru and "ТУТОРИАЛ: PYDROID 3" or "TUTORIAL: PYDROID 3", kind = "url", ref = "pydroid", icon = "MAIL_TUTORIAL"},
            },
        })
        if openNow then
            item.read = true
            S.messageUnread = math.max(0, (tonumber(S.messageUnread) or 0) - 1)
            NX.mailOpen = item; NX.mailTokenOpen = false
            switch("Messages")
            if NX.messageCenterRefresh then NX.messageCenterRefresh() end
        end
    end

    -- A fresh token was saved: drop the reminder and restart the 10-hour clock.
    NX.onOvTokenSaved = function()
        S.ovNextAlert = os.time() + NX.OV_TTL
        for i = #messageCenterItems, 1, -1 do
            if messageCenterItems[i].id == "ov_token" then table.remove(messageCenterItems, i) end
        end
        NX.mailOpen = nil; NX.mailTokenOpen = false
        S.messageUnread = math.clamp(math.floor(tonumber(S.messageUnread) or 0), 0, #messageCenterItems)
        saveSoon()
        if NX.messageCenterRefresh then pcall(NX.messageCenterRefresh) end
    end

    task.spawn(function()
        if type(S.ovNextAlert) ~= "number" then S.ovNextAlert = os.time() + NX.OV_TTL; saveSoon() end
        while alive do
            if os.time() >= S.ovNextAlert then
                S.ovNextAlert = os.time() + NX.OV_TTL
                saveSoon()
                pcall(NX.sendOvTokenMail, false)
            end
            task.wait(30)
        end
    end)

    -- Shortcut card on the Openverse page: opens the token mail any time.
    local ovMailCard = card(NX.openverseS, "OPENVERSE TOKEN", "Python code • instructions • token-only input", 78, 120)
    local ovMailBtn = button(ovMailCard, "OPEN", UDim2.new(0, 84, 0, 28), UDim2.new(1, -97, 0, 40), C.accent, 11)
    ovMailBtn.Activated:Connect(function() NX.sendOvTokenMail(true) end)
end

-- Stage 13 Notification Center: category filters, richer cards and per-item actions.
-- Existing message storage, expiry policy, unread counter and toast pipeline are preserved.
do
    local headerCard = card(NX.messagesS, "NOTIFICATION CENTER", "Tap a message to read it in full • buttons inside • filter by type. Regular messages expire after 1 hour.", 82)
    local clearMessagesBtn = button(headerCard, "CLEAR ALL", UDim2.new(0,88,0,27), UDim2.new(1,-100,0,39), C.panel, 9)
    local filterBar = make("Frame", {BackgroundTransparency=1, Size=UDim2.new(1,0,0,32), LayoutOrder=NX.nextOrder()}, NX.messagesS)
    local filterLayout=Instance.new("UIListLayout"); filterLayout.FillDirection=Enum.FillDirection.Horizontal; filterLayout.Padding=UDim.new(0,6); filterLayout.SortOrder=Enum.SortOrder.LayoutOrder; filterLayout.Parent=filterBar
    local activeFilter="ALL"
    local messageList = make("Frame", {BackgroundTransparency=1, Size=UDim2.new(1,0,0,0),
        AutomaticSize=Enum.AutomaticSize.Y, LayoutOrder=NX.nextOrder()}, NX.messagesS)
    list(messageList, 8)
    local filters={"ALL","INFO","OK","WARN","ERROR"}
    local filterButtons={}
    local function filterMatches(item)
        return activeFilter=="ALL" or string.upper(tostring(item.kind or "info"))==activeFilter
    end
    NX.messageCenterRefresh = function()
        for _, child in ipairs(messageList:GetChildren()) do if child:IsA("GuiObject") then child:Destroy() end end
        if NX.mailOpen and not table.find(messageCenterItems, NX.mailOpen) then NX.mailOpen = nil; NX.mailTokenOpen = false end
        filterBar.Visible = NX.mailOpen == nil
        if NX.mailOpen then
            NX.renderMailDetail(messageList, NX.mailOpen)
            if messageBadge then messageBadge.Visible = (tonumber(S.messageUnread) or 0) > 0 end
            return
        end
        local visibleCount=0
        for index = #messageCenterItems, 1, -1 do
            local item = messageCenterItems[index]
            if filterMatches(item) then
                visibleCount+=1
                local color = item.kind == "error" and C.error or item.kind == "warn" and C.warn
                    or item.kind == "ok" and C.green or C.accent
                local row = make("Frame", {BackgroundColor3=C.tile, BackgroundTransparency=.04, BorderSizePixel=0,
                    Size=UDim2.new(1,0,0,76), LayoutOrder=visibleCount}, messageList)
                round(row, 13); stroke(row, color, .55, 1)
                make("Frame", {BackgroundColor3=color, BorderSizePixel=0, Size=UDim2.new(0,4,1,-14),
                    Position=UDim2.new(0,7,0,7)}, row)
                local tag=make("TextLabel",{BackgroundColor3=color:Lerp(C.tile,.45),Position=UDim2.new(0,17,0,8),
                    Size=UDim2.new(0,49,0,17),Text=string.upper(tostring(item.kind or "INFO")),TextColor3=color,
                    Font=Enum.Font.GothamBold,TextSize=8,BorderSizePixel=0},row); round(tag,6)
                make("TextLabel", {BackgroundTransparency=1, Position=UDim2.new(0,17,0,28),
                    Size=UDim2.new(1,-82,0,30), Text=tostring(item.text or "Notification"),
                    TextColor3=C.text, Font=Enum.Font.GothamMedium, TextSize=11,
                    TextWrapped=true, TextXAlignment=Enum.TextXAlignment.Left,
                    TextYAlignment=Enum.TextYAlignment.Center}, row)
                make("TextLabel", {BackgroundTransparency=1, Position=UDim2.new(0,17,1,-16),
                    Size=UDim2.new(1,-85,0,11), Text=os.date("%d %b • %H:%M:%S", item.time or os.time()),
                    TextColor3=C.muted, Font=Enum.Font.Code, TextSize=9,
                    TextXAlignment=Enum.TextXAlignment.Left}, row)
                make("TextLabel",{BackgroundTransparency=1,Position=UDim2.new(1,-66,1,-16),Size=UDim2.new(0,56,0,11),
                    Text=(item.actions and "BUTTONS ›" or "OPEN ›"),TextColor3=color,Font=Enum.Font.GothamBold,TextSize=8,
                    TextXAlignment=Enum.TextXAlignment.Right},row)
                local openBtn=make("TextButton",{BackgroundTransparency=1,Text="",Size=UDim2.new(1,-40,1,0),BorderSizePixel=0,AutoButtonColor=false},row)
                openBtn.Activated:Connect(function()
                    NX.mailOpen=item; NX.mailTokenOpen=false
                    if not item.read then item.read=true; S.messageUnread=math.max(0,(tonumber(S.messageUnread) or 0)-1); saveSoon() end
                    NX.messageCenterRefresh()
                end)
                local remove=make("TextButton",{Position=UDim2.new(1,-31,0,8),Size=UDim2.fromOffset(23,23),
                    BackgroundColor3=C.panel,Text="×",TextColor3=C.muted,Font=Enum.Font.GothamBold,TextSize=15,
                    BorderSizePixel=0,AutoButtonColor=false},row); round(remove,7)
                remove.Activated:Connect(function()
                    for i=#messageCenterItems,1,-1 do if messageCenterItems[i]==item then table.remove(messageCenterItems,i); break end end
                    S.messageUnread=math.max(0,(tonumber(S.messageUnread) or 0)-1); saveSoon(); NX.messageCenterRefresh()
                end)
            end
        end
        if visibleCount==0 then
            local empty=make("TextLabel",{BackgroundTransparency=1,Size=UDim2.new(1,0,0,42),Text="No notifications in this category",
                TextColor3=C.muted,Font=Enum.Font.Gotham,TextSize=11},messageList)
        end
        if messageBadge then messageBadge.Visible = (tonumber(S.messageUnread) or 0) > 0 end
    end
    for i,filterName in ipairs(filters) do
        local fb=button(filterBar,filterName,UDim2.new(0,filterName=="ALL" and 48 or 54,0,27),UDim2.new(),C.tile,8)
        filterButtons[filterName]=fb
        fb.Activated:Connect(function()
            activeFilter=filterName
            for name,b in pairs(filterButtons) do b.BackgroundColor3=name==activeFilter and C.accent or C.tile end
            NX.messageCenterRefresh()
        end)
    end
    filterButtons.ALL.BackgroundColor3=C.accent
    clearMessagesBtn.Activated:Connect(function()
        table.clear(messageCenterItems); S.messageUnread=0; saveSoon(); NX.messageCenterRefresh()
    end)
    NX.pruneMessages(); NX.messageCenterRefresh()
end

NX.N = 30
NX.hist, NX.bars = {}, {}
for i = 1, NX.N do NX.hist[i] = 0 end
NX.fpsV, NX.pingV, NX.timeV, NX.playersV = nil, nil, nil, nil

do
    local f = card(NX.homeS, "Welcome, " .. player.DisplayName, "NEXUS + NOVA • community search • personal collections • v" .. NX.VERSION, 84)
    f.BackgroundColor3 = Color3.new(1, 1, 1)
    local g = Instance.new("UIGradient"); g.Rotation = 20; g.Parent = f
    onAccent(function() g.Color = ColorSequence.new(C.accent:Lerp(C.tile, .55), C.tile) end)

    local grid = make("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = NX.nextOrder()}, NX.homeS)
    local gl = Instance.new("UIGridLayout")
    gl.CellSize = UDim2.new(.5, -5, 0, 66); gl.CellPadding = UDim2.fromOffset(10, 10); gl.SortOrder = Enum.SortOrder.LayoutOrder; gl.Parent = grid
    local function tile(label, color, order)
        local t = make("Frame", {BackgroundColor3 = C.tile, BorderSizePixel = 0, LayoutOrder = order}, grid)
        round(t, 13); accentStroke(t, .8, 1)
        make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.new(0, 13, 0, 8), Size = UDim2.new(1, -26, 0, 16), Text = label,
            TextColor3 = C.muted, Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left}, t)
        return make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.new(0, 13, 0, 26), Size = UDim2.new(1, -26, 0, 32), Text = "--",
            TextColor3 = color, Font = Enum.Font.GothamBold, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left}, t)
    end
    NX.fpsV = tile("FPS", C.green, 1)
    NX.pingV = tile("PING", C.warn, 2)
    NX.timeV = tile("LOCAL TIME", C.accent, 3); NX.bindAccent(NX.timeV, "TextColor3")
    NX.playersV = tile("PLAYERS", C.text, 4)

    local perf = card(NX.homeS, "FPS history", "", 96)
    local chart = make("Frame", {BackgroundTransparency = 1, Position = UDim2.new(0, 13, 0, 34), Size = UDim2.new(1, -26, 1, -44)}, perf)
    for i = 1, NX.N do
        NX.bars[i] = make("Frame", {AnchorPoint = Vector2.new(0, 1), Position = UDim2.new((i - 1) / NX.N, 0, 1, 0),
            Size = UDim2.new(1 / NX.N, -2, .04, 0), BackgroundColor3 = C.muted, BorderSizePixel = 0}, chart)
        round(NX.bars[i], 2)
    end

    local function yn(v)
        local col = v and C.green or C.error
        return '<font color="#' .. col:ToHex() .. '">' .. (v and "OK" or "NO") .. "</font>"
    end
    local okHG, hg = pcall(function() return game.HttpGet end)
    local hasReq = false
    pcall(function() hasReq = (request or http_request or (syn and syn.request)) ~= nil end)
    local _, _, envS = card(NX.homeS, "Environment", "", 70)
    envS.RichText = true
    envS.Text = "loadstring " .. yn(type(loadstring) == "function") .. "   •   HTTP " .. yn((okHG and hg ~= nil) or hasReq)
        .. "   •   Save " .. yn(NX.canFS)

    local navCard=card(NX.homeS,"QUICK NAVIGATION","Jump directly to the main workspaces",138)
    local navGrid=make("Frame",{BackgroundTransparency=1,Position=UDim2.fromOffset(10,42),Size=UDim2.new(1,-20,0,86)},navCard)
    local navLayout=Instance.new("UIGridLayout"); navLayout.CellSize=UDim2.new(.25,-6,0,38); navLayout.CellPadding=UDim2.fromOffset(7,7); navLayout.SortOrder=Enum.SortOrder.LayoutOrder; navLayout.Parent=navGrid
    for order,def in ipairs({{"Library","Library"},{"Trends","Trends"},{"Scripts","Scripts"},{"OPENVERSE","Openverse"}}) do
        local tileBtn=button(navGrid,"",UDim2.new(1,0,0,38),nil,C.panel,10); tileBtn.LayoutOrder=order
        NX.drawNavIcon(tileBtn,def[1],C.accent,UDim2.fromOffset(7,9),20)
        make("TextLabel",{BackgroundTransparency=1,Position=UDim2.new(0,31,0,0),Size=UDim2.new(1,-34,1,0),
            Text=def[2],TextColor3=C.text,Font=Enum.Font.GothamMedium,TextSize=10,
            TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd},tileBtn)
        tileBtn.Activated:Connect(function() switch(def[1]) end)
    end
end


-- STAGE 6: Home identity/status panel and project feedback credits.
do
    local profile = card(NX.homeS, "PLAYER PROFILE", "Your live Roblox identity", 112)
    local avatar = make("ImageLabel", {
        Name = "HomePlayerAvatar", BackgroundColor3 = C.tile,
        Position = UDim2.fromOffset(13, 43), Size = UDim2.fromOffset(58, 58),
        Image = "", ScaleType = Enum.ScaleType.Crop, BorderSizePixel = 0
    }, profile)
    round(avatar, 29)
    accentStroke(avatar, 1, 1)

    local display = make("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(82, 42),
        Size = UDim2.new(1, -95, 0, 23), Text = player.DisplayName,
        TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 16,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd
    }, profile)
    local username = make("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(82, 66),
        Size = UDim2.new(1, -95, 0, 18), Text = "@" .. player.Name,
        TextColor3 = C.muted, Font = Enum.Font.Gotham, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd
    }, profile)
    local userid = make("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(82, 85),
        Size = UDim2.new(1, -95, 0, 15), Text = "UserId: " .. tostring(player.UserId),
        TextColor3 = C.muted, Font = Enum.Font.Code, TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left
    }, profile)

    task.spawn(function()
        local ok, image = pcall(function()
            return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
        end)
        if ok and image and avatar and avatar.Parent then avatar.Image = image end
    end)

    local statusCard = card(NX.homeS, "LIVE STATUS", "Client and server information • updates automatically", 126)
    local statusLabel = make("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(13, 38),
        Size = UDim2.new(1, -26, 1, -45), Text = "Client: checking...\nCharacter: checking...\nNetwork: checking...\nDevice: checking...",
        TextColor3 = C.text, Font = Enum.Font.Gotham, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
        TextWrapped = true
    }, statusCard)

    local function refreshHomeStatus()
        if not statusLabel or not statusLabel.Parent then return end
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local rootPart = character and character:FindFirstChild("HumanoidRootPart")
        local healthText = humanoid and string.format("%d/%d HP", math.max(0, math.floor(humanoid.Health)), math.floor(humanoid.MaxHealth)) or "not spawned"
        local aliveText = humanoid and humanoid.Health > 0 and "Alive" or "Dead / respawning"
        local device = "Desktop"
        pcall(function()
            if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then device = "Touch / tablet"
            elseif UserInputService.TouchEnabled then device = "Touch + keyboard" end
        end)
        local pingText = "unavailable"
        pcall(function() pingText = tostring(math.floor(NX.Stats.Network.ServerStatsItem["Data Ping"]:GetValue())) .. " ms" end)
        local network = (game.JobId ~= "" and "Connected server" or "Studio / local session")
        statusLabel.Text = string.format(
            "Account: %s  •  UserId %d\nCharacter: %s  •  %s\nPosition: %s\nNetwork: %s  •  Ping: %s\nDevice: %s  •  Players: %d/%d",
            player.Name, player.UserId, aliveText, healthText,
            rootPart and string.format("%d, %d, %d", math.floor(rootPart.Position.X), math.floor(rootPart.Position.Y), math.floor(rootPart.Position.Z)) or "unavailable",
            network, pingText, device, #Players:GetPlayers(), Players.MaxPlayers
        )
    end
    task.spawn(function()
        while alive and statusLabel and statusLabel.Parent do
            pcall(refreshHomeStatus)
            task.wait(2)
        end
    end)

    local feedback = card(NX.homeS, "PROJECT FEEDBACK & CREDITS",
        "NEXUS X NOVA • project notes and contributors", 210)
    local ownerAvatar = make("ImageLabel", {
        Name = "FeedbackOwnerAvatar", BackgroundColor3 = C.tile,
        Position = UDim2.fromOffset(13, 43), Size = UDim2.fromOffset(48, 48),
        Image = "", ScaleType = Enum.ScaleType.Crop, BorderSizePixel = 0
    }, feedback)
    round(ownerAvatar, 24)
    accentStroke(ownerAvatar, 1, 1)
    task.spawn(function()
        local ok, image = pcall(function()
            return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
        end)
        if ok and image and ownerAvatar and ownerAvatar.Parent then ownerAvatar.Image = image end
    end)

    make("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(72, 43),
        Size = UDim2.new(1, -84, 0, 21), Text = "PROJECT OWNER • " .. player.DisplayName,
        TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd
    }, feedback)
    make("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(72, 65),
        Size = UDim2.new(1, -84, 0, 28),
        Text = "Created and directed by the project owner. AI helpers contributed to debugging, code review and improvement suggestions.",
        TextColor3 = C.muted, Font = Enum.Font.Gotham, TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
        TextWrapped = true
    }, feedback)

    local credits = {
        {tag = "GPT", name = "Chris • architecture & debugging", color = Color3.fromRGB(40, 170, 135)},
        {tag = "C", name = "Emgold • interface ideas & design review", color = Color3.fromRGB(190, 135, 235)},
        {tag = "G", name = "Karbi • research & verification", color = Color3.fromRGB(90, 155, 245)}
    }
    for i, item in ipairs(credits) do
        local y = 105 + (i - 1) * 25
        local bubble = make("Frame", {
            BackgroundColor3 = item.color, Position = UDim2.fromOffset(14, y),
            Size = UDim2.fromOffset(21, 21), BorderSizePixel = 0
        }, feedback)
        round(bubble, 11)
        make("TextLabel", {
            BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = item.tag,
            TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 9
        }, bubble)
        make("TextLabel", {
            BackgroundTransparency = 1, Position = UDim2.fromOffset(44, y),
            Size = UDim2.new(1, -56, 0, 21), Text = item.name,
            TextColor3 = C.text, Font = Enum.Font.Gotham, TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd
        }, feedback)
    end
    make("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 13, 1, -21),
        Size = UDim2.new(1, -26, 0, 15),
        Text = "Feedback: ideas and bug reports can be added in a future update.",
        TextColor3 = C.muted, Font = Enum.Font.Gotham, TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd
    }, feedback)
end

function NX.updateStats(fps)
    NX.fpsV.Text = fps .. " FPS"
    NX.fpsV.TextColor3 = fps >= 50 and C.green or (fps >= 30 and C.warn or C.error)
    local ping = "--"
    pcall(function() ping = math.floor(NX.Stats.Network.ServerStatsItem["Data Ping"]:GetValue()) .. " ms" end)
    NX.pingV.Text = ping
    NX.timeV.Text = os.date("%H:%M:%S")
    NX.playersV.Text = #Players:GetPlayers() .. " / " .. Players.MaxPlayers
    table.remove(NX.hist, 1); table.insert(NX.hist, fps)
    for i = 1, NX.N do
        local v = NX.hist[i]
        NX.bars[i].Size = UDim2.new(1 / NX.N, -2, math.clamp(v / 120, .04, 1), 0)
        NX.bars[i].BackgroundColor3 = v >= 50 and C.green or (v >= 30 and C.warn or (v > 0 and C.error or C.muted))
    end
end

do
    local frames, acc = 0, 0
    track(NX.RunService.Heartbeat:Connect(function(dt)
        frames += 1; acc += dt
        if acc >= 1 then
            local fps = math.floor(frames / acc + .5)
            frames = 0; acc = 0
            pcall(NX.updateStats, fps)
        end
    end))
end

------------------------------------------------------------------ LIBRARY page
NX.filterMode = "All"
local refreshLibrary
local refreshTrends
NX.entries = {}
NX.customLibraryRows = {}
NX.scriptExecutionLocks = {}
NX.autoExecuteStartedIds = {}

NX.librarySearchQuery = ""
NX.librarySortMode = "Newest"

-- Persistent personal Library. This is deliberately separate from settings so script
-- contents cannot be lost when a settings migration occurs.
NX.USER_LIBRARY_FILE = "NEXUS_X_NOVA_library.json"
local userLibrary = {}
NX.userLibraryReady = false

function NX.libraryRead()
    if type(isfile) ~= "function" or type(readfile) ~= "function" then
        return false, "File read API unavailable"
    end
    local ok, decoded = pcall(function()
        if not isfile(NX.USER_LIBRARY_FILE) then return {} end
        return HttpService:JSONDecode(readfile(NX.USER_LIBRARY_FILE))
    end)
    if not ok or type(decoded) ~= "table" then
        return false, "Library file could not be read"
    end
    local list = type(decoded.items) == "table" and decoded.items or decoded
    for _, item in ipairs(list) do
        if type(item) == "table" and type(item.name) == "string" and
            (type(item.code) == "string" or type(item.url) == "string") then
            item.id = tostring(item.id or HttpService:GenerateGUID(false))
            item.favorite = item.favorite == true
            item.autoExecute = item.autoExecute == true and type(item.code) == "string" and trim(item.code) ~= ""
            item.createdAt = tonumber(item.createdAt) or os.time()
            item.category = tostring(item.category or "General")
            item.game = tostring(item.game or "")
            item.description = tostring(item.description or item.note or "")
            item.tags = type(item.tags) == "table" and item.tags or {}
            userLibrary[#userLibrary + 1] = item
        end
    end
    NX.userLibraryReady = true
    return true
end

local function libraryWrite()
    if type(writefile) ~= "function" then
        return false, "File write API unavailable in this executor"
    end
    local ok, encoded = pcall(function()
        return HttpService:JSONEncode({version=1, updatedAt=os.time(), items=userLibrary})
    end)
    if not ok then return false, "Could not encode Library data" end
    local wrote = pcall(function() writefile(NX.USER_LIBRARY_FILE, encoded) end)
    if not wrote then return false, "Could not write Library file" end
    -- Verify the write instead of displaying a false success notification.
    if type(readfile) == "function" then
        local verified, saved = pcall(function() return readfile(NX.USER_LIBRARY_FILE) end)
        if not verified or saved ~= encoded then return false, "Library write could not be verified" end
    end
    NX.userLibraryReady = true
    return true
end

function NX.libraryMigrateStash()
    if #userLibrary > 0 or type(isfile) ~= "function" or type(readfile) ~= "function" then return end
    local ok, data = pcall(function()
        local path = "NEXUS_X_NOVA_stash.json"
        if not isfile(path) then return nil end
        return HttpService:JSONDecode(readfile(path))
    end)
    if ok and type(data) == "table" and type(data.scripts) == "table" then
        for _, old in ipairs(data.scripts) do
            if type(old) == "table" and type(old.name) == "string" and type(old.code) == "string" then
                userLibrary[#userLibrary + 1] = {
                    id=HttpService:GenerateGUID(false), name=old.name, code=old.code,
                    category=old.folder or "General", game="", description="Imported from previous Stash",
                    tags={"migrated"}, favorite=false, createdAt=os.time(), source="Stash migration"
                }
            end
        end
        if #userLibrary > 0 then libraryWrite() end
    end
end

NX.libraryReadOk, NX.libraryReadError = NX.libraryRead()
if NX.libraryReadOk then
    NX.libraryMigrateStash()
else
    -- Keep the interface usable; the save action will report the actual filesystem limitation.
    NX.userLibraryReady = false
end

function NX.libraryFindById(id)
    for index, item in ipairs(userLibrary) do
        if item.id == id then return item, index end
    end
end


-- Stage 6: one transactional upsert path is shared by quick-save and GitHub RAW import.
function NX.libraryUpsert(entry)
    if type(entry) ~= "table" or trim(entry.name or "") == "" then
        return false, "A script name is required"
    end
    if type(writefile) ~= "function" then return false, "Executor file saving is unavailable" end
    if #userLibrary >= 500 then
        local foundUrl = false
        for _, item in ipairs(userLibrary) do
            if entry.url and item.url == entry.url then foundUrl = true; break end
        end
        if not foundUrl then return false, "Library limit reached (500 scripts)" end
    end
    local snapshotOk, snapshot = pcall(function()
        return HttpService:JSONDecode(HttpService:JSONEncode(userLibrary))
    end)
    if not snapshotOk then return false, "Could not create a safe Library backup" end

    local existing
    if type(entry.url) == "string" and entry.url ~= "" then
        for _, item in ipairs(userLibrary) do
            if item.url == entry.url then existing = item; break end
        end
    end
    local baseName = trim(entry.name)
    local candidate, suffix = baseName, 2
    local function nameTaken(value, except)
        for _, item in ipairs(userLibrary) do
            if item ~= except and string.lower(item.name) == string.lower(value) then return true end
        end
        return false
    end
    while nameTaken(candidate, existing) do
        candidate = baseName .. " (" .. tostring(suffix) .. ")"
        suffix += 1
    end
    entry.name = candidate
    if existing then
        local oldCode = existing.code
        if type(entry.code) == "string" and trim(entry.code) ~= "" and entry.code ~= oldCode then
            existing.autoExecute = false
        end
        for key, value in pairs(entry) do
            if key ~= "id" and key ~= "createdAt" then existing[key] = value end
        end
        if trim(entry.code or "") == "" and trim(oldCode or "") ~= "" then existing.code = oldCode end
        existing.updatedAt = os.time()
    else
        entry.id = HttpService:GenerateGUID(false)
        entry.createdAt = tonumber(entry.createdAt) or os.time()
        entry.favorite = entry.favorite == true
        entry.autoExecute = entry.autoExecute == true and trim(entry.code or "") ~= ""
        entry.category = tostring(entry.category or "General")
        entry.game = tostring(entry.game or "")
        entry.description = tostring(entry.description or "")
        entry.tags = type(entry.tags) == "table" and entry.tags or {}
        entry.code = type(entry.code) == "string" and entry.code or ""
        userLibrary[#userLibrary+1] = entry
    end

    local saved, err = libraryWrite()
    if not saved then
        userLibrary = snapshot
        return false, tostring(err or "Library write failed")
    end
    return true, existing and "updated" or "saved", existing and existing.name or entry.name
end

NX.trendsIntro = card(trendS, "Trends & Search", "Search ScriptBlox, RScripts or RBX. Pick one source; results appear as rich script cards.", 66)
NX.trendsIntro.LayoutOrder = 1
NX.searchRow = make("Frame", {LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1}, trendS)
local search = make("TextBox", {Size = UDim2.new(1, -92, 1, 0), BackgroundColor3 = C.panel, PlaceholderText = "Search scripts across the selected source…",
    PlaceholderColor3 = C.muted, Text = "", TextColor3 = C.text, Font = Enum.Font.Gotham, TextSize = 14, ClearTextOnFocus = false,
    TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0}, NX.searchRow)
round(search, 11); pad(search, 12, 12, 0, 0)
local searchButton = button(NX.searchRow, "SEARCH", UDim2.new(0, 84, 1, 0), UDim2.new(1, -84, 0, 0), C.accent, 11)
onAccent(function() paint(searchButton, C.accent) end)
do
    local st = stroke(search, C.muted, .8, 1)
    search.Focused:Connect(function() tween(st, .15, {Color = C.accent, Transparency = .2}) end)
    search.FocusLost:Connect(function() tween(st, .15, {Color = C.muted, Transparency = .8}) end)
end
local searchStatus = make("TextLabel", {LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1,
    Text = "Choose ScriptBlox, RScripts or RBX • search runs on request", TextColor3 = C.muted,
    Font = Enum.Font.Gotham, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left}, trendS)

NX.sourceRow = make("Frame", {LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1}, trendS)
list(NX.sourceRow, 8, Enum.FillDirection.Horizontal)
NX.scriptBloxButton = button(NX.sourceRow, "SCRIPTBLOX", UDim2.new(1/3, -6, 0, 32), nil, C.accent, 11)
NX.rscriptsButton = button(NX.sourceRow, "RSCRIPTS", UDim2.new(1/3, -6, 0, 32), nil, C.panel, 11)
NX.rbxSourceButton = button(NX.sourceRow, "RBX", UDim2.new(1/3, -6, 0, 32), nil, C.panel, 11)
-- Secondary trend actions and ScriptBlox pager. State lives in MP to keep top-level locals low.
local MP = {pg = {ScriptBlox = {page = 1, total = 1, query = ""}}}
MP.row2 = make("Frame", {LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1}, trendS)
list(MP.row2, 8, Enum.FillDirection.Horizontal)
NX.trendingButton = button(MP.row2, "RS TRENDS", UDim2.new(0, 104, 0, 32), nil, C.panel, 11)
MP.sbTrendButton = button(MP.row2, "SB TRENDING", UDim2.new(0, 118, 0, 32), nil, C.panel, 11)
MP.pager = make("Frame", {LayoutOrder = 7, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, Visible = false}, trendS)
MP.prev = button(MP.pager, "< PREV", UDim2.new(0, 92, 0, 32), UDim2.new(0, 0, 0, 0), C.panel, 11)
MP.next = button(MP.pager, "NEXT >", UDim2.new(0, 92, 0, 32), UDim2.new(1, -92, 0, 0), C.panel, 11)
MP.pageLabel = make("TextLabel", {Size = UDim2.new(1, -200, 1, 0), Position = UDim2.new(0, 100, 0, 0), BackgroundTransparency = 1,
    Text = "Page 1 / 1", TextColor3 = C.muted, Font = Enum.Font.Gotham, TextSize = 11}, MP.pager)
MP.attr = make("TextLabel", {LayoutOrder = 10, Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1,
    Text = "ScriptBlox • RScripts • RBX community sources", TextColor3 = C.muted,
    Font = Enum.Font.Gotham, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left}, trendS)
-- RScripts filters (documented query flags): mobileOnly, noKeySystem, freeOnly, verifiedOnly. Session-only toggles.
MP.rsFilters = {mobileOnly = false, noKeySystem = false, freeOnly = false, verifiedOnly = false}
MP.rsChips = {}
MP.rsRow = make("Frame", {LayoutOrder = 6, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1}, trendS)
list(MP.rsRow, 6, Enum.FillDirection.Horizontal)
make("TextLabel", {Size = UDim2.new(0, 86, 0, 32), BackgroundTransparency = 1, Text = "RScripts filters", TextColor3 = C.muted,
    Font = Enum.Font.Gotham, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left}, MP.rsRow)
MP.paintChips = function()
    for key, b in pairs(MP.rsChips) do
        paint(b, MP.rsFilters[key] and C.accent or C.panel)
        b.TextColor3 = MP.rsFilters[key] and C.text or C.muted
    end
end
for _, def in ipairs({{"mobileOnly", "MOBILE"}, {"noKeySystem", "NO KEY"}, {"freeOnly", "FREE"}, {"verifiedOnly", "VERIFIED"}}) do
    local b = button(MP.rsRow, def[2], UDim2.new(0, def[1] == "verifiedOnly" and 84 or 70, 0, 32), nil, C.panel, 10)
    MP.rsChips[def[1]] = b
    b.Activated:Connect(function()
        MP.rsFilters[def[1]] = not MP.rsFilters[def[1]]
        MP.paintChips()
    end)
end
onAccent(MP.paintChips)
MP.rsParams = function()
    local t = ""
    for _, key in ipairs({"mobileOnly", "noKeySystem", "freeOnly", "verifiedOnly"}) do
        if MP.rsFilters[key] then t = t .. "&" .. key .. "=true" end
    end
    return t
end
local selectedSearchSource = "ScriptBlox"
function NX.refreshSearchSourceButtons()
    paint(NX.scriptBloxButton, selectedSearchSource == "ScriptBlox" and C.accent or C.panel)
    paint(NX.rscriptsButton, selectedSearchSource == "RScripts" and C.accent or C.panel)
    paint(NX.trendingButton, selectedSearchSource == "Trending" and C.accent or C.panel)
    NX.scriptBloxButton.TextColor3 = selectedSearchSource == "ScriptBlox" and C.text or C.muted
    NX.rscriptsButton.TextColor3 = selectedSearchSource == "RScripts" and C.text or C.muted
    NX.trendingButton.TextColor3 = selectedSearchSource == "Trending" and C.text or C.muted
    paint(NX.rbxSourceButton, selectedSearchSource == "RBX" and C.accent or C.panel)
    paint(MP.sbTrendButton, selectedSearchSource == "SBTrending" and C.accent or C.panel)
    NX.rbxSourceButton.TextColor3 = selectedSearchSource == "RBX" and C.text or C.muted
    MP.sbTrendButton.TextColor3 = selectedSearchSource == "SBTrending" and C.text or C.muted
    local pgs = MP.pg[selectedSearchSource]
    MP.pager.Visible = pgs ~= nil and pgs.total > 1
    if pgs then
        MP.pageLabel.Text = "Page " .. pgs.page .. " / " .. pgs.total
        MP.prev.TextColor3 = pgs.page > 1 and C.text or C.muted
        MP.next.TextColor3 = pgs.page < pgs.total and C.text or C.muted
    end
end
onAccent(NX.refreshSearchSourceButtons)

-- custom URL row
do
    local row = make("Frame", {LayoutOrder = 11, Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1}, trendS)
    local box = make("TextBox", {Size = UDim2.new(1, -88, 1, 0), BackgroundColor3 = C.panel, PlaceholderText = "Custom script URL (https://…)",
        PlaceholderColor3 = C.muted, Text = "", TextColor3 = C.text, Font = Enum.Font.Gotham, TextSize = 13, ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, BorderSizePixel = 0}, row)
    round(box, 11); pad(box, 12, 12, 0, 0); stroke(box, C.muted, .8, 1)
    local btn = button(row, "LOAD", UDim2.new(0, 80, 1, 0), UDim2.new(1, -80, 0, 0), C.accent, 13)
    onAccent(function() paint(btn, C.accent) end)
    local busy = false
    btn.Activated:Connect(function()
        if busy then return end
        local url = trim(box.Text)
        if not url:match("^https?://%S+$") then toast("Enter a valid http(s) URL", "warn"); return end
        busy = true
        NX.runScript({name = "Custom URL", url = url}, function(st)
            if st == "LOADING" then btn.Text = "..."
            else
                btn.Text = (st == "LOADED") and "STARTED" or "ERR"
                busy = false
                task.delay(2, function() if alive then btn.Text = "LOAD" end end)
            end
        end)
    end)
end

-- filter chips
NX.chips = {}
do
    local row = make("Frame", {LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1}, NX.libS)
    list(row, 8, Enum.FillDirection.Horizontal)
    local function refreshChips()
        for name, b in pairs(NX.chips) do
            paint(b, name == NX.filterMode and C.accent or C.panel)
            b.TextColor3 = name == NX.filterMode and C.text or C.muted
        end
    end
    for i, name in ipairs({"All", "Favorites"}) do
        local filterName=name
        local b = button(row, filterName, UDim2.new(0, 92, 0, 30), nil, C.panel, 12)
        b.LayoutOrder = i
        NX.chips[filterName] = b
        b.Activated:Connect(function() NX.filterMode = filterName; refreshChips(); refreshLibrary() end)
    end
    onAccent(refreshChips)
end

NX.librarySearch = make("TextBox", {LayoutOrder=2, Size=UDim2.new(1,0,0,34), BackgroundColor3=C.panel, Text="", PlaceholderText="Search built-in and personal Library entries…", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=12, ClearTextOnFocus=false, BorderSizePixel=0}, NX.libS)
round(NX.librarySearch,8); pad(NX.librarySearch,10,8,0,0)
NX.librarySearch:GetPropertyChangedSignal("Text"):Connect(function()
    NX.librarySearchQuery=string.lower(trim(NX.librarySearch.Text))
    refreshLibrary()
end)

NX.libraryIntro = card(NX.libS, "NEXUS LIBRARY", NX.canFS and "Built-in scripts and your personal saved scripts. Local file persistence is enabled." or "Built-in scripts are available; personal script persistence requires executor file APIs.", 66)

NX.personalSaveCard = card(NX.libS, "SAVE A SCRIPT", "Save code locally so it remains in Library after restarting the interface.", 350)
NX.personalSaveCard.LayoutOrder = 3
function NX.libraryInput(parent, order, height, placeholder, multiline)
    local box = make("TextBox", {LayoutOrder=order, Size=UDim2.new(1,-20,0,height), Position=UDim2.new(0,10,0,0),
        BackgroundColor3=C.panel, Text="", PlaceholderText=placeholder, TextColor3=C.text,
        PlaceholderColor3=C.muted, Font=multiline and Enum.Font.Code or Enum.Font.Gotham,
        TextSize=11, ClearTextOnFocus=false, MultiLine=multiline==true, TextWrapped=multiline==true,
        TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=multiline and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center,
        BorderSizePixel=0}, parent)
    round(box,8); pad(box,9,9,6,6)
    return box
end
NX.personalName = NX.libraryInput(NX.personalSaveCard,1,28,"Script name",false)
NX.personalName.Position = UDim2.fromOffset(10,38)
NX.personalGame = NX.libraryInput(NX.personalSaveCard,2,28,"Game (optional)",false)
NX.personalGame.Position = UDim2.fromOffset(10,70)
NX.personalUrl = NX.libraryInput(NX.personalSaveCard,3,28,"Source URL (optional)",false)
NX.personalUrl.Position = UDim2.fromOffset(10,102)
NX.personalCategory = NX.libraryInput(NX.personalSaveCard,4,28,"Category (e.g. UI, Utility, Tool)",false)
NX.personalCategory.Position = UDim2.fromOffset(10,134)
NX.personalDescription = NX.libraryInput(NX.personalSaveCard,5,28,"Short description",false)
NX.personalDescription.Position = UDim2.fromOffset(10,166)
NX.personalTags = NX.libraryInput(NX.personalSaveCard,6,28,"Tags separated by commas",false)
NX.personalTags.Position = UDim2.fromOffset(10,198)
NX.personalCode = NX.libraryInput(NX.personalSaveCard,7,70,"Paste your Luau source code here",true)
NX.personalCode.Position = UDim2.fromOffset(10,230)
NX.personalSaveButton = button(NX.personalSaveCard,"SAVE TO LIBRARY",UDim2.new(0,150,0,28),UDim2.new(1,-160,1,-34),C.accent,9)
NX.personalSaveButton.Activated:Connect(function()
    local name = trim(NX.personalName.Text)
    local code = NX.personalCode.Text
    local url = trim(NX.personalUrl.Text)
    if name == "" or (trim(code) == "" and url == "") then toast("Enter a script name and either source code or a URL","warn"); return end
    if url ~= "" and not url:match("^https?://%S+$") then toast("Source URL must begin with http:// or https://","warn"); return end
    if #code > 2*1024*1024 then toast("Script exceeds the 2 MB Library limit","error"); return end
    local tags = {}
    for tag in string.gmatch(NX.personalTags.Text or "", "[^,]+") do
        local cleaned=trim(tag)
        if cleaned~="" then tags[#tags+1]=cleaned end
    end
    local snapshotOk, librarySnapshot = pcall(function()
        return HttpService:JSONDecode(HttpService:JSONEncode(userLibrary))
    end)
    if not snapshotOk then toast("Could not create a safe Library backup","error"); return end
    local duplicate
    for _, item in ipairs(userLibrary) do
        if string.lower(item.name) == string.lower(name) then duplicate=item; break end
    end
    if duplicate then
        if tostring(duplicate.code or "") ~= code then duplicate.autoExecute = false end
        duplicate.code = code
        duplicate.url = url
        duplicate.game = trim(NX.personalGame.Text)
        duplicate.category = trim(NX.personalCategory.Text) ~= "" and trim(NX.personalCategory.Text) or "General"
        duplicate.description = trim(NX.personalDescription.Text)
        duplicate.tags = tags
        duplicate.updatedAt = os.time()
    else
        if #userLibrary >= 500 then toast("Library limit reached (500 scripts)","warn"); return end
        userLibrary[#userLibrary+1] = {
            id=HttpService:GenerateGUID(false), name=name, code=code, url=url,
            game=trim(NX.personalGame.Text), category=trim(NX.personalCategory.Text) ~= "" and trim(NX.personalCategory.Text) or "General",
            description=trim(NX.personalDescription.Text), tags=tags, favorite=false, autoExecute=false, createdAt=os.time()
        }
    end
    local ok, err = libraryWrite()
    if not ok then
        userLibrary=librarySnapshot
        toast("Library save failed: "..tostring(err),"error")
        refreshLibrary()
        return
    end
    toast(duplicate and "Library script updated" or "Script saved to Library","ok")
    NX.personalCode.Text = ""; NX.personalName.Text = ""; NX.personalDescription.Text = ""
    NX.personalUrl.Text = ""; NX.personalTags.Text = ""
    refreshLibrary()
end)

-- Import from GitHub RAW is a download-only operation: imported code is stored,
-- never compiled or executed automatically.
NX.githubRawCard = card(NX.libS, "IMPORT FROM GITHUB RAW", "Paste a raw.githubusercontent.com or gist.githubusercontent.com URL. The filename becomes the Library name.", 76)
NX.githubRawCard.LayoutOrder = 4
NX.githubRawInput = make("TextBox", {Position=UDim2.new(0,10,0,38), Size=UDim2.new(1,-142,0,28),
    BackgroundColor3=C.panel, Text="", PlaceholderText="https://raw.githubusercontent.com/owner/repo/.../script.lua",
    TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=10,
    ClearTextOnFocus=false, TextXAlignment=Enum.TextXAlignment.Left, BorderSizePixel=0}, NX.githubRawCard)
round(NX.githubRawInput,8); pad(NX.githubRawInput,9,9,4,4)
NX.githubRawImportButton = button(NX.githubRawCard,"IMPORT",UDim2.new(0,112,0,28),UDim2.new(1,-122,0,38),C.accent,9)
NX.githubRawBusy = false
NX.githubRawImportButton.Activated:Connect(function()
    if NX.githubRawBusy then return end
    if type(writefile) ~= "function" then toast("Executor file saving is required for GitHub import", "error"); return end
    local url = trim(NX.githubRawInput.Text)
    local host = url:match("^https://([^/%?#]+)")
    if not url:match("^https://%S+$") or (host ~= "raw.githubusercontent.com" and host ~= "gist.githubusercontent.com") then
        toast("Use a direct HTTPS GitHub RAW URL", "warn")
        return
    end
    NX.githubRawBusy = true
    NX.githubRawImportButton.Text = "..."
    NX.githubRawImportButton.Active = false
    task.spawn(function()
        local ok, source = NX.httpGet(url)
        if not alive then return end
        if not ok or type(source) ~= "string" or trim(source) == "" then
            NX.githubRawBusy = false; NX.githubRawImportButton.Text = "IMPORT"; NX.githubRawImportButton.Active = true
            toast("GitHub RAW download failed: " .. tostring(source), "error")
            return
        end
        if #source > 2*1024*1024 then
            NX.githubRawBusy = false; NX.githubRawImportButton.Text = "IMPORT"; NX.githubRawImportButton.Active = true
            toast("GitHub source exceeds the 2 MB Library limit", "error")
            return
        end
        local preview = source:sub(1,512):lower()
        if preview:find("<!doctype html",1,true) or preview:find("<html",1,true) then
            NX.githubRawBusy = false; NX.githubRawImportButton.Text = "IMPORT"; NX.githubRawImportButton.Active = true
            toast("This URL returned a web page, not raw source code", "error")
            return
        end
        local cleanUrl = url:gsub("[?#].*$", "")
        local fileName = cleanUrl:match("([^/]+)$") or "github-script.lua"
        local autoName = fileName:gsub("%.[Ll][Uu][Aa][Uu]?$", ""):gsub("%.[Tt][Xx][Tt]$", "")
        autoName = trim(autoName:gsub("[_%-]+", " "):gsub("%s+", " "))
        if autoName == "" then autoName = "GitHub Script" end
        autoName = autoName:gsub("^%l", string.upper)
        local saved, state, finalName = NX.libraryUpsert({
            name=autoName, code=source, url=url, category="GitHub",
            description="Imported from GitHub RAW • source code stored locally",
            tags={"github","raw"}, source="GitHub RAW"
        })
        NX.githubRawBusy = false; NX.githubRawImportButton.Text = "IMPORT"; NX.githubRawImportButton.Active = true
        if not saved then
            toast("GitHub import was not saved: " .. tostring(state), "error")
            return
        end
        NX.githubRawInput.Text = ""
        refreshLibrary()
        toast((state == "updated" and "Updated " or "Imported ") .. tostring(finalName) .. " into Library", "ok")
    end)
end)

NX.restoreHiddenBtn = button(NX.libraryIntro, "RESTORE HIDDEN", UDim2.new(0,112,0,28), UDim2.new(1,-125,.5,-14), C.panel, 8)
NX.librarySortButton = button(NX.libraryIntro,"SORT: NEWEST",UDim2.new(0,104,0,28),UDim2.new(1,-238,.5,-14),C.panel,8)
NX.librarySortButton.Activated:Connect(function()
    NX.librarySortMode = NX.librarySortMode=="Newest" and "Name" or (NX.librarySortMode=="Name" and "Favorites" or "Newest")
    NX.librarySortButton.Text="SORT: "..string.upper(NX.librarySortMode)
    refreshLibrary()
end)
NX.restoreHiddenBtn.Activated:Connect(function() S.hiddenLibrary = {}; saveSoon(); refreshLibrary(); toast("Library entries restored", "ok") end)
NX.libraryIntro.LayoutOrder = 0
NX.emptyLabel = make("TextLabel", {LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Text = "Nothing found",
    TextColor3 = C.muted, Font = Enum.Font.Gotham, TextSize = 13, Visible = false}, NX.libS)
NX.trendEmptyLabel = make("TextLabel", {LayoutOrder = 8, Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1,
    Text = "Open Trends or search for a script", TextColor3 = C.muted, Font = Enum.Font.Gotham, TextSize = 13,
    Visible = true}, trendS)
NX.trendEmptyLabel.LayoutOrder = 8

for i, e in ipairs(NX.SCRIPTS) do
    local scriptEntry=e
    local scriptIndex=i
    local f, _, sub = card(NX.libS, scriptEntry.name, "", 76, 185)
    f.LayoutOrder = 10 + scriptIndex
    local baseSub = "Compatibility not verified • " .. NX.sourceName(scriptEntry.url) .. (scriptEntry.note and (" • " .. scriptEntry.note) or "")
    f.BackgroundColor3 = C.panel
    local localStroke = f:FindFirstChildOfClass("UIStroke")
    if localStroke then localStroke.Transparency = .9 end
    local titleLabel = f:FindFirstChildWhichIsA("TextLabel")
    if titleLabel then titleLabel.TextSize = 13 end
    local quickSave = button(f, "+", UDim2.new(0, 34, 0, 32), UDim2.new(1, -204, .5, -16), C.panel, 9)
    quickSave.TextColor3 = C.accent
    onAccent(function() quickSave.TextColor3 = C.accent end)
    quickSave.Activated:Connect(function()
        local saved, state, finalName = NX.libraryUpsert({
            name=scriptEntry.name, code="", url=scriptEntry.url, category="Built-in",
            description=scriptEntry.note or "Quick-saved built-in Library entry",
            tags={"built-in","quick-save"}, source="NEXUS built-in"
        })
        if not saved then toast("Quick-save failed: " .. tostring(state), "error"); return end
        refreshLibrary()
        toast((state == "updated" and "Already saved: " or "Added to personal Library: ") .. tostring(finalName), "ok")
    end)
    local star = button(f, "ADD", UDim2.new(0, 42, 0, 32), UDim2.new(1, -160, .5, -16), C.panel, 8)
    local open = button(f, "OPEN", UDim2.new(0, 66, 0, 32), UDim2.new(1, -79, .5, -16), C.accent, 12)
    local remove = button(f, "×", UDim2.new(0, 30, 0, 30), UDim2.new(1, -116, .5, -15), C.panel, 17)
    remove.TextColor3 = C.error
    remove.Activated:Connect(function()
        S.hiddenLibrary[scriptEntry.name] = true
        saveSoon(); refreshLibrary(); toast("Removed from Library", "info")
    end)

    local lane = make("Frame", {Position = UDim2.new(0, 13, 1, -8), Size = UDim2.new(1, -26, 0, 3), BackgroundColor3 = C.panel,
        BorderSizePixel = 0, ClipsDescendants = true, Visible = false}, f)
    round(lane, 2)
    local bar = make("Frame", {Position = UDim2.new(-.35, 0, 0, 0), Size = UDim2.new(.35, 0, 1, 0), BackgroundColor3 = C.accent, BorderSizePixel = 0}, lane)
    round(bar, 2); NX.bindAccent(bar, "BackgroundColor3")
    local barTween = NX.TweenService:Create(bar, TweenInfo.new(1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1), {Position = UDim2.new(1, 0, 0, 0)})

    local state, msg = "IDLE", nil
    local function render()
        open.TextColor3 = (state == "LOADED") and C.bg or C.text
        if state == "LOADING" then
            open.Text = "..."; paint(open, C.accent:Lerp(C.tile, .5))
            sub.Text = "Downloading…"; sub.TextColor3 = C.accent
        elseif state == "LOADED" then
            open.Text = "STARTED"; paint(open, C.green)
            sub.Text = "Execution started"; sub.TextColor3 = C.green
        elseif state == "ERROR" then
            open.Text = "ERROR"; paint(open, C.error)
            sub.Text = msg or "Error"; sub.TextColor3 = C.error
        else
            open.Text = "OPEN"; paint(open, C.accent)
            sub.Text = baseSub; sub.TextColor3 = C.muted
        end
    end
    local token = 0
    local function setState(st, m)
        if not alive then return end
        token += 1
        local my = token
        state, msg = st, m
        render()
        if st == "LOADING" then
            lane.Visible = true; bar.Position = UDim2.new(-.35, 0, 0, 0); barTween:Play()
        else
            barTween:Cancel(); lane.Visible = false
        end
        if st == "LOADED" or st == "ERROR" then
            task.delay(st == "ERROR" and 4 or 2.5, function()
                if alive and token == my then setState("IDLE") end
            end)
        end
    end
    onAccent(render)

    open.Activated:Connect(function()
        if state == "LOADING" then return end
        NX.runScript(scriptEntry, setState)
    end)
    star.Activated:Connect(function()
        S.favorites[scriptEntry.name] = (not S.favorites[scriptEntry.name]) or nil
        saveSoon(); refreshLibrary()
    end)
    NX.entries[#NX.entries + 1] = {name = scriptEntry.name, frame = f, star = star, idx = scriptIndex}
end

-- ScriptBlox API search. Results are shown as separate cards and are only
-- downloaded/executed after the user presses LOAD on a result.
NX.remoteEntries = {}
-- Dedicated responsive result grid: two rounded cards per row on the Trends page.
NX.remoteGrid = make("Frame", {Name="ScriptResultsGrid", LayoutOrder=9, BackgroundTransparency=1,
    Size=UDim2.new(1,0,0,0), AutomaticSize=Enum.AutomaticSize.Y}, trendS)
NX.remoteGridLayout = Instance.new("UIGridLayout")
NX.remoteGridLayout.CellSize = UDim2.new(1,0,0,206)
NX.remoteGridLayout.CellPadding = UDim2.fromOffset(8,8)
function NX.updateRemoteGridColumns()
    if trendS.AbsoluteSize.X >= 560 then
        NX.remoteGridLayout.CellSize = UDim2.new(.5,-5,0,206)
    else
        NX.remoteGridLayout.CellSize = UDim2.new(1,0,0,206)
    end
end
NX.updateRemoteGridColumns()
track(trendS:GetPropertyChangedSignal("AbsoluteSize"):Connect(NX.updateRemoteGridColumns))
NX.remoteGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
NX.remoteGridLayout.Parent = NX.remoteGrid
local remoteSearchToken = 0
local remoteSearchBusy = false
function NX.clearRemoteResults()
    for _, en in ipairs(NX.remoteEntries) do
        if en.frame and en.frame.Parent then NX.forgetCard(en.frame); en.frame:Destroy() end
    end
    table.clear(NX.remoteEntries)
end

NX.gameImgCache = {}
function NX.hashStr(text)
    local h = 5381
    for i = 1, #text do h = (h * 33 + text:byte(i)) % 4294967296 end
    return string.format("%08x", h)
end
function NX.shortNum(n)
    n = tonumber(n) or 0
    if n >= 1000000 then return string.format("%.1fM", n / 1000000) end
    if n >= 1000 then return string.format("%.1fK", n / 1000) end
    return tostring(math.floor(n))
end
-- Loads a game picture into an ImageLabel: direct URL first, Roblox place icon as fallback.
function NX.loadGameImage(img, url, placeId)
    local assetFn = getcustomasset or getsynasset
    local reqFn = request or http_request or (syn and syn.request)
    if type(assetFn) ~= "function" or type(writefile) ~= "function" then return end
    task.spawn(function()
        local function apply(asset)
            if alive and img.Parent and asset then img.Image = asset; img.Visible = true; return true end
            return false
        end
        local function fromUrl(u)
            if NX.gameImgCache[u] then return apply(NX.gameImgCache[u]) end
            local base = "NEXUS_GameImg_" .. NX.hashStr(u)
            local file
            for _, ext in ipairs({".png", ".jpg"}) do
                local have = false
                if type(isfile) == "function" then pcall(function() have = isfile(base .. ext) end) end
                if have then file = base .. ext; break end
            end
            if not file then
                if type(reqFn) ~= "function" then return false end
                local ok, res = pcall(reqFn, {Url = u, Method = "GET"})
                if not (ok and type(res) == "table" and type(res.Body) == "string" and #res.Body > 100
                    and (res.Success or tonumber(res.StatusCode) == 200)) then return false end
                local isPng = res.Body:sub(1, 4) == string.char(137) .. "PNG"
                file = base .. (isPng and ".png" or ".jpg")
                if not pcall(writefile, file, res.Body) then return false end
            end
            local ok, asset = pcall(assetFn, file)
            if ok and type(asset) == "string" and asset ~= "" then
                NX.gameImgCache[u] = asset
                return apply(asset)
            end
            return false
        end
        if url ~= "" and fromUrl(url) then return end
        if placeId and placeId ~= "" and placeId:match("^%d+$") and type(reqFn) == "function" then
            local api = "https://thumbnails.roblox.com/v1/places/gameicons?placeIds=" .. placeId
                .. "&returnPolicy=PlaceHolder&size=256x256&format=Png&isCircular=false"
            local ok, res = pcall(reqFn, {Url = api, Method = "GET"})
            if ok and type(res) == "table" and type(res.Body) == "string" then
                local decoded
                pcall(function() decoded = HttpService:JSONDecode(res.Body) end)
                local row = type(decoded) == "table" and type(decoded.data) == "table" and decoded.data[1]
                local u2 = type(row) == "table" and row.imageUrl
                if type(u2) == "string" and u2:match("^https://") then fromUrl(u2) end
            end
        end
    end)
end

function NX.makeScriptWidget(parent, data)
    local title = tostring(data.title or "Untitled script")
    local gameName = trim(tostring(data.game or ""))
    if gameName == "" then gameName = "Unknown game" end
    local description = trim(tostring(data.description or ""))
    if description == "" then description = "Нет описания" end
    local likes = tonumber(data.likes) or 0
    local views = tonumber(data.views) or 0
    local creator = trim(tostring(data.creator or ""))
    if creator == "" then creator = "Unknown creator" end
    local source = tostring(data.source or "Community")
    local f = make("Frame", {Size=UDim2.new(.5,-5,0,206), BackgroundColor3=C.tile, BorderSizePixel=0,
        LayoutOrder=tonumber(data.order) or 1000}, parent)
    round(f,14); accentStroke(f,.76,1)

    -- Game picture banner
    local banner = make("Frame", {Position=UDim2.fromOffset(8,8), Size=UDim2.new(1,-16,0,84),
        BackgroundColor3=C.panel, BorderSizePixel=0, ClipsDescendants=true}, f)
    round(banner,10)
    local bannerGrad = Instance.new("UIGradient"); bannerGrad.Rotation = 20
    bannerGrad.Color = ColorSequence.new(C.panel:Lerp(C.accent,.3), C.panel); bannerGrad.Parent = banner
    pcall(NX.drawNavIcon, banner, "WIDGET_IMAGE", C.muted, UDim2.new(.5,-14,.5,-14), 28)
    local bannerImage = make("ImageLabel", {BackgroundTransparency=1, Size=UDim2.fromScale(1,1), Image="",
        ScaleType=Enum.ScaleType.Crop, Visible=false}, banner)
    local gameImage = tostring(data.image or "")
    if gameImage:match("^%d+$") then gameImage = "rbxassetid://" .. gameImage end
    if gameImage:sub(1,2) == "//" then gameImage = "https:" .. gameImage
    elseif gameImage:sub(1,1) == "/" and source == "SCRIPTBLOX" then gameImage = "https://scriptblox.com" .. gameImage end
    if gameImage:match("^rbxassetid://%d+$") then
        bannerImage.Image = gameImage; bannerImage.Visible = true
    else
        NX.loadGameImage(bannerImage, gameImage:match("^https://") and gameImage or "", tostring(data.placeId or ""))
    end
    local shade = make("Frame", {BackgroundColor3=Color3.new(0,0,0), BorderSizePixel=0, AnchorPoint=Vector2.new(0,1),
        Position=UDim2.fromScale(0,1), Size=UDim2.new(1,0,0,46)}, banner)
    local shadeGrad = Instance.new("UIGradient"); shadeGrad.Rotation = 90
    shadeGrad.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0,1), NumberSequenceKeypoint.new(1,.22)})
    shadeGrad.Parent = shade
    local attribution = source == "RBX" and "rblxscripts.net" or source
    local sourceWidth = source == "RBX" and 104 or 80
    local sourceTag = make("TextLabel", {BackgroundColor3=C.panel, BackgroundTransparency=.1,
        AnchorPoint=Vector2.new(1,0), Position=UDim2.new(1,-6,0,6), Size=UDim2.fromOffset(sourceWidth,16),
        Text=attribution, TextColor3=C.accent, Font=Enum.Font.GothamBold, TextSize=9}, banner)
    round(sourceTag,6)
    make("TextLabel", {BackgroundTransparency=1, AnchorPoint=Vector2.new(0,1), Position=UDim2.new(0,10,1,-6),
        Size=UDim2.new(1,-20,0,18), Text=gameName, TextColor3=Color3.new(1,1,1), TextStrokeTransparency=.6,
        Font=Enum.Font.GothamBold, TextSize=13, TextXAlignment=Enum.TextXAlignment.Left}, banner)

    -- Script info
    make("TextLabel", {BackgroundTransparency=1, Position=UDim2.fromOffset(12,98), Size=UDim2.new(1,-24,0,18),
        Text=title, TextColor3=C.text, Font=Enum.Font.GothamBold, TextSize=13, TextXAlignment=Enum.TextXAlignment.Left}, f)
    local descLabel = make("TextLabel", {BackgroundTransparency=1, Position=UDim2.fromOffset(12,118), Size=UDim2.new(1,-24,0,26),
        Text=description, TextColor3=C.muted, Font=Enum.Font.Gotham, TextSize=10, TextWrapped=true,
        TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top}, f)
    make("TextLabel", {BackgroundTransparency=1, Position=UDim2.fromOffset(12,146), Size=UDim2.new(1,-24,0,14),
        Text="by " .. creator, TextColor3=C.muted, Font=Enum.Font.Gotham, TextSize=9, TextXAlignment=Enum.TextXAlignment.Left}, f)
    make("TextLabel", {BackgroundTransparency=1, Position=UDim2.new(0,12,1,-40), Size=UDim2.new(1,-160,0,30),
        Text="LIKES " .. NX.shortNum(likes) .. "  •  VIEWS " .. NX.shortNum(views), TextColor3=C.accent,
        Font=Enum.Font.GothamBold, TextSize=9, TextXAlignment=Enum.TextXAlignment.Left}, f)
    local action = button(f, tostring(data.actionText or "LOAD"), UDim2.fromOffset(76,30), UDim2.new(1,-88,1,-40), C.accent, 10)
    if data.onAction then action.Activated:Connect(function() data.onAction(action) end) end
    local favButton = nil
    if data.favoriteKey then
        favButton = button(f, S.favorites[data.favoriteKey] and "SAVED" or "FAV", UDim2.fromOffset(52,30),
            UDim2.new(1,-146,1,-40), C.panel, 9)
        favButton.TextColor3 = S.favorites[data.favoriteKey] and C.warn or C.muted
        favButton.Activated:Connect(function()
            S.favorites[data.favoriteKey] = (not S.favorites[data.favoriteKey]) or nil
            favButton.Text = S.favorites[data.favoriteKey] and "SAVED" or "FAV"
            favButton.TextColor3 = S.favorites[data.favoriteKey] and C.warn or C.muted
            saveSoon()
            if data.onFavorite then data.onFavorite() end
        end)
    end
    return f, action, descLabel, favButton
end

function NX.addScriptBloxCard(scriptInfo, idx)
    local title = tostring(scriptInfo.title or "Untitled script")
    local slug = tostring(scriptInfo.slug or scriptInfo._id or "")
    if slug == "" then return end
    local gameName = type(scriptInfo.game) == "table" and tostring(scriptInfo.game.name or "Unknown game") or "Universal / unknown game"
    local description = tostring(scriptInfo.description or scriptInfo.desc or "")
    local creator = type(scriptInfo.owner) == "table" and tostring(scriptInfo.owner.username or scriptInfo.owner.name or "Unknown creator")
        or (type(scriptInfo.creator)=="table" and tostring(scriptInfo.creator.username or "Unknown creator") or tostring(scriptInfo.owner or "Unknown creator"))
    local uniqueName = "[ScriptBlox] " .. title .. " • " .. slug
    local url = "https://scriptblox.com/api/script/raw/" .. HttpService:UrlEncode(slug)
    local entry = {name = uniqueName, url = url}
    local views, likes = tonumber(scriptInfo.views or scriptInfo.viewCount or scriptInfo.viewsCount) or 0, tonumber(scriptInfo.likes or scriptInfo.likeCount or scriptInfo.likesCount) or 0
    local gameImage=type(scriptInfo.game)=="table" and tostring(scriptInfo.game.imageUrl or scriptInfo.game.thumbnailUrl or scriptInfo.game.logoUrl or scriptInfo.game.iconUrl or scriptInfo.game.image or scriptInfo.game.thumbnail or scriptInfo.game.icon or scriptInfo.imageUrl or scriptInfo.image or "") or ""
    local f, load, _, star = NX.makeScriptWidget(NX.remoteGrid, {title=title,game=gameName,image=gameImage,description=description,creator=creator,
        likes=likes,views=views,source="SCRIPTBLOX",order=1000+idx,favoriteKey=uniqueName,
        placeId=type(scriptInfo.game)=="table" and tostring(scriptInfo.game.gameId or scriptInfo.game.placeId or "") or "",
        onFavorite=function() refreshTrends() end,onAction=function(btn)
            toast("Only load scripts you trust; inspect community code first", "warn")
            NX.runScript(entry,function(st)
                if st=="LOADING" then btn.Text="..."; paint(btn,C.accent)
                elseif st=="LOADED" then btn.Text="STARTED"; paint(btn,C.green)
                else btn.Text="ERROR"; paint(btn,C.error) end
                if st=="LOADED" or st=="ERROR" then task.delay(3,function() if alive and btn.Parent then btn.Text="LOAD"; paint(btn,C.accent) end end) end
            end)
        end})
    f:SetAttribute("NexusTrendResult", true)
    f:SetAttribute("TrendViews", views); f:SetAttribute("TrendLikes", likes)
    f:SetAttribute("TrendCreated", tonumber(scriptInfo.createdAt or scriptInfo.created_at) or 0)
    f:SetAttribute("TrendVerified", scriptInfo.verified == true); f:SetAttribute("TrendHasKey", scriptInfo.key == true)
    f:SetAttribute("TrendPatched", scriptInfo.isPatched == true)
    f:SetAttribute("TrendUniversal", gameName:lower():find("universal",1,true) ~= nil)
    f:SetAttribute("TrendPaid", scriptInfo.isPaid == true or scriptInfo.paid == true)
    f:SetAttribute("TrendTitle", title)
    NX.remoteEntries[#NX.remoteEntries + 1] = {name=uniqueName,frame=f,star=star,idx=1000+idx,remote=true,noFilter=true,widget=true}
end

function NX.searchScriptBlox(pageArg)
    if remoteSearchBusy then toast("Wait for the current search to finish","warn"); return end
    selectedSearchSource = "ScriptBlox"; NX.refreshSearchSourceButtons()
    local page = (type(pageArg) == "number" and pageArg >= 1) and math.floor(pageArg) or 1
    local pgs = MP.pg.ScriptBlox
    remoteSearchToken += 1
    local myToken = remoteSearchToken
    local query = page > 1 and pgs.query or trim(search.Text)
    if query == "" then
        NX.clearRemoteResults(); refreshTrends()
        searchButton.Text = "SEARCH"
        searchStatus.Text = "Enter a search term to search ScriptBlox"
        toast("Type a script name first", "warn")
        return
    end
    remoteSearchBusy = true
    searchButton.Text = "..."
    searchStatus.Text = "Searching ScriptBlox…"
    NX.clearRemoteResults()
    refreshTrends()
    task.spawn(function()
        local function sbUrl(strict)
            return "https://scriptblox.com/api/script/search?q=" .. HttpService:UrlEncode(query) .. "&page=" .. page .. "&max=20&strict=" .. strict .. "&sortBy=updatedAt&order=desc"
        end
        local function stale()
            return not alive or myToken ~= remoteSearchToken or (page == 1 and trim(search.Text) ~= query)
        end
        local ok, body = NX.httpGet(sbUrl("true"))
        if stale() then
            remoteSearchBusy=false
            if alive then searchButton.Text="SEARCH"; NX.trendingButton.Text="TRENDING" end
            return
        end
        if not ok then
            remoteSearchBusy=false
            searchStatus.Text = "ScriptBlox connection failed: " .. short(body, 70)
            searchButton.Text = "SEARCH"
            smartFixRecord("ScriptBlox",body,"api")
            toast("Could not reach ScriptBlox", "error")
            return
        end
        local decodedOk, data = pcall(function() return HttpService:JSONDecode(body) end)
        if not decodedOk or type(data) ~= "table" or type(data.result) ~= "table" or type(data.result.scripts) ~= "table" then
            remoteSearchBusy=false
            local apiMessage = decodedOk and type(data) == "table" and type(data.message) == "string" and data.message or "invalid JSON or unexpected response"
            searchStatus.Text = "ScriptBlox: " .. short(apiMessage, 90)
            searchButton.Text = "SEARCH"
            smartFixRecord("ScriptBlox",apiMessage,"json")
            return
        end
        local scripts = data.result.scripts
        if #scripts == 0 and page == 1 then -- nothing for strict search: retry once with strict=false
            local ok2, body2 = NX.httpGet(sbUrl("false"))
            if stale() then
                remoteSearchBusy=false
                if alive then searchButton.Text="SEARCH"; NX.trendingButton.Text="TRENDING" end
                return
            end
            if ok2 then
                local d2Ok, d2 = pcall(function() return HttpService:JSONDecode(body2) end)
                if d2Ok and type(d2) == "table" and type(d2.result) == "table" and type(d2.result.scripts) == "table" then
                    data = d2; scripts = d2.result.scripts
                end
            end
        end
        pgs.page = page
        pgs.total = math.max(page, math.floor(tonumber(data.result.totalPages) or 1))
        pgs.query = query
        local count = 0
        for _, info in ipairs(scripts) do
            if type(info) == "table" and count < 20 then
                count += 1
                NX.addScriptBloxCard(info, count)
            end
        end
        remoteSearchBusy=false
        searchButton.Text = "SEARCH"
        searchStatus.Text = count > 0 and ("ScriptBlox • page " .. pgs.page .. " / " .. pgs.total .. " • " .. count .. " results • Powered by ScriptBlox.com") or "No ScriptBlox results found"
        NX.refreshSearchSourceButtons()
        refreshTrends()
        addLog("info", "ScriptBlox search: " .. query .. " page " .. page .. " (" .. count .. " results)")
    end)
end
function NX.runSelectedSearch()
    if selectedSearchSource == "RScripts" then NX.searchRScripts()
    elseif selectedSearchSource == "Trending" then NX.loadTrending()
    elseif selectedSearchSource == "RBX" then MP.searchRbx()
    elseif selectedSearchSource == "SBTrending" then
        if trim(search.Text) ~= "" then NX.searchScriptBlox() else MP.sbTrending() end
    else NX.searchScriptBlox() end
end
searchButton.Activated:Connect(NX.runSelectedSearch)
search.FocusLost:Connect(function(enterPressed)
    if enterPressed then NX.runSelectedSearch() end
end)

-- RScripts API integration (GET /v1/search). The API key is supplied as a
-- Bearer header. This endpoint returns data.scripts[].rawScript.
function NX.rscriptsRequest(url)
    local fn
    pcall(function() fn = request or http_request or (syn and syn.request) end)
    if type(fn) ~= "function" then
        return false, "RScripts needs an executor request() function to send Authorization headers"
    end
    local ok, response = pcall(function()
        return fn({
            Url = url,
            Method = "GET",
            Headers = {
                ["Authorization"] = "Bearer " .. NX.RSCRIPTS_API_KEY,
                ["Accept"] = "application/json"
            }
        })
    end)
    if not ok then return false, short(response, 120) end
    if type(response) ~= "table" then return false, "Unexpected HTTP response" end
    local code = tonumber(response.StatusCode)
    if code ~= 200 and response.Success ~= true then
        if code == 401 then return false, "401 Unauthorized • check the key in Settings → API KEYS" end
        return false, "HTTP " .. tostring(code or "?")
    end
    if type(response.Body) ~= "string" or response.Body == "" then return false, "Empty API response" end
    return true, response.Body
end

function NX.addRScriptsCard(info, idx)
    local title=tostring(info.title or "Untitled script")
    local rawUrl=tostring(info.rawScript or "")
    if not rawUrl:match("^https://rscripts%.net/") then return end
    local slug=tostring(info.slug or info.id or idx)
    local uniqueName="[RScripts] "..title.." • "..slug
    local gameName=type(info.game)=="table" and tostring(info.game.title or info.game.name or "Unknown game") or "Universal / unknown game"
    local creator=type(info.creator)=="table" and tostring(info.creator.username or "Unknown creator") or "Unknown creator"
    local description=tostring(info.description or info.desc or "")
    local likes,views=tonumber(info.likes or info.likeCount or info.likesCount) or 0,tonumber(info.views or info.viewCount or info.viewsCount) or 0
    local score=type(info.risk)=="table" and tonumber(info.risk.score) or nil
    local gameImage=type(info.game)=="table" and tostring(info.game.imageUrl or info.game.thumbnailUrl or info.game.logoUrl or info.game.image or info.game.thumbnail or info.game.icon or info.imageUrl or info.image or "") or ""
    local f,load,_,star=NX.makeScriptWidget(NX.remoteGrid,{title=title,game=gameName,image=gameImage,description=description,creator=creator,
        likes=likes,views=views,source="RSCRIPTS",order=1000+idx,favoriteKey=uniqueName,
        onFavorite=function() refreshTrends() end,onAction=function(btn)
            toast(score and score>=7 and "High risk score • review before loading" or "Community code • inspect before loading","warn")
            NX.runScript({name=uniqueName,url=rawUrl},function(st)
                if st=="LOADING" then btn.Text="..."; paint(btn,C.accent)
                elseif st=="LOADED" then btn.Text="STARTED"; paint(btn,C.green)
                else btn.Text="ERROR"; paint(btn,C.error) end
                if st=="LOADED" or st=="ERROR" then task.delay(3,function() if alive and btn.Parent then btn.Text="LOAD"; paint(btn,C.accent) end end) end
            end)
        end})
    f:SetAttribute("NexusTrendResult",true); f:SetAttribute("TrendViews",views); f:SetAttribute("TrendLikes",likes)
    f:SetAttribute("TrendCreated",tonumber(info.createdAt or info.created_at) or 0)
    f:SetAttribute("TrendVerified",info.verified==true); f:SetAttribute("TrendHasKey",info.key==true)
    f:SetAttribute("TrendPatched",info.isPatched==true); f:SetAttribute("TrendUniversal",gameName:lower():find("universal",1,true)~=nil)
    f:SetAttribute("TrendPaid",info.isPaid==true or info.paid==true); f:SetAttribute("TrendTitle",title)
    NX.remoteEntries[#NX.remoteEntries+1]={name=uniqueName,frame=f,star=star,idx=1000+idx,remote=true,noFilter=true,widget=true}
end

NX.searchRScripts = function()
    if remoteSearchBusy then toast("Wait for the current search to finish","warn"); return end
    selectedSearchSource = "RScripts"; NX.refreshSearchSourceButtons()
    remoteSearchToken += 1
    local myToken = remoteSearchToken
    local query = trim(search.Text)
    if query == "" then
        NX.clearRemoteResults(); refreshTrends()
        searchButton.Text = "SEARCH"
        searchStatus.Text = "Enter a search term to search RScripts"
        toast("Type a script name first", "warn")
        return
    end
    if trim(NX.RSCRIPTS_API_KEY) == "" then
        NX.clearRemoteResults(); refreshTrends()
        searchButton.Text = "SEARCH"
        searchStatus.Text = "API key missing • add it in Settings → API KEYS to enable RScripts search"
        toast("RScripts API key is missing", "warn")
        addLog("warn", "RScripts search skipped: API key is empty")
        return
    end
    remoteSearchBusy = true
    searchButton.Text = "..."
    searchStatus.Text = "Searching RScripts…"
    NX.clearRemoteResults()
    refreshTrends()
    task.spawn(function()
        local fp = MP.rsParams()
        local url = fp == "" and ("https://api.rscripts.net/v1/search?q=" .. HttpService:UrlEncode(query) .. "&index=scripts&limit=20&page=1")
            or ("https://api.rscripts.net/v1/scripts?q=" .. HttpService:UrlEncode(query) .. "&limit=20&page=1" .. fp)
        local ok, body = NX.rscriptsRequest(url)
        if not alive or myToken ~= remoteSearchToken or trim(search.Text) ~= query then
            remoteSearchBusy=false
            if alive then searchButton.Text="SEARCH"; NX.trendingButton.Text="TRENDING" end
            return
        end
        if not ok then
            remoteSearchBusy=false
            searchStatus.Text = "RScripts: " .. short(body, 95)
            searchButton.Text = "SEARCH"
            smartFixRecord("RScripts",body,"api")
            toast("RScripts search failed", "error")
            return
        end
        local decodedOk, data = pcall(function() return HttpService:JSONDecode(body) end)
        if not decodedOk or type(data) ~= "table" or data.success == false or type(data.data) ~= "table" or type(data.data.scripts) ~= "table" then
            local apiMessage = decodedOk and type(data) == "table" and type(data.error) == "table" and data.error.message or "Unexpected JSON structure"
            remoteSearchBusy=false
            searchStatus.Text = "RScripts API: " .. short(apiMessage, 90)
            searchButton.Text = "SEARCH"
            smartFixRecord("RScripts",apiMessage,"json")
            return
        end
        local count = 0
        for _, info in ipairs(data.data.scripts) do
            if type(info) == "table" and count < 20 then
                count += 1
                NX.addRScriptsCard(info, count)
            end
        end
        remoteSearchBusy=false
        searchButton.Text = "SEARCH"
        searchStatus.Text = count > 0 and ("RScripts results: " .. count .. " • Powered by Rscripts.net") or "No RScripts results found"
        refreshTrends()
        addLog("info", "RScripts search: " .. query .. " (" .. count .. " results)")
    end)
end

NX.loadTrending = function()
    if remoteSearchBusy then toast("Wait for the current search to finish","warn"); return end
    selectedSearchSource = "Trending"; NX.refreshSearchSourceButtons()
    remoteSearchToken += 1
    local myToken = remoteSearchToken
    if trim(NX.RSCRIPTS_API_KEY) == "" then
        NX.clearRemoteResults(); refreshTrends()
        searchButton.Text = "SEARCH"; NX.trendingButton.Text = "TRENDING"
        searchStatus.Text = "API key missing • add it in Settings → API KEYS to enable live trends"
        toast("RScripts API key is missing", "warn")
        return
    end
    remoteSearchBusy = true
    searchButton.Text = "..."
    NX.trendingButton.Text = "..."
    searchStatus.Text = "Loading rising + trending scripts…"
    NX.clearRemoteResults()
    refreshTrends()
    task.spawn(function()
        local ok, body = NX.rscriptsRequest("https://api.rscripts.net/v1/trending" .. (MP.rsParams() ~= "" and ("?" .. MP.rsParams():sub(2)) or ""))
        if not alive or myToken ~= remoteSearchToken then
            remoteSearchBusy=false
            if alive then searchButton.Text="SEARCH"; NX.trendingButton.Text="TRENDING" end
            return
        end
        if not ok then
            remoteSearchBusy=false
            searchStatus.Text = "RScripts trends: " .. short(body, 90)
            searchButton.Text = "SEARCH"; NX.trendingButton.Text = "TRENDING"
            smartFixRecord("RScripts trending",body,"api")
            return
        end
        local decodedOk, payload = pcall(function() return HttpService:JSONDecode(body) end)
        local data = decodedOk and type(payload) == "table" and payload.success ~= false and payload.data or nil
        if type(data) ~= "table" then
            local apiMessage = decodedOk and type(payload) == "table" and type(payload.error) == "table" and payload.error.message or "Unexpected JSON structure"
            remoteSearchBusy=false
            searchStatus.Text = "RScripts API: " .. short(apiMessage, 90)
            searchButton.Text = "SEARCH"; NX.trendingButton.Text = "TRENDING"
            smartFixRecord("RScripts trending",apiMessage,"json")
            return
        end
        local combined = {}
        for _, info in ipairs(type(data.rising) == "table" and data.rising or {}) do
            if type(info) == "table" then combined[#combined + 1] = info end
        end
        for _, info in ipairs(type(data.trending) == "table" and data.trending or {}) do
            if type(info) == "table" then combined[#combined + 1] = info end
        end
        local count = 0
        for _, info in ipairs(combined) do
            if count >= 20 then break end
            count += 1
            NX.addRScriptsCard(info, count)
        end
        remoteSearchBusy=false
        searchButton.Text = "SEARCH"; NX.trendingButton.Text = "TRENDING"
        searchStatus.Text = count > 0 and ("Live picks • " .. count .. " scripts • Powered by Rscripts.net") or "No trending scripts right now"
        refreshTrends()
        addLog("info", "RScripts trending refreshed (" .. count .. " scripts)")
    end)
end

NX.scriptBloxButton.Activated:Connect(NX.searchScriptBlox)
NX.rscriptsButton.Activated:Connect(NX.searchRScripts)
NX.trendingButton.Activated:Connect(NX.loadTrending)

-- ScriptBlox trending (GET /api/script/trending: no parameters, no pagination).
do
    local function jsonDecode(body)
        local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
        return ok and data or nil
    end
    local function apiMessage(payload, fallback)
        if type(payload) == "table" then
            if type(payload.error) == "string" then return payload.error end
            if type(payload.error) == "table" and type(payload.error.message) == "string" then return payload.error.message end
            if type(payload.message) == "string" then return payload.message end
        end
        return fallback
    end

    MP.sbTrending = function()
        if remoteSearchBusy then toast("Wait for the current search to finish","warn"); return end
        selectedSearchSource = "SBTrending"; NX.refreshSearchSourceButtons()
        remoteSearchToken += 1
        local myToken = remoteSearchToken
        remoteSearchBusy = true
        searchButton.Text = "..."; MP.sbTrendButton.Text = "..."
        searchStatus.Text = "Loading ScriptBlox trending…"
        NX.clearRemoteResults(); refreshTrends()
        task.spawn(function()
            local function finish()
                remoteSearchBusy = false
                if alive then searchButton.Text = "SEARCH"; MP.sbTrendButton.Text = "SB TRENDING" end
            end
            local ok, body = NX.httpGet("https://scriptblox.com/api/script/trending")
            if not alive or myToken ~= remoteSearchToken then finish(); return end
            if not ok then
                finish()
                searchStatus.Text = "ScriptBlox trending: " .. short(body, 80)
                smartFixRecord("ScriptBlox trending", body, "api")
                toast("Could not reach ScriptBlox", "error")
                return
            end
            local data = jsonDecode(body)
            if type(data) ~= "table" or type(data.result) ~= "table" or type(data.result.scripts) ~= "table" then
                finish()
                local msg = apiMessage(data, "invalid JSON or unexpected response")
                searchStatus.Text = "ScriptBlox trending: " .. short(msg, 80)
                smartFixRecord("ScriptBlox trending", msg, "json")
                return
            end
            local count = 0
            for _, info in ipairs(data.result.scripts) do
                if type(info) == "table" and count < 20 then
                    count += 1
                    NX.addScriptBloxCard(info, count)
                end
            end
            finish()
            searchStatus.Text = count > 0 and ("ScriptBlox trending • " .. count .. " scripts • Powered by ScriptBlox.com") or "No ScriptBlox trending scripts right now"
            NX.refreshSearchSourceButtons(); refreshTrends()
            addLog("info", "ScriptBlox trending refreshed (" .. count .. " scripts)")
        end)
    end

    MP.go = function(delta)
        local pgs = MP.pg[selectedSearchSource]
        if not pgs then return end
        local target = pgs.page + delta
        if target < 1 or target > pgs.total then return end
        NX.searchScriptBlox(target)
    end
    MP.sbTrendButton.Activated:Connect(function() MP.sbTrending() end)
    MP.prev.Activated:Connect(function() MP.go(-1) end)
    MP.next.Activated:Connect(function() MP.go(1) end)
end

refreshLibrary = function()
    for _,row in ipairs(NX.customLibraryRows) do
        if row and row.Parent then NX.forgetCard(row); row:Destroy() end
    end
    table.clear(NX.customLibraryRows)
    local shown = 0
    local q = string.lower(trim(NX.librarySearchQuery or ""))
    for _, en in ipairs(NX.entries) do
        local fav = S.favorites[en.name] == true
        local match = (NX.filterMode ~= "Favorites" or fav) and not S.hiddenLibrary[en.name]
            and (q=="" or string.find(string.lower(en.name),q,1,true)~=nil)
        en.frame.Visible = match
        en.frame.LayoutOrder = 10 + (fav and 0 or 500) + en.idx
        if en.star then
            en.star.Text = fav and "FAV" or "ADD"
            en.star.TextColor3 = fav and C.warn or C.muted
        end
        if match then shown += 1 end
    end

    local orderedLibrary = {}
    for _, savedItem in ipairs(userLibrary) do orderedLibrary[#orderedLibrary+1]=savedItem end
    if NX.librarySortMode=="Name" then
        table.sort(orderedLibrary,function(a,b) return string.lower(a.name)<string.lower(b.name) end)
    elseif NX.librarySortMode=="Favorites" then
        table.sort(orderedLibrary,function(a,b)
            if (a.favorite==true) ~= (b.favorite==true) then return a.favorite==true end
            return (tonumber(a.createdAt) or 0)>(tonumber(b.createdAt) or 0)
        end)
    else
        table.sort(orderedLibrary,function(a,b) return (tonumber(a.createdAt) or 0)>(tonumber(b.createdAt) or 0) end)
    end
    for _, item in ipairs(orderedLibrary) do
        if type(item)=="table" and type(item.name)=="string" then
            local hay = string.lower(table.concat({
                item.name, tostring(item.game or ""), tostring(item.description or ""), tostring(item.url or ""),
                tostring(item.category or ""), table.concat(item.tags or {}, " ")
            }," "))
            local fav = item.favorite == true
            local match = (NX.filterMode ~= "Favorites" or fav) and (q=="" or hay:find(q,1,true)~=nil)
            if match then
                local subtitle = (item.game ~= "" and item.game.." • " or "")
                    ..tostring(item.category or "General").." • "..os.date("%Y-%m-%d",tonumber(item.createdAt) or os.time())
                local f = card(NX.libS,item.name,subtitle,112,160)
                f.LayoutOrder = 2000 + (fav and 0 or 500) + (tonumber(item.createdAt) or 0)%100000
                local desc = make("TextLabel",{BackgroundTransparency=1,Position=UDim2.new(0,13,0,49),
                    Size=UDim2.new(1,-26,0,14),Text=short((item.description or "Personal saved script")..(item.url and item.url~="" and (" • "..item.url) or ""),100),
                    TextColor3=C.muted,Font=Enum.Font.Gotham,TextSize=10,TextXAlignment=Enum.TextXAlignment.Left,
                    TextTruncate=Enum.TextTruncate.AtEnd},f)
                local star = button(f,fav and "FAV" or "SAVE",UDim2.new(0,38,0,27),UDim2.new(1,-145,.5,-13),C.panel,8)
                star.TextColor3=fav and C.warn or C.muted
                local run = button(f,"EXECUTE",UDim2.new(0,68,0,27),UDim2.new(1,-110,.5,-13),C.accent,8)
                local auto = button(f,item.autoExecute and "AUTO: ON" or "AUTO: OFF",UDim2.new(0,66,0,24),UDim2.new(1,-232,1,-48),item.autoExecute and C.green or C.panel,8)
                auto.TextColor3 = item.autoExecute and C.text or C.muted
                local duplicate = button(f,"DUP",UDim2.new(0,48,0,24),UDim2.new(1,-160,1,-48),C.panel,8)
                local edit = button(f,"EDIT",UDim2.new(0,42,0,24),UDim2.new(1,-106,1,-48),C.panel,8)
                local del = button(f,"DELETE",UDim2.new(0,54,0,24),UDim2.new(1,-58,1,-48),C.panel,8)
                auto.Activated:Connect(function()
                    if not item.autoExecute then
                        if trim(item.code or "") == "" then
                            toast("Auto-Execute requires locally saved source code; URL-only entries stay manual", "warn")
                            return
                        end
                        if type(loadstring) ~= "function" then
                            toast("Auto-Execute cannot be enabled: loadstring is unavailable", "error")
                            return
                        end
                        local okCompile, compiled, compileErr = pcall(loadstring, item.code)
                        if not okCompile or type(compiled) ~= "function" then
                            toast("Fix the compile error before enabling Auto-Execute: " .. short(compileErr or compiled, 90), "error")
                            return
                        end
                    end
                    local previous = item.autoExecute == true
                    item.autoExecute = not previous
                    local saved, saveErr = libraryWrite()
                    if not saved then
                        item.autoExecute = previous
                        toast("Auto-Execute setting could not be saved: " .. tostring(saveErr), "error")
                        return
                    end
                    toast(item.autoExecute and "Auto-Execute enabled for next launch" or "Auto-Execute disabled", "ok")
                    refreshLibrary()
                end)
                duplicate.Activated:Connect(function()
                    if #userLibrary >= 500 then toast("Library limit reached (500 scripts)", "warn"); return end
                    local snapshotOk, snapshot = pcall(function()
                        return HttpService:JSONDecode(HttpService:JSONEncode(userLibrary))
                    end)
                    if not snapshotOk then toast("Could not create a safe duplicate backup", "error"); return end
                    local baseName = "Copy of " .. tostring(item.name)
                    local finalName, suffix = baseName, 2
                    local function nameTaken(candidate)
                        for _, saved in ipairs(userLibrary) do
                            if string.lower(tostring(saved.name or "")) == string.lower(candidate) then return true end
                        end
                        return false
                    end
                    while nameTaken(finalName) do
                        finalName = baseName .. " (" .. tostring(suffix) .. ")"
                        suffix += 1
                    end
                    local cloneOk, clone = pcall(function()
                        return HttpService:JSONDecode(HttpService:JSONEncode(item))
                    end)
                    if not cloneOk or type(clone) ~= "table" then toast("Could not copy this Library entry", "error"); return end
                    clone.id = HttpService:GenerateGUID(false)
                    clone.name = finalName
                    clone.favorite = false
                    clone.autoExecute = false
                    clone.createdAt = os.time()
                    clone.updatedAt = nil
                    userLibrary[#userLibrary + 1] = clone
                    local saved, saveErr = libraryWrite()
                    if not saved then
                        userLibrary = snapshot
                        toast("Duplicate could not be saved: " .. tostring(saveErr), "error")
                        return
                    end
                    toast("Created " .. tostring(finalName), "ok")
                    refreshLibrary()
                end)
                star.Activated:Connect(function()
                    local previousFavorite=item.favorite
                    item.favorite = not item.favorite
                    local ok = libraryWrite()
                    if not ok then item.favorite=previousFavorite; toast("Favorite could not be saved","error") end
                    refreshLibrary()
                end)
                run.Activated:Connect(function()
                    local executionId=tostring(item.id or item.name or "")
                    if NX.scriptExecutionLocks[executionId] then toast("This Library script is already running","warn"); return end
                    if trim(item.code or "")=="" and type(item.url)=="string" and item.url:match("^https?://%S+$") then
                        NX.scriptExecutionLocks[executionId]=true
                        task.spawn(function()
                            NX.runScript({name=item.name,url=item.url})
                            task.wait(1.5)
                            NX.scriptExecutionLocks[executionId]=nil
                        end)
                        return
                    end
                    if type(loadstring) ~= "function" then
                        smartFixRecord(item.name,"loadstring is unavailable","environment",item.code)
                        switch("SMART FIX")
                        toast("loadstring unavailable","error",function() if type(ENV.__NEXUS_OPEN_SMARTFIX)=="function" then ENV.__NEXUS_OPEN_SMARTFIX() end end)
                        return
                    end
                    NX.scriptExecutionLocks[executionId]=true
                    NX.showExecuteOverlay(item.name,"Compiling saved script...")
                    task.spawn(function()
                        task.wait()
                        if not alive then NX.scriptExecutionLocks[executionId]=nil; NX.hideExecuteOverlay(); return end
                        NX.updateExecuteOverlay("Validating saved Luau source...")
                        task.wait()
                        local compiled, fn = pcall(loadstring,item.code)
                        if not compiled or type(fn) ~= "function" then
                            NX.scriptExecutionLocks[executionId]=nil
                            NX.hideExecuteOverlay()
                            smartFixRecord(item.name,"compile: "..tostring(fn),"compile",item.code)
                            switch("SMART FIX")
                            toast("Compile error captured","error",function() if type(ENV.__NEXUS_OPEN_SMARTFIX)=="function" then ENV.__NEXUS_OPEN_SMARTFIX() end end)
                            return
                        end
                        NX.updateExecuteOverlay("Starting saved script...")
                        task.wait()
                        NX.hideExecuteOverlay()
                        local okRun, errRun = xpcall(fn,function(err) return debug and debug.traceback and debug.traceback(tostring(err),2) or tostring(err) end)
                        NX.scriptExecutionLocks[executionId]=nil
                        if not okRun then
                            smartFixRecord(item.name,"runtime error: "..tostring(errRun),"runtime",item.code)
                            switch("SMART FIX")
                            toast("Runtime error captured","error",function() if type(ENV.__NEXUS_OPEN_SMARTFIX)=="function" then ENV.__NEXUS_OPEN_SMARTFIX() end end)
                        else
                            toast("Script execution completed","ok")
                        end
                    end)
                end)
                edit.Activated:Connect(function()
                    NX.personalName.Text=item.name
                    NX.personalGame.Text=item.game or ""
                    NX.personalCategory.Text=item.category or ""
                    NX.personalDescription.Text=item.description or ""
                    NX.personalUrl.Text=item.url or ""
                    NX.personalTags.Text=table.concat(item.tags or {},", ")
                    NX.personalCode.Text=item.code or ""
                    toast("Script loaded into Library editor","info")
                end)
                local deleteArmed = false
                del.Activated:Connect(function()
                    if not deleteArmed then
                        deleteArmed=true; del.Text="CONFIRM?"
                        task.delay(4,function() if del.Parent then deleteArmed=false; del.Text="DELETE" end end)
                        return
                    end
                    local _, idx = NX.libraryFindById(item.id)
                    local removed = idx and table.remove(userLibrary,idx) or nil
                    local ok, err = libraryWrite()
                    if not ok then
                        if removed then table.insert(userLibrary,math.min(idx,#userLibrary+1),removed) end
                        toast("Delete could not be saved: "..tostring(err),"error")
                        return
                    end
                    toast("Script permanently deleted","ok")
                    refreshLibrary()
                end)
                NX.customLibraryRows[#NX.customLibraryRows+1]=f
                shown += 1
            end
        end
    end

    for i,item in ipairs(S.collections) do
        if type(item)=="table" and type(item.name)=="string" and type(item.url)=="string" then
            local entryItem=item
            local favKey="[Collection] "..entryItem.url
            local fav=S.favorites[favKey]==true or entryItem.favorite==true
            local hay=string.lower(entryItem.name.." "..entryItem.url.." "..tostring(entryItem.category or "").." "..tostring(entryItem.note or ""))
            local match=(NX.filterMode~="Favorites" or fav) and (q=="" or hay:find(q,1,true)~=nil)
            if match then
                local f=card(NX.libS,entryItem.name,tostring(entryItem.category or "Personal").." • "..NX.sourceName(entryItem.url).." • "..short(entryItem.note or entryItem.url,42),72,112)
                f.LayoutOrder=10000+i
                local star=button(f,fav and "FAV" or "SAVE",UDim2.new(0,40,0,30),UDim2.new(1,-104,.5,-15),C.panel,8)
                local open=button(f,"LOAD",UDim2.new(0,64,0,30),UDim2.new(1,-68,.5,-15),C.accent,9)
                star.Activated:Connect(function()
                    entryItem.favorite = not (S.favorites[favKey]==true or entryItem.favorite==true)
                    S.favorites[favKey] = entryItem.favorite or nil
                    saveSoon(); refreshLibrary(); NX.refreshCollections()
                end)
                open.Activated:Connect(function()
                    toast("Community source • inspect before loading","warn")
                    NX.runScript({name=entryItem.name,url=entryItem.url})
                end)
                NX.customLibraryRows[#NX.customLibraryRows+1]=f
                shown+=1
            end
        end
    end
    NX.emptyLabel.Visible = (shown == 0)
end

refreshTrends = function()
    local q = string.lower(trim(search.Text or ""))
    local shown = 0
    for i, en in ipairs(NX.remoteEntries) do
        local match = en.noFilter == true or q == "" or string.find(string.lower(en.name), q, 1, true) ~= nil
        local fav = S.favorites[en.name] == true
        en.frame.Visible = match
        en.frame.LayoutOrder = 10 + i
        if en.star then
            en.star.Text = fav and "SAVED" or "FAV"
            en.star.TextColor3 = fav and C.warn or C.muted
        end
        if match then shown += 1 end
    end
    NX.trendEmptyLabel.Visible = shown == 0
end
search:GetPropertyChangedSignal("Text"):Connect(function()
    if remoteSearchBusy then searchStatus.Text="Query changed • current response will be discarded" end
    refreshTrends()
end)

------------------------------------------------------------------ NEXUS SMART FIX page
do
    local _, statusTitle, statusText = card(NX.smartFixS, "SMART FIX • Diagnostics",
        "No launch errors recorded. If a script fails, its diagnosis will appear here.", 104)
    NX.smartFixStatusLabel = statusTitle
    NX.smartFixDetailsLabel = statusText

    local actions = make("Frame", {LayoutOrder = NX.nextOrder(), Size = UDim2.new(1, 0, 0, 38),
        BackgroundTransparency = 1}, NX.smartFixS)
    list(actions, 8, Enum.FillDirection.Horizontal)
    local copyBtn = button(actions, "COPY ERROR", UDim2.new(0, 96, 0, 34), nil, C.accent, 10)
    onAccent(function() paint(copyBtn, C.accent) end)
    copyBtn.Activated:Connect(NX.smartFixCopy)

    local alternativesBtn = button(actions, "FIND ALTERNATIVES", UDim2.new(0, 132, 0, 34), nil, C.panel, 9)
    local savePromptBtn = button(actions,"SAVE FIX PROMPT",UDim2.new(0,124,0,34),nil,C.panel,9)
    savePromptBtn.Activated:Connect(function()
        if not smartFixLast then toast("No error prompt to save","warn"); return end
        S.savedFixPrompts=type(S.savedFixPrompts)=="table" and S.savedFixPrompts or {}
        local prompt="Analyze this Luau error using only the supplied evidence.\nScript: "..smartFixLast.name
            .."\nError: "..smartFixLast.message.."\nCategory: "..tostring(smartFixLast.fixName or "Unknown")
            .."\nSuggested checks: "..tostring(smartFixLast.fixAdvice or smartFixLast.explanation)
            .."\nPreserve the original source. Show a minimal diff. Do not invent console access."
        table.insert(S.savedFixPrompts,1,{name=smartFixLast.name,prompt=prompt,savedAt=os.time()})
        while #S.savedFixPrompts>20 do table.remove(S.savedFixPrompts) end
        local persisted=NX.saveSettings()
        if persisted then toast("Fix prompt saved to settings","ok") else toast("Prompt kept for this session; settings write could not be verified","warn") end
    end)

    alternativesBtn.Activated:Connect(function()
        if not smartFixLast then
            toast("Run a script first to find alternatives", "warn")
            return
        end
        local wasRScripts = smartFixLast.name:find("^%[RScripts%] ") ~= nil
        local wasRbx = smartFixLast.name:find("^%[RBX%] ") ~= nil
        local query = smartFixLast.name:gsub("^%[ScriptBlox%] ", ""):gsub("^%[RScripts%] ", ""):gsub("^%[RBX%] ", ""):gsub("%s+•.*$", "")
        search.Text = query
        switch("Trends")
        if wasRScripts then NX.searchRScripts() elseif wasRbx then MP.searchRbx() else NX.searchScriptBlox() end
    end)

    local fixEditor = card(NX.smartFixS,"SMART FIX WORKSPACE","Paste an error or use a captured failure. Review corrected code before applying it.",370)
    local errorInput = make("TextBox",{Position=UDim2.new(0,10,0,38),Size=UDim2.new(1,-20,0,54),
        BackgroundColor3=C.panel,Text="",PlaceholderText="Error message from Delta console / execution",
        TextColor3=C.text,PlaceholderColor3=C.muted,Font=Enum.Font.Code,TextSize=10,TextWrapped=true,
        TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,MultiLine=true,
        ClearTextOnFocus=false,BorderSizePixel=0},fixEditor); round(errorInput,8); pad(errorInput,8,8,6,6)
    local sourceInput = make("TextBox",{Position=UDim2.new(0,10,0,98),Size=UDim2.new(1,-20,0,82),
        BackgroundColor3=C.panel,Text="",PlaceholderText="Original Luau source (captured automatically when available)",
        TextColor3=C.text,PlaceholderColor3=C.muted,Font=Enum.Font.Code,TextSize=9,TextWrapped=false,
        TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,MultiLine=true,
        ClearTextOnFocus=false,BorderSizePixel=0},fixEditor); round(sourceInput,8); pad(sourceInput,8,8,6,6)
    local proposedInput = make("TextBox",{Position=UDim2.new(0,10,0,188),Size=UDim2.new(1,-20,0,82),
        BackgroundColor3=C.panel,Text="",PlaceholderText="Paste or edit the proposed fixed code here",
        TextColor3=C.text,PlaceholderColor3=C.muted,Font=Enum.Font.Code,TextSize=9,TextWrapped=false,
        TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,MultiLine=true,
        ClearTextOnFocus=false,BorderSizePixel=0},fixEditor); round(proposedInput,8); pad(proposedInput,8,8,6,6)
    local analyzeBtn = button(fixEditor,"ANALYZE",UDim2.new(0,88,0,28),UDim2.new(0,10,1,-34),C.accent,8)
    local showBtn = button(fixEditor,"SHOW FIX",UDim2.new(0,72,0,28),UDim2.new(0,104,1,-34),C.panel,8)
    local undoBtn = button(fixEditor,"UNDO",UDim2.new(0,60,0,28),UDim2.new(0,182,1,-34),C.panel,8)
    local applyBtn = button(fixEditor,"APPLY FIX",UDim2.new(0,116,0,28),UDim2.new(1,-126,1,-34),C.green,8)
    local saveFixedBtn = button(fixEditor,"SAVE FIXED SCRIPT TO LIBRARY",UDim2.new(0,190,0,26),UDim2.new(1,-200,0,302),C.panel,8)
    local fixResult = make("TextLabel",{Position=UDim2.new(0,10,0,278),Size=UDim2.new(1,-20,0,22),
        BackgroundTransparency=1,Text="Ready • analysis is local and limited to 10 rule categories.",
        TextColor3=C.muted,Font=Enum.Font.Gotham,TextSize=10,TextWrapped=true,
        TextXAlignment=Enum.TextXAlignment.Left},fixEditor)
    local analyzedName = "Smart Fix"
    local analysisReady = false
    analyzeBtn.Activated:Connect(function()
        local msg = trim(errorInput.Text)
        if msg == "" and smartFixLast then
            msg = smartFixLast.message
            errorInput.Text = msg
            sourceInput.Text = smartFixLast.source or sourceInput.Text
            analyzedName = smartFixLast.name
        end
        if msg == "" then toast("Paste an error message first","warn"); return end
        local kindId, kindName, advice = NX.smartFixCategory(msg,"runtime")
        local explanation = NX.smartFixExplain(msg,"runtime")
        fixResult.Text = kindId > 0 and ("Rule "..kindId.."/10 • "..kindName.."\n"..advice.."\n"..explanation)
            or ("Unknown error • "..advice)
        fixResult.Size = UDim2.new(1,-20,0,40)
        analysisReady = true
        if trim(sourceInput.Text) ~= "" and proposedInput.Text == "" then proposedInput.Text = sourceInput.Text end
    end)
    showBtn.Activated:Connect(function()
        if not analysisReady then toast("Analyze the error first","warn"); return end
        if trim(proposedInput.Text) == "" then
            toast("No corrected source yet • edit the proposed-code field first","warn")
        else
            toast("Review the proposed source before applying","info")
            proposedInput:CaptureFocus()
        end
    end)
    undoBtn.Activated:Connect(function()
        local target
        for _, item in ipairs(userLibrary) do
            if item.name==analyzedName and type(item.previousCode)=="string" then target=item; break end
        end
        if not target then toast("No saved backup is available for this script","warn"); return end
        local currentCode,previousCode=target.code,target.previousCode
        target.code=previousCode; target.previousCode=currentCode
        local saved,err=libraryWrite()
        if not saved then target.code=currentCode; target.previousCode=previousCode; toast("Undo could not be saved: "..tostring(err),"error"); return end
        sourceInput.Text=target.code; proposedInput.Text=target.code
        toast("Previous Library version restored","ok"); refreshLibrary()
    end)
    saveFixedBtn.Activated:Connect(function()
        local fixed=proposedInput.Text
        if trim(fixed)=="" then toast("Paste the reviewed fixed source first","warn"); return end
        if type(loadstring)~="function" then toast("Cannot validate: loadstring unavailable","error"); return end
        local okCompile,compiled,compileErr=pcall(loadstring,fixed)
        if not okCompile or type(compiled)~="function" then toast("Fixed source has a compile error: "..short(compileErr or compiled),"error"); return end
        if #userLibrary>=500 then toast("Library limit reached (500 scripts)","warn"); return end
        local baseName=trim(analyzedName)~="" and analyzedName or "Fixed Script"
        local newName=baseName.." - Fixed"
        local exists=false
        for _,item in ipairs(userLibrary) do if string.lower(item.name)==string.lower(newName) then exists=true; break end end
        if exists then newName=newName.." "..os.date("%H%M%S") end
        userLibrary[#userLibrary+1]={id=HttpService:GenerateGUID(false),name=newName,code=fixed,
            category="Smart Fix",description="Reviewed fixed copy; original preserved",tags={"smart-fix"},favorite=false,createdAt=os.time()}
        local saved,err=libraryWrite()
        if not saved then table.remove(userLibrary,#userLibrary); toast("Fixed script was not saved: "..tostring(err),"error"); return end
        toast("Fixed copy saved to Library","ok"); refreshLibrary()
    end)

    local applyArmed=false
    applyBtn.Activated:Connect(function()
        if not analysisReady then toast("Analyze the error first","warn"); return end
        if not applyArmed then
            applyArmed=true; applyBtn.Text="CONFIRM?"
            task.delay(4,function() if applyBtn.Parent then applyArmed=false; applyBtn.Text="APPLY FIX" end end)
            return
        end
        applyArmed=false; applyBtn.Text="APPLY FIX"
        local replacement = proposedInput.Text
        if trim(replacement) == "" then toast("Paste the reviewed corrected code first","warn"); return end
        if type(loadstring) ~= "function" then toast("Cannot validate: loadstring unavailable","error"); return end
        local compileOk, compiled, compileErr = pcall(loadstring,replacement)
        if not compileOk or type(compiled) ~= "function" then
            toast("Proposed code still has a compile error: "..short(compileErr or compiled),"error")
            return
        end
        local original = sourceInput.Text
        if trim(original) == "" then toast("Original source is required for a safe replacement","warn"); return end
        local target
        for _, item in ipairs(userLibrary) do
            if item.name == analyzedName or item.name == (smartFixLast and smartFixLast.name) then target=item; break end
        end
        if not target then
            toast("No matching personal Library entry • save as a new script instead","warn")
            return
        end
        local oldCode,oldPrevious,oldUpdated=target.code,target.previousCode,target.updatedAt
        target.previousCode = oldCode
        target.code = replacement
        target.updatedAt = os.time()
        local saved, saveErr = libraryWrite()
        if not saved then
            target.code=oldCode; target.previousCode=oldPrevious; target.updatedAt=oldUpdated
            toast("Fix was not saved: "..tostring(saveErr),"error")
            return
        end
        toast("Reviewed fix saved to Library (backup retained)","ok")
        refreshLibrary()
    end)
    if smartFixLast then
        errorInput.Text = smartFixLast.message or ""
        sourceInput.Text = smartFixLast.source or ""
        analyzedName = smartFixLast.name or "Smart Fix"
    end

    local _, _, historyText = card(NX.smartFixS, "Recent failures",
        "Failures are kept for this session only.", 150)
    NX.smartFixHistoryLabel = historyText

    local _, retryTitle = card(NX.smartFixS, "Recovery rules",
        "SMART FIX retries only likely temporary network/download failures, and only once. Compile and runtime errors are never auto-retried. Alternative scripts are shown only after you request a search; nothing is launched automatically.", 116)
    retryTitle.Text = "SAFE RECOVERY"
end

NX.smartFixRefresh = function()
    if not NX.smartFixStatusLabel or not NX.smartFixDetailsLabel or not NX.smartFixHistoryLabel then return end
    if smartFixLast then
        NX.smartFixStatusLabel.Text = "Last error • " .. smartFixLast.name
        NX.smartFixDetailsLabel.Text = "[" .. smartFixLast.time .. "] " .. smartFixLast.message
            .. "\n\nRule "..tostring(smartFixLast.fixId or 0).."/10 • "..tostring(smartFixLast.fixName or "Unknown")
            .."\n"..tostring(smartFixLast.fixAdvice or "No safe automatic rule")
            .. "\n\n" .. smartFixLast.explanation
        NX.smartFixHistoryLabel.Text = ""
        for _, item in ipairs(NX.smartFixHistory) do
            NX.smartFixHistoryLabel.Text ..= string.format("%s  %s  [%s]\n%s\n",
                item.time, item.name, item.kind, item.message)
        end
    else
        NX.smartFixStatusLabel.Text = "SMART FIX • Diagnostics"
        NX.smartFixDetailsLabel.Text = "No launch errors recorded. If a script fails, its diagnosis will appear here."
        NX.smartFixHistoryLabel.Text = "No errors in this session."
    end
end
NX.smartFixRefresh()

------------------------------------------------------------------ SETTINGS page
function NX.toggle(parent, title, desc, key, onChange)
    local f = card(parent, title, desc, 78, 70)
    local sw = make("TextButton", {Text = "", AutoButtonColor = false, Size = UDim2.new(0, 46, 0, 24), Position = UDim2.new(1, -59, .5, -12),
        BackgroundColor3 = C.panel, BorderSizePixel = 0}, f)
    round(sw, 12); stroke(sw, C.muted, .7, 1)
    local knob = make("Frame", {Size = UDim2.new(0, 18, 0, 18), Position = UDim2.new(0, 3, 0, 3), BackgroundColor3 = C.text, BorderSizePixel = 0}, sw)
    round(knob, 9)
    local function render()
        local on = S[key]
        tween(sw, .18, {BackgroundColor3 = on and C.accent or C.panel})
        tween(knob, .18, {Position = on and UDim2.new(0, 25, 0, 3) or UDim2.new(0, 3, 0, 3)})
    end
    sw.Activated:Connect(function()
        S[key] = not S[key]
        render()
        if onChange then pcall(onChange) end
        saveSoon()
    end)
    onAccent(render)
end

NX.toggle(setS, "Animations", "Smooth transitions and effects", "animations")
NX.toggle(setS, "Compact layout", "Smaller cards, more content on screen", "compact", NX.applyCompact)
NX.toggle(setS, "Notifications", "Pop-up toasts for results and errors", "notifications")
NX.toggle(setS, "Accent glow", "Pulsing glow around the window", "glow", NX.applyGlow)

do -- Stage 3: ten selectable menu transition presets.
    local animationNames = {
        "Soft Zoom", "Slide Up", "Slide Left", "Slide Right", "Rotate In",
        "Spring Pop", "Elastic Drop", "Quick Zoom", "Flip Tilt", "Fade Scale"
    }
    S.menuAnimation = math.clamp(math.floor(tonumber(S.menuAnimation) or 6), 1, #animationNames)
    local f = card(setS, "MENU & FLOATING BUTTON ANIMATION",
        "Choose one of ten motion styles for opening and closing the menu. Reduced Motion / Low Effects still takes priority.", 112)
    local current = make("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 12, 0, 48),
        Size = UDim2.new(1, -130, 0, 24), Text = "",
        TextColor3 = C.text, Font = Enum.Font.GothamMedium, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd
    }, f)
    local function refreshAnimationChoice()
        current.Text = string.format("%02d / 10  •  %s", S.menuAnimation, animationNames[S.menuAnimation])
    end
    local prev = button(f, "‹", UDim2.new(0, 34, 0, 30), UDim2.new(1, -112, 0, 44), C.panel, 18)
    local nextButton = button(f, "›", UDim2.new(0, 34, 0, 30), UDim2.new(1, -70, 0, 44), C.panel, 18)
    prev.Activated:Connect(function()
        S.menuAnimation = ((S.menuAnimation - 2) % #animationNames) + 1
        refreshAnimationChoice(); saveSoon()
    end)
    nextButton.Activated:Connect(function()
        S.menuAnimation = (S.menuAnimation % #animationNames) + 1
        refreshAnimationChoice(); saveSoon()
    end)
    refreshAnimationChoice()
end

do -- Performance page: one-click low-effects mode and session cleanup
    card(NX.perfS, "Performance Center", "A lightweight control page for smoother UI behavior and a cleaner session.", 66)
    NX.toggle(NX.perfS, "Low Effects Mode", "Reduces animation and glow work to keep the interface calmer and lighter.", "lowEffects", NX.applyGlow)
    local f = card(NX.perfS, "Trend cache", "Clear community results without touching your developer Library or favorites.", 82)
    local clearTrends = button(f, "CLEAR RESULTS", UDim2.new(0, 116, 0, 30), UDim2.new(0, 13, 1, -40), C.panel, 11)
    clearTrends.Activated:Connect(function()
        remoteSearchToken += 1
        NX.clearRemoteResults()
        refreshTrends()
        searchStatus.Text = "Trend results cleared • press TRENDING to refresh"
        toast("Trend results cleared", "ok")
    end)
    local _, perfTitle, perfText = card(NX.perfS, "Display note", "Roblox renders the UI at the device's current resolution. NEXUS uses responsive sizing and native GUI elements; a script cannot force the device into Full HD.", 82)
    perfTitle.Text = "RESOLUTION"
end

do -- accent picker
    local f = card(setS, "Accent color", "Pick the color of the interface", 92)
    cards[#cards] = nil
    local holder = make("Frame", {BackgroundTransparency = 1, Position = UDim2.new(0, 13, 0, 46), Size = UDim2.new(1, -26, 0, 32)}, f)
    list(holder, 10, Enum.FillDirection.Horizontal)
    local sw = {}
    local function refreshSwatches()
        for i, s in ipairs(sw) do
            s.stroke.Transparency = (i == S.accent) and 0 or 1
        end
    end
    for i, a in ipairs(NX.ACCENTS) do
        local accentIndex=i
        local accentData=a
        local b = make("TextButton", {Text = "", AutoButtonColor = false, Size = UDim2.new(0, 30, 0, 30), BackgroundColor3 = accentData[2], BorderSizePixel = 0, LayoutOrder = accentIndex}, holder)
        round(b, 15)
        local st = stroke(b, Color3.new(1, 1, 1), 1, 2)
        sw[accentIndex] = {btn = b, stroke = st}
        b.Activated:Connect(function() NX.setAccent(accentIndex); toast("Accent: " .. accentData[1], "info") end)
    end
    onAccent(refreshSwatches)
end

do -- expanded 25-theme picker
    NX.themeCard = card(setS, "Interface themes", "Built-in palettes • gradient backgrounds • saved automatically", 240)
    cards[#cards] = nil
    NX.themeHolder = make("Frame", {BackgroundTransparency = 1, Position = UDim2.new(0, 13, 0, 48),
        Size = UDim2.new(1, -26, 0, 178)}, NX.themeCard)
    NX.themeGrid = Instance.new("UIGridLayout")
    NX.themeGrid.CellSize = UDim2.new(0, 104, 0, 34)
    NX.themeGrid.CellPadding = UDim2.fromOffset(7, 7)
    NX.themeGrid.SortOrder = Enum.SortOrder.LayoutOrder
    NX.themeGrid.Parent = NX.themeHolder
    local themeButtons = {}
    local function refreshThemeButtons()
        for i, b in ipairs(themeButtons) do
            local selected = i == S.theme
            local st = b:FindFirstChildOfClass("UIStroke")
            if st then st.Transparency = selected and 0 or .75; st.Thickness = selected and 2 or 1 end
            b.TextColor3 = selected and C.text or C.muted
        end
    end
    for i, theme in ipairs(NX.THEMES) do
        local themeIndex=i
        local themeData=theme
        local b = make("TextButton", {Text = themeData[1], Font = Enum.Font.GothamMedium, TextSize = 11,
            TextColor3 = C.text, BackgroundColor3 = themeData[3], BorderSizePixel = 0,
            LayoutOrder = themeIndex, AutoButtonColor = false}, NX.themeHolder)
        round(b, 8)
        local st = stroke(b, themeData[7], .75, 1)
        themeButtons[themeIndex] = b
        b.Activated:Connect(function()
            NX.setTheme(themeIndex)
            toast("Theme: " .. themeData[1], "ok")
        end)
    end
    NX.themeRefresh = refreshThemeButtons
    refreshThemeButtons()
end

NX.applyLanguage = nil

-- Stage 2: language selection and theme texture controls.
do -- language selector
    local languageCard = card(setS, "Language / Язык", "EN • RU • UK • ES • FR • DE • PT • TR", 88)
    local languageNames = {"EN", "RU", "UK", "ES", "FR", "DE", "PT", "TR"}
    local langButton = button(languageCard, tostring(S.language or "EN"), UDim2.new(0, 82, 0, 32), UDim2.new(1, -95, .5, -16), C.panel, 12)
    langButton.Activated:Connect(function()
        local at = table.find(languageNames, S.language) or 1
        S.language = languageNames[at % #languageNames + 1]
        langButton.Text = S.language
        saveSoon()
        if NX.applyLanguage then pcall(NX.applyLanguage) end
        toast("Language: " .. S.language, "info")
    end)
    NX.toggle(setS, "Texture overlay", "Enable the theme-specific decorative texture", "textureEnabled", function() if refreshTexture then refreshTexture() end end)
    local strengthCard = card(setS, "Texture strength", "Enter a value from 0 to 0.60", 82)
    local strengthBox = make("TextBox", {Position=UDim2.new(0,13,0,43),Size=UDim2.new(1,-26,0,28),BackgroundColor3=C.panel,Text=tostring(S.textureStrength or .22),PlaceholderText="0.00 - 0.60",TextColor3=C.text,PlaceholderColor3=C.muted,Font=Enum.Font.Code,TextSize=12,ClearTextOnFocus=false,BorderSizePixel=0}, strengthCard)
    round(strengthBox,7)
    strengthBox.FocusLost:Connect(function()
        local value = tonumber(strengthBox.Text)
        if not value then strengthBox.Text=tostring(S.textureStrength); toast("Enter a number between 0 and 0.60", "warn"); return end
        S.textureStrength=math.clamp(value,0,.6); strengthBox.Text=tostring(S.textureStrength)
        saveSoon(); if refreshTexture then refreshTexture() end
    end)
end

do -- API KEYS (saved only on this device)
    local keyApi = ENV.__NEXUS_KEYAPI
    if type(keyApi) == "table" then
        local defs = {
            {"rscripts", "RSCRIPTS API KEY", "rscripts.net/dashboard/api • enter once, saved on this device"},
            {"rbx", "RBX SCRIPTS API KEY", "rblxscripts.net • enter once, saved on this device"},
            {"openverse", "OPENVERSE TOKEN", "Optional • enter once, saved on this device"},
        }
        for _, def in ipairs(defs) do
            local slot = def[1]
            local kf = card(setS, def[2], def[3], 108)
            local kbox = make("TextBox", {Position=UDim2.new(0,13,0,43),Size=UDim2.new(1,-120,0,28),BackgroundColor3=C.panel,Text="",PlaceholderText=keyApi.status(slot),TextColor3=C.text,PlaceholderColor3=C.muted,Font=Enum.Font.Code,TextSize=12,ClearTextOnFocus=false,TextTruncate=Enum.TextTruncate.AtEnd,BorderSizePixel=0}, kf)
            round(kbox, 7)
            local ksave = button(kf, "SAVE", UDim2.new(0, 84, 0, 28), UDim2.new(1, -97, 0, 43), C.accent, 12)
            local kclear = button(kf, "CLEAR", UDim2.new(0, 84, 0, 26), UDim2.new(0, 13, 0, 76), C.panel, 11)
            ksave.Activated:Connect(function()
                local text = kbox.Text
                if text:gsub("%s", "") == "" then toast("Paste the key first", "warn"); return end
                local ok, err = keyApi.set(slot, text)
                kbox.Text = ""
                kbox.PlaceholderText = keyApi.status(slot)
                if ok then toast(def[2] .. ": " .. (err or "saved"), err and "warn" or "ok")
                else toast(def[2] .. ": " .. tostring(err), "error") end
            end)
            kclear.Activated:Connect(function()
                keyApi.set(slot, "")
                kbox.Text = ""
                kbox.PlaceholderText = keyApi.status(slot)
                toast(def[2] .. ": cleared", "info")
            end)
        end
    end
end

do -- about / actions
    local f = card(setS, "About", "NEXUS v" .. NX.VERSION .. " • Trends + Developer Library • RightShift toggles the window" .. (NX.canFS and " • settings auto-saved" or ""), 112)
    cards[#cards] = nil
    local reset = button(f, "RESET", UDim2.new(0, 90, 0, 30), UDim2.new(0, 13, 1, -42), C.panel, 12)
    local destroy = button(f, "DESTROY UI", UDim2.new(0, 110, 0, 30), UDim2.new(0, 112, 1, -42), C.error, 12)
    reset.Activated:Connect(function()
        S.animations, S.compact, S.notifications, S.glow, S.lowEffects, S.favorites = true, false, true, true, false, {}
        S.glowIntensity = 0.6
        NX.setTheme(1)
        NX.setAccent(1); NX.applyCompact(); NX.applyGlow(); refreshLibrary(); saveSoon()
        toast("Settings reset", "ok")
    end)
    destroy.Activated:Connect(NX.cleanup)
end

------------------------------------------------------------------ STAGE 11 • MOVEMENT & VISUAL STUDIO
-- Client-side character movement controls. These are local mechanics and can be
-- restricted/overridden by individual experiences; no server authority is claimed.
do
    card(NX.movementS, "MOVEMENT LAB", "Fly / Noclip / Float / Infinite Jump. Mobile-friendly toggles; settings reset cleanly on disable or respawn.", 76)
    local movementState = {fly=false, noclip=false, float=false, infJump=false, speed=70, floatHeight=5}
    local flyConnection, noclipConnection, floatForce
    local savedCollisions = {}
    local function getRig()
        local char = player.Character
        if not char then return nil end
        local hum = char:FindFirstChildOfClass("Humanoid")
        local root = char:FindFirstChild("HumanoidRootPart")
        if hum and root then return char, hum, root end
        return nil
    end
    local function stopFly()
        movementState.fly=false
        if flyConnection then flyConnection:Disconnect(); flyConnection=nil end
        local _,hum,root=getRig()
        if root then
            local bv=root:FindFirstChild("NEXUS_FlyVelocity"); if bv then bv:Destroy() end
            local bg=root:FindFirstChild("NEXUS_FlyGyro"); if bg then bg:Destroy() end
        end
        if hum then hum.PlatformStand=false end
    end
    local function startFly()
        local char,hum,root=getRig()
        if not char then toast("Character is not ready", "warn"); return false end
        stopFly(); movementState.fly=true
        hum.PlatformStand=false
        local bv=Instance.new("BodyVelocity"); bv.Name="NEXUS_FlyVelocity"; bv.MaxForce=Vector3.new(1e6,1e6,1e6); bv.P=25000; bv.Velocity=Vector3.zero; bv.Parent=root
        local bg=Instance.new("BodyGyro"); bg.Name="NEXUS_FlyGyro"; bg.MaxTorque=Vector3.new(1e6,1e6,1e6); bg.P=18000; bg.CFrame=workspace.CurrentCamera.CFrame; bg.Parent=root
        flyConnection=track(NX.RunService.Heartbeat:Connect(function()
            if not movementState.fly or not root.Parent or not workspace.CurrentCamera then stopFly(); return end
            local cam=workspace.CurrentCamera
            local move=hum.MoveDirection
            local look=cam.CFrame.LookVector
            local right=cam.CFrame.RightVector
            local forwardInput=move:Dot(Vector3.new(look.X,0,look.Z).Unit)
            local sideInput=move:Dot(Vector3.new(right.X,0,right.Z).Unit)
            local vertical=0
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then vertical=1 end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then vertical=-1 end
            -- Thumbstick direction is projected onto camera's horizontal plane; camera pitch adds 3D ascent/descent.
            local flatLook=Vector3.new(look.X,0,look.Z); if flatLook.Magnitude>.01 then flatLook=flatLook.Unit end
            local flatRight=Vector3.new(right.X,0,right.Z); if flatRight.Magnitude>.01 then flatRight=flatRight.Unit end
            local dir=flatLook*forwardInput+flatRight*sideInput+Vector3.new(0,vertical,0)
            if move.Magnitude>.05 and math.abs(look.Y)>.18 then dir=dir+Vector3.new(0,look.Y*math.abs(forwardInput),0) end
            if dir.Magnitude>1 then dir=dir.Unit end
            bv.Velocity=dir*movementState.speed
            bg.CFrame=cam.CFrame
        end))
        return true
    end
    local function setNoclip(on)
        movementState.noclip=on
        if noclipConnection then noclipConnection:Disconnect(); noclipConnection=nil end
        if not on then
            for part,old in pairs(savedCollisions) do if part and part.Parent then pcall(function() part.CanCollide=old end) end end
            table.clear(savedCollisions); return
        end
        noclipConnection=track(NX.RunService.Stepped:Connect(function()
            local char=player.Character; if not char then return end
            for _,obj in ipairs(char:GetDescendants()) do
                if obj:IsA("BasePart") then
                    if savedCollisions[obj]==nil then savedCollisions[obj]=obj.CanCollide end
                    obj.CanCollide=false
                end
            end
        end))
    end
    local function setFloat(on)
        movementState.float=on
        local _,hum,root=getRig()
        if floatForce then floatForce:Destroy(); floatForce=nil end
        if on and root then
            floatForce=Instance.new("BodyVelocity"); floatForce.Name="NEXUS_FloatHold"; floatForce.MaxForce=Vector3.new(0,1e6,0); floatForce.P=12000
            floatForce.Velocity=Vector3.new(0,0,0); floatForce.Parent=root
        end
    end
    local jumpConn=track(UserInputService.JumpRequest:Connect(function()
        if not movementState.infJump then return end
        local _,hum=getRig(); if hum and hum.Health>0 then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
    end))
    local flyCard=card(NX.movementS,"3D CAMERA FLY","Fly follows the camera and movement input. Adjust speed with the buttons below.",126)
    local flyToggle=button(flyCard,"FLY: OFF",UDim2.new(0,110,0,32),UDim2.new(0,12,0,48),C.panel,11)
    flyToggle.Activated:Connect(function()
        if movementState.fly then stopFly(); flyToggle.Text="FLY: OFF"; paint(flyToggle,C.panel)
        else if startFly() then flyToggle.Text="FLY: ON"; paint(flyToggle,C.accent) end end
    end)
    local speedLabel=make("TextLabel",{Position=UDim2.new(0,132,0,48),Size=UDim2.new(1,-144,0,32),BackgroundTransparency=1,Text="Speed: 70",TextColor3=C.text,Font=Enum.Font.GothamMedium,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left},flyCard)
    local speedDown=button(flyCard,"−",UDim2.new(0,32,0,28),UDim2.new(0,132,0,84),C.panel,14)
    local speedUp=button(flyCard,"+",UDim2.new(0,32,0,28),UDim2.new(0,170,0,84),C.panel,14)
    speedDown.Activated:Connect(function() movementState.speed=math.max(15,movementState.speed-10); speedLabel.Text="Speed: "..movementState.speed end)
    speedUp.Activated:Connect(function() movementState.speed=math.min(250,movementState.speed+10); speedLabel.Text="Speed: "..movementState.speed end)
    local function movementToggle(title,desc,key,callback)
        local f=card(NX.movementS,title,desc,76)
        local b=button(f,string.upper(key)..": OFF",UDim2.new(0,116,0,30),UDim2.new(1,-128,0,38),C.panel,10)
        b.Activated:Connect(function()
            local nextValue=not movementState[key]
            local ok=true
            if callback then local success,result=pcall(callback,nextValue); ok=success and result~=false end
            if ok then movementState[key]=nextValue; b.Text=string.upper(key)..(nextValue and ": ON" or ": OFF"); paint(b,nextValue and C.accent or C.panel)
            else toast("Character unavailable", "warn") end
        end)
    end
    movementToggle("NOCLIP","Temporarily disables character part collisions; original collision states are restored when off.","noclip",setNoclip)
    movementToggle("FLOAT","Vertical hold using a character force; disable to release.","float",setFloat)
    movementToggle("INFINITE JUMP","Allows repeated jump requests while airborne.","infJump",function(on) movementState.infJump=on; return true end)

    local espCard=card(NX.movementS,"ESP / VISUAL STYLE WORKSPACE","Style palette and color presets are prepared here. Universal player ESP across unrelated games is not guaranteed; each game controls what the client can see and render.",168)
    local espStyles={"Classic Box","Glass Box","Corner Box","Outline","Rainbow","Violet → Red","Neon Cyan","Soft Glow","Skeleton-style","3D Frame"}
    local styleIndex=math.clamp(tonumber(S.espStyleIndex) or 1,1,#espStyles)
    local styleLabel=make("TextLabel",{Position=UDim2.new(0,12,0,48),Size=UDim2.new(1,-24,0,22),BackgroundTransparency=1,Text="Style "..styleIndex.." / "..#espStyles.." • "..espStyles[styleIndex],TextColor3=C.text,Font=Enum.Font.GothamMedium,TextSize=10,TextXAlignment=Enum.TextXAlignment.Left},espCard)
    local stylePrev=button(espCard,"‹",UDim2.new(0,36,0,30),UDim2.new(0,12,0,78),C.panel,16)
    local styleNext=button(espCard,"›",UDim2.new(0,36,0,30),UDim2.new(0,54,0,78),C.panel,16)
    local colorBox=make("TextBox",{Position=UDim2.new(0,102,0,78),Size=UDim2.new(1,-114,0,30),BackgroundColor3=C.panel,Text=tostring(S.espCustomColor or "#FF3355"),PlaceholderText="#RRGGBB custom color",TextColor3=C.text,PlaceholderColor3=C.muted,Font=Enum.Font.Code,TextSize=11,ClearTextOnFocus=false,BorderSizePixel=0},espCard); round(colorBox,8)
    local function updateESPStyle(delta)
        styleIndex=((styleIndex-1+delta)%#espStyles)+1; S.espStyleIndex=styleIndex
        styleLabel.Text="Style "..styleIndex.." / "..#espStyles.." • "..espStyles[styleIndex]; saveSoon()
    end
    stylePrev.Activated:Connect(function() updateESPStyle(-1) end); styleNext.Activated:Connect(function() updateESPStyle(1) end)
    colorBox.FocusLost:Connect(function()
        local v=colorBox.Text:upper(); if not v:match("^#%x%x%x%x%x%x$") then colorBox.Text=tostring(S.espCustomColor or "#FF3355"); toast("Use HEX format #RRGGBB", "warn"); return end
        S.espCustomColor=v; saveSoon(); toast("ESP palette color saved", "ok")
    end)
    local palette=make("Frame",{Position=UDim2.new(0,12,0,116),Size=UDim2.new(1,-24,0,28),BackgroundTransparency=1},espCard); list(palette,7,Enum.FillDirection.Horizontal)
    for _,hex in ipairs({"#FF3355","#8B5CF6","#00E5FF","#44FF88","#FFD166","#FFFFFF","#FF00FF","#111111"}) do
        local sw=make("TextButton",{Text="",Size=UDim2.new(0,27,0,27),BackgroundColor3=Color3.fromRGB(255,255,255),BorderSizePixel=0},palette)
        local rr=tonumber(hex:sub(2,3),16); local gg=tonumber(hex:sub(4,5),16); local bb=tonumber(hex:sub(6,7),16); sw.BackgroundColor3=Color3.fromRGB(rr,gg,bb); round(sw,14)
        sw.Activated:Connect(function() S.espCustomColor=hex; colorBox.Text=hex; saveSoon(); toast("Color: "..hex,"ok") end)
    end
    card(NX.movementS,"COMPATIBILITY NOTE","Fly, Noclip, Float and Infinite Jump are client-side character controls and may be blocked or corrected by a game's server. ESP styles here are saved palette preferences; they do not claim a cross-game player tracker.",72)
end

------------------------------------------------------------------ NEXUS NOVA / CREATOR / COLLECTIONS / VISUALS
NX.novaOriginalTheme = S.nexusTheme or S.theme
NX.refreshThemeHistory = nil
NX.novaThemeIndices = {Golden = 11, Phoenix = 12, Carbon = 13}
function NX.applyNovaTheme(name)
    local idx = NX.novaThemeIndices[name] or 11
    S.novaTheme = name
    table.insert(S.themeHistory,1,{time=os.time(),name=name})
    while #S.themeHistory>10 do table.remove(S.themeHistory) end
    if NX.refreshThemeHistory then NX.refreshThemeHistory() end
    NX.setTheme(idx)
    local h = tostring(S.customColor or ""):gsub("#", "")
    if #h == 6 and h:match("^%x%x%x%x%x%x$") then
        NX.setCustomAccent(Color3.fromRGB(tonumber(h:sub(1,2),16), tonumber(h:sub(3,4),16), tonumber(h:sub(5,6),16)))
    end
    if type(S.customGradient)=="table" then
        local colors={}
        for i=1,3 do
            local value=tostring(S.customGradient[i] or ""):gsub("#","")
            if #value==6 and value:match("^%x%x%x%x%x%x$") then
                colors[i]=Color3.fromRGB(tonumber(value:sub(1,2),16),tonumber(value:sub(3,4),16),tonumber(value:sub(5,6),16))
            end
        end
        if colors[1] and colors[2] and colors[3] then
            mainGradient.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,colors[1]),ColorSequenceKeypoint.new(.5,colors[2]),ColorSequenceKeypoint.new(1,colors[3])})
        end
    end
end

local function addInfoCard(parent, title, description, height)
    return card(parent, title, description, height or 76)
end

-- NOVA Creator: palette controls, user image asset preview and persistent settings.
do
    addInfoCard(novaStudioS, "NOVA CREATOR", "Personalize the NEXUS interface. Theme changes apply to the shared NEXUS UI in both modes.", 70)
    local themeCardNova = card(novaStudioS, "NOVA styles", "Golden • Phoenix • Carbon", 112)
    NX.themeCardNova = themeCardNova
    local themeRow = make("Frame", {BackgroundTransparency = 1, Position = UDim2.new(0, 12, 0, 48), Size = UDim2.new(1, -24, 0, 42)}, themeCardNova)
    list(themeRow, 7, Enum.FillDirection.Horizontal)
    for _, name in ipairs({"Golden", "Phoenix", "Carbon"}) do
        local themeName=name
        local b = button(themeRow, themeName, UDim2.new(0, 92, 0, 34), nil, C.panel, 10)
        b.Activated:Connect(function() NX.applyNovaTheme(themeName); toast("NOVA style: " .. themeName, "ok") end)
    end
    local colorCard = card(novaStudioS, "Custom accent (HEX)", "Enter a HEX color such as #8B5CF6. Applies to the shared NEXUS interface.", 118)
    NX.colorCard = colorCard
    local hexBox = make("TextBox", {Position = UDim2.new(0, 12, 0, 48), Size = UDim2.new(1, -112, 0, 34), BackgroundColor3 = C.panel, Text = S.customColor or "#8B5CF6", PlaceholderText = "#RRGGBB", TextColor3 = C.text, PlaceholderColor3 = C.muted, Font = Enum.Font.Code, TextSize = 13, ClearTextOnFocus = false, BorderSizePixel = 0}, colorCard)
    round(hexBox, 8); pad(hexBox, 9, 8, 0, 0)
    local applyHex = button(colorCard, "APPLY", UDim2.new(0, 88, 0, 34), UDim2.new(1, -100, 0, 48), C.accent, 10)
    applyHex.Activated:Connect(function()
        local h = trim(hexBox.Text):gsub("#", "")
        if #h ~= 6 or not h:match("^%x%x%x%x%x%x$") then toast("Use HEX format #RRGGBB", "warn"); return end
        local r, g, b = tonumber(h:sub(1,2),16), tonumber(h:sub(3,4),16), tonumber(h:sub(5,6),16)
        NX.setCustomAccent(Color3.fromRGB(r,g,b)); S.customColor = "#" .. h:upper()
        saveSoon(); toast("Custom accent applied", "ok")
    end)
    local bgCard = card(novaStudioS, "Background image", "Paste a Roblox image asset ID. Openverse image URLs must first be uploaded to Roblox to become usable here.", 118)
    local bgBox = make("TextBox", {Position = UDim2.new(0, 12, 0, 48), Size = UDim2.new(1, -112, 0, 34), BackgroundColor3 = C.panel, Text = S.backgroundAsset or "", PlaceholderText = "Image asset ID", TextColor3 = C.text, PlaceholderColor3 = C.muted, Font = Enum.Font.Code, TextSize = 13, ClearTextOnFocus = false, BorderSizePixel = 0}, bgCard)
    NX.bgBox = bgBox
    round(bgBox, 8); pad(bgBox, 9, 8, 0, 0)
    local applyBg = button(bgCard, "APPLY", UDim2.new(0, 88, 0, 34), UDim2.new(1, -100, 0, 48), C.accent, 10)
    applyBg.Activated:Connect(function()
        local id = trim(bgBox.Text)
        if id ~= "" and not id:match("^%d+$") then toast("Enter a numeric Roblox asset ID", "warn"); return end
        S.backgroundAsset = id
        if id ~= "" then
            mainGradient.Transparency = NumberSequence.new(.35)
            main.BackgroundColor3 = C.bg
            local image = main:FindFirstChild("NOVAUserBackground")
            if not image then image = make("ImageLabel", {Name="NOVAUserBackground", BackgroundTransparency=1, Size=UDim2.fromScale(1,1), ImageTransparency=.78, ScaleType=Enum.ScaleType.Crop, ZIndex=0}, main) end
            image.Image = "rbxassetid://" .. id
        else
            local image = main:FindFirstChild("NOVAUserBackground"); if image then image:Destroy() end
            mainGradient.Transparency = NumberSequence.new(0)
        end
        saveSoon(); toast("Background setting saved", "ok")
    end)
    -- Openverse Inspiration: public anonymous image search; token is optional.
    local ovCard = card(NX.openverseS, "OPENVERSE IMAGE SEARCH", "Search openly licensed images. Use a color keyword to narrow results (e.g. red, purple, neon). Roblox backgrounds still need a Roblox asset ID or local custom asset.", 190)
    local ovSearchBox = make("TextBox", {
        Position = UDim2.new(0, 12, 0, 48), Size = UDim2.new(1, -112, 0, 34),
        BackgroundColor3 = C.panel, Text = "", PlaceholderText = "Search images (e.g. cyberpunk, nature, anime)",
        TextColor3 = C.text, PlaceholderColor3 = C.muted, Font = Enum.Font.Gotham,
        TextSize = 12, ClearTextOnFocus = false, BorderSizePixel = 0
    }, ovCard)
    round(ovSearchBox, 8); pad(ovSearchBox, 9, 8, 0, 0)
    local ovSearchButton = button(ovCard, "SEARCH", UDim2.new(0, 88, 0, 34),
        UDim2.new(1, -100, 0, 48), C.accent, 10)
    local ovColorFilter = make("TextBox", {
        Position = UDim2.new(0, 12, 0, 148), Size = UDim2.new(1, -24, 0, 28),
        BackgroundColor3 = C.panel, Text = tostring(S.openverseColorFilter or ""), PlaceholderText = "COLOR FILTER • red / purple / neon / pastel...",
        TextColor3 = C.text, PlaceholderColor3 = C.muted, Font = Enum.Font.Gotham,
        TextSize = 10, ClearTextOnFocus = false, BorderSizePixel = 0
    }, ovCard)
    round(ovColorFilter, 8)
    ovColorFilter.FocusLost:Connect(function() S.openverseColorFilter=trim(ovColorFilter.Text); saveSoon() end)
    local ovStatus = make("TextLabel", {
        Position = UDim2.new(0, 12, 0, 88), Size = UDim2.new(1, -24, 0, 20),
        BackgroundTransparency = 1, Text = "Ready • Openverse public search",
        TextColor3 = C.muted, Font = Enum.Font.Gotham, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left
    }, ovCard)
    local ovFilterRow = make("Frame", {
        Position = UDim2.new(0, 12, 0, 112), Size = UDim2.new(1, -24, 0, 28),
        BackgroundTransparency = 1
    }, ovCard)
    list(ovFilterRow, 6, Enum.FillDirection.Horizontal)
    local ovFilter = "all"
    local ovFilters = {}
    for _, filterName in ipairs({"ALL", "COMMERCIAL", "MODIFIABLE"}) do
        local value = filterName == "ALL" and "all" or (filterName == "COMMERCIAL" and "commercial" or "modification")
        local fb = button(ovFilterRow, filterName, UDim2.new(0, 94, 0, 26), nil,
            value == ovFilter and C.accent or C.panel, 9)
        ovFilters[value] = fb
        fb.Activated:Connect(function()
            ovFilter = value
            for key, item in pairs(ovFilters) do
                paint(item, key == ovFilter and C.accent or C.panel)
                item.TextColor3 = key == ovFilter and C.text or C.muted
            end
        end)
    end

    local ovResultsHolder = make("Frame", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1, LayoutOrder = NX.nextOrder()
    }, NX.openverseS)
    list(ovResultsHolder, 8)
    local ovPage, ovLastQuery, ovBusy = 1, "", false
    local ovResultCards = {}

    local function clearOpenverseResults()
        for _, child in ipairs(ovResultsHolder:GetChildren()) do
            if child:IsA("Frame") then child:Destroy() end
        end
        table.clear(ovResultCards)
    end

    local function copyText(value, successText)
        local copied = false
        if type(setclipboard) == "function" then copied = pcall(setclipboard, tostring(value or "")) end
        if not copied and type(toclipboard) == "function" then copied = pcall(toclipboard, tostring(value or "")) end
        toast(copied and (successText or "Copied") or "Clipboard API unavailable", copied and "ok" or "warn")
    end

    local function renderOpenverseResults(results)
        clearOpenverseResults()
        if type(results) ~= "table" or #results == 0 then
            ovStatus.Text = "No images found. Try another search."
            return
        end
        for index, item in ipairs(results) do
            if index > 12 then break end
            local title = tostring(item.title or "Untitled image")
            local creator = tostring(item.creator or "Unknown creator")
            local license = tostring(item.license or "license info unavailable")
            local sourceUrl = tostring(item.foreign_landing_url or item.url or "")
            local imageUrl = tostring(item.url or "")
            local thumbUrl = tostring(item.thumbnail or "")
            local row = make("Frame", {
                Size = UDim2.new(1, 0, 0, 104), BackgroundColor3 = C.tile,
                BorderSizePixel = 0, LayoutOrder = index
            }, ovResultsHolder)
            round(row, 11); accentStroke(row, .82, 1)
            local preview = make("Frame", {
                Position = UDim2.new(0, 8, 0, 8), Size = UDim2.new(0, 76, 0, 76),
                BackgroundColor3 = C.panel, BorderSizePixel = 0
            }, row)
            round(preview, 8)
            make("TextLabel", {
                Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
                Text = "OPEN\nIMAGE", TextColor3 = C.muted, Font = Enum.Font.GothamBold,
                TextSize = 10, TextWrapped = true
            }, preview)

            -- Best-effort thumbnail preview for executors that expose file/custom-asset APIs.
            local assetFn = getcustomasset or getsynasset
            local requestFn = request or http_request or (syn and syn.request)
            if thumbUrl ~= "" and type(assetFn) == "function" and type(requestFn) == "function"
                and type(writefile) == "function" then
                task.spawn(function()
                    local okThumb, response = pcall(requestFn, {Url = thumbUrl, Method = "GET"})
                    if okThumb and type(response) == "table" and type(response.Body) == "string"
                        and (response.Success or tonumber(response.StatusCode) == 200) and alive and preview.Parent then
                        local extension = thumbUrl:lower():find("%.png") and "png" or "jpg"
                        local fileName = "NEXUS_Openverse_" .. tostring(index) .. "_" .. tostring(os.time()) .. "." .. extension
                        local saved = pcall(writefile, fileName, response.Body)
                        if saved then
                            local gotAsset, asset = pcall(assetFn, fileName)
                            if gotAsset and type(asset) == "string" and preview.Parent then
                                for _, child in ipairs(preview:GetChildren()) do
                                    if child:IsA("TextLabel") then child:Destroy() end
                                end
                                make("ImageLabel", {
                                    Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
                                    Image = asset, ScaleType = Enum.ScaleType.Crop
                                }, preview)
                                round(preview, 8)
                            end
                        end
                    end
                end)
            end

            make("TextLabel", {
                Position = UDim2.new(0, 94, 0, 8), Size = UDim2.new(1, -104, 0, 34),
                BackgroundTransparency = 1, Text = short(title, 64),
                TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
                TextWrapped = true
            }, row)
            make("TextLabel", {
                Position = UDim2.new(0, 94, 0, 43), Size = UDim2.new(1, -104, 0, 18),
                BackgroundTransparency = 1, Text = short(creator .. " • " .. license, 72),
                TextColor3 = C.muted, Font = Enum.Font.Gotham, TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd
            }, row)
            local copyImage = button(row, "COPY IMAGE URL", UDim2.new(0, 112, 0, 24),
                UDim2.new(0, 94, 1, -31), C.panel, 8)
            copyImage.Activated:Connect(function()
                if imageUrl ~= "" then copyText(imageUrl, "Image URL copied") else toast("Image URL unavailable", "warn") end
            end)
            local copySource = button(row, "SOURCE / LICENSE", UDim2.new(0, 124, 0, 24),
                UDim2.new(0, 214, 1, -31), C.panel, 8)
            copySource.Activated:Connect(function()
                local licenseVersion = tostring(item.license_version or "")
                local payload = "Title: " .. title .. "\nCreator: " .. creator
                    .. "\nLicense: " .. license .. (licenseVersion ~= "" and (" " .. licenseVersion) or "")
                    .. "\nSource: " .. sourceUrl
                copyText(payload, "Attribution copied")
            end)
            ovResultCards[#ovResultCards + 1] = row
        end
        ovStatus.Text = tostring(#results) .. " result(s) • page " .. tostring(ovPage)
    end

    local function searchOpenverse(nextPage)
        if ovBusy then return end
        local query = trim(ovSearchBox.Text)
        if query == "" then toast("Enter an image search term", "warn"); return end
        if #query > 180 then toast("Search is too long", "warn"); return end
        if not nextPage or ovLastQuery ~= query then ovPage = 1 end
        ovLastQuery = query
        ovBusy = true
        ovSearchButton.Text = "..."
        ovStatus.Text = "Searching Openverse..."
        task.spawn(function()
            local colorFilter=trim(ovColorFilter.Text)
            S.openverseColorFilter=colorFilter
            local finalQuery=query .. (colorFilter~="" and (" "..colorFilter) or "")
            local url = "https://api.openverse.org/v1/images/?q=" .. NX.urlEncode(finalQuery)
                .. "&page=" .. tostring(ovPage) .. "&page_size=12"
            if ovFilter == "commercial" then
                url = url .. "&license_type=commercial"
            elseif ovFilter == "modification" then
                url = url .. "&license_type=modification"
            end
            local okSearch, body = NX.openverseGet(url)
            if not alive then return end
            if not okSearch then
                ovStatus.Text = "Openverse request failed: " .. short(body, 90)
                addLog("warn", "Openverse search failed: " .. tostring(body))
                toast("Openverse search failed", "error")
            else
                local decoded, data = pcall(function() return HttpService:JSONDecode(body) end)
                if not decoded or type(data) ~= "table" then
                    ovStatus.Text = "Openverse returned invalid JSON"
                    toast("Invalid Openverse response", "error")
                else
                    renderOpenverseResults(data.results)
                    if data.result_count then
                        ovStatus.Text = tostring(#(data.results or {})) .. " shown • " .. tostring(data.result_count) .. " matches • page " .. tostring(ovPage)
                    end
                end
            end
            ovBusy = false
            ovSearchButton.Text = "SEARCH"
        end)
    end
    ovSearchButton.Activated:Connect(function() searchOpenverse(false) end)
    ovSearchBox.FocusLost:Connect(function(enterPressed)
        if enterPressed then searchOpenverse(false) end
    end)

    local ovNext = button(NX.openverseS, "NEXT RESULTS", UDim2.new(1, 0, 0, 34), nil, C.panel, 10)
    ovNext.LayoutOrder = NX.nextOrder()
    ovNext.Activated:Connect(function()
        if ovLastQuery == "" then toast("Search for images first", "warn"); return end
        ovPage += 1
        searchOpenverse(true)
    end)
end


-- Stage 11: Openverse audio search. Openverse supplies discovery/metadata; playback
-- is not forced because Roblox audio permissions and executor APIs vary by place.
do
    local audioCard=card(NX.openverseS,"OPENVERSE AUDIO SEARCH","Search openly licensed audio, inspect attribution and copy the source link. Color filters apply to image queries; audio uses category/type keywords.",142)
    local audioQuery=make("TextBox",{Position=UDim2.new(0,12,0,48),Size=UDim2.new(1,-112,0,32),BackgroundColor3=C.panel,Text="",PlaceholderText="Search audio / ambience / music",TextColor3=C.text,PlaceholderColor3=C.muted,Font=Enum.Font.Gotham,TextSize=11,ClearTextOnFocus=false,BorderSizePixel=0},audioCard); round(audioQuery,8)
    local audioSearch=button(audioCard,"SEARCH",UDim2.new(0,88,0,32),UDim2.new(1,-100,0,48),C.accent,10)
    local audioStatus=make("TextLabel",{Position=UDim2.new(0,12,0,86),Size=UDim2.new(1,-24,0,20),BackgroundTransparency=1,Text="Ready • Openverse audio",TextColor3=C.muted,Font=Enum.Font.Gotham,TextSize=10,TextXAlignment=Enum.TextXAlignment.Left},audioCard)
    local audioResults=make("Frame",{Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1,LayoutOrder=NX.nextOrder()},NX.openverseS); list(audioResults,6)
    local audioBusy=false
    local function audioCopy(value,message)
        local copied=false
        if type(setclipboard)=="function" then copied=pcall(setclipboard,tostring(value or "")) end
        if not copied and type(toclipboard)=="function" then copied=pcall(toclipboard,tostring(value or "")) end
        toast(copied and (message or "Copied") or "Clipboard API unavailable",copied and "ok" or "warn")
    end
    audioSearch.Activated:Connect(function()
        local q=trim(audioQuery.Text); if q=="" then toast("Enter an audio search term","warn"); return end
        if audioBusy then return end; audioBusy=true; audioStatus.Text="Searching Openverse audio..."
        task.spawn(function()
            local ok,body=NX.openverseGet("https://api.openverse.org/v1/audio/?q="..NX.urlEncode(q).."&page=1&page_size=10")
            if not alive then return end
            for _,child in ipairs(audioResults:GetChildren()) do if child:IsA("Frame") then child:Destroy() end end
            if not ok then audioStatus.Text="Audio search failed: "..short(body,80); audioBusy=false; return end
            local decoded,data=pcall(function() return HttpService:JSONDecode(body) end)
            if not decoded or type(data)~="table" or type(data.results)~="table" then audioStatus.Text="Invalid audio response"; audioBusy=false; return end
            for i,item in ipairs(data.results) do
                if i>10 then break end
                local title=tostring(item.title or "Untitled audio"); local creator=tostring(item.creator or "Unknown creator")
                local url=tostring(item.url or item.foreign_landing_url or ""); local source=tostring(item.foreign_landing_url or "")
                local row=make("Frame",{Size=UDim2.new(1,0,0,72),BackgroundColor3=C.tile,BorderSizePixel=0,LayoutOrder=i},audioResults); round(row,10); accentStroke(row,.85,1)
                make("TextLabel",{Position=UDim2.new(0,10,0,8),Size=UDim2.new(1,-20,0,22),BackgroundTransparency=1,Text=short(title,60),TextColor3=C.text,Font=Enum.Font.GothamBold,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left},row)
                make("TextLabel",{Position=UDim2.new(0,10,0,31),Size=UDim2.new(1,-20,0,16),BackgroundTransparency=1,Text=short(creator.." • "..tostring(item.license or "license info unavailable"),72),TextColor3=C.muted,Font=Enum.Font.Gotham,TextSize=9,TextXAlignment=Enum.TextXAlignment.Left},row)
                local copy=button(row,"COPY AUDIO URL",UDim2.new(0,112,0,22),UDim2.new(0,10,1,-27),C.panel,8)
                copy.Activated:Connect(function() if url~="" then audioCopy(url,"Audio URL copied") else toast("Audio URL unavailable","warn") end end)
                local attribution=button(row,"ATTRIBUTION",UDim2.new(0,100,0,22),UDim2.new(0,128,1,-27),C.panel,8)
                attribution.Activated:Connect(function() audioCopy("Title: "..title.."\nCreator: "..creator.."\nLicense: "..tostring(item.license or "unknown").."\nSource: "..source,"Audio attribution copied") end)
            end
            audioStatus.Text=tostring(#data.results).." audio results • attribution available"; audioBusy=false
        end)
    end)
end


-- STAGE 9: LOCAL CONFIG VAULT (device-local presets; no cloud/server)
do
    local CONFIG_FILE = "NEXUS_X_NOVA_configs.json"
    local configName = make("TextBox", {Position=UDim2.new(0,12,0,52), Size=UDim2.new(.5,-18,0,30), BackgroundColor3=C.panel, Text="", PlaceholderText="Config name", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=10, ClearTextOnFocus=false, BorderSizePixel=0}, novaStudioS)
    round(configName,7)
    local configPassword = make("TextBox", {Position=UDim2.new(.5,6,0,52), Size=UDim2.new(.5,-18,0,30), BackgroundColor3=C.panel, Text="", PlaceholderText="Config password", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=10, ClearTextOnFocus=false, TextTransparency=0, BorderSizePixel=0}, novaStudioS)
    round(configPassword,7)
    local configCard = card(novaStudioS,"LOCAL CONFIG VAULT","Save, password-lock and switch UI presets on this device. No Render or account server.",190)
    configName.Parent=configCard; configPassword.Parent=configCard
    configName.Position=UDim2.new(0,12,0,52); configPassword.Position=UDim2.new(.5,6,0,52)
    local configStatus=make("TextLabel",{Position=UDim2.new(0,12,0,88),Size=UDim2.new(1,-24,0,22),BackgroundTransparency=1,Text="Configs are stored in executor files",TextColor3=C.muted,Font=Enum.Font.Gotham,TextSize=9,TextXAlignment=Enum.TextXAlignment.Left},configCard)
    local configButtons={}
    local function readConfigs()
        if not NX.canFS then return {} end
        local ok,data=pcall(function() if not isfile(CONFIG_FILE) then return {} end; return HttpService:JSONDecode(readfile(CONFIG_FILE)) end)
        return ok and type(data)=="table" and data or {}
    end
    local function writeConfigs(data)
        if not NX.canFS then return false end
        local ok,encoded=pcall(function() return HttpService:JSONEncode(data) end)
        if not ok then return false end
        local wrote=pcall(function() writefile(CONFIG_FILE,encoded) end)
        if not wrote then return false end
        local verify,saved=pcall(function() return readfile(CONFIG_FILE) end)
        return verify and saved==encoded
    end
    -- Lightweight local password gate only. It is not encryption: anyone with file access can inspect or replace the data.
    local function passwordTag(value)
        local h=2166136261
        value=tostring(value or "")
        for i=1,#value do h=(h*16777619+string.byte(value,i))%4294967296 end
        return string.format("%08x",h)
    end
    local function configSnapshot()
        local ok,data=pcall(function() return HttpService:JSONDecode(HttpService:JSONEncode(S)) end)
        return ok and type(data)=="table" and data or nil
    end
    local function vaultButton(label,x,callback)
        local b=button(configCard,label,UDim2.new(.32,-4,0,30),UDim2.new(x,0,0,120),C.panel,9)
        b.Activated:Connect(callback); return b
    end
    vaultButton("SAVE / UPDATE",0,function()
        local name=configName.Text:gsub("^%s+",""):gsub("%s+$","")
        local pass=configPassword.Text
        if #name<2 or #name>28 then toast("Config name must be 2–28 characters","warn"); return end
        if #pass<4 or #pass>64 then toast("Set a 4–64 character local password","warn"); return end
        local snapshot=configSnapshot(); if not snapshot then toast("Could not capture settings","error"); return end
        local data=readConfigs(); data[name]={passwordTag=passwordTag(pass),savedAt=os.time(),settings=snapshot}
        if writeConfigs(data) then configStatus.Text="Saved: "..name; toast("Local config saved","ok") else toast("Could not write config file","error") end
    end)
    vaultButton("LOAD CONFIG",.34,function()
        local name=configName.Text:gsub("^%s+",""):gsub("%s+$","")
        local pass=configPassword.Text
        local data=readConfigs(); local entry=data[name]
        if type(entry)~="table" or type(entry.settings)~="table" then toast("Config not found","warn"); return end
        if passwordTag(pass)~=entry.passwordTag then toast("Wrong config password","error"); return end
        for k,v in pairs(entry.settings) do S[k]=v end
        if not NX.saveSettings() then toast("Loaded in session, but settings file save failed","warn") else toast("Config loaded. Reopen UI to fully refresh all panels.","ok") end
        configStatus.Text="Loaded: "..name
    end)
    vaultButton("DELETE CONFIG",.68,function()
        local name=configName.Text:gsub("^%s+",""):gsub("%s+$","")
        local pass=configPassword.Text
        local data=readConfigs(); local entry=data[name]
        if type(entry)~="table" or passwordTag(pass)~=entry.passwordTag then toast("Config missing or password incorrect","error"); return end
        data[name]=nil
        if writeConfigs(data) then configStatus.Text="Deleted: "..name; toast("Config deleted","ok") else toast("Delete failed","error") end
    end)
    configStatus.Text="Local only • Password is a gate, not file encryption • Export backups manually"
end

-- Creative Studio expansion: RGB/HEX, three-stop gradient, opacity, blur, radius,
-- outline weight, typography, UI scale, theme history, randomize and JSON transfer.
do
    local function parseHex(value)
        local h=tostring(value or ""):gsub("#","")
        if #h~=6 or not h:match("^%x%x%x%x%x%x$") then return nil end
        return Color3.fromRGB(tonumber(h:sub(1,2),16),tonumber(h:sub(3,4),16),tonumber(h:sub(5,6),16))
    end
    local function rgbHex(color) return "#" .. color:ToHex():upper() end
    local studioCard = card(novaStudioS,"RGB / HEX COLOR LAB","Three editable gradient stops with live preview and direct RGB accent entry.",204)
    local hexFields={}
    local gradientDefaults={C.panel,C.accent,C.bg}
    for i, initial in ipairs(gradientDefaults) do
        local savedColor=type(S.customGradient)=="table" and parseHex(S.customGradient[i]) or nil
        local box=make("TextBox",{Position=UDim2.new((i-1)/3,12,0,52),
            Size=UDim2.new(1/3,-16,0,32),BackgroundColor3=C.panel,Text=rgbHex(savedColor or initial),
            PlaceholderText="#RRGGBB",TextColor3=C.text,Font=Enum.Font.Code,TextSize=11,ClearTextOnFocus=false,BorderSizePixel=0},studioCard)
        round(box,7); pad(box,6,6,0,0); hexFields[i]=box
    end
    local preview=make("Frame",{Position=UDim2.new(0,12,0,92),Size=UDim2.new(1,-24,0,28),BackgroundColor3=C.panel,BorderSizePixel=0},studioCard)
    round(preview,7)
    local previewGradient=Instance.new("UIGradient")
    previewGradient.Parent=preview
    local function updateGradient()
        local a,b,c=parseHex(hexFields[1].Text),parseHex(hexFields[2].Text),parseHex(hexFields[3].Text)
        if not a or not b or not c then toast("Use three valid #RRGGBB colors","warn"); return false end
        previewGradient.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,a),ColorSequenceKeypoint.new(.5,b),ColorSequenceKeypoint.new(1,c)})
        mainGradient.Color=previewGradient.Color
        S.customGradient={rgbHex(a),rgbHex(b),rgbHex(c)}
        S.customColor=rgbHex(b)
        NX.setCustomAccent(b)
        table.insert(S.themeHistory,1,{time=os.time(),colors={rgbHex(a),rgbHex(b),rgbHex(c)}})
        while #S.themeHistory>10 do table.remove(S.themeHistory) end
        if NX.refreshThemeHistory then NX.refreshThemeHistory() end
        saveSoon()
        return true
    end
    local rgbBox=make("TextBox",{Position=UDim2.new(0,12,0,128),Size=UDim2.new(1,-24,0,24),BackgroundColor3=C.panel,Text="",PlaceholderText="RGB accent e.g. 139, 92, 246",TextColor3=C.text,Font=Enum.Font.Code,TextSize=10,ClearTextOnFocus=false,BorderSizePixel=0},studioCard)
    round(rgbBox,6); pad(rgbBox,7,7,0,0)
    local applyGradient=button(studioCard,"APPLY GRADIENT",UDim2.new(0,126,0,28),UDim2.new(0,12,1,-34),C.accent,9)
    applyGradient.Activated:Connect(function() if updateGradient() then toast("Three-stop gradient applied","ok") end end)
    for _,field in ipairs(hexFields) do
        field:GetPropertyChangedSignal("Text"):Connect(function()
            local a,b,c=parseHex(hexFields[1].Text),parseHex(hexFields[2].Text),parseHex(hexFields[3].Text)
            if a and b and c then
                previewGradient.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,a),ColorSequenceKeypoint.new(.5,b),ColorSequenceKeypoint.new(1,c)})
            end
        end)
    end
    rgbBox.FocusLost:Connect(function()
        local r,g,b=rgbBox.Text:match("^%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)%s*$")
        r,g,b=tonumber(r),tonumber(g),tonumber(b)
        if not r or not g or not b then toast("Enter RGB as 139, 92, 246","warn"); return end
        local color=Color3.fromRGB(math.clamp(r,0,255),math.clamp(g,0,255),math.clamp(b,0,255))
        NX.setCustomAccent(color); S.customColor=rgbHex(color)
        hexFields[2].Text=rgbHex(color)
        saveSoon(); toast("RGB accent applied","ok")
    end)

    local detailCard=card(novaStudioS,"LIVE COMPONENT CONTROLS","Opacity, blur, corner radius, outlines, typography and scale are applied to the existing UI.",202)
    local alphaBox=make("TextBox",{Position=UDim2.new(0,12,0,48),Size=UDim2.new(.28,-8,0,30),BackgroundColor3=C.panel,Text=tostring(S.uiTransparency),PlaceholderText="Opacity 0–0.45",TextColor3=C.text,Font=Enum.Font.Code,TextSize=10,ClearTextOnFocus=false,BorderSizePixel=0},detailCard)
    local blurBox=make("TextBox",{Position=UDim2.new(.36,0,0,48),Size=UDim2.new(.28,-8,0,30),BackgroundColor3=C.panel,Text=tostring(S.blur),PlaceholderText="Blur 0–24",TextColor3=C.text,Font=Enum.Font.Code,TextSize=10,ClearTextOnFocus=false,BorderSizePixel=0},detailCard)
    local scaleBox=make("TextBox",{Position=UDim2.new(.68,0,0,48),Size=UDim2.new(.32,-12,0,30),BackgroundColor3=C.panel,Text=tostring(S.uiScale),PlaceholderText="Scale .75–1.15",TextColor3=C.text,Font=Enum.Font.Code,TextSize=10,ClearTextOnFocus=false,BorderSizePixel=0},detailCard)
    for _,box in ipairs({alphaBox,blurBox,scaleBox}) do round(box,7); pad(box,6,6,0,0) end
    local radiusBox=make("TextBox",{Position=UDim2.new(0,12,0,88),Size=UDim2.new(.28,-8,0,30),BackgroundColor3=C.panel,Text=tostring(S.cornerRadius),PlaceholderText="Radius 4–24",TextColor3=C.text,Font=Enum.Font.Code,TextSize=10,ClearTextOnFocus=false,BorderSizePixel=0},detailCard)
    local borderBox=make("TextBox",{Position=UDim2.new(.36,0,0,88),Size=UDim2.new(.28,-8,0,30),BackgroundColor3=C.panel,Text=tostring(S.borderThickness),PlaceholderText="Stroke 0–3",TextColor3=C.text,Font=Enum.Font.Code,TextSize=10,ClearTextOnFocus=false,BorderSizePixel=0},detailCard)
    local fontBox=make("TextBox",{Position=UDim2.new(.68,0,0,88),Size=UDim2.new(.32,-12,0,30),BackgroundColor3=C.panel,Text=S.font,PlaceholderText="Gotham / Code",TextColor3=C.text,Font=Enum.Font.Code,TextSize=10,ClearTextOnFocus=false,BorderSizePixel=0},detailCard)
    for _,box in ipairs({radiusBox,borderBox,fontBox}) do round(box,7); pad(box,6,6,0,0) end
    local applyDetail=button(detailCard,"APPLY COMPONENT SETTINGS",UDim2.new(1,-24,0,30),UDim2.new(0,12,1,-38),C.accent,9)
    local blurEffect
    local function applyDetailSettings()
        local alpha=tonumber(alphaBox.Text); local blur=tonumber(blurBox.Text); local scale=tonumber(scaleBox.Text)
        local radius=tonumber(radiusBox.Text); local border=tonumber(borderBox.Text)
        if not alpha or not blur or not scale or not radius or not border then toast("Enter numeric visual settings","warn"); return end
        S.uiTransparency=math.clamp(alpha,0,.45); S.blur=math.clamp(blur,0,24)
        S.uiScale=math.clamp(scale,.75,1.15); S.cornerRadius=math.clamp(radius,4,24)
        S.borderThickness=math.clamp(border,0,3)
        winScale.Scale=S.uiScale
        for _,obj in ipairs(gui:GetDescendants()) do
            if obj:IsA("UICorner") then obj.CornerRadius=UDim.new(0,S.cornerRadius) end
            if obj:IsA("UIStroke") then obj.Thickness=S.borderThickness end
            if obj:IsA("Frame") or obj:IsA("TextButton") or obj:IsA("TextBox") then
                local base=obj:GetAttribute("NexusBaseTransparency")
                if base==nil then base=obj.BackgroundTransparency; obj:SetAttribute("NexusBaseTransparency",base) end
                obj.BackgroundTransparency=math.clamp(base+S.uiTransparency,0,1)
            end
        end
        if S.blur>0 then
            if not blurEffect then blurEffect=Instance.new("BlurEffect"); blurEffect.Name="NEXUS_NOVA_UIBlur"; blurEffect.Parent=game:GetService("Lighting") end
            blurEffect.Size=S.blur
        elseif blurEffect then blurEffect:Destroy(); blurEffect=nil end
        local fontName=trim(fontBox.Text)
        local ok,font=pcall(function() return Enum.Font[fontName] end)
        if ok and font then
            S.font=fontName
            for _,obj in ipairs(gui:GetDescendants()) do
                if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
                    if obj.Font~=Enum.Font.Code then obj.Font=font end
                end
            end
        else
            toast("Unknown Enum.Font name; font unchanged","warn")
        end
        saveSoon(); toast("Visual settings applied","ok")
    end
    applyDetail.Activated:Connect(applyDetailSettings)

    local themeTransfer=card(novaStudioS,"THEME PRESETS & HISTORY","Generate a random palette, save named presets, export/import JSON or restore defaults.",200)
    local presetName=make("TextBox",{Position=UDim2.new(0,12,0,44),Size=UDim2.new(1,-24,0,28),BackgroundColor3=C.panel,Text="",PlaceholderText="Preset name",TextColor3=C.text,Font=Enum.Font.Gotham,TextSize=10,ClearTextOnFocus=false,BorderSizePixel=0},themeTransfer)
    round(presetName,7); pad(presetName,8,8,0,0)
    local function setThemeStops(colors)
        for i,col in ipairs(colors) do hexFields[i].Text=rgbHex(col) end
        updateGradient()
    end
    local importBox=make("TextBox",{Position=UDim2.new(0,12,0,78),Size=UDim2.new(1,-24,0,24),BackgroundColor3=C.panel,Text="",PlaceholderText="Paste exported theme JSON here",TextColor3=C.text,Font=Enum.Font.Code,TextSize=9,ClearTextOnFocus=false,BorderSizePixel=0},themeTransfer)
    round(importBox,6); pad(importBox,7,7,0,0)
    local themeHistoryLabel=make("TextLabel",{Position=UDim2.new(0,12,0,106),Size=UDim2.new(1,-24,0,18),BackgroundTransparency=1,Text="",TextColor3=C.muted,Font=Enum.Font.Gotham,TextSize=9,TextXAlignment=Enum.TextXAlignment.Left},themeTransfer)
    NX.refreshThemeHistory=function()
        local labels={}
        for i=1,math.min(3,#S.themeHistory) do
            local item=S.themeHistory[i]
            if type(item)=="table" then labels[#labels+1]=tostring(item.name or (type(item.colors)=="table" and table.concat(item.colors,"/") or "Custom")) end
        end
        themeHistoryLabel.Text="Recent: "..(#labels>0 and table.concat(labels," • ") or "none")
    end
    NX.refreshThemeHistory()
    local randomBtn=button(themeTransfer,"RANDOM",UDim2.new(0,70,0,28),UDim2.new(0,12,1,-34),C.panel,9)
    local saveBtn=button(themeTransfer,"SAVE",UDim2.new(0,54,0,28),UDim2.new(0,90,1,-34),C.panel,9)
    local exportBtn=button(themeTransfer,"EXPORT",UDim2.new(0,62,0,28),UDim2.new(0,152,1,-34),C.panel,9)
    local importThemeBtn=button(themeTransfer,"IMPORT",UDim2.new(0,62,0,28),UDim2.new(0,222,1,-34),C.panel,9)
    local loadPresetBtn=button(themeTransfer,"LOAD",UDim2.new(0,50,0,28),UDim2.new(0,292,1,-34),C.panel,9)
    local resetBtn=button(themeTransfer,"RESET",UDim2.new(0,48,0,28),UDim2.new(1,-60,1,-34),C.panel,9)
    randomBtn.Activated:Connect(function()
        local function rc() return Color3.fromRGB(math.random(35,230),math.random(35,230),math.random(35,230)) end
        setThemeStops({rc(),rc(),rc()})
        table.insert(S.themeHistory,1,{time=os.time(),colors={hexFields[1].Text,hexFields[2].Text,hexFields[3].Text}})
        while #S.themeHistory>10 do table.remove(S.themeHistory) end
        if NX.refreshThemeHistory then NX.refreshThemeHistory() end
        saveSoon(); toast("Random theme generated","ok")
    end)
    saveBtn.Activated:Connect(function()
        if not updateGradient() then return end
        local name=trim(presetName.Text)
        if name=="" then toast("Enter a preset name","warn"); return end
        S.customThemes[name]={hexFields[1].Text,hexFields[2].Text,hexFields[3].Text}
        saveSoon(); toast("Preset saved: "..name,"ok")
    end)
    exportBtn.Activated:Connect(function()
        if not updateGradient() then return end
        local payload={name=trim(presetName.Text),colors={hexFields[1].Text,hexFields[2].Text,hexFields[3].Text},accent=S.customColor}
        local ok,json=pcall(function() return HttpService:JSONEncode(payload) end)
        if not ok then toast("Theme export failed","error"); return end
        importBox.Text=json
        local copied=false
        if type(setclipboard)=="function" then copied=pcall(setclipboard,json) elseif type(toclipboard)=="function" then copied=pcall(toclipboard,json) end
        toast(copied and "Theme JSON copied" or "Theme JSON export unavailable (clipboard API missing)",copied and "ok" or "warn")
    end)
    loadPresetBtn.Activated:Connect(function()
        local preset=S.customThemes[trim(presetName.Text)]
        if type(preset)~="table" then toast("Saved preset not found","warn"); return end
        local colors={}
        for i=1,3 do colors[i]=parseHex(preset[i]) end
        if not colors[1] or not colors[2] or not colors[3] then toast("Saved preset is invalid","error"); return end
        setThemeStops(colors); toast("Preset loaded","ok")
    end)
    importThemeBtn.Activated:Connect(function()
        local ok,payload=pcall(function() return HttpService:JSONDecode(importBox.Text) end)
        if not ok or type(payload)~="table" or type(payload.colors)~="table" then toast("Invalid theme JSON","error"); return end
        local colors={}
        for i=1,3 do colors[i]=payload.colors[i] and parseHex(payload.colors[i]) end
        if not colors[1] or not colors[2] or not colors[3] then toast("Theme JSON needs three valid HEX colors","error"); return end
        setThemeStops(colors)
        if type(payload.name)=="string" then presetName.Text=payload.name end
        toast("Theme imported","ok")
    end)
    resetBtn.Activated:Connect(function()
        S.uiTransparency=0; S.blur=0; S.uiScale=1; S.cornerRadius=13; S.borderThickness=1; S.font="Gotham"
        alphaBox.Text="0"; blurBox.Text="0"; scaleBox.Text="1"; radiusBox.Text="13"; borderBox.Text="1"; fontBox.Text="Gotham"
        if blurEffect then blurEffect:Destroy(); blurEffect=nil end
        winScale.Scale=1
        for _,obj in ipairs(gui:GetDescendants()) do
            if obj:IsA("UICorner") then obj.CornerRadius=UDim.new(0,13) end
            if obj:IsA("UIStroke") then obj.Thickness=1 end
            local base=obj:GetAttribute("NexusBaseTransparency")
            if base~=nil then obj.BackgroundTransparency=base end
        end
        NX.setTheme(11); setThemeStops({C.panel,C.accent,C.bg})
        saveSoon(); toast("Visual defaults restored","ok")
    end)

    -- Nova Studio start screen: clear three-step workflow, with Simple/Advanced views.
    local studioHome = card(novaStudioS, "NOVA STUDIO", "Choose a step. Existing Creator tools remain available below.", 190, 180)
    studioHome.LayoutOrder = -100
    local studioMode = "Simple"
    local studioModeBtn = button(studioHome, "SIMPLE  •  ADVANCED", UDim2.new(0, 150, 0, 28), UDim2.new(1, -162, 0, 8), C.panel, 9)
    local studioStep1 = button(studioHome, "1  •  STYLE", UDim2.new(1, -24, 0, 32), UDim2.new(0, 12, 0, 48), C.panel, 10)
    local studioStep2 = button(studioHome, "2  •  COLORS & BACKGROUND", UDim2.new(1, -24, 0, 32), UDim2.new(0, 12, 0, 86), C.panel, 10)
    local studioStep3 = button(studioHome, "3  •  ADVANCED CONTROLS", UDim2.new(1, -24, 0, 32), UDim2.new(0, 12, 0, 124), C.panel, 10)
    local studioReset = button(studioHome, "RESET", UDim2.new(0, 76, 0, 26), UDim2.new(0, 12, 1, -32), C.error, 9)
    local studioBack = button(studioHome, "BACK TO TOP", UDim2.new(0, 104, 0, 26), UDim2.new(1, -116, 1, -32), C.panel, 9)
    local function studioScrollTo(target)
        if target and target.Parent then
            local y = target.AbsolutePosition.Y - novaStudioS.AbsolutePosition.Y + novaStudioS.CanvasPosition.Y
            novaStudioS.CanvasPosition = Vector2.new(0, math.max(0, y - 6))
        end
    end
    studioStep1.Activated:Connect(function() studioScrollTo(NX.themeCardNova) end)
    studioStep2.Activated:Connect(function() studioScrollTo(NX.colorCard) end)
    studioStep3.Activated:Connect(function()
        studioMode = "Advanced"
        studioCard.Visible = true; detailCard.Visible = true; themeTransfer.Visible = true
        studioScrollTo(studioCard)
    end)
    studioModeBtn.Activated:Connect(function()
        studioMode = studioMode == "Simple" and "Advanced" or "Simple"
        studioCard.Visible = studioMode == "Advanced"
        detailCard.Visible = studioMode == "Advanced"
        themeTransfer.Visible = studioMode == "Advanced"
        studioStep3.Visible = studioMode == "Advanced"
        studioModeBtn.Text = studioMode == "Simple" and "SIMPLE  •  ADVANCED" or "ADVANCED  •  SIMPLE"
        toast(studioMode .. " Studio view", "info")
    end)
    studioReset.Activated:Connect(function()
        S.uiTransparency=0; S.blur=0; S.uiScale=1; S.cornerRadius=13; S.borderThickness=1; S.font="Gotham"
        S.backgroundAsset=""
        if blurEffect then blurEffect:Destroy(); blurEffect=nil end
        local image=main:FindFirstChild("NOVAUserBackground"); if image then image:Destroy() end
        mainGradient.Transparency=NumberSequence.new(0)
        winScale.Scale=1
        for _,obj in ipairs(gui:GetDescendants()) do
            if obj:IsA("UICorner") then obj.CornerRadius=UDim.new(0,13) end
            if obj:IsA("UIStroke") then obj.Thickness=1 end
            local base=obj:GetAttribute("NexusBaseTransparency")
            if base~=nil then obj.BackgroundTransparency=base end
        end
        alphaBox.Text="0"; blurBox.Text="0"; scaleBox.Text="1"; radiusBox.Text="13"; borderBox.Text="1"; fontBox.Text="Gotham"; if NX.bgBox then NX.bgBox.Text="" end
        NX.applyNovaTheme("Golden")
        setThemeStops({C.panel,C.accent,C.bg})
        saveSoon(); toast("Nova Studio reset", "ok")
    end)
    studioBack.Activated:Connect(function() novaStudioS.CanvasPosition=Vector2.new(0,0) end)
    studioModeBtn.Text = "SIMPLE  •  ADVANCED"
    studioCard.Visible=false; detailCard.Visible=false; themeTransfer.Visible=false; studioStep3.Visible=false
end

-- Collections are personal URL entries stored in the normal settings file.
NX.collectionRows = {}
NX.refreshDiscoveries = nil
NX.refreshCollectionActivity = nil
NX.renameBox, NX.categoryEdit, NX.tagsEdit = nil, nil, nil
local sourceEditorBox, sourceEditorStatus, notesBox
local selectedCollectionIndex
function NX.refreshCollections()
    for _, row in ipairs(NX.collectionRows) do if row and row.Parent then NX.forgetCard(row); row:Destroy() end end
    table.clear(NX.collectionRows)
    local selectedItem = selectedCollectionIndex and S.collections[selectedCollectionIndex] or nil
    local query = string.lower(trim(S.collectionQuery or ""))
    if S.collectionSort == "Name" then
        table.sort(S.collections,function(a,b)
            local an=type(a)=="table" and tostring(a.name or "") or ""
            local bn=type(b)=="table" and tostring(b.name or "") or ""
            return an:lower()<bn:lower()
        end)
    elseif S.collectionSort == "Favorites" then
        table.sort(S.collections,function(a,b)
            local af=type(a)=="table" and a.favorite==true
            local bf=type(b)=="table" and b.favorite==true
            return af and not bf
        end)
    else
        table.sort(S.collections,function(a,b)
            local at=type(a)=="table" and tonumber(a.createdAt) or 0
            local bt=type(b)=="table" and tonumber(b.createdAt) or 0
            return (at or 0)>(bt or 0)
        end)
    end
    if selectedItem then
        selectedCollectionIndex = nil
        for i,item in ipairs(S.collections) do if item==selectedItem then selectedCollectionIndex=i; break end end
    end
    for i, item in ipairs(S.collections) do
        local itemIndex = i
        if type(item) == "table" and type(item.name) == "string" and type(item.url) == "string" then
            local entryItem = item
            local tagsText=""
            if type(entryItem.tags)=="table" then for _,tag in ipairs(entryItem.tags) do tagsText ..= tostring(tag) .. " " end end
            local hay = string.lower(item.name .. " " .. item.url .. " " .. tostring(item.category or "") .. " " .. tostring(item.note or "") .. " " .. tagsText)
            local matches = query == "" or hay:find(query,1,true) ~= nil
            if matches then
            local suffix = tostring(item.category or "Uncategorized") .. " • " .. (item.note or item.url)
            local f = card(NX.collectionsS, item.name, suffix, 76, 158)
            local run = button(f, "LOAD", UDim2.new(0, 52, 0, 30), UDim2.new(1, -224, .5, -15), C.accent, 9)
            local collectionFavKey="[Collection] "..item.url
            local isFavorite=item.favorite==true or S.favorites[collectionFavKey]==true
            local fav = button(f, isFavorite and "SAVED" or "FAV", UDim2.new(0, 44, 0, 30), UDim2.new(1, -176, .5, -15), C.panel, 8)
            local edit = button(f, "EDIT", UDim2.new(0, 48, 0, 30), UDim2.new(1, -128, .5, -15), C.panel, 9)
            local del = button(f, "DEL", UDim2.new(0, 48, 0, 30), UDim2.new(1, -72, .5, -15), C.panel, 9)
            fav.Activated:Connect(function()
                entryItem.favorite = not (entryItem.favorite==true or S.favorites["[Collection] "..entryItem.url]==true)
                S.favorites["[Collection] "..entryItem.url] = entryItem.favorite or nil
                entryItem.updatedAt = os.time()
                saveSoon(); NX.refreshCollections(); refreshLibrary()
            end)
            run.Activated:Connect(function() NX.runScript({name=entryItem.name, url=entryItem.url}) end)
            edit.Activated:Connect(function()
                selectedCollectionIndex = itemIndex
                if sourceEditorStatus then sourceEditorStatus.Text = "Loading source…" end
                sourceEditorBox.Text = tostring(entryItem.code or "")
                if type(entryItem.notes)=="string" and notesBox then notesBox.Text=entryItem.notes end
                if NX.renameBox then NX.renameBox.Text=entryItem.name or "" end
                if NX.categoryEdit then NX.categoryEdit.Text=entryItem.category or "" end
                if NX.tagsEdit then
                    local tagValues={}
                    if type(entryItem.tags)=="table" then for _,tag in ipairs(entryItem.tags) do tagValues[#tagValues+1]=tostring(tag) end end
                    NX.tagsEdit.Text=table.concat(tagValues,", ")
                end
                if entryItem.code and entryItem.code ~= "" then
                    sourceEditorStatus.Text = "Saved local copy • edit and save below"
                else
                    task.spawn(function()
                        local ok, body = NX.httpGet(entryItem.url)
                        if not alive or selectedCollectionIndex ~= itemIndex or S.collections[itemIndex] ~= entryItem then return end
                        if ok and type(body) == "string" then
                            local valid, validationError = NX.validateBody(body)
                            if not valid then
                                sourceEditorStatus.Text = "Source rejected: " .. short(validationError,90)
                                smartFixRecord(entryItem.name,validationError,"download")
                                return
                            end
                            if sourceEditorBox.Text == "" then
                                sourceEditorBox.Text = body
                                sourceEditorStatus.Text = "Source loaded from URL • review before editing"
                            else
                                sourceEditorStatus.Text = "Source fetched, but editor changed while loading • buffer preserved"
                            end
                        else
                            sourceEditorStatus.Text = "Could not fetch source: " .. short(body, 90)
                        end
                    end)
                end
                sourceEditorBox:CaptureFocus()
            end)
            del.Activated:Connect(function()
                table.insert(S.collectionHistory,1,{action="Deleted",name=entryItem.name,url=entryItem.url,time=os.time()})
                while #S.collectionHistory>30 do table.remove(S.collectionHistory) end
                table.insert(S.deletedCollections,1,{item=entryItem,deletedAt=os.time()})
                while #S.deletedCollections>50 do table.remove(S.deletedCollections) end
                table.remove(S.collections,itemIndex)
                if selectedCollectionIndex==itemIndex then selectedCollectionIndex=nil end
                saveSoon(); NX.refreshCollections(); refreshLibrary()
            end)
            NX.collectionRows[#NX.collectionRows+1] = f
            end
        end
    end
    if NX.refreshDiscoveries then NX.refreshDiscoveries() end
    if NX.refreshCollectionActivity then NX.refreshCollectionActivity() end
end
do
    addInfoCard(NX.collectionsS, "MY COLLECTIONS", "Save links you trust, organize your personal picks and load them through the existing Delta execution handoff.", 72)
    local nameBox = make("TextBox", {Size=UDim2.new(1,0,0,34), BackgroundColor3=C.panel, Text="", PlaceholderText="Script name", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=12, ClearTextOnFocus=false, BorderSizePixel=0, LayoutOrder=2}, NX.collectionsS); round(nameBox,8); pad(nameBox,10,8,0,0)
    local urlBox = make("TextBox", {Size=UDim2.new(1,0,0,34), BackgroundColor3=C.panel, Text="", PlaceholderText="Direct script URL (https://...)", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=12, ClearTextOnFocus=false, BorderSizePixel=0, LayoutOrder=3}, NX.collectionsS); round(urlBox,8); pad(urlBox,10,8,0,0)
    local noteBox = make("TextBox", {Size=UDim2.new(1,0,0,34), BackgroundColor3=C.panel, Text="", PlaceholderText="Optional note / game", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=12, ClearTextOnFocus=false, BorderSizePixel=0, LayoutOrder=4}, NX.collectionsS); round(noteBox,8); pad(noteBox,10,8,0,0)
    local categoryBox = make("TextBox", {Size=UDim2.new(1,0,0,32), BackgroundColor3=C.panel, Text="", PlaceholderText="Category (e.g. Utilities, UI, Tools)", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=11, ClearTextOnFocus=false, BorderSizePixel=0, LayoutOrder=5}, NX.collectionsS); round(categoryBox,8); pad(categoryBox,10,8,0,0)
    local tagsBox = make("TextBox", {Size=UDim2.new(1,0,0,32), BackgroundColor3=C.panel, Text="", PlaceholderText="Tags separated by commas", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=11, ClearTextOnFocus=false, BorderSizePixel=0, LayoutOrder=6}, NX.collectionsS); round(tagsBox,8); pad(tagsBox,10,8,0,0)
    local add = button(NX.collectionsS, "+ SAVE TO MY COLLECTION", UDim2.new(1,0,0,36), nil, C.accent, 11); add.LayoutOrder=7
    add.Activated:Connect(function()
        local nm, url = trim(nameBox.Text), trim(urlBox.Text)
        if nm == "" or not url:match("^https?://%S+$") then toast("Enter a name and a valid URL", "warn"); return end
        if #S.collections >= 500 then toast("Collection limit reached (500 entries)","warn"); return end
        local duplicate = false
        for _, saved in ipairs(S.collections) do
            if type(saved) == "table" and string.lower(tostring(saved.url or "")) == string.lower(url) then duplicate = true; break end
        end
        if duplicate then toast("This URL is already in Collections", "warn"); return end
        S.collections[#S.collections+1] = {name=nm, url=url, note=trim(noteBox.Text),
            category=(trim(categoryBox.Text)~="" and trim(categoryBox.Text) or "Uncategorized"),
            tags=(function() local out={} for tag in string.gmatch(tagsBox.Text,"[^,]+") do out[#out+1]=trim(tag) end return out end)(),
            favorite=false, versions={}, createdAt=os.time(), updatedAt=os.time()}
        table.insert(S.collectionHistory,1,{action="Added",name=nm,url=url,time=os.time()})
        while #S.collectionHistory>30 do table.remove(S.collectionHistory) end
        nameBox.Text=""; urlBox.Text=""; noteBox.Text=""; categoryBox.Text=""; tagsBox.Text=""
        saveSoon(); NX.refreshCollections(); refreshLibrary(); toast("Added to My Collections", "ok")
    end)
    local editorCard = card(NX.collectionsS, "SOURCE VIEWER / EDITOR", "Edit a local copy of an accessible source. Saving here does not alter the original website file.", 260)
    sourceEditorStatus = make("TextLabel", {BackgroundTransparency=1, Position=UDim2.new(0,12,0,38), Size=UDim2.new(1,-24,0,18), Text="Choose EDIT on a collection item.", TextColor3=C.muted, Font=Enum.Font.Gotham, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, editorCard)
    sourceEditorBox = make("TextBox", {Position=UDim2.new(0,12,0,58), Size=UDim2.new(1,-24,0,142), BackgroundColor3=C.panel, Text="", PlaceholderText="Source code appears here…", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Code, TextSize=11, ClearTextOnFocus=false, MultiLine=true, TextWrapped=false, TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top, BorderSizePixel=0}, editorCard)
    round(sourceEditorBox,8); pad(sourceEditorBox,8,8,7,7)
    local saveSource = button(editorCard, "SAVE LOCAL COPY", UDim2.new(0,132,0,30), UDim2.new(0,12,1,-38), C.accent, 9)
    local copySource = button(editorCard, "COPY SOURCE", UDim2.new(0,112,0,30), UDim2.new(0,152,1,-38), C.panel, 9)
    saveSource.Activated:Connect(function()
        if not selectedCollectionIndex or not S.collections[selectedCollectionIndex] then toast("Select a collection item first", "warn"); return end
        local item = S.collections[selectedCollectionIndex]
        item.versions = type(item.versions) == "table" and item.versions or {}
        if type(item.code) == "string" and item.code ~= sourceEditorBox.Text then
            table.insert(item.versions, 1, {code=item.code, savedAt=os.time(), label="Automatic backup"})
            while #item.versions > 10 do table.remove(item.versions) end
        end
        item.code = sourceEditorBox.Text
        item.updatedAt = os.time()
        saveSoon(); sourceEditorStatus.Text = "Saved local edited copy • backup retained • original URL unchanged"; toast("Local source copy saved", "ok")
    end)
    copySource.Activated:Connect(function()
        local copied=false
        if type(setclipboard)=="function" then copied=pcall(setclipboard, sourceEditorBox.Text) elseif type(toclipboard)=="function" then copied=pcall(toclipboard, sourceEditorBox.Text) end
        toast(copied and "Source copied" or "Clipboard unavailable", copied and "ok" or "warn")
    end)
    NX.refreshCollections()
end


-- NOVA TOOLS: source inspection, notes, version snapshots, import/export and collection utilities.
do
    addInfoCard(NX.novaToolsS, "SCRIPT TOOLS", "Local-only tools. Source inspection never executes code; launching remains a separate explicit action.", 72)
    local queryBox = make("TextBox", {Size=UDim2.new(1,0,0,34), BackgroundColor3=C.panel, Text="", PlaceholderText="Filter collections by name, URL, category or tag", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=12, ClearTextOnFocus=false, BorderSizePixel=0, LayoutOrder=2}, NX.novaToolsS)
    round(queryBox,8); pad(queryBox,10,8,0,0)
    local filterRow = make("Frame",{Size=UDim2.new(1,0,0,24),BackgroundTransparency=1,LayoutOrder=3},NX.novaToolsS)
    local filterStatus = make("TextLabel", {Size=UDim2.new(1,-112,1,0), BackgroundTransparency=1, Text="Collection search • duplicate protection • favorites", TextColor3=C.muted, Font=Enum.Font.Gotham, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, filterRow)
    local sortButton = button(filterRow,"SORT: "..tostring(S.collectionSort or "Newest"),UDim2.new(0,104,1,0),UDim2.new(1,-104,0,0),C.panel,8)
    sortButton.Activated:Connect(function()
        S.collectionSort = S.collectionSort=="Newest" and "Name" or (S.collectionSort=="Name" and "Favorites" or "Newest")
        sortButton.Text="SORT: "..S.collectionSort
        NX.refreshCollections(); saveSoon()
    end)
    queryBox:GetPropertyChangedSignal("Text"):Connect(function()
        local q = string.lower(trim(queryBox.Text))
        local count = 0
        for _, item in ipairs(S.collections) do
            if type(item) == "table" then
                local tagsText=""
                if type(item.tags)=="table" then for _,tag in ipairs(item.tags) do tagsText ..= tostring(tag) .. " " end end
                local hay = string.lower(tostring(item.name or "").." "..tostring(item.url or "").." "..tostring(item.category or "").." "..tostring(item.note or "").." "..tagsText)
                local match = q == "" or hay:find(q,1,true) ~= nil
                if match then count += 1 end
                -- Collection cards live in Collections page; this query is reflected in the status.
            end
        end
        filterStatus.Text = "Matching collection entries: " .. count
        S.collectionQuery = queryBox.Text
        NX.refreshCollections()
        saveSoon()
    end)

    local managerCard=card(NX.novaToolsS,"COLLECTION METADATA","Select EDIT on a collection entry, then rename it or update its category and tags.",130)
    NX.renameBox=make("TextBox",{Position=UDim2.new(0,12,0,44),Size=UDim2.new(1,-24,0,26),BackgroundColor3=C.panel,Text="",PlaceholderText="New title",TextColor3=C.text,Font=Enum.Font.Gotham,TextSize=10,ClearTextOnFocus=false,BorderSizePixel=0},managerCard)
    round(NX.renameBox,6); pad(NX.renameBox,7,7,0,0)
    NX.categoryEdit=make("TextBox",{Position=UDim2.new(0,12,0,76),Size=UDim2.new(.48,-6,0,26),BackgroundColor3=C.panel,Text="",PlaceholderText="Category",TextColor3=C.text,Font=Enum.Font.Gotham,TextSize=10,ClearTextOnFocus=false,BorderSizePixel=0},managerCard)
    NX.tagsEdit=make("TextBox",{Position=UDim2.new(.52,0,0,76),Size=UDim2.new(.48,-12,0,26),BackgroundColor3=C.panel,Text="",PlaceholderText="Tags, comma separated",TextColor3=C.text,Font=Enum.Font.Gotham,TextSize=10,ClearTextOnFocus=false,BorderSizePixel=0},managerCard)
    round(NX.categoryEdit,6); round(NX.tagsEdit,6); pad(NX.categoryEdit,7,7,0,0); pad(NX.tagsEdit,7,7,0,0)
    local updateMeta=button(managerCard,"UPDATE ENTRY",UDim2.new(0,112,0,24),UDim2.new(1,-124,1,-30),C.accent,8)
    updateMeta.Activated:Connect(function()
        local item=selectedCollectionIndex and S.collections[selectedCollectionIndex]
        if not item then toast("Select an entry in Collections first","warn"); return end
        if trim(NX.renameBox.Text)~="" then item.name=trim(NX.renameBox.Text) end
        if trim(NX.categoryEdit.Text)~="" then item.category=trim(NX.categoryEdit.Text) end
        if trim(NX.tagsEdit.Text)~="" then
            item.tags={}
            for tag in string.gmatch(NX.tagsEdit.Text,"[^,]+") do item.tags[#item.tags+1]=trim(tag) end
        end
        item.updatedAt=os.time(); saveSoon(); NX.refreshCollections(); refreshLibrary()
        toast("Collection entry updated","ok")
    end)
    local notesCard = card(NX.novaToolsS, "SCRIPT NOTES", "Private notes stored with the selected collection entry.", 132)
    notesBox = make("TextBox", {Position=UDim2.new(0,12,0,48), Size=UDim2.new(1,-24,0,42), BackgroundColor3=C.panel, Text="", PlaceholderText="Select an entry in Collections, then write notes here…", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=11, ClearTextOnFocus=false, MultiLine=true, TextWrapped=true, TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top, BorderSizePixel=0}, notesCard)
    round(notesBox,8); pad(notesBox,8,8,6,6)
    local saveNotes = button(notesCard, "SAVE NOTES", UDim2.new(0,104,0,28), UDim2.new(1,-116,1,-34), C.accent, 9)
    saveNotes.Activated:Connect(function()
        local item = selectedCollectionIndex and S.collections[selectedCollectionIndex]
        if not item then toast("Choose EDIT on a collection entry first", "warn"); return end
        item.notes = notesBox.Text; item.updatedAt = os.time(); saveSoon()
        toast("Notes saved", "ok")
    end)

    local versionCard = card(NX.novaToolsS, "VERSION TRACKER", "Create a named snapshot of the current local editor buffer. Keep up to 10 snapshots per entry.", 116)
    local versionName = make("TextBox", {Position=UDim2.new(0,12,0,46), Size=UDim2.new(1,-132,0,30), BackgroundColor3=C.panel, Text="", PlaceholderText="Version label (e.g. before refactor)", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=10, ClearTextOnFocus=false, BorderSizePixel=0}, versionCard)
    round(versionName,7); pad(versionName,8,8,0,0)
    local saveVersion = button(versionCard, "SNAPSHOT", UDim2.new(0,104,0,30), UDim2.new(1,-116,0,46), C.accent, 9)
    saveVersion.Activated:Connect(function()
        local item = selectedCollectionIndex and S.collections[selectedCollectionIndex]
        if not item then toast("Select a collection entry first", "warn"); return end
        item.versions = type(item.versions)=="table" and item.versions or {}
        table.insert(item.versions,1,{code=sourceEditorBox.Text,label=trim(versionName.Text)~="" and trim(versionName.Text) or ("Snapshot "..os.date("%Y-%m-%d %H:%M")),savedAt=os.time()})
        while #item.versions > 10 do table.remove(item.versions) end
        saveSoon(); toast("Version snapshot saved", "ok")
    end)
    local compareText=make("TextLabel",{Position=UDim2.new(0,12,0,80),Size=UDim2.new(1,-24,0,18),BackgroundTransparency=1,Text="No comparison yet",TextColor3=C.muted,Font=Enum.Font.Gotham,TextSize=9,TextXAlignment=Enum.TextXAlignment.Left},versionCard)
    local compareVersion=button(versionCard,"COMPARE",UDim2.new(0,82,0,26),UDim2.new(1,-94,1,-33),C.panel,8)
    compareVersion.Activated:Connect(function()
        local item=selectedCollectionIndex and S.collections[selectedCollectionIndex]
        local snapshot=item and type(item.versions)=="table" and item.versions[1]
        if not snapshot or type(snapshot.code)~="string" then compareText.Text="No saved version"; return end
        local function splitLines(text)
            local lines={}
            for value in (text.."\n"):gmatch("(.-)\n") do lines[#lines+1]=value end
            return lines
        end
        local currentLines=splitLines(sourceEditorBox.Text)
        local oldLines=splitLines(snapshot.code)
        local maxLines=math.max(#currentLines,#oldLines)
        local changed=0
        for line=1,maxLines do
            if currentLines[line]~=oldLines[line] then changed+=1 end
        end
        compareText.Text="Changed lines: "..changed.." • current "..#currentLines.." / saved "..#oldLines
    end)
    local restoreVersion = button(versionCard, "RESTORE LATEST", UDim2.new(0,132,0,28), UDim2.new(0,12,1,-34), C.panel, 9)
    restoreVersion.Activated:Connect(function()
        local item = selectedCollectionIndex and S.collections[selectedCollectionIndex]
        local snapshot = item and type(item.versions)=="table" and item.versions[1]
        if not snapshot or type(snapshot.code)~="string" then toast("No saved versions", "warn"); return end
        sourceEditorBox.Text = snapshot.code
        sourceEditorStatus.Text = "Loaded local snapshot • " .. tostring(snapshot.label or "Version")
        toast("Snapshot loaded into editor; save to apply", "ok")
    end)

    local inspectCard = card(NX.novaToolsS, "SCRIPT INSPECTOR", "Inspect URL metadata, byte size and Luau compile status without running the source.", 126)
    local inspectStatus = make("TextLabel", {Position=UDim2.new(0,12,0,43), Size=UDim2.new(1,-24,0,42), BackgroundTransparency=1, Text="Select a collection entry, then inspect its source.", TextColor3=C.muted, Font=Enum.Font.Code, TextSize=10, TextWrapped=true, TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top}, inspectCard)
    local inspectBtn = button(inspectCard, "INSPECT SOURCE", UDim2.new(0,132,0,28), UDim2.new(0,12,1,-34), C.accent, 9)
    inspectBtn.Activated:Connect(function()
        local item = selectedCollectionIndex and S.collections[selectedCollectionIndex]
        if not item then toast("Select a collection entry first", "warn"); return end
        local inspectedItem=item
        local code = inspectedItem.code
        if type(code) ~= "string" or code == "" then
            inspectStatus.Text = "Fetching source…"
            local inspectedIndex=selectedCollectionIndex
            task.spawn(function()
                local ok, body = NX.httpGet(inspectedItem.url)
                if not alive or selectedCollectionIndex~=inspectedIndex or S.collections[inspectedIndex]~=inspectedItem then return end
                if not ok then
                    inspectStatus.Text = "Download error: " .. short(body,100)
                    smartFixRecord(inspectedItem.name, body, "download")
                    return
                end
                local valid,validationError=NX.validateBody(body)
                if not valid then
                    inspectStatus.Text="Source rejected: "..short(validationError,90)
                    smartFixRecord(inspectedItem.name,validationError,"download")
                    return
                end
                local compileText="Compile check unavailable"
                if type(loadstring)=="function" then
                    local compileOk,fn,compileErr=pcall(loadstring,body)
                    compileText=(compileOk and type(fn)=="function") and "Compile: OK" or ("Compile: ERROR • "..short(compileOk and compileErr or fn,60))
                end
                inspectStatus.Text = "Bytes: "..#body.." • Lines: "..(select(2,body:gsub("\n",""))+1).."\n"..compileText.."\nURL: "..short(inspectedItem.url,70)
            end)
            return
        end
        local compileText = "Compile check unavailable (loadstring missing)"
        if type(loadstring) == "function" then
            local ok, fn, err = pcall(loadstring, code)
            compileText = (ok and type(fn)=="function") and "Compile: OK" or ("Compile: ERROR • "..short(ok and err or fn,70))
        end
        inspectStatus.Text = "Bytes: " .. #code .. " • Lines: " .. select(2, code:gsub("\n",""))+1 .. "\n" .. compileText .. "\nSource: " .. short(inspectedItem.url,70)
    end)

    local transferCard = card(NX.novaToolsS, "COLLECTION BACKUP", "Export your personal collection as JSON or paste JSON to import. Imported entries are validated and deduplicated.", 164)
    local transferBox = make("TextBox", {Position=UDim2.new(0,12,0,44), Size=UDim2.new(1,-24,0,72), BackgroundColor3=C.panel, Text="", PlaceholderText="Export appears here • paste a JSON array here to import", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Code, TextSize=9, ClearTextOnFocus=false, MultiLine=true, TextWrapped=false, TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top, BorderSizePixel=0}, transferCard)
    round(transferBox,8); pad(transferBox,7,7,6,6)
    local exportBtn = button(transferCard, "EXPORT JSON", UDim2.new(0,104,0,28), UDim2.new(0,12,1,-34), C.accent, 9)
    local importBtn = button(transferCard, "IMPORT JSON", UDim2.new(0,104,0,28), UDim2.new(0,124,1,-34), C.panel, 9)
    exportBtn.Activated:Connect(function()
        local ok, encoded = pcall(function() return HttpService:JSONEncode(S.collections) end)
        if not ok then toast("Could not encode collection JSON", "error"); return end
        transferBox.Text = encoded
        local copied = false
        if type(setclipboard)=="function" then copied=pcall(setclipboard,encoded) elseif type(toclipboard)=="function" then copied=pcall(toclipboard,encoded) end
        toast(copied and "JSON exported and copied" or "JSON ready in the text field", copied and "ok" or "info")
    end)
    importBtn.Activated:Connect(function()
        local ok, decoded = pcall(function() return HttpService:JSONDecode(transferBox.Text) end)
        if not ok or type(decoded)~="table" then toast("Invalid JSON collection", "error"); return end
        local added, skipped = 0, 0
        for _, item in ipairs(decoded) do
            if #S.collections>=500 then
                skipped+=1
            elseif type(item)=="table" and type(item.name)=="string" and type(item.url)=="string" and item.url:match("^https://%S+$") then
                local duplicate = false
                for _, saved in ipairs(S.collections) do if type(saved)=="table" and string.lower(tostring(saved.url or ""))==string.lower(item.url) then duplicate=true; break end end
                if not duplicate then
                    item.category = tostring(item.category or "Imported")
                    item.tags = type(item.tags)=="table" and item.tags or {}
                    item.versions = type(item.versions)=="table" and item.versions or {}
                    table.insert(S.collections,item); added += 1
                else skipped += 1 end
            else
                skipped += 1
            end
        end
        saveSoon(); NX.refreshCollections(); refreshLibrary()
        toast("Imported "..added.." • skipped "..skipped, "ok")
    end)

    local discoveryCard = card(NX.novaToolsS, "NEW DISCOVERIES", "Recently added entries from your personal collection, newest first.", 74)
    local discoveryText = make("TextLabel", {Position=UDim2.new(0,12,0,34), Size=UDim2.new(1,-24,1,-38), BackgroundTransparency=1, Text="", TextColor3=C.muted, Font=Enum.Font.Gotham, TextSize=10, TextWrapped=true, TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top}, discoveryCard)
    NX.refreshDiscoveries = function()
        local ordered = {}
        for _, item in ipairs(S.collections) do if type(item)=="table" then ordered[#ordered+1]=item end end
        table.sort(ordered,function(a,b) return (tonumber(a.createdAt) or 0) > (tonumber(b.createdAt) or 0) end)
        local lines = {}
        for i=1,math.min(5,#ordered) do lines[#lines+1] = tostring(ordered[i].name or "Untitled") .. " • " .. tostring(ordered[i].category or "Uncategorized") end
        discoveryText.Text = #lines>0 and table.concat(lines,"\n") or "No personal discoveries yet."
        discoveryCard.Size = UDim2.new(1,0,0,math.max(74,38+#lines*16))
    end
    NX.refreshDiscoveries()
    local activityCard=card(NX.novaToolsS,"COLLECTION ACTIVITY","Recent additions/removals. Deleted personal entries can be restored.",132)
    local activityText=make("TextLabel",{Position=UDim2.new(0,12,0,34),Size=UDim2.new(1,-24,0,58),BackgroundTransparency=1,Text="",TextColor3=C.muted,Font=Enum.Font.Gotham,TextSize=9,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top},activityCard)
    local restoreDeleted=button(activityCard,"RESTORE LAST DELETED",UDim2.new(0,150,0,26),UDim2.new(0,12,1,-32),C.panel,8)
    restoreDeleted.Activated:Connect(function()
        local archived=S.deletedCollections[1]
        local item=archived and archived.item
        if type(item)~="table" then toast("No deleted collection entry to restore","warn"); return end
        if #S.collections>=500 then toast("Collection limit reached (500 entries)","warn"); return end
        for _,saved in ipairs(S.collections) do
            if type(saved)=="table" and string.lower(tostring(saved.url or ""))==string.lower(tostring(item.url or "")) then
                toast("That URL is already in Collections","warn"); return
            end
        end
        table.insert(S.collections,item)
        table.remove(S.deletedCollections,1)
        table.insert(S.collectionHistory,1,{action="Restored",name=item.name,url=item.url,time=os.time()})
        while #S.collectionHistory>30 do table.remove(S.collectionHistory) end
        saveSoon(); NX.refreshCollections(); refreshLibrary()
        toast("Deleted entry restored","ok")
    end)
    NX.refreshCollectionActivity=function()
        local lines={}
        for i=1,math.min(3,#S.collectionHistory) do
            local item=S.collectionHistory[i]
            if type(item)=="table" then
                lines[#lines+1]=tostring(item.action or "Changed").." • "..tostring(item.name or "Entry").." • "..(tonumber(item.time) and os.date("%m-%d %H:%M",item.time) or "")
            end
        end
        activityText.Text=#lines>0 and table.concat(lines,"\n") or "No collection activity yet."
        restoreDeleted.Visible=type(S.deletedCollections[1])=="table"
    end
    NX.refreshCollectionActivity()
end

-- Visuals are UI-only client preferences; no game advantage / world manipulation.
do
    addInfoCard(NX.visualsS, "NOVA VISUALS", "Cosmetic interface options for the NEXUS overlay. These controls do not modify the game world or other players.", 76)
    NX.toggle(NX.visualsS, "Soft interface glow", "Use the existing NEXUS accent glow", "glow", NX.applyGlow)
    NX.toggle(NX.visualsS, "Reduced motion", "Use low-effects mode for calmer transitions", "lowEffects", NX.applyGlow)
    NX.toggle(NX.visualsS, "Compact panels", "Reduce card height", "compact", NX.applyCompact)
    NX.toggle(NX.visualsS, "Notifications", "Show status notifications", "notifications")
    local glowCard=card(NX.visualsS,"GLOW INTENSITY","Set a restrained accent glow strength from 0 to 1.",70)
    local glowInput=make("TextBox",{Position=UDim2.new(0,12,0,40),Size=UDim2.new(0,76,0,24),BackgroundColor3=C.panel,Text=tostring(S.glowIntensity),TextColor3=C.text,Font=Enum.Font.Code,TextSize=10,ClearTextOnFocus=false,BorderSizePixel=0},glowCard)
    round(glowInput,6); pad(glowInput,7,7,0,0)
    local applyGlowStrength=button(glowCard,"APPLY",UDim2.new(0,70,0,24),UDim2.new(0,98,0,40),C.panel,8)
    applyGlowStrength.Activated:Connect(function()
        local value=tonumber(glowInput.Text)
        if not value then toast("Enter a value from 0 to 1","warn"); return end
        S.glowIntensity=math.clamp(value,0,1); NX.applyGlow(); saveSoon()
        toast("Glow intensity updated","ok")
    end)
    local dockCard = card(NX.visualsS,"WALL DOCK POSITION","Choose a fixed edge or let the dock choose a random side each time.",88)
    local dockChoices = make("Frame",{Position=UDim2.new(0,12,0,48),Size=UDim2.new(1,-24,0,30),BackgroundTransparency=1},dockCard)
    list(dockChoices,6,Enum.FillDirection.Horizontal)
    for _,choice in ipairs({"left","right","random"}) do
        local dockChoice=choice
        local b=button(dockChoices,string.upper(dockChoice),UDim2.new(0,76,0,28),nil,C.panel,9)
        b.Activated:Connect(function()
            S.dockPreference=dockChoice
            if dockChoice~="random" then S.dockSide=dockChoice end
            saveSoon(); toast("Dock preference: "..dockChoice,"ok")
        end)
    end
end

------------------------------------------------------------------ STAGE 4: NOVA Walk FX, World FX and interface profiles
-- All effects are local cosmetics. They do not change movement, physics, or other players.
do
    local Lighting = game:GetService("Lighting")
    local walkTrail, walkCharacter, walkRespawnConnection
    local walkAttachments = {}
    local worldGrade
    local walkEnabled, worldEnabled = false, false
    local walkToggle, worldToggle

    local function removeWalkTrail()
        if walkTrail then pcall(function() walkTrail:Destroy() end); walkTrail=nil end
        for _,attachment in ipairs(walkAttachments) do pcall(function() attachment:Destroy() end) end
        table.clear(walkAttachments)
        walkCharacter=nil
    end
    local function attachWalkTrail(character)
        removeWalkTrail()
        if not walkEnabled or not character then return end
        local rootPart=character:FindFirstChild("HumanoidRootPart") or character:WaitForChild("HumanoidRootPart",4)
        if not rootPart or not rootPart:IsA("BasePart") or not walkEnabled then return end
        local a0=Instance.new("Attachment"); a0.Name="NEXUS_WalkFX_A0"; a0.Position=Vector3.new(0,-.7,.35); a0.Parent=rootPart
        local a1=Instance.new("Attachment"); a1.Name="NEXUS_WalkFX_A1"; a1.Position=Vector3.new(0,-.7,-.35); a1.Parent=rootPart
        local trail=Instance.new("Trail"); trail.Name="NEXUS_WalkFX_Trail"
        trail.Attachment0=a0; trail.Attachment1=a1; trail.Lifetime=.32; trail.MinLength=.08
        trail.FaceCamera=true; trail.LightEmission=.65; trail.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,.18),NumberSequenceKeypoint.new(1,1)})
        trail.Color=ColorSequence.new(C.accent:Lerp(Color3.new(1,1,1),.18),C.accent)
        trail.Parent=rootPart
        walkTrail=trail; walkCharacter=character; walkAttachments={a0,a1}
    end
    local function setWalkFx(value)
        walkEnabled=value==true
        if walkEnabled then
            attachWalkTrail(player.Character)
            if not walkRespawnConnection then
                walkRespawnConnection=player.CharacterAdded:Connect(function(character)
                    task.delay(.35,function() if alive and walkEnabled then attachWalkTrail(character) end end)
                end)
            end
        else
            removeWalkTrail()
            if walkRespawnConnection then pcall(function() walkRespawnConnection:Disconnect() end); walkRespawnConnection=nil end
        end
        if walkToggle then walkToggle.Text=walkEnabled and "WALK TRAIL: ON" or "WALK TRAIL: OFF"; paint(walkToggle,walkEnabled and C.accent or C.panel) end
    end
    local function setWorldFx(value)
        worldEnabled=value==true
        if worldEnabled then
            if not worldGrade or not worldGrade.Parent then
                worldGrade=Instance.new("ColorCorrectionEffect"); worldGrade.Name="NEXUS_LocalWorldGrade"
                worldGrade.TintColor=C.accent:Lerp(Color3.new(1,1,1),.72)
                worldGrade.Saturation=.12; worldGrade.Contrast=.04; worldGrade.Brightness=0
                worldGrade.Parent=Lighting
            end
        elseif worldGrade then
            pcall(function() worldGrade:Destroy() end); worldGrade=nil
        end
        if worldToggle then worldToggle.Text=worldEnabled and "WORLD GRADE: ON" or "WORLD GRADE: OFF"; paint(worldToggle,worldEnabled and C.accent or C.panel) end
    end
    local function stopNovaFx()
        setWalkFx(false); setWorldFx(false)
    end

    addInfoCard(NX.walkFxS,"WALK FX","A lightweight local trail behind your own avatar. Cosmetic only: no speed, jump, or physics changes.",76)
    local walkCard=card(NX.walkFxS,"AVATAR TRAIL","Enable or disable the trail. It reattaches after your character respawns.",92)
    walkToggle=button(walkCard,"WALK TRAIL: OFF",UDim2.new(1,-24,0,34),UDim2.new(0,12,0,48),C.panel,11)
    walkToggle.Activated:Connect(function() setWalkFx(not walkEnabled); toast(walkEnabled and "Walk trail enabled" or "Walk trail disabled","info") end)
    local walkNote=card(NX.walkFxS,"CLEANUP","Switching from Nova to Nexus removes the active local trail and its respawn listener.",68)
    local cleanWalk=button(walkNote,"REMOVE EFFECT",UDim2.new(1,-24,0,30),UDim2.new(0,12,0,34),C.panel,10)
    cleanWalk.Activated:Connect(function() setWalkFx(false); toast("Walk FX cleaned up","ok") end)

    addInfoCard(NX.worldFxS,"WORLD FX","A local color-grade overlay applied through Lighting. Other players do not see this effect.",76)
    local worldCard=card(NX.worldFxS,"LOCAL COLOR GRADE","Subtle accent tint and saturation. Does not alter the map or server state.",92)
    worldToggle=button(worldCard,"WORLD GRADE: OFF",UDim2.new(1,-24,0,34),UDim2.new(0,12,0,48),C.panel,11)
    worldToggle.Activated:Connect(function() setWorldFx(not worldEnabled); toast(worldEnabled and "World grade enabled" or "World grade disabled","info") end)
    local paletteCard=card(NX.worldFxS,"INTERFACE PROFILES","Quick presets reuse existing interface settings and can be changed again at any time.",122)
    local profileRow=make("Frame",{BackgroundTransparency=1,Position=UDim2.new(0,12,0,48),Size=UDim2.new(1,-24,0,32)},paletteCard)
    list(profileRow,6,Enum.FillDirection.Horizontal)
    local function profileButton(label,callback)
        local b=button(profileRow,label,UDim2.new(.32,-4,0,30),nil,C.panel,9)
        b.Activated:Connect(callback)
    end
    profileButton("TABLET",function()
        S.compact=true; S.lowEffects=true; S.animations=false; S.glow=false
        NX.applyCompact(); NX.applyGlow(); saveSoon(); toast("Tablet profile applied","ok")
    end)
    profileButton("BALANCED",function()
        S.compact=false; S.lowEffects=false; S.animations=true; S.glow=true
        NX.applyCompact(); NX.applyGlow(); saveSoon(); toast("Balanced profile applied","ok")
    end)
    profileButton("VIVID",function()
        S.compact=false; S.lowEffects=false; S.animations=true; S.glow=true; S.glowIntensity=.9
        NX.applyCompact(); NX.applyGlow(); saveSoon(); toast("Vivid profile applied","ok")
    end)

    -- Keep effect cleanup in the shared lifecycle and mode switch path.
    NX.stopNovaFxForMode=stopNovaFx
    onAccent(function()
        if walkTrail then walkTrail.Color=ColorSequence.new(C.accent:Lerp(Color3.new(1,1,1),.18),C.accent) end
        if worldGrade then worldGrade.TintColor=C.accent:Lerp(Color3.new(1,1,1),.72) end
    end)
end

-- RBX source adapter: rblxscripts.net is presented in the same unified Trends feed.
-- The former standalone RBX page is intentionally folded into the three-source search.
MP.searchRbx = function()
    if remoteSearchBusy then toast("Wait for the current search to finish","warn"); return end
    selectedSearchSource="RBX"; NX.refreshSearchSourceButtons()
    local query=trim(search.Text)
    remoteSearchToken+=1
    local myToken=remoteSearchToken
    if query=="" then
        NX.clearRemoteResults(); refreshTrends(); searchButton.Text="SEARCH"
        searchStatus.Text="Enter a search term to search RBX"; return
    end
    remoteSearchBusy=true; searchButton.Text="..."; searchStatus.Text="Searching RBX…"
    NX.clearRemoteResults(); refreshTrends()
    task.spawn(function()
        local function finish() remoteSearchBusy=false; if alive then searchButton.Text="SEARCH" end end
        local function requestRbx(url)
            local fn
            pcall(function() fn=request or http_request or (syn and syn.request) end)
            if type(fn)~="function" then
                if trim(NX.RBX_SCRIPTS_API_KEY)~="" then return false,"request() is required to send the RBX API key header" end
                return NX.httpGet(url)
            end
            local headers={ ["X-Client-Name"]="NEXUS-NOVA/4.0", ["Accept"]="application/json" }
            if trim(NX.RBX_SCRIPTS_API_KEY)~="" then headers["X-Api-Key"]=NX.RBX_SCRIPTS_API_KEY end
            local ok,response=pcall(fn,{Url=url,Method="GET",Headers=headers})
            if not ok then return false,short(response,120) end
            if type(response)~="table" then return false,"Unexpected HTTP response" end
            local code=tonumber(response.StatusCode)
            if code~=200 and response.Success~=true then return false,"HTTP "..tostring(code or "?") end
            if type(response.Body)~="string" or response.Body=="" then return false,"Empty API response" end
            return true,response.Body
        end
        local url="https://api.rblxscripts.net/v1/search?q="..HttpService:UrlEncode(query).."&type=scripts&limit=20"
        local ok,body=requestRbx(url)
        if not alive or myToken~=remoteSearchToken or trim(search.Text)~=query then finish(); return end
        if not ok then
            finish(); searchStatus.Text="RBX API error: "..short(body,100); smartFixRecord("RBX",body,"api"); return
        end
        local decoded,payload=pcall(function() return HttpService:JSONDecode(body) end)
        local data=decoded and type(payload)=="table" and payload.data or nil
        local scripts=type(data)=="table" and data.scripts or nil
        if type(scripts)~="table" then
            finish(); searchStatus.Text="RBX returned an unexpected response"; smartFixRecord("RBX","Invalid JSON structure","json"); return
        end
        local count=0
        for _,info in ipairs(scripts) do
            if type(info)=="table" and count<20 then
                local title=tostring(info.title or "Untitled script")
                local slug=tostring(info.slug or info.id or "")
                local raw=tostring(info.rawUrl or info.rawScriptUrl or info.rawScript or "")
                if raw:match("^https://") then
                    count+=1
                    local gameName=type(info.game)=="table" and tostring(info.game.name or info.game.title or "Unknown game") or "Unknown game"
                    local author=type(info.author)=="table" and tostring(info.author.username or info.author.name or "Unknown creator") or "Unknown creator"
                    local description=tostring(info.description or info.desc or "")
                    local likes,views=tonumber(info.likes or info.likeCount or info.likesCount) or 0,tonumber(info.views or info.viewCount or info.viewsCount) or 0
                    local uniqueName="[RBX] "..title.." • "..(slug~="" and slug or tostring(count))
                    local gameImage=type(info.game)=="table" and tostring(info.game.imageUrl or info.game.thumbnailUrl or info.game.logoUrl or info.game.image or info.game.thumbnail or info.game.icon or info.imageUrl or info.image or "") or ""
                    local f,saveBtn,_,star=NX.makeScriptWidget(NX.remoteGrid,{title=title,game=gameName,image=gameImage,description=description,creator=author,
                        likes=likes,views=views,source="RBX",order=1000+count,actionText="SAVE",favoriteKey=uniqueName,
                        onFavorite=function() refreshTrends() end,onAction=function(btn)
                            local exists=false
                            for _,saved in ipairs(S.collections) do if type(saved)=="table" and saved.url==raw then exists=true; break end end
                            if exists then toast("Already in Collections","info"); return end
                            if #S.collections>=500 then toast("Collection limit reached (500 entries)","warn"); return end
                            S.collections[#S.collections+1]={name=title,url=raw,note=gameName.." • "..author,category="RBX",tags=type(info.tags)=="table" and info.tags or {},favorite=false,versions={},createdAt=os.time(),source="rblxscripts.net",author=author,game=gameName}
                            saveSoon(); NX.refreshCollections(); refreshLibrary(); toast("Saved to Collections • inspect before loading","ok")
                            btn.Text="SAVED"; paint(btn,C.green)
                        end})
                    f:SetAttribute("NexusTrendResult",true); f:SetAttribute("TrendViews",views); f:SetAttribute("TrendLikes",likes)
                    f:SetAttribute("TrendCreated",tonumber(info.createdAt or info.created_at) or 0)
                    f:SetAttribute("TrendVerified",info.verified==true); f:SetAttribute("TrendHasKey",info.key==true)
                    f:SetAttribute("TrendPatched",info.isPatched==true); f:SetAttribute("TrendUniversal",gameName:lower():find("universal",1,true)~=nil)
                    f:SetAttribute("TrendPaid",info.isPaid==true or info.paid==true); f:SetAttribute("TrendTitle",title)
                    NX.remoteEntries[#NX.remoteEntries+1]={name=uniqueName,frame=f,star=star,idx=1000+count,remote=true,noFilter=true,widget=true}
                end
            end
        end
        finish(); searchStatus.Text=count>0 and ("RBX • "..count.." results • rblxscripts.net") or "No RBX results found"
        refreshTrends(); addLog("info","RBX search: "..query.." ("..count..")")
    end)
end
NX.rbxSourceButton.Activated:Connect(MP.searchRbx)

------------------------------------------------------------------ NEXUS NOVA 4.0 • Creator tutorial / Lab / Openverse / Rivals
-- Openverse media is discovery-only: Roblox requires uploaded/moderated asset IDs
-- for in-game backgrounds and audio. External URLs are never assigned to SoundId.
NX.tutorialS = page("NOVA CREATOR TUTORIAL")
NX.novaLabS = page("NOVA LAB")
NX.rivalsS = page("RIVALS")
local function uiLabel(parent, text, height, size, color)
    local l = make("TextLabel", {BackgroundTransparency=1, Size=UDim2.new(1,-24,0,height or 34),
        Text=tostring(text or ""), TextColor3=color or C.text, Font=Enum.Font.Gotham,
        TextSize=size or 13, TextWrapped=true, TextXAlignment=Enum.TextXAlignment.Left,
        TextYAlignment=Enum.TextYAlignment.Top}, parent)
    return l
end
local function uiAction(parent, text, width, callback)
    local b = button(parent, text, UDim2.new(width or 1,0,0,30), nil, C.panel, 10)
    if callback then b.Activated:Connect(callback) end
    return b
end
function NX.uiInput(parent, placeholder, initial)
    local t = make("TextBox",{Size=UDim2.new(1,-24,0,34),BackgroundColor3=C.panel,
        Text=tostring(initial or ""),PlaceholderText=placeholder,TextColor3=C.text,
        PlaceholderColor3=C.muted,Font=Enum.Font.Gotham,TextSize=13,
        ClearTextOnFocus=false,BorderSizePixel=0},parent)
    round(t,8); pad(t,9,8,0,0); return t
end
function NX.hexColor(value)
    local h=tostring(value or ""):gsub("#","")
    if #h~=6 or not h:match("^%x%x%x%x%x%x$") then return nil end
    return Color3.fromRGB(tonumber(h:sub(1,2),16),tonumber(h:sub(3,4),16),tonumber(h:sub(5,6),16))
end

-- Tutorial: one cancellable three-second prompt, with a persistent Help action.
do
    addInfoCard(NX.tutorialS,"NOVA CREATOR TUTORIAL","A guided walkthrough of Creator, themes, colors, backgrounds and visual settings.",72)
    local promptCard=card(novaStudioS,"NOVA CREATOR TUTORIAL","Open the guided walkthrough. The first-visit prompt closes after three seconds.",92)
    local prompt=uiAction(promptCard,"TUTORIAL — Learn Creator (3)",1)
    local help=uiAction(promptCard,"HELP • OPEN TUTORIAL",1)
    local lessonCard=card(NX.tutorialS,"CREATOR GUIDE","",270)
    local chapters={
      {"01 — CREATOR BASICS","Creator is your appearance workspace. Preview visual changes before committing. Keep contrast, spacing and text readability in mind."},
      {"02 — THEMES","Golden uses warm gold accents, Phoenix uses warm red/orange, and Carbon uses neutral gray. Other themes remain available through the existing theme selector."},
      {"03 — CUSTOM COLORS","Use six-digit HEX with #. Examples: #FFD700, #FF4500, #8A2BE2, #00BFFF and #FFFFFF. Invalid values should not be applied."},
      {"04 — BACKGROUNDS","Roblox backgrounds use Roblox asset IDs. Openverse web image URLs are not Roblox asset IDs: download and upload permitted media to Roblox, then enter its numeric asset ID."},
      {"05 — TEXTURES & GOLDEN STYLE","Use a dark neutral base, restrained gold accent and moderate transparency. Texture support depends on the host and asset permissions."},
      {"06 — TRANSPARENCY & VISUALS","Increase transparency gradually. Excessive transparency reduces contrast. Preview backgrounds and effects before committing."},
      {"07 — SAVE & RESET","Creator settings are saved by the existing settings system when available. Reset returns the relevant controls to their baseline values."},
      {"08 — TROUBLESHOOTING","For missing media, verify the asset ID, upload permissions and moderation. For poor readability, check contrast, text bounds and container size."}
    }
    local lessonTitle=uiLabel(lessonCard,chapters[1][1],30,15,C.accent); lessonTitle.Position=UDim2.fromOffset(12,48)
    local lessonBody=uiLabel(lessonCard,chapters[1][2],118,13,C.text); lessonBody.Position=UDim2.fromOffset(12,82)
    local lessonProgress=uiLabel(lessonCard,"Chapter 1 / 8",22,11,C.muted); lessonProgress.Position=UDim2.fromOffset(12,204)
    local lessonIndex=1
    local function renderLesson()
        lessonTitle.Text=chapters[lessonIndex][1]; lessonBody.Text=chapters[lessonIndex][2]
        lessonProgress.Text=("Chapter %d / %d • %d%%"):format(lessonIndex,#chapters,math.floor(lessonIndex/#chapters*100))
    end
    local nav=make("Frame",{BackgroundTransparency=1,Position=UDim2.new(0,12,1,-44),Size=UDim2.new(1,-24,0,34)},lessonCard)
    list(nav,6,Enum.FillDirection.Horizontal)
    uiAction(nav,"PREVIOUS",.32,function() lessonIndex=math.max(1,lessonIndex-1); renderLesson() end)
    uiAction(nav,"NEXT",.32,function() lessonIndex=math.min(#chapters,lessonIndex+1); renderLesson() end)
    uiAction(nav,"CLOSE",.32,function() lessonCard.Visible=false end)
    local timerToken=0
    local function openLessons() timerToken+=1; lessonCard.Visible=true; switch("NOVA CREATOR TUTORIAL") end
    help.Activated:Connect(openLessons)
    prompt.Activated:Connect(function() timerToken+=1; prompt.Visible=false; openLessons() end)
    local promptStarted=false
    task.spawn(function()
        while alive and prompt.Parent and not promptStarted do
            if pages["NOVA Creator"] and pages["NOVA Creator"].Visible then promptStarted=true; break end
            task.wait(.2)
        end
        if not alive or not promptStarted then return end
        timerToken+=1
        local token=timerToken
        for n=3,1,-1 do
            if not alive or token~=timerToken or not prompt.Parent then return end
            prompt.Text="TUTORIAL — Learn Creator ("..n..")"; task.wait(1)
        end
        if alive and token==timerToken and prompt.Parent then prompt.Visible=false end
    end)
    renderLesson()
end

-- NOVA LAB: preview, presets, typography and a clearly-labelled geometry heuristic.
do
    addInfoCard(NX.novaLabS,"NOVA LAB","Preview and test appearance settings. Changes are staged until Apply is pressed.",70)
    local live=card(NX.novaLabS,"LIVE UI PREVIEW","Preview accent and readability before applying.",150)
    local preview=make("Frame",{Position=UDim2.fromOffset(12,48),Size=UDim2.new(1,-24,0,88),
        BackgroundColor3=C.panel,BorderSizePixel=0},live); round(preview,10); accentStroke(preview,.45,1.3)
    local sampleHead=uiLabel(preview,"NEXUS NOVA • Preview heading",28,17,C.text); sampleHead.Position=UDim2.fromOffset(12,10)
    local sampleBody=uiLabel(preview,"Readable sample text — spacing and contrast check.",30,12,C.muted); sampleBody.Position=UDim2.fromOffset(12,43)
    local colorCard=card(NX.novaLabS,"COLOR LAB","Enter a HEX color or choose a quick preset.",210)
    local hexBox=NX.uiInput(colorCard,"#RRGGBB",S.customColor or "#FFD700"); hexBox.Position=UDim2.fromOffset(12,48)
    local colorStatus=uiLabel(colorCard,"Preview only. Press Apply to update the existing Creator accent.",30,11,C.muted); colorStatus.Position=UDim2.fromOffset(12,88)
    local presetNames={"Golden Lab","Phoenix Lab","Carbon Lab","Neon Lab","Clean Minimal"}
    local presetColors={["Golden Lab"]="#FFD700",["Phoenix Lab"]="#FF4500",["Carbon Lab"]="#B8C0CC",["Neon Lab"]="#00BFFF",["Clean Minimal"]="#FFFFFF"}
    local presetRow=make("Frame",{BackgroundTransparency=1,Position=UDim2.fromOffset(12,124),Size=UDim2.new(1,-24,0,34)},colorCard)
    list(presetRow,5,Enum.FillDirection.Horizontal)
    for _,presetName in ipairs(presetNames) do
        uiAction(presetRow,presetName,.19,function()
            hexBox.Text=presetColors[presetName]
            local c=NX.hexColor(hexBox.Text); if c then preview.BackgroundColor3=C.panel; sampleHead.TextColor3=c; sampleBody.TextColor3=c; colorStatus.Text=presetName.." preview staged." end
        end)
    end
    local actions=make("Frame",{BackgroundTransparency=1,Position=UDim2.new(0,12,1,-34),Size=UDim2.new(1,-24,0,28)},colorCard)
    list(actions,7,Enum.FillDirection.Horizontal)
    uiAction(actions,"PREVIEW",.32,function()
        local c=NX.hexColor(hexBox.Text); if not c then colorStatus.Text="Invalid HEX. Use #RRGGBB."; return end
        sampleHead.TextColor3=c; sampleBody.TextColor3=c; colorStatus.Text="Preview: "..hexBox.Text:upper()
    end)
    uiAction(actions,"APPLY",.32,function()
        local c=NX.hexColor(hexBox.Text); if not c then toast("Use HEX format #RRGGBB","warn"); return end
        S.customColor=hexBox.Text:upper(); NX.setCustomAccent(c); saveSoon()
        colorStatus.Text="Applied through the existing Creator/theme system."; toast("NOVA LAB accent applied","ok")
    end)
    uiAction(actions,"RESET",.32,function()
        hexBox.Text="#FFD700"; sampleHead.TextColor3=C.text; sampleBody.TextColor3=C.muted
        colorStatus.Text="Preview reset. Existing saved theme was not changed."
    end)
    local typeCard=card(NX.novaLabS,"TYPOGRAPHY LAB","Preview Roblox-supported font choices and sizes.",140)
    local typeSample=uiLabel(typeCard,"Typography preview — text should wrap inside its card.",38,16,C.text); typeSample.Position=UDim2.fromOffset(12,48)
    local typeRow=make("Frame",{BackgroundTransparency=1,Position=UDim2.new(0,12,1,-38),Size=UDim2.new(1,-24,0,30)},typeCard); list(typeRow,6,Enum.FillDirection.Horizontal)
    local size=16
    uiAction(typeRow,"A−",.18,function() size=math.max(11,size-1); typeSample.TextSize=size end)
    uiAction(typeRow,"A+",.18,function() size=math.min(24,size+1); typeSample.TextSize=size end)
    uiAction(typeRow,"GOTHAM",.28,function() typeSample.Font=Enum.Font.Gotham end)
    uiAction(typeRow,"CODE",.28,function() typeSample.Font=Enum.Font.Code end)
    local audit=card(NX.novaLabS,"LAYOUT CHECK","Heuristic geometry scan; not a full rendered-text or visual-overlap detector.",120)
    local auditOut=uiLabel(audit,"No scan run yet.",54,11,C.muted); auditOut.Position=UDim2.fromOffset(12,48)
    local auditBtn=uiAction(audit,"RUN GUI GEOMETRY CHECK",1,function()
        local warnings, texts={},{}
        local function effectivelyVisible(object)
            local node=object
            while node and node~=gui do
                if node:IsA("GuiObject") and not node.Visible then return false end
                node=node.Parent
            end
            return node==gui
        end
        for _,o in ipairs(gui:GetDescendants()) do
            if (o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox")) and effectivelyVisible(o) then
                if o.AbsoluteSize.X<36 or o.AbsoluteSize.Y<22 then warnings[#warnings+1]=o:GetFullName().." • small bounds" end
                if o.TextSize<10 then warnings[#warnings+1]=o:GetFullName().." • small text" end
                texts[#texts+1]=o
            end
        end
        for i=1,#texts do
            for j=i+1,#texts do
                local a,b=texts[i],texts[j]
                if a.Parent==b.Parent then
                    local ap,as=a.AbsolutePosition,a.AbsoluteSize
                    local bp,bs=b.AbsolutePosition,b.AbsoluteSize
                    local intersects=ap.X<bp.X+bs.X and ap.X+as.X>bp.X
                        and ap.Y<bp.Y+bs.Y and ap.Y+as.Y>bp.Y
                    if intersects then
                        warnings[#warnings+1]=a:GetFullName().." ↔ "..b:GetFullName().." • sibling bounds intersect"
                    end
                end
            end
        end
        auditOut.Text=("Checked %d visible text elements • %d warning(s)."):format(#texts,#warnings)
        if #warnings>0 then auditOut.Text=auditOut.Text.."\n"..table.concat(warnings,"\n"):sub(1,700) end
    end)
    auditBtn.Position=UDim2.new(0,12,1,-40); auditBtn.Size=UDim2.new(1,-24,0,30)
end

------------------------------------------------------------------ STAGE 5: NOVA emotes, media favorites/recents, settings backup and sound macros
-- Roblox emotes are invoked only when the current Humanoid exposes PlayEmote.
do
    addInfoCard(NX.emotesS,"NOVA EMOTES","Play avatar emotes supported by your current Roblox character. Availability depends on your avatar/game.",76)
    local emoteCard=card(NX.emotesS,"EMOTE LIBRARY","Search, play and save built-in avatar emotes.",154)
    local query=NX.uiInput(emoteCard,"Search emotes (wave, cheer, laugh, dance...)",""); query.Position=UDim2.fromOffset(12,48)
    local status=uiLabel(emoteCard,"Ready • emotes are local requests to your current Humanoid.",22,10,C.muted); status.Position=UDim2.new(0,12,1,-24)
    local holder=make("Frame",{BackgroundTransparency=1,Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y},NX.emotesS); list(holder,6)
    S.emoteFavorites=type(S.emoteFavorites)=="table" and S.emoteFavorites or {}
    S.emoteRecent=type(S.emoteRecent)=="table" and S.emoteRecent or {}
    local emoteNames={"wave","cheer","laugh","dance","dance2","dance3","point","shrug","boo","clap","salute","yes","no"}
    local function playEmote(name)
        local char=player.Character; local hum=char and char:FindFirstChildOfClass("Humanoid")
        if not hum then status.Text="Character is not ready."; return end
        local ok,result=pcall(function() return hum:PlayEmote(name) end)
        if not ok or result==false then status.Text="This emote is unavailable for this avatar/game."; toast("Emote unavailable","warn"); return end
        table.insert(S.emoteRecent,1,name); while #S.emoteRecent>12 do table.remove(S.emoteRecent) end
        saveSoon(); status.Text="Played: "..name
    end
    local function renderEmotes()
        for _,v in ipairs(holder:GetChildren()) do if v:IsA("Frame") then v:Destroy() end end
        local q=string.lower(trim(query.Text)); local count=0
        for _,name in ipairs(emoteNames) do
            if q=="" or name:find(q,1,true) then
                count+=1
                local row=make("Frame",{Size=UDim2.new(1,0,0,38),BackgroundColor3=C.tile,BorderSizePixel=0,LayoutOrder=count},holder); round(row,8)
                local label=uiLabel(row,name,30,12,C.text); label.Position=UDim2.fromOffset(10,8); label.Size=UDim2.new(.38,0,1,-8)
                local play=uiAction(row,"PLAY",.28,function() playEmote(name) end); play.Position=UDim2.new(.42,0,4,0); play.Size=UDim2.new(.28,-4,1,-8)
                local fav=uiAction(row,table.find(S.emoteFavorites,name) and "SAVED" or "SAVE",.22,function()
                    local at=table.find(S.emoteFavorites,name)
                    if at then table.remove(S.emoteFavorites,at) else table.insert(S.emoteFavorites,name) end
                    saveSoon(); renderEmotes()
                end); fav.Position=UDim2.new(.73,0,4,0); fav.Size=UDim2.new(.24,-4,1,-8)
            end
        end
        if count==0 then uiLabel(holder,"No matching emotes.",28,11,C.muted) end
    end
    track(query:GetPropertyChangedSignal("Text"):Connect(renderEmotes)); renderEmotes()
    -- Playback speed applies to active AnimationTracks when Roblox exposes them.
    local emoteSpeed = 1
    local speedCard = card(NX.emotesS,"PLAYBACK CONTROLS","Speed is applied to active avatar animation tracks; support depends on the game.",82)
    local speedLabel = uiLabel(speedCard,"Speed: 1.00x",24,11,C.text); speedLabel.Position=UDim2.fromOffset(12,40)
    local slower = uiAction(speedCard,"−",.18,function()
        emoteSpeed=math.max(.25,emoteSpeed-.1); speedLabel.Text=string.format("Speed: %.2fx",emoteSpeed)
        local char=player.Character; local hum=char and char:FindFirstChildOfClass("Humanoid"); local animator=hum and hum:FindFirstChildOfClass("Animator")
        if animator then for _,trackObj in ipairs(animator:GetPlayingAnimationTracks()) do pcall(function() trackObj:AdjustSpeed(emoteSpeed) end) end end
    end); slower.Position=UDim2.new(1,-112,0,42); slower.Size=UDim2.fromOffset(30,28)
    local faster = uiAction(speedCard,"+",.18,function()
        emoteSpeed=math.min(2.5,emoteSpeed+.1); speedLabel.Text=string.format("Speed: %.2fx",emoteSpeed)
        local char=player.Character; local hum=char and char:FindFirstChildOfClass("Humanoid"); local animator=hum and hum:FindFirstChildOfClass("Animator")
        if animator then for _,trackObj in ipairs(animator:GetPlayingAnimationTracks()) do pcall(function() trackObj:AdjustSpeed(emoteSpeed) end) end end
    end); faster.Position=UDim2.new(1,-76,0,42); faster.Size=UDim2.fromOffset(30,28)
    local stopAll = uiAction(speedCard,"STOP",.28,function()
        local char=player.Character; local hum=char and char:FindFirstChildOfClass("Humanoid"); local animator=hum and hum:FindFirstChildOfClass("Animator")
        local stopped=0
        if animator then for _,trackObj in ipairs(animator:GetPlayingAnimationTracks()) do
            local ok=pcall(function() trackObj:Stop(.15) end); if ok then stopped+=1 end
        end end
        status.Text="Stopped "..tostring(stopped).." active animation track(s)."
    end); stopAll.Position=UDim2.new(1,-40,0,42); stopAll.Size=UDim2.fromOffset(30,28)
    local recentCard=card(NX.emotesS,"RECENT EMOTES","Your latest emote selections are saved in settings.",72)
    local recentText=uiLabel(recentCard,"",42,11,C.muted); recentText.Position=UDim2.fromOffset(12,46)
    local function refreshRecent() recentText.Text=#S.emoteRecent>0 and table.concat(S.emoteRecent,"  •  ") or "No recent emotes yet." end
    refreshRecent()
    uiAction(recentCard,"REPLAY LAST",1,function() if S.emoteRecent[1] then playEmote(S.emoteRecent[1]); refreshRecent() else toast("No recent emote","info") end end).Position=UDim2.new(0,12,1,-34)
end

-- Safe settings backup: API credentials and runtime objects are never exported/imported.
do
    local backup=card(setS,"SETTINGS BACKUP","Export or import your UI preferences. API keys are not part of this backup.",116)
    local row=make("Frame",{BackgroundTransparency=1,Position=UDim2.new(0,12,1,-38),Size=UDim2.new(1,-24,0,30)},backup); list(row,8,Enum.FillDirection.Horizontal)
    local function backupKeys()
        return {"uiPreset","language","textureEnabled","textureStrength","animations","compact","notifications","glow","lowEffects","accent","theme","nexusTheme","novaTheme","mode","modePageNexus","modePageNova","backgroundAsset","dockSide","dockPreference","dockOffset","uiTransparency","uiScale","blur","cornerRadius","borderThickness","animationSpeed","font","reduceEffects","themeSoundEnabled","themeSoundVolume","themeSoundIds","deathSoundEnabled","deathSoundId","openverseFavorites","openverseRecent","openverseFavoriteDetails","emoteFavorites","emoteRecent","sessionBookmarks"}
    end
    uiAction(row,"EXPORT",.48,function()
        if type(writefile)~="function" then toast("File export is unavailable in this executor","warn"); return end
        local data={schema=1,settings={}}
        for _,key in ipairs(backupKeys()) do if S[key]~=nil then data.settings[key]=S[key] end end
        local ok=pcall(function() writefile("NEXUS_NOVA_backup.json",HttpService:JSONEncode(data)) end)
        toast(ok and "Exported NEXUS_NOVA_backup.json" or "Settings export failed",ok and "ok" or "error")
    end)
    uiAction(row,"IMPORT",.48,function()
        if type(readfile)~="function" or type(isfile)~="function" or not isfile("NEXUS_NOVA_backup.json") then toast("Backup file not found","warn"); return end
        local ok,data=pcall(function() return HttpService:JSONDecode(readfile("NEXUS_NOVA_backup.json")) end)
        if not ok or type(data)~="table" or type(data.settings)~="table" then toast("Invalid backup file","error"); return end
        for _,key in ipairs(backupKeys()) do if data.settings[key]~=nil then S[key]=data.settings[key] end end
        NX.saveSettings(); toast("Settings imported. Reopen the UI to refresh all controls.","ok")
    end)
end

-- Theme-aware click audio. Sound IDs are intentionally blank until the owner supplies
-- Roblox audio assets they are allowed to use; Openverse URLs cannot be SoundId values.
local soundSettings={enabled=false,volume=.35,ids={
    Golden=NX.GOLDEN_CLICK_SOUND_ID, Phoenix=NX.PHOENIX_CLICK_SOUND_ID,
    Carbon=NX.CARBON_CLICK_SOUND_ID, Neon=NX.NEON_CLICK_SOUND_ID
}}
if type(S.themeSoundIds)=="table" then
    for name,id in pairs(S.themeSoundIds) do if type(id)=="string" then soundSettings.ids[name]=id end end
end
soundSettings.enabled=S.themeSoundEnabled==true
soundSettings.volume=math.clamp(tonumber(S.themeSoundVolume) or .35,0,1)
do
    local soundCard=card(NX.novaLabS,"THEME AUDIO ENGINE","Optional click sounds. Add your own permitted Roblox audio asset IDs in soundSettings.ids.",150)
    local stateLabel=uiLabel(soundCard,"Sound: OFF • no audio asset configured",24,11,C.muted); stateLabel.Position=UDim2.fromOffset(12,48)
    local soundIdBox=NX.uiInput(soundCard,"Roblox audio asset ID", ""); soundIdBox.Position=UDim2.fromOffset(12,76)
    local audioRow=make("Frame",{BackgroundTransparency=1,Position=UDim2.new(0,12,1,-38),Size=UDim2.new(1,-24,0,30)},soundCard)
    list(audioRow,4,Enum.FillDirection.Horizontal)
    uiAction(audioRow,"SAVE ID",.24,function()
        local id=trim(soundIdBox.Text)
        if id~="" and not id:match("^%d+$") then toast("Enter numeric Roblox audio asset ID","warn"); return end
        local theme=S.novaTheme or "Golden"; soundSettings.ids[theme]=id
        S.themeSoundIds=soundSettings.ids; saveSoon()
        stateLabel.Text=id=="" and "No sound asset configured." or ("Saved sound asset for "..theme..".")
    end)
    uiAction(audioRow,"SOUND ON/OFF",.24,function()
        soundSettings.enabled=not soundSettings.enabled
        S.themeSoundEnabled=soundSettings.enabled; saveSoon()
        stateLabel.Text="Sound: "..(soundSettings.enabled and "ON" or "OFF").." • click audio uses the selected theme asset."
    end)
    uiAction(audioRow,"VOL −",.16,function() soundSettings.volume=math.max(0,soundSettings.volume-.05); S.themeSoundVolume=soundSettings.volume; saveSoon(); stateLabel.Text=("Volume: %d%%"):format(math.floor(soundSettings.volume*100)) end)
    uiAction(audioRow,"VOL +",.16,function() soundSettings.volume=math.min(1,soundSettings.volume+.05); S.themeSoundVolume=soundSettings.volume; saveSoon(); stateLabel.Text=("Volume: %d%%"):format(math.floor(soundSettings.volume*100)) end)
    uiAction(audioRow,"TEST",.16,function()
        local id=soundSettings.ids[S.novaTheme or "Golden"] or ""
        if id=="" then toast("Add a Roblox audio asset ID first","warn"); return end
        local snd=Instance.new("Sound"); snd.SoundId="rbxassetid://"..id; snd.Volume=soundSettings.volume; snd.Parent=gui
        snd.Ended:Connect(function() snd:Destroy() end); snd:Play()
        task.delay(8,function() if snd.Parent then snd:Destroy() end end)
    end)
end

-- Local death sound macro: detects character deaths visible to this client only.
do
    S.deathSoundEnabled=S.deathSoundEnabled==true
    S.deathSoundId=tostring(S.deathSoundId or "")
    local macroCard=card(NX.novaLabS,"EVENT SOUND MACRO","Play a permitted Roblox audio asset when a player character death is observed by your client.",132)
    local idBox=NX.uiInput(macroCard,"Roblox audio asset ID for death event",S.deathSoundId); idBox.Position=UDim2.fromOffset(12,48)
    local row=make("Frame",{BackgroundTransparency=1,Position=UDim2.new(0,12,1,-38),Size=UDim2.new(1,-24,0,30)},macroCard); list(row,7,Enum.FillDirection.Horizontal)
    uiAction(row,"SAVE ID",.34,function()
        local id=trim(idBox.Text); if id~="" and not id:match("^%d+$") then toast("Enter a numeric Roblox audio asset ID","warn"); return end
        S.deathSoundId=id; saveSoon(); toast("Death sound ID saved","ok")
    end)
    uiAction(row,"MACRO ON/OFF",.34,function() S.deathSoundEnabled=not S.deathSoundEnabled; saveSoon(); toast("Death sound macro "..(S.deathSoundEnabled and "ON" or "OFF"),"info") end)
    uiAction(row,"TEST",.28,function()
        local id=trim(idBox.Text); if not id:match("^%d+$") then toast("Enter a numeric Roblox audio asset ID","warn"); return end
        local snd=Instance.new("Sound"); snd.SoundId="rbxassetid://"..id; snd.Volume=.65; snd.Parent=gui; snd.Ended:Connect(function() snd:Destroy() end); snd:Play(); task.delay(8,function() if snd.Parent then snd:Destroy() end end)
    end)
    local watched={}
    local function bindCharacter(plr,char)
        if watched[char] then return end; watched[char]=true
        local hum=char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid",5)
        if not hum or not alive then return end
        track(hum.Died:Connect(function()
            if not alive or not S.deathSoundEnabled then return end
            local id=trim(S.deathSoundId or ""); if not id:match("^%d+$") then return end
            local snd=Instance.new("Sound"); snd.Name="NEXUS_DeathMacro"; snd.SoundId="rbxassetid://"..id; snd.Volume=.65; snd.Parent=gui
            snd.Ended:Connect(function() if snd.Parent then snd:Destroy() end end); snd:Play()
            task.delay(8,function() if snd.Parent then snd:Destroy() end end)
        end))
    end
    for _,plr in ipairs(Players:GetPlayers()) do if plr.Character then task.spawn(bindCharacter,plr,plr.Character) end; track(plr.CharacterAdded:Connect(function(char) bindCharacter(plr,char) end)) end
    track(Players.PlayerAdded:Connect(function(plr) track(plr.CharacterAdded:Connect(function(char) bindCharacter(plr,char) end)); if plr.Character then bindCharacter(plr,plr.Character) end end))
end

-- Openverse dedicated media search. Image/audio URLs and license attribution are exposed;
-- assigning them directly to Roblox Image/Sound properties is intentionally not attempted.
do
    addInfoCard(NX.openverseS,"OPENVERSE MEDIA","Search openly licensed images and audio. Review each license and attribution. Roblox requires uploaded Roblox asset IDs for in-game use.",82)
    local mediaType="images"
    local searchCard=card(NX.openverseS,"MEDIA SEARCH","Choose images or audio, then search Openverse.",174)
    local queryBox=NX.uiInput(searchCard,"Search Openverse (e.g. ambient, piano, space)", ""); queryBox.Position=UDim2.fromOffset(12,48)
    local mediaRow=make("Frame",{BackgroundTransparency=1,Position=UDim2.fromOffset(12,88),Size=UDim2.new(1,-24,0,30)},searchCard); list(mediaRow,7,Enum.FillDirection.Horizontal)
    uiAction(mediaRow,"IMAGES",.32,function() mediaType="images"; toast("Openverse image search selected","info") end)
    uiAction(mediaRow,"AUDIO",.32,function() mediaType="audio"; toast("Openverse audio search selected","info") end)
    local status=uiLabel(searchCard,"Ready • anonymous public search; optional token configured at file top.",20,11,C.muted); status.Position=UDim2.new(0,12,1,-22)
    local resultsHolder=make("Frame",{BackgroundTransparency=1,Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y},NX.openverseS); list(resultsHolder,7)
    local currentPage=1; local busy=false
    S.openverseFavorites=type(S.openverseFavorites)=="table" and S.openverseFavorites or {}
    S.openverseRecent=type(S.openverseRecent)=="table" and S.openverseRecent or {}
    S.openverseFavoriteDetails=type(S.openverseFavoriteDetails)=="table" and S.openverseFavoriteDetails or {}
    local function clearResults() for _,v in ipairs(resultsHolder:GetChildren()) do if v:IsA("Frame") then v:Destroy() end end end
    local function doSearch(nextPage)
        local q=trim(queryBox.Text); if q=="" then toast("Enter a search term","warn"); return end
        if busy then return end
        local requestedPage = nextPage and (currentPage + 1) or 1
        local requestedMediaType = mediaType
        busy=true; status.Text="Searching Openverse "..requestedMediaType.."..."
        task.spawn(function()
            local url="https://api.openverse.org/v1/"..requestedMediaType.."/?q="..NX.urlEncode(q).."&page="..requestedPage.."&page_size=10"
            local ok,body=NX.openverseGet(url)
            if not alive then busy=false; return end
            if not ok then status.Text="Openverse request failed: "..short(body,100); busy=false; return end
            local decoded,data=pcall(function() return HttpService:JSONDecode(body) end)
            if not decoded or type(data)~="table" or type(data.results)~="table" then status.Text="Invalid Openverse response"; busy=false; return end
            currentPage=requestedPage
            clearResults()
            for i,item in ipairs(data.results) do
                if i>10 then break end
                local row=make("Frame",{Size=UDim2.new(1,0,0,120),BackgroundColor3=C.tile,BorderSizePixel=0,LayoutOrder=i},resultsHolder); round(row,9)
                local title=uiLabel(row,tostring(item.title or "Untitled"),34,12,C.text); title.Position=UDim2.fromOffset(10,8)
                local creator=tostring(item.creator or "Unknown creator")
                local license=tostring(item.license or "License unavailable")
                local source=tostring(item.foreign_landing_url or item.url or "")
                local urlValue=tostring(item.url or "")
                local meta=uiLabel(row,creator.." • "..license,18,10,C.muted); meta.Position=UDim2.fromOffset(10,42)
                local copy=uiAction(row,"COPY MEDIA URL",.32,function()
                    table.insert(S.openverseRecent,1,{id=tostring(item.id or item.url or ""),title=tostring(item.title or ""),url=urlValue,media=requestedMediaType}); while #S.openverseRecent>20 do table.remove(S.openverseRecent) end; saveSoon()
                    local fn=setclipboard or toclipboard
                    if type(fn)=="function" then local copied=pcall(fn,urlValue); toast(copied and "Media URL copied" or "Clipboard failed",copied and "ok" or "warn")
                    else toast("Clipboard API unavailable","warn") end
                end); copy.Position=UDim2.new(0,10,1,-30); copy.Size=UDim2.new(.32,-6,0,24)
                local attr=uiAction(row,"ATTRIBUTION",.32,function()
                    local textValue=("Title: %s\nCreator: %s\nLicense: %s\nSource: %s"):format(tostring(item.title or ""),creator,license,source)
                    local fn=setclipboard or toclipboard
                    if type(fn)=="function" then pcall(fn,textValue); toast("Attribution copied","ok") else toast("Clipboard API unavailable","warn") end
                end); attr.Position=UDim2.new(.34,0,1,-30); attr.Size=UDim2.new(.32,-6,0,24)
                local favoriteKey=tostring(item.id or item.url or "")
                local fav; fav=uiAction(row,table.find(S.openverseFavorites,favoriteKey) and "SAVED" or "SAVE",.32,function()
                    local key=tostring(item.id or item.url or ""); local at=table.find(S.openverseFavorites,key)
                    if at then table.remove(S.openverseFavorites,at); S.openverseFavoriteDetails[key]=nil else table.insert(S.openverseFavorites,key); S.openverseFavoriteDetails[key]={id=key,title=tostring(item.title or "Untitled"),url=urlValue,media=requestedMediaType,license=license,creator=creator} end
                    table.insert(S.openverseRecent,1,{id=key,title=tostring(item.title or ""),url=urlValue,media=requestedMediaType}); while #S.openverseRecent>20 do table.remove(S.openverseRecent) end
                    saveSoon(); fav.Text=at and "SAVE" or "SAVED"
                end); fav.Position=UDim2.new(.68,0,1,-30); fav.Size=UDim2.new(.32,-10,0,24)
            end
            status.Text=tostring(#data.results).." results • page "..requestedPage.." • saved "..#S.openverseFavorites.." • recent "..#S.openverseRecent
            busy=false
        end)
    end
    local searchButton=uiAction(searchCard,"SEARCH",1,function() doSearch(false) end)
    searchButton.Position=UDim2.fromOffset(12,124); searchButton.Size=UDim2.new(1,-24,0,26)
    uiAction(NX.openverseS,"NEXT RESULTS",1,function() doSearch(true) end)
    local soundPresets=card(NX.openverseS,"SOUND STYLE PRESETS","Tap a profile to search Openverse audio. Review the license and upload permitted audio to Roblox before using it in-game.",156)
    local presetRow=make("Frame",{BackgroundTransparency=1,Position=UDim2.fromOffset(12,48),Size=UDim2.new(1,-24,0,72)},soundPresets)
    local presetGrid=Instance.new("UIGridLayout"); presetGrid.CellSize=UDim2.new(.48,0,0,30); presetGrid.CellPadding=UDim2.fromOffset(6,6); presetGrid.Parent=presetRow
    local soundQueries={
        ["Golden • Soft"]="soft premium chime",
        ["Phoenix • Bright"]="bright electronic interface click",
        ["Carbon • Deep"]="short muted low tone",
        ["Neon • Digital"]="futuristic digital synth click"
    }
    for presetName,presetQuery in pairs(soundQueries) do
        uiAction(presetRow,presetName,.48,function()
            mediaType="audio"; queryBox.Text=presetQuery; doSearch(false)
        end)
    end
    local assetCard=card(NX.openverseS,"APPLY ROBLOX ASSET","Openverse web URLs cannot be assigned directly. Upload permitted media to Roblox, then enter its numeric asset ID here.",128)
    local assetBox=NX.uiInput(assetCard,"Numeric Roblox image/audio asset ID",""); assetBox.Position=UDim2.fromOffset(12,48)
    local assetRow=make("Frame",{BackgroundTransparency=1,Position=UDim2.new(0,12,1,-38),Size=UDim2.new(1,-24,0,30)},assetCard); list(assetRow,7,Enum.FillDirection.Horizontal)
    uiAction(assetRow,"SET BACKGROUND",.48,function()
        local id=trim(assetBox.Text)
        if not id:match("^%d+$") then toast("Enter a numeric Roblox image asset ID","warn"); return end
        S.backgroundAsset=id
        local image=main:FindFirstChild("NOVAUserBackground")
        if not image then image=make("ImageLabel",{Name="NOVAUserBackground",BackgroundTransparency=1,Size=UDim2.fromScale(1,1),ImageTransparency=.78,ScaleType=Enum.ScaleType.Crop,ZIndex=0},main) end
        image.Image="rbxassetid://"..id; mainGradient.Transparency=NumberSequence.new(.35)
        saveSoon(); toast("Roblox background asset applied","ok")
    end)
    uiAction(assetRow,"SET THEME SOUND",.48,function()
        local id=trim(assetBox.Text)
        if not id:match("^%d+$") then toast("Enter a numeric Roblox audio asset ID","warn"); return end
        local theme=S.novaTheme or "Golden"; soundSettings.ids[theme]=id
        S.themeSoundIds=soundSettings.ids; saveSoon()
        toast("Audio asset assigned to "..theme,"ok")
    end)
    local historyCard=card(NX.openverseS,"SAVED & RECENT MEDIA","Favorites and recent Openverse selections are stored locally in your UI settings.",116)
    local historyText=uiLabel(historyCard,"",60,10,C.muted); historyText.Position=UDim2.fromOffset(12,46)
    local function refreshMediaHistory()
        local lines={}
        for _,key in ipairs(S.openverseFavorites) do local v=S.openverseFavoriteDetails[key]; lines[#lines+1]="• "..tostring(v and v.title or key) end
        if #lines==0 then lines[1]="No saved media yet." end
        if #S.openverseRecent>0 then lines[#lines+1]="Recent: "..table.concat((function() local t={}; for i=1,math.min(4,#S.openverseRecent) do t[#t+1]=tostring(S.openverseRecent[i].title or "Media") end; return t end)()," • ") end
        historyText.Text=table.concat(lines,"\n"):sub(1,850)
    end
    refreshMediaHistory()
    local historyRow=make("Frame",{BackgroundTransparency=1,Position=UDim2.new(0,12,1,-34),Size=UDim2.new(1,-24,0,28)},historyCard); list(historyRow,8,Enum.FillDirection.Horizontal)
    uiAction(historyRow,"REFRESH",.5,function() refreshMediaHistory() end)
    uiAction(historyRow,"CLEAR RECENTS",.5,function() table.clear(S.openverseRecent); saveSoon(); refreshMediaHistory() end)
end

-- Hidden RIVALS toolkit: local UI utilities only; no cheats, data collection or bypasses.
do
    addInfoCard(NX.rivalsS,"RIVALS • UNIVERSAL TOOLKIT","Unlocked tools operate locally on this interface and do not modify game mechanics.",72)
    local builder=card(NX.rivalsS,"UI BUILDER","Create a simple local panel preview.",92)
    uiAction(builder,"CREATE SAMPLE PANEL",1,function()
        local sample=make("Frame",{Size=UDim2.new(1,-24,0,62),BackgroundColor3=C.panel,BorderSizePixel=0,LayoutOrder=NX.nextOrder()},NX.rivalsS); round(sample,9); accentStroke(sample,.35,1)
        uiLabel(sample,"CUSTOM UI PANEL • local preview",46,13,C.text).Position=UDim2.fromOffset(12,12)
    end).Position=UDim2.fromOffset(12,48)
    local paletteCard=card(NX.rivalsS,"COLOR ENGINE","Generate a small palette from the selected accent.",100)
    uiAction(paletteCard,"GENERATE PALETTE",1,function()
        local colors={C.accent,C.accent:Lerp(Color3.new(1,1,1),.25),C.accent:Lerp(Color3.new(0,0,0),.25),C.panel}
        local txt={}; for _,c in ipairs(colors) do txt[#txt+1]=("#%02X%02X%02X"):format(math.floor(c.R*255),math.floor(c.G*255),math.floor(c.B*255)) end
        local fn=setclipboard or toclipboard; if type(fn)=="function" then pcall(fn,table.concat(txt,"\n")) end
        toast("Palette generated"..(type(fn)=="function" and " and copied" or ""), "ok")
    end).Position=UDim2.fromOffset(12,48)
    local fpsCard=card(NX.rivalsS,"FPS MONITOR","Live client frame-rate estimate.",80)
    local fpsLabel=uiLabel(fpsCard,"FPS: measuring...",24,13,C.accent); fpsLabel.Position=UDim2.fromOffset(12,48)
    local fpsElapsed,fpsFrames=0,0
    track(NX.RunService.RenderStepped:Connect(function(dt)
        if not alive or not fpsLabel.Parent or not fpsCard.Visible then return end
        fpsElapsed+=dt; fpsFrames+=1
        if fpsElapsed>=1 then fpsLabel.Text=("FPS: %d"):format(math.floor(fpsFrames/fpsElapsed+.5)); fpsElapsed=0; fpsFrames=0 end
    end))
    local organizer=card(NX.rivalsS,"WORKSPACE ORGANIZER","Save a named local workspace note in settings.",112)
    local noteBox=NX.uiInput(organizer,"Workspace note",S.rivalsWorkspaceNote or ""); noteBox.Position=UDim2.fromOffset(12,48)
    uiAction(organizer,"SAVE NOTE",1,function() S.rivalsWorkspaceNote=short(noteBox.Text,160); saveSoon(); toast("Workspace note saved","ok") end).Position=UDim2.new(0,12,1,-40)
    local quick=card(NX.rivalsS,"QUICK ACTIONS","Jump to existing product sections.",100)
    local quickRow=make("Frame",{BackgroundTransparency=1,Position=UDim2.fromOffset(12,48),Size=UDim2.new(1,-24,0,32)},quick); list(quickRow,5,Enum.FillDirection.Horizontal)
    for _,dest in ipairs({"Home","NOVA Creator","NOVA LAB","OPENVERSE"}) do uiAction(quickRow,dest,.24,function() switch(dest) end) end
    local template=card(NX.rivalsS,"SCRIPT TEMPLATE STUDIO","Creates a harmless starter template for editing; it does not execute code.",145)
    local templateOut=make("TextBox",{Position=UDim2.fromOffset(12,48),Size=UDim2.new(1,-24,0,58),BackgroundColor3=C.panel,
        Text="-- Local Luau template\nlocal function main()\n    print(\"Hello from NEXUS NOVA\")\nend\n\nmain()",
        TextColor3=C.text,Font=Enum.Font.Code,TextSize=11,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,
        TextYAlignment=Enum.TextYAlignment.Top,ClearTextOnFocus=false,MultiLine=true},template); round(templateOut,8); pad(templateOut,7,7,5,5)
    uiAction(template,"COPY TEMPLATE",1,function() local fn=setclipboard or toclipboard; if type(fn)=="function" then pcall(fn,templateOut.Text); toast("Template copied","ok") else toast("Clipboard API unavailable","warn") end end).Position=UDim2.new(0,12,1,-38)
    local inspector=card(NX.rivalsS,"UI INSPECTOR","Count visible GUI objects and report the active window size.",82)
    local inspectOut=uiLabel(inspector,"Not inspected yet.",24,11,C.muted); inspectOut.Position=UDim2.fromOffset(12,48)
    uiAction(inspector,"INSPECT GUI",1,function()
        local count=0; for _,o in ipairs(gui:GetDescendants()) do if o:IsA("GuiObject") and o.Visible then count+=1 end end
        inspectOut.Text=("Visible GuiObjects: %d • window: %dx%d"):format(count,root.AbsoluteSize.X,root.AbsoluteSize.Y)
    end).Position=UDim2.new(0,12,1,-36)
end

-- Home unlock panel. Client-side phrase is a convenience gate, not secure authentication.
do
    local unlock=card(NX.homeS,"UNLOCK HIDDEN FEATURES","Enter the local feature phrase to reveal the RIVALS tab.",104)
    local codeBox=NX.uiInput(unlock,"Access phrase", ""); codeBox.Position=UDim2.fromOffset(12,48)
    local unlockButton=uiAction(unlock,"UNLOCK",1,function()
        if string.upper(trim(codeBox.Text))~="RIVALS" then toast("Incorrect phrase","warn"); return end
        S.rivalsUnlocked=true
        if not tabs["RIVALS"] then
            tab("RIVALS","")
            tabs["RIVALS"].btn.Visible=(S.mode=="NOVA")
            tween(tabs["RIVALS"].btn,.28,{BackgroundColor3=C.accent},Enum.EasingStyle.Back)
            task.delay(.32,function() if tabs["RIVALS"] and tabs["RIVALS"].btn.Parent then paint(tabs["RIVALS"].btn,C.panel) end end)
            toast("RIVALS unlocked","ok")
        else
            tabs["RIVALS"].btn.Visible=(S.mode=="NOVA")
            toast("RIVALS already unlocked","info")
        end
        codeBox.Text=""
    end)
    unlockButton.Position=UDim2.new(0,12,1,-40)
end

-- (disabled) old multilingual startup overlay: the Stage 19 hub launcher is the only launcher now.
if false then
    local languages={
      ["Русский"]={start="ЗАПУСТИТЬ",welcome="Добро пожаловать в NEXUS NOVA"},
      ["English"]={start="START",welcome="Welcome to NEXUS NOVA"},
      ["Español"]={start="INICIAR",welcome="Bienvenido a NEXUS NOVA"},
      ["Português"]={start="INICIAR",welcome="Bem-vindo ao NEXUS NOVA"},
      ["Türkçe"]={start="BAŞLAT",welcome="NEXUS NOVA'ya hoş geldiniz"},
      ["العربية"]={start="ابدأ",welcome="مرحباً بك في NEXUS NOVA"},
      ["Deutsch"]={start="STARTEN",welcome="Willkommen bei NEXUS NOVA"}
    }
    local overlay=make("Frame",{Name="NEXUS_NOVA_Startup",Size=UDim2.fromScale(1,1),BackgroundColor3=C.bg,
        BackgroundTransparency=.04,ZIndex=200},gui)
    local panel=make("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),
        Size=UDim2.new(.82,0,0,250),BackgroundColor3=C.panel,BorderSizePixel=0,ZIndex=201},overlay); round(panel,16); accentStroke(panel,.25,1.5)
    local welcome=make("TextLabel",{BackgroundTransparency=1,Position=UDim2.fromOffset(14,18),Size=UDim2.new(1,-28,0,38),
        Text="Welcome to NEXUS NOVA",TextColor3=C.text,Font=Enum.Font.GothamBold,TextSize=20,TextWrapped=true,ZIndex=202},panel)
    local langNames={"Русский","English","Español","Português","Türkçe","العربية","Deutsch"}
    local selected=(type(S.language)=="string" and languages[S.language]) and S.language or "English"
    local start
    local langRow=make("Frame",{BackgroundTransparency=1,Position=UDim2.fromOffset(12,70),Size=UDim2.new(1,-24,0,112),ZIndex=202},panel)
    local grid=Instance.new("UIGridLayout"); grid.CellSize=UDim2.new(.32,0,0,32); grid.CellPadding=UDim2.fromOffset(5,5); grid.Parent=langRow
    local langButtons={}
    for _,name in ipairs(langNames) do
        local b=button(langRow,name,UDim2.new(.32,0,0,32),nil,C.tile,10); b.ZIndex=203; langButtons[name]=b
        b.Activated:Connect(function() selected=name; welcome.Text=languages[name].welcome; start.Text=languages[name].start end)
    end
    start=button(panel,"START",UDim2.new(1,-24,0,40),UDim2.new(0,12,1,-54),C.accent,13); start.ZIndex=203
    start.Activated:Connect(function()
        S.language=selected; saveSoon()
        if selected=="العربية" then welcome.TextXAlignment=Enum.TextXAlignment.Right else welcome.TextXAlignment=Enum.TextXAlignment.Center end
        local tw=NX.TweenService:Create(overlay,TweenInfo.new(.22),{BackgroundTransparency=1}); tw:Play()
        task.delay(.24,function() if overlay.Parent then overlay:Destroy() end end)
    end)
    welcome.Text=languages[selected].welcome; start.Text=languages[selected].start
end


------------------------------------------------------------------ STAGE 3: Trends filters, Stash and Console
-- Filters operate only on cards already loaded into the Trends page.
do
    local filterState = {kind="All", key="Any", universal=false, verified=false, hidePatched=false, minViews=0, sort="Views"}
    local filterNames = {kind={"All","Free","Paid"}, key={"Any","With key","No key"}, minViews={0,1000,10000,100000}, sort={"Views","Likes","Newest","A-Z"}}
    local filterPanel = make("Frame", {Name="TrendFilters", LayoutOrder=8, Size=UDim2.new(1,0,0,104), BackgroundColor3=C.panel, BorderSizePixel=0}, trendS)
    round(filterPanel,10); pad(filterPanel,8,8,7,7); list(filterPanel,5)
    local filterTop = make("Frame", {Size=UDim2.new(1,0,0,30), BackgroundTransparency=1, LayoutOrder=1}, filterPanel)
    list(filterTop,5,Enum.FillDirection.Horizontal)
    local filterButtons={}
    local function applyTrendFilters()
        local items={}
        for _,c in ipairs(trendS:GetChildren()) do
            if c:GetAttribute("NexusTrendResult") then
                items[#items+1]=c
                local paid=c:GetAttribute("TrendPaid")==true
                local hasKey=c:GetAttribute("TrendHasKey")==true
                local universal=c:GetAttribute("TrendUniversal")==true
                local verified=c:GetAttribute("TrendVerified")==true
                local patched=c:GetAttribute("TrendPatched")==true
                local views=tonumber(c:GetAttribute("TrendViews")) or 0
                local show=(filterState.kind=="All" or (filterState.kind=="Paid" and paid) or (filterState.kind=="Free" and not paid))
                show=show and (filterState.key=="Any" or (filterState.key=="With key" and hasKey) or (filterState.key=="No key" and not hasKey))
                show=show and (not filterState.universal or universal) and (not filterState.verified or verified)
                show=show and (not filterState.hidePatched or not patched) and views>=filterState.minViews
                c.Visible=show
            end
        end
        table.sort(items,function(a,b)
            if filterState.sort=="A-Z" then
                return tostring(a:GetAttribute("TrendTitle") or ""):lower()<tostring(b:GetAttribute("TrendTitle") or ""):lower()
            end
            local sortKey=filterState.sort=="Likes" and "TrendLikes" or (filterState.sort=="Newest" and "TrendCreated" or "TrendViews")
            return (tonumber(a:GetAttribute(sortKey)) or 0)>(tonumber(b:GetAttribute(sortKey)) or 0)
        end)
        for i,c in ipairs(items) do c.LayoutOrder=1000+i end
    end
    local function cycleButton(parent,key,label,values,initial,width)
        local initialText=label..": "..(key=="minViews" and (initial==0 and "0" or (tostring(initial/1000).."K")) or tostring(initial))
        local b=button(parent,initialText,UDim2.new(width,-4,0,28),nil,C.tile,9)
        pcall(function() b:SetAttribute("NexusOriginalText",initialText) end)
        b.TextWrapped=true; b.TextScaled=true
        b.Activated:Connect(function()
            local idx=1; for i,v in ipairs(values) do if v==filterState[key] then idx=i break end end
            filterState[key]=values[idx%#values+1]
            local displayValue=key=="minViews" and (filterState.minViews==0 and "0" or (tostring(filterState.minViews/1000).."K")) or tostring(filterState[key])
            b.Text=label..": "..displayValue
            pcall(function() b:SetAttribute("NexusOriginalText",b.Text) end)
            applyTrendFilters()
        end)
        return b
    end
    cycleButton(filterTop,"kind","Type",filterNames.kind,"All",.31)
    cycleButton(filterTop,"key","Key",filterNames.key,"Any",.31)
    cycleButton(filterTop,"minViews","Min views",filterNames.minViews,0,.31)
    local filterBottom=make("Frame",{Size=UDim2.new(1,0,0,30),BackgroundTransparency=1,LayoutOrder=2},filterPanel); list(filterBottom,5,Enum.FillDirection.Horizontal)
    local function toggleFilter(key,label)
        local b=button(filterBottom,label..": OFF",UDim2.new(.23,-4,0,28),nil,C.tile,9)
        pcall(function() b:SetAttribute("NexusOriginalText",label..": OFF") end)
        b.Activated:Connect(function() filterState[key]=not filterState[key]; b.Text=label..(filterState[key] and ": ON" or ": OFF"); pcall(function() b:SetAttribute("NexusOriginalText",b.Text) end); applyTrendFilters() end)
    end
    toggleFilter("universal","Universal"); toggleFilter("verified","Verified"); toggleFilter("hidePatched","Hide patched")
    cycleButton(filterBottom,"sort","Sort",filterNames.sort,"Views",.24)
    track(trendS.ChildAdded:Connect(function(child)
        task.defer(function()
            if alive and child and child.Parent==trendS and child:GetAttribute("NexusTrendResult") then applyTrendFilters() end
        end)
    end))
end

-- Persistent personal script stash. Filesystem calls are guarded and have no side effects on startup.
NX.STASH_FILE="NEXUS_X_NOVA_stash.json"
local stashData={folders={"General"},scripts={},autostart={}}
function NX.stashRead()
    if type(isfile)~="function" or type(readfile)~="function" then return end
    pcall(function() if isfile(NX.STASH_FILE) then local d=HttpService:JSONDecode(readfile(NX.STASH_FILE)); if type(d)=="table" then
        if type(d.folders)=="table" then stashData.folders=d.folders end
        if type(d.scripts)=="table" then stashData.scripts=d.scripts end
        if type(d.autostart)=="table" then stashData.autostart=d.autostart end
    end end end)
end
function NX.stashWrite()
    if type(writefile)~="function" then toast("File saving is unavailable","error"); return false end
    local ok=pcall(function() writefile(NX.STASH_FILE,HttpService:JSONEncode(stashData)) end)
    if not ok then toast("Could not save Stash","error") end
    return ok
end
NX.stashRead()
do
    card(NX.stashS,"Stash • My scripts","Save your own Luau snippets, organize them, and manage auto-start entries",70)
    local nameBox=make("TextBox",{LayoutOrder=2,Size=UDim2.new(1,0,0,36),BackgroundColor3=C.panel,Text="",PlaceholderText="Script name",TextColor3=C.text,PlaceholderColor3=C.muted,Font=Enum.Font.Gotham,TextSize=12,ClearTextOnFocus=false,BorderSizePixel=0},NX.stashS); round(nameBox,8)
    local folderBox=make("TextBox",{LayoutOrder=3,Size=UDim2.new(1,0,0,34),BackgroundColor3=C.panel,Text="General",PlaceholderText="Folder",TextColor3=C.text,PlaceholderColor3=C.muted,Font=Enum.Font.Gotham,TextSize=12,ClearTextOnFocus=false,BorderSizePixel=0},NX.stashS); round(folderBox,8)
    local codeBox=make("TextBox",{LayoutOrder=4,Size=UDim2.new(1,0,0,150),BackgroundColor3=C.panel,Text="",PlaceholderText="Paste your Luau code here",TextColor3=C.text,PlaceholderColor3=C.muted,Font=Enum.Font.Code,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,TextWrapped=false,ClearTextOnFocus=false,MultiLine=true,BorderSizePixel=0},NX.stashS); round(codeBox,8); pad(codeBox,8,8,7,7)
    local actionRow=make("Frame",{LayoutOrder=5,Size=UDim2.new(1,0,0,36),BackgroundTransparency=1},NX.stashS); list(actionRow,6,Enum.FillDirection.Horizontal)
    local saveBtn=button(actionRow,"SAVE",UDim2.new(.32,-4,0,34),nil,C.accent,11)
    local folderBtn=button(actionRow,"NEW FOLDER",UDim2.new(.32,-4,0,34),nil,C.tile,10)
    local clearBtn=button(actionRow,"CLEAR",UDim2.new(.32,-4,0,34),nil,C.tile,10)
    local autoLabel=make("TextLabel",{LayoutOrder=6,Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1,Text="Auto-start list: empty (manual confirmation required)",TextColor3=C.muted,Font=Enum.Font.Gotham,TextSize=11,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left},NX.stashS)
    local stashList=make("Frame",{LayoutOrder=7,Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1},NX.stashS); list(stashList,7)
    local function refreshStash()
        for _,v in ipairs(stashList:GetChildren()) do NX.forgetCard(v); v:Destroy() end
        local autoNames={}; for nm,enabled in pairs(stashData.autostart) do if enabled then autoNames[#autoNames+1]=nm end end
        table.sort(autoNames); autoLabel.Text="Auto-start list (manual start): "..(#autoNames>0 and table.concat(autoNames,", ") or "empty")
        for i,item in ipairs(stashData.scripts) do
            if type(item)=="table" and type(item.name)=="string" and type(item.code)=="string" then
                local f=card(stashList,item.name,"Folder: "..tostring(item.folder or "General"),78)
                local run=button(f,"RUN",UDim2.new(0,43,0,27),UDim2.new(1,-183,.5,-13),C.accent,9)
                local edit=button(f,"EDIT",UDim2.new(0,43,0,27),UDim2.new(1,-137,.5,-13),C.panel,9)
                local copy=button(f,"COPY",UDim2.new(0,43,0,27),UDim2.new(1,-91,.5,-13),C.panel,9)
                local auto=button(f,stashData.autostart[item.name] and "AUTO*" or "AUTO",UDim2.new(0,47,0,27),UDim2.new(1,-43,.5,-13),C.panel,8)
                local del=button(f,"DEL",UDim2.new(0,38,0,25),UDim2.new(1,-222,1,-29),C.panel,8)
                run.Activated:Connect(function() if type(loadstring)~="function" then toast("loadstring unavailable","error"); return end
                    local ok,fn=pcall(loadstring,item.code); if not ok or type(fn)~="function" then toast("Compile error: "..tostring(fn),"error"); return end
                    local ran,err=pcall(fn); if ran then toast("Script ran","ok") else toast("Runtime error: "..tostring(err),"error") end
                end)
                edit.Activated:Connect(function() nameBox.Text=item.name; folderBox.Text=item.folder or "General"; codeBox.Text=item.code; toast("Loaded into editor","info") end)
                copy.Activated:Connect(function() if type(setclipboard)=="function" then local ok=pcall(setclipboard,item.code); toast(ok and "Code copied" or "Copy failed",ok and "ok" or "error") else toast("Clipboard unavailable","warn") end end)
                auto.Activated:Connect(function() stashData.autostart[item.name]=not stashData.autostart[item.name] or nil; NX.stashWrite(); refreshStash() end)
                del.Activated:Connect(function() table.remove(stashData.scripts,i); stashData.autostart[item.name]=nil; NX.stashWrite(); refreshStash() end)
            end
        end
    end
    saveBtn.Activated:Connect(function()
        local n=trim(nameBox.Text); local code=codeBox.Text
        if n=="" or trim(code)=="" then toast("Enter a name and code","warn"); return end
        local found=false; for _,it in ipairs(stashData.scripts) do if it.name==n then it.code=code; it.folder=trim(folderBox.Text)~="" and trim(folderBox.Text) or "General"; found=true end end
        if not found then table.insert(stashData.scripts,{name=n,code=code,folder=trim(folderBox.Text)~="" and trim(folderBox.Text) or "General"}) end
        NX.stashWrite(); refreshStash(); toast("Saved to Stash","ok")
    end)
    folderBtn.Activated:Connect(function() local f=trim(folderBox.Text); if f=="" then toast("Enter a folder name","warn"); return end
        for _,v in ipairs(stashData.folders) do if v==f then toast("Folder already exists","info"); return end end
        table.insert(stashData.folders,f); NX.stashWrite(); toast("Folder created","ok") end)
    clearBtn.Activated:Connect(function() nameBox.Text=""; codeBox.Text=""; toast("Editor cleared","info") end)
    refreshStash()
end

-- Console: bounded log view, guarded LogService subscription, runner and game diagnostics.
do
    card(NX.consoleS,"Console • Logs & runner","Local diagnostics and a manual Luau runner. Nothing runs automatically.",68)
    local logHolder=make("Frame",{LayoutOrder=2,Size=UDim2.new(1,0,0,150),BackgroundColor3=C.panel,BorderSizePixel=0},NX.consoleS); round(logHolder,9)
    local logScroll2=make("ScrollingFrame",{Size=UDim2.new(1,-8,1,-8),Position=UDim2.fromOffset(4,4),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y},logHolder); list(logScroll2,3)
    local consoleLines={}; local function consoleLog(message,kind)
        local color=kind==Enum.MessageType.MessageError and C.error or (kind==Enum.MessageType.MessageWarning and C.warn or C.text)
        local label=make("TextLabel",{Size=UDim2.new(1,-5,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,Font=Enum.Font.Code,TextSize=10,TextColor3=color,Text=tostring(message)},logScroll2)
        consoleLines[#consoleLines+1]=label
        while #consoleLines>120 do local old=table.remove(consoleLines,1); if old then old:Destroy() end end
    end
    local lastConsoleErrorAt=0
    local logServiceOk,logService=pcall(function() return game:GetService("LogService") end)
    if logServiceOk and logService then
        local ok,conn=pcall(function() return logService.MessageOut:Connect(function(message,messageType)
            if alive then
                consoleLog(message,messageType)
                if messageType==Enum.MessageType.MessageError and not tostring(message):find("[NEXUS]",1,true) then
                    smartFixRecord("Delta Console",message,"runtime")
                    if os.clock()-lastConsoleErrorAt>3 then
                        lastConsoleErrorAt=os.clock()
                        toast("Console error captured: "..short(message,72),"error",function()
                            if type(ENV.__NEXUS_OPEN_SMARTFIX)=="function" then ENV.__NEXUS_OPEN_SMARTFIX() end
                        end)
                    end
                end
            end
        end) end)
        if ok and conn then track(conn) end
    end
    local logActions=make("Frame",{LayoutOrder=3,Size=UDim2.new(1,0,0,34),BackgroundTransparency=1},NX.consoleS); list(logActions,6,Enum.FillDirection.Horizontal)
    local clearLog=button(logActions,"CLEAR LOG",UDim2.new(.48,0,0,32),nil,C.tile,10)
    local copyLog=button(logActions,"COPY LOG",UDim2.new(.48,0,0,32),nil,C.tile,10)
    clearLog.Activated:Connect(function() for _,v in ipairs(consoleLines) do if v then v:Destroy() end end; table.clear(consoleLines) end)
    copyLog.Activated:Connect(function() local out={}; for _,v in ipairs(consoleLines) do if v and v.Parent then out[#out+1]=v.Text end end
        if type(setclipboard)=="function" then local ok=pcall(setclipboard,table.concat(out,"\n")); toast(ok and "Console copied" or "Copy failed",ok and "ok" or "error") else toast("Clipboard unavailable","warn") end end)
    local runner=make("TextBox",{LayoutOrder=4,Size=UDim2.new(1,0,0,112),BackgroundColor3=C.panel,Text="",PlaceholderText="Enter Luau code to run manually",TextColor3=C.text,PlaceholderColor3=C.muted,Font=Enum.Font.Code,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,TextWrapped=false,ClearTextOnFocus=false,MultiLine=true,BorderSizePixel=0},NX.consoleS); round(runner,8); pad(runner,8,8,7,7)
    local runBtn=button(NX.consoleS,"RUN CODE",UDim2.new(1,0,0,36),nil,C.accent,12); runBtn.LayoutOrder=5
    local historyLabel=make("TextLabel",{LayoutOrder=6,Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1,Text="History: empty",TextColor3=C.muted,Font=Enum.Font.Code,TextSize=10,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left},NX.consoleS)
    local history={}; runBtn.Activated:Connect(function()
        local code=runner.Text; if trim(code)=="" then toast("Enter code first","warn"); return end
        table.insert(history,1,code); while #history>10 do table.remove(history) end
        historyLabel.Text="History:\n"..table.concat((function() local t={} for i,v in ipairs(history) do t[i]=i..") "..short(v,70) end return t end)(),"\n")
        if type(loadstring)~="function" then consoleLog("loadstring unavailable",Enum.MessageType.MessageError); toast("loadstring unavailable","error"); return end
        local ok,fn,compileErr=pcall(loadstring,code)
        if not ok or type(fn)~="function" then consoleLog("Compile error: "..tostring(compileErr or fn),Enum.MessageType.MessageError); toast("Compile error","error"); return end
        local ran,err=pcall(fn); if ran then consoleLog("Execution completed",Enum.MessageType.MessageOutput); toast("Code ran","ok") else consoleLog("Runtime error: "..tostring(err),Enum.MessageType.MessageError); toast("Runtime error","error") end
    end)
    local info=make("TextLabel",{LayoutOrder=7,Size=UDim2.new(1,0,0,46),BackgroundColor3=C.panel,TextColor3=C.muted,Font=Enum.Font.Code,TextSize=11,TextWrapped=true,Text="Game info: loading…",BorderSizePixel=0},NX.consoleS); round(info,8)
    local frames=0; local fps=0; local elapsed=0
    track(NX.RunService.Heartbeat:Connect(function(dt) if not alive or not info.Parent then return end; frames+=1; elapsed+=dt
        if elapsed>=1 then fps=frames/elapsed; frames=0; elapsed=0
            local ping="--"; pcall(function() ping=tostring(math.floor(NX.Stats.Network.ServerStatsItem["Data Ping"]:GetValue())).." ms" end)
            info.Text=string.format("PlaceId: %s  •  Players: %d/%d  •  FPS: %d  •  Ping: %s",tostring(game.PlaceId),#Players:GetPlayers(),Players.MaxPlayers,math.floor(fps),ping)
        end
    end))
end


------------------------------------------------------------------
-- STAGE III: Quick Tools and Session Info
-- Read-only session details and explicit clipboard actions.
do
    local function copyText(value, label)
        local payload = tostring(value or "")
        if payload == "" then toast(label .. ": nothing to copy", "warn"); return end
        local copied = false
        if type(setclipboard) == "function" then copied = pcall(setclipboard, payload) end
        if not copied and type(toclipboard) == "function" then copied = pcall(toclipboard, payload) end
        if copied then toast(label .. " copied", "ok")
        else toast("Clipboard API unavailable in this executor", "warn") end
    end

    addInfoCard(NX.quickToolsS, "QUICK TOOLS", "Useful one-tap actions for your current Roblox session.", 76)
    local placeCard = card(NX.quickToolsS, "COPY PLACE ID", "Copy the current experience PlaceId.", 86)
    local placeBtn = button(placeCard, "COPY", UDim2.new(0, 88, 0, 32),
        UDim2.new(1, -101, 0, 43), C.panel, 12)
    placeBtn.Activated:Connect(function() copyText(game.PlaceId, "PlaceId") end)

    local jobCard = card(NX.quickToolsS, "COPY SERVER JOB ID", "Copy this server's JobId. It may be empty in Studio or private test sessions.", 86)
    local jobBtn = button(jobCard, "COPY", UDim2.new(0, 88, 0, 32),
        UDim2.new(1, -101, 0, 43), C.panel, 12)
    jobBtn.Activated:Connect(function()
        if game.JobId == "" then toast("This session has no public JobId", "warn")
        else copyText(game.JobId, "JobId") end
    end)

    local userCard = card(NX.quickToolsS, "COPY PLAYER DETAILS", "Copy your username, display name, UserId and current experience.", 92)
    local userBtn = button(userCard, "COPY", UDim2.new(0, 88, 0, 32),
        UDim2.new(1, -101, 0, 48), C.panel, 12)
    userBtn.Activated:Connect(function()
        copyText(string.format("Username: %s\nDisplayName: %s\nUserId: %s\nPlaceId: %s",
            player.Name, player.DisplayName, player.UserId, game.PlaceId), "Player details")
    end)

    local refreshCard = card(NX.quickToolsS, "REFRESH SESSION", "Refresh the live session information shown in the Session Info tab.", 78)
    local refreshBtn = button(refreshCard, "REFRESH", UDim2.new(0, 88, 0, 32),
        UDim2.new(1, -101, 0, 39), C.panel, 12)
    local refreshSessionInfo
    refreshBtn.Activated:Connect(function()
        if refreshSessionInfo then refreshSessionInfo(); toast("Session information refreshed", "ok") end
    end)

    addInfoCard(NX.sessionInfoS, "SESSION INFO", "Live, read-only information about this client and the current server.", 76)
    local infoCard = card(NX.sessionInfoS, "CURRENT SESSION", "Press Refresh to update these values.", 198)
    local infoLabel = make("TextLabel", {
        Position = UDim2.new(0, 13, 0, 38), Size = UDim2.new(1, -26, 1, -88),
        BackgroundTransparency = 1, TextColor3 = C.text, Font = Enum.Font.Code,
        TextSize = 12, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top, Text = "Loading session information…"
    }, infoCard)
    refreshSessionInfo = function()
        local pingText = "Unavailable"
        pcall(function()
            pingText = tostring(math.floor(NX.Stats.Network.ServerStatsItem["Data Ping"]:GetValue())) .. " ms"
        end)
        local job = game.JobId ~= "" and game.JobId or "Unavailable"
        infoLabel.Text = string.format(
            "Player: %s (@%s)\nUserId: %s\nPlaceId: %s\nJobId: %s\nPlayers: %d / %d\nPing: %s",
            player.DisplayName, player.Name, tostring(player.UserId), tostring(game.PlaceId),
            job, #Players:GetPlayers(), Players.MaxPlayers, pingText)
    end
    local infoRefresh = button(infoCard, "REFRESH INFO", UDim2.new(0, 112, 0, 28),
        UDim2.new(1, -125, 1, -36), C.panel, 11)
    infoRefresh.Activated:Connect(refreshSessionInfo)
    refreshSessionInfo()
end


------------------------------------------------------------------ NEXUS 6.1 PROTOTYPE: Scripts workspace + five new quality-of-life systems
-- These are local UI utilities. They reuse the existing search, collection and settings models.
do
    addInfoCard(NX.scriptsS,"SCRIPTS WORKSPACE","A focused hub for discovery, saved scripts and personal collections.",76)
    local intro=card(NX.scriptsS,"DISCOVER & ORGANIZE","Trends is for live discovery. Scripts is your workspace for reviewing and organizing results.",92)
    local actions=make("Frame",{BackgroundTransparency=1,Position=UDim2.fromOffset(12,47),Size=UDim2.new(1,-24,0,34)},intro)
    local trendsJump=button(actions,"OPEN TRENDS",UDim2.new(.32,-4,1,0),nil,C.accent,10)
    local stashJump=button(actions,"OPEN STASH",UDim2.new(.32,-4,1,0),UDim2.new(.34,0,0,0),C.tile,10)
    local collectionsJump=button(actions,"COLLECTIONS",UDim2.new(.32,-4,1,0),UDim2.new(.68,0,0,0),C.tile,10)
    trendsJump.Activated:Connect(function() switch("Trends") end)
    stashJump.Activated:Connect(function() switch("Stash") end)
    collectionsJump.Activated:Connect(function() switch("Collections") end)

    -- Feature 1: quick command palette with live filtering across available pages.
    local palette=card(NX.scriptsS,"COMMAND PALETTE","Search a destination and jump there instantly.",128)
    local paletteQuery=make("TextBox",{Position=UDim2.fromOffset(12,44),Size=UDim2.new(1,-24,0,32),BackgroundColor3=C.panel,Text="",PlaceholderText="Search pages and tools…",TextColor3=C.text,PlaceholderColor3=C.muted,Font=Enum.Font.Gotham,TextSize=12,ClearTextOnFocus=false,BorderSizePixel=0},palette); round(paletteQuery,8); pad(paletteQuery,9,8,0,0)
    local paletteResults=make("Frame",{Position=UDim2.fromOffset(12,82),Size=UDim2.new(1,-24,0,34),BackgroundTransparency=1},palette)
    local destinations={"Home","Library","Trends","Scripts","Performance","Settings","OPENVERSE","Nova Emotes","Collections","Stash","Console","Quick Tools","Session Info"}
    local function renderPalette()
        for _,child in ipairs(paletteResults:GetChildren()) do child:Destroy() end
        local q=string.lower(trim(paletteQuery.Text)); local shown=0
        for _,dest in ipairs(destinations) do
            if q=="" or string.lower(dest):find(q,1,true) then
                shown+=1
                local b=button(paletteResults,dest,UDim2.new(1,0,0,30),UDim2.fromOffset(0,(shown-1)*34),C.tile,10)
                b.TextXAlignment=Enum.TextXAlignment.Left
                b.Activated:Connect(function() if pages[dest] then switch(dest) end end)
                if shown>=3 then break end
            end
        end
        paletteResults.Size=UDim2.new(1,-24,0,math.max(30,shown*34))
        palette.Size=UDim2.new(1,0,0,math.max(128,92+math.max(30,shown*34)))
    end
    track(paletteQuery:GetPropertyChangedSignal("Text"):Connect(renderPalette)); renderPalette()

    -- Feature 2: local workspace presets (theme, language, texture and motion).
    local presets=card(NX.scriptsS,"WORKSPACE PRESETS","Apply a balanced visual profile without changing API credentials.",128)
    local presetNames={"NOVA Studio","Focus","Low Effects","Creator"}
    local presetRow=make("Frame",{BackgroundTransparency=1,Position=UDim2.fromOffset(12,48),Size=UDim2.new(1,-24,0,34)},presets)
    for i,name in ipairs(presetNames) do
        local b=button(presetRow,name,UDim2.new(.25,-5,1,0),UDim2.new((i-1)*.25,0,0,0),C.tile,9)
        b.TextWrapped=true
        b.Activated:Connect(function()
            if name=="NOVA Studio" then NX.setTheme(math.min(11,#NX.THEMES)); S.animations=true; S.lowEffects=false; S.textureEnabled=true; S.textureStrength=.28
            elseif name=="Focus" then NX.setTheme(1); S.animations=false; S.lowEffects=true; S.textureEnabled=false
            elseif name=="Low Effects" then NX.setTheme(8); S.animations=false; S.lowEffects=true; S.textureEnabled=false; S.glow=false
            else NX.setTheme(18); S.animations=true; S.lowEffects=false; S.textureEnabled=true; S.textureStrength=.18 end
            saveSoon(); if refreshTexture then pcall(refreshTexture) end
            toast(name.." preset applied","ok")
        end)
    end

    -- Feature 3: session bookmarks with local persistence and clipboard export.
    S.sessionBookmarks=type(S.sessionBookmarks)=="table" and S.sessionBookmarks or {}
    local bookmarks=card(NX.scriptsS,"SESSION BOOKMARKS","Save useful PlaceId / JobId pairs locally for later reference.",160)
    local bookmarkList=make("Frame",{BackgroundTransparency=1,Position=UDim2.fromOffset(12,42),Size=UDim2.new(1,-24,0,70)},bookmarks); list(bookmarkList,4)
    local function refreshBookmarks()
        for _,child in ipairs(bookmarkList:GetChildren()) do child:Destroy() end
        for i,item in ipairs(S.sessionBookmarks) do
            if i>3 then break end
            local line=make("TextLabel",{Size=UDim2.new(1,0,0,20),BackgroundColor3=C.panel,Text=string.format("%s • %s",tostring(item.placeId),string.sub(tostring(item.jobId or "No JobId"),1,24)),TextColor3=C.muted,Font=Enum.Font.Code,TextSize=9,TextXAlignment=Enum.TextXAlignment.Left},bookmarkList); round(line,5)
        end
        if #S.sessionBookmarks==0 then make("TextLabel",{Size=UDim2.new(1,0,0,20),BackgroundTransparency=1,Text="No saved sessions yet.",TextColor3=C.muted,Font=Enum.Font.Gotham,TextSize=10},bookmarkList) end
    end
    local saveBookmark=button(bookmarks,"SAVE CURRENT SESSION",UDim2.new(.58,-4,0,30),UDim2.new(0,12,1,-38),C.accent,9)
    local copyBookmark=button(bookmarks,"COPY LATEST",UDim2.new(.36,-4,0,30),UDim2.new(.64,4,1,-38),C.tile,9)
    saveBookmark.Activated:Connect(function()
        table.insert(S.sessionBookmarks,1,{placeId=game.PlaceId,jobId=game.JobId,createdAt=os.time(),gameName=tostring(game.Name)})
        while #S.sessionBookmarks>10 do table.remove(S.sessionBookmarks) end
        saveSoon(); refreshBookmarks(); toast("Session bookmarked","ok")
    end)
    copyBookmark.Activated:Connect(function()
        local item=S.sessionBookmarks[1]; if not item then toast("No bookmark to copy","warn"); return end
        local payload=string.format("PlaceId: %s\nJobId: %s",tostring(item.placeId),tostring(item.jobId or ""))
        local ok=false; if type(setclipboard)=="function" then ok=pcall(setclipboard,payload) elseif type(toclipboard)=="function" then ok=pcall(toclipboard,payload) end
        toast(ok and "Bookmark copied" or "Clipboard unavailable",ok and "ok" or "warn")
    end)
    refreshBookmarks()

    -- Saved script index: compact two-column cards, searchable by name, game and notes.
    local indexCard=card(NX.scriptsS,"SAVED SCRIPT INDEX","Your personal collection, shown as responsive rounded widgets.",190)
    local indexQuery=make("TextBox",{Position=UDim2.fromOffset(12,44),Size=UDim2.new(1,-24,0,30),BackgroundColor3=C.panel,Text="",PlaceholderText="Filter saved scripts…",TextColor3=C.text,PlaceholderColor3=C.muted,Font=Enum.Font.Gotham,TextSize=11,ClearTextOnFocus=false,BorderSizePixel=0},indexCard); round(indexQuery,8); pad(indexQuery,8,7,0,0)
    local indexGrid=make("Frame",{Position=UDim2.fromOffset(12,82),Size=UDim2.new(1,-24,0,90),BackgroundTransparency=1},indexCard)
    local indexLayout=Instance.new("UIGridLayout"); indexLayout.CellSize=UDim2.new(.5,-5,0,76); indexLayout.CellPadding=UDim2.fromOffset(8,7); indexLayout.SortOrder=Enum.SortOrder.LayoutOrder; indexLayout.Parent=indexGrid
    local function renderSavedIndex()
        for _,child in ipairs(indexGrid:GetChildren()) do if child~=indexLayout then child:Destroy() end end
        local q=string.lower(trim(indexQuery.Text)); local count=0
        for i,item in ipairs(S.collections or {}) do
            if type(item)=="table" and type(item.name)=="string" then
                local hay=string.lower(item.name.." "..tostring(item.note or "").." "..tostring(item.category or ""))
                if q=="" or hay:find(q,1,true) then
                    count+=1
                    if count<=6 then
                        local tile=make("Frame",{BackgroundColor3=C.tile,BorderSizePixel=0,LayoutOrder=count},indexGrid); round(tile,10); accentStroke(tile,.88,1)
                        make("TextLabel",{Position=UDim2.fromOffset(9,7),Size=UDim2.new(1,-18,0,18),BackgroundTransparency=1,Text=item.name,TextColor3=C.text,Font=Enum.Font.GothamBold,TextSize=10,TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd},tile)
                        make("TextLabel",{Position=UDim2.fromOffset(9,27),Size=UDim2.new(1,-18,0,18),BackgroundTransparency=1,Text=short(tostring(item.note or item.category or "No description"),48),TextColor3=C.muted,Font=Enum.Font.Gotham,TextSize=9,TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd},tile)
                        local open=button(tile,"OPEN",UDim2.new(0,48,0,22),UDim2.new(1,-57,1,-27),C.panel,8)
                        open.Activated:Connect(function() switch("Collections") end)
                    end
                end
            end
        end
        if count==0 then make("TextLabel",{Size=UDim2.new(1,0,0,24),BackgroundTransparency=1,Text="No saved scripts match this filter.",TextColor3=C.muted,Font=Enum.Font.Gotham,TextSize=10},indexGrid) end
        indexGrid.Size=UDim2.new(1,-24,0,math.max(76,math.ceil(math.min(count,6)/2)*83))
        indexCard.Size=UDim2.new(1,0,0,math.max(190,130+math.ceil(math.min(count,6)/2)*83))
    end
    track(indexQuery:GetPropertyChangedSignal("Text"):Connect(renderSavedIndex)); renderSavedIndex()

    -- Stage 8: expanded, read-only UI Health Check. No permanent polling is added.
    local diagnostics=card(NX.scriptsS,"UI HEALTH CHECK","Deep, on-demand checks for UI, Library, Auto-Execute, layout and runtime resources.",250)
    local diagText=make("TextLabel",{Position=UDim2.fromOffset(12,42),Size=UDim2.new(1,-24,0,154),BackgroundTransparency=1,Text="Ready to inspect.",TextColor3=C.muted,Font=Enum.Font.Code,TextSize=9,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top},diagnostics)
    local diagButton=button(diagnostics,"RUN FULL CHECK",UDim2.new(0,128,0,28),UDim2.new(0,12,1,-36),C.tile,9)
    local diagCopy=button(diagnostics,"COPY REPORT",UDim2.new(0,112,0,28),UDim2.new(1,-124,1,-36),C.panel,9)
    local lastHealthReport=""
    local function runHealthCheck()
        local results, failures, warnings = {}, 0, 0
        local function add(label, ok, detail, warning)
            local status = ok and "PASS" or (warning and "WARN" or "FAIL")
            if not ok then if warning then warnings+=1 else failures+=1 end end
            results[#results+1]=status.."  "..label.." — "..tostring(detail)
        end
        local pageCount, objectCount, cardCount = 0, 0, 0
        for name,pg in pairs(pages) do
            if pg and pg.Parent then pageCount+=1 else add("Page "..tostring(name),false,"missing or unparented") end
        end
        if gui and gui.Parent then objectCount=#gui:GetDescendants(); add("ScreenGui",true,"mounted") else add("ScreenGui",false,"not mounted") end
        for _,entry in ipairs(cards) do if entry.f and entry.f.Parent then cardCount+=1 end end
        add("Navigation pages",pageCount>0,""..pageCount.." mounted")
        add("Card registry",cardCount>0,""..cardCount.." live cards")
        add("Active page",current~=nil and pages[current]~=nil,""..tostring(current))
        add("Viewport",gui and gui.AbsoluteSize.X>0 and gui.AbsoluteSize.Y>0,""..(gui and math.floor(gui.AbsoluteSize.X) or 0).."×"..(gui and math.floor(gui.AbsoluteSize.Y) or 0))
        add("Lifecycle",alive==true,"alive="..tostring(alive))
        add("Tracked connections",#NX.conns>=0,#NX.conns.." tracked")
        add("File APIs",type(readfile)=="function" and type(writefile)=="function",type(readfile)=="function" and type(writefile)=="function" and "read/write available" or "some file APIs unavailable",true)
        add("loadstring",type(loadstring)=="function",type(loadstring)=="function" and "available" or "unavailable",true)
        local autoCount, missingAuto, ids, duplicateIds, urls, duplicateUrls = 0,0,{},0,{},0
        for _,item in ipairs(userLibrary or {}) do
            if type(item)=="table" then
                local id=tostring(item.id or "")
                if id=="" then missingAuto+=1 elseif ids[id] then duplicateIds+=1 else ids[id]=true end
                local url=string.lower(trim(tostring(item.url or "")))
                if url~="" then if urls[url] then duplicateUrls+=1 else urls[url]=true end end
                if item.autoExecute==true then
                    autoCount+=1
                    if type(item.code)~="string" or trim(item.code)=="" then missingAuto+=1 end
                end
            end
        end
        add("Library entries",#(userLibrary or {})<=500,#(userLibrary or {}).." / 500")
        add("Auto-Execute entries",autoCount<=10,autoCount.." enabled (limit 10)",autoCount>10)
        add("Auto-Execute source",missingAuto==0,missingAuto.." invalid IDs or enabled entries without local code")
        add("Duplicate Library IDs",duplicateIds==0,duplicateIds)
        add("Duplicate Library URLs",duplicateUrls==0,duplicateUrls,duplicateUrls>0)
        add("Detached windows",true,(function() local n=0 for _ in pairs(NX.detachedCardWindows) do n+=1 end return n end)().." open")
        add("Message center",type(S.messageCenter)=="table",""..(type(S.messageCenter)=="table" and #S.messageCenter or 0).." stored")
        add("Collections",type(S.collections)=="table",""..(type(S.collections)=="table" and #S.collections or 0).." entries")
        local report="NEXUS X NOVA — UI HEALTH CHECK\n"..os.date("%Y-%m-%d %H:%M:%S").."\nUI objects: "..objectCount.."\n\n"..table.concat(results,"\n").."\n\nSummary: "..failures.." failures, "..warnings.." warnings\n"
        lastHealthReport=report
        diagText.Text="Objects: "..objectCount.." • Pages: "..pageCount.." • Cards: "..cardCount.."\nLibrary: "..#(userLibrary or {}).." • Auto: "..autoCount.."\nDetached: "..(function() local n=0 for _ in pairs(NX.detachedCardWindows) do n+=1 end return n end)().." • Connections: "..#NX.conns.."\n"..failures.." FAIL • "..warnings.." WARN\n"..table.concat(results,"\n")
        addLog(failures>0 and "warn" or "info","UI Health Check: "..failures.." failures, "..warnings.." warnings")
        return report
    end
    diagButton.Activated:Connect(runHealthCheck)
    diagCopy.Activated:Connect(function()
        if lastHealthReport=="" then toast("Run the health check first","warn"); return end
        local ok=false
        if type(setclipboard)=="function" then ok=pcall(setclipboard,lastHealthReport) elseif type(toclipboard)=="function" then ok=pcall(toclipboard,lastHealthReport) end
        toast(ok and "Health report copied" or "Clipboard unavailable",ok and "ok" or "warn")
    end)

    -- Feature 5: favorites/recent activity summary with one-tap navigation.
    local activity=card(NX.scriptsS,"PERSONAL ACTIVITY","A compact overview of your saved workspace data.",112)
    local activityText=make("TextLabel",{Position=UDim2.fromOffset(12,42),Size=UDim2.new(1,-24,0,38),BackgroundTransparency=1,Text="",TextColor3=C.muted,Font=Enum.Font.Gotham,TextSize=11,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left},activity)
    local refreshActivity=button(activity,"REFRESH",UDim2.new(0,96,0,27),UDim2.new(1,-108,1,-34),C.tile,9)
    local function updateActivity()
        local favorites=0; for _,v in pairs(S.favorites or {}) do if v then favorites+=1 end end
        activityText.Text=string.format("Favorites: %d   •   Collections: %d   •   Session bookmarks: %d",favorites,#(S.collections or {}),#(S.sessionBookmarks or {}))
    end
    refreshActivity.Activated:Connect(updateActivity); updateActivity()

    -- Collection audit: read-only report for duplicates and incomplete metadata.
    local audit=card(NX.scriptsS,"COLLECTION AUDIT","Find repeated URLs and entries that need a title, game or description.",142)
    local auditSummary=make("TextLabel",{Position=UDim2.fromOffset(12,42),Size=UDim2.new(1,-24,0,42),BackgroundTransparency=1,Text="Run an audit to inspect your saved entries.",TextColor3=C.muted,Font=Enum.Font.Code,TextSize=10,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left},audit)
    local auditRun=button(audit,"SCAN COLLECTIONS",UDim2.new(.55,-4,0,28),UDim2.new(0,12,1,-36),C.tile,9)
    local auditCopy=button(audit,"COPY REPORT",UDim2.new(.36,-4,0,28),UDim2.new(.64,4,1,-36),C.panel,9)
    local auditReport=""
    auditRun.Activated:Connect(function()
        local seen,duplicates,missingTitle,missingInfo={},0,0,0
        local total=0
        for _,entry in ipairs(S.collections or {}) do
            if type(entry)=="table" then
                total+=1
                local url=string.lower(trim(tostring(entry.url or "")))
                if url~="" then if seen[url] then duplicates+=1 else seen[url]=true end end
                if trim(tostring(entry.name or ""))=="" then missingTitle+=1 end
                if trim(tostring(entry.note or entry.category or ""))=="" then missingInfo+=1 end
            end
        end
        auditReport=string.format("NEXUS collection audit\nEntries: %d\nDuplicate URLs: %d\nMissing titles: %d\nMissing notes/categories: %d",total,duplicates,missingTitle,missingInfo)
        auditSummary.Text=string.format("Entries: %d • Duplicate URLs: %d\nMissing titles: %d • Missing notes/categories: %d",total,duplicates,missingTitle,missingInfo)
    end)
    auditCopy.Activated:Connect(function()
        if auditReport=="" then toast("Run the collection scan first","warn"); return end
        local ok=false; if type(setclipboard)=="function" then ok=pcall(setclipboard,auditReport) elseif type(toclipboard)=="function" then ok=pcall(toclipboard,auditReport) end
        toast(ok and "Audit report copied" or "Clipboard unavailable",ok and "ok" or "warn")
    end)

    -- Keyboard shortcut: Ctrl+K / Meta+K opens the Scripts command palette.
    track(UserInputService.InputBegan:Connect(function(input,processed)
        if processed or not alive then return end
        local modifier=UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
            or UserInputService:IsKeyDown(Enum.KeyCode.LeftMeta) or UserInputService:IsKeyDown(Enum.KeyCode.RightMeta)
        if modifier and input.KeyCode==Enum.KeyCode.K then
            switch("Scripts")
            task.defer(function() if paletteQuery and paletteQuery.Parent then paletteQuery:CaptureFocus() end end)
        end
    end))
end

-- 6.1 PROTOTYPE source launch cards: one-tap routing to each existing provider integration.
do
    local sources=card(NX.scriptsS,"SEARCH PROVIDERS","Choose a provider to continue in the unified Trends search panel.",112)
    local row=make("Frame",{BackgroundTransparency=1,Position=UDim2.fromOffset(12,46),Size=UDim2.new(1,-24,0,42)},sources)
    local providers={
        {name="ScriptBlox",detail="Public search and trending",source="ScriptBlox"},
        {name="RScripts",detail="API-backed search and filters",source="RScripts"},
        {name="RBX",detail="RBX Scripts provider",source="RBX"}
    }
    for i,provider in ipairs(providers) do
        local item=provider
        local b=button(row,item.name,UDim2.new(1/3,-6,1,0),UDim2.new((i-1)/3,0,0,0),C.tile,10)
        b.Activated:Connect(function()
            if item.source=="RBX" then
                toast("RBX provider is available in Trends when its API integration is configured","info")
            end
            switch("Trends")
            if selectedSearchSource then selectedSearchSource=item.source end
            if NX.refreshSearchSourceButtons then pcall(NX.refreshSearchSourceButtons) end
        end)
        b:SetAttribute("ProviderDescription",item.detail)
    end
end

-- Mode switching keeps one shared UI/data model and swaps the navigation set.
NX.modeNexusTabs = {Home=true, Library=true, Trends=true, Scripts=true, Performance=true, Settings=true, ["SMART FIX"]=true, Log=true, Stash=true, Console=true,
    Collections=true, ["OPENVERSE"]=true, ["Quick Tools"]=true, ["Session Info"]=true}
NX.modeNovaTabs = {Home=true, Trends=true, Scripts=true, Stash=true, Settings=true, Collections=true, Visuals=true, ["Walk FX"]=true, ["World FX"]=true, ["OPENVERSE"]=true, ["Nova Emotes"]=true, ["NOVA Creator"]=true,
    ["NOVA Tools"]=true, ["NOVA CREATOR TUTORIAL"]=true, ["NOVA LAB"]=true, ["Quick Tools"]=true, ["Session Info"]=true, Log=true, RIVALS=S.rivalsUnlocked==true}
NX.modeTransitionToken = 0
NX.activeModeOverlay = nil
function NX.applyMode(mode, animate)
    NX.modeTransitionToken += 1
    local myModeToken = NX.modeTransitionToken
    if NX.activeModeOverlay and NX.activeModeOverlay.Parent then NX.activeModeOverlay:Destroy() end
    NX.activeModeOverlay = nil
    local previousMode = S.mode
    local nextMode = mode == "NOVA" and "NOVA" or "NEXUS"
    if nextMode == "NEXUS" and NX.stopNovaFxForMode then pcall(NX.stopNovaFxForMode) end
    if previousMode == nextMode and animate then return end
    local remembered = nextMode == "NOVA" and S.modePageNova or S.modePageNexus
    NX.modeNovaTabs.RIVALS = S.rivalsUnlocked == true
    local allowed = nextMode == "NOVA" and NX.modeNovaTabs or NX.modeNexusTabs
    S.mode = nextMode
    for name, item in pairs(tabs) do item.btn.Visible = allowed[name] == true end
    if nextMode == "NOVA" then
        NX.applyNovaTheme(S.novaTheme)
    else
        NX.setTheme(S.nexusTheme or NX.novaOriginalTheme or 1)
    end
    paint(modeBtn, nextMode == "NEXUS" and C.accent or C.tile)
    paint(modeNovaBtn, nextMode == "NOVA" and C.accent or C.tile)
    modeBtn.TextColor3 = nextMode == "NEXUS" and C.text or C.muted
    modeNovaBtn.TextColor3 = nextMode == "NOVA" and C.text or C.muted
    if not pages[remembered] or not allowed[remembered] then
        remembered = nextMode == "NOVA" and "NOVA Creator" or "Home"
    end
    if animate and S.animations and not S.lowEffects then
        modeBtn.Rotation=-90
        tween(modeBtn,.24,{Rotation=0},Enum.EasingStyle.Back)
        local overlay = make("Frame", {Name="ModeTransition", BackgroundTransparency=1, Size=UDim2.fromScale(1,1),
            ZIndex=80, ClipsDescendants=true}, main)
        NX.activeModeOverlay = overlay
        local left = make("Frame", {BackgroundColor3=C.panel, BorderSizePixel=0, Size=UDim2.new(.5,0,1,0),
            Position=UDim2.new(-.5,0,0,0), ZIndex=81}, overlay)
        local right = make("Frame", {BackgroundColor3=C.panel, BorderSizePixel=0, Size=UDim2.new(.5,0,1,0),
            Position=UDim2.new(1,0,0,0), ZIndex=81}, overlay)
        local inLeft = NX.TweenService:Create(left, TweenInfo.new(.16, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {Position=UDim2.new(0,0,0,0)})
        local inRight = NX.TweenService:Create(right, TweenInfo.new(.16, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {Position=UDim2.new(.5,0,0,0)})
        inLeft:Play(); inRight:Play()
        task.delay(.17, function()
            if not alive or myModeToken ~= NX.modeTransitionToken or not overlay.Parent then return end
            switch(remembered)
            local outLeft = NX.TweenService:Create(left, TweenInfo.new(.2, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {Position=UDim2.new(-.5,0,0,0)})
            local outRight = NX.TweenService:Create(right, TweenInfo.new(.2, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {Position=UDim2.new(1,0,0,0)})
            outLeft:Play(); outRight:Play()
            task.delay(.22, function()
                if overlay.Parent then overlay:Destroy() end
                if NX.activeModeOverlay == overlay then NX.activeModeOverlay=nil end
            end)
        end)
        winScale.Scale = .97
        tween(winScale, .32, {Scale=1}, Enum.EasingStyle.Back)
        root.Rotation = nextMode == "NOVA" and -1 or 1
        tween(root, .3, {Rotation=0}, Enum.EasingStyle.Quart)
    else
        switch(remembered)
    end
    NX.refreshTabs()
    saveSoon()
end
modeBtn.Activated:Connect(function() NX.applyMode("NEXUS", true) end)
modeNovaBtn.Activated:Connect(function() NX.applyMode("NOVA", true) end)

-- Edge dock: collapse off-screen to a narrow handle and restore with a tap.
local dockHandle = button(gui, "›", UDim2.new(0, 26, 0, 112), UDim2.new(0, 0, .5, -56), C.accent, 14)
dockHandle.Visible = false
dockHandle.ZIndex = 100
NX.docked = false
NX.dockDragState = nil
function NX.setDocked(value)
    NX.docked = value
    if value then
        S.dockOffset = math.clamp(tonumber(S.dockOffset) or .5,.1,.9)
        if S.dockPreference == "random" then
            S.dockSide = (math.random(1,2)==1) and "left" or "right"
        elseif S.dockPreference == "left" or S.dockPreference == "right" then
            S.dockSide = S.dockPreference
        end
        if S.dockSide ~= "left" and S.dockSide ~= "right" then S.dockSide = "left" end
        local y = math.clamp(tonumber(S.dockOffset) or .5, .1, .9)
        dockHandle.Text = S.dockSide == "left" and "›" or "‹"
        dockHandle.Position = S.dockSide == "left" and UDim2.new(0, 0, y, -56) or UDim2.new(1, -26, y, -56)
        dockHandle.Visible = true
        tween(root, .35, {Position = S.dockSide == "left" and UDim2.new(-.43,0,.5,0) or UDim2.new(1.43,0,.5,0)}, Enum.EasingStyle.Quint)
        task.delay(.36,function() if NX.docked then root.Visible=false end end)
    else
        root.Visible=true; root.Position = S.dockSide == "left" and UDim2.new(-.43,0,.5,0) or UDim2.new(1.43,0,.5,0)
        tween(root,.35,{Position=UDim2.fromScale(.5,.5)},Enum.EasingStyle.Quint)
        dockHandle.Visible=false
    end
    saveSoon()
end
dockBtn.Activated:Connect(function() NX.setDocked(true) end)
dockHandle.Activated:Connect(function() if not NX.dockDragState or not NX.dockDragState.moved then NX.setDocked(false) end end)

------------------------------------------------------------------ LOG page
do
    local row = make("Frame", {LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1}, NX.logScroll)
    make("TextLabel", {BackgroundTransparency = 1, Size = UDim2.new(1, -90, 1, 0), Text = "Event log", TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left}, row)
    local clear = button(row, "Clear", UDim2.new(0, 80, 0, 30), UDim2.new(1, -80, 0, 2), C.panel, 12)
    clear.Activated:Connect(function()
        for _, l in ipairs(NX.logItems) do l:Destroy() end
        table.clear(NX.logItems)
    end)
end

------------------------------------------------------------------ tabs
tab("Home", ""); tab("Library", ""); tab("Trends", ""); tab("Scripts", ""); tab("Performance", ""); tab("Settings", ""); tab("Messages", ""); tab("SMART FIX", ""); tab("Log", "")
tab("NOVA Creator", ""); tab("Collections", ""); tab("Visuals", ""); tab("Walk FX", ""); tab("World FX", ""); tab("Nova Emotes", ""); tab("NOVA Tools", "")
tab("NOVA CREATOR TUTORIAL", ""); tab("NOVA LAB", ""); tab("OPENVERSE", ""); tab("Stash", ""); tab("Console", ""); tab("Quick Tools", ""); tab("Session Info", "")

-- Stage 4 page labels: translated tab captions for the two new NOVA pages.
NX.stage4TabNames={
 EN={ ["Walk FX"]="Walk FX",["World FX"]="World FX",Scripts="Scripts" },
 RU={ ["Walk FX"]="Эффекты ходьбы",["World FX"]="Эффекты мира",Scripts="Скрипты" },
 UK={ ["Walk FX"]="Ефекти ходьби",["World FX"]="Ефекти світу",Scripts="Скрипти" },
 ES={ ["Walk FX"]="Efectos al andar",["World FX"]="Efectos del mundo",Scripts="Scripts" },
 FR={ ["Walk FX"]="Effets de marche",["World FX"]="Effets du monde",Scripts="Scripts" },
 DE={ ["Walk FX"]="Geh-Effekte",["World FX"]="Welteffekte",Scripts="Skripte" },
 PT={ ["Walk FX"]="Efeitos ao andar",["World FX"]="Efeitos do mundo",Scripts="Scripts" },
 TR={ ["Walk FX"]="Yürüme efektleri",["World FX"]="Dünya efektleri",Scripts="Komut dosyaları" }
}

-- Stage 5 labels for the new NOVA page.
NX.stage3TabNames={
 EN={["Quick Tools"]="Quick Tools",["Session Info"]="Session Info"},
 RU={["Quick Tools"]="Быстрые инструменты",["Session Info"]="Информация о сессии"},
 UK={["Quick Tools"]="Швидкі інструменти",["Session Info"]="Інформація про сесію"},
 ES={["Quick Tools"]="Herramientas rápidas",["Session Info"]="Info de sesión"},
 FR={["Quick Tools"]="Outils rapides",["Session Info"]="Infos de session"},
 DE={["Quick Tools"]="Schnellwerkzeuge",["Session Info"]="Sitzungsinfo"},
 PT={["Quick Tools"]="Ferramentas rápidas",["Session Info"]="Info da sessão"},
 TR={["Quick Tools"]="Hızlı araçlar",["Session Info"]="Oturum bilgisi"}
}

NX.stage5TabNames={
 EN={ ["Nova Emotes"]="Nova Emotes", ["OPENVERSE"]="OPENVERSE", ["Quick Tools"]="Quick Tools" },
 RU={ ["Nova Emotes"]="Эмоции Nova", ["OPENVERSE"]="ПОИСК OPENVERSE" },
 UK={ ["Nova Emotes"]="Емоції Nova", ["OPENVERSE"]="ПОШУК OPENVERSE" },
 ES={ ["Nova Emotes"]="Emotes Nova", ["OPENVERSE"]="BUSCAR OPENVERSE" },
 FR={ ["Nova Emotes"]="Emotes Nova", ["OPENVERSE"]="RECHERCHE OPENVERSE" },
 DE={ ["Nova Emotes"]="Nova-Emotes", ["OPENVERSE"]="OPENVERSE-SUCHE" },
 PT={ ["Nova Emotes"]="Emotes Nova", ["OPENVERSE"]="PESQUISA OPENVERSE" },
 TR={ ["Nova Emotes"]="Nova Duyguları", ["OPENVERSE"]="OPENVERSE ARAMA" }
}

onAccent(NX.refreshTabs)

-- Attach one bounded theme-aware click listener to each existing button.
function NX.playThemeClick()
    if not soundSettings or not soundSettings.enabled or not alive then return end
    local theme=S.novaTheme or "Golden"
    local id=tostring(soundSettings.ids[theme] or "")
    if id=="" or not id:match("^%d+$") then return end
    if activeClickSound then pcall(function() activeClickSound:Stop(); activeClickSound:Destroy() end); activeClickSound=nil end
    local snd=Instance.new("Sound")
    snd.Name="NEXUS_ThemeClick"; snd.SoundId="rbxassetid://"..id
    snd.Volume=math.clamp(tonumber(soundSettings.volume) or .35,0,1); snd.Parent=gui
    activeClickSound=snd
    snd.Ended:Connect(function() if activeClickSound==snd then activeClickSound=nil end; snd:Destroy() end)
    snd:Play()
    task.delay(3,function() if snd.Parent then if activeClickSound==snd then activeClickSound=nil end; snd:Destroy() end end)
end
for _,object in ipairs(gui:GetDescendants()) do
    if object:IsA("TextButton") then track(object.Activated:Connect(NX.playThemeClick)) end
end

-- Responsive layout: keep the header, navigation and content separated on narrow screens.
function NX.updateThemeGrid()
    if not NX.themeCard or not NX.themeHolder or not NX.themeGrid then return end
    local width = math.max(100, NX.themeHolder.AbsoluteSize.X)
    local columns = math.clamp(math.floor((width + 7) / 111), 1, 4)
    local cellWidth = math.floor((width - (columns - 1) * 7) / columns)
    NX.themeGrid.CellSize = UDim2.new(0, cellWidth, 0, 34)
    local rows = math.ceil(#NX.THEMES / columns)
    local contentHeight = rows * 34 + math.max(0, rows - 1) * 7
    NX.themeHolder.Size = UDim2.new(1, -26, 0, contentHeight)
    NX.themeCard.Size = UDim2.new(1, 0, 0, contentHeight + 62)
end

function NX.updateResponsiveLayout()
    if not root.Parent then return end
    local narrow = root.AbsoluteSize.X < 520
    local sideW = narrow and 118 or 132
    sidebar.Size = UDim2.new(0, sideW, 1, 0)
    pagesFrame.Position = UDim2.new(0, sideW + 12, 0, 0)
    pagesFrame.Size = UDim2.new(1, -(sideW + 12), 1, 0)
    versionLabel.Visible = not narrow
    brand.TextSize = narrow and 19 or 22
    for _, item in pairs(tabs) do
        item.btn.TextSize = narrow and 11 or 12
    end
    task.defer(NX.updateThemeGrid)
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(NX.updateResponsiveLayout)
task.defer(NX.updateResponsiveLayout)

------------------------------------------------------------------ dragging
function NX.draggable(handle, target)
    local st = {moved = false}
    local dragging, dragInput, startPos, startCenter = false, nil, nil, nil
    handle.InputBegan:Connect(function(input)
        local t = input.UserInputType
        if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
            dragging = true; dragInput = input; st.moved = false
            startPos = input.Position
            startCenter = target.AbsolutePosition + target.AbsoluteSize * target.AnchorPoint
        end
    end)
    track(UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input == dragInput then
            local d = input.Position - startPos
            if d.Magnitude > 6 then st.moved = true end
            if st.moved then
                local vp = gui.AbsoluteSize
                target.Position = UDim2.fromOffset(
                    math.clamp(startCenter.X + d.X, 30, vp.X - 30),
                    math.clamp(startCenter.Y + d.Y, 30, vp.Y - 30)
                )
            end
        end
    end))
    track(UserInputService.InputEnded:Connect(function(input)
        if dragging and (input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1) then dragging = false end
    end))
    return st
end


-- Touch/mouse draggable dock handle; release snaps it to the nearest screen edge.
do
    local dockDrag = NX.draggable(dockHandle, dockHandle)
    NX.dockDragState = dockDrag
    track(UserInputService.InputEnded:Connect(function(input)
        if not NX.docked then return end
        if dockDrag.moved and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            task.defer(function()
                if not alive or not dockHandle.Parent then return end
                local viewport = gui.AbsoluteSize
                local centerX = dockHandle.AbsolutePosition.X + dockHandle.AbsoluteSize.X/2
                S.dockSide = centerX < viewport.X/2 and "left" or "right"
                S.dockPreference = S.dockSide
                local y = (dockHandle.AbsolutePosition.Y + dockHandle.AbsoluteSize.Y/2) / math.max(1,viewport.Y)
                S.dockOffset = math.clamp(y,.1,.9)
                dockHandle.Text = S.dockSide=="left" and "›" or "‹"
                dockHandle.Position = S.dockSide=="left" and UDim2.new(0,0,S.dockOffset,-56) or UDim2.new(1,-26,S.dockOffset,-56)
                saveSoon()
            end)
        end
    end))
end

------------------------------------------------------------------ mini button + open/close
local mini = button(gui, "N", UDim2.new(0, 58, 0, 58),
    UDim2.new(tonumber(S.miniPositionX) or .92, 0, tonumber(S.miniPositionY) or .78, 0), C.accent, 23)
mini.Name = "NexusGlassToggle"
mini.AnchorPoint = Vector2.new(.5, .5)
mini.Visible = false
mini.BackgroundColor3 = C.panel
mini.BackgroundTransparency = .18
mini.TextColor3 = C.text
mini.TextStrokeTransparency = .82
mini.ZIndex = 80
do
    local c = mini:FindFirstChildOfClass("UICorner")
    if c then c.CornerRadius = UDim.new(1, 0) end
    local glassStroke = mini:FindFirstChildOfClass("UIStroke")
    if not glassStroke then glassStroke = Instance.new("UIStroke"); glassStroke.Parent = mini end
    glassStroke.Name = "NexusGlassStroke"
    glassStroke.Color = C.accent
    glassStroke.Thickness = 1.7
    glassStroke.Transparency = .12
    local gradient = Instance.new("UIGradient")
    gradient.Name = "NexusGlassGradient"
    gradient.Rotation = 35
    gradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255,255,255)),
        ColorSequenceKeypoint.new(.48, C.accent),
        ColorSequenceKeypoint.new(1, C.panel)
    })
    gradient.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, .68),
        NumberSequenceKeypoint.new(.5, .82),
        NumberSequenceKeypoint.new(1, .56)
    })
    gradient.Parent = mini
    local shine = Instance.new("Frame")
    shine.Name = "GlassHighlight"
    shine.BackgroundColor3 = Color3.new(1,1,1)
    shine.BackgroundTransparency = .82
    shine.BorderSizePixel = 0
    shine.Size = UDim2.new(.58,0,.18,0)
    shine.Position = UDim2.new(.21,0,.13,0)
    shine.ZIndex = mini.ZIndex + 1
    shine.Parent = mini
    local shineCorner = Instance.new("UICorner")
    shineCorner.CornerRadius = UDim.new(1,0)
    shineCorner.Parent = shine
    onAccent(function()
        mini.BackgroundColor3 = C.panel
        glassStroke.Color = C.accent
        gradient.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255,255,255)),
            ColorSequenceKeypoint.new(.48, C.accent),
            ColorSequenceKeypoint.new(1, C.panel)
        })
    end)
end

NX.isOpen = true
NX.openCloseToken = 0
local menuHomePosition = UDim2.fromScale(.5, .5)
NX.miniHomePosition = mini.Position
NX.menuAnimationNames = {
    "Soft Zoom", "Slide Up", "Slide Left", "Slide Right", "Rotate In",
    "Spring Pop", "Elastic Drop", "Quick Zoom", "Flip Tilt", "Fade Scale"
}
function NX.playMenuTransition(opening)
    if not alive or not root.Parent then return end
    if not S.animations or S.lowEffects then
        root.Position = menuHomePosition
        root.Rotation = 0
        winScale.Scale = math.clamp(tonumber(S.uiScale) or 1, .65, 1.15)
        if not opening then root.Visible = false end
        return
    end
    local index = math.clamp(math.floor(tonumber(S.menuAnimation) or 6), 1, 10)
    local baseScale = math.clamp(tonumber(S.uiScale) or 1, .65, 1.15)
    local startPosition, startRotation, startScale = menuHomePosition, 0, baseScale
    local duration, style, direction = .28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out
    if index == 1 then startScale = baseScale * .84
    elseif index == 2 then startPosition = menuHomePosition + UDim2.fromOffset(0, 90)
    elseif index == 3 then startPosition = menuHomePosition + UDim2.fromOffset(-110, 0)
    elseif index == 4 then startPosition = menuHomePosition + UDim2.fromOffset(110, 0)
    elseif index == 5 then startScale = baseScale * .82; startRotation = opening and -9 or 9
    elseif index == 6 then startScale = baseScale * .72; duration = .42; style = Enum.EasingStyle.Back
    elseif index == 7 then startPosition = menuHomePosition + UDim2.fromOffset(0, -75); startScale = baseScale * .9; duration = .48; style = Enum.EasingStyle.Elastic
    elseif index == 8 then startScale = baseScale * .94; duration = .16; style = Enum.EasingStyle.Quint
    elseif index == 9 then startScale = baseScale * .88; startRotation = opening and 14 or -14; duration = .34; style = Enum.EasingStyle.Back
    elseif index == 10 then startPosition = menuHomePosition + UDim2.fromOffset(0, 24); startScale = baseScale * .93 end

    if opening then
        root.Visible = true
        root.Position = startPosition
        root.Rotation = startRotation
        winScale.Scale = startScale
        tween(root, duration, {Position = menuHomePosition, Rotation = 0}, style, direction)
        tween(winScale, duration, {Scale = baseScale}, style, direction)
    else
        local closePosition = menuHomePosition
        local closeRotation = 0
        local closeScale = baseScale * .88
        if index == 2 then closePosition = menuHomePosition + UDim2.fromOffset(0, 65)
        elseif index == 3 then closePosition = menuHomePosition + UDim2.fromOffset(-85, 0)
        elseif index == 4 then closePosition = menuHomePosition + UDim2.fromOffset(85, 0)
        elseif index == 5 or index == 9 then closeRotation = index == 5 and 8 or -12
        elseif index == 7 then closePosition = menuHomePosition + UDim2.fromOffset(0, -55)
        elseif index == 10 then closePosition = menuHomePosition + UDim2.fromOffset(0, 18) end
        tween(root, duration * .72, {Position = closePosition, Rotation = closeRotation}, style, Enum.EasingDirection.In)
        tween(winScale, duration * .72, {Scale = closeScale}, style, Enum.EasingDirection.In)
    end
end

function NX.playFloatingButtonReveal()
    local index = math.clamp(math.floor(tonumber(S.menuAnimation) or 6), 1, 10)
    local miniScale = mini:FindFirstChild("NexusMiniScale")
    if not miniScale then miniScale = Instance.new("UIScale"); miniScale.Name = "NexusMiniScale"; miniScale.Parent = mini end
    mini.Position = NX.miniHomePosition
    mini.Rotation = 0
    miniScale.Scale = 1
    if not S.animations or S.lowEffects then return end
    local startPosition, startRotation, startScale = NX.miniHomePosition, 0, .7
    if index == 2 then startPosition = NX.miniHomePosition + UDim2.fromOffset(0, 34)
    elseif index == 3 then startPosition = NX.miniHomePosition + UDim2.fromOffset(-38, 0)
    elseif index == 4 then startPosition = NX.miniHomePosition + UDim2.fromOffset(38, 0)
    elseif index == 5 then startRotation = -28
    elseif index == 6 then startScale = .35
    elseif index == 7 then startPosition = NX.miniHomePosition + UDim2.fromOffset(0, -38); startScale = .82
    elseif index == 8 then startScale = .84
    elseif index == 9 then startRotation = 85; startScale = .8
    elseif index == 10 then startPosition = NX.miniHomePosition + UDim2.fromOffset(0, 18); startScale = .88 end
    mini.Position, mini.Rotation, miniScale.Scale = startPosition, startRotation, startScale
    tween(mini, .3, {Position = NX.miniHomePosition, Rotation = 0}, Enum.EasingStyle.Back)
    tween(miniScale, .34, {Scale = 1}, Enum.EasingStyle.Back)
end

function NX.setOpen(v)
    if not alive or NX.isOpen == v then return end
    if not v then menuHomePosition = root.Position end -- Preserve the user's dragged window position.
    NX.isOpen = v
    NX.openCloseToken += 1
    local token = NX.openCloseToken
    if v then
        if NX.docked then NX.setDocked(false) end
        mini.Visible = false
        NX.playMenuTransition(true)
    else
        mini.Visible = true
        NX.playFloatingButtonReveal()
        NX.playMenuTransition(false)
        local selectedAnimation = math.clamp(math.floor(tonumber(S.menuAnimation) or 6), 1, 10)
        local delayTime = 0
        if S.animations and not S.lowEffects then
            delayTime = selectedAnimation == 7 and .37 or selectedAnimation == 6 and .32 or selectedAnimation == 9 and .25 or .23
        end
        task.delay(delayTime, function()
            if alive and not NX.isOpen and token == NX.openCloseToken then
                root.Visible = false
                root.Position = menuHomePosition
                root.Rotation = 0
            end
        end)
    end
end

minBtn.Activated:Connect(function() NX.setOpen(false) end)
NX.miniDrag = NX.draggable(mini, mini)
track(UserInputService.InputEnded:Connect(function(input)
    if not alive or not NX.miniDrag.moved then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        task.defer(function()
            if not alive or not mini.Parent then return end
            local viewport = gui.AbsoluteSize
            local px = math.clamp((mini.AbsolutePosition.X + mini.AbsoluteSize.X/2) / math.max(1, viewport.X), .02, .98)
            local py = math.clamp((mini.AbsolutePosition.Y + mini.AbsoluteSize.Y/2) / math.max(1, viewport.Y), .05, .95)
            S.miniPositionX, S.miniPositionY = px, py
            NX.miniHomePosition = mini.Position
            saveSoon()
        end)
    end
end))
mini.Activated:Connect(function() if not NX.miniDrag.moved then NX.setOpen(true) end end)
NX.draggable(header, root)

do -- close needs a second tap
    local armed = false
    closeBtn.Activated:Connect(function()
        if armed then
            if S.animations and not S.lowEffects then
                tween(winScale,.18,{Scale=.82},Enum.EasingStyle.Quart,Enum.EasingDirection.In)
                tween(root,.18,{Rotation=3},Enum.EasingStyle.Quad,Enum.EasingDirection.In)
                task.delay(.2,function() if alive then NX.cleanup() end end)
            else
                NX.cleanup()
            end
            return
        end
        armed = true; closeBtn.Text = "×"; paint(closeBtn, C.error)
        task.delay(2, function()
            if alive then armed = false; closeBtn.Text = "X"; paint(closeBtn, C.tile) end
        end)
    end)
end

track(UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.KeyCode == Enum.KeyCode.RightShift then NX.setOpen(not NX.isOpen) end
end))

------------------------------------------------------------------ stage 2: localization dictionary + native theme textures
-- The language table is key-based; UI strings can be registered through L(key).
NX.LANG = {
 EN={language="Language",texture="Texture overlay",textureStrength="Texture strength",settings="Settings",nexus="Nexus",nova="Nova",home="Home",library="Library",trends="Trends",performance="Performance",collections="Collections",visuals="Visuals",reset="Reset",back="Back",simple="Simple",advanced="Advanced"},
 RU={language="Язык",texture="Текстура интерфейса",textureStrength="Сила текстуры",settings="Настройки",nexus="Нексус",nova="Нова",home="Главная",library="Библиотека",trends="Тренды",performance="Производительность",collections="Коллекции",visuals="Визуалы",reset="Сбросить",back="Назад",simple="Простой",advanced="Продвинутый"},
 UK={language="Мова",texture="Текстура інтерфейсу",textureStrength="Сила текстури",settings="Налаштування",nexus="Nexus",nova="Nova",home="Головна",library="Бібліотека",trends="Тренди",performance="Продуктивність",collections="Колекції",visuals="Візуали",reset="Скинути",back="Назад",simple="Простий",advanced="Просунутий"},
 ES={language="Idioma",texture="Textura de interfaz",textureStrength="Intensidad de textura",settings="Ajustes",nexus="Nexus",nova="Nova",home="Inicio",library="Biblioteca",trends="Tendencias",performance="Rendimiento",collections="Colecciones",visuals="Visuales",reset="Restablecer",back="Atrás",simple="Simple",advanced="Avanzado"},
 FR={language="Langue",texture="Texture de l’interface",textureStrength="Intensité de texture",settings="Paramètres",nexus="Nexus",nova="Nova",home="Accueil",library="Bibliothèque",trends="Tendances",performance="Performances",collections="Collections",visuals="Visuels",reset="Réinitialiser",back="Retour",simple="Simple",advanced="Avancé"},
 DE={language="Sprache",texture="Oberflächentextur",textureStrength="Texturstärke",settings="Einstellungen",nexus="Nexus",nova="Nova",home="Startseite",library="Bibliothek",trends="Trends",performance="Leistung",collections="Sammlungen",visuals="Visuals",reset="Zurücksetzen",back="Zurück",simple="Einfach",advanced="Erweitert"},
 PT={language="Idioma",texture="Textura da interface",textureStrength="Força da textura",settings="Configurações",nexus="Nexus",nova="Nova",home="Início",library="Biblioteca",trends="Tendências",performance="Desempenho",collections="Coleções",visuals="Visuais",reset="Redefinir",back="Voltar",simple="Simples",advanced="Avançado"},
 TR={language="Dil",texture="Arayüz dokusu",textureStrength="Doku gücü",settings="Ayarlar",nexus="Nexus",nova="Nova",home="Ana sayfa",library="Kütüphane",trends="Trendler",performance="Performans",collections="Koleksiyonlar",visuals="Görseller",reset="Sıfırla",back="Geri",simple="Basit",advanced="Gelişmiş"}
}
function NX.L(key)
    local pack=NX.LANG[S.language] or NX.LANG.EN
    return pack[key] or NX.LANG.EN[key] or key
end

-- Live translation pass for the main navigation and commonly used controls.
-- Original text is kept in an attribute so switching languages never translates
-- an already-translated string or damages dynamic labels.
NX.LIVE_TEXT = {
 EN={Home="Home",Library="Library",Trends="Trends",Scripts="Scripts",Performance="Performance",Settings="Settings",["SMART FIX"]="SMART FIX",["NOVA Creator"]="NOVA Creator",Collections="Collections",Visuals="Visuals",["RBX Scripts"]="RBX Scripts",["NOVA Tools"]="NOVA Tools",Log="Log",DOCK="DOCK",RESET="RESET",["DESTROY UI"]="DESTROY UI",["Interface themes"]="Interface themes",["Language / Язык"]="Language",["Texture overlay"]="Texture overlay",["Enable the theme-specific decorative texture"]="Enable the theme-specific decorative texture",["Texture strength"]="Texture strength",["Enter a value from 0 to 0.60"]="Enter a value from 0 to 0.60",About="About",["Simple"]="Simple",["Advanced"]="Advanced"},
 RU={Home="Главная",Library="Библиотека",Trends="Тренды",Scripts="Скрипты",Performance="Производительность",Settings="Настройки",["SMART FIX"]="Умное исправление",["NOVA Creator"]="Nova Creator",Collections="Коллекции",Visuals="Визуалы",["RBX Scripts"]="RBX Scripts",["NOVA Tools"]="Инструменты Nova",Log="Журнал",DOCK="ПАНЕЛЬ",RESET="СБРОС",["DESTROY UI"]="ЗАКРЫТЬ UI",["Interface themes"]="Темы интерфейса",["Language / Язык"]="Язык",["Texture overlay"]="Текстура интерфейса",["Enable the theme-specific decorative texture"]="Включить декоративную текстуру выбранной темы",["Texture strength"]="Сила текстуры",["Enter a value from 0 to 0.60"]="Укажите значение от 0 до 0,60",About="О программе",Simple="Простой",Advanced="Продвинутый"},
 UK={Home="Головна",Library="Бібліотека",Trends="Тренди",Scripts="Скрипти",Performance="Продуктивність",Settings="Налаштування",["SMART FIX"]="Розумне виправлення",["NOVA Creator"]="Nova Creator",Collections="Колекції",Visuals="Візуали",["RBX Scripts"]="RBX Scripts",["NOVA Tools"]="Інструменти Nova",Log="Журнал",DOCK="ПАНЕЛЬ",RESET="СКИНУТИ",["DESTROY UI"]="ЗАКРИТИ UI",["Interface themes"]="Теми інтерфейсу",["Language / Язык"]="Мова",["Texture overlay"]="Текстура інтерфейсу",["Enable the theme-specific decorative texture"]="Увімкнути декоративну текстуру вибраної теми",["Texture strength"]="Сила текстури",["Enter a value from 0 to 0.60"]="Вкажіть значення від 0 до 0,60",About="Про програму",Simple="Простий",Advanced="Розширений"},
 ES={Home="Inicio",Library="Biblioteca",Trends="Tendencias",Scripts="Scripts",Performance="Rendimiento",Settings="Ajustes",["SMART FIX"]="Reparación inteligente",["NOVA Creator"]="Nova Creator",Collections="Colecciones",Visuals="Visuales",["RBX Scripts"]="Scripts RBX",["NOVA Tools"]="Herramientas Nova",Log="Registro",DOCK="ACCESO",RESET="RESTABLECER",["DESTROY UI"]="CERRAR UI",["Interface themes"]="Temas de interfaz",["Language / Язык"]="Idioma",["Texture overlay"]="Textura de interfaz",["Enable the theme-specific decorative texture"]="Activar la textura decorativa del tema",["Texture strength"]="Intensidad de textura",["Enter a value from 0 to 0.60"]="Introduce un valor de 0 a 0,60",About="Acerca de",Simple="Simple",Advanced="Avanzado"},
 FR={Home="Accueil",Library="Bibliothèque",Trends="Tendances",Scripts="Scripts",Performance="Performances",Settings="Paramètres",["SMART FIX"]="Correction intelligente",["NOVA Creator"]="Nova Creator",Collections="Collections",Visuals="Visuels",["RBX Scripts"]="Scripts RBX",["NOVA Tools"]="Outils Nova",Log="Journal",DOCK="DOCK",RESET="RÉINITIALISER",["DESTROY UI"]="FERMER L’UI",["Interface themes"]="Thèmes de l’interface",["Language / Язык"]="Langue",["Texture overlay"]="Texture de l’interface",["Enable the theme-specific decorative texture"]="Activer la texture décorative du thème",["Texture strength"]="Intensité de texture",["Enter a value from 0 to 0.60"]="Saisissez une valeur de 0 à 0,60",About="À propos",Simple="Simple",Advanced="Avancé"},
 DE={Home="Startseite",Library="Bibliothek",Trends="Trends",Scripts="Skripte",Performance="Leistung",Settings="Einstellungen",["SMART FIX"]="Intelligente Reparatur",["NOVA Creator"]="Nova Creator",Collections="Sammlungen",Visuals="Visuals",["RBX Scripts"]="RBX-Skripte",["NOVA Tools"]="Nova-Werkzeuge",Log="Protokoll",DOCK="DOCK",RESET="ZURÜCKSETZEN",["DESTROY UI"]="UI SCHLIESSEN",["Interface themes"]="Oberflächenthemen",["Language / Язык"]="Sprache",["Texture overlay"]="Oberflächentextur",["Enable the theme-specific decorative texture"]="Dekorative Textur des Themas aktivieren",["Texture strength"]="Texturstärke",["Enter a value from 0 to 0.60"]="Wert von 0 bis 0,60 eingeben",About="Info",Simple="Einfach",Advanced="Erweitert"},
 PT={Home="Início",Library="Biblioteca",Trends="Tendências",Scripts="Scripts",Performance="Desempenho",Settings="Configurações",["SMART FIX"]="Correção inteligente",["NOVA Creator"]="Nova Creator",Collections="Coleções",Visuals="Visuais",["RBX Scripts"]="Scripts RBX",["NOVA Tools"]="Ferramentas Nova",Log="Registro",DOCK="DOCK",RESET="REDEFINIR",["DESTROY UI"]="FECHAR UI",["Interface themes"]="Temas da interface",["Language / Язык"]="Idioma",["Texture overlay"]="Textura da interface",["Enable the theme-specific decorative texture"]="Ativar a textura decorativa do tema",["Texture strength"]="Força da textura",["Enter a value from 0 to 0.60"]="Insira um valor de 0 a 0,60",About="Sobre",Simple="Simples",Advanced="Avançado"},
 TR={Home="Ana sayfa",Library="Kütüphane",Trends="Trendler",Scripts="Komut dosyaları",Performance="Performans",Settings="Ayarlar",["SMART FIX"]="Akıllı düzeltme",["NOVA Creator"]="Nova Creator",Collections="Koleksiyonlar",Visuals="Görseller",["RBX Scripts"]="RBX Scriptleri",["NOVA Tools"]="Nova araçları",Log="Kayıtlar",DOCK="DOCK",RESET="SIFIRLA",["DESTROY UI"]="ARAYÜZÜ KAPAT",["Interface themes"]="Arayüz temaları",["Language / Язык"]="Dil",["Texture overlay"]="Arayüz dokusu",["Enable the theme-specific decorative texture"]="Temaya özel dekoratif dokuyu etkinleştir",["Texture strength"]="Doku gücü",["Enter a value from 0 to 0.60"]="0 ile 0,60 arasında değer girin",About="Hakkında",Simple="Basit",Advanced="Gelişmiş"}
}
-- Stage 3 labels: all newly introduced interface strings have language-table entries.
NX.STAGE3_TEXT={
 EN={Stash="Stash",Console="Console",["Stash • My scripts"]="Stash • My scripts",["Console • Logs & runner"]="Console • Logs & runner",["SAVE"]="SAVE",["NEW FOLDER"]="NEW FOLDER",["CLEAR"]="CLEAR",["RUN"]="RUN",["EDIT"]="EDIT",["DEL"]="DEL",["RUN CODE"]="RUN CODE",["CLEAR LOG"]="CLEAR LOG",["COPY LOG"]="COPY LOG",["Type: All"]="Type: All",["Key: Any"]="Key: Any",["Min views: 0"]="Min views: 0",["Universal: OFF"]="Universal: OFF",["Verified: OFF"]="Verified: OFF",["Hide patched: OFF"]="Hide patched: OFF",["Sort: Views"]="Sort: Views"},
 RU={Stash="Мои скрипты",Console="Консоль",["Stash • My scripts"]="Мои скрипты • Stash",["Console • Logs & runner"]="Консоль • Логи и запуск",["SAVE"]="СОХРАНИТЬ",["NEW FOLDER"]="НОВАЯ ПАПКА",["CLEAR"]="ОЧИСТИТЬ",["RUN"]="ЗАПУСК",["EDIT"]="ПРАВКА",["DEL"]="УДАЛИТЬ",["RUN CODE"]="ЗАПУСТИТЬ КОД",["CLEAR LOG"]="ОЧИСТИТЬ ЛОГ",["COPY LOG"]="КОПИРОВАТЬ ЛОГ",["Type: All"]="Тип: Все",["Key: Any"]="Ключ: Любые",["Min views: 0"]="Просмотры: 0",["Universal: OFF"]="Универсальные: ВЫКЛ",["Verified: OFF"]="Проверенные: ВЫКЛ",["Hide patched: OFF"]="Скрыть патченные: ВЫКЛ",["Sort: Views"]="Сортировка: Просмотры"},
 UK={Stash="Сховище",Console="Консоль",["Stash • My scripts"]="Мої скрипти • Stash",["Console • Logs & runner"]="Консоль • Логи та запуск",["SAVE"]="ЗБЕРЕГТИ",["NEW FOLDER"]="НОВА ПАПКА",["CLEAR"]="ОЧИСТИТИ",["RUN"]="ЗАПУСК",["EDIT"]="ЗМІНИТИ",["DEL"]="ВИДАЛИТИ",["RUN CODE"]="ЗАПУСТИТИ КОД",["CLEAR LOG"]="ОЧИСТИТИ ЛОГ",["COPY LOG"]="КОПІЮВАТИ ЛОГ",["Type: All"]="Тип: Усі",["Key: Any"]="Ключ: Будь-які",["Min views: 0"]="Перегляди: 0",["Universal: OFF"]="Універсальні: ВИМК",["Verified: OFF"]="Перевірені: ВИМК",["Hide patched: OFF"]="Приховати патчені: ВИМК",["Sort: Views"]="Сортування: Перегляди"},
 ES={Stash="Guardados",Console="Consola",["Stash • My scripts"]="Mis scripts",["Console • Logs & runner"]="Consola • Registros y ejecución",["SAVE"]="GUARDAR",["NEW FOLDER"]="NUEVA CARPETA",["CLEAR"]="LIMPIAR",["RUN"]="EJECUTAR",["EDIT"]="EDITAR",["DEL"]="BORRAR",["RUN CODE"]="EJECUTAR CÓDIGO",["CLEAR LOG"]="BORRAR LOG",["COPY LOG"]="COPIAR LOG",["Type: All"]="Tipo: Todos",["Key: Any"]="Clave: Cualquiera",["Min views: 0"]="Vistas mín.: 0",["Universal: OFF"]="Universal: NO",["Verified: OFF"]="Verificado: NO",["Hide patched: OFF"]="Ocultar parcheados: NO",["Sort: Views"]="Orden: Vistas"},
 FR={Stash="Archives",Console="Console",["Stash • My scripts"]="Mes scripts",["Console • Logs & runner"]="Console • Journaux et exécution",["SAVE"]="ENREGISTRER",["NEW FOLDER"]="NOUVEAU DOSSIER",["CLEAR"]="EFFACER",["RUN"]="LANCER",["EDIT"]="MODIFIER",["DEL"]="SUPPRIMER",["RUN CODE"]="EXÉCUTER LE CODE",["CLEAR LOG"]="EFFACER LE JOURNAL",["COPY LOG"]="COPIER LE JOURNAL",["Type: All"]="Type : Tous",["Key: Any"]="Clé : Toutes",["Min views: 0"]="Vues min. : 0",["Universal: OFF"]="Universel : NON",["Verified: OFF"]="Vérifié : NON",["Hide patched: OFF"]="Masquer patchés : NON",["Sort: Views"]="Tri : Vues"},
 DE={Stash="Ablage",Console="Konsole",["Stash • My scripts"]="Meine Skripte",["Console • Logs & runner"]="Konsole • Protokolle und Runner",["SAVE"]="SPEICHERN",["NEW FOLDER"]="NEUER ORDNER",["CLEAR"]="LEEREN",["RUN"]="STARTEN",["EDIT"]="BEARBEITEN",["DEL"]="LÖSCHEN",["RUN CODE"]="CODE AUSFÜHREN",["CLEAR LOG"]="PROTOKOLL LEEREN",["COPY LOG"]="PROTOKOLL KOPIEREN",["Type: All"]="Typ: Alle",["Key: Any"]="Schlüssel: Alle",["Min views: 0"]="Min. Aufrufe: 0",["Universal: OFF"]="Universell: AUS",["Verified: OFF"]="Verifiziert: AUS",["Hide patched: OFF"]="Gepatchte ausblenden: AUS",["Sort: Views"]="Sortierung: Aufrufe"},
 PT={Stash="Guardados",Console="Console",["Stash • My scripts"]="Meus scripts",["Console • Logs & runner"]="Console • Registos e execução",["SAVE"]="SALVAR",["NEW FOLDER"]="NOVA PASTA",["CLEAR"]="LIMPAR",["RUN"]="EXECUTAR",["EDIT"]="EDITAR",["DEL"]="APAGAR",["RUN CODE"]="EXECUTAR CÓDIGO",["CLEAR LOG"]="LIMPAR LOG",["COPY LOG"]="COPIAR LOG",["Type: All"]="Tipo: Todos",["Key: Any"]="Chave: Qualquer",["Min views: 0"]="Visualizações mín.: 0",["Universal: OFF"]="Universal: NÃO",["Verified: OFF"]="Verificado: NÃO",["Hide patched: OFF"]="Ocultar corrigidos: NÃO",["Sort: Views"]="Ordenar: Visualizações"},
 TR={Stash="Depo",Console="Konsol",["Stash • My scripts"]="Komutlarım",["Console • Logs & runner"]="Konsol • Kayıtlar ve çalıştırıcı",["SAVE"]="KAYDET",["NEW FOLDER"]="YENİ KLASÖR",["CLEAR"]="TEMİZLE",["RUN"]="ÇALIŞTIR",["EDIT"]="DÜZENLE",["DEL"]="SİL",["RUN CODE"]="KODU ÇALIŞTIR",["CLEAR LOG"]="KAYDI TEMİZLE",["COPY LOG"]="KAYDI KOPYALA",["Type: All"]="Tür: Tümü",["Key: Any"]="Anahtar: Herhangi",["Min views: 0"]="Min. görüntüleme: 0",["Universal: OFF"]="Evrensel: KAPALI",["Verified: OFF"]="Doğrulanmış: KAPALI",["Hide patched: OFF"]="Yamalıları gizle: KAPALI",["Sort: Views"]="Sırala: Görüntüleme"}
}
-- Filter-state labels are separate keys so changing language preserves current selections.
NX.FILTER_LABELS={
 EN={Type="Type",Key="Key",["Min views"]="Min views",Sort="Sort",Universal="Universal",Verified="Verified",["Hide patched"]="Hide patched",All="All",Free="Free",Paid="Paid",Any="Any",["With key"]="With key",["No key"]="No key",Views="Views",Likes="Likes",Newest="Newest",["A-Z"]="A-Z",ON="ON",OFF="OFF"},
 RU={Type="Тип",Key="Ключ",["Min views"]="Мин. просмотры",Sort="Сортировка",Universal="Универсальные",Verified="Проверенные",["Hide patched"]="Скрыть патченные",All="Все",Free="Бесплатные",Paid="Платные",Any="Любые",["With key"]="С ключом",["No key"]="Без ключа",Views="Просмотры",Likes="Лайки",Newest="Новые",["A-Z"]="А-Я",ON="ВКЛ",OFF="ВЫКЛ"},
 UK={Type="Тип",Key="Ключ",["Min views"]="Мін. перегляди",Sort="Сортування",Universal="Універсальні",Verified="Перевірені",["Hide patched"]="Приховати патчені",All="Усі",Free="Безкоштовні",Paid="Платні",Any="Будь-які",["With key"]="З ключем",["No key"]="Без ключа",Views="Перегляди",Likes="Вподобання",Newest="Нові",["A-Z"]="А-Я",ON="УВІМК",OFF="ВИМК"},
 ES={Type="Tipo",Key="Clave",["Min views"]="Vistas mín.",Sort="Orden",Universal="Universal",Verified="Verificado",["Hide patched"]="Ocultar parcheados",All="Todos",Free="Gratis",Paid="De pago",Any="Cualquiera",["With key"]="Con clave",["No key"]="Sin clave",Views="Vistas",Likes="Me gusta",Newest="Nuevos",["A-Z"]="A-Z",ON="SÍ",OFF="NO"},
 FR={Type="Type",Key="Clé",["Min views"]="Vues min.",Sort="Tri",Universal="Universel",Verified="Vérifié",["Hide patched"]="Masquer patchés",All="Tous",Free="Gratuit",Paid="Payant",Any="Toutes",["With key"]="Avec clé",["No key"]="Sans clé",Views="Vues",Likes="J’aime",Newest="Récents",["A-Z"]="A-Z",ON="OUI",OFF="NON"},
 DE={Type="Typ",Key="Schlüssel",["Min views"]="Min. Aufrufe",Sort="Sortierung",Universal="Universell",Verified="Verifiziert",["Hide patched"]="Gepatchte ausblenden",All="Alle",Free="Kostenlos",Paid="Kostenpflichtig",Any="Alle",["With key"]="Mit Schlüssel",["No key"]="Ohne Schlüssel",Views="Aufrufe",Likes="Likes",Newest="Neueste",["A-Z"]="A-Z",ON="AN",OFF="AUS"},
 PT={Type="Tipo",Key="Chave",["Min views"]="Vis. mín.",Sort="Ordenar",Universal="Universal",Verified="Verificado",["Hide patched"]="Ocultar corrigidos",All="Todos",Free="Grátis",Paid="Pago",Any="Qualquer",["With key"]="Com chave",["No key"]="Sem chave",Views="Visualizações",Likes="Curtidas",Newest="Recentes",["A-Z"]="A-Z",ON="SIM",OFF="NÃO"},
 TR={Type="Tür",Key="Anahtar",["Min views"]="Min. görüntüleme",Sort="Sıralama",Universal="Evrensel",Verified="Doğrulanmış",["Hide patched"]="Yamalıları gizle",All="Tümü",Free="Ücretsiz",Paid="Ücretli",Any="Herhangi",["With key"]="Anahtarlı",["No key"]="Anahtarsız",Views="Görüntüleme",Likes="Beğeni",Newest="En yeni",["A-Z"]="A-Z",ON="AÇIK",OFF="KAPALI"}
}
for lang,entries in pairs(NX.FILTER_LABELS) do
    local target=NX.STAGE3_TEXT[lang] or {}; NX.STAGE3_TEXT[lang]=target
    for label,value in pairs(entries) do
        for _,state in ipairs({"All","Free","Paid","Any","With key","No key","Views","Likes","Newest","A-Z","0","1K","10K","100K","ON","OFF"}) do
            target[label..": "..state]=value..": "..(entries[state] or state)
        end
    end
    for _,label in ipairs({"Universal","Verified","Hide patched"}) do
        target[label..": ON"]=entries[label]..": "..entries.ON
        target[label..": OFF"]=entries[label]..": "..entries.OFF
    end
end

NX.STAGE3_COMMON={
 EN={["Script name"]="Script name",Folder="Folder",["Paste your Luau code here"]="Paste your Luau code here",["Enter Luau code to run manually"]="Enter Luau code to run manually",["Auto-start list (manual start): "]="Auto-start list (manual start): ",["Auto-start list: empty (manual confirmation required)"]="Auto-start list: empty (manual confirmation required)"},
 RU={["Script name"]="Название скрипта",Folder="Папка",["Paste your Luau code here"]="Вставь сюда код Luau",["Enter Luau code to run manually"]="Введи Luau-код для ручного запуска",["Auto-start list (manual start): "]="Список автозапуска (ручной старт): ",["Auto-start list: empty (manual confirmation required)"]="Список автозапуска пуст (нужно подтверждение)"},
 UK={["Script name"]="Назва скрипту",Folder="Папка",["Paste your Luau code here"]="Вставте сюди код Luau",["Enter Luau code to run manually"]="Введіть Luau-код для ручного запуску",["Auto-start list (manual start): "]="Список автозапуску (ручний старт): ",["Auto-start list: empty (manual confirmation required)"]="Список автозапуску порожній (потрібне підтвердження)"},
 ES={["Script name"]="Nombre del script",Folder="Carpeta",["Paste your Luau code here"]="Pega aquí tu código Luau",["Enter Luau code to run manually"]="Introduce código Luau para ejecutar manualmente",["Auto-start list (manual start): "]="Lista de inicio automático (manual): ",["Auto-start list: empty (manual confirmation required)"]="Lista de inicio automático vacía (requiere confirmación)"},
 FR={["Script name"]="Nom du script",Folder="Dossier",["Paste your Luau code here"]="Collez votre code Luau ici",["Enter Luau code to run manually"]="Saisissez du code Luau à lancer manuellement",["Auto-start list (manual start): "]="Liste de démarrage (manuel) : ",["Auto-start list: empty (manual confirmation required)"]="Liste de démarrage vide (confirmation requise)"},
 DE={["Script name"]="Skriptname",Folder="Ordner",["Paste your Luau code here"]="Luau-Code hier einfügen",["Enter Luau code to run manually"]="Luau-Code zum manuellen Ausführen eingeben",["Auto-start list (manual start): "]="Autostart-Liste (manuell): ",["Auto-start list: empty (manual confirmation required)"]="Autostart-Liste leer (Bestätigung erforderlich)"},
 PT={["Script name"]="Nome do script",Folder="Pasta",["Paste your Luau code here"]="Cole o código Luau aqui",["Enter Luau code to run manually"]="Insira código Luau para executar manualmente",["Auto-start list (manual start): "]="Lista de início automático (manual): ",["Auto-start list: empty (manual confirmation required)"]="Lista de início automático vazia (requer confirmação)"},
 TR={["Script name"]="Komut adı",Folder="Klasör",["Paste your Luau code here"]="Luau kodunu buraya yapıştır",["Enter Luau code to run manually"]="Elle çalıştırmak için Luau kodu gir",["Auto-start list (manual start): "]="Otomatik başlatma listesi (elle): ",["Auto-start list: empty (manual confirmation required)"]="Otomatik başlatma listesi boş (onay gerekli)"}
}
NX.STAGE3_EXTRA={
 EN={COPY="COPY",AUTO="AUTO",["AUTO*"]="AUTO*",["Folder: General"]="Folder: General",["History: empty"]="History: empty",["Game info: loading…"]="Game info: loading…",["Local diagnostics and a manual Luau runner. Nothing runs automatically."]="Local diagnostics and a manual Luau runner. Nothing runs automatically.", ["Save your own Luau snippets, organize them, and manage auto-start entries"]="Save your own Luau snippets, organize them, and manage auto-start entries"},
 RU={COPY="КОПИЯ",AUTO="АВТО",["AUTO*"]="АВТО*",["Folder: General"]="Папка: Общая",["History: empty"]="История: пусто",["Game info: loading…"]="Информация об игре: загрузка…",["Local diagnostics and a manual Luau runner. Nothing runs automatically."]="Локальные журналы и ручной запуск Luau. Автозапуска нет.",["Save your own Luau snippets, organize them, and manage auto-start entries"]="Сохраняй свои фрагменты Luau, сортируй их по папкам и управляй списком запуска"},
 UK={COPY="КОПІЯ",AUTO="АВТО",["AUTO*"]="АВТО*",["Folder: General"]="Папка: Загальна",["History: empty"]="Історія: порожня",["Game info: loading…"]="Інформація про гру: завантаження…",["Local diagnostics and a manual Luau runner. Nothing runs automatically."]="Локальні журнали та ручний запуск Luau. Автозапуску немає.",["Save your own Luau snippets, organize them, and manage auto-start entries"]="Зберігайте фрагменти Luau, сортуйте їх за папками та керуйте списком запуску"},
 ES={COPY="COPIAR",AUTO="AUTO",["AUTO*"]="AUTO*",["Folder: General"]="Carpeta: General",["History: empty"]="Historial: vacío",["Game info: loading…"]="Info del juego: cargando…",["Local diagnostics and a manual Luau runner. Nothing runs automatically."]="Registros locales y ejecución manual de Luau. Nada se inicia automáticamente.",["Save your own Luau snippets, organize them, and manage auto-start entries"]="Guarda fragmentos Luau, organízalos en carpetas y gestiona el inicio manual"},
 FR={COPY="COPIER",AUTO="AUTO",["AUTO*"]="AUTO*",["Folder: General"]="Dossier : Général",["History: empty"]="Historique : vide",["Game info: loading…"]="Infos du jeu : chargement…",["Local diagnostics and a manual Luau runner. Nothing runs automatically."]="Journaux locaux et exécution manuelle de Luau. Aucun démarrage automatique.",["Save your own Luau snippets, organize them, and manage auto-start entries"]="Enregistrez vos scripts Luau, classez-les et gérez leur lancement manuel"},
 DE={COPY="KOPIEREN",AUTO="AUTO",["AUTO*"]="AUTO*",["Folder: General"]="Ordner: Allgemein",["History: empty"]="Verlauf: leer",["Game info: loading…"]="Spielinfo: wird geladen…",["Local diagnostics and a manual Luau runner. Nothing runs automatically."]="Lokale Protokolle und manueller Luau-Runner. Kein automatischer Start.",["Save your own Luau snippets, organize them, and manage auto-start entries"]="Speichere Luau-Snippets, sortiere sie in Ordner und verwalte den manuellen Start"},
 PT={COPY="COPIAR",AUTO="AUTO",["AUTO*"]="AUTO*",["Folder: General"]="Pasta: Geral",["History: empty"]="Histórico: vazio",["Game info: loading…"]="Info do jogo: carregando…",["Local diagnostics and a manual Luau runner. Nothing runs automatically."]="Registos locais e execução manual de Luau. Nada inicia automaticamente.",["Save your own Luau snippets, organize them, and manage auto-start entries"]="Guarde snippets Luau, organize-os em pastas e gira o início manual"},
 TR={COPY="KOPYALA",AUTO="OTO",["AUTO*"]="OTO*",["Folder: General"]="Klasör: Genel",["History: empty"]="Geçmiş: boş",["Game info: loading…"]="Oyun bilgisi: yükleniyor…",["Local diagnostics and a manual Luau runner. Nothing runs automatically."]="Yerel günlükler ve elle Luau çalıştırma. Otomatik başlatma yok.",["Save your own Luau snippets, organize them, and manage auto-start entries"]="Luau kodlarını kaydet, klasörlere ayır ve elle başlatma listesini yönet"}
}
for lang,entries in pairs(NX.STAGE3_EXTRA) do
    NX.STAGE3_TEXT[lang]=NX.STAGE3_TEXT[lang] or {}
    for key,value in pairs(entries) do NX.STAGE3_TEXT[lang][key]=value end
end

for lang,entries in pairs(NX.STAGE3_COMMON) do
    NX.STAGE3_TEXT[lang]=NX.STAGE3_TEXT[lang] or {}
    for key,value in pairs(entries) do NX.STAGE3_TEXT[lang][key]=value end
end

for lang,entries in pairs(NX.STAGE3_TEXT) do
    NX.LIVE_TEXT[lang]=NX.LIVE_TEXT[lang] or {}
    for key,value in pairs(entries) do NX.LIVE_TEXT[lang][key]=value end
end

-- Theme-name localization (palette identifiers remain stable internally).
NX.THEME_LABELS = {
 EN={Midnight="Midnight",Nebula="Nebula",Emerald="Emerald",Crimson="Crimson",Arctic="Arctic",Golden="Golden",Sakura="Sakura",Carbon="Carbon",Sunset="Sunset",Toxic="Toxic",["NOVA Golden"]="NOVA Golden",["NOVA Phoenix"]="NOVA Phoenix",["NOVA Carbon"]="NOVA Carbon",Abyss="Abyss",Amethyst="Amethyst",Jade="Jade",Inferno="Inferno",Glacier="Glacier",Aurora="Aurora",Obsidian="Obsidian",Coral="Coral"},
 RU={Midnight="Полночь",Nebula="Туманность",Emerald="Изумруд",Crimson="Багряный",Arctic="Арктика",Golden="Золотой",Sakura="Сакура",Carbon="Карбон",Sunset="Закат",Toxic="Токсичный",["NOVA Golden"]="NOVA Золотой",["NOVA Phoenix"]="NOVA Феникс",["NOVA Carbon"]="NOVA Карбон",Abyss="Бездна",Amethyst="Аметист",Jade="Нефрит",Inferno="Инферно",Glacier="Ледник",Aurora="Аврора",Obsidian="Обсидиан",Coral="Коралл"},
 UK={Midnight="Північ",Nebula="Туманність",Emerald="Смарагд",Crimson="Багряний",Arctic="Арктика",Golden="Золотий",Sakura="Сакура",Carbon="Карбон",Sunset="Захід сонця",Toxic="Токсичний",["NOVA Golden"]="NOVA Золотий",["NOVA Phoenix"]="NOVA Фенікс",["NOVA Carbon"]="NOVA Карбон",Abyss="Безодня",Amethyst="Аметист",Jade="Нефрит",Inferno="Інферно",Glacier="Льодовик",Aurora="Аврора",Obsidian="Обсидіан",Coral="Корал"},
 ES={Midnight="Medianoche",Nebula="Nebulosa",Emerald="Esmeralda",Crimson="Carmesí",Arctic="Ártico",Golden="Dorado",Sakura="Sakura",Carbon="Carbono",Sunset="Atardecer",Toxic="Tóxico",["NOVA Golden"]="NOVA Dorado",["NOVA Phoenix"]="NOVA Fénix",["NOVA Carbon"]="NOVA Carbono",Abyss="Abismo",Amethyst="Amatista",Jade="Jade",Inferno="Infierno",Glacier="Glaciar",Aurora="Aurora",Obsidian="Obsidiana",Coral="Coral"},
 FR={Midnight="Minuit",Nebula="Nébuleuse",Emerald="Émeraude",Crimson="Cramoisi",Arctic="Arctique",Golden="Doré",Sakura="Sakura",Carbon="Carbone",Sunset="Coucher de soleil",Toxic="Toxique",["NOVA Golden"]="NOVA Doré",["NOVA Phoenix"]="NOVA Phénix",["NOVA Carbon"]="NOVA Carbone",Abyss="Abîme",Amethyst="Améthyste",Jade="Jade",Inferno="Inferno",Glacier="Glacier",Aurora="Aurore",Obsidian="Obsidienne",Coral="Corail"},
 DE={Midnight="Mitternacht",Nebula="Nebel",Emerald="Smaragd",Crimson="Purpurrot",Arctic="Arktis",Golden="Gold",Sakura="Sakura",Carbon="Kohle",Sunset="Sonnenuntergang",Toxic="Giftig",["NOVA Golden"]="NOVA Gold",["NOVA Phoenix"]="NOVA Phönix",["NOVA Carbon"]="NOVA Kohle",Abyss="Abgrund",Amethyst="Amethyst",Jade="Jade",Inferno="Inferno",Glacier="Gletscher",Aurora="Aurora",Obsidian="Obsidian",Coral="Koralle"},
 PT={Midnight="Meia-noite",Nebula="Nebulosa",Emerald="Esmeralda",Crimson="Carmesim",Arctic="Ártico",Golden="Dourado",Sakura="Sakura",Carbon="Carbono",Sunset="Pôr do sol",Toxic="Tóxico",["NOVA Golden"]="NOVA Dourado",["NOVA Phoenix"]="NOVA Fênix",["NOVA Carbon"]="NOVA Carbono",Abyss="Abismo",Amethyst="Ametista",Jade="Jade",Inferno="Inferno",Glacier="Geleira",Aurora="Aurora",Obsidian="Obsidiana",Coral="Coral"},
 TR={Midnight="Gece yarısı",Nebula="Bulutsu",Emerald="Zümrüt",Crimson="Kızıl",Arctic="Kutup",Golden="Altın",Sakura="Sakura",Carbon="Karbon",Sunset="Gün batımı",Toxic="Zehirli",["NOVA Golden"]="NOVA Altın",["NOVA Phoenix"]="NOVA Anka",["NOVA Carbon"]="NOVA Karbon",Abyss="Uçurum",Amethyst="Ametist",Jade="Yeşim",Inferno="Cehennem",Glacier="Buzul",Aurora="Aurora",Obsidian="Obsidyen",Coral="Mercan"}
}
NX.STAGE55_TEXT = {
 EN={['SCRIPTS WORKSPACE']="SCRIPTS WORKSPACE",['DISCOVER & ORGANIZE']="DISCOVER & ORGANIZE",['OPEN TRENDS']="OPEN TRENDS",['OPEN STASH']="OPEN STASH",COLLECTIONS="COLLECTIONS",['COMMAND PALETTE']="COMMAND PALETTE",['WORKSPACE PRESETS']="WORKSPACE PRESETS",['SESSION BOOKMARKS']="SESSION BOOKMARKS",['SAVE CURRENT SESSION']="SAVE CURRENT SESSION",['COPY LATEST']="COPY LATEST",['UI HEALTH CHECK']="UI HEALTH CHECK",['RUN CHECK']="RUN CHECK",['PERSONAL ACTIVITY']="PERSONAL ACTIVITY",REFRESH="REFRESH",['COLLECTION AUDIT']="COLLECTION AUDIT",['SCAN COLLECTIONS']="SCAN COLLECTIONS",['COPY REPORT']="COPY REPORT",['SEARCH PROVIDERS']="SEARCH PROVIDERS",['SAVED SCRIPT INDEX']="SAVED SCRIPT INDEX",['PLAYBACK CONTROLS']="PLAYBACK CONTROLS",STOP="STOP"},
 RU={['SCRIPTS WORKSPACE']="РАБОЧЕЕ ПРОСТРАНСТВО СКРИПТОВ",['DISCOVER & ORGANIZE']="ПОИСК И ОРГАНИЗАЦИЯ",['OPEN TRENDS']="ОТКРЫТЬ ТРЕНДЫ",['OPEN STASH']="ОТКРЫТЬ ХРАНИЛИЩЕ",COLLECTIONS="КОЛЛЕКЦИИ",['COMMAND PALETTE']="ПАНЕЛЬ КОМАНД",['WORKSPACE PRESETS']="ПРЕСЕТЫ ИНТЕРФЕЙСА",['SESSION BOOKMARKS']="ЗАКЛАДКИ СЕССИЙ",['SAVE CURRENT SESSION']="СОХРАНИТЬ СЕССИЮ",['COPY LATEST']="КОПИРОВАТЬ ПОСЛЕДНЮЮ",['UI HEALTH CHECK']="ПРОВЕРКА ИНТЕРФЕЙСА",['RUN CHECK']="ПРОВЕРИТЬ",['PERSONAL ACTIVITY']="МОЯ АКТИВНОСТЬ",REFRESH="ОБНОВИТЬ",['COLLECTION AUDIT']="АУДИТ КОЛЛЕКЦИЙ",['SCAN COLLECTIONS']="ПРОВЕРИТЬ КОЛЛЕКЦИИ",['COPY REPORT']="КОПИРОВАТЬ ОТЧЁТ",['SEARCH PROVIDERS']="ИСТОЧНИКИ ПОИСКА",['SAVED SCRIPT INDEX']="СОХРАНЁННЫЕ СКРИПТЫ",['PLAYBACK CONTROLS']="УПРАВЛЕНИЕ ВОСПРОИЗВЕДЕНИЕМ",STOP="СТОП"},
 UK={['SCRIPTS WORKSPACE']="РОБОЧИЙ ПРОСТІР СКРИПТІВ",['DISCOVER & ORGANIZE']="ПОШУК ТА ОРГАНІЗАЦІЯ",['OPEN TRENDS']="ВІДКРИТИ ТРЕНДИ",['OPEN STASH']="ВІДКРИТИ СХОВИЩЕ",COLLECTIONS="КОЛЕКЦІЇ",['COMMAND PALETTE']="ПАНЕЛЬ КОМАНД",['WORKSPACE PRESETS']="ПРЕСЕТИ ІНТЕРФЕЙСУ",['SESSION BOOKMARKS']="ЗАКЛАДКИ СЕСІЙ",['SAVE CURRENT SESSION']="ЗБЕРЕГТИ СЕСІЮ",['COPY LATEST']="КОПІЮВАТИ ОСТАННЮ",['UI HEALTH CHECK']="ПЕРЕВІРКА ІНТЕРФЕЙСУ",['RUN CHECK']="ПЕРЕВІРИТИ",['PERSONAL ACTIVITY']="МОЯ АКТИВНІСТЬ",REFRESH="ОНОВИТИ",['COLLECTION AUDIT']="АУДИТ КОЛЕКЦІЙ",['SCAN COLLECTIONS']="ПЕРЕВІРИТИ КОЛЕКЦІЇ",['COPY REPORT']="КОПІЮВАТИ ЗВІТ",['SEARCH PROVIDERS']="ДЖЕРЕЛА ПОШУКУ",['SAVED SCRIPT INDEX']="ЗБЕРЕЖЕНІ СКРИПТИ",['PLAYBACK CONTROLS']="КЕРУВАННЯ ВІДТВОРЕННЯМ",STOP="СТОП"},
 ES={['SCRIPTS WORKSPACE']="ESPACIO DE SCRIPTS",['DISCOVER & ORGANIZE']="DESCUBRIR Y ORGANIZAR",['OPEN TRENDS']="ABRIR TENDENCIAS",['OPEN STASH']="ABRIR ALMACÉN",COLLECTIONS="COLECCIONES",['COMMAND PALETTE']="PALETA DE COMANDOS",['WORKSPACE PRESETS']="PERFILES DEL ESPACIO",['SESSION BOOKMARKS']="MARCADORES DE SESIÓN",['SAVE CURRENT SESSION']="GUARDAR SESIÓN ACTUAL",['COPY LATEST']="COPIAR EL ÚLTIMO",['UI HEALTH CHECK']="REVISIÓN DE LA INTERFAZ",['RUN CHECK']="EJECUTAR REVISIÓN",['PERSONAL ACTIVITY']="ACTIVIDAD PERSONAL",REFRESH="ACTUALIZAR",['COLLECTION AUDIT']="AUDITORÍA DE COLECCIONES",['SCAN COLLECTIONS']="REVISAR COLECCIONES",['COPY REPORT']="COPIAR INFORME",['SEARCH PROVIDERS']="FUENTES DE BÚSQUEDA",['SAVED SCRIPT INDEX']="ÍNDICE DE SCRIPTS GUARDADOS",['PLAYBACK CONTROLS']="CONTROLES DE REPRODUCCIÓN",STOP="DETENER"},
 FR={['SCRIPTS WORKSPACE']="ESPACE DE SCRIPTS",['DISCOVER & ORGANIZE']="DÉCOUVRIR ET ORGANISER",['OPEN TRENDS']="OUVRIR TENDANCES",['OPEN STASH']="OUVRIR LE STOCKAGE",COLLECTIONS="COLLECTIONS",['COMMAND PALETTE']="PALETTE DE COMMANDES",['WORKSPACE PRESETS']="PROFILS DE L’ESPACE",['SESSION BOOKMARKS']="SIGNETS DE SESSION",['SAVE CURRENT SESSION']="ENREGISTRER LA SESSION",['COPY LATEST']="COPIER LE DERNIER",['UI HEALTH CHECK']="DIAGNOSTIC DE L’INTERFACE",['RUN CHECK']="LANCER LE TEST",['PERSONAL ACTIVITY']="ACTIVITÉ PERSONNELLE",REFRESH="ACTUALISER",['COLLECTION AUDIT']="AUDIT DES COLLECTIONS",['SCAN COLLECTIONS']="ANALYSER LES COLLECTIONS",['COPY REPORT']="COPIER LE RAPPORT",['SEARCH PROVIDERS']="SOURCES DE RECHERCHE",['SAVED SCRIPT INDEX']="INDEX DES SCRIPTS ENREGISTRÉS",['PLAYBACK CONTROLS']="COMMANDES DE LECTURE",STOP="ARRÊTER"},
 DE={['SCRIPTS WORKSPACE']="SKRIPT-ARBEITSBEREICH",['DISCOVER & ORGANIZE']="ENTDECKEN & ORGANISIEREN",['OPEN TRENDS']="TRENDS ÖFFNEN",['OPEN STASH']="ABLAGE ÖFFNEN",COLLECTIONS="SAMMLUNGEN",['COMMAND PALETTE']="BEFEHLSPALETTE",['WORKSPACE PRESETS']="ARBEITSBEREICH-PROFILE",['SESSION BOOKMARKS']="SITZUNGSLESEZEICHEN",['SAVE CURRENT SESSION']="AKTUELLE SITZUNG SPEICHERN",['COPY LATEST']="LETZTEN KOPIEREN",['UI HEALTH CHECK']="UI-STATUSPRÜFUNG",['RUN CHECK']="PRÜFUNG STARTEN",['PERSONAL ACTIVITY']="PERSÖNLICHE AKTIVITÄT",REFRESH="AKTUALISIEREN",['COLLECTION AUDIT']="SAMMLUNGSPRÜFUNG",['SCAN COLLECTIONS']="SAMMLUNGEN PRÜFEN",['COPY REPORT']="BERICHT KOPIEREN",['SEARCH PROVIDERS']="SUCHQUELLEN",['SAVED SCRIPT INDEX']="GESPEICHERTE SKRIPTE",['PLAYBACK CONTROLS']="WIEDERGABESTEUERUNG",STOP="STOPP"},
 PT={['SCRIPTS WORKSPACE']="ESPAÇO DE SCRIPTS",['DISCOVER & ORGANIZE']="DESCOBRIR E ORGANIZAR",['OPEN TRENDS']="ABRIR TENDÊNCIAS",['OPEN STASH']="ABRIR ARQUIVO",COLLECTIONS="COLEÇÕES",['COMMAND PALETTE']="PAINEL DE COMANDOS",['WORKSPACE PRESETS']="PERFIS DO ESPAÇO",['SESSION BOOKMARKS']="MARCADORES DE SESSÃO",['SAVE CURRENT SESSION']="SALVAR SESSÃO ATUAL",['COPY LATEST']="COPIAR O MAIS RECENTE",['UI HEALTH CHECK']="VERIFICAÇÃO DA INTERFACE",['RUN CHECK']="EXECUTAR VERIFICAÇÃO",['PERSONAL ACTIVITY']="ATIVIDADE PESSOAL",REFRESH="ATUALIZAR",['COLLECTION AUDIT']="AUDITORIA DE COLEÇÕES",['SCAN COLLECTIONS']="VERIFICAR COLEÇÕES",['COPY REPORT']="COPIAR RELATÓRIO",['SEARCH PROVIDERS']="FONTES DE PESQUISA",['SAVED SCRIPT INDEX']="ÍNDICE DE SCRIPTS SALVOS",['PLAYBACK CONTROLS']="CONTROLES DE REPRODUÇÃO",STOP="PARAR"},
 TR={['SCRIPTS WORKSPACE']="SCRIPT ÇALIŞMA ALANI",['DISCOVER & ORGANIZE']="KEŞFET VE DÜZENLE",['OPEN TRENDS']="TRENDLERİ AÇ",['OPEN STASH']="DEPOYU AÇ",COLLECTIONS="KOLEKSİYONLAR",['COMMAND PALETTE']="KOMUT PALETİ",['WORKSPACE PRESETS']="ÇALIŞMA ALANI PROFİLLERİ",['SESSION BOOKMARKS']="OTURUM YER İŞARETLERİ",['SAVE CURRENT SESSION']="GEÇERLİ OTURUMU KAYDET",['COPY LATEST']="SONUNCUYU KOPYALA",['UI HEALTH CHECK']="ARAYÜZ SAĞLIK KONTROLÜ",['RUN CHECK']="KONTROLÜ ÇALIŞTIR",['PERSONAL ACTIVITY']="KİŞİSEL ETKİNLİK",REFRESH="YENİLE",['COLLECTION AUDIT']="KOLEKSİYON DENETİMİ",['SCAN COLLECTIONS']="KOLEKSİYONLARI TARA",['COPY REPORT']="RAPORU KOPYALA",['SEARCH PROVIDERS']="ARAMA KAYNAKLARI",['SAVED SCRIPT INDEX']="KAYITLI SCRIPT LİSTESİ",['PLAYBACK CONTROLS']="OYNATMA KONTROLLERİ",STOP="DURDUR"},
}
-- 6.1 PROTOTYPE theme labels for all eight supported interface languages.
for lang, values in pairs({
    EN={Titanium="Titanium",Electric="Electric",Lavender="Lavender",Copper="Copper",["Polar Night"]="Polar Night"},
    RU={Titanium="Титан",Electric="Электро",Lavender="Лаванда",Copper="Медь",["Polar Night"]="Полярная ночь"},
    UK={Titanium="Титан",Electric="Електро",Lavender="Лаванда",Copper="Мідь",["Polar Night"]="Полярна ніч"},
    ES={Titanium="Titanio",Electric="Eléctrico",Lavender="Lavanda",Copper="Cobre",["Polar Night"]="Noche polar"},
    FR={Titanium="Titane",Electric="Électrique",Lavender="Lavande",Copper="Cuivre",["Polar Night"]="Nuit polaire"},
    DE={Titanium="Titan",Electric="Elektrisch",Lavender="Lavendel",Copper="Kupfer",["Polar Night"]="Polarnacht"},
    PT={Titanium="Titânio",Electric="Elétrico",Lavender="Lavanda",Copper="Cobre",["Polar Night"]="Noite polar"},
    TR={Titanium="Titanyum",Electric="Elektrik",Lavender="Lavanta",Copper="Bakır",["Polar Night"]="Kutup gecesi"}
}) do
    NX.THEME_LABELS[lang]=NX.THEME_LABELS[lang] or {}
    for key,value in pairs(values) do NX.THEME_LABELS[lang][key]=value end
end

-- Stage 5: normalize locale IDs and resolve translations through every layer.
-- Unknown or missing entries always fall back to English, then to the source text.
NX.SUPPORTED_LANGUAGES={EN=true,RU=true,UK=true,ES=true,FR=true,DE=true,PT=true,TR=true}
function NX.normalizeLanguage(value)
    value=type(value)=="string" and string.upper(value) or "EN"
    return NX.SUPPORTED_LANGUAGES[value] and value or "EN"
end
NX.languageApplying=false
NX.languageRefreshQueued=false
NX.localizedTextConnections=setmetatable({}, {__mode="k"})
function NX.queueLanguageRefresh()
    if NX.languageRefreshQueued then return end
    NX.languageRefreshQueued=true
    task.defer(function()
        NX.languageRefreshQueued=false
        if alive and NX.applyLanguage then NX.applyLanguage() end
    end)
end
function NX.translateLocaleText(original, lang)
    local packs={
        NX.LIVE_TEXT[lang] or {}, NX.stage3TabNames[lang] or {}, NX.stage4TabNames[lang] or {},
        NX.stage5TabNames[lang] or {}, NX.STAGE55_TEXT[lang] or {}, NX.THEME_LABELS[lang] or {},
        NX.LIVE_TEXT.EN or {}, NX.stage3TabNames.EN or {}, NX.stage4TabNames.EN or {},
        NX.stage5TabNames.EN or {}, NX.STAGE55_TEXT.EN or {}, NX.THEME_LABELS.EN or {}
    }
    for _,pack in ipairs(packs) do
        local value=pack and pack[original]
        if type(value)=="string" and value~="" then return value end
    end
    return original
end
function NX.bindLocalizedText(obj)
    if NX.localizedTextConnections[obj] then return end
    if not (obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox")) then return end
    NX.localizedTextConnections[obj]=obj:GetPropertyChangedSignal("Text"):Connect(function()
        if not NX.languageApplying then NX.queueLanguageRefresh() end
    end)
end

NX.applyLanguage = function()
    if not gui or NX.languageApplying then return end
    NX.languageApplying=true
    S.language=NX.normalizeLanguage(S.language)
    local lang=S.language
    local map=NX.LIVE_TEXT[lang] or NX.LIVE_TEXT.EN
    for _,obj in ipairs(gui:GetDescendants()) do
        if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
            NX.bindLocalizedText(obj)
            if not obj:IsA("TextBox") then
                local original=obj:GetAttribute("NexusOriginalText")
                local lastTranslated=obj:GetAttribute("NexusLastTranslatedText")
                if original==nil or (lastTranslated~=nil and obj.Text~=lastTranslated) then
                    original=obj.Text
                    pcall(function() obj:SetAttribute("NexusOriginalText",original) end)
                end
                local translated=NX.translateLocaleText(original,lang)
                if obj.Text~=translated then obj.Text=translated end
                pcall(function() obj:SetAttribute("NexusLastTranslatedText",translated) end)
            else
                local placeholder=obj:GetAttribute("NexusOriginalPlaceholder")
                local lastPlaceholder=obj:GetAttribute("NexusLastTranslatedPlaceholder")
                if placeholder==nil or (lastPlaceholder~=nil and obj.PlaceholderText~=lastPlaceholder) then
                    placeholder=obj.PlaceholderText
                    pcall(function() obj:SetAttribute("NexusOriginalPlaceholder",placeholder) end)
                end
                local translatedPlaceholder=NX.translateLocaleText(placeholder,lang)
                if obj.PlaceholderText~=translatedPlaceholder then obj.PlaceholderText=translatedPlaceholder end
                pcall(function() obj:SetAttribute("NexusLastTranslatedPlaceholder",translatedPlaceholder) end)
            end
        end
    end
    NX.languageApplying=false
end

-- Newly-created controls and programmatically-updated dynamic labels are
-- translated without a restart. Refreshes are debounced to avoid grid storms.
track(gui.DescendantAdded:Connect(function(obj)
    NX.bindLocalizedText(obj)
    if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
        NX.queueLanguageRefresh()
    end
end))

NX.texturePatterns={"stripes","diagonal","grid","weave","scanlines","dots","honeycomb","checker","waves","rays","pixels","sparks"}
NX.textureTiles={}
refreshTexture=function()
    if not NX.textureLayer or not NX.textureLayer.Parent then return end
    NX.textureLayer.Visible = S.textureEnabled == true and (tonumber(S.textureStrength) or 0) > 0
    if not NX.textureLayer.Visible then return end
    local pattern=NX.texturePatterns[((S.theme-1)%#NX.texturePatterns)+1]
    local strength=math.clamp((tonumber(S.textureStrength) or .22)*1.25,0,.58)
    for i=1,400 do
        local tile=NX.textureTiles[i]
        if not tile then
            tile=Instance.new("Frame"); tile.Name="TextureTile"; tile.BorderSizePixel=0; tile.Active=false; tile.Selectable=false; tile.ZIndex=1; tile.Parent=NX.textureLayer
            local grad=Instance.new("UIGradient"); grad.Parent=tile
            NX.textureTiles[i]=tile
        end
        local col=(i-1)%20; local row=math.floor((i-1)/20)
        tile.Position=UDim2.new(col/20,0,row/20,0); tile.Size=UDim2.new(1/20,0,1/20,0)
        local visible=true; local rotation=0; local alpha=strength
        if pattern=="stripes" then visible=col%3==0
        elseif pattern=="diagonal" then visible=(col+row)%4==0; rotation=45
        elseif pattern=="grid" then visible=col%4==0 or row%4==0
        elseif pattern=="weave" then visible=(col%4==0 and row%2==0) or (row%4==0 and col%2==0); rotation=90
        elseif pattern=="scanlines" then visible=row%3==0
        elseif pattern=="dots" then visible=(col%3==1 and row%3==1)
        elseif pattern=="honeycomb" then visible=(col+row*2)%5==0
        elseif pattern=="checker" then visible=(col+row)%2==0; alpha=alpha*.55
        elseif pattern=="waves" then visible=math.abs((row%6)-3)==math.floor((col%6)/2)
        elseif pattern=="rays" then visible=(col==row or col+row==19 or col%7==0); rotation=45
        elseif pattern=="pixels" then visible=(col%4<2 and row%4<2)
        elseif pattern=="sparks" then visible=(col*7+row*11)%23==0; rotation=45 end
        tile.Visible=visible
        tile.BackgroundColor3=C.accent
        tile.BackgroundTransparency=1-math.clamp(alpha,0,.6)
        local gradient=tile:FindFirstChildOfClass("UIGradient")
        if gradient then gradient.Rotation=rotation; gradient.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,.15),NumberSequenceKeypoint.new(1,.8)}) end
    end
end
refreshTexture()

------------------------------------------------------------------ start
NX.setTheme(S.theme)
if type(S.backgroundAsset)=="string" and S.backgroundAsset:match("^%d+$") then
    local savedBg=main:FindFirstChild("NOVAUserBackground")
    if not savedBg then savedBg=make("ImageLabel",{Name="NOVAUserBackground",BackgroundTransparency=1,Size=UDim2.fromScale(1,1),
        ImageTransparency=.78,ScaleType=Enum.ScaleType.Crop,ZIndex=0},main) end
    savedBg.Image="rbxassetid://"..S.backgroundAsset
    mainGradient.Transparency=NumberSequence.new(.35)
end
NX.applyCompact()
NX.applyGlow()
winScale.Scale = math.clamp(tonumber(S.uiScale) or 1,.65,1.15)
for _,obj in ipairs(gui:GetDescendants()) do
    if obj:IsA("UICorner") then obj.CornerRadius=UDim.new(0,math.clamp(tonumber(S.cornerRadius) or 13,4,24)) end
    if obj:IsA("UIStroke") then obj.Thickness=math.clamp(tonumber(S.borderThickness) or 1,0,3) end
    if obj:IsA("Frame") or obj:IsA("TextButton") or obj:IsA("TextBox") then
        local base=obj:GetAttribute("NexusBaseTransparency")
        if base==nil then base=obj.BackgroundTransparency; obj:SetAttribute("NexusBaseTransparency",base) end
        obj.BackgroundTransparency=math.clamp(base+(tonumber(S.uiTransparency) or 0),0,1)
    end
end
if (tonumber(S.blur) or 0)>0 then
    local blur=Instance.new("BlurEffect"); blur.Name="NEXUS_NOVA_UIBlur"; blur.Size=math.clamp(S.blur,0,24); blur.Parent=game:GetService("Lighting")
end
NX.savedFontOk,NX.savedFont=pcall(function() return Enum.Font[S.font] end)
if NX.savedFontOk and NX.savedFont then
    for _,obj in ipairs(gui:GetDescendants()) do
        if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
            if obj.Font~=Enum.Font.Code then obj.Font=NX.savedFont end
        end
    end
end
refreshLibrary()
S.language=NX.normalizeLanguage(S.language)
NX.applyLanguage()
NX.rebuildTabSequence()
NX.applyDeviceLayout()
NX.applyMode(S.mode, false)
addLog("info", "NEXUS X NOVA v" .. NX.VERSION .. " ready")
if not NX.canFS then addLog("warn", "writefile not available: settings won't be saved") end

NX.savedScale = math.clamp(tonumber(S.uiScale) or 1,.65,1.15)
winScale.Scale = (S.animations and not S.lowEffects) and NX.savedScale*.9 or NX.savedScale
tween(winScale, .4, {Scale = NX.savedScale}, Enum.EasingStyle.Back)
toast("NEXUS X NOVA ready", "ok")

-- First-run theme choice. Pearl Light is the default; all legacy themes remain available.
if false then
    local shade=make("Frame",{Name="NexusWelcomeShade",Size=UDim2.fromScale(1,1),BackgroundColor3=Color3.fromRGB(8,12,22),
        BackgroundTransparency=.16,BorderSizePixel=0,ZIndex=500},gui)
    local panel=make("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),
        Size=UDim2.new(0,math.min(420,math.max(300,gui.AbsoluteSize.X-32)),0,220),
        BackgroundColor3=C.panel,BorderSizePixel=0,ZIndex=501},shade)
    round(panel,18); stroke(panel,C.accent,.35,1.4)
    make("TextLabel",{BackgroundTransparency=1,Position=UDim2.new(0,20,0,20),Size=UDim2.new(1,-40,0,30),
        Text="WELCOME TO NEXUS X NOVA",TextColor3=C.text,Font=Enum.Font.GothamBold,TextSize=19,
        TextXAlignment=Enum.TextXAlignment.Left,ZIndex=502},panel)
    make("TextLabel",{BackgroundTransparency=1,Position=UDim2.new(0,20,0,56),Size=UDim2.new(1,-40,0,42),
        Text="Choose your appearance. You can change it later in Settings.",TextColor3=C.muted,
        Font=Enum.Font.Gotham,TextSize=12,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=502},panel)
    local light=make("TextButton",{Position=UDim2.new(0,20,0,125),Size=UDim2.new(.5,-26,0,54),
        BackgroundColor3=Color3.fromRGB(239,243,249),Text="LIGHT THEME",TextColor3=Color3.fromRGB(35,45,64),
        Font=Enum.Font.GothamBold,TextSize=12,BorderSizePixel=0,ZIndex=502},panel)
    round(light,12); stroke(light,Color3.fromRGB(160,178,205),.25,1)
    local dark=make("TextButton",{Position=UDim2.new(.5,6,0,125),Size=UDim2.new(.5,-26,0,54),
        BackgroundColor3=Color3.fromRGB(22,29,45),Text="DARK THEME",TextColor3=Color3.fromRGB(238,245,255),
        Font=Enum.Font.GothamBold,TextSize=12,BorderSizePixel=0,ZIndex=502},panel)
    round(dark,12); stroke(dark,C.accent,.35,1)
    local function finishWelcome(themeIndex)
        NX.setTheme(themeIndex)
        S.onboardingComplete=true
        saveSoon()
        tween(shade,.2,{BackgroundTransparency=1})
        task.delay(.22,function() if shade.Parent then shade:Destroy() end end)
    end
    light.Activated:Connect(function() finishWelcome(#NX.THEMES) end)
    dark.Activated:Connect(function() finishWelcome(1) end)
end

-- STAGE 19 • POLISHED HUB LAUNCHER / LANGUAGE PICKER
-- Launcher sits above the existing UI; hub selection never tears down shared systems.
do
    local launcherRoot = make("Frame", {Name="NexusHubLauncher", Size=UDim2.fromScale(1,1),
        BackgroundColor3=Color3.fromRGB(7,11,22), BackgroundTransparency=0.04, BorderSizePixel=0,
        ZIndex=700, Active=true}, gui)
    local bgGlow = make("Frame", {Name="LauncherGlow", AnchorPoint=Vector2.new(.5,.5),
        Position=UDim2.fromScale(.5,.42), Size=UDim2.fromScale(.85,.55),
        BackgroundColor3=Color3.fromRGB(74,54,164), BackgroundTransparency=.82, BorderSizePixel=0, ZIndex=701}, launcherRoot)
    round(bgGlow,30)
    local glowGradient=Instance.new("UIGradient"); glowGradient.Rotation=35; glowGradient.Parent=bgGlow
    local panel = make("Frame", {Name="LauncherPanel", AnchorPoint=Vector2.new(.5,.5),
        Position=UDim2.fromScale(.5,.5), Size=UDim2.new(0,math.min(520,math.max(300,gui.AbsoluteSize.X-28)),0,420),
        BackgroundColor3=Color3.fromRGB(14,20,35), BackgroundTransparency=.06, BorderSizePixel=0, ZIndex=702}, launcherRoot)
    round(panel,24); stroke(panel,Color3.fromRGB(112,105,245),.28,1.5)
    local topLine=make("Frame",{Position=UDim2.new(0,24,0,18),Size=UDim2.new(1,-48,0,2),
        BackgroundColor3=Color3.fromRGB(103,208,255),BorderSizePixel=0,ZIndex=703},panel)
    local topGrad=Instance.new("UIGradient"); topGrad.Color=ColorSequence.new(Color3.fromRGB(92,235,211),Color3.fromRGB(157,111,255)); topGrad.Parent=topLine
    local launcherTitle=make("TextLabel",{Name="LauncherBrand",BackgroundTransparency=1,Position=UDim2.new(0,24,0,34),
        Size=UDim2.new(1,-48,0,32),Text="NEXUS  /  NOVA",TextColor3=Color3.fromRGB(240,246,255),
        Font=Enum.Font.GothamBlack,TextSize=23,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=703},panel)
    local launcherSubtitle=make("TextLabel",{BackgroundTransparency=1,Position=UDim2.new(0,24,0,69),Size=UDim2.new(1,-48,0,22),
        Text="Choose language and enter a hub",TextColor3=Color3.fromRGB(151,171,199),
        Font=Enum.Font.Gotham,TextSize=12,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=703},panel)
    local languageLabel=make("TextLabel",{BackgroundTransparency=1,Position=UDim2.new(0,24,0,103),Size=UDim2.new(0,100,0,18),
        Text="LANGUAGE",TextColor3=Color3.fromRGB(111,211,230),Font=Enum.Font.GothamBold,TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left,ZIndex=703},panel)
    local languageRow=make("Frame",{BackgroundTransparency=1,Position=UDim2.new(0,24,0,126),
        Size=UDim2.new(1,-48,0,36),ZIndex=703},panel)
    local languages={{"EN","English"},{"RU","Русский"},{"UK","Українська"},{"ES","Español"},{"FR","Français"},{"DE","Deutsch"}}
    local languageButtons={}
    local updateLauncherLanguage
    local function refreshLanguageButtons()
        for code,buttonObj in pairs(languageButtons) do
            buttonObj.BackgroundColor3=(S.language==code) and Color3.fromRGB(76,82,160) or Color3.fromRGB(27,37,57)
            buttonObj.TextColor3=(S.language==code) and Color3.fromRGB(255,255,255) or Color3.fromRGB(177,194,218)
        end
    end
    for i,entry in ipairs(languages) do
        local b=make("TextButton",{Name="Language_"..entry[1],Position=UDim2.new((i-1)/6,((i-1)*-2),0,0),
            Size=UDim2.new(1/6,-4,1,0),BackgroundColor3=Color3.fromRGB(27,37,57),Text=entry[1],
            TextColor3=Color3.fromRGB(177,194,218),Font=Enum.Font.GothamBold,TextSize=11,BorderSizePixel=0,
            AutoButtonColor=false,ZIndex=704},languageRow)
        round(b,9); languageButtons[entry[1]]=b
        b.Activated:Connect(function() S.language=entry[1]; NX.applyLanguage(); saveSoon(); refreshLanguageButtons(); updateLauncherLanguage() end)
    end
    refreshLanguageButtons()
    make("TextButton",{Name="ApiKeysButton",AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-24,0,34),
        Size=UDim2.fromOffset(104,30),BackgroundColor3=Color3.fromRGB(27,37,57),Text="API KEYS",
        TextColor3=Color3.fromRGB(177,194,218),Font=Enum.Font.GothamBold,TextSize=10,BorderSizePixel=0,
        AutoButtonColor=false,ZIndex=704},panel).Activated:Connect(function()
        if NX.buildKeyPanel then NX.buildKeyPanel(launcherRoot) end
    end)
    round(panel:FindFirstChild("ApiKeysButton"),9)
    local hubLabel=make("TextLabel",{BackgroundTransparency=1,Position=UDim2.new(0,24,0,176),Size=UDim2.new(1,-48,0,18),
        Text="SELECT HUB",TextColor3=Color3.fromRGB(111,211,230),Font=Enum.Font.GothamBold,TextSize=10,
        TextXAlignment=Enum.TextXAlignment.Left,ZIndex=703},panel)
    local function hubCard(name,subtitle,accent,y)
        local card=make("Frame",{Name="HubCard_"..name,Position=UDim2.new(0,24,0,y),Size=UDim2.new(1,-48,0,82),
            BackgroundColor3=Color3.fromRGB(23,32,51),BackgroundTransparency=.02,BorderSizePixel=0,ZIndex=703},panel)
        round(card,14); stroke(card,accent,.48,1)
        make("Frame",{Position=UDim2.new(0,0,0,12),Size=UDim2.new(0,3,1,-24),BackgroundColor3=accent,BorderSizePixel=0,ZIndex=704},card)
        local cardTitle=make("TextLabel",{BackgroundTransparency=1,Position=UDim2.new(0,16,0,12),Size=UDim2.new(1,-150,0,24),
            Text=name,TextColor3=Color3.fromRGB(241,246,255),Font=Enum.Font.GothamBold,TextSize=16,
            TextXAlignment=Enum.TextXAlignment.Left,ZIndex=704},card)
        local cardSubtitle=make("TextLabel",{BackgroundTransparency=1,Position=UDim2.new(0,16,0,39),Size=UDim2.new(1,-150,0,26),
            Text=subtitle,TextColor3=Color3.fromRGB(148,168,196),Font=Enum.Font.Gotham,TextSize=10,
            TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=704},card)
        local action=make("TextButton",{Name="Enter_"..name,AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-12,.5,0),
            Size=UDim2.fromOffset(112,38),BackgroundColor3=accent,Text="ENTER",TextColor3=Color3.fromRGB(10,17,29),
            Font=Enum.Font.GothamBold,TextSize=11,BorderSizePixel=0,AutoButtonColor=false,ZIndex=705},card)
        round(action,10)
        return action,cardTitle,cardSubtitle
    end
    local nexusEnter,nexusCardTitle,nexusCardSubtitle=hubCard("NEXUS NOVA","Main hub • full current interface",Color3.fromRGB(111,145,255),202)
    local onyxEnter,onyxCardTitle,onyxCardSubtitle=hubCard("ONYX CORE","IN DEVELOPMENT • open a preview",Color3.fromRGB(95,222,193),294)
    local footer=make("TextLabel",{BackgroundTransparency=1,Position=UDim2.new(0,24,0,386),Size=UDim2.new(1,-48,0,18),
        Text="ONYX CORE RELEASE • NEXUS NOVA X UPDATE",TextColor3=Color3.fromRGB(93,117,148),
        Font=Enum.Font.Gotham,TextSize=9,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=703},panel)
    local launcherTranslations={
        EN={subtitle="NEXUS NOVA X update is live • ONYX CORE release on 15 Dec",language="LANGUAGE",hub="SELECT HUB",nexus="UPDATE RELEASED • enter NEXUS NOVA X",onyx="RELEASE 15 DEC • IN DEVELOPMENT • preview",enter="ENTER",preview="PREVIEW",footer="NEXUS NOVA X UPDATE • ONYX CORE RELEASE 15 DEC"},
        RU={subtitle="Обновление NEXUS NOVA X уже вышло • релиз ONYX CORE — 15 декабря",language="ЯЗЫК",hub="ВЫБОР ХАБА",nexus="ОБНОВЛЕНИЕ ВЫШЛО • запуск NEXUS NOVA X",onyx="РЕЛИЗ 15 ДЕК • В РАЗРАБОТКЕ • предпросмотр",enter="ВХОД",preview="ОБЗОР",footer="NEXUS NOVA X ОБНОВЛЕНО • ONYX CORE РЕЛИЗ 15 ДЕК"},
        UK={subtitle="Оновлення NEXUS NOVA X вже вийшло • реліз ONYX CORE — 15 грудня",language="МОВА",hub="ВИБІР ХАБУ",nexus="ОНОВЛЕННЯ ВИЙШЛО • запуск NEXUS NOVA X",onyx="РЕЛІЗ 15 ГРУ • У РОЗРОБЦІ • перегляд",enter="ВХІД",preview="ОГЛЯД",footer="NEXUS NOVA X ОНОВЛЕНО • ONYX CORE РЕЛІЗ 15 ГРУ"},
        ES={subtitle="NEXUS NOVA X actualizado • lanzamiento de ONYX CORE el 15 de diciembre",language="IDIOMA",hub="ELIGE HUB",nexus="ACTUALIZACIÓN DISPONIBLE • NEXUS NOVA X",onyx="LANZAMIENTO 15 DIC • EN DESARROLLO • vista previa",enter="ENTRAR",preview="VISTA",footer="NEXUS NOVA X UPDATE • ONYX CORE RELEASE 15 DEC"},
        FR={subtitle="NEXUS NOVA X mis à jour • sortie d’ONYX CORE le 15 décembre",language="LANGUE",hub="CHOISIR HUB",nexus="MISE À JOUR DISPONIBLE • NEXUS NOVA X",onyx="SORTIE 15 DÉC • EN DÉVELOPPEMENT • aperçu",enter="ENTRER",preview="APERÇU",footer="NEXUS NOVA X UPDATE • ONYX CORE RELEASE 15 DEC"},
        DE={subtitle="NEXUS NOVA X Update verfügbar • ONYX CORE Release am 15. Dezember",language="SPRACHE",hub="HUB WÄHLEN",nexus="UPDATE VERÖFFENTLICHT • NEXUS NOVA X",onyx="RELEASE 15. DEZ • IN ENTWICKLUNG • Vorschau",enter="START",preview="VORSCHAU",footer="NEXUS NOVA X UPDATE • ONYX CORE RELEASE 15 DEZ"}
    }
    updateLauncherLanguage=function()
        local t=launcherTranslations[S.language] or launcherTranslations.EN
        launcherSubtitle.Text=t.subtitle; languageLabel.Text=t.language; hubLabel.Text=t.hub
        nexusCardSubtitle.Text=t.nexus; onyxCardSubtitle.Text=t.onyx
        nexusEnter.Text=t.enter; onyxEnter.Text=t.preview; footer.Text=t.footer
    end
    updateLauncherLanguage()
    local function enterHub(isOnyxPreview)
        S.mode=isOnyxPreview and "NOVA" or "NEXUS"
        S.onboardingComplete=true
        saveSoon()
        -- The launcher replaces the old first-run theme modal; remove it so it cannot
        -- remain in front of the hub after the launcher is dismissed.
        local legacyWelcome=gui:FindFirstChild("NexusWelcomeShade")
        if legacyWelcome then pcall(function() legacyWelcome:Destroy() end) end
        if isOnyxPreview then
            toast("ONYX CORE preview: shared UI shell only; hub is still in development","warn")
        else
            toast("NEXUS NOVA ready","ok")
        end
        if NX.setShell then pcall(NX.setShell, isOnyxPreview and "ONYX" or "NEXUS") end
        launcherRoot.Visible=false
        task.delay(.2,function() if launcherRoot.Parent then launcherRoot:Destroy() end end)
        NX.applyMode(S.mode,false)
        if isOnyxPreview then
            local previewPage=pages["Home"]
            if previewPage then switch("Home") end
        end
    end
    nexusEnter.Activated:Connect(function() enterHub(false) end)
    onyxEnter.Text="PREVIEW"
    onyxEnter.Activated:Connect(function() enterHub(true) end)
    local camera=workspace.CurrentCamera
    local function fitLauncher()
        if not panel.Parent then return end
        local vp=(workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(800,600)
        panel.Size=UDim2.new(0,math.min(520,math.max(300,vp.X-28)),0,math.min(420,math.max(380,vp.Y-24)))
    end
    fitLauncher()
    local launcherViewportConnection
    if camera then launcherViewportConnection=camera:GetPropertyChangedSignal("ViewportSize"):Connect(fitLauncher) end
    track(launcherViewportConnection)
    local previousCleanup=ENV.__NEXUS_CLEANUP
    ENV.__NEXUS_CLEANUP=function()
        if launcherViewportConnection then pcall(function() launcherViewportConnection:Disconnect() end) end
        pcall(function() launcherRoot:Destroy() end)
        if type(previousCleanup)=="function" then pcall(previousCleanup) end
    end
    addLog("info","NEXUS NOVA X update launcher • ONYX CORE release announcement: 15 Dec")
end

-- STAGE IV: unified ScriptBlox / RScripts / RBX widgets, vector-drawn navigation, dedicated Openverse search and texture layering.


-- NEXUS X NOVA 6.1 PROTOTYPE • Maintenance notes
-- The following invariants are intentionally kept stable across future releases:
-- 1. API credentials remain in the credential block at the top of this file.
-- 2. Settings backups never include API credentials or executor-specific secrets.
-- 3. Remote search is user-triggered; opening a page does not fan out network requests.
-- 4. Search cards should expose source, game, description, creator and available metrics.
-- 5. Missing remote descriptions must be rendered as an explicit empty-state label.
-- 6. User-owned snippets remain in the local Stash and are not uploaded automatically.
-- 7. A bookmark is informational metadata; it never auto-joins a server.
-- 8. Animation speed controls only affect AnimationTracks that the current client exposes.
-- 9. Theme changes recolor tracked native UI objects and preserve user-selected accent state.
-- 10. All dynamic UI creation must be guarded by the existing alive/lifecycle checks where asynchronous.
-- 11. Optional executor functions are feature-detected and wrapped in pcall before use.
-- 12. New page navigation must be registered in both mode maps and the tab registry.
-- 13. Language additions belong in the eight supported locale tables, not in runtime string mutation.
-- 14. Texture overlays remain native Roblox UI elements; no remote image is injected by this update.
-- 15. The script viewer and source editor remain separate from any explicit execution action.
-- 16. Session bookmarks are bounded to ten entries to prevent unbounded settings growth.
-- 17. Diagnostics are snapshots; Stage 2 loader connections are lifecycle-tracked and disconnected on unload.
-- 18. UI presets adjust presentation preferences only; they do not overwrite keys or source data.
-- 19. The Scripts workspace is a navigation/organization hub; Trends remains the live search surface.
-- 20. The 6.1 prototype keeps compatibility with the existing settings schema and defaults missing fields.

-- 6.1 prototype interaction contract: Scripts workspace
-- The command palette searches local page names only and never sends network requests.
-- Session bookmarks store PlaceId and JobId as plain metadata; joining remains manual.
-- Collection audit is read-only and does not delete or rewrite user data.
-- The saved-script index reads S.collections and navigates to the existing editor.
-- Workspace presets are presentation-only and intentionally exclude all credential fields.
-- Theme presets are selected by stable palette index; unknown saved indices are clamped.
-- The emote speed controls call AnimationTrack:AdjustSpeed only on tracks returned by Animator.
-- Built-in Humanoid:PlayEmote has no speed argument; unsupported experiences may ignore speed.
-- Stop controls stop only tracks visible to the local Animator and report their count.
-- UI health checks are on-demand to avoid a permanent polling loop.
-- Collection metadata uses short previews so long descriptions cannot expand cards without bound.
-- The responsive grid keeps two columns where possible and caps visible previews to six entries.
-- Keyboard shortcuts ignore processed input to avoid stealing text entry from other controls.
-- All new buttons use existing theme colors, corner helpers and lifecycle-managed connections.
-- All new storage is local settings data; no additional API endpoint or token is introduced.
-- The five new palettes extend the existing theme picker without replacing legacy palette names.
-- Existing NEXUS and NOVA navigation memories remain intact when the Scripts page is selected.
-- This build preserves the pre-existing API key constants byte-for-byte.

-- Provider metadata contract for the unified ScriptBlox / RScripts / RBX cards.
-- A provider may omit its optional creator, likes, views, game or description fields.
-- Missing values are displayed as neutral placeholders rather than fabricated statistics.
-- A result card must keep its source badge visible so provider attribution is unambiguous.
-- Search results are not considered verified merely because an API returned them.
-- Game names are treated as labels; the interface does not infer a game from a script title.
-- If a source has no description, the UI should show the explicit no-description state.
-- Cards should use bounded text previews and preserve the original title for detail views.
-- The unified source selector preserves the user's chosen provider until another is selected.
-- RScripts authorization headers use RSCRIPTS_API_KEY, loaded from the device key file.
-- RBX authorization uses RBX_SCRIPTS_API_KEY, loaded from the device key file.
-- Openverse authorization uses OPENVERSE_ACCESS_TOKEN, loaded from the device key file.
-- No credentials are copied into clipboard exports, collection audits or settings backups.
-- This contract is documentation for maintainers and does not add hidden network activity.
-- A provider failure must leave the rest of the interface usable and report a concise status.
-- NEXUS TEAM — WE BUILD THE FUTURE!

-- Release 6.1 prototype validation checklist for maintainers.
-- Verify the Scripts tab is present in both navigation modes after mode switching.
-- Verify the palette shortcut does not steal focus while a TextBox is already processing input.
-- Verify session bookmarks remain bounded after repeated saves.
-- Verify collection audit leaves S.collections unchanged.
-- Verify presets never mutate the credential block or source URLs.
-- Verify the five added themes appear in the responsive theme grid on narrow screens.
-- Verify animation speed is best-effort and does not assume every game exposes tracks.
-- Verify search provider selection routes back to the existing Trends panel.
-- Stage 2 loading overlay drag/restore connections are registered through track() for teardown cleanup.
-- Verify the settings schema remains backward compatible with older saved JSON files.


-- STAGE 3: glass floating toggle, saved drag position and ten menu transition presets.
-- Motion remains disabled by the existing Animations / Low Effects settings.


-- STAGE 4: header shortcuts, native vector icon controls and expiring message center.
task.spawn(function()
    while alive do
        task.wait(60)
        if alive then
            NX.pruneMessages()
            saveSoon()
        end
    end
end)


-- STAGE 5: live locale refresh, locale-ID normalization and layered fallback.
-- Dynamic TextLabel/TextButton updates are observed and retranslated without restart.
-- TextBox input values remain untouched; only their placeholders are localized.

-- STAGE 7: personal Library management and opt-in local Auto-Execute.
-- Auto-Execute is explicit per entry, accepts only locally stored source code,
-- and never fetches or executes a remote URL during startup.
NX.autoExecuteRunState = {running = false}
task.spawn(function()
    task.wait(2)
    if not alive or not NX.userLibraryReady or NX.autoExecuteRunState.running then return end
    NX.autoExecuteRunState.running = true
    local queued, skipped = {}, 0
    for _, item in ipairs(userLibrary) do
        if type(item) == "table" and item.autoExecute == true then
            local stableId = tostring(item.id or "")
            if stableId == "" or NX.autoExecuteStartedIds[stableId] then
                skipped += 1
            elseif type(item.code) == "string" and trim(item.code) ~= "" then
                queued[#queued + 1] = item
            else
                item.autoExecute = false
                skipped += 1
            end
        end
    end
    if skipped > 0 then
        libraryWrite()
        addLog("warn", "Auto-Execute skipped " .. tostring(skipped) .. " invalid or already-started Library entr(y/ies)")
    end
    if #queued > 10 then addLog("warn", "Auto-Execute safety limit: only the first 10 enabled Library scripts will run") end
    for index, item in ipairs(queued) do
        if index > 10 or not alive then break end
        task.wait(index == 1 and 0 or 0.6)
        if not alive then break end
        local stableId = tostring(item.id or "")
        if stableId ~= "" and not NX.autoExecuteStartedIds[stableId] and not NX.scriptExecutionLocks[stableId] then
            NX.autoExecuteStartedIds[stableId] = true
            NX.scriptExecutionLocks[stableId] = true
            local source = item.code
            local okCompile, compiled, compileErr = pcall(loadstring, source)
            if not okCompile or type(compiled) ~= "function" then
                NX.scriptExecutionLocks[stableId] = nil
                item.autoExecute = false
                libraryWrite()
                addLog("error", "Auto-Execute compile failed for " .. tostring(item.name) .. "; disabled: " .. short(compileErr or compiled, 120))
            else
                -- One worker owns the queue; each script finishes (or errors) before the next starts.
                local okRun, runErr = xpcall(compiled, function(err)
                    return debug and debug.traceback and debug.traceback(tostring(err), 2) or tostring(err)
                end)
                NX.scriptExecutionLocks[stableId] = nil
                if not okRun then
                    item.autoExecute = false
                    libraryWrite()
                    addLog("error", "Auto-Execute runtime error in " .. tostring(item.name) .. "; disabled to prevent repeat failure: " .. short(runErr, 160))
                    smartFixRecord(item.name, "Auto-Execute runtime error: " .. tostring(runErr), "runtime", source)
                else
                    addLog("info", "Auto-Executed Library script: " .. tostring(item.name))
                end
            end
        end
    end
    NX.autoExecuteRunState.running = false
end)

-- STAGE 8: detachable card mini-windows, expanded on-demand diagnostics, and sequential guarded Auto-Execute.


------------------------------------------------------------------
-- STAGE 10 • ONYX CORE FULL DASHBOARD / LAUNCHER / GLASS UI
-- Built over Stage 9 shared data and existing page/function registry.
-- This layer is presentation + navigation; existing NEXUS pages remain intact.
------------------------------------------------------------------
local ONYX = {
    enabled = S.onyxCoreEnabled ~= false,
    accent = Color3.fromRGB(151, 105, 255),
    edge = Color3.fromRGB(120, 108, 170),
    glass = Color3.fromRGB(13, 15, 21),
    tile = Color3.fromRGB(23, 24, 31),
    muted = Color3.fromRGB(160, 164, 178),
    text = Color3.fromRGB(244, 245, 250),
}
S.onyxCoreEnabled = ONYX.enabled

local onyxRoot, onyxLauncher, onyxHome, onyxNav, onyxPageLabel
NX.onyxPage = "Home"
NX.onyxOpen = ONYX.enabled
NX.onyxConnections = {}
function NX.onyxTrack(conn)
    NX.onyxConnections[#NX.onyxConnections+1] = conn
    return conn
end
function NX.onyxRound(obj, radius)
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0,radius); c.Parent = obj
end
function NX.onyxStroke(obj, color, transparency, thickness)
    local st = Instance.new("UIStroke"); st.Color=color; st.Transparency=transparency or .55
    st.Thickness=thickness or 1; st.Parent=obj; return st
end
local function onyxMake(class, props, parent)
    local obj=Instance.new(class)
    for k,v in pairs(props) do pcall(function() obj[k]=v end) end
    if (class=="TextLabel" or class=="TextButton") and props.TextTruncate==nil and props.AutomaticSize==nil
        and not (typeof(props.Size)=="UDim2" and props.Size.Y.Scale==0 and props.Size.Y.Offset==0) then
        pcall(function() obj.TextTruncate=Enum.TextTruncate.AtEnd end)
    end
    obj.Parent=parent
    return obj
end
local function onyxText(parent, text, size, pos, dims, color, bold)
    return onyxMake("TextLabel",{BackgroundTransparency=1,Text=tostring(text),TextColor3=color or ONYX.text,
        Font=bold and Enum.Font.GothamBold or Enum.Font.Gotham,TextSize=size,
        TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Center,
        TextWrapped=true,Position=pos,Size=dims},parent)
end
local function onyxButton(parent, text, size, pos, callback, accent)
    local b=onyxMake("TextButton",{Text=text,Size=size,Position=pos,BackgroundColor3=accent and ONYX.accent or ONYX.tile,
        BackgroundTransparency=accent and .06 or .12,TextColor3=ONYX.text,Font=Enum.Font.GothamMedium,
        TextSize=12,BorderSizePixel=0,AutoButtonColor=false},parent)
    NX.onyxRound(b,15); NX.onyxStroke(b,ONYX.edge,.78,1)
    NX.onyxTrack(b.Activated:Connect(function()
        if not alive then return end
        tween(b,.12,{BackgroundTransparency=accent and .16 or .04})
        task.delay(.12,function() if b.Parent then tween(b,.16,{BackgroundTransparency=accent and .06 or .12}) end end)
        if callback then pcall(callback) end
    end))
    return b
end
function NX.onyxCard(parent, title, subtitle, height, position, width)
    local f=onyxMake("Frame",{Position=position,Size=UDim2.new(width or .48,-8,0,height),
        BackgroundColor3=ONYX.glass,BackgroundTransparency=.18,BorderSizePixel=0},parent)
    NX.onyxRound(f,22); NX.onyxStroke(f,ONYX.edge,.72,1)
    onyxText(f,title,14,UDim2.fromOffset(15,9),UDim2.new(1,-30,0,22),ONYX.text,true)
    if subtitle and subtitle~="" then onyxText(f,subtitle,10,UDim2.fromOffset(15,32),UDim2.new(1,-30,0,18),ONYX.muted,false) end
    return f
end
function NX.onyxFindExistingButton(labels)
    for _,obj in ipairs(gui:GetDescendants()) do
        if obj:IsA("TextButton") and obj.Visible then
            local t=string.lower(trim(obj.Text or ""))
            for _,label in ipairs(labels) do
                if t==string.lower(label) or t:find(string.lower(label),1,true) then return obj end
            end
        end
    end
    return nil
end
function NX.onyxGoExisting(labels)
    NX.onyxOpen=false
    if onyxHome then tween(onyxHome,.2,{BackgroundTransparency=1}); task.delay(.2,function() if onyxHome then onyxHome.Visible=false end end) end
    local target=NX.onyxFindExistingButton(labels)
    if target then pcall(function() target:Activate() end)
    else
        if onyxHome then onyxHome.Visible=true end
        NX.onyxOpen=true
        addLog("warn","Onyx navigation target not found: "..table.concat(labels,", "))
    end
end
function NX.onyxSetPage(name)
    NX.onyxPage=name
    if onyxPageLabel then onyxPageLabel.Text=name end
    if onyxHome then
        local subtitle=onyxHome:FindFirstChild("PageSubtitle",true)
        if subtitle then subtitle.Text= name=="Home" and "Your control center" or ("Onyx Core • "..name) end
    end
    if name=="Home" then
        onyxHome.Visible=true; NX.onyxOpen=true
        tween(onyxHome,.24,{BackgroundTransparency=.22})
    elseif name=="Commands" then NX.onyxGoExisting({"Commands","Command Palette"})
    elseif name=="Scripts" then NX.onyxGoExisting({"Scripts","Trends"})
    elseif name=="Library" then NX.onyxGoExisting({"Library","My Library"})
    elseif name=="Music" then NX.onyxGoExisting({"Music"})
    elseif name=="Settings" then NX.onyxGoExisting({"Settings"})
    elseif name=="Plus" then NX.onyxGoExisting({"Plus"})
    elseif name=="Messages" then NX.onyxGoExisting({"Messages"})
    end
end

-- STAGE 11: global compact branded capsule launcher (NEXUS / ONYX CORE).
-- The pill stays visible in both shells, is touch-draggable, and remembers its position.
NX.activeBrand = S.onyxCoreEnabled and "ONYX CORE" or "NEXUS"
NX.brandAccent = S.onyxCoreEnabled and Color3.fromRGB(160,118,255) or Color3.fromRGB(85,220,165)
NX.pillSavedX = type(S.brandPillX)=="number" and math.clamp(S.brandPillX,.08,.92) or .5
NX.pillSavedY = type(S.brandPillY)=="number" and math.clamp(S.brandPillY,.015,.22) or .035
onyxLauncher=onyxMake("TextButton",{Name="NexusOnyxBrandPill",AnchorPoint=Vector2.new(.5,0),
    Position=UDim2.new(NX.pillSavedX,0,NX.pillSavedY,0),Size=UDim2.fromOffset(154,31),
    BackgroundColor3=Color3.fromRGB(12,14,20),BackgroundTransparency=.08,
    Text="",TextColor3=ONYX.text,BorderSizePixel=0,AutoButtonColor=false,ZIndex=280},gui)
NX.onyxRound(onyxLauncher,18)
NX.pillStroke=NX.onyxStroke(onyxLauncher,NX.brandAccent,.24,1.15)
NX.pillGradient=Instance.new("UIGradient")
NX.pillGradient.Color=ColorSequence.new(Color3.fromRGB(9,12,18),Color3.fromRGB(27,24,39))
NX.pillGradient.Rotation=0; NX.pillGradient.Parent=onyxLauncher
NX.pillShadow=onyxMake("ImageLabel",{Name="BrandPillShadow",BackgroundTransparency=1,
    Image="rbxassetid://1316045217",ImageColor3=NX.brandAccent,ImageTransparency=.68,
    ScaleType=Enum.ScaleType.Slice,SliceCenter=Rect.new(10,10,118,118),
    AnchorPoint=Vector2.new(.5,.5),Position=UDim2.new(.5,0,.5,3),
    Size=UDim2.new(1,20,1,18),ZIndex=279},onyxLauncher)
NX.brandLogo=onyxMake("Frame",{Name="BrandLogoBadge",Position=UDim2.fromOffset(7,5),
    Size=UDim2.fromOffset(21,21),BackgroundColor3=NX.brandAccent,BorderSizePixel=0,ZIndex=282},onyxLauncher)
NX.onyxRound(NX.brandLogo,8)
NX.logoGradient=Instance.new("UIGradient")
NX.logoGradient.Color= S.onyxCoreEnabled
    and ColorSequence.new(Color3.fromRGB(194,145,255),Color3.fromRGB(102,66,210))
    or ColorSequence.new(Color3.fromRGB(118,255,199),Color3.fromRGB(30,151,117))
NX.logoGradient.Rotation=45; NX.logoGradient.Parent=NX.brandLogo
NX.logoText=onyxMake("TextLabel",{Name="BrandMonogram",BackgroundTransparency=1,
    Size=UDim2.fromScale(1,1),Text=S.onyxCoreEnabled and "OC" or "NV",
    TextColor3=Color3.fromRGB(255,255,255),Font=Enum.Font.GothamBlack,
    TextSize=9,TextXAlignment=Enum.TextXAlignment.Center,ZIndex=283},NX.brandLogo)
NX.brandName=onyxMake("TextLabel",{Name="BrandName",BackgroundTransparency=1,
    Position=UDim2.fromOffset(34,0),Size=UDim2.new(1,-54,1,0),
    Text=S.onyxCoreEnabled and "ONYX CORE" or "NEXUS",
    TextColor3=Color3.fromRGB(245,245,250),Font=Enum.Font.GothamSemibold,
    TextSize=10,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=282},onyxLauncher)
NX.pillChevron=onyxMake("TextLabel",{BackgroundTransparency=1,
    AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-8,.5,0),Size=UDim2.fromOffset(10,12),
    Text="v",TextColor3=ONYX.muted,Font=Enum.Font.GothamBold,TextSize=10,ZIndex=282},onyxLauncher)

NX.launcherDragging,NX.launcherMoved,NX.launcherStart,NX.launcherPosition=false,false,nil,nil
function NX.clampBrandPill()
    local viewport=gui.AbsoluteSize
    local px=math.clamp((onyxLauncher.AbsolutePosition.X+onyxLauncher.AbsoluteSize.X/2)/math.max(1,viewport.X),.08,.92)
    local py=math.clamp(onyxLauncher.AbsolutePosition.Y/math.max(1,viewport.Y),.015,.22)
    onyxLauncher.Position=UDim2.new(px,0,py,0)
    S.brandPillX,S.brandPillY=px,py
    saveSoon()
end
NX.onyxTrack(onyxLauncher.InputBegan:Connect(function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
        NX.launcherDragging=true; NX.launcherMoved=false; NX.launcherStart=input.Position; NX.launcherPosition=onyxLauncher.Position
    end
end))
NX.onyxTrack(UserInputService.InputChanged:Connect(function(input)
    if NX.launcherDragging and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then
        local delta=input.Position-NX.launcherStart
        if math.abs(delta.X)+math.abs(delta.Y)>6 then NX.launcherMoved=true end
        local viewport=gui.AbsoluteSize
        local x=math.clamp(NX.launcherPosition.X.Offset+delta.X,-viewport.X*.42,viewport.X*.42)
        local y=math.clamp(NX.launcherPosition.Y.Offset+delta.Y,0,viewport.Y*.2)
        onyxLauncher.Position=UDim2.new(NX.launcherPosition.X.Scale,x,NX.launcherPosition.Y.Scale,y)
    end
end))
NX.onyxTrack(UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
        if NX.launcherDragging then NX.clampBrandPill() end
        NX.launcherDragging=false
    end
end))
onyxHome=onyxMake("Frame",{Name="OnyxCoreDashboard",Size=UDim2.fromScale(1,1),BackgroundColor3=Color3.fromRGB(4,6,10),
    BackgroundTransparency=.22,BorderSizePixel=0,Visible=NX.onyxOpen,ZIndex=200},gui)
NX.homeBackdrop=onyxMake("Frame",{Size=UDim2.fromScale(1,1),BackgroundColor3=Color3.fromRGB(4,7,12),BackgroundTransparency=.22,BorderSizePixel=0,ZIndex=200},onyxHome)
NX.bgGrad=Instance.new("UIGradient"); NX.bgGrad.Color=ColorSequence.new(Color3.fromRGB(7,10,18),Color3.fromRGB(21,13,35)); NX.bgGrad.Rotation=28; NX.bgGrad.Parent=NX.homeBackdrop
NX.ambientGlow=Instance.new("ImageLabel")
NX.ambientGlow.Name="OnyxAmbientGlow"; NX.ambientGlow.BackgroundTransparency=1
NX.ambientGlow.Image="rbxassetid://1316045217"; NX.ambientGlow.ImageColor3=ONYX.accent
NX.ambientGlow.ImageTransparency=.82; NX.ambientGlow.ScaleType=Enum.ScaleType.Slice
NX.ambientGlow.SliceCenter=Rect.new(10,10,118,118); NX.ambientGlow.Position=UDim2.new(.52,-180,0,-125)
NX.ambientGlow.Size=UDim2.fromOffset(370,300); NX.ambientGlow.ZIndex=199; NX.ambientGlow.Parent=onyxHome

local launcherPopup -- forward declaration for close-to-switch callbacks
NX.header=onyxMake("Frame",{Position=UDim2.new(0,20,0,18),Size=UDim2.new(1,-40,0,58),BackgroundTransparency=1,ZIndex=201},onyxHome)
-- Stage 10 shell UX: dashboard close returns to the hub chooser (never unloads the script).
NX.dashboardClose=onyxMake("TextButton",{Name="DashboardCloseAndSwitch",AnchorPoint=Vector2.new(1,0),
    Position=UDim2.new(1,-18,0,16),Size=UDim2.fromOffset(42,38),Text="×",
    Font=Enum.Font.GothamBold,TextSize=24,TextColor3=ONYX.text,
    BackgroundColor3=Color3.fromRGB(28,27,42),BackgroundTransparency=.08,
    BorderSizePixel=0,ZIndex=230},onyxHome)
NX.onyxRound(NX.dashboardClose,19); NX.onyxStroke(NX.dashboardClose,ONYX.accent,.38,1)
NX.dashboardClose.Activated:Connect(function()
    NX.onyxOpen=false
    if onyxHome then onyxHome.Visible=false end
    if onyxLauncher then onyxLauncher.Visible=true end
    if launcherPopup then launcherPopup.Visible=true end
    saveSoon()
end)

onyxText(NX.header,"Welcome back, "..tostring(player.DisplayName),22,UDim2.fromOffset(0,0),UDim2.new(.65,0,0,30),ONYX.text,true)
NX.subtitle=onyxText(NX.header,"Your NEXUS control center",11,UDim2.fromOffset(2,31),UDim2.new(.65,0,0,20),ONYX.muted,false); NX.subtitle.Name="PageSubtitle"
NX.pagePill=onyxMake("Frame",{AnchorPoint=Vector2.new(.5,0),Position=UDim2.new(.5,0,0,0),Size=UDim2.fromOffset(155,40),BackgroundColor3=ONYX.tile,BackgroundTransparency=.12,BorderSizePixel=0,ZIndex=202},NX.header)
NX.onyxRound(NX.pagePill,22); NX.onyxStroke(NX.pagePill,ONYX.edge,.65,1)
onyxPageLabel=onyxText(NX.pagePill,"Home",12,UDim2.fromOffset(12,0),UDim2.new(1,-24,1,0),ONYX.text,true)
NX.statusPill=onyxMake("Frame",{AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,0,0,0),Size=UDim2.fromOffset(185,40),BackgroundColor3=ONYX.tile,BackgroundTransparency=.12,BorderSizePixel=0,ZIndex=202},NX.header)
NX.onyxRound(NX.statusPill,22); NX.onyxStroke(NX.statusPill,ONYX.edge,.65,1)
onyxText(NX.statusPill,"NEXUS 6.1  •  CLIENT UI",10,UDim2.fromOffset(12,0),UDim2.new(1,-24,1,0),Color3.fromRGB(190,175,255),true)

local content=onyxMake("Frame",{Position=UDim2.new(0,20,0,90),Size=UDim2.new(1,-40,1,-166),BackgroundTransparency=1,ZIndex=201},onyxHome)
NX.profile=NX.onyxCard(content,"PLAYER PROFILE","Local Roblox profile",170,UDim2.new(0,0,0,0),.24)
onyxText(NX.profile,tostring(player.DisplayName),21,UDim2.fromOffset(15,58),UDim2.new(1,-30,0,30),ONYX.text,true)
onyxText(NX.profile,"@"..tostring(player.Name),11,UDim2.fromOffset(15,91),UDim2.new(1,-30,0,18),ONYX.muted,false)
onyxText(NX.profile,"User ID  "..tostring(player.UserId),10,UDim2.fromOffset(15,116),UDim2.new(1,-30,0,18),ONYX.muted,false)
NX.fpsCard=NX.onyxCard(content,"NEXUS PERFORMANCE","Live client stats",82,UDim2.new(.25,0,0,0),.23)
NX.fpsValue=onyxText(NX.fpsCard,"-- FPS",22,UDim2.fromOffset(15,49),UDim2.new(1,-30,0,24),ONYX.text,true)
NX.serverCard=NX.onyxCard(content,"THIS SERVER","Current Roblox session",82,UDim2.new(.49,0,0,0),.25)
NX.serverValue=onyxText(NX.serverCard,tostring(#Players:GetPlayers()).."/"..tostring(Players.MaxPlayers),20,UDim2.fromOffset(15,49),UDim2.new(1,-30,0,24),ONYX.text,true)
NX.quick=NX.onyxCard(content,"QUICK ACTIONS","Open existing NEXUS tools",170,UDim2.new(.75,0,0,0),.25)
onyxButton(NX.quick,"Commands",UDim2.new(.48,-5,0,42),UDim2.fromOffset(15,58),function() NX.onyxSetPage("Commands") end,true)
onyxButton(NX.quick,"Scripts",UDim2.new(.48,-5,0,42),UDim2.new(.52,0,0,58),function() NX.onyxSetPage("Scripts") end,false)
onyxButton(NX.quick,"Library",UDim2.new(.48,-5,0,42),UDim2.fromOffset(15,108),function() NX.onyxSetPage("Library") end,false)
onyxButton(NX.quick,"Settings",UDim2.new(.48,-5,0,42),UDim2.new(.52,0,0,108),function() NX.onyxSetPage("Settings") end,false)

NX.commandCard=NX.onyxCard(content,"QUICK COMMAND SEARCH","Find a tool in the existing command catalog",112,UDim2.new(0,0,0,182),.49)
NX.commandBox=onyxMake("TextBox",{Position=UDim2.fromOffset(15,56),Size=UDim2.new(1,-30,0,38),BackgroundColor3=ONYX.tile,
    BackgroundTransparency=.06,Text="",PlaceholderText="Search commands…",PlaceholderColor3=ONYX.muted,
    TextColor3=ONYX.text,Font=Enum.Font.Gotham,TextSize=12,ClearTextOnFocus=false,BorderSizePixel=0},NX.commandCard)
NX.onyxRound(NX.commandBox,14); NX.onyxStroke(NX.commandBox,ONYX.edge,.82,1)
NX.commandResult=onyxText(NX.commandCard,"Search opens the existing Commands page.",10,UDim2.fromOffset(15,96),UDim2.new(1,-30,0,15),ONYX.muted,false)
NX.onyxTrack(NX.commandBox.FocusLost:Connect(function(enter)
    local query=trim(NX.commandBox.Text)
    if query~="" then NX.commandResult.Text="Opening command catalog for: "..short(query,45); NX.onyxSetPage("Commands") end
end))
NX.infoCard=NX.onyxCard(content,"NEXUS WORKSPACE","Your existing systems stay connected",112,UDim2.new(.5,0,0,182),.49)
onyxText(NX.infoCard,"Scripts • Library • Trends • Themes • Music • Diagnostics",11,UDim2.fromOffset(15,58),UDim2.new(1,-30,0,35),ONYX.muted,false)
onyxButton(NX.infoCard,"Open workspace",UDim2.new(1,-30,0,34),UDim2.fromOffset(15,83),function() NX.onyxSetPage("Scripts") end,true)

-- Responsive card sizing: reflow the home dashboard for phone/tablet widths.
NX.quickPrefs, NX.recentCard, NX.serverDetails, NX.friendsCard, NX.scriptsSpotlight = nil, nil, nil, nil, nil
function NX.onyxResponsive()
    if not content or not content.Parent then return end
    local w=content.AbsoluteSize.X
    local narrow=w<720
    local items={NX.profile,NX.fpsCard,NX.serverCard,NX.quick,NX.commandCard,NX.infoCard}
    if narrow then
        NX.profile.Position=UDim2.new(0,0,0,0); NX.profile.Size=UDim2.new(1,0,0,145)
        NX.fpsCard.Position=UDim2.new(0,0,0,153); NX.fpsCard.Size=UDim2.new(.49,-5,0,82)
        NX.serverCard.Position=UDim2.new(.51,0,0,153); NX.serverCard.Size=UDim2.new(.49,-5,0,82)
        NX.quick.Position=UDim2.new(0,0,0,243); NX.quick.Size=UDim2.new(1,0,0,158)
        NX.commandCard.Position=UDim2.new(0,0,0,409); NX.commandCard.Size=UDim2.new(1,0,0,112)
        NX.infoCard.Position=UDim2.new(0,0,0,529); NX.infoCard.Size=UDim2.new(1,0,0,112)
        NX.quickPrefs.Position=UDim2.new(0,0,0,649); NX.quickPrefs.Size=UDim2.new(1,0,0,150)
        NX.recentCard.Position=UDim2.new(0,0,0,807); NX.recentCard.Size=UDim2.new(1,0,0,150)
        NX.serverDetails.Position=UDim2.new(0,0,0,965); NX.serverDetails.Size=UDim2.new(1,0,0,150)
        NX.friendsCard.Position=UDim2.new(0,0,0,1123); NX.friendsCard.Size=UDim2.new(1,0,0,112)
        NX.scriptsSpotlight.Position=UDim2.new(0,0,0,1243); NX.scriptsSpotlight.Size=UDim2.new(1,0,0,112)
        content.Size=UDim2.new(1,-40,1,-166)
    else
        NX.profile.Position=UDim2.new(0,0,0,0); NX.profile.Size=UDim2.new(.24,-8,0,170)
        NX.fpsCard.Position=UDim2.new(.25,0,0,0); NX.fpsCard.Size=UDim2.new(.23,-8,0,82)
        NX.serverCard.Position=UDim2.new(.49,0,0,0); NX.serverCard.Size=UDim2.new(.25,-8,0,82)
        NX.quick.Position=UDim2.new(.75,0,0,0); NX.quick.Size=UDim2.new(.25,-8,0,170)
        NX.commandCard.Position=UDim2.new(0,0,0,182); NX.commandCard.Size=UDim2.new(.49,-8,0,112)
        NX.infoCard.Position=UDim2.new(.5,0,0,182); NX.infoCard.Size=UDim2.new(.49,-8,0,112)
        NX.quickPrefs.Position=UDim2.new(0,0,0,304); NX.quickPrefs.Size=UDim2.new(.33,-8,0,150)
        NX.recentCard.Position=UDim2.new(.34,0,0,304); NX.recentCard.Size=UDim2.new(.33,-8,0,150)
        NX.serverDetails.Position=UDim2.new(.68,0,0,304); NX.serverDetails.Size=UDim2.new(.32,-8,0,150)
        NX.friendsCard.Position=UDim2.new(0,0,0,464); NX.friendsCard.Size=UDim2.new(.49,-8,0,112)
        NX.scriptsSpotlight.Position=UDim2.new(.5,0,0,464); NX.scriptsSpotlight.Size=UDim2.new(.49,-8,0,112)
    end
end
NX.onyxTrack(content:GetPropertyChangedSignal("AbsoluteSize"):Connect(NX.onyxResponsive))


-- Screenshot-inspired lower row: recent activity, local quick preferences,
-- current server/session and friend list. Toggles only change safe UI preferences.
NX.quickPrefs=NX.onyxCard(content,"QUICK TOGGLES","Fast UI preferences",150,UDim2.new(0,0,0,304),.33)
NX.recentCard=NX.onyxCard(content,"RECENT","Recent local actions",150,UDim2.new(.34,0,0,304),.33)
NX.serverDetails=NX.onyxCard(content,"THIS SERVER","Session details",150,UDim2.new(.68,0,0,304),.32)
function NX.onyxPreferenceRow(parent,label,y,initial,callback)
    onyxText(parent,label,11,UDim2.fromOffset(15,y),UDim2.new(1,-90,0,22),ONYX.text,false)
    local toggle=onyxButton(parent,initial and "ON" or "OFF",UDim2.fromOffset(54,24),UDim2.new(1,-69,0,y),nil,initial)
    toggle.Activated:Connect(function()
        initial=not initial
        toggle.Text=initial and "ON" or "OFF"
        toggle.BackgroundColor3=initial and ONYX.accent or ONYX.tile
        if callback then pcall(callback,initial) end
    end)
end
NX.onyxPreferenceRow(NX.quickPrefs,"Animations",56,S.animations,function(v) S.animations=v; saveSoon() end)
NX.onyxPreferenceRow(NX.quickPrefs,"Notifications",84,S.notifications,function(v) S.notifications=v; saveSoon() end)
NX.onyxPreferenceRow(NX.quickPrefs,"Texture overlay",112,S.textureEnabled,function(v) S.textureEnabled=v; if refreshTexture then pcall(refreshTexture) end; saveSoon() end)
onyxText(NX.recentCard,"Session bookmarks and recent runs stay in NEXUS.",11,UDim2.fromOffset(15,58),UDim2.new(1,-30,0,34),ONYX.muted,false)
onyxButton(NX.recentCard,"Open activity / diagnostics",UDim2.new(1,-30,0,34),UDim2.fromOffset(15,105),function()
    NX.onyxGoExisting({"Scripts Workspace","Diagnostics","Messages"})
end,false)
NX.placeLabel=onyxText(NX.serverDetails,"Place ID  "..tostring(game.PlaceId),10,UDim2.fromOffset(15,58),UDim2.new(1,-30,0,18),ONYX.muted,false)
NX.jobLabel=onyxText(NX.serverDetails,"Job  "..short(game.JobId,25),10,UDim2.fromOffset(15,80),UDim2.new(1,-30,0,18),ONYX.muted,false)
onyxButton(NX.serverDetails,"Copy Job ID",UDim2.new(1,-30,0,30),UDim2.fromOffset(15,108),function()
    if type(setclipboard)=="function" then pcall(setclipboard,tostring(game.JobId)); addLog("info","Server Job ID copied")
    else addLog("warn","Clipboard API unavailable in this executor") end
end,false)
NX.friendsCard=NX.onyxCard(content,"PLAYERS IN SERVER","Roblox players in this session",112,UDim2.new(0,0,0,464),.49)
NX.friendsValue=onyxText(NX.friendsCard,"",11,UDim2.fromOffset(15,58),UDim2.new(1,-30,0,40),ONYX.muted,false)
function NX.onyxRefreshPlayers()
    local names={}
    for _,plr in ipairs(Players:GetPlayers()) do
        names[#names+1]=plr.DisplayName
        if #names>=6 then break end
    end
    NX.friendsValue.Text=table.concat(names,"  •  ")
end
NX.onyxRefreshPlayers()
NX.onyxTrack(Players.PlayerAdded:Connect(NX.onyxRefreshPlayers))
NX.onyxTrack(Players.PlayerRemoving:Connect(NX.onyxRefreshPlayers))
NX.scriptsSpotlight=NX.onyxCard(content,"SCRIPT DISCOVERY","Use the built-in provider search",112,UDim2.new(.5,0,0,464),.49)
onyxText(NX.scriptsSpotlight,"ScriptBlox • RScripts • RBX search and your personal Library",11,UDim2.fromOffset(15,58),UDim2.new(1,-30,0,32),ONYX.muted,false)
onyxButton(NX.scriptsSpotlight,"Browse scripts",UDim2.new(1,-30,0,32),UDim2.fromOffset(15,82),function() NX.onyxSetPage("Scripts") end,true)
NX.onyxResponsive()

-- STAGE 11: bottom dock mirrors the screenshot navigation and adapts to narrow screens.
onyxNav=onyxMake("Frame",{Name="OnyxBottomNavigation",AnchorPoint=Vector2.new(.5,1),Position=UDim2.new(.5,0,1,-14),
    Size=UDim2.new(.92,0,0,54),BackgroundColor3=ONYX.glass,BackgroundTransparency=.08,BorderSizePixel=0,ZIndex=220},onyxHome)
onyxNav.Size=UDim2.new(.92,0,0,54)
NX.onyxRound(onyxNav,28); NX.onyxStroke(onyxNav,ONYX.edge,.42,1.1)
NX.navItems={{"⌂","Home"},{"▦","Commands"},{"♙","Social"},{"♫","Music"},{"</>","Scripts"},{"⚙","Settings"},{"✦","Plus"}}
NX.navButtons={}
for i,item in ipairs(NX.navItems) do
    local b=onyxMake("TextButton",{Name="Dock_"..item[2],Text=item[2],TextYAlignment=Enum.TextYAlignment.Bottom,
        Size=UDim2.new(1/#NX.navItems,-4,1,-8),Position=UDim2.new((i-1)/#NX.navItems,2,0,4),
        BackgroundColor3=item[2]=="Home" and ONYX.accent or ONYX.tile,
        BackgroundTransparency=item[2]=="Home" and .1 or .42,TextColor3=ONYX.text,
        Font=Enum.Font.GothamMedium,TextSize=9,TextWrapped=true,BorderSizePixel=0,
        AutoButtonColor=false,ZIndex=221},onyxNav)
    NX.onyxRound(b,18)
    NX.glyphIcon(b,item[1],ONYX.text,20,UDim2.new(.5,-10,0,5))
    NX.navButtons[item[2]]=b
    NX.onyxTrack(b.Activated:Connect(function()
        local page=item[2]
        if page=="Social" then page="Plus" end
        NX.onyxSetPage(page)
        for name,button in pairs(NX.navButtons) do
            local selected=(name==item[2])
            tween(button,.16,{BackgroundTransparency=selected and .08 or .42,
                BackgroundColor3=selected and ONYX.accent or ONYX.tile})
        end
    end))
end

launcherPopup=onyxMake("Frame",{Name="NexusOnyxProjectPicker",AnchorPoint=Vector2.new(.5,0),
    Position=UDim2.new(NX.pillSavedX,0,NX.pillSavedY,36),Size=UDim2.fromOffset(224,154),
    BackgroundColor3=ONYX.glass,BackgroundTransparency=.06,Visible=false,BorderSizePixel=0,ZIndex=290},gui)
NX.onyxRound(launcherPopup,18); NX.onyxStroke(launcherPopup,ONYX.accent,.4,1)
onyxText(launcherPopup,"PROJECT SWITCHER",10,UDim2.fromOffset(14,8),UDim2.new(1,-28,0,18),ONYX.muted,true)
onyxText(launcherPopup,"Switch shell • no rejoin needed",9,UDim2.fromOffset(14,24),UDim2.new(1,-28,0,15),Color3.fromRGB(174,165,201),false)

onyxButton(launcherPopup,"NV   NEXUS",UDim2.new(1,-24,0,30),UDim2.fromOffset(12,40),function()
    S.onyxCoreEnabled=false; NX.onyxOpen=false; onyxHome.Visible=false; root.Visible=true
    NX.brandName.Text="NEXUS"; NX.logoText.Text="NV"; NX.brandLogo.BackgroundColor3=Color3.fromRGB(75,210,157)
    NX.pillStroke.Color=Color3.fromRGB(75,210,157); NX.pillShadow.ImageColor3=Color3.fromRGB(75,210,157)
    launcherPopup.Visible=false; saveSoon()
end,false)
onyxButton(launcherPopup,"OC   ONYX CORE",UDim2.new(1,-24,0,30),UDim2.fromOffset(12,76),function()
    S.onyxCoreEnabled=true; NX.onyxOpen=true; root.Visible=false; onyxHome.Visible=true
    NX.brandName.Text="ONYX CORE"; NX.logoText.Text="OC"; NX.brandLogo.BackgroundColor3=Color3.fromRGB(160,118,255)
    NX.pillStroke.Color=Color3.fromRGB(160,118,255); NX.pillShadow.ImageColor3=Color3.fromRGB(160,118,255)
    launcherPopup.Visible=false; saveSoon()
end,true)
NX.languageLabel=onyxText(launcherPopup,S.language=="RU" and "ЯЗЫК" or "LANGUAGE",9,
    UDim2.fromOffset(14,116),UDim2.new(.35,0,0,24),ONYX.muted,true)
NX.englishButton=onyxButton(launcherPopup,"EN",UDim2.new(.27,-4,0,26),UDim2.new(.38,0,0,115),function()
    S.language="EN"
    if type(NX.applyLanguage)=="function" then pcall(NX.applyLanguage) end
    NX.languageLabel.Text="LANGUAGE"
    saveSoon()
end,false)
NX.russianButton=onyxButton(launcherPopup,"RU",UDim2.new(.27,-4,0,26),UDim2.new(.68,0,0,115),function()
    S.language="RU"
    if type(NX.applyLanguage)=="function" then pcall(NX.applyLanguage) end
    NX.languageLabel.Text="ЯЗЫК"
    saveSoon()
end,false)
NX.onyxTrack(onyxLauncher.Activated:Connect(function()
    if NX.launcherMoved then NX.launcherMoved=false; return end
    launcherPopup.Position=UDim2.new(onyxLauncher.Position.X.Scale,0,onyxLauncher.Position.Y.Scale,36)
    launcherPopup.Visible=not launcherPopup.Visible
    if S.animations and not S.lowEffects then
        launcherPopup.BackgroundTransparency=.25
        tween(launcherPopup,.18,{BackgroundTransparency=.06},Enum.EasingStyle.Quad)
    end
end))
function NX.setShell(name)
    local onyxOn = name == "ONYX"
    S.onyxCoreEnabled = onyxOn; NX.onyxOpen = onyxOn
    if onyxHome then onyxHome.Visible = onyxOn end
    root.Visible = not onyxOn
    local brandColor = onyxOn and Color3.fromRGB(160,118,255) or Color3.fromRGB(75,210,157)
    NX.brandName.Text = onyxOn and "ONYX CORE" or "NEXUS"
    NX.logoText.Text = onyxOn and "OC" or "NV"
    NX.brandLogo.BackgroundColor3 = brandColor
    NX.pillStroke.Color = brandColor; NX.pillShadow.ImageColor3 = brandColor
    launcherPopup.Visible = false
    saveSoon()
end
-- The default is Onyx dashboard. The legacy NEXUS pages are reached through the pill navigation.
onyxHome.Visible=NX.onyxOpen
root.Visible=not NX.onyxOpen
NX.brandName.Text=ONYX.enabled and "ONYX CORE" or "NEXUS"
NX.logoText.Text=ONYX.enabled and "OC" or "NV"
NX.brandLogo.BackgroundColor3=ONYX.enabled and Color3.fromRGB(160,118,255) or Color3.fromRGB(75,210,157)
NX.pillStroke.Color=NX.brandLogo.BackgroundColor3
NX.pillShadow.ImageColor3=NX.brandLogo.BackgroundColor3
-- Lightweight stats refresh only while dashboard is alive and visible.
NX.onyxFrameCounter=0
NX.onyxLastFrameCount=0
NX.onyxTrack(NX.RunService.RenderStepped:Connect(function()
    NX.onyxFrameCounter+=1
end))
task.spawn(function()
    while alive and onyxHome and onyxHome.Parent do
        task.wait(1)
        if onyxHome.Visible then
            local fps=NX.onyxFrameCounter-NX.onyxLastFrameCount
            NX.onyxLastFrameCount=NX.onyxFrameCounter
            NX.fpsValue.Text=tostring(math.clamp(fps,0,360)).." FPS"
            NX.serverValue.Text=tostring(#Players:GetPlayers()).."/"..tostring(Players.MaxPlayers)
        end
    end
end)
-- Teardown ownership follows the existing cleanup lifecycle.
table.insert(NX.conns, {Disconnect=function()

---------------------------------------------------------------------------
-- ONYX CORE • MODULAR FEATURE LAYER (Stage 10 expansion)
-- Runs on top of the latest Stage 10 Full base; legacy NEXUS systems remain.
-- Safe client-side utilities only. No anti-cheat bypass or remote-player
-- manipulation is implemented in this layer.
---------------------------------------------------------------------------

local OnyxModules = {
    Launcher = { id = "Launcher", title = "Project Switcher", ready = true },
    Home = { id = "Home", title = "Home Dashboard", ready = true },
    Commands = { id = "Commands", title = "Local Controls", ready = true },
    Scripts = { id = "Scripts", title = "Script Discovery", ready = true },
    Music = { id = "Music", title = "Music Player", ready = true },
    Social = { id = "Social", title = "Server Players", ready = true },
    Settings = { id = "Settings", title = "Settings & Configs", ready = true },
}

local OnyxRuntime = {
    page = "Home",
    opened = true,
    prefix = ";",
    toggleKey = Enum.KeyCode.RightControl,
    selectedPlayer = nil,
    favoriteCommands = {},
    scriptFavorites = {},
    musicTracks = {},
    playlists = {},
    loopMusic = false,
    currentTrack = 1,
    sound = nil,
    localToggles = { AntiSpam = true, Nametags = false, Animations = true },
    movement = { WalkSpeed = 16, JumpPower = 50, FOV = 70, KeepAfterRespawn = true },
    connections = {},
    widgets = {},
}

local function OnyxSafeCall(label, fn, ...)
    local args = {...}
    local ok, result = pcall(function() return fn(table.unpack(args)) end)
    if not ok then
        pcall(function() addLog("warn", "Onyx " .. tostring(label) .. ": " .. tostring(result)) end)
        return false, result
    end
    return true, result
end

local function OnyxTrackConnection(conn)
    if conn then
        table.insert(OnyxRuntime.connections, conn)
    end
    return conn
end

local function OnyxSaveLocalConfig()
    S.onyxLocalConfig = {
        prefix = OnyxRuntime.prefix,
        toggleKey = OnyxRuntime.toggleKey.Name,
        favorites = OnyxRuntime.favoriteCommands,
        scriptFavorites = OnyxRuntime.scriptFavorites,
        localToggles = OnyxRuntime.localToggles,
        movement = OnyxRuntime.movement,
        page = OnyxRuntime.page,
        loopMusic = OnyxRuntime.loopMusic,
    }
    OnyxSafeCall("config save", saveSoon)
end

local function OnyxLoadLocalConfig()
    local cfg = type(S.onyxLocalConfig) == "table" and S.onyxLocalConfig or {}
    if type(cfg.prefix) == "string" and #cfg.prefix <= 4 then OnyxRuntime.prefix = cfg.prefix end
    if type(cfg.toggleKey) == "string" then
        local key = Enum.KeyCode[cfg.toggleKey]
        if key then OnyxRuntime.toggleKey = key end
    end
    if type(cfg.favorites) == "table" then OnyxRuntime.favoriteCommands = cfg.favorites end
    if type(cfg.scriptFavorites) == "table" then OnyxRuntime.scriptFavorites = cfg.scriptFavorites end
    if type(cfg.localToggles) == "table" then
        for k,v in pairs(cfg.localToggles) do
            if OnyxRuntime.localToggles[k] ~= nil and type(v) == "boolean" then
                OnyxRuntime.localToggles[k] = v
            end
        end
    end
    if type(cfg.movement) == "table" then
        for k,v in pairs(cfg.movement) do
            if OnyxRuntime.movement[k] ~= nil and type(v) == type(OnyxRuntime.movement[k]) then
                OnyxRuntime.movement[k] = v
            end
        end
    end
    if type(cfg.page) == "string" and OnyxModules[cfg.page] then OnyxRuntime.page = cfg.page end
    if type(cfg.loopMusic) == "boolean" then OnyxRuntime.loopMusic = cfg.loopMusic end
end
OnyxLoadLocalConfig()

local function OnyxGetCharacterParts()
    local char = player.Character
    if not char then return nil, nil, nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local root = char:FindFirstChild("HumanoidRootPart")
    return char, hum, root
end

local function OnyxApplyMovement()
    local _, hum = OnyxGetCharacterParts()
    if not hum then return false end
    OnyxSafeCall("WalkSpeed", function() hum.WalkSpeed = math.clamp(tonumber(OnyxRuntime.movement.WalkSpeed) or 16, 0, 100) end)
    OnyxSafeCall("JumpPower", function()
        hum.UseJumpPower = true
        hum.JumpPower = math.clamp(tonumber(OnyxRuntime.movement.JumpPower) or 50, 0, 150)
    end)
    OnyxSafeCall("FOV", function()
        local cam = workspace.CurrentCamera
        if cam then cam.FieldOfView = math.clamp(tonumber(OnyxRuntime.movement.FOV) or 70, 40, 120) end
    end)
    return true
end

OnyxTrackConnection(player.CharacterAdded:Connect(function()
    task.wait(.35)
    if OnyxRuntime.movement.KeepAfterRespawn then OnyxApplyMovement() end
end))


local function OnyxCreateWindow()
    local old = gui:FindFirstChild("OnyxCoreFeatureShell")
    if old then old:Destroy() end

    -- ONYX CORE UI RECONSTRUCTION • Stage 10 visual shell only.
    -- All pages, nested settings sections, cards and dock are presentation scaffolding.
    local shell = Instance.new("Frame")
    shell.Name = "OnyxCoreFeatureShell"
    shell.AnchorPoint = Vector2.new(.5,.5)
    shell.Position = UDim2.fromScale(.5,.52)
    shell.Size = UDim2.new(.94,0,.84,0)
    shell.BackgroundColor3 = Color3.fromRGB(9,11,17)
    shell.BackgroundTransparency = .08
    shell.BorderSizePixel = 0
    shell.Visible = false
    shell.ZIndex = 350
    shell.ClipsDescendants = true
    shell.Parent = gui
    local shellCorner = Instance.new("UICorner"); shellCorner.CornerRadius=UDim.new(0,24); shellCorner.Parent=shell
    local shellStroke = Instance.new("UIStroke"); shellStroke.Color=Color3.fromRGB(126,104,210); shellStroke.Transparency=.25; shellStroke.Thickness=1.25; shellStroke.Parent=shell
    local shellGradient = Instance.new("UIGradient")
    shellGradient.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(18,20,31)),ColorSequenceKeypoint.new(1,Color3.fromRGB(8,10,15))})
    shellGradient.Rotation=28; shellGradient.Parent=shell
    local scale = Instance.new("UIScale"); scale.Scale=math.clamp((gui.AbsoluteSize.X or 900)/1040,.62,1); scale.Parent=shell

    local function ui(parent, class, props)
        local o=Instance.new(class)
        for k,v in pairs(props or {}) do pcall(function() o[k]=v end) end
        o.Parent=parent
        return o
    end
    local function corner(o,r)
        local c=Instance.new("UICorner"); c.CornerRadius=UDim.new(0,r or 12); c.Parent=o; return c
    end
    local function stroke(o,color,trans,thick)
        local s=Instance.new("UIStroke"); s.Color=color or Color3.fromRGB(105,92,155); s.Transparency=trans or .65; s.Thickness=thick or 1; s.Parent=o; return s
    end
    local function label(parent,text,pos,size,color,font,textSize,align)
        local lb=ui(parent,"TextLabel",{BackgroundTransparency=1,Position=pos,Size=size,Text=text,
            TextColor3=color or Color3.fromRGB(228,230,242),Font=font or Enum.Font.Gotham,
            TextSize=textSize or 12,TextXAlignment=align or Enum.TextXAlignment.Left,
            TextYAlignment=Enum.TextYAlignment.Center,TextWrapped=true,ZIndex=parent.ZIndex+1})
        if NX.GLYPH_LUCIDE[text] then
            lb.Text=""
            NX.glyphIcon(lb,text,color or Color3.fromRGB(228,230,242),math.clamp(math.floor((textSize or 12)*1.45),14,28))
        end
        return lb
    end
    local function card(parent,title,sub,h)
        local f=ui(parent,"Frame",{Size=UDim2.new(1,0,0,h or 112),BackgroundColor3=Color3.fromRGB(20,23,34),
            BackgroundTransparency=.13,BorderSizePixel=0,ZIndex=parent.ZIndex+1})
        corner(f,16); stroke(f,Color3.fromRGB(112,101,158),.76,1)
        label(f,title,UDim2.fromOffset(15,10),UDim2.new(1,-30,0,22),Color3.fromRGB(238,235,250),Enum.Font.GothamBold,13)
        if sub and sub~="" then label(f,sub,UDim2.fromOffset(15,34),UDim2.new(1,-30,0,30),Color3.fromRGB(143,149,169),Enum.Font.Gotham,10) end
        return f
    end
    local function chip(parent,text,x,w,accent)
        local b=ui(parent,"TextButton",{Position=UDim2.fromOffset(x,66),Size=UDim2.fromOffset(w,27),
            Text=text,AutoButtonColor=false,BackgroundColor3=accent and Color3.fromRGB(100,77,174) or Color3.fromRGB(31,34,48),
            BackgroundTransparency=accent and .06 or .16,TextColor3=accent and Color3.fromRGB(250,247,255) or Color3.fromRGB(171,176,194),
            Font=Enum.Font.GothamMedium,TextSize=10,ZIndex=parent.ZIndex+2})
        corner(b,9); return b
    end
    local function mockRow(parent,icon,title,desc,tag)
        local rowCount=(parent:GetAttribute("OnyxMockRowCount") or 0)+1
        parent:SetAttribute("OnyxMockRowCount",rowCount)
        local rowY=52+(rowCount-1)*59
        local currentHeight=parent.Size.Y.Offset
        if rowY+56>currentHeight then
            parent.Size=UDim2.new(parent.Size.X.Scale,parent.Size.X.Offset,parent.Size.Y.Scale,rowY+58)
        end
        local r=ui(parent,"Frame",{Position=UDim2.fromOffset(0,rowY),Size=UDim2.new(1,0,0,54),BackgroundColor3=Color3.fromRGB(26,29,42),
            BackgroundTransparency=.22,BorderSizePixel=0,ZIndex=parent.ZIndex+2})
        corner(r,12)
        local glyph=ui(r,"Frame",{Position=UDim2.fromOffset(10,9),Size=UDim2.fromOffset(35,35),
            BackgroundColor3=Color3.fromRGB(56,47,83),BorderSizePixel=0,ZIndex=r.ZIndex+1})
        corner(glyph,10); label(glyph,icon,UDim2.fromOffset(0,0),UDim2.fromScale(1,1),Color3.fromRGB(203,188,255),Enum.Font.GothamBold,13,Enum.TextXAlignment.Center)
        label(r,title,UDim2.fromOffset(54,7),UDim2.new(1,-120,0,20),Color3.fromRGB(229,231,242),Enum.Font.GothamSemibold,11)
        label(r,desc,UDim2.fromOffset(54,27),UDim2.new(1,-120,0,17),Color3.fromRGB(130,138,159),Enum.Font.Gotham,9)
        if tag then
            local t=ui(r,"TextLabel",{AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-10,.5,0),Size=UDim2.fromOffset(54,22),
                Text=tag,BackgroundColor3=Color3.fromRGB(49,43,70),TextColor3=Color3.fromRGB(190,171,246),
                Font=Enum.Font.GothamMedium,TextSize=9,BorderSizePixel=0,ZIndex=r.ZIndex+2})
            corner(t,8)
        end
        return r
    end
    local function stack(parent,padding)
        local l=Instance.new("UIListLayout"); l.Padding=UDim.new(0,padding or 10); l.SortOrder=Enum.SortOrder.LayoutOrder; l.Parent=parent
        local p=Instance.new("UIPadding"); p.PaddingTop=UDim.new(0,2); p.PaddingBottom=UDim.new(0,12); p.PaddingLeft=UDim.new(0,2); p.PaddingRight=UDim.new(0,2); p.Parent=parent
        return l
    end

    -- Ambient glass halo / subtle top lighting.
    local halo=ui(shell,"Frame",{Position=UDim2.new(0,0,0,0),Size=UDim2.new(1,0,0,3),
        BackgroundColor3=Color3.fromRGB(153,123,255),BackgroundTransparency=.28,BorderSizePixel=0,ZIndex=351})
    local haloGrad=Instance.new("UIGradient"); haloGrad.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.2,.15),NumberSequenceKeypoint.new(.8,.15),NumberSequenceKeypoint.new(1,1)}); haloGrad.Parent=halo

    local sidebar=ui(shell,"Frame",{Position=UDim2.fromOffset(12,12),Size=UDim2.new(0,154,1,-24),
        BackgroundColor3=Color3.fromRGB(15,17,26),BackgroundTransparency=.12,BorderSizePixel=0,ZIndex=351})
    corner(sidebar,19); stroke(sidebar,Color3.fromRGB(98,87,143),.8,1)
    local brandMark=ui(sidebar,"Frame",{Position=UDim2.fromOffset(13,14),Size=UDim2.fromOffset(34,34),
        BackgroundColor3=Color3.fromRGB(88,66,156),BorderSizePixel=0,ZIndex=352})
    corner(brandMark,11)
    label(brandMark,"✦",UDim2.fromOffset(0,0),UDim2.fromScale(1,1),Color3.fromRGB(242,231,255),Enum.Font.GothamBold,17,Enum.TextXAlignment.Center)
    label(sidebar,"ONYX",UDim2.fromOffset(55,12),UDim2.fromOffset(78,20),Color3.fromRGB(245,242,255),Enum.Font.GothamBlack,16)
    label(sidebar,"CORE  /  NOVA LAB",UDim2.fromOffset(55,31),UDim2.fromOffset(90,14),Color3.fromRGB(123,128,151),Enum.Font.GothamMedium,8)
    label(sidebar,"WORKSPACE",UDim2.fromOffset(14,66),UDim2.new(1,-28,0,17),Color3.fromRGB(107,114,136),Enum.Font.GothamBold,8)

    local navHolder=ui(sidebar,"Frame",{Position=UDim2.fromOffset(8,88),Size=UDim2.new(1,-16,0,264),
        BackgroundTransparency=1,ZIndex=352})
    local navList=Instance.new("UIListLayout"); navList.Padding=UDim.new(0,5); navList.Parent=navHolder
    local pages={}
    local navButtons={}
    local pageNames={"Home","Commands","Scripts","Music","Plus / Social","Settings"}
    local pageIcons={Home="⌂",Commands="⌘",Scripts="▤",Music="♫",["Plus / Social"]="◎",Settings="⚙"}
    local function navButton(name)
        local b=ui(navHolder,"TextButton",{Size=UDim2.new(1,0,0,37),Text="",BackgroundColor3=Color3.fromRGB(85,65,147),
            BackgroundTransparency=1,AutoButtonColor=false,BorderSizePixel=0,ZIndex=353})
        corner(b,11)
        local ic=label(b,pageIcons[name] or "•",UDim2.fromOffset(10,0),UDim2.fromOffset(24,37),Color3.fromRGB(151,157,179),Enum.Font.GothamBold,14,Enum.TextXAlignment.Center)
        local tx=label(b,name,UDim2.fromOffset(39,0),UDim2.new(1,-45,1,0),Color3.fromRGB(151,157,179),Enum.Font.GothamMedium,10)
        navButtons[name]={button=b,icon=ic,text=tx}
        return b
    end
    for _,n in ipairs(pageNames) do navButton(n) end
    local sideStatus=ui(sidebar,"Frame",{AnchorPoint=Vector2.new(0,1),Position=UDim2.new(0,10,1,-10),Size=UDim2.new(1,-20,0,51),
        BackgroundColor3=Color3.fromRGB(23,26,38),BackgroundTransparency=.12,BorderSizePixel=0,ZIndex=352})
    corner(sideStatus,12)
    local dot=ui(sideStatus,"Frame",{Position=UDim2.fromOffset(10,14),Size=UDim2.fromOffset(7,7),BackgroundColor3=Color3.fromRGB(118,220,171),BorderSizePixel=0,ZIndex=353}); corner(dot,4)
    label(sideStatus,"UI SHELL READY",UDim2.fromOffset(23,8),UDim2.new(1,-28,0,16),Color3.fromRGB(180,190,204),Enum.Font.GothamBold,8)
    label(sideStatus,"Stage 10  •  Preview",UDim2.fromOffset(23,24),UDim2.new(1,-28,0,14),Color3.fromRGB(112,121,143),Enum.Font.Gotham,8)

    -- Screenshot reference uses a wide card workspace with navigation along the bottom.
    -- Keep the original sidebar controls alive for compatibility, but hide the duplicate rail.
    sidebar.Visible=false
    local content=ui(shell,"Frame",{Position=UDim2.fromOffset(12,12),Size=UDim2.new(1,-24,1,-24),
        BackgroundTransparency=1,ZIndex=351})
    local topbar=ui(content,"Frame",{Size=UDim2.new(1,0,0,54),BackgroundTransparency=1,ZIndex=352})
    label(topbar,"Welcome to Onyx Core",UDim2.fromOffset(0,0),UDim2.new(1,-130,0,25),Color3.fromRGB(239,237,250),Enum.Font.GothamBold,17)
    label(topbar,"A refined workspace for your NOVA experience",UDim2.fromOffset(0,27),UDim2.new(1,-130,0,17),Color3.fromRGB(130,137,159),Enum.Font.Gotham,9)
    local searchBox=ui(topbar,"TextBox",{AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-48,.5,0),Size=UDim2.fromOffset(132,31),
        BackgroundColor3=Color3.fromRGB(27,30,43),BackgroundTransparency=.1,BorderSizePixel=0,Text="",PlaceholderText="⌕  Search UI",
        PlaceholderColor3=Color3.fromRGB(115,123,145),TextColor3=Color3.fromRGB(221,224,237),Font=Enum.Font.Gotham,TextSize=9,
        ClearTextOnFocus=false,ZIndex=353})
    corner(searchBox,10); stroke(searchBox,Color3.fromRGB(99,90,137),.8,1)
    local close=ui(topbar,"TextButton",{AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,0,.5,0),Size=UDim2.fromOffset(34,31),
        Text="×",BackgroundColor3=Color3.fromRGB(39,35,51),BackgroundTransparency=.05,TextColor3=Color3.fromRGB(230,223,246),
        Font=Enum.Font.GothamBold,TextSize=18,AutoButtonColor=false,ZIndex=353})
    corner(close,10); stroke(close,Color3.fromRGB(122,99,176),.6,1)
    OnyxRuntime.widgets.closeButton=close
    close.Activated:Connect(function()
        shell.Visible=false; OnyxRuntime.opened=false
        if onyxLauncher then onyxLauncher.Visible=true end
        if launcherPopup then launcherPopup.Visible=true end
    end)

    local pageHost=ui(content,"Frame",{Position=UDim2.fromOffset(0,60),Size=UDim2.new(1,0,1,-112),
        BackgroundTransparency=1,ZIndex=352})
    local function makePage(name)
        local sc=ui(pageHost,"ScrollingFrame",{Name="Page_"..name:gsub("[^%w]",""),Size=UDim2.fromScale(1,1),
            CanvasSize=UDim2.new(0,0,0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,
            ScrollBarThickness=3,ScrollBarImageColor3=Color3.fromRGB(113,94,171),
            BackgroundTransparency=1,BorderSizePixel=0,Visible=false,ZIndex=353})
        stack(sc,10)
        pages[name]=sc
        return sc
    end
    local function heading(parent,title,subtitle)
        local f=ui(parent,"Frame",{Size=UDim2.new(1,0,0,47),BackgroundTransparency=1,ZIndex=354})
        label(f,title,UDim2.fromOffset(0,0),UDim2.new(1,0,0,24),Color3.fromRGB(235,233,248),Enum.Font.GothamBold,15)
        label(f,subtitle,UDim2.fromOffset(0,25),UDim2.new(1,0,0,17),Color3.fromRGB(125,133,155),Enum.Font.Gotham,9)
        return f
    end
    local function section(parent,title,subtitle,height)
        local f=card(parent,title,subtitle,height or 106)
        return f
    end

    -- HOME: full dashboard layout, decorative/live-looking data fields are placeholders only.
    do
        local p=makePage("Home"); heading(p,"Home Dashboard","Your overview, quick access and workspace status")
        local hero=section(p,"GOOD EVENING  •  PLAYER","Welcome back. Your Onyx workspace is ready to personalize.",112)
        label(hero,"NOVA",UDim2.fromOffset(16,60),UDim2.fromOffset(65,30),Color3.fromRGB(198,180,255),Enum.Font.GothamBlack,24)
        label(hero,"CORE EXPERIENCE",UDim2.fromOffset(86,65),UDim2.new(1,-100,0,20),Color3.fromRGB(173,179,199),Enum.Font.GothamBold,10)
        local stats=ui(p,"Frame",{Size=UDim2.new(1,0,0,80),BackgroundTransparency=1,ZIndex=354})
        local statLayout=Instance.new("UIListLayout"); statLayout.FillDirection=Enum.FillDirection.Horizontal; statLayout.Padding=UDim.new(0,8); statLayout.Parent=stats
        for _,v in ipairs({{"FPS","—","Performance"},{"PLAYERS","— / —","Server population"},{"PING","— ms","Connection"}}) do
            local c=ui(stats,"Frame",{Size=UDim2.new(1/3,-6,1,0),BackgroundColor3=Color3.fromRGB(20,23,35),BackgroundTransparency=.1,BorderSizePixel=0,ZIndex=355}); corner(c,13); stroke(c,Color3.fromRGB(105,94,151),.8,1)
            label(c,v[1],UDim2.fromOffset(12,9),UDim2.new(1,-20,0,15),Color3.fromRGB(125,132,153),Enum.Font.GothamBold,8)
            label(c,v[2],UDim2.fromOffset(12,26),UDim2.new(1,-20,0,22),Color3.fromRGB(235,231,249),Enum.Font.GothamBold,14)
            label(c,v[3],UDim2.fromOffset(12,51),UDim2.new(1,-20,0,13),Color3.fromRGB(115,122,143),Enum.Font.Gotham,8)
        end
        local playerCard=section(p,"PLAYER PROFILE","Avatar preview • Display name • Username • User ID • Account age",98)
        mockRow(playerCard,"◉","Roblox Profile","Player details will be populated in a later feature pass","PROFILE")
        local server=section(p,"SERVER INFORMATION","Place ID • Job ID • Uptime • Rejoin • Server Hop • Copy Link",105)
        mockRow(server,"⌁","Current server","Server metadata and actions are UI placeholders","SERVER")
        local quick=section(p,"QUICK ACCESS","Your frequently used modules in one place",94)
        mockRow(quick,"✦","Quick actions","Command bar • Favorites • Recent scripts • Configs","SHORTCUTS")
        local mini=section(p,"MINI PLAYER","Track title • Cover art • Timeline • Playback controls",84)
        mockRow(mini,"♫","Nothing playing","Music controls will be wired in a later stage","PLAYER")
    end

    -- COMMANDS: visual category cards only, no command execution wired here.
    do
        local p=makePage("Commands"); heading(p,"Commands & Controls","A clean command workspace • UI-only preview")
        local bar=section(p,"COMMAND BAR","Search commands, type a prefix or browse favorites",82)
        local tb=ui(bar,"TextBox",{Position=UDim2.fromOffset(14,52),Size=UDim2.new(1,-28,0,25),BackgroundColor3=Color3.fromRGB(29,32,46),
            Text="",PlaceholderText="Type to search commands…",PlaceholderColor3=Color3.fromRGB(111,120,143),TextColor3=Color3.fromRGB(224,227,240),
            Font=Enum.Font.Gotham,TextSize=10,BorderSizePixel=0,ZIndex=356}); corner(tb,8)
        local movement=section(p,"MOVEMENT","Speed, jump and field-of-view controls",126)
        mockRow(movement,"↗","Walk Speed","Current value • slider and step buttons","LOCAL")
        mockRow(movement,"↑","Jump Power","Current value • slider and step buttons","LOCAL")
        mockRow(movement,"◉","Field of View","Current value • slider and step buttons","LOCAL")
        local toggles=section(p,"PLAYER UTILITIES","Toggle cards and status indicators • no actions connected",166)
        for _,v in ipairs({{"✈","Fly","Movement module UI"},{"◌","Noclip","Collision module UI"},{"∞","Infinite Jump","Jump module UI"},{"◇","Float","Movement module UI"}}) do mockRow(toggles,v[1],v[2],v[3],"SOON") end
        local favorites=section(p,"FAVORITES & COMMAND LIST","Categories • filters • command details • favorites",80); mockRow(favorites,"☆","Favorite commands","Your saved commands will appear here","EMPTY")
    end

    -- SCRIPTS: connected search front-end. Results use the existing, audited provider
    -- handlers and Trends renderer instead of a second disconnected mock catalog.
    do
        local p=makePage("Scripts"); heading(p,"Script Library","Search and inspect community catalog entries")
        local searchCard=section(p,"DISCOVER SCRIPTS","Search ScriptBlox, RScripts or RBX using the existing provider integration",126)
        local input=ui(searchCard,"TextBox",{Position=UDim2.fromOffset(14,51),Size=UDim2.new(1,-28,0,29),BackgroundColor3=Color3.fromRGB(29,32,46),
            Text="",PlaceholderText="Search by game, title or keyword…",PlaceholderColor3=Color3.fromRGB(111,120,143),TextColor3=Color3.fromRGB(224,227,240),
            ClearTextOnFocus=false,Font=Enum.Font.Gotham,TextSize=11,BorderSizePixel=0,ZIndex=356}); corner(input,8)
        local sourceRow=ui(searchCard,"Frame",{Position=UDim2.fromOffset(14,88),Size=UDim2.new(1,-28,0,27),BackgroundTransparency=1,ZIndex=356})
        local sourceNames={"ScriptBlox","RScripts","RBX"}; local sourceButtons={}; local activeSource="ScriptBlox"
        for i,name in ipairs(sourceNames) do
            local b=ui(sourceRow,"TextButton",{Position=UDim2.new((i-1)/3,0,0,0),Size=UDim2.new(1/3,-5,1,0),
                Text=name,BackgroundColor3=(i==1 and Color3.fromRGB(83,64,145) or Color3.fromRGB(35,37,52)),
                TextColor3=Color3.fromRGB(226,222,242),Font=Enum.Font.GothamBold,TextSize=9,BorderSizePixel=0,AutoButtonColor=true,ZIndex=357})
            corner(b,7); sourceButtons[name]=b
            b.Activated:Connect(function()
                activeSource=name
                for source,buttonObject in pairs(sourceButtons) do
                    buttonObject.BackgroundColor3=(source==activeSource and Color3.fromRGB(83,64,145) or Color3.fromRGB(35,37,52))
                end
            end)
        end
        local runSearch=ui(searchCard,"TextButton",{Position=UDim2.new(1,-112,1,-1),Size=UDim2.fromOffset(98,25),
            Text="SEARCH  →",BackgroundColor3=Color3.fromRGB(83,64,145),TextColor3=Color3.fromRGB(245,242,255),
            Font=Enum.Font.GothamBold,TextSize=9,BorderSizePixel=0,AutoButtonColor=true,ZIndex=358})
        corner(runSearch,7)
        local status=label(searchCard,"Choose a source and enter a search term.",UDim2.fromOffset(14,116),UDim2.new(1,-132,0,14),
            Color3.fromRGB(139,145,166),Enum.Font.Gotham,8)
        local function submitCatalogSearch()
            local query=string.gsub(tostring(input.Text or ""),"^%s*(.-)%s*$","%1")
            if query=="" then status.Text="Enter a game, title or keyword first."; return end
            if remoteSearchBusy then status.Text="A search is already running. Please wait…"; return end
            search.Text=query
            selectedSearchSource=activeSource
            status.Text="Searching "..activeSource.."…"
            switch("Trends")
            task.defer(function()
                if activeSource=="RScripts" then NX.searchRScripts()
                elseif activeSource=="RBX" then MP.searchRbx()
                else NX.searchScriptBlox() end
            end)
        end
        runSearch.Activated:Connect(submitCatalogSearch)
        input.FocusLost:Connect(function(enterPressed) if enterPressed then submitCatalogSearch() end end)
        local info=section(p,"HOW SEARCH WORKS","Live results are rendered by the shared Trends workspace",82)
        mockRow(info,"⌕","Shared provider results","Search opens the existing results view with source attribution, paging and provider error handling","CONNECTED")
        local saved=section(p,"MY LIBRARY","Your locally saved entries and favorites",90)
        mockRow(saved,"☆","Local collection","Saved items remain in your existing Library; this panel does not overwrite stored data","LIBRARY")
    end

    -- MUSIC: polished mini player and library scaffolding.
    do
        local p=makePage("Music"); heading(p,"Music Studio","Player • Library • Playlists • Lyrics")
        local playerCard=section(p,"NOW PLAYING","Track information and player controls • UI only",155)
        local cover=ui(playerCard,"Frame",{Position=UDim2.fromOffset(15,57),Size=UDim2.fromOffset(72,72),BackgroundColor3=Color3.fromRGB(57,43,89),BorderSizePixel=0,ZIndex=356}); corner(cover,14)
        label(cover,"♫",UDim2.fromOffset(0,0),UDim2.fromScale(1,1),Color3.fromRGB(208,190,255),Enum.Font.GothamBold,28,Enum.TextXAlignment.Center)
        label(playerCard,"No track selected",UDim2.fromOffset(100,60),UDim2.new(1,-115,0,22),Color3.fromRGB(233,231,245),Enum.Font.GothamBold,12)
        label(playerCard,"Choose a track from your library",UDim2.fromOffset(100,83),UDim2.new(1,-115,0,17),Color3.fromRGB(131,139,159),Enum.Font.Gotham,9)
        local timeline=ui(playerCard,"Frame",{Position=UDim2.fromOffset(100,108),Size=UDim2.new(1,-116,0,4),BackgroundColor3=Color3.fromRGB(48,49,66),BorderSizePixel=0,ZIndex=356}); corner(timeline,3)
        local progress=ui(timeline,"Frame",{Size=UDim2.new(.22,0,1,0),BackgroundColor3=Color3.fromRGB(157,124,236),BorderSizePixel=0,ZIndex=357}); corner(progress,3)
        label(playerCard,"0:00",UDim2.fromOffset(100,116),UDim2.fromOffset(32,14),Color3.fromRGB(130,136,157),Enum.Font.Gotham,8)
        label(playerCard,"0:00",UDim2.new(1,-47,0,116),UDim2.fromOffset(32,14),Color3.fromRGB(130,136,157),Enum.Font.Gotham,8,Enum.TextXAlignment.Right)
        local controls=section(p,"PLAYBACK","Previous • Play / Pause • Next • Loop",70); mockRow(controls,"◁","Playback controls","Buttons will be wired in the functional phase","PLAYER")
        local library=section(p,"MUSIC LIBRARY","Add tracks • playlists • queue • lyrics",90); mockRow(library,"♫","Your library is empty","Tracks and playlists will appear here","EMPTY")
    end

    -- PLUS / SOCIAL: separate sub-sections with neutral mock player cards.
    do
        local p=makePage("Plus / Social"); heading(p,"Plus & Social","Community workspace • player list • feature cards")
        local plus=section(p,"PLUS MODULES","Additional modules and optional tools",100)
        mockRow(plus,"✧","Plus dashboard","Module cards and status will be designed here","PREVIEW")
        local serverPlayers=section(p,"SERVER PLAYERS","Player list • avatar • display name • selection",112)
        mockRow(serverPlayers,"◎","Current server player list","Player cards are visual placeholders only","PLAYERS")
        local social=section(p,"SOCIAL CARDS","Freeze • Bring • Fake Ban • Flip • Spasm • Flashbang • Drunk",172)
        for _,v in ipairs({"Freeze","Bring","Fake Ban","Flip","Spasm","Flashbang","Drunk"}) do mockRow(social,"◇",v,"Action tile layout only • no action wired","UI ONLY") end
        local identity=section(p,"HUB PRESENCE","Players using the hub • profile preview • status",80); mockRow(identity,"◉","Community status","Presence list will be added in a later feature pass","SOON")
    end

    -- SETTINGS includes every named screenshot subtab; navigation is functional UI only.
    do
        local p=makePage("Settings"); heading(p,"Settings","Personalize the shell • sections are visual scaffolding")
        local subnav=ui(p,"ScrollingFrame",{Size=UDim2.new(1,0,0,36),CanvasSize=UDim2.new(0,0,0,0),
            AutomaticCanvasSize=Enum.AutomaticSize.X,ScrollingDirection=Enum.ScrollingDirection.X,
            ScrollBarThickness=2,ScrollBarImageColor3=Color3.fromRGB(113,94,171),
            BackgroundTransparency=1,BorderSizePixel=0,ZIndex=354})
        local subNames={"General","AI Agent","Configs","Music","Appearance","Chat & Identity","Tools","Updates"}
        local subButtons={}
        local subPages={}
        local function buildSub(name)
            local sc=ui(p,"ScrollingFrame",{Name="Settings_"..name:gsub("[^%w]",""),Position=UDim2.fromOffset(0,42),Size=UDim2.new(1,0,1,-42),
                CanvasSize=UDim2.new(0,0,0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,
                ScrollBarImageColor3=Color3.fromRGB(113,94,171),BackgroundTransparency=1,BorderSizePixel=0,Visible=false,ZIndex=354})
            stack(sc,9); subPages[name]=sc
            heading(sc,name,name.." preferences and options")
            if name=="General" then
                local c=section(sc,"CORE PREFERENCES","UI behavior and local convenience",115)
                mockRow(c,"⌘","Command prefix","Prefix selector and command input","SETTING")
                mockRow(c,"⌨","Menu toggle key","Hotkey selector and safety prompt","SETTING")
                mockRow(c,"⚡","Unlock FPS / Nametags","Preference toggles and state rows","SETTING")
                local a=section(sc,"BEHAVIOR","Animation • Anti-spam • startup",85); mockRow(a,"◈","General behavior","Switches and dropdowns are visual only","SETTING")
            elseif name=="AI Agent" then
                local c=section(sc,"AI ASSISTANT","Agent configuration • prompt • provider",110); mockRow(c,"✦","AI Agent workspace","Provider, model, prompt and status UI","PREVIEW")
                local a=section(sc,"AGENT PREFERENCES","Behavior • response style • context",80); mockRow(a,"⚙","Agent settings","No API or network behavior in this UI pass","UI ONLY")
            elseif name=="Configs" then
                local c=section(sc,"CONFIG VAULT","Save • load • import • export • named presets",110); mockRow(c,"▣","Local configuration list","Config rows and password gate UI","PREVIEW")
                local a=section(sc,"PROFILE ACTIONS","New profile • duplicate • rename • delete",80); mockRow(a,"＋","Profile actions","Controls are not connected yet","UI ONLY")
            elseif name=="Music" then
                local c=section(sc,"MUSIC PREFERENCES","Default volume • autoplay • queue • loop",110); mockRow(c,"♫","Music settings","Player preferences and source settings","SETTING")
                local a=section(sc,"LIBRARY","Local tracks • playlists • favorites",80); mockRow(a,"▤","Library preferences","Settings UI only","SETTING")
            elseif name=="Appearance" then
                local c=section(sc,"VISUAL STYLE","Accent color • glass • blur • corner radius",110); mockRow(c,"◈","Theme controls","Palette cards and transparency sliders","SETTING")
                local a=section(sc,"LAYOUT","Scale • compact mode • dock position",80); mockRow(a,"▦","Layout controls","Responsive layout settings","SETTING")
            elseif name=="Chat & Identity" then
                local c=section(sc,"CHAT & IDENTITY","Name tags • chat style • identity preferences",110); mockRow(c,"◎","Identity card","Name, badge, chat and status UI","SETTING")
                local a=section(sc,"MESSAGING","Notifications • privacy • message style",80); mockRow(a,"✉","Messaging options","Preference rows only","SETTING")
            elseif name=="Tools" then
                local c=section(sc,"TOOLS & DIAGNOSTICS","UI health • logs • cleanup • utilities",110); mockRow(c,"⚒","Toolbox","Diagnostic cards and tool controls","PREVIEW")
                local a=section(sc,"SYSTEM STATUS","Connections • memory • shell status",80); mockRow(a,"⌁","System information","Status panel UI only","PREVIEW")
            elseif name=="Updates" then
                local c=section(sc,"RELEASE CHANNEL","Version • changelog • update status",110); mockRow(c,"↻","NEXUS X NOVA 6.1","Release information and update panel","CURRENT")
                local a=section(sc,"CHANGELOG","Stage notes • future modules • status",80); mockRow(a,"▤","Stage 10 • Onyx Core UI","Interface shell reconstruction","UI PASS")
            end
        end
        for _,name in ipairs(subNames) do
            local b=ui(subnav,"TextButton",{Size=UDim2.fromOffset(76,29),Text=name,BackgroundColor3=Color3.fromRGB(30,33,47),
                BackgroundTransparency=.16,TextColor3=Color3.fromRGB(152,159,179),Font=Enum.Font.GothamMedium,TextSize=8,
                AutoButtonColor=false,BorderSizePixel=0,ZIndex=355})
            corner(b,9); subButtons[name]=b; buildSub(name)
        end
        local subLayout=Instance.new("UIListLayout"); subLayout.FillDirection=Enum.FillDirection.Horizontal; subLayout.Padding=UDim.new(0,4); subLayout.SortOrder=Enum.SortOrder.LayoutOrder; subLayout.Parent=subnav
        local function showSub(name)
            for k,sc in pairs(subPages) do sc.Visible=(k==name) end
            for k,b in pairs(subButtons) do
                b.BackgroundColor3=(k==name) and Color3.fromRGB(87,66,148) or Color3.fromRGB(30,33,47)
                b.TextColor3=(k==name) and Color3.fromRGB(245,240,255) or Color3.fromRGB(152,159,179)
            end
        end
        for _,name in ipairs(subNames) do subButtons[name].Activated:Connect(function() showSub(name) end) end
        showSub("General")
    end

    -- Bottom dock: page shortcuts, status and compact capsule styling.
    local dock=ui(content,"Frame",{AnchorPoint=Vector2.new(.5,1),Position=UDim2.new(.5,0,1,0),Size=UDim2.new(1,-20,0,42),
        BackgroundColor3=Color3.fromRGB(18,20,30),BackgroundTransparency=.06,BorderSizePixel=0,ZIndex=360})
    corner(dock,15); stroke(dock,Color3.fromRGB(113,96,164),.55,1)
    label(dock,"ONYX",UDim2.fromOffset(12,0),UDim2.fromOffset(45,42),Color3.fromRGB(194,177,244),Enum.Font.GothamBold,9)
    local dockNames={"Home","Commands","Scripts","Music","Plus / Social","Settings"}
    local dockButtons={}
    for i,name in ipairs(dockNames) do
        local b=ui(dock,"TextButton",{Position=UDim2.new(0,58+(i-1)*65,0,7),Size=UDim2.fromOffset(61,27),Text=name,
            BackgroundColor3=Color3.fromRGB(45,39,66),BackgroundTransparency=1,TextColor3=Color3.fromRGB(137,144,164),
            Font=Enum.Font.GothamMedium,TextSize=8,AutoButtonColor=false,BorderSizePixel=0,ZIndex=361})
        corner(b,9); dockButtons[name]=b
    end
    label(dock,"SHELL",UDim2.new(1,-70,0,0),UDim2.fromOffset(62,42),Color3.fromRGB(130,204,167),Enum.Font.GothamBold,8,Enum.TextXAlignment.Center)

    local function setPage(name)
        if not pages[name] then name="Home" end
        OnyxRuntime.page=name
        for k,p in pairs(pages) do p.Visible=(k==name) end
        for k,v in pairs(navButtons) do
            local active=k==name
            v.button.BackgroundTransparency=active and .08 or 1
            v.button.BackgroundColor3=active and Color3.fromRGB(83,64,145) or Color3.fromRGB(15,17,26)
            v.icon.TextColor3=active and Color3.fromRGB(218,204,255) or Color3.fromRGB(151,157,179)
            v.text.TextColor3=active and Color3.fromRGB(237,231,255) or Color3.fromRGB(151,157,179)
        end
        for k,b in pairs(dockButtons) do
            b.BackgroundTransparency=(k==name) and .12 or 1
            b.TextColor3=(k==name) and Color3.fromRGB(215,199,255) or Color3.fromRGB(137,144,164)
        end
        label(topbar,name,UDim2.fromOffset(0,0),UDim2.new(1,-130,0,25),Color3.fromRGB(239,237,250),Enum.Font.GothamBold,17)
        OnyxSafeCall("page save",OnyxSaveLocalConfig)
    end
    for _,name in ipairs(pageNames) do
        navButtons[name].button.Activated:Connect(function() setPage(name) end)
        dockButtons[name].Activated:Connect(function() setPage(name) end)
    end

    -- Drag shell via header; touch and mouse both supported.
    local dragging,dragInput,dragStart,startPos=false,nil,nil,nil
    topbar.InputBegan:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            dragging=true; dragStart=input.Position; startPos=shell.Position
            input.Changed:Connect(function() if input.UserInputState==Enum.UserInputState.End then dragging=false end end)
        end
    end)
    topbar.InputChanged:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch then dragInput=input end
    end)
    OnyxTrackConnection(UserInputService.InputChanged:Connect(function(input)
        if dragging and input==dragInput then
            local delta=input.Position-dragStart
            shell.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+delta.X,startPos.Y.Scale,startPos.Y.Offset+delta.Y)
        end
    end))
    OnyxRuntime.widgets.shell=shell
    OnyxRuntime.widgets.setPage=setPage
    OnyxRuntime.widgets.pages=pages
    OnyxRuntime.widgets.navButtons=navButtons
    OnyxRuntime.widgets.dockButtons=dockButtons
    OnyxRuntime.widgets.searchBox=searchBox
    OnyxRuntime.widgets.pageHost=pageHost
    OnyxRuntime.widgets.content=content
    OnyxRuntime.widgets.topbar=topbar
    setPage(OnyxRuntime.page)
    return shell
end

local OnyxFeatureShell = OnyxCreateWindow()
local OnyxFeaturePill = Instance.new("TextButton")
OnyxFeaturePill.Name="OnyxCoreFeaturePill"
OnyxFeaturePill.AnchorPoint=Vector2.new(.5,0)
OnyxFeaturePill.Position=UDim2.new(.5,0,0,62)
OnyxFeaturePill.Size=UDim2.fromOffset(158,36)
OnyxFeaturePill.Text="ONYX CORE  •  OPEN"
OnyxFeaturePill.BackgroundColor3=Color3.fromRGB(26,23,37)
OnyxFeaturePill.BackgroundTransparency=.12
OnyxFeaturePill.TextColor3=Color3.fromRGB(235,229,255)
OnyxFeaturePill.Font=Enum.Font.GothamBold; OnyxFeaturePill.TextSize=11
OnyxFeaturePill.ZIndex=340; OnyxFeaturePill.Parent=gui
local OnyxPillCorner=Instance.new("UICorner"); OnyxPillCorner.CornerRadius=UDim.new(0,19); OnyxPillCorner.Parent=OnyxFeaturePill
local OnyxPillStroke=Instance.new("UIStroke"); OnyxPillStroke.Color=Color3.fromRGB(119,91,188); OnyxPillStroke.Transparency=.3; OnyxPillStroke.Parent=OnyxFeaturePill
OnyxFeaturePill.Activated:Connect(function()
    OnyxFeatureShell.Visible=not OnyxFeatureShell.Visible
    OnyxRuntime.opened=OnyxFeatureShell.Visible
end)


------------------------------------------------------------------
-- STAGE 10 • ONYX FUNCTION PACK
-- Persistent preferences, live profile/server cards, local search,
-- UI theme controls, command catalog, safe toggles, config profiles,
-- notifications, diagnostics, hotkeys and robust lifecycle helpers.
-- This pack intentionally does not implement player-targeting cheats,
-- anti-cheat bypasses, remote manipulation or arbitrary remote execution.
------------------------------------------------------------------
local OnyxFeaturePack = {
    version = "10.1-functional",
    startedAt = os.clock(),
    alive = true,
    heartbeatAccumulator = 0,
    searchQuery = "",
    selectedSettingsTab = "General",
    activeProfile = "Default",
    profileNames = {"Default", "Compact", "Creator"},
    notificationQueue = {},
    diagnostics = {},
    themeNames = {"Violet Glass", "Blue Frost", "Emerald", "Rose", "Carbon"},
    themeColors = {
        Color3.fromRGB(151,105,255),
        Color3.fromRGB(90,160,255),
        Color3.fromRGB(86,210,165),
        Color3.fromRGB(238,115,167),
        Color3.fromRGB(155,164,180),
    },
    commandDefinitions = {
        {name="open home",desc="Navigate to Onyx Home dashboard",page="Home",category="Navigation"},
        {name="open commands",desc="Navigate to local command workspace",page="Commands",category="Navigation"},
        {name="open scripts",desc="Navigate to script discovery page",page="Scripts",category="Navigation"},
        {name="open music",desc="Navigate to music studio interface",page="Music",category="Navigation"},
        {name="open social",desc="Navigate to Plus and Social UI",page="Plus / Social",category="Navigation"},
        {name="open settings",desc="Navigate to settings",page="Settings",category="Navigation"},
        {name="toggle shell",desc="Show or hide Onyx Core shell",category="UI"},
        {name="toggle notifications",desc="Enable or disable UI notifications",category="UI"},
        {name="toggle animations",desc="Enable or disable UI motion",category="UI"},
        {name="toggle compact",desc="Switch compact UI density",category="UI"},
        {name="copy server",desc="Copy current server identifiers",category="Utilities"},
        {name="copy profile",desc="Copy your Roblox profile URL",category="Utilities"},
        {name="rejoin",desc="Rejoin the current experience",category="Session"},
        {name="refresh profile",desc="Refresh player and server cards",category="Dashboard"},
        {name="save config",desc="Save current Onyx settings locally",category="Configs"},
        {name="reset config",desc="Restore safe default UI preferences",category="Configs"},
        {name="show diagnostics",desc="Open the UI diagnostics page",category="Tools"},
        {name="show updates",desc="Open release notes page",category="Settings"},
    },
}

local function OnyxFeatureLog(level,message)
    local item={time=os.date("%H:%M:%S"),level=tostring(level),message=tostring(message)}
    table.insert(OnyxFeaturePack.diagnostics,item)
    while #OnyxFeaturePack.diagnostics>120 do table.remove(OnyxFeaturePack.diagnostics,1) end
    OnyxSafeCall("feature log",function() addLog(level,"[Onyx] "..message) end)
end

local function OnyxFeatureTrim(value)
    return tostring(value or ""):gsub("^%s+",""):gsub("%s+$","")
end

local function OnyxFeatureLower(value)
    return string.lower(OnyxFeatureTrim(value))
end

local function OnyxFeatureIsAlive(instance)
    return instance~=nil and instance.Parent~=nil and OnyxFeaturePack.alive
end

local function OnyxFeatureMake(parent,class,props)
    local object=Instance.new(class)
    for key,value in pairs(props or {}) do
        pcall(function() object[key]=value end)
    end
    object.Parent=parent
    return object
end

local function OnyxFeatureRound(object,radius)
    local c=Instance.new("UICorner")
    c.CornerRadius=UDim.new(0,radius or 10)
    c.Parent=object
    return c
end

local function OnyxFeatureStroke(object,color,transparency)
    local st=Instance.new("UIStroke")
    st.Color=color or ONYX.edge
    st.Transparency=transparency or .75
    st.Thickness=1
    st.Parent=object
    return st
end

local function OnyxFeatureLabel(parent,text,pos,size,color,font,textSize)
    return OnyxFeatureMake(parent,"TextLabel",{
        BackgroundTransparency=1,Text=tostring(text or ""),Position=pos,Size=size,
        TextColor3=color or ONYX.text,Font=font or Enum.Font.Gotham,
        TextSize=textSize or 10,TextXAlignment=Enum.TextXAlignment.Left,
        TextYAlignment=Enum.TextYAlignment.Center,TextWrapped=true,
    })
end

local function OnyxFeatureButton(parent,text,pos,size,callback,accent)
    local button=OnyxFeatureMake(parent,"TextButton",{
        Position=pos,Size=size,Text=tostring(text),AutoButtonColor=false,
        BackgroundColor3=accent and ONYX.accent or ONYX.tile,
        BackgroundTransparency=.08,TextColor3=ONYX.text,
        Font=Enum.Font.GothamMedium,TextSize=10,BorderSizePixel=0,
    })
    OnyxFeatureRound(button,10)
    OnyxFeatureStroke(button,ONYX.edge,.78)
    OnyxTrackConnection(button.Activated:Connect(function()
        if not OnyxFeaturePack.alive then return end
        if type(callback)=="function" then OnyxSafeCall("button "..text,callback) end
    end))
    return button
end

local function OnyxFeatureTextBox(parent,placeholder,pos,size)
    local box=OnyxFeatureMake(parent,"TextBox",{
        Position=pos,Size=size,Text="",PlaceholderText=placeholder,
        PlaceholderColor3=ONYX.muted,TextColor3=ONYX.text,
        BackgroundColor3=ONYX.tile,BackgroundTransparency=.05,
        Font=Enum.Font.Gotham,TextSize=10,ClearTextOnFocus=false,
        BorderSizePixel=0,TextXAlignment=Enum.TextXAlignment.Left,
    })
    OnyxFeatureRound(box,10)
    OnyxFeatureStroke(box,ONYX.edge,.82)
    return box
end

local function OnyxFeatureSetStatus(text,color)
    local widgets=OnyxRuntime.widgets
    if widgets.statusLabel and widgets.statusLabel.Parent then
        widgets.statusLabel.Text=tostring(text)
        widgets.statusLabel.TextColor3=color or ONYX.muted
    end
    OnyxFeatureLog("info",text)
end

local function OnyxFeatureNotify(title,message,duration)
    if not S.notifications then return false end
    local root=OnyxRuntime.widgets.shell
    if not root or not root.Parent then return false end
    local holder=OnyxRuntime.widgets.notificationHolder
    if not holder then
        holder=OnyxFeatureMake(root,"Frame",{
            Name="OnyxNotifications",AnchorPoint=Vector2.new(1,0),
            Position=UDim2.new(1,-16,0,62),Size=UDim2.fromOffset(250,0),
            AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1,
            ZIndex=500,
        })
        local layout=Instance.new("UIListLayout")
        layout.Padding=UDim.new(0,7)
        layout.SortOrder=Enum.SortOrder.LayoutOrder
        layout.Parent=holder
        OnyxRuntime.widgets.notificationHolder=holder
    end
    local card=OnyxFeatureMake(holder,"Frame",{
        Size=UDim2.new(1,0,0,65),BackgroundColor3=ONYX.glass,
        BackgroundTransparency=.05,BorderSizePixel=0,ZIndex=501,
    })
    OnyxFeatureRound(card,13)
    OnyxFeatureStroke(card,ONYX.accent,.45)
    OnyxFeatureLabel(card,title,UDim2.fromOffset(12,7),UDim2.new(1,-24,0,20),ONYX.text,Enum.Font.GothamBold,11)
    OnyxFeatureLabel(card,message,UDim2.fromOffset(12,29),UDim2.new(1,-24,0,29),ONYX.muted,Enum.Font.Gotham,9)
    table.insert(OnyxFeaturePack.notificationQueue,card)
    while #OnyxFeaturePack.notificationQueue>4 do
        local oldest=table.remove(OnyxFeaturePack.notificationQueue,1)
        if oldest and oldest.Parent then oldest:Destroy() end
    end
    task.delay(math.clamp(tonumber(duration) or 3,1,12),function()
        if card and card.Parent then
            table.remove(OnyxFeaturePack.notificationQueue,table.find(OnyxFeaturePack.notificationQueue,card) or 1)
            card:Destroy()
        end
    end)
    return true
end

local function OnyxFeatureSave()
    S.onyxFeatureSettings={
        activeProfile=OnyxFeaturePack.activeProfile,
        page=OnyxRuntime.page,
        theme=ONYX.themeIndex or 1,
        compact=S.compact==true,
        animations=S.animations~=false,
        notifications=S.notifications~=false,
        glow=S.glow~=false,
        lowEffects=S.lowEffects==true,
        uiScale=tonumber(S.uiScale) or 1,
        prefix=OnyxRuntime.prefix,
        toggleKey=OnyxRuntime.toggleKey.Name,
        favorites=OnyxRuntime.favoriteCommands,
        scriptFavorites=OnyxRuntime.scriptFavorites,
        localToggles=OnyxRuntime.localToggles,
        movement=OnyxRuntime.movement,
    }
    local ok=OnyxSafeCall("save feature preferences",OnyxSaveLocalConfig)
    if ok then OnyxFeatureNotify("Settings saved","Saved to local UI config.",2) end
    return ok
end

local function OnyxFeatureLoad()
    local saved=S.onyxFeatureSettings
    if type(saved)~="table" then
        OnyxFeatureLog("warn","No saved Onyx feature settings; using defaults.")
        return false
    end
    OnyxFeaturePack.activeProfile=tostring(saved.activeProfile or "Default")
    S.compact=saved.compact==true
    S.animations=saved.animations~=false
    S.notifications=saved.notifications~=false
    S.glow=saved.glow~=false
    S.lowEffects=saved.lowEffects==true
    S.uiScale=math.clamp(tonumber(saved.uiScale) or 1,.65,1.35)
    OnyxRuntime.prefix=tostring(saved.prefix or ";")
    if type(saved.toggleKey)=="string" and Enum.KeyCode[saved.toggleKey] then
        OnyxRuntime.toggleKey=Enum.KeyCode[saved.toggleKey]
    end
    if type(saved.favorites)=="table" then OnyxRuntime.favoriteCommands=saved.favorites end
    if type(saved.scriptFavorites)=="table" then OnyxRuntime.scriptFavorites=saved.scriptFavorites end
    if type(saved.localToggles)=="table" then OnyxRuntime.localToggles=saved.localToggles end
    if type(saved.movement)=="table" then OnyxRuntime.movement=saved.movement end
    OnyxFeatureLog("info","Loaded saved Onyx preferences.")
    return true
end

local function OnyxFeatureReset()
    S.compact=false
    S.animations=true
    S.notifications=true
    S.glow=true
    S.lowEffects=false
    S.uiScale=1
    OnyxRuntime.prefix=";"
    OnyxRuntime.toggleKey=Enum.KeyCode.RightControl
    OnyxRuntime.favoriteCommands={}
    OnyxRuntime.scriptFavorites={}
    OnyxRuntime.localToggles={AntiSpam=true,Nametags=false,Animations=true}
    OnyxFeatureSave()
    OnyxFeatureNotify("Preferences reset","Restored default shell options.",3)
end

local function OnyxFeatureCopy(text)
    local clipboard=ENV and ENV.setclipboard
    if type(clipboard)~="function" then
        OnyxFeatureNotify("Clipboard unavailable","This executor does not expose setclipboard.",4)
        return false
    end
    local ok=pcall(clipboard,tostring(text))
    if ok then OnyxFeatureNotify("Copied","Text copied to clipboard.",2) end
    return ok
end

local function OnyxFeatureServerInfo()
    local placeId=game.PlaceId
    local jobId=game.JobId
    local playersCount=#Players:GetPlayers()
    local maxPlayers=Players.MaxPlayers
    local uptime=math.floor(os.clock()-OnyxFeaturePack.startedAt)
    return {
        placeId=placeId,jobId=jobId,players=playersCount,maxPlayers=maxPlayers,
        uptime=uptime,gameName=tostring(game.Name),
        url="https://www.roblox.com/games/"..tostring(placeId),
    }
end

local function OnyxFeatureCopyServer()
    local info=OnyxFeatureServerInfo()
    return OnyxFeatureCopy("PlaceId: "..info.placeId.."\nJobId: "..info.jobId.."\nPlayers: "..info.players.."/"..info.maxPlayers.."\nGame: "..info.gameName)
end

local function OnyxFeatureCopyProfile()
    return OnyxFeatureCopy("https://www.roblox.com/users/"..tostring(player.UserId).."/profile")
end

local function OnyxFeatureRejoin()
    OnyxFeatureNotify("Rejoining","Requesting teleport to the current place…",3)
    OnyxSafeCall("rejoin",function()
        local TeleportService=game:GetService("TeleportService")
        TeleportService:Teleport(game.PlaceId,player)
    end)
end

local function OnyxFeatureRefreshProfile()
    local widgets=OnyxRuntime.widgets
    local info=OnyxFeatureServerInfo()
    if widgets.profileName then widgets.profileName.Text=tostring(player.DisplayName) end
    if widgets.profileHandle then widgets.profileHandle.Text="@"..tostring(player.Name) end
    if widgets.profileId then widgets.profileId.Text="User ID  "..tostring(player.UserId) end
    if widgets.serverPlayers then widgets.serverPlayers.Text=tostring(info.players).."/"..tostring(info.maxPlayers) end
    if widgets.serverPlace then widgets.serverPlace.Text="PlaceId  "..tostring(info.placeId) end
    if widgets.serverJob then widgets.serverJob.Text="JobId  "..tostring(info.jobId) end
    if widgets.serverUptime then
        local h=math.floor(info.uptime/3600)
        local m=math.floor((info.uptime%3600)/60)
        local sec=info.uptime%60
        widgets.serverUptime.Text=string.format("Session  %02d:%02d:%02d",h,m,sec)
    end
    OnyxFeatureNotify("Dashboard refreshed","Profile and server data updated.",2)
    return info
end

local function OnyxFeatureApplyTheme(index)
    index=math.clamp(math.floor(tonumber(index) or 1),1,#OnyxFeaturePack.themeColors)
    ONYX.themeIndex=index
    ONYX.accent=OnyxFeaturePack.themeColors[index]
    for _,object in ipairs(ONYX and gui:GetDescendants() or {}) do
        if object:IsA("UIStroke") and object.Name=="OnyxFeatureAccent" then
            object.Color=ONYX.accent
        elseif object:IsA("Frame") and object.Name=="OnyxFeatureAccentSurface" then
            object.BackgroundColor3=ONYX.accent
        end
    end
    for _,button in pairs(OnyxRuntime.widgets.navButtons or {}) do
        if button.button and button.button.Parent then
            local st=button.button:FindFirstChildOfClass("UIStroke")
            if st then st.Color=ONYX.accent end
        end
    end
    S.onyxThemeIndex=index
    OnyxFeatureSave()
    OnyxFeatureNotify("Theme changed",OnyxFeaturePack.themeNames[index],2)
end

local function OnyxFeatureSetShellVisible(visible)
    local shell=OnyxRuntime.widgets.shell
    if not shell then return end
    shell.Visible=visible==true
    OnyxRuntime.opened=shell.Visible
    if OnyxFeaturePack.alive then
        OnyxFeatureNotify(shell.Visible and "Onyx opened" or "Onyx hidden","Shell visibility changed.",2)
    end
end

local function OnyxFeatureToggleShell()
    OnyxFeatureSetShellVisible(not (OnyxRuntime.widgets.shell and OnyxRuntime.widgets.shell.Visible))
end

local function OnyxFeatureCommand(command)
    local key=OnyxFeatureLower(command)
    if key=="" then return false,"empty command" end
    local def
    for _,entry in ipairs(OnyxFeaturePack.commandDefinitions) do
        if OnyxFeatureLower(entry.name)==key then def=entry break end
    end
    if not def then return false,"command not found" end
    if def.page and OnyxRuntime.widgets.setPage then
        OnyxRuntime.widgets.setPage(def.page)
    elseif key=="toggle shell" then
        OnyxFeatureToggleShell()
    elseif key=="toggle notifications" then
        S.notifications=not S.notifications
        OnyxFeatureNotify("Notifications",S.notifications and "Enabled" or "Disabled",2)
    elseif key=="toggle animations" then
        S.animations=not S.animations
        OnyxFeatureNotify("Animations",S.animations and "Enabled" or "Disabled",2)
    elseif key=="toggle compact" then
        S.compact=not S.compact
        OnyxFeatureNotify("Compact UI",S.compact and "Enabled" or "Disabled",2)
    elseif key=="copy server" then
        OnyxFeatureCopyServer()
    elseif key=="copy profile" then
        OnyxFeatureCopyProfile()
    elseif key=="rejoin" then
        OnyxFeatureRejoin()
    elseif key=="refresh profile" then
        OnyxFeatureRefreshProfile()
    elseif key=="save config" then
        OnyxFeatureSave()
    elseif key=="reset config" then
        OnyxFeatureReset()
    elseif key=="show diagnostics" then
        if OnyxRuntime.widgets.setPage then OnyxRuntime.widgets.setPage("Settings") end
        OnyxFeatureNotify("Diagnostics","Use Settings > Tools for status.",3)
    elseif key=="show updates" then
        if OnyxRuntime.widgets.setPage then OnyxRuntime.widgets.setPage("Settings") end
        OnyxFeatureNotify("Updates","NEXUS X NOVA 6.1 • Stage 10",3)
    end
    OnyxFeatureLog("info","Command completed: "..key)
    return true
end

local function OnyxFeatureBuildCommandCatalog(parent)
    local root=OnyxFeatureMake(parent,"Frame",{
        Name="OnyxCommandCatalog",Size=UDim2.new(1,0,0,320),
        BackgroundColor3=ONYX.glass,BackgroundTransparency=.08,BorderSizePixel=0,
    })
    OnyxFeatureRound(root,15)
    OnyxFeatureStroke(root,ONYX.edge,.75)
    OnyxFeatureLabel(root,"COMMAND CATALOG",UDim2.fromOffset(12,8),UDim2.new(1,-24,0,20),ONYX.text,Enum.Font.GothamBold,11)
    local query=OnyxFeatureTextBox(root,"Filter commands…",UDim2.fromOffset(12,33),UDim2.new(1,-24,0,30))
    local list=OnyxFeatureMake(root,"ScrollingFrame",{
        Position=UDim2.fromOffset(12,70),Size=UDim2.new(1,-24,1,-82),
        CanvasSize=UDim2.new(0,0,0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,
        ScrollBarThickness=3,BackgroundTransparency=1,BorderSizePixel=0,
    })
    local layout=Instance.new("UIListLayout")
    layout.Padding=UDim.new(0,5)
    layout.Parent=list
    local rows={}
    for _,entry in ipairs(OnyxFeaturePack.commandDefinitions) do
        local row=OnyxFeatureMake(list,"Frame",{
            Size=UDim2.new(1,-4,0,43),BackgroundColor3=ONYX.tile,
            BackgroundTransparency=.12,BorderSizePixel=0,
        })
        OnyxFeatureRound(row,9)
        OnyxFeatureLabel(row,entry.name,UDim2.fromOffset(9,3),UDim2.new(1,-18,0,17),ONYX.text,Enum.Font.GothamBold,9)
        OnyxFeatureLabel(row,entry.desc,UDim2.fromOffset(9,20),UDim2.new(1,-18,0,18),ONYX.muted,Enum.Font.Gotham,8)
        OnyxFeatureButton(row,"RUN",UDim2.new(0,43,0,24),UDim2.new(1,-51,0,9),function()
            OnyxFeatureCommand(entry.name)
        end,true)
        OnyxFeatureButton(row,"FAV",UDim2.new(0,34,0,24),UDim2.new(1,-90,0,9),function()
            OnyxRuntime.favoriteCommands[entry.name]=not OnyxRuntime.favoriteCommands[entry.name]
            OnyxFeatureSave()
            OnyxFeatureNotify("Command favorite",entry.name,2)
        end,false)
        rows[#rows+1]={frame=row,entry=entry}
    end
    query:GetPropertyChangedSignal("Text"):Connect(function()
        local q=OnyxFeatureLower(query.Text)
        for _,item in ipairs(rows) do
            local hay=OnyxFeatureLower(item.entry.name.." "..item.entry.desc.." "..item.entry.category)
            item.frame.Visible=q=="" or hay:find(q,1,true)~=nil
        end
    end)
    OnyxRuntime.widgets.commandCatalog=root
    return root
end

local function OnyxFeatureBuildConfigPanel(parent)
    local root=OnyxFeatureMake(parent,"Frame",{
        Name="OnyxConfigPanel",Size=UDim2.new(1,0,0,210),
        BackgroundColor3=ONYX.glass,BackgroundTransparency=.08,BorderSizePixel=0,
    })
    OnyxFeatureRound(root,15)
    OnyxFeatureStroke(root,ONYX.edge,.75)
    OnyxFeatureLabel(root,"LOCAL CONFIG PROFILES",UDim2.fromOffset(12,8),UDim2.new(1,-24,0,20),ONYX.text,Enum.Font.GothamBold,11)
    local nameBox=OnyxFeatureTextBox(root,"Profile name",UDim2.fromOffset(12,34),UDim2.new(1,-24,0,30))
    local saveBtn=OnyxFeatureButton(root,"SAVE CURRENT",UDim2.fromOffset(105,28),UDim2.fromOffset(12,72),function()
        local name=OnyxFeatureTrim(nameBox.Text)
        if name=="" then name="Profile "..os.date("%H%M%S") end
        S.onyxNamedProfiles=S.onyxNamedProfiles or {}
        S.onyxNamedProfiles[name]={
            compact=S.compact,animations=S.animations,notifications=S.notifications,
            glow=S.glow,lowEffects=S.lowEffects,uiScale=S.uiScale,
            prefix=OnyxRuntime.prefix,toggleKey=OnyxRuntime.toggleKey.Name,
            favorites=OnyxRuntime.favoriteCommands,
        }
        OnyxFeaturePack.activeProfile=name
        OnyxFeatureSave()
        OnyxFeatureNotify("Profile saved",name,2)
    end,true)
    local loadBtn=OnyxFeatureButton(root,"LOAD PROFILE",UDim2.fromOffset(105,28),UDim2.fromOffset(124,72),function()
        local name=OnyxFeatureTrim(nameBox.Text)
        local profiles=S.onyxNamedProfiles or {}
        local data=profiles[name]
        if type(data)~="table" then
            OnyxFeatureNotify("Profile missing","No local profile named "..name,3)
            return
        end
        S.compact=data.compact==true
        S.animations=data.animations~=false
        S.notifications=data.notifications~=false
        S.glow=data.glow~=false
        S.lowEffects=data.lowEffects==true
        S.uiScale=math.clamp(tonumber(data.uiScale) or 1,.65,1.35)
        OnyxRuntime.prefix=tostring(data.prefix or ";")
        if data.toggleKey and Enum.KeyCode[data.toggleKey] then OnyxRuntime.toggleKey=Enum.KeyCode[data.toggleKey] end
        if type(data.favorites)=="table" then OnyxRuntime.favoriteCommands=data.favorites end
        OnyxFeatureSave()
        OnyxFeatureNotify("Profile loaded",name,3)
    end,false)
    local deleteBtn=OnyxFeatureButton(root,"DELETE PROFILE",UDim2.fromOffset(105,28),UDim2.fromOffset(236,72),function()
        local name=OnyxFeatureTrim(nameBox.Text)
        if S.onyxNamedProfiles then S.onyxNamedProfiles[name]=nil end
        OnyxFeatureSave()
        OnyxFeatureNotify("Profile deleted",name,2)
    end,false)
    local status=OnyxFeatureLabel(root,"Profiles are stored in the local settings file.",UDim2.fromOffset(12,112),UDim2.new(1,-24,0,34),ONYX.muted,Enum.Font.Gotham,9)
    local list=OnyxFeatureMake(root,"ScrollingFrame",{
        Position=UDim2.fromOffset(12,150),Size=UDim2.new(1,-24,0,48),
        CanvasSize=UDim2.new(0,0,0,0),AutomaticCanvasSize=Enum.AutomaticSize.X,
        ScrollingDirection=Enum.ScrollingDirection.X,ScrollBarThickness=2,
        BackgroundTransparency=1,BorderSizePixel=0,
    })
    local layout=Instance.new("UIListLayout"); layout.FillDirection=Enum.FillDirection.Horizontal; layout.Padding=UDim.new(0,6); layout.Parent=list
    local function refreshNames()
        for _,child in ipairs(list:GetChildren()) do if child:IsA("TextButton") then child:Destroy() end end
        for name in pairs(S.onyxNamedProfiles or {}) do
            OnyxFeatureButton(list,name,UDim2.fromOffset(0,0),UDim2.fromOffset(100,30),function()
                nameBox.Text=name
                status.Text="Selected local profile: "..name
            end,false)
        end
    end
    refreshNames()
    OnyxRuntime.widgets.refreshProfiles=refreshNames
    return root
end

local function OnyxFeatureBuildAppearancePanel(parent)
    local root=OnyxFeatureMake(parent,"Frame",{
        Name="OnyxAppearancePanel",Size=UDim2.new(1,0,0,165),
        BackgroundColor3=ONYX.glass,BackgroundTransparency=.08,BorderSizePixel=0,
    })
    OnyxFeatureRound(root,15)
    OnyxFeatureStroke(root,ONYX.edge,.75)
    OnyxFeatureLabel(root,"APPEARANCE THEMES",UDim2.fromOffset(12,8),UDim2.new(1,-24,0,20),ONYX.text,Enum.Font.GothamBold,11)
    for index,name in ipairs(OnyxFeaturePack.themeNames) do
        local swatch=OnyxFeatureMake(root,"TextButton",{
            Position=UDim2.new(0,12+(index-1)*63,0,38),Size=UDim2.fromOffset(57,52),
            Text="",BackgroundColor3=OnyxFeaturePack.themeColors[index],
            AutoButtonColor=false,BorderSizePixel=0,
        })
        OnyxFeatureRound(swatch,12)
        OnyxFeatureStroke(swatch,ONYX.edge,.4)
        OnyxFeatureLabel(swatch,name,UDim2.new(0,-2,1,2),UDim2.new(1,4,0,24),ONYX.muted,Enum.Font.Gotham,7)
        OnyxTrackConnection(swatch.Activated:Connect(function()
            OnyxFeatureApplyTheme(index)
        end))
    end
    local compact=OnyxFeatureButton(root,"Toggle Compact UI",UDim2.fromOffset(130,28),UDim2.fromOffset(12,104),function()
        S.compact=not S.compact
        OnyxFeatureSave()
        OnyxFeatureNotify("Compact UI",S.compact and "Enabled" or "Disabled",2)
    end,false)
    local effects=OnyxFeatureButton(root,"Low Effects",UDim2.fromOffset(100,28),UDim2.fromOffset(150,104),function()
        S.lowEffects=not S.lowEffects
        S.animations=not S.lowEffects
        OnyxFeatureSave()
        OnyxFeatureNotify("Visual effects",S.lowEffects and "Reduced" or "Full",2)
    end,false)
    return root
end

local function OnyxFeatureBuildToolsPanel(parent)
    local root=OnyxFeatureMake(parent,"Frame",{
        Name="OnyxToolsPanel",Size=UDim2.new(1,0,0,205),
        BackgroundColor3=ONYX.glass,BackgroundTransparency=.08,BorderSizePixel=0,
    })
    OnyxFeatureRound(root,15)
    OnyxFeatureStroke(root,ONYX.edge,.75)
    OnyxFeatureLabel(root,"TOOLS / DIAGNOSTICS",UDim2.fromOffset(12,8),UDim2.new(1,-24,0,20),ONYX.text,Enum.Font.GothamBold,11)
    local buttons={
        {"Refresh Dashboard",OnyxFeatureRefreshProfile},
        {"Copy Server Details",OnyxFeatureCopyServer},
        {"Copy Profile URL",OnyxFeatureCopyProfile},
        {"Save Preferences",OnyxFeatureSave},
        {"Reset Preferences",OnyxFeatureReset},
        {"Rejoin Experience",OnyxFeatureRejoin},
    }
    for i,item in ipairs(buttons) do
        local column=(i-1)%2
        local row=math.floor((i-1)/2)
        OnyxFeatureButton(root,item[1],UDim2.new(.5,-6,0,31),UDim2.new(0,12+column*156,0,36+row*43),item[2],i==1)
    end
    local status=OnyxFeatureLabel(root,"Ready • local UI diagnostics active",UDim2.fromOffset(12,170),UDim2.new(1,-24,0,22),ONYX.muted,Enum.Font.Gotham,8)
    OnyxRuntime.widgets.diagnosticStatus=status
    return root
end

local function OnyxFeatureBuildServerPanel(parent)
    local root=OnyxFeatureMake(parent,"Frame",{
        Name="OnyxServerDetailsPanel",Size=UDim2.new(1,0,0,150),
        BackgroundColor3=ONYX.glass,BackgroundTransparency=.08,BorderSizePixel=0,
    })
    OnyxFeatureRound(root,15)
    OnyxFeatureStroke(root,ONYX.edge,.75)
    OnyxFeatureLabel(root,"SERVER DETAILS",UDim2.fromOffset(12,8),UDim2.new(1,-24,0,20),ONYX.text,Enum.Font.GothamBold,11)
    local rows={}
    rows.place=OnyxFeatureLabel(root,"PlaceId  —",UDim2.fromOffset(12,34),UDim2.new(1,-24,0,18),ONYX.muted,Enum.Font.Gotham,9)
    rows.job=OnyxFeatureLabel(root,"JobId  —",UDim2.fromOffset(12,54),UDim2.new(1,-24,0,18),ONYX.muted,Enum.Font.Gotham,9)
    rows.players=OnyxFeatureLabel(root,"Players  —",UDim2.fromOffset(12,74),UDim2.new(1,-24,0,18),ONYX.muted,Enum.Font.Gotham,9)
    rows.uptime=OnyxFeatureLabel(root,"Session  —",UDim2.fromOffset(12,94),UDim2.new(1,-24,0,18),ONYX.muted,Enum.Font.Gotham,9)
    OnyxRuntime.widgets.serverPlace=rows.place
    OnyxRuntime.widgets.serverJob=rows.job
    OnyxRuntime.widgets.serverPlayers=rows.players
    OnyxRuntime.widgets.serverUptime=rows.uptime
    OnyxFeatureButton(root,"Copy details",UDim2.fromOffset(105,25),UDim2.new(1,-117,0,113),OnyxFeatureCopyServer,true)
    return root
end

local function OnyxFeatureBuildSettingsHub(parent)
    local root=OnyxFeatureMake(parent,"Frame",{
        Name="OnyxSettingsFunctionalHub",Size=UDim2.new(1,0,0,0),
        AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1,
    })
    local layout=Instance.new("UIListLayout"); layout.Padding=UDim.new(0,9); layout.Parent=root
    OnyxFeatureBuildAppearancePanel(root)
    OnyxFeatureBuildConfigPanel(root)
    OnyxFeatureBuildToolsPanel(root)
    return root
end

local function OnyxFeatureBuildHomeExtensions()
    local pages=OnyxRuntime.widgets.pages
    if not pages then return end
    local home=pages.Home
    if home then
        local quick=OnyxFeatureMake(home,"Frame",{
            Name="OnyxHomeFunctionalQuickActions",Size=UDim2.new(1,0,0,95),
            BackgroundColor3=ONYX.glass,BackgroundTransparency=.08,BorderSizePixel=0,
            LayoutOrder=100,
        })
        OnyxFeatureRound(quick,15); OnyxFeatureStroke(quick,ONYX.edge,.75)
        OnyxFeatureLabel(quick,"WORKSPACE ACTIONS",UDim2.fromOffset(12,7),UDim2.new(1,-24,0,18),ONYX.text,Enum.Font.GothamBold,10)
        OnyxFeatureButton(quick,"Refresh",UDim2.fromOffset(78,27),UDim2.fromOffset(12,33),OnyxFeatureRefreshProfile,true)
        OnyxFeatureButton(quick,"Copy Profile",UDim2.fromOffset(92,27),UDim2.fromOffset(96,33),OnyxFeatureCopyProfile,false)
        OnyxFeatureButton(quick,"Copy Server",UDim2.fromOffset(92,27),UDim2.fromOffset(194,33),OnyxFeatureCopyServer,false)
        OnyxFeatureButton(quick,"Rejoin",UDim2.fromOffset(70,27),UDim2.fromOffset(292,33),OnyxFeatureRejoin,false)
        local profileCard=OnyxFeatureMake(home,"Frame",{
            Name="OnyxHomeLiveProfile",Size=UDim2.new(1,0,0,88),
            BackgroundColor3=ONYX.glass,BackgroundTransparency=.08,BorderSizePixel=0,
            LayoutOrder=101,
        })
        OnyxFeatureRound(profileCard,15); OnyxFeatureStroke(profileCard,ONYX.edge,.75)
        OnyxFeatureLabel(profileCard,"LIVE PLAYER & SESSION",UDim2.fromOffset(12,7),UDim2.new(1,-24,0,18),ONYX.text,Enum.Font.GothamBold,10)
        OnyxRuntime.widgets.profileName=OnyxFeatureLabel(profileCard,tostring(player.DisplayName),UDim2.fromOffset(12,28),UDim2.new(1,-24,0,17),ONYX.muted,Enum.Font.Gotham,9)
        OnyxRuntime.widgets.profileHandle=OnyxFeatureLabel(profileCard,"@"..tostring(player.Name),UDim2.fromOffset(12,45),UDim2.new(1,-24,0,17),ONYX.muted,Enum.Font.Gotham,9)
        OnyxRuntime.widgets.profileId=OnyxFeatureLabel(profileCard,"User ID  "..tostring(player.UserId),UDim2.fromOffset(12,62),UDim2.new(1,-24,0,17),ONYX.muted,Enum.Font.Gotham,9)
        OnyxFeatureBuildServerPanel(home)
        local performance=OnyxFeatureMake(home,"Frame",{
            Name="OnyxLivePerformancePanel",Size=UDim2.new(1,0,0,72),
            BackgroundColor3=ONYX.glass,BackgroundTransparency=.08,BorderSizePixel=0,
            LayoutOrder=102,
        })
        OnyxFeatureRound(performance,15); OnyxFeatureStroke(performance,ONYX.edge,.75)
        OnyxFeatureLabel(performance,"LIVE PERFORMANCE",UDim2.fromOffset(12,7),UDim2.new(1,-24,0,18),ONYX.text,Enum.Font.GothamBold,10)
        OnyxRuntime.widgets.fpsLabel=OnyxFeatureLabel(performance,"FPS  —",UDim2.fromOffset(12,30),UDim2.new(.5,-12,0,24),ONYX.muted,Enum.Font.GothamBold,11)
        OnyxRuntime.widgets.pingLabel=OnyxFeatureLabel(performance,"PING  —",UDim2.new(.5,0,0,30),UDim2.new(.5,-12,0,24),ONYX.muted,Enum.Font.GothamBold,11)
    end
    local scripts=pages.Scripts
    if scripts then
        local catalog=OnyxFeatureMake(scripts,"Frame",{
            Name="OnyxLocalScriptCatalog",Size=UDim2.new(1,0,0,260),
            BackgroundColor3=ONYX.glass,BackgroundTransparency=.08,BorderSizePixel=0,
            LayoutOrder=100,
        })
        OnyxFeatureRound(catalog,15); OnyxFeatureStroke(catalog,ONYX.edge,.75)
        OnyxFeatureLabel(catalog,"LOCAL SCRIPT INDEX",UDim2.fromOffset(12,7),UDim2.new(1,-24,0,18),ONYX.text,Enum.Font.GothamBold,10)
        local filter=OnyxFeatureTextBox(catalog,"Search existing index…",UDim2.fromOffset(12,30),UDim2.new(1,-24,0,28))
        local list=OnyxFeatureMake(catalog,"ScrollingFrame",{
            Position=UDim2.fromOffset(12,65),Size=UDim2.new(1,-24,1,-77),
            CanvasSize=UDim2.new(0,0,0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,
            ScrollBarThickness=3,BackgroundTransparency=1,BorderSizePixel=0,
        })
        local layout=Instance.new("UIListLayout"); layout.Padding=UDim.new(0,5); layout.Parent=list
        local entries={}
        for _,scriptItem in ipairs(NX.SCRIPTS) do
            local row=OnyxFeatureMake(list,"Frame",{
                Size=UDim2.new(1,-4,0,46),BackgroundColor3=ONYX.tile,
                BackgroundTransparency=.12,BorderSizePixel=0,
            })
            OnyxFeatureRound(row,9)
            OnyxFeatureLabel(row,scriptItem.name,UDim2.fromOffset(9,3),UDim2.new(1,-100,0,17),ONYX.text,Enum.Font.GothamBold,9)
            OnyxFeatureLabel(row,scriptItem.note or "Catalog item • inspect source before use",UDim2.fromOffset(9,20),UDim2.new(1,-100,0,18),ONYX.muted,Enum.Font.Gotham,8)
            OnyxFeatureButton(row,"COPY URL",UDim2.fromOffset(70,24),UDim2.new(1,-78,0,10),function()
                if scriptItem.url then OnyxFeatureCopy(scriptItem.url) end
            end,false)
            entries[#entries+1]={row=row,data=scriptItem}
        end
        filter:GetPropertyChangedSignal("Text"):Connect(function()
            local q=OnyxFeatureLower(filter.Text)
            for _,entry in ipairs(entries) do
                entry.row.Visible=q=="" or OnyxFeatureLower(entry.data.name.." "..(entry.data.note or "")):find(q,1,true)~=nil
            end
        end)
        OnyxRuntime.widgets.scriptCatalog=catalog
        OnyxRuntime.widgets.scriptCatalogFilter=filter
    end
    local commands=pages.Commands
    if commands then
        OnyxFeatureBuildCommandCatalog(commands)
        local prefixPanel=OnyxFeatureMake(commands,"Frame",{
            Name="OnyxCommandPrefixPanel",Size=UDim2.new(1,0,0,60),
            BackgroundColor3=ONYX.glass,BackgroundTransparency=.08,BorderSizePixel=0,
        })
        OnyxFeatureRound(prefixPanel,13); OnyxFeatureStroke(prefixPanel,ONYX.edge,.75)
        OnyxFeatureLabel(prefixPanel,"COMMAND PREFIX",UDim2.fromOffset(12,6),UDim2.new(1,-24,0,18),ONYX.text,Enum.Font.GothamBold,9)
        local prefixBox=OnyxFeatureTextBox(prefixPanel,"; or custom prefix",UDim2.fromOffset(12,28),UDim2.new(1,-24,0,24))
        prefixBox.Text=OnyxRuntime.prefix
        prefixBox.FocusLost:Connect(function()
            local value=OnyxFeatureTrim(prefixBox.Text)
            if value~="" and #value<=4 then OnyxRuntime.prefix=value; OnyxFeatureSave()
            else prefixBox.Text=OnyxRuntime.prefix end
        end)
    end
    local settings=pages.Settings
    if settings then
        OnyxFeatureBuildSettingsHub(settings)
        local keyPanel=OnyxFeatureMake(settings,"Frame",{
            Name="OnyxHotkeyPanel",Size=UDim2.new(1,0,0,70),
            BackgroundColor3=ONYX.glass,BackgroundTransparency=.08,BorderSizePixel=0,
        })
        OnyxFeatureRound(keyPanel,13); OnyxFeatureStroke(keyPanel,ONYX.edge,.75)
        OnyxFeatureLabel(keyPanel,"SHELL HOTKEY",UDim2.fromOffset(12,6),UDim2.new(1,-24,0,18),ONYX.text,Enum.Font.GothamBold,9)
        local keyButton
        keyButton=OnyxFeatureButton(keyPanel,"Current: "..OnyxRuntime.toggleKey.Name,UDim2.new(1,-24,0,28),UDim2.fromOffset(12,30),function()
            OnyxFeatureNotify("Hotkey","Press a key to bind shell toggle.",4)
            OnyxRuntime.captureToggleKey=true
            if keyButton then keyButton.Text="Press any key…" end
        end,false)
        OnyxRuntime.widgets.keyButton=keyButton
    end
    local music=pages.Music
    if music then
        local trackPanel=OnyxFeatureMake(music,"Frame",{
            Name="OnyxMusicAssetPanel",Size=UDim2.new(1,0,0,90),
            BackgroundColor3=ONYX.glass,BackgroundTransparency=.08,BorderSizePixel=0,
        })
        OnyxFeatureRound(trackPanel,13); OnyxFeatureStroke(trackPanel,ONYX.edge,.75)
        OnyxFeatureLabel(trackPanel,"LOCAL MUSIC PLAYER",UDim2.fromOffset(12,6),UDim2.new(1,-24,0,18),ONYX.text,Enum.Font.GothamBold,9)
        local assetBox=OnyxFeatureTextBox(trackPanel,"Authorized Roblox audio asset ID",UDim2.fromOffset(12,28),UDim2.new(1,-130,0,28))
        local playButton=OnyxFeatureButton(trackPanel,"Play",UDim2.new(0,105,0,28),UDim2.new(1,-117,0,28),function()
            local id=assetBox.Text:match("%d+")
            if not id then OnyxFeatureNotify("Music","Enter a numeric audio asset ID.",3); return end
            OnyxSafeCall("play authorized audio",function()
                if OnyxRuntime.sound then OnyxRuntime.sound:Stop(); OnyxRuntime.sound:Destroy() end
                local sound=Instance.new("Sound")
                sound.Name="OnyxCoreMusicPreview"
                sound.SoundId="rbxassetid://"..id
                sound.Volume=.35
                sound.Looped=OnyxRuntime.loopMusic
                sound.Parent=gui
                OnyxRuntime.sound=sound
                sound:Play()
                OnyxFeatureNotify("Music","Requested audio playback. Asset permissions may restrict it.",4)
            end)
        end,true)
        OnyxFeatureButton(trackPanel,"Stop",UDim2.fromOffset(65,24),UDim2.fromOffset(12,59),function()
            if OnyxRuntime.sound then OnyxRuntime.sound:Stop() end
            OnyxFeatureNotify("Music","Playback stopped.",2)
        end,false)
        OnyxFeatureButton(trackPanel,"Loop",UDim2.fromOffset(65,24),UDim2.fromOffset(84,59),function()
            OnyxRuntime.loopMusic=not OnyxRuntime.loopMusic
            if OnyxRuntime.sound then OnyxRuntime.sound.Looped=OnyxRuntime.loopMusic end
            OnyxFeatureNotify("Music Loop",OnyxRuntime.loopMusic and "Enabled" or "Disabled",2)
        end,false)
    end
    local social=pages["Plus / Social"]
    if social then
        local playerPanel=OnyxFeatureMake(social,"Frame",{
            Name="OnyxLocalPlayerList",Size=UDim2.new(1,0,0,180),
            BackgroundColor3=ONYX.glass,BackgroundTransparency=.08,BorderSizePixel=0,
        })
        OnyxFeatureRound(playerPanel,13); OnyxFeatureStroke(playerPanel,ONYX.edge,.75)
        OnyxFeatureLabel(playerPanel,"PLAYERS IN THIS SERVER",UDim2.fromOffset(12,6),UDim2.new(1,-24,0,18),ONYX.text,Enum.Font.GothamBold,9)
        local list=OnyxFeatureMake(playerPanel,"ScrollingFrame",{
            Position=UDim2.fromOffset(12,29),Size=UDim2.new(1,-24,1,-40),
            CanvasSize=UDim2.new(0,0,0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,
            ScrollBarThickness=3,BackgroundTransparency=1,BorderSizePixel=0,
        })
        local layout=Instance.new("UIListLayout"); layout.Padding=UDim.new(0,4); layout.Parent=list
        local function refresh()
            for _,child in ipairs(list:GetChildren()) do if child:IsA("TextButton") then child:Destroy() end end
            for _,target in ipairs(Players:GetPlayers()) do
                local row=OnyxFeatureMake(list,"TextButton",{
                    Size=UDim2.new(1,-4,0,28),Text=tostring(target.DisplayName).."  @"..tostring(target.Name),
                    BackgroundColor3=ONYX.tile,BackgroundTransparency=.1,TextColor3=ONYX.text,
                    Font=Enum.Font.Gotham,TextSize=9,BorderSizePixel=0,AutoButtonColor=false,
                })
                OnyxFeatureRound(row,8)
                row.Activated:Connect(function()
                    OnyxRuntime.selectedPlayer=target
                    OnyxFeatureNotify("Selected player",target.Name.." (local UI selection only)",3)
                end)
            end
        end
        refresh()
        OnyxRuntime.widgets.refreshPlayers=refresh
        OnyxTrackConnection(Players.PlayerAdded:Connect(refresh))
        OnyxTrackConnection(Players.PlayerRemoving:Connect(refresh))
    end
end

local function OnyxFeatureHeartbeat(dt)
    OnyxFeaturePack.heartbeatAccumulator+=dt
    OnyxFeaturePack.lastDelta=dt
    if OnyxFeaturePack.heartbeatAccumulator<1 then return end
    OnyxFeaturePack.heartbeatAccumulator=0
    local info=OnyxFeatureServerInfo()
    if OnyxRuntime.widgets.fpsLabel then
        local fps=dt>0 and math.floor(1/dt) or 0
        OnyxRuntime.widgets.fpsLabel.Text="FPS  "..tostring(fps)
    end
    if OnyxRuntime.widgets.pingLabel then
        local ping="—"
        OnyxSafeCall("ping read",function()
            ping=NX.Stats.Network.ServerStatsItem["Data Ping"]:GetValueString()
        end)
        OnyxRuntime.widgets.pingLabel.Text="PING  "..tostring(ping)
    end
    if OnyxRuntime.widgets.serverPlayers then
        OnyxRuntime.widgets.serverPlayers.Text="Players  "..info.players.."/"..info.maxPlayers
    end
    local shell=OnyxRuntime.widgets.shell
    if shell and shell.Parent then
        shell:SetAttribute("OnyxPlayers",info.players)
        shell:SetAttribute("OnyxPlaceId",info.placeId)
        shell:SetAttribute("OnyxUptime",info.uptime)
    end
end

local function OnyxFeatureBindHotkeyCapture()
    OnyxTrackConnection(UserInputService.InputBegan:Connect(function(input,processed)
        if not OnyxRuntime.captureToggleKey then return end
        if processed or input.UserInputType~=Enum.UserInputType.Keyboard then return end
        OnyxRuntime.captureToggleKey=false
        OnyxRuntime.toggleKey=input.KeyCode
        if OnyxRuntime.widgets.keyButton then
            OnyxRuntime.widgets.keyButton.Text="Current: "..input.KeyCode.Name
        end
        OnyxFeatureSave()
        OnyxFeatureNotify("Hotkey updated",input.KeyCode.Name,2)
    end))
end

local function OnyxFeatureBindGlobalSearch()
    local search=OnyxRuntime.widgets.searchBox
    if not search then return end
    OnyxTrackConnection(search.FocusLost:Connect(function(enter)
        local q=OnyxFeatureTrim(search.Text)
        if q=="" then return end
        local commandCatalog=OnyxRuntime.widgets.commandCatalog
        if commandCatalog then
            local box=commandCatalog:FindFirstChildWhichIsA("TextBox",true)
            if box then box.Text=q end
        end
        local scriptFilter=OnyxRuntime.widgets.scriptCatalogFilter
        if scriptFilter then scriptFilter.Text=q end
        local foundCommand=false
        for _,entry in ipairs(OnyxFeaturePack.commandDefinitions) do
            if OnyxFeatureLower(entry.name.." "..entry.desc):find(OnyxFeatureLower(q),1,true) then
                foundCommand=true break
            end
        end
        OnyxRuntime.widgets.setPage(foundCommand and "Commands" or "Scripts")
        OnyxFeatureNotify("Search",foundCommand and "Command results filtered." or "Script catalog filtered.",2)
    end))
end

local function OnyxFeatureInitialize()
    OnyxFeatureLoad()
    OnyxFeatureBuildHomeExtensions()
    OnyxFeatureBindGlobalSearch()
    OnyxFeatureBindHotkeyCapture()
    OnyxTrackConnection(NX.RunService.Heartbeat:Connect(OnyxFeatureHeartbeat))
    OnyxFeatureRefreshProfile()
    OnyxFeatureApplyTheme(tonumber(S.onyxThemeIndex) or 1)
    OnyxFeatureLog("info","Onyx Core functional UI pack initialized.")
    OnyxFeatureNotify("Onyx Core ready","Stage 10 functional UI systems initialized.",3)
end

OnyxFeatureInitialize()

-- Capsule click is handled by the original Stage 10 connection above.

-- Stage 10 functional close behavior: return to chooser, preserve shell state.
do
    local shell=OnyxRuntime.widgets.shell
    local closeButton=OnyxRuntime.widgets.closeButton
    if closeButton and closeButton.Parent then
        OnyxTrackConnection(closeButton.Activated:Connect(function()
            OnyxFeatureSetShellVisible(false)
            if onyxLauncher then onyxLauncher.Visible=true end
            if launcherPopup then launcherPopup.Visible=true end
        end))
    end
end

-- Cleanup this feature pack independently; original cleanup remains chained.
local priorCleanup=ENV.__NEXUS_CLEANUP
ENV.__NEXUS_CLEANUP=function()
    OnyxFeaturePack.alive=false
    for _,connection in ipairs(OnyxRuntime.connections) do
        pcall(function() connection:Disconnect() end)
    end
    table.clear(OnyxRuntime.connections)
    if OnyxRuntime.sound then
        pcall(function() OnyxRuntime.sound:Stop(); OnyxRuntime.sound:Destroy() end)
        OnyxRuntime.sound=nil
    end
    if OnyxRuntime.widgets.notificationHolder then
        pcall(function() OnyxRuntime.widgets.notificationHolder:Destroy() end)
    end
    if type(priorCleanup)=="function" then pcall(priorCleanup) end
end


OnyxTrackConnection(UserInputService.InputBegan:Connect(function(input,processed)
    if processed then return end
    if input.KeyCode==OnyxRuntime.toggleKey then
        OnyxFeatureShell.Visible=not OnyxFeatureShell.Visible
        OnyxRuntime.opened=OnyxFeatureShell.Visible
    end
end))

-- Cleanup extension resources along with the base Stage 10 UI.
local previousOnyxCleanup = ENV.__NEXUS_CLEANUP
ENV.__NEXUS_CLEANUP = function()
    if type(previousOnyxCleanup)=="function" then OnyxSafeCall("base cleanup",previousOnyxCleanup) end
    for _,conn in ipairs(OnyxRuntime.connections) do OnyxSafeCall("disconnect",function() conn:Disconnect() end) end
    table.clear(OnyxRuntime.connections)
    if OnyxRuntime.sound then OnyxSafeCall("stop sound",function() OnyxRuntime.sound:Stop(); OnyxRuntime.sound:Destroy() end) end
    if OnyxRuntime.widgets.shell then OnyxSafeCall("destroy shell",function() OnyxRuntime.widgets.shell:Destroy() end) end
    if OnyxFeaturePill then OnyxSafeCall("destroy pill",function() OnyxFeaturePill:Destroy() end) end
end


    for _,c in ipairs(NX.onyxConnections) do pcall(function() c:Disconnect() end) end
    table.clear(NX.onyxConnections)
end})



------------------------------------------------------------------ FINAL PATCH • PLAYER ESP / INSPECTOR RUNTIME
-- Client-side visual overlay; it does not claim server-side visibility or universal game support.
do
    local espRuntime = {enabled=false, items={}, connections={}, playerConnections={}, selected=nil}
    local function espTrack(conn) table.insert(espRuntime.connections,conn); return conn end
    local function espColor()
        local hex=tostring(S.espCustomColor or "#FF3355")
        if not hex:match("^#%x%x%x%x%x%x$") then return Color3.fromRGB(255,51,85) end
        return Color3.fromRGB(tonumber(hex:sub(2,3),16),tonumber(hex:sub(4,5),16),tonumber(hex:sub(6,7),16))
    end
    local function espRemove(plr)
        local v=espRuntime.items[plr]
        if v then
            pcall(function() if v.highlight then v.highlight:Destroy() end end)
            pcall(function() if v.billboard then v.billboard:Destroy() end end)
            espRuntime.items[plr]=nil
        end
    end
    local function espBuild(plr)
        if plr==player or not espRuntime.enabled or not plr.Parent then return end
        local char=plr.Character
        if not char then espRemove(plr); return end
        local current=espRuntime.items[plr]
        if current and current.character==char and current.root and current.root.Parent then return end
        espRemove(plr)
        local hum=char:FindFirstChildOfClass("Humanoid")
        local root=char:FindFirstChild("HumanoidRootPart")
        if not hum or not root then return end
        local color=espColor()
        local h=Instance.new("Highlight"); h.Name="NEXUS_PlayerESP"; h.Adornee=char; h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
        h.FillColor=color; h.OutlineColor=color; h.FillTransparency=math.clamp(tonumber(S.espFillAlpha) or .78,0,1); h.OutlineTransparency=math.clamp(tonumber(S.espOutlineAlpha) or .08,0,1); h.Parent=char
        local gui=Instance.new("BillboardGui"); gui.Name="NEXUS_PlayerInspectorTag"; gui.Adornee=root; gui.AlwaysOnTop=true; gui.Size=UDim2.fromOffset(190,44); gui.StudsOffset=Vector3.new(0,3.2,0); gui.MaxDistance=math.max(0,tonumber(S.espMaxDistance) or 1200); gui.Parent=char
        local label=Instance.new("TextLabel"); label.Name="Info"; label.Size=UDim2.fromScale(1,1); label.BackgroundTransparency=1; label.TextColor3=color; label.TextStrokeTransparency=.25; label.Font=Enum.Font.GothamBold; label.TextSize=12; label.TextWrapped=true; label.Parent=gui
        espRuntime.items[plr]={character=char,highlight=h,billboard=gui,label=label,humanoid=hum,root=root}
    end
    local function espUnbindPlayer(plr)
        local list=espRuntime.playerConnections[plr]
        if list then
            for _,conn in ipairs(list) do pcall(function() conn:Disconnect() end) end
            espRuntime.playerConnections[plr]=nil
        end
    end
    local function espBindPlayer(plr)
        if plr==player or espRuntime.playerConnections[plr] then return end
        local list={}
        espRuntime.playerConnections[plr]=list
        list[#list+1]=plr.CharacterAdded:Connect(function(char)
            espRemove(plr)
            task.spawn(function()
                local root=char:WaitForChild("HumanoidRootPart",8)
                local hum=char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid",2)
                if espRuntime.enabled and plr.Parent and plr.Character==char and root and hum then espBuild(plr) end
            end)
        end)
        list[#list+1]=plr.CharacterRemoving:Connect(function() espRemove(plr) end)
        if plr.Character then
            local char=plr.Character
            task.spawn(function()
                local root=char:WaitForChild("HumanoidRootPart",8)
                local hum=char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid",2)
                if espRuntime.enabled and plr.Parent and plr.Character==char and root and hum then espBuild(plr) end
            end)
        end
    end
    local function espRefresh()
        for _,plr in ipairs(Players:GetPlayers()) do if plr~=player then espBuild(plr) end end
    end
    local function espSet(on)
        on=on==true
        if espRuntime.enabled==on then
            if on then espRefresh() end
            return
        end
        espRuntime.enabled=on
        if on then
            espRefresh()
            for _,plr in ipairs(Players:GetPlayers()) do espBindPlayer(plr) end
            espTrack(Players.PlayerAdded:Connect(function(plr) espBindPlayer(plr) end))
            espTrack(Players.PlayerRemoving:Connect(function(plr)
                espUnbindPlayer(plr)
                espRemove(plr)
            end))
            local lastUpdate=0
            espTrack(NX.RunService.Heartbeat:Connect(function()
                local now=os.clock()
                if now-lastUpdate<.12 then return end
                lastUpdate=now
                local myChar=player.Character
                local myRoot=myChar and myChar:FindFirstChild("HumanoidRootPart")
                local color=espColor()
                for plr,v in pairs(espRuntime.items) do
                    if not plr.Parent or plr.Character~=v.character or not v.root or not v.root.Parent or not v.humanoid or not v.humanoid.Parent or v.humanoid.Health<=0 then
                        espRemove(plr)
                    else
                        local dist=myRoot and (myRoot.Position-v.root.Position).Magnitude or 0
                        v.label.Text=string.format("%s (@%s)\n%d / %d HP • %.0f studs",plr.DisplayName,plr.Name,math.max(0,math.floor(v.humanoid.Health)),math.max(0,math.floor(v.humanoid.MaxHealth)),dist)
                        v.highlight.FillColor=color; v.highlight.OutlineColor=color; v.label.TextColor3=color
                    end
                end
            end))
        else
            for plr in pairs(espRuntime.playerConnections) do espUnbindPlayer(plr) end
            for _,c in ipairs(espRuntime.connections) do pcall(function() c:Disconnect() end) end
            table.clear(espRuntime.connections)
            for plr in pairs(espRuntime.items) do espRemove(plr) end
        end
        S.espEnabled=on; saveSoon()
    end
    ENV.__NEXUS_BASIC_ESP_SET=espSet
    card(NX.movementS,"PLAYER ESP • LIVE OVERLAY","Live client-side player highlight, name, username, health and distance. Visuals are limited by the current Roblox experience/client APIs.",82)
    NX.toggle(NX.movementS,"Enable Player ESP","Highlight other visible client characters and show live player info tags.","espEnabled",function() espSet(S.espEnabled) end)
    local info=card(NX.movementS,"PLAYER INSPECTOR • QUICK INFO","Search a player, inspect client-visible profile details, spectate, and restore the camera.",148)
    local searchBox=make("TextBox",{Position=UDim2.new(0,12,0,48),Size=UDim2.new(1,-24,0,30),BackgroundColor3=C.panel,Text=tostring(S.espTargetName or ""),PlaceholderText="Player username / display name",TextColor3=C.text,PlaceholderColor3=C.muted,Font=Enum.Font.Gotham,TextSize=11,ClearTextOnFocus=false,BorderSizePixel=0},info); round(searchBox,8)
    local inspectBtn=button(info,"INSPECT / SPECTATE",UDim2.new(1,-24,0,28),UDim2.new(0,12,0,80),C.accent,11)
    local oldCameraSubject
    inspectBtn.Activated:Connect(function()
        local q=searchBox.Text:lower(); local target
        for _,plr in ipairs(Players:GetPlayers()) do if plr~=player and (plr.Name:lower()==q or plr.DisplayName:lower()==q) then target=plr; break end end
        if not target then toast("Player not found in this server", "warn"); return end
        S.espTargetName=target.Name; saveSoon(); local hum=target.Character and target.Character:FindFirstChildOfClass("Humanoid")
        if hum and workspace.CurrentCamera then oldCameraSubject=workspace.CurrentCamera.CameraSubject; workspace.CurrentCamera.CameraSubject=hum; toast("Spectating "..target.Name,"ok")
        else toast("Target character is not ready", "warn") end
    end)
    local restore=button(info,"RESTORE CAMERA",UDim2.new(1,-24,0,26),UDim2.new(0,12,0,112),C.panel,10)
    restore.Activated:Connect(function() local hum=player.Character and player.Character:FindFirstChildOfClass("Humanoid"); if workspace.CurrentCamera then workspace.CurrentCamera.CameraSubject=hum or oldCameraSubject end; toast("Camera restored","ok") end)
    local prevCleanup=ENV.__NEXUS_CLEANUP
    ENV.__NEXUS_CLEANUP=function() espSet(false); if type(prevCleanup)=="function" then pcall(prevCleanup) end end
    if S.espEnabled then task.defer(function() espSet(true) end) end
end



---------------------------------------------------------------------
-- NEXUS X NOVA 6.1 • FINAL STAGE 10 ESP STUDIO (extended implementation)
-- Client-side visuals / inspector / target filters / part & world selection.
-- Uses Roblox client APIs only; no server authority or anti-cheat bypass.
---------------------------------------------------------------------
do
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local TweenService = game:GetService("TweenService")
    local UserInputService = game:GetService("UserInputService")
    local player = Players.LocalPlayer
    local camera = workspace.CurrentCamera
    local pg = player:WaitForChild("PlayerGui")
    local KEY = "__NEXUS_ESP_STUDIO_FINAL"
    if pg:FindFirstChild(KEY) then pg[KEY]:Destroy() end

    local Studio = {
        enabled=false, style="Classic Box", color=Color3.fromRGB(145,90,255), secondary=Color3.fromRGB(255,60,130),
        alpha=.32, thickness=2, scale=1, rainbow=false, gradient=false, showName=true, showHealth=true,
        showDistance=true, showAvatar=true, showPlus=true, arrows=true, arrowSize=16, arrowBg=true,
        targetMode="All", targets={}, query="", partESP=false, worldESP=false, selectedParts={},
        connections={}, persistentConnections={}, playerConnections={}, records={}, inspect=nil, oldCamera=nil, palette="Violet-Red", eventSfx=false,
        crosshair=false, proximityAlert=false, lastAlert=0, maxDist=1000, textSize=12, maxLabels=12, compact=false, tracers=false, tracerOrigin="Bottom", healthBar=true, headDot=false, chams=false
    }
    local function trackPersistent(c) table.insert(Studio.persistentConnections,c); return c end
    local styles={"Classic Box","Corner Box","Filled Box","Glass Box","Neon Box","Outline","Skeleton","3D Box","Rainbow","Violet-Red","Minimal","Glow","Gradient","RGB","Distance","Health","Avatar Icon","Nameplate","Combined ESP"}
    local function persistStudio()
        if type(S)=="table" then
            S.espStudioStyle=Studio.style; S.espStudioEnabled=Studio.enabled; S.espStudioColor=Studio.color
            S.espStudioSecondary=Studio.secondary; S.espStudioCustomColor=Studio.customColor
            S.espStudioAlpha=Studio.alpha; S.espStudioThickness=Studio.thickness; S.espStudioScale=Studio.scale
            S.espStudioTargets=Studio.targets; S.espStudioTargetMode=Studio.targetMode
            S.espStudioShowName=Studio.showName; S.espStudioShowHealth=Studio.showHealth
            S.espStudioShowDistance=Studio.showDistance; S.espStudioShowPlus=Studio.showPlus; S.espStudioShowAvatar=Studio.showAvatar
            S.espStudioArrows=Studio.arrows; S.espStudioArrowSize=Studio.arrowSize
            S.espStudioArrowBg=Studio.arrowBg; S.espStudioPartESP=Studio.partESP
            S.espStudioWorldQuery=Studio.worldQuery; S.espStudioSelectedParts=Studio.selectedParts
            S.espStudioRainbow=Studio.rainbow; S.espStudioGradient=Studio.gradient
            S.espStudioCrosshair=Studio.crosshair; S.espStudioProximityAlert=Studio.proximityAlert
            S.espStudioTracers=Studio.tracers; S.espStudioTracerOrigin=Studio.tracerOrigin; S.espStudioHealthBar=Studio.healthBar; S.espStudioHeadDot=Studio.headDot; S.espStudioChams=Studio.chams
            S.espStudioMaxDist=Studio.maxDist; S.espStudioTextSize=Studio.textSize; S.espStudioMaxLabels=Studio.maxLabels; S.espStudioCompact=Studio.compact
        end
        if type(saveSoon)=="function" then pcall(saveSoon) end
    end
    -- Restore the prior saved ESP settings before any initial save can overwrite them.
    if type(S)=="table" then
        if table.find(styles,S.espStudioStyle) then Studio.style=S.espStudioStyle end
        if typeof(S.espStudioColor)=="Color3" then Studio.color=S.espStudioColor end
        if typeof(S.espStudioSecondary)=="Color3" then Studio.secondary=S.espStudioSecondary end
        if type(S.espStudioEnabled)=="boolean" then Studio.enabled=S.espStudioEnabled end
        if type(S.espStudioAlpha)=="number" then Studio.alpha=math.clamp(S.espStudioAlpha,0,1) end
        if type(S.espStudioThickness)=="number" then Studio.thickness=math.clamp(S.espStudioThickness,1,6) end
        if type(S.espStudioScale)=="number" then Studio.scale=math.clamp(S.espStudioScale,.5,2) end
        if type(S.espStudioTargets)=="table" then Studio.targets=S.espStudioTargets end
        if type(S.espStudioTargetMode)=="string" then Studio.targetMode=S.espStudioTargetMode end
        if type(S.espStudioShowName)=="boolean" then Studio.showName=S.espStudioShowName end
        if type(S.espStudioShowHealth)=="boolean" then Studio.showHealth=S.espStudioShowHealth end
        if type(S.espStudioShowDistance)=="boolean" then Studio.showDistance=S.espStudioShowDistance end
        if type(S.espStudioShowPlus)=="boolean" then Studio.showPlus=S.espStudioShowPlus end
        if type(S.espStudioShowAvatar)=="boolean" then Studio.showAvatar=S.espStudioShowAvatar end
        if type(S.espStudioArrows)=="boolean" then Studio.arrows=S.espStudioArrows end
        if type(S.espStudioArrowSize)=="number" then Studio.arrowSize=math.clamp(S.espStudioArrowSize,8,32) end
        if type(S.espStudioArrowBg)=="boolean" then Studio.arrowBg=S.espStudioArrowBg end
        if type(S.espStudioPartESP)=="boolean" then Studio.partESP=S.espStudioPartESP end
        if type(S.espStudioWorldQuery)=="string" then Studio.worldQuery=S.espStudioWorldQuery end
        if type(S.espStudioSelectedParts)=="table" then Studio.selectedParts=S.espStudioSelectedParts end
        if type(S.espStudioRainbow)=="boolean" then Studio.rainbow=S.espStudioRainbow end
        if type(S.espStudioGradient)=="boolean" then Studio.gradient=S.espStudioGradient end
        if type(S.espStudioCrosshair)=="boolean" then Studio.crosshair=S.espStudioCrosshair end
        if type(S.espStudioProximityAlert)=="boolean" then Studio.proximityAlert=S.espStudioProximityAlert end
        if typeof(S.espStudioCustomColor)=="Color3" then Studio.customColor=S.espStudioCustomColor end
        if type(S.espStudioMaxDist)=="number" then Studio.maxDist=math.clamp(S.espStudioMaxDist,100,3000) end
        if type(S.espStudioTextSize)=="number" then Studio.textSize=math.clamp(S.espStudioTextSize,8,18) end
        if type(S.espStudioMaxLabels)=="number" then Studio.maxLabels=math.clamp(math.floor(S.espStudioMaxLabels),1,30) end
        if type(S.espStudioCompact)=="boolean" then Studio.compact=S.espStudioCompact end
        if type(S.espStudioTracers)=="boolean" then Studio.tracers=S.espStudioTracers end
        if type(S.espStudioHealthBar)=="boolean" then Studio.healthBar=S.espStudioHealthBar end
        if type(S.espStudioHeadDot)=="boolean" then Studio.headDot=S.espStudioHeadDot end
        if type(S.espStudioChams)=="boolean" then Studio.chams=S.espStudioChams end
        if S.espStudioTracerOrigin=="Bottom" or S.espStudioTracerOrigin=="Center" or S.espStudioTracerOrigin=="Top" then Studio.tracerOrigin=S.espStudioTracerOrigin end
    end
    local function track(c) table.insert(Studio.connections,c); return c end
    local function colorFor(plr)
        if Studio.rainbow or Studio.style=="Rainbow" or Studio.style=="RGB" then return Color3.fromHSV((tick()*.16)%1,.9,1) end
        if Studio.style=="Violet-Red" then return Studio.color:Lerp(Studio.secondary,math.clamp((plr.UserId%97)/97,0,1)) end
        if Studio.style=="Distance" then
            local a=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
            local b=plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
            local d=a and b and (a.Position-b.Position).Magnitude or 0
            return Color3.fromHSV(math.clamp(1-d/900,0,1)*.33,.95,1)
        end
        if Studio.style=="Health" then
            local h=plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
            local p=h and h.MaxHealth>0 and h.Health/h.MaxHealth or 1
            return Color3.fromHSV(math.clamp(p,0,1)*.33,.95,1)
        end
        return Studio.color
    end
    local function targetAllowed(plr)
        if plr==player then return false end
        if Studio.targetMode=="Selected" then return Studio.targets[plr.UserId]==true end
        if Studio.targetMode=="Search" then
            local q=Studio.query:lower(); return q=="" or plr.Name:lower():find(q,1,true)~=nil or plr.DisplayName:lower():find(q,1,true)~=nil
        end
        return true
    end
    local function clearRecord(plr)
        local r=Studio.records[plr]
        if r then for _,v in ipairs(r.objects) do pcall(function() v:Destroy() end) end; Studio.records[plr]=nil end
    end
    local function makeLine(parent,name,color,thick)
        local f=Instance.new("Frame"); f.Name=name; f.BorderSizePixel=0; f.BackgroundColor3=color; f.Size=UDim2.fromOffset(thick,thick); f.Parent=parent; return f
    end
    local function createRecord(plr)
        if plr==player or not plr.Parent then clearRecord(plr); return end
        local char=plr.Character
        local existing=Studio.records[plr]
        if not Studio.enabled or not targetAllowed(plr) or not char then clearRecord(plr); return end
        if existing and existing.char==char and existing.root and existing.root.Parent then return end
        clearRecord(plr)
        local hum=char:FindFirstChildOfClass("Humanoid"); local root=char:FindFirstChild("HumanoidRootPart"); local head=char:FindFirstChild("Head")
        if not hum or not root then return end
        local col=colorFor(plr); local objects={}
        local highlight=Instance.new("Highlight"); highlight.Name="NOVA_ESP_Highlight"; highlight.Adornee=char; highlight.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
        highlight.FillColor=col; highlight.OutlineColor=col; highlight.FillTransparency=Studio.alpha; highlight.OutlineTransparency=.05; highlight.Parent=pg; table.insert(objects,highlight)
        local bill=Instance.new("BillboardGui"); bill.Name="NOVA_ESP_Tag"; bill.Adornee=head or root; bill.Size=UDim2.fromOffset(180,74); bill.StudsOffset=Vector3.new(0,3.2,0); bill.AlwaysOnTop=true; bill.MaxDistance=2500; bill.Parent=pg; table.insert(objects,bill)
        local label=Instance.new("TextLabel"); label.Name="TagText"; label.Size=UDim2.new(1,-30,1,0); label.BackgroundTransparency=1; label.TextColor3=col; label.TextStrokeTransparency=.18; label.Font=Enum.Font.GothamBold; label.TextSize=12; label.TextWrapped=true; label.Parent=bill
        local plus=Instance.new("TextButton"); plus.Name="PlusTag"; plus.Text="＋"; plus.Font=Enum.Font.GothamBold; plus.TextSize=16; plus.TextColor3=col; plus.BackgroundColor3=Color3.fromRGB(20,20,28); plus.BackgroundTransparency=.18; plus.Size=UDim2.fromOffset(25,25); plus.Position=UDim2.new(1,-26,0,0); plus.Size=UDim2.fromOffset(26,26); plus.ZIndex=5; plus.Parent=bill; bill.Active=true
        plus.Activated:Connect(function() Studio.inspect=plr; if NX.openPlayerPanel then NX.openPlayerPanel(plr) end end)
        local avatar=Instance.new("ImageLabel"); avatar.Name="AvatarIcon"; avatar.Size=UDim2.fromOffset(28,28); avatar.Position=UDim2.fromOffset(0,0); avatar.BackgroundTransparency=1; avatar.Visible=Studio.showAvatar; avatar.Parent=bill
        task.spawn(function() local ok,url=pcall(function() return Players:GetUserThumbnailAsync(plr.UserId,Enum.ThumbnailType.HeadShot,Enum.ThumbnailSize.Size48x48) end); if ok and avatar.Parent then avatar.Image=url end end)
        -- Screen-space boxes/corners/outline. These are native GUI overlays, not executor Drawing calls.
        local box=Instance.new("BillboardGui"); box.Name="NOVA_ESP_Box"; box.Adornee=root; box.Size=UDim2.fromScale(4.6,6.4); box.AlwaysOnTop=true; box.Parent=pg; table.insert(objects,box)
        local frame=Instance.new("Frame"); frame.Name="BoxFrame"; frame.Size=UDim2.fromScale(1,1); frame.BackgroundColor3=col; frame.BackgroundTransparency=(Studio.style=="Filled Box") and Studio.alpha or 1; frame.BorderSizePixel=0; frame.Parent=box
        local stroke=Instance.new("UIStroke"); stroke.Color=col; stroke.Thickness=Studio.thickness; stroke.Transparency=.05; stroke.Parent=frame
        if Studio.style=="Corner Box" then
            frame.Visible=false
            for i=1,8 do local corner=makeLine(box,"Corner"..i,col,Studio.thickness); corner.Size=UDim2.fromOffset(22,Studio.thickness); if i%2==0 then corner.Size=UDim2.fromOffset(Studio.thickness,22) end; corner.Position=UDim2.new((i>4) and 1 or 0,(i>4) and -22 or 0,(i%4>1) and 1 or 0,(i%4>1) and -22 or 0); table.insert(objects,corner) end
        end
        if Studio.style=="Glass Box" then frame.BackgroundTransparency=.65; stroke.Transparency=.25 end
        if Studio.style=="Neon Box" or Studio.style=="Glow" then stroke.Thickness=math.max(Studio.thickness,3); stroke.Transparency=.0 end
        if Studio.style=="Minimal" or Studio.style=="Nameplate" or Studio.style=="Avatar Icon" then box.Enabled=false end
        local box3d=Instance.new("BoxHandleAdornment"); box3d.Name="NOVA_3DBox"; box3d.Adornee=root; box3d.AlwaysOnTop=true; box3d.ZIndex=10; box3d.Size=Vector3.new(4.5,6.5,2.5); box3d.Color3=col; box3d.Transparency=.2; box3d.Visible=Studio.style=="3D Box" or Studio.style=="Combined ESP"; box3d.Parent=pg; table.insert(objects,box3d)
        if Studio.style=="Skeleton" then
            -- R15 first, then classic R6 fallback pairs.
            local bones={{"Head","UpperTorso"},{"UpperTorso","LowerTorso"},{"UpperTorso","LeftUpperArm"},{"UpperTorso","RightUpperArm"},{"LowerTorso","LeftUpperLeg"},{"LowerTorso","RightUpperLeg"},
                {"Head","Torso"},{"Torso","Left Arm"},{"Torso","Right Arm"},{"Torso","Left Leg"},{"Torso","Right Leg"}}
            for _,pair in ipairs(bones) do local a=char:FindFirstChild(pair[1]); local b=char:FindFirstChild(pair[2]); if a and b then
                local beam=Instance.new("Beam"); local at0=Instance.new("Attachment",a); local at1=Instance.new("Attachment",b); beam.Attachment0=at0; beam.Attachment1=at1; beam.Color=ColorSequence.new(col); beam.Width0=.045; beam.Width1=.045; beam.Parent=pg; table.insert(objects,beam); table.insert(objects,at0); table.insert(objects,at1)
            end end
        end
        Studio.records[plr]={objects=objects,highlight=highlight,label=label,avatar=avatar,frame=frame,stroke=stroke,box=box,bill=bill,plus=plus,box3d=box3d,hum=hum,root=root,char=char,
            boxSize=(function() local ok,ext=pcall(function() return char:GetExtentsSize() end); if ok and ext then return Vector2.new(math.clamp(math.max(ext.X,ext.Z),2.5,9)*1.1,math.clamp(ext.Y,3,12)*1.06) end; return Vector2.new(4.6,6.4) end)()}
    end
    local function refresh()
        for _,plr in ipairs(Players:GetPlayers()) do if plr~=player then createRecord(plr) end end
        persistStudio()
    end
    local function unbindStudioPlayer(p)
        local list=Studio.playerConnections[p]
        if list then
            for _,conn in ipairs(list) do pcall(function() conn:Disconnect() end) end
            Studio.playerConnections[p]=nil
        end
    end
    local function bindStudioPlayer(p)
        if p==player or Studio.playerConnections[p] then return end
        local list={}
        Studio.playerConnections[p]=list
        list[#list+1]=p.CharacterAdded:Connect(function(char)
            clearRecord(p)
            task.spawn(function()
                local root=char:WaitForChild("HumanoidRootPart",8)
                local hum=char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid",2)
                if Studio.enabled and p.Parent and p.Character==char and root and hum then createRecord(p) end
            end)
        end)
        list[#list+1]=p.CharacterRemoving:Connect(function() clearRecord(p) end)
        if p.Character then
            local char=p.Character
            task.spawn(function()
                local root=char:WaitForChild("HumanoidRootPart",8)
                local hum=char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid",2)
                if Studio.enabled and p.Parent and p.Character==char and root and hum then createRecord(p) end
            end)
        end
    end
    local basicEspWasEnabled=false
    local function setEnabled(v)
        v=v==true
        if Studio.enabled==v then
            if v then refresh() end
            return
        end
        Studio.enabled=v
        if v then
            basicEspWasEnabled=(S.espEnabled==true)
            if basicEspWasEnabled and type(ENV.__NEXUS_BASIC_ESP_SET)=="function" then
                pcall(ENV.__NEXUS_BASIC_ESP_SET,false)
            end
            refresh()
            for _,p in ipairs(Players:GetPlayers()) do bindStudioPlayer(p) end
            track(Players.PlayerAdded:Connect(bindStudioPlayer))
            track(Players.PlayerRemoving:Connect(function(p)
                unbindStudioPlayer(p)
                clearRecord(p)
            end))
        else
            for p in pairs(Studio.playerConnections) do unbindStudioPlayer(p) end
            for _,c in ipairs(Studio.connections) do pcall(function() c:Disconnect() end) end
            table.clear(Studio.connections)
            for p in pairs(Studio.records) do clearRecord(p) end
            if basicEspWasEnabled and type(ENV.__NEXUS_BASIC_ESP_SET)=="function" then
                pcall(ENV.__NEXUS_BASIC_ESP_SET,true)
            end
            basicEspWasEnabled=false
        end
        persistStudio()
    end
    local lastStudioUpdate=0
    trackPersistent(RunService.RenderStepped:Connect(function()
        if not Studio.enabled then return end
        local now=os.clock()
        if now-lastStudioUpdate<.10 then return end
        lastStudioUpdate=now
        local me=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        local rank={}
        do
            local order={}
            for plr2,r2 in pairs(Studio.records) do
                if r2.root and r2.root.Parent then order[#order+1]={plr=plr2,d=me and (me.Position-r2.root.Position).Magnitude or 0} end
            end
            table.sort(order,function(a,b) return a.d<b.d end)
            for i,e in ipairs(order) do rank[e.plr]=i end
        end
        for plr,r in pairs(Studio.records) do
            if not plr.Parent or not r.char.Parent or not r.root.Parent then clearRecord(plr)
            else
                local col=colorFor(plr); local dist=me and (me.Position-r.root.Position).Magnitude or 0
                -- Style-specific fill/outline and animated gradient color.
                if Studio.gradient and not Studio.rainbow then col=Studio.color:Lerp(Studio.secondary,(math.sin(tick()*2.2+plr.UserId%13)+1)/2) end
                r.highlight.FillColor=col; r.highlight.OutlineColor=col
                local fillAlpha=Studio.alpha
                if Studio.style=="Outline" or Studio.style=="3D Box" or Studio.style=="Skeleton" then fillAlpha=1
                elseif Studio.style=="Glass Box" then fillAlpha=math.max(.65,Studio.alpha)
                elseif Studio.style=="Neon Box" or Studio.style=="Glow" then fillAlpha=math.max(.82,Studio.alpha) end
                r.highlight.FillTransparency=fillAlpha
                r.stroke.Color=col; r.stroke.Thickness=(Studio.style=="Neon Box" or Studio.style=="Glow") and math.max(Studio.thickness,3) or Studio.thickness
                r.stroke.Transparency=Studio.style=="Glass Box" and .25 or .05
                r.frame.BackgroundColor3=col
                r.frame.BackgroundTransparency=Studio.style=="Filled Box" and Studio.alpha or (Studio.style=="Glass Box" and .65 or 1)
                r.box.Size=UDim2.fromScale(r.boxSize.X*Studio.scale,r.boxSize.Y*Studio.scale); r.box.Enabled=not ({["Minimal"]=true,["Nameplate"]=true,["Avatar Icon"]=true,["Skeleton"]=true,["Outline"]=true,["3D Box"]=true})[Studio.style]; r.box3d.Visible=Studio.style=="3D Box" or Studio.style=="Combined ESP"; r.box3d.Color3=col
                local h=r.hum; local lines={}
                if Studio.showName then table.insert(lines,plr.DisplayName.."  (@"..plr.Name..")") end
                if Studio.showHealth and h then table.insert(lines,string.format("HP %d/%d",math.floor(h.Health),math.floor(h.MaxHealth))) end
                if Studio.showDistance then table.insert(lines,string.format("%.0f studs",dist)) end
                local state="?"; pcall(function() state=r.hum:GetState().Name end)
                if Studio.style=="Nameplate" then lines={plr.DisplayName.." (@"..plr.Name..")"} end
                if Studio.style=="Health" and h then lines={string.format("HP %d/%d",math.floor(h.Health),math.floor(h.MaxHealth))} end
                if Studio.style=="Avatar Icon" then lines={plr.DisplayName}; r.bill.Size=UDim2.fromOffset(70,42); r.bill.StudsOffset=Vector3.new(0,3.8,0) else r.bill.Size=UDim2.fromOffset(180,74); r.bill.StudsOffset=Vector3.new(0,3.2,0) end
                if Studio.compact and #lines>1 then lines={table.concat(lines,"  •  ")} end; r.label.Text=table.concat(lines,"\n"); r.label.TextColor3=col; r.bill.Enabled=Studio.style~="Outline" and Studio.style~="3D Box"
                do
                    local inRange=dist<=Studio.maxDist
                    local nearEnough=(rank[plr] or 1)<=Studio.maxLabels
                    local ts=Studio.textSize
                    r.label.TextSize=ts
                    if Studio.style~="Avatar Icon" then
                        r.bill.Size=UDim2.fromOffset(Studio.compact and math.floor(ts*26) or math.floor(ts*17),(Studio.compact and 1 or math.max(1,#lines))*math.floor(ts*1.4)+10)
                    end
                    r.highlight.Enabled=inRange
                    if Studio.chams then r.highlight.FillTransparency=.25; r.highlight.OutlineTransparency=0 end
                    r.bill.Enabled=r.bill.Enabled and inRange and nearEnough
                    r.box.Enabled=r.box.Enabled and inRange
                end
                r.plus.Visible=Studio.showPlus and (rank[plr] or 1)<=Studio.maxLabels
                r.avatar.Visible=Studio.showAvatar
            end
        end
    end))

    -- Offscreen arrow HUD with 360° direction, distance and player name.
    local hud=Instance.new("ScreenGui"); hud.Name=KEY; hud.ResetOnSpawn=false; hud.IgnoreGuiInset=true; hud.Parent=pg
    local panel=Instance.new("Frame"); panel.Name="ESPStudioPanel"; panel.AnchorPoint=Vector2.new(.5,.5); panel.Size=UDim2.fromOffset(340,600); panel.Position=UDim2.new(.5,0,.5,0); panel.BackgroundColor3=Color3.fromRGB(18,19,29); panel.BackgroundTransparency=.06; panel.Visible=false; panel.ClipsDescendants=true; panel.Parent=hud
    local cr=Instance.new("UICorner",panel); cr.CornerRadius=UDim.new(0,12)
    local st=Instance.new("UIStroke",panel); st.Color=Studio.color; st.Thickness=1.5
    local head=Instance.new("TextLabel"); head.Size=UDim2.new(1,-20,0,35); head.Position=UDim2.fromOffset(10,8); head.BackgroundTransparency=1; head.Text="NEXUS NOVA • ESP STUDIO"; head.TextColor3=Studio.color; head.Font=Enum.Font.GothamBold; head.TextSize=15; head.Parent=panel
    local panelGrad=Instance.new("UIGradient"); panelGrad.Color=ColorSequence.new(Color3.fromRGB(28,26,43),Color3.fromRGB(15,17,27)); panelGrad.Rotation=90; panelGrad.Parent=panel
    local openChip=Instance.new("TextButton"); openChip.Name="ESPStudioOpen"; openChip.Size=UDim2.fromOffset(54,42); openChip.Position=UDim2.new(0,16,1,-62); openChip.BackgroundColor3=Color3.fromRGB(29,25,48); openChip.Text="ESP"; openChip.TextColor3=Studio.color; openChip.Font=Enum.Font.GothamBold; openChip.TextSize=12; openChip.Parent=hud; Instance.new("UICorner",openChip).CornerRadius=UDim.new(0,14); local chipStroke=Instance.new("UIStroke",openChip); chipStroke.Color=Studio.color; chipStroke.Transparency=.2
    openChip.Activated:Connect(function() panel.Visible=not panel.Visible end)
    local scroll=Instance.new("ScrollingFrame"); scroll.Name="ESPStudioScroll"; scroll.Position=UDim2.fromOffset(6,44); scroll.Size=UDim2.new(1,-12,1,-50); scroll.BackgroundTransparency=1; scroll.BorderSizePixel=0; scroll.ScrollBarThickness=4; scroll.CanvasSize=UDim2.fromOffset(0,800); scroll.Parent=panel
    local content=scroll
    local function fitStudioPanel()
        local viewport=(camera and camera.ViewportSize) or Vector2.new(800,600)
        local panelWidth=math.max(180,math.min(340,viewport.X-20))
        local panelHeight=math.max(240,math.min(600,viewport.Y-72))
        panel.Size=UDim2.fromOffset(panelWidth,panelHeight)
        panel.Position=UDim2.fromOffset(math.max(10,(viewport.X-panelWidth)/2),math.max(36,(viewport.Y-panelHeight)/2))
        scroll.Size=UDim2.new(1,-12,1,-50)
        openChip.Position=UDim2.new(0,12,1,-58)
    end
    fitStudioPanel()
    local function button(text,y,callback)
        local b=Instance.new("TextButton"); b.Size=UDim2.new(1,-20,0,27); b.Position=UDim2.fromOffset(10,y); b.BackgroundColor3=Color3.fromRGB(35,37,51); b.BackgroundTransparency=.08; b.TextColor3=Color3.fromRGB(235,235,245); b.Font=Enum.Font.Gotham; b.TextSize=11; b.Text=text; b.AutoButtonColor=false; b.Parent=content
        Instance.new("UICorner",b).CornerRadius=UDim.new(0,8)
        local edge=Instance.new("UIStroke"); edge.Color=Studio.color; edge.Transparency=.82; edge.Thickness=.7; edge.Parent=b
        b.MouseEnter:Connect(function() TweenService:Create(b,TweenInfo.new(.12),{BackgroundColor3=Studio.color:Lerp(Color3.fromRGB(35,37,51),.18)}):Play() end)
        b.MouseLeave:Connect(function() TweenService:Create(b,TweenInfo.new(.12),{BackgroundColor3=Color3.fromRGB(35,37,51)}):Play() end)
        b.Activated:Connect(callback); return b
    end
    local function label(text,y)
        local l=Instance.new("TextLabel"); l.Size=UDim2.new(1,-20,0,18); l.Position=UDim2.fromOffset(10,y); l.BackgroundTransparency=1; l.Text=text; l.TextColor3=Color3.fromRGB(170,175,195); l.Font=Enum.Font.Gotham; l.TextSize=10; l.TextXAlignment=Enum.TextXAlignment.Left; l.Parent=content
    end
    label("19 visual modes • inspector and target controls below",45)
    local styleBtn; styleBtn=button("STYLE: "..Studio.style,64,function() local i=table.find(styles,Studio.style) or 1; Studio.style=styles[i%#styles+1]; styleBtn.Text="STYLE: "..Studio.style; refresh() end)
    button("ESP ON / OFF",95,function() setEnabled(not Studio.enabled) end)
    button("COLOR PRESET: VIOLET / RED / CYAN / LIME",126,function() local presets={Color3.fromRGB(145,90,255),Color3.fromRGB(255,60,130),Color3.fromRGB(50,220,255),Color3.fromRGB(120,255,90)}; local i=table.find(presets,Studio.color) or 1; Studio.color=presets[i%#presets+1]; st.Color=Studio.color; refresh() end)
    button("RAINBOW / RGB / GRADIENT",157,function() Studio.rainbow=not Studio.rainbow; Studio.gradient=Studio.rainbow; refresh() end)
    button("NAME • HEALTH • DISTANCE • PLUS TAG / AVATAR",188,function() Studio.showName=not Studio.showName; Studio.showHealth=not Studio.showHealth; Studio.showDistance=not Studio.showDistance; Studio.showPlus=not Studio.showPlus; Studio.showAvatar=not Studio.showAvatar; persistStudio() end)
    button("OFFSCREEN ARROWS: ON / OFF",219,function() Studio.arrows=not Studio.arrows end)
    label("PLAYER TARGET MODE",250)
    button("ALL PLAYERS",269,function() Studio.targetMode="All"; refresh() end)
    button("SELECTED PLAYERS (click names below)",300,function() Studio.targetMode="Selected"; refresh() end)
    local targetSearch=Instance.new("TextBox"); targetSearch.Name="TargetSearch"; targetSearch.Size=UDim2.new(1,-20,0,24); targetSearch.Position=UDim2.fromOffset(10,331); targetSearch.BackgroundColor3=Color3.fromRGB(31,32,45); targetSearch.TextColor3=Color3.new(1,1,1); targetSearch.PlaceholderText="Filter players by name"; targetSearch.ClearTextOnFocus=false; targetSearch.Font=Enum.Font.Gotham; targetSearch.TextSize=10; targetSearch.Parent=content
    local targetList=Instance.new("ScrollingFrame"); targetList.Name="TargetList"; targetList.Size=UDim2.new(1,-20,0,70); targetList.Position=UDim2.fromOffset(10,360); targetList.BackgroundColor3=Color3.fromRGB(25,26,38); targetList.BorderSizePixel=0; targetList.ScrollBarThickness=4; targetList.CanvasSize=UDim2.new(); targetList.Parent=content
    local lay=Instance.new("UIListLayout",targetList); lay.Padding=UDim.new(0,3)
    local function rebuildTargets()
        for _,x in ipairs(targetList:GetChildren()) do if x:IsA("TextButton") then x:Destroy() end end
        local filter=(targetSearch.Text or ""):lower()
        for _,p in ipairs(Players:GetPlayers()) do if p~=player and (filter=="" or p.Name:lower():find(filter,1,true) or p.DisplayName:lower():find(filter,1,true)) then local b=Instance.new("TextButton"); b.Size=UDim2.new(1,-6,0,22); b.BackgroundColor3=Studio.targets[p.UserId] and Studio.color or Color3.fromRGB(39,40,52); b.Text=p.DisplayName.." (@"..p.Name..")"; b.TextColor3=Color3.new(1,1,1); b.Font=Enum.Font.Gotham; b.TextSize=10; b.Parent=targetList; b.Activated:Connect(function() Studio.targets[p.UserId]=not Studio.targets[p.UserId]; Studio.targetMode="Selected"; b.BackgroundColor3=Studio.targets[p.UserId] and Studio.color or Color3.fromRGB(39,40,52); refresh() end) end end
        task.defer(function() targetList.CanvasSize=UDim2.fromOffset(0,lay.AbsoluteContentSize.Y+5) end)
    end
    rebuildTargets(); targetSearch.FocusLost:Connect(function()
        Studio.query=targetSearch.Text; Studio.targetMode=Studio.query~="" and "Search" or "All"
        rebuildTargets(); refresh(); persistStudio()
    end); trackPersistent(Players.PlayerAdded:Connect(rebuildTargets)); trackPersistent(Players.PlayerRemoving:Connect(rebuildTargets))
    button("SELECT ALL TARGETS",435,function() for _,p in ipairs(Players:GetPlayers()) do if p~=player then Studio.targets[p.UserId]=true end end; Studio.targetMode="Selected"; rebuildTargets(); refresh() end)
    button("DESELECT ALL TARGETS",466,function() table.clear(Studio.targets); Studio.targetMode="All"; rebuildTargets(); refresh() end)
    local inspect=Instance.new("TextLabel"); inspect.Name="Inspector"; inspect.Size=UDim2.new(1,-20,0,45); inspect.Position=UDim2.fromOffset(10,495); inspect.BackgroundTransparency=1; inspect.TextColor3=Color3.fromRGB(225,225,240); inspect.Font=Enum.Font.Gotham; inspect.TextSize=10; inspect.TextWrapped=true; inspect.Parent=content; Studio.panel=panel
    button("INSPECT SELECTED / RESTORE CAMERA",544,function()
        if Studio.oldCamera and camera and camera.CameraSubject~=Studio.oldCamera then camera.CameraSubject=Studio.oldCamera; Studio.oldCamera=nil; inspect.Text="Camera restored."; return end
        local p=Studio.inspect
        if not p then for _,x in ipairs(Players:GetPlayers()) do if Studio.targets[x.UserId] then p=x; break end end end
        if not p then inspect.Text="Choose a player via Plus Tag or target list."; return end
        local c=p.Character; local h=c and c:FindFirstChildOfClass("Humanoid"); local root=c and c:FindFirstChild("HumanoidRootPart"); local me=player.Character and player.Character:FindFirstChild("HumanoidRootPart"); local dist=me and root and (me.Position-root.Position).Magnitude or 0
        local state="?"; if h then pcall(function() state=h:GetState().Name end) end
        local friend="unknown"; pcall(function() friend=player:IsFriendsWith(p.UserId) and "Friend" or "Not friend" end)
        local anim="Animator unavailable"; local animator=h and h:FindFirstChildOfClass("Animator"); if animator then local ok,tr=pcall(function() return animator:GetPlayingAnimationTracks() end); if ok then anim=#tr.." playing tracks" end end
        inspect.Text=string.format("%s / @%s\nUserId %d • Age %d days • %s\nHP %s • %.0f studs • %s\nState %s • %s",p.DisplayName,p.Name,p.UserId,p.AccountAge,friend,h and math.floor(h.Health).."/"..math.floor(h.MaxHealth) or "?",dist,h and h.RigType.Name or "Rig ?",state,anim)
        if h and camera then Studio.oldCamera=camera.CameraSubject; camera.CameraSubject=h end
    end)
    -- Offscreen player indicators: screen-edge arrows rotate with target direction.
    local arrowLayer=Instance.new("Frame"); arrowLayer.Name="OffscreenArrows"; arrowLayer.Size=UDim2.fromScale(1,1); arrowLayer.BackgroundTransparency=1; arrowLayer.Parent=hud
    local arrows={}
    local cameraConnection
    local function bindStudioCamera()
        if cameraConnection then pcall(function() cameraConnection:Disconnect() end); cameraConnection=nil end
        camera=workspace.CurrentCamera
        fitStudioPanel()
        if camera then
            cameraConnection=camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
                fitStudioPanel()
                for _,arrow in pairs(arrows) do arrow.Visible=false end
            end)
        end
    end
    bindStudioCamera()
    trackPersistent(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindStudioCamera))
    trackPersistent(RunService.RenderStepped:Connect(function()
        local now=os.clock()
        if now-(Studio.lastArrowUpdate or 0)<.10 then return end
        Studio.lastArrowUpdate=now
        for plr,a in pairs(arrows) do
            if not plr.Parent or not targetAllowed(plr) then a:Destroy(); arrows[plr]=nil end
        end
        if not Studio.enabled or not Studio.arrows or not camera then for _,a in pairs(arrows) do a.Visible=false end; return end
        local center= camera.ViewportSize/2
        if Studio.proximityAlert and tick()-Studio.lastAlert>10 then
            local me=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
            if me then for _,p in ipairs(Players:GetPlayers()) do local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart"); if p~=player and targetAllowed(p) and root and (root.Position-me.Position).Magnitude<45 then Studio.lastAlert=tick(); if type(toast)=="function" then pcall(toast,"Nearby player: "..p.DisplayName,"warn") end; break end end end
        end
        for _,plr in ipairs(Players:GetPlayers()) do if plr~=player and targetAllowed(plr) then
            local root=plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
            if root then
                local v,on=camera:WorldToViewportPoint(root.Position)
                local a=arrows[plr]
                if not a then a=Instance.new("TextLabel"); a.Name="NOVA_OffscreenArrow"; a.BackgroundTransparency=Studio.arrowBg and .2 or 1; a.BackgroundColor3=Color3.fromRGB(20,20,30); a.Text="▲"; a.TextSize=Studio.arrowSize; a.Font=Enum.Font.GothamBold; a.AnchorPoint=Vector2.new(.5,.5); a.Size=UDim2.fromOffset(32,32); a.Parent=arrowLayer; arrows[plr]=a end
                local dx,dy=v.X-center.X,v.Y-center.Y
                if not on or v.Z<0 or v.X<8 or v.X>camera.ViewportSize.X-8 or v.Y<8 or v.Y>camera.ViewportSize.Y-8 then
                    if v.Z<0 then dx,dy=-dx,-dy end
                    if dx==0 and dy==0 then dy=-1 end
                    local angle=math.atan2(dy,dx); local radius=math.min(center.X,center.Y)-36
                    a.Position=UDim2.fromOffset(center.X+math.cos(angle)*radius,center.Y+math.sin(angle)*radius)
                    a.Rotation=math.deg(angle)+90; a.TextColor3=colorFor(plr); a.Text=Studio.showName and ("▲\n"..plr.DisplayName) or "▲"; a.Visible=true
                else a.Visible=false end
            else
                local stale=arrows[plr]
                if stale then stale.Visible=false end
            end
        end end
    end))
    -- ESP layers drawn on top of any style: tracers, health bar, head dot.
    local tracerLayer=Instance.new("Frame"); tracerLayer.Name="NOVA_Tracers"; tracerLayer.Size=UDim2.fromScale(1,1); tracerLayer.BackgroundTransparency=1; tracerLayer.Parent=hud
    local function ensureLayers(r)
        if r.layers and r.layers.hp and r.layers.hp.Parent then return r.layers end
        local L={}
        L.line=Instance.new("Frame"); L.line.Name="Tracer"; L.line.AnchorPoint=Vector2.new(.5,.5); L.line.BorderSizePixel=0; L.line.Visible=false; L.line.Parent=tracerLayer
        table.insert(r.objects,L.line)
        L.hp=Instance.new("BillboardGui"); L.hp.Name="NOVA_ESP_HP"; L.hp.Adornee=r.root; L.hp.AlwaysOnTop=true; L.hp.Size=UDim2.fromScale(r.boxSize.X,r.boxSize.Y); L.hp.Parent=pg
        table.insert(r.objects,L.hp)
        local back=Instance.new("Frame"); back.Name="Back"; back.BorderSizePixel=0; back.BackgroundColor3=Color3.fromRGB(10,10,14); back.BackgroundTransparency=.2
        back.AnchorPoint=Vector2.new(1,0); back.Position=UDim2.new(0,-4,0,0); back.Size=UDim2.new(0,5,1,0); back.Parent=L.hp
        L.fill=Instance.new("Frame"); L.fill.Name="Fill"; L.fill.BorderSizePixel=0; L.fill.AnchorPoint=Vector2.new(.5,1); L.fill.Position=UDim2.new(.5,0,1,-1); L.fill.Size=UDim2.new(1,-2,1,-2); L.fill.Parent=back
        L.dotBill=Instance.new("BillboardGui"); L.dotBill.Name="NOVA_ESP_Dot"; L.dotBill.Adornee=r.char:FindFirstChild("Head") or r.root; L.dotBill.AlwaysOnTop=true; L.dotBill.Size=UDim2.fromOffset(12,12); L.dotBill.Parent=pg
        table.insert(r.objects,L.dotBill)
        L.dot=Instance.new("Frame"); L.dot.Size=UDim2.fromScale(1,1); L.dot.BorderSizePixel=0; L.dot.Parent=L.dotBill
        Instance.new("UICorner",L.dot).CornerRadius=UDim.new(1,0)
        r.layers=L
        return L
    end
    trackPersistent(RunService.RenderStepped:Connect(function()
        if not Studio.enabled or not camera then tracerLayer.Visible=false; return end
        tracerLayer.Visible=true
        local vp=camera.ViewportSize
        for plr,r in pairs(Studio.records) do
            if r.root and r.root.Parent and r.hum and r.boxSize then
                local L=ensureLayers(r)
                local col=colorFor(plr)
                if Studio.gradient and not Studio.rainbow then col=Studio.color:Lerp(Studio.secondary,(math.sin(tick()*2.2+plr.UserId%13)+1)/2) end
                local pos,on=camera:WorldToViewportPoint(r.root.Position)
                local dist=(camera.CFrame.Position-r.root.Position).Magnitude
                local inRange=dist<=Studio.maxDist
                if Studio.tracers and on and pos.Z>0 and inRange then
                    local from=Vector2.new(vp.X/2,vp.Y)
                    if Studio.tracerOrigin=="Center" then from=vp/2 elseif Studio.tracerOrigin=="Top" then from=Vector2.new(vp.X/2,0) end
                    local to=Vector2.new(pos.X,pos.Y)
                    local d=to-from
                    L.line.Visible=true; L.line.BackgroundColor3=col; L.line.BackgroundTransparency=.1
                    L.line.Size=UDim2.fromOffset(d.Magnitude,math.max(1,Studio.thickness))
                    L.line.Position=UDim2.fromOffset((from.X+to.X)/2,(from.Y+to.Y)/2)
                    L.line.Rotation=math.deg(math.atan2(d.Y,d.X))
                else
                    L.line.Visible=false
                end
                L.hp.Enabled=Studio.healthBar and inRange
                if Studio.healthBar then
                    local pct=r.hum.MaxHealth>0 and math.clamp(r.hum.Health/r.hum.MaxHealth,0,1) or 1
                    L.fill.Size=UDim2.new(1,-2,pct,-2)
                    L.fill.BackgroundColor3=Color3.fromHSV(pct*.33,.9,1)
                    L.hp.Size=UDim2.fromScale(r.boxSize.X*Studio.scale,r.boxSize.Y*Studio.scale)
                end
                L.dotBill.Enabled=Studio.headDot and inRange
                L.dot.BackgroundColor3=col
            end
        end
    end))
    -- Part ESP: named body parts/accessories get individual adornment highlights.
    local partLayer=Instance.new("Folder"); partLayer.Name="NOVA_ESP_Parts"; partLayer.Parent=pg
    local partHighlights={}
    local function clearParts() for _,h in pairs(partHighlights) do pcall(function() h:Destroy() end) end; table.clear(partHighlights) end
    local function applyPartESP()
        clearParts(); if not Studio.partESP then return end
        local partCount=0
        for _,plr in ipairs(Players:GetPlayers()) do if plr~=player and targetAllowed(plr) and plr.Character then
            for _,obj in ipairs(plr.Character:GetDescendants()) do
                if partCount>=100 then break end
                if obj:IsA("BasePart") and (Studio.selectedParts[obj.Name] or Studio.selectedParts["All Character Parts"]) then
                    local h=Instance.new("Highlight"); h.Name="NOVA_PartESP_"..obj.Name; h.Adornee=obj; h.FillColor=colorFor(plr); h.OutlineColor=Studio.secondary; h.FillTransparency=.55; h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop; h.Parent=partLayer; partHighlights[obj]=h; partCount=partCount+1
                elseif obj:IsA("Accessory") and Studio.selectedParts.Accessories then
                    local handle=obj:FindFirstChild("Handle")
                    if handle and handle:IsA("BasePart") then
                        local h=Instance.new("Highlight"); h.Adornee=handle; h.FillColor=colorFor(plr); h.OutlineColor=Studio.secondary; h.FillTransparency=.55; h.Parent=partLayer; partHighlights[obj]=h; partCount=partCount+1
                    end
                end
            end
            if partCount>=100 then break end
        end end
        if Studio.worldESP and Studio.worldQuery~="" then
            local q=Studio.worldQuery:lower(); local count=0; local visited=0
            local stack={workspace}
            while #stack>0 and count<100 and visited<2500 do
                local parent=table.remove(stack)
                for _,obj in ipairs(parent:GetChildren()) do
                    visited=visited+1
                    if visited>2500 then break end
                    if obj:IsA("BasePart") or obj:IsA("Model") then
                        if obj.Name:lower():find(q,1,true) then
                            local h=Instance.new("Highlight"); h.Name="NOVA_WorldESP"; h.Adornee=obj; h.FillColor=Studio.secondary; h.OutlineColor=Studio.color; h.FillTransparency=.75; h.Parent=partLayer; table.insert(partHighlights,h); count=count+1
                        end
                    end
                    if #stack<2500 then stack[#stack+1]=obj end
                end
            end
        end
    end
    label("PART ESP • CHARACTER / WORLD",580)
    button("TOGGLE PART ESP",599,function() Studio.partESP=not Studio.partESP; applyPartESP(); persistStudio() end)
    button("HEAD / TORSO / ROOT / LIMBS / ACCESSORIES",630,function() Studio.selectedParts={Head=true,UpperTorso=true,LowerTorso=true,Torso=true,HumanoidRootPart=true,LeftUpperArm=true,RightUpperArm=true,LeftUpperLeg=true,RightUpperLeg=true,Accessories=true}; applyPartESP(); persistStudio() end)
    button("ALL CHARACTER PARTS",661,function() Studio.selectedParts={ ["All Character Parts"]=true }; applyPartESP(); persistStudio() end)
    button("HEAD / TORSO / ROOT",692,function() Studio.selectedParts={Head=true,UpperTorso=true,LowerTorso=true,Torso=true,HumanoidRootPart=true}; Studio.partESP=true; applyPartESP(); persistStudio() end)
    button("ARMS / LEGS / FEET",723,function() Studio.selectedParts={LeftUpperArm=true,RightUpperArm=true,LeftLowerArm=true,RightLowerArm=true,LeftHand=true,RightHand=true,LeftUpperLeg=true,RightUpperLeg=true,LeftLowerLeg=true,RightLowerLeg=true,LeftFoot=true,RightFoot=true}; Studio.partESP=true; applyPartESP(); persistStudio() end)
    button("ACCESSORIES ONLY",754,function() Studio.selectedParts={Accessories=true}; Studio.partESP=true; applyPartESP(); persistStudio() end)
    local worldBox=Instance.new("TextBox"); worldBox.Name="WorldPartSearch"; worldBox.Size=UDim2.new(1,-20,0,24); worldBox.Position=UDim2.fromOffset(10,785); worldBox.BackgroundColor3=Color3.fromRGB(31,32,45); worldBox.TextColor3=Color3.new(1,1,1); worldBox.PlaceholderText="World object name search"; worldBox.Text=Studio.worldQuery or ""; worldBox.Font=Enum.Font.Gotham; worldBox.TextSize=10; worldBox.Parent=content
    worldBox.FocusLost:Connect(function() Studio.worldQuery=worldBox.Text; Studio.worldESP=worldBox.Text~=""; applyPartESP() end)
    -- Color controls: HEX input plus opacity/thickness/scale adjustments.
    local hexBox=Instance.new("TextBox"); hexBox.Name="ColorHEX"; hexBox.Size=UDim2.fromOffset(100,24); hexBox.Position=UDim2.fromOffset(10,815); hexBox.BackgroundColor3=Color3.fromRGB(31,32,45); hexBox.TextColor3=Color3.new(1,1,1); hexBox.PlaceholderText="#RRGGBB"; hexBox.Text="#915AFF"; hexBox.Font=Enum.Font.Gotham; hexBox.TextSize=10; hexBox.Parent=content
    hexBox.FocusLost:Connect(function() local v=hexBox.Text:gsub("#",""); if #v==6 then local r=tonumber(v:sub(1,2),16); local g=tonumber(v:sub(3,4),16); local b=tonumber(v:sub(5,6),16); if r and g and b then Studio.color=Color3.fromRGB(r,g,b); st.Color=Studio.color; refresh(); applyPartESP() end end end)
    button("OPACITY / THICKNESS / SIZE CYCLE",845,function() Studio.alpha=(Studio.alpha+.15)% .8; Studio.thickness=Studio.thickness%4+1; Studio.scale=Studio.scale%1.5+.5; refresh() end)
    local rgbBox=Instance.new("TextBox"); rgbBox.Name="ColorRGB"; rgbBox.Size=UDim2.fromOffset(150,24); rgbBox.Position=UDim2.fromOffset(10,875); rgbBox.BackgroundColor3=Color3.fromRGB(31,32,45); rgbBox.TextColor3=Color3.new(1,1,1); rgbBox.PlaceholderText="RGB: 145,90,255"; rgbBox.Text="145,90,255"; rgbBox.Font=Enum.Font.Gotham; rgbBox.TextSize=10; rgbBox.Parent=content
    rgbBox.FocusLost:Connect(function() local a,b,c=rgbBox.Text:match("(%d+)%s*,%s*(%d+)%s*,%s*(%d+)"); a,b,c=tonumber(a),tonumber(b),tonumber(c); if a and b and c then Studio.color=Color3.fromRGB(math.clamp(a,0,255),math.clamp(b,0,255),math.clamp(c,0,255)); st.Color=Studio.color; refresh(); applyPartESP() end end)
    local hsvBox=Instance.new("TextBox"); hsvBox.Name="ColorHSV"; hsvBox.Size=UDim2.fromOffset(150,24); hsvBox.Position=UDim2.fromOffset(170,875); hsvBox.BackgroundColor3=Color3.fromRGB(31,32,45); hsvBox.TextColor3=Color3.new(1,1,1); hsvBox.PlaceholderText="HSV: 0.7,0.65,1"; hsvBox.Text="0.7,0.65,1"; hsvBox.Font=Enum.Font.Gotham; hsvBox.TextSize=10; hsvBox.Parent=content
    hsvBox.FocusLost:Connect(function() local a,b,c=hsvBox.Text:match("([%d%.]+)%s*,%s*([%d%.]+)%s*,%s*([%d%.]+)"); a,b,c=tonumber(a),tonumber(b),tonumber(c); if a and b and c then Studio.color=Color3.fromHSV(math.clamp(a,0,1),math.clamp(b,0,1),math.clamp(c,0,1)); st.Color=Studio.color; refresh(); applyPartESP() end end)
    button("SAVE CUSTOM COLOR PRESET",905,function() Studio.customColor=Studio.color; persistStudio(); toast("Custom ESP color preset saved","ok") end)
    button("ARROW SIZE / BACKGROUND / TEXTURE CYCLE",936,function() Studio.arrowSize=Studio.arrowSize%24+8; Studio.arrowBg=not Studio.arrowBg; refresh() end)
    button("HUE SPECTRUM • NEXT COLOR",967,function() local h,ss,v=Studio.color:ToHSV(); Studio.color=Color3.fromHSV((h+.075)%1,math.max(.55,ss),math.max(.8,v)); st.Color=Studio.color; head.TextColor3=Studio.color; chipStroke.Color=Studio.color; refresh() end)
    local function applyCrosshair()
        if not Studio.reticle then
            local r=Instance.new("Frame"); r.Name="NOVA_ESP_Reticle"; r.Size=UDim2.fromOffset(34,34); r.AnchorPoint=Vector2.new(.5,.5); r.Position=UDim2.fromScale(.5,.5); r.BackgroundTransparency=1; r.Parent=hud
            for i=1,4 do local f=Instance.new("Frame"); f.BorderSizePixel=0; f.BackgroundColor3=Studio.secondary; f.Size=(i%2==1) and UDim2.fromOffset(10,2) or UDim2.fromOffset(2,10); f.Position=(i==1) and UDim2.new(.5,-17,.5,-1) or (i==2) and UDim2.new(.5,7,.5,-1) or (i==3) and UDim2.new(.5,-1,.5,-17) or UDim2.new(.5,-1,.5,7); f.Parent=r end
            Studio.reticle=r
        end
        Studio.reticle.Visible=Studio.crosshair
    end
    button("CENTER RETICLE • ON / OFF",998,function() Studio.crosshair=not Studio.crosshair; applyCrosshair(); persistStudio() end)
    button("NEARBY PLAYER ALERT • ON / OFF",1029,function() Studio.proximityAlert=not Studio.proximityAlert; persistStudio(); toast(Studio.proximityAlert and "Nearby-player alert enabled" or "Nearby-player alert disabled","info") end)
    -- Scrollable compact glass panel: controls stay reachable on phones and small viewports.
    scroll.CanvasSize=UDim2.fromOffset(0,1070)
    -- Keyboard toggle for panel (RightShift); cleanup disconnects owned connections and visuals.
    trackPersistent(UserInputService.InputBegan:Connect(function(input,gp) if not gp and input.KeyCode==Enum.KeyCode.RightShift then panel.Visible=not panel.Visible end end))
    local oldClean=ENV and ENV.__NEXUS_CLEANUP
    if ENV then ENV.__NEXUS_CLEANUP=function()
        setEnabled(false)
        for _,conn in ipairs(Studio.connections) do pcall(function() conn:Disconnect() end) end
        for _,conn in ipairs(Studio.persistentConnections) do pcall(function() conn:Disconnect() end) end
        if cameraConnection then pcall(function() cameraConnection:Disconnect() end); cameraConnection=nil end
        table.clear(Studio.connections); table.clear(Studio.persistentConnections)
        if camera and Studio.oldCamera then pcall(function() camera.CameraSubject=Studio.oldCamera end) end
        clearParts()
        pcall(function() partLayer:Destroy() end)
        if oldClean then pcall(oldClean) end
        pcall(function() hud:Destroy() end)
    end end
    -- Expose settings for existing config/save layer without replacing it.
    persistStudio()
    if Studio.enabled then task.defer(function() setEnabled(true) end) end
    if Studio.partESP then task.defer(applyPartESP) end
    applyCrosshair()
    NX.espStudio=Studio; NX.espRefresh=refresh; NX.espSetEnabled=setEnabled; NX.espPersist=persistStudio; NX.espStyles=styles
    NX.espRebuild=function() for p in pairs(Studio.records) do clearRecord(p) end; refresh() end
    print("[NEXUS NOVA] ESP Studio loaded: 19 visual modes, persisted settings, player inspector, target filters, arrows, reticle.")
end



------------------------------------------------------------------
-- PLAYER TOOLS: spectator bar, player panel (+ tag), ESP controls, API key panel.
-- Everything lives in NX / function scopes (no new top-level locals: Luau 200-locals limit).
------------------------------------------------------------------
do
    NX.spec = {on = false, target = nil}

    function NX.specList()
        local out = {}
        local lp = game:GetService("Players").LocalPlayer
        for _, p in ipairs(game:GetService("Players"):GetPlayers()) do if p ~= lp then out[#out + 1] = p end end
        table.sort(out, function(a, b) return a.Name:lower() < b.Name:lower() end)
        return out
    end

    function NX.specApply()
        local cam = workspace.CurrentCamera
        if not cam then return end
        if NX.spec.on and NX.spec.target then
            local c = NX.spec.target.Character
            local hum = c and c:FindFirstChildOfClass("Humanoid")
            if hum and cam.CameraSubject ~= hum then cam.CameraSubject = hum end
        else
            local c = game:GetService("Players").LocalPlayer.Character
            local hum = c and c:FindFirstChildOfClass("Humanoid")
            if hum and cam.CameraSubject ~= hum then cam.CameraSubject = hum end
        end
    end

    function NX.specRefreshUi()
        if not (NX.specName and NX.specName.Parent) then return end
        local t = NX.spec.target
        if NX.spec.on and t then NX.specName.Text = t.DisplayName .. "  (@" .. t.Name .. ")"
        elseif t then NX.specName.Text = "OFF • " .. t.DisplayName
        else NX.specName.Text = "OFF • no target" end
        NX.specPower.Text = NX.spec.on and "ON" or "OFF"
        NX.specPower.BackgroundColor3 = NX.spec.on and C.accent or C.panel
    end

    function NX.specToggle(force)
        local want = force
        if want == nil then want = not NX.spec.on end
        if want then
            if not NX.spec.target or not NX.spec.target.Parent then NX.spec.target = NX.specList()[1] end
            if not NX.spec.target then toast("No other players in the server", "warn"); want = false end
        end
        NX.spec.on = want
        NX.specApply(); NX.specRefreshUi()
    end

    function NX.specTarget(p)
        NX.spec.target = p; NX.spec.on = true
        NX.specApply(); NX.specRefreshUi()
    end

    function NX.specStep(dir)
        local list = NX.specList()
        if #list == 0 then toast("No other players in the server", "warn"); return end
        local idx = 0
        for i, p in ipairs(list) do if p == NX.spec.target then idx = i; break end end
        if idx == 0 then idx = dir > 0 and 1 or #list
        else idx = ((idx - 1 + dir) % #list) + 1 end
        NX.specTarget(list[idx])
    end

    function NX.tpToPlayer(p)
        p = p or NX.spec.target
        local lp = game:GetService("Players").LocalPlayer
        local myRoot = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
        local tRoot = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
        if not (myRoot and tRoot) then toast("Teleport failed: character not ready", "warn"); return end
        myRoot.CFrame = tRoot.CFrame * CFrame.new(0, 0, 3)
        toast("Teleported to " .. p.DisplayName, "ok")
    end

    function NX.playerInfoText(plr)
        local out = {}
        local function add(k, v) out[#out + 1] = k .. ": " .. tostring(v) end
        local P = game:GetService("Players")
        add("Display name", plr.DisplayName); add("Username", "@" .. plr.Name); add("UserId", plr.UserId)
        pcall(function() add("Account age", plr.AccountAge .. " days") end)
        pcall(function() add("Membership", plr.MembershipType.Name) end)
        pcall(function() add("Verified badge", plr.HasVerifiedBadge and "yes" or "no") end)
        pcall(function() add("Team", plr.Team and plr.Team.Name or "none") end)
        pcall(function() add("Friend", P.LocalPlayer:IsFriendsWith(plr.UserId) and "yes" or "no") end)
        local char = plr.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if hum then
            add("Health", math.floor(hum.Health) .. " / " .. math.floor(hum.MaxHealth))
            add("WalkSpeed", math.floor(hum.WalkSpeed * 10) / 10)
            pcall(function() add(hum.UseJumpPower and "JumpPower" or "JumpHeight", hum.UseJumpPower and hum.JumpPower or hum.JumpHeight) end)
            pcall(function() add("State", hum:GetState().Name) end)
            pcall(function() add("Rig", hum.RigType.Name) end)
        else
            add("Character", "not loaded")
        end
        if root then
            local pos = root.Position
            add("Position", string.format("%.0f, %.0f, %.0f", pos.X, pos.Y, pos.Z))
            local myRoot = P.LocalPlayer.Character and P.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            if myRoot then add("Distance", string.format("%.0f studs", (myRoot.Position - pos).Magnitude)) end
            pcall(function() add("Speed", string.format("%.0f studs/s", root.AssemblyLinearVelocity.Magnitude)) end)
        end
        if char then
            local tool = char:FindFirstChildOfClass("Tool")
            add("Equipped", tool and tool.Name or "none")
            local acc = 0
            for _, c in ipairs(char:GetChildren()) do if c:IsA("Accessory") then acc += 1 end end
            add("Accessories", acc)
        end
        pcall(function()
            local ls = plr:FindFirstChild("leaderstats")
            if ls then for _, v in ipairs(ls:GetChildren()) do if v:IsA("ValueBase") then add(v.Name, v.Value) end end end
        end)
        return table.concat(out, "\n")
    end

    function NX.openPlayerPanel(plr)
        if NX.playerPanel and NX.playerPanel.Parent then NX.playerPanel:Destroy() end
        if not plr or not plr.Parent then return end
        local vp = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(800, 600)
        local panel = make("Frame", {Name = "NexusPlayerPanel", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5),
            Size = UDim2.fromOffset(math.min(340, vp.X - 24), math.min(420, vp.Y - 24)), BackgroundColor3 = C.panel,
            BorderSizePixel = 0, ZIndex = 300}, gui)
        NX.playerPanel = panel
        round(panel, 16); stroke(panel, C.accent, .4, 1.2)
        local avatar = make("ImageLabel", {BackgroundColor3 = C.tile, Position = UDim2.fromOffset(12, 12),
            Size = UDim2.fromOffset(46, 46), ZIndex = 301}, panel)
        round(avatar, 12)
        task.spawn(function()
            local ok, url = pcall(function()
                return game:GetService("Players"):GetUserThumbnailAsync(plr.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
            end)
            if ok and avatar.Parent then avatar.Image = url end
        end)
        make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(68, 12), Size = UDim2.new(1, -118, 0, 24),
            Text = plr.DisplayName, TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 15,
            TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 301}, panel)
        make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(68, 36), Size = UDim2.new(1, -118, 0, 18),
            Text = "@" .. plr.Name, TextColor3 = C.muted, Font = Enum.Font.Gotham, TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 301}, panel)
        local close = button(panel, "", UDim2.fromOffset(30, 30), UDim2.new(1, -42, 0, 12), C.tile, 12)
        close.ZIndex = 302
        pcall(NX.drawNavIcon, close, "UI_CLOSE", C.text, UDim2.new(.5, -8, .5, -8), 16)
        close.Activated:Connect(function() panel:Destroy() end)
        local scroll = make("ScrollingFrame", {BackgroundColor3 = C.tile, BorderSizePixel = 0, Position = UDim2.fromOffset(12, 68),
            Size = UDim2.new(1, -24, 1, -168), ScrollBarThickness = 3, CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 301}, panel)
        round(scroll, 10)
        local info = make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y, Text = NX.playerInfoText(plr), TextColor3 = C.text, Font = Enum.Font.Code,
            TextSize = 11, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
            ZIndex = 302}, scroll)
        local specBtn = button(panel, "SPECTATE", UDim2.new(.5, -16, 0, 34), UDim2.new(0, 12, 1, -92), C.accent, 11)
        local tpBtn = button(panel, "TELEPORT", UDim2.new(.5, -16, 0, 34), UDim2.new(.5, 4, 1, -92), C.accent, 11)
        local idBtn = button(panel, "COPY USER ID", UDim2.new(.5, -16, 0, 34), UDim2.new(0, 12, 1, -50), C.tile, 10)
        local nameBtn = button(panel, "COPY USERNAME", UDim2.new(.5, -16, 0, 34), UDim2.new(.5, 4, 1, -50), C.tile, 10)
        for _, b in ipairs({specBtn, tpBtn, idBtn, nameBtn}) do b.ZIndex = 302 end
        specBtn.Activated:Connect(function() NX.specTarget(plr); toast("Spectating " .. plr.DisplayName, "ok") end)
        tpBtn.Activated:Connect(function() NX.tpToPlayer(plr) end)
        idBtn.Activated:Connect(function() toast(NX.mailCopy(tostring(plr.UserId)) and "User ID copied" or "Clipboard unavailable", "ok") end)
        nameBtn.Activated:Connect(function() toast(NX.mailCopy(plr.Name) and "Username copied" or "Clipboard unavailable", "ok") end)
        task.spawn(function()
            while alive and panel.Parent and plr.Parent do
                task.wait(.5)
                if panel.Parent then info.Text = NX.playerInfoText(plr) end
            end
        end)
    end

    -- Spectator bar: auto-created with the launcher; ON/OFF, previous/next player, TP.
    local bar = make("Frame", {Name = "NexusSpectatorBar", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.new(.5, 0, 1, -118),
        Size = UDim2.fromOffset(340, 44), BackgroundColor3 = C.panel, BackgroundTransparency = .05, BorderSizePixel = 0, ZIndex = 60}, gui)
    round(bar, 14); stroke(bar, C.accent, .45, 1)
    NX.specBar = bar
    NX.specPower = button(bar, "OFF", UDim2.fromOffset(50, 32), UDim2.fromOffset(6, 6), C.panel, 11)
    local prev = button(bar, "", UDim2.fromOffset(34, 32), UDim2.fromOffset(62, 6), C.tile, 11)
    local nextB = button(bar, "", UDim2.fromOffset(34, 32), UDim2.new(1, -92, 0, 6), C.tile, 11)
    local tp = button(bar, "TP", UDim2.fromOffset(46, 32), UDim2.new(1, -52, 0, 6), C.accent, 11)
    pcall(NX.drawNavIcon, prev, "SPEC_PREV", C.text, UDim2.new(.5, -9, .5, -9), 18)
    pcall(NX.drawNavIcon, nextB, "SPEC_NEXT", C.text, UDim2.new(.5, -9, .5, -9), 18)
    NX.specName = make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(102, 0), Size = UDim2.new(1, -200, 1, 0),
        Text = "OFF • no target", TextColor3 = C.text, Font = Enum.Font.GothamMedium, TextSize = 11}, bar)
    NX.specPower.Activated:Connect(function() NX.specToggle() end)
    prev.Activated:Connect(function() NX.specStep(-1) end)
    nextB.Activated:Connect(function() NX.specStep(1) end)
    tp.Activated:Connect(function() NX.tpToPlayer() end)
    pcall(NX.draggable, bar, bar)
    task.spawn(function()
        while alive do
            task.wait(.4)
            local s = NX.spec
            if s.on then
                if not s.target or not s.target.Parent then
                    s.target = NX.specList()[1]
                    if not s.target then s.on = false end
                    NX.specRefreshUi()
                end
                NX.specApply()
            end
        end
    end)
    local previousCleanup = ENV.__NEXUS_CLEANUP
    ENV.__NEXUS_CLEANUP = function()
        NX.spec.on = false
        pcall(NX.specApply)
        pcall(function() bar:Destroy() end)
        pcall(function() if NX.playerPanel then NX.playerPanel:Destroy() end end)
        if type(previousCleanup) == "function" then pcall(previousCleanup) end
    end
    NX.specRefreshUi()
end

-- COLOR PICKER: real palette (saturation/brightness square + hue strip + presets + HEX).
function NX.openColorPicker(title, startColor, onChange)
    local UIS = game:GetService("UserInputService")
    if NX.colorPicker and NX.colorPicker.Parent then NX.colorPicker:Destroy() end
    local h, s, v = startColor:ToHSV()
    local W, H = 440, 304
    local vp = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(800, 600)
    local panel = make("Frame", {Name = "NexusColorPicker", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5),
        Size = UDim2.fromOffset(W, H), BackgroundColor3 = C.panel, BorderSizePixel = 0, ZIndex = 330}, gui)
    NX.colorPicker = panel
    round(panel, 16); stroke(panel, C.accent, .4, 1.2)
    local scale = Instance.new("UIScale"); scale.Scale = math.min(1, (vp.X - 16) / W, (vp.Y - 16) / H); scale.Parent = panel
    make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -60, 0, 24), Text = title,
        TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 331}, panel)
    local close = button(panel, "", UDim2.fromOffset(30, 28), UDim2.new(1, -42, 0, 8), C.tile, 12)
    close.ZIndex = 332
    pcall(NX.drawNavIcon, close, "UI_CLOSE", C.text, UDim2.new(.5, -8, .5, -8), 16)
    close.Activated:Connect(function() panel:Destroy() end)

    local sv = make("Frame", {Position = UDim2.fromOffset(14, 44), Size = UDim2.fromOffset(240, 160), BackgroundColor3 = Color3.fromHSV(h, 1, 1),
        BorderSizePixel = 0, ZIndex = 331, ClipsDescendants = true}, panel)
    round(sv, 8)
    local white = make("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 332}, sv)
    local wg = Instance.new("UIGradient"); wg.Transparency = NumberSequence.new(0, 1); wg.Parent = white
    local black = make("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 333}, sv)
    local bg = Instance.new("UIGradient"); bg.Rotation = 90; bg.Transparency = NumberSequence.new(1, 0); bg.Parent = black
    local svCursor = make("Frame", {AnchorPoint = Vector2.new(.5, .5), Size = UDim2.fromOffset(16, 16), BackgroundTransparency = 1, ZIndex = 335}, sv)
    round(svCursor, 8); stroke(svCursor, Color3.new(1, 1, 1), 0, 2)

    local hue = make("Frame", {Position = UDim2.fromOffset(14, 214), Size = UDim2.fromOffset(240, 22), BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0, ZIndex = 331}, panel)
    round(hue, 8)
    local hg = Instance.new("UIGradient")
    local keys = {}
    for i = 0, 6 do keys[#keys + 1] = ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(math.min(i / 6, .9999), 1, 1)) end
    hg.Color = ColorSequence.new(keys); hg.Parent = hue
    local hueCursor = make("Frame", {AnchorPoint = Vector2.new(.5, .5), Position = UDim2.new(0, 0, .5, 0), Size = UDim2.fromOffset(6, 28),
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 335}, hue)
    round(hueCursor, 3); stroke(hueCursor, Color3.new(0, 0, 0), .4, 1)

    local preview = make("Frame", {Position = UDim2.fromOffset(272, 44), Size = UDim2.fromOffset(154, 44), BackgroundColor3 = startColor,
        BorderSizePixel = 0, ZIndex = 331}, panel)
    round(preview, 10); stroke(preview, C.muted, .5, 1)
    local hexBox = make("TextBox", {Position = UDim2.fromOffset(272, 96), Size = UDim2.fromOffset(154, 28), BackgroundColor3 = C.tile, Text = "",
        PlaceholderText = "#RRGGBB", TextColor3 = C.text, PlaceholderColor3 = C.muted, Font = Enum.Font.Code, TextSize = 13,
        ClearTextOnFocus = false, BorderSizePixel = 0, ZIndex = 331}, panel)
    round(hexBox, 8)
    local rgbLabel = make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(272, 128), Size = UDim2.fromOffset(154, 16),
        Text = "", TextColor3 = C.muted, Font = Enum.Font.Code, TextSize = 10, ZIndex = 331}, panel)

    local function apply(fire)
        local col = Color3.fromHSV(h, s, v)
        sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
        svCursor.Position = UDim2.new(s, 0, 1 - v, 0)
        hueCursor.Position = UDim2.new(h, 0, .5, 0)
        preview.BackgroundColor3 = col
        local r, g, b = math.floor(col.R * 255 + .5), math.floor(col.G * 255 + .5), math.floor(col.B * 255 + .5)
        hexBox.Text = string.format("#%02X%02X%02X", r, g, b)
        rgbLabel.Text = string.format("R %d   G %d   B %d", r, g, b)
        if fire and onChange then pcall(onChange, col) end
    end

    local dragging, activeInput = nil, nil
    local function update(input)
        local pos = Vector2.new(input.Position.X, input.Position.Y)
        if dragging == "sv" then
            local rel = (pos - sv.AbsolutePosition) / sv.AbsoluteSize
            s = math.clamp(rel.X, 0, 1); v = 1 - math.clamp(rel.Y, 0, 1)
        elseif dragging == "hue" then
            local rel = (pos - hue.AbsolutePosition) / hue.AbsoluteSize
            h = math.clamp(rel.X, 0, .999)
        end
        apply(true)
    end
    local function bindDrag(obj, kind)
        obj.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = kind; activeInput = input; update(input)
            end
        end)
    end
    bindDrag(sv, "sv"); bindDrag(hue, "hue")
    local c1 = UIS.InputChanged:Connect(function(input)
        if dragging and (input == activeInput or input.UserInputType == Enum.UserInputType.MouseMovement) then update(input) end
    end)
    local c2 = UIS.InputEnded:Connect(function(input)
        if input == activeInput or input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = nil; activeInput = nil end
    end)
    panel.Destroying:Connect(function() c1:Disconnect(); c2:Disconnect() end)

    hexBox.FocusLost:Connect(function()
        local hex = hexBox.Text:gsub("#", ""):gsub("%s", "")
        if #hex == 6 then
            local r, g, b = tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)
            if r and g and b then h, s, v = Color3.fromRGB(r, g, b):ToHSV() end
        end
        apply(true)
    end)

    local presets = {{255,59,48},{255,149,0},{255,214,10},{124,252,0},{52,199,89},{0,229,255},{10,132,255},{145,90,255},
        {255,45,200},{255,120,170},{255,255,255},{25,25,30}}
    for i, c in ipairs(presets) do
        local col = (i - 1) % 4; local rowI = math.floor((i - 1) / 4)
        local sw = make("TextButton", {Position = UDim2.fromOffset(272 + col * 40, 152 + rowI * 34), Size = UDim2.fromOffset(34, 28),
            BackgroundColor3 = Color3.fromRGB(c[1], c[2], c[3]), Text = "", AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 331}, panel)
        round(sw, 8); stroke(sw, C.muted, .6, 1)
        sw.Activated:Connect(function() h, s, v = Color3.fromRGB(c[1], c[2], c[3]):ToHSV(); apply(true) end)
    end
    local done = button(panel, "DONE", UDim2.new(1, -28, 0, 36), UDim2.fromOffset(14, 250), C.accent, 12)
    done.ZIndex = 332
    done.Activated:Connect(function() panel:Destroy() end)
    apply(false)
end

NX.espPresets = {
    {name = "Classic",       style = "Classic Box", healthBar = false, tracers = false, chams = false, headDot = false, showName = true, showHealth = true, showDistance = true},
    {name = "Boss Cheats",   style = "Corner Box",  healthBar = true,  tracers = true,  chams = false, headDot = false, showName = true, showHealth = false, showDistance = true},
    {name = "Universal Pro", style = "Neon Box",    healthBar = false, tracers = false, chams = false, headDot = false, showName = true, showHealth = false, showDistance = true},
    {name = "Chams",         style = "Outline",     healthBar = false, tracers = false, chams = true,  headDot = false, showName = true, showHealth = false, showDistance = false},
    {name = "Chams + Names", style = "Minimal",     healthBar = false, tracers = false, chams = true,  headDot = false, showName = true, showHealth = true, showDistance = true},
    {name = "Skeleton",      style = "Skeleton",    healthBar = true,  tracers = false, chams = false, headDot = false, showName = true, showHealth = false, showDistance = true},
    {name = "Tracers",       style = "Minimal",     healthBar = false, tracers = true,  chams = false, headDot = false, showName = true, showHealth = false, showDistance = true},
    {name = "3D Neon",       style = "3D Box",      healthBar = false, tracers = false, chams = false, headDot = false, showName = true, showHealth = false, showDistance = true},
    {name = "Head Dots",     style = "Minimal",     healthBar = false, tracers = false, chams = false, headDot = true,  showName = true, showHealth = false, showDistance = false},
    {name = "Glass",         style = "Glass Box",   healthBar = true,  tracers = false, chams = false, headDot = false, showName = true, showHealth = true, showDistance = true},
}

-- ESP CONTROL card (main UI): presets, palette, layers and live steppers for ESP Studio.
function NX.buildEspControls()
    local E = NX.espStudio
    if not E or NX.espControlsBuilt then return end
    NX.espControlsBuilt = true
    local holder = card(NX.movementS, "ESP CONTROL", "Presets • color palette • layers • live settings", 740, 20)
    local y = 44
    local power = button(holder, "", UDim2.new(1, -24, 0, 32), UDim2.fromOffset(12, y), C.accent, 12)
    local function paintPower() power.Text = E.enabled and "ESP: ON  (tap to turn off)" or "ESP: OFF  (tap to turn on)" end
    paintPower()
    power.Activated:Connect(function() NX.espSetEnabled(not E.enabled); paintPower() end)
    y += 40
    local function row(label, getText, step)
        make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(12, y), Size = UDim2.new(1, -170, 0, 30), Text = label,
            TextColor3 = C.text, Font = Enum.Font.GothamMedium, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left}, holder)
        local minus = button(holder, "-", UDim2.fromOffset(32, 28), UDim2.new(1, -170, 0, y + 1), C.panel, 14)
        local value = make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.new(1, -134, 0, y), Size = UDim2.fromOffset(92, 30),
            Text = getText(), TextColor3 = C.accent, Font = Enum.Font.GothamBold, TextSize = 10}, holder)
        local plus = button(holder, "+", UDim2.fromOffset(32, 28), UDim2.new(1, -42, 0, y + 1), C.panel, 14)
        minus.Activated:Connect(function() step(-1); value.Text = getText(); NX.espPersist() end)
        plus.Activated:Connect(function() step(1); value.Text = getText(); NX.espPersist() end)
        y += 34
    end
    local presetIndex = 1
    row("Preset", function() return NX.espPresets[presetIndex].name end, function(d)
        presetIndex = ((presetIndex - 1 + d) % #NX.espPresets) + 1
        for k, val in pairs(NX.espPresets[presetIndex]) do if k ~= "name" then E[k] = val end end
        NX.espRebuild()
    end)
    row("Style", function() return E.style end, function(d)
        local styles = NX.espStyles
        local i = table.find(styles, E.style) or 1
        E.style = styles[((i - 1 + d) % #styles) + 1]
        NX.espRebuild()
    end)
    -- color palette buttons
    local function colorButton(text, getColor, setColor, x)
        local b = button(holder, text, UDim2.new(.5, -18, 0, 34), UDim2.new(x, x == 0 and 12 or 6, 0, y), C.panel, 10)
        local sw = make("Frame", {AnchorPoint = Vector2.new(1, .5), Position = UDim2.new(1, -8, .5, 0), Size = UDim2.fromOffset(20, 20),
            BackgroundColor3 = getColor(), BorderSizePixel = 0}, b)
        round(sw, 6); stroke(sw, C.muted, .4, 1)
        b.Activated:Connect(function()
            NX.openColorPicker(text, getColor(), function(c)
                setColor(c); sw.BackgroundColor3 = c; NX.espPersist()
            end)
        end)
    end
    colorButton("MAIN COLOR", function() return E.color end, function(c)
        E.color = c; E.rainbow = false; E.gradient = false
        if E.style == "Rainbow" or E.style == "RGB" or E.style == "Distance" or E.style == "Health" or E.style == "Violet-Red" then E.style = "Classic Box"; NX.espRebuild() end
    end, 0)
    colorButton("SECOND COLOR", function() return E.secondary end, function(c) E.secondary = c end, .5)
    y += 42
    row("Max distance", function() return E.maxDist .. " studs" end, function(d) E.maxDist = math.clamp(E.maxDist + d * 100, 100, 3000) end)
    row("Text size", function() return tostring(E.textSize) end, function(d) E.textSize = math.clamp(E.textSize + d, 8, 18) end)
    row("Labels (nearest)", function() return tostring(E.maxLabels) end, function(d) E.maxLabels = math.clamp(E.maxLabels + d, 1, 30) end)
    row("Box scale", function() return string.format("%.1fx", E.scale) end, function(d) E.scale = math.clamp(math.floor((E.scale + d * .1) * 10 + .5) / 10, .5, 2) end)
    row("Line thickness", function() return tostring(E.thickness) end, function(d) E.thickness = math.clamp(E.thickness + d, 1, 6) end)
    row("Fill transparency", function() return string.format("%d%%", math.floor(E.alpha * 100 + .5)) end, function(d) E.alpha = math.clamp(math.floor((E.alpha + d * .1) * 10 + .5) / 10, 0, 1) end)
    local origins = {"Bottom", "Center", "Top"}
    row("Tracer starts at", function() return E.tracerOrigin end, function(d)
        local i = table.find(origins, E.tracerOrigin) or 1
        E.tracerOrigin = origins[((i - 1 + d) % #origins) + 1]
    end)
    local grid = make("Frame", {BackgroundTransparency = 1, Position = UDim2.fromOffset(12, y + 4), Size = UDim2.new(1, -24, 0, 6 * 40)}, holder)
    local gl = Instance.new("UIGridLayout")
    gl.CellSize = UDim2.new(.5, -4, 0, 34); gl.CellPadding = UDim2.fromOffset(8, 6)
    gl.SortOrder = Enum.SortOrder.LayoutOrder; gl.Parent = grid
    local toggles = {{"Name", "showName"}, {"Health text", "showHealth"}, {"Distance", "showDistance"}, {"Avatar", "showAvatar"},
        {"+ Tag", "showPlus"}, {"Compact text", "compact"}, {"Tracers", "tracers"}, {"Health bar", "healthBar"},
        {"Head dot", "headDot"}, {"Chams (fill)", "chams"}, {"Offscreen arrows", "arrows"}, {"Rainbow", "rainbow"}}
    for i, t in ipairs(toggles) do
        local b = button(grid, "", UDim2.new(), UDim2.new(), C.panel, 10)
        b.LayoutOrder = i
        local function paintToggle()
            b.Text = t[1] .. ": " .. (E[t[2]] and "ON" or "OFF")
            b.BackgroundColor3 = E[t[2]] and C.accent or C.panel
        end
        paintToggle()
        b.Activated:Connect(function() E[t[2]] = not E[t[2]]; paintToggle(); NX.espPersist() end)
    end
end
task.defer(function() pcall(NX.buildEspControls) end)

-- API KEYS panel (opened from the launcher): paste keys once, saved on this device.
function NX.buildKeyPanel(parent)
    local keyApi = ENV.__NEXUS_KEYAPI
    local old = parent:FindFirstChild("NexusKeyPanel")
    if old then old:Destroy() end
    local f = make("Frame", {Name = "NexusKeyPanel", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5),
        Size = UDim2.new(0, 460, 0, 330), BackgroundColor3 = Color3.fromRGB(14, 20, 35), BorderSizePixel = 0, ZIndex = 720}, parent)
    local sc = Instance.new("UISizeConstraint"); sc.MaxSize = Vector2.new(460, 330); sc.MinSize = Vector2.new(260, 300); sc.Parent = f
    local vp = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(800, 600)
    f.Size = UDim2.fromOffset(math.min(460, vp.X - 24), math.min(330, vp.Y - 16))
    round(f, 20); stroke(f, Color3.fromRGB(112, 105, 245), .28, 1.5)
    make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 12), Size = UDim2.new(1, -36, 0, 24),
        Text = "API KEYS", TextColor3 = Color3.fromRGB(240, 246, 255), Font = Enum.Font.GothamBold, TextSize = 16,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 721}, f)
    make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 36), Size = UDim2.new(1, -36, 0, 16),
        Text = "Paste a key and press SAVE. Stored on this device only.", TextColor3 = Color3.fromRGB(151, 171, 199),
        Font = Enum.Font.Gotham, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 721}, f)
    local slots = {{"rscripts", "RScripts key"}, {"rbx", "rblxscripts.net key"}, {"openverse", "Openverse access token"}}
    for i, slot in ipairs(slots) do
        local y = 62 + (i - 1) * 62
        make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.fromOffset(18, y), Size = UDim2.new(1, -36, 0, 16),
            Text = string.upper(slot[2]), TextColor3 = Color3.fromRGB(111, 211, 230), Font = Enum.Font.GothamBold, TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 721}, f)
        local box = make("TextBox", {Position = UDim2.fromOffset(18, y + 18), Size = UDim2.new(1, -112, 0, 30),
            BackgroundColor3 = Color3.fromRGB(27, 37, 57), Text = "", ClearTextOnFocus = false, TextWrapped = false,
            PlaceholderText = (type(keyApi) == "table" and keyApi.status(slot[1])) or "paste here",
            TextColor3 = Color3.fromRGB(240, 246, 255), PlaceholderColor3 = Color3.fromRGB(120, 140, 170),
            Font = Enum.Font.Code, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0, ZIndex = 721}, f)
        round(box, 8); pad(box, 8, 8, 0, 0)
        local save = make("TextButton", {Position = UDim2.new(1, -86, 0, y + 18), Size = UDim2.fromOffset(68, 30),
            BackgroundColor3 = Color3.fromRGB(111, 145, 255), Text = "SAVE", TextColor3 = Color3.fromRGB(10, 17, 29),
            Font = Enum.Font.GothamBold, TextSize = 11, BorderSizePixel = 0, AutoButtonColor = false, ZIndex = 721}, f)
        round(save, 8)
        save.Activated:Connect(function()
            if type(keyApi) ~= "table" then toast("Key storage unavailable", "error"); return end
            if box.Text:gsub("%s", "") == "" then toast("Paste the key first", "warn"); return end
            local ok, msg = keyApi.set(slot[1], box.Text)
            if ok then
                box.Text = ""
                box.PlaceholderText = keyApi.status(slot[1])
                toast(slot[2] .. ": " .. (msg or "saved"), msg and "warn" or "ok")
            else
                toast(slot[2] .. ": " .. tostring(msg), "error")
            end
        end)
    end
    local done = make("TextButton", {Position = UDim2.new(0, 18, 1, -52), Size = UDim2.new(1, -36, 0, 36),
        BackgroundColor3 = Color3.fromRGB(27, 37, 57), Text = "DONE", TextColor3 = Color3.fromRGB(240, 246, 255),
        Font = Enum.Font.GothamBold, TextSize = 12, BorderSizePixel = 0, AutoButtonColor = false, ZIndex = 721}, f)
    round(done, 10)
    done.Activated:Connect(function() f:Destroy() end)
end

------------------------------------------------------------------
-- STAGE 12 • NEXUS COMMAND CENTER (MAIN NEXUS WORKSPACE)
-- Quick navigation and UI actions; intentionally independent of Onyx Core.
------------------------------------------------------------------
do
    local commandOpen = false
    local commandPanel
    local commandConnections = {}
    local function commandTrack(c)
        commandConnections[#commandConnections+1]=c
        track(c)
        return c
    end
    local function commandRound(obj, radius)
        local c=Instance.new("UICorner"); c.CornerRadius=UDim.new(0,radius); c.Parent=obj
    end
    local function commandStroke(obj,color,transparency)
        local st=Instance.new("UIStroke"); st.Color=color; st.Transparency=transparency or .6; st.Thickness=1; st.Parent=obj
    end
    local function commandButton(parent,caption,callback,accent,icon)
        local b=make("TextButton",{Size=UDim2.new(1,0,0,36),BackgroundColor3=accent and C.accent or C.tile,
            BackgroundTransparency=accent and .08 or .12,BorderSizePixel=0,AutoButtonColor=false,
            Text=caption,TextColor3=C.text,Font=Enum.Font.GothamMedium,TextSize=11,
            TextXAlignment=Enum.TextXAlignment.Left,TextWrapped=false},parent)
        pad(b,42,8,0,0)
        if icon then pcall(NX.drawNavIcon,b,icon,C.text,UDim2.new(0,12,.5,-9),18) end
        commandRound(b,11); commandStroke(b,C.accent,.72)
        commandTrack(b.Activated:Connect(function()
            if not alive then return end
            commandOpen=false; commandPanel.Visible=false
            if callback then pcall(callback) end
        end))
        return b
    end
    commandPanel=make("Frame",{Name="NexusStage12CommandCenter",AnchorPoint=Vector2.new(.5,.5),
        Position=UDim2.fromScale(.5,.5),Size=UDim2.fromOffset(270,360),BackgroundColor3=C.panel,
        BackgroundTransparency=.04,BorderSizePixel=0,Visible=false,ZIndex=145},gui)
    local commandSizeConstraint=Instance.new("UISizeConstraint")
    commandSizeConstraint.MinSize=Vector2.new(160,180)
    commandSizeConstraint.MaxSize=Vector2.new(420,560)
    commandSizeConstraint.Parent=commandPanel
    commandRound(commandPanel,20); commandStroke(commandPanel,C.accent,.32)
    local header=make("TextLabel",{BackgroundTransparency=1,Position=UDim2.fromOffset(15,10),
        Size=UDim2.new(1,-30,0,25),Text="NEXUS COMMAND CENTER",TextColor3=C.text,
        Font=Enum.Font.GothamBold,TextSize=14,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=146},commandPanel)
    local sub=make("TextLabel",{BackgroundTransparency=1,Position=UDim2.fromOffset(15,35),
        Size=UDim2.new(1,-30,0,20),Text="Stage 12  •  quick actions & navigation",
        TextColor3=C.muted,Font=Enum.Font.Gotham,TextSize=9,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=146},commandPanel)
    local close=make("TextButton",{Position=UDim2.new(1,-34,0,10),Size=UDim2.fromOffset(24,24),
        BackgroundColor3=C.tile,BorderSizePixel=0,Text="×",TextColor3=C.text,
        Font=Enum.Font.GothamBold,TextSize=16,ZIndex=147},commandPanel)
    commandRound(close,8)
    commandTrack(close.Activated:Connect(function() commandOpen=false; commandPanel.Visible=false end))
    local list=make("ScrollingFrame",{Position=UDim2.fromOffset(14,62),Size=UDim2.new(1,-28,1,-76),
        BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.new(),
        AutomaticCanvasSize=Enum.AutomaticSize.Y,ZIndex=146},commandPanel)
    local layout=Instance.new("UIListLayout"); layout.Padding=UDim.new(0,7); layout.SortOrder=Enum.SortOrder.LayoutOrder; layout.Parent=list
    local commandViewportConnection
    local function commandFitViewport()
        if not alive or not commandPanel or not commandPanel.Parent then return end
        local camera=workspace.CurrentCamera
        local viewport=camera and camera.ViewportSize or Vector2.new(800,600)
        local width=math.max(160,math.min(420,viewport.X-16))
        local height=math.max(180,math.min(560,viewport.Y-16))
        commandPanel.Size=UDim2.fromOffset(width,height)
        commandPanel.Position=UDim2.fromScale(.5,.5)
    end
    local function commandBindCamera()
        if commandViewportConnection then
            pcall(function() commandViewportConnection:Disconnect() end)
            commandViewportConnection=nil
        end
        local camera=workspace.CurrentCamera
        if camera then
            commandViewportConnection=camera:GetPropertyChangedSignal("ViewportSize"):Connect(commandFitViewport)
        end
        commandFitViewport()
    end
    commandTrack(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(commandBindCamera))
    commandBindCamera()
    commandButton(list,"HOME",function() switch("Home") end,true,"CC_HOME")
    commandButton(list,"COMMANDS",function() switch("Commands") end,false,"CC_COMMANDS")
    commandButton(list,"SCRIPT SEARCH",function() switch("Scripts") end,false,"CC_SEARCH")
    commandButton(list,"MUSIC / OPENVERSE",function() switch("Music") end,false,"CC_MUSIC")
    commandButton(list,"PLUS / SOCIAL",function() switch("Plus / Social") end,false,"CC_SOCIAL")
    commandButton(list,"SETTINGS",function() switch("Settings") end,false,"CC_SETTINGS")
    commandButton(list,"SMART FIX / DIAGNOSTICS",function() switch("SMART FIX"); addLog("info","Stage 12 Command Center opened Smart Fix") end,false,"CC_FIX")
    commandButton(list,"SAVE CURRENT CONFIG",function() saveSoon(); addLog("info","Stage 12 quick-save requested"); toast("Settings save requested","ok") end,false,"CC_SAVE")
    commandButton(list,"TOGGLE COMPACT MODE",function() S.compact=not S.compact; saveSoon(); toast(S.compact and "Compact mode enabled" or "Compact mode disabled","ok") end,false,"CC_COMPACT")
    commandButton(list,"TOGGLE UI ANIMATIONS",function() S.animations=not S.animations; saveSoon(); toast(S.animations and "Animations enabled" or "Animations disabled","ok") end,false,"CC_ANIM")
    commandButton(list,"RESTORE MAIN WINDOW",function() if NX.docked then NX.setDocked(false) end; root.Visible=true; toast("Main window restored","ok") end,false,"CC_RESTORE")
    local function toggleCommandCenter()
        if not alive or not commandPanel or not commandPanel.Parent then return end
        commandOpen=not commandOpen
        commandPanel.Visible=commandOpen
        if commandOpen then
            commandPanel.Position=UDim2.fromScale(.5,.5)
            if S.animations and not S.lowEffects then
                commandPanel.BackgroundTransparency=.22
                tween(commandPanel,.16,{BackgroundTransparency=.04},Enum.EasingStyle.Quad)
            end
        end
    end
    commandTrack(UserInputService.InputBegan:Connect(function(input,processed)
        if processed or not alive then return end
        if input.KeyCode==Enum.KeyCode.K and (UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)) then
            toggleCommandCenter()
        elseif input.KeyCode==Enum.KeyCode.Escape and commandOpen then
            commandOpen=false; commandPanel.Visible=false
        end
    end))
    -- Expose a callable quick-access hook for integrations, without making Onyx own it.
    ENV.__NEXUS_STAGE12_COMMAND_CENTER=toggleCommandCenter
    local priorCleanup=ENV.__NEXUS_CLEANUP
    ENV.__NEXUS_CLEANUP=function()
        commandOpen=false
        if commandViewportConnection then
            pcall(function() commandViewportConnection:Disconnect() end)
            commandViewportConnection=nil
        end
        for _,c in ipairs(commandConnections) do pcall(function() c:Disconnect() end) end
        table.clear(commandConnections)
        if ENV.__NEXUS_STAGE12_COMMAND_CENTER==toggleCommandCenter then ENV.__NEXUS_STAGE12_COMMAND_CENTER=nil end
        if priorCleanup then pcall(priorCleanup) end
        pcall(function() commandPanel:Destroy() end)
    end
    addLog("info","Stage 12 NEXUS Command Center ready • Ctrl+K")
end

------------------------------------------------------------------
-- STAGE 14 • RESPONSIVE UI & STABILITY POLISH (MAIN NEXUS)
-- Adds a touch-friendly Command Center launcher and viewport-aware layout.
-- Existing navigation, notification pipeline and loading flow remain intact.
------------------------------------------------------------------
do
    local stage14Alive = true
    local stage14Connections = {}
    local function stage14Track(connection)
        stage14Connections[#stage14Connections+1] = connection
        track(connection)
        return connection
    end
    local stage15ViewportConnection
    local launcher = make("TextButton", {
        Name="NexusStage14TouchLauncher", AnchorPoint=Vector2.new(1,1),
        Position=UDim2.new(1,-16,1,-18), Size=UDim2.fromOffset(48,48),
        BackgroundColor3=C.panel, BackgroundTransparency=.08, BorderSizePixel=0,
        AutoButtonColor=false, Text="N", TextColor3=C.accent,
        Font=Enum.Font.GothamBlack, TextSize=20, Visible=true, ZIndex=180
    }, gui)
    local launcherCorner=Instance.new("UICorner"); launcherCorner.CornerRadius=UDim.new(1,0); launcherCorner.Parent=launcher
    local launcherStroke=Instance.new("UIStroke"); launcherStroke.Color=C.accent; launcherStroke.Transparency=.25; launcherStroke.Thickness=1.5; launcherStroke.Parent=launcher
    stage14Track(launcher.Activated:Connect(function()
        if not stage14Alive then return end
        local toggle=ENV.__NEXUS_STAGE12_COMMAND_CENTER
        if type(toggle)=="function" then pcall(toggle) else toast("Command Center unavailable","warn") end
    end))
    local function stage14Fit()
        if not stage14Alive or not launcher.Parent then return end
        local camera=workspace.CurrentCamera
        local viewport=camera and camera.ViewportSize or Vector2.new(800,600)
        local compact=viewport.X<600 or viewport.Y<480
        launcher.Size=compact and UDim2.fromOffset(42,42) or UDim2.fromOffset(48,48)
        launcher.Position=UDim2.new(1,compact and -10 or -16,1,compact and -10 or -18)
        launcher.TextSize=compact and 18 or 20
    end
    local function stage14BindCamera()
        if stage15ViewportConnection then
            pcall(function() stage15ViewportConnection:Disconnect() end)
            stage15ViewportConnection=nil
        end
        local camera=workspace.CurrentCamera
        if camera then
            stage15ViewportConnection=camera:GetPropertyChangedSignal("ViewportSize"):Connect(stage14Fit)
        end
        stage14Fit()
    end
    stage14BindCamera()
    stage14Track(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
        if stage14Alive then stage14BindCamera() end
    end))
    local previousCleanup=ENV.__NEXUS_CLEANUP
    ENV.__NEXUS_CLEANUP=function()
        stage14Alive=false
        if stage15ViewportConnection then
            pcall(function() stage15ViewportConnection:Disconnect() end)
            stage15ViewportConnection=nil
        end
        for _,connection in ipairs(stage14Connections) do pcall(function() connection:Disconnect() end) end
        table.clear(stage14Connections)
        pcall(function() launcher:Destroy() end)
        if type(previousCleanup)=="function" then pcall(previousCleanup) end
    end
    addLog("info","Stage 14 responsive polish ready • touch launcher & viewport sizing")
end


------------------------------------------------------------------
-- STAGE 15 • AUDIT / RELEASE MARKER
-- Stage 15 changes in this file:
--   * Command Center dimensions now follow the active camera viewport.
--   * Command Center is constrained to sensible minimum/maximum dimensions.
--   * Camera ViewportSize listeners are replaced when CurrentCamera changes.
--   * The Stage 14 launcher no longer accumulates stale camera listeners.
--   * Both new viewport listeners are disconnected during cleanup.
-- Existing Stage 14 systems and provider/API constants are retained.
------------------------------------------------------------------


------------------------------------------------------------------
-- STAGE 15 ESP PATCH • LIFECYCLE / PERFORMANCE
--   * Both ESP runtimes use idempotent enable/disable transitions.
--   * Player character add/remove events rebuild and clear records safely.
--   * Respawn records are validated against the current Character instance.
--   * Live text/color updates are throttled instead of running every frame.
--   * Arrow refresh is throttled and stale/filtered targets are hidden/removed.
--   * Stage ESP camera references follow CurrentCamera replacement.
--   * Part highlights are bounded; world traversal has a 2,500-instance budget.
--   * Camera and per-player connections are disconnected on leave/disable/cleanup.
------------------------------------------------------------------


-- STAGE 17 • SOURCE PATCH NOTES
-- Responsive dashboard initialization order corrected for narrow viewports.
-- Existing project picker now includes EN/RU language shortcuts.
-- Existing features and provider endpoints retained; exposed NEXUS API secrets cleared.
-- Runtime validation in a Roblox client has not been performed in this build environment.

-- Stage 17 shared owner hook: the next NEXUS/ONYX launch cleans this instance.
ENV[NX.STAGE17_SHARED_KEY]=function()
    local owned=ENV.__NEXUS_CLEANUP
    if type(owned)=="function" then pcall(owned) end
end
ENV.__NEXUS_ONYX_STAGE17_OWNER="NEXUS"
