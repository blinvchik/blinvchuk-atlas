-- Blinvchuk Atlas 1.0 | UI + вкладка Debug (клиентский скрипт, Arceus)
if not identifyexecutor or identifyexecutor() == "" then
    return warn("Запусти через инжектор (Arceus)")
end
if getgenv().AtlasLoaded then return warn("[Atlas] Уже запущен") end
getgenv().AtlasLoaded = true

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local TeleportService = game:GetService("TeleportService")
local LP = Players.LocalPlayer

-- ========== Состояние ==========
local running = true
local conns = {}
local Cfg = {}      -- состояние переключателей: ключ -> true/false
local Rares = {}    -- выбранные редкие ресурсы: имя -> true/false
local orig = setmetatable({}, { __mode = "k" })       -- оригинальные значения свойств
local guiOrig = setmetatable({}, { __mode = "k" })    -- оригинальный Enabled у ScreenGui игры
local touchOrig = setmetatable({}, { __mode = "k" })  -- оригинальный CanTouch у частей персонажа
local hiddenSets = {}                                 -- ключ -> набор скрытых объектов
local lastCount = {}
local gui, con, conList, fab
local addLine = nil
local logBuf = {}
local busy = false
local nearKill = false
local flightId = 0
local noclipConn = nil
local savedCollide = setmetatable({}, { __mode = "k" })
local TweenSpeed = 1000   -- стадов в секунду (меняется в Farming -> Tween Fly)

-- ========== Лог ==========
local function log(msg)
    local line = "[" .. os.date("%H:%M:%S") .. "] " .. tostring(msg)
    if addLine then addLine(line) else table.insert(logBuf, line) end
end

-- ========== Хелперы персонажа ==========
local function char() return LP.Character end
local function hrp()
    local c = char()
    return c and c:FindFirstChild("HumanoidRootPart")
end
local function hum()
    local c = char()
    return c and c:FindFirstChildOfClass("Humanoid")
end

-- ========== Скрытие / восстановление объектов (только визуал, локально) ==========
local function setVisible(obj, visible)
    local function one(o)
        local isT = o:IsA("BasePart") or o:IsA("Decal") or o:IsA("Texture")
        local isE = o:IsA("ParticleEmitter") or o:IsA("Trail") or o:IsA("Beam")
            or o:IsA("Smoke") or o:IsA("Fire") or o:IsA("Sparkles") or o:IsA("BillboardGui")
        if not (isT or isE) then return end
        if not visible then
            if orig[o] == nil then
                if isT then orig[o] = o.Transparency else orig[o] = o.Enabled end
            end
            if isT then o.Transparency = 1 else o.Enabled = false end
        elseif orig[o] ~= nil then
            if isT then o.Transparency = orig[o] else o.Enabled = orig[o] end
            orig[o] = nil
        end
    end
    one(obj)
    for _, d in ipairs(obj:GetDescendants()) do one(d) end
end

local function getSet(key)
    if not hiddenSets[key] then hiddenSets[key] = setmetatable({}, { __mode = "k" }) end
    return hiddenSets[key]
end

local function hide(key, obj)
    local set = getSet(key)
    if set[obj] then return end
    set[obj] = true
    pcall(setVisible, obj, false)
end

local function restoreKey(key)
    local set = hiddenSets[key]
    if not set then return end
    for obj in pairs(set) do
        if obj and obj.Parent then pcall(setVisible, obj, true) end
    end
    hiddenSets[key] = nil
    lastCount[key] = nil
end

local function report(key, n)
    local was = lastCount[key]
    lastCount[key] = n
    if was == nil or (was == 0) ~= (n == 0) then
        log(key .. ": найдено объектов — " .. n)
    end
end

-- ========== Что скрывать / удалять (по именам в workspace) ==========
local Hide = {
    ["Hide Tokens"]          = { folders = { "Collectibles" } },
    ["Hide Bees"]            = { folders = { "Bees" } },
    ["Hide Flowers"]         = { folders = { "Flowers" } },
    ["Hide Precise Targets"] = { names = { "PreciseTarget", "Precise Target" } },
    ["Hide Duped Tokens"]    = { names = { "DupedToken", "Duped Token", "DupeToken" } },
    ["Hide Marks"]           = { names = { "Mark", "Marks", "BeeMark" } },
}
local Destroy = {
    ["Destroy Balloons"]    = { folders = { "Balloons" } },
    ["Destroy Decorations"] = { folders = { "Decorations" } },
}
local FenceWords = { "fence", "gate" }

