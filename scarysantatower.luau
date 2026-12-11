
local repo = "https://raw.githubusercontent.com/NoctaliaLua/MatchaLib/main/"

local Library = loadstring(game:HttpGet(repo .. "Library.lua"))()

local Players = game:GetService("Players")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local Options = Library.Options

-- SETTINGS
local WinPOS = Vector3.new(19, 746, 62)
local CLAIM_DELAY = 5
local TELEPORT_DELAY = 9

local Running = false

-- WINDOW
local Window = Library:CreateWindow({
    Title = "Win Autofarm",
    Subtitle = "Reward Automation",
    Size = UDim2.fromOffset(500, 400),
    Center = true,
    AutoShow = true,
    Resizable = true,
})

local Tabs = {
    Main = Window:AddTab("Main"),
    Settings = Window:AddTab("Settings"),
}

-- GUI REFERENCES
local Menus = PlayerGui.Main:WaitForChild("Menus")
local ClaimReward = Menus:WaitForChild("ClaimReward")
local ClaimButton = ClaimReward:WaitForChild("Claim")

-- VISIBILITY
local function IsActuallyVisible(gui)
    local current = gui

    while current and current ~= PlayerGui do
        if current:IsA("GuiObject") and not current.Visible then
            return false
        end

        current = current.Parent
    end

    return true
end

-- TELEPORT
local function TeleportWin()
    local Character = LocalPlayer.Character
        or LocalPlayer.CharacterAdded:Wait()

    local RootPart = Character:WaitForChild("HumanoidRootPart")
    RootPart.CFrame = CFrame.new(WinPOS)
end

-- CLAIM
local function TapClaim()
    if not IsActuallyVisible(ClaimButton) then
        return
    end

    local Center = ClaimButton.AbsolutePosition
        + (ClaimButton.AbsoluteSize / 2)

    VirtualInputManager:SendMouseButtonEvent(
        Center.X, Center.Y, 0, true, game
    )

    task.wait(0.1)

    VirtualInputManager:SendMouseButtonEvent(
        Center.X, Center.Y, 0, false, game
    )

    print("Claim clicked")
end

-- AUTOFARM
local function Autofarm()
    while Running do
        TeleportWin()
        task.wait(CLAIM_DELAY)

        if not Running then
            break
        end

        TapClaim()
        task.wait(TELEPORT_DELAY)
    end

    print("Autofarm stopped")
end

-- MAIN TAB
local MainGroup = Tabs.Main:AddLeftGroupbox("Autofarm")

MainGroup:AddToggle("Autofarm", {
    Text = "Enable Autofarm",
    Default = false,

    Callback = function(Value)
        Running = Value

        if Running then
            task.spawn(Autofarm)
            print("Autofarm enabled")
        else
            print("Autofarm disabled")
        end
    end,
})

MainGroup:AddButton("Teleport to Win", function()
    TeleportWin()
end)

MainGroup:AddButton("Claim Reward", function()
    TapClaim()
end)

-- SETTINGS TAB
local SettingsGroup = Tabs.Settings:AddLeftGroupbox("Settings")

SettingsGroup:AddLabel("Win Position: 19, 746, 62")
SettingsGroup:AddLabel("Claim Delay: 5 seconds")
SettingsGroup:AddLabel("Teleport Delay: 9 seconds")

SettingsGroup:AddLabel("Menu Keybind"):AddKeyPicker("MenuKeybind", {
    Default = "LeftAlt",
    NoUI = true,
    Text = "Toggle Menu",
})

Library.ToggleKeybind = Options.MenuKeybind

print("Autofarm loaded")
