-- BEEQUIP-ONLY inventory name scanner / selector UI
-- Arceus X loadstring entrypoint. This version only identifies Beequip names
-- exposed as GUI text; it does not guess inventory contents or press trade buttons.

local Players = game:GetService("Players")
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local BEEQUIPS = {
    "Thimble", "Sweatband", "Bandage", "Thumbtack", "Camo Bandana",
    "Bottle Cap", "Kazoo", "Smiley Sticker", "Whistle", "Charm Bracelet",
    "Paperclip", "Beret", "Bang Snap", "Bead Lizard", "Pink Shades",
    "Lei", "Demon Talisman", "Camphor Lip Balm", "Autumn Sunhat",
    "Rose Headband", "Pink Eraser", "Candy Ring", "Elf Cap",
    "Single Mitten", "Warm Scarf", "Peppermint Antennas", "Beesmas Top",
    "Pinecone", "Icicles", "Beesmas Tree Hat", "Bubble Light",
    "Snow Tiara", "Snowglobe", "Reindeer Antlers", "Toy Horn",
    "Paper Angel", "Toy Drum", "Lump Of Coal", "Poinsettia",
    "Electric Candle", "Festive Wreath"
}

local old = playerGui:FindFirstChild("BeequipOnlyPanel")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "BeequipOnlyPanel"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999999
gui.Parent = playerGui

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(320, 390)
frame.Position = UDim2.new(0.5, -160, 0.5, -195)
frame.BackgroundColor3 = Color3.fromRGB(25, 35, 52)
frame.BorderSizePixel = 0
frame.Parent = gui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 10)

local head = Instance.new("TextButton")
head.Size = UDim2.new(1, 0, 0, 42)
head.BackgroundColor3 = Color3.fromRGB(42, 63, 91)
head.Text = "🔽  BEEQUIP SWAPPER"
head.TextColor3 = Color3.new(1,1,1)
head.Font = Enum.Font.GothamBold
head.TextSize = 15
head.Parent = frame

local status = Instance.new("TextLabel")
status.Position = UDim2.fromOffset(8, 48)
status.Size = UDim2.new(1, -16, 0, 36)
status.BackgroundTransparency = 1
status.Text = "Open trade > Beequips. Press SCAN."
status.TextColor3 = Color3.fromRGB(225,230,240)
status.TextWrapped = true
status.Font = Enum.Font.Gotham
status.TextSize = 11
status.Parent = frame

local scanButton = Instance.new("TextButton")
scanButton.Position = UDim2.fromOffset(8, 88)
scanButton.Size = UDim2.new(1, -16, 0, 32)
scanButton.Text = "SCAN MY VISIBLE BEEQUIPS"
scanButton.BackgroundColor3 = Color3.fromRGB(55, 125, 85)
scanButton.TextColor3 = Color3.new(1,1,1)
scanButton.Font = Enum.Font.GothamBold
scanButton.TextSize = 12
scanButton.Parent = frame
Instance.new("UICorner", scanButton).CornerRadius = UDim.new(0, 7)

local list = Instance.new("ScrollingFrame")
list.Position = UDim2.fromOffset(8, 128)
list.Size = UDim2.new(1, -16, 1, -136)
list.BackgroundColor3 = Color3.fromRGB(35, 48, 68)
list.BorderSizePixel = 0
list.ScrollBarThickness = 5
list.Parent = frame
Instance.new("UICorner", list).CornerRadius = UDim.new(0, 7)

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 3)
layout.Parent = list

local collapsed = false
head.Activated:Connect(function()
    collapsed = not collapsed
    status.Visible = not collapsed
    scanButton.Visible = not collapsed
    list.Visible = not collapsed
    frame.Size = collapsed and UDim2.fromOffset(320, 42) or UDim2.fromOffset(320, 390)
    head.Text = (collapsed and "🔼" or "🔽") .. "  BEEQUIP SWAPPER"
end)

local function clearRows()
    for _, child in ipairs(list:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
end

local function scan()
    clearRows()
    local visibleNames = {}
    local lowerMap = {}
    for _, name in ipairs(BEEQUIPS) do lowerMap[string.lower(name)] = name end

    for _, obj in ipairs(playerGui:GetDescendants()) do
        if obj:IsA("TextLabel") or obj:IsA("TextButton") then
            if obj.Visible then
                local text = string.lower((obj.Text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
                local exact = lowerMap[text]
                if exact then visibleNames[exact] = true end
            end
        end
    end

    local count = 0
    for _, name in ipairs(BEEQUIPS) do
        if visibleNames[name] then
            count += 1
            local row = Instance.new("TextButton")
            row.Size = UDim2.new(1, -8, 0, 34)
            row.BackgroundColor3 = Color3.fromRGB(54, 72, 98)
            row.Text = name
            row.TextColor3 = Color3.new(1,1,1)
            row.Font = Enum.Font.Gotham
            row.TextSize = 13
            row.Parent = list
            row.Activated:Connect(function()
                status.Text = "Detected in visible GUI: " .. name ..
                    ". This is a name match, not a verified inventory record."
            end)
        end
    end

    if count == 0 then
        local row = Instance.new("TextLabel")
        row.Size = UDim2.new(1, -8, 0, 52)
        row.BackgroundTransparency = 1
        row.Text = "No exact Beequip names exposed as visible text. The game may render item names only in tooltips or internal data."
        row.TextWrapped = true
        row.TextColor3 = Color3.new(1,1,1)
        row.Font = Enum.Font.Gotham
        row.TextSize = 11
        row.Parent = list
    end

    status.Text = "Exact Beequip name matches found: " .. count
    task.defer(function()
        list.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y + 8)
    end)
end

scanButton.Activated:Connect(scan)
print("[Beequip Swapper] Beequip-only name scanner loaded.")
