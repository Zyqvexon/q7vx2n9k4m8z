local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local Config = require(ReplicatedStorage.Shared.Config)
local Basketball = ReplicatedStorage:WaitForChild("Basketball")
local HoopsConfig

pcall(function()
    local Module = Basketball:FindFirstChild("HoopsConfig") or Basketball:WaitForChild("HoopsConfig", 5)
    if Module then
        HoopsConfig = require(Module)
    end
end)

local Flags = {
    AutoClick = false,
    AutoRebirth = false,
    AutoAscend = false,
    AutoPrestige = false,
    AutoDaily = false,
    AutoPlaytime = false,
    AutoCollectWins = false,
    AutoPlayBasketball = false
}

local ClickCPS = 15

local Workers = {
    Click = false,
    Progress = false,
    Rewards = false,
    Wins = false,
    Basketball = false
}

local ClaimedPlaytime = {}
local DailyClaimed = false
local ReturnDetected = false

local LastShotAt = 0
local LastStealAt = 0
local LastBlockAt = 0
local LastEarlyBlockAt = 0
local LastStepbackAt = 0
local LastDunkAt = 0
local LastMeterWarning = 0
local LastMeterScanAt = 0
local CachedMeterOuter
local CachedMeterInner
local CachedMeterGreen
local CachedMeterFill
local LastHoopScanAt = 0
local CachedHoopPosition
local PreviousPossession = 0
local LastLooseBallAt = -math.huge
local LastShotEndedAt = -math.huge
local PreviousShotActive = false
local ReboundResetPending = false
local ReboundTarget
local LaneRepositioning = false
local LaneSide = 1
local LaneRepositionTarget
local LaneRepositionStartedAt = 0
local AttackLaneIndex = 2
local LastCrossAt = 0
local LastLaneSwitchAt = 0
local LastFakeAt = 0
local LastTacticalMoveAt = 0
local LastOpponentPosition
local LastOpponentSampleAt = 0
local LastOpponentVelocity = Vector3.zero
local StepbackShotPending = false
local StepbackShotAt = 0
local AttackPlan = "drive"
local AttackPlanAt = 0
local NextAttackThink = 0
local DriveBurstUntil = 0
local DriveCombo = 0
local DriveLane = math.random() < 0.5 and -1 or 1
local NextStealAt = 0
local NextTimedBlockAt = 0

local HeldMoveKeys = {}
local LastMovePosition
local LastMoveProgress = 0

local VirtualInputManager

pcall(function()
    VirtualInputManager = game:GetService("VirtualInputManager")
end)

local WindUI = loadstring(game:HttpGet(
    "https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"
))()

pcall(function()
    WindUI:SetNotificationLower(true)
end)

local Window = WindUI:CreateWindow({
    Title = "Basketball Automation",
    Icon = "basketball",
    Author = "WindUI",
    Folder = "BasketballAutomation",
    Theme = "Dark",
    Size = UDim2.fromOffset(600, 480),
    MinSize = Vector2.new(340, 300),
    ToggleKey = Enum.KeyCode.RightShift
})

local MainTab = Window:Tab({
    Title = "Main",
    Icon = "mouse-pointer-click"
})

local ProgressTab = Window:Tab({
    Title = "Progression",
    Icon = "trending-up"
})

local RewardsTab = Window:Tab({
    Title = "Rewards",
    Icon = "gift"
})

local WinsTab = Window:Tab({
    Title = "Wins",
    Icon = "trophy"
})

local BasketballTab = Window:Tab({
    Title = "Basketball",
    Icon = "dribbble"
})

local function Notify(Title, Content)
    pcall(function()
        WindUI:Notify({
            Title = Title,
            Content = Content,
            Duration = 4
        })
    end)
end

local function GetAttribute(Name)
    return tonumber(Player:GetAttribute(Name)) or 0
end

local function SafeInvoke(Remote, ...)
    if not Remote or not Remote:IsA("RemoteFunction") then
        return false
    end

    local Arguments = table.pack(...)

    local Success, Result = pcall(function()
        return Remote:InvokeServer(
            table.unpack(Arguments, 1, Arguments.n)
        )
    end)

    if not Success then
        return false
    end

    return Result == true, Result
end

local function SafeFire(Remote, ...)
    if not Remote or not Remote:IsA("RemoteEvent") then
        return false
    end

    local Arguments = table.pack(...)

    return pcall(function()
        Remote:FireServer(
            table.unpack(Arguments, 1, Arguments.n)
        )
    end)
end

local function ToNumber(Value)
    local Direct = tonumber(Value)

    if Direct then
        return Direct
    end

    if type(Value) ~= "string" then
        return nil
    end

    local Number, Suffix = Value:match("^%s*([%d%.]+)%s*([KMBT]?)%s*$")

    if not Number then
        return nil
    end

    local Multipliers = {
        K = 1e3,
        M = 1e6,
        B = 1e9,
        T = 1e12
    }

    return tonumber(Number) * (Multipliers[Suffix] or 1)
end

local function GetRoot()
    local Character = Player.Character
    return Character and Character:FindFirstChild("HumanoidRootPart")
end

local function GetHumanoid()
    local Character = Player.Character
    return Character and Character:FindFirstChildOfClass("Humanoid")
end

local function IsMatchBusy()
    return Player:GetAttribute("InFight") == true
        or Player:GetAttribute("Fighting") == true
        or Player:GetAttribute("BallMatch") == true
        or Player:GetAttribute("InTower") == true
end

local function IsBusy()
    return Player:GetAttribute("InIntro") == true
        or IsMatchBusy()
        or Player:GetAttribute("HoopSpot") ~= nil
end

local function TeleportTo(Position, LookAt)
    local Root = GetRoot()

    if not Root or not Position then
        return false
    end

    local Destination = Position + Vector3.new(0, 3, 0)

    if LookAt then
        local Target = Vector3.new(
            LookAt.X,
            Destination.Y,
            LookAt.Z
        )

        if (Target - Destination).Magnitude > 0.1 then
            Root.CFrame = CFrame.lookAt(Destination, Target)
        else
            Root.CFrame = CFrame.new(Destination)
        end
    else
        Root.CFrame = CFrame.new(Destination)
    end

    Root.AssemblyLinearVelocity = Vector3.zero
    Root.AssemblyAngularVelocity = Vector3.zero

    return true
end

local function TouchPart(Part)
    local Root = GetRoot()

    if not Root or not Part or not Part:IsA("BasePart") then
        return
    end

    if typeof(firetouchinterest) == "function" then
        pcall(firetouchinterest, Root, Part, 0)
        task.wait(0.12)
        pcall(firetouchinterest, Root, Part, 1)
    end
end

local function StartClickWorker()
    if Workers.Click then
        return
    end

    Workers.Click = true

    task.spawn(function()
        while Flags.AutoClick do
            SafeFire(Remotes:FindFirstChild("Click"))
            task.wait(1 / math.clamp(ClickCPS, 1, 15))
        end

        Workers.Click = false
    end)
end

local function CanRebirth()
    local Rebirths = GetAttribute("Rebirths")
    local Level = GetAttribute("Level")

    local Success, MaxLevel = pcall(function()
        return Config.MaxLevel(Rebirths)
    end)

    return Success
        and tonumber(MaxLevel) ~= nil
        and Level >= tonumber(MaxLevel)
end

local function CanAscend()
    local Ascends = GetAttribute("Ascends")
    local Prestige = GetAttribute("Prestige")
    local Wins = GetAttribute("Wins")

    if Ascends >= (tonumber(Config.MaxAscends) or math.huge) then
        return false
    end

    local Success, Cost = pcall(function()
        return Config.AscendCost(Ascends, Prestige)
    end)

    if not Success then
        return false
    end

    Cost = ToNumber(Cost)

    return Cost ~= nil and Wins >= Cost
end

local function CanPrestige()
    local Prestige = GetAttribute("Prestige")
    local Wins = GetAttribute("Wins")

    if Prestige >= (tonumber(Config.MaxPrestige) or math.huge) then
        return false
    end

    local Success, Cost = pcall(function()
        return Config.PrestigeCost(Prestige)
    end)

    if not Success then
        return false
    end

    Cost = ToNumber(Cost)

    return Cost ~= nil and Wins >= Cost
end

local function StartProgressWorker()
    if Workers.Progress then
        return
    end

    Workers.Progress = true

    task.spawn(function()
        while Flags.AutoRebirth or Flags.AutoAscend or Flags.AutoPrestige do
            if not IsBusy() then
                if Flags.AutoRebirth and CanRebirth() then
                    local Success = SafeInvoke(Remotes:FindFirstChild("Rebirth"))

                    if Success then
                        Notify("Auto Rebirth", "Rebirth completed.")
                        task.wait(2)
                    end

                elseif Flags.AutoAscend and CanAscend() then
                    local Success = SafeInvoke(Remotes:FindFirstChild("Ascend"))

                    if Success then
                        Notify("Auto Ascend", "Ascend completed.")
                        task.wait(2)
                    end

                elseif Flags.AutoPrestige and CanPrestige() then
                    local Success = SafeInvoke(Remotes:FindFirstChild("Prestige"))

                    if Success then
                        Notify("Auto Prestige", "Prestige completed.")
                        task.wait(2)
                    end
                end
            end

            task.wait(1)
        end

        Workers.Progress = false
    end)
