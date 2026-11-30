    -- ================================================================
--  API-КЛЮЧИ — ВСТАВЛЯТЬ ТОЛЬКО ЗДЕСЬ
--  Ключ вставляется МЕЖДУ кавычками "" (сами кавычки не удалять).
--  Пустая строка "" = ключ не задан.
-- ================================================================
local RSCRIPTS_API_KEY       = "rsc_live_wFOuTc9oBmwFmvre7xcx-aC22BdGyjGG" -- RScripts: rscripts.net/dashboard/api
local RBX_SCRIPTS_API_KEY    = "rbx_live_lbMHApMTTVK6NY8ODX9cUrXaGfNOHPREKpxgHKyz" -- rblxscripts.net: страница для разработчиков
local OPENVERSE_ACCESS_TOKEN = "MfihyOKjDd7kuQC8v2X1EwYLfZVQyP" -- Openverse: Bearer-токен
-- Необязательные Roblox Audio Asset ID для кликов по темам (только разрешённые вами аудио).
local GOLDEN_CLICK_SOUND_ID  = "113397864512278"
local PHOENIX_CLICK_SOUND_ID = "18202483174"
local CARBON_CLICK_SOUND_ID  = "958120197"
local NEON_CLICK_SOUND_ID    = "100786921249491"
-- ScriptBlox и RobloxScripts.com ключей не требуют (публичные API, без авторизации).
-- ================================================================

--[[
    NEXUS X NOVA 5.0 • Unified Luau UI
    Two presentation modes over one shared data/settings model.

    Core systems:
      * NEXUS + NOVA navigation, remembered tabs and split-shutter transitions
      * Golden / Phoenix / Carbon themes and Creative Studio presets
      * Personal Library + Collections, favorites, tags, notes and version snapshots
      * Source viewer/editor and non-executing source inspector
      * ScriptBlox (search/trending/pagination), RobloxScripts.com (search/pagination), RScripts and rblxscripts.net adapters
      * Draggable edge Dock, responsive layout and UI-only visual controls
      * Bounded diagnostics, explicit loading actions and resource cleanup
      * Existing client HTTP/loadstring handoff retained; no injector or bypass added

    Persistence uses the environment's file functions when available.
    Remote code is never executed automatically; the user must press LOAD.
]]

local VERSION = "5.0"
local SETTINGS_FILE = "NEXUS_UI_settings.json"
local LOAD_TIMEOUT = 20 -- seconds
local MAX_LOG = 80
pcall(function() math.randomseed(os.time()) end)

------------------------------------------------------------------ services
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local Stats = game:GetService("Stats")

local player = Players.LocalPlayer
if not player then return end
local playerGui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 10)
if not playerGui then return end

-- single instance: clean the previous run
local okEnv, genv = pcall(function() return getgenv() end)
local ENV = (okEnv and type(genv) == "table") and genv or _G
if type(ENV.__NEXUS_CLEANUP) == "function" then pcall(ENV.__NEXUS_CLEANUP) end
local oldGui = playerGui:FindFirstChild("NEXUS_UI")
if oldGui then oldGui:Destroy() end

------------------------------------------------------------------ scripts DB
local SCRIPTS = {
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
table.sort(SCRIPTS, function(a, b) return a.name < b.name end)

------------------------------------------------------------------ settings
local S = {language = "EN", textureEnabled = true, textureStrength = 0.22, animations = true, compact = false, notifications = true, glow = true, lowEffects = false, accent = 1, theme = 1, nexusTheme = 1, favorites = {}, mode = "NEXUS", novaTheme = "Golden", collections = {}, customColor = "#8B5CF6", backgroundAsset = "", dockSide = "left", dockPreference = "left", dockOffset = 0.5, hiddenLibrary = {}, glowIntensity = 0.6,
    modePageNexus = "Home", modePageNova = "NOVA Creator", collectionHistory = {},
    themeHistory = {}, uiTransparency = 0, uiScale = 1, blur = 0, cornerRadius = 13,
    borderThickness = 1, animationSpeed = 1, font = "Gotham", reduceEffects = false,
    collectionSort = "Newest", collectionQuery = "", customThemes = {}, customGradient = {}, errorHistory = {}, deletedCollections = {}}
local canFS = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"

local function saveSettings()
    if not canFS then return end
    pcall(function() writefile(SETTINGS_FILE, HttpService:JSONEncode(S)) end)
end
local saveQueued = false
local function saveSoon()
    if saveQueued then return end
    saveQueued = true
    task.delay(1, function() saveQueued = false; saveSettings() end)
end
if canFS then
    pcall(function()
        if isfile(SETTINGS_FILE) then
            local data = HttpService:JSONDecode(readfile(SETTINGS_FILE))
            if type(data) == "table" then
                for _, k in ipairs({"animations", "compact", "notifications", "glow", "lowEffects"}) do
                    if type(data[k]) == "boolean" then S[k] = data[k] end
                end
                if type(data.accent) == "number" then S.accent = data.accent end
                if type(data.theme) == "number" then S.theme = data.theme end
                if type(data.nexusTheme) == "number" then S.nexusTheme = data.nexusTheme end
                if type(data.favorites) == "table" then S.favorites = data.favorites end
                if data.mode == "NEXUS" or data.mode == "NOVA" then S.mode = data.mode end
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
                if type(data.uiScale) == "number" then S.uiScale = math.clamp(data.uiScale, 0.75, 1.15) end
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
            end
        end
    end)
end

------------------------------------------------------------------ theme
local ACCENTS = {
    {"Violet", Color3.fromRGB(151, 106, 255)},
    {"Blue",   Color3.fromRGB(88, 166, 255)},
    {"Mint",   Color3.fromRGB(100, 224, 166)},
    {"Rose",   Color3.fromRGB(255, 105, 160)},
    {"Amber",  Color3.fromRGB(255, 184, 82)},
    {"Cyan",   Color3.fromRGB(80, 220, 235)},
}

-- Ten built-in palettes. Backgrounds use native Roblox gradients/assets only.
local THEMES = {
    {"Midnight", Color3.fromRGB(9, 15, 29), Color3.fromRGB(18, 29, 49), Color3.fromRGB(28, 43, 68), Color3.fromRGB(238, 245, 255), Color3.fromRGB(145, 164, 190), Color3.fromRGB(105, 170, 255)},
    {"Nebula",   Color3.fromRGB(17, 10, 31), Color3.fromRGB(31, 20, 52), Color3.fromRGB(48, 31, 72), Color3.fromRGB(247, 239, 255), Color3.fromRGB(183, 162, 207), Color3.fromRGB(181, 125, 255)},
    {"Emerald",  Color3.fromRGB(8, 24, 21), Color3.fromRGB(16, 39, 33), Color3.fromRGB(25, 55, 46), Color3.fromRGB(231, 250, 241), Color3.fromRGB(143, 185, 164), Color3.fromRGB(75, 211, 151)},
    {"Crimson",  Color3.fromRGB(25, 10, 17), Color3.fromRGB(43, 17, 29), Color3.fromRGB(63, 26, 40), Color3.fromRGB(255, 239, 243), Color3.fromRGB(198, 151, 163), Color3.fromRGB(255, 91, 126)},
    {"Arctic",   Color3.fromRGB(8, 22, 30), Color3.fromRGB(15, 39, 51), Color3.fromRGB(24, 57, 72), Color3.fromRGB(232, 250, 255), Color3.fromRGB(145, 187, 200), Color3.fromRGB(73, 211, 235)},
    {"Golden",   Color3.fromRGB(27, 20, 9), Color3.fromRGB(45, 33, 15), Color3.fromRGB(65, 48, 22), Color3.fromRGB(255, 247, 225), Color3.fromRGB(194, 172, 129), Color3.fromRGB(255, 190, 75)},
    {"Sakura",   Color3.fromRGB(28, 14, 28), Color3.fromRGB(48, 24, 47), Color3.fromRGB(67, 34, 65), Color3.fromRGB(255, 240, 252), Color3.fromRGB(199, 157, 190), Color3.fromRGB(244, 139, 207)},
    {"Carbon",   Color3.fromRGB(13, 14, 17), Color3.fromRGB(26, 28, 33), Color3.fromRGB(39, 42, 49), Color3.fromRGB(242, 244, 247), Color3.fromRGB(157, 163, 174), Color3.fromRGB(176, 185, 199)},
    {"Sunset",   Color3.fromRGB(29, 16, 12), Color3.fromRGB(49, 26, 19), Color3.fromRGB(70, 37, 26), Color3.fromRGB(255, 242, 230), Color3.fromRGB(205, 164, 142), Color3.fromRGB(255, 139, 83)},
    {"Toxic",    Color3.fromRGB(13, 20, 10), Color3.fromRGB(24, 35, 18), Color3.fromRGB(36, 51, 25), Color3.fromRGB(242, 255, 225), Color3.fromRGB(165, 190, 140), Color3.fromRGB(167, 235, 65)},
    {"NOVA Golden", Color3.fromRGB(24, 18, 9), Color3.fromRGB(42, 32, 16), Color3.fromRGB(63, 47, 22), Color3.fromRGB(255, 244, 215), Color3.fromRGB(195, 171, 126), Color3.fromRGB(245, 190, 55)},
    {"NOVA Phoenix", Color3.fromRGB(27, 11, 12), Color3.fromRGB(49, 19, 20), Color3.fromRGB(73, 27, 25), Color3.fromRGB(255, 239, 226), Color3.fromRGB(211, 157, 139), Color3.fromRGB(255, 104, 55)},
    {"NOVA Carbon", Color3.fromRGB(12, 13, 16), Color3.fromRGB(27, 29, 34), Color3.fromRGB(43, 46, 53), Color3.fromRGB(244, 245, 247), Color3.fromRGB(161, 166, 176), Color3.fromRGB(195, 202, 214)},
    {"Abyss", Color3.fromRGB(5, 15, 28), Color3.fromRGB(10, 29, 48), Color3.fromRGB(18, 48, 70), Color3.fromRGB(228, 246, 255), Color3.fromRGB(133, 177, 201), Color3.fromRGB(55, 190, 225)},
    {"Amethyst", Color3.fromRGB(20, 10, 32), Color3.fromRGB(37, 19, 57), Color3.fromRGB(57, 30, 82), Color3.fromRGB(247, 235, 255), Color3.fromRGB(183, 155, 205), Color3.fromRGB(190, 120, 255)},
    {"Jade", Color3.fromRGB(8, 25, 19), Color3.fromRGB(16, 43, 31), Color3.fromRGB(25, 61, 43), Color3.fromRGB(232, 255, 241), Color3.fromRGB(147, 190, 164), Color3.fromRGB(91, 220, 145)},
    {"Inferno", Color3.fromRGB(29, 10, 6), Color3.fromRGB(51, 19, 10), Color3.fromRGB(76, 29, 14), Color3.fromRGB(255, 241, 225), Color3.fromRGB(207, 155, 128), Color3.fromRGB(255, 112, 52)},
    {"Glacier", Color3.fromRGB(9, 22, 36), Color3.fromRGB(16, 40, 61), Color3.fromRGB(25, 60, 83), Color3.fromRGB(235, 250, 255), Color3.fromRGB(157, 190, 207), Color3.fromRGB(105, 205, 255)},
    {"Aurora", Color3.fromRGB(8, 19, 28), Color3.fromRGB(17, 35, 48), Color3.fromRGB(29, 54, 68), Color3.fromRGB(234, 255, 250), Color3.fromRGB(151, 190, 183), Color3.fromRGB(88, 232, 196)},
    {"Obsidian", Color3.fromRGB(10, 10, 14), Color3.fromRGB(22, 22, 29), Color3.fromRGB(35, 36, 46), Color3.fromRGB(245, 245, 250), Color3.fromRGB(160, 162, 178), Color3.fromRGB(135, 145, 190)},
    {"Coral", Color3.fromRGB(29, 13, 17), Color3.fromRGB(49, 23, 29), Color3.fromRGB(72, 35, 42), Color3.fromRGB(255, 241, 239), Color3.fromRGB(204, 160, 157), Color3.fromRGB(255, 130, 130)},
}
S.accent = math.clamp(math.floor(S.accent), 1, #ACCENTS)

local C = {
    bg = Color3.fromRGB(12, 14, 22), panel = Color3.fromRGB(22, 25, 36), tile = Color3.fromRGB(30, 34, 48),
    text = Color3.fromRGB(240, 240, 248), muted = Color3.fromRGB(156, 161, 180),
    green = Color3.fromRGB(100, 224, 166), warn = Color3.fromRGB(255, 196, 90), error = Color3.fromRGB(235, 90, 100),
    accent = ACCENTS[S.accent][2],
}

S.theme = math.clamp(math.floor(tonumber(S.theme) or 1), 1, #THEMES)

local gui
local baseColor = setmetatable({}, {__mode = "k"})
local accentFns = {}
local function onAccent(fn) accentFns[#accentFns + 1] = fn; pcall(fn) end
local function bindAccent(obj, prop) onAccent(function() obj[prop] = C.accent end) end
local function setCustomAccent(color)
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
    for _,fn in ipairs(accentFns) do pcall(fn) end
end

local function setAccent(i)
    S.accent = i
    setCustomAccent(ACCENTS[i][2])
    saveSoon()
end

local themeRefresh
local refreshTexture
local function setTheme(i)
    i = math.clamp(math.floor(tonumber(i) or 1), 1, #THEMES)
    local old = {bg = C.bg, panel = C.panel, tile = C.tile, text = C.text, muted = C.muted, accent = C.accent}
    local t = THEMES[i]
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
    for _, fn in ipairs(accentFns) do pcall(fn) end
    if themeRefresh then pcall(themeRefresh) end
    if refreshTexture then pcall(refreshTexture) end
    saveSoon()
end

------------------------------------------------------------------ lifecycle
local alive = true
local activeClickSound
local conns = {}
local stopNovaFxForMode
local function track(c) conns[#conns + 1] = c; return c end
local function cleanup()
    if not alive then return end
    alive = false
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    table.clear(conns)
    if activeClickSound then pcall(function() activeClickSound:Stop(); activeClickSound:Destroy() end); activeClickSound=nil end
    if stopNovaFxForMode then pcall(stopNovaFxForMode) end
    pcall(function()
        local Lighting = game:GetService("Lighting")
        local blur = Lighting:FindFirstChild("NEXUS_NOVA_UIBlur")
        if blur then blur:Destroy() end
    end)
    if gui then pcall(function() gui:Destroy() end) end
    if ENV.__NEXUS_CLEANUP == cleanup then ENV.__NEXUS_CLEANUP = nil end
end

------------------------------------------------------------------ helpers
local function make(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
        -- Keep text inside its own bounds on narrow phone/tablet layouts.
        if props.TextWrapped == nil then o.TextWrapped = true end
        local maxText = tonumber(props.TextSize) or 14
        local constraint = Instance.new("UITextSizeConstraint")
        constraint.MinTextSize = math.max(8, math.min(10, maxText))
        constraint.MaxTextSize = math.max(constraint.MinTextSize, maxText)
        constraint.Parent = o
        if not o:IsA("TextBox") then o.TextScaled = true end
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
        return TweenService:Create(o, TweenInfo.new(t / math.max(0.5, tonumber(S.animationSpeed) or 1), style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
    end)
    if ok and tw then tw:Play(); return tw end
end

local orderN = 0
local function nextOrder() orderN += 1; return orderN end

------------------------------------------------------------------ gui root
gui = make("ScreenGui", {Name = "NEXUS_UI", ResetOnSpawn = false, IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 50}, playerGui)
ENV.__NEXUS_CLEANUP = cleanup
gui.AncestryChanged:Connect(function() if not gui.Parent then cleanup() end end)

------------------------------------------------------------------ buttons
local function paint(b, color)
    baseColor[b] = color
    tween(b, .15, {BackgroundColor3 = color})
end
local function button(parent, text, size, pos, color, textSize)
    local b = make("TextButton", {Size = size, Position = pos or UDim2.new(), BackgroundColor3 = color or C.tile,
        Text = text, TextColor3 = C.text, Font = Enum.Font.GothamMedium, TextSize = textSize or 13,
        TextWrapped = true, TextScaled = true, BorderSizePixel = 0, AutoButtonColor = false}, parent)
    round(b, 10)
    baseColor[b] = color or C.tile
    b.MouseEnter:Connect(function() tween(b, .12, {BackgroundColor3 = baseColor[b]:Lerp(Color3.new(1, 1, 1), .1)}) end)
    b.MouseLeave:Connect(function() tween(b, .15, {BackgroundColor3 = baseColor[b]}) end)
    b.MouseButton1Down:Connect(function() tween(b, .08, {BackgroundColor3 = baseColor[b]:Lerp(Color3.new(0, 0, 0), .2)}) end)
    b.MouseButton1Up:Connect(function() tween(b, .12, {BackgroundColor3 = baseColor[b]}) end)
    return b
end

------------------------------------------------------------------ toasts
local toastHolder = make("Frame", {Name = "Toasts", BackgroundTransparency = 1, AnchorPoint = Vector2.new(.5, 0),
    Position = UDim2.new(.5, 0, 0, 14), Size = UDim2.new(0, 320, 0, 180), ZIndex = 50}, gui)
do
    local l = list(toastHolder, 6)
    l.HorizontalAlignment = Enum.HorizontalAlignment.Center
end

local function toast(text, kind)
    if not S.notifications or not alive then return end
    local col = kind == "error" and C.error or kind == "ok" and C.green or kind == "warn" and C.warn or C.accent
    local kids = {}
    for _, c in ipairs(toastHolder:GetChildren()) do if c:IsA("CanvasGroup") then kids[#kids + 1] = c end end
    if #kids >= 3 then kids[1]:Destroy() end
    local f = make("CanvasGroup", {Size = UDim2.new(0, 300, 0, 38), BackgroundColor3 = C.panel, BorderSizePixel = 0,
        GroupTransparency = 1, LayoutOrder = nextOrder()}, toastHolder)
    round(f, 10); stroke(f, col, .5, 1)
    make("Frame", {Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = col, BorderSizePixel = 0}, f)
    make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.new(0, 14, 0, 2), Size = UDim2.new(1, -22, 1, -4),
        Text = tostring(text), TextColor3 = C.text, Font = Enum.Font.GothamMedium, TextSize = 12,
        TextWrapped = true, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center}, f)
    tween(f, .25, {GroupTransparency = 0})
    task.delay(2.8, function()
        if f.Parent then
            tween(f, .25, {GroupTransparency = 1})
            task.delay(.3, function() f:Destroy() end)
        end
    end)
end

------------------------------------------------------------------ log
local logScroll
local logItems = {}
local logCount = 0
local function addLog(kind, msg)
    if not logScroll or not alive then return end
    local col = kind == "error" and C.error or kind == "ok" and C.green or kind == "warn" and C.warn or C.muted
    logCount += 1
    local l = make("TextLabel", {BackgroundColor3 = C.tile, BackgroundTransparency = .25, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = logCount,
        Text = string.format("[%s] %s", os.date("%H:%M:%S"), tostring(msg)), TextColor3 = col,
        Font = Enum.Font.Code, TextSize = 12, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left}, logScroll)
    round(l, 8); pad(l, 8, 8, 5, 5)
    logItems[#logItems + 1] = l
    if #logItems > MAX_LOG then table.remove(logItems, 1):Destroy() end
end

------------------------------------------------------------------ window
local root = make("Frame", {Name = "Window", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5),
    Size = UDim2.fromScale(.94, .88), BackgroundTransparency = 1}, gui)
do
    local c = Instance.new("UISizeConstraint"); c.MaxSize = Vector2.new(860, 640); c.MinSize = Vector2.new(280, 260); c.Parent = root
end
local winScale = Instance.new("UIScale"); winScale.Parent = root

make("ImageLabel", {BackgroundTransparency = 1, AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5),
    Size = UDim2.new(1, 50, 1, 50), Image = "rbxassetid://6014261993", ImageColor3 = Color3.new(0, 0, 0),
    ImageTransparency = .45, ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(49, 49, 450, 450), ZIndex = 0}, root)

local main = make("Frame", {Name = "Main", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.bg, BorderSizePixel = 0, ZIndex = 1}, root)
round(main, 18)
local mainStroke = accentStroke(main, .7, 1)
local mainGradient = Instance.new("UIGradient")
mainGradient.Rotation = 28
mainGradient.Color = ColorSequence.new(C.panel, C.bg)
mainGradient.Parent = main
onAccent(function()
    if mainGradient then mainGradient.Color = ColorSequence.new(C.panel, C.bg) end
end)

local glowTween
local function applyGlow()
    if glowTween then glowTween:Cancel(); glowTween = nil end
    if S.glow and not S.lowEffects then
        local intensity=math.clamp(tonumber(S.glowIntensity) or .6,0,1)
        mainStroke.Thickness = 1 + intensity*1.5
        mainStroke.Transparency = 1 - intensity*.4
        glowTween = TweenService:Create(mainStroke, TweenInfo.new(1.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {Transparency = 1 - intensity*.85})
        glowTween:Play()
    else
        mainStroke.Thickness = 1; mainStroke.Transparency = .75
    end
end

-- header
local header = make("Frame", {Name = "Header", Size = UDim2.new(1, 0, 0, 58), BackgroundColor3 = C.panel, BorderSizePixel = 0, ClipsDescendants = true}, main)
round(header, 18)
make("Frame", {Position = UDim2.new(0, 0, 1, -18), Size = UDim2.new(1, 0, 0, 18), BackgroundColor3 = C.panel, BorderSizePixel = 0}, header)
do
    local line = make("Frame", {Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = C.accent, BorderSizePixel = 0}, header)
    bindAccent(line, "BackgroundColor3")
    local g = Instance.new("UIGradient")
    g.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1)})
    g.Parent = line
end
local brand = make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.new(0, 12, 0, 0), Size = UDim2.new(0, 132, 1, 0),
    Text = "NEXUS X NOVA", TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left}, header)
local versionLabel = make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.new(0, 12, 1, -13), Size = UDim2.new(0, 112, 0, 10),
    Text = "TABLET  v" .. VERSION, TextColor3 = C.accent, Font = Enum.Font.GothamBold, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Left}, header)
bindAccent(versionLabel, "TextColor3")
local modeBtn = button(header, "Nexus", UDim2.new(0, 54, 0, 30), UDim2.new(1, -264, .5, -15), C.tile, 10)
local modeNovaBtn = button(header, "Nova", UDim2.new(0, 54, 0, 30), UDim2.new(1, -206, .5, -15), C.tile, 10)
local dockBtn = button(header, "DOCK", UDim2.new(0, 48, 0, 30), UDim2.new(1, -148, .5, -15), C.tile, 9)
local minBtn = button(header, "-", UDim2.new(0, 34, 0, 34), UDim2.new(1, -90, .5, -17), C.tile, 16)
local closeBtn = button(header, "X", UDim2.new(0, 34, 0, 34), UDim2.new(1, -50, .5, -17), C.tile, 14)

-- body
local body = make("Frame", {BackgroundTransparency = 1, Position = UDim2.new(0, 12, 0, 70), Size = UDim2.new(1, -24, 1, -82), ClipsDescendants = true}, main)
local sidebar = make("Frame", {BackgroundColor3 = C.panel, Size = UDim2.new(0, 104, 1, 0), BorderSizePixel = 0}, body)
round(sidebar, 14); list(sidebar, 6); pad(sidebar, 8, 8, 8, 8)
local pagesFrame = make("Frame", {BackgroundTransparency = 1, Position = UDim2.new(0, 116, 0, 0), Size = UDim2.new(1, -116, 1, 0)}, body)

------------------------------------------------------------------ pages / tabs
local pages, tabs, current = {}, {}, nil

