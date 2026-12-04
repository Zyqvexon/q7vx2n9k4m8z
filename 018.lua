local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

local environment = getgenv()
if type(environment.__ttk_unload) == "function" then
    pcall(environment.__ttk_unload)
end

local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))()

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Registries = ReplicatedStorage:WaitForChild("Registries")

local BulletController = require(Modules.Client.Controllers.BulletController)
local GunController = require(Modules.Client.Controllers.GunController)
local CameraPOV = require(Modules.Client.CameraPOV)
local SpreadUtil = require(Modules.Shared.SpreadUtil)
local WeaponCartridge = require(Modules.Shared.Weapons.WeaponCartridge)
local Weapons = require(Registries.Weapons)
local BulletDefs = require(Registries.BulletDefs)
local FriendlyFire = require(Modules.Shared.Combat.FriendlyFire)
local Hostility = require(Modules.Shared.Combat.Hostility)
local Penetration = require(Modules.Shared.Penetration)
local DoorLeaf = require(Modules.Shared.DoorLeaf)
local VehicleState = require(Modules.Shared.Vehicles.VehicleState)
local OperatorPresenter = require(Modules.Client.Character.OperatorPresenter)

local okAgent, AgentManager = pcall(require, Modules.Client.Controllers.AgentManager)
local okZombie, ZombieHitClaim = pcall(require, Modules.Client.Controllers.ZombieHitClaim)

local ESP = {
    Enabled = true,
    TeamCheck = true,
    ShowPlayers = true,
    ShowBots = true,
    ShowZombies = true,
    ShowChams = true,
    ShowLabels = true,
    ShowBoxes = true,
    ShowTracers = true,
    MaxDistance = 1200,
    EnemyColor = Color3.fromRGB(255, 75, 75),
    BotColor = Color3.fromRGB(255, 165, 40),
    ZombieColor = Color3.fromRGB(90, 255, 130),
    FillTransparency = 0.82,
    OutlineTransparency = 0.1,
    LabelSize = 12,
    UpdateInterval = 0.06,
}

local Rage = {
    Enabled = true,
    AutoFire = true,
    TeamCheck = true,
    VisibleCheck = true,
    PenetrationCheck = true,
    ZeroSpread = true,
    NoRecoil = true,
    Prediction = true,
    TargetPart = "Head",
    FallbackPart = "UpperTorso",
    TargetPlayers = true,
    TargetBots = true,
    TargetZombies = true,
    MaxDistance = 800,
    MaxTargetsPerTick = 3,
    MinFireDelay = 0.06,
}

environment.TTK_ESP = ESP
environment.TTK_Rage = Rage

local espGui = Instance.new("ScreenGui")
espGui.Name = "TTK_Overlay"
espGui.ResetOnSpawn = false
espGui.IgnoreGuiInset = true
espGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
espGui.DisplayOrder = 20
espGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local anchorCache = setmetatable({}, { __mode = "k" })

local function getAnchorPart(rig)
    if not rig then return nil end

    local cached = anchorCache[rig]
    if cached and cached:IsDescendantOf(rig) then
        return cached
    end

    local head = rig:FindFirstChild("Head")
    if head and head:IsA("BasePart") then
        anchorCache[rig] = head
        return head
    end

    for _, desc in rig:GetDescendants() do
        if desc:IsA("BasePart") and desc:GetAttribute("MercBodyPart") == "Head" then
            anchorCache[rig] = desc
            return desc
        end
    end

    local root = rig:FindFirstChild("HumanoidRootPart") or rig.PrimaryPart
    if root and root:IsA("BasePart") then
        anchorCache[rig] = root
        return root
    end

    local anyPart = rig:FindFirstChildWhichIsA("BasePart", true)
    if anyPart then
        anchorCache[rig] = anyPart
    end
    return anyPart
end

local zombies = {}

for _, child in workspace:GetChildren() do
    if child:IsA("Model") and typeof(child:GetAttribute("ZombieId")) == "number" then
        zombies[child] = true
    end
end

local wsAdded = workspace.ChildAdded:Connect(function(child)
    if child:IsA("Model") and typeof(child:GetAttribute("ZombieId")) == "number" then
        zombies[child] = true
    end
end)

local wsRemoved = workspace.ChildRemoved:Connect(function(child)
    zombies[child] = nil
end)

local overlays = {}
local highlights = {}