end

local function IsDailyReady()
    local Last = GetAttribute("DailyLast")
    local Day = GetAttribute("DailyDay")

    if Last == 0 and Day > 0 then
        Last = Day * 86400
    end

    if Last == 0 then
        return true
    end

    return math.floor(workspace:GetServerTimeNow()) - Last >= 86400
end

local function IsPlaytimeClaimed(Index)
    local Claimed = Player:GetAttribute("PlaytimeClaimed") or ""

    if table.find(string.split(Claimed, ","), tostring(Index)) then
        return true
    end

    return ClaimedPlaytime[Index] == true
end

local function IsPlaytimeReady(Index, Reward)
    if IsPlaytimeClaimed(Index) then
        return false
    end

    local SessionStart = GetAttribute("SessionStart")
    local RequiredSeconds = (tonumber(Reward.Minutes) or 0) * 60
    local CurrentTime = math.floor(workspace:GetServerTimeNow())

    return CurrentTime - SessionStart >= RequiredSeconds
end

local function StartRewardsWorker()
    if Workers.Rewards then
        return
    end

    Workers.Rewards = true

    task.spawn(function()
        local NextDailyAttempt = 0

        while Flags.AutoDaily or Flags.AutoPlaytime do
            if not IsBusy() then
                if Flags.AutoDaily
                    and not DailyClaimed
                    and os.clock() >= NextDailyAttempt
                    and IsDailyReady()
                then
                    local Success = SafeInvoke(
                        Remotes:FindFirstChild("Rewards"),
                        "Daily"
                    )

                    if Success then
                        DailyClaimed = true
                        Notify("Daily Reward", "Daily reward claimed.")
                    else
                        NextDailyAttempt = os.clock() + 15
                    end
                end

                if Flags.AutoPlaytime then
                    for Index, Reward in ipairs(Config.PlaytimeRewards or {}) do
                        if not Flags.AutoPlaytime then
                            break
                        end

                        if IsPlaytimeReady(Index, Reward) then
                            local Success = SafeInvoke(
                                Remotes:FindFirstChild("Rewards"),
                                "Playtime",
                                Index
                            )

                            if Success then
                                ClaimedPlaytime[Index] = true

                                Notify(
                                    "Playtime Reward",
                                    "Claimed reward " .. tostring(Index) .. "."
                                )

                                task.wait(0.5)
                            end
                        end
                    end
                end
            end

            task.wait(1)
        end

        Workers.Rewards = false
    end)
end

local function GetStageData()
    local World = math.max(1, GetAttribute("World"))

    local Success, Stages = pcall(function()
        if Config.StagesFor then
            return Config.StagesFor(World)
        end

        return Config.Stages
    end)

    if Success and type(Stages) == "table" then
        return Stages
    end

    return nil
end

local function GetHighestEligibleStage()
    local Stages = GetStageData()

    if not Stages then
        return 1
    end

    local Voice = GetAttribute("Voice")
    local Highest = 1

    for Index = 2, #Stages do
        local Data = Stages[Index]
        local Required = Data and tonumber(Data.OpponentFame)

        if Required and Voice >= Required then
            Highest = Index
        else
            break
        end
    end

    return Highest
end

local function GetStageModel(Index)
    local Game = workspace:FindFirstChild("Game")
    local Stages = Game and Game:FindFirstChild("Stages")

    if not Stages then
        return nil
    end

    return Stages:FindFirstChild("Stage" .. tostring(Index))
end

local function GetObjectPosition(Object)
    if not Object then
        return nil
    end

    if typeof(Object) == "Vector3" then
        return Object
    end

    if typeof(Object) == "CFrame" then
        return Object.Position
    end

    if typeof(Object) ~= "Instance" then
        return nil
    end

    if Object:IsA("BasePart") then
        return Object.Position
    end

    if Object:IsA("Attachment") then
        return Object.WorldPosition
    end

    if Object:IsA("Model") then
        return Object:GetPivot().Position
    end

    return nil
end

local function GetStageOpponent(Index)
    local Singers = workspace:FindFirstChild("LocalSingers")

    if Singers then
        local Opponent = Singers:FindFirstChild("Opponent" .. tostring(Index))

        if Opponent then
            local Root = Opponent:FindFirstChild("HumanoidRootPart", true)

            if Root and Root:IsA("BasePart") then
                return Opponent, Root
            end
        end
    end

    local Stage = GetStageModel(Index)

    if Stage then
        for _, Object in ipairs(Stage:GetDescendants()) do
            if Object:IsA("Model") then
                local Root = Object:FindFirstChild("HumanoidRootPart")

                if Root then
                    return Object, Root
                end
            end
        end
    end

    return nil, nil
end

local function GetStageWaypoint(Index)
    local _, BossRoot = GetStageOpponent(Index)

    if BossRoot then
        return BossRoot.Position - BossRoot.CFrame.LookVector * 5, BossRoot.Position
    end

    local Stage = GetStageModel(Index)

    if not Stage then
        return nil
    end

    local Markers = Stage:FindFirstChild("Markers")
    local OpponentSpot = Markers and Markers:FindFirstChild("OpponentSpot", true)

    local Position = GetObjectPosition(OpponentSpot)

    if Position then
        return Position, nil, OpponentSpot
    end

    local ReturnPad = Stage:FindFirstChild("ReturnFree", true)
    Position = GetObjectPosition(ReturnPad)

    if Position then
        return Position
    end

    if Stage:IsA("Model") then
        return Stage:GetPivot().Position
    end

    return nil
end

local function GetFreeReturnPad(Highest)
    for Index = Highest, 1, -1 do
        local Stage = GetStageModel(Index)

        if Stage then
            local Pad = Stage:FindFirstChild("ReturnFree", true)

            if Pad and Pad:IsA("BasePart") then
                return Pad
            end
        end
    end

    return nil
end

local function RunAutoCollect()
    if IsMatchBusy() or Player:GetAttribute("HoopSpot") then
        return
    end

    local Highest = GetHighestEligibleStage()
    local Defeated = GetAttribute("Defeated")

    for Index = math.max(1, Defeated + 1), Highest do
        if not Flags.AutoCollectWins then
            return
        end

        local Position, LookAt, TouchTarget = GetStageWaypoint(Index)

        if Position then
            TeleportTo(Position, LookAt)
            task.wait(0.3)

            if TouchTarget and TouchTarget:IsA("BasePart") then
                TouchPart(TouchTarget)
            end
        end
    end

    if not Flags.AutoCollectWins then
        return
    end

    local Pad = GetFreeReturnPad(Highest)

    if not Pad then
        Notify("Auto Collect Wins", "Could not find a free return pad.")
        return
    end

    local Root = GetRoot()

    if not Root then
        return
    end

    local WinsBefore = GetAttribute("Wins")
    ReturnDetected = false

    local Destination = Pad.CFrame * CFrame.new(
        0,
        Pad.Size.Y / 2 + Root.Size.Y / 2 - 0.1,
        0
    )

    Root.CFrame = Destination
    Root.AssemblyLinearVelocity = Vector3.zero

    TouchPart(Pad)

    local Started = os.clock()

    while Flags.AutoCollectWins and os.clock() - Started < 6 do
        if ReturnDetected or GetAttribute("Wins") > WinsBefore then
            Notify(
                "Wins Collected",
                "Collected wins from stage " .. tostring(Highest) .. "."
            )
            return
        end

        task.wait(0.1)
    end
end

local EffectRemote = Remotes:FindFirstChild("Effect")

if EffectRemote and EffectRemote:IsA("RemoteEvent") then
    EffectRemote.OnClientEvent:Connect(function(EffectName)
        if EffectName == "Return" then
            ReturnDetected = true
        end
    end)
end

local function StartWinsWorker()
    if Workers.Wins then
        return
    end

    Workers.Wins = true

    task.spawn(function()
        while Flags.AutoCollectWins do
            local Success, ErrorMessage = pcall(RunAutoCollect)

            if not Success then
                Notify("Auto Collect Error", tostring(ErrorMessage))
            end

            task.wait(3)
        end

        Workers.Wins = false
    end)
end

local function GetBasketballModules()
    local PlayerScripts = Player:FindFirstChild("PlayerScripts")

    if not PlayerScripts then
        return nil, nil
    end

    local Client = PlayerScripts:FindFirstChild("HoopsClient")

    if not Client then
        return nil, nil
    end

    local HUDModule = Client:FindFirstChild("HUD")
    local MatchModule = Client:FindFirstChild("Match")

    if not HUDModule or not MatchModule then
        return nil, nil
    end

    local HUDSuccess, HUD = pcall(require, HUDModule)
    local MatchSuccess, Match = pcall(require, MatchModule)

    if not HUDSuccess or not MatchSuccess then
        return nil, nil
    end

    return HUD, Match
end

local function GetCourtOrigin(State)
    local Court = State and State.court

    if not Court then
        return nil
    end

    if typeof(Court.Origin) == "Vector3" then
        return Court.Origin
    end

    if typeof(Court.Origin) == "CFrame" then
        return Court.Origin.Position
    end

    return nil
end