local function page(name)
    local g = make("CanvasGroup", {Name = name, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false}, pagesFrame)
    local sf = make("ScrollingFrame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ScrollBarImageColor3 = C.accent, CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y}, g)
    bindAccent(sf, "ScrollBarImageColor3")
    list(sf, 10); pad(sf, 0, 6, 0, 8)
    pages[name] = g
    return sf
end

local function refreshTabs()
    for name, t in pairs(tabs) do
        local sel = (name == current)
        paint(t.btn, sel and C.accent:Lerp(C.panel, .65) or C.panel)
        t.btn.TextColor3 = sel and C.text or C.muted
        t.bar.Visible = sel
        t.bar.BackgroundColor3 = C.accent
    end
end

local switchToken = 0
local function switch(name)
    if not pages[name] or current == name then return end
    switchToken += 1
    local myToken = switchToken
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
                if alive and switchToken == myToken and old ~= p then old.Visible = false end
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
    refreshTabs()
    -- Trends refresh only on explicit source selection/search; avoids duplicate HTTP calls.
end

local function tab(name, icon)
    local b = button(sidebar, name, UDim2.new(1, 0, 0, 42), nil, C.panel, 12)
    b.TextXAlignment = Enum.TextXAlignment.Left
    b.LayoutOrder = nextOrder()
    pad(b, 12, 0, 0, 0)
    local bar = make("Frame", {Position = UDim2.new(0, -12, .5, -9), Size = UDim2.new(0, 3, 0, 18), BackgroundColor3 = C.accent, BorderSizePixel = 0, Visible = false}, b)
    round(bar, 2)
    tabs[name] = {btn = b, bar = bar}
    b.Activated:Connect(function() switch(name) end)
end

------------------------------------------------------------------ cards
local cards = {}
local function forgetCard(frame)
    for i = #cards, 1, -1 do
        if cards[i].f == frame then table.remove(cards, i) end
    end
end

local function card(parent, title, subtitle, h, rightPad)
    h = h or 80; rightPad = rightPad or 13
    local f = make("Frame", {Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = C.tile, BorderSizePixel = 0, LayoutOrder = nextOrder()}, parent)
    round(f, 13); accentStroke(f, .78, 1)
    local t = make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.new(0, 13, 0, 8), Size = UDim2.new(1, -(13 + rightPad), 0, 22),
        Text = title, TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd}, f)
    local s = make("TextLabel", {BackgroundTransparency = 1, Position = UDim2.new(0, 13, 0, 32), Size = UDim2.new(1, -(13 + rightPad), 0, 14),
        Text = subtitle or "", TextColor3 = C.muted, Font = Enum.Font.Gotham, TextSize = 11, TextWrapped = false,
        TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd}, f)
    cards[#cards + 1] = {f = f, h = h}
    return f, t, s
end

local function applyCompact()
    for _, c in ipairs(cards) do
        if c.f.Parent then
            tween(c.f, .2, {Size = UDim2.new(1, 0, 0, S.compact and math.max(54, c.h - 16) or c.h)})
        end
    end
end

------------------------------------------------------------------ NEXUS SMART FIX state (add-on)
local smartFixHistory = {}
if type(S.errorHistory)=="table" then
    for i=1,math.min(12,#S.errorHistory) do
        if type(S.errorHistory[i])=="table" then smartFixHistory[#smartFixHistory+1]=S.errorHistory[i] end
    end
end
local smartFixLast = smartFixHistory[1]
local smartFixStatusLabel, smartFixDetailsLabel, smartFixHistoryLabel
local smartFixRefresh
local searchRScripts
local loadTrending
local themeCard, themeHolder, themeGrid

local function smartFixExplain(message, kind)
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

local function smartFixRecord(name, message, kind)
    local item = {
        name = tostring(name or "Unknown script"),
        message = short(message or "Unknown error", 180),
        kind = kind or "unknown",
        explanation = smartFixExplain(message, kind),
        time = os.date("%H:%M:%S")
    }
    smartFixLast = item
    table.insert(smartFixHistory, 1, item)
    while #smartFixHistory > 12 do table.remove(smartFixHistory) end
    S.errorHistory = S.errorHistory or {}
    table.insert(S.errorHistory, 1, item)
    while #S.errorHistory > 30 do table.remove(S.errorHistory) end
    saveSoon()
    if smartFixRefresh then pcall(smartFixRefresh) end
end

local function smartFixCopy()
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
local function httpGet(url)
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
local function urlEncode(value)
    return (tostring(value or ""):gsub("([^%w%-_%.~])", function(ch)
        return string.format("%%%02X", string.byte(ch))
    end))
end

local function openverseGet(url)
    local token = trim(OPENVERSE_ACCESS_TOKEN or "")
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
    return httpGet(url)
end

local function validateBody(body)
    if type(body) ~= "string" or #trim(body) < 10 then return false, "empty script" end
    if #body > 2 * 1024 * 1024 then return false, "source exceeds the 2 MB safety limit" end
    local head = string.lower(string.sub(body, 1, 200))
    if head:find("<!doctype html", 1, true) or head:find("<html", 1, true) then return false, "link returned an HTML page" end
    if head:match("^%s*404") then return false, "404 not found" end
    return true
end

-- setState(state, msg): "LOADING" | "LOADED" | "ERROR"
local function runScript(entry, setState)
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
    local function fail(msg)
        if done then return end
        done = true
        if not alive then return end
        msg = short(msg)
        local lowerMsg = string.lower(tostring(msg))
        local failureKind = (lowerMsg:find("compile", 1, true) and "compile")
            or ((lowerMsg:find("runtime", 1, true) or lowerMsg:find("stack traceback", 1, true)) and "runtime")
            or "download"
        smartFixRecord(name, msg, failureKind)
        addLog("error", name .. ": " .. msg)
        toast(name .. ": " .. msg, "error")
        warn("[NEXUS] " .. name .. ": " .. msg)
        setState("ERROR", msg)
    end

    setState("LOADING")
    addLog("info", "Loading " .. name .. " ...")
    task.delay(LOAD_TIMEOUT, function() if alive and not done then fail("timed out") end end)

    task.spawn(function()
        local ok, body = httpGet(entry.url)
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
                addLog("warn", name .. ": temporary network issue; retrying once")
                toast("Network issue • retrying once", "warn")
                task.wait(1)
                if done or not alive then done=true; return end
                ok, body = httpGet(entry.url)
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
        local vOk, vErr = validateBody(body)
        if not vOk then return fail(vErr) end
        local cOk, fn, cErr = pcall(loadstring, body)
        if not cOk then return fail("compile: " .. tostring(fn)) end
        if type(fn) ~= "function" then return fail("compile: " .. tostring(cErr)) end

        done = true
        local syncDone, runErr = false, nil
        task.spawn(function()
            if not alive then return end
            local rOk, err = xpcall(fn, function(e) return debug.traceback(tostring(e), 2) end)
            if not rOk then
                runErr = err
                if syncDone and alive then -- error after the script yielded
                    smartFixRecord(name, "runtime error: " .. short(err), "runtime")
                    setState("ERROR", "runtime error: " .. short(err))
                    addLog("error", name .. ": runtime error: " .. short(err))
                    toast(name .. ": runtime error", "error")
                    warn("[NEXUS] " .. name .. " runtime error:\n" .. tostring(err))
                end
            end
        end)
        syncDone = true
        if runErr then
            smartFixRecord(name, short(runErr), "runtime")
            addLog("error", name .. ": " .. short(runErr))
            toast(name .. ": " .. short(runErr, 45), "error")
            warn("[NEXUS] " .. name .. " error:\n" .. tostring(runErr))
            setState("ERROR", short(runErr))
        else
            addLog("info", name .. " execution started")
            toast(name .. " execution started", "ok")
            setState("LOADED")
        end
    end)
end

local function sourceName(url)
    local h = string.lower(url:match("^https?://([^/]+)") or "")
    if h:find("github", 1, true) then return "GitHub"
    elseif h:find("pastefy", 1, true) then return "Pastefy"
    elseif h:find("scriptblox", 1, true) then return "ScriptBlox" elseif h:find("rscripts", 1, true) then return "RScripts" end
    return h ~= "" and h or "Link"
end

------------------------------------------------------------------ HOME page
local homeS = page("Home")
local libS = page("Library")
local trendS = page("Trends")
local perfS = page("Performance")
local setS = page("Settings")
local smartFixS = page("SMART FIX")
local novaStudioS = page("NOVA Creator")
local collectionsS = page("Collections")
local visualsS = page("Visuals")
local walkFxS = page("Walk FX")
local worldFxS = page("World FX")
local emotesS = page("Nova Emotes")
local rbxS = page("RBX Scripts")
local novaToolsS = page("NOVA Tools")
local stashS = page("Stash")
local consoleS = page("Console")
logScroll = page("Log")

local N = 30
local hist, bars = {}, {}
for i = 1, N do hist[i] = 0 end
local fpsV, pingV, timeV, playersV

do
    local f = card(homeS, "Welcome, " .. player.DisplayName, "NEXUS + NOVA • community search • personal collections • v" .. VERSION, 84)
    f.BackgroundColor3 = Color3.new(1, 1, 1)
    local g = Instance.new("UIGradient"); g.Rotation = 20; g.Parent = f
    onAccent(function() g.Color = ColorSequence.new(C.accent:Lerp(C.tile, .55), C.tile) end)

    local grid = make("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = nextOrder()}, homeS)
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
    fpsV = tile("FPS", C.green, 1)
    pingV = tile("PING", C.warn, 2)
    timeV = tile("LOCAL TIME", C.accent, 3); bindAccent(timeV, "TextColor3")
    playersV = tile("PLAYERS", C.text, 4)

    local perf = card(homeS, "FPS history", "", 96)
    local chart = make("Frame", {BackgroundTransparency = 1, Position = UDim2.new(0, 13, 0, 34), Size = UDim2.new(1, -26, 1, -44)}, perf)
    for i = 1, N do
        bars[i] = make("Frame", {AnchorPoint = Vector2.new(0, 1), Position = UDim2.new((i - 1) / N, 0, 1, 0),
            Size = UDim2.new(1 / N, -2, .04, 0), BackgroundColor3 = C.muted, BorderSizePixel = 0}, chart)
        round(bars[i], 2)
    end

    local function yn(v)
        local col = v and C.green or C.error
        return '<font color="#' .. col:ToHex() .. '">' .. (v and "OK" or "NO") .. "</font>"
    end
    local okHG, hg = pcall(function() return game.HttpGet end)
    local hasReq = false
    pcall(function() hasReq = (request or http_request or (syn and syn.request)) ~= nil end)
    local _, _, envS = card(homeS, "Environment", "", 70)
    envS.RichText = true
    envS.Text = "loadstring " .. yn(type(loadstring) == "function") .. "   •   HTTP " .. yn((okHG and hg ~= nil) or hasReq)
        .. "   •   Save " .. yn(canFS)
end


-- STAGE 6: Home identity/status panel and project feedback credits.
do
    local profile = card(homeS, "PLAYER PROFILE", "Your live Roblox identity", 112)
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

    local statusCard = card(homeS, "LIVE STATUS", "Client and server information • updates automatically", 126)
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
        pcall(function() pingText = tostring(math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())) .. " ms" end)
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

    local feedback = card(homeS, "PROJECT FEEDBACK & CREDITS",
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

local function updateStats(fps)
    fpsV.Text = fps .. " FPS"
    fpsV.TextColor3 = fps >= 50 and C.green or (fps >= 30 and C.warn or C.error)
    local ping = "--"
    pcall(function() ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue()) .. " ms" end)
    pingV.Text = ping
    timeV.Text = os.date("%H:%M:%S")
    playersV.Text = #Players:GetPlayers() .. " / " .. Players.MaxPlayers
    table.remove(hist, 1); table.insert(hist, fps)
    for i = 1, N do
        local v = hist[i]
        bars[i].Size = UDim2.new(1 / N, -2, math.clamp(v / 120, .04, 1), 0)
        bars[i].BackgroundColor3 = v >= 50 and C.green or (v >= 30 and C.warn or (v > 0 and C.error or C.muted))
    end
end

do
    local frames, acc = 0, 0
    track(RunService.Heartbeat:Connect(function(dt)
        frames += 1; acc += dt
        if acc >= 1 then
            local fps = math.floor(frames / acc + .5)
            frames = 0; acc = 0
            pcall(updateStats, fps)
        end
    end))
end

------------------------------------------------------------------ LIBRARY page
local filterMode = "All"
local refreshLibrary
local refreshTrends
local entries = {}
local customLibraryRows = {}
local librarySearchQuery = ""

local trendsIntro = card(trendS, "Trends & Search", "Search ScriptBlox, RobloxScripts.com or RScripts, or request live Trending results. Requests run only after user action.", 66)
trendsIntro.LayoutOrder = 1
local searchRow = make("Frame", {LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1}, trendS)
local search = make("TextBox", {Size = UDim2.new(1, -92, 1, 0), BackgroundColor3 = C.panel, PlaceholderText = "Search trending scripts…",
    PlaceholderColor3 = C.muted, Text = "", TextColor3 = C.text, Font = Enum.Font.Gotham, TextSize = 14, ClearTextOnFocus = false,
    TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0}, searchRow)
round(search, 11); pad(search, 12, 12, 0, 0)
local searchButton = button(searchRow, "SEARCH", UDim2.new(0, 84, 1, 0), UDim2.new(1, -84, 0, 0), C.accent, 11)
onAccent(function() paint(searchButton, C.accent) end)
do
    local st = stroke(search, C.muted, .8, 1)
    search.Focused:Connect(function() tween(st, .15, {Color = C.accent, Transparency = .2}) end)
    search.FocusLost:Connect(function() tween(st, .15, {Color = C.muted, Transparency = .8}) end)
end
local searchStatus = make("TextLabel", {LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1,
    Text = "Choose a source • Search runs when you press a source button", TextColor3 = C.muted,
    Font = Enum.Font.Gotham, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left}, trendS)

local sourceRow = make("Frame", {LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1}, trendS)
list(sourceRow, 8, Enum.FillDirection.Horizontal)
local scriptBloxButton = button(sourceRow, "SCRIPTBLOX", UDim2.new(0, 118, 0, 32), nil, C.accent, 11)
local rscriptsButton = button(sourceRow, "RSCRIPTS", UDim2.new(0, 108, 0, 32), nil, C.panel, 11)
local trendingButton = button(sourceRow, "TRENDING", UDim2.new(0, 104, 0, 32), nil, C.panel, 11)
-- Extra search sources (ScriptBlox trending + RobloxScripts.com) and pager. State lives in MP to keep top-level locals low.
local MP = {pg = {ScriptBlox = {page = 1, total = 1, query = ""}, RBX = {page = 1, total = 1, query = ""}}}
MP.row2 = make("Frame", {LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1}, trendS)
list(MP.row2, 8, Enum.FillDirection.Horizontal)
MP.rbxButton = button(MP.row2, "ROBLOXSCRIPTS", UDim2.new(0, 138, 0, 32), nil, C.panel, 11)
MP.sbTrendButton = button(MP.row2, "SB TRENDING", UDim2.new(0, 118, 0, 32), nil, C.panel, 11)
MP.pager = make("Frame", {LayoutOrder = 7, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, Visible = false}, trendS)
MP.prev = button(MP.pager, "< PREV", UDim2.new(0, 92, 0, 32), UDim2.new(0, 0, 0, 0), C.panel, 11)
MP.next = button(MP.pager, "NEXT >", UDim2.new(0, 92, 0, 32), UDim2.new(1, -92, 0, 0), C.panel, 11)
MP.pageLabel = make("TextLabel", {Size = UDim2.new(1, -200, 1, 0), Position = UDim2.new(0, 100, 0, 0), BackgroundTransparency = 1,
    Text = "Page 1 / 1", TextColor3 = C.muted, Font = Enum.Font.Gotham, TextSize = 11}, MP.pager)
MP.attr = make("TextLabel", {LayoutOrder = 9, Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1,
    Text = "Powered by ScriptBlox.com • Scripts via RobloxScripts.com public API", TextColor3 = C.muted,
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
local function refreshSearchSourceButtons()
    paint(scriptBloxButton, selectedSearchSource == "ScriptBlox" and C.accent or C.panel)
    paint(rscriptsButton, selectedSearchSource == "RScripts" and C.accent or C.panel)
    paint(trendingButton, selectedSearchSource == "Trending" and C.accent or C.panel)
    scriptBloxButton.TextColor3 = selectedSearchSource == "ScriptBlox" and C.text or C.muted
    rscriptsButton.TextColor3 = selectedSearchSource == "RScripts" and C.text or C.muted
    trendingButton.TextColor3 = selectedSearchSource == "Trending" and C.text or C.muted
    paint(MP.rbxButton, selectedSearchSource == "RBX" and C.accent or C.panel)
    paint(MP.sbTrendButton, selectedSearchSource == "SBTrending" and C.accent or C.panel)
    MP.rbxButton.TextColor3 = selectedSearchSource == "RBX" and C.text or C.muted
    MP.sbTrendButton.TextColor3 = selectedSearchSource == "SBTrending" and C.text or C.muted
    local pgs = MP.pg[selectedSearchSource]
    MP.pager.Visible = pgs ~= nil and pgs.total > 1
    if pgs then
        MP.pageLabel.Text = "Page " .. pgs.page .. " / " .. pgs.total
        MP.prev.TextColor3 = pgs.page > 1 and C.text or C.muted
        MP.next.TextColor3 = pgs.page < pgs.total and C.text or C.muted
    end
end
onAccent(refreshSearchSourceButtons)

-- custom URL row
do
    local row = make("Frame", {LayoutOrder = 10, Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1}, trendS)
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
        runScript({name = "Custom URL", url = url}, function(st)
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
local chips = {}
do
    local row = make("Frame", {LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1}, libS)
    list(row, 8, Enum.FillDirection.Horizontal)
    local function refreshChips()
        for name, b in pairs(chips) do
            paint(b, name == filterMode and C.accent or C.panel)
            b.TextColor3 = name == filterMode and C.text or C.muted
        end
    end
    for i, name in ipairs({"All", "Favorites"}) do
        local filterName=name
        local b = button(row, filterName, UDim2.new(0, 92, 0, 30), nil, C.panel, 12)
        b.LayoutOrder = i
        chips[filterName] = b
        b.Activated:Connect(function() filterMode = filterName; refreshChips(); refreshLibrary() end)
    end
    onAccent(refreshChips)
end

local librarySearch = make("TextBox", {LayoutOrder=2, Size=UDim2.new(1,0,0,34), BackgroundColor3=C.panel, Text="", PlaceholderText="Search built-in and personal Library entries…", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=12, ClearTextOnFocus=false, BorderSizePixel=0}, libS)
round(librarySearch,8); pad(librarySearch,10,8,0,0)
librarySearch:GetPropertyChangedSignal("Text"):Connect(function()
    librarySearchQuery=string.lower(trim(librarySearch.Text))
    refreshLibrary()
end)

local libraryIntro = card(libS, "Developer Library", "Built-in NEXUS collection • selected by the developer. Check game compatibility before loading.", 66)
local restoreHiddenBtn = button(libraryIntro, "RESTORE HIDDEN", UDim2.new(0,112,0,28), UDim2.new(1,-125,.5,-14), C.panel, 8)
restoreHiddenBtn.Activated:Connect(function() S.hiddenLibrary = {}; saveSoon(); refreshLibrary(); toast("Library entries restored", "ok") end)
libraryIntro.LayoutOrder = 0
local emptyLabel = make("TextLabel", {LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Text = "Nothing found",
    TextColor3 = C.muted, Font = Enum.Font.Gotham, TextSize = 13, Visible = false}, libS)
local trendEmptyLabel = make("TextLabel", {LayoutOrder = 8, Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1,
    Text = "Open Trends or search for a script", TextColor3 = C.muted, Font = Enum.Font.Gotham, TextSize = 13,
    Visible = true}, trendS)

for i, e in ipairs(SCRIPTS) do
    local scriptEntry=e
    local scriptIndex=i
    local f, _, sub = card(libS, scriptEntry.name, "", 76, 150)
    f.LayoutOrder = 10 + scriptIndex
    local baseSub = "Compatibility not verified • " .. sourceName(scriptEntry.url) .. (scriptEntry.note and (" • " .. scriptEntry.note) or "")
    f.BackgroundColor3 = C.panel
    local localStroke = f:FindFirstChildOfClass("UIStroke")
    if localStroke then localStroke.Transparency = .9 end
    local titleLabel = f:FindFirstChildWhichIsA("TextLabel")
    if titleLabel then titleLabel.TextSize = 13 end
    local star = button(f, "+", UDim2.new(0, 34, 0, 32), UDim2.new(1, -135, .5, -16), C.panel, 18)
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
    round(bar, 2); bindAccent(bar, "BackgroundColor3")
    local barTween = TweenService:Create(bar, TweenInfo.new(1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1), {Position = UDim2.new(1, 0, 0, 0)})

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
        runScript(scriptEntry, setState)
    end)
    star.Activated:Connect(function()
        S.favorites[scriptEntry.name] = (not S.favorites[scriptEntry.name]) or nil
        saveSoon(); refreshLibrary()
    end)
    entries[#entries + 1] = {name = scriptEntry.name, frame = f, star = star, idx = scriptIndex}
end

-- ScriptBlox API search. Results are shown as separate cards and are only
-- downloaded/executed after the user presses LOAD on a result.
local remoteEntries = {}
local remoteSearchToken = 0
local remoteSearchBusy = false
local function clearRemoteResults()
    for _, en in ipairs(remoteEntries) do
        if en.frame and en.frame.Parent then forgetCard(en.frame); en.frame:Destroy() end
    end
    table.clear(remoteEntries)
end

local function addScriptBloxCard(scriptInfo, idx)
    local title = tostring(scriptInfo.title or "Untitled script")
    local slug = tostring(scriptInfo.slug or scriptInfo._id or "")
    if slug == "" then return end
    local gameName = type(scriptInfo.game) == "table" and tostring(scriptInfo.game.name or "Unknown game") or "Universal / unknown game"
    local uniqueName = "[ScriptBlox] " .. title .. " • " .. slug
    local url = "https://scriptblox.com/api/script/raw/" .. HttpService:UrlEncode(slug)
    local entry = {name = uniqueName, url = url}
    local verified = scriptInfo.verified == true and "Verified" or "Community"
    local keyTag = scriptInfo.key == true and " • Key" or " • No key"
    local patchedTag = scriptInfo.isPatched == true and " • Patched" or ""
    local views = tonumber(scriptInfo.views) or 0
    local subtitle = short(gameName, 34) .. " • " .. verified .. keyTag .. patchedTag .. " • " .. tostring(views) .. " views"
    local f, _, sub = card(trendS, title, subtitle, 82, 150)
    f:SetAttribute("NexusTrendResult", true)
    f:SetAttribute("TrendViews", views)
    f:SetAttribute("TrendLikes", tonumber(scriptInfo.likes) or 0)
    f:SetAttribute("TrendCreated", tonumber(scriptInfo.createdAt or scriptInfo.created_at) or 0)
    f:SetAttribute("TrendVerified", scriptInfo.verified == true)
    f:SetAttribute("TrendHasKey", scriptInfo.key == true)
    f:SetAttribute("TrendPatched", scriptInfo.isPatched == true)
    f:SetAttribute("TrendUniversal", gameName:lower():find("universal",1,true) ~= nil)
    f:SetAttribute("TrendPaid", scriptInfo.isPaid == true or scriptInfo.paid == true)
    f:SetAttribute("TrendTitle", title)
    f.LayoutOrder = 1000 + idx
    local fav = S.favorites[uniqueName] == true
    local star = button(f, fav and "*" or "+", UDim2.new(0, 34, 0, 32), UDim2.new(1, -135, .5, -16), C.panel, 18)
    star.TextColor3 = fav and C.warn or C.muted
    local open = button(f, "LOAD", UDim2.new(0, 80, 0, 32), UDim2.new(1, -93, .5, -16), C.accent, 13)
    local state, msg, token = "IDLE", nil, 0
    local function render()
        if state == "LOADING" then
            open.Text = "..."; paint(open, C.accent:Lerp(C.tile, .5)); sub.Text = "Downloading source…"; sub.TextColor3 = C.accent
        elseif state == "LOADED" then
            open.Text = "STARTED"; paint(open, C.green); sub.Text = "Execution started • " .. short(gameName, 30); sub.TextColor3 = C.green
        elseif state == "ERROR" then
            open.Text = "ERROR"; paint(open, C.error); sub.Text = msg or "Load error"; sub.TextColor3 = C.error
        else
            open.Text = "LOAD"; paint(open, C.accent); sub.Text = subtitle; sub.TextColor3 = C.muted
        end
    end
    local function setState(st, m)
        if not alive then return end
        token += 1
        local my = token
        state, msg = st, m
        render()
        if st == "LOADED" or st == "ERROR" then
            task.delay(st == "ERROR" and 4 or 2.5, function()
                if alive and token == my then state = "IDLE"; render() end
            end)
        end
    end
    open.Activated:Connect(function()
        if state ~= "LOADING" then
            toast("Only load scripts you trust; community code can be unsafe", "warn")
            runScript(entry, setState)
        end
    end)
    star.Activated:Connect(function()
        S.favorites[uniqueName] = (not S.favorites[uniqueName]) or nil
        saveSoon(); refreshTrends()
    end)
    local item = {name = uniqueName, frame = f, star = star, idx = 1000 + idx, remote = true, noFilter = true}
    remoteEntries[#remoteEntries + 1] = item
end

local function searchScriptBlox(pageArg)
    if remoteSearchBusy then toast("Wait for the current search to finish","warn"); return end
    selectedSearchSource = "ScriptBlox"; refreshSearchSourceButtons()
    local page = (type(pageArg) == "number" and pageArg >= 1) and math.floor(pageArg) or 1
    local pgs = MP.pg.ScriptBlox
    remoteSearchToken += 1
    local myToken = remoteSearchToken
    local query = page > 1 and pgs.query or trim(search.Text)
    if query == "" then
        clearRemoteResults(); refreshTrends()
        searchButton.Text = "SEARCH"
        searchStatus.Text = "Enter a search term to search ScriptBlox"
        toast("Type a script name first", "warn")
        return
    end
    remoteSearchBusy = true
    searchButton.Text = "..."
    searchStatus.Text = "Searching ScriptBlox…"
    clearRemoteResults()
    refreshTrends()
    task.spawn(function()
        local function sbUrl(strict)
            return "https://scriptblox.com/api/script/search?q=" .. HttpService:UrlEncode(query) .. "&page=" .. page .. "&max=20&strict=" .. strict .. "&sortBy=updatedAt&order=desc"
        end
        local function stale()
            return not alive or myToken ~= remoteSearchToken or (page == 1 and trim(search.Text) ~= query)
        end
        local ok, body = httpGet(sbUrl("true"))
        if stale() then
            remoteSearchBusy=false
            if alive then searchButton.Text="SEARCH"; trendingButton.Text="TRENDING" end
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
            local ok2, body2 = httpGet(sbUrl("false"))
            if stale() then
                remoteSearchBusy=false
                if alive then searchButton.Text="SEARCH"; trendingButton.Text="TRENDING" end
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
                addScriptBloxCard(info, count)
            end
        end
        remoteSearchBusy=false
        searchButton.Text = "SEARCH"
        searchStatus.Text = count > 0 and ("ScriptBlox • page " .. pgs.page .. " / " .. pgs.total .. " • " .. count .. " results • Powered by ScriptBlox.com") or "No ScriptBlox results found"
        refreshSearchSourceButtons()
        refreshTrends()
        addLog("info", "ScriptBlox search: " .. query .. " page " .. page .. " (" .. count .. " results)")
    end)
end
local function runSelectedSearch()
    if selectedSearchSource == "RScripts" then searchRScripts()
    elseif selectedSearchSource == "Trending" then loadTrending()
    elseif selectedSearchSource == "RBX" then MP.searchRbx()
    elseif selectedSearchSource == "SBTrending" then
        if trim(search.Text) ~= "" then searchScriptBlox() else MP.sbTrending() end
    else searchScriptBlox() end
end
searchButton.Activated:Connect(runSelectedSearch)
search.FocusLost:Connect(function(enterPressed)
    if enterPressed then runSelectedSearch() end
end)

-- RScripts API integration (GET /v1/search). The API key is supplied as a
-- Bearer header. This endpoint returns data.scripts[].rawScript.
local function rscriptsRequest(url)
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
                ["Authorization"] = "Bearer " .. RSCRIPTS_API_KEY,
                ["Accept"] = "application/json"
            }
        })
    end)
    if not ok then return false, short(response, 120) end
    if type(response) ~= "table" then return false, "Unexpected HTTP response" end
    local code = tonumber(response.StatusCode)
    if code ~= 200 and response.Success ~= true then
        if code == 401 then return false, "401 Unauthorized • check the RSCRIPTS_API_KEY line" end
        return false, "HTTP " .. tostring(code or "?")
    end
    if type(response.Body) ~= "string" or response.Body == "" then return false, "Empty API response" end
    return true, response.Body
end

local function addRScriptsCard(info, idx)
    local title = tostring(info.title or "Untitled script")
    local rawUrl = tostring(info.rawScript or "")
    if not rawUrl:match("^https://rscripts%.net/") then return end
    local slug = tostring(info.slug or info.id or idx)
    local uniqueName = "[RScripts] " .. title .. " • " .. slug
    local entry = {name = uniqueName, url = rawUrl}
    local gameName = type(info.game) == "table" and tostring(info.game.title or "Unknown game") or "Universal / unknown game"
    local creator = type(info.creator) == "table" and tostring(info.creator.username or "Unknown creator") or "Unknown creator"
    local risk = type(info.risk) == "table" and tostring(info.risk.level or "Unscanned") or "Unscanned"
    local score = type(info.risk) == "table" and tonumber(info.risk.score) or nil
    local riskText = score and ("Risk " .. score .. "/10 • " .. risk) or ("Risk: " .. risk)
    local subtitle = short(gameName, 28) .. " • " .. short(creator, 18) .. " • " .. riskText
    local f, _, sub = card(trendS, title, subtitle, 82, 150)
    f:SetAttribute("NexusTrendResult", true)
    f:SetAttribute("TrendViews", tonumber(info.views) or 0)
    f:SetAttribute("TrendLikes", tonumber(info.likes) or 0)
    f:SetAttribute("TrendCreated", tonumber(info.createdAt or info.created_at) or 0)
    f:SetAttribute("TrendVerified", info.verified == true)
    f:SetAttribute("TrendHasKey", info.key == true)
    f:SetAttribute("TrendPatched", info.isPatched == true)
    f:SetAttribute("TrendUniversal", gameName:lower():find("universal",1,true) ~= nil)
    f:SetAttribute("TrendPaid", info.isPaid == true or info.paid == true)
    f:SetAttribute("TrendTitle", title)
    f.LayoutOrder = 1000 + idx
    local fav = S.favorites[uniqueName] == true
    local star = button(f, fav and "*" or "+", UDim2.new(0, 34, 0, 32), UDim2.new(1, -135, .5, -16), C.panel, 18)
    star.TextColor3 = fav and C.warn or C.muted
    local load = button(f, "LOAD", UDim2.new(0, 80, 0, 32), UDim2.new(1, -93, .5, -16), C.accent, 13)
    local state, token = "IDLE", 0
    local function render()
        if state == "LOADING" then load.Text = "..."; paint(load, C.accent:Lerp(C.tile, .5)); sub.Text = "Downloading source…"; sub.TextColor3 = C.accent
        elseif state == "LOADED" then load.Text = "STARTED"; paint(load, C.green); sub.Text = "Execution started • " .. short(gameName, 28); sub.TextColor3 = C.green
        elseif state == "ERROR" then load.Text = "ERROR"; paint(load, C.error); sub.Text = "Load failed • " .. short(gameName, 24); sub.TextColor3 = C.error
        else load.Text = "LOAD"; paint(load, C.accent); sub.Text = subtitle; sub.TextColor3 = C.muted end
    end
    local function setState(st)
        state = st; token += 1; local my = token; render()
        if st == "LOADED" or st == "ERROR" then
            task.delay(3, function() if alive and token == my then state = "IDLE"; render() end end)
        end
    end
    load.Activated:Connect(function()
        if state == "LOADING" then return end
        if score and score >= 7 then
            toast("High risk score • review before loading", "warn")
        else
            toast("Community code • inspect before loading", "warn")
        end
        runScript(entry, setState)
    end)
    star.Activated:Connect(function()
        S.favorites[uniqueName] = (not S.favorites[uniqueName]) or nil
        saveSoon(); refreshTrends()
    end)
    local item = {name = uniqueName, frame = f, star = star, idx = 1000 + idx, remote = true}
    remoteEntries[#remoteEntries + 1] = item
end

searchRScripts = function()
    if remoteSearchBusy then toast("Wait for the current search to finish","warn"); return end
    selectedSearchSource = "RScripts"; refreshSearchSourceButtons()
    remoteSearchToken += 1
    local myToken = remoteSearchToken
    local query = trim(search.Text)
    if query == "" then
        clearRemoteResults(); refreshTrends()
        searchButton.Text = "SEARCH"
        searchStatus.Text = "Enter a search term to search RScripts"
        toast("Type a script name first", "warn")
        return
    end
    if trim(RSCRIPTS_API_KEY) == "" then
        clearRemoteResults(); refreshTrends()
        searchButton.Text = "SEARCH"
        searchStatus.Text = "API key missing • configure RSCRIPTS_API_KEY to enable RScripts search"
        toast("RScripts API key is missing", "warn")
        addLog("warn", "RScripts search skipped: API key is empty")
        return
    end
    remoteSearchBusy = true
    searchButton.Text = "..."
    searchStatus.Text = "Searching RScripts…"
    clearRemoteResults()
    refreshTrends()
    task.spawn(function()
        local fp = MP.rsParams()
        local url = fp == "" and ("https://api.rscripts.net/v1/search?q=" .. HttpService:UrlEncode(query) .. "&index=scripts&limit=20&page=1")
            or ("https://api.rscripts.net/v1/scripts?q=" .. HttpService:UrlEncode(query) .. "&limit=20&page=1" .. fp)
        local ok, body = rscriptsRequest(url)
        if not alive or myToken ~= remoteSearchToken or trim(search.Text) ~= query then
            remoteSearchBusy=false
            if alive then searchButton.Text="SEARCH"; trendingButton.Text="TRENDING" end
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
                addRScriptsCard(info, count)
            end
        end
        remoteSearchBusy=false
        searchButton.Text = "SEARCH"
        searchStatus.Text = count > 0 and ("RScripts results: " .. count .. " • Powered by Rscripts.net") or "No RScripts results found"
        refreshTrends()
        addLog("info", "RScripts search: " .. query .. " (" .. count .. " results)")
    end)
end

loadTrending = function()
    if remoteSearchBusy then toast("Wait for the current search to finish","warn"); return end
    selectedSearchSource = "Trending"; refreshSearchSourceButtons()
    remoteSearchToken += 1
    local myToken = remoteSearchToken
    if trim(RSCRIPTS_API_KEY) == "" then
        clearRemoteResults(); refreshTrends()
        searchButton.Text = "SEARCH"; trendingButton.Text = "TRENDING"
        searchStatus.Text = "API key missing • configure RSCRIPTS_API_KEY to enable live trends"
        toast("RScripts API key is missing", "warn")
        return
    end
    remoteSearchBusy = true
    searchButton.Text = "..."
    trendingButton.Text = "..."
    searchStatus.Text = "Loading rising + trending scripts…"
    clearRemoteResults()
    refreshTrends()
    task.spawn(function()
        local ok, body = rscriptsRequest("https://api.rscripts.net/v1/trending" .. (MP.rsParams() ~= "" and ("?" .. MP.rsParams():sub(2)) or ""))
        if not alive or myToken ~= remoteSearchToken then
            remoteSearchBusy=false
            if alive then searchButton.Text="SEARCH"; trendingButton.Text="TRENDING" end
            return
        end
        if not ok then
            remoteSearchBusy=false
            searchStatus.Text = "RScripts trends: " .. short(body, 90)
            searchButton.Text = "SEARCH"; trendingButton.Text = "TRENDING"
            smartFixRecord("RScripts trending",body,"api")
            return
        end
        local decodedOk, payload = pcall(function() return HttpService:JSONDecode(body) end)
        local data = decodedOk and type(payload) == "table" and payload.success ~= false and payload.data or nil
        if type(data) ~= "table" then
            local apiMessage = decodedOk and type(payload) == "table" and type(payload.error) == "table" and payload.error.message or "Unexpected JSON structure"
            remoteSearchBusy=false
            searchStatus.Text = "RScripts API: " .. short(apiMessage, 90)
            searchButton.Text = "SEARCH"; trendingButton.Text = "TRENDING"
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
            addRScriptsCard(info, count)
        end
        remoteSearchBusy=false
        searchButton.Text = "SEARCH"; trendingButton.Text = "TRENDING"
        searchStatus.Text = count > 0 and ("Live picks • " .. count .. " scripts • Powered by Rscripts.net") or "No trending scripts right now"
        refreshTrends()
        addLog("info", "RScripts trending refreshed (" .. count .. " scripts)")
    end)
end

scriptBloxButton.Activated:Connect(searchScriptBlox)
rscriptsButton.Activated:Connect(searchRScripts)
trendingButton.Activated:Connect(loadTrending)

-- ScriptBlox trending (GET /api/script/trending: no parameters, no pagination) and
-- RobloxScripts.com search (GET /api/v1/scripts?q=&limit=&page=). Both public, no API key.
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
        selectedSearchSource = "SBTrending"; refreshSearchSourceButtons()
        remoteSearchToken += 1
        local myToken = remoteSearchToken
        remoteSearchBusy = true
        searchButton.Text = "..."; MP.sbTrendButton.Text = "..."
        searchStatus.Text = "Loading ScriptBlox trending…"
        clearRemoteResults(); refreshTrends()
        task.spawn(function()
            local function finish()
                remoteSearchBusy = false
                if alive then searchButton.Text = "SEARCH"; MP.sbTrendButton.Text = "SB TRENDING" end
            end
            local ok, body = httpGet("https://scriptblox.com/api/script/trending")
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
                    addScriptBloxCard(info, count)
                end
            end
            finish()
            searchStatus.Text = count > 0 and ("ScriptBlox trending • " .. count .. " scripts • Powered by ScriptBlox.com") or "No ScriptBlox trending scripts right now"
            refreshSearchSourceButtons(); refreshTrends()
            addLog("info", "ScriptBlox trending refreshed (" .. count .. " scripts)")
        end)
    end

    local function rbxHostOk(u)
        return type(u) == "string" and (u:match("^https://robloxscripts%.com/") ~= nil or u:match("^https://www%.robloxscripts%.com/") ~= nil)
    end

    -- Uses request() when present so status codes (429 rate limit) are visible; falls back to HttpGet.
    local function rbxRequest(url)
        local fn
        pcall(function() fn = request or http_request or (syn and syn.request) end)
        if type(fn) == "function" then
            local ok, res = pcall(fn, {Url = url, Method = "GET", Headers = {["Accept"] = "application/json"}})
            if ok and type(res) == "table" then
                local code = tonumber(res.StatusCode)
                if type(res.Body) == "string" and res.Body ~= "" and (code == 200 or res.Success == true) then return true, res.Body end
                if code == 429 then
                    local ra = type(res.Headers) == "table" and (res.Headers["Retry-After"] or res.Headers["retry-after"]) or nil
                    return false, "HTTP 429 rate limit" .. (ra and (" • retry after " .. tostring(ra) .. "s") or " • wait a bit")
                end
                local detail = ""
                local payload = type(res.Body) == "string" and jsonDecode(res.Body) or nil
                local m = apiMessage(payload, nil)
                if m then detail = " • " .. m end
                return false, "HTTP " .. tostring(code or "?") .. detail
            end
        end
        return httpGet(url)
    end

    local function addRbxCard(info, idx, variant, vi, vn)
        local title = tostring(info.title or "Untitled script")
        local slug = tostring(info.slug or info.id or "")
        local src = type(variant) == "table" and variant or info
        local rawUrl = type(src.rawScriptUrl) == "string" and src.rawScriptUrl or ""
        if rawUrl == "" and slug ~= "" then
            rawUrl = "https://robloxscripts.com/raw/" .. HttpService:UrlEncode(slug) .. "?src=api" .. (vi and ("&i=" .. vi) or "")
        end
        if not rbxHostOk(rawUrl) then return false end
        local uniqueName = "[RobloxScripts] " .. title .. " • " .. (slug ~= "" and slug or tostring(idx)) .. (vi and (" #" .. vi) or "")
        local entry = {name = uniqueName, url = rawUrl}
        local game_ = type(info.game) == "table" and info.game or nil
        local gameName = game_ and tostring(game_.name or game_.title or game_.gameName or "Unknown game")
            or (info.isHub == true and "Script hub" or "Universal / unknown game")
        local author = type(info.author) == "table" and tostring(info.author.username or info.author.name or info.author.displayName or "Unknown author") or "Unknown author"
        local access = type(info.access) == "string" and info.access ~= "" and info.access or "access n/a"
        local views = tonumber(info.views) or 0
        local subtitle = short(gameName, 24) .. " • " .. short(author, 14) .. " • " .. short(access, 10) .. " • " .. views .. " views" .. (vn and (" • variant " .. vi .. "/" .. vn) or "")
        local f, _, sub = card(trendS, title .. (vi and (" #" .. vi) or ""), subtitle, 82, 150)
        f:SetAttribute("NexusTrendResult", true)
        f:SetAttribute("TrendViews", views)
        f:SetAttribute("TrendLikes", tonumber(info.likes) or 0)
        f:SetAttribute("TrendCreated", tonumber(info.createdAt or info.created_at) or 0)
        f:SetAttribute("TrendVerified", info.verified == true)
        f:SetAttribute("TrendHasKey", access:lower():find("key",1,true) ~= nil)
        f:SetAttribute("TrendPatched", info.isPatched == true)
        f:SetAttribute("TrendUniversal", gameName:lower():find("universal",1,true) ~= nil)
        f:SetAttribute("TrendPaid", access:lower():find("paid",1,true) ~= nil)
        f:SetAttribute("TrendTitle", title)
        f.LayoutOrder = 1000 + idx
        local fav = S.favorites[uniqueName] == true
        local star = button(f, fav and "*" or "+", UDim2.new(0, 34, 0, 32), UDim2.new(1, -135, .5, -16), C.panel, 18)
        star.TextColor3 = fav and C.warn or C.muted
        local open = button(f, "LOAD", UDim2.new(0, 80, 0, 32), UDim2.new(1, -93, .5, -16), C.accent, 13)
        local state, msg, token = "IDLE", nil, 0
        local function render()
            if state == "LOADING" then
                open.Text = "..."; paint(open, C.accent:Lerp(C.tile, .5)); sub.Text = "Downloading source…"; sub.TextColor3 = C.accent
            elseif state == "LOADED" then
                open.Text = "STARTED"; paint(open, C.green); sub.Text = "Execution started • " .. short(gameName, 30); sub.TextColor3 = C.green
            elseif state == "ERROR" then
                open.Text = "ERROR"; paint(open, C.error); sub.Text = msg or "Load error"; sub.TextColor3 = C.error
            else
                open.Text = "LOAD"; paint(open, C.accent); sub.Text = subtitle; sub.TextColor3 = C.muted
            end
        end
        local function setState(st, m)
            if not alive then return end
            token += 1
            local my = token
            state, msg = st, m
            render()
            if st == "LOADED" or st == "ERROR" then
                task.delay(st == "ERROR" and 4 or 2.5, function()
                    if alive and token == my then state = "IDLE"; render() end
                end)
            end
        end
        open.Activated:Connect(function()
            if state ~= "LOADING" then
                toast("Community code • inspect before loading", "warn")
                runScript(entry, setState)
            end
        end)
        star.Activated:Connect(function()
            S.favorites[uniqueName] = (not S.favorites[uniqueName]) or nil
            saveSoon(); refreshTrends()
        end)
        remoteEntries[#remoteEntries + 1] = {name = uniqueName, frame = f, star = star, idx = 1000 + idx, remote = true, noFilter = true}
        return true
    end

    MP.searchRbx = function(pageArg)
        if remoteSearchBusy then toast("Wait for the current search to finish","warn"); return end
        selectedSearchSource = "RBX"; refreshSearchSourceButtons()
        local page = (type(pageArg) == "number" and pageArg >= 1) and math.min(200, math.floor(pageArg)) or 1
        local pgs = MP.pg.RBX
        remoteSearchToken += 1
        local myToken = remoteSearchToken
        local query = page > 1 and pgs.query or trim(search.Text)
        if query == "" then
            clearRemoteResults(); refreshTrends()
            searchButton.Text = "SEARCH"
            searchStatus.Text = "Enter a search term to search RobloxScripts.com"
            toast("Type a script name first", "warn")
            return
        end
        remoteSearchBusy = true
        searchButton.Text = "..."
        searchStatus.Text = "Searching RobloxScripts.com…"
        clearRemoteResults(); refreshTrends()
        task.spawn(function()
            local function finish()
                remoteSearchBusy = false
                if alive then searchButton.Text = "SEARCH"; trendingButton.Text = "TRENDING" end
            end
            local url = "https://robloxscripts.com/api/v1/scripts?q=" .. HttpService:UrlEncode(query) .. "&limit=20&page=" .. page
            local ok, body = rbxRequest(url)
            if not alive or myToken ~= remoteSearchToken or (page == 1 and trim(search.Text) ~= query) then finish(); return end
            if not ok then
                finish()
                searchStatus.Text = "RobloxScripts.com: " .. short(body, 90)
                smartFixRecord("RobloxScripts", body, "api")
                toast("RobloxScripts.com search failed", "error")
                return
            end
            local payload = jsonDecode(body)
            local list = type(payload) == "table" and payload.data or nil
            if type(list) == "table" and type(list.scripts) == "table" then list = list.scripts end
            if type(list) ~= "table" then
                finish()
                local msg = apiMessage(payload, "unexpected JSON structure")
                searchStatus.Text = "RobloxScripts.com API: " .. short(msg, 90)
                smartFixRecord("RobloxScripts", msg, "json")
                return
            end
            local pg = type(payload.pagination) == "table" and payload.pagination or {}
            local total = tonumber(pg.totalPages) or tonumber(pg.pages) or tonumber(pg.pageCount)
            if not total then
                local n = tonumber(pg.total) or tonumber(pg.totalItems)
                if n then total = math.ceil(n / math.max(tonumber(pg.limit) or 20, 1)) end
            end
            if not total then total = (#list >= 20) and (page + 1) or page end
            if tonumber(pg.nextPage) and tonumber(pg.nextPage) > total then total = tonumber(pg.nextPage) end
            pgs.page = page
            pgs.total = math.max(page, math.min(200, math.floor(total)))
            pgs.query = query
            local count = 0
            for _, info in ipairs(list) do
                if type(info) == "table" and count < 30 then
                    local variants = type(info.variants) == "table" and info.variants or nil
                    if info.hasMultipleScripts == true and variants and #variants > 0 then
                        local n = math.min(#variants, 5)
                        for vi = 1, n do
                            if type(variants[vi]) == "table" and addRbxCard(info, count + 1, variants[vi], vi, n) then count += 1 end
                        end
                    elseif addRbxCard(info, count + 1) then
                        count += 1
                    end
                end
            end
            finish()
            local meta = type(payload.meta) == "table" and payload.meta or {}
            local attr = type(meta.attribution) == "string" and meta.attribution
                or (type(meta.attribution) == "table" and tostring(meta.attribution.text or meta.attribution.name or meta.attribution.label or "") or "")
            if attr == "" then attr = "Provided by RobloxScripts.com" end
            searchStatus.Text = count > 0 and ("RobloxScripts.com • page " .. pgs.page .. " / " .. pgs.total .. " • " .. count .. " cards • " .. short(attr, 50)) or "No RobloxScripts.com results found"
            refreshSearchSourceButtons(); refreshTrends()
            addLog("info", "RobloxScripts.com search: " .. query .. " page " .. page .. " (" .. count .. " cards)")
        end)
    end

    MP.go = function(delta)
        local pgs = MP.pg[selectedSearchSource]
        if not pgs then return end
        local target = pgs.page + delta
        if target < 1 or target > pgs.total then return end
        if selectedSearchSource == "RBX" then MP.searchRbx(target) else searchScriptBlox(target) end
    end
    MP.rbxButton.Activated:Connect(function() MP.searchRbx() end)
    MP.sbTrendButton.Activated:Connect(function() MP.sbTrending() end)
    MP.prev.Activated:Connect(function() MP.go(-1) end)
    MP.next.Activated:Connect(function() MP.go(1) end)
end

refreshLibrary = function()
    for _,row in ipairs(customLibraryRows) do
        if row and row.Parent then forgetCard(row); row:Destroy() end
    end
    table.clear(customLibraryRows)
    local shown = 0
    local q = string.lower(trim(librarySearchQuery or ""))
    for _, en in ipairs(entries) do
        local fav = S.favorites[en.name] == true
        local match = (filterMode ~= "Favorites" or fav) and not S.hiddenLibrary[en.name]
            and (q=="" or string.find(string.lower(en.name),q,1,true)~=nil)
        en.frame.Visible = match
        en.frame.LayoutOrder = 10 + (fav and 0 or 500) + en.idx
        en.star.Text = fav and "*" or "+"
        en.star.TextColor3 = fav and C.warn or C.muted
        if match then shown += 1 end
    end
    for i,item in ipairs(S.collections) do
        if type(item)=="table" and type(item.name)=="string" and type(item.url)=="string" then
            local entryItem=item
            local favKey="[Collection] "..entryItem.url
            local fav=S.favorites[favKey]==true or entryItem.favorite==true
            local hay=string.lower(entryItem.name.." "..entryItem.url.." "..tostring(entryItem.category or "").." "..tostring(entryItem.note or ""))
            local match=(filterMode~="Favorites" or fav) and (q=="" or hay:find(q,1,true)~=nil)
            if match then
                local f=card(libS,entryItem.name,tostring(entryItem.category or "Personal").." • "..sourceName(entryItem.url).." • "..short(entryItem.note or entryItem.url,42),72,112)
                f.LayoutOrder=10000+i
                local star=button(f,fav and "*" or "+",UDim2.new(0,32,0,30),UDim2.new(1,-104,.5,-15),C.panel,16)
                star.TextColor3=fav and C.warn or C.muted
                local open=button(f,"LOAD",UDim2.new(0,64,0,30),UDim2.new(1,-68,.5,-15),C.accent,9)
                star.Activated:Connect(function()
                    entryItem.favorite = not (S.favorites[favKey]==true or entryItem.favorite==true)
                    S.favorites[favKey] = entryItem.favorite or nil
                    saveSoon(); refreshLibrary(); refreshCollections()
                end)
                open.Activated:Connect(function()
                    toast("Community source • inspect before loading","warn")
                    runScript({name=entryItem.name,url=entryItem.url})
                end)
                customLibraryRows[#customLibraryRows+1]=f
                shown+=1
            end
        end
    end
    emptyLabel.Visible = (shown == 0)
end

refreshTrends = function()
    local q = string.lower(trim(search.Text or ""))
    local shown = 0
    for i, en in ipairs(remoteEntries) do
        local match = en.noFilter == true or q == "" or string.find(string.lower(en.name), q, 1, true) ~= nil
        local fav = S.favorites[en.name] == true
        en.frame.Visible = match
        en.frame.LayoutOrder = 10 + i
        en.star.Text = fav and "*" or "+"
        en.star.TextColor3 = fav and C.warn or C.muted
        if match then shown += 1 end
    end
    trendEmptyLabel.Visible = shown == 0
end
search:GetPropertyChangedSignal("Text"):Connect(function()
    if remoteSearchBusy then searchStatus.Text="Query changed • current response will be discarded" end
    refreshTrends()
end)

------------------------------------------------------------------ NEXUS SMART FIX page
do
    local _, statusTitle, statusText = card(smartFixS, "SMART FIX • Diagnostics",
        "No launch errors recorded. If a script fails, its diagnosis will appear here.", 104)
    smartFixStatusLabel = statusTitle
    smartFixDetailsLabel = statusText

    local actions = make("Frame", {LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 38),
        BackgroundTransparency = 1}, smartFixS)
    list(actions, 8, Enum.FillDirection.Horizontal)
    local copyBtn = button(actions, "COPY ERROR", UDim2.new(0, 112, 0, 34), nil, C.accent, 11)
    onAccent(function() paint(copyBtn, C.accent) end)
    copyBtn.Activated:Connect(smartFixCopy)

    local alternativesBtn = button(actions, "FIND ALTERNATIVES", UDim2.new(0, 150, 0, 34), nil, C.panel, 10)
    alternativesBtn.Activated:Connect(function()
        if not smartFixLast then
            toast("Run a script first to find alternatives", "warn")
            return
        end
        local wasRScripts = smartFixLast.name:find("^%[RScripts%] ") ~= nil
        local wasRbx = smartFixLast.name:find("^%[RobloxScripts%] ") ~= nil
        local query = smartFixLast.name:gsub("^%[ScriptBlox%] ", ""):gsub("^%[RScripts%] ", ""):gsub("^%[RobloxScripts%] ", ""):gsub("%s+•.*$", "")
        search.Text = query
        switch("Trends")
        if wasRScripts then searchRScripts() elseif wasRbx then MP.searchRbx() else searchScriptBlox() end
    end)

    local _, _, historyText = card(smartFixS, "Recent failures",
        "Failures are kept for this session only.", 150)
    smartFixHistoryLabel = historyText

    local _, retryTitle = card(smartFixS, "Recovery rules",
        "SMART FIX retries only likely temporary network/download failures, and only once. Compile and runtime errors are never auto-retried. Alternative scripts are shown only after you request a search; nothing is launched automatically.", 116)
    retryTitle.Text = "SAFE RECOVERY"
end

smartFixRefresh = function()
    if not smartFixStatusLabel or not smartFixDetailsLabel or not smartFixHistoryLabel then return end
    if smartFixLast then
        smartFixStatusLabel.Text = "Last error • " .. smartFixLast.name
        smartFixDetailsLabel.Text = "[" .. smartFixLast.time .. "] " .. smartFixLast.message
            .. "\n\n" .. smartFixLast.explanation
        smartFixHistoryLabel.Text = ""
        for _, item in ipairs(smartFixHistory) do
            smartFixHistoryLabel.Text ..= string.format("%s  %s  [%s]\n%s\n",
                item.time, item.name, item.kind, item.message)
        end
    else
        smartFixStatusLabel.Text = "SMART FIX • Diagnostics"
        smartFixDetailsLabel.Text = "No launch errors recorded. If a script fails, its diagnosis will appear here."
        smartFixHistoryLabel.Text = "No errors in this session."
    end
end
smartFixRefresh()

------------------------------------------------------------------ SETTINGS page
local function toggle(parent, title, desc, key, onChange)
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

toggle(setS, "Animations", "Smooth transitions and effects", "animations")
toggle(setS, "Compact layout", "Smaller cards, more content on screen", "compact", applyCompact)
toggle(setS, "Notifications", "Pop-up toasts for results and errors", "notifications")
toggle(setS, "Accent glow", "Pulsing glow around the window", "glow", applyGlow)

do -- Performance page: one-click low-effects mode and session cleanup
    card(perfS, "Performance Center", "A lightweight control page for smoother UI behavior and a cleaner session.", 66)
    toggle(perfS, "Low Effects Mode", "Reduces animation and glow work to keep the interface calmer and lighter.", "lowEffects", applyGlow)
    local f = card(perfS, "Trend cache", "Clear community results without touching your developer Library or favorites.", 82)
    local clearTrends = button(f, "CLEAR RESULTS", UDim2.new(0, 116, 0, 30), UDim2.new(0, 13, 1, -40), C.panel, 11)
    clearTrends.Activated:Connect(function()
        remoteSearchToken += 1
        clearRemoteResults()
        refreshTrends()
        searchStatus.Text = "Trend results cleared • press TRENDING to refresh"
        toast("Trend results cleared", "ok")
    end)
    local _, perfTitle, perfText = card(perfS, "Display note", "Roblox renders the UI at the device's current resolution. NEXUS uses responsive sizing and native GUI elements; a script cannot force the device into Full HD.", 82)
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
    for i, a in ipairs(ACCENTS) do
        local accentIndex=i
        local accentData=a
        local b = make("TextButton", {Text = "", AutoButtonColor = false, Size = UDim2.new(0, 30, 0, 30), BackgroundColor3 = accentData[2], BorderSizePixel = 0, LayoutOrder = accentIndex}, holder)
        round(b, 15)
        local st = stroke(b, Color3.new(1, 1, 1), 1, 2)
        sw[accentIndex] = {btn = b, stroke = st}
        b.Activated:Connect(function() setAccent(accentIndex); toast("Accent: " .. accentData[1], "info") end)
    end
    onAccent(refreshSwatches)
end

do -- ten theme picker
    themeCard = card(setS, "Interface themes", "Built-in palettes • gradient backgrounds • saved automatically", 240)
    cards[#cards] = nil
    themeHolder = make("Frame", {BackgroundTransparency = 1, Position = UDim2.new(0, 13, 0, 48),
        Size = UDim2.new(1, -26, 0, 178)}, themeCard)
    themeGrid = Instance.new("UIGridLayout")
    themeGrid.CellSize = UDim2.new(0, 104, 0, 34)
    themeGrid.CellPadding = UDim2.fromOffset(7, 7)
    themeGrid.SortOrder = Enum.SortOrder.LayoutOrder
    themeGrid.Parent = themeHolder
    local themeButtons = {}
    local function refreshThemeButtons()
        for i, b in ipairs(themeButtons) do
            local selected = i == S.theme
            local st = b:FindFirstChildOfClass("UIStroke")
            if st then st.Transparency = selected and 0 or .75; st.Thickness = selected and 2 or 1 end
            b.TextColor3 = selected and C.text or C.muted
        end
    end
    for i, theme in ipairs(THEMES) do
        local themeIndex=i
        local themeData=theme
        local b = make("TextButton", {Text = themeData[1], Font = Enum.Font.GothamMedium, TextSize = 11,
            TextColor3 = C.text, BackgroundColor3 = themeData[3], BorderSizePixel = 0,
            LayoutOrder = themeIndex, AutoButtonColor = false}, themeHolder)
        round(b, 8)
        local st = stroke(b, themeData[7], .75, 1)
        themeButtons[themeIndex] = b
        b.Activated:Connect(function()
            setTheme(themeIndex)
            toast("Theme: " .. themeData[1], "ok")
        end)
    end
    themeRefresh = refreshThemeButtons
    refreshThemeButtons()
end

local applyLanguage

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
        if applyLanguage then pcall(applyLanguage) end
        toast("Language: " .. S.language, "info")
    end)
    toggle(setS, "Texture overlay", "Enable the theme-specific decorative texture", "textureEnabled", function() if refreshTexture then refreshTexture() end end)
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

do -- about / actions
    local f = card(setS, "About", "NEXUS v" .. VERSION .. " • Trends + Developer Library • RightShift toggles the window" .. (canFS and " • settings auto-saved" or ""), 112)
    cards[#cards] = nil
    local reset = button(f, "RESET", UDim2.new(0, 90, 0, 30), UDim2.new(0, 13, 1, -42), C.panel, 12)
    local destroy = button(f, "DESTROY UI", UDim2.new(0, 110, 0, 30), UDim2.new(0, 112, 1, -42), C.error, 12)
    reset.Activated:Connect(function()
        S.animations, S.compact, S.notifications, S.glow, S.lowEffects, S.favorites = true, false, true, true, false, {}
        S.glowIntensity = 0.6
        setTheme(1)
        setAccent(1); applyCompact(); applyGlow(); refreshLibrary(); saveSoon()
        toast("Settings reset", "ok")
    end)
    destroy.Activated:Connect(cleanup)
end

------------------------------------------------------------------ NEXUS NOVA / CREATOR / COLLECTIONS / VISUALS
local novaOriginalTheme = S.nexusTheme or S.theme
local refreshThemeHistory
local novaThemeIndices = {Golden = 11, Phoenix = 12, Carbon = 13}
local function applyNovaTheme(name)
    local idx = novaThemeIndices[name] or 11
    S.novaTheme = name
    table.insert(S.themeHistory,1,{time=os.time(),name=name})
    while #S.themeHistory>10 do table.remove(S.themeHistory) end
    if refreshThemeHistory then refreshThemeHistory() end
    setTheme(idx)
    local h = tostring(S.customColor or ""):gsub("#", "")
    if #h == 6 and h:match("^%x%x%x%x%x%x$") then
        setCustomAccent(Color3.fromRGB(tonumber(h:sub(1,2),16), tonumber(h:sub(3,4),16), tonumber(h:sub(5,6),16)))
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
    local themeRow = make("Frame", {BackgroundTransparency = 1, Position = UDim2.new(0, 12, 0, 48), Size = UDim2.new(1, -24, 0, 42)}, themeCardNova)
    list(themeRow, 7, Enum.FillDirection.Horizontal)
    for _, name in ipairs({"Golden", "Phoenix", "Carbon"}) do
        local themeName=name
        local b = button(themeRow, themeName, UDim2.new(0, 92, 0, 34), nil, C.panel, 10)
        b.Activated:Connect(function() applyNovaTheme(themeName); toast("NOVA style: " .. themeName, "ok") end)
    end
    local colorCard = card(novaStudioS, "Custom accent (HEX)", "Enter a HEX color such as #8B5CF6. Applies to the shared NEXUS interface.", 118)
    local hexBox = make("TextBox", {Position = UDim2.new(0, 12, 0, 48), Size = UDim2.new(1, -112, 0, 34), BackgroundColor3 = C.panel, Text = S.customColor or "#8B5CF6", PlaceholderText = "#RRGGBB", TextColor3 = C.text, PlaceholderColor3 = C.muted, Font = Enum.Font.Code, TextSize = 13, ClearTextOnFocus = false, BorderSizePixel = 0}, colorCard)
    round(hexBox, 8); pad(hexBox, 9, 8, 0, 0)
    local applyHex = button(colorCard, "APPLY", UDim2.new(0, 88, 0, 34), UDim2.new(1, -100, 0, 48), C.accent, 10)
    applyHex.Activated:Connect(function()
        local h = trim(hexBox.Text):gsub("#", "")
        if #h ~= 6 or not h:match("^%x%x%x%x%x%x$") then toast("Use HEX format #RRGGBB", "warn"); return end
        local r, g, b = tonumber(h:sub(1,2),16), tonumber(h:sub(3,4),16), tonumber(h:sub(5,6),16)
        setCustomAccent(Color3.fromRGB(r,g,b)); S.customColor = "#" .. h:upper()
        saveSoon(); toast("Custom accent applied", "ok")
    end)
    local bgCard = card(novaStudioS, "Background image", "Paste a Roblox image asset ID. Openverse image URLs must first be uploaded to Roblox to become usable here.", 118)
    local bgBox = make("TextBox", {Position = UDim2.new(0, 12, 0, 48), Size = UDim2.new(1, -112, 0, 34), BackgroundColor3 = C.panel, Text = S.backgroundAsset or "", PlaceholderText = "Image asset ID", TextColor3 = C.text, PlaceholderColor3 = C.muted, Font = Enum.Font.Code, TextSize = 13, ClearTextOnFocus = false, BorderSizePixel = 0}, bgCard)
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
    local ovCard = card(novaStudioS, "OPENVERSE INSPIRATION", "Search openly licensed images. No key is needed for basic use. Roblox backgrounds still need a Roblox asset ID; copy a result and upload it first.", 150)
    local ovSearchBox = make("TextBox", {
        Position = UDim2.new(0, 12, 0, 48), Size = UDim2.new(1, -112, 0, 34),
        BackgroundColor3 = C.panel, Text = "", PlaceholderText = "Search images (e.g. cyberpunk, nature, anime)",
        TextColor3 = C.text, PlaceholderColor3 = C.muted, Font = Enum.Font.Gotham,
        TextSize = 12, ClearTextOnFocus = false, BorderSizePixel = 0
    }, ovCard)
    round(ovSearchBox, 8); pad(ovSearchBox, 9, 8, 0, 0)
    local ovSearchButton = button(ovCard, "SEARCH", UDim2.new(0, 88, 0, 34),
        UDim2.new(1, -100, 0, 48), C.accent, 10)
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
        BackgroundTransparency = 1, LayoutOrder = nextOrder()
    }, novaStudioS)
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
            local url = "https://api.openverse.org/v1/images/?q=" .. urlEncode(query)
                .. "&page=" .. tostring(ovPage) .. "&page_size=12"
            if ovFilter == "commercial" then
                url = url .. "&license_type=commercial"
            elseif ovFilter == "modification" then
                url = url .. "&license_type=modification"
            end
            local okSearch, body = openverseGet(url)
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

    local ovNext = button(novaStudioS, "NEXT RESULTS", UDim2.new(1, 0, 0, 34), nil, C.panel, 10)
    ovNext.LayoutOrder = nextOrder()
    ovNext.Activated:Connect(function()
        if ovLastQuery == "" then toast("Search for images first", "warn"); return end
        ovPage += 1
        searchOpenverse(true)
    end)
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
        setCustomAccent(b)
        table.insert(S.themeHistory,1,{time=os.time(),colors={rgbHex(a),rgbHex(b),rgbHex(c)}})
        while #S.themeHistory>10 do table.remove(S.themeHistory) end
        if refreshThemeHistory then refreshThemeHistory() end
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
        setCustomAccent(color); S.customColor=rgbHex(color)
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
    refreshThemeHistory=function()
        local labels={}
        for i=1,math.min(3,#S.themeHistory) do
            local item=S.themeHistory[i]
            if type(item)=="table" then labels[#labels+1]=tostring(item.name or (type(item.colors)=="table" and table.concat(item.colors,"/") or "Custom")) end
        end
        themeHistoryLabel.Text="Recent: "..(#labels>0 and table.concat(labels," • ") or "none")
    end
    refreshThemeHistory()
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
        if refreshThemeHistory then refreshThemeHistory() end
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
        setTheme(11); setThemeStops({C.panel,C.accent,C.bg})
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
    studioStep1.Activated:Connect(function() studioScrollTo(themeCardNova) end)
    studioStep2.Activated:Connect(function() studioScrollTo(colorCard) end)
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
        alphaBox.Text="0"; blurBox.Text="0"; scaleBox.Text="1"; radiusBox.Text="13"; borderBox.Text="1"; fontBox.Text="Gotham"; bgBox.Text=""
        applyNovaTheme("Golden")
        setThemeStops({C.panel,C.accent,C.bg})
        saveSoon(); toast("Nova Studio reset", "ok")
    end)
    studioBack.Activated:Connect(function() novaStudioS.CanvasPosition=Vector2.new(0,0) end)
    studioModeBtn.Text = "SIMPLE  •  ADVANCED"
    studioCard.Visible=false; detailCard.Visible=false; themeTransfer.Visible=false; studioStep3.Visible=false
end

-- Collections are personal URL entries stored in the normal settings file.
local collectionRows = {}
local refreshDiscoveries
local refreshCollectionActivity
local renameBox, categoryEdit, tagsEdit
local sourceEditorBox, sourceEditorStatus, notesBox
local selectedCollectionIndex
local function refreshCollections()
    for _, row in ipairs(collectionRows) do if row and row.Parent then forgetCard(row); row:Destroy() end end
    table.clear(collectionRows)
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
            local f = card(collectionsS, item.name, suffix, 76, 158)
            local run = button(f, "LOAD", UDim2.new(0, 52, 0, 30), UDim2.new(1, -224, .5, -15), C.accent, 9)
            local collectionFavKey="[Collection] "..item.url
            local isFavorite=item.favorite==true or S.favorites[collectionFavKey]==true
            local fav = button(f, isFavorite and "★" or "☆", UDim2.new(0, 32, 0, 30), UDim2.new(1, -166, .5, -15), C.panel, 14)
            local edit = button(f, "EDIT", UDim2.new(0, 48, 0, 30), UDim2.new(1, -128, .5, -15), C.panel, 9)
            local del = button(f, "DEL", UDim2.new(0, 48, 0, 30), UDim2.new(1, -72, .5, -15), C.panel, 9)
            fav.Activated:Connect(function()
                entryItem.favorite = not (entryItem.favorite==true or S.favorites["[Collection] "..entryItem.url]==true)
                S.favorites["[Collection] "..entryItem.url] = entryItem.favorite or nil
                entryItem.updatedAt = os.time()
                saveSoon(); refreshCollections(); refreshLibrary()
            end)
            run.Activated:Connect(function() runScript({name=entryItem.name, url=entryItem.url}) end)
            edit.Activated:Connect(function()
                selectedCollectionIndex = itemIndex
                if sourceEditorStatus then sourceEditorStatus.Text = "Loading source…" end
                sourceEditorBox.Text = tostring(entryItem.code or "")
                if type(entryItem.notes)=="string" and notesBox then notesBox.Text=entryItem.notes end
                if renameBox then renameBox.Text=entryItem.name or "" end
                if categoryEdit then categoryEdit.Text=entryItem.category or "" end
                if tagsEdit then
                    local tagValues={}
                    if type(entryItem.tags)=="table" then for _,tag in ipairs(entryItem.tags) do tagValues[#tagValues+1]=tostring(tag) end end
                    tagsEdit.Text=table.concat(tagValues,", ")
                end
                if entryItem.code and entryItem.code ~= "" then
                    sourceEditorStatus.Text = "Saved local copy • edit and save below"
                else
                    task.spawn(function()
                        local ok, body = httpGet(entryItem.url)
                        if not alive or selectedCollectionIndex ~= itemIndex or S.collections[itemIndex] ~= entryItem then return end
                        if ok and type(body) == "string" then
                            local valid, validationError = validateBody(body)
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
                saveSoon(); refreshCollections(); refreshLibrary()
            end)
            collectionRows[#collectionRows+1] = f
            end
        end
    end
    if refreshDiscoveries then refreshDiscoveries() end
    if refreshCollectionActivity then refreshCollectionActivity() end
end
do
    addInfoCard(collectionsS, "MY COLLECTIONS", "Save links you trust, organize your personal picks and load them through the existing Delta execution handoff.", 72)
    local nameBox = make("TextBox", {Size=UDim2.new(1,0,0,34), BackgroundColor3=C.panel, Text="", PlaceholderText="Script name", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=12, ClearTextOnFocus=false, BorderSizePixel=0, LayoutOrder=2}, collectionsS); round(nameBox,8); pad(nameBox,10,8,0,0)
    local urlBox = make("TextBox", {Size=UDim2.new(1,0,0,34), BackgroundColor3=C.panel, Text="", PlaceholderText="Direct script URL (https://...)", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=12, ClearTextOnFocus=false, BorderSizePixel=0, LayoutOrder=3}, collectionsS); round(urlBox,8); pad(urlBox,10,8,0,0)
    local noteBox = make("TextBox", {Size=UDim2.new(1,0,0,34), BackgroundColor3=C.panel, Text="", PlaceholderText="Optional note / game", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=12, ClearTextOnFocus=false, BorderSizePixel=0, LayoutOrder=4}, collectionsS); round(noteBox,8); pad(noteBox,10,8,0,0)
    local categoryBox = make("TextBox", {Size=UDim2.new(1,0,0,32), BackgroundColor3=C.panel, Text="", PlaceholderText="Category (e.g. Utilities, UI, Tools)", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=11, ClearTextOnFocus=false, BorderSizePixel=0, LayoutOrder=5}, collectionsS); round(categoryBox,8); pad(categoryBox,10,8,0,0)
    local tagsBox = make("TextBox", {Size=UDim2.new(1,0,0,32), BackgroundColor3=C.panel, Text="", PlaceholderText="Tags separated by commas", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=11, ClearTextOnFocus=false, BorderSizePixel=0, LayoutOrder=6}, collectionsS); round(tagsBox,8); pad(tagsBox,10,8,0,0)
    local add = button(collectionsS, "+ SAVE TO MY COLLECTION", UDim2.new(1,0,0,36), nil, C.accent, 11); add.LayoutOrder=7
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
        saveSoon(); refreshCollections(); refreshLibrary(); toast("Added to My Collections", "ok")
    end)
    local editorCard = card(collectionsS, "SOURCE VIEWER / EDITOR", "Edit a local copy of an accessible source. Saving here does not alter the original website file.", 260)
    sourceEditorStatus = make("TextLabel", {BackgroundTransparency=1, Position=UDim2.new(0,12,0,34), Size=UDim2.new(1,-24,0,20), Text="Choose EDIT on a collection item.", TextColor3=C.muted, Font=Enum.Font.Gotham, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, editorCard)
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
    refreshCollections()
end


-- NOVA TOOLS: source inspection, notes, version snapshots, import/export and collection utilities.
do
    addInfoCard(novaToolsS, "SCRIPT TOOLS", "Local-only tools. Source inspection never executes code; launching remains a separate explicit action.", 72)
    local queryBox = make("TextBox", {Size=UDim2.new(1,0,0,34), BackgroundColor3=C.panel, Text="", PlaceholderText="Filter collections by name, URL, category or tag", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=12, ClearTextOnFocus=false, BorderSizePixel=0, LayoutOrder=2}, novaToolsS)
    round(queryBox,8); pad(queryBox,10,8,0,0)
    local filterRow = make("Frame",{Size=UDim2.new(1,0,0,24),BackgroundTransparency=1,LayoutOrder=3},novaToolsS)
    local filterStatus = make("TextLabel", {Size=UDim2.new(1,-112,1,0), BackgroundTransparency=1, Text="Collection search • duplicate protection • favorites", TextColor3=C.muted, Font=Enum.Font.Gotham, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left}, filterRow)
    local sortButton = button(filterRow,"SORT: "..tostring(S.collectionSort or "Newest"),UDim2.new(0,104,1,0),UDim2.new(1,-104,0,0),C.panel,8)
    sortButton.Activated:Connect(function()
        S.collectionSort = S.collectionSort=="Newest" and "Name" or (S.collectionSort=="Name" and "Favorites" or "Newest")
        sortButton.Text="SORT: "..S.collectionSort
        refreshCollections(); saveSoon()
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
        refreshCollections()
        saveSoon()
    end)

    local managerCard=card(novaToolsS,"COLLECTION METADATA","Select EDIT on a collection entry, then rename it or update its category and tags.",130)
    renameBox=make("TextBox",{Position=UDim2.new(0,12,0,44),Size=UDim2.new(1,-24,0,26),BackgroundColor3=C.panel,Text="",PlaceholderText="New title",TextColor3=C.text,Font=Enum.Font.Gotham,TextSize=10,ClearTextOnFocus=false,BorderSizePixel=0},managerCard)
    round(renameBox,6); pad(renameBox,7,7,0,0)
    categoryEdit=make("TextBox",{Position=UDim2.new(0,12,0,76),Size=UDim2.new(.48,-6,0,26),BackgroundColor3=C.panel,Text="",PlaceholderText="Category",TextColor3=C.text,Font=Enum.Font.Gotham,TextSize=10,ClearTextOnFocus=false,BorderSizePixel=0},managerCard)
    tagsEdit=make("TextBox",{Position=UDim2.new(.52,0,0,76),Size=UDim2.new(.48,-12,0,26),BackgroundColor3=C.panel,Text="",PlaceholderText="Tags, comma separated",TextColor3=C.text,Font=Enum.Font.Gotham,TextSize=10,ClearTextOnFocus=false,BorderSizePixel=0},managerCard)
    round(categoryEdit,6); round(tagsEdit,6); pad(categoryEdit,7,7,0,0); pad(tagsEdit,7,7,0,0)
    local updateMeta=button(managerCard,"UPDATE ENTRY",UDim2.new(0,112,0,24),UDim2.new(1,-124,1,-30),C.accent,8)
    updateMeta.Activated:Connect(function()
        local item=selectedCollectionIndex and S.collections[selectedCollectionIndex]
        if not item then toast("Select an entry in Collections first","warn"); return end
        if trim(renameBox.Text)~="" then item.name=trim(renameBox.Text) end
        if trim(categoryEdit.Text)~="" then item.category=trim(categoryEdit.Text) end
        if trim(tagsEdit.Text)~="" then
            item.tags={}
            for tag in string.gmatch(tagsEdit.Text,"[^,]+") do item.tags[#item.tags+1]=trim(tag) end
        end
        item.updatedAt=os.time(); saveSoon(); refreshCollections(); refreshLibrary()
        toast("Collection entry updated","ok")
    end)
    local notesCard = card(novaToolsS, "SCRIPT NOTES", "Private notes stored with the selected collection entry.", 132)
    notesBox = make("TextBox", {Position=UDim2.new(0,12,0,48), Size=UDim2.new(1,-24,0,42), BackgroundColor3=C.panel, Text="", PlaceholderText="Select an entry in Collections, then write notes here…", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=11, ClearTextOnFocus=false, MultiLine=true, TextWrapped=true, TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top, BorderSizePixel=0}, notesCard)
    round(notesBox,8); pad(notesBox,8,8,6,6)
    local saveNotes = button(notesCard, "SAVE NOTES", UDim2.new(0,104,0,28), UDim2.new(1,-116,1,-34), C.accent, 9)
    saveNotes.Activated:Connect(function()
        local item = selectedCollectionIndex and S.collections[selectedCollectionIndex]
        if not item then toast("Choose EDIT on a collection entry first", "warn"); return end
        item.notes = notesBox.Text; item.updatedAt = os.time(); saveSoon()
        toast("Notes saved", "ok")
    end)

    local versionCard = card(novaToolsS, "VERSION TRACKER", "Create a named snapshot of the current local editor buffer. Keep up to 10 snapshots per entry.", 116)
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

    local inspectCard = card(novaToolsS, "SCRIPT INSPECTOR", "Inspect URL metadata, byte size and Luau compile status without running the source.", 126)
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
                local ok, body = httpGet(inspectedItem.url)
                if not alive or selectedCollectionIndex~=inspectedIndex or S.collections[inspectedIndex]~=inspectedItem then return end
                if not ok then
                    inspectStatus.Text = "Download error: " .. short(body,100)
                    smartFixRecord(inspectedItem.name, body, "download")
                    return
                end
                local valid,validationError=validateBody(body)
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

    local transferCard = card(novaToolsS, "COLLECTION BACKUP", "Export your personal collection as JSON or paste JSON to import. Imported entries are validated and deduplicated.", 164)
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
        saveSoon(); refreshCollections(); refreshLibrary()
        toast("Imported "..added.." • skipped "..skipped, "ok")
    end)

    local discoveryCard = card(novaToolsS, "NEW DISCOVERIES", "Recently added entries from your personal collection, newest first.", 74)
    local discoveryText = make("TextLabel", {Position=UDim2.new(0,12,0,34), Size=UDim2.new(1,-24,1,-38), BackgroundTransparency=1, Text="", TextColor3=C.muted, Font=Enum.Font.Gotham, TextSize=10, TextWrapped=true, TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top}, discoveryCard)
    refreshDiscoveries = function()
        local ordered = {}
        for _, item in ipairs(S.collections) do if type(item)=="table" then ordered[#ordered+1]=item end end
        table.sort(ordered,function(a,b) return (tonumber(a.createdAt) or 0) > (tonumber(b.createdAt) or 0) end)
        local lines = {}
        for i=1,math.min(5,#ordered) do lines[#lines+1] = tostring(ordered[i].name or "Untitled") .. " • " .. tostring(ordered[i].category or "Uncategorized") end
        discoveryText.Text = #lines>0 and table.concat(lines,"\n") or "No personal discoveries yet."
        discoveryCard.Size = UDim2.new(1,0,0,math.max(74,38+#lines*16))
    end
    refreshDiscoveries()
    local activityCard=card(novaToolsS,"COLLECTION ACTIVITY","Recent additions/removals. Deleted personal entries can be restored.",132)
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
        saveSoon(); refreshCollections(); refreshLibrary()
        toast("Deleted entry restored","ok")
    end)
    refreshCollectionActivity=function()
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
    refreshCollectionActivity()
end

-- Visuals are UI-only client preferences; no game advantage / world manipulation.
do
    addInfoCard(visualsS, "NOVA VISUALS", "Cosmetic interface options for the NEXUS overlay. These controls do not modify the game world or other players.", 76)
    toggle(visualsS, "Soft interface glow", "Use the existing NEXUS accent glow", "glow", applyGlow)
    toggle(visualsS, "Reduced motion", "Use low-effects mode for calmer transitions", "lowEffects", applyGlow)
    toggle(visualsS, "Compact panels", "Reduce card height", "compact", applyCompact)
    toggle(visualsS, "Notifications", "Show status notifications", "notifications")
    local glowCard=card(visualsS,"GLOW INTENSITY","Set a restrained accent glow strength from 0 to 1.",70)
    local glowInput=make("TextBox",{Position=UDim2.new(0,12,0,40),Size=UDim2.new(0,76,0,24),BackgroundColor3=C.panel,Text=tostring(S.glowIntensity),TextColor3=C.text,Font=Enum.Font.Code,TextSize=10,ClearTextOnFocus=false,BorderSizePixel=0},glowCard)
    round(glowInput,6); pad(glowInput,7,7,0,0)
    local applyGlowStrength=button(glowCard,"APPLY",UDim2.new(0,70,0,24),UDim2.new(0,98,0,40),C.panel,8)
    applyGlowStrength.Activated:Connect(function()
        local value=tonumber(glowInput.Text)
        if not value then toast("Enter a value from 0 to 1","warn"); return end
        S.glowIntensity=math.clamp(value,0,1); applyGlow(); saveSoon()
        toast("Glow intensity updated","ok")
    end)
    local dockCard = card(visualsS,"WALL DOCK POSITION","Choose a fixed edge or let the dock choose a random side each time.",88)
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

    addInfoCard(walkFxS,"WALK FX","A lightweight local trail behind your own avatar. Cosmetic only: no speed, jump, or physics changes.",76)
    local walkCard=card(walkFxS,"AVATAR TRAIL","Enable or disable the trail. It reattaches after your character respawns.",92)
    walkToggle=button(walkCard,"WALK TRAIL: OFF",UDim2.new(1,-24,0,34),UDim2.new(0,12,0,48),C.panel,11)
    walkToggle.Activated:Connect(function() setWalkFx(not walkEnabled); toast(walkEnabled and "Walk trail enabled" or "Walk trail disabled","info") end)
    local walkNote=card(walkFxS,"CLEANUP","Switching from Nova to Nexus removes the active local trail and its respawn listener.",68)
    local cleanWalk=button(walkNote,"REMOVE EFFECT",UDim2.new(1,-24,0,30),UDim2.new(0,12,0,34),C.panel,10)
    cleanWalk.Activated:Connect(function() setWalkFx(false); toast("Walk FX cleaned up","ok") end)

    addInfoCard(worldFxS,"WORLD FX","A local color-grade overlay applied through Lighting. Other players do not see this effect.",76)
    local worldCard=card(worldFxS,"LOCAL COLOR GRADE","Subtle accent tint and saturation. Does not alter the map or server state.",92)
    worldToggle=button(worldCard,"WORLD GRADE: OFF",UDim2.new(1,-24,0,34),UDim2.new(0,12,0,48),C.panel,11)
    worldToggle.Activated:Connect(function() setWorldFx(not worldEnabled); toast(worldEnabled and "World grade enabled" or "World grade disabled","info") end)
    local paletteCard=card(worldFxS,"INTERFACE PROFILES","Quick presets reuse existing interface settings and can be changed again at any time.",122)
    local profileRow=make("Frame",{BackgroundTransparency=1,Position=UDim2.new(0,12,0,48),Size=UDim2.new(1,-24,0,32)},paletteCard)
    list(profileRow,6,Enum.FillDirection.Horizontal)
    local function profileButton(label,callback)
        local b=button(profileRow,label,UDim2.new(.32,-4,0,30),nil,C.panel,9)
        b.Activated:Connect(callback)
    end
    profileButton("TABLET",function()
        S.compact=true; S.lowEffects=true; S.animations=false; S.glow=false
        applyCompact(); applyGlow(); saveSoon(); toast("Tablet profile applied","ok")
    end)
    profileButton("BALANCED",function()
        S.compact=false; S.lowEffects=false; S.animations=true; S.glow=true
        applyCompact(); applyGlow(); saveSoon(); toast("Balanced profile applied","ok")
    end)
    profileButton("VIVID",function()
        S.compact=false; S.lowEffects=false; S.animations=true; S.glow=true; S.glowIntensity=.9
        applyCompact(); applyGlow(); saveSoon(); toast("Vivid profile applied","ok")
    end)

    -- Keep effect cleanup in the shared lifecycle and mode switch path.
    stopNovaFxForMode=stopNovaFx
    onAccent(function()
        if walkTrail then walkTrail.Color=ColorSequence.new(C.accent:Lerp(Color3.new(1,1,1),.18),C.accent) end
        if worldGrade then worldGrade.TintColor=C.accent:Lerp(Color3.new(1,1,1),.72) end
    end)
end

-- RBX Scripts / rblxscripts.net documented API integration.
-- API docs: https://www.rblxscripts.net/api-docs (GET /v1/search, type=scripts).
do
    addInfoCard(rbxS, "RBX SCRIPTS", "Live search via the documented rblxscripts.net API. API key is optional for basic search; higher limits and full source access may require a key. Attribution is retained.", 78)
    local searchRow = make("Frame",{Size=UDim2.new(1,0,0,36),BackgroundTransparency=1,LayoutOrder=2},rbxS)
    local queryBox = make("TextBox", {Size=UDim2.new(1,-92,1,0), BackgroundColor3=C.panel, Text="", PlaceholderText="Search RBX Scripts…", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=12, ClearTextOnFocus=false, BorderSizePixel=0}, searchRow)
    round(queryBox,8); pad(queryBox,10,8,0,0)
    local searchBtn = button(searchRow, "SEARCH", UDim2.new(0,84,1,0), UDim2.new(1,-84,0,0), C.accent, 10)
    local status = make("TextLabel", {Size=UDim2.new(1,0,0,28), BackgroundTransparency=1, Text="Provided by rblxscripts.net • ready", TextColor3=C.muted, Font=Enum.Font.Gotham, TextSize=10, TextXAlignment=Enum.TextXAlignment.Left, LayoutOrder=3}, rbxS)
    local resultsHolder = make("Frame", {Size=UDim2.new(1,0,0,0), AutomaticSize=Enum.AutomaticSize.Y, BackgroundTransparency=1, LayoutOrder=4}, rbxS)
    list(resultsHolder,8)
    local rawBox = make("TextBox", {Size=UDim2.new(1,-88,0,34), BackgroundColor3=C.panel, Text="", PlaceholderText="Or paste a verified direct HTTPS raw URL", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=11, ClearTextOnFocus=false, BorderSizePixel=0, LayoutOrder=5}, rbxS)
    round(rawBox,8); pad(rawBox,10,8,0,0)
    local rawName = make("TextBox", {Size=UDim2.new(1,0,0,32), BackgroundColor3=C.panel, Text="", PlaceholderText="Custom source name", TextColor3=C.text, PlaceholderColor3=C.muted, Font=Enum.Font.Gotham, TextSize=11, ClearTextOnFocus=false, BorderSizePixel=0, LayoutOrder=6}, rbxS)
    round(rawName,8); pad(rawName,10,8,0,0)
    local importBtn = button(rbxS, "ADD RAW URL TO COLLECTIONS", UDim2.new(1,0,0,34), nil, C.panel, 10); importBtn.LayoutOrder=7
    importBtn.Activated:Connect(function()
        local url=trim(rawBox.Text); local nm=trim(rawName.Text)
        if nm=="" or not url:match("^https://%S+$") then toast("Enter a name and HTTPS direct URL", "warn"); return end
        for _, saved in ipairs(S.collections) do if type(saved)=="table" and saved.url==url then toast("Duplicate URL", "warn"); return end end
        S.collections[#S.collections+1]={name=nm,url=url,note="Imported raw URL",category="RBX Scripts",tags={"imported"},versions={},createdAt=os.time()}
        saveSoon(); refreshCollections(); refreshLibrary(); toast("Imported to Collections", "ok")
    end)

    local rbxToken = 0
    local rbxBusy = false
    local function clearRbxResults()
        for _, child in ipairs(resultsHolder:GetChildren()) do if child:IsA("Frame") then forgetCard(child); child:Destroy() end end
    end
    local function requestRbx(url)
        local fn
        pcall(function() fn = request or http_request or (syn and syn.request) end)
        if type(fn) ~= "function" then return false, "HTTP request() with headers is unavailable in this environment" end
        local headers = {["X-Client-Name"]="NEXUS-NOVA/3.5", ["Accept"]="application/json"}
        if trim(RBX_SCRIPTS_API_KEY) ~= "" then headers["X-Api-Key"] = RBX_SCRIPTS_API_KEY end
        local ok, response = pcall(fn, {Url=url, Method="GET", Headers=headers})
        if not ok then return false, short(response,120) end
        if type(response)~="table" then return false,"Unexpected HTTP response" end
        local code=tonumber(response.StatusCode)
        if code~=200 and response.Success~=true then return false,"HTTP "..tostring(code or "?") end
        if type(response.Body)~="string" or response.Body=="" then return false,"Empty API response" end
        return true,response.Body
    end
    local function addRbxResult(info, index)
        if type(info)~="table" then return end
        local title=tostring(info.title or "Untitled script")
        local slug=tostring(info.slug or info.id or "")
        local raw=tostring(info.rawUrl or "")
        if slug=="" or not raw:match("^https://") then return end
        local gameName=type(info.game)=="table" and tostring(info.game.name or "Unknown game") or "Unknown game"
        local author=type(info.author)=="table" and tostring(info.author.username or "Unknown") or "Unknown"
        local description=tostring(info.description or "")
        local subtitle=short(gameName,24).." • "..short(author,18).." • "..(info.verified==true and "Verified" or "Community")
        local f,_,sub=card(resultsHolder,title,subtitle,78,100)
        f.LayoutOrder=index
        sub.Text=short(description,100).."\nProvided by rblxscripts.net"
        local load=button(f,"SAVE",UDim2.new(0,66,0,30),UDim2.new(1,-78,.5,-15),C.accent,10)
        load.Activated:Connect(function()
            local exists=false
            for _, saved in ipairs(S.collections) do if type(saved)=="table" and saved.url==raw then exists=true; break end end
            if exists then toast("Already in Collections", "info"); return end
            if #S.collections>=500 then toast("Collection limit reached (500 entries)","warn"); return end
            S.collections[#S.collections+1]={name=title,url=raw,note=subtitle,category="RBX Scripts",tags=type(info.tags)=="table" and info.tags or {},favorite=false,versions={},createdAt=os.time(),source="rblxscripts.net",author=author,game=gameName}
            saveSoon(); refreshCollections(); refreshLibrary(); toast("Saved to Collections • inspect before loading", "ok")
        end)
    end
    local function searchRbx()
        if rbxBusy then toast("Wait for the current RBX Scripts search to finish","warn"); return end
        local query=trim(queryBox.Text)
        rbxToken+=1
        local myToken=rbxToken
        if query=="" then status.Text="Enter a search term"; clearRbxResults(); return end
        rbxBusy=true
        status.Text="Searching rblxscripts.net…"; searchBtn.Text="..."
        clearRbxResults()
        task.spawn(function()
            local url="https://api.rblxscripts.net/v1/search?q="..HttpService:UrlEncode(query).."&type=scripts&limit=20"
            local ok,body=requestRbx(url)
            if not alive or myToken~=rbxToken or trim(queryBox.Text)~=query then
                rbxBusy=false
                if alive then searchBtn.Text="SEARCH" end
                return
            end
            if not ok then
                rbxBusy=false
                status.Text="RBX Scripts API error: "..short(body,100); searchBtn.Text="SEARCH"
                smartFixRecord("RBX Scripts",body,"api"); return
            end
            local decodedOk,payload=pcall(function() return HttpService:JSONDecode(body) end)
            local data=decodedOk and type(payload)=="table" and payload.data or nil
            local scripts=type(data)=="table" and data.scripts or nil
            if type(scripts)~="table" then
                rbxBusy=false
                status.Text="RBX Scripts returned invalid JSON structure"; searchBtn.Text="SEARCH"
                smartFixRecord("RBX Scripts","Invalid JSON response structure","json"); return
            end
            local count=0
            for _,info in ipairs(scripts) do
                if count>=20 then break end
                count+=1; addRbxResult(info,count)
            end
            rbxBusy=false
            searchBtn.Text="SEARCH"
            status.Text="Results: "..count.." • Provided by rblxscripts.net"
            addLog("info","RBX Scripts search: "..query.." ("..count..")")
        end)
    end
    queryBox:GetPropertyChangedSignal("Text"):Connect(function()
        if rbxBusy then status.Text="Query changed • previous response will be discarded" end
    end)
    searchBtn.Activated:Connect(searchRbx)
    queryBox.FocusLost:Connect(function(enterPressed) if enterPressed then searchRbx() end end)
end

------------------------------------------------------------------ NEXUS NOVA 4.0 • Creator tutorial / Lab / Openverse / Rivals
-- Openverse media is discovery-only: Roblox requires uploaded/moderated asset IDs
-- for in-game backgrounds and audio. External URLs are never assigned to SoundId.
local tutorialS = page("NOVA CREATOR TUTORIAL")
local novaLabS = page("NOVA LAB")
local openverseS = page("OPENVERSE")
local rivalsS = page("RIVALS")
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
local function uiInput(parent, placeholder, initial)
    local t = make("TextBox",{Size=UDim2.new(1,-24,0,34),BackgroundColor3=C.panel,
        Text=tostring(initial or ""),PlaceholderText=placeholder,TextColor3=C.text,
        PlaceholderColor3=C.muted,Font=Enum.Font.Gotham,TextSize=13,
        ClearTextOnFocus=false,BorderSizePixel=0},parent)
    round(t,8); pad(t,9,8,0,0); return t
end
local function hexColor(value)
    local h=tostring(value or ""):gsub("#","")
    if #h~=6 or not h:match("^%x%x%x%x%x%x$") then return nil end
    return Color3.fromRGB(tonumber(h:sub(1,2),16),tonumber(h:sub(3,4),16),tonumber(h:sub(5,6),16))
end

-- Tutorial: one cancellable three-second prompt, with a persistent Help action.
do
    addInfoCard(tutorialS,"NOVA CREATOR TUTORIAL","A guided walkthrough of Creator, themes, colors, backgrounds and visual settings.",72)
    local promptCard=card(novaStudioS,"NOVA CREATOR TUTORIAL","Open the guided walkthrough. The first-visit prompt closes after three seconds.",92)
    local prompt=uiAction(promptCard,"TUTORIAL — Learn Creator (3)",1)
    local help=uiAction(promptCard,"HELP • OPEN TUTORIAL",1)
    local lessonCard=card(tutorialS,"CREATOR GUIDE","",270)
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
    addInfoCard(novaLabS,"NOVA LAB","Preview and test appearance settings. Changes are staged until Apply is pressed.",70)
    local live=card(novaLabS,"LIVE UI PREVIEW","Preview accent and readability before applying.",150)
    local preview=make("Frame",{Position=UDim2.fromOffset(12,48),Size=UDim2.new(1,-24,0,88),
        BackgroundColor3=C.panel,BorderSizePixel=0},live); round(preview,10); accentStroke(preview,.45,1.3)
    local sampleHead=uiLabel(preview,"NEXUS NOVA • Preview heading",28,17,C.text); sampleHead.Position=UDim2.fromOffset(12,10)
    local sampleBody=uiLabel(preview,"Readable sample text — spacing and contrast check.",30,12,C.muted); sampleBody.Position=UDim2.fromOffset(12,43)
    local colorCard=card(novaLabS,"COLOR LAB","Enter a HEX color or choose a quick preset.",210)
    local hexBox=uiInput(colorCard,"#RRGGBB",S.customColor or "#FFD700"); hexBox.Position=UDim2.fromOffset(12,48)
    local colorStatus=uiLabel(colorCard,"Preview only. Press Apply to update the existing Creator accent.",30,11,C.muted); colorStatus.Position=UDim2.fromOffset(12,88)
    local presetNames={"Golden Lab","Phoenix Lab","Carbon Lab","Neon Lab","Clean Minimal"}
    local presetColors={["Golden Lab"]="#FFD700",["Phoenix Lab"]="#FF4500",["Carbon Lab"]="#B8C0CC",["Neon Lab"]="#00BFFF",["Clean Minimal"]="#FFFFFF"}
    local presetRow=make("Frame",{BackgroundTransparency=1,Position=UDim2.fromOffset(12,124),Size=UDim2.new(1,-24,0,34)},colorCard)
    list(presetRow,5,Enum.FillDirection.Horizontal)
    for _,presetName in ipairs(presetNames) do
        uiAction(presetRow,presetName,.19,function()
            hexBox.Text=presetColors[presetName]
            local c=hexColor(hexBox.Text); if c then preview.BackgroundColor3=C.panel; sampleHead.TextColor3=c; sampleBody.TextColor3=c; colorStatus.Text=presetName.." preview staged." end
        end)
    end
    local actions=make("Frame",{BackgroundTransparency=1,Position=UDim2.new(0,12,1,-34),Size=UDim2.new(1,-24,0,28)},colorCard)
    list(actions,7,Enum.FillDirection.Horizontal)
    uiAction(actions,"PREVIEW",.32,function()
        local c=hexColor(hexBox.Text); if not c then colorStatus.Text="Invalid HEX. Use #RRGGBB."; return end
        sampleHead.TextColor3=c; sampleBody.TextColor3=c; colorStatus.Text="Preview: "..hexBox.Text:upper()
    end)
    uiAction(actions,"APPLY",.32,function()
        local c=hexColor(hexBox.Text); if not c then toast("Use HEX format #RRGGBB","warn"); return end
        S.customColor=hexBox.Text:upper(); setCustomAccent(c); saveSoon()
        colorStatus.Text="Applied through the existing Creator/theme system."; toast("NOVA LAB accent applied","ok")
    end)
    uiAction(actions,"RESET",.32,function()
        hexBox.Text="#FFD700"; sampleHead.TextColor3=C.text; sampleBody.TextColor3=C.muted
        colorStatus.Text="Preview reset. Existing saved theme was not changed."
    end)
    local typeCard=card(novaLabS,"TYPOGRAPHY LAB","Preview Roblox-supported font choices and sizes.",140)
    local typeSample=uiLabel(typeCard,"Typography preview — text should wrap inside its card.",38,16,C.text); typeSample.Position=UDim2.fromOffset(12,48)
    local typeRow=make("Frame",{BackgroundTransparency=1,Position=UDim2.new(0,12,1,-38),Size=UDim2.new(1,-24,0,30)},typeCard); list(typeRow,6,Enum.FillDirection.Horizontal)
    local size=16
    uiAction(typeRow,"A−",.18,function() size=math.max(11,size-1); typeSample.TextSize=size end)
    uiAction(typeRow,"A+",.18,function() size=math.min(24,size+1); typeSample.TextSize=size end)
    uiAction(typeRow,"GOTHAM",.28,function() typeSample.Font=Enum.Font.Gotham end)
    uiAction(typeRow,"CODE",.28,function() typeSample.Font=Enum.Font.Code end)
    local audit=card(novaLabS,"LAYOUT CHECK","Heuristic geometry scan; not a full rendered-text or visual-overlap detector.",120)
    local auditOut=uiLabel(audit,"No scan run yet.",54,11,C.muted); auditOut.Position=UDim2.fromOffset(12,48)
    local auditBtn=uiAction(audit,"RUN GUI GEOMETRY CHECK",1,function()
        local warnings, texts={},{}
        for _,o in ipairs(gui:GetDescendants()) do
            if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
                if o.Visible then
                    if o.AbsoluteSize.X<36 or o.AbsoluteSize.Y<22 then warnings[#warnings+1]=o:GetFullName().." • small bounds" end
                    if o.TextSize<10 then warnings[#warnings+1]=o:GetFullName().." • small text" end
                    texts[#texts+1]=o
                end
            end
        end
        for i=1,#texts do for j=i+1,#texts do
            local a,b=texts[i],texts[j]
            if a.Parent==b.Parent and a.Visible and b.Visible then
                local ap,as=a.AbsolutePosition,a.AbsoluteSize; local bp,bs=b.AbsolutePosition,b.AbsoluteSize
                if ap.X<bp.X+bs.X and ap.X+as.X>bp.X and ap.Y<bp.Y+bs.Y and ap.Y+as.Y>bp.Y then
                    warnings[#warnings+1]=a.Name.." ↔ "..b.Name.." • sibling bounds intersect"
                end
            end
        end end
        auditOut.Text=("Checked %d text elements • %d warning(s)."):format(#texts,#warnings)
        if #warnings>0 then auditOut.Text=auditOut.Text.."\n"..table.concat(warnings,"\n"):sub(1,700) end
    end)
    auditBtn.Position=UDim2.new(0,12,1,-40); auditBtn.Size=UDim2.new(1,-24,0,30)
end

------------------------------------------------------------------ STAGE 5: NOVA emotes, media favorites/recents, settings backup and sound macros
-- Roblox emotes are invoked only when the current Humanoid exposes PlayEmote.
do
    addInfoCard(emotesS,"NOVA EMOTES","Play avatar emotes supported by your current Roblox character. Availability depends on your avatar/game.",76)
    local emoteCard=card(emotesS,"EMOTE LIBRARY","Search, play and save built-in avatar emotes.",154)
    local query=uiInput(emoteCard,"Search emotes (wave, cheer, laugh, dance...)",""); query.Position=UDim2.fromOffset(12,48)
    local status=uiLabel(emoteCard,"Ready • emotes are local requests to your current Humanoid.",22,10,C.muted); status.Position=UDim2.new(0,12,1,-24)
    local holder=make("Frame",{BackgroundTransparency=1,Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y},emotesS); list(holder,6)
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
                local fav=uiAction(row,table.find(S.emoteFavorites,name) and "★" or "☆",.22,function()
                    local at=table.find(S.emoteFavorites,name)
                    if at then table.remove(S.emoteFavorites,at) else table.insert(S.emoteFavorites,name) end
                    saveSoon(); renderEmotes()
                end); fav.Position=UDim2.new(.73,0,4,0); fav.Size=UDim2.new(.24,-4,1,-8)
            end
        end
        if count==0 then uiLabel(holder,"No matching emotes.",28,11,C.muted) end
    end
    track(query:GetPropertyChangedSignal("Text"):Connect(renderEmotes)); renderEmotes()
    local recentCard=card(emotesS,"RECENT EMOTES","Your latest emote selections are saved in settings.",72)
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
        return {"language","textureEnabled","textureStrength","animations","compact","notifications","glow","lowEffects","accent","theme","nexusTheme","novaTheme","mode","modePageNexus","modePageNova","backgroundAsset","dockSide","dockPreference","dockOffset","uiTransparency","uiScale","blur","cornerRadius","borderThickness","animationSpeed","font","reduceEffects","themeSoundEnabled","themeSoundVolume","themeSoundIds","deathSoundEnabled","deathSoundId","openverseFavorites","openverseRecent","openverseFavoriteDetails","emoteFavorites","emoteRecent"}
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
        saveSettings(); toast("Settings imported. Reopen the UI to refresh all controls.","ok")
    end)
end

-- Theme-aware click audio. Sound IDs are intentionally blank until the owner supplies
-- Roblox audio assets they are allowed to use; Openverse URLs cannot be SoundId values.
local soundSettings={enabled=false,volume=.35,ids={
    Golden=GOLDEN_CLICK_SOUND_ID, Phoenix=PHOENIX_CLICK_SOUND_ID,
    Carbon=CARBON_CLICK_SOUND_ID, Neon=NEON_CLICK_SOUND_ID
}}
if type(S.themeSoundIds)=="table" then
    for name,id in pairs(S.themeSoundIds) do if type(id)=="string" then soundSettings.ids[name]=id end end
end
soundSettings.enabled=S.themeSoundEnabled==true
soundSettings.volume=math.clamp(tonumber(S.themeSoundVolume) or .35,0,1)
do
    local soundCard=card(novaLabS,"THEME AUDIO ENGINE","Optional click sounds. Add your own permitted Roblox audio asset IDs in soundSettings.ids.",150)
    local stateLabel=uiLabel(soundCard,"Sound: OFF • no audio asset configured",24,11,C.muted); stateLabel.Position=UDim2.fromOffset(12,48)
    local soundIdBox=uiInput(soundCard,"Roblox audio asset ID", ""); soundIdBox.Position=UDim2.fromOffset(12,76)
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
    local macroCard=card(novaLabS,"EVENT SOUND MACRO","Play a permitted Roblox audio asset when a player character death is observed by your client.",132)
    local idBox=uiInput(macroCard,"Roblox audio asset ID for death event",S.deathSoundId); idBox.Position=UDim2.fromOffset(12,48)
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
    addInfoCard(openverseS,"OPENVERSE MEDIA","Search openly licensed images and audio. Review each license and attribution. Roblox requires uploaded Roblox asset IDs for in-game use.",82)
    local mediaType="images"
    local searchCard=card(openverseS,"MEDIA SEARCH","Choose images or audio, then search Openverse.",174)
    local queryBox=uiInput(searchCard,"Search Openverse (e.g. ambient, piano, space)", ""); queryBox.Position=UDim2.fromOffset(12,48)
    local mediaRow=make("Frame",{BackgroundTransparency=1,Position=UDim2.fromOffset(12,88),Size=UDim2.new(1,-24,0,30)},searchCard); list(mediaRow,7,Enum.FillDirection.Horizontal)
    uiAction(mediaRow,"IMAGES",.32,function() mediaType="images"; toast("Openverse image search selected","info") end)
    uiAction(mediaRow,"AUDIO",.32,function() mediaType="audio"; toast("Openverse audio search selected","info") end)
    local status=uiLabel(searchCard,"Ready • anonymous public search; optional token configured at file top.",20,11,C.muted); status.Position=UDim2.new(0,12,1,-22)
    local resultsHolder=make("Frame",{BackgroundTransparency=1,Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y},openverseS); list(resultsHolder,7)
    local currentPage=1; local busy=false
    S.openverseFavorites=type(S.openverseFavorites)=="table" and S.openverseFavorites or {}
    S.openverseRecent=type(S.openverseRecent)=="table" and S.openverseRecent or {}
    S.openverseFavoriteDetails=type(S.openverseFavoriteDetails)=="table" and S.openverseFavoriteDetails or {}
    local function clearResults() for _,v in ipairs(resultsHolder:GetChildren()) do if v:IsA("Frame") then v:Destroy() end end end
    local function doSearch(nextPage)
        local q=trim(queryBox.Text); if q=="" then toast("Enter a search term","warn"); return end
        if busy then return end
        if not nextPage then currentPage=1 end
        busy=true; status.Text="Searching Openverse "..mediaType.."..."
        task.spawn(function()
            local url="https://api.openverse.org/v1/"..mediaType.."/?q="..urlEncode(q).."&page="..currentPage.."&page_size=10"
            local ok,body=openverseGet(url)
            if not alive then return end
            if not ok then status.Text="Openverse request failed: "..short(body,100); busy=false; return end
            local decoded,data=pcall(function() return HttpService:JSONDecode(body) end)
            if not decoded or type(data)~="table" or type(data.results)~="table" then status.Text="Invalid Openverse response"; busy=false; return end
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
                    table.insert(S.openverseRecent,1,{id=tostring(item.id or ""),title=tostring(item.title or ""),url=urlValue,media=mediaType}); while #S.openverseRecent>20 do table.remove(S.openverseRecent) end; saveSoon()
                    local fn=setclipboard or toclipboard
                    if type(fn)=="function" then local copied=pcall(fn,urlValue); toast(copied and "Media URL copied" or "Clipboard failed",copied and "ok" or "warn")
                    else toast("Clipboard API unavailable","warn") end
                end); copy.Position=UDim2.new(0,10,1,-30); copy.Size=UDim2.new(.32,-6,0,24)
                local attr=uiAction(row,"ATTRIBUTION",.32,function()
                    local textValue=("Title: %s\nCreator: %s\nLicense: %s\nSource: %s"):format(tostring(item.title or ""),creator,license,source)
                    local fn=setclipboard or toclipboard
                    if type(fn)=="function" then pcall(fn,textValue); toast("Attribution copied","ok") else toast("Clipboard API unavailable","warn") end
                end); attr.Position=UDim2.new(.34,0,1,-30); attr.Size=UDim2.new(.32,-6,0,24)
                local fav; fav=uiAction(row,table.find(S.openverseFavorites,tostring(item.id or "")) and "SAVED ★" or "SAVE ☆",.32,function()
                    local key=tostring(item.id or item.url or ""); local at=table.find(S.openverseFavorites,key)
                    if at then table.remove(S.openverseFavorites,at); S.openverseFavoriteDetails[key]=nil else table.insert(S.openverseFavorites,key); S.openverseFavoriteDetails[key]={id=key,title=tostring(item.title or "Untitled"),url=urlValue,media=mediaType,license=license,creator=creator} end
                    table.insert(S.openverseRecent,1,{id=key,title=tostring(item.title or ""),url=urlValue,media=mediaType}); while #S.openverseRecent>20 do table.remove(S.openverseRecent) end
                    saveSoon(); fav.Text=at and "SAVE ☆" or "SAVED ★"
                end); fav.Position=UDim2.new(.68,0,1,-30); fav.Size=UDim2.new(.32,-10,0,24)
            end
            status.Text=tostring(#data.results).." results • page "..currentPage.." • saved "..#S.openverseFavorites.." • recent "..#S.openverseRecent
            busy=false
        end)
    end
    local searchButton=uiAction(searchCard,"SEARCH",1,function() doSearch(false) end)
    searchButton.Position=UDim2.fromOffset(12,124); searchButton.Size=UDim2.new(1,-24,0,26)
    uiAction(openverseS,"NEXT RESULTS",1,function() currentPage+=1; doSearch(true) end)
    local soundPresets=card(openverseS,"SOUND STYLE PRESETS","Tap a profile to search Openverse audio. Review the license and upload permitted audio to Roblox before using it in-game.",156)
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
    local assetCard=card(openverseS,"APPLY ROBLOX ASSET","Openverse web URLs cannot be assigned directly. Upload permitted media to Roblox, then enter its numeric asset ID here.",128)
    local assetBox=uiInput(assetCard,"Numeric Roblox image/audio asset ID",""); assetBox.Position=UDim2.fromOffset(12,48)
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
    local historyCard=card(openverseS,"SAVED & RECENT MEDIA","Favorites and recent Openverse selections are stored locally in your UI settings.",116)
    local historyText=uiLabel(historyCard,"",60,10,C.muted); historyText.Position=UDim2.fromOffset(12,46)
    local function refreshMediaHistory()
        local lines={}
        for _,key in ipairs(S.openverseFavorites) do local v=S.openverseFavoriteDetails[key]; lines[#lines+1]="★ "..tostring(v and v.title or key) end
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
    addInfoCard(rivalsS,"RIVALS • UNIVERSAL TOOLKIT","Unlocked tools operate locally on this interface and do not modify game mechanics.",72)
    local builder=card(rivalsS,"UI BUILDER","Create a simple local panel preview.",92)
    uiAction(builder,"CREATE SAMPLE PANEL",1,function()
        local sample=make("Frame",{Size=UDim2.new(1,-24,0,62),BackgroundColor3=C.panel,BorderSizePixel=0,LayoutOrder=nextOrder()},rivalsS); round(sample,9); accentStroke(sample,.35,1)
        uiLabel(sample,"CUSTOM UI PANEL • local preview",46,13,C.text).Position=UDim2.fromOffset(12,12)
    end).Position=UDim2.fromOffset(12,48)
    local paletteCard=card(rivalsS,"COLOR ENGINE","Generate a small palette from the selected accent.",100)
    uiAction(paletteCard,"GENERATE PALETTE",1,function()
        local colors={C.accent,C.accent:Lerp(Color3.new(1,1,1),.25),C.accent:Lerp(Color3.new(0,0,0),.25),C.panel}
        local txt={}; for _,c in ipairs(colors) do txt[#txt+1]=("#%02X%02X%02X"):format(math.floor(c.R*255),math.floor(c.G*255),math.floor(c.B*255)) end
        local fn=setclipboard or toclipboard; if type(fn)=="function" then pcall(fn,table.concat(txt,"\n")) end
        toast("Palette generated"..(type(fn)=="function" and " and copied" or ""), "ok")
    end).Position=UDim2.fromOffset(12,48)
    local fpsCard=card(rivalsS,"FPS MONITOR","Live client frame-rate estimate.",80)
    local fpsLabel=uiLabel(fpsCard,"FPS: measuring...",24,13,C.accent); fpsLabel.Position=UDim2.fromOffset(12,48)
    local fpsElapsed,fpsFrames=0,0
    track(RunService.RenderStepped:Connect(function(dt)
        if not alive or not fpsLabel.Parent or not fpsCard.Visible then return end
        fpsElapsed+=dt; fpsFrames+=1
        if fpsElapsed>=1 then fpsLabel.Text=("FPS: %d"):format(math.floor(fpsFrames/fpsElapsed+.5)); fpsElapsed=0; fpsFrames=0 end
    end))
    local organizer=card(rivalsS,"WORKSPACE ORGANIZER","Save a named local workspace note in settings.",112)
    local noteBox=uiInput(organizer,"Workspace note",S.rivalsWorkspaceNote or ""); noteBox.Position=UDim2.fromOffset(12,48)
    uiAction(organizer,"SAVE NOTE",1,function() S.rivalsWorkspaceNote=short(noteBox.Text,160); saveSoon(); toast("Workspace note saved","ok") end).Position=UDim2.new(0,12,1,-40)
    local quick=card(rivalsS,"QUICK ACTIONS","Jump to existing product sections.",100)
    local quickRow=make("Frame",{BackgroundTransparency=1,Position=UDim2.fromOffset(12,48),Size=UDim2.new(1,-24,0,32)},quick); list(quickRow,5,Enum.FillDirection.Horizontal)
    for _,dest in ipairs({"Home","NOVA Creator","NOVA LAB","OPENVERSE"}) do uiAction(quickRow,dest,.24,function() switch(dest) end) end
    local template=card(rivalsS,"SCRIPT TEMPLATE STUDIO","Creates a harmless starter template for editing; it does not execute code.",145)
    local templateOut=make("TextBox",{Position=UDim2.fromOffset(12,48),Size=UDim2.new(1,-24,0,58),BackgroundColor3=C.panel,
        Text="-- Local Luau template\nlocal function main()\n    print(\"Hello from NEXUS NOVA\")\nend\n\nmain()",
        TextColor3=C.text,Font=Enum.Font.Code,TextSize=11,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,
        TextYAlignment=Enum.TextYAlignment.Top,ClearTextOnFocus=false,MultiLine=true},template); round(templateOut,8); pad(templateOut,7,7,5,5)
    uiAction(template,"COPY TEMPLATE",1,function() local fn=setclipboard or toclipboard; if type(fn)=="function" then pcall(fn,templateOut.Text); toast("Template copied","ok") else toast("Clipboard API unavailable","warn") end end).Position=UDim2.new(0,12,1,-38)
    local inspector=card(rivalsS,"UI INSPECTOR","Count visible GUI objects and report the active window size.",82)
    local inspectOut=uiLabel(inspector,"Not inspected yet.",24,11,C.muted); inspectOut.Position=UDim2.fromOffset(12,48)
    uiAction(inspector,"INSPECT GUI",1,function()
        local count=0; for _,o in ipairs(gui:GetDescendants()) do if o:IsA("GuiObject") and o.Visible then count+=1 end end
        inspectOut.Text=("Visible GuiObjects: %d • window: %dx%d"):format(count,root.AbsoluteSize.X,root.AbsoluteSize.Y)
    end).Position=UDim2.new(0,12,1,-36)
end

-- Home unlock panel. Client-side phrase is a convenience gate, not secure authentication.
do
    local unlock=card(homeS,"UNLOCK HIDDEN FEATURES","Enter the local feature phrase to reveal the RIVALS tab.",104)
    local codeBox=uiInput(unlock,"Access phrase", ""); codeBox.Position=UDim2.fromOffset(12,48)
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

-- Multilingual startup overlay; the existing main UI remains the single application.
do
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
        local tw=TweenService:Create(overlay,TweenInfo.new(.22),{BackgroundTransparency=1}); tw:Play()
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
local STASH_FILE="NEXUS_X_NOVA_stash.json"
local stashData={folders={"General"},scripts={},autostart={}}
local function stashRead()
    if type(isfile)~="function" or type(readfile)~="function" then return end
    pcall(function() if isfile(STASH_FILE) then local d=HttpService:JSONDecode(readfile(STASH_FILE)); if type(d)=="table" then
        if type(d.folders)=="table" then stashData.folders=d.folders end
        if type(d.scripts)=="table" then stashData.scripts=d.scripts end
        if type(d.autostart)=="table" then stashData.autostart=d.autostart end
    end end end)
end
local function stashWrite()
    if type(writefile)~="function" then toast("File saving is unavailable","error"); return false end
    local ok=pcall(function() writefile(STASH_FILE,HttpService:JSONEncode(stashData)) end)
    if not ok then toast("Could not save Stash","error") end
    return ok
end
stashRead()
do
    card(stashS,"Stash • My scripts","Save your own Luau snippets, organize them, and manage auto-start entries",70)
    local nameBox=make("TextBox",{LayoutOrder=2,Size=UDim2.new(1,0,0,36),BackgroundColor3=C.panel,Text="",PlaceholderText="Script name",TextColor3=C.text,PlaceholderColor3=C.muted,Font=Enum.Font.Gotham,TextSize=12,ClearTextOnFocus=false,BorderSizePixel=0},stashS); round(nameBox,8)
    local folderBox=make("TextBox",{LayoutOrder=3,Size=UDim2.new(1,0,0,34),BackgroundColor3=C.panel,Text="General",PlaceholderText="Folder",TextColor3=C.text,PlaceholderColor3=C.muted,Font=Enum.Font.Gotham,TextSize=12,ClearTextOnFocus=false,BorderSizePixel=0},stashS); round(folderBox,8)
    local codeBox=make("TextBox",{LayoutOrder=4,Size=UDim2.new(1,0,0,150),BackgroundColor3=C.panel,Text="",PlaceholderText="Paste your Luau code here",TextColor3=C.text,PlaceholderColor3=C.muted,Font=Enum.Font.Code,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,TextWrapped=false,ClearTextOnFocus=false,MultiLine=true,BorderSizePixel=0},stashS); round(codeBox,8); pad(codeBox,8,8,7,7)
    local actionRow=make("Frame",{LayoutOrder=5,Size=UDim2.new(1,0,0,36),BackgroundTransparency=1},stashS); list(actionRow,6,Enum.FillDirection.Horizontal)
    local saveBtn=button(actionRow,"SAVE",UDim2.new(.32,-4,0,34),nil,C.accent,11)
    local folderBtn=button(actionRow,"NEW FOLDER",UDim2.new(.32,-4,0,34),nil,C.tile,10)
    local clearBtn=button(actionRow,"CLEAR",UDim2.new(.32,-4,0,34),nil,C.tile,10)
    local autoLabel=make("TextLabel",{LayoutOrder=6,Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1,Text="Auto-start list: empty (manual confirmation required)",TextColor3=C.muted,Font=Enum.Font.Gotham,TextSize=11,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left},stashS)
    local stashList=make("Frame",{LayoutOrder=7,Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1},stashS); list(stashList,7)
    local function refreshStash()
        for _,v in ipairs(stashList:GetChildren()) do forgetCard(v); v:Destroy() end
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
                auto.Activated:Connect(function() stashData.autostart[item.name]=not stashData.autostart[item.name] or nil; stashWrite(); refreshStash() end)
                del.Activated:Connect(function() table.remove(stashData.scripts,i); stashData.autostart[item.name]=nil; stashWrite(); refreshStash() end)
            end
        end
    end
    saveBtn.Activated:Connect(function()
        local n=trim(nameBox.Text); local code=codeBox.Text
        if n=="" or trim(code)=="" then toast("Enter a name and code","warn"); return end
        local found=false; for _,it in ipairs(stashData.scripts) do if it.name==n then it.code=code; it.folder=trim(folderBox.Text)~="" and trim(folderBox.Text) or "General"; found=true end end
        if not found then table.insert(stashData.scripts,{name=n,code=code,folder=trim(folderBox.Text)~="" and trim(folderBox.Text) or "General"}) end
        stashWrite(); refreshStash(); toast("Saved to Stash","ok")
    end)
    folderBtn.Activated:Connect(function() local f=trim(folderBox.Text); if f=="" then toast("Enter a folder name","warn"); return end
        for _,v in ipairs(stashData.folders) do if v==f then toast("Folder already exists","info"); return end end
        table.insert(stashData.folders,f); stashWrite(); toast("Folder created","ok") end)
    clearBtn.Activated:Connect(function() nameBox.Text=""; codeBox.Text=""; toast("Editor cleared","info") end)
    refreshStash()
end

-- Console: bounded log view, guarded LogService subscription, runner and game diagnostics.
do
    card(consoleS,"Console • Logs & runner","Local diagnostics and a manual Luau runner. Nothing runs automatically.",68)
    local logHolder=make("Frame",{LayoutOrder=2,Size=UDim2.new(1,0,0,150),BackgroundColor3=C.panel,BorderSizePixel=0},consoleS); round(logHolder,9)
    local logScroll2=make("ScrollingFrame",{Size=UDim2.new(1,-8,1,-8),Position=UDim2.fromOffset(4,4),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y},logHolder); list(logScroll2,3)
    local consoleLines={}; local function consoleLog(message,kind)
        local color=kind==Enum.MessageType.MessageError and C.error or (kind==Enum.MessageType.MessageWarning and C.warn or C.text)
        local label=make("TextLabel",{Size=UDim2.new(1,-5,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,Font=Enum.Font.Code,TextSize=10,TextColor3=color,Text=tostring(message)},logScroll2)
        consoleLines[#consoleLines+1]=label
        while #consoleLines>120 do local old=table.remove(consoleLines,1); if old then old:Destroy() end end
    end
    local logServiceOk,logService=pcall(function() return game:GetService("LogService") end)
    if logServiceOk and logService then
        local ok,conn=pcall(function() return logService.MessageOut:Connect(function(message,messageType) if alive then consoleLog(message,messageType) end end) end)
        if ok and conn then track(conn) end
    end
    local logActions=make("Frame",{LayoutOrder=3,Size=UDim2.new(1,0,0,34),BackgroundTransparency=1},consoleS); list(logActions,6,Enum.FillDirection.Horizontal)
    local clearLog=button(logActions,"CLEAR LOG",UDim2.new(.48,0,0,32),nil,C.tile,10)
    local copyLog=button(logActions,"COPY LOG",UDim2.new(.48,0,0,32),nil,C.tile,10)
    clearLog.Activated:Connect(function() for _,v in ipairs(consoleLines) do if v then v:Destroy() end end; table.clear(consoleLines) end)
    copyLog.Activated:Connect(function() local out={}; for _,v in ipairs(consoleLines) do if v and v.Parent then out[#out+1]=v.Text end end
        if type(setclipboard)=="function" then local ok=pcall(setclipboard,table.concat(out,"\n")); toast(ok and "Console copied" or "Copy failed",ok and "ok" or "error") else toast("Clipboard unavailable","warn") end end)
    local runner=make("TextBox",{LayoutOrder=4,Size=UDim2.new(1,0,0,112),BackgroundColor3=C.panel,Text="",PlaceholderText="Enter Luau code to run manually",TextColor3=C.text,PlaceholderColor3=C.muted,Font=Enum.Font.Code,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,TextWrapped=false,ClearTextOnFocus=false,MultiLine=true,BorderSizePixel=0},consoleS); round(runner,8); pad(runner,8,8,7,7)
    local runBtn=button(consoleS,"RUN CODE",UDim2.new(1,0,0,36),nil,C.accent,12); runBtn.LayoutOrder=5
    local historyLabel=make("TextLabel",{LayoutOrder=6,Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1,Text="History: empty",TextColor3=C.muted,Font=Enum.Font.Code,TextSize=10,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left},consoleS)
    local history={}; runBtn.Activated:Connect(function()
        local code=runner.Text; if trim(code)=="" then toast("Enter code first","warn"); return end
        table.insert(history,1,code); while #history>10 do table.remove(history) end
        historyLabel.Text="History:\n"..table.concat((function() local t={} for i,v in ipairs(history) do t[i]=i..") "..short(v,70) end return t end)(),"\n")
        if type(loadstring)~="function" then consoleLog("loadstring unavailable",Enum.MessageType.MessageError); toast("loadstring unavailable","error"); return end
        local ok,fn,compileErr=pcall(loadstring,code)
        if not ok or type(fn)~="function" then consoleLog("Compile error: "..tostring(compileErr or fn),Enum.MessageType.MessageError); toast("Compile error","error"); return end
        local ran,err=pcall(fn); if ran then consoleLog("Execution completed",Enum.MessageType.MessageOutput); toast("Code ran","ok") else consoleLog("Runtime error: "..tostring(err),Enum.MessageType.MessageError); toast("Runtime error","error") end
    end)
    local info=make("TextLabel",{LayoutOrder=7,Size=UDim2.new(1,0,0,46),BackgroundColor3=C.panel,TextColor3=C.muted,Font=Enum.Font.Code,TextSize=11,TextWrapped=true,Text="Game info: loading…",BorderSizePixel=0},consoleS); round(info,8)
    local frames=0; local fps=0; local elapsed=0
    track(RunService.Heartbeat:Connect(function(dt) if not alive or not info.Parent then return end; frames+=1; elapsed+=dt
        if elapsed>=1 then fps=frames/elapsed; frames=0; elapsed=0
            local ping="--"; pcall(function() ping=tostring(math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())).." ms" end)
            info.Text=string.format("PlaceId: %s  •  Players: %d/%d  •  FPS: %d  •  Ping: %s",tostring(game.PlaceId),#Players:GetPlayers(),Players.MaxPlayers,math.floor(fps),ping)
        end
    end))
end

-- Mode switching keeps one shared UI/data model and swaps the navigation set.
local modeNexusTabs = {Home=true, Library=true, Trends=true, Performance=true, Settings=true, ["SMART FIX"]=true, Log=true, Stash=true, Console=true,
    ["RBX Scripts"]=true, Collections=true}
local modeNovaTabs = {Home=true, Settings=true, Collections=true, Visuals=true, ["Walk FX"]=true, ["World FX"]=true, ["OPENVERSE"]=true, ["Nova Emotes"]=true, ["NOVA Creator"]=true,
    ["NOVA Tools"]=true, ["NOVA CREATOR TUTORIAL"]=true, ["NOVA LAB"]=true, Log=true, RIVALS=S.rivalsUnlocked==true}
local modeTransitionToken = 0
local activeModeOverlay
local function applyMode(mode, animate)
    modeTransitionToken += 1
    local myModeToken = modeTransitionToken
    if activeModeOverlay and activeModeOverlay.Parent then activeModeOverlay:Destroy() end
    activeModeOverlay = nil
    local previousMode = S.mode
    local nextMode = mode == "NOVA" and "NOVA" or "NEXUS"
    if nextMode == "NEXUS" and stopNovaFxForMode then pcall(stopNovaFxForMode) end
    if previousMode == nextMode and animate then return end
    local remembered = nextMode == "NOVA" and S.modePageNova or S.modePageNexus
    modeNovaTabs.RIVALS = S.rivalsUnlocked == true
    local allowed = nextMode == "NOVA" and modeNovaTabs or modeNexusTabs
    S.mode = nextMode
    for name, item in pairs(tabs) do item.btn.Visible = allowed[name] == true end
    if nextMode == "NOVA" then
        applyNovaTheme(S.novaTheme)
    else
        setTheme(S.nexusTheme or novaOriginalTheme or 1)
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
        activeModeOverlay = overlay
        local left = make("Frame", {BackgroundColor3=C.panel, BorderSizePixel=0, Size=UDim2.new(.5,0,1,0),
            Position=UDim2.new(-.5,0,0,0), ZIndex=81}, overlay)
        local right = make("Frame", {BackgroundColor3=C.panel, BorderSizePixel=0, Size=UDim2.new(.5,0,1,0),
            Position=UDim2.new(1,0,0,0), ZIndex=81}, overlay)
        local inLeft = TweenService:Create(left, TweenInfo.new(.16, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {Position=UDim2.new(0,0,0,0)})
        local inRight = TweenService:Create(right, TweenInfo.new(.16, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {Position=UDim2.new(.5,0,0,0)})
        inLeft:Play(); inRight:Play()
        task.delay(.17, function()
            if not alive or myModeToken ~= modeTransitionToken or not overlay.Parent then return end
            switch(remembered)
            local outLeft = TweenService:Create(left, TweenInfo.new(.2, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {Position=UDim2.new(-.5,0,0,0)})
            local outRight = TweenService:Create(right, TweenInfo.new(.2, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {Position=UDim2.new(1,0,0,0)})
            outLeft:Play(); outRight:Play()
            task.delay(.22, function()
                if overlay.Parent then overlay:Destroy() end
                if activeModeOverlay == overlay then activeModeOverlay=nil end
            end)
        end)
        winScale.Scale = .97
        tween(winScale, .32, {Scale=1}, Enum.EasingStyle.Back)
        root.Rotation = nextMode == "NOVA" and -1 or 1
        tween(root, .3, {Rotation=0}, Enum.EasingStyle.Quart)
    else
        switch(remembered)
    end
    refreshTabs()
    saveSoon()
end
modeBtn.Activated:Connect(function() applyMode("NEXUS", true) end)
modeNovaBtn.Activated:Connect(function() applyMode("NOVA", true) end)

-- Edge dock: collapse off-screen to a narrow handle and restore with a tap.
local dockHandle = button(gui, "›", UDim2.new(0, 26, 0, 112), UDim2.new(0, 0, .5, -56), C.accent, 14)
dockHandle.Visible = false
dockHandle.ZIndex = 100
local docked = false
local dockDragState
local function setDocked(value)
    docked = value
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
        task.delay(.36,function() if docked then root.Visible=false end end)
    else
        root.Visible=true; root.Position = S.dockSide == "left" and UDim2.new(-.43,0,.5,0) or UDim2.new(1.43,0,.5,0)
        tween(root,.35,{Position=UDim2.fromScale(.5,.5)},Enum.EasingStyle.Quint)
        dockHandle.Visible=false
    end
    saveSoon()
end
dockBtn.Activated:Connect(function() setDocked(true) end)
dockHandle.Activated:Connect(function() if not dockDragState or not dockDragState.moved then setDocked(false) end end)

------------------------------------------------------------------ LOG page
do
    local row = make("Frame", {LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1}, logScroll)
    make("TextLabel", {BackgroundTransparency = 1, Size = UDim2.new(1, -90, 1, 0), Text = "Event log", TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left}, row)
    local clear = button(row, "Clear", UDim2.new(0, 80, 0, 30), UDim2.new(1, -80, 0, 2), C.panel, 12)
    clear.Activated:Connect(function()
        for _, l in ipairs(logItems) do l:Destroy() end
        table.clear(logItems)
    end)
end

------------------------------------------------------------------ tabs
tab("Home", ""); tab("Library", ""); tab("Trends", ""); tab("Performance", ""); tab("Settings", ""); tab("SMART FIX", ""); tab("Log", "")
tab("NOVA Creator", ""); tab("Collections", ""); tab("Visuals", ""); tab("Walk FX", ""); tab("World FX", ""); tab("Nova Emotes", ""); tab("RBX Scripts", ""); tab("NOVA Tools", "")
tab("NOVA CREATOR TUTORIAL", ""); tab("NOVA LAB", ""); tab("OPENVERSE", ""); tab("Stash", ""); tab("Console", "")

-- Stage 4 page labels: translated tab captions for the two new NOVA pages.
local stage4TabNames={
 EN={ ["Walk FX"]="Walk FX",["World FX"]="World FX" },
 RU={ ["Walk FX"]="Эффекты ходьбы",["World FX"]="Эффекты мира" },
 UK={ ["Walk FX"]="Ефекти ходьби",["World FX"]="Ефекти світу" },
 ES={ ["Walk FX"]="Efectos al andar",["World FX"]="Efectos del mundo" },
 FR={ ["Walk FX"]="Effets de marche",["World FX"]="Effets du monde" },
 DE={ ["Walk FX"]="Geh-Effekte",["World FX"]="Welteffekte" },
 PT={ ["Walk FX"]="Efeitos ao andar",["World FX"]="Efeitos do mundo" },
 TR={ ["Walk FX"]="Yürüme efektleri",["World FX"]="Dünya efektleri" }
}

-- Stage 5 labels for the new NOVA page.
local stage5TabNames={
 EN={ ["Nova Emotes"]="Nova Emotes" },
 RU={ ["Nova Emotes"]="Эмоции Nova" },
 UK={ ["Nova Emotes"]="Емоції Nova" },
 ES={ ["Nova Emotes"]="Emotes Nova" },
 FR={ ["Nova Emotes"]="Emotes Nova" },
 DE={ ["Nova Emotes"]="Nova-Emotes" },
 PT={ ["Nova Emotes"]="Emotes Nova" },
 TR={ ["Nova Emotes"]="Nova Duyguları" }
}

onAccent(refreshTabs)

-- Attach one bounded theme-aware click listener to each existing button.
local function playThemeClick()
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
    if object:IsA("TextButton") then track(object.Activated:Connect(playThemeClick)) end
end

-- Responsive layout: keep the header, navigation and content separated on narrow screens.
local function updateThemeGrid()
    if not themeCard or not themeHolder or not themeGrid then return end
    local width = math.max(100, themeHolder.AbsoluteSize.X)
    local columns = math.clamp(math.floor((width + 7) / 111), 1, 4)
    local cellWidth = math.floor((width - (columns - 1) * 7) / columns)
    themeGrid.CellSize = UDim2.new(0, cellWidth, 0, 34)
    local rows = math.ceil(#THEMES / columns)
    local contentHeight = rows * 34 + math.max(0, rows - 1) * 7
    themeHolder.Size = UDim2.new(1, -26, 0, contentHeight)
    themeCard.Size = UDim2.new(1, 0, 0, contentHeight + 62)
end

local function updateResponsiveLayout()
    if not root.Parent then return end
    local narrow = root.AbsoluteSize.X < 520
    local sideW = narrow and 96 or 104
    sidebar.Size = UDim2.new(0, sideW, 1, 0)
    pagesFrame.Position = UDim2.new(0, sideW + 12, 0, 0)
    pagesFrame.Size = UDim2.new(1, -(sideW + 12), 1, 0)
    versionLabel.Visible = not narrow
    brand.TextSize = narrow and 19 or 22
    for _, item in pairs(tabs) do
        item.btn.TextSize = narrow and 11 or 12
    end
    task.defer(updateThemeGrid)
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateResponsiveLayout)
task.defer(updateResponsiveLayout)

------------------------------------------------------------------ dragging
local function draggable(handle, target)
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
    local dockDrag = draggable(dockHandle, dockHandle)
    dockDragState = dockDrag
    track(UserInputService.InputEnded:Connect(function(input)
        if not docked then return end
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
local mini = button(gui, "N", UDim2.new(0, 56, 0, 56), UDim2.fromScale(.92, .78), C.accent, 24)
mini.AnchorPoint = Vector2.new(.5, .5); mini.Visible = false
do
    local c = mini:FindFirstChildOfClass("UICorner"); if c then c.CornerRadius = UDim.new(1, 0) end
    accentStroke(mini, .3, 1.5)
    onAccent(function() paint(mini, C.accent) end)
end

local isOpen = true
local function setOpen(v)
    isOpen = v
    if v then
        if docked then setDocked(false) end
        mini.Visible = false; root.Visible = true
        if S.animations and not S.lowEffects then winScale.Scale = .92 end
        tween(winScale, .3, {Scale = 1}, Enum.EasingStyle.Back)
    else
        mini.Visible = true
        if S.animations and not S.lowEffects then
            tween(winScale, .18, {Scale = .92}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
            task.delay(.18, function() if not isOpen and alive then root.Visible = false end end)
        else
            root.Visible = false
        end
    end
end

minBtn.Activated:Connect(function() setOpen(false) end)
local miniDrag = draggable(mini, mini)
mini.Activated:Connect(function() if not miniDrag.moved then setOpen(true) end end)
draggable(header, root)

do -- close needs a second tap
    local armed = false
    closeBtn.Activated:Connect(function()
        if armed then
            if S.animations and not S.lowEffects then
                tween(winScale,.18,{Scale=.82},Enum.EasingStyle.Quart,Enum.EasingDirection.In)
                tween(root,.18,{Rotation=3},Enum.EasingStyle.Quad,Enum.EasingDirection.In)
                task.delay(.2,function() if alive then cleanup() end end)
            else
                cleanup()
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
    if input.KeyCode == Enum.KeyCode.RightShift then setOpen(not isOpen) end
end))

------------------------------------------------------------------ stage 2: localization dictionary + native theme textures
-- The language table is key-based; UI strings can be registered through L(key).
local LANG = {
 EN={language="Language",texture="Texture overlay",textureStrength="Texture strength",settings="Settings",nexus="Nexus",nova="Nova",home="Home",library="Library",trends="Trends",performance="Performance",collections="Collections",visuals="Visuals",reset="Reset",back="Back",simple="Simple",advanced="Advanced"},
 RU={language="Язык",texture="Текстура интерфейса",textureStrength="Сила текстуры",settings="Настройки",nexus="Нексус",nova="Нова",home="Главная",library="Библиотека",trends="Тренды",performance="Производительность",collections="Коллекции",visuals="Визуалы",reset="Сбросить",back="Назад",simple="Простой",advanced="Продвинутый"},
 UK={language="Мова",texture="Текстура інтерфейсу",textureStrength="Сила текстури",settings="Налаштування",nexus="Nexus",nova="Nova",home="Головна",library="Бібліотека",trends="Тренди",performance="Продуктивність",collections="Колекції",visuals="Візуали",reset="Скинути",back="Назад",simple="Простий",advanced="Просунутий"},
 ES={language="Idioma",texture="Textura de interfaz",textureStrength="Intensidad de textura",settings="Ajustes",nexus="Nexus",nova="Nova",home="Inicio",library="Biblioteca",trends="Tendencias",performance="Rendimiento",collections="Colecciones",visuals="Visuales",reset="Restablecer",back="Atrás",simple="Simple",advanced="Avanzado"},
 FR={language="Langue",texture="Texture de l’interface",textureStrength="Intensité de texture",settings="Paramètres",nexus="Nexus",nova="Nova",home="Accueil",library="Bibliothèque",trends="Tendances",performance="Performances",collections="Collections",visuals="Visuels",reset="Réinitialiser",back="Retour",simple="Simple",advanced="Avancé"},
 DE={language="Sprache",texture="Oberflächentextur",textureStrength="Texturstärke",settings="Einstellungen",nexus="Nexus",nova="Nova",home="Startseite",library="Bibliothek",trends="Trends",performance="Leistung",collections="Sammlungen",visuals="Visuals",reset="Zurücksetzen",back="Zurück",simple="Einfach",advanced="Erweitert"},
 PT={language="Idioma",texture="Textura da interface",textureStrength="Força da textura",settings="Configurações",nexus="Nexus",nova="Nova",home="Início",library="Biblioteca",trends="Tendências",performance="Desempenho",collections="Coleções",visuals="Visuais",reset="Redefinir",back="Voltar",simple="Simples",advanced="Avançado"},
 TR={language="Dil",texture="Arayüz dokusu",textureStrength="Doku gücü",settings="Ayarlar",nexus="Nexus",nova="Nova",home="Ana sayfa",library="Kütüphane",trends="Trendler",performance="Performans",collections="Koleksiyonlar",visuals="Görseller",reset="Sıfırla",back="Geri",simple="Basit",advanced="Gelişmiş"}
}
local function L(key)
    local pack=LANG[S.language] or LANG.EN
    return pack[key] or LANG.EN[key] or key
end

-- Live translation pass for the main navigation and commonly used controls.
-- Original text is kept in an attribute so switching languages never translates
-- an already-translated string or damages dynamic labels.
local LIVE_TEXT = {
 EN={Home="Home",Library="Library",Trends="Trends",Performance="Performance",Settings="Settings",["SMART FIX"]="SMART FIX",["NOVA Creator"]="NOVA Creator",Collections="Collections",Visuals="Visuals",["RBX Scripts"]="RBX Scripts",["NOVA Tools"]="NOVA Tools",Log="Log",DOCK="DOCK",RESET="RESET",["DESTROY UI"]="DESTROY UI",["Interface themes"]="Interface themes",["Language / Язык"]="Language",["Texture overlay"]="Texture overlay",["Enable the theme-specific decorative texture"]="Enable the theme-specific decorative texture",["Texture strength"]="Texture strength",["Enter a value from 0 to 0.60"]="Enter a value from 0 to 0.60",About="About",["Simple"]="Simple",["Advanced"]="Advanced"},
 RU={Home="Главная",Library="Библиотека",Trends="Тренды",Performance="Производительность",Settings="Настройки",["SMART FIX"]="Умное исправление",["NOVA Creator"]="Nova Creator",Collections="Коллекции",Visuals="Визуалы",["RBX Scripts"]="RBX Scripts",["NOVA Tools"]="Инструменты Nova",Log="Журнал",DOCK="ПАНЕЛЬ",RESET="СБРОС",["DESTROY UI"]="ЗАКРЫТЬ UI",["Interface themes"]="Темы интерфейса",["Language / Язык"]="Язык",["Texture overlay"]="Текстура интерфейса",["Enable the theme-specific decorative texture"]="Включить декоративную текстуру выбранной темы",["Texture strength"]="Сила текстуры",["Enter a value from 0 to 0.60"]="Укажите значение от 0 до 0,60",About="О программе",Simple="Простой",Advanced="Продвинутый"},
 UK={Home="Головна",Library="Бібліотека",Trends="Тренди",Performance="Продуктивність",Settings="Налаштування",["SMART FIX"]="Розумне виправлення",["NOVA Creator"]="Nova Creator",Collections="Колекції",Visuals="Візуали",["RBX Scripts"]="RBX Scripts",["NOVA Tools"]="Інструменти Nova",Log="Журнал",DOCK="ПАНЕЛЬ",RESET="СКИНУТИ",["DESTROY UI"]="ЗАКРИТИ UI",["Interface themes"]="Теми інтерфейсу",["Language / Язык"]="Мова",["Texture overlay"]="Текстура інтерфейсу",["Enable the theme-specific decorative texture"]="Увімкнути декоративну текстуру вибраної теми",["Texture strength"]="Сила текстури",["Enter a value from 0 to 0.60"]="Вкажіть значення від 0 до 0,60",About="Про програму",Simple="Простий",Advanced="Розширений"},
 ES={Home="Inicio",Library="Biblioteca",Trends="Tendencias",Performance="Rendimiento",Settings="Ajustes",["SMART FIX"]="Reparación inteligente",["NOVA Creator"]="Nova Creator",Collections="Colecciones",Visuals="Visuales",["RBX Scripts"]="Scripts RBX",["NOVA Tools"]="Herramientas Nova",Log="Registro",DOCK="ACCESO",RESET="RESTABLECER",["DESTROY UI"]="CERRAR UI",["Interface themes"]="Temas de interfaz",["Language / Язык"]="Idioma",["Texture overlay"]="Textura de interfaz",["Enable the theme-specific decorative texture"]="Activar la textura decorativa del tema",["Texture strength"]="Intensidad de textura",["Enter a value from 0 to 0.60"]="Introduce un valor de 0 a 0,60",About="Acerca de",Simple="Simple",Advanced="Avanzado"},
 FR={Home="Accueil",Library="Bibliothèque",Trends="Tendances",Performance="Performances",Settings="Paramètres",["SMART FIX"]="Correction intelligente",["NOVA Creator"]="Nova Creator",Collections="Collections",Visuals="Visuels",["RBX Scripts"]="Scripts RBX",["NOVA Tools"]="Outils Nova",Log="Journal",DOCK="DOCK",RESET="RÉINITIALISER",["DESTROY UI"]="FERMER L’UI",["Interface themes"]="Thèmes de l’interface",["Language / Язык"]="Langue",["Texture overlay"]="Texture de l’interface",["Enable the theme-specific decorative texture"]="Activer la texture décorative du thème",["Texture strength"]="Intensité de texture",["Enter a value from 0 to 0.60"]="Saisissez une valeur de 0 à 0,60",About="À propos",Simple="Simple",Advanced="Avancé"},
 DE={Home="Startseite",Library="Bibliothek",Trends="Trends",Performance="Leistung",Settings="Einstellungen",["SMART FIX"]="Intelligente Reparatur",["NOVA Creator"]="Nova Creator",Collections="Sammlungen",Visuals="Visuals",["RBX Scripts"]="RBX-Skripte",["NOVA Tools"]="Nova-Werkzeuge",Log="Protokoll",DOCK="DOCK",RESET="ZURÜCKSETZEN",["DESTROY UI"]="UI SCHLIESSEN",["Interface themes"]="Oberflächenthemen",["Language / Язык"]="Sprache",["Texture overlay"]="Oberflächentextur",["Enable the theme-specific decorative texture"]="Dekorative Textur des Themas aktivieren",["Texture strength"]="Texturstärke",["Enter a value from 0 to 0.60"]="Wert von 0 bis 0,60 eingeben",About="Info",Simple="Einfach",Advanced="Erweitert"},
 PT={Home="Início",Library="Biblioteca",Trends="Tendências",Performance="Desempenho",Settings="Configurações",["SMART FIX"]="Correção inteligente",["NOVA Creator"]="Nova Creator",Collections="Coleções",Visuals="Visuais",["RBX Scripts"]="Scripts RBX",["NOVA Tools"]="Ferramentas Nova",Log="Registro",DOCK="DOCK",RESET="REDEFINIR",["DESTROY UI"]="FECHAR UI",["Interface themes"]="Temas da interface",["Language / Язык"]="Idioma",["Texture overlay"]="Textura da interface",["Enable the theme-specific decorative texture"]="Ativar a textura decorativa do tema",["Texture strength"]="Força da textura",["Enter a value from 0 to 0.60"]="Insira um valor de 0 a 0,60",About="Sobre",Simple="Simples",Advanced="Avançado"},
 TR={Home="Ana sayfa",Library="Kütüphane",Trends="Trendler",Performance="Performans",Settings="Ayarlar",["SMART FIX"]="Akıllı düzeltme",["NOVA Creator"]="Nova Creator",Collections="Koleksiyonlar",Visuals="Görseller",["RBX Scripts"]="RBX Scriptleri",["NOVA Tools"]="Nova araçları",Log="Kayıtlar",DOCK="DOCK",RESET="SIFIRLA",["DESTROY UI"]="ARAYÜZÜ KAPAT",["Interface themes"]="Arayüz temaları",["Language / Язык"]="Dil",["Texture overlay"]="Arayüz dokusu",["Enable the theme-specific decorative texture"]="Temaya özel dekoratif dokuyu etkinleştir",["Texture strength"]="Doku gücü",["Enter a value from 0 to 0.60"]="0 ile 0,60 arasında değer girin",About="Hakkında",Simple="Basit",Advanced="Gelişmiş"}
}
-- Stage 3 labels: all newly introduced interface strings have language-table entries.
local STAGE3_TEXT={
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
local FILTER_LABELS={
 EN={Type="Type",Key="Key",["Min views"]="Min views",Sort="Sort",Universal="Universal",Verified="Verified",["Hide patched"]="Hide patched",All="All",Free="Free",Paid="Paid",Any="Any",["With key"]="With key",["No key"]="No key",Views="Views",Likes="Likes",Newest="Newest",["A-Z"]="A-Z",ON="ON",OFF="OFF"},
 RU={Type="Тип",Key="Ключ",["Min views"]="Мин. просмотры",Sort="Сортировка",Universal="Универсальные",Verified="Проверенные",["Hide patched"]="Скрыть патченные",All="Все",Free="Бесплатные",Paid="Платные",Any="Любые",["With key"]="С ключом",["No key"]="Без ключа",Views="Просмотры",Likes="Лайки",Newest="Новые",["A-Z"]="А-Я",ON="ВКЛ",OFF="ВЫКЛ"},
 UK={Type="Тип",Key="Ключ",["Min views"]="Мін. перегляди",Sort="Сортування",Universal="Універсальні",Verified="Перевірені",["Hide patched"]="Приховати патчені",All="Усі",Free="Безкоштовні",Paid="Платні",Any="Будь-які",["With key"]="З ключем",["No key"]="Без ключа",Views="Перегляди",Likes="Вподобання",Newest="Нові",["A-Z"]="А-Я",ON="УВІМК",OFF="ВИМК"},
 ES={Type="Tipo",Key="Clave",["Min views"]="Vistas mín.",Sort="Orden",Universal="Universal",Verified="Verificado",["Hide patched"]="Ocultar parcheados",All="Todos",Free="Gratis",Paid="De pago",Any="Cualquiera",["With key"]="Con clave",["No key"]="Sin clave",Views="Vistas",Likes="Me gusta",Newest="Nuevos",["A-Z"]="A-Z",ON="SÍ",OFF="NO"},
 FR={Type="Type",Key="Clé",["Min views"]="Vues min.",Sort="Tri",Universal="Universel",Verified="Vérifié",["Hide patched"]="Masquer patchés",All="Tous",Free="Gratuit",Paid="Payant",Any="Toutes",["With key"]="Avec clé",["No key"]="Sans clé",Views="Vues",Likes="J’aime",Newest="Récents",["A-Z"]="A-Z",ON="OUI",OFF="NON"},
 DE={Type="Typ",Key="Schlüssel",["Min views"]="Min. Aufrufe",Sort="Sortierung",Universal="Universell",Verified="Verifiziert",["Hide patched"]="Gepatchte ausblenden",All="Alle",Free="Kostenlos",Paid="Kostenpflichtig",Any="Alle",["With key"]="Mit Schlüssel",["No key"]="Ohne Schlüssel",Views="Aufrufe",Likes="Likes",Newest="Neueste",["A-Z"]="A-Z",ON="AN",OFF="AUS"},
 PT={Type="Tipo",Key="Chave",["Min views"]="Vis. mín.",Sort="Ordenar",Universal="Universal",Verified="Verificado",["Hide patched"]="Ocultar corrigidos",All="Todos",Free="Grátis",Paid="Pago",Any="Qualquer",["With key"]="Com chave",["No key"]="Sem chave",Views="Visualizações",Likes="Curtidas",Newest="Recentes",["A-Z"]="A-Z",ON="SIM",OFF="NÃO"},
 TR={Type="Tür",Key="Anahtar",["Min views"]="Min. görüntüleme",Sort="Sıralama",Universal="Evrensel",Verified="Doğrulanmış",["Hide patched"]="Yamalıları gizle",All="Tümü",Free="Ücretsiz",Paid="Ücretli",Any="Herhangi",["With key"]="Anahtarlı",["No key"]="Anahtarsız",Views="Görüntüleme",Likes="Beğeni",Newest="En yeni",["A-Z"]="A-Z",ON="AÇIK",OFF="KAPALI"}
}
for lang,entries in pairs(FILTER_LABELS) do
    local target=STAGE3_TEXT[lang] or {}; STAGE3_TEXT[lang]=target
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

local STAGE3_COMMON={
 EN={["Script name"]="Script name",Folder="Folder",["Paste your Luau code here"]="Paste your Luau code here",["Enter Luau code to run manually"]="Enter Luau code to run manually",["Auto-start list (manual start): "]="Auto-start list (manual start): ",["Auto-start list: empty (manual confirmation required)"]="Auto-start list: empty (manual confirmation required)"},
 RU={["Script name"]="Название скрипта",Folder="Папка",["Paste your Luau code here"]="Вставь сюда код Luau",["Enter Luau code to run manually"]="Введи Luau-код для ручного запуска",["Auto-start list (manual start): "]="Список автозапуска (ручной старт): ",["Auto-start list: empty (manual confirmation required)"]="Список автозапуска пуст (нужно подтверждение)"},
 UK={["Script name"]="Назва скрипту",Folder="Папка",["Paste your Luau code here"]="Вставте сюди код Luau",["Enter Luau code to run manually"]="Введіть Luau-код для ручного запуску",["Auto-start list (manual start): "]="Список автозапуску (ручний старт): ",["Auto-start list: empty (manual confirmation required)"]="Список автозапуску порожній (потрібне підтвердження)"},
 ES={["Script name"]="Nombre del script",Folder="Carpeta",["Paste your Luau code here"]="Pega aquí tu código Luau",["Enter Luau code to run manually"]="Introduce código Luau para ejecutar manualmente",["Auto-start list (manual start): "]="Lista de inicio automático (manual): ",["Auto-start list: empty (manual confirmation required)"]="Lista de inicio automático vacía (requiere confirmación)"},
 FR={["Script name"]="Nom du script",Folder="Dossier",["Paste your Luau code here"]="Collez votre code Luau ici",["Enter Luau code to run manually"]="Saisissez du code Luau à lancer manuellement",["Auto-start list (manual start): "]="Liste de démarrage (manuel) : ",["Auto-start list: empty (manual confirmation required)"]="Liste de démarrage vide (confirmation requise)"},
 DE={["Script name"]="Skriptname",Folder="Ordner",["Paste your Luau code here"]="Luau-Code hier einfügen",["Enter Luau code to run manually"]="Luau-Code zum manuellen Ausführen eingeben",["Auto-start list (manual start): "]="Autostart-Liste (manuell): ",["Auto-start list: empty (manual confirmation required)"]="Autostart-Liste leer (Bestätigung erforderlich)"},
 PT={["Script name"]="Nome do script",Folder="Pasta",["Paste your Luau code here"]="Cole o código Luau aqui",["Enter Luau code to run manually"]="Insira código Luau para executar manualmente",["Auto-start list (manual start): "]="Lista de início automático (manual): ",["Auto-start list: empty (manual confirmation required)"]="Lista de início automático vazia (requer confirmação)"},
 TR={["Script name"]="Komut adı",Folder="Klasör",["Paste your Luau code here"]="Luau kodunu buraya yapıştır",["Enter Luau code to run manually"]="Elle çalıştırmak için Luau kodu gir",["Auto-start list (manual start): "]="Otomatik başlatma listesi (elle): ",["Auto-start list: empty (manual confirmation required)"]="Otomatik başlatma listesi boş (onay gerekli)"}
}
local STAGE3_EXTRA={
 EN={COPY="COPY",AUTO="AUTO",["AUTO*"]="AUTO*",["Folder: General"]="Folder: General",["History: empty"]="History: empty",["Game info: loading…"]="Game info: loading…",["Local diagnostics and a manual Luau runner. Nothing runs automatically."]="Local diagnostics and a manual Luau runner. Nothing runs automatically.", ["Save your own Luau snippets, organize them, and manage auto-start entries"]="Save your own Luau snippets, organize them, and manage auto-start entries"},
 RU={COPY="КОПИЯ",AUTO="АВТО",["AUTO*"]="АВТО*",["Folder: General"]="Папка: Общая",["History: empty"]="История: пусто",["Game info: loading…"]="Информация об игре: загрузка…",["Local diagnostics and a manual Luau runner. Nothing runs automatically."]="Локальные журналы и ручной запуск Luau. Автозапуска нет.",["Save your own Luau snippets, organize them, and manage auto-start entries"]="Сохраняй свои фрагменты Luau, сортируй их по папкам и управляй списком запуска"},
 UK={COPY="КОПІЯ",AUTO="АВТО",["AUTO*"]="АВТО*",["Folder: General"]="Папка: Загальна",["History: empty"]="Історія: порожня",["Game info: loading…"]="Інформація про гру: завантаження…",["Local diagnostics and a manual Luau runner. Nothing runs automatically."]="Локальні журнали та ручний запуск Luau. Автозапуску немає.",["Save your own Luau snippets, organize them, and manage auto-start entries"]="Зберігайте фрагменти Luau, сортуйте їх за папками та керуйте списком запуску"},
 ES={COPY="COPIAR",AUTO="AUTO",["AUTO*"]="AUTO*",["Folder: General"]="Carpeta: General",["History: empty"]="Historial: vacío",["Game info: loading…"]="Info del juego: cargando…",["Local diagnostics and a manual Luau runner. Nothing runs automatically."]="Registros locales y ejecución manual de Luau. Nada se inicia automáticamente.",["Save your own Luau snippets, organize them, and manage auto-start entries"]="Guarda fragmentos Luau, organízalos en carpetas y gestiona el inicio manual"},
 FR={COPY="COPIER",AUTO="AUTO",["AUTO*"]="AUTO*",["Folder: General"]="Dossier : Général",["History: empty"]="Historique : vide",["Game info: loading…"]="Infos du jeu : chargement…",["Local diagnostics and a manual Luau runner. Nothing runs automatically."]="Journaux locaux et exécution manuelle de Luau. Aucun démarrage automatique.",["Save your own Luau snippets, organize them, and manage auto-start entries"]="Enregistrez vos scripts Luau, classez-les et gérez leur lancement manuel"},
 DE={COPY="KOPIEREN",AUTO="AUTO",["AUTO*"]="AUTO*",["Folder: General"]="Ordner: Allgemein",["History: empty"]="Verlauf: leer",["Game info: loading…"]="Spielinfo: wird geladen…",["Local diagnostics and a manual Luau runner. Nothing runs automatically."]="Lokale Protokolle und manueller Luau-Runner. Kein automatischer Start.",["Save your own Luau snippets, organize them, and manage auto-start entries"]="Speichere Luau-Snippets, sortiere sie in Ordner und verwalte den manuellen Start"},
 PT={COPY="COPIAR",AUTO="AUTO",["AUTO*"]="AUTO*",["Folder: General"]="Pasta: Geral",["History: empty"]="Histórico: vazio",["Game info: loading…"]="Info do jogo: carregando…",["Local diagnostics and a manual Luau runner. Nothing runs automatically."]="Registos locais e execução manual de Luau. Nada inicia automaticamente.",["Save your own Luau snippets, organize them, and manage auto-start entries"]="Guarde snippets Luau, organize-os em pastas e gira o início manual"},
 TR={COPY="KOPYALA",AUTO="OTO",["AUTO*"]="OTO*",["Folder: General"]="Klasör: Genel",["History: empty"]="Geçmiş: boş",["Game info: loading…"]="Oyun bilgisi: yükleniyor…",["Local diagnostics and a manual Luau runner. Nothing runs automatically."]="Yerel günlükler ve elle Luau çalıştırma. Otomatik başlatma yok.",["Save your own Luau snippets, organize them, and manage auto-start entries"]="Luau kodlarını kaydet, klasörlere ayır ve elle başlatma listesini yönet"}
}
for lang,entries in pairs(STAGE3_EXTRA) do
    STAGE3_TEXT[lang]=STAGE3_TEXT[lang] or {}
    for key,value in pairs(entries) do STAGE3_TEXT[lang][key]=value end
end

for lang,entries in pairs(STAGE3_COMMON) do
    STAGE3_TEXT[lang]=STAGE3_TEXT[lang] or {}
    for key,value in pairs(entries) do STAGE3_TEXT[lang][key]=value end
end

for lang,entries in pairs(STAGE3_TEXT) do
    LIVE_TEXT[lang]=LIVE_TEXT[lang] or {}
    for key,value in pairs(entries) do LIVE_TEXT[lang][key]=value end
end

-- Theme-name localization (palette identifiers remain stable internally).
local THEME_LABELS = {
 EN={Midnight="Midnight",Nebula="Nebula",Emerald="Emerald",Crimson="Crimson",Arctic="Arctic",Golden="Golden",Sakura="Sakura",Carbon="Carbon",Sunset="Sunset",Toxic="Toxic",["NOVA Golden"]="NOVA Golden",["NOVA Phoenix"]="NOVA Phoenix",["NOVA Carbon"]="NOVA Carbon",Abyss="Abyss",Amethyst="Amethyst",Jade="Jade",Inferno="Inferno",Glacier="Glacier",Aurora="Aurora",Obsidian="Obsidian",Coral="Coral"},
 RU={Midnight="Полночь",Nebula="Туманность",Emerald="Изумруд",Crimson="Багряный",Arctic="Арктика",Golden="Золотой",Sakura="Сакура",Carbon="Карбон",Sunset="Закат",Toxic="Токсичный",["NOVA Golden"]="NOVA Золотой",["NOVA Phoenix"]="NOVA Феникс",["NOVA Carbon"]="NOVA Карбон",Abyss="Бездна",Amethyst="Аметист",Jade="Нефрит",Inferno="Инферно",Glacier="Ледник",Aurora="Аврора",Obsidian="Обсидиан",Coral="Коралл"},
 UK={Midnight="Північ",Nebula="Туманність",Emerald="Смарагд",Crimson="Багряний",Arctic="Арктика",Golden="Золотий",Sakura="Сакура",Carbon="Карбон",Sunset="Захід сонця",Toxic="Токсичний",["NOVA Golden"]="NOVA Золотий",["NOVA Phoenix"]="NOVA Фенікс",["NOVA Carbon"]="NOVA Карбон",Abyss="Безодня",Amethyst="Аметист",Jade="Нефрит",Inferno="Інферно",Glacier="Льодовик",Aurora="Аврора",Obsidian="Обсидіан",Coral="Корал"},
 ES={Midnight="Medianoche",Nebula="Nebulosa",Emerald="Esmeralda",Crimson="Carmesí",Arctic="Ártico",Golden="Dorado",Sakura="Sakura",Carbon="Carbono",Sunset="Atardecer",Toxic="Tóxico",["NOVA Golden"]="NOVA Dorado",["NOVA Phoenix"]="NOVA Fénix",["NOVA Carbon"]="NOVA Carbono",Abyss="Abismo",Amethyst="Amatista",Jade="Jade",Inferno="Infierno",Glacier="Glaciar",Aurora="Aurora",Obsidian="Obsidiana",Coral="Coral"},
 FR={Midnight="Minuit",Nebula="Nébuleuse",Emerald="Émeraude",Crimson="Cramoisi",Arctic="Arctique",Golden="Doré",Sakura="Sakura",Carbon="Carbone",Sunset="Coucher de soleil",Toxic="Toxique",["NOVA Golden"]="NOVA Doré",["NOVA Phoenix"]="NOVA Phénix",["NOVA Carbon"]="NOVA Carbone",Abyss="Abîme",Amethyst="Améthyste",Jade="Jade",Inferno="Inferno",Glacier="Glacier",Aurora="Aurore",Obsidian="Obsidienne",Coral="Corail"},
 DE={Midnight="Mitternacht",Nebula="Nebel",Emerald="Smaragd",Crimson="Purpurrot",Arctic="Arktis",Golden="Gold",Sakura="Sakura",Carbon="Kohle",Sunset="Sonnenuntergang",Toxic="Giftig",["NOVA Golden"]="NOVA Gold",["NOVA Phoenix"]="NOVA Phönix",["NOVA Carbon"]="NOVA Kohle",Abyss="Abgrund",Amethyst="Amethyst",Jade="Jade",Inferno="Inferno",Glacier="Gletscher",Aurora="Aurora",Obsidian="Obsidian",Coral="Koralle"},
 PT={Midnight="Meia-noite",Nebula="Nebulosa",Emerald="Esmeralda",Crimson="Carmesim",Arctic="Ártico",Golden="Dourado",Sakura="Sakura",Carbon="Carbono",Sunset="Pôr do sol",Toxic="Tóxico",["NOVA Golden"]="NOVA Dourado",["NOVA Phoenix"]="NOVA Fênix",["NOVA Carbon"]="NOVA Carbono",Abyss="Abismo",Amethyst="Ametista",Jade="Jade",Inferno="Inferno",Glacier="Geleira",Aurora="Aurora",Obsidian="Obsidiana",Coral="Coral"},
 TR={Midnight="Gece yarısı",Nebula="Bulutsu",Emerald="Zümrüt",Crimson="Kızıl",Arctic="Kutup",Golden="Altın",Sakura="Sakura",Carbon="Karbon",Sunset="Gün batımı",Toxic="Zehirli",["NOVA Golden"]="NOVA Altın",["NOVA Phoenix"]="NOVA Anka",["NOVA Carbon"]="NOVA Karbon",Abyss="Uçurum",Amethyst="Ametist",Jade="Yeşim",Inferno="Cehennem",Glacier="Buzul",Aurora="Aurora",Obsidian="Obsidyen",Coral="Mercan"}
}
applyLanguage = function()
    local map = LIVE_TEXT[S.language] or LIVE_TEXT.EN
    local themeMap = THEME_LABELS[S.language] or THEME_LABELS.EN
    if not gui then return end
    for _,obj in ipairs(gui:GetDescendants()) do
        if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
            local original=obj:GetAttribute("NexusOriginalText")
            if original==nil then original=obj.Text; pcall(function() obj:SetAttribute("NexusOriginalText", original) end) end
            if map[original] then obj.Text=map[original]
            elseif stage4TabNames[S.language] and stage4TabNames[S.language][original] then obj.Text=stage4TabNames[S.language][original]
            elseif stage5TabNames[S.language] and stage5TabNames[S.language][original] then obj.Text=stage5TabNames[S.language][original]
            elseif themeMap[original] then obj.Text=themeMap[original]
            else obj.Text=original end
            if obj:IsA("TextBox") then
                local placeholder=obj:GetAttribute("NexusOriginalPlaceholder")
                if placeholder==nil then placeholder=obj.PlaceholderText; pcall(function() obj:SetAttribute("NexusOriginalPlaceholder", placeholder) end) end
                if map[placeholder] then obj.PlaceholderText=map[placeholder] end
            end
        end
    end
end

local textureLayer = main:FindFirstChild("NEXUS_ThemeTexture")
if textureLayer then textureLayer:Destroy() end
textureLayer = make("Frame", {Name="NEXUS_ThemeTexture",BackgroundTransparency=1,Size=UDim2.fromScale(1,1),ZIndex=2,Active=false}, main)
local texturePatterns={"stripes","diagonal","grid","weave","scanlines","dots","honeycomb","checker","waves","rays","pixels","sparks"}
local textureTiles={}
refreshTexture=function()
    if not textureLayer or not textureLayer.Parent then return end
    textureLayer.Visible = S.textureEnabled == true and (tonumber(S.textureStrength) or 0) > 0
    if not textureLayer.Visible then return end
    local pattern=texturePatterns[((S.theme-1)%#texturePatterns)+1]
    local strength=math.clamp(tonumber(S.textureStrength) or .22,0,.6)
    for i=1,400 do
        local tile=textureTiles[i]
        if not tile then
            tile=Instance.new("Frame"); tile.Name="TextureTile"; tile.BorderSizePixel=0; tile.Active=false; tile.Selectable=false; tile.ZIndex=2; tile.Parent=textureLayer
            local grad=Instance.new("UIGradient"); grad.Parent=tile
            textureTiles[i]=tile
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
setTheme(S.theme)
if type(S.backgroundAsset)=="string" and S.backgroundAsset:match("^%d+$") then
    local savedBg=main:FindFirstChild("NOVAUserBackground")
    if not savedBg then savedBg=make("ImageLabel",{Name="NOVAUserBackground",BackgroundTransparency=1,Size=UDim2.fromScale(1,1),
        ImageTransparency=.78,ScaleType=Enum.ScaleType.Crop,ZIndex=0},main) end
    savedBg.Image="rbxassetid://"..S.backgroundAsset
    mainGradient.Transparency=NumberSequence.new(.35)
end
applyCompact()
applyGlow()
winScale.Scale = math.clamp(tonumber(S.uiScale) or 1,.75,1.15)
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
local savedFontOk,savedFont=pcall(function() return Enum.Font[S.font] end)
if savedFontOk and savedFont then
    for _,obj in ipairs(gui:GetDescendants()) do
        if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
            if obj.Font~=Enum.Font.Code then obj.Font=savedFont end
        end
    end
end
refreshLibrary()
applyLanguage()
applyMode(S.mode, false)
addLog("info", "NEXUS X NOVA v" .. VERSION .. " ready")
if not canFS then addLog("warn", "writefile not available: settings won't be saved") end

local savedScale = math.clamp(tonumber(S.uiScale) or 1,.75,1.15)
winScale.Scale = (S.animations and not S.lowEffects) and savedScale*.9 or savedScale
tween(winScale, .4, {Scale = savedScale}, Enum.EasingStyle.Back)
toast("NEXUS X NOVA ready", "ok")

-- STAGE 5 COMPLETE: Openverse media discovery, favorites/recents, emotes, settings backup and local death sound macro.