local function createOverlay()
    local box = Instance.new("Frame")
    box.Name = "Box"
    box.BackgroundTransparency = 1
    box.BorderSizePixel = 1
    box.BorderColor3 = Color3.new(1, 1, 1)
    box.Visible = false
    box.ZIndex = 10
    box.Parent = espGui

    local tracer = Instance.new("Frame")
    tracer.Name = "Tracer"
    tracer.AnchorPoint = Vector2.new(0.5, 0.5)
    tracer.BorderSizePixel = 0
    tracer.BackgroundColor3 = Color3.new(1, 1, 1)
    tracer.BackgroundTransparency = 0.1
    tracer.Visible = false
    tracer.ZIndex = 9
    tracer.Parent = espGui

    local label = Instance.new("TextLabel")
    label.Name = "TargetInfo"
    label.AnchorPoint = Vector2.new(0.5, 1)
    label.Size = UDim2.fromOffset(190, 15)
    label.BackgroundTransparency = 1
    label.Font = Enum.Font.GothamSemibold
    label.TextSize = ESP.LabelSize
    label.TextColor3 = Color3.new(1, 1, 1)
    label.TextStrokeColor3 = Color3.new(0, 0, 0)
    label.TextStrokeTransparency = 0.15
    label.TextXAlignment = Enum.TextXAlignment.Center
    label.TextTruncate = Enum.TextTruncate.AtEnd
    label.Visible = false
    label.ZIndex = 11
    label.Parent = espGui

    return {
        box = box,
        tracer = tracer,
        label = label,
        lastText = nil,
        lastColor = nil,
    }
end

local function hideOverlay(data)
    if not data then return end
    data.box.Visible = false
    data.tracer.Visible = false
    data.label.Visible = false
end

local function destroyOverlay(data)
    if not data then return end
    pcall(function() data.box:Destroy() end)
    pcall(function() data.tracer:Destroy() end)
    pcall(function() data.label:Destroy() end)
end

local function setTracer(line, from, to, color)
    local delta = to - from
    local length = delta.Magnitude

    if length < 1 then
        line.Visible = false
        return
    end

    line.Position = UDim2.fromOffset((from.X + to.X) * 0.5, (from.Y + to.Y) * 0.5)
    line.Size = UDim2.fromOffset(length, 1)
    line.Rotation = math.deg(math.atan2(delta.Y, delta.X))
    line.BackgroundColor3 = color
    line.Visible = true
end

local function getScreenBounds(rig, camera)
    local ok, boxCFrame, boxSize = pcall(rig.GetBoundingBox, rig)
    if not ok then return nil end

    local minX, minY = math.huge, math.huge
    local maxX, maxY = -math.huge, -math.huge

    for x = -1, 1, 2 do
        for y = -1, 1, 2 do
            for z = -1, 1, 2 do
                local corner = boxCFrame:PointToWorldSpace(Vector3.new(
                    boxSize.X * 0.5 * x,
                    boxSize.Y * 0.5 * y,
                    boxSize.Z * 0.5 * z
                ))
                local point = camera:WorldToViewportPoint(corner)

                if point.Z > 0 then
                    minX = math.min(minX, point.X)
                    minY = math.min(minY, point.Y)
                    maxX = math.max(maxX, point.X)
                    maxY = math.max(maxY, point.Y)
                end
            end
        end
    end

    if minX == math.huge then return nil end

    local viewport = camera.ViewportSize
    if maxX < 0 or maxY < 0 or minX > viewport.X or minY > viewport.Y then
        return nil
    end

    minX = math.clamp(minX - 1, 0, viewport.X)
    minY = math.clamp(minY - 1, 0, viewport.Y)
    maxX = math.clamp(maxX + 1, 0, viewport.X)
    maxY = math.clamp(maxY + 1, 0, viewport.Y)

    if maxX - minX < 2 or maxY - minY < 2 then
        return nil
    end

    return Vector2.new(minX, minY), Vector2.new(maxX, maxY)
end

