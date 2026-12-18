-- ============================================================
-- Death Ball — Auto-Parry + Auto-Spam (Xeno, loadstring loader)
-- Logic: press parry once + attack once → script memorizes remotes → auto mode
-- ============================================================

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local LP = Players.LocalPlayer
local env = getgenv()

if env.__db_loaded then pcall(env.__db_cleanup) end
env.__db_loaded = true

local cleanups = {}
local function on_cleanup(fn) table.insert(cleanups, fn) end
env.__db_cleanup = function()
    for _, fn in ipairs(cleanups) do pcall(fn) end
    env.__db_loaded = false
end

-- ============================================================
-- CONFIG (можно менять в меню)
-- ============================================================
local CFG = {
    auto_parry = true,
    auto_spam = true,
    parry_delay = 0.04,
    spam_interval = 0.15,
    max_range = 60,
    require_enemy = true,
}

-- найденные ремоуты (заполняются автоматически или вручную)
local FOUND = {
    parry = nil,
    attack = nil,
}

-- ============================================================
-- XENO HOOK: перехват __namecall → ловим FireServer
-- ============================================================
local mt = getrawmetatable(game)
local old_namecall = mt.__namecall
setreadonly(mt, false)
mt.__namecall = function(self, ...)
    local method = getnamecallmethod and getnamecallmethod() or nil
    if method == "FireServer" and self:IsA("RemoteEvent") then
        local n = self.Name:lower()

        -- первый parry-подобный вызов от игрока → запоминаем
        if not FOUND.parry and (n:find("parry") or n:find("block") or n:find("defend")) then
            FOUND.parry = self.Name
            print(("[DeathBall] parry remote locked: %s"):format(self.Name))
        end
        -- первый attack-подобный вызов → запоминаем
        if not FOUND.attack and (n:find("attack") or n:find("hit") or n:find("punch") or n:find("swing")) then
            FOUND.attack = self.Name
            print(("[DeathBall] attack remote locked: %s"):format(self.Name))
        end
    end
    return old_namecall(self, ...)
end
setreadonly(mt, true)

on_cleanup(function()
    setreadonly(mt, false)
    mt.__namecall = old_namecall
    setreadonly(mt, true)
end)

-- ============================================================
-- HELPERS
-- ============================================================
local function find_remote(name)
    if not name then return nil end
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

-- ============================================================
-- AUTO-PARRY
-- ============================================================
local parry_cd = 0
local function try_parry()
    local now = os.clock()
    if now < parry_cd then return end
    parry_cd = now + 0.2
    if FOUND.parry then
        fire_remote(FOUND.parry, "parry")
    end
end

local function watch_enemy(char)
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    local conn = hum.StateChanged:Connect(function(_, new)
        if new == Enum.HumanoidStateType.Physics then
            task.delay(CFG.parry_delay, try_parry)
        end
    end)
    on_cleanup(function() conn:Disconnect() end)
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
local added_conn = Players.PlayerAdded:Connect(watch_player)
on_cleanup(function() added_conn:Disconnect() end)

-- ============================================================
-- AUTO-SPAM
-- ============================================================
local spam_conn = RunService.Heartbeat:Connect(function()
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
on_cleanup(function() spam_conn:Disconnect() end)

-- ============================================================
-- MENU
-- ============================================================
local gui = Instance.new("ScreenGui")
gui.Name = "DeathBallXenoUI"
gui.ResetOnSpawn = false
gui.Parent = LP:WaitForChild("PlayerGui")

local frame = Instance.new("Frame")
frame.Size = UDim2.new(0, 300, 0, 260)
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

local function toggle_btn(text, y, key)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, 270, 0, 30)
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

-- статус блок
local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -30, 0, 90)
status.Position = UDim2.new(0, 15, 0, 120)
status.BackgroundTransparency = 1
status.TextColor3 = Color3.fromRGB(180, 220, 190)
status.Font = Enum.Font.Code
status.TextSize = 12
status.TextXAlignment = Enum.TextXAlignment.Left
status.TextYAlignment = Enum.TextYAlignment.Top
status.Text = "parry: waiting...\nattack: waiting...\n\npress PARRY once + ATTACK once"
status.Parent = frame

RunService.Heartbeat:Connect(function()
    if status and status.Parent then
        local p = FOUND.parry and ("locked: " .. FOUND.parry) or "waiting..."
        local a = FOUND.attack and ("locked: " .. FOUND.attack) or "waiting..."
        status.Text = ("parry: %s\nattack: %s\n\npress PARRY once + ATTACK once"):format(p, a)
        if FOUND.parry and FOUND.attack then
            status.Text = ("parry: %s\nattack: %s\n\nREADY — auto mode active"):format(p, a)
        end
    end
end)

local close = Instance.new("TextButton")
close.Size = UDim2.new(0, 28, 0, 28)
close.Position = UDim2.new(1, -28, 0, 0)
close.BackgroundColor3 = Color3.fromRGB(120, 40, 40)
close.BorderSizePixel = 0
close.Text = "×"
close.TextColor3 = Color3.fromRGB(255,255,255)
close.Font = Enum.Font.GothamBold
close.TextSize = 18
close.Parent = frame
close.MouseButton1Click:Connect(function() env.__db_cleanup() end)

on_cleanup(function() pcall(function() gui:Destroy() end) end)

print(("[DeathBall] loaded — executor: %s"):format(identifyexecutor and identifyexecutor() or "unknown"))
print("[DeathBall] press PARRY once, then ATTACK once — remotes will be locked automatically")
