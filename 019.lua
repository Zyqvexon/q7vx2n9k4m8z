local PlaceId = 73547227876007

if game.PlaceId ~= PlaceId then
    if type(getgenv) == "function" then
        local env = getgenv()
        if type(env.__HPHubStop) == "function" then
            pcall(env.__HPHubStop)
            env.__HPHubStop = nil
        end
    end
    warn(("[Avellé] Wrong game. This hub only runs on PlaceId %d (current: %d)."):format(PlaceId, game.PlaceId))
    return
end

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local LocalPlayer = Players.LocalPlayer

local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))()
local env = (type(getgenv) == "function" and getgenv()) or _G

if type(env.__HPHubStop) == "function" then
    pcall(env.__HPHubStop)
end

local HalfPunch  = ReplicatedStorage:WaitForChild("HalfPunch")
local Config     = require(HalfPunch:WaitForChild("Config"))
local Controller = require(HalfPunch:WaitForChild("Controller"))
local RagdollRig = require(HalfPunch:WaitForChild("RagdollRig"))

local setro       = setreadonly or (make_writeable and function(t, ro)
    if ro then if make_readonly then make_readonly(t) end
    else make_writeable(t) end
end)
local isFrozen    = table.isfrozen or function() return false end
local getUpvalues = (debug and debug.getupvalues) or (type(getupvalues) == "function" and getupvalues)
local setUpvalue  = (debug and debug.setupvalue)  or (type(setupvalue)  == "function" and setupvalue)

local function makeWritable(tbl)
    if type(tbl) ~= "table" then return false end
    if isFrozen(tbl) and setro then pcall(setro, tbl, false) end
    return not isFrozen(tbl)
end

local function deepClone(tbl, seen)
    if type(tbl) ~= "table" then return tbl end
    seen = seen or {}
    if seen[tbl] then return seen[tbl] end
    local copy = {}
    seen[tbl] = copy
    for k, v in pairs(tbl) do copy[k] = deepClone(v, seen) end
    return copy
end

local function swapCfgUpvalues(origCfg, newCfg)
    if newCfg == origCfg or not getUpvalues or not setUpvalue then return end
    local visited = {}
    local function swapFn(fn)
        if type(fn) ~= "function" or visited[fn] then return end
        visited[fn] = true
        local ok, ups = pcall(getUpvalues, fn)
        if not ok or type(ups) ~= "table" then return end
        for i, v in pairs(ups) do
            if v == origCfg then
                pcall(setUpvalue, fn, i, newCfg)
            elseif type(v) == "function" then
                swapFn(v)
            end
        end
    end
    for _, v in pairs(Controller) do if type(v) == "function" then swapFn(v) end end
    if type(getgc) == "function" then
        for _, obj in ipairs(getgc(false)) do
            if type(obj) == "function" and not visited[obj] then
                local ok, ups = pcall(getUpvalues, obj)
                if ok and type(ups) == "table" then
                    for _, v in pairs(ups) do
                        if v == origCfg then swapFn(obj) break end
                    end
                end
            end
        end
    end
end

local origConfig = Config
local targetCfg  = env.__HPConfigClone or Config

if not env.__HPConfigClone and not makeWritable(Config) then
    targetCfg = deepClone(Config)
    env.__HPConfigClone = targetCfg
end
if not env.__HPConfigClone then
    env.__HPConfigClone = targetCfg
end

swapCfgUpvalues(origConfig, targetCfg)

