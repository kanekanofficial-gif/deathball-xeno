-- Death Ball: Auto Parry по мячу (Xeno) — быстрая реакция + перемещаемое меню
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

local CONFIG = {
    ParryKey = Enum.KeyCode.F,
    SpamKey = Enum.KeyCode.F,
    BallRange = 32,
    SpamRange = 18,
    LeadTime = 0.12,
    ParryCooldown = 0.08,
    SpamCooldown = 0.04,
    HighlightColor = Color3.fromRGB(170, 0, 255),
    ScanInterval = 0.4,
    ToggleMenuKey = Enum.KeyCode.RightControl,
}

local state = { autoParry = false, autoSpam = false, highlight = false, running = false }
local lastParry, lastSpam = 0, 0
local currentBall, highlightInstance = nil, nil
local logLines = {}

local ballCandidates = {}
local lastFullScan = 0
local prevBallPos = nil
local prevBallTime = 0

local function addLog(text)
    table.insert(logLines, "[" .. os.date("%H:%M:%S") .. "] " .. text)
    if #logLines > 30 then table.remove(logLines, 1) end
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
mainFrame.Active = true
mainFrame.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = mainFrame

-- Заголовок (за него тянем)
local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -70, 0, 35)
title.Position = UDim2.new(0, 0, 0, 5)
title.BackgroundTransparency = 1
title.Text = "DEATH BALL — БЫСТРАЯ РЕАКЦИЯ"
title.TextColor3 = Color3.fromRGB(170, 0, 255)
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.Active = true
title.Parent = mainFrame

-- Кнопка свернуть
local minimizeBtn = Instance.new("TextButton")
minimizeBtn.Size = UDim2.new(0, 28, 0, 24)
minimizeBtn.Position = UDim2.new(1, -62, 0, 8)
minimizeBtn.BackgroundColor3 = Color3.fromRGB(60, 60, 80)
minimizeBtn.BorderSizePixel = 0
minimizeBtn.Text = "—"
minimizeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
minimizeBtn.Font = Enum.Font.GothamBold
minimizeBtn.TextSize = 16
minimizeBtn.Parent = mainFrame
local mc = Instance.new("UICorner")
mc.CornerRadius = UDim.new(0, 4)
mc.Parent = minimizeBtn

-- Кнопка закрыть
local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.new(0, 28, 0, 24)
closeBtn.Position = UDim2.new(1, -30, 0, 8)
closeBtn.BackgroundColor3 = Color3.fromRGB(120, 20, 20)
closeBtn.BorderSizePixel = 0
closeBtn.Text = "X"
closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 14
closeBtn.Parent = mainFrame
local cc = Instance.new("UICorner")
cc.CornerRadius = UDim.new(0, 4)
cc.Parent = closeBtn

-- Маленькая кнопка-иконка
local miniBtn = Instance.new("TextButton")
miniBtn.Size = UDim2.new(0, 44, 0, 44)
miniBtn.Position = UDim2.new(0, 20, 0, 80)
miniBtn.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
miniBtn.BorderSizePixel = 2
miniBtn.BorderColor3 = Color3.fromRGB(170, 0, 255)
miniBtn.Text = "DB"
miniBtn.TextColor3 = Color3.fromRGB(170, 0, 255)
miniBtn.Font = Enum.Font.GothamBold
miniBtn.TextSize = 16
miniBtn.Visible = false
miniBtn.Active = true
miniBtn.Parent = screenGui
local mbc = Instance.new("UICorner")
mbc.CornerRadius = UDim.new(0, 8)
mbc.Parent = miniBtn

-- ========== ПЕРЕМЕЩЕНИЕ ==========
local function makeDraggable(frame, dragArea)
    local dragging = false
    local dragStart, startPos

    dragArea.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
end

makeDraggable(mainFrame, title)
makeDraggable(miniBtn, miniBtn)

-- ========== СВОРАЧИВАНИЕ / ЗАКРЫТИЕ ==========
local function setMenuVisible(v)
    mainFrame.Visible = v
    miniBtn.Visible = not v and screenGui.Enabled
    if not v then
        -- переносим иконку туда, где было меню
        miniBtn.Position = mainFrame.Position
    end
end

minimizeBtn.MouseButton1Click:Connect(function()
    setMenuVisible(false)
    addLog("Меню свёрнуто. RightCtrl — открыть")
end)

closeBtn.MouseButton1Click:Connect(function()
    mainFrame.Visible = false
    miniBtn.Visible = false
    addLog("Меню закрыто. RightCtrl — открыть")
end)

miniBtn.MouseButton1Click:Connect(function()
    mainFrame.Position = miniBtn.Position
    setMenuVisible(true)
end)

UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.KeyCode == CONFIG.ToggleMenuKey then
        screenGui.Enabled = true
        setMenuVisible(true)
        addLog("Меню открыто")
    end
