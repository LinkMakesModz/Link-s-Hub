local repo = "https://raw.githubusercontent.com/NoctaliaLua/MatchaLib/main/"

local Library = loadstring(game:HttpGet(repo .. "Library.lua"))()
local ThemeManager = loadstring(game:HttpGet(repo .. "addons/ThemeManager.lua"))()
local SaveManager = loadstring(game:HttpGet(repo .. "addons/SaveManager.lua"))()

local Options = Library.Options
local Toggles = Library.Toggles

-- CONSTANTS
local camera = workspace.CurrentCamera
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

-- Variables
local playerSquares = {}
local lockedPlayer = nil

-- RTX STATE
local rtxEnabled = false
local origLighting = {
    Technology = Lighting.Technology,
    Brightness = Lighting.Brightness,
}
local origReflectance = {}

-- CONFIG
local Config = {
    LineColor = Color3.fromRGB(255, 0, 0),
    LineThickness = 2,
    Corner = 12,
    IgnoreTeammates = true,
}

-- AIMBOT CONFIG
local AimConfig = {
    Enabled = false,
    HitPart = "Head",
    Smoothing = 5,
    Distance = 500,
    TeamCheck = true,
    VisibleCheck = false,
    FOV = 90,
    Sticky = true,
    Prediction = 0,
    AutoPrediction = false,
    Debug = false,
    HumanMode = true,
    ShowFOV = true,
}

-- AIM ASSIST CONFIG
local AssistConfig = {
    Enabled = false,
    FOV = 60,
    Pull = 10,
    Distance = 500,
    TeamCheck = true,
}

-- SILENT AIM CONFIG
local SilentAimConfig = {
    Enabled = false,
    HitPart = "Head",
    Distance = 500,
    TeamCheck = true,
    VisibleCheck = true,
    FOV = 90,
}

-- TRIGGERBOT CONFIG
local TriggerConfig = {
    Enabled = false,
    Delay = 1,
    Release = 10,
    TeamCheck = true,
    VisibleCheck = true,
}

-- SMART TRIGGERBOT CONFIG
local SmartTriggerConfig = {
    Enabled = false,
    Delay = 1,
    Release = 10,
    TeamCheck = true,
    AngleThreshold = 5,
    MinFrames = 3,
}

local HIT_PARTS = { "Head", "Torso", "Legs" }
local COLOR_NAMES = { "Red", "Green", "Blue", "Yellow", "Cyan", "Magenta", "White", "Orange", "Purple", "Pink" }
local COLORS = {
    Red = Color3.fromRGB(255, 0, 0),
    Green = Color3.fromRGB(0, 255, 0),
    Blue = Color3.fromRGB(0, 0, 255),
    Yellow = Color3.fromRGB(255, 255, 0),
    Cyan = Color3.fromRGB(0, 255, 255),
    Magenta = Color3.fromRGB(255, 0, 255),
    White = Color3.fromRGB(255, 255, 255),
    Orange = Color3.fromRGB(255, 165, 0),
    Purple = Color3.fromRGB(128, 0, 128),
    Pink = Color3.fromRGB(255, 105, 180),
}

local function resolveOption(value, list)
    if type(value) == "number" then
        return list[value]
    end
    return value
end

-- Functions

local function defineCharacter(player)
    local character = player.Character
    if not character then return end
    local rootPart = character:FindFirstChild("HumanoidRootPart")
    if not rootPart then return end
    return rootPart, character
end

local function GetBounding(player)
    local rootPart, character = defineCharacter(player)
    if not rootPart then return end
    if not character then return end
    local cframe, size = character:GetBoundingBox()
    return cframe, size
end

local function getCorners(cframe, size)
    local half = size / 2
    local corners = {}
    for _, x in {-1, 1} do
        for _, y in {-1, 1} do
            for _, z in {-1, 1} do
                table.insert(corners, cframe.Position + Vector3.new(x * half.X, y * half.Y, z * half.Z))
            end
        end
    end
    return corners
end

local function createSquare()
    local square = Drawing.new("Square")
    square.Color = Config.LineColor
    square.Thickness = Config.LineThickness
    square.Filled = false
    square.Corner = Config.Corner
    square.Visible = false
    return square
end

local function isTeammate(player)
    if not Config.IgnoreTeammates then return false end
    if not player.Team or not LocalPlayer.Team then return false end
    return player.Team == LocalPlayer.Team
end

local function sameTeam(player)
    if not player.Team or not LocalPlayer.Team then return false end
    return player.Team == LocalPlayer.Team
end

local function getTargetPart(character, hitPart)
    local part = nil

    if hitPart == "Head" then
        part = character:FindFirstChild("Head")
    elseif hitPart == "Torso" then
        part = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
    elseif hitPart == "Legs" then
        part = character:FindFirstChild("RightUpperLeg") or character:FindFirstChild("RightLeg")
    end

    return part or character:FindFirstChild("HumanoidRootPart")
end

