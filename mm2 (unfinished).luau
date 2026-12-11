
local repo = "https://raw.githubusercontent.com/NoctaliaLua/MatchaLib/main/"

local function main()
    print("[MM2] start")

    local clone = cloneref or function(instance)
        return instance
    end

    local Players = clone(game:GetService("Players"))
    local RunService = clone(game:GetService("RunService"))
    local ReplicatedStorage = clone(game:GetService("ReplicatedStorage"))
    local localPlayer = Players.LocalPlayer

    local okLib, Library = pcall(function()
        return loadstring(game:HttpGet(repo .. "Library.lua"))()
    end)

    if not okLib or not Library then
        warn("[MM2] library load failed")
        return
    end

    local ROLE_COLORS = {
        Murderer = Color3.fromRGB(255, 60, 60),
        Sheriff = Color3.fromRGB(60, 120, 255),
        Innocent = Color3.fromRGB(255, 255, 255),
    }

    local ESP_FILL_TRANSPARENCY = 0.55
    local ESP_OUTLINE_TRANSPARENCY = 0
    local ESP_OUTLINE_COLOR = Color3.fromRGB(0, 0, 0)

    local Murderer = nil
    local Sheriff = nil

    local ESPFolder = nil
    local ESPObjects = {}
    local ESPRoles = {}
    local ESPConnections = {}
    local ESPEnabled = false

    -- exact roles come from the round start event: username -> { Role = ... }
    local RoundRoles = {}

    -- nil means the role is not known yet, and unknown is drawn white
    local function roleOf(player)
        return RoundRoles[player.Name]
    end

    local function colorOf(role)
        return ROLE_COLORS[role] or ROLE_COLORS.Innocent
    end

    -- try each container until one accepts the folder: gethui, then CoreGui, then workspace
    local function ensureESPFolder()
        if ESPFolder and ESPFolder.Parent then
            return true
        end

        local candidates = {}

        if gethui then
            local okHui, hui = pcall(gethui)
            if okHui and hui then
                table.insert(candidates, hui)
            end
        end

        local okCore, core = pcall(function()
            return game:GetService("CoreGui")
        end)
        if okCore and core then
            table.insert(candidates, core)
        end

        table.insert(candidates, workspace)

        for _, parent in ipairs(candidates) do
            local existing = parent:FindFirstChild("SilhouetteESP")
            if existing then
                existing:Destroy()
            end

            local folder = Instance.new("Folder")
            folder.Name = "SilhouetteESP"

            local okSet = pcall(function()
                folder.Parent = parent
            end)

            if okSet and folder.Parent == parent then
                ESPFolder = folder
                print("[MM2] esp folder in " .. tostring(parent:GetFullName()))
                return true
            end

            folder:Destroy()
        end

        return false
    end

    local function removeESP(player)
        local highlight = ESPObjects[player]
        if highlight then
            highlight:Destroy()
            ESPObjects[player] = nil
        end
        ESPRoles[player] = nil
    end

    local function createESP(player)
        if not ESPEnabled then
            return
        end
        if player == localPlayer or not player.Character then
            return
        end
        if not ensureESPFolder() then
            return
        end

        removeESP(player)

        local role = roleOf(player)

        local highlight = Instance.new("Highlight")
        highlight.Name = player.Name .. "_ESP"
        highlight.Adornee = player.Character
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        highlight.FillColor = colorOf(role)
        highlight.FillTransparency = ESP_FILL_TRANSPARENCY
        highlight.OutlineColor = ESP_OUTLINE_COLOR
        highlight.OutlineTransparency = ESP_OUTLINE_TRANSPARENCY
        highlight.Parent = ESPFolder

        ESPObjects[player] = highlight
        ESPRoles[player] = role
    end

    -- create missing boxes, drop stale ones, recolour the rest
    local function syncESP()
        if not ESPEnabled then
            return
        end
        if not ensureESPFolder() then
            return
        end

        for player in pairs(ESPObjects) do
            if not player.Parent then
                removeESP(player)
            end
        end

        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= localPlayer then
                local character = player.Character

                if not character then
                    removeESP(player)
                elseif not ESPObjects[player] then
                    createESP(player)
                else
                    local highlight = ESPObjects[player]
                    highlight.Adornee = character

                    local role = roleOf(player)
                    if ESPRoles[player] ~= role then
                        ESPRoles[player] = role
                        highlight.FillColor = colorOf(role)
                    end
                end
            end
        end
    end

    local function setupPlayer(player)
        if player == localPlayer then
            return
        end

        table.insert(ESPConnections, player.CharacterAdded:Connect(function(character)
            character:WaitForChild("Humanoid", 10)
            createESP(player)
        end))

        if player.Character then
            createESP(player)
        end
    end

    local function EnableESP()
        if ESPEnabled then
            return
        end

        ESPEnabled = true

        for _, player in ipairs(Players:GetPlayers()) do
            setupPlayer(player)
        end

        table.insert(ESPConnections, Players.PlayerAdded:Connect(setupPlayer))
        table.insert(ESPConnections, Players.PlayerRemoving:Connect(removeESP))

        syncESP()

        local boxes = 0
        for _ in pairs(ESPObjects) do
            boxes += 1
        end
        print("[MM2] esp on, boxes: " .. tostring(boxes))
    end

    local function DisableESP()
        if not ESPEnabled then
            return
        end

        ESPEnabled = false

        for _, connection in ipairs(ESPConnections) do
            connection:Disconnect()
        end
        table.clear(ESPConnections)

        local tracked = {}
        for player in pairs(ESPObjects) do
            table.insert(tracked, player)
        end
        for _, player in ipairs(tracked) do
            removeESP(player)
        end

        print("[MM2] esp off")
    end

    -- runs for the whole session, so the boxes come back after a respawn
    RunService.RenderStepped:Connect(function()
        if ESPEnabled then
            syncESP()
        end
    end)

    local function FindRoles()
        local foundMurderer = nil
        local foundSheriff = nil

        for _, player in ipairs(Players:GetPlayers()) do
            local role = roleOf(player)
            if role == "Murderer" then
                foundMurderer = player
            elseif role == "Sheriff" then
                foundSheriff = player
            end
        end

        if foundMurderer ~= Murderer or foundSheriff ~= Sheriff then
            Murderer = foundMurderer
            Sheriff = foundSheriff

            print("[MM2] Murderer: " .. (Murderer and Murderer.Name or "none"))
            print("[MM2] Sheriff: " .. (Sheriff and Sheriff.Name or "none"))
        end
    end

    local function roleText()
        return "Murderer: " .. (Murderer and Murderer.Name or "none")
            .. "   Sheriff: " .. (Sheriff and Sheriff.Name or "none")
    end

    local okWindow, Window = pcall(function()
        return Library:CreateWindow({
            Title = "Murder Mystery 2",
            Subtitle = "Role ESP",
            Size = UDim2.fromOffset(460, 340),
            Center = true,
            AutoShow = true
        })
    end)

    if not okWindow or not Window then
        warn("[MM2] window failed: " .. tostring(Window))
        return
    end

    pcall(function()
        Library:SetSnow(false)
    end)

    -- MatchaLib only reads a KeyPicker object for its toggle key, so bind Left Alt here
    local UserInputService = clone(game:GetService("UserInputService"))

    UserInputService.InputBegan:Connect(function(input)
        if input.KeyCode == Enum.KeyCode.LeftAlt then
            task.spawn(function()
                Library:Toggle()
            end)
        end
    end)

    local MainTab = Window:AddTab("Main")
    local EspBox = MainTab:AddLeftGroupbox("Role ESP")

    EspBox:AddToggle("RoleESP", {
        Text = "Role ESP",
        Default = true,
        Callback = function(value)
            if value then
                EnableESP()
            else
                DisableESP()
            end
        end
    })

    local RoleLabel = EspBox:AddLabel(roleText())
    EspBox:AddLabel("Murderer = red, Sheriff = blue, Innocent / unknown = white")

    -- the toggle does not always run its callback on startup, so start here
    EnableESP()

    local InfoBox = MainTab:AddRightGroupbox("Info")
    InfoBox:AddLabel("Left Alt opens and closes this menu.")

    -- the round payload is username -> { Role = "Murderer" / "Sheriff" / ... }
    local function applyRoundRoles(players)
        if type(players) ~= "table" then
            return false
        end

        local fresh = {}
        local count = 0

        for name, info in pairs(players) do
            if type(info) == "table" and type(info.Role) == "string" then
                fresh[name] = info.Role
                count += 1
            end
        end

        if count == 0 then
            return false
        end

        table.clear(RoundRoles)
        for name, role in pairs(fresh) do
            RoundRoles[name] = role
        end

        return true
    end

    local function recheckRoles()
        FindRoles()
        syncESP()
        pcall(function()
            RoleLabel:SetText(roleText())
        end)
    end

    local okRounds, RoundStart = pcall(function()
        return ReplicatedStorage.Remotes.Gameplay.RoundStart
    end)

    if okRounds and RoundStart and RoundStart:IsA("RemoteEvent") then
        RoundStart.OnClientEvent:Connect(function(...)
            local got = false

            for _, arg in ipairs({ ... }) do
                if applyRoundRoles(arg) then
                    got = true
                    break
                end
            end

            recheckRoles()

            if got then
                print("[MM2] round roles: " .. roleText())
            end
        end)

        print("[MM2] round start hooked")
    else
        warn("[MM2] RoundStart not found")
    end

    task.spawn(function()
        while true do
            recheckRoles()
            task.wait(1)
        end
    end)

    print("[MM2] loaded ok")
end

local okRun, runErr = pcall(main)
if not okRun then
    warn("[MM2] fatal: " .. tostring(runErr))
end