local function collectTargets()
    local active = {}
    local myTeam = Hostility.TeamOfPlayer(LocalPlayer)
    local mercPlayers = workspace:FindFirstChild("MercPlayers")
    local liveMercs = {}
    local mercByOwner = {}

    if mercPlayers and (ESP.ShowPlayers or ESP.ShowBots) then
        for _, child in mercPlayers:GetChildren() do
            if child:IsA("Model") and child:GetAttribute("Dead") ~= true and OperatorPresenter.IsLiveBody(child) then
                liveMercs[child] = true
                local ownerId = child:GetAttribute("OwnerUserId")
                if typeof(ownerId) == "number" then
                    mercByOwner[ownerId] = child
                end
            end
        end
    end

    if ESP.ShowPlayers then
        for _, player in Players:GetPlayers() do
            if player ~= LocalPlayer then
                local skip = ESP.TeamCheck and not FriendlyFire.Affects("Damage", LocalPlayer, player)
                local character = not skip and player.Character
                local humanoid = character and character:FindFirstChildOfClass("Humanoid")

                if not humanoid or humanoid.Health <= 0 then
                    skip = true
                end

                if not skip then
                    local rig = OperatorPresenter.RigOf(player)

                    if not rig or not rig:IsDescendantOf(workspace) then
                        rig = mercByOwner[player.UserId]
                    end

                    if rig and rig:IsDescendantOf(workspace) then
                        active[rig] = {
                            label = player.Name,
                            hp = math.floor(humanoid.Health + 0.5),
                            color = ESP.EnemyColor,
                        }
                    end
                end
            end
        end
    end

    if ESP.ShowBots and mercPlayers then
        for _, child in mercPlayers:GetChildren() do
            if child:IsA("Model") and liveMercs[child] and not active[child] then
                local ownerId = child:GetAttribute("OwnerUserId")

                if typeof(ownerId) == "number"
                    and ownerId ~= LocalPlayer.UserId
                    and Players:GetPlayerByUserId(ownerId) == nil then
                    local hostile = not ESP.TeamCheck
                        or Hostility.AreTeamsHostile(myTeam, Hostility.TeamOfInstance(child))

                    if hostile then
                        active[child] = {
                            label = child.Name,
                            hp = nil,
                            color = ESP.BotColor,
                        }
                    end
                end
            end
        end
    end

    if ESP.ShowBots
        and okAgent
        and type(AgentManager) == "table"
        and type(AgentManager.AllAgents) == "function" then
        for _, agent in AgentManager.AllAgents() do
            local rig = agent._char2

            if rig
                and rig:IsDescendantOf(workspace)
                and not agent._dead
                and not active[rig]
                and rig:GetAttribute("Dead") ~= true then
                local hostile = not ESP.TeamCheck
                    or Hostility.AreTeamsHostile(myTeam, Hostility.TeamOfInstance(rig))

                if hostile then
                    active[rig] = {
                        label = rig.Name,
                        hp = nil,
                        color = ESP.BotColor,
                    }
                end
            end
        end
    end

    if ESP.ShowZombies
        and okZombie
        and type(ZombieHitClaim) == "table"
        and type(ZombieHitClaim.LiveRig) == "function" then
        for child in zombies do
            if child:IsDescendantOf(workspace) and not active[child] then
                local anchor = getAnchorPart(child)

                if anchor and ZombieHitClaim.LiveRig(anchor) then
                    local humanoid = child:FindFirstChildOfClass("Humanoid")
                    active[child] = {
                        label = "Zombie",
                        hp = humanoid and math.floor(humanoid.Health + 0.5) or nil,
                        color = ESP.ZombieColor,
                    }
                end
            else
                zombies[child] = nil
            end
        end
    end

    return active
end

local espRunning = true
local unloaded = false

local function updateESP()
    if unloaded then return end

    local camera = workspace.CurrentCamera
    if not camera or not ESP.Enabled then
        for _, overlay in overlays do
            hideOverlay(overlay)
        end
        for _, highlight in highlights do
            if highlight.Parent then
                highlight.Enabled = false
            end
        end
        return
    end

    local cameraPosition = camera.CFrame.Position
    local viewport = camera.ViewportSize
    if viewport.X <= 0 or viewport.Y <= 0 then return end

    local active = collectTargets()

    for rig, highlight in highlights do
        if not active[rig] or not rig:IsDescendantOf(workspace) then
            pcall(function() highlight:Destroy() end)
            highlights[rig] = nil
        end
    end

    for rig, overlay in overlays do
        if not active[rig] or not rig:IsDescendantOf(workspace) then
            destroyOverlay(overlay)
            overlays[rig] = nil
        end
    end

    for rig, info in active do
        local anchor = getAnchorPart(rig)
        if not anchor then
            local overlay = overlays[rig]
            if overlay then hideOverlay(overlay) end
            continue
        end

        local offset = anchor.Position - cameraPosition
        local distance = offset.Magnitude
        local inRange = distance <= ESP.MaxDistance
        local highlight = highlights[rig]

        if ESP.ShowChams and inRange then
            if not highlight then
                highlight = Instance.new("Highlight")
                highlight.Name = "TTK_HL"
                highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                highlight.Adornee = rig
                highlight.Parent = espGui
                highlights[rig] = highlight
            end
            if highlight.FillColor ~= info.color then
                highlight.FillColor = info.color
                highlight.OutlineColor = info.color
            end
            if highlight.FillTransparency ~= ESP.FillTransparency then
                highlight.FillTransparency = ESP.FillTransparency
            end
            if highlight.OutlineTransparency ~= ESP.OutlineTransparency then
                highlight.OutlineTransparency = ESP.OutlineTransparency
            end
            highlight.Enabled = true
        elseif highlight then
            highlight.Enabled = false
        end

        if not inRange then
            local overlay = overlays[rig]
            if overlay then hideOverlay(overlay) end
            continue
        end

        local overlay = overlays[rig]
        if not overlay then
            overlay = createOverlay()
            overlays[rig] = overlay
        end

        local minPoint, maxPoint = getScreenBounds(rig, camera)
        if not minPoint then
            hideOverlay(overlay)
            continue
        end

        local width = maxPoint.X - minPoint.X
        local height = maxPoint.Y - minPoint.Y
        local centerX = (minPoint.X + maxPoint.X) * 0.5

        if overlay.lastColor ~= info.color then
            overlay.box.BorderColor3 = info.color
            overlay.label.TextColor3 = info.color
            overlay.lastColor = info.color
        end

        if ESP.ShowBoxes then
            overlay.box.Position = UDim2.fromOffset(minPoint.X, minPoint.Y)
            overlay.box.Size = UDim2.fromOffset(width, height)
            overlay.box.Visible = true
        else
            overlay.box.Visible = false
        end

        if ESP.ShowTracers then
            setTracer(
                overlay.tracer,
                Vector2.new(viewport.X * 0.5, viewport.Y - 3),
                Vector2.new(centerX, maxPoint.Y),
                info.color
            )
        else
            overlay.tracer.Visible = false
        end

        if ESP.ShowLabels then
            local health = info.hp and ("  " .. tostring(info.hp) .. " HP") or ""
            local text = info.label .. health .. "  " .. tostring(math.floor(distance + 0.5)) .. " studs"
            if overlay.lastText ~= text then
                overlay.label.Text = text
                overlay.lastText = text
            end
            overlay.label.Position = UDim2.fromOffset(centerX, math.max(minPoint.Y - 2, 14))
            overlay.label.Visible = true
        else
            overlay.label.Visible = false
        end
    end