local function folderChildren(name)
    local f = workspace:FindFirstChild(name)
    return f and f:GetChildren() or {}
end

local function toSet(list)
    local s = {}
    for _, v in ipairs(list) do s[v] = true end
    return s
end

-- Быстрый проход (папки): скрыть / удалить содержимое
local function passFolders()
    for key, def in pairs(Hide) do
        if Cfg[key] and def.folders then
            local n = 0
            for _, fn in ipairs(def.folders) do
                for _, o in ipairs(folderChildren(fn)) do
                    if o and o.Parent then hide(key, o) n += 1 end
                end
            end
            if key ~= "Hide Tokens" then report(key, n) end
        end
    end
    for key, def in pairs(Destroy) do
        if Cfg[key] then
            local n = 0
            for _, fn in ipairs(def.folders) do
                for _, o in ipairs(folderChildren(fn)) do
                    if o and o.Parent then
                        pcall(function() o:Destroy() end)
                        n += 1
                    end
                end
            end
            if n > 0 then log(key .. ": удалено объектов — " .. n) end
        end
    end
end

-- Тяжёлый проход (весь workspace по именам и классам), раз в 3 секунды
local function passNames()
    local active = {}
    for key, def in pairs(Hide) do
        if Cfg[key] and def.names then active[key] = toSet(def.names) end
    end
    local wantParticles = Cfg["Hide Particles"]
    local wantTex = Cfg["Destroy Textures"]
    if next(active) == nil and not wantParticles and not wantTex then return end

    local counts = {}
    local destroyed = 0
    local i = 0
    for _, d in ipairs(workspace:GetDescendants()) do
        i += 1
        if i % 2000 == 0 then task.wait() end
        if d and d.Parent then
            for key, set in pairs(active) do
                if set[d.Name] then
                    hide(key, d)
                    counts[key] = (counts[key] or 0) + 1
                end
            end
            if wantParticles and (d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam")
                or d:IsA("Smoke") or d:IsA("Fire") or d:IsA("Sparkles")) then
                hide("Hide Particles", d)
            end
            if wantTex then
                if d:IsA("Texture") then
                    pcall(function() d:Destroy() end)
                    destroyed += 1
                elseif d:IsA("Decal") and d.Parent then
                    local pn = string.lower(d.Parent.Name)
                    for _, w in ipairs(FenceWords) do
                        if string.find(pn, w, 1, true) then
                            pcall(function() d:Destroy() end)
                            destroyed += 1
                            break
                        end
                    end
                end
            end
        end
    end
    for key in pairs(active) do report(key, counts[key] or 0) end
    if destroyed > 0 then log("Destroy Textures: удалено текстур — " .. destroyed) end
end

-- ========== Скрытие интерфейса игры (BSS UI) ==========
local function applyBssUi(hidden)
    local pg = LP:FindFirstChildOfClass("PlayerGui")
    if not pg then return end
    for _, g in ipairs(pg:GetChildren()) do
        if g:IsA("ScreenGui") and g ~= gui then
            if hidden then
                if guiOrig[g] == nil then guiOrig[g] = g.Enabled end
                g.Enabled = false
            elseif guiOrig[g] ~= nil then
                g.Enabled = guiOrig[g]
                guiOrig[g] = nil
            end
        end
    end
end

-- ========== Анонимный режим (скрывает ник над своим персонажем) ==========
local function applyAnon(on)
    local h = hum()
    if h then
        h.DisplayDistanceType = on and Enum.HumanoidDisplayDistanceType.None
            or Enum.HumanoidDisplayDistanceType.Viewer
    end
end

