from pathlib import Path
code = r'''-- Bee Swarm Simulator: Beequip Trade GUI Inspector
-- Diagnostic only: does not click buttons or modify trades.
-- Run while the trade window and beequip inventory are visible.
-- Share the console output to build a version matched to the actual GUI.

local Players = game:GetService("Players")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local function safe(value)
    return tostring(value):gsub("\n", "\\n")
end

local function describe(inst)
    local fields = {}
    if inst:IsA("GuiObject") then
        table.insert(fields, "Visible=" .. safe(inst.Visible))
        table.insert(fields, "Pos=" .. safe(inst.AbsolutePosition))
        table.insert(fields, "Size=" .. safe(inst.AbsoluteSize))
    end
    if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
        table.insert(fields, "Text=" .. safe(inst.Text))
    end
    if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
        table.insert(fields, "Image=" .. safe(inst.Image))
    end
    return table.concat(fields, " | ")
end

print("========== BSS TRADE GUI INSPECTOR ==========")
for _, root in ipairs(playerGui:GetChildren()) do
    if root:IsA("ScreenGui") then
        print("\n[SCREEN GUI]", root.Name)
        local function walk(node, depth)
            if depth > 7 then return end
            print(string.rep("  ", depth) .. node.Name .. " <" ..
                node.ClassName .. "> " .. describe(node))
            for _, child in ipairs(node:GetChildren()) do
                if child:IsA("GuiObject") then
                    walk(child, depth + 1)
                end
            end
        end
        walk(root, 0)
    end
end
print("========== END INSPECTOR ==========")
'''
p=Path("/mnt/data/BeequipTradeGuiInspector.lua")
p.write_text(code, encoding="utf-8")
print(p)