end

task.spawn(function()
    while espRunning and not unloaded do
        local ok = pcall(updateESP)
        if not ok then
            for _, overlay in overlays do
                hideOverlay(overlay)
            end
            for _, highlight in highlights do
                if highlight.Parent then
                    highlight.Enabled = false
                end
            end
        end

        local interval = tonumber(ESP.UpdateInterval) or 0.06
        task.wait(math.clamp(interval, 0.05, 0.25))
    end
end)

local sharedRayParams = RaycastParams.new()
sharedRayParams.FilterType = Enum.RaycastFilterType.Exclude

local function resolveGlassPart(part)
    local current = part

    for _ = 1, 4 do
        if current
            and current:IsA("BasePart")
            and (CollectionService:HasTag(current, "Glass") or CollectionService:HasTag(current, "Glass_Fragile")) then
            return current
        end

        if not current then break end
        current = current.Parent
    end

    return nil
end

local function isSolidObstruction(instance)
    if not instance then return false end

    local model = instance:FindFirstAncestorOfClass("Model")
    if model and Players:GetPlayerFromCharacter(model) then
        return false
    end

    local current = instance.Parent
    while current and current ~= workspace do
        if current:IsA("Model") and current:GetAttribute("OwnerUserId") ~= nil then
            return false
        end
        current = current.Parent
    end

    return resolveGlassPart(instance) == nil
end

local function resolveMuzzle(eyePos, muzzleCF, rayParams)
    if not muzzleCF then return eyePos end

    local position = muzzleCF.Position
    local delta = position - eyePos

    if delta.Magnitude > 0.001 and workspace:Raycast(eyePos, delta, rayParams) ~= nil then
        return (muzzleCF * CFrame.new(0, 0, 1.5)).Position
    end

    return position
end

local function simHeadSight(eyePos, muzzlePos, direction, rayParams)
    local unit = if direction.Magnitude > 1e-4 then direction.Unit else Vector3.new(0, 0, -1)
    local hit1 = workspace:Raycast(muzzlePos, unit * 8, rayParams)
    local distance = if hit1 then math.max(hit1.Distance - 0.05, 0) else 8
    local toEnd = muzzlePos + unit * distance - eyePos

    if toEnd.Magnitude > 0.001 then
        local hit2 = workspace:Raycast(eyePos, toEnd, rayParams)
        if hit2 and isSolidObstruction(hit2.Instance) then
            return eyePos, toEnd.Unit
        end
    end

    return muzzlePos, direction
end

local function solvePassedDirForEye(eyePos, muzzlePos, targetPos)
    local desired = targetPos - eyePos
    if desired.Magnitude < 1e-4 then return nil end

    local unit = desired.Unit
    local delta = eyePos - muzzlePos
    local b = delta:Dot(unit)
    local c = delta:Dot(delta) - 64
    local discriminant = b * b - c

    if discriminant < 0 then return unit end

    local t = -b + math.sqrt(discriminant)
    if t <= 0 then return unit end

    local endPoint = eyePos + unit * t
    local direction = endPoint - muzzlePos
    if direction.Magnitude < 1e-4 then return unit end

    return direction.Unit
end

local cachedExclude = {}
local cachedExcludeAt = 0

local function getBaseExclude()
    local now = os.clock()

    if now - cachedExcludeAt < 0.25 and #cachedExclude > 0 then
        return cachedExclude
    end

    cachedExcludeAt = now
    local list = {}

    for _, player in Players:GetPlayers() do
        if player.Character then
            table.insert(list, player.Character)
        end
    end

    for _, name in { "MercPlayers", "Ignore", "_CosmeticProjectiles", "ServerMercs", "MercPuppets", "MockPlayers" } do
        local child = workspace:FindFirstChild(name)
        if child then
            table.insert(list, child)
        end
    end

    local camera = workspace.CurrentCamera
    if camera then
        table.insert(list, camera)
    end

    local activeMap = workspace:FindFirstChild("ActiveMap") or workspace:FindFirstChild("Map")
    if activeMap then
        local touchables = activeMap:FindFirstChild("Touchables")
        if touchables then table.insert(list, touchables) end

        local ignore = activeMap:FindFirstChild("Ignore")
        if ignore then table.insert(list, ignore) end
    end

    if LocalPlayer then
        local vehicleAttribute = LocalPlayer:GetAttribute(VehicleState.PLAYER_VEHICLE_ATTR)

        if typeof(vehicleAttribute) == "string" and vehicleAttribute ~= "" then
            local vehicle = VehicleState.Find(vehicleAttribute)
            if vehicle then
                table.insert(list, vehicle)
            end
        end
    end

    cachedExclude = list
    return list
