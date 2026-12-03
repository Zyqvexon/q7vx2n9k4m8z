--[[
    SKY HUB
    Owner: LUCAC
    ────────────────────────────
    • Premium Auto Hunt script
    • Modern UI with pill toggles
    • Smooth animations
    • Responsive Android + PC
    Toggle: RightShift  |  round button
]]
local env = (getgenv and getgenv()) or _G
if env.CW_Unload then pcall(env.CW_Unload) end
if _G.CW_Menu then pcall(function() _G.CW_Menu:Destroy() end) end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local GuiService = game:GetService("GuiService")
local CollectionService = game:GetService("CollectionService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

do
    local old = PlayerGui:FindFirstChild("CW_Toggle")
    if old then old:Destroy() end
end

local VERSION = "v1.0"
local Running = true
local Conns = {}
local function track(c) Conns[#Conns + 1] = c; return c end

-- ========== CONFIG ==========
local Config = {
    AutoHunt = false,
    AutoZone = true,
    AutoShoot = true,
    DirectShot = true,
    PreferBest = true,
    AutoAim = true,
    MaxAngle = 60,
    MaxRange = true,
    SendShotFx = true,
    ExtraDelay = 1,
    SwitchAfter = 8,
    NoAnimation = true,
    SkipIntro = true,

    SkipTiers = {},
    SkipSpecial = false,
    SkipUnknownTier = false,

    AutoBoost = false,
    BoostDelay = 3,

    AutoSwitchZone = true,  -- tự chuyển zone khi hết thời gian empty
    ProtectRare = true,     -- không chuyển zone nếu còn pet xịn trong zone
    RareTopN = 3,           -- top N tier được coi là "xịn"
}

-- ========== MODULE LOADER ==========
local ClientFolder = LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("Client", 10)
local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
local Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)

local function safeReq(parent, name)
    if not parent then return nil end
    local m = parent:FindFirstChild(name, true)
    if not m or not m:IsA("ModuleScript") then return nil end
    local ok, r = pcall(require, m)
    return ok and r or nil
end

local ShotCutscene_m = safeReq(ClientFolder, "ShotCutscene")
local ScreenFade_m   = safeReq(ClientFolder, "ScreenFade")
local CatchPopup_m   = safeReq(ClientFolder, "CatchPopup")
local Scope_m        = safeReq(ClientFolder, "Scope")
local Eggs_m         = safeReq(Shared, "Eggs")
local Herd_m         = safeReq(Shared, "Herd")
local GunVisuals_m   = safeReq(Shared, "GunVisuals")
local ScopeReach_m   = safeReq(Shared, "ScopeReach")

local HerdShoot = Remotes and Remotes:FindFirstChild("HerdShoot")
local HerdKill  = Remotes and Remotes:FindFirstChild("HerdKill")
local ShotFx    = Remotes and Remotes:FindFirstChild("ShotFx")
local ScopeUse  = Remotes and Remotes:FindFirstChild("ScopeUse")
local ScopeCfg  = GunVisuals_m and GunVisuals_m.Scope
local ZoneCfg   = ScopeCfg and ScopeCfg.Zone

local missing = {}
local TOTAL_MODULES = 9
for name, mod in { ShotCutscene = ShotCutscene_m, ScreenFade = ScreenFade_m, Scope = Scope_m,
                   Eggs = Eggs_m, Herd = Herd_m, ScopeReach = ScopeReach_m,
                   HerdShoot = HerdShoot, HerdKill = HerdKill, ScopeUse = ScopeUse } do
    if not mod then table.insert(missing, name) end
end
if #missing > 0 then warn("[CW] Not found: " .. table.concat(missing, ", ")) end

-- ========== HOOKS ==========
local Orig = env.CW_Orig or {}
env.CW_Orig = Orig
local Hooks = {}

local function hook(tbl, key, id, makeWrapper)
    if type(tbl) ~= "table" then return end
    if Orig[id] == nil then Orig[id] = tbl[key] end
    local orig = Orig[id]
    if type(orig) ~= "function" then return end
    tbl[key] = makeWrapper(orig)
    Hooks[#Hooks + 1] = { tbl = tbl, key = key, id = id }
end

hook(ShotCutscene_m, "play", "ShotCutscene.play", function(orig)
    return function(t, ...)
        if Config.NoAnimation then
            if type(t) == "table" and typeof(t.model) == "Instance" then
                task.defer(function() pcall(function() t.model:Destroy() end) end)
            end
            return
        end
        return orig(t, ...)
    end
end)

hook(ShotCutscene_m, "intro", "ShotCutscene.intro", function(orig)
    return function(...)
        if Config.NoAnimation and Config.SkipIntro then return end
        return orig(...)
    end
end)

for _, name in { "toBlack", "clear" } do
    if ScreenFade_m then
        hook(ScreenFade_m, name, "ScreenFade." .. name, function(orig)
            return function(...)
                if Config.NoAnimation then return end
                return orig(...)
            end
        end)
    end
end

hook(CatchPopup_m, "show", "CatchPopup.show", function(orig)
    return function(...)
        if Config.NoAnimation then return end
        return orig(...)
    end
end)

if Scope_m and type(Scope_m.enter) == "function" then
    hook(Scope_m, "enter", "Scope.enter", function(orig)
        return function(...)
            if Config.NoAnimation then return end
            return orig(...)
        end
    end)
end

local function applyZoneTiming(on)
    if not ZoneCfg then return end
    if on then
        ZoneCfg.EnterTime = 0
        ZoneCfg.ExitTime = 0
    else
        -- restore if needed (kept simple)
    end
end

-- ========== STATS ==========
local Stats = {
    kills = 0,
    last = "",
    byTier = {},
    history = {},
    state = "idle",
    target = nil,
    targetTier = "?",
    onKill = nil,
}

-- ========== ANIMAL HELPERS ==========
local special, weightOf, tierCache, scoreCache = {}, {}, {}, {}

if Eggs_m then
    if Eggs_m.Special then
        for k in Eggs_m.Special do special[k] = true end
    end
    if Eggs_m.Weight then
        for k, v in Eggs_m.Weight do weightOf[k] = v end
    end
end

local function animalTierOf(name)
    if tierCache[name] then return tierCache[name] end
    local t = "?"
    if Eggs_m and Eggs_m.Tier then
        t = Eggs_m.Tier[name] or "?"
    end
    tierCache[name] = t
    return t
end

local function animalScore(name)
    if scoreCache[name] then return scoreCache[name] end
    local tier = 0
    if Eggs_m and Eggs_m.TierRank then
        tier = Eggs_m.TierRank[animalTierOf(name)] or 0
    end
    local sp = special[name] and 1 or 0
    local w  = weightOf[name]
    if not w or w <= 0 then w = 0.001 end
    local rarity = math.min(1 / w, 900000)
    local s = sp * 1e9 + tier * 1e6 + rarity
    scoreCache[name] = s
    return s
end

if HerdKill then
    track(HerdKill.OnClientEvent:Connect(function(_, killer, name, scale, mutation)
        if killer == LocalPlayer.UserId then
            local nm = tostring(name)
            local tier = animalTierOf(nm)
            Stats.kills += 1
            Stats.last = nm .. (type(scale) == "number" and (" x" .. scale) or "")
                .. (type(mutation) == "string" and (" " .. mutation) or "")
            Stats.byTier[tier] = (Stats.byTier[tier] or 0) + 1
            local entry = {
                name = nm, tier = tier, special = special[nm] == true,
                scale = type(scale) == "number" and scale or nil,
                mutation = type(mutation) == "string" and mutation or nil,
                t = os.clock(),
            }
            table.insert(Stats.history, 1, entry)
            if #Stats.history > 20 then table.remove(Stats.history) end
            if Stats.onKill then pcall(Stats.onKill, entry) end
        end
    end))
end

local tierList = {}
do
    local seen = {}
    local function addTier(name, rank)
        if type(name) ~= "string" or seen[name] then return end
        seen[name] = true
        tierList[#tierList + 1] = { name = name, rank = rank or 0 }
    end
    if Eggs_m and Eggs_m.TierRank then
        for name, rank in Eggs_m.TierRank do
            if type(name) == "string" and type(rank) == "number" then
                addTier(name, rank)
            end
        end
    end
    table.sort(tierList, function(a, b)
        if a.rank ~= b.rank then return a.rank > b.rank end
        return a.name < b.name
    end)
end

local function passesFilter(name)
    local tier = animalTierOf(name)
    if tier == "?" and Config.SkipUnknownTier then return false end
    if Config.SkipTiers[tier] then return false end
    if Config.SkipSpecial and special[name] then return false end
    return true
end

local function allTiersSkipped()
    if #tierList == 0 then return false end
    for _, t in tierList do
        if not Config.SkipTiers[t.name] then return false end
    end
    return true
end

-- ========== ZONE / TARGET / SHOOT (restored from original) ==========
local shotCooldown = (Herd_m and tonumber(Herd_m.ShotCooldown)) or 0.3
local RETRY = 1.2
local shotAt = {}
Stats.skipped = 0
Stats.shots = 0
Stats.edge = "?"

local function zoneHeight() return (ZoneCfg and ZoneCfg.Height) or 20 end

local function zoneUnder(pos)
    for _, z in CollectionService:GetTagged("ScopeZone") do
        if z:IsA("BasePart") and z:IsDescendantOf(workspace) then
            local p = z.CFrame:PointToObjectSpace(pos)
            local h = z.Size / 2
            if math.abs(p.X) <= h.X and math.abs(p.Z) <= h.Z and p.Y >= -h.Y and p.Y <= h.Y + zoneHeight() then
                return z
            end
        end
    end
    return nil
end

local function zoneFacing(z)
    local f = z:GetAttribute("ScopeFacing")
    if typeof(f) ~= "Vector3" then f = z.CFrame.LookVector end
    f = Vector3.new(f.X, 0, f.Z)
    return f.Magnitude > 0.001 and f.Unit or Vector3.new(0, 0, 1)
end

local function zoneTop(z) return (z.CFrame * CFrame.new(0, z.Size.Y / 2, 0)).Position end

local function canShootZ(z)
    if type(z) ~= "number" then return true end
    if not ScopeReach_m then return true end
    local ok, r = pcall(function()
        return ScopeReach_m.canShoot(ScopeReach_m.zoomOf(LocalPlayer), z)
    end)
    return ok and r
end

local function edgeZ()
    if not ScopeReach_m then return nil end
    local ok, e = pcall(function() return ScopeReach_m.edge(ScopeReach_m.zoomOf(LocalPlayer)) end)
    return ok and e or nil
end

local function zoneList()
    local out = {}
    for _, z in CollectionService:GetTagged("ScopeZone") do
        if z:IsA("BasePart") and z:IsDescendantOf(workspace) then table.insert(out, z) end
    end
    local edge = edgeZ()
    local info = {}
    for _, z in out do
        info[z] = { reach = canShootZ(z.Position.Z), d = edge and math.abs(z.Position.Z - edge) or z.Position.Z }
    end
    table.sort(out, function(a, b)
        local ia, ib = info[a], info[b]
        if ia.reach ~= ib.reach then return ia.reach end
        if ia.d ~= ib.d then return ia.d < ib.d end
        return a.Position.X < b.Position.X
    end)
    return out
end

local function getChar()
    local c = LocalPlayer.Character
    local hum = c and c:FindFirstChildOfClass("Humanoid")
    local hrp = c and c:FindFirstChild("HumanoidRootPart")
    if hum and hrp and hum.Health > 0 then return c, hum, hrp end
    return nil
end

local function currentFacing()
    local _, _, hrp = getChar()
    local z = hrp and zoneUnder(hrp.Position)
    if z then return zoneFacing(z) end
    local cam = workspace.CurrentCamera
    local l = cam and cam.CFrame.LookVector or Vector3.new(0, 0, 1)
    l = Vector3.new(l.X, 0, l.Z)
    return l.Magnitude > 0.001 and l.Unit or Vector3.new(0, 0, 1)
end

local function isAnimal(n)
    return type(n) == "string" and n ~= "" and n ~= "HumanoidRootPart"
end

local function targetPos(model)
    if not model then return nil end
    local ok, pv = pcall(function() return model:GetPivot() end)
    if ok and pv then return pv.Position end
    local hrp = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
    return hrp and hrp.Position
end

-- Animals live under workspace.HerdView and have HerdId attribute
local function evalAnimals(useAngle)
    local out = {}
    local hv = workspace:FindFirstChild("HerdView")
    if not hv then return out end
    local cam = workspace.CurrentCamera
    local camPos = cam and cam.CFrame.Position or Vector3.zero
    local facing, ca
    if useAngle then
        local lim = Config.MaxAngle
        if ScopeCfg and type(ScopeCfg.YawLimit) == "number" then lim = math.min(lim, ScopeCfg.YawLimit - 2) end
        facing, ca = currentFacing(), math.cos(math.rad(math.max(lim, 5)))
    end
    local now = os.clock()
    local skipped = 0
    for _, model in hv:GetChildren() do
        if model:IsA("Model") and model:GetAttribute("HerdId") and isAnimal(model.Name) then
            local ok, pv = pcall(function() return model:GetPivot() end)
            if ok and pv and canShootZ(pv.Position.Z)
                and not (shotAt[model] and now - shotAt[model] < RETRY) then
                if not passesFilter(model.Name) then
                    skipped += 1
                else
                    local pos = targetPos(model) or pv.Position
                    local pass = true
                    if useAngle then
                        local flat = Vector3.new(pos.X - camPos.X, 0, pos.Z - camPos.Z)
                        if flat.Magnitude > 1 and flat.Unit:Dot(facing) < ca then pass = false end
                    end
                    if pass then
                        local dist = (pos - camPos).Magnitude
                        local score
                        if Config.PreferBest then
                            score = animalScore(model.Name) - dist * 0.0001
                        else
                            score = -dist
                        end
                        out[#out + 1] = { model = model, pos = pos, dist = dist, score = score }
                    end
                end
            end
        end
    end
    Stats.skipped = skipped
    return out
end

local function bestOf(list)
    local best
    for _, e in list do
        if not best or e.score > best.score then best = e end
    end
    return best
end

local function zoneNear(pos)
    local best, bd = nil, math.huge
    for _, z in CollectionService:GetTagged("ScopeZone") do
        if z:IsA("BasePart") and z:IsDescendantOf(workspace) then
            local d = Vector3.new(z.Position.X - pos.X, 0, z.Position.Z - pos.Z).Magnitude
            if d < bd then best, bd = z, d end
        end
    end
    return best
end

local Hunt = { target = nil }
local function pickTarget()
    local list = evalAnimals(true)
    local best = bestOf(list)
    Hunt.target = best and best.model or nil
    return Hunt.target
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
local function crosshairAnimal()
    local hv = workspace:FindFirstChild("HerdView")
    local cam = workspace.CurrentCamera
    if not hv or not cam then return nil end
    rayParams.FilterDescendantsInstances = { hv }
    local r = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 4000, rayParams)
    if not r then return nil end
    local m = r.Instance:FindFirstAncestorWhichIsA("Model")
    if m and m:GetAttribute("HerdId") and isAnimal(m.Name) then return m end
    return nil
end

local function clickShoot()
    if typeof(mouse1click) == "function" then
        pcall(mouse1click)
    else
        local vp = workspace.CurrentCamera.ViewportSize
        local inset = GuiService:GetGuiInset()
        local x, y = vp.X / 2, vp.Y / 2 + inset.Y / 2
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 1)
        task.wait()
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 1)
    end
end

-- Continuous aim (when not DirectShot)
RunService:BindToRenderStep("CW_Aim", Enum.RenderPriority.Camera.Value + 2, function()
    if not (Config.AutoHunt and Config.AutoAim) or Config.DirectShot then return end
    local c, _, hrp = getChar()
    if not c or not hrp or not zoneUnder(hrp.Position) then return end
    local model = pickTarget()
    local cam = workspace.CurrentCamera
    if not model or not cam then return end
    local pos = targetPos(model)
    if not pos then return end
    cam.CFrame = CFrame.lookAt(cam.CFrame.Position, pos)
end)

-- Shoot loop (correct HerdId remote)
local lastFire = 0
task.spawn(function()
    while Running do
        task.wait(0.05)
        if not (Config.AutoHunt and Config.AutoShoot) then continue end
        local gap = shotCooldown + 0.05 + (Config.ExtraDelay or 0) / 10
        if os.clock() - lastFire < gap then continue end

        local c, _, hrp = getChar()
        if not c or not hrp then continue end

        if ShotCutscene_m and ShotCutscene_m.isPlaying then
            local ok, playing = pcall(ShotCutscene_m.isPlaying)
            if ok and playing then continue end
        end

        if Config.DirectShot then
            if not HerdShoot or not zoneUnder(hrp.Position) then continue end
            local best = bestOf(evalAnimals(false))
            if best then
                local id = best.model:GetAttribute("HerdId")
                if id ~= nil then
                    lastFire = os.clock()
                    shotAt[best.model] = lastFire
                    Stats.target = best.model.Name
                    Stats.targetTier = animalTierOf(best.model.Name)
                    Stats.shots += 1
                    if Config.SendShotFx and ShotFx then
                        pcall(function() ShotFx:FireServer(best.pos) end)
                    end
                    pcall(function() HerdShoot:FireServer(id) end)
                end
            else
                Stats.target = nil
                Stats.targetTier = "?"
            end
        else
            -- Aim + click mode
            local model = crosshairAnimal()
            local cam = workspace.CurrentCamera
            if model and cam then
                local ok, pv = pcall(function() return model:GetPivot() end)
                if ok and pv and canShootZ(pv.Position.Z) and passesFilter(model.Name) then
                    lastFire = os.clock()
                    shotAt[model] = lastFire
                    Stats.target = model.Name
                    Stats.targetTier = animalTierOf(model.Name)
                    Stats.shots += 1
                    clickShoot()
                end
            end
        end
    end
end)

local function enterZone(z)
    local c, hum, hrp = getChar()
    if not c or not hum or not hrp then return end
    local pos = zoneTop(z) + Vector3.new(0, hum.HipHeight + hrp.Size.Y / 2 + 0.5, 0)
    c:PivotTo(CFrame.lookAt(pos, pos + zoneFacing(z)))
    hrp.AssemblyLinearVelocity = Vector3.zero
end

local function leaveZones()
    local c, _, hrp = getChar()
    if not c or not hrp then return end
    c:PivotTo(c:GetPivot() + Vector3.new(0, zoneHeight() + 30, 0))
    hrp.AssemblyLinearVelocity = Vector3.zero
end

local function exitScope()
    if Scope_m and type(Scope_m.exit) == "function" then pcall(Scope_m.exit) end
end

local function bestZone()
    local best = bestOf(evalAnimals(false))
    if best then return zoneNear(best.pos) end
    return nil
end

local function nextInList(cur)
    local list = zoneList()
    if #list == 0 then return nil end
    for i, z in list do
        if z == cur then return list[i % #list + 1] end
    end
    return list[1]
end

local function hasGun()
    local function isGun(t)
        return t:IsA("Tool") and t:FindFirstChild("Handle") and t:GetAttribute("GunId")
    end
    local char = LocalPlayer.Character
    if char then
        for _, t in char:GetChildren() do if isGun(t) then return true end end
    end
    local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
    if bp then
        for _, t in bp:GetChildren() do if isGun(t) then return true end end
    end
    return false
end

local lastUseFire = 0
local function ensureMaxRange()
    if not (Config.MaxRange and ScopeUse and ScopeCfg) then return false end
    local attr = ScopeCfg.UseAttribute
    if type(attr) ~= "string" then return false end
    local use = LocalPlayer:GetAttribute(attr)
    if type(use) ~= "number" then use = 1 end
    if use < 0.999 and os.clock() - lastUseFire > 2 then
        lastUseFire = os.clock()
        pcall(function() ScopeUse:FireServer(1) end)
        return true
    end
    return false
end

local busy = false
local function switchZone(current)
    busy = true
    Stats.state = "switching zone..."
    exitScope()
    leaveZones()
    task.wait(0.4)
    local c, _, hrp = getChar()
    if hrp then hrp.AssemblyLinearVelocity = Vector3.zero end
    local z = bestZone()
    if not z or z == current then z = nextInList(current) end
    if ensureMaxRange() then task.wait(0.5) end
    if z and c then enterZone(z) end
    task.wait(0.5)
    busy = false
end

-- AFK Boost (simple)
local function tryBoost()
    if not Config.AutoBoost then return end
    local gui = PlayerGui:FindFirstChild("AfkStation")
    if not gui then return end
    local btn = gui:FindFirstChild("Tap", true)
    if btn and btn:IsA("GuiButton") and btn.Visible and btn.AbsoluteSize.X > 0 then
        pcall(function()
            if typeof(firesignal) == "function" then
                pcall(firesignal, btn.Activated)
            else
                VirtualInputManager:SendMouseButtonEvent(
                    btn.AbsolutePosition.X + btn.AbsoluteSize.X / 2,
                    btn.AbsolutePosition.Y + btn.AbsoluteSize.Y / 2,
                    0, true, game, 1
                )
                task.wait(0.05)
                VirtualInputManager:SendMouseButtonEvent(
                    btn.AbsolutePosition.X + btn.AbsoluteSize.X / 2,
                    btn.AbsolutePosition.Y + btn.AbsoluteSize.Y / 2,
                    0, false, game, 1
                )
            end
        end)
    end
end

local noTargetSince = nil

local function huntStep()
    local e = edgeZ()
    Stats.edge = e and string.format("%.0f", e) or "?"

    if not Config.AutoHunt then
        Stats.state = "paused"
        noTargetSince = nil
        return
    end
    if busy then return end

    local c, _, hrp = getChar()
    if not c then
        Stats.state = "waiting for character"
        return
    end

    if allTiersSkipped() then
        Stats.state = "ALL TIERS SKIPPED (Filter tab)"
        return
    end

    if LocalPlayer:GetAttribute("AfkTraining") then
        Stats.state = "AFK training active"
        return
    end

    if not hasGun() then
        Stats.state = "no gun (EQUIP A GUN)"
        return
    end

    local inZone = zoneUnder(hrp.Position)

    if Config.AutoZone and not inZone then
        local z = bestZone() or zoneList()[1]
        if z then
            Stats.state = "heading to zone"
            if ensureMaxRange() then task.wait(0.5) end
            enterZone(z)
        else
            Stats.state = "zone not found"
        end
        return
    end

    local list = evalAnimals(false)
    if #list > 0 then
        noTargetSince = nil
        local b = bestOf(list)
        Stats.target = b.model.Name
        Stats.targetTier = animalTierOf(b.model.Name)
        Stats.state = string.format("zone • %d targets (best: %s)", #list, b.model.Name)
    else
        noTargetSince = noTargetSince or os.clock()
        Stats.state = string.format("zone • empty %.0fs%s",
            os.clock() - noTargetSince,
            Stats.skipped > 0 and (" (skip " .. Stats.skipped .. ")") or "")
        if Config.AutoZone and Config.AutoSwitchZone and os.clock() - noTargetSince >= Config.SwitchAfter then
            local allow = true
            if Config.ProtectRare and inZone then
                -- còn pet top-tier trong HerdView thuộc zone hiện tại thì không chuyển
                local hv = workspace:FindFirstChild("HerdView")
                if hv then
                    local top = {}
                    for i = 1, math.min(Config.RareTopN or 3, #tierList) do
                        top[tierList[i].name] = true
                    end
                    for _, model in hv:GetChildren() do
                        if model:IsA("Model") and model:GetAttribute("HerdId") then
                            local tname = animalTierOf(model.Name)
                            if top[tname] or special[model.Name] then
                                local pos = targetPos(model)
                                if pos and zoneUnder(pos) == inZone then
                                    allow = false
                                    Stats.state = "protect rare: " .. model.Name
                                    break
                                end
                            end
                        end
                    end
                end
            end
            if allow then
                noTargetSince = nil
                switchZone(inZone)
            end
        end
    end
end

task.spawn(function()
    local lastWarn = 0
    while Running do
        task.wait(0.35)
        local ok, err = pcall(huntStep)
        if not ok and os.clock() - lastWarn > 5 then
            lastWarn = os.clock()
            warn("[SKY] huntStep: " .. tostring(err))
        end
    end
end)

task.spawn(function()
    while Running do
        if Config.AutoBoost then
            pcall(tryBoost)
        end
        task.wait(math.max(0.4, (Config.BoostDelay or 3) * 0.12))
    end
end)

-- =====================================================================
-- =====================================================================
-- ======================== UI v2 (CLEAN REBUILD) ======================
-- =====================================================================

local C = {
	bg     = Color3.fromRGB(16, 18, 26),
	panel  = Color3.fromRGB(22, 25, 36),
	card   = Color3.fromRGB(30, 34, 48),
	stroke = Color3.fromRGB(50, 56, 78),
	text   = Color3.fromRGB(235, 238, 250),
	sub    = Color3.fromRGB(140, 148, 170),
	accent = Color3.fromRGB(80, 160, 255),
	good   = Color3.fromRGB(60, 200, 140),
	bad    = Color3.fromRGB(240, 90, 100),
	warn   = Color3.fromRGB(255, 180, 70),
	off    = Color3.fromRGB(60, 66, 90),
}

local FONT = Enum.Font.Gotham
local FONT_B = Enum.Font.GothamBold
local FONT_M = Enum.Font.GothamMedium

local function mk(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function corner(o, r) return mk("UICorner", { CornerRadius = UDim.new(0, r or 8) }, o) end
local function pad(o, l, r, t, b)
	return mk("UIPadding", {
		PaddingLeft = UDim.new(0, l or 8),
		PaddingRight = UDim.new(0, r or 8),
		PaddingTop = UDim.new(0, t or 6),
		PaddingBottom = UDim.new(0, b or 6),
	}, o)
end
local function tw(o, props, t)
	local tr = TweenService:Create(o, TweenInfo.new(t or 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	tr:Play()
	return tr
end

-- parent safe
local function getGuiParent()
	local ok, hui = pcall(function()
		if gethui then return gethui() end
		if get_hidden_gui then return get_hidden_gui() end
	end)
	if ok and hui then return hui end
	local cg = game:GetService("CoreGui")
	local ok2 = pcall(function()
		local t = Instance.new("Folder"); t.Parent = cg; t:Destroy()
	end)
	if ok2 then return cg end
	return PlayerGui
end
local guiParent = getGuiParent()

local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local WIN_W = isTouch and 260 or 280
local WIN_H = isTouch and 320 or 360

local Gui = mk("ScreenGui", {
	Name = "CW_Menu",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 999,
}, guiParent)
_G.CW_Menu = Gui

local ToggleGui = mk("ScreenGui", {
	Name = "CW_Toggle",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 1000,
}, guiParent)

-- MAIN WINDOW
local Main = mk("Frame", {
	Name = "Main",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(WIN_W, WIN_H),
	BackgroundColor3 = C.bg,
	BorderSizePixel = 0,
	Visible = false,
}, Gui)
corner(Main, 12)
mk("UIStroke", { Color = C.stroke, Thickness = 1 }, Main)

-- HEADER
local Header = mk("Frame", {
	Size = UDim2.new(1, 0, 0, 40),
	BackgroundColor3 = C.panel,
	BorderSizePixel = 0,
}, Main)

local StatusDot = mk("Frame", {
	Size = UDim2.fromOffset(8, 8),
	Position = UDim2.fromOffset(12, 16),
	BackgroundColor3 = C.off,
	BorderSizePixel = 0,
}, Header)
corner(StatusDot, 4)

mk("TextLabel", {
	Size = UDim2.new(1, -100, 0, 18),
	Position = UDim2.fromOffset(26, 4),
	BackgroundTransparency = 1,
	Text = "SKY HUB",
	TextColor3 = C.text,
	Font = FONT_B,
	TextSize = 14,
	TextXAlignment = Enum.TextXAlignment.Left,
}, Header)

mk("TextLabel", {
	Size = UDim2.new(1, -100, 0, 14),
	Position = UDim2.fromOffset(26, 22),
	BackgroundTransparency = 1,
	Text = VERSION .. "  |  LUCAC",
	TextColor3 = C.accent,
	Font = FONT_M,
	TextSize = 10,
	TextXAlignment = Enum.TextXAlignment.Left,
}, Header)

local function makeHeaderBtn(txt, x)
	local b = mk("TextButton", {
		Size = UDim2.fromOffset(26, 26),
		Position = UDim2.new(1, x, 0.5, -13),
		BackgroundColor3 = C.card,
		BorderSizePixel = 0,
		Text = txt,
		TextColor3 = C.text,
		Font = FONT_B,
		TextSize = 14,
		AutoButtonColor = false,
	}, Header)
	corner(b, 6)
	return b
end
local CloseBtn = makeHeaderBtn("X", -32)
local MinBtn = makeHeaderBtn("-", -62)

-- TABS
local TabBar = mk("Frame", {
	Position = UDim2.fromOffset(0, 40),
	Size = UDim2.new(1, 0, 0, 32),
	BackgroundColor3 = C.panel,
	BorderSizePixel = 0,
}, Main)
mk("Frame", {
	Size = UDim2.new(1, 0, 0, 1),
	Position = UDim2.new(0, 0, 1, -1),
	BackgroundColor3 = C.stroke,
	BorderSizePixel = 0,
}, TabBar)

local tabNames = { "Hunt", "Filter", "Info", "Set" }
local tabBtns = {}
local pages = {}
local curTab = 0

local Indicator = mk("Frame", {
	Size = UDim2.new(0.25, -8, 0, 2),
	Position = UDim2.new(0, 4, 1, -2),
	BackgroundColor3 = C.accent,
	BorderSizePixel = 0,
}, TabBar)

-- CONTENT AREA
local Content = mk("Frame", {
	Position = UDim2.fromOffset(0, 72),
	Size = UDim2.new(1, 0, 1, -72),
	BackgroundTransparency = 1,
	ClipsDescendants = true,
}, Main)

local function makePage()
	local sf = mk("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = C.stroke,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Visible = false,
	}, Content)
	mk("UIListLayout", {
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = Enum.FillDirection.Vertical,
	}, sf)
	pad(sf, 8, 8, 8, 10)
	return sf
end

for i, name in ipairs(tabNames) do
	pages[i] = makePage()
	local b = mk("TextButton", {
		Size = UDim2.new(0.25, 0, 1, 0),
		Position = UDim2.new((i - 1) * 0.25, 0, 0, 0),
		BackgroundTransparency = 1,
		Text = name,
		TextColor3 = C.sub,
		Font = FONT_M,
		TextSize = 12,
		AutoButtonColor = false,
	}, TabBar)
	tabBtns[i] = b
end

local function selectTab(i)
	if curTab == i then return end
	curTab = i
	for k, p in ipairs(pages) do
		p.Visible = (k == i)
		tabBtns[k].TextColor3 = (k == i) and C.text or C.sub
	end
	Indicator.Position = UDim2.new((i - 1) * 0.25, 4, 1, -2)
end

for i, b in ipairs(tabBtns) do
	b.MouseButton1Click:Connect(function() selectTab(i) end)
end

-- ===== UI helpers =====
local ui = {}
local order = 0
local function nextOrder()
	order += 1
	return order
end

local function addSection(parent, title)
	local f = mk("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = C.card,
		BorderSizePixel = 0,
		LayoutOrder = nextOrder(),
	}, parent)
	corner(f, 8)
	pad(f, 8, 8, 6, 6)
	mk("UIListLayout", {
		Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = Enum.FillDirection.Vertical,
	}, f)
	if title then
		mk("TextLabel", {
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			Text = title,
			TextColor3 = C.sub,
			Font = FONT_M,
			TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = nextOrder(),
		}, f)
	end
	return f
end

local function addToggle(parent, label, key, default)
	if Config[key] == nil then Config[key] = default end
	local row = mk("Frame", {
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
	}, parent)

	mk("TextLabel", {
		Size = UDim2.new(1, -50, 1, 0),
		BackgroundTransparency = 1,
		Text = label,
		TextColor3 = C.text,
		Font = FONT_M,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, row)

	local track = mk("Frame", {
		Size = UDim2.fromOffset(40, 22),
		Position = UDim2.new(1, -40, 0.5, -11),
		BackgroundColor3 = Config[key] and C.accent or C.off,
		BorderSizePixel = 0,
	}, row)
	corner(track, 11)

	local knob = mk("Frame", {
		Size = UDim2.fromOffset(16, 16),
		Position = UDim2.fromOffset(Config[key] and 21 or 3, 3),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
	}, track)
	corner(knob, 8)

	local btn = mk("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
	}, row)

	local function apply(on)
		Config[key] = on
		track.BackgroundColor3 = on and C.accent or C.off
		knob.Position = on and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3)
	end
	btn.MouseButton1Click:Connect(function()
		apply(not Config[key])
	end)
	apply(Config[key])
end

local function addSlider(parent, label, key, minV, maxV, step)
	local box = mk("Frame", {
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
	}, parent)

	local lab = mk("TextLabel", {
		Size = UDim2.new(1, 0, 0, 16),
		BackgroundTransparency = 1,
		Text = label .. ": " .. tostring(Config[key]),
		TextColor3 = C.text,
		Font = FONT_M,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, box)

	local bar = mk("TextButton", {
		Size = UDim2.new(1, 0, 0, 12),
		Position = UDim2.fromOffset(0, 24),
		BackgroundColor3 = C.off,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
	}, box)
	corner(bar, 6)

	local fill = mk("Frame", {
		Size = UDim2.new(math.clamp((Config[key] - minV) / (maxV - minV), 0, 1), 0, 1, 0),
		BackgroundColor3 = C.accent,
		BorderSizePixel = 0,
	}, bar)
	corner(fill, 6)

	local dragging = false
	local function update(x)
		local rel = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
		local val = minV + rel * (maxV - minV)
		if step then val = math.floor(val / step + 0.5) * step end
		val = math.clamp(val, minV, maxV)
		Config[key] = val
		fill.Size = UDim2.new(rel, 0, 1, 0)
		lab.Text = label .. ": " .. tostring(val)
	end
	bar.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			update(i.Position.X)
		end
	end)
	track(UserInputService.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			update(i.Position.X)
		end
	end))
	track(UserInputService.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))
end

local function addLabel(parent, text, bold)
	return mk("TextLabel", {
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = bold and C.text or C.sub,
		Font = bold and FONT_B or FONT,
		TextSize = bold and 13 or 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		LayoutOrder = nextOrder(),
	}, parent)
end

-- ========== PAGE HUNT ==========
do
	local p = pages[1]
	local st = addSection(p, "STATUS")
	ui.stateLbl = addLabel(st, "idle", true)
	ui.targetLbl = addLabel(st, "Target: —", false)

	local opts = addSection(p, "OPTIONS")
	addToggle(opts, "Auto Hunt", "AutoHunt", false)
	addToggle(opts, "Auto Zone", "AutoZone", true)
	addToggle(opts, "Auto Shoot", "AutoShoot", true)
	addToggle(opts, "Direct Shot", "DirectShot", true)
	addToggle(opts, "Prefer Best", "PreferBest", true)
	addToggle(opts, "Auto Aim", "AutoAim", true)
	addToggle(opts, "Max Range", "MaxRange", true)
end

-- ========== PAGE FILTER ==========
do
	local p = pages[2]
	local f = addSection(p, "FILTER")
	addToggle(f, "Skip Special", "SkipSpecial", false)
	addToggle(f, "Skip Unknown Tier", "SkipUnknownTier", false)

	local tiers = addSection(p, "SKIP TIERS")
	for _, t in ipairs(tierList) do
		local row = mk("Frame", {
			Size = UDim2.new(1, 0, 0, 28),
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(),
		}, tiers)
		local dot = mk("Frame", {
			Size = UDim2.fromOffset(8, 8),
			Position = UDim2.fromOffset(0, 10),
			BackgroundColor3 = Color3.fromRGB(100, 140, 255),
			BorderSizePixel = 0,
		}, row)
		corner(dot, 4)
		mk("TextLabel", {
			Size = UDim2.new(1, -50, 1, 0),
			Position = UDim2.fromOffset(14, 0),
			BackgroundTransparency = 1,
			Text = t.name,
			TextColor3 = C.text,
			Font = FONT_M,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, row)
		local track = mk("Frame", {
			Size = UDim2.fromOffset(36, 20),
			Position = UDim2.new(1, -36, 0.5, -10),
			BackgroundColor3 = C.off,
			BorderSizePixel = 0,
		}, row)
		corner(track, 10)
		local knob = mk("Frame", {
			Size = UDim2.fromOffset(14, 14),
			Position = UDim2.fromOffset(3, 3),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
		}, track)
		corner(knob, 7)
		local btn = mk("TextButton", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
		}, row)
		btn.MouseButton1Click:Connect(function()
			local on = not Config.SkipTiers[t.name]
			Config.SkipTiers[t.name] = on or nil
			track.BackgroundColor3 = on and C.bad or C.off
			knob.Position = on and UDim2.fromOffset(19, 3) or UDim2.fromOffset(3, 3)
		end)
	end
end

-- ========== PAGE INFO ==========
do
	local p = pages[3]
	local s = addSection(p, "STATS")
	ui.killsLbl = addLabel(s, "Catches: 0", true)
	ui.lastLbl = addLabel(s, "Last: —", false)

	local h = addSection(p, "RECENT")
	ui.histEmpty = addLabel(h, "No catches yet", false)
	ui.histRows = {}
	for i = 1, 6 do
		local row = mk("TextLabel", {
			Size = UDim2.new(1, 0, 0, 18),
			BackgroundTransparency = 1,
			Text = "",
			TextColor3 = C.sub,
			Font = FONT,
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Visible = false,
			LayoutOrder = nextOrder(),
		}, h)
		ui.histRows[i] = row
	end
end

-- ========== PAGE SETTINGS ==========
do
	local p = pages[4]
	local a = addSection(p, "ANIMATION")
	addToggle(a, "No Animation", "NoAnimation", true)
	addToggle(a, "Skip Intro", "SkipIntro", true)
	addToggle(a, "Send Shot FX", "SendShotFx", true)

	local z = addSection(p, "ZONE")
	addToggle(z, "Auto Switch Zone", "AutoSwitchZone", true)
	addToggle(z, "Protect Rare Pet", "ProtectRare", true)
	addSlider(z, "Switch After (s)", "SwitchAfter", 3, 30, 1)
	addSlider(z, "Rare Top N", "RareTopN", 1, 6, 1)

	local s = addSection(p, "SHOOT")
	addSlider(s, "Max Angle", "MaxAngle", 20, 120, 5)
	addSlider(s, "Extra Delay", "ExtraDelay", 0, 20, 1)

	local b = addSection(p, "BOOST")
	addToggle(b, "Auto Boost", "AutoBoost", false)
	addSlider(b, "Boost Delay", "BoostDelay", 1, 15, 1)

	local u = addSection(p, nil)
	local unloadBtn = mk("TextButton", {
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundColor3 = Color3.fromRGB(70, 30, 35),
		BorderSizePixel = 0,
		Text = "Unload Script",
		TextColor3 = C.text,
		Font = FONT_M,
		TextSize = 12,
		AutoButtonColor = false,
		LayoutOrder = nextOrder(),
	}, u)
	corner(unloadBtn, 8)
	unloadBtn.MouseButton1Click:Connect(function()
		if env.CW_Unload then env.CW_Unload() end
	end)
end

-- Toast
local Toast = mk("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, -50),
	Size = UDim2.fromOffset(0, 30),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundColor3 = C.panel,
	BorderSizePixel = 0,
	Text = "",
	TextColor3 = C.text,
	Font = FONT_M,
	TextSize = 12,
	Visible = false,
	ZIndex = 50,
}, ToggleGui)
corner(Toast, 8)
mk("UIStroke", { Color = C.accent, Thickness = 1 }, Toast)
pad(Toast, 12, 12, 0, 0)

local toastId = 0
local function notify(msg)
	toastId += 1
	local id = toastId
	Toast.Text = msg
	Toast.Visible = true
	Toast.Position = UDim2.new(0.5, 0, 0, -50)
	tw(Toast, { Position = UDim2.new(0.5, 0, 0, 16) }, 0.25)
	task.delay(1.8, function()
		if id ~= toastId then return end
		tw(Toast, { Position = UDim2.new(0.5, 0, 0, -50) }, 0.2)
		task.delay(0.25, function() if id == toastId then Toast.Visible = false end end)
	end)
end

-- Floating button
local ToggleBtn = mk("TextButton", {
	Size = UDim2.fromOffset(40, 40),
	Position = UDim2.new(0, 10, 0.45, 0),
	BackgroundColor3 = C.panel,
	BorderSizePixel = 0,
	Text = "SKY",
	TextColor3 = C.text,
	Font = FONT_B,
	TextSize = 11,
	AutoButtonColor = false,
}, ToggleGui)
corner(ToggleBtn, 20)
mk("UIStroke", { Color = C.stroke, Thickness = 2 }, ToggleBtn)

-- Menu open/close
local menuOpen = false
local function setMenu(on)
	menuOpen = on
	Main.Visible = on
end
ToggleBtn.MouseButton1Click:Connect(function() setMenu(not menuOpen) end)
CloseBtn.MouseButton1Click:Connect(function() setMenu(false) end)

local minimized = false
MinBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	Main.Size = UDim2.fromOffset(WIN_W, minimized and 40 or WIN_H)
	MinBtn.Text = minimized and "+" or "-"
end)