local ORIG = {
    WalkSpeed         = origConfig.WalkSpeed           or 16,
    SprintSpeed       = origConfig.SprintSpeed         or 24,
    MoveAcceleration  = origConfig.MoveAcceleration    or 50,
    JumpVelocity      = origConfig.JumpVelocity        or 50,
    AirSpinSpeed      = origConfig.AirSpinSpeed        or 1,
    AirSpinAccel      = origConfig.AirSpinAccel        or 1,
    WallJumpVelocity  = origConfig.WallJumpVelocity,
    UprightTorque     = origConfig.UprightTorque       or 1,
    UprightGain       = origConfig.UprightGain         or 1,
    FallAngle         = origConfig.FallAngle           or 60,
    FallAngleDown     = origConfig.FallAngleDown       or 60,
    KnockdownPush     = origConfig.KnockdownPush       or 10,
    BalanceRecovery   = origConfig.BalanceRecovery     or 10,
    BodyHitMinImpulse = origConfig.BodyHitMinImpulse   or 50,
    BodyHitCooldown   = origConfig.BodyHitCooldown     or 1,
    HighGuardDelay    = origConfig.HighGuardDelay      or 0.1,
    GuardForce        = origConfig.GuardForce          or 1600,
    GuardResponsive   = origConfig.GuardResponsiveness or 90,
    GuardMaxVelocity  = origConfig.GuardMaxVelocity    or 40,
    HGSwingFrom       = origConfig.HighGuardSwingFrom  or 3,
    HGSwingTo         = origConfig.HighGuardSwingTo    or 5,
    KnockbackSpeed    = origConfig.KnockbackSpeed      or 1,
    KnockbackMax      = origConfig.KnockbackMax        or 80,
    KnockbackLift     = origConfig.KnockbackLift       or 0.3,
    StrengthKnockback = origConfig.StrengthKnockback   or 1,
}

local FEAT = {
    killAura       = false,
    auraRange      = 10.5,
    auraCooldown   = 0.13,
    auraTargetPart = "Head",
    autoGuard      = false,
    unbreakBalance = false,
    noWallSlam     = false,
    fly            = false,
    flySpeed       = 45,
    movementBoost  = false,
    speedMult      = 1.65,
    jumpMult       = 1.5,
    airControl     = false,
    noClip         = false,
    infiniteStamina = false,
    customKnockup   = false,
    outgoingSpeed   = 90,
    incomingMult    = 0.2,
}

local function applyMovement()
    if FEAT.movementBoost then
        targetCfg.WalkSpeed        = ORIG.WalkSpeed       * FEAT.speedMult
        targetCfg.SprintSpeed      = ORIG.SprintSpeed     * FEAT.speedMult
        targetCfg.MoveAcceleration = ORIG.MoveAcceleration * FEAT.speedMult
        targetCfg.JumpVelocity     = ORIG.JumpVelocity    * FEAT.jumpMult
        targetCfg.JumpCost         = 0
        targetCfg.SprintDrain      = 0
        targetCfg.WallJumpWindow   = math.max(targetCfg.WallJumpWindow or 0.3, 0.5)
        targetCfg.AirSpinSpeed     = ORIG.AirSpinSpeed    * 1.5
        targetCfg.AirSpinAccel     = ORIG.AirSpinAccel    * 2
        if typeof(ORIG.WallJumpVelocity) == "Vector2" then
            targetCfg.WallJumpVelocity = Vector2.new(
                ORIG.WallJumpVelocity.X * FEAT.speedMult,
                ORIG.WallJumpVelocity.Y * FEAT.jumpMult
            )
        end
    else
        targetCfg.WalkSpeed        = ORIG.WalkSpeed
        targetCfg.SprintSpeed      = ORIG.SprintSpeed
        targetCfg.MoveAcceleration = ORIG.MoveAcceleration
        targetCfg.JumpVelocity     = ORIG.JumpVelocity
        targetCfg.AirSpinSpeed     = ORIG.AirSpinSpeed
        targetCfg.AirSpinAccel     = ORIG.AirSpinAccel
        if typeof(ORIG.WallJumpVelocity) == "Vector2" then
            targetCfg.WallJumpVelocity = ORIG.WallJumpVelocity
        end
    end
end