-- ========== Anti Kill Blocks ==========
-- Когда рядом красный / опасный блок, у частей своего персонажа отключается CanTouch,
-- чтобы блок не засчитал касание. Вдали от блоков CanTouch возвращается (иначе не собираются токены).
local KillWords = { "kill", "lava", "damage", "hurt", "spike", "death", "deadly", "acid", "poison", "trap" }
local KILL_RADIUS = 14
local KillSkipFolders = { "Collectibles", "Flowers", "Bees", "Particles", "Balloons" }
local killParams = OverlapParams.new()
killParams.FilterType = Enum.RaycastFilterType.Exclude

local function isDangerPart(p)
    if not p:IsA("BasePart") or p.Transparency > 0.9 then return false end
    local n = string.lower(p.Name)
    for _, w in ipairs(KillWords) do
        if string.find(n, w, 1, true) then return true end
    end
    local c = p.Color
    return c.R > 0.7 and c.G < 0.25 and c.B < 0.25
end

local function setCharTouch(canTouch)
    local c = char()
    if not c then return end
    for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") then
            if not canTouch then
                if touchOrig[p] == nil then touchOrig[p] = p.CanTouch end
                p.CanTouch = false
            elseif touchOrig[p] ~= nil then
                p.CanTouch = touchOrig[p]
                touchOrig[p] = nil
            end
        end
    end
end

local function killFilter()
    local list = {}
    local c = char()
    if c then table.insert(list, c) end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character then table.insert(list, p.Character) end
    end
    for _, n in ipairs(KillSkipFolders) do
        local f = workspace:FindFirstChild(n)
        if f then table.insert(list, f) end
    end
    return list
end

local function passKill()
    if not Cfg["Anti Kill Blocks"] then return end
    local r = hrp()
    if not r then return end
    killParams.FilterDescendantsInstances = killFilter()
    local found = nil
    for _, p in ipairs(workspace:GetPartBoundsInRadius(r.Position, KILL_RADIUS, killParams)) do
        if isDangerPart(p) then found = p break end
    end
    if found and not nearKill then
        nearKill = true
        log("Anti Kill Blocks: рядом опасный блок «" .. found.Name .. "», касания отключены")
    elseif not found and nearKill then
        nearKill = false
        log("Anti Kill Blocks: опасных блоков рядом нет, касания включены")
    end
    setCharTouch(found == nil)
end

-- ========== Tween Fly: прямой полёт к полю сквозь постройки ==========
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
        r.CFrame = r.CFrame + diff.Unit * math.min(TweenSpeed * dt, dist)
    end
    if myId == flightId then stopNoclip() end
    return arrived
end

local function flyToField(name)
    local z = workspace:FindFirstChild("FlowerZones")
    local f = z and z:FindFirstChild(name)
    if not f then return log("Tween: поле не найдено — " .. name) end
    log("Tween: лечу на " .. name .. " (скорость " .. TweenSpeed .. ")")
    task.spawn(function()
        local target = Vector3.new(f.Position.X, f.Position.Y + f.Size.Y / 2 + 6, f.Position.Z)
        if flyTo(target) then log("Tween: прилетел на " .. name) end
    end)
end

-- ========== Проход по игрокам и мелкие периодические задачи (раз в секунду) ==========
local function passPlayers()
    if Cfg["Hide Other Players"] then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and p.Character then hide("Hide Other Players", p.Character) end
        end
    end
    if Cfg["Anonymous Mode"] then applyAnon(true) end
    if Cfg["Anti Lag"] then pcall(function() Lighting.ClockTime = 0 end) end
    if Cfg["Hide BSS UI"] then applyBssUi(true) end
end

local function refreshAll()
    pcall(passFolders)
    pcall(passPlayers)
    if not busy then
        busy = true
        task.spawn(function()
            pcall(passNames)
            busy = false
        end)
    end
end

-- ========== Обработчики переключателей ==========
local Handlers = {}
local lagOrig = nil

Handlers["Anti Lag"] = function(v)
    if v then
        if not lagOrig then
            lagOrig = {
                q = settings().Rendering.QualityLevel,
                clock = Lighting.ClockTime,
                shadows = Lighting.GlobalShadows,
            }
        end
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
        Lighting.GlobalShadows = false
        Lighting.ClockTime = 0
        log("Anti Lag: графика на минимум, ночь (только визуал)")
    elseif lagOrig then
        settings().Rendering.QualityLevel = lagOrig.q
        Lighting.GlobalShadows = lagOrig.shadows
        Lighting.ClockTime = lagOrig.clock
        lagOrig = nil
    end