end

local function isLineClear(origin, targetPos, targetRig, weaponSpec, bulletDef)
    local exclude = table.clone(getBaseExclude())

    if targetRig and not table.find(exclude, targetRig) then
        table.insert(exclude, targetRig)
    end

    sharedRayParams.FilterDescendantsInstances = exclude

    local allowDoor = Rage.PenetrationCheck
        and weaponSpec
        and (not bulletDef or (bulletDef.Speed or 0) <= 0)
    local penetrationState = if allowDoor then Penetration.NewState(weaponSpec) else nil
    local currentOrigin = origin
    local direction = targetPos - origin

    if direction.Magnitude <= 0.05 then return true end
    local unit = direction.Unit

    for _ = 1, 10 do
        local remaining = (targetPos - currentOrigin).Magnitude
        if remaining <= 0.05 then return true end

        local hit = workspace:Raycast(currentOrigin, unit * remaining, sharedRayParams)
        if not hit then return true end

        local glass = resolveGlassPart(hit.Instance)
        if glass then
            if not table.find(exclude, glass) then
                table.insert(exclude, glass)
                sharedRayParams.FilterDescendantsInstances = exclude
            end
            currentOrigin = hit.Position + unit * 0.05
        else
            local door = DoorLeaf.Find(hit.Instance)
            local doorInfo = door and DoorLeaf.Of(door)

            if doorInfo
                and table.find(doorInfo.parts, hit.Instance)
                and penetrationState
                and Penetration.PassDoor(penetrationState) then
                for _, doorPart in doorInfo.parts do
                    if not table.find(exclude, doorPart) then
                        table.insert(exclude, doorPart)
                    end
                end

                sharedRayParams.FilterDescendantsInstances = exclude
                currentOrigin = hit.Position + unit * 0.05
            else
                return false
            end
        end
    end

    return false
end

local hitZoneCache = setmetatable({}, { __mode = "k" })

local function findHitZones(rig, preferred, fallback)
    local cached = hitZoneCache[rig]

    if cached and cached.pref == preferred and cached.fall == fallback and cached.p1 then
        local first, second = cached.p1, cached.p2

        if first:IsDescendantOf(rig) and (not second or second:IsDescendantOf(rig)) then
            return first, second
        end
    end

    local preferredPart, fallbackPart, anyPart

    for _, desc in rig:GetDescendants() do
        if desc:IsA("BasePart") and desc.CanQuery then
            local bodyPart = desc:GetAttribute("MercBodyPart")

            if typeof(bodyPart) == "string" then
                if bodyPart == preferred then
                    preferredPart = desc
                elseif fallback and bodyPart == fallback and not fallbackPart then
                    fallbackPart = desc
                elseif not anyPart then
                    anyPart = desc
                end
            end
        end
    end

    local first = preferredPart or fallbackPart or anyPart
    local second = if preferredPart then (fallbackPart or anyPart) else nil

    hitZoneCache[rig] = {
        pref = preferred,
        fall = fallback,
        p1 = first,
        p2 = second,
    }

    return first, second
end

local function getRigVelocity(player, rig, part)
    if player and player.Character then
        local root = player.Character:FindFirstChild("HumanoidRootPart")
        if root and root:IsA("BasePart") then
            return root.AssemblyLinearVelocity
        end
    end

    if rig then
        local root = rig:FindFirstChild("HumanoidRootPart") or rig.PrimaryPart
        if root and root:IsA("BasePart") and not root.Anchored then
            return root.AssemblyLinearVelocity
        end
    end

    if part and not part.Anchored then
        return part.AssemblyLinearVelocity
    end

    return Vector3.zero
end