local function applyBalance()
    if FEAT.unbreakBalance then
        targetCfg.FallAngle       = 180
        targetCfg.FallAngleDown   = 180
        targetCfg.KnockdownPush   = 0
        targetCfg.UprightTorque   = ORIG.UprightTorque * 2.5
        targetCfg.UprightGain     = ORIG.UprightGain   * 2
        targetCfg.BalanceRecovery = 100
    else
        targetCfg.FallAngle       = ORIG.FallAngle
        targetCfg.FallAngleDown   = ORIG.FallAngleDown
        targetCfg.KnockdownPush   = ORIG.KnockdownPush
        targetCfg.UprightTorque   = ORIG.UprightTorque
        targetCfg.UprightGain     = ORIG.UprightGain
        targetCfg.BalanceRecovery = ORIG.BalanceRecovery
    end
end

local function applyNoWallSlam()
    if FEAT.noWallSlam then
        targetCfg.BodyHitMinImpulse = 9e9
        targetCfg.BodyHitCooldown   = 9e9
    else
        targetCfg.BodyHitMinImpulse = ORIG.BodyHitMinImpulse
        targetCfg.BodyHitCooldown   = ORIG.BodyHitCooldown
    end
end

local function applyGuardConfig()
    if FEAT.autoGuard then
        targetCfg.HighGuardDelay      = 0
        targetCfg.GuardForce          = 3200
        targetCfg.GuardResponsiveness = 180
        targetCfg.GuardMaxVelocity    = 80
        targetCfg.HighGuardSwingFrom  = 999
        targetCfg.HighGuardSwingTo    = 999
    else
        targetCfg.HighGuardDelay      = ORIG.HighGuardDelay
        targetCfg.GuardForce          = ORIG.GuardForce
        targetCfg.GuardResponsiveness = ORIG.GuardResponsive
        targetCfg.GuardMaxVelocity    = ORIG.GuardMaxVelocity
        targetCfg.HighGuardSwingFrom  = ORIG.HGSwingFrom
        targetCfg.HighGuardSwingTo    = ORIG.HGSwingTo
    end
end

local function applyKnockupConfig()
    if FEAT.customKnockup then
        targetCfg.KnockbackSpeed    = 2.4
        targetCfg.KnockbackMax      = 160
        targetCfg.KnockbackLift     = 0.7
        targetCfg.StrengthKnockback = 3.0
        targetCfg.KnockdownPush     = 22 * FEAT.incomingMult
    else
        targetCfg.KnockbackSpeed    = ORIG.KnockbackSpeed
        targetCfg.KnockbackMax      = ORIG.KnockbackMax
        targetCfg.KnockbackLift     = ORIG.KnockbackLift
        targetCfg.StrengthKnockback = ORIG.StrengthKnockback
        targetCfg.KnockdownPush     = ORIG.KnockdownPush
    end
end

local function applyFly(char)
    if char then
        char:SetAttribute("HP_Fly", FEAT.fly)
        if FEAT.fly then
            targetCfg.FlySpeed = FEAT.flySpeed
        end
    end
end

local characterAddedConn = LocalPlayer.CharacterAdded:Connect(applyFly)

local activeCtrl    = nil
local lastGcScan    = 0
local lastSwingSide = "Left"
local lastSwingAt   = 0

local PRIORITY_PARTS_POOL = { "Head", "UpperTorso", "LowerTorso" }

local function findLocalController(char)
    if not char or type(getgc) ~= "function" then return nil end
    for _, obj in ipairs(getgc(true)) do
        if type(obj) == "table"
            and rawget(obj, "char") == char
            and not rawget(obj, "destroyed")
            and type(rawget(obj, "opts")) == "table"
            and type(obj.opts.onHit) == "function"
            and type(rawget(obj, "parts")) == "table"
            and type(rawget(obj, "cooldowns")) == "table"
        then
            return obj
        end
    end
    return nil
end