end)

-- ========== КНОПКИ ФУНКЦИЙ ==========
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
        addLog(text .. " -> " .. (state[key] and "ВКЛ" or "ВЫКЛ"))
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

stopBtn = Instance.new("TextButton")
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
            if child:IsA("TextButton") and child ~= stopBtn and child ~= minimizeBtn and child ~= closeBtn then
                child.BackgroundColor3 = Color3.fromRGB(60, 30, 30)
                child.Text = child.Text:gsub(": .*", ": ВЫКЛ")
            end
        end
    else
        state.running = true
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
local function fullScanBalls()
    ballCandidates = {}
    for _, obj in ipairs(workspace:GetChildren()) do
        if obj:IsA("BasePart") and (obj.Name:lower():find("ball") or obj.Name:lower():find("мяч")) then
            table.insert(ballCandidates, obj)
        elseif obj:IsA("Model") or obj:IsA("Folder") then
            for _, p in ipairs(obj:GetChildren()) do
                if p:IsA("BasePart") and (p.Name:lower():find("ball") or p.Name:lower():find("мяч")) then
                    table.insert(ballCandidates, p)
                end
            end
        end
    end
end

local function findBall()
    local char = LocalPlayer.Character
    if not char or not char:FindFirstChild("HumanoidRootPart") then return nil, math.huge end
    local myPos = char.HumanoidRootPart.Position

    local now = tick()
    if now - lastFullScan >= CONFIG.ScanInterval then
        lastFullScan = now
        fullScanBalls()
    end

    local best, bestDist = nil, math.huge
    for _, ball in ipairs(ballCandidates) do
        if ball and ball.Parent then
            local dist = (ball.Position - myPos).Magnitude - (ball.Size.Magnitude * 0.5)
            if dist < bestDist then bestDist = dist; best = ball end
        end
    end
    return best, bestDist
end

local function hasPurpleHighlight(instance)
    if not instance then return false end
    for _, child in ipairs(instance:GetChildren()) do
        if child:IsA("Highlight") then
            local c = child.FillColor
            if c.R > 0.4 and c.B > 0.4 and c.G < 0.35 then return true end
        end
    end
    return false
end

local function clearHighlight()
    if highlightInstance and highlightInstance.Parent then highlightInstance:Destroy() end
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

local VIM = game:GetService("VirtualInputManager")
local function pressKey(key)
    VIM:SendKeyEvent(true, key, false, game)
    VIM:SendKeyEvent(false, key, false, game)
end

-- ========== ОСНОВНОЙ ЦИКЛ ==========
RunService.Heartbeat:Connect(function()
    if not state.running then clearHighlight(); return end
    if not state.autoParry and not state.autoSpam and not state.highlight then clearHighlight(); return end

    local char = LocalPlayer.Character
    if not char or not char:FindFirstChild("HumanoidRootPart") then clearHighlight(); return end
    local myPos = char.HumanoidRootPart.Position

    local charHighlighted = hasPurpleHighlight(char)
    local ball, ballDist = findBall()
    if not ball then clearHighlight(); currentBall = nil; return end

    local targeted = charHighlighted or hasPurpleHighlight(ball)

    local now = tick()
    local closingSpeed = 0
    if prevBallPos and prevBallTime > 0 then
        local dt = now - prevBallTime
        if dt > 0.001 then
            local prevDist = (prevBallPos - myPos).Magnitude
            closingSpeed = (prevDist - (ball.Position - myPos).Magnitude) / dt
        end
    end
    prevBallPos = ball.Position
    prevBallTime = now

    local predictedDist = ballDist - math.max(0, closingSpeed) * CONFIG.LeadTime

    if state.highlight then
        if targeted then
            if currentBall ~= ball then
                currentBall = ball
                addLog("Цель: мяч (" .. math.floor(ballDist) .. " studs)")
            end
            applyHighlight(ball)
        else
            if currentBall then addLog("Цель потеряна"); currentBall = nil end
            clearHighlight()
        end
    else
        clearHighlight()
    end

    if not targeted then return end

    if state.autoParry and predictedDist <= CONFIG.BallRange and now - lastParry >= CONFIG.ParryCooldown then
        pressKey(CONFIG.ParryKey)
        lastParry = now
        addLog("Отбив (d=" .. math.floor(ballDist) .. ", v=" .. math.floor(closingSpeed) .. ")")
    end

    if state.autoSpam and predictedDist <= CONFIG.SpamRange and now - lastSpam >= CONFIG.SpamCooldown then
        pressKey(CONFIG.SpamKey)
        lastSpam = now
    end
end)

addLog("Скрипт загружен. Всё выключено.")
refreshLogs()

task.spawn(function()
    while true do
        task.wait(1)
        refreshLogs()
    end
end)

print("Принято. Death Ball с перемещаемым меню загружен.")
