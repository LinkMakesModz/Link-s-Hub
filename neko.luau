local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
local kickEvent = ReplicatedStorage:WaitForChild("KickPlayer")

local WinPOS = Vector3.new(9404, 11367, -18879)

local function Win()
    local character = LocalPlayer.Character
    local hrp = character and character:FindFirstChild("HumanoidRootPart")
    if not hrp then
        return
    end

    character:PivotTo(CFrame.new(WinPOS))
end

Win()
print("Leave this game now you won yay...")