local function collectCandidates()
    local out = {}
    local seenRigs = {}
    local myTeam = Hostility.TeamOfPlayer(LocalPlayer)
    local mercPlayers = workspace:FindFirstChild("MercPlayers")
    local mercByOwner = {}

    if Rage.TargetPlayers and mercPlayers then
        for _, child in mercPlayers:GetChildren() do
            if child:IsA("Model")
                and child:GetAttribute("Dead") ~= true
                and OperatorPresenter.IsLiveBody(child) then
                local ownerId = child:GetAttribute("OwnerUserId")
                if typeof(ownerId) == "number" then
                    mercByOwner[ownerId] = child
                end
            end
        end
    end

    if Rage.TargetPlayers then
        for _, player in Players:GetPlayers() do
            if player ~= LocalPlayer then
                local skip = false

                if player:GetAttribute("SpawnProtected") == true or player:GetAttribute("Godmode") == true then
                    skip = true
                end

                if not skip and Rage.TeamCheck and not FriendlyFire.Affects("Damage", LocalPlayer, player) then
                    skip = true
                end

                local character = not skip and player.Character
                local humanoid = character and character:FindFirstChildOfClass("Humanoid")

                if not humanoid or humanoid.Health <= 0 then
                    skip = true
                end

                if not skip then
                    local rig = OperatorPresenter.RigOf(player)

                    if not rig or not rig:IsDescendantOf(workspace) then
                        rig = mercByOwner[player.UserId]
                    end

                    if rig and rig:IsDescendantOf(workspace) and not seenRigs[rig] then
                        local part, altPart = findHitZones(rig, Rage.TargetPart, Rage.FallbackPart)

                        if part then
                            seenRigs[rig] = true
                            table.insert(out, {
                                part = part,
                                altPart = altPart,
                                rig = rig,
                                player = player,
                                velocity = getRigVelocity(player, rig, part),
                            })
                        end
                    end
                end
            end
        end
    end

    if Rage.TargetBots and mercPlayers then
        for _, child in mercPlayers:GetChildren() do
            if child:IsA("Model")
                and not seenRigs[child]
                and child:GetAttribute("Dead") ~= true
                and OperatorPresenter.IsLiveBody(child) then
                local ownerId = child:GetAttribute("OwnerUserId")

                if typeof(ownerId) == "number"
                    and ownerId ~= LocalPlayer.UserId
                    and Players:GetPlayerByUserId(ownerId) == nil then
                    local hostile = not Rage.TeamCheck
                        or Hostility.AreTeamsHostile(myTeam, Hostility.TeamOfInstance(child))

                    if hostile then
                        local part, altPart = findHitZones(child, Rage.TargetPart, Rage.FallbackPart)

                        if part then
                            seenRigs[child] = true
                            table.insert(out, {
                                part = part,
                                altPart = altPart,
                                rig = child,
                                player = nil,
                                velocity = getRigVelocity(nil, child, part),
                            })
                        end
                    end
                end
            end
        end
    end

    if Rage.TargetBots
        and okAgent
        and type(AgentManager) == "table"
        and type(AgentManager.AllAgents) == "function" then
        for _, agent in AgentManager.AllAgents() do
            local rig = agent._char2

            if rig
                and rig:IsDescendantOf(workspace)
                and not agent._dead
                and not seenRigs[rig]
                and rig:GetAttribute("Dead") ~= true then
                local hostile = not Rage.TeamCheck
                    or Hostility.AreTeamsHostile(myTeam, Hostility.TeamOfInstance(rig))

                if hostile then
                    local part, altPart = findHitZones(rig, Rage.TargetPart, Rage.FallbackPart)

                    if part then
                        seenRigs[rig] = true
                        table.insert(out, {
                            part = part,
                            altPart = altPart,
                            rig = rig,
                            player = nil,
                            velocity = agent.Velocity or getRigVelocity(nil, rig, part),
                        })
                    end
                end
            end
        end
    end

    if Rage.TargetZombies
        and okZombie
        and type(ZombieHitClaim) == "table"
        and type(ZombieHitClaim.LiveRig) == "function" then
        for _, child in workspace:GetChildren() do
            if child:IsA("Model")
                and typeof(child:GetAttribute("ZombieId")) == "number"
                and not seenRigs[child] then
                local part = child:FindFirstChild(Rage.TargetPart)
                    or child:FindFirstChild(Rage.FallbackPart)
                    or child:FindFirstChild("Head")

                if part and part:IsA("BasePart") and ZombieHitClaim.LiveRig(part) then
                    seenRigs[child] = true
                    table.insert(out, {
                        part = part,
                        rig = child,
                        player = nil,
                        velocity = getRigVelocity(nil, child, part),
                    })
                end
            end
        end
    end

    return out
end

local function solveAimPosition(origin, targetPos, targetVelocity, bulletDef)
    if not Rage.Prediction or not bulletDef or (bulletDef.Speed or 0) <= 0 then
        return targetPos
    end

    local speed = bulletDef.Speed
    local acceleration = bulletDef.Acceleration or Vector3.zero
    local timeToTarget = (targetPos - origin).Magnitude / speed

    for _ = 1, 5 do
        local predicted = targetPos + targetVelocity * timeToTarget
            - acceleration * (0.5 * timeToTarget * timeToTarget)
        timeToTarget = (predicted - origin).Magnitude / speed
    end

    return targetPos + targetVelocity * timeToTarget
        - acceleration * (0.5 * timeToTarget * timeToTarget)
end