local function isAlive(character)
    local humanoid = character:FindFirstChild("Humanoid")
    if not humanoid then return true end

    local ok, health = pcall(function()
        return humanoid.Health
    end)

    if ok and type(health) == "number" then
        return health > 0
    end

    return true
end

local function getVelocity(part)
    local ok, velocity = pcall(function()
        return part.AssemblyLinearVelocity
    end)

    if ok and velocity then
        return velocity
    end

    return Vector3.new(0, 0, 0)
end

local function isVisible(part, character)
    local camPos = camera.CFrame.Position
    local ignore = { camera }

    if LocalPlayer.Character then
        table.insert(ignore, LocalPlayer.Character)
    end

    local ray = Ray.new(camPos, part.Position - camPos)
    local hit = workspace:FindPartOnRayWithIgnoreList(ray, ignore)

    if not hit then return true end

    local parent = hit

    while parent do
        if parent == character then
            return true
        end

        parent = parent.Parent
    end

    return false
end

local function isCrosshairClear(targetPlayer, targetDistance)
    local camPos = camera.CFrame.Position
    local dir = camera.CFrame.LookVector

    local ignore = { camera }
    if LocalPlayer.Character then
        table.insert(ignore, LocalPlayer.Character)
    end

    local ray = Ray.new(camPos, dir * targetDistance)
    local hit = workspace:FindPartOnRayWithIgnoreList(ray, ignore)

    if not hit then return true end

    local character = targetPlayer.Character
    if character then
        local parent = hit
        while parent do
            if parent == character then
                return true
            end
            parent = parent.Parent
        end
    end

    return false
end

local function isFiniteVector(v)
    return v.X == v.X and v.Y == v.Y and v.Z == v.Z
        and math.abs(v.X) < 1e6 and math.abs(v.Y) < 1e6 and math.abs(v.Z) < 1e6
end

local function evaluateTarget(player, maxAngle)
    if player == LocalPlayer then return nil, "self" end
    if AimConfig.TeamCheck and sameTeam(player) then return nil, "teammate" end

    local rootPart, character = defineCharacter(player)
    if not rootPart or not character then return nil, "no character" end
    if not isAlive(character) then return nil, "dead" end

    local part = getTargetPart(character, AimConfig.HitPart)
    if not part then return nil, "no hit part" end

    local camPos = camera.CFrame.Position
    local aimPosition = part.Position

    if not isFiniteVector(aimPosition) then return nil, "bad position" end

    if (aimPosition - camPos).Magnitude > AimConfig.Distance then return nil, "too far" end

    local predictionMs = AimConfig.Prediction

    if AimConfig.AutoPrediction then
        local velocity = getVelocity(rootPart)
        if isFiniteVector(velocity) then
            local flat = Vector3.new(velocity.X, 0, velocity.Z)
            local speed = flat.Magnitude
            if speed > 5 then
                local dist = (aimPosition - camPos).Magnitude
                predictionMs = math.clamp((dist / speed) * 1000, 0, 300)
            end
        end
    end

    if predictionMs > 0 then
        local velocity = getVelocity(rootPart)

        if isFiniteVector(velocity) then
            local flat = Vector3.new(velocity.X, 0, velocity.Z)

            if flat.Magnitude > 120 then
                flat = flat.Unit * 120
            end

            aimPosition = aimPosition + flat * (predictionMs / 1000)
        end
    end

    local offset = aimPosition - camPos

    if offset.Magnitude < 0.1 then return nil, "too close" end

    local dot = camera.CFrame.LookVector:Dot(offset.Unit)
    local angle = math.deg(math.acos(math.clamp(dot, -1, 1)))

    if angle > maxAngle then return nil, "outside FOV" end

    if AimConfig.VisibleCheck and not isVisible(part, character) then return nil, "blocked" end

    return {
        Player = player,
        AimPosition = aimPosition,
        Angle = angle,
    }
end

local lastRejects = {}

local function tryEvaluate(player, maxAngle)
    local ok, target, reason = pcall(evaluateTarget, player, maxAngle)

    if not ok then
        return nil, "error"
    end

    return target, reason
end

local function getBestTarget()
    table.clear(lastRejects)

    if AimConfig.Sticky and lockedPlayer and lockedPlayer.Parent then
        local target = tryEvaluate(lockedPlayer, math.min(180, AimConfig.FOV * 1.5))

        if target then
            return target
        end
    end

    lockedPlayer = nil

    local best = nil

    for _, player in Players:GetPlayers() do
        local target, reason = tryEvaluate(player, AimConfig.FOV)

        if target then
            if not best or target.Angle < best.Angle then
                best = target
            end
        elseif reason and reason ~= "self" then
            lastRejects[reason] = (lastRejects[reason] or 0) + 1
        end
    end

    if best then
        lockedPlayer = best.Player
    end

    return best
end

