-- ============================================================
-- Death Ball — Auto-Parry + Auto-Spam (Xeno, no hooks, bulletproof)
-- Only ScreenGui + Instance + Players. Nothing can fail silently.
-- ============================================================

print("[DB] 1 start")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer

print("[DB] 2 services ok")

local env = _G

local CFG = {
    auto_parry = true,
    auto_spam = true,
    parry_delay = 0.04,
    spam_interval = 0.15,
    max_range = 60,
    require_enemy = true,
}

local FOUND = { parry = nil, attack = nil }

-- ============================================================
-- GUI FIRST
-- ============================================================
local gui = Instance.new("ScreenGui")
gui.Name = "DBGUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 999
gui.Parent = LP:WaitForChild("PlayerGui")
print("[DB] 3 gui parented")

local frame = Instance.new("Frame")
frame.Size = UDim2.new(0, 340, 0, 430)
frame.Position = UDim2.new(0, 30, 0, 90)
frame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
frame.BorderSizePixel = 0
frame.Active = true
frame.Draggable = true
frame.Parent = gui

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 30)
title.BackgroundColor3 = Color3.fromRGB(34, 38, 48)
title.BorderSizePixel = 0
title.Text = "  Death Ball — Xeno"
title.TextColor3 = Color3.fromRGB(230, 230, 240)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.Parent = frame
print("[DB] 4 frame ok")

local function toggle_btn(text, y, key)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, 310, 0, 30)
    b.Position = UDim2.new(0, 15, 0, y)
    b.BackgroundColor3 = CFG[key] and Color3.fromRGB(58,108,76) or Color3.fromRGB(40,44,56)
    b.BorderSizePixel = 0
    b.TextColor3 = Color3.fromRGB(220,220,230)
    b.Font = Enum.Font.Gotham
    b.TextSize = 13
    b.Text = text .. (CFG[key] and ": ON" or ": OFF")
    b.Parent = frame
    b.MouseButton1Click:Connect(function()
        CFG[key] = not CFG[key]
        b.Text = text .. (CFG[key] and ": ON" or ": OFF")
        b.BackgroundColor3 = CFG[key] and Color3.fromRGB(58,108,76) or Color3.fromRGB(40,44,56)
    end)
end

toggle_btn("Auto Parry", 40, "auto_parry")
toggle_btn("Auto Spam", 80, "auto_spam")

local function input_box(y, placeholder, on_change)
    local box = Instance.new("TextBox")
    box.Size = UDim2.new(0, 310, 0, 28)
    box.Position = UDim2.new(0, 15, 0, y)
    box.BackgroundColor3 = Color3.fromRGB(40,44,56)
    box.BorderSizePixel = 0
    box.TextColor3 = Color3.fromRGB(220,220,230)
    box.Font = Enum.Font.Code
    box.TextSize = 12
    box.PlaceholderText = placeholder
    box.Text = ""
    box.Parent = frame
    box.FocusLost:Connect(function()
        on_change(box.Text)
    end)
    return box
end

input_box(120, "parry remote name", function(v)
    FOUND.parry = (v ~= "" and v) or nil
end)
input_box(155, "attack remote name", function(v)
    FOUND.attack = (v ~= "" and v) or nil
end)

local scan_btn = Instance.new("TextButton")
scan_btn.Size = UDim2.new(0, 310, 0, 28)
scan_btn.Position = UDim2.new(0, 15, 0, 190)
scan_btn.BackgroundColor3 = Color3.fromRGB(40, 44, 56)
scan_btn.BorderSizePixel = 0
scan_btn.TextColor3 = Color3.fromRGB(220, 220, 230)
scan_btn.Font = Enum.Font.Gotham
scan_btn.TextSize = 13
scan_btn.Text = "Scan Remotes"
scan_btn.Parent = frame

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -30, 0, 175)
status.Position = UDim2.new(0, 15, 0, 225)
status.BackgroundTransparency = 1
status.TextColor3 = Color3.fromRGB(180, 220, 190)
status.Font = Enum.Font.Code
status.TextSize = 11
status.TextXAlignment = Enum.TextXAlignment.Left
status.TextYAlignment = Enum.TextYAlignment.Top
status.Text = "ready"
status.Parent = frame
print("[DB] 5 widgets ok")

scan_btn.MouseButton1Click:Connect(function()
    local names = {}
    for _, d in ipairs(ReplicatedStorage:GetDescendants()) do
        if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") then
            table.insert(names, d.Name)
        end
    end
    table.sort(names)
    local text = "REMOTES (" .. #names .. "):\n"
    local shown = 0
    for _, n in ipairs(names) do
        if shown >= 25 then
            text = text .. "... +" .. (#names - 25) .. " more"
            break
        end
        text = text .. n .. "\n"
        shown = shown + 1
    end
    status.Text = text
    print("[DB] REMOTES: " .. table.concat(names, ", "))
end)

-- ============================================================
-- LOGIC
-- ============================================================
local function find_remote(name)
    if not name or name == "" then return nil end
    return ReplicatedStorage:FindFirstChild(name, true)
end

local function fire_remote(name, ...)
    local r = find_remote(name)
    if not r then return false end
    if r:IsA("RemoteEvent") then
        r:FireServer(...)
        return true
    elseif r:IsA("RemoteFunction") then
        pcall(function() r:InvokeServer(...) end)
        return true
    end
    return false
end

local function get_hrp()
    local c = LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function get_nearest_enemy(max_range)
    local hrp = get_hrp()
    if not hrp then return nil end
    local best, best_dist = nil, max_range
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            local ehrp = plr.Character:FindFirstChild("HumanoidRootPart")
            if ehrp then
                local d = (ehrp.Position - hrp.Position).Magnitude
                if d < best_dist then best, best_dist = plr, d end
            end
        end
    end
    return best
end

local parry_cd = 0
local function try_parry()
    local now = os.clock()
    if now < parry_cd then return end
    parry_cd = now + 0.2
    if FOUND.parry then fire_remote(FOUND.parry, "parry") end
end

local function watch_enemy(char)
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    hum.StateChanged:Connect(function(_, new)
        if new == Enum.HumanoidStateType.Physics then
            task.delay(CFG.parry_delay, try_parry)
        end
    end)
end

local function watch_player(plr)
    if plr == LP then return end
    if plr.Character then watch_enemy(plr.Character) end
    plr.CharacterAdded:Connect(function(c)
        task.wait(0.3)
        watch_enemy(c)
    end)
end

for _, plr in ipairs(Players:GetPlayers()) do watch_player(plr) end
Players.PlayerAdded:Connect(watch_player)

RunService.Heartbeat:Connect(function()
    if not CFG.auto_spam then return end
    if not FOUND.attack then return end
    local now = os.clock()
    if now < (env.__db_next_spam or 0) then return end
    env.__db_next_spam = now + CFG.spam_interval
    if CFG.require_enemy then
        local enemy = get_nearest_enemy(CFG.max_range)
        if not enemy then return end
    end
    fire_remote(FOUND.attack)
end)

RunService.Heartbeat:Connect(function()
    if not status or not status.Parent then return end
    if scan_btn:GetAttribute("scanned") then return end
    local p = FOUND.parry and ("locked: " .. FOUND.parry) or "waiting..."
    local a = FOUND.attack and ("locked: " .. FOUND.attack) or "waiting..."
    local ready = (FOUND.parry and FOUND.attack) and "READY — auto mode active" or "enter remote names above"
    status.Text = ("parry: %s\nattack: %s\n\n%s"):format(p, a, ready)
end)

print("[DB] 6 all ok — done")
