-- BSS SWAPPER | MOBILE EDITION
-- Delta Executor compatible GUI + safe trade-window monitor
-- Does NOT intercept remotes or modify trade contents.

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")

local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")

local CONFIG = {
    ENABLED = false,
    SWAP_DELAY = 0.2,
    TARGET_ITEM_ID = "",
    SWAP_TYPE = "sticker",
    ANTI_DUPLICATE = true,
}

local old = PlayerGui:FindFirstChild("BSS_Swapper")
if old then old:Destroy() end

local Gui = Instance.new("ScreenGui")
Gui.Name = "BSS_Swapper"
Gui.ResetOnSpawn = false
Gui.Parent = PlayerGui

local Main = Instance.new("Frame")
Main.Size = UDim2.fromOffset(260, 310)
Main.Position = UDim2.new(0.5, -130, 0.5, -155)
Main.BackgroundColor3 = Color3.fromRGB(24, 25, 32)
Main.BorderSizePixel = 0
Main.Active = true
Main.Parent = Gui

local Corner = Instance.new("UICorner")
Corner.CornerRadius = UDim.new(0, 12)
Corner.Parent = Main

local function create(class, props, parent)
    local obj = Instance.new(class)
    for k, v in pairs(props) do
        obj[k] = v
    end
    obj.Parent = parent
    return obj
end

create("TextLabel", {
    Size = UDim2.new(1, 0, 0, 40),
    BackgroundTransparency = 1,
    Text = "BSS SWAPPER",
    TextColor3 = Color3.new(1, 1, 1),
    TextSize = 19,
    Font = Enum.Font.GothamBold
}, Main)

local Status = create("TextLabel", {
    Position = UDim2.fromOffset(10, 45),
    Size = UDim2.new(1, -20, 0, 25),
    BackgroundTransparency = 1,
    Text = "STATUS: DISABLED",
    TextColor3 = Color3.fromRGB(255, 90, 90),
    TextSize = 13,
    Font = Enum.Font.GothamBold
}, Main)

local Enable = create("TextButton", {
    Position = UDim2.fromOffset(10, 78),
    Size = UDim2.new(1, -20, 0, 35),
    BackgroundColor3 = Color3.fromRGB(50, 150, 90),
    Text = "ENABLE",
    TextColor3 = Color3.new(1, 1, 1),
    TextSize = 14,
    Font = Enum.Font.GothamBold
}, Main)

local ItemInput = create("TextBox", {
    Position = UDim2.fromOffset(10, 125),
    Size = UDim2.new(1, -20, 0, 35),
    BackgroundColor3 = Color3.fromRGB(40, 42, 52),
    PlaceholderText = "Enter Item ID",
    Text = "",
    TextColor3 = Color3.new(1, 1, 1),
    PlaceholderColor3 = Color3.fromRGB(160, 160, 160),
    TextSize = 13,
    Font = Enum.Font.Gotham
}, Main)

local TypeButton = create("TextButton", {
    Position = UDim2.fromOffset(10, 170),
    Size = UDim2.new(1, -20, 0, 35),
    BackgroundColor3 = Color3.fromRGB(55, 60, 85),
    Text = "TYPE: STICKER",
    TextColor3 = Color3.new(1, 1, 1),
    TextSize = 13
}, Main)

local DelayInput = create("TextBox", {
    Position = UDim2.fromOffset(10, 215),
    Size = UDim2.new(1, -20, 0, 30),
    BackgroundColor3 = Color3.fromRGB(40, 42, 52),
    PlaceholderText = "SWAP_DELAY (0.2 - 0.5)",
    Text = "0.2",
    TextColor3 = Color3.new(1, 1, 1),
    TextSize = 12
}, Main)

local TradeStatus = create("TextLabel", {
    Position = UDim2.fromOffset(10, 255),
    Size = UDim2.new(1, -20, 0, 35),
    BackgroundTransparency = 1,
    Text = "TRADE: NOT DETECTED",
    TextColor3 = Color3.fromRGB(180, 180, 180),
    TextSize = 11
}, Main)

Enable.MouseButton1Click:Connect(function()
    CONFIG.ENABLED = not CONFIG.ENABLED
    if CONFIG.ENABLED then
        Enable.Text = "DISABLE"
        Status.Text = "STATUS: ENABLED"
        Status.TextColor3 = Color3.fromRGB(80, 230, 120)
    else
        Enable.Text = "ENABLE"
        Status.Text = "STATUS: DISABLED"
        Status.TextColor3 = Color3.fromRGB(255, 90, 90)
    end
end)

TypeButton.MouseButton1Click:Connect(function()
    CONFIG.SWAP_TYPE = CONFIG.SWAP_TYPE == "sticker" and "beesquare" or "sticker"
    TypeButton.Text = "TYPE: " .. string.upper(CONFIG.SWAP_TYPE)
end)

ItemInput.FocusLost:Connect(function()
    CONFIG.TARGET_ITEM_ID = ItemInput.Text
end)

DelayInput.FocusLost:Connect(function()
    local value = tonumber(DelayInput.Text)
    if value then
        CONFIG.SWAP_DELAY = math.clamp(value, 0.2, 0.5)
    end
    DelayInput.Text = tostring(CONFIG.SWAP_DELAY)
end)

-- Dragging: touch and mouse
local dragging = false
local dragInput
local dragStart
local startPosition

Main.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch
    or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = true
        dragStart = input.Position
        startPosition = Main.Position
        dragInput = input
    end
end)

Main.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch
    or input.UserInputType == Enum.UserInputType.MouseMovement then
        dragInput = input
    end
end)

UIS.InputChanged:Connect(function(input)
    if dragging and input == dragInput then
        local delta = input.Position - dragStart
        Main.Position = UDim2.new(
            startPosition.X.Scale, startPosition.X.Offset + delta.X,
            startPosition.Y.Scale, startPosition.Y.Offset + delta.Y
        )
    end
end)

UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch
    or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = false
    end
end)

-- Basic visible trade-window name monitor only.
local function findTradeWindow()
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("GuiObject") and obj.Visible then
            local name = string.lower(obj.Name)
            if name:find("trade") then
                return obj
            end
        end
    end
    return nil
end

task.spawn(function()
    local lastState = false
    while Gui.Parent do
        local detected = findTradeWindow() ~= nil
        if detected ~= lastState then
            lastState = detected
            if detected then
                TradeStatus.Text = "TRADE: WINDOW DETECTED"
                print("[BSS] Trade window detected")
            else
                TradeStatus.Text = "TRADE: NOT DETECTED"
                print("[BSS] Trade window closed")
            end
        end
        task.wait(0.1)
    end
end)

print("[BSS SWAPPER] Loaded successfully")