-- AIM ASSIST: find nearest target in assist FOV (no keybind needed)
local function getAssistTarget()
    if not AssistConfig.Enabled then return nil end

    local camPos = camera.CFrame.Position
    local best = nil
    local bestAngle = AssistConfig.FOV

    for _, player in Players:GetPlayers() do
        if player == LocalPlayer then continue end
        if AssistConfig.TeamCheck and sameTeam(player) then continue end

        local rootPart, character = defineCharacter(player)
        if not rootPart or not character then continue end
        if not isAlive(character) then continue end

        local part = getTargetPart(character, AimConfig.HitPart)
        if not part then continue end

        local aimPosition = part.Position
        if not isFiniteVector(aimPosition) then continue end

        local dist = (aimPosition - camPos).Magnitude
        if dist > AssistConfig.Distance then continue end

        local offset = aimPosition - camPos
        if offset.Magnitude < 0.1 then continue end

        local dot = camera.CFrame.LookVector:Dot(offset.Unit)
        local angle = math.deg(math.acos(math.clamp(dot, -1, 1)))

        if angle > bestAngle then continue end

        bestAngle = angle
        best = aimPosition
    end

    return best
end

-- SILENT AIM: find best target for the hook
local function getSilentTarget()
    if not SilentAimConfig.Enabled then return nil end

    local camPos = camera.CFrame.Position
    local best = nil
    local bestAngle = SilentAimConfig.FOV

    for _, player in Players:GetPlayers() do
        if player == LocalPlayer then continue end
        if SilentAimConfig.TeamCheck and sameTeam(player) then continue end

        local rootPart, character = defineCharacter(player)
        if not rootPart or not character then continue end
        if not isAlive(character) then continue end

        local part = getTargetPart(character, SilentAimConfig.HitPart)
        if not part then continue end

        local aimPosition = part.Position
        if not isFiniteVector(aimPosition) then continue end

        local dist = (aimPosition - camPos).Magnitude
        if dist > SilentAimConfig.Distance then continue end

        local offset = aimPosition - camPos
        if offset.Magnitude < 0.1 then continue end

        local dot = camera.CFrame.LookVector:Dot(offset.Unit)
        local angle = math.deg(math.acos(math.clamp(dot, -1, 1)))

        if angle > bestAngle then continue end

        if SilentAimConfig.VisibleCheck and not isVisible(part, character) then continue end

        bestAngle = angle
        best = part
    end

    return best
end

-- SILENT AIM HOOK
local silentHookActive = false
local isFiring = false
local oldIndex = nil

local function installSilentAim()
    if silentHookActive then return end

    oldIndex = hookmetamethod(game, "__index", function(self, key)
        if silentHookActive and isFiring and self == camera and key == "CFrame" and not checkcaller() then
            local target = getSilentTarget()
            if target then
                local realCFrame = oldIndex(self, "CFrame")
                return CFrame.new(realCFrame.Position, target.Position)
            end
        end
        return oldIndex(self, key)
    end)

    silentHookActive = true
end

local function removeSilentAim()
    if not silentHookActive then return end
    silentHookActive = false
    isFiring = false
    if oldIndex then
        hookmetamethod(game, "__index", function(self, key)
            return oldIndex(self, key)
        end)
        oldIndex = nil
    end
end

-- Set isFiring when LMB is pressed
UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        isFiring = true
        task.delay(0.08, function() isFiring = false end)
    end
end)

local getClock = os.clock or tick or function() return 0 end
local lastClock = nil
local lastDebug = 0

-- FOV CIRCLE
local fovCircle = Drawing.new("Circle")
fovCircle.Thickness = 1
fovCircle.Color = Color3.fromRGB(255, 255, 255)
fovCircle.Filled = false
fovCircle.Transparency = 0.7
fovCircle.Visible = false

local function updateFOVCircle()
    if not AimConfig.Enabled or not AimConfig.ShowFOV then
        fovCircle.Visible = false
        return
    end

    local viewport = workspace.CurrentCamera.ViewportSize
    local screenCenter = Vector2.new(viewport.X / 2, viewport.Y / 2)

    local fovRad = math.rad(AimConfig.FOV / 2)
    local camFovRad = math.rad(camera.FieldOfView / 2)
    local pixelRadius = (viewport.Y / 2) * math.tan(fovRad) / math.tan(camFovRad)

    fovCircle.Visible = true
    fovCircle.Position = screenCenter
    fovCircle.Radius = math.clamp(pixelRadius, 10, 2000)
end