local function ClampCourtTarget(State, Target, Margin)
    if typeof(Target) ~= "Vector3" then
        return Target
    end

    local Origin = GetCourtOrigin(State)
    local Bounds = Config.BOUNDS

    if not Origin or type(Bounds) ~= "table" then
        return Target
    end

    Margin = math.max(0, tonumber(Margin) or 3.0)

    local MinX = tonumber(Bounds.MinX) or -6.5
    local MaxX = tonumber(Bounds.MaxX) or 49
    local MaxZ = tonumber(Bounds.MaxZ) or 25

    local LocalX = Target.X - Origin.X
    local LocalZ = Target.Z - Origin.Z

    LocalX = math.clamp(LocalX, MinX + Margin, MaxX - Margin)
    LocalZ = math.clamp(LocalZ, -MaxZ + Margin, MaxZ - Margin)

    return Vector3.new(Origin.X + LocalX, Target.Y, Origin.Z + LocalZ)
end

local function GetWorldPosition(Object, Origin)
    if not Object then
        return nil
    end

    if typeof(Object) == "Instance" then
        return GetObjectPosition(Object)
    end

    if typeof(Object) == "Vector3" then
        if Origin and Object.Magnitude < 100 then
            return Origin + Object
        end

        return Object
    end

    if type(Object) ~= "table" then
        return GetObjectPosition(Object)
    end

    local Root = Object.root or Object.Root

    if Root and typeof(Root) == "Instance" and Root:IsA("BasePart") then
        return Root.Position
    end

    local Position = Object.pos
        or Object.Position
        or Object.position
        or Object.Pos

    if typeof(Position) == "Vector3" then
        if Origin and Position.Magnitude < 100 then
            return Origin + Position
        end

        return Position
    end

    return nil
end

local function GetOpponent(State)
    for _, Name in ipairs({"bot", "him", "opponent", "enemy"}) do
        local Candidate = State and State[Name]

        if type(Candidate) == "table" then
            return Candidate
        end
    end

    return nil
end

local function GetOpponentVelocity(Opponent, OpponentPosition, Now)
    if not OpponentPosition then
        LastOpponentPosition = nil
        LastOpponentSampleAt = 0
        LastOpponentVelocity = Vector3.zero
        return Vector3.zero
    end

    local Velocity
    if Opponent then
        local Candidate = Opponent.vel
            or Opponent.Vel
            or Opponent.velocity
            or Opponent.Velocity

        if typeof(Candidate) == "Vector3" then
            Velocity = Vector3.new(Candidate.X, 0, Candidate.Z)
        end
    end

    if (not Velocity or Velocity.Magnitude < 0.05)
        and LastOpponentPosition
        and LastOpponentSampleAt > 0
    then
        local Elapsed = math.max(0.025, Now - LastOpponentSampleAt)
        Velocity = (OpponentPosition - LastOpponentPosition) / Elapsed
        Velocity = Vector3.new(Velocity.X, 0, Velocity.Z)
    end

    Velocity = Velocity or Vector3.zero
    if Velocity.Magnitude > 34 then
        Velocity = Velocity.Unit * 34
    end

    LastOpponentPosition = OpponentPosition
    LastOpponentSampleAt = Now
    LastOpponentVelocity = Velocity
    return Velocity
end

local function GetHoopPosition(State)
    local Court = State and State.court

    if Court then
        local Origin = GetCourtOrigin(State)

        for _, Name in ipairs({"Rim", "rim", "RimPosition", "HoopPosition", "Hoop", "hoop", "Basket"}) do
            local Success, Value = pcall(function()
                return Court[Name]
            end)

            if Success and Value ~= nil then
                if typeof(Value) == "Instance" and Value:IsA("Model") then
                    for _, Part in ipairs(Value:GetDescendants()) do
                        if Part:IsA("BasePart") then
                            local PartName = Part.Name:lower()
                            if PartName == "rim" or PartName == "rimcenter" or PartName == "hoop" then
                                return Part.Position
                            end
                        end
                    end
                    return Value:GetPivot().Position
                end

                local Position = GetObjectPosition(Value)
                if Position then
                    return Position
                end
            end
        end

        local Spot = Court.Spot or Court.spot
        if Spot then
            local Position = GetObjectPosition(Spot.Rim or Spot.rim)
            if Position then
                return Position
            end
        end

        local RimY = tonumber(Court.RimY or Court.rimY)
        if Origin and RimY then
            return Origin + Vector3.new(0, RimY, 0)
        end
    end

    local Root = GetRoot()
    if not Root then
        return nil
    end

    local Now = os.clock()
    local CacheValid = CachedHoopPosition
        and (CachedHoopPosition - Root.Position).Magnitude < 300

    if Now - LastHoopScanAt < (CacheValid and 1.0 or 2.5) then
        return CacheValid and CachedHoopPosition or nil
    end

    LastHoopScanAt = Now
    local Closest
    local ClosestDistance = math.huge

    for _, Object in ipairs(workspace:GetDescendants()) do
        if Object:IsA("BasePart") then
            local Name = Object.Name:lower()
            local ParentName = Object.Parent and Object.Parent.Name:lower() or ""
            local IsRim = Name == "rim" or Name == "rimcenter" or Name == "hoop"
            local IsCourtPart = ParentName:find("court", 1, true) ~= nil

            if IsRim and IsCourtPart then
                local Distance = (Object.Position - Root.Position).Magnitude
                if Distance < ClosestDistance then
                    Closest = Object.Position
                    ClosestDistance = Distance
                end
            end
        end
    end

    CachedHoopPosition = Closest
    return CachedHoopPosition
end

local function GetOutsidePosition(Root, HoopPosition, Distance)
    if not Root or not HoopPosition then
        return nil
    end

    local Away = Vector3.new(
        Root.Position.X - HoopPosition.X,
        0,
        Root.Position.Z - HoopPosition.Z
    )

    if Away.Magnitude < 0.05 then
        local Look = Root.CFrame.LookVector
        Away = Vector3.new(-Look.X, 0, -Look.Z)
    end

    if Away.Magnitude < 0.05 then
        Away = Vector3.new(0, 0, 1)
    end

    return HoopPosition + Away.Unit * Distance
end

local function GetThreePointRadius(LocalPosition)
    if typeof(LocalPosition) == "Vector3" then
        if type(HoopsConfig) == "table" and type(HoopsConfig.arcRadius) == "function" then
            local Success, Radius = pcall(HoopsConfig.arcRadius, LocalPosition)
            if Success and tonumber(Radius) then
                return tonumber(Radius)
            end
        end

        if type(Config.arcRadius) == "function" then
            local Success, Radius = pcall(Config.arcRadius, LocalPosition)
            if Success and tonumber(Radius) then
                return tonumber(Radius)
            end
        end
    end

    return 29.9
end

local function IsThreePointPosition(Me)
    local Position = Me and Me.pos
    if typeof(Position) ~= "Vector3" then
        return false
    end

    if type(HoopsConfig) == "table" and type(HoopsConfig.isThree) == "function" then
        local Success, Result = pcall(HoopsConfig.isThree, Position)
        if Success then
            return Result == true
        end
    end

    if type(Config.isThree) == "function" then
        local Success, Result = pcall(Config.isThree, Position)
        if Success then
            return Result == true
        end
    end

    local Flat = Vector3.new(Position.X, 0, Position.Z)
    return Flat.Magnitude >= GetThreePointRadius(Flat) - 0.4
end

local function GetThreePointTarget(State, Root, HoopPosition)
    local Me = State and State.me
    local Origin = GetCourtOrigin(State)
    local Direction

    if Me and typeof(Me.pos) == "Vector3" then
        Direction = Vector3.new(Me.pos.X, 0, Me.pos.Z)
    end

    if (not Direction or Direction.Magnitude < 0.05) and Root and Origin then
        Direction = Vector3.new(
            Root.Position.X - Origin.X,
            0,
            Root.Position.Z - Origin.Z
        )
    end

    if (not Direction or Direction.Magnitude < 0.05) and Root and HoopPosition then
        Direction = Vector3.new(
            Root.Position.X - HoopPosition.X,
            0,
            Root.Position.Z - HoopPosition.Z
        )
    end

    if not Direction or Direction.Magnitude < 0.05 then
        Direction = Vector3.new(1, 0, 0)
    end

    local Radius = GetThreePointRadius(Direction) + 1.6
    local FlatTarget = Direction.Unit * Radius

    if Origin then
        return Origin + Vector3.new(FlatTarget.X, 0, FlatTarget.Z)
    end

    if HoopPosition then
        return HoopPosition + Vector3.new(FlatTarget.X, 0, FlatTarget.Z)
    end

    return nil
end

local AttackLaneOffsets = {-9.0, 0, 9.0}

local function DistanceToSegment2D(Point, A, B)
    local AB = Vector3.new(B.X - A.X, 0, B.Z - A.Z)
    local AP = Vector3.new(Point.X - A.X, 0, Point.Z - A.Z)
    local LengthSquared = AB:Dot(AB)

    if LengthSquared < 0.001 then
        return AP.Magnitude
    end

    local T = math.clamp(AP:Dot(AB) / LengthSquared, 0, 1)
    local Closest = A + AB * T
    return (Vector3.new(Point.X - Closest.X, 0, Point.Z - Closest.Z)).Magnitude
end