local function collectFighters(myChar)
    local list = {}
    local seen = {}
    local function tryAdd(model)
        if not model or seen[model] or model == myChar then return end
        seen[model] = true
        if not model:GetAttribute("HP_Ready") then return end
        if model:FindFirstChildOfClass("ForceField") then return end
        local hum = model:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then return end
        local root = model:FindFirstChild("Head")
            or model:FindFirstChild("UpperTorso")
            or model:FindFirstChild("LowerTorso")
        if root then
            table.insert(list, {
                model       = model,
                root        = root,
                unconscious = model:GetAttribute("Unconscious") == true,
            })
        end
    end
    for _, model in ipairs(CollectionService:GetTagged(RagdollRig.Tag or "HP_Fighter")) do
        tryAdd(model)
    end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character then tryAdd(plr.Character) end
    end
    return list
end

local function pickBestHitPart(targetModel, handPos)
    local order = { FEAT.auraTargetPart }
    for _, p in ipairs(PRIORITY_PARTS_POOL) do
        if p ~= FEAT.auraTargetPart then table.insert(order, p) end
    end
    for _, partName in ipairs(order) do
        local part = targetModel:FindFirstChild(partName)
        if part and part:IsA("BasePart") then
            local dist = (part.Position - handPos).Magnitude
            if dist <= 6.8 then return part, dist end
        end
    end
    local bestPart, bestDist = nil, 6.8
    if RagdollRig.BodyParts then
        for _, partName in ipairs(RagdollRig.BodyParts) do
            local part = targetModel:FindFirstChild(partName)
            if part and part:IsA("BasePart") then
                local dist = (part.Position - handPos).Magnitude
                if dist <= bestDist then bestPart = part bestDist = dist end
            end
        end
    end
    return bestPart, bestDist
end

local function aimToward(ctrl, targetPos)
    local upper = ctrl.parts and ctrl.parts.UpperTorso
    if not upper then return end
    local torsoYawCF = CFrame.new(upper.Position) * CFrame.Angles(0, ctrl.yaw or 0, 0)
    local localDir   = torsoYawCF:VectorToObjectSpace(targetPos - upper.Position)
    if localDir.Magnitude < 0.01 then return end
    local aimRadius = targetCfg.AimRadius  or 90
    local yawScale  = targetCfg.ArmYawScale or 1.25
    local yawDeg    = math.deg(math.atan2(localDir.X, -localDir.Z))
    local elevDeg   = math.deg(math.asin(math.clamp(localDir.Unit.Y, -1, 1)))
    ctrl.input.aimTarget = Vector2.new(
        math.clamp(yawDeg / yawScale, -aimRadius, aimRadius),
        math.clamp(elevDeg,            -aimRadius, aimRadius)
    )
end

local GUARD_TRIGGER_RANGE = 7.5
local STRIKE_PARTS = {
    "LeftHand", "RightHand",
    "LeftLowerArm", "RightLowerArm",
    "LeftFoot", "RightFoot"
}
local autoGuarding = setmetatable({}, { __mode = "k" })

local function hasIncomingStrike(myChar, myHead)
    local seen = {}
    local function check(model)
        if not model or seen[model] or model == myChar then return false end
        seen[model] = true
        if not model:GetAttribute("HP_Ready") or model:GetAttribute("Unconscious") == true then return false end
        local hum = model:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then return false end
        local torso = model:FindFirstChild("UpperTorso")
        if not torso or (torso.Position - myHead.Position).Magnitude > GUARD_TRIGGER_RANGE + 3 then return false end
        for _, partName in ipairs(STRIKE_PARTS) do
            local limb = model:FindFirstChild(partName)
            if limb and limb:IsA("BasePart") then
                local toHead = myHead.Position - limb.Position
                local dist   = toHead.Magnitude
                local vel    = limb.AssemblyLinearVelocity
                if dist <= GUARD_TRIGGER_RANGE
                    and vel.Magnitude >= 8
                    and dist > 0.01
                    and vel:Dot(toHead.Unit) > 4
                then
                    return true
                end
            end
        end
        return false
    end
    for _, model in ipairs(CollectionService:GetTagged(RagdollRig.Tag or "HP_Fighter")) do
        if check(model) then return true end
    end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character and check(plr.Character) then return true end
    end
    return false
end

local wrappedOnHits = setmetatable({}, { __mode = "k" })

