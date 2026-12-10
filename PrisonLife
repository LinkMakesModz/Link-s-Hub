
local repo = "https://raw.githubusercontent.com/NoctaliaLua/MatchaLib/main/"

local Library = loadstring(game:HttpGet(repo .. "Library.lua"))()

local Players = cloneref(game:GetService("Players"))
local ReplicatedStorage = cloneref(game:GetService("ReplicatedStorage"))

local localPlayer = Players.LocalPlayer
local InteractWithItem = ReplicatedStorage.Remotes.InteractWithItem

local CriminalGunsPOS = Vector3.new(-935, 97, 2035)
local PickupPosition = Vector3.new(816, 100, 2234)
local CrimBase = Vector3.new(-975, 108, 2055)
local PrisonPosition = Vector3.new(918, 100, 2370)

local Remington870Giver =
    workspace:QueryDescendants('[$ToolName = "Remington 870"]')[1]:GetChildren()[1]

local MP5Giver =
    workspace:QueryDescendants('[$ToolName = "MP5"]')[1]:GetChildren()[1]

local CarSpawnerPOS = Vector3.new(-909, 95, 2163)

local Window = Library:CreateWindow({
    Title = "Prison Life",
    Subtitle = "Weapon Manager",
    Size = UDim2.fromOffset(500, 400),
    Center = true,
    AutoShow = true
})

Library:SetSnow(false)
Library.ToggleKeybind = Enum.KeyCode.RightShift

local MainTab = Window:AddTab("Main")
local Weapons = MainTab:AddLeftGroupbox("Weapons")
local Teleports = MainTab:AddRightGroupbox("Teleports")

local function GetCharacter()
    return localPlayer.Character or localPlayer.CharacterAdded:Wait()
end

local function GotoCrimGuns()
    local character = GetCharacter()
    character.HumanoidRootPart.CFrame = CFrame.new(CriminalGunsPOS)
end

local function Teleport(position)
    local character = GetCharacter()
    character:PivotTo(CFrame.new(position))
end

local function GetBackpack()
    return localPlayer:FindFirstChildOfClass("Backpack")
end

-- Criminal weapons

local function ReturnToOriginalPosition(callback)
    local character = GetCharacter()
    local originalPivot = character:GetPivot()

    GotoCrimGuns()
    task.wait(0.5)

    callback()

    task.wait(0.2)

    if character.Parent then
        character:PivotTo(originalPivot)
    end
end

local function CriminalAK47()
    InteractWithItem:InvokeServer(
        workspace.Prison_ITEMS.giver["AK-47"]["Meshes/AK47_7"]
    )
end

local function CriminalRemington870()
    InteractWithItem:InvokeServer(
        workspace.Prison_ITEMS.giver:GetChildren()[4]["Meshes/r870_2"]
    )
end

local function GetCriminalAK47()
    ReturnToOriginalPosition(CriminalAK47)
end

local function GetCriminalRemington870()
    ReturnToOriginalPosition(CriminalRemington870)
end

local function GetCriminalWeapons()
    ReturnToOriginalPosition(function()
        CriminalRemington870()
        CriminalAK47()
    end)
end

-- Regular weapons

local function GrabGuns()
    local character = GetCharacter()
    local torso = character:FindFirstChild("Torso")

    if not torso then
        warn("Torso not found. This method requires an R6 character.")
        return
    end

    local backpack = GetBackpack()

    if not backpack then
        warn("Backpack not found.")
        return
    end

    local originalPivot = character:GetPivot()

    character:PivotTo(Remington870Giver:GetPivot() + Vector3.new(0, 3, 0))

    repeat
        firetouchinterest(Remington870Giver, torso, 1)
        firetouchinterest(Remington870Giver, torso, 0)
        task.wait()
        backpack = GetBackpack()
    until backpack and backpack:FindFirstChild("Remington 870")

    repeat
        firetouchinterest(MP5Giver, torso, 1)
        firetouchinterest(MP5Giver, torso, 0)
        task.wait()
        backpack = GetBackpack()
    until backpack and backpack:FindFirstChild("MP5")

    character:PivotTo(originalPivot)
end

Weapons:AddButton("Get MP5", function()
    local character = GetCharacter()
    local torso = character:FindFirstChild("Torso")
    local backpack = GetBackpack()

    if not torso or not backpack then
        return
    end

    character:PivotTo(MP5Giver:GetPivot() + Vector3.new(0, 3, 0))

    repeat
        firetouchinterest(MP5Giver, torso, 1)
        firetouchinterest(MP5Giver, torso, 0)
        task.wait()
        backpack = GetBackpack()
    until backpack and backpack:FindFirstChild("MP5")
end)

Weapons:AddButton("Get Remington 870", function()
    local character = GetCharacter()
    local torso = character:FindFirstChild("Torso")
    local backpack = GetBackpack()

    if not torso or not backpack then
        return
    end

    character:PivotTo(Remington870Giver:GetPivot() + Vector3.new(0, 3, 0))

    repeat
        firetouchinterest(Remington870Giver, torso, 1)
        firetouchinterest(Remington870Giver, torso, 0)
        task.wait()
        backpack = GetBackpack()
    until backpack and backpack:FindFirstChild("Remington 870")
end)

Weapons:AddButton("Get Both Weapons", GrabGuns)

Weapons:AddButton("Get AK-47", GetCriminalAK47)
Weapons:AddButton("Get Criminal Remington 870", GetCriminalRemington870)
Weapons:AddButton("Get Criminal Weapons", GetCriminalWeapons)

-- Teleports

Teleports:AddButton("Go To Criminal Base", function()
    Teleport(CrimBase)
end)

Teleports:AddButton("Go To Weapon Pickup", function()
    Teleport(PickupPosition)
end)

Teleports:AddButton("Go To Prison", function()
    Teleport(PrisonPosition)
end)
