-- Blinvchuk atlas | Bee Swarm Simulator: авто-фарм + полёт к полю (клиентский скрипт)
if not identifyexecutor or identifyexecutor() == "" then
    return warn("Запусти через инжектор (Arceus)")
end
if getgenv().BlinvchukAtlasLoaded then return warn("[BlinvchukAtlas] Уже запущен") end
getgenv().BlinvchukAtlasLoaded = true

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local LP = Players.LocalPlayer

local Cfg = {
    Field = "Sunflower Field",
    Farm = false,
    Tokens = true,
    AutoConvert = true,
    ConvertAt = 0.98,
    FlySpeed = 70,  -- стадов в секунду
    FlyAbove = 6,   -- на сколько выше поверхности поля приземляться
}
local running = true
local conns = {}
local flightId = 0
local noclipConn = nil
local savedCollide = {}

local function char() return LP.Character end
local function hrp()
    local c = char()
    return c and c:FindFirstChild("HumanoidRootPart")
end
local function hum()
    local c = char()
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function pollen()
    local s = LP:FindFirstChild("CoreStats")
    if not s then return 0, 1 end
    local p, c = s:FindFirstChild("Pollen"), s:FindFirstChild("Capacity")
    return p and p.Value or 0, c and c.Value or 1
end

local function getField(name)
    local z = workspace:FindFirstChild("FlowerZones")
    return z and z:FindFirstChild(name or Cfg.Field)
end

local function fieldCenter(f)
    return Vector3.new(f.Position.X, f.Position.Y + f.Size.Y / 2 + Cfg.FlyAbove, f.Position.Z)
end

local function getHive()
    local h = workspace:FindFirstChild("Honeycombs")
    if not h then return end
    for _, c in ipairs(h:GetChildren()) do
        local o = c:FindFirstChild("Owner")
        if o and o.Value == LP then return c end
    end
end

-- Noclip на время полёта (клиентские коллизии своего персонажа)
local function startNoclip()
    if noclipConn then return end
    noclipConn = RunService.Stepped:Connect(function()
        local c = char()
        if not c then return end
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") then
                if savedCollide[p] == nil then savedCollide[p] = p.CanCollide end
                p.CanCollide = false
            end
        end
    end)
end

local function stopNoclip()
    if noclipConn then
        noclipConn:Disconnect()
        noclipConn = nil
    end
    for p, v in pairs(savedCollide) do
        if p.Parent then p.CanCollide = v end
    end
    table.clear(savedCollide)
    local h = hum()
    if h then h.PlatformStand = false end
end

-- Прямой полёт по прямой к точке, сквозь все постройки
local function flyTo(target)
    flightId += 1
    local myId = flightId
    local h = hum()
    if not (hrp() and h) then return false end
    startNoclip()
    h.PlatformStand = true
    local arrived = false
    while running and myId == flightId do
        local r = hrp()
        if not (r and r.Parent) then break end
        local diff = target - r.Position
        local dist = diff.Magnitude
        if dist < 1.5 then
            arrived = true
            break
        end
        local dt = RunService.Heartbeat:Wait()
        r.AssemblyLinearVelocity = Vector3.zero
        r.CFrame = r.CFrame + diff.Unit * math.min(Cfg.FlySpeed * dt, dist)
    end
    if myId == flightId then stopNoclip() end
    return arrived
end

local function randomInField(f)
    local s = f.Size
    return f.Position + Vector3.new(
        (math.random() - 0.5) * (s.X - 6), 0,
        (math.random() - 0.5) * (s.Z - 6))
end

local function inField(f)
    local r = hrp()
    if not r then return false end
    local d = r.Position - f.Position
    return math.abs(d.X) <= f.Size.X / 2 + 5 and math.abs(d.Z) <= f.Size.Z / 2 + 5
end

local function nearestToken(f)
    local folder = workspace:FindFirstChild("Collectibles")
    local r = hrp()
    if not (folder and r) then return end
    local best, bd = nil, math.huge
    for _, t in ipairs(folder:GetChildren()) do
        if t:IsA("BasePart") and t.Parent then
            local d = t.Position - f.Position
            if math.abs(d.X) <= f.Size.X / 2 + 5 and math.abs(d.Z) <= f.Size.Z / 2 + 5 then
                local dist = (t.Position - r.Position).Magnitude
                if dist < bd then best, bd = t, dist end
            end
        end
    end
    return best
end

local function convert()
    local hive = getHive()
    if not hive then return warn("[BlinvchukAtlas] Улей не найден") end
    local pad = hive:FindFirstChild("SpawnPos")
    if pad then flyTo(pad.Position + Vector3.new(0, 4, 0)) end
    task.wait(1)
    local ev = RS:FindFirstChild("Events")
    local cmd = ev and ev:FindFirstChild("PlayerHiveCommand")
    if cmd then pcall(function() cmd:FireServer("ToggleHoneyMaking") end) end
    local t = 0
    while running and Cfg.Farm and t < 90 do
        local p = pollen()
        if p <= 1 then break end
        task.wait(1)
        t += 1
    end
    task.wait(1)
end