local function wrapOnHit(opts)
    if type(opts) ~= "table" or type(opts.onHit) ~= "function" or wrappedOnHits[opts] then return end
    wrappedOnHits[opts] = true
    local origOnHit = opts.onHit
    opts.onHit = function(hitData, ...)
        if FEAT.customKnockup and type(hitData) == "table" and typeof(hitData.velocity) == "Vector3" then
            local maxAllowed  = targetCfg.MaxHitSpeed or 90
            local minAllowed  = targetCfg.MinHitSpeed or 5
            local targetSpeed = math.clamp(FEAT.outgoingSpeed, minAllowed, maxAllowed)
            local dir = hitData.velocity.Magnitude > 0.01 and hitData.velocity.Unit or Vector3.new(0, 0, -1)
            local cloned = table.clone(hitData)
            cloned.velocity = dir * targetSpeed
            return origOnHit(cloned, ...)
        end
        return origOnHit(hitData, ...)
    end
end

if type(getgc) == "function" and LocalPlayer.Character then
    for _, obj in ipairs(getgc(true)) do
        if type(obj) == "table"
            and rawget(obj, "char") == LocalPlayer.Character
            and not rawget(obj, "destroyed")
            and type(rawget(obj, "opts")) == "table"
        then
            activeCtrl = obj
            wrapOnHit(obj.opts)
        end
    end
end

if makeWritable(Controller) then

    local origNew = Controller.new
    Controller.new = function(char, opts, ...)
        local ctrl = origNew(char, opts, ...)
        if char == LocalPlayer.Character then
            activeCtrl = ctrl
            if type(opts) == "table" then wrapOnHit(opts) end
        end
        return ctrl
    end

    local origSpend = Controller._spend
    if origSpend then
        Controller._spend = function(self, amount)
            if FEAT.infiniteStamina and self.char == LocalPlayer.Character then return end
            return origSpend(self, amount)
        end
    end

    local origDetect = Controller._detectBodyHits
    if origDetect then
        Controller._detectBodyHits = function(self, ...)
            if FEAT.noWallSlam and self.char == LocalPlayer.Character then return end
            return origDetect(self, ...)
        end
    end

    local origReceiveHit = Controller.receiveHit
    if origReceiveHit then
        Controller.receiveHit = function(self, part, impulse, getUpLoss, balanceLoss, extraVel, localPos, ...)
            if self.char == LocalPlayer.Character then
                if FEAT.unbreakBalance then
                    getUpLoss   = 0
                    balanceLoss = 0
                end
                if FEAT.customKnockup then
                    local mult = FEAT.incomingMult
                    if typeof(impulse)    == "Vector3" then impulse    = impulse    * mult end
                    if typeof(extraVel)   == "Vector3" then extraVel   = extraVel   * mult end
                    if type(getUpLoss)   == "number"  then getUpLoss   = getUpLoss  * mult end
                    if type(balanceLoss) == "number"  then balanceLoss = balanceLoss * mult end
                end
            end
            return origReceiveHit(self, part, impulse, getUpLoss, balanceLoss, extraVel, localPos, ...)
        end
    end

    local origStep = Controller.step
    Controller.step = function(self, dt)
        local isMe = self.char == LocalPlayer.Character

        if isMe then
            if FEAT.infiniteStamina then
                local mult  = (self.char and self.char:GetAttribute("HP_UpgradeEnergy")) or 1
                self.stamina    = (targetCfg.MaxStamina or 100) * mult
                self.exhaustion = 0
            end

            if FEAT.unbreakBalance then
                self.fallen      = false
                self.fallenRate  = 0
                self.balanceLoss = 0
                self.getUpRate   = 1
                self.koBlend     = 0
            end

            if FEAT.airControl
                and type(self.opts) == "table"
                and makeWritable(self.opts)
            then
                self.opts.airControl = true
            end

            if FEAT.autoGuard
                and not self.destroyed
                and self.state ~= "dead"
                and not self.driving
                and self.char:GetAttribute("Unconscious") ~= true
            then
                local myHead  = self.parts and self.parts.Head
                local grabbing = self.grab and (self.grab.Left or self.grab.Right)
                if myHead and not grabbing and hasIncomingStrike(self.char, myHead) then
                    self.input.guardLeft  = true
                    self.input.guardRight = true
                    self.highGuard        = 1
                    self.guardStrike      = 0
                    autoGuarding[self]    = true
                elseif autoGuarding[self] then
                    self.input.guardLeft  = false
                    self.input.guardRight = false
                    autoGuarding[self]    = nil
                end
            end
        end

        local res = origStep(self, dt)

        if isMe and FEAT.unbreakBalance then
            self.fallen      = false
            self.fallenRate  = 0
            self.balanceLoss = 0
            self.koBlend     = 0
        end

        return res
    end