-- Drag
do
	local dragging, startIn, startPos
	Header.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			startIn = i.Position
			startPos = Main.Position
		end
	end)
	track(UserInputService.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - startIn
			Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end))
	track(UserInputService.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))
end

track(UserInputService.InputBegan:Connect(function(i, gpe)
	if gpe then return end
	if i.KeyCode == Enum.KeyCode.RightShift then
		setMenu(not menuOpen)
	end
end))

-- Status colors
local function statusColor()
	if not Config.AutoHunt then return C.off end
	local s = Stats.state or ""
	if s:find("protect") or s:find("targets") or s:find("hunting") then return C.good end
	if s:find("no gun") or s:find("character") then return C.bad end
	if s:find("empty") or s:find("no target") then return C.warn end
	return C.accent
end

local function tierColor(name)
	return C.accent
end

local function refreshUI()
	local col = statusColor()
	StatusDot.BackgroundColor3 = col
	ui.stateLbl.Text = Stats.state or "idle"
	ui.stateLbl.TextColor3 = col
	if Stats.target and Stats.target ~= "" and Stats.target ~= "-" then
		ui.targetLbl.Text = "Target: " .. tostring(Stats.target) .. " [" .. tostring(Stats.targetTier or "?") .. "]"
	else
		ui.targetLbl.Text = "Target: —"
	end
	ui.killsLbl.Text = "Catches: " .. tostring(Stats.kills or 0)
	ui.lastLbl.Text = "Last: " .. (Stats.last ~= "" and Stats.last or "—")

	local h = Stats.history or {}
	ui.histEmpty.Visible = #h == 0
	for i, row in ipairs(ui.histRows) do
		local e = h[i]
		if e then
			row.Visible = true
			row.Text = (e.special and "★ " or "") .. e.name .. "  ·  " .. e.tier
		else
			row.Visible = false
		end
	end