local ok, err = pcall(function()
    -- Anti-AFK
    table.insert(conns, LP.Idled:Connect(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end))

    -- Авто-копание
    task.spawn(function()
        while running and task.wait(0.15) do
            if Cfg.Farm then
                local c = char()
                local tool = c and c:FindFirstChildOfClass("Tool")
                if tool then pcall(function() tool:Activate() end) end
            end
        end
    end)

    -- Основной цикл
    task.spawn(function()
        while running and task.wait(0.25) do
            if Cfg.Farm and hrp() and hum() then
                local f = getField()
                if f then
                    local p, cap = pollen()
                    if Cfg.AutoConvert and p >= cap * Cfg.ConvertAt then
                        convert()
                        flyTo(fieldCenter(f))
                    elseif not inField(f) then
                        flyTo(fieldCenter(f))
                        task.wait(0.5)
                    else
                        local tok = Cfg.Tokens and nearestToken(f)
                        local target = tok and tok.Position or randomInField(f)
                        local h = hum()
                        if h then h:MoveTo(target) end
                    end
                else
                    warn("[BlinvchukAtlas] Поле не найдено: " .. Cfg.Field)
                    Cfg.Farm = false
                end
            end
        end
    end)

    -- Меню
    local gui = Instance.new("ScreenGui")
    gui.Name = "BlinvchukAtlasGui"
    gui.ResetOnSpawn = false
    if syn and syn.protect_gui then syn.protect_gui(gui) end
    gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")

    local frame = Instance.new("Frame", gui)
    frame.Size = UDim2.fromOffset(210, 296)
    frame.Position = UDim2.fromOffset(20, 80)
    frame.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
    Instance.new("UICorner", frame)

    -- Перетаскивание меню
    local dragging, dragStart, startPos = false, nil, nil
    table.insert(conns, frame.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, dragStart, startPos = true, i.Position, frame.Position
        end
    end))
    table.insert(conns, UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - dragStart
            frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
                startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end))
    table.insert(conns, UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))

    local function style(b, h)
        b.BackgroundColor3 = Color3.fromRGB(55, 55, 65)
        b.TextColor3 = Color3.new(1, 1, 1)
        b.Font = Enum.Font.GothamBold
        b.TextSize = 13
        Instance.new("UICorner", b)
    end

    local label = Instance.new("TextLabel", frame)
    label.Size = UDim2.fromOffset(190, 20)
    label.Position = UDim2.fromOffset(10, 6)
    label.BackgroundTransparency = 1
    label.TextColor3 = Color3.new(1, 1, 1)
    label.Font = Enum.Font.GothamBold
    label.TextSize = 13
    label.Text = "Поле: " .. Cfg.Field

    -- Список полей: нажал на поле, и персонаж сразу летит к его центру
    local list = Instance.new("ScrollingFrame", frame)
    list.Size = UDim2.fromOffset(190, 120)
    list.Position = UDim2.fromOffset(10, 30)
    list.BackgroundColor3 = Color3.fromRGB(40, 40, 48)
    list.BorderSizePixel = 0
    list.ScrollBarThickness = 4
    list.AutomaticCanvasSize = Enum.AutomaticSize.Y
    list.CanvasSize = UDim2.new()
    local layout = Instance.new("UIListLayout", list)
    layout.Padding = UDim.new(0, 3)
    Instance.new("UICorner", list)

    local zones = workspace:FindFirstChild("FlowerZones")
    local names = {}
    if zones then
        for _, z in ipairs(zones:GetChildren()) do
            if z:IsA("BasePart") then table.insert(names, z.Name) end
        end
        table.sort(names)
    else
        warn("[BlinvchukAtlas] FlowerZones не найден, список полей пуст")
    end

    for _, name in ipairs(names) do
        local b = Instance.new("TextButton", list)
        b.Size = UDim2.new(1, -6, 0, 24)
        b.Text = name
        style(b)
        b.TextSize = 12
        b.MouseButton1Click:Connect(function()
            Cfg.Field = name
            label.Text = "Поле: " .. name
            local f = getField(name)
            if f then
                task.spawn(function() flyTo(fieldCenter(f)) end)
            end
        end)
    end

    local function button(text, y, cb)
        local b = Instance.new("TextButton", frame)
        b.Size = UDim2.fromOffset(190, 28)
        b.Position = UDim2.fromOffset(10, y)
        b.Text = text
        style(b)
        b.MouseButton1Click:Connect(function() cb(b) end)
        return b
    end

    button("Авто-фарм: ВЫКЛ", 158, function(b)
        Cfg.Farm = not Cfg.Farm
        b.Text = "Авто-фарм: " .. (Cfg.Farm and "ВКЛ" or "ВЫКЛ")
    end)
    button("Токены: ВКЛ", 190, function(b)
        Cfg.Tokens = not Cfg.Tokens
        b.Text = "Токены: " .. (Cfg.Tokens and "ВКЛ" or "ВЫКЛ")
    end)
    button("Авто-конвертация: ВКЛ", 222, function(b)
        Cfg.AutoConvert = not Cfg.AutoConvert
        b.Text = "Авто-конвертация: " .. (Cfg.AutoConvert and "ВКЛ" or "ВЫКЛ")
    end)
    button("Закрыть скрипт", 254, function()
        getgenv().BlinvchukAtlasCleanup()
    end)

    getgenv().BlinvchukAtlasCleanup = function()
        running = false
        Cfg.Farm = false
        flightId += 1
        stopNoclip()
        for _, c in ipairs(conns) do c:Disconnect() end
        gui:Destroy()
        getgenv().BlinvchukAtlasLoaded = nil
    end
end)

if not ok then
    warn("[BlinvchukAtlas] Ошибка: " .. tostring(err))
    getgenv().BlinvchukAtlasLoaded = nil
end
