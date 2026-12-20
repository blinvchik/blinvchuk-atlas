-- Beequip Trade GUI Scanner (Arceus X loadstring compatible)
-- Diagnostic only: scans visible PlayerGui buttons. Does not click or swap items.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local old = playerGui:FindFirstChild("BeequipTradeScanner")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "BeequipTradeScanner"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999999
gui.Parent = playerGui

local panel = Instance.new("Frame")
panel.Size = UDim2.fromOffset(320, 350)
panel.Position = UDim2.new(0.5, -160, 0.5, -175)
panel.BackgroundColor3 = Color3.fromRGB(25, 34, 50)
panel.BorderSizePixel = 0
panel.Parent = gui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)

local head = Instance.new("TextButton")
head.Size = UDim2.new(1, 0, 0, 42)
head.BackgroundColor3 = Color3.fromRGB(42, 62, 90)
head.Text = "🔽  BEEQUIP TRADE SCANNER"
head.TextColor3 = Color3.new(1,1,1)
head.Font = Enum.Font.GothamBold
head.TextSize = 14
head.Parent = panel

local refresh = Instance.new("TextButton")
refresh.Position = UDim2.fromOffset(230, 48)
refresh.Size = UDim2.fromOffset(80, 30)
refresh.Text = "REFRESH"
refresh.Parent = panel

local hint = Instance.new("TextLabel")
hint.Position = UDim2.fromOffset(8, 48)
hint.Size = UDim2.fromOffset(215, 30)
hint.BackgroundTransparency = 1
hint.Text = "Open trade + Beequips tab, then refresh."
hint.TextColor3 = Color3.new(1,1,1)
hint.TextWrapped = true
hint.TextSize = 10
hint.Parent = panel

local list = Instance.new("ScrollingFrame")
list.Position = UDim2.fromOffset(8, 84)
list.Size = UDim2.new(1, -16, 1, -92)
list.BackgroundColor3 = Color3.fromRGB(35, 48, 68)
list.BorderSizePixel = 0
list.ScrollBarThickness = 5
list.Parent = panel

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 4)
layout.Parent = list

local collapsed = false
head.Activated:Connect(function()
    collapsed = not collapsed
    list.Visible = not collapsed
    refresh.Visible = not collapsed
    hint.Visible = not collapsed
    panel.Size = collapsed and UDim2.fromOffset(320, 42) or UDim2.fromOffset(320, 350)
    head.Text = collapsed and "🔼  BEEQUIP TRADE SCANNER" or "🔽  BEEQUIP TRADE SCANNER"
end)

local function scan()
    for _, child in ipairs(list:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end
    local count = 0
    for _, obj in ipairs(playerGui:GetDescendants()) do
        if (obj:IsA("ImageButton") or obj:IsA("TextButton")) and obj.Visible then
            count += 1
            local image = obj:IsA("ImageButton") and obj.Image or ""
            local text = obj:IsA("TextButton") and obj.Text or ""
            local row = Instance.new("Frame")
            row.Size = UDim2.new(1, -8, 0, 58)
            row.BackgroundColor3 = Color3.fromRGB(52, 68, 92)
            row.BorderSizePixel = 0
            row.Parent = list
            local icon = Instance.new("ImageLabel")
            icon.Position = UDim2.fromOffset(4, 4)
            icon.Size = UDim2.fromOffset(48, 48)
            icon.BackgroundColor3 = Color3.fromRGB(220, 225, 235)
            icon.Image = image
            icon.Parent = row
            local label = Instance.new("TextLabel")
            label.Position = UDim2.fromOffset(58, 2)
            label.Size = UDim2.new(1, -62, 1, -4)
            label.BackgroundTransparency = 1
            label.TextXAlignment = Enum.TextXAlignment.Left
            label.TextYAlignment = Enum.TextYAlignment.Center
            label.TextWrapped = true
            label.TextSize = 9
            label.TextColor3 = Color3.new(1,1,1)
            label.Text = string.format("%d. %s <%s>\nText: %s\nImage: %s\n%s",
                count, obj.Name, obj.ClassName, tostring(text), tostring(image), obj:GetFullName())
            label.Parent = row
        end
    end
    hint.Text = "Visible buttons: " .. count .. ". Send a screenshot of this list."
    task.defer(function()
        list.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y + 8)
    end)
end
refresh.Activated:Connect(scan)

local dragging, startPos, startFrame
head.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging, startPos, startFrame = true, input.Position, panel.Position
    end
end)
UIS.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
        local d = input.Position - startPos
        panel.Position = UDim2.new(startFrame.X.Scale, startFrame.X.Offset + d.X, startFrame.Y.Scale, startFrame.Y.Offset + d.Y)
    end
end)
UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
end)

scan()
