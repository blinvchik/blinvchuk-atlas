local p = game:GetService("Players").LocalPlayer
local gui = p:WaitForChild("PlayerGui")

for _,v in ipairs(gui:GetDescendants()) do
    if v:IsA("ImageButton") or v:IsA("TextButton") then
        if v.Visible then
            local pos = v.AbsolutePosition
            local size = v.AbsoluteSize
            if pos.X > 400 and pos.X < 1200
            and pos.Y > 250 and pos.Y < 650 then
                print(
                    v.Name,
                    v.ClassName,
                    v:GetFullName(),
                    v:IsA("ImageButton") and v.Image or v.Text,
                    pos,
                    size
                )
            end
        end
    end
end