end

task.spawn(function()
	while Running do
		pcall(refreshUI)
		task.wait(0.25)
	end
end)

track(RunService.RenderStepped:Connect(function()
	if Config.AutoHunt then
		local p = 0.5 + 0.5 * math.sin(os.clock() * 4)
		StatusDot.BackgroundTransparency = 0.35 * p
	else
		StatusDot.BackgroundTransparency = 0
	end
end))

Stats.onKill = function(e)
	local top = {}
	for i = 1, math.min(2, #tierList) do
		top[tierList[i].name] = true
	end
	if e.special or top[e.tier] then
		notify("★ " .. e.tier .. "  " .. e.name)
	end
end

-- UNLOAD
env.CW_Unload = function()
	Running = false
	Stats.onKill = nil
	for _, c in ipairs(Conns) do pcall(function() c:Disconnect() end) end
	table.clear(Conns)
	pcall(function() RunService:UnbindFromRenderStep("CW_Aim") end)
	for _, h in ipairs(Hooks) do
		if Orig[h.id] ~= nil then pcall(function() h.tbl[h.key] = Orig[h.id] end) end
	end
	pcall(function() applyZoneTiming(false) end)
	pcall(function() Gui:Destroy() end)
	pcall(function() ToggleGui:Destroy() end)
end

track(LocalPlayer.CharacterAdded:Connect(function()
	task.defer(function()
		if Gui and Gui.Parent == nil then Gui.Parent = guiParent end
		if ToggleGui and ToggleGui.Parent == nil then ToggleGui.Parent = guiParent end
	end)
end))

-- START
selectTab(1)
setMenu(true)
task.delay(0.4, function()
	notify("SKY HUB " .. VERSION .. "  |  LUCAC")
	if #missing > 0 then
		task.delay(1.8, function()
			notify("Missing: " .. table.concat(missing, ", "))
		end)
	end
end)
