-- Death Ball: Auto Parry по расстоянию мяча + фиолетовая подсветка (Xeno)
-- Приказ: если мяч/игрок светится фиолетовым и мяч близко — жать отбив

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

local CONFIG = {
    ParryKey = Enum.KeyCode.F,        -- клавиша отбива (в Death Ball по умолчанию F)
    SpamKey = Enum.KeyCode.F,
    BallRange = 18,                   -- дистанция мяча, при которой жать отбив (studs)
    SpamRange = 9,                    -- дистанция для спама
    ParryCooldown = 0.12,
    SpamCooldown = 0.05,
    HighlightColor = Color3.fromRGB(170, 0, 255),
}

local state = {
    autoParry = false,
    autoSpam = false,
    highlight = false,
    running = false,
}

local lastParry = 0
local lastSpam = 0
local currentBall = nil
local highlightInstance = nil
local logLines = {}

local function addLog(text)
    local timestamp = os.date("%H:%M:%S")
    table.insert(logLines, "[" .. timestamp .. "] " .. text)
    if #logLines > 50 then table.remove(logLines, 1) end
end

-- ========== МЕНЮ ==========
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "DeathBallMenu"
screenGui.ResetOnSpawn = false
screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.new(0, 320, 0, 430)
mainFrame.Position = UDim2.new(0, 20, 0, 80)
mainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
mainFrame.BorderSizePixel = 2
mainFrame.BorderColor3 = Color3.fromRGB(170, 0, 255)
mainFrame.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = mainFrame

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 35)
title.Position = UDim2.new(0, 0, 0, 5)
title.BackgroundTransparency = 1
title.Text = "DEATH BALL — АВТООТБИВ ПО МЯЧУ"
title.TextColor3 = Color3.fromRGB(170, 0, 255)
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.Parent = mainFrame

local function makeToggleButton(text, yPos, key)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -20, 0, 32)
    btn.Position = UDim2.new(0, 10, 0, yPos)
    btn.BackgroundColor3 = Color3.fromRGB(60, 30, 30)
    btn.BorderSizePixel = 0
    btn.Text = text .. ": ВЫКЛ"
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.Font = Enum.Font.Gotham
    btn.TextSize = 13
    btn.Parent = mainFrame
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 4)
    c.Parent = btn

    btn.MouseButton1Click:Connect(function()
        state[key] = not state[key]
        btn.Text = text .. ": " .. (state[key] and "ВКЛ" or "ВЫКЛ")
        btn.BackgroundColor3 = state[key] and Color3.fromRGB(20, 100, 20) or Color3.fromRGB(60, 30, 30)
        addLog(text .. " -> " .. (state[key] and "АКТИВИРОВАНО" or "ВЫКЛЮЧЕНО"))
        if state[key] then
            state.running = true
            stopBtn.Text = "ОСТАНОВИТЬ ВСЁ"
            stopBtn.BackgroundColor3 = Color3.fromRGB(120, 20, 20)
        end
    end)
    return btn
end

makeToggleButton("Автоотбив", 50, "autoParry")
makeToggleButton("Автоспам", 90, "autoSpam")
makeToggleButton("Подсветка", 130, "highlight")

local stopBtn = Instance.new("TextButton")
stopBtn.Size = UDim2.new(1, -20, 0, 36)
stopBtn.Position = UDim2.new(0, 10, 0, 175)
stopBtn.BackgroundColor3 = Color3.fromRGB(60, 30, 30)
stopBtn.BorderSizePixel = 0
stopBtn.Text = "ОСТАНОВИТЬ ВСЁ"
stopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
stopBtn.Font = Enum.Font.GothamBold
stopBtn.TextSize = 14
stopBtn.Parent = mainFrame
local c2 = Instance.new("UICorner")
c2.CornerRadius = UDim.new(0, 4)
c2.Parent = stopBtn

stopBtn.MouseButton1Click:Connect(function()
    if state.running then
        state.running = false
        state.autoParry = false
        state.autoSpam = false
        state.highlight = false
        addLog("Всё остановлено")
        for _, child in ipairs(mainFrame:GetChildren()) do
            if child:IsA("TextButton") and child ~= stopBtn then
                child.BackgroundColor3 = Color3.fromRGB(60, 30, 30)
                child.Text = child.Text:gsub(": .*", ": ВЫКЛ")
            end
        end
    else
        state.running = true
        addLog("Скрипт запущен — выбери функции")
    end
    stopBtn.Text = state.running and "ОСТАНОВИТЬ ВСЁ" or "ЗАПУСТИТЬ ВСЁ"
    stopBtn.BackgroundColor3 = state.running and Color3.fromRGB(120, 20, 20) or Color3.fromRGB(20, 100, 20)
end)

local logLabel = Instance.new("TextLabel")
logLabel.Size = UDim2.new(1, -20, 0, 20)
logLabel.Position = UDim2.new(0, 10, 0, 220)
logLabel.BackgroundTransparency = 1
logLabel.Text = "ЛОГИ:"
logLabel.TextColor3 = Color3.fromRGB(170, 0, 255)
logLabel.Font = Enum.Font.GothamBold
logLabel.TextSize = 12
logLabel.TextXAlignment = Enum.TextXAlignment.Left
logLabel.Parent = mainFrame

