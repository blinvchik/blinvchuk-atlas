from pathlib import Path

code = r'''-- Trade Swapper Assistant (mobile-friendly UI)
-- Safe Roblox Studio LocalScript starter.
--
-- This file builds the mobile panel and exposes an adapter API.
-- It does NOT bypass trade confirmation, call hidden remotes, or alter another
-- player's offer. Connect the adapter only to documented/authorized game
-- UI actions. After any offer change, the other player must be able to review
-- the new offer and accept it again.
--
-- Place in StarterPlayerScripts as a LocalScript in your own Roblox experience.
-- In Bee Swarm Simulator, ordinary LocalScripts cannot be injected into the
-- game's client or access its private server-side trade implementation.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local SWAP_DELAY = 0.20 -- allowed range: 0.20 .. 0.50
local SWAP_TYPE = "sticker" -- "sticker" or "beequip"
local enabled = false
local expanded = true
local selectedItem = nil
local inventoryItems = {}

local function clampDelay(value)
    return math.clamp(tonumber(value) or 0.20, 0.20, 0.50)
end

-- Adapter contract:
-- Replace these functions only with documented, authorized game APIs.
-- getInventory() -> array of { id = string, name = string, icon = string, kind = "sticker"|"beequip" }
-- getTradeState() -> { windowOpen = bool, bothAccepted = bool, secondsRemaining = number }
-- replaceOwnOffer(oldItem, newItem) -> boolean
-- The adapter must use normal game actions and must never suppress/rewrite
-- the other player's confirmation.
local Adapter = {}

function Adapter.getInventory()
    return {}
end

function Adapter.getTradeState()
    return {
        windowOpen = false,
        bothAccepted = false,
        secondsRemaining = math.huge,
    }
end

function Adapter.replaceOwnOffer(_oldItem, _newItem)
    warn("[Trade Swapper] No authorized trade adapter is connected.")
    return false
end

local gui = Instance.new("ScreenGui")
gui.Name = "TradeSwapperAssistant"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = playerGui

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.fromOffset(310, 340)
panel.Position = UDim2.new(0.5, -155, 0.55, -170)
panel.BackgroundColor3 = Color3.fromRGB(30, 42, 64)
panel.BorderSizePixel = 0
panel.Parent = gui

local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 12)
panelCorner.Parent = panel

local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 48)
header.BackgroundColor3 = Color3.fromRGB(22, 32, 51)
header.BorderSizePixel = 0
header.Parent = panel

local headerCorner = Instance.new("UICorner")
headerCorner.CornerRadius = UDim.new(0, 12)
headerCorner.Parent = header

local collapse = Instance.new("TextButton")
collapse.Size = UDim2.fromOffset(42, 42)
collapse.Position = UDim2.fromOffset(3, 3)
collapse.Text = "🔽"
collapse.TextSize = 22
collapse.BackgroundTransparency = 1
collapse.Parent = header

local title = Instance.new("TextLabel")
title.Position = UDim2.fromOffset(48, 0)
title.Size = UDim2.new(1, -105, 1, 0)
title.BackgroundTransparency = 1
title.Text = "TRADE SWAPPER"
title.TextColor3 = Color3.new(1, 1, 1)
title.Font = Enum.Font.GothamBold
title.TextSize = 16
title.Parent = header

local status = Instance.new("TextLabel")
status.AnchorPoint = Vector2.new(1, 0.5)
status.Position = UDim2.new(1, -10, 0.5, 0)
status.Size = UDim2.fromOffset(48, 28)
status.BackgroundColor3 = Color3.fromRGB(40, 145, 80)
status.Text = "OFF"
status.TextColor3 = Color3.new(1, 1, 1)
status.Font = Enum.Font.GothamBold
status.TextSize = 13
status.Parent = header
Instance.new("UICorner", status).CornerRadius = UDim.new(0, 7)

local content = Instance.new("Frame")
content.Position = UDim2.fromOffset(10, 58)
content.Size = UDim2.new(1, -20, 1, -68)
content.BackgroundTransparency = 1
content.Parent = panel

local kindButton = Instance.new("TextButton")
kindButton.Size = UDim2.new(1, 0, 0, 36)
kindButton.BackgroundColor3 = Color3.fromRGB(54, 91, 145)
kindButton.Text = "TYPE: STICKERS  ▾"
kindButton.TextColor3 = Color3.new(1, 1, 1)
kindButton.Font = Enum.Font.GothamBold
kindButton.TextSize = 14
kindButton.Parent = content
Instance.new("UICorner", kindButton).CornerRadius = UDim.new(0, 8)

local chosenLabel = Instance.new("TextLabel")
chosenLabel.Position = UDim2.fromOffset(0, 43)
chosenLabel.Size = UDim2.new(1, 0, 0, 25)
chosenLabel.BackgroundTransparency = 1
chosenLabel.Text = "Selected: none"
chosenLabel.TextColor3 = Color3.fromRGB(230, 235, 245)
chosenLabel.Font = Enum.Font.Gotham
chosenLabel.TextSize = 13
chosenLabel.TextXAlignment = Enum.TextXAlignment.Left
chosenLabel.Parent = content

local grid = Instance.new("ScrollingFrame")
grid.Position = UDim2.fromOffset(0, 72)
grid.Size = UDim2.new(1, 0, 0, 145)
grid.BackgroundColor3 = Color3.fromRGB(37, 75, 125)
grid.BorderSizePixel = 0
grid.ScrollBarThickness = 5
grid.CanvasSize = UDim2.fromOffset(0, 0)
grid.Parent = content
Instance.new("UICorner", grid).CornerRadius = UDim.new(0, 8)

local gridLayout = Instance.new("UIGridLayout")
gridLayout.CellSize = UDim2.fromOffset(62, 62)
gridLayout.CellPadding = UDim2.fromOffset(7, 7)
gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
gridLayout.Parent = grid

local delayLabel = Instance.new("TextLabel")
delayLabel.Position = UDim2.fromOffset(0, 224)
delayLabel.Size = UDim2.new(1, 0, 0, 22)
delayLabel.BackgroundTransparency = 1
delayLabel.Text = "SWAP_DELAY: 0.20 sec"
delayLabel.TextColor3 = Color3.new(1, 1, 1)
delayLabel.Font = Enum.Font.GothamBold
delayLabel.TextSize = 13
delayLabel.TextXAlignment = Enum.TextXAlignment.Left
delayLabel.Parent = content

local delayDown = Instance.new("TextButton")
delayDown.Position = UDim2.fromOffset(0, 250)
delayDown.Size = UDim2.fromOffset(55, 34)
delayDown.Text = "−"
delayDown.TextSize = 22
delayDown.Parent = content
local delayUp = Instance.new("TextButton")
delayUp.Position = UDim2.fromOffset(63, 250)
delayUp.Size = UDim2.fromOffset(55, 34)
delayUp.Text = "+"
delayUp.TextSize = 22
delayUp.Parent = content

local enableButton = Instance.new("TextButton")
enableButton.Position = UDim2.new(1, -112, 0, 250)
enableButton.Size = UDim2.fromOffset(112, 34)
enableButton.BackgroundColor3 = Color3.fromRGB(40, 145, 80)
enableButton.Text = "ENABLE"
enableButton.TextColor3 = Color3.new(1, 1, 1)
enableButton.Font = Enum.Font.GothamBold
enableButton.TextSize = 13
enableButton.Parent = content
Instance.new("UICorner", enableButton).CornerRadius = UDim.new(0, 8)

local info = Instance.new("TextLabel")
info.Position = UDim2.fromOffset(0, 291)
info.Size = UDim2.new(1, 0, 0, 28)
info.BackgroundTransparency = 1
info.Text = "Waiting for an authorized trade adapter."
info.TextColor3 = Color3.fromRGB(200, 210, 225)
info.Font = Enum.Font.Gotham
info.TextSize = 10
info.TextWrapped = true
info.Parent = content

local function refreshInventory()
    for _, child in ipairs(grid:GetChildren()) do
        if child:IsA("ImageButton") or child:IsA("TextButton") then
            child:Destroy()
        end
    end

    inventoryItems = Adapter.getInventory() or {}
    local shown = 0

    for _, item in ipairs(inventoryItems) do
        if item.kind == SWAP_TYPE then
            shown += 1
            local tile = Instance.new("ImageButton")
            tile.Name = "Item_" .. tostring(item.id)
            tile.BackgroundColor3 = Color3.fromRGB(225, 230, 238)
            tile.Image = item.icon or ""
            tile.ScaleType = Enum.ScaleType.Fit
            tile.LayoutOrder = shown
            tile.Parent = grid
            Instance.new("UICorner", tile).CornerRadius = UDim.new(0, 8)

            if not item.icon or item.icon == "" then
                tile.Image = ""
                local fallback = Instance.new("TextLabel")
                fallback.Size = UDim2.fromScale(1, 1)
                fallback.BackgroundTransparency = 1
                fallback.Text = item.name or "Item"
                fallback.TextWrapped = true
                fallback.TextScaled = true
                fallback.TextColor3 = Color3.fromRGB(25, 35, 50)
                fallback.Parent = tile
            end

            tile.Activated:Connect(function()
                selectedItem = item
                chosenLabel.Text = "Selected: " .. (item.name or tostring(item.id))
                info.Text = "Selection saved for this session."
            end)
        end
    end

    task.defer(function()
        grid.CanvasSize = UDim2.fromOffset(0, gridLayout.AbsoluteContentSize.Y + 8)
    end)

    if shown == 0 then
        info.Text = "No items supplied by the authorized adapter."
    end
end

kindButton.Activated:Connect(function()
    SWAP_TYPE = (SWAP_TYPE == "sticker") and "beequip" or "sticker"
    kindButton.Text = (SWAP_TYPE == "sticker") and "TYPE: STICKERS  ▾" or "TYPE: BEEQUIPS  ▾"
    selectedItem = nil
    chosenLabel.Text = "Selected: none"
    refreshInventory()
end)

delayDown.Activated:Connect(function()
    SWAP_DELAY = clampDelay(math.floor((SWAP_DELAY - 0.05) * 100 + 0.5) / 100)
    delayLabel.Text = string.format("SWAP_DELAY: %.2f sec", SWAP_DELAY)
end)

delayUp.Activated:Connect(function()
    SWAP_DELAY = clampDelay(math.floor((SWAP_DELAY + 0.05) * 100 + 0.5) / 100)
    delayLabel.Text = string.format("SWAP_DELAY: %.2f sec", SWAP_DELAY)
end)

enableButton.Activated:Connect(function()
    enabled = not enabled
    status.Text = enabled and "ON" or "OFF"
    status.BackgroundColor3 = enabled and Color3.fromRGB(40, 145, 80) or Color3.fromRGB(125, 65, 65)
    enableButton.Text = enabled and "DISABLE" or "ENABLE"
end)

collapse.Activated:Connect(function()
    expanded = not expanded
    content.Visible = expanded
    collapse.Text = expanded and "🔽" or "🔼"
    panel.Size = expanded and UDim2.fromOffset(310, 340) or UDim2.fromOffset(310, 48)
end)

-- Touch-friendly drag handle: drag the header to reposition the panel.
do
    local dragging = false
    local dragStart, startPosition

    header.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = input.Position
            startPosition = panel.Position
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseMovement) then
            local delta = input.Position - dragStart
            panel.Position = UDim2.new(
                startPosition.X.Scale, startPosition.X.Offset + delta.X,
                startPosition.Y.Scale, startPosition.Y.Offset + delta.Y
            )
        end
    end)

    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
        end
    end)
end

-- Safety-first watcher: this starter deliberately does not swap on its own.
-- A real adapter must be supplied by the experience owner using documented APIs.
task.spawn(function()
    while gui.Parent do
        if enabled and selectedItem then
            local trade = Adapter.getTradeState()
            if trade.windowOpen and trade.bothAccepted
                and trade.secondsRemaining <= SWAP_DELAY then
                info.Text = "Offer change needs normal review and fresh acceptance."
                -- No automatic post-accept swap or confirmation bypass here.
            end
        end
        task.wait(0.05)
    end
end)

refreshInventory()
print("[Trade Swapper Assistant] UI loaded. Connect an authorized adapter to use game inventory/trade actions.")
'''
path = Path("/mnt/data/TradeSwapperAssistant.lua")
path.write_text(code, encoding="utf-8")
print(path)