end

Handlers["Disable 3D Rendering"] = function(v)
    RunService:Set3dRenderingEnabled(not v)
end

Handlers["Anonymous Mode"] = function(v) applyAnon(v) end
Handlers["Hide BSS UI"] = function(v) applyBssUi(v) end
Handlers["Show Atlas Console"] = function(v) if con then con.Visible = v end end
Handlers["Mobile Toggle Button"] = function(v) if fab then fab.Visible = v end end
Handlers["Anti Kill Blocks"] = function(v)
    if not v then
        nearKill = false
        setCharTouch(true)
    end
end

-- Флаги без готовой логики (пока заглушки)
local Stubs = {
    ["Farm Multiple Fields"] = true,
    ["Run without autofarm"] = true,
    ["Fast Shower Tween"] = true,
    ["Fast Coconut Tween"] = true,
    ["Fast Tween To Rares"] = true,
}

local function applyToggle(key, v)
    Cfg[key] = v
    log(key .. ": " .. (v and "ВКЛ" or "ВЫКЛ"))
    local h = Handlers[key]
    if h then
        local ok2, e2 = pcall(h, v)
        if not ok2 then log("Ошибка " .. key .. ": " .. tostring(e2)) end
    end
    if Stubs[key] and v then log(key .. ": флаг сохранён, логики пока нет") end
    if v and (Destroy[key] or key == "Destroy Textures") then
        log(key .. ": удалённое вернётся только после перезахода")
    end
    if not v and hiddenSets[key] then restoreKey(key) end
    if v then refreshAll() end
end

-- ========== UI ==========
local BG = Color3.fromRGB(24, 24, 28)
local PANEL = Color3.fromRGB(28, 28, 32)
local HEAD = Color3.fromRGB(45, 45, 50)
local BLUE = Color3.fromRGB(43, 76, 126)
local BOX = Color3.fromRGB(38, 52, 110)
local BTN = Color3.fromRGB(34, 34, 38)
local BTNSEL = Color3.fromRGB(58, 58, 66)
local WHITE = Color3.new(1, 1, 1)
local LEFT = Enum.TextXAlignment.Left

local function new(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    if parent then o.Parent = parent end
    return o
end
local function corner(o, r) new("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
local function vlist(parent, pad)
    new("UIListLayout", { Padding = UDim.new(0, pad), SortOrder = Enum.SortOrder.LayoutOrder }, parent)
end
local order = 0
local function nextOrder() order += 1 return order end

-- Перетаскивание: двигается только окно, мир (камера) не трогается, т.к. Active = true
local function makeDraggable(handle, target, onTap)
    handle.Active = true
    local dragging, startMouse, startPos, moved = false, nil, nil, false
    table.insert(conns, handle.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, moved = true, false
            startMouse, startPos = i.Position, target.Position
            local c
            c = i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    c:Disconnect()
                    if not moved and onTap then onTap() end
                end
            end)
        end
    end))
    table.insert(conns, UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
            or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - startMouse
            if d.Magnitude > 6 then moved = true end
            target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
                startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end))
end

local function section(page, title)
    local box = new("Frame", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = PANEL, BorderSizePixel = 0, LayoutOrder = nextOrder(),
    }, page)
    corner(box, 6)
    vlist(box, 0)
    local head = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = HEAD, BorderSizePixel = 0,
        Text = "  " .. title, TextXAlignment = LEFT, TextColor3 = WHITE,
        Font = Enum.Font.GothamBold, TextSize = 15, AutoButtonColor = false, LayoutOrder = 1,
    }, box)
    corner(head, 6)
    local arrow = new("TextLabel", {
        Size = UDim2.fromOffset(28, 32), Position = UDim2.new(1, -32, 0, 0),
        BackgroundTransparency = 1, Text = "▼", TextColor3 = WHITE,
        Font = Enum.Font.GothamBold, TextSize = 14,
    }, head)
    local body = new("Frame", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1, LayoutOrder = 2,
    }, box)
    new("UIPadding", {
        PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10),
        PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8),
    }, body)
    vlist(body, 6)
    head.MouseButton1Click:Connect(function()
        body.Visible = not body.Visible
        arrow.Text = body.Visible and "▼" or "▲"
    end)
    return body