end

local killAuraConn = RunService.Heartbeat:Connect(function()
    if not FEAT.killAura then return end
    local myChar = LocalPlayer.Character
    if not myChar then return end

    if not activeCtrl or activeCtrl.destroyed or activeCtrl.char ~= myChar then
        local now = os.clock()
        if now - lastGcScan >= 0.35 then
            lastGcScan = now
            activeCtrl = findLocalController(myChar)
        end
    end

    local ctrl = activeCtrl
    if not ctrl or ctrl.destroyed or ctrl.state == "dead" or ctrl.driving then return end
    if not ctrl.opts or type(ctrl.opts.onHit) ~= "function" then return end
    if myChar:GetAttribute("Unconscious") == true then return end

    local myTorso   = ctrl.parts and ctrl.parts.UpperTorso
    local leftHand  = ctrl.parts and ctrl.parts.LeftHand
    local rightHand = ctrl.parts and ctrl.parts.RightHand
    if not myTorso or not (leftHand or rightHand) then return end

    local now       = os.clock()
    local minSpeed  = math.max(targetCfg.MinHitSpeed or 5, 6)
    local maxSpeed  = targetCfg.MaxHitSpeed or 90
    local hitSpeed  = math.clamp(maxSpeed - 8, minSpeed, maxSpeed)
    local fighters  = collectFighters(myChar)

    local nearestEnemy, nearestDist = nil, FEAT.auraRange
    for _, entry in ipairs(fighters) do
        local dist = (entry.root.Position - myTorso.Position).Magnitude
        if dist <= FEAT.auraRange then
            local scoreDist = dist + (entry.unconscious and 3 or 0)
            if not nearestEnemy or scoreDist < nearestDist then
                nearestEnemy = entry.root
                nearestDist  = scoreDist
            end
        end
    end

    local manualGuard = ctrl.input.guardLeft or ctrl.input.guardRight

    if nearestEnemy and not manualGuard then
        aimToward(ctrl, nearestEnemy.Position)
        if now - lastSwingAt >= FEAT.auraCooldown then
            local nextSide     = (lastSwingSide == "Left") and "Right" or "Left"
            local fallbackSide = (nextSide      == "Left") and "Right" or "Left"
            local chosenSide   = nil
            if ctrl.grab and not ctrl.grab[nextSide] then
                chosenSide = nextSide
            elseif ctrl.grab and not ctrl.grab[fallbackSide] then
                chosenSide = fallbackSide
            end
            if chosenSide then
                ctrl.input["thrust" .. chosenSide] = true
                lastSwingSide = chosenSide
                lastSwingAt   = now
            end
        end
    elseif not manualGuard and ctrl.input.aimTarget ~= nil then
        ctrl.input.aimTarget = nil
    end

    local hands = {}
    if rightHand and not (ctrl.grab and ctrl.grab.Right) then table.insert(hands, rightHand) end
    if leftHand  and not (ctrl.grab and ctrl.grab.Left)  then table.insert(hands, leftHand)  end
    if #hands == 0 then return end

    for _, entry in ipairs(fighters) do
        if (ctrl.climbing[entry.model] or 0) <= now then
            local roughDist = (entry.root.Position - myTorso.Position).Magnitude
            if roughDist <= FEAT.auraRange + 2 then
                local cdTable = ctrl.cooldowns[entry.model]
                if not cdTable then cdTable = {} ctrl.cooldowns[entry.model] = cdTable end
                for _, striker in ipairs(hands) do
                    local lastHit = cdTable[striker.Name]
                    if not lastHit or (now - lastHit) >= FEAT.auraCooldown then
                        local hitPart = pickBestHitPart(entry.model, striker.Position)
                        if hitPart then
                            local delta = hitPart.Position - striker.Position
                            local dir   = delta.Magnitude > 0.01 and delta.Unit or myTorso.CFrame.LookVector
                            cdTable[striker.Name] = now
                            pcall(ctrl.opts.onHit, {
                                part      = striker,
                                target    = hitPart,
                                character = entry.model,
                                velocity  = dir * hitSpeed,
                            })
                            break
                        end
                    end
                end
            end
        end
    end
end)

