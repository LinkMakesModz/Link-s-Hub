--!nocheck
local repo = "https://raw.githubusercontent.com/NoctaliaLua/MatchaLib/main/"

local function main()
    print("[WM] start")
    local clone = cloneref or function(instance)
        return instance
    end

    local Players = clone(game:GetService("Players"))
    local ReplicatedStorage = clone(game:GetService("ReplicatedStorage"))
    local RunService = clone(game:GetService("RunService"))

    local okLib, Library = pcall(function()
        return loadstring(game:HttpGet(repo .. "Library.lua"))()
    end)

    if not okLib or not Library then
        warn("[WM] library load failed")
        return
    end
    print("[WM] library ok")

    local localPlayer = Players.LocalPlayer
    print("[WM] player " .. tostring(localPlayer))

    local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local GunRemotes = ReplicatedStorage:WaitForChild("GunRemotes", 10)

    local InteractWithItem = (Remotes and Remotes:FindFirstChild("InteractWithItem"))
        or ReplicatedStorage:FindFirstChild("InteractWithItem")

    local ShootEvent = GunRemotes and GunRemotes:WaitForChild("ShootEvent", 10)
    local FuncReload = GunRemotes and GunRemotes:WaitForChild("FuncReload", 10)

    print("[WM] remotes", InteractWithItem ~= nil, ShootEvent ~= nil, FuncReload ~= nil)

    local CriminalGunsPOS = Vector3.new(-935, 97, 2035)
    local PickupPosition = Vector3.new(816, 100, 2234)
    local CrimBase = Vector3.new(-975, 108, 2055)
    local PrisonPosition = Vector3.new(918, 100, 2370)

    local function basePartOf(inst)
        if not inst then
            return nil
        end
        if inst:IsA("BasePart") then
            return inst
        end
        if inst:IsA("Model") then
            local primary = inst.PrimaryPart
            if primary then
                return primary
            end
        end
        for _, child in ipairs(inst:GetChildren()) do
            if child:IsA("BasePart") then
                return child
            end
        end
        for _, child in ipairs(inst:GetDescendants()) do
            if child:IsA("BasePart") then
                return child
            end
        end
        return nil
    end

    local function findGiver(toolName)
        local okQuery, hits = pcall(function()
            return workspace:QueryDescendants('[$ToolName = "' .. toolName .. '"]')
        end)

        if okQuery and hits and hits[1] then
            local part = basePartOf(hits[1])
            if part then
                return part
            end
        end

        local queue = { workspace }
        local head = 1

        while head <= #queue do
            local node = queue[head]
            head += 1

            for _, child in ipairs(node:GetChildren()) do
                local okAttr, attr = pcall(function()
                    return child:GetAttribute("ToolName")
                end)

                if okAttr and attr == toolName then
                    local part = basePartOf(child)
                    if part then
                        return part
                    end
                end

                queue[#queue + 1] = child
            end
        end

        return nil
    end

    local Remington870Giver = findGiver("Remington 870")
    local MP5Giver = findGiver("MP5")

    print("[WM] givers", Remington870Giver ~= nil, MP5Giver ~= nil)

    local function findMesh(meshName)
        local folder = workspace:FindFirstChild("Prison_ITEMS")
        folder = folder and folder:FindFirstChild("giver")
        if not folder then
            return nil
        end

        for _, giver in ipairs(folder:GetChildren()) do
            local mesh = giver:FindFirstChild(meshName, true)
            if mesh then
                return mesh
            end
        end

        return nil
    end

    local CriminalR870Mesh = findMesh("Meshes/r870_2")
    local CriminalAKMesh = findMesh("Meshes/AK47_7")

    print("[WM] window")
    local okWindow, Window = pcall(function()
        return Library:CreateWindow({
            Title = "Prison Life",
            Subtitle = "Weapon Manager",
            Size = UDim2.fromOffset(500, 440),
            Center = true,
            AutoShow = true
        })
    end)

    if not okWindow or not Window then
        warn("[WM] window failed: " .. tostring(Window))
        return
    end

    pcall(function()
        Library:SetSnow(false)
        Library.ToggleKeybind = Enum.KeyCode.RightShift
    end)

    local MainTab = Window:AddTab("Main")

    local General = MainTab:AddLeftGroupbox("General")
    local Weapons = MainTab:AddLeftGroupbox("Weapons")
    local Teleports = MainTab:AddRightGroupbox("Teleports")
    print("[WM] tabs")

    local autoAimEnabled = false
    local autoReloadEnabled = true
    local infiniteAmmoEnabled = false
    local skipForceFieldEnabled = true
    local forceHitEnabled = true
    local aimLead = 0.12
    local shotCount = 0

    local instantKillEnabled = true
    local killBusy = false
    local lastKill = 0

    -- a dead body is not a character: Player.Character stays set while the
    -- corpse is on the ground, so every action needs a health check first
    local function getHumanoid(character)
        return character and character:FindFirstChildOfClass("Humanoid")
    end

    local function isAliveCharacter(character)
        local humanoid = getHumanoid(character)
        return character ~= nil
            and character.Parent ~= nil
            and humanoid ~= nil
            and humanoid.Health > 0
    end

    local function GetCharacter()
        local character = localPlayer.Character
        if isAliveCharacter(character) then
            return character
        end

        local deadline = os.clock() + 10
        while os.clock() < deadline do
            task.wait(0.1)
            character = localPlayer.Character
            if isAliveCharacter(character) then
                return character
            end
        end

        return nil
    end

    local function Teleport(position)
        local character = GetCharacter()
        if not character then
            return false
        end
        character:PivotTo(CFrame.new(position))
        return true
    end

    local function GetBackpack()
        return localPlayer:FindFirstChildOfClass("Backpack")
    end

    local function GotoCrimGuns()
        local character = GetCharacter()
        if not character then
            return false
        end
        local root = character:FindFirstChild("HumanoidRootPart")
        if not root then
            return false
        end
        root.CFrame = CFrame.new(CriminalGunsPOS)
        return true
    end

    local function ReturnToOriginalPosition(callback)
        local character = GetCharacter()
        if not character then
            warn("[WM] no living character")
            return false
        end

        local originalPivot = character:GetPivot()

        GotoCrimGuns()
        task.wait(0.5)

        -- died on the way to the giver: do not run the callback on a corpse
        if not isAliveCharacter(character) then
            warn("[WM] died before pickup")
            return false
        end

        local ok, err = pcall(callback)

        task.wait(0.2)
        local current = localPlayer.Character
        if isAliveCharacter(current) then
            current:PivotTo(originalPivot)
        end

        if not ok then
            warn("[WM] return callback failed: " .. tostring(err))
        end

        return ok
    end

    local function CriminalAK47()
        if not CriminalAKMesh or not CriminalAKMesh:IsDescendantOf(workspace) then
            CriminalAKMesh = findMesh("Meshes/AK47_7")
        end
        if not CriminalAKMesh or not InteractWithItem then
            return
        end
        InteractWithItem:InvokeServer(CriminalAKMesh)
    end

    local function CriminalRemington870()
        if not CriminalR870Mesh or not CriminalR870Mesh:IsDescendantOf(workspace) then
            CriminalR870Mesh = findMesh("Meshes/r870_2")
        end
        if not CriminalR870Mesh or not InteractWithItem then
            return
        end
        InteractWithItem:InvokeServer(CriminalR870Mesh)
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

    local PICKUP_TRIES = 40

    local function pulseTouch(giver, torso)
        -- 0 = touch begin, 1 = touch end. Order matters: begin, frame, then end.
        local ok = pcall(function()
            firetouchinterest(torso, giver, 0)
            task.wait()
            firetouchinterest(torso, giver, 1)
        end)
        if ok then
            return true
        end

        return pcall(function()
            firetouchinterest(torso, giver, false)
            task.wait()
            firetouchinterest(torso, giver, true)
        end)
    end

    local function hasTool(weaponName)
        local character = localPlayer.Character
        if character and character:FindFirstChild(weaponName) then
            return true
        end
        local backpack = GetBackpack()
        return backpack ~= nil and backpack:FindFirstChild(weaponName) ~= nil
    end

    local function grantWeapon(giver, weaponName)
        -- the giver can be destroyed by a map rebuild, so look it up again
        if not giver or not giver.Parent then
            giver = findGiver(weaponName)
        end
        if not giver then
            warn("[WM] giver not found: " .. tostring(weaponName))
            return false
        end

        local character = GetCharacter()
        if not character then
            warn("[WM] no living character")
            return false
        end

        local torso = character:FindFirstChild("Torso")
        if not torso then
            warn("torso missing. R6 required.")
            return false
        end

        local backpack = GetBackpack()
        if not backpack then
            warn("backpack missing.")
            return false
        end

        local originalPivot = character:GetPivot()
        character:PivotTo(giver:GetPivot() + Vector3.new(0, 3, 0))
        task.wait(0.15)

        local got = false
        for _ = 1, PICKUP_TRIES do
            if not isAliveCharacter(character) then
                warn("[WM] died during pickup")
                return false
            end
            pulseTouch(giver, torso)
            if hasTool(weaponName) then
                got = true
                break
            end
            task.wait(0.04)
        end

        if character.Parent then
            character:PivotTo(originalPivot)
        end

        return got
    end

    Weapons:AddButton("Get MP5", function()
        grantWeapon(MP5Giver, "MP5")
    end)

    Weapons:AddButton("Get Remington 870", function()
        grantWeapon(Remington870Giver, "Remington 870")
    end)

    Weapons:AddButton("Get Both Weapons", function()
        for _ = 1, 3 do
            local shotgun = grantWeapon(Remington870Giver, "Remington 870")
            task.wait(0.25)
            local mp5 = grantWeapon(MP5Giver, "MP5")
            task.wait(0.25)

            if shotgun and mp5 then
                print("[WM] got both weapons")
                break
            end
        end
    end)

    Weapons:AddButton("Get AK-47", GetCriminalAK47)
    Weapons:AddButton("Get Criminal Remington 870", GetCriminalRemington870)
    Weapons:AddButton("Get Criminal Weapons", GetCriminalWeapons)

    Teleports:AddButton("Go To Criminal Base", function()
        Teleport(CrimBase)
    end)

    Teleports:AddButton("Go To Weapon Pickup", function()
        Teleport(PickupPosition)
    end)

    Teleports:AddButton("Go To Prison", function()
        Teleport(PrisonPosition)
    end)

    local ESP_FILL_TRANSPARENCY = 0.55
    local ESP_OUTLINE_TRANSPARENCY = 0
    local ESP_OUTLINE_COLOR = Color3.fromRGB(0, 0, 0)

    local function resolveUiParent()
        if gethui then
            local okHui, hui = pcall(gethui)
            if okHui and hui then
                return hui
            end
        end

        local okCore, core = pcall(function()
            return game:GetService("CoreGui")
        end)
        if not okCore or not core then
            return nil
        end

        local okProbe = pcall(function()
            local probe = Instance.new("Folder")
            probe.Parent = core
            probe:Destroy()
        end)
        if okProbe then
            return core
        end

        return nil
    end

    local ESPParent = resolveUiParent()

    local ESPFolder
    if ESPParent then
        local existing = ESPParent:FindFirstChild("SilhouetteESP")
        if existing then
            existing:Destroy()
        end

        ESPFolder = Instance.new("Folder")
        ESPFolder.Name = "SilhouetteESP"
        ESPFolder.Parent = ESPParent
    end

    local ESPObjects = {}
    local ESPConnections = {}
    local ESPEnabled = false

    local function getTeamColor(player)
        if player.Team then
            return player.Team.TeamColor.Color
        end
        if player.TeamColor then
            return player.TeamColor.Color
        end
        return Color3.fromRGB(255, 255, 255)
    end

    local function removeESP(player)
        local highlight = ESPObjects[player]
        if highlight then
            highlight:Destroy()
            ESPObjects[player] = nil
        end
    end

    local function createESP(player)
        if not ESPEnabled or not ESPFolder then
            return
        end
        if player == localPlayer or not player.Character then
            return
        end

        removeESP(player)

        local highlight = Instance.new("Highlight")
        highlight.Name = player.Name .. "_ESP"
        highlight.Adornee = player.Character
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        highlight.FillColor = getTeamColor(player)
        highlight.FillTransparency = ESP_FILL_TRANSPARENCY
        highlight.OutlineColor = ESP_OUTLINE_COLOR
        highlight.OutlineTransparency = ESP_OUTLINE_TRANSPARENCY
        highlight.Parent = ESPFolder

        ESPObjects[player] = highlight
    end

    local function setupPlayer(player)
        if player == localPlayer then
            return
        end

        table.insert(ESPConnections, player.CharacterAdded:Connect(function(character)
            character:WaitForChild("Humanoid")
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
        if not ESPFolder then
            warn("esp parent unavailable")
            return
        end

        ESPEnabled = true

        for _, player in ipairs(Players:GetPlayers()) do
            setupPlayer(player)
        end

        table.insert(ESPConnections, Players.PlayerAdded:Connect(setupPlayer))
        table.insert(ESPConnections, Players.PlayerRemoving:Connect(removeESP))

        table.insert(ESPConnections, RunService.RenderStepped:Connect(function()
            for _, highlight in pairs(ESPObjects) do
                if highlight and highlight.Parent then
                    local adorned = highlight.Adornee
                    if adorned and adorned.Parent then
                        local owner = Players:GetPlayerFromCharacter(adorned)
                        if owner then
                            highlight.FillColor = getTeamColor(owner)
                        end
                    end
                end
            end
        end))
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
    end

    local RELOAD_EVERY = 5
    local RELOAD_HOLD = 3
    local reloadBusy = false
    local lastCycle = 0

    -- magazine sizes, used so a reload never wastes a shot at an empty gun
    local MAG_SIZE = {
        ["Remington 870"] = 6,
        ["MP5"] = 25,
        ["AK-47"] = 30,
    }

    local reloadMode = "mag" -- "mag" = empty the magazine, "count" = every N shots
    local lastGunName = nil

    local function reloadThreshold(tool)
        local mag = tool and MAG_SIZE[tool.Name] or nil

        if reloadMode == "count" then
            local every = math.max(1, RELOAD_EVERY)
            if mag and every >= mag then
                every = mag
            end
            return every
        end

        if mag then
            return mag
        end

        return math.max(1, RELOAD_EVERY)
    end

    local AUTO_RELOAD_COOLDOWN = 1.0
    local lastReload = 0

    local function currentTool()
        local character = localPlayer.Character
        if not character then
            return nil
        end
        return character:FindFirstChildOfClass("Tool")
    end

    local GUN_NAMES = {
        ["Remington 870"] = true,
        ["MP5"] = true,
        ["AK-47"] = true,
    }

    local function gunToolOnly(tool)
        if not tool or not tool:IsA("Tool") then
            return false
        end
        if GUN_NAMES[tool.Name] then
            return true
        end
        -- unknown gun: accept anything that carries a muzzle
        return tool:FindFirstChild("Muzzle", true) ~= nil
            or tool:FindFirstChild("FirePoint", true) ~= nil
    end

    local function ammoOf(tool)
        if not tool then
            return nil
        end
        local ammo = tool:FindFirstChild("Ammo")
        if not ammo then
            return nil
        end

        local value = (ammo :: any).Value
        if type(value) == "number" then
            return value
        end

        return nil
    end

    local function fireReload()
        local ok = pcall(function()
            FuncReload:InvokeServer()
        end)
        return ok
    end

    local AIM = {
        UpdateRate = 0.10,
        FireRate = 0.06,
        MaxRange = 2500,
        RequireVisibility = false,
        AimPart = "Head",
        -- "closest" = nearest player, "health" = lowest HP player
        Priority = "closest",
        -- false = re-pick the best target every scan, true = keep the same one
        Sticky = false,
    }

    local lastScan = 0
    local lastAimFire = 0

    local function getEnemyTeam()
        local team = localPlayer.Team
        if not team then
            return nil
        end

        local name = team.Name
        if name == "Inmates" then
            return "Guards"
        end
        if name == "Guards" then
            return "Criminals"
        end
        if name == "Criminals" then
            return "Inmates"
        end

        local lower = name:lower()
        if lower:find("inmate") then
            return "Guards"
        end
        if lower:find("guard") then
            return "Criminals"
        end
        if lower:find("criminal") then
            return "Inmates"
        end

        return nil
    end

    local function isAlive(character)
        if not character then
            return false
        end
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        return humanoid ~= nil and humanoid.Health > 0
    end

    local function hasForceField(character)
        if not character then
            return false
        end
        return character:FindFirstChildOfClass("ForceField") ~= nil
    end

    local currentTarget = nil

    local function targetStillValid(player, enemyTeam)
        if not player or not player.Parent then
            return false
        end
        if not (player.Team and player.Team.Name == enemyTeam) then
            return false
        end

        local character = player.Character
        if not isAlive(character) then
            return false
        end
        if skipForceFieldEnabled and hasForceField(character) then
            return false
        end

        local part = character:FindFirstChild(AIM.AimPart)
        if not part then
            return false
        end

        local root = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
        if not root then
            return false
        end

        return (part.Position - root.Position).Magnitude <= AIM.MaxRange
    end

    local function findTarget()
        local enemyTeam = getEnemyTeam()
        if not enemyTeam then
            return nil
        end

        -- optionally stay locked on the current target instead of re-picking
        if AIM.Sticky and currentTarget and targetStillValid(currentTarget, enemyTeam) then
            return currentTarget
        end
        currentTarget = nil

        local character = localPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not root then
            return nil
        end

        -- range is a radius: anyone at or under MaxRange is a valid target
        local best, bestScore, bestDistance = nil, math.huge, math.huge

        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= localPlayer and player.Team and player.Team.Name == enemyTeam then
                local targetCharacter = player.Character
                if isAlive(targetCharacter)
                    and not (skipForceFieldEnabled and hasForceField(targetCharacter)) then
                    local part = targetCharacter:FindFirstChild(AIM.AimPart)
                    if part then
                        local distance = (part.Position - root.Position).Magnitude
                        if distance <= AIM.MaxRange then
                            local score = distance
                            if AIM.Priority == "health" then
                                local humanoid = targetCharacter:FindFirstChildOfClass("Humanoid")
                                score = humanoid and humanoid.Health or math.huge
                            end

                            if score < bestScore
                                or (score == bestScore and distance < bestDistance) then
                                best, bestScore, bestDistance = player, score, distance
                            end
                        end
                    end
                end
            end
        end

        currentTarget = best
        return best
    end

    local function muzzleOf(tool)
        if not tool then
            return nil
        end
        local muzzle = tool:FindFirstChild("Muzzle", true)
            or tool:FindFirstChild("FirePoint", true)
            or tool:FindFirstChild("Handle", true)
        if muzzle and muzzle:IsA("BasePart") then
            return muzzle
        end
        return nil
    end

    local function buildShots(muzzle, aimPosition, targetPart, tool)
        local origin = muzzle.Position

        -- default: send the shot straight at the target part, obstacles ignored
        local hitPosition = aimPosition
        local hitInstance = targetPart

        if not forceHitEnabled then
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances = { localPlayer.Character }

            local result = workspace:Raycast(origin, aimPosition - origin, params)
            if not result then
                return nil
            end

            hitPosition = result.Position
            hitInstance = result.Instance
        end

        local pellets = 1
        local gun = tool or currentTool()
        if gun and gun.Name:lower():find("870") then
            pellets = 5
        end

        local shots = {}
        for _ = 1, pellets do
            table.insert(shots, {
                origin,
                hitPosition,
                hitInstance,
            })
        end

        return shots
    end

    local function fireShot(tool, aimPart)
        local muzzle = muzzleOf(tool)
        if not muzzle or not aimPart then
            return false
        end

        local aimPosition = aimPart.Position + aimPart.AssemblyLinearVelocity * aimLead
        local shots = buildShots(muzzle, aimPosition, aimPart, tool)
        if not shots then
            return false
        end

        local ok = pcall(function()
            ShootEvent:FireServer(shots)
        end)
        return ok
    end

    local function aimFire(target)
        local tool = currentTool()
        if not gunToolOnly(tool) then
            return
        end

        local targetCharacter = target.Character
        if not isAlive(targetCharacter) then
            return
        end

        -- never shoot through spawn protection, ours or theirs
        if hasForceField(localPlayer.Character) then
            return
        end
        if skipForceFieldEnabled and hasForceField(targetCharacter) then
            return
        end

        local targetPart = targetCharacter:FindFirstChild(AIM.AimPart)
        if not targetPart then
            return
        end

        if AIM.RequireVisibility then
            local muzzle = muzzleOf(tool)
            if not muzzle then
                return
            end
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances = { localPlayer.Character }
            local result = workspace:Raycast(muzzle.Position, targetPart.Position - muzzle.Position, params)
            if not result or not result.Instance:IsDescendantOf(targetCharacter) then
                return
            end
        end

        fireShot(tool, targetPart)
    end

    local function findTool(name)
        local character = localPlayer.Character
        if character then
            local equipped = character:FindFirstChild(name)
            if equipped and equipped:IsA("Tool") then
                return equipped
            end
        end

        local backpack = GetBackpack()
        if backpack then
            local stored = backpack:FindFirstChild(name)
            if stored and stored:IsA("Tool") then
                return stored
            end
        end

        return nil
    end

    local function equipTool(tool)
        local character = localPlayer.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if not humanoid or not tool or not tool.Parent then
            return false
        end
        if tool.Parent == character then
            return true
        end

        local ok = pcall(function()
            humanoid:EquipTool(tool)
        end)
        return ok
    end

    -- true only when a shot could actually land right now, used to gate gun swaps
    local function canEngage(target)
        if not target or not target.Parent then
            return false
        end

        local targetCharacter = target.Character
        if not isAlive(targetCharacter) then
            return false
        end

        if hasForceField(localPlayer.Character) then
            return false
        end
        if skipForceFieldEnabled and hasForceField(targetCharacter) then
            return false
        end

        local part = targetCharacter:FindFirstChild(AIM.AimPart)
        if not part then
            return false
        end

        local character = localPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not root then
            return false
        end

        if (part.Position - root.Position).Magnitude > AIM.MaxRange then
            return false
        end

        if not forceHitEnabled then
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances = { character }
            local result = workspace:Raycast(root.Position, part.Position - root.Position, params)
            if not result or not result.Instance:IsDescendantOf(targetCharacter) then
                return false
            end
        end

        return true
    end

    -- shotgun burst, then finish with the MP5
    local function instantKill(target, restoreTool)
        -- never touch your loadout unless the shot is actually ready
        if not canEngage(target) then
            return false
        end

        local targetCharacter = target.Character
        if not isAlive(targetCharacter) then
            return false
        end

        local function burst(tool, count, delay)
            for _ = 1, count do
                -- stop the burst when the target dies, or when you die
                if not isAlive(targetCharacter) or not isAliveCharacter(localPlayer.Character) then
                    return
                end
                local part = targetCharacter:FindFirstChild(AIM.AimPart)
                    or targetCharacter:FindFirstChild("HumanoidRootPart")
                if not part then
                    return
                end
                fireShot(tool, part)
                task.wait(delay)
            end
        end

        -- an empty gun cannot kill, so top it up before the burst
        local function ready(tool)
            local ammo = ammoOf(tool)
            return ammo == nil or ammo > 0
        end

        local function ensureLoaded(tool, waitTime)
            if ready(tool) then
                return true
            end
            fireReload()
            task.wait(waitTime)
            return ready(tool)
        end

        local shotgun = findTool("Remington 870")
        if shotgun then
            equipTool(shotgun)
            task.wait(0.12)
            if ensureLoaded(shotgun, 0.5) then
                burst(shotgun, 3, 0.07)
            end
        end

        -- only reach for the MP5 while the target is still hittable
        if isAlive(targetCharacter) and canEngage(target) then
            local mp5 = findTool("MP5")
            if mp5 then
                equipTool(mp5)
                task.wait(0.10)
                if ensureLoaded(mp5, 0.4) then
                    burst(mp5, 14, 0.045)
                end
            end
        end

        if restoreTool and restoreTool.Parent and gunToolOnly(restoreTool) then
            equipTool(restoreTool)
        end
    end

    local function forceReequip(tool)
        local character = localPlayer.Character
        if not character then
            return
        end

        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if not humanoid or not tool then
            return
        end

        local name = tool.Name
        humanoid:UnequipTools()
        task.wait(0.05)

        local backpack = localPlayer:FindFirstChildOfClass("Backpack")
        local fresh = backpack and backpack:FindFirstChild(name)

        if fresh then
            humanoid:EquipTool(fresh)
        elseif tool.Parent then
            humanoid:EquipTool(tool)
        end
    end

    local function reloadCycle(tool)
        local name = tool and tool.Name or nil
        print("[WM] reload " .. tostring(name))

        local ok, err = pcall(function()
            -- let the server settle after the last shot
            task.wait(0.1)
            fireReload()
            task.wait(RELOAD_HOLD)

            local live = currentTool()
            local ammo = live and ammoOf(live)

            -- nothing refilled: swap the tool out and ask again
            if live and gunToolOnly(live) and (ammo == nil or ammo <= 0) then
                forceReequip(live)
                task.wait(0.2)
                fireReload()
                task.wait(1)
            end

            live = currentTool()
            local swap = live
            if not (swap and gunToolOnly(swap)) then
                local backpack = localPlayer:FindFirstChildOfClass("Backpack")
                swap = (backpack and name and backpack:FindFirstChild(name)) or swap
            end
            if swap then
                forceReequip(swap)
            end
        end)

        if not ok then
            warn("[WM] reload cycle error: " .. tostring(err))
        end

        reloadBusy = false
        shotCount = 0
        lastCycle = os.clock()
    end

    local function startCycle(tool)
        if reloadBusy or killBusy then
            return false
        end
        if not gunToolOnly(tool) then
            return false
        end

        reloadBusy = true
        lastCycle = os.clock()
        shotCount = 0
        task.spawn(reloadCycle, tool)
        return true
    end

    -- driven by the real bullet counter, so it cannot drift out of sync
    local function autoReloadStep()
        if reloadBusy or killBusy then
            return
        end
        if not (autoReloadEnabled or infiniteAmmoEnabled) then
            return
        end

        local tool = currentTool()
        if not gunToolOnly(tool) then
            return
        end

        local ammo = ammoOf(tool)
        if ammo == nil or ammo > 0 then
            return
        end

        if os.clock() - lastCycle < AUTO_RELOAD_COOLDOWN then
            return
        end

        lastCycle = os.clock()

        if infiniteAmmoEnabled then
            startCycle(tool)
        else
            fireReload()
        end
    end

    local function onShot()
        if not infiniteAmmoEnabled then
            return
        end
        if reloadBusy or killBusy then
            return
        end

        local tool = currentTool()
        if not gunToolOnly(tool) then
            return
        end

        -- a magazine's worth of shots is per gun, so switching resets the count
        if lastGunName ~= tool.Name then
            lastGunName = tool.Name
            shotCount = 0
        end

        -- real ammo is visible: the watcher reloads the moment it hits zero
        if ammoOf(tool) ~= nil then
            return
        end

        -- hidden ammo: count against the magazine size instead
        shotCount += 1
        if shotCount < reloadThreshold(tool) then
            return
        end

        startCycle(tool)
    end

    local env = getgenv and getgenv() or _G
    print("[WM] hook")

    env.__pl_weapon_manager_shot = onShot

    if not env.__pl_weapon_manager_hooked then
        local okHook = pcall(function()
            local oldNamecall
            oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
                if getnamecallmethod() == "FireServer" and self == ShootEvent then
                    local handler = env.__pl_weapon_manager_shot
                    if handler then
                        handler()
                    end
                end
                return oldNamecall(self, ...)
            end)
        end)

        if okHook then
            env.__pl_weapon_manager_hooked = true
            print("[WM] hook ok")
        else
            warn("[WM] namecall hook failed")
        end
    end

    -- one loop only: a second run of this script disconnects the old loop
    if env.__pl_weapon_manager_heartbeat then
        pcall(function()
            env.__pl_weapon_manager_heartbeat:Disconnect()
        end)
    end

    env.__pl_weapon_manager_heartbeat = RunService.Heartbeat:Connect(function()
        -- the corpse keeps Player.Character set, so nothing runs while you are dead
        if not isAliveCharacter(localPlayer.Character) then
            return
        end

        autoReloadStep()

        if not autoAimEnabled then
            return
        end

        local now = os.clock()
        if now - lastScan < AIM.UpdateRate then
            return
        end
        lastScan = now

        local target = findTarget()
        if not target then
            return
        end

        if instantKillEnabled then
            if killBusy or reloadBusy then
                return
            end
            if now - lastKill < 0.6 then
                return
            end

            -- do not swap guns until the shot is actually ready to land
            if not canEngage(target) then
                return
            end

            killBusy = true
            lastKill = now
            local restore = currentTool()

            task.spawn(function()
                local ok, err = pcall(instantKill, target, restore)
                if not ok then
                    warn("[WM] instant kill error: " .. tostring(err))
                end
                killBusy = false
            end)
            return
        end

        if now - lastAimFire < AIM.FireRate then
            return
        end

        aimFire(target)
        lastAimFire = now
    end)

    local function resetCombatState()
        shotCount = 0
        reloadBusy = false
        killBusy = false
        lastKill = 0
        lastCycle = 0
        lastReload = 0
        currentTarget = nil
        lastGunName = nil
    end

    local function watchCharacter(character)
        resetCombatState()

        local humanoid = character:WaitForChild("Humanoid", 10)
        if humanoid then
            humanoid.Died:Connect(function()
                resetCombatState()
            end)
        end
    end

    localPlayer.CharacterAdded:Connect(watchCharacter)
    if localPlayer.Character then
        task.spawn(watchCharacter, localPlayer.Character)
    end

    General:AddToggle("SilhouetteESP", {
        Text = "Silhouette ESP",
        Default = false,
        Callback = function(value)
            if value then
                EnableESP()
            else
                DisableESP()
            end
        end
    })

    General:AddToggle("AutoAim", {
        Text = "Auto Aim",
        Default = false,
        Callback = function(value)
            autoAimEnabled = value
            if not value then
                currentTarget = nil
            end
        end
    })

    General:AddToggle("InstantKill", {
        Text = "Instant Kill (870 -> MP5)",
        Default = true,
        Callback = function(value)
            instantKillEnabled = value
        end
    })

    General:AddToggle("AutoReload", {
        Text = "Auto Reload",
        Default = true,
        Callback = function(value)
            autoReloadEnabled = value
        end
    })

    General:AddToggle("InfiniteAmmo", {
        Text = "Infinite Ammo",
        Default = false,
        Callback = function(value)
            infiniteAmmoEnabled = value
            shotCount = 0
            lastGunName = nil
            reloadBusy = false
        end
    })

    local SettingsTab = Window:AddTab("Settings")

    local AimSettings = SettingsTab:AddLeftGroupbox("Aim")
    local WeaponSettings = SettingsTab:AddLeftGroupbox("Weapon")
    local MiscSettings = SettingsTab:AddRightGroupbox("Misc")

    AimSettings:AddSlider("AimRange", {
        Text = "Max Aim Distance",
        Default = 2500,
        Min = 50,
        Max = 6000,
        Rounding = 0,
        Suffix = " studs",
        Callback = function(value)
            AIM.MaxRange = value
        end
    })

    AimSettings:AddDropdown("AimPriority", {
        Text = "Target Priority",
        Values = { "Closest", "Lowest Health" },
        Default = 1,
        Callback = function(value)
            AIM.Priority = (value == "Lowest Health") and "health" or "closest"
            currentTarget = nil
        end
    })

    AimSettings:AddToggle("AimSticky", {
        Text = "Sticky Target (Don't Switch)",
        Default = false,
        Callback = function(value)
            AIM.Sticky = value
            currentTarget = nil
        end
    })

    AimSettings:AddSlider("AimScan", {
        Text = "Target Scan Rate",
        Default = 0.10,
        Min = 0.05,
        Max = 1,
        Rounding = 2,
        Suffix = " s",
        Callback = function(value)
            AIM.UpdateRate = value
        end
    })

    AimSettings:AddSlider("AimPace", {
        Text = "Shot Pacing",
        Default = 0.06,
        Min = 0.03,
        Max = 1,
        Rounding = 2,
        Suffix = " s",
        Callback = function(value)
            AIM.FireRate = value
        end
    })

    AimSettings:AddSlider("AimLead", {
        Text = "Movement Prediction",
        Default = 0.12,
        Min = 0,
        Max = 0.4,
        Rounding = 2,
        Suffix = " s",
        Callback = function(value)
            aimLead = value
        end
    })

    AimSettings:AddDropdown("AimPart", {
        Text = "Aim Part",
        Values = { "Head", "Torso", "UpperTorso" },
        Default = 1,
        Callback = function(value)
            if value then
                AIM.AimPart = value
            end
        end
    })

    AimSettings:AddToggle("AimLOS", {
        Text = "Require Line of Sight",
        Default = false,
        Callback = function(value)
            AIM.RequireVisibility = value
        end
    })

    AimSettings:AddToggle("AimForceField", {
        Text = "Skip Forcefield Targets",
        Default = true,
        Callback = function(value)
            skipForceFieldEnabled = value
            currentTarget = nil
        end
    })

    AimSettings:AddToggle("AimForceHit", {
        Text = "Force Hit (Ignore Walls)",
        Default = true,
        Callback = function(value)
            forceHitEnabled = value
        end
    })

    WeaponSettings:AddDropdown("ReloadMode", {
        Text = "Reload Mode",
        Values = { "Full Magazine", "Every N Shots" },
        Default = 1,
        Callback = function(value)
            if value == "Every N Shots" then
                reloadMode = "count"
            else
                reloadMode = "mag"
            end
            shotCount = 0
        end
    })

    WeaponSettings:AddLabel("Mags: 870 = 6, MP5 = 25, AK-47 = 30")

    WeaponSettings:AddLabel("Instant Kill lives on the Main tab.")

    WeaponSettings:AddSlider("ReloadEvery", {
        Text = "Reload Every (N-shots mode)",
        Default = 5,
        Min = 1,
        Max = 30,
        Rounding = 0,
        Suffix = " shots",
        Callback = function(value)
            RELOAD_EVERY = value
            shotCount = 0
        end
    })

    WeaponSettings:AddSlider("ReloadHold", {
        Text = "Reload Hold",
        Default = 3,
        Min = 0,
        Max = 10,
        Rounding = 1,
        Suffix = " s",
        Callback = function(value)
            RELOAD_HOLD = value
        end
    })

    WeaponSettings:AddSlider("PickupTries", {
        Text = "Weapon Pickup Tries",
        Default = 40,
        Min = 10,
        Max = 120,
        Rounding = 0,
        Callback = function(value)
            PICKUP_TRIES = value
        end
    })

    MiscSettings:AddSlider("EspFill", {
        Text = "ESP Fill Transparency",
        Default = 0.55,
        Min = 0,
        Max = 1,
        Rounding = 2,
        Callback = function(value)
            ESP_FILL_TRANSPARENCY = value
            for _, highlight in pairs(ESPObjects) do
                if highlight then
                    highlight.FillTransparency = value
                end
            end
        end
    })

    MiscSettings:AddLabel("RightShift opens and closes this menu.")

    print("[WM] loaded ok")
end

local okRun, runErr = pcall(main)
if not okRun then
    warn("[WM] fatal: " .. tostring(runErr))
end