end

-- Чекбокс: onSet(v) вызывается при нажатии
local function checkbox(parent, label, info, onSet)
    local row = new("Frame", {
        Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, LayoutOrder = nextOrder(),
    }, parent)
    local box = new("TextButton", {
        Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(0, 2),
        BackgroundColor3 = BOX, Text = "", TextColor3 = WHITE,
        Font = Enum.Font.GothamBold, TextSize = 18, AutoButtonColor = false,
    }, row)
    corner(box, 5)
    new("TextLabel", {
        Size = UDim2.new(1, -80, 1, 0), Position = UDim2.fromOffset(36, 0),
        BackgroundTransparency = 1, Text = label, TextColor3 = WHITE,
        Font = Enum.Font.Gotham, TextSize = 15, TextXAlignment = LEFT,
    }, row)
    local state = false
    box.MouseButton1Click:Connect(function()
        state = not state
        box.Text = state and "✓" or ""
        onSet(state)
    end)
    if info then
        local ib = new("TextButton", {
            Size = UDim2.fromOffset(24, 24), Position = UDim2.new(1, -28, 0, 3),
            BackgroundTransparency = 1, Text = "i", TextColor3 = Color3.fromRGB(190, 190, 200),
            Font = Enum.Font.GothamBold, TextSize = 14,
        }, row)
        corner(ib, 12)
        new("UIStroke", { Color = Color3.fromRGB(190, 190, 200), Thickness = 1.5 }, ib)
        ib.MouseButton1Click:Connect(function() log("Инфо — " .. label .. ": " .. info) end)
    end
end

local function toggleRow(parent, key, info)
    Cfg[key] = false
    checkbox(parent, key, info, function(v) applyToggle(key, v) end)
end

-- Выпадающий список внутри панели
local function dropdown(parent, title, items)
    local wrap = new("Frame", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1, LayoutOrder = nextOrder(),
    }, parent)
    vlist(wrap, 4)
    local btn = new("TextButton", {
        Size = UDim2.new(0, 230, 0, 32), BackgroundColor3 = HEAD, BorderSizePixel = 0,
        Text = "  " .. title, TextXAlignment = LEFT, TextColor3 = WHITE,
        Font = Enum.Font.GothamBold, TextSize = 15, AutoButtonColor = false, LayoutOrder = 1,
    }, wrap)
    corner(btn, 6)
    local arrow = new("TextLabel", {
        Size = UDim2.fromOffset(28, 32), Position = UDim2.new(1, -32, 0, 0),
        BackgroundTransparency = 1, Text = "▼", TextColor3 = WHITE,
        Font = Enum.Font.GothamBold, TextSize = 14,
    }, btn)
    local list = new("Frame", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1, Visible = false, LayoutOrder = 2,
    }, wrap)
    new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 4) }, list)
    vlist(list, 4)
    btn.MouseButton1Click:Connect(function()
        list.Visible = not list.Visible
        arrow.Text = list.Visible and "▲" or "▼"
    end)
    for _, name in ipairs(items) do
        Rares[name] = false
        checkbox(list, name, nil, function(v)
            Rares[name] = v
            log("Rares List: " .. name .. " — " .. (v and "выбрано" or "снято"))
        end)
    end
end

local RaresItems = {
    "Red Extract", "Blue Extract", "Oil", "Enzyme", "Glue", "Tropical Drink",
    "Purple Potion", "Super Smoothie", "Turpentine", "Field Dice", "Loaded Dice",
    "Smooth Dice", "Royal Jelly", "Basic Egg", "Silver Egg", "Gold Egg",
    "Diamond Egg", "Mythic Egg", "Star Egg",
}