local function aimbotLoop()
    local now = getClock()
    local step = lastClock and (now - lastClock) or (1 / 60)
    lastClock = now

    if step <= 0 or step > 0.1 then
        step = 1 / 60
    end

    updateFOVCircle()

    if not AimConfig.Enabled then
        lockedPlayer = nil
        return
    end

    if not Options.AimKey:GetState() then
        lockedPlayer = nil
        return
    end

    local camPos = camera.CFrame.Position
    if not isFiniteVector(camPos) then return end

    local target = getBestTarget()

    if not target then
        if AimConfig.Debug and now - lastDebug > 2 then
            lastDebug = now

            local parts = {}

            for reason, count in pairs(lastRejects) do
                table.insert(parts, count .. " " .. reason)
            end

            local text = #parts > 0 and table.concat(parts, ", ") or "no other players"

            pcall(function()
                Library:Notify("Aimbot", "No target: " .. text, 2)
            end)
        end

        return
    end

    local targetPos = target.AimPosition
    local screenPos, onScreen = camera:WorldToViewportPoint(targetPos)
    if not onScreen then return end

    local current = UserInputService:GetMouseLocation()
    local goal = Vector2.new(screenPos.X, screenPos.Y)

    local alpha
    if AimConfig.HumanMode then
        alpha = 1 - math.exp(-(60 / AimConfig.Smoothing) * step)
    else
        alpha = 1 / AimConfig.Smoothing
    end

    local delta = (goal - current) * alpha

    if AimConfig.HumanMode then
        delta.X += (math.random() * 2 - 1) * 0.8
        delta.Y += (math.random() * 2 - 1) * 0.8
    end

    mousemoverel(delta.X, delta.Y)
end

-- AIM ASSIST LOOP (always active, no keybind)
local function assistLoop()
    if not AssistConfig.Enabled then return end

    local camPos = camera.CFrame.Position
    if not isFiniteVector(camPos) then return end

    local targetPos = getAssistTarget()
    if not targetPos then return end

    local screenPos, onScreen = camera:WorldToViewportPoint(targetPos)
    if not onScreen then return end

    local current = UserInputService:GetMouseLocation()
    local goal = Vector2.new(screenPos.X, screenPos.Y)

    local pull = AssistConfig.Pull / 100
    local delta = (goal - current) * pull

    mousemoverel(delta.X, delta.Y)
end

-- TRIGGERBOT
local lastTriggerTime = 0
local mouseDown = false

local function triggerbotLoop()
    if not TriggerConfig.Enabled then
        if mouseDown then
            mouse1release()
            mouseDown = false
        end
        return
    end

    if not Options.AimKey:GetState() then
        if mouseDown then
            mouse1release()
            mouseDown = false
        end
        return
    end

    local now = getClock()

    if mouseDown then
        if (now - lastTriggerTime) * 1000 >= TriggerConfig.Release then
            mouse1release()
            mouseDown = false
        end
        return
    end

    if (now - lastTriggerTime) * 1000 < TriggerConfig.Delay then return end

    local target = getBestTarget()

    if target then
        local shouldFire = true

        if TriggerConfig.VisibleCheck then
            local character = target.Player.Character
            if character then
                local part = getTargetPart(character, AimConfig.HitPart)
                if part and not isVisible(part, character) then
                    shouldFire = false
                end
            end
        end

        if shouldFire then
            lastTriggerTime = now
            isFiring = true
            mouse1press()
            mouseDown = true
            task.delay(0.05, function() isFiring = false end)
        end
    end
end

-- SMART TRIGGERBOT
local smartLastTriggerTime = 0
local smartMouseDown = false
local smartAimFrames = {}

local function smartTriggerbotLoop()
    if not SmartTriggerConfig.Enabled then
        if smartMouseDown then
            mouse1release()
            smartMouseDown = false
        end
        for player, _ in pairs(smartAimFrames) do
            smartAimFrames[player] = nil
        end
        return
    end

    if not Options.AimKey:GetState() then
        if smartMouseDown then
            mouse1release()
            smartMouseDown = false
        end
        for player, _ in pairs(smartAimFrames) do
            smartAimFrames[player] = nil
        end
        return
    end

    local now = getClock()

    if smartMouseDown then
        if (now - smartLastTriggerTime) * 1000 >= SmartTriggerConfig.Release then
            mouse1release()
            smartMouseDown = false
        end
        return
    end

    if (now - smartLastTriggerTime) * 1000 < SmartTriggerConfig.Delay then return end

    local bestTarget = nil
    local camPos = camera.CFrame.Position

    for _, player in Players:GetPlayers() do
        if player == LocalPlayer then continue end

        if SmartTriggerConfig.TeamCheck and sameTeam(player) then continue end

        local rootPart, character = defineCharacter(player)
        if not rootPart or not character then continue end
        if not isAlive(character) then continue end

        local part = getTargetPart(character, AimConfig.HitPart)
        if not part then continue end

        local aimPosition = part.Position

        if not isFiniteVector(aimPosition) then continue end

        local dist = (aimPosition - camPos).Magnitude
        if dist > AimConfig.Distance then continue end

        local offset = aimPosition - camPos
        if offset.Magnitude < 0.1 then continue end

        local dot = camera.CFrame.LookVector:Dot(offset.Unit)
        local angle = math.deg(math.acos(math.clamp(dot, -1, 1)))

        if angle > SmartTriggerConfig.AngleThreshold then
            smartAimFrames[player] = nil
            continue
        end

        if not isCrosshairClear(player, dist) then
            smartAimFrames[player] = nil
            continue
        end

        smartAimFrames[player] = (smartAimFrames[player] or 0) + 1

        if smartAimFrames[player] >= SmartTriggerConfig.MinFrames then
            if not bestTarget or angle < bestTarget.Angle then
                bestTarget = {
                    Player = player,
                    Angle = angle,
                }
            end
        end
    end

    for player, frames in pairs(smartAimFrames) do
        local rootPart, character = defineCharacter(player)
        if not rootPart or not character then
            smartAimFrames[player] = nil
            continue
        end
        local part = getTargetPart(character, AimConfig.HitPart)
        if not part then
            smartAimFrames[player] = nil
            continue
        end
        local offset = part.Position - camPos
        if offset.Magnitude < 0.1 then
            smartAimFrames[player] = nil
            continue
        end
        local dot = camera.CFrame.LookVector:Dot(offset.Unit)
        local angle = math.deg(math.acos(math.clamp(dot, -1, 1)))
        local dist = offset.Magnitude
        if angle > SmartTriggerConfig.AngleThreshold or not isCrosshairClear(player, dist) then
            smartAimFrames[player] = nil
        end
    end

    if bestTarget then
        smartLastTriggerTime = now
        isFiring = true
        mouse1press()
        smartMouseDown = true
        task.delay(0.05, function() isFiring = false end)
    end
