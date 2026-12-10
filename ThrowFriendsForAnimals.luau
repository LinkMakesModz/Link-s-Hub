
--// SERVICES
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local VirtualInputManager = game:GetService("VirtualInputManager")

--// PLAYER
local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")

local Character = Player.Character or Player.CharacterAdded:Wait()
local rootPart = Character:WaitForChild("HumanoidRootPart")

local Remotes = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes")
local username = Player.Name:upper()

--// MATCHALIB
local repo = "https://raw.githubusercontent.com/NoctaliaLua/MatchaLib/main/"
local Library = loadstring(game:HttpGet(repo .. "Library.lua"))()

local Window = Library:CreateWindow({
    Title = "Throw Friends for Monsters Autofarm",
    Subtitle = "by LinkMakesMods",
    Badge = "v1.4",
    Size = UDim2.fromOffset(550, 450),
    Center = true,
    AutoShow = true,
    Resizable = true,
    UnlockMouseWhileOpen = true
})

--// TABS
local MainTab = Window:AddTab("Main")
local SettingsTab = Window:AddTab("Settings")

--// GROUPBOXES
local FarmGroup = MainTab:AddLeftGroupbox("Autofarm")
local TimingGroup = SettingsTab:AddLeftGroupbox("Workout Settings")
local ThrowGroup = SettingsTab:AddRightGroupbox("Throw Settings")

--// CONFIGURATION
local LaunchPOS = Vector3.new(-24, 3, 10)
local WorkoutPOS = nil
local WorkoutStandSpot = nil

local TARGET_VALUE = 20
local TRIGGER_OFFSET = 0
local MAX_WAIT_TIME = 6

local WORKOUT_WAIT = 16

--// AUTOFARM STATE
local running = false
local farmGeneration = 0

local function IsRunning(token)
    return running and farmGeneration == token
end

local function WaitForRun(seconds, token)
    local endTime = os.clock() + seconds

    while os.clock() < endTime do
        if not IsRunning(token) then
            return false
        end

        task.wait(0.1)
    end

    return IsRunning(token)
end

--// CHARACTER RESPAWN
Player.CharacterAdded:Connect(function(newCharacter)
    Character = newCharacter
    rootPart = newCharacter:WaitForChild("HumanoidRootPart")
end)

--// BASE DETECTION
local function DefineBase()
    for _, object in workspace:GetDescendants() do
        if object:IsA("TextLabel") and object.Text == username then
            local yourPlot = object.Parent.Parent
            local baseParent = yourPlot.Parent

            local trainingSpot = baseParent:FindFirstChild("TrainingSpot")

            if not trainingSpot then
                warn("TrainingSpot not found!")
                return false
            end

            local standSpot = trainingSpot:FindFirstChild("StandSpot")

            if not standSpot or not standSpot:IsA("BasePart") then
                warn("StandSpot not found!")
                return false
            end

            WorkoutStandSpot = standSpot
            WorkoutPOS = standSpot.Position

            print("Found plot:", yourPlot:GetFullName())
            print("WorkoutPOS:", WorkoutPOS)

            return true
        end
    end

    warn("Couldn't find your plot!")
    return false
end

--// WORKOUT
local function Workout(token)
    if not WorkoutStandSpot or not WorkoutStandSpot.Parent then
        warn("Workout StandSpot hasn't been defined!")
        return false
    end

    if not rootPart or not rootPart.Parent then
        return false
    end

    local standSpot = WorkoutStandSpot

    local height = standSpot.Size.Y / 2
    local characterHeight = rootPart.Size.Y / 2

    local targetPosition = standSpot.Position
        + standSpot.CFrame.UpVector * (height + characterHeight + 1)

    rootPart.CFrame = CFrame.new(targetPosition)

    print("Workout started above station")

    return WaitForRun(WORKOUT_WAIT, token)
end

--// SCREEN INPUT
local function tapScreen(x, y)
    VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 1)
    task.wait(0.05)
    VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 1)
end

local function getScreenCenter()
    local camera = workspace.CurrentCamera
    local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)

    return viewport.X * 0.5, viewport.Y * 0.5
end

--// FIND THROW VALUE
local function findValueLabel(bar: Instance): TextLabel?
    for _, desc in ipairs(bar:GetDescendants()) do
        if desc.Name == "Value" and desc:IsA("TextLabel") then
            return desc
        end
    end

    return nil
end

--// WAIT FOR THROW VALUE
local function waitForValueAndTap(token)
    local throwGui = PlayerGui:FindFirstChild("Throw")
    local bar = throwGui and throwGui:FindFirstChild("Bar")

    if not bar then
        warn("Throw Bar not found!")
        return false
    end

    local valueLabel = findValueLabel(bar)
    local tapped = false
    local startTime = os.clock()

    while not tapped and (os.clock() - startTime) < MAX_WAIT_TIME do
        if not IsRunning(token) then
            return false
        end

        if not bar.Visible and (os.clock() - startTime) > 0.5 then
            break
        end

        if not valueLabel or not valueLabel.Parent then
            valueLabel = findValueLabel(bar)
        end

        if valueLabel and valueLabel.Visible then
            local num = tonumber(valueLabel.Text:match("%-?%d+"))

            if num and num >= (TARGET_VALUE + TRIGGER_OFFSET) then
                tapped = true

                local x, y = getScreenCenter()
                tapScreen(x, y)

                break
            end
        end

        RunService.RenderStepped:Wait()
    end

    return tapped