local function GetDunkApproachTarget(State, Root, HoopPosition, OpponentPosition, Me)
    if not Root or not HoopPosition or not Me or typeof(Me.pos) ~= "Vector3" then
        return nil
    end

    local Origin = GetCourtOrigin(State)
    if not Origin then
        local Away = Vector3.new(
            Root.Position.X - HoopPosition.X,
            0,
            Root.Position.Z - HoopPosition.Z
        )
        if Away.Magnitude < 0.05 then
            Away = Vector3.new(1, 0, 0)
        end
        return ClampCourtTarget(State, HoopPosition + Away.Unit * 8.6, 3.8)
    end

    local MyLocal = Vector3.new(Me.pos.X, 0, Me.pos.Z)
    local ApproachX = math.clamp(MyLocal.X, 5.4, 8.8)
    local OpponentLocal

    if OpponentPosition then
        local Predicted = OpponentPosition + LastOpponentVelocity * 0.12
        local Offset = Predicted - OpponentPosition
        if Offset.Magnitude > 1.8 then
            Predicted = OpponentPosition + Offset.Unit * 1.8
        end
        local Relative = Predicted - Origin
        OpponentLocal = Vector3.new(Relative.X, 0, Relative.Z)
    end

    if AttackLaneIndex < 1 or AttackLaneIndex > #AttackLaneOffsets then
        AttackLaneIndex = 2
    end

    local Preferred = AttackLaneIndex
    local BestIndex = Preferred
    local BestScore = -math.huge
    local CurrentScore = -math.huge

    for Index = 1, #AttackLaneOffsets do
        local Candidate = Vector3.new(ApproachX, 0, AttackLaneOffsets[Index])
        local Score = Index == Preferred and 1.1 or 0

        if OpponentLocal then
            local Gap = DistanceToSegment2D(OpponentLocal, MyLocal, Candidate)
            local ExitGap = (OpponentLocal - Candidate).Magnitude
            Score = Score + math.min(Gap, 13) * 1.25
            Score = Score + math.min(ExitGap, 12) * 0.18

            if Gap < 3.2 then
                Score = Score - 9
            elseif Gap < 4.8 then
                Score = Score - 3.2
            end

            if math.abs(AttackLaneOffsets[Index]) < 0.1 then
                Score = Score + 0.35
            end
        else
            Score = Score + (Index == 2 and 2.4 or 0)
        end

        if Index == Preferred then
            CurrentScore = Score
        end

        if Score > BestScore then
            BestScore = Score
            BestIndex = Index
        end
    end

    if BestIndex ~= Preferred and os.clock() - LastLaneSwitchAt > 0.48 then
        if CurrentScore < 2 or BestScore > CurrentScore + 2.0 then
            AttackLaneIndex = BestIndex
            LastLaneSwitchAt = os.clock()
        end
    end

    local LaneZ = AttackLaneOffsets[AttackLaneIndex]
    local Target = Origin + Vector3.new(ApproachX, 0, LaneZ)
    return ClampCourtTarget(State, Target, 4.0)
end

local function GetDefensiveTarget(State, Root, HoopPosition, Opponent, OpponentPosition)
    if not Root or not OpponentPosition then
        return nil
    end

    local Now = os.clock()
    local Velocity = LastOpponentVelocity
    if Opponent and typeof(Opponent.vel) == "Vector3" then
        Velocity = Vector3.new(Opponent.vel.X, 0, Opponent.vel.Z)
    end
    local LeadTime = math.clamp(0.14 + Velocity.Magnitude / 150, 0.14, 0.27)
    local Lead = Velocity * LeadTime

    if Lead.Magnitude > 2.35 then
        Lead = Lead.Unit * 2.35
    end

    local Predicted = OpponentPosition + Lead
    local Target = Predicted

    if HoopPosition then
        local ToHoop = Vector3.new(
            HoopPosition.X - Predicted.X,
            0,
            HoopPosition.Z - Predicted.Z
        )

        if ToHoop.Magnitude > 0.05 then
            local TowardHoop = ToHoop.Unit
            local Lateral = Vector3.new(-TowardHoop.Z, 0, TowardHoop.X)
            local Pressing = (OpponentPosition - Root.Position).Magnitude < 5.0
            local Gap = Pressing and 2.45 or 3.15
            local SideRead = math.clamp(Velocity:Dot(Lateral) * 0.045, -0.65, 0.65)
            local Footwork = math.sin(Now * 2.15) * 0.28
            Target = Predicted + TowardHoop * Gap + Lateral * (SideRead + Footwork)
        end
    end

    return ClampCourtTarget(State, Target, 3.8)
end

local function IsOpponentBlockingShot(Root, HoopPosition, OpponentPosition)
    if not Root or not HoopPosition or not OpponentPosition then
        return false
    end

    local ToHoop = Vector3.new(
        HoopPosition.X - Root.Position.X,
        0,
        HoopPosition.Z - Root.Position.Z
    )
    local Distance = ToHoop.Magnitude

    if Distance < 11.5 then
        return false
    end

    local Direction = ToHoop.Unit
    local ToOpponent = Vector3.new(
        OpponentPosition.X - Root.Position.X,
        0,
        OpponentPosition.Z - Root.Position.Z
    )
    local Along = ToOpponent:Dot(Direction)
    local Lateral = (ToOpponent - Direction * Along).Magnitude

    return Along > 1.2
        and Along < Distance - 1.5
        and Lateral < 4.8
end

local function GetLaneRepositionTarget(Root, HoopPosition, OpponentPosition, Side)
    if not Root or not HoopPosition then
        return nil
    end

    local ToHoop = Vector3.new(
        HoopPosition.X - Root.Position.X,
        0,
        HoopPosition.Z - Root.Position.Z
    )

    if ToHoop.Magnitude < 0.05 then
        return nil
    end

    local Direction = ToHoop.Unit
    local Perpendicular = Vector3.new(-Direction.Z, 0, Direction.X)
    local SidewaysDistance = 7.0

    if OpponentPosition then
        local ToOpponent = Vector3.new(
            OpponentPosition.X - Root.Position.X,
            0,
            OpponentPosition.Z - Root.Position.Z
        )
        local Fraction = math.clamp(ToOpponent:Dot(Direction) / ToHoop.Magnitude, 0.1, 0.9)
        SidewaysDistance = math.clamp(6.2 + (1 - Fraction) * 1.8, 6.2, 8.0)
    end

    return Root.Position + Perpendicular * (SidewaysDistance * Side) + Direction * 1.0
end

local function SetBasketballMode(HUD, Mode)
    if HUD and type(HUD.SetMode) == "function" then
        pcall(HUD.SetMode, Mode)
    end
end

local function SetBasketballAction(HUD, Action, Down, Mode)
    SetBasketballMode(HUD, Mode)

    if HUD and type(HUD.Act) == "function" then
        pcall(HUD.Act, Action, Down)
    end
end

local function TapBasketballAction(HUD, Action, Mode, Duration)
    SetBasketballAction(HUD, Action, true, Mode)
    task.wait(Duration or 0.12)
    SetBasketballAction(HUD, Action, false, Mode)
end

local KeyCodes = {
    W = Enum.KeyCode.W,
    A = Enum.KeyCode.A,
    S = Enum.KeyCode.S,
    D = Enum.KeyCode.D
}

local function SendKey(Key, Down)
    if not VirtualInputManager then
        return false
    end

    local KeyCode = KeyCodes[Key]

    if not KeyCode then
        return false
    end

    local Success = pcall(function()
        VirtualInputManager:SendKeyEvent(
            Down,
            KeyCode,
            false,
            game
        )
    end)

    return Success
end

local function SetMovementKeys(Direction)
    local Wanted = {}

    if Direction.X > 0.18 then
        Wanted.D = true
    elseif Direction.X < -0.18 then
        Wanted.A = true
    end

    if Direction.Z < -0.18 then
        Wanted.W = true
    elseif Direction.Z > 0.18 then
        Wanted.S = true
    end

    for Key in pairs(HeldMoveKeys) do
        if not Wanted[Key] then
            SendKey(Key, false)
            HeldMoveKeys[Key] = nil
        end
    end

    for Key in pairs(Wanted) do
        if not HeldMoveKeys[Key] then
            if SendKey(Key, true) then
                HeldMoveKeys[Key] = true
            end
        end
    end
end

local function ReleaseMovementKeys()
    for Key in pairs(HeldMoveKeys) do
        SendKey(Key, false)
        HeldMoveKeys[Key] = nil
    end
end

Player.CharacterRemoving:Connect(function()
    ReleaseMovementKeys()
    LastMovePosition = nil
    LastMoveProgress = 0
    CachedMeterOuter = nil
    CachedMeterInner = nil
    CachedMeterGreen = nil
    CachedMeterFill = nil
    LastMeterScanAt = 0
end)

Player.CharacterAdded:Connect(function()
    ReleaseMovementKeys()
    LastMovePosition = nil
    LastMoveProgress = 0
    CachedHoopPosition = nil
    LastHoopScanAt = 0
    CachedMeterOuter = nil
    CachedMeterInner = nil
    CachedMeterGreen = nil
    CachedMeterFill = nil
    LastMeterScanAt = 0
end)