end

local function renderESP()
    if not Toggles.ESPEnabled.Value then return end

    for _, player in Players:GetPlayers() do
        if player == LocalPlayer then continue end
        if isTeammate(player) then
            if playerSquares[player] then
                playerSquares[player].Visible = false
            end
            continue
        end

        local cframe, size = GetBounding(player)

        if not cframe then
            if playerSquares[player] then
                playerSquares[player].Visible = false
            end
            continue
        end

        if playerSquares[player] == nil then
            playerSquares[player] = createSquare()
        end

        local corners = getCorners(cframe, size)

        local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
        local anyOnScreen = false

        for _, corner in ipairs(corners) do
            local v, onScreen = camera:WorldToViewportPoint(corner)
            if onScreen then
                anyOnScreen = true
                if v.X < minX then minX = v.X end
                if v.Y < minY then minY = v.Y end
                if v.X > maxX then maxX = v.X end
                if v.Y > maxY then maxY = v.Y end
            end
        end

        if anyOnScreen then
            playerSquares[player].Visible = true
            playerSquares[player].Position = Vector2.new(minX, minY)
            playerSquares[player].Size = Vector2.new(maxX - minX, maxY - minY)
        else
            playerSquares[player].Visible = false
        end
    end
end

local function cleanupAllSquares()
    for player, square in pairs(playerSquares) do
        square:Remove()
        playerSquares[player] = nil
    end
end

-- RTX FUNCTION
local function setRTX(enabled)
    if enabled then
        Lighting.Technology = Enum.Technology.Future
        Lighting.Brightness = 3

        for _, fx in ipairs(Lighting:GetChildren()) do
            if fx.Name == "RTX_Bloom" then fx:Destroy() end
        end

        local bloom = Instance.new("BloomEffect")
        bloom.Name = "RTX_Bloom"
        bloom.Intensity = 1.6
        bloom.Size = 56
        bloom.Threshold = 0.8
        bloom.Parent = Lighting

        origReflectance = {}
        for _, v in ipairs(workspace:GetDescendants()) do
            if v:IsA("BasePart") and not v:IsA("Terrain") then
                origReflectance[v] = v.Reflectance
                v.Reflectance = math.max(v.Reflectance, 0.35)
                v.Material = Enum.Material.SmoothPlastic
            end
        end
    else
        Lighting.Technology = origLighting.Technology
        Lighting.Brightness = origLighting.Brightness

        for _, fx in ipairs(Lighting:GetChildren()) do
            if fx.Name == "RTX_Bloom" then fx:Destroy() end
        end

        for v, ref in pairs(origReflectance) do
            if v and v.Parent then
                v.Reflectance = ref
            end
        end
        origReflectance = {}
    end
end

-- WINDOW
local Window = Library:CreateWindow({
    Title = "Universal Aimbot",
    Subtitle = "made by LinkMakesMods",
    Badge = "Pro",
    FooterLeft = "Connected",
    FooterCenter = "ESP",
    FooterRightLabel = "Build:",
    FooterRightValue = os.date("%b ") .. tonumber(os.date("%d")) .. os.date(" %Y"),
    Size = UDim2.fromOffset(605, 500),
    Center = true,
    AutoShow = true,
    Resizable = true,
    UnlockMouseWhileOpen = true,
    NotifySide = "Left",
    TabPadding = 8,
    MenuFadeTime = 0.2,
})

Library:SetSnow(false)

-- TABS
local Tabs = {
    ESP = Window:AddTab("ESP"),
    Aimbot = Window:AddTab("Aimbot"),
    Configs = Window:AddTab("Configs"),
}

-- ESP TAB
local ESPGroup = Tabs.ESP:AddLeftGroupbox("Outline")

ESPGroup:AddToggle("ESPEnabled", {
    Text = "Enable Outline",
    Default = true,
    Callback = function(value)
        if not value then
            for _, square in pairs(playerSquares) do
                square.Visible = false
            end
        end
    end,
})