local noClipStates = setmetatable({}, { __mode = "k" })

local function restoreNoClip()
    for part, canCollide in pairs(noClipStates) do
        if part and part.Parent then
            pcall(function()
                part.CanCollide = canCollide
            end)
        end
        noClipStates[part] = nil
    end
end

local noClipConn = RunService.Stepped:Connect(function()
    local char = LocalPlayer.Character
    if FEAT.noClip and char then
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                if noClipStates[part] == nil then
                    noClipStates[part] = part.CanCollide
                end
                if part.CanCollide then
                    part.CanCollide = false
                end
            end
        end
    else
        restoreNoClip()
    end
end)

local Window = Rayfield:CreateWindow({
    name = "Avellé",
    subtitle = "HalfPunch",
    sidebarLayout = true,
    theme = "cobalt",
})

local Combat = Window:CreateTab({ name = "Combat", icon = "swords" })
local Player = Window:CreateTab({ name = "Player", icon = "user-round" })

Combat:CreateSection({ name = "Aura" })

Combat:CreateToggle({
    name = "Kill Aura",
    flag = "killAura",
    value = false,
    callback = function(value)
        FEAT.killAura = value
    end,
})

Combat:CreateSlider({
    name = "Range",
    flag = "auraRange",
    range = { 3, 30 },
    increment = 0.1,
    value = 10.5,
    callback = function(value)
        FEAT.auraRange = value
    end,
})

Combat:CreateSlider({
    name = "Cooldown",
    flag = "auraCooldown",
    range = { 0.05, 1 },
    increment = 0.01,
    value = 0.13,
    callback = function(value)
        FEAT.auraCooldown = value
    end,
})

Combat:CreateDropdown({
    name = "Target Part",
    flag = "auraTargetPart",
    options = { "Head", "UpperTorso", "LowerTorso" },
    value = "Head",
    callback = function(value)
        FEAT.auraTargetPart = value
    end,
})

Combat:CreateSection({ name = "Defense" })

Combat:CreateToggle({
    name = "Auto Guard",
    flag = "autoGuard",
    value = false,
    callback = function(value)
        FEAT.autoGuard = value
        applyGuardConfig()
    end,
})

Combat:CreateToggle({
    name = "Unbreakable Balance",
    flag = "unbreakBalance",
    value = false,
    callback = function(value)
        FEAT.unbreakBalance = value
        applyBalance()
    end,
})

Combat:CreateToggle({
    name = "No Wall Slam",
    flag = "noWallSlam",
    value = false,
    callback = function(value)
        FEAT.noWallSlam = value
        applyNoWallSlam()
    end,
})

Combat:CreateSection({ name = "Knockup" })

Combat:CreateToggle({
    name = "Custom Knockup",
    flag = "customKnockup",
    value = false,
    callback = function(value)
        FEAT.customKnockup = value
        applyKnockupConfig()
    end,
})