local function SetBasketballMovement(HUD, State, Target, Sprint, BoundaryMargin)
    local Root = GetRoot()
    local Me = State and State.me
    local Origin = GetCourtOrigin(State)

    if not Root or not Me or not Target or typeof(Me.pos) ~= "Vector3" then
        return
    end

    Target = ClampCourtTarget(State, Target, BoundaryMargin or 3.0)
    local TargetLocal = Target

    if Origin then
        TargetLocal = Target - Origin
    end

    local Direction = Vector3.new(
        TargetLocal.X - Me.pos.X,
        0,
        TargetLocal.Z - Me.pos.Z
    )

    if Direction.Magnitude < 0.55 then
        Me.want = Vector3.zero
        Me.sprint = false
        Me.sprinting = false
        if HUD and HUD.Input then
            HUD.Input.Move = Vector2.zero
            HUD.Input.Sprint = false
        end
        ReleaseMovementKeys()
        return
    end

    Direction = Direction.Unit

    local Stats = Me.stats or {}
    local BaseSpeed = Sprint and (tonumber(Stats.Sprint) or 21.4)
        or (tonumber(Stats.Run) or 15.4)
    local Speed = math.clamp(BaseSpeed * (Sprint and 1.08 or 1.02), 10, 29)

    Me.want = Direction * Speed
    Me.face = Direction
    Me.sprint = Sprint == true
    Me.sprinting = Sprint == true

    if HUD and HUD.Input then
        HUD.Input.Move = Vector2.new(Direction.X, -Direction.Z)
        HUD.Input.Sprint = Sprint == true
    end

    SetMovementKeys(Direction)

    local Now = os.clock()
    local CurrentRootPosition = Root.Position

    if not LastMovePosition then
        LastMovePosition = CurrentRootPosition
        LastMoveProgress = Now
    elseif (CurrentRootPosition - LastMovePosition).Magnitude > 0.2 then
        LastMovePosition = CurrentRootPosition
        LastMoveProgress = Now
    end

    if Now - LastMoveProgress > 0.65 then
        ReleaseMovementKeys()
        SetMovementKeys(Direction)
        if HUD and HUD.Input then
            HUD.Input.Move = Vector2.new(Direction.X, -Direction.Z)
            HUD.Input.Sprint = Sprint == true
        end
        LastMovePosition = Root.Position
        LastMoveProgress = Now
    end
end

local function IsGuiBranchVisible(Object, StopAt)
    local Current = Object

    while Current and Current ~= StopAt do
        if Current:IsA("GuiObject") and not Current.Visible then
            return false
        end

        if (Current:IsA("ScreenGui") or Current:IsA("BillboardGui")) and not Current.Enabled then
            return false
        end

        Current = Current.Parent
    end

    return true
end

local function FindShotMeter(HUD)
    if CachedMeterOuter and CachedMeterInner and CachedMeterGreen and CachedMeterFill
        and CachedMeterOuter.Parent
        and CachedMeterInner.Parent == CachedMeterOuter
        and CachedMeterGreen.Parent == CachedMeterInner
        and CachedMeterFill.Parent == CachedMeterInner
        and IsGuiBranchVisible(CachedMeterOuter, PlayerGui)
    then
        return CachedMeterOuter, CachedMeterInner, CachedMeterGreen, CachedMeterFill
    end

    if os.clock() - LastMeterScanAt < 0.25 then
        return nil, nil, nil, nil
    end
    LastMeterScanAt = os.clock()

    CachedMeterOuter = nil
    CachedMeterInner = nil
    CachedMeterGreen = nil
    CachedMeterFill = nil

    local Roots = {}
    local function AddRoot(Root)
        if Root then
            for _, Existing in ipairs(Roots) do
                if Existing == Root then
                    return
                end
            end
            table.insert(Roots, Root)
        end
    end

    AddRoot(PlayerGui)
    AddRoot(Player.Character)
    AddRoot(HUD and HUD.Gui)

    for _, Root in ipairs(Roots) do
        local Descendants = Root:GetDescendants()

        for _, Object in ipairs(Descendants) do
            if Object.Name == "Outer" and Object:IsA("GuiObject") then
                local Inner = Object:FindFirstChild("Inner")
                local Green = Inner and Inner:FindFirstChild("Green")
                local Fill = Inner and Inner:FindFirstChild("Fill")

                if Inner and Green and Fill
                    and Green:IsA("GuiObject")
                    and Fill:IsA("GuiObject")
                    and IsGuiBranchVisible(Object, Root)
                then
                    CachedMeterOuter = Object
                    CachedMeterInner = Inner
                    CachedMeterGreen = Green
                    CachedMeterFill = Fill
                    return Object, Inner, Green, Fill
                end
            end
        end

        for _, Green in ipairs(Descendants) do
            if Green.Name == "Green" and Green:IsA("GuiObject") then
                local Inner = Green.Parent
                local Fill = Inner and Inner:FindFirstChild("Fill")
                local Outer = Inner and Inner.Parent

                if Fill and Fill:IsA("GuiObject")
                    and Outer and Outer:IsA("GuiObject")
                    and IsGuiBranchVisible(Outer, Root)
                then
                    CachedMeterOuter = Outer
                    CachedMeterInner = Inner
                    CachedMeterGreen = Green
                    CachedMeterFill = Fill
                    return Outer, Inner, Green, Fill
                end
            end
        end
    end

    return nil, nil, nil, nil
end

local function GetMeterSample(HUD, State)
    local Outer, Inner, Green, Fill = FindShotMeter(HUD)
    local Me = State and State.me
    local Baller = Me and Me.baller
    local ShotData = Baller and Baller.Shot
    local MeterValue = ShotData and tonumber(ShotData.P)

    if not Green or not Fill then
        return nil, nil, nil, nil, MeterValue
    end

    local InnerHeight = Inner.AbsoluteSize.Y
    local GreenTop = Green.AbsolutePosition.Y
    local GreenBottom = GreenTop + Green.AbsoluteSize.Y

    if InnerHeight <= 0 or GreenBottom <= GreenTop then
        return nil, nil, nil, nil, MeterValue
    end

    local FillHeight = Fill.AbsoluteSize.Y
    local FillCenter = Fill.AbsolutePosition.Y + FillHeight * 0.5

    local GreenTopScale = (GreenTop - Inner.AbsolutePosition.Y) / InnerHeight
    local GreenBottomScale = (GreenBottom - Inner.AbsolutePosition.Y) / InnerHeight

    return FillCenter, GreenTop, GreenBottom, {
        GreenTopScale = GreenTopScale,
        GreenBottomScale = GreenBottomScale,
        Inner = Inner,
        Outer = Outer,
        Fill = Fill,
        Green = Green
    }, MeterValue
end

local ShotBusy = false

local function AutoShoot(HUD, State, Match)
    if ShotBusy or os.clock() - LastShotAt < 0.55 then
        return
    end

    ShotBusy = true
    LastShotAt = os.clock()
    SetBasketballMode(HUD, "Offense")
    SetBasketballAction(HUD, "Shoot", true, "Offense")

    local Started = os.clock()
    local PreviousFillY
    local PreviousMeterValue
    local MeterDetected = false
    local LastStateRefresh = 0
    local LiveState = State
    local MeterValueDetected = false
    local GreenReached = false
    local Timeout = 2.2

    local Success, ErrorMessage = pcall(function()
        while Flags.AutoPlayBasketball and os.clock() - Started < Timeout do
            local SampleNow = os.clock()
            if Match and type(Match.Debug) == "function" and SampleNow - LastStateRefresh >= 0.04 then
                local StateSuccess, FreshState = pcall(Match.Debug)
                if StateSuccess and type(FreshState) == "table" then
                    LiveState = FreshState
                end
                LastStateRefresh = SampleNow
            end

            if LiveState and LiveState.phase and LiveState.phase ~= "live" then
                break
            end

            if LiveState and LiveState.poss == 2 and not LiveState.shot then
                break
            end

            local FillY, GreenTop, GreenBottom, Geometry, MeterValue = GetMeterSample(HUD, LiveState)

            if FillY and GreenTop and GreenBottom then
                MeterDetected = true
                local InGreen = FillY >= GreenTop - 2 and FillY <= GreenBottom + 2
                local CrossedGreen = false

                if PreviousFillY then
                    local SegmentTop = math.min(PreviousFillY, FillY)
                    local SegmentBottom = math.max(PreviousFillY, FillY)
                    CrossedGreen = SegmentBottom >= GreenTop and SegmentTop <= GreenBottom
                end

                if InGreen or CrossedGreen then
                    GreenReached = true
                    break
                end

                PreviousFillY = FillY
            end

            if MeterValue ~= nil then
                MeterValueDetected = true
                local GreenTopScale = Geometry and Geometry.GreenTopScale
                local GreenBottomScale = Geometry and Geometry.GreenBottomScale

                if GreenTopScale and GreenBottomScale and MeterValue >= 0 and MeterValue <= 1 then
                    local ReverseValue = 1 - MeterValue
                    local DirectInGreen = MeterValue >= GreenTopScale - 0.01
                        and MeterValue <= GreenBottomScale + 0.01
                    local ReverseInGreen = ReverseValue >= GreenTopScale - 0.01
                        and ReverseValue <= GreenBottomScale + 0.01

                    local DirectCrossed = PreviousMeterValue
                        and ((PreviousMeterValue <= GreenTopScale and MeterValue >= GreenTopScale)
                            or (PreviousMeterValue >= GreenBottomScale and MeterValue <= GreenBottomScale))
                    local PreviousReverse = PreviousMeterValue and (1 - PreviousMeterValue)
                    local ReverseCrossed = PreviousReverse
                        and ((PreviousReverse <= GreenTopScale and ReverseValue >= GreenTopScale)
                            or (PreviousReverse >= GreenBottomScale and ReverseValue <= GreenBottomScale))

                    if DirectInGreen or ReverseInGreen or DirectCrossed or ReverseCrossed then
                        GreenReached = true
                        break
                    end
                end

                PreviousMeterValue = MeterValue
            end

            task.wait(0.01)
        end
    end)

    SetBasketballAction(HUD, "Shoot", false, "Offense")
    ShotBusy = false

    if not Success then
        warn("AutoShoot error: " .. tostring(ErrorMessage))
        return
    end

    if not MeterDetected and not MeterValueDetected and os.clock() - LastMeterWarning > 12 then
        LastMeterWarning = os.clock()
        Notify(
            "Shot Meter Not Found",
            "The script still released the shot input after its safety timer, but could not read the meter."
        )
    elseif not GreenReached and os.clock() - LastMeterWarning > 12 then
        LastMeterWarning = os.clock()
        Notify(
            "Shot Timing",
            "No green timing point was detected, so the script released the shot after the safety timer."
        )
    end