ESPGroup:AddToggle("IgnoreTeammates", {
    Text = "Ignore Teammates",
    Default = true,
    Callback = function(value)
        Config.IgnoreTeammates = value
    end,
})

ESPGroup:AddSlider("LineThickness", {
    Text = "Line Thickness",
    Default = 2,
    Min = 1,
    Max = 10,
    Rounding = 0,
    Callback = function(value)
        Config.LineThickness = value
        for _, square in pairs(playerSquares) do
            square.Thickness = value
        end
    end,
})

ESPGroup:AddSlider("CornerRadius", {
    Text = "Corner Radius",
    Default = 12,
    Min = 0,
    Max = 50,
    Rounding = 0,
    Callback = function(value)
        Config.Corner = value
        for _, square in pairs(playerSquares) do
            square.Corner = value
        end
    end,
})

ESPGroup:AddDropdown("LineColor", {
    Text = "Line Color",
    Values = COLOR_NAMES,
    Default = 1,
    Callback = function(value)
        local color = COLORS[resolveOption(value, COLOR_NAMES)]

        if not color then return end

        Config.LineColor = color
        for _, square in pairs(playerSquares) do
            square.Color = color
        end
    end,
})

local MiscGroup = Tabs.ESP:AddRightGroupbox("Misc")

MiscGroup:AddButton("Remove All", function()
    cleanupAllSquares()
    Library:Notify("Universal Aimbot", "All outlines removed", 2)
end)

MiscGroup:AddToggle("RTXToggle", {
    Text = "RTX (Future Tech + Bloom)",
    Default = false,
    Callback = function(value)
        rtxEnabled = value
        setRTX(value)
        Library:Notify("Universal Aimbot", "RTX " .. (value and "ON" or "OFF"), 2)
    end,
})

-- AIMBOT TAB
local AimGroup = Tabs.Aimbot:AddLeftGroupbox("Aimbot")

AimGroup:AddToggle("AimEnabled", {
    Text = "Enabled",
    Default = false,
    Callback = function(value)
        AimConfig.Enabled = value
    end,
}):AddKeyPicker("AimKey", {
    Default = "MB2",
    Mode = "Hold",
    Text = "Aimbot",
})

AimGroup:AddToggle("AimTeamCheck", {
    Text = "Team Check",
    Default = true,
    Callback = function(value)
        AimConfig.TeamCheck = value
    end,
})

AimGroup:AddToggle("AimVisibleCheck", {
    Text = "Visible Check",
    Default = false,
    Callback = function(value)
        AimConfig.VisibleCheck = value
    end,
})

AimGroup:AddToggle("AimSticky", {
    Text = "Sticky Target",
    Default = true,
    Callback = function(value)
        AimConfig.Sticky = value
        lockedPlayer = nil
    end,
})

AimGroup:AddToggle("AimDebug", {
    Text = "Debug (why no target)",
    Default = false,
    Callback = function(value)
        AimConfig.Debug = value
    end,
})

AimGroup:AddDropdown("AimHitPart", {
    Text = "Hit Part",
    Values = HIT_PARTS,
    Default = 1,
    Callback = function(value)
        AimConfig.HitPart = resolveOption(value, HIT_PARTS) or "Head"
    end,
})

AimGroup:AddSlider("AimDistance", {
    Text = "Distance",
    Default = 500,
    Min = 100,
    Max = 5000,
    Rounding = 0,
    Callback = function(value)
        AimConfig.Distance = value
    end,
})

AimGroup:AddSlider("AimFOV", {
    Text = "FOV (degrees)",
    Default = 90,
    Min = 5,
    Max = 180,
    Rounding = 0,
    Callback = function(value)
        AimConfig.FOV = value
    end,
})

local AimSmoothGroup = Tabs.Aimbot:AddRightGroupbox("Smoothing")

AimSmoothGroup:AddSlider("AimSmoothing", {
    Text = "Amount",
    Default = 5,
    Min = 1,
    Max = 20,
    Rounding = 0,
    Callback = function(value)
        AimConfig.Smoothing = value
    end,
})

AimSmoothGroup:AddLabel("1 = instant snap, higher = smoother")

AimSmoothGroup:AddToggle("AimHumanMode", {
    Text = "Human Mode",
    Default = true,
    Callback = function(value)
        AimConfig.HumanMode = value
    end,
})

AimSmoothGroup:AddLabel("ON = smooth + jitter, OFF = snappy linear")

AimSmoothGroup:AddToggle("AimAutoPred", {
    Text = "Auto Prediction",
    Default = false,
    Callback = function(value)
        AimConfig.AutoPrediction = value
    end,
})

AimSmoothGroup:AddLabel("Calculates lead from target velocity")

AimSmoothGroup:AddSlider("AimPrediction", {
    Text = "Manual Prediction (ms)",
    Default = 0,
    Min = 0,
    Max = 300,
    Rounding = 0,
    Callback = function(value)
        AimConfig.Prediction = value
    end,
})

AimSmoothGroup:AddToggle("AimShowFOV", {
    Text = "Show FOV Circle",
    Default = true,
    Callback = function(value)
        AimConfig.ShowFOV = value
    end,
})