local ok, err = pcall(function()
    gui = new("ScreenGui", {
        Name = "BlinvchukAtlas", ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })
    if syn and syn.protect_gui then pcall(syn.protect_gui, gui) end
    local okP = pcall(function() gui.Parent = game:GetService("CoreGui") end)
    if not okP or not gui.Parent then
        gui.Parent = (gethui and gethui()) or LP:WaitForChild("PlayerGui")
    end

    -- Главное окно
    local W, H, HH = 540, 310, 40
    local main = new("Frame", {
        Name = "Main", Size = UDim2.fromOffset(W, H),
        Position = UDim2.new(0.5, -W / 2, 0.5, -H / 2),
        BackgroundColor3 = BG, BorderSizePixel = 0, Active = true, ClipsDescendants = true,
    }, gui)
    corner(main, 8)

    local header = new("Frame", {
        Size = UDim2.new(1, 0, 0, HH), BackgroundColor3 = BLUE, BorderSizePixel = 0,
    }, main)
    new("TextLabel", {
        Size = UDim2.new(1, -100, 1, 0), Position = UDim2.fromOffset(14, 0),
        BackgroundTransparency = 1, Text = "Blinvchuk Atlas 1.0", TextColor3 = WHITE,
        Font = Enum.Font.GothamBold, TextSize = 17, TextXAlignment = LEFT,
    }, header)
    makeDraggable(header, main)

    local body = new("Frame", {
        Size = UDim2.new(1, 0, 1, -HH), Position = UDim2.fromOffset(0, HH),
        BackgroundTransparency = 1,
    }, main)

    local collapsed = false
    local colBtn = new("TextButton", {
        Size = UDim2.fromOffset(40, HH), Position = UDim2.new(1, -86, 0, 0),
        BackgroundTransparency = 1, Text = "▼", TextColor3 = WHITE,
        Font = Enum.Font.GothamBold, TextSize = 18,
    }, header)
    colBtn.MouseButton1Click:Connect(function()
        collapsed = not collapsed
        body.Visible = not collapsed
        main.Size = collapsed and UDim2.fromOffset(W, HH) or UDim2.fromOffset(W, H)
        colBtn.Text = collapsed and "▲" or "▼"
    end)
    local closeBtn = new("TextButton", {
        Size = UDim2.fromOffset(40, HH), Position = UDim2.new(1, -44, 0, 0),
        BackgroundTransparency = 1, Text = "✕", TextColor3 = WHITE,
        Font = Enum.Font.GothamBold, TextSize = 16,
    }, header)
    closeBtn.MouseButton1Click:Connect(function() getgenv().AtlasCleanup() end)

    -- Сайдбар
    local side = new("ScrollingFrame", {
        Size = UDim2.new(0, 150, 1, 0), BackgroundColor3 = BG, BorderSizePixel = 0,
        ScrollBarThickness = 3, AutomaticCanvasSize = Enum.AutomaticSize.Y,
        CanvasSize = UDim2.new(),
    }, body)
    new("UIPadding", {
        PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
        PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8),
    }, side)
    vlist(side, 6)

    -- Страницы
    local pagesHost = new("Frame", {
        Size = UDim2.new(1, -150, 1, 0), Position = UDim2.fromOffset(150, 0),
        BackgroundTransparency = 1,
    }, body)

    local tabs = { "Farming", "Combat", "Quests", "Planters", "Toys", "RBC", "Webhook", "Config", "Debug" }
    local pages, tabBtns = {}, {}
    local function showTab(name)
        for n, p in pairs(pages) do p.Visible = (n == name) end
        for n, b in pairs(tabBtns) do b.BackgroundColor3 = (n == name) and BTNSEL or BTN end
    end
    for _, name in ipairs(tabs) do
        local b = new("TextButton", {
            Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = BTN, BorderSizePixel = 0,
            Text = "  " .. name, TextXAlignment = LEFT, TextColor3 = WHITE,
            Font = Enum.Font.GothamBold, TextSize = 14, AutoButtonColor = false,
            LayoutOrder = nextOrder(),
        }, side)
        corner(b, 6)
        tabBtns[name] = b
        local p = new("ScrollingFrame", {
            Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
            ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.Y,
            CanvasSize = UDim2.new(), Visible = false,
        }, pagesHost)
        new("UIPadding", {
            PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 10),
            PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8),
        }, p)
        vlist(p, 8)
        pages[name] = p
        b.MouseButton1Click:Connect(function() showTab(name) end)
    end

    -- Вкладка Debug
    local dbg = pages["Debug"]
    local s1 = section(dbg, "Debug")
    toggleRow(s1, "Anonymous Mode", "Прячет твой ник над персонажем (локально).")
    toggleRow(s1, "Farm Multiple Fields")
    toggleRow(s1, "Mobile Toggle Button")
    toggleRow(s1, "Show Atlas Console")
    toggleRow(s1, "Auto Rejoin", "Перезаходит в игру после кика или отключения.")

    local s2 = section(dbg, "Anti Lag")
    for _, k in ipairs({
        "Hide Tokens", "Hide Particles", "Hide Precise Targets", "Hide Duped Tokens",
        "Hide Marks", "Hide Bees", "Hide Flowers", "Destroy Balloons", "Destroy Textures",
        "Destroy Decorations", "Disable 3D Rendering", "Hide Other Players", "Hide BSS UI",
        "Anti Lag",
    }) do
        toggleRow(s2, k)
    end

    local s3 = section(dbg, "Detected Features")
    new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1,
        Text = "Use this at your own risk", TextColor3 = WHITE,
        Font = Enum.Font.Gotham, TextSize = 15, TextXAlignment = LEFT,
        LayoutOrder = nextOrder(),
    }, s3)
    toggleRow(s3, "Anti Kill Blocks",
        "Когда рядом красный или опасный блок, отключает касания персонажа, чтобы блок не убивал.")
    toggleRow(s3, "Run without autofarm")
    toggleRow(s3, "Fast Shower Tween")
    toggleRow(s3, "Fast Coconut Tween")
    toggleRow(s3, "Fast Tween To Rares")
    dropdown(s3, "Rares List", RaresItems)

    -- Вкладка Farming: Tween Fly
    local function actionButton(parent, text, cb)
        local b = new("TextButton", {
            Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = HEAD, BorderSizePixel = 0,
            Text = text, TextColor3 = WHITE, Font = Enum.Font.GothamBold, TextSize = 14,
            AutoButtonColor = false, LayoutOrder = nextOrder(),
        }, parent)
        corner(b, 6)
        b.MouseButton1Click:Connect(cb)
    end
    local s4 = section(pages["Farming"], "Tween Fly")
    local srow = new("Frame", {
        Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, LayoutOrder = nextOrder(),
    }, s4)
    new("TextLabel", {
        Size = UDim2.new(1, -90, 1, 0), BackgroundTransparency = 1, Text = "Tween Speed",
        TextColor3 = WHITE, Font = Enum.Font.Gotham, TextSize = 15, TextXAlignment = LEFT,
    }, srow)
    local sbox = new("TextBox", {
        Size = UDim2.fromOffset(80, 26), Position = UDim2.new(1, -80, 0, 2),
        BackgroundColor3 = BOX, Text = tostring(TweenSpeed), TextColor3 = WHITE,
        Font = Enum.Font.GothamBold, TextSize = 14, ClearTextOnFocus = false,
    }, srow)
    corner(sbox, 5)
    sbox.FocusLost:Connect(function()
        local v = tonumber(sbox.Text)
        if v then TweenSpeed = math.clamp(v, 10, 2000) end
        sbox.Text = tostring(TweenSpeed)
        log("Tween Speed: " .. TweenSpeed)
    end)
    actionButton(s4, "Стоп полёта", function()
        flightId += 1
        stopNoclip()
        log("Tween: полёт остановлен")
    end)
    local zones = workspace:FindFirstChild("FlowerZones")
    local fieldNames = {}
    if zones then
        for _, z in ipairs(zones:GetChildren()) do
            if z:IsA("BasePart") then table.insert(fieldNames, z.Name) end
        end
        table.sort(fieldNames)
    else
        log("Tween: FlowerZones не найден, список полей пуст")
    end
    for _, name in ipairs(fieldNames) do
        actionButton(s4, name, function() flyToField(name) end)
    end

    showTab("Debug")

    -- Консоль лога
    con = new("Frame", {
        Name = "Console", Size = UDim2.fromOffset(320, 180),
        Position = UDim2.new(0, 16, 1, -200), BackgroundColor3 = Color3.fromRGB(18, 18, 22),
        BorderSizePixel = 0, Active = true, Visible = false, ClipsDescendants = true,
    }, gui)
    corner(con, 8)
    local ch = new("Frame", {
        Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = BLUE, BorderSizePixel = 0,
    }, con)
    new("TextLabel", {
        Size = UDim2.new(1, -10, 1, 0), Position = UDim2.fromOffset(10, 0),
        BackgroundTransparency = 1, Text = "Atlas Console", TextColor3 = WHITE,
        Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = LEFT,
    }, ch)
    makeDraggable(ch, con)
    conList = new("ScrollingFrame", {
        Size = UDim2.new(1, 0, 1, -28), Position = UDim2.fromOffset(0, 28),
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4,
        AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
    }, con)
    new("UIPadding", {
        PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 4),
    }, conList)
    vlist(conList, 2)

    local conLines = {}
    addLine = function(text)
        local l = new("TextLabel", {
            Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1, Text = text, TextColor3 = Color3.fromRGB(200, 200, 210),
            Font = Enum.Font.Code, TextSize = 13, TextXAlignment = LEFT, TextWrapped = true,
            LayoutOrder = nextOrder(),
        }, conList)
        table.insert(conLines, l)
        if #conLines > 80 then
            local old = table.remove(conLines, 1)
            old:Destroy()
        end
        task.defer(function()
            if conList and conList.Parent then conList.CanvasPosition = Vector2.new(0, 1e6) end
        end)
    end
    for _, line in ipairs(logBuf) do addLine(line) end
    logBuf = {}

    -- Плавающая кнопка: скрывает / показывает окно скрипта
    fab = new("TextButton", {
        Name = "ToggleButton", Size = UDim2.fromOffset(46, 46),
        Position = UDim2.new(1, -70, 0.5, -23), BackgroundColor3 = BLUE,
        Text = "A", TextColor3 = WHITE, Font = Enum.Font.GothamBold, TextSize = 20,
        AutoButtonColor = false, Visible = false,
    }, gui)
    corner(fab, 23)
    makeDraggable(fab, fab, function() main.Visible = not main.Visible end)

    -- Авто-перезаход после кика
    pcall(function()
        local overlay = game:GetService("CoreGui").RobloxPromptGui.promptOverlay
        table.insert(conns, overlay.ChildAdded:Connect(function(child)
            if child.Name == "ErrorPrompt" and Cfg["Auto Rejoin"] then
                log("Auto Rejoin: перезаход через 3 секунды")
                task.wait(3)
                pcall(function() TeleportService:Teleport(game.PlaceId, LP) end)
            end
        end))
    end)

    log("Blinvchuk Atlas 1.0 запущен (" .. tostring(identifyexecutor()) .. ")")

    -- Основной цикл
    task.spawn(function()
        local n = 0
        while running and task.wait(0.1) do
            n += 1
            pcall(passKill)
            if n % 5 == 0 then pcall(passFolders) end
            if n % 10 == 0 then pcall(passPlayers) end
            if n % 30 == 0 and not busy then
                busy = true
                task.spawn(function()
                    pcall(passNames)
                    busy = false
                end)
            end
        end
    end)

    -- Очистка: возвращает всё как было
    getgenv().AtlasCleanup = function()
        running = false
        for key in pairs(hiddenSets) do pcall(restoreKey, key) end
        pcall(applyBssUi, false)
        pcall(Handlers["Anti Lag"], false)
        pcall(function() RunService:Set3dRenderingEnabled(true) end)
        pcall(applyAnon, false)
        flightId += 1
        pcall(stopNoclip)
        pcall(setCharTouch, true)
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        if gui then gui:Destroy() end
        getgenv().AtlasLoaded = nil
        getgenv().AtlasCleanup = nil
    end
end)

if not ok then
    warn("[Atlas] Ошибка: " .. tostring(err))
    getgenv().AtlasLoaded = nil
end