end

local function GetBallPossession(State, Me, Opponent)
    if Me and Me.baller and Me.baller.HasBall == true then
        return 1
    end

    if Opponent and Opponent.baller and Opponent.baller.HasBall == true then
        return 2
    end

    if State and State.poss == 1 then
        return 1
    end

    if State and State.poss == 2 then
        return 2
    end

    return 0
end

local function GetBallPosition(State)
    local Ball = State and State.ball
    local Origin = GetCourtOrigin(State)

    if not Ball then
        return nil
    end

    if Ball.Part then
        return GetObjectPosition(Ball.Part)
    end

    if typeof(Ball.Pos) == "Vector3" then
        return GetWorldPosition(Ball.Pos, Origin)
    end

    if typeof(Ball.pos) == "Vector3" then
        return GetWorldPosition(Ball.pos, Origin)
    end

    return GetWorldPosition(Ball, Origin)
end

local function GetBallLandingPosition(State)
    local Ball = State and State.ball
    local Origin = GetCourtOrigin(State)

    if not Ball then
        return nil
    end

    if type(Ball.Landing) == "function" then
        local Success, Landing = pcall(Ball.Landing, Ball, 6)
        if Success and Landing ~= nil then
            local Position = GetWorldPosition(Landing, Origin)
            if Position then
                return Position
            end
        end
    end

    local Position = GetBallPosition(State)
    if not Position then
        return nil
    end

    local Velocity = Ball.Velocity or Ball.Vel or Ball.vel or Ball.velocity
    if typeof(Velocity) == "Vector3" then
        local FlatVelocity = Vector3.new(Velocity.X, 0, Velocity.Z)
        local Lead = FlatVelocity * 0.32
        if Lead.Magnitude > 4.5 then
            Lead = Lead.Unit * 4.5
        end
        Position = Position + Lead
    end

    return Position
end

local function IsInPaint(Me)
    local Position = Me and Me.pos
    if typeof(Position) ~= "Vector3" then
        return false
    end

    if type(HoopsConfig) == "table" and type(HoopsConfig.inPaint) == "function" then
        local Success, Result = pcall(HoopsConfig.inPaint, Position)
        if Success then
            return Result == true
        end
    end

    if type(Config) == "table" and type(Config.inPaint) == "function" then
        local Success, Result = pcall(Config.inPaint, Position)
        if Success then
            return Result == true
        end
    end

    return false
end

local function GetShotContest(Root, HoopPosition, OpponentPosition)
    if not Root or not HoopPosition or not OpponentPosition then
        return 0
    end

    local ToHoop = Vector3.new(
        HoopPosition.X - Root.Position.X,
        0,
        HoopPosition.Z - Root.Position.Z
    )

    if ToHoop.Magnitude < 0.05 then
        return 0
    end

    local ToDefender = Vector3.new(
        OpponentPosition.X - Root.Position.X,
        0,
        OpponentPosition.Z - Root.Position.Z
    )
    local Distance = ToDefender.Magnitude
    local Along = ToDefender:Dot(ToHoop.Unit)
    local Lateral = (ToDefender - ToHoop.Unit * Along).Magnitude
    local Contest = math.clamp((7.5 - Distance) / 7.5, 0, 0.72)

    if Along > 0 and Along < ToHoop.Magnitude - 1.0 and Lateral < 5.0 then
        local LaneContest = math.clamp((5.0 - Lateral) / 5.0, 0, 1)
            * math.clamp((ToHoop.Magnitude - Along) / 8.0, 0.25, 1)
        Contest = math.max(Contest, LaneContest)
    end

    return math.clamp(Contest, 0, 1)
end

local function GetShotDecision(State, Me, Root, HoopPosition, OpponentPosition, HoopDistance, ShotClock)
    if not Me or not Root or not HoopPosition or typeof(Me.pos) ~= "Vector3" then
        return false, 0, 1
    end

    local Stats = Me.stats or {}
    local LocalPosition = Vector3.new(Me.pos.X, 0, Me.pos.Z)
    local ShotDistance = LocalPosition.Magnitude
    local Range = tonumber(Stats.Range) or 28

    if ShotDistance > Range or HoopDistance < 12.8 then
        return false, 0, Range
    end

    local Contest = GetShotContest(Root, HoopPosition, OpponentPosition)
    local IsThree = IsThreePointPosition(Me)
    local Points = IsThree
        and (HoopsConfig and tonumber(HoopsConfig.POINTS_THREE) or 3)
        or (HoopsConfig and tonumber(HoopsConfig.POINTS) or 2)
    local Probability

    if HoopsConfig and type(HoopsConfig.botPct) == "function" then
        local Success, Result = pcall(HoopsConfig.botPct, Stats, ShotDistance, Contest)
        if Success and tonumber(Result) then
            Probability = tonumber(Result)
        end
    end

    if not Probability then
        local DistanceFactor = math.clamp(1 - ShotDistance / math.max(1, Range) * 0.46, 0.28, 0.86)
        Probability = math.clamp(DistanceFactor - Contest * 0.52, 0.08, 0.92)
    end

    Probability = math.clamp(Probability, 0, 1)
    local ExpectedValue = Probability * Points * (1 - 0.25 * Contest)
    local Level = math.clamp(tonumber(Stats.Level) or 0, 0, 1)
    local Sharp = math.clamp(tonumber(Stats.Sharp) or 0, 0, 1)
    local Threshold = 0.88 + 0.24 * math.min(1, Level + Sharp * 0.2)

    if ShotClock < 4.2 then
        Threshold = Threshold - 0.2
    end

    local Open = Contest <= 0.28
        and not IsOpponentBlockingShot(Root, HoopPosition, OpponentPosition)
    local InThreeRange = IsThree or ShotDistance <= Range - 3.0
    local GoodShot = Open and InThreeRange and ExpectedValue >= Threshold

    return GoodShot, Contest, Range, ExpectedValue, ShotDistance, IsThree
end

local function StopBasketballMovement(HUD, State)
    ReleaseMovementKeys()

    if HUD and HUD.Input then
        HUD.Input.Move = Vector2.zero
        HUD.Input.Sprint = false
    end

    local Me = State and State.me

    if Me then
        Me.want = Vector3.zero
        Me.sprint = false
        Me.sprinting = false
    end

    LastMovePosition = nil
    LastMoveProgress = 0
end