local function tryPartForEntry(origin, maxDistance, part, entry, weaponSpec, bulletDef)
    if not part then return nil, math.huge end

    local position = part.Position
    local worldDistance = (position - origin).Magnitude

    if worldDistance > maxDistance then
        return nil, math.huge
    end

    if Rage.VisibleCheck and not isLineClear(origin, position, entry.rig, weaponSpec, bulletDef) then
        return nil, math.huge
    end

    return part, worldDistance
end

local function collectValidTargets(origin, weaponSpec, bulletDef)
    local maxDistance = math.min(
        (bulletDef and bulletDef.MaxDistance) or Rage.MaxDistance,
        Rage.MaxDistance
    )
    local valid = {}

    for _, entry in collectCandidates() do
        local chosenPart, score = tryPartForEntry(
            origin,
            maxDistance,
            entry.part,
            entry,
            weaponSpec,
            bulletDef
        )

        if not chosenPart and entry.altPart then
            chosenPart, score = tryPartForEntry(
                origin,
                maxDistance,
                entry.altPart,
                entry,
                weaponSpec,
                bulletDef
            )
        end

        if chosenPart then
            table.insert(valid, {
                part = chosenPart,
                rig = entry.rig,
                player = entry.player,
                velocity = entry.velocity,
                score = score,
            })
        end
    end

    table.sort(valid, function(a, b)
        return a.score < b.score
    end)

    return valid
end

local function computeDirForTarget(target, eyePos, muzzlePos, rayParams, bulletDef)
    local aimPos = solveAimPosition(muzzlePos, target.part.Position, target.velocity, bulletDef)
    local directDir = aimPos - muzzlePos

    if directDir.Magnitude < 1e-4 then
        return nil
    end

    local directUnit = directDir.Unit
    local realOrigin = simHeadSight(eyePos, muzzlePos, directUnit, rayParams)

    if realOrigin == eyePos then
        local aimPosEye = solveAimPosition(eyePos, target.part.Position, target.velocity, bulletDef)
        local passed = solvePassedDirForEye(eyePos, muzzlePos, aimPosEye)
        if passed then return passed end
    end

    return directUnit
end