-- AIM ASSIST GROUP
local AssistGroup = Tabs.Aimbot:AddRightGroupbox("Aim Assist")

AssistGroup:AddToggle("AssistEnabled", {
    Text = "Enabled",
    Default = false,
    Callback = function(value)
        AssistConfig.Enabled = value
    end,
})

AssistGroup:AddLabel("Soft pull. No keybind.\nAlways active when ON.")

AssistGroup:AddSlider("AssistPull", {
    Text = "Pull Strength (%)",
    Default = 10,
    Min = 1,
    Max = 50,
    Rounding = 0,
    Callback = function(value)
        AssistConfig.Pull = value
    end,
})

AssistGroup:AddSlider("AssistFOV", {
    Text = "FOV (degrees)",
    Default = 60,
    Min = 5,
    Max = 180,
    Rounding = 0,
    Callback = function(value)
        AssistConfig.FOV = value
    end,
})

AssistGroup:AddSlider("AssistDistance", {
    Text = "Distance",
    Default = 500,
    Min = 50,
    Max = 2000,
    Rounding = 0,
    Callback = function(value)
        AssistConfig.Distance = value
    end,
})

AssistGroup:AddToggle("AssistTeamCheck", {
    Text = "Team Check",
    Default = true,
    Callback = function(value)
        AssistConfig.TeamCheck = value
    end,
})

-- SILENT AIM GROUP
local SilentGroup = Tabs.Aimbot:AddRightGroupbox("Silent Aim")

SilentGroup:AddToggle("SilentAimEnabled", {
    Text = "Enabled",
    Default = false,
    Callback = function(value)
        SilentAimConfig.Enabled = value
        if value then
            installSilentAim()
        else
            removeSilentAim()
        end
    end,
})

SilentGroup:AddToggle("SilentAimTeamCheck", {
    Text = "Team Check",
    Default = true,
    Callback = function(value)
        SilentAimConfig.TeamCheck = value
    end,
})

SilentGroup:AddToggle("SilentAimVisibleCheck", {
    Text = "Visible Check",
    Default = true,
    Callback = function(value)
        SilentAimConfig.VisibleCheck = value
    end,
})

SilentGroup:AddDropdown("SilentAimHitPart", {
    Text = "Hit Part",
    Values = HIT_PARTS,
    Default = 1,
    Callback = function(value)
        SilentAimConfig.HitPart = resolveOption(value, HIT_PARTS) or "Head"
    end,
})

SilentGroup:AddSlider("SilentAimDistance", {
    Text = "Distance",
    Default = 500,
    Min = 100,
    Max = 5000,
    Rounding = 0,
    Callback = function(value)
        SilentAimConfig.Distance = value
    end,
})

SilentGroup:AddSlider("SilentAimFOV", {
    Text = "FOV (degrees)",
    Default = 90,
    Min = 5,
    Max = 180,
    Rounding = 0,
    Callback = function(value)
        SilentAimConfig.FOV = value
    end,
})

SilentGroup:AddLabel("Camera stays put. Shot redirected.\nOnly active while firing.")

-- TRIGGERBOT GROUP
local TriggerGroup = Tabs.Aimbot:AddRightGroupbox("Trigger Bot")

TriggerGroup:AddToggle("TriggerEnabled", {
    Text = "Enabled",
    Default = false,
    Callback = function(value)
        TriggerConfig.Enabled = value
    end,
})

TriggerGroup:AddToggle("TriggerTeamCheck", {
    Text = "Team Check",
    Default = true,
    Callback = function(value)
        TriggerConfig.TeamCheck = value
    end,
})

TriggerGroup:AddToggle("TriggerVisibleCheck", {
    Text = "Visible Check",
    Default = true,
    Callback = function(value)
        TriggerConfig.VisibleCheck = value
    end,
})

TriggerGroup:AddSlider("TriggerDelay", {
    Text = "Delay (ms)",
    Default = 1,
    Min = 1,
    Max = 500,
    Rounding = 0,
    Callback = function(value)
        TriggerConfig.Delay = value
    end,
})

TriggerGroup:AddSlider("TriggerRelease", {
    Text = "Release (ms)",
    Default = 10,
    Min = 10,
    Max = 500,
    Rounding = 0,
    Callback = function(value)
        TriggerConfig.Release = value
    end,
})

-- SMART TRIGGERBOT GROUP
local SmartTriggerGroup = Tabs.Aimbot:AddRightGroupbox("Smart Trigger")

SmartTriggerGroup:AddToggle("SmartTriggerEnabled", {
    Text = "Enabled",
    Default = false,
    Callback = function(value)
        SmartTriggerConfig.Enabled = value
    end,
})

SmartTriggerGroup:AddToggle("SmartTriggerTeamCheck", {
    Text = "Team Check",
    Default = true,
    Callback = function(value)
        SmartTriggerConfig.TeamCheck = value
    end,
})