end

--// THROW FINISH
local function ThrowFinish(token)
    waitForValueAndTap(token)

    if not IsRunning(token) then
        return false
    end

    local Event = Remotes:WaitForChild("Throw")

    Event:FireServer(
        "Tap",
        workspace:GetServerTimeNow()
    )

    return true
end

--// THROW
local function Throw(token)
    if not rootPart or not rootPart.Parent then
        return false
    end

    print("Throw started")

    rootPart.CFrame = CFrame.new(LaunchPOS)

    if not WaitForRun(3.1, token) then
        return false
    end

    return ThrowFinish(token)
end

--// AFTER CATCH
local function WaitForAfterCatch(token)
    print("Waiting for AfterCatch...")

    while IsRunning(token) do
        local afterCatch = PlayerGui:FindFirstChild("AfterCatch")
        local panel = afterCatch and afterCatch:FindFirstChild("Panel")
        local anywhere = afterCatch and afterCatch:FindFirstChild("Anywhere", true)

        if afterCatch and panel and panel.Visible
            and anywhere
            and anywhere:IsA("GuiButton")
            and anywhere.Visible then

            print("AfterCatch detected. Clicking Anywhere.")

            local position = anywhere.AbsolutePosition
            local size = anywhere.AbsoluteSize

            local x = position.X + size.X / 2
            local y = position.Y + size.Y / 2

            tapScreen(x, y)

            -- VERIFY PANEL VISIBILITY
            local startTime = os.clock()

            while os.clock() - startTime < 3 do
                if not IsRunning(token) then
                    return false
                end

                local currentPanel = afterCatch:FindFirstChild("Panel")

                if not currentPanel or not currentPanel.Visible then
                    print("AfterCatch visually closed!")
                    return true
                end

                task.wait(0.1)
            end

            warn("AfterCatch panel still visible. Retrying...")
        end

        task.wait(0.1)
    end

    return false
end

--// EQUIP BEST
local function EquipBest()
    local Event = Remotes:WaitForChild("Monster")
    Event:FireServer("EquipBest")

    print("Equipped best")
end

--// AUTOFARM LOOP
local function StartAutofarm(token)
    while IsRunning(token) do

        -- FIND BASE
        if not WorkoutPOS then
            if not DefineBase() then
                if not WaitForRun(2, token) then
                    break
                end

                continue
            end
        end

        -- THROW
        if not Throw(token) then
            if not IsRunning(token) then
                break
            end
        end

        -- WAIT FOR AFTER CATCH AND CLICK
        if not WaitForAfterCatch(token) then
            break
        end

        -- WORKOUT
        if not Workout(token) then
            break
        end

        -- EQUIP BEST
        if not IsRunning(token) then
            break
        end

        EquipBest()
    end

    print("Autofarm stopped")
end

--// MAIN TAB
FarmGroup:AddToggle("AutofarmEnabled", {
    Text = "Enable Autofarm",
    Default = false,

    Callback = function(value)
        running = value
        farmGeneration += 1

        if value then
            local token = farmGeneration

            print("Autofarm enabled")

            task.spawn(function()
                StartAutofarm(token)
            end)
        else
            print("Autofarm disabled")
        end
    end
})

FarmGroup:AddButton("Refresh Plot", function()
    if DefineBase() then
        print("Plot refreshed!")
    end
end)

FarmGroup:AddButton("Unload", function()
    running = false
    farmGeneration += 1
    Library:Unload()
end)

FarmGroup:AddLabel("Configure timings in Settings.")

--// SETTINGS TAB
TimingGroup:AddSlider("WorkoutWait", {
    Text = "Workout Duration",
    Default = 16,
    Min = 1,
    Max = 120,
    Rounding = 0,
    Suffix = " sec",

    Callback = function(value)
        WORKOUT_WAIT = value
        print("Workout duration:", value)
    end
})

ThrowGroup:AddSlider("TargetValue", {
    Text = "Target Value",
    Default = 20,
    Min = 1,
    Max = 100,
    Rounding = 0,

    Callback = function(value)
        TARGET_VALUE = value
        print("Target value:", value)
    end
})

ThrowGroup:AddSlider("TriggerOffset", {
    Text = "Trigger Offset",
    Default = 0,
    Min = -20,
    Max = 20,
    Rounding = 0,

    Callback = function(value)
        TRIGGER_OFFSET = value
        print("Trigger offset:", value)
    end
})

ThrowGroup:AddSlider("MaxWaitTime", {
    Text = "Max Throw Wait",
    Default = 6,
    Min = 1,
    Max = 30,
    Rounding = 0,
    Suffix = " sec",

    Callback = function(value)
        MAX_WAIT_TIME = value
        print("Max throw wait:", value)
    end
})

ThrowGroup:AddLabel("Adjust when the throw bar is tapped.")

--// CLEANUP
Library:OnUnload(function()
    running = false
    farmGeneration += 1

    print("Autofarm unloaded")
end)

--// INITIALIZATION
if DefineBase() then
    print("Base initialized successfully!")
else
    warn("Base not found. Use Refresh Plot.")
end

print("Throw Friends for Monsters Autofarm loaded!")
