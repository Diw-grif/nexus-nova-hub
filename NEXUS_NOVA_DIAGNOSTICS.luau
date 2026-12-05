-- NEXUS NOVA STARTUP DIAGNOSTICS
-- Read-only diagnostic script. It does NOT modify your character, GUI, game state,
-- remotes, settings, or files. Run it in the same environment where Nexus Nova fails.
-- Then copy the [NEXUS-DIAG] lines from the console.

local PREFIX = "[NEXUS-DIAG]"
local results = {}
local passed, failed, warnings = 0, 0, 0

local function log(kind, name, detail)
    local line = PREFIX .. " [" .. kind .. "] " .. tostring(name)
    if detail ~= nil then
        line = line .. " :: " .. tostring(detail)
    end
    print(line)
    results[#results + 1] = line
    if kind == "PASS" then
        passed += 1
    elseif kind == "FAIL" then
        failed += 1
    elseif kind == "WARN" then
        warnings += 1
    end
end

local function test(name, callback)
    local ok, value = pcall(callback)
    if ok then
        log("PASS", name, value == nil and "OK" or value)
        return value
    else
        log("FAIL", name, value)
        return nil
    end
end

print(PREFIX .. " ===== START =====")
log("INFO", "Diagnostic version", "1.0 / read-only")
log("INFO", "Clock", os.date("!%Y-%m-%dT%H:%M:%SZ"))
log("INFO", "Runtime", _VERSION or "unknown")

local gameLoaded = test("game.IsLoaded", function()
    return tostring(game:IsLoaded())
end)

test("game:GetService", function()
    return typeof(game:GetService("Players"))
end)

local Players = test("Players service", function()
    return game:GetService("Players")
end)

local RunService = test("RunService service", function()
    return game:GetService("RunService")
end)

local GuiService = test("GuiService service", function()
    return game:GetService("GuiService")
end)

local HttpService = test("HttpService service", function()
    return game:GetService("HttpService")
end)

test("CoreGui service lookup", function()
    return typeof(game:GetService("CoreGui"))
end)

test("StarterGui service lookup", function()
    return typeof(game:GetService("StarterGui"))
end)

test("ReplicatedStorage service lookup", function()
    return typeof(game:GetService("ReplicatedStorage"))
end)

local player
if Players then
    player = test("LocalPlayer", function()
        assert(Players.LocalPlayer, "LocalPlayer is nil")
        return Players.LocalPlayer.Name
    end)
end

if player then
    test("PlayerGui", function()
        local pg = player:FindFirstChildOfClass("PlayerGui")
        assert(pg, "PlayerGui not found yet")
        return pg:GetFullName()
    end)

    test("Character", function()
        local character = player.Character
        assert(character, "Character is nil")
        return character:GetFullName()
    end)

    local character = player.Character
    if character then
        test("Humanoid", function()
            local humanoid = character:FindFirstChildOfClass("Humanoid")
            assert(humanoid, "Humanoid missing")
            return humanoid.RigType.Name
        end)

        test("HumanoidRootPart", function()
            local root = character:FindFirstChild("HumanoidRootPart")
            assert(root, "HumanoidRootPart missing")
            return root.ClassName
        end)

        test("Torso (R6 compatibility check)", function()
            local torso = character:FindFirstChild("Torso")
            if torso then
                return "Present"
            end
            log("WARN", "Torso (R6 compatibility check)", "Torso absent; character may be R15")
            return "Absent (often normal for R15)"
        end)

        test("UpperTorso (R15 compatibility check)", function()
            local torso = character:FindFirstChild("UpperTorso")
            return torso and "Present" or "Absent"
        end)
    end
end

test("Instance.new", function()
    local folder = Instance.new("Folder")
    local className = folder.ClassName
    folder:Destroy()
    return className
end)

test("task library", function()
    assert(type(task) == "table", "task library unavailable")
    assert(type(task.spawn) == "function", "task.spawn unavailable")
    assert(type(task.wait) == "function", "task.wait unavailable")
    return "spawn/wait available"
end)

test("typeof", function()
    assert(type(typeof) == "function", "typeof unavailable")
    return typeof(game)
end)

test("pcall", function()
    assert(type(pcall) == "function", "pcall unavailable")
    return "available"
end)

test("table library", function()
    assert(type(table) == "table", "table library unavailable")
    assert(type(table.insert) == "function", "table.insert unavailable")
    return "available"
end)

test("string library", function()
    assert(type(string) == "table", "string library unavailable")
    return "available"
end)

test("math library", function()
    assert(type(math) == "table", "math library unavailable")
    return "available"
end)

test("UDim2 constructor", function()
    return tostring(UDim2.new(0, 10, 0, 10))
end)

test("Color3 constructor", function()
    return tostring(Color3.fromRGB(20, 120, 200))
end)

test("Vector3 constructor", function()
    return tostring(Vector3.new(1, 2, 3))
end)

test("CFrame constructor", function()
    return tostring(CFrame.new())
end)

test("Enum access", function()
    return Enum.Font.Gotham.Name
end)

if RunService then
    test("RunService:IsClient", function()
        return tostring(RunService:IsClient())
    end)
    test("RunService:IsServer", function()
        return tostring(RunService:IsServer())
    end)
    test("RunService:IsStudio", function()
        return tostring(RunService:IsStudio())
    end)
end

if GuiService then
    test("GuiService:GetGuiInset", function()
        local topLeft, bottomRight = GuiService:GetGuiInset()
        return tostring(topLeft) .. " / " .. tostring(bottomRight)
    end)
end

if HttpService then
    test("JSONEncode", function()
        return HttpService:JSONEncode({diagnostic = true, version = 1})
    end)
end

test("Global typeof(game)", function()
    return typeof(game)
end)

test("Global warn", function()
    assert(type(warn) == "function", "warn unavailable")
    return "available"
end)

test("Global print", function()
    assert(type(print) == "function", "print unavailable")
    return "available"
end)

-- Report common executor-only globals without calling or using them.
local optionalGlobals = {
    "getgenv", "getrenv", "gethui", "getcustomasset",
    "identifyexecutor", "isexecutorclosure", "request",
    "http_request", "syn", "fluxus", "KRNL_LOADED"
}

for _, globalName in ipairs(optionalGlobals) do
    local value = nil
    local ok = pcall(function()
        value = _G[globalName]
    end)
    if ok and value ~= nil then
        log("INFO", "Optional environment global: " .. globalName, typeof(value))
    else
        log("INFO", "Optional environment global: " .. globalName, "not exposed")
    end
end

if gameLoaded == "false" then
    log("WARN", "Game loading", "game:IsLoaded() returned false")
end

if not player then
    log("FAIL", "Startup prerequisite", "LocalPlayer unavailable; UI scripts may not initialize")
end

print(PREFIX .. " ===== SUMMARY =====")
print(PREFIX .. " PASS=" .. passed .. " FAIL=" .. failed .. " WARN=" .. warnings)
print(PREFIX .. " ===== END =====")
print(PREFIX .. " Send every line beginning with [NEXUS-DIAG]")