SmartTriggerGroup:AddSlider("SmartTriggerAngle", {
    Text = "Angle Threshold (deg)",
    Default = 5,
    Min = 1,
    Max = 30,
    Rounding = 0,
    Callback = function(value)
        SmartTriggerConfig.AngleThreshold = value
    end,
})

SmartTriggerGroup:AddLabel("Lower = must be more precisely aimed")

SmartTriggerGroup:AddSlider("SmartTriggerMinFrames", {
    Text = "Min Frames Stable",
    Default = 3,
    Min = 1,
    Max = 30,
    Rounding = 0,
    Callback = function(value)
        SmartTriggerConfig.MinFrames = value
    end,
})

SmartTriggerGroup:AddLabel("Frames target must stay in aim before firing")

SmartTriggerGroup:AddSlider("SmartTriggerDelay", {
    Text = "Delay (ms)",
    Default = 1,
    Min = 1,
    Max = 500,
    Rounding = 0,
    Callback = function(value)
        SmartTriggerConfig.Delay = value
    end,
})

SmartTriggerGroup:AddSlider("SmartTriggerRelease", {
    Text = "Release (ms)",
    Default = 10,
    Min = 10,
    Max = 500,
    Rounding = 0,
    Callback = function(value)
        SmartTriggerConfig.Release = value
    end,
})

-- CONFIGS TAB
ThemeManager:SetLibrary(Library)
SaveManager:SetLibrary(Library)
SaveManager:IgnoreThemeSettings()
SaveManager:SetIgnoreIndexes({ "MenuKeybind" })
ThemeManager:SetFolder("UniversalAimbot")
SaveManager:SetFolder("UniversalAimbot")

SaveManager:BuildConfigSection(Tabs.Configs)

local MenuGroup = Tabs.Configs:AddLeftGroupbox("Menu")

MenuGroup:AddToggle("KeybindMenuOpen", {
    Default = Library.KeybindFrame.Visible,
    Text = "Open Keybind Menu",
    Callback = function(value) Library.KeybindFrame.Visible = value end
})
MenuGroup:AddToggle("BlurEnabled", {
    Text = "Blur",
    Default = false,
    Callback = function(Value) Library:SetBlur(Value) end
})
MenuGroup:AddToggle("DarkOverlay", {
    Text = "Dark",
    Default = true,
    Callback = function(Value) Library:SetDark(Value) end
})
MenuGroup:AddDivider()
MenuGroup:AddLabel("Menu bind"):AddKeyPicker("MenuKeybind", { Default = "RightShift", NoUI = true, Text = "Menu keybind" })
MenuGroup:AddButton("Close Menu", function()
    Library.MainFrame.Visible = false
end)
MenuGroup:AddButton("Unload", function() Library:Unload() end)

Library.ToggleKeybind = Options.MenuKeybind

local SoundGroup = Tabs.Configs:AddRightGroupbox("Sounds")

SoundGroup:AddToggle("UISound", {
    Text = "Ui sound",
    Default = true,
    Callback = function(Value)
        Library.UISound = Value
    end
})

SoundGroup:AddToggle("KeybindSound", {
    Text = "Keybind sound",
    Default = false,
    Callback = function(Value)
        Library.KeybindSound = Value
    end
})

ThemeManager:ApplyToTab(Tabs.Configs)

-- CORE
local reported = {}

local function safeRun(name, func)
    local ok, err = pcall(func)

    if not ok then
        local key = name .. tostring(err)

        if not reported[key] then
            reported[key] = true
            warn("[Universal Aimbot] " .. name .. " error: " .. tostring(err))
            pcall(function()
                Library:Notify("Universal Aimbot", name .. " error: " .. tostring(err), 8)
            end)
        end
    end
end

local aimStep = RunService:BindToRenderStep("UA_Aimbot", Enum.RenderPriority.Last.Value, function()
    local current = workspace.CurrentCamera
    if current then camera = current end
    safeRun("Triggerbot", triggerbotLoop)
    safeRun("SmartTriggerbot", smartTriggerbotLoop)
end)

local aimConn = RunService.RenderStepped:Connect(function()
    safeRun("Aimbot", aimbotLoop)
    safeRun("Assist", assistLoop)
end)

local espStep = RunService:BindToRenderStep("UA_ESP", Enum.RenderPriority.Last.Value, function()
    safeRun("ESP", renderESP)
end)

Players.PlayerRemoving:Connect(function(player)
    if playerSquares[player] then
        playerSquares[player]:Remove()
        playerSquares[player] = nil
    end

    if lockedPlayer == player then
        lockedPlayer = nil
    end

    smartAimFrames[player] = nil
end)

Library:OnUnload(function()
    pcall(function() aimStep:Destroy() end)
    pcall(function() aimConn:Disconnect() end)
    pcall(function() espStep:Destroy() end)
    cleanupAllSquares()
    removeSilentAim()
    pcall(function() fovCircle:Remove() end)
    if rtxEnabled then
        setRTX(false)
        rtxEnabled = false
    end
    print("Universal Aimbot unloaded.")
end)

SaveManager:LoadAutoloadConfig()   