local logBox = Instance.new("TextBox")
logBox.Size = UDim2.new(1, -20, 0, 165)
logBox.Position = UDim2.new(0, 10, 0, 245)
logBox.BackgroundColor3 = Color3.fromRGB(10, 10, 15)
logBox.BorderSizePixel = 1
logBox.BorderColor3 = Color3.fromRGB(60, 60, 80)
logBox.TextColor3 = Color3.fromRGB(200, 200, 200)
logBox.Font = Enum.Font.Code
logBox.TextSize = 11
logBox.TextWrapped = true
logBox.TextXAlignment = Enum.TextXAlignment.Left
logBox.TextYAlignment = Enum.TextYAlignment.Top
logBox.TextEditable = false
logBox.ClearTextOnFocus = false
logBox.Parent = mainFrame
local c3 = Instance.new("UICorner")
c3.CornerRadius = UDim.new(0, 4)
c3.Parent = logBox

local function refreshLogs()
    local text = ""
    for i = math.max(1, #logLines - 12), #logLines do
        text = text .. logLines[i] .. "\n"
    end
    logBox.Text = text
end

-- ========== ПОИСК МЯЧА ==========
local function findBall()
    local character = LocalPlayer.Character
    if not character or not character:FindFirstChild("HumanoidRootPart") then
        return nil, math.huge
    end
    local myPos = character.HumanoidRootPart.Position

    local bestBall, bestDist = nil, math.huge
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("BasePart") and (obj.Name:lower():find("ball") or obj.Name:lower():find("мяч")) then
            local dist = (obj.Position - myPos).Magnitude
            if dist < bestDist then
                bestDist = dist
                bestBall = obj
            end
        end
    end
    return bestBall, bestDist
end

-- ========== ПРОВЕРКА ФИОЛЕТОВОЙ ПОДСВЕТКИ ==========
local function hasPurpleHighlight(instance)
    if not instance then return false end
    for _, child in ipairs(instance:GetDescendants()) do
        if child:IsA("Highlight") then
            local c = child.FillColor
            -- фиолетовый: красный и синий высокие, зелёный низкий
            if c.R > 0.4 and c.B > 0.4 and c.G < 0.35 then
                return true
            end
        end
    end
    return false
end

-- ========== ПОДСВЕТКА ЦЕЛИ ==========
local function clearHighlight()
    if highlightInstance and highlightInstance.Parent then
        highlightInstance:Destroy()
    end
    highlightInstance = nil
end

local function applyHighlight(target)
    if not target then clearHighlight(); return end
    if highlightInstance and highlightInstance.Parent == target then return end
    clearHighlight()
    local hl = Instance.new("Highlight")
    hl.Name = "DeathBallHighlight"
    hl.Adornee = target
    hl.FillColor = CONFIG.HighlightColor
    hl.FillTransparency = 0.45
    hl.OutlineColor = CONFIG.HighlightColor
    hl.OutlineTransparency = 0
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Parent = target
    highlightInstance = hl
end

local function pressKey(key)
    local VirtualInputManager = game:GetService("VirtualInputManager")
    VirtualInputManager:SendKeyEvent(true, key, false, game)
    task.wait(0.02)
    VirtualInputManager:SendKeyEvent(false, key, false, game)
end

-- ========== ОСНОВНОЙ ЦИКЛ ==========
RunService.Heartbeat:Connect(function()
    if not state.running then clearHighlight(); return end
    if not state.autoParry and not state.autoSpam and not state.highlight then clearHighlight(); return end

    local ball, ballDist = findBall()
    if not ball then clearHighlight(); currentBall = nil; return end

    -- Проверяем, светится ли мяч или игрок фиолетовым (нацелен на нас)
    local targeted = hasPurpleHighlight(ball)
    if not targeted then
        local char = LocalPlayer.Character
        if char then targeted = hasPurpleHighlight(char) end
    end

    -- Подсветка мяча
    if state.highlight then
        if targeted then
            if currentBall ~= ball then
                currentBall = ball
                addLog("Мяч нацелен на тебя (" .. math.floor(ballDist) .. " studs)")
            end
            applyHighlight(ball)
        else
            if currentBall then addLog("Мяч больше не нацелен"); currentBall = nil end
            clearHighlight()
        end
    else
        clearHighlight()
    end

    -- Если мяч не нацелен на нас — не жмём
    if not targeted then return end

    local now = tick()

    -- Автоотбив по расстоянию мяча
    if state.autoParry and ballDist <= CONFIG.BallRange and now - lastParry >= CONFIG.ParryCooldown then
        pressKey(CONFIG.ParryKey)
        lastParry = now
        addLog("Отбив (мяч " .. math.floor(ballDist) .. " studs)")
    end

    -- Автоспам вблизи
    if state.autoSpam and ballDist <= CONFIG.SpamRange and now - lastSpam >= CONFIG.SpamCooldown then
        pressKey(CONFIG.SpamKey)
        lastSpam = now
    end
end)

addLog("Скрипт загружен. Всё выключено.")
addLog("Нажми кнопку в меню для активации.")
refreshLogs()

task.spawn(function()
    while true do
        task.wait(1)
        refreshLogs()
    end
end)

print("Принято. Death Ball Auto Parry по мячу загружен.")