local function RunBasketballStep(HUD, State, Match)
    if not State or type(State) ~= "table" then
        StopBasketballMovement(HUD)
        return
    end

    local Me = State.me
    if type(Me) ~= "table" then
        StopBasketballMovement(HUD, State)
        return
    end

    local Root = GetRoot()
    if not Root then
        StopBasketballMovement(HUD, State)
        return
    end

    local Now = os.clock()
    local Opponent = GetOpponent(State)
    local Origin = GetCourtOrigin(State)
    local OpponentPosition = GetWorldPosition(Opponent, Origin)
    local OpponentVelocity = GetOpponentVelocity(Opponent, OpponentPosition, Now)
    local HoopPosition = GetHoopPosition(State)
    local Stamina = tonumber(Me.stamina) or 1
    local CurrentShot = State.shot
    local ShotClock = tonumber(State.shotClock) or 99
    local MeHasBall = Me.baller and Me.baller.HasBall == true
    local OpponentHasBall = Opponent and Opponent.baller and Opponent.baller.HasBall == true
    local Possession = GetBallPossession(State, Me, Opponent)

    if CurrentShot then
        PreviousShotActive = true
    elseif PreviousShotActive then
        LastShotEndedAt = Now
        PreviousShotActive = false
    end

    local ShotInfo = State.info
    local MissedShotLoose = type(ShotInfo) == "table" and ShotInfo.lost == true
    local BlockedShotLoose = type(ShotInfo) == "table"
        and ShotInfo.blocked == true
        and State.loose == true

    if State.loose == true or MissedShotLoose or BlockedShotLoose then
        LastLooseBallAt = Now
    end

    local OpponentDistance = OpponentPosition
        and (OpponentPosition - Root.Position).Magnitude
        or math.huge
    local HoopOffset = HoopPosition and Vector3.new(
        HoopPosition.X - Root.Position.X,
        0,
        HoopPosition.Z - Root.Position.Z
    ) or nil
    local HoopDistance = HoopOffset and HoopOffset.Magnitude or math.huge

    local OpponentStunned = Opponent
        and tonumber(Opponent.stunUntil)
        and tonumber(State.t)
        and tonumber(Opponent.stunUntil) > tonumber(State.t) + 0.03

    if State.phase ~= "live" then
        StopBasketballMovement(HUD, State)
        return
    end

    local PlayerStunned = tonumber(Me.stunUntil)
        and tonumber(State.t)
        and tonumber(Me.stunUntil) > tonumber(State.t) + 0.03

    if PlayerStunned then
        StopBasketballMovement(HUD, State)
        return
    end

    local Ball = State.ball
    local ExplicitLoose = State.loose == true or BlockedShotLoose or MissedShotLoose
    local BallFree = not MeHasBall and not OpponentHasBall and (
        ExplicitLoose
        or (Possession == 0 and not CurrentShot and type(Ball) == "table" and Ball.Live == true)
    )

    if BallFree then
        local BallPosition = GetBallLandingPosition(State) or GetBallPosition(State)
        if BallPosition then
            ReboundResetPending = false
            ReboundTarget = nil
            LaneRepositioning = false
            LaneRepositionTarget = nil
            SetBasketballMovement(
                HUD,
                State,
                BallPosition,
                Stamina > 0.04,
                3.6
            )
            return
        end
    end

    if Possession == 1 and PreviousPossession ~= 1 then
        if PreviousPossession == 0 then
            AttackLaneIndex = 2
        else
            AttackLaneIndex = (AttackLaneIndex % #AttackLaneOffsets) + 1
        end
        LastLaneSwitchAt = Now
        AttackPlan = "drive"
        AttackPlanAt = Now
        DriveCombo = 0
        DriveBurstUntil = Now + 0.42
        StepbackShotPending = false
    end
    PreviousPossession = Possession

    if Possession == 1 then
        SetBasketballMode(HUD, "Offense")

        if CurrentShot and CurrentShot.who == 1 then
            StopBasketballMovement(HUD, State)
            return
        end

        LaneRepositioning = false
        LaneRepositionTarget = nil
        LaneRepositionStartedAt = 0
        ReboundResetPending = false
        ReboundTarget = nil

        local Stats = Me.stats or {}
        local DunkRange = 17.2
        local InPaint = IsInPaint(Me)
        local DunkApproach = HoopPosition
            and GetDunkApproachTarget(State, Root, HoopPosition, OpponentPosition, Me)
            or nil
        local ShotReady, Contest, ShotRange = GetShotDecision(
            State,
            Me,
            Root,
            HoopPosition,
            OpponentPosition,
            HoopDistance,
            ShotClock
        )
        local DriveLaneBlocked = IsOpponentBlockingShot(Root, HoopPosition, OpponentPosition)
        if OpponentPosition and DunkApproach then
            local DriveGap = DistanceToSegment2D(OpponentPosition, Root.Position, DunkApproach)
            if DriveGap < 3.4 and OpponentDistance < 12 then
                DriveLaneBlocked = true
            end
        end

        if StepbackShotPending and Now >= StepbackShotAt then
            StepbackShotPending = false
            StopBasketballMovement(HUD, State)
            AutoShoot(HUD, State, Match)
            return
        end

        if ShotClock <= 1.8 and HoopDistance > DunkRange then
            AttackPlan = "shoot"
            StopBasketballMovement(HUD, State)
            AutoShoot(HUD, State, Match)
            return
        end

        if HoopPosition and HoopDistance <= DunkRange then
            AttackPlan = "drive"
            if DunkApproach then
                SetBasketballMovement(
                    HUD,
                    State,
                    DunkApproach,
                    Stamina > 0.08,
                    3.0
                )
            end

            local DunkWindow = InPaint
                and HoopDistance > 2.5
                and HoopDistance < 15.2
                and (OpponentStunned or Contest < 0.62 or OpponentDistance > 5.8)

            if (DunkWindow or HoopDistance <= 11.6)
                and Now - LastDunkAt > 0.52
            then
                LastDunkAt = Now
                TapBasketballAction(HUD, "Dunk", "Offense", 0.34)
                AttackPlanAt = Now
                return
            end

            if not OpponentStunned and OpponentDistance <= 6.2
                and Now - LastCrossAt > 0.95
                and HoopDistance > 8.0
            then
                LastCrossAt = Now
                DriveLane = -DriveLane
                TapBasketballAction(HUD, "Cross", "Offense", 0.13)
                return
            end

            if not OpponentStunned and OpponentDistance <= 4.6
                and Now - LastFakeAt > 2.1
                and ShotClock > 3.0
                and not (Me.baller and Me.baller:Airborne())
            then
                LastFakeAt = Now
                TapBasketballAction(HUD, "Fake", "Offense", 0.15)
                return
            end

            return
        end

        if OpponentStunned then
            if ShotReady and HoopDistance > DunkRange then
                AttackPlan = "shoot"
                StopBasketballMovement(HUD, State)
                AutoShoot(HUD, State, Match)
                return
            end

            AttackPlan = "drive"
            DriveBurstUntil = Now + 0.42
            if DunkApproach then
                SetBasketballMovement(HUD, State, DunkApproach, Stamina > 0.05, 3.0)
            end
            return
        end

        local Range = tonumber(Stats.Range) or ShotRange or 28
        local LateClock = ShotClock <= 4.0
        local DefenderClose = OpponentDistance <= 6.2
        local DefenderInFront = DriveLaneBlocked

        if DefenderInFront and OpponentDistance <= 8.5 and Now - LastCrossAt > 0.9 then
            AttackPlan = "size"
            LastCrossAt = Now
            LastTacticalMoveAt = Now
            AttackLaneIndex = (AttackLaneIndex % #AttackLaneOffsets) + 1
            LastLaneSwitchAt = Now
            DriveLane = -DriveLane
            DriveBurstUntil = Now + 0.48
            if DunkApproach then
                SetBasketballMovement(HUD, State, DunkApproach, Stamina > 0.12, 3.2)
            end
            TapBasketballAction(HUD, "Cross", "Offense", 0.14)
            return
        end

        if DefenderClose and not LateClock and HoopDistance > DunkRange
            and Now - LastFakeAt > 2.4
            and OpponentDistance <= 4.8
            and ShotClock > 2.8
        then
            LastFakeAt = Now
            AttackPlan = "afterfake"
            AttackPlanAt = Now
            if DunkApproach then
                SetBasketballMovement(HUD, State, DunkApproach, Stamina > 0.12, 3.0)
            end
            TapBasketballAction(HUD, "Fake", "Offense", 0.16)
            DriveBurstUntil = Now + 0.42
            return
        end

        if LateClock and HoopDistance <= Range and DefenderClose
            and HoopDistance > 10.5
            and Now - LastStepbackAt > 1.6
        then
            LastStepbackAt = Now
            AttackPlan = "stepback_shoot"
            StepbackShotPending = true
            StepbackShotAt = Now + 0.26
            SetBasketballAction(HUD, "Stepback", true, "Offense")
            task.delay(0.18, function()
                SetBasketballAction(HUD, "Stepback", false, "Offense")
            end)
            return
        end

        if ShotReady and HoopDistance > DunkRange then
            AttackPlan = "shoot"
            StopBasketballMovement(HUD, State)
            AutoShoot(HUD, State, Match)
            return
        end

        if DunkApproach then
            AttackPlan = "drive"
            local SprintNow = Stamina > 0.10 or Now < DriveBurstUntil
            SetBasketballMovement(
                HUD,
                State,
                DunkApproach,
                SprintNow,
                3.0
            )
        else
            StopBasketballMovement(HUD, State)
        end

        if DefenderClose and not DefenderInFront and HoopDistance > 12
            and Now - LastCrossAt > 1.15
            and Stamina > 0.12
            and ShotClock > 3.0
        then
            LastCrossAt = Now
            DriveLane = -DriveLane
            TapBasketballAction(HUD, "Cross", "Offense", 0.12)
        end

        return
    end

    if Possession == 2 then
        SetBasketballMode(HUD, "Defense")
        ReboundResetPending = false
        ReboundTarget = nil

        local GuardTarget = GetDefensiveTarget(
            State,
            Root,
            HoopPosition,
            Opponent,
            OpponentPosition
        )

        if GuardTarget then
            SetBasketballMovement(
                HUD,
                State,
                GuardTarget,
                Stamina > 0.05 and OpponentDistance > 1.0,
                3.8
            )
        else
            StopBasketballMovement(HUD, State)
        end

        local BlockReach = tonumber(Me.stats and Me.stats.BlockReach) or 5.2
        local OpponentHoopDistance = math.huge

        if HoopPosition and OpponentPosition then
            OpponentHoopDistance = Vector3.new(
                HoopPosition.X - OpponentPosition.X,
                0,
                HoopPosition.Z - OpponentPosition.Z
            ).Magnitude
        end

        if CurrentShot and CurrentShot.who == 2 and CurrentShot.dunk then
            if OpponentDistance <= BlockReach + 2.1
                and OpponentHoopDistance <= 13.5
                and Now - LastBlockAt > 0.42
            then
                LastBlockAt = Now
                TapBasketballAction(HUD, "Block", "Defense", 0.17)
            end
            return
        end

        if CurrentShot and CurrentShot.who == 2 and not CurrentShot.dunk then
            local MeterGreen = HoopsConfig and tonumber(HoopsConfig.METER_GREEN) or 0.8
            local Progress = tonumber(CurrentShot.p)
            local Duration = tonumber(CurrentShot.time)
            local TimeToGreen = Progress and Duration
                and math.max(0, (MeterGreen - Progress) * Duration)
                or math.huge
            local BlockWindow = TimeToGreen <= 0.34
                and Progress ~= nil
                and Progress > 0.12
                and OpponentDistance <= BlockReach + 1.6 + math.max(0, TimeToGreen) * 5

            if BlockWindow and Now - LastBlockAt > 0.48 then
                LastBlockAt = Now
                LastEarlyBlockAt = Now
                TapBasketballAction(HUD, "Block", "Defense", 0.16)
            end
            return
        end

        local OpponentAirborne = false
        if Opponent and Opponent.baller and type(Opponent.baller.Airborne) == "function" then
            local Success, Result = pcall(Opponent.baller.Airborne, Opponent.baller)
            OpponentAirborne = Success and Result == true
        end

        local ReachEvery = tonumber(Me.stats and Me.stats.ReachEvery) or 0.62
        local StealCooldown = math.clamp(ReachEvery * 0.78, 0.28, 0.9)
        local CanSteal = OpponentPosition
            and OpponentDistance <= 5.6
            and not CurrentShot
            and not OpponentAirborne
            and not (Me.baller and type(Me.baller.Airborne) == "function" and Me.baller:Airborne())

        if CanSteal and Now >= NextStealAt and Now - LastStealAt > StealCooldown then
            LastStealAt = Now
            NextStealAt = Now + StealCooldown
            TapBasketballAction(HUD, "Steal", "Defense", 0.13)
            return
        end

        if OpponentHoopDistance <= 13.5
            and OpponentDistance <= BlockReach + 0.6
            and (OpponentAirborne or OpponentVelocity.Magnitude > 5.5)
            and Now - LastEarlyBlockAt > 0.58
        then
            LastEarlyBlockAt = Now
            TapBasketballAction(HUD, "Block", "Defense", 0.15)
        end

        return
    end

    local BallPosition = GetBallLandingPosition(State) or GetBallPosition(State)
    if BallPosition then
        SetBasketballMovement(
            HUD,
            State,
            BallPosition,
            Stamina > 0.04,
            3.6
        )
    elseif OpponentPosition then
        local GuardTarget = GetDefensiveTarget(
            State,
            Root,
            HoopPosition,
            Opponent,
            OpponentPosition
        ) or OpponentPosition
        SetBasketballMovement(HUD, State, GuardTarget, Stamina > 0.10, 3.8)
    else
        StopBasketballMovement(HUD, State)
    end
end

local function ReleaseBasketballActions(HUD)
    ReleaseMovementKeys()

    if not HUD then
        return
    end

    SetBasketballMode(HUD, "Offense")

    for _, Action in ipairs({
        "Shoot",
        "Cross",
        "Stepback",
        "Fake",
        "Dunk",
        "Sprint"
    }) do
        SetBasketballAction(HUD, Action, false, "Offense")
    end

    SetBasketballMode(HUD, "Defense")

    for _, Action in ipairs({
        "Steal",
        "Block",
        "Sprint"
    }) do
        SetBasketballAction(HUD, Action, false, "Defense")
    end

    StopBasketballMovement(HUD)
end

local function StartBasketballWorker()
    if Workers.Basketball then
        return
    end

    Workers.Basketball = true

    task.spawn(function()
        local HUD
        local Match

        while Flags.AutoPlayBasketball do
            if not HUD or not Match then
                HUD, Match = GetBasketballModules()

                if not HUD or not Match then
                    task.wait(2)
                    continue
                end
            end

            local Active = Player:GetAttribute("BallMatch") == true
                or Player:GetAttribute("InFight") == true
                or Player:GetAttribute("InTower") == true

            local Success, State = pcall(Match.Debug)

            if Success and type(State) == "table" then
                if State.phase == "live" and Active then
                    local StepSuccess, StepError = pcall(
                        RunBasketballStep,
                        HUD,
                        State,
                        Match
                    )

                    if not StepSuccess then
                        ReleaseBasketballActions(HUD)
                        Notify("Basketball Error", tostring(StepError))
                        task.wait(0.5)
                    end
                else
                    StopBasketballMovement(HUD, State)
                    task.wait(0.1)
                end
            else
                StopBasketballMovement(HUD)
                task.wait(0.15)
            end

            task.wait(0.035)
        end

        ReleaseBasketballActions(HUD)
        PreviousPossession = 0
        LastEarlyBlockAt = 0
        LastLooseBallAt = -math.huge
        LastShotEndedAt = -math.huge
        PreviousShotActive = false
        ReboundResetPending = false
        ReboundTarget = nil
        LaneRepositioning = false
        LaneRepositionTarget = nil
        LaneRepositionStartedAt = 0
        AttackLaneIndex = 2
        LastCrossAt = 0
        LastLaneSwitchAt = 0
        LastFakeAt = 0
        LastTacticalMoveAt = 0
        LastOpponentPosition = nil
        LastOpponentSampleAt = 0
        LastOpponentVelocity = Vector3.zero
        StepbackShotPending = false
        StepbackShotAt = 0
        AttackPlan = "drive"
        AttackPlanAt = 0
        NextAttackThink = 0
        DriveBurstUntil = 0
        DriveCombo = 0
        DriveLane = math.random() < 0.5 and -1 or 1
        NextStealAt = 0
        NextTimedBlockAt = 0
        LastMovePosition = nil
        LastMoveProgress = 0
        CachedMeterOuter = nil
        CachedMeterInner = nil
        CachedMeterGreen = nil
        CachedMeterFill = nil
        LastMeterScanAt = 0
        Workers.Basketball = false
    end)
end

MainTab:Section({
    Title = "Click Automation"
})

MainTab:Toggle({
    Title = "Auto Click",
    Desc = "Automatically sends clicks.",
    Value = false,
    Callback = function(Value)
        Flags.AutoClick = Value

        if Value then
            StartClickWorker()
        end
    end
})

MainTab:Slider({
    Title = "Click Speed",
    Desc = "Maximum supported rate is 15 clicks per second.",
    Step = 1,
    Value = {
        Min = 1,
        Max = 15,
        Default = ClickCPS
    },
    Callback = function(Value)
        ClickCPS = math.clamp(math.floor(Value), 1, 15)
    end
})

ProgressTab:Section({
    Title = "Progression Automation"
})

ProgressTab:Toggle({
    Title = "Auto Rebirth",
    Desc = "Rebirths when your level reaches its requirement.",
    Value = false,
    Callback = function(Value)
        Flags.AutoRebirth = Value
        StartProgressWorker()
    end
})

ProgressTab:Toggle({
    Title = "Auto Ascend",
    Desc = "Ascends when you have enough Wins.",
    Value = false,
    Callback = function(Value)
        Flags.AutoAscend = Value
        StartProgressWorker()
    end
})

ProgressTab:Toggle({
    Title = "Auto Prestige",
    Desc = "Prestiges when you have enough Wins.",
    Value = false,
    Callback = function(Value)
        Flags.AutoPrestige = Value
        StartProgressWorker()
    end
})

RewardsTab:Section({
    Title = "Free Rewards"
})

RewardsTab:Toggle({
    Title = "Auto Claim Daily",
    Desc = "Claims the daily reward when it becomes available.",
    Value = false,
    Callback = function(Value)
        Flags.AutoDaily = Value
        StartRewardsWorker()
    end
})

RewardsTab:Toggle({
    Title = "Auto Claim Playtime Rewards",
    Desc = "Checks each reward's required session time before claiming.",
    Value = false,
    Callback = function(Value)
        Flags.AutoPlaytime = Value
        StartRewardsWorker()
    end
})

WinsTab:Section({
    Title = "Wins Automation"
})

WinsTab:Toggle({
    Title = "Auto Collect Wins",
    Desc = "Teleports through eligible stages and uses a free return pad.",
    Value = false,
    Callback = function(Value)
        Flags.AutoCollectWins = Value

        if Value then
            StartWinsWorker()
        end
    end
})

BasketballTab:Section({
    Title = "Automatic Basketball"
})

BasketballTab:Toggle({
    Title = "Auto Play Basketball",
    Desc = "Uses NPC-style lane changes, drives, fakes, stepbacks, dunk priority, predicted defense, timed blocks, and rebound landing prediction.",
    Value = false,
    Callback = function(Value)
        Flags.AutoPlayBasketball = Value

        if Value then
            StartBasketballWorker()
        end
    end
})

Notify("Loaded", "Automation is ready.")