local function computeRageDirections(weaponId, eyePos, fireDir, muzzleCFrame, maxTargets)
    local weaponSpec = WeaponCartridge.SpecFor(LocalPlayer, weaponId)

    if not weaponSpec or weaponSpec.CastMode == "Melee" or not weaponSpec.Projectile then
        return {}
    end

    local bulletDef = BulletDefs[weaponSpec.Projectile]
    if not bulletDef or bulletDef.GrenadeLaunch then
        return {}
    end

    local rayParams = BulletController.ProjectileParams(LocalPlayer)
    local muzzlePos = resolveMuzzle(eyePos, muzzleCFrame, rayParams)
    local targets = collectValidTargets(muzzlePos, weaponSpec, bulletDef)

    if #targets == 0 and (muzzlePos - eyePos).Magnitude > 0.05 then
        targets = collectValidTargets(eyePos, weaponSpec, bulletDef)
    end

    local directions = {}
    local limit = if maxTargets and maxTargets > 0 then math.min(maxTargets, #targets) else #targets

    for i = 1, limit do
        local direction = computeDirForTarget(targets[i], eyePos, muzzlePos, rayParams, bulletDef)
        if direction then
            table.insert(directions, direction)
        end
    end

    return directions
end

local hookedFns = {}

local function safeHook(fn, replacement)
    if type(fn) ~= "function" or type(hookfunction) ~= "function" then
        return nil
    end

    if type(isfunctionhooked) == "function" and type(restorefunction) == "function" then
        local checkOk, hooked = pcall(isfunctionhooked, fn)
        if checkOk and hooked then
            pcall(restorefunction, fn)
        end
    end

    local ok, original = pcall(hookfunction, fn, replacement)
    if not ok or type(original) ~= "function" then
        return nil
    end

    table.insert(hookedFns, fn)
    return original
end

local rageShotDepth = 0
local lockedActive = false

local origRandomCone
origRandomCone = safeHook(SpreadUtil.RandomConeDirection, function(direction, degrees)
    if rageShotDepth > 0 and Rage.ZeroSpread and lockedActive then
        return direction.Unit
    end
    return origRandomCone(direction, degrees)
end)

if type(GunController.ApplyRecoil) == "function" then
    local origApplyRecoil
    origApplyRecoil = safeHook(GunController.ApplyRecoil, function(...)
        if Rage.Enabled and Rage.NoRecoil then
            return
        end
        return origApplyRecoil(...)
    end)
end

if type(GunController._FireScriptedRecoil) == "function" then
    local origScriptedRecoil
    origScriptedRecoil = safeHook(GunController._FireScriptedRecoil, function(...)
        if Rage.Enabled and Rage.NoRecoil then
            return
        end
        return origScriptedRecoil(...)
    end)
end

local origDischarge
origDischarge = safeHook(BulletController.Discharge, function(self, weaponId, eyePos, fireDir, muzzleCFrame)
    if not Rage.Enabled then
        return origDischarge(self, weaponId, eyePos, fireDir, muzzleCFrame)
    end

    local ok, directions = pcall(
        computeRageDirections,
        weaponId,
        eyePos,
        fireDir,
        muzzleCFrame,
        1
    )
    local newDirection = ok and directions and directions[1]

    if newDirection then
        rageShotDepth += 1
        lockedActive = true
        local runOk, err = pcall(
            origDischarge,
            self,
            weaponId,
            eyePos,
            newDirection,
            muzzleCFrame
        )
        lockedActive = false
        rageShotDepth -= 1

        if not runOk then
            error(err)
        end

        return
    end

    return origDischarge(self, weaponId, eyePos, fireDir, muzzleCFrame)
end)

local nextAutoShotAt = 0

local hbConn = RunService.Heartbeat:Connect(function()
    if unloaded or not Rage.Enabled or not Rage.AutoFire or not origDischarge then
        return
    end

    local character = LocalPlayer and LocalPlayer.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")

    if not humanoid or humanoid.Health <= 0 then
        return
    end

    local weaponId = LocalPlayer:GetAttribute("CurrentWeapon")
    if typeof(weaponId) ~= "string" or weaponId == "" then
        return
    end

    local weaponDef = Weapons[weaponId]
    local fireRate = (weaponDef and weaponDef.FireRate) or 600
    local delaySec = math.max(Rage.MinFireDelay, 60 / math.max(fireRate, 60))
    local now = os.clock()

    if now < nextAutoShotAt then
        return
    end

    local okEye, eyePos = pcall(CameraPOV.GetEyePosition)
    if not okEye or typeof(eyePos) ~= "Vector3" then
        return
    end

    local okMuzzle, muzzleCF = pcall(function()
        return GunController:GetActiveProjectileMuzzleWorldCFrame()
    end)
    local validMuzzle = if okMuzzle and typeof(muzzleCF) == "CFrame" then muzzleCF else nil

    local okDirections, directions = pcall(
        computeRageDirections,
        weaponId,
        eyePos,
        Vector3.new(0, 0, -1),
        validMuzzle,
        Rage.MaxTargetsPerTick
    )

    if okDirections and type(directions) == "table" and #directions > 0 then
        nextAutoShotAt = now + delaySec
        rageShotDepth += 1
        lockedActive = true

        for _, direction in directions do
            pcall(origDischarge, BulletController, weaponId, eyePos, direction, validMuzzle)
        end

        lockedActive = false
        rageShotDepth -= 1
    end
end)

local window = Rayfield:CreateWindow({
    name = "TTK",
    sidebarLayout = true,
    theme = "cobalt",
})

local mainTab = window:CreateTab({ name = "Main" })

mainTab:CreateSection({ name = "Combat" })

mainTab:CreateToggle({
    name = "Rage Bot",
    flag = "RageBot",
    value = Rage.Enabled,
    callback = function(value)
        Rage.Enabled = value
    end,
})

mainTab:CreateSection({ name = "Visuals" })

mainTab:CreateToggle({
    name = "Enable ESP",
    flag = "EnableESP",
    value = ESP.Enabled,
    callback = function(value)
        ESP.Enabled = value

        if not value then
            for _, overlay in overlays do
                hideOverlay(overlay)
            end

            for _, highlight in highlights do
                highlight.Enabled = false
            end
        end
    end,
})


local function unloadTTK()
    if unloaded then return end
    unloaded = true
    espRunning = false

    if wsAdded then
        pcall(function()
            wsAdded:Disconnect()
        end)
    end

    if wsRemoved then
        pcall(function()
            wsRemoved:Disconnect()
        end)
    end

    if hbConn then
        pcall(function()
            hbConn:Disconnect()
        end)
    end

    for _, highlight in highlights do
        pcall(function()
            highlight:Destroy()
        end)
    end
    highlights = {}

    for _, overlay in overlays do
        destroyOverlay(overlay)
    end
    overlays = {}

    if espGui then
        pcall(function()
            espGui:Destroy()
        end)
    end

    for i = #hookedFns, 1, -1 do
        local fn = hookedFns[i]
        if type(restorefunction) == "function" then
            local shouldRestore = true
            if type(isfunctionhooked) == "function" then
                local checkOk, hooked = pcall(isfunctionhooked, fn)
                shouldRestore = not checkOk or hooked == true
            end
            if shouldRestore then
                pcall(restorefunction, fn)
            end
        end

        hookedFns[i] = nil
    end

    pcall(function()
        window:Unload()
    end)

    table.clear(zombies)
    table.clear(anchorCache)
    table.clear(hitZoneCache)

    if environment.TTK_ESP == ESP then
        environment.TTK_ESP = nil
    end
    if environment.TTK_Rage == Rage then
        environment.TTK_Rage = nil
    end
    if environment.__ttk_unload == unloadTTK then
        environment.__ttk_unload = nil
    end
end

environment.__ttk_unload = unloadTTK