Combat:CreateSlider({
    name = "Outgoing Speed",
    flag = "outgoingSpeed",
    range = { 5, 300 },
    increment = 1,
    value = 90,
    callback = function(value)
        FEAT.outgoingSpeed = value
        if FEAT.customKnockup then applyKnockupConfig() end
    end,
})

Combat:CreateSlider({
    name = "Incoming Multiplier",
    flag = "incomingMult",
    range = { 0, 1 },
    increment = 0.01,
    value = 0.2,
    callback = function(value)
        FEAT.incomingMult = value
        if FEAT.customKnockup then applyKnockupConfig() end
    end,
})

Player:CreateSection({ name = "Flight" })

Player:CreateToggle({
    name = "Fly",
    flag = "fly",
    value = false,
    callback = function(value)
        FEAT.fly = value
        targetCfg.FlySpeed = FEAT.flySpeed
        applyFly(LocalPlayer.Character)
    end,
})

Player:CreateSlider({
    name = "Fly Speed",
    flag = "flySpeed",
    range = { 10, 300 },
    increment = 1,
    value = 45,
    callback = function(value)
        FEAT.flySpeed = value
        targetCfg.FlySpeed = value
        if FEAT.fly then applyFly(LocalPlayer.Character) end
    end,
})

Player:CreateSection({ name = "Movement" })

Player:CreateToggle({
    name = "Movement Boost",
    flag = "movementBoost",
    value = false,
    callback = function(value)
        FEAT.movementBoost = value
        applyMovement()
    end,
})

Player:CreateSlider({
    name = "Speed Multiplier",
    flag = "speedMult",
    range = { 1, 6 },
    increment = 0.05,
    value = 1.65,
    callback = function(value)
        FEAT.speedMult = value
        if FEAT.movementBoost then applyMovement() end
    end,
})

Player:CreateSlider({
    name = "Jump Multiplier",
    flag = "jumpMult",
    range = { 1, 6 },
    increment = 0.05,
    value = 1.5,
    callback = function(value)
        FEAT.jumpMult = value
        if FEAT.movementBoost then applyMovement() end
    end,
})

Player:CreateSection({ name = "Control" })

Player:CreateToggle({
    name = "Air Control",
    flag = "airControl",
    value = false,
    callback = function(value)
        FEAT.airControl = value
    end,
})

Player:CreateToggle({
    name = "No Clip",
    flag = "noClip",
    value = false,
    callback = function(value)
        FEAT.noClip = value
    end,
})

Player:CreateToggle({
    name = "Infinite Stamina",
    flag = "infiniteStamina",
    value = false,
    callback = function(value)
        FEAT.infiniteStamina = value
    end,
})

Player:CreateSection({ name = "System" })

local stopped = false
local function stopHub()
    if stopped then return end
    stopped = true

    FEAT.killAura = false
    FEAT.noClip = false
    FEAT.fly = false
    FEAT.movementBoost = false
    FEAT.autoGuard = false
    FEAT.unbreakBalance = false
    FEAT.noWallSlam = false
    FEAT.customKnockup = false
    FEAT.infiniteStamina = false
    FEAT.airControl = false

    pcall(applyMovement)
    pcall(applyBalance)
    pcall(applyNoWallSlam)
    pcall(applyGuardConfig)
    pcall(applyKnockupConfig)
    pcall(function()
        if LocalPlayer.Character then
            LocalPlayer.Character:SetAttribute("HP_Fly", false)
        end
    end)

    pcall(restoreNoClip)

    if killAuraConn then pcall(function() killAuraConn:Disconnect() end) end
    if noClipConn then pcall(function() noClipConn:Disconnect() end) end
    if characterAddedConn then pcall(function() characterAddedConn:Disconnect() end) end

    if Window and not Window.unloaded then
        pcall(function() Window:Unload() end)
    end

    if env.__HPHubStop == stopHub then
        env.__HPHubStop = nil
    end
end

env.__HPHubStop = stopHub

Player:CreateButton({
    name = "Unload",
    callback = stopHub,
})

