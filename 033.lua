local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")
local ProfileData
local IsFreeClaimed
local AutoWearItem

local WindUI = loadstring(game:HttpGet(
    "https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"
))()

local Window = WindUI:CreateWindow({
    Title = "Anomaly Elevator",
    Icon = "scan-eye",
    Author = "By Ovei",
    Folder = "AnomalyElevator",
    Theme = "Dark",
    ToggleKey = Enum.KeyCode.RightShift
})

local DashboardTab = Window:Tab({
    Title = "Dashboard",
    Icon = "activity"
})

local ESPTab = Window:Tab({
    Title = "ESP",
    Icon = "eye"
})

local UpgradeTab = Window:Tab({
    Title = "Upgrades",
    Icon = "trending-up"
})

local AuraTab = Window:Tab({
    Title = "Auras",
    Icon = "sparkles"
})

local EmoteTab = Window:Tab({
    Title = "Emotes",
    Icon = "smile"
})

local CratesTab = Window:Tab({
    Title = "Crates",
    Icon = "package"
})

local RewardTab = Window:Tab({
    Title = "Rewards",
    Icon = "gift"
})

local Events = require(
    ReplicatedStorage
        :WaitForChild("shared")
        :WaitForChild("game")
        :WaitForChild("elevator")
        :WaitForChild("events")
)

local JobsModule
pcall(function()
    JobsModule = require(
        ReplicatedStorage
            :WaitForChild("shared")
            :WaitForChild("game")
            :WaitForChild("record")
            :WaitForChild("jobs")
    )
end)

local function Notify(Title, Content, Icon)
    WindUI:Notify({
        Title = Title,
        Content = Content,
        Icon = Icon or "info",
        Duration = 3
    })
end

local function FireRequest(Request)
    local Success, ErrorMessage = pcall(function()
        Events.request:fire(Request)
    end)

    if not Success then
        warn("Anomaly Elevator request failed:", ErrorMessage)
        return false
    end

    return true
end

local function GetRecord()
    if type(ProfileData) ~= "table" then
        return nil
    end

    local Record = ProfileData.Record or ProfileData.record
    return type(Record) == "table" and Record or nil
end

local function ToNumber(Value)
    if type(Value) == "number" then
        return Value
    end

    if type(Value) == "string" then
        return tonumber(Value)
    end

    return nil
end

local function GetCoins()
    if type(ProfileData) ~= "table" then
        return nil
    end

    local Coins = ToNumber(ProfileData.coins)
        or ToNumber(ProfileData.Coins)
        or ToNumber(ProfileData.Cash)
        or ToNumber(ProfileData.cash)

    if Coins ~= nil then
        return Coins
    end

    local Wallet = ProfileData.wallet or ProfileData.Wallet

    if type(Wallet) == "table" then
        return ToNumber(Wallet.coins)
            or ToNumber(Wallet.Coins)
            or ToNumber(Wallet.Cash)
    end

    return nil
end

local function GetOwnedItems()
    if type(ProfileData) ~= "table" then
        return nil
    end

    local Owned = ProfileData.owned

    if type(Owned) ~= "table" then
        local Record = GetRecord()
        Owned = Record and Record.owned
    end

    return type(Owned) == "table" and Owned or nil
end

local function GetEquippedItems()
    if type(ProfileData) ~= "table" then
        return nil
    end

    local Equipped = ProfileData.equipped

    if type(Equipped) ~= "table" then
        local Record = GetRecord()
        Equipped = Record and Record.equipped
    end

    return type(Equipped) == "table" and Equipped or nil
end

local ESPEnabled = false
local ESPShowDistance = true
local ESPFilter = "All"
local ShowESPInfo = false
local ShowStatsHUD = false
local CurrentRideToken
local ActorDataReady = false
local UnmappedAnomaly
local Anomalies = {}
local Visuals = {}
local LastESPStats = {
    Candidates = 0,
    Confirmed = 0,
    Possible = 0,
    Nearest = "None",
    NearestDistance = nil
}

local AutoUpgradesEnabled = false
local SelectedUpgradeId = "Focus"
local UpgradeMode = "Selected Upgrade"
local UpgradePriority = "Focus > Radio > Overtime"
local UpgradeReserve = 0
local UpgradeCosts = {
    Focus = {120, 300, 650},
    Radio = {120, 300, 650},
    Overtime = {120, 300, 650}
}
local UpgradePriorityOrders = {
    ["Focus > Radio > Overtime"] = {"Focus", "Radio", "Overtime"},
    ["Radio > Focus > Overtime"] = {"Radio", "Focus", "Overtime"},
    ["Overtime > Focus > Radio"] = {"Overtime", "Focus", "Radio"}
}
local UpgradePending = false
local PendingUpgradeId
local PendingUpgradeRank
local PendingUpgradeAt = 0
local LastUpgradeRequest = 0
local UpgradeRequestInterval = 1.25
local UpgradePendingTimeout = 8
local UpgradeBlocked = false
local UpgradeNotice
local UpgradePurchaseCount = 0

local AuraPrices = {
    ["Graphite Flecks"] = 120,
    ["Cold Breath"] = 120,
    ["Fluorescent Haze"] = 300,
    ["Carbon Copy"] = 300,
    ["Counterweight"] = 650,
    ["Midnight Halo"] = 1200
}

local EmotePrices = {
    ["Check Watch"] = 120,
    ["Tap Foot"] = 120,
    ["Hold the Door"] = 300,
    ["Listen at Wall"] = 300,
    ["Invisible Cable"] = 650,
    ["Fold Away"] = 1200
}

local function BuildPricedOptions(Prices)
    local Options = {}
    local OptionToId = {}

    for ItemId, Cost in pairs(Prices) do
        local Label = string.format("%s - %d Coins", ItemId, Cost)
        table.insert(Options, Label)
        OptionToId[Label] = ItemId
    end

    table.sort(Options)
    return Options, OptionToId
end

local AuraOptions, AuraOptionToId = BuildPricedOptions(AuraPrices)
local EmoteOptions, EmoteOptionToId = BuildPricedOptions(EmotePrices)

local SelectedAuraId = "Graphite Flecks"
local SelectedEmoteId = "Check Watch"
local SelectedWearAuraId = "Graphite Flecks"
local SelectedWearEmoteId = "Check Watch"
local AutoEquipNewEmotesEnabled = false
local KnownOwnedEmotes
local LastAuraPurchaseAt = 0
local LastEmotePurchaseAt = 0
local ManualPurchaseCooldown = 1

local EmoteWheelSlots = {"Emote1", "Emote2", "Emote3", "Emote4"}
local EmoteSlotOptions = {"First Free Slot", "Emote1", "Emote2", "Emote3", "Emote4"}
local SelectedEmoteSlot = "First Free Slot"
local AllowEmoteReplacement = false

local CrateOptions = {
    "Aura Case",
    "Emote Case",
    "Both Cases"
}
local CrateTargetOptions = {
    "No Target",
    "Graphite Flecks",
    "Cold Breath",
    "Fluorescent Haze",
    "Carbon Copy",
    "Counterweight",
    "Midnight Halo",
    "Check Watch",
    "Tap Foot",
    "Hold the Door",
    "Listen at Wall",
    "Invisible Cable",
    "Fold Away"
}
local CrateTargetPools = {
    ["Graphite Flecks"] = "Aura",
    ["Cold Breath"] = "Aura",
    ["Fluorescent Haze"] = "Aura",
    ["Carbon Copy"] = "Aura",
    ["Counterweight"] = "Aura",
    ["Midnight Halo"] = "Aura",
    ["Check Watch"] = "Emote",
    ["Tap Foot"] = "Emote",
    ["Hold the Door"] = "Emote",
    ["Listen at Wall"] = "Emote",
    ["Invisible Cable"] = "Emote",
    ["Fold Away"] = "Emote"
}
local SelectedCrateMode = "Aura"
local SelectedCrateTarget = "No Target"
local MaxCrateBudget = nil
local MaxCrateCount = nil
local AutoBuyCratesEnabled = false
local CratePending = false
local CratePendingAt = 0
local CratePendingTimeout = 12
local CrateRetryDelay = 4
local CratePurchaseCooldown = 9
local NextCratePurchaseAt = 0
local NextAutoCratePool = "Aura"
local CrateNotice
local CrateSpentCoins = 0
local CrateAttemptsCount = 0
local CratesOpenedCount = 0

local AutoDailyEnabled = false
local DailyPending = false
local DailyPendingAt = 0
local DailyPendingTimeout = 8
local DailyRetryAt = 0
local DailyClaimedLocal = false
local LastDailyDay

local AutoQuestsEnabled = false
local QuestPendingId
local QuestPendingAt = 0
local QuestPendingTimeout = 8
local QuestRetryAt = 0
local QuestClaimedLocal = {}
local QuestClaimCount = 0
local QuestIds = {
    "DailyRescue",
    "DailyBlock",
    "DailyChase",
    "WeeklyRescue",
    "WeeklyWin",
    "WeeklyEvent"
}

local AutoFreeRewardEnabled = false
local FreeTasks = {
    join = false,
    like = false
}
local FreeActionPending
local FreeActionPendingAt = 0
local FreeActionPendingTimeout = 8
local FreeRetryAt = 0
local FreeClaimedLocal = false

local Colors = {
    Human = Color3.fromRGB(65, 220, 135),
    Anomaly = Color3.fromRGB(255, 65, 65),
    Possible = Color3.fromRGB(255, 175, 55)
}

local function GetPassengerFolder()
    return Workspace:FindFirstChild("Passengers")
end

local function GetPassengerIndex(Model)
    local Index = Model.Name:match("^Passenger(%d+)$")
    return Index and tonumber(Index)
end

local function GetRoot(Model)
    local Humanoid = Model:FindFirstChildOfClass("Humanoid")

    if Humanoid and Humanoid.RootPart then
        return Humanoid.RootPart
    end

    return Model:FindFirstChild("HumanoidRootPart")
        or Model.PrimaryPart
        or Model:FindFirstChild("Torso")
end

local function GetPlayerRoot()
    local Character = Player.Character

    if not Character then
        return nil
    end

    local Humanoid = Character:FindFirstChildOfClass("Humanoid")

    if Humanoid and Humanoid.RootPart then
        return Humanoid.RootPart
    end

    return Character:FindFirstChild("HumanoidRootPart")
        or Character.PrimaryPart
end

local function GetCandidates()
    local Folder = GetPassengerFolder()
    local Candidates = {}
    local OutfitCounts = {}

    if not Folder then
        return Candidates, OutfitCounts
    end

    for _, Model in ipairs(Folder:GetChildren()) do
        local Outfit = GetPassengerIndex(Model)

        if Model:IsA("Model") and Outfit ~= nil and GetRoot(Model) then
            table.insert(Candidates, Model)
            OutfitCounts[Outfit] = (OutfitCounts[Outfit] or 0) + 1
        end
    end

    return Candidates, OutfitCounts
end

local function RemoveVisual(Model)
    local Visual = Visuals[Model]

    if not Visual then
        return
    end

    if Visual.Highlight then
        Visual.Highlight:Destroy()
    end

    if Visual.Billboard then
        Visual.Billboard:Destroy()
    end

    Visuals[Model] = nil
end

local function CreateVisual(Model)
    local Root = GetRoot(Model)

    if not Root then
        return nil
    end

    local OldHighlight = Model:FindFirstChild("AnomalyESPHighlight")
    if OldHighlight then
        OldHighlight:Destroy()
    end

    local OldBillboard = PlayerGui:FindFirstChild("AnomalyESP_" .. Model.Name)
    if OldBillboard then
        OldBillboard:Destroy()
    end

    local Highlight = Instance.new("Highlight")
    Highlight.Name = "AnomalyESPHighlight"
    Highlight.Adornee = Model
    Highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    Highlight.FillTransparency = 0.78
    Highlight.OutlineTransparency = 0
    Highlight.Parent = Model

    local Billboard = Instance.new("BillboardGui")
    Billboard.Name = "AnomalyESP_" .. Model.Name
    Billboard.Adornee = Model:FindFirstChild("Head") or Root
    Billboard.Size = UDim2.fromOffset(190, 54)
    Billboard.StudsOffset = Vector3.new(0, 3, 0)
    Billboard.AlwaysOnTop = true
    Billboard.MaxDistance = 1000
    Billboard.Parent = PlayerGui

    local Label = Instance.new("TextLabel")
    Label.BackgroundTransparency = 1
    Label.Size = UDim2.fromScale(1, 1)
    Label.Font = Enum.Font.GothamBold
    Label.TextSize = 13
    Label.TextWrapped = true
    Label.TextStrokeTransparency = 0.2
    Label.TextStrokeColor3 = Color3.new(0, 0, 0)
    Label.Parent = Billboard

    local Visual = {
        Highlight = Highlight,
        Billboard = Billboard,
        Label = Label,
        LastText = nil,
        LastColor = nil
    }

    Visuals[Model] = Visual
    return Visual
end

local function SetVisual(Model, Status, AnomalyType, Distance)
    local Visual = Visuals[Model] or CreateVisual(Model)

    if not Visual then
        return
    end

    local Color
    local Text

    if Status == "Anomaly" then
        Color = Colors.Anomaly
        Text = "ANOMALY\n" .. tostring(AnomalyType or "Unknown")
    elseif Status == "Possible" then
        Color = Colors.Possible
        Text = "CHECK ANOMALY\n" .. tostring(AnomalyType or "Unconfirmed")
    elseif Status == "Human" then
        Color = Colors.Human
        Text = "HUMAN"
    else
        RemoveVisual(Model)
        return
    end

    if ESPShowDistance and Distance then
        Text = Text .. string.format("  |  %.0fm", Distance)
    end

    if Visual.LastColor ~= Color then
        Visual.Highlight.FillColor = Color
        Visual.Highlight.OutlineColor = Color
        Visual.Label.TextColor3 = Color
        Visual.LastColor = Color
    end

    if Visual.LastText ~= Text then
        Visual.Label.Text = Text
        Visual.LastText = Text
    end

    local Root = GetRoot(Model)
    local Adornee = Model:FindFirstChild("Head") or Root

    if Visual.Billboard.Adornee ~= Adornee then
        Visual.Billboard.Adornee = Adornee
    end
end

local function ClearVisuals()
    for Model in pairs(Visuals) do
        RemoveVisual(Model)
    end
end

local function ResetRide(Token)
    CurrentRideToken = Token
    ActorDataReady = false
    UnmappedAnomaly = nil
    table.clear(Anomalies)
end

local function RecordAnomaly(Actor)
    if Actor.shotAt then
        return
    end

    local Motion = Actor.motion

    if type(Motion) ~= "string" or Motion == "" or Motion == "Walk" then
        return
    end

    local Outfit = tonumber(Actor.outfit)

    if not Outfit then
        UnmappedAnomaly = UnmappedAnomaly or Motion
        return
    end

    Outfit = math.floor(Outfit)
    local Existing = Anomalies[Outfit]

    if not Existing then
        Anomalies[Outfit] = {
            Motions = {
                [Motion] = true
            }
        }
    else
        Existing.Motions[Motion] = true
    end
end

local function GetAnomalyLabel(Anomaly)
    local Motions = {}

    for Motion in pairs(Anomaly.Motions) do
        table.insert(Motions, Motion)
    end

    table.sort(Motions)
    return table.concat(Motions, " / "), #Motions > 1
end

local function HandleView(Data)
    if type(Data) ~= "table" then
        return
    end

    local Ride = Data.ride

    if type(Ride) ~= "table" or Ride.ending then
        if CurrentRideToken ~= nil then
            ResetRide(nil)

            if ESPEnabled then
                ClearVisuals()
            end
        end

        return
    end

    local Token = Ride.token

    if type(Token) ~= "string" or Token == "" then
        return
    end

    if Token ~= CurrentRideToken then
        ResetRide(Token)

        if ESPEnabled then
            ClearVisuals()
        end
    end

    local Actors = Ride.actors

    if type(Actors) ~= "table" then
        return
    end

    for _, Actor in ipairs(Actors) do
        if type(Actor) == "table" then
            RecordAnomaly(Actor)
        end
    end

    ActorDataReady = next(Anomalies) ~= nil and UnmappedAnomaly == nil
end

local function GetCandidateStatus(Model, OutfitCounts)
    local Outfit = GetPassengerIndex(Model)
    local Anomaly = Outfit and Anomalies[Outfit]

    if Anomaly then
        local Label, Ambiguous = GetAnomalyLabel(Anomaly)

        if Ambiguous or OutfitCounts[Outfit] > 1 then
            return "Possible", Label
        end

        return "Anomaly", Label
    end

    if UnmappedAnomaly then
        return "Possible", UnmappedAnomaly
    end

    if not ActorDataReady then
        return nil
    end

    return "Human", nil
end

local function MatchesESPFilter(Status)
    if ESPFilter == "All" then
        return true
    end

    if ESPFilter == "Anomalies Only" then
        return Status == "Anomaly"
    end

    if ESPFilter == "Anomalies + Possible" then
        return Status == "Anomaly" or Status == "Possible"
    end

    if ESPFilter == "Possible Only" then
        return Status == "Possible"
    end

    if ESPFilter == "Humans Only" then
        return Status == "Human"
    end

    return true
end

local function RefreshESP()
    if not ESPEnabled then
        return LastESPStats
    end

    local Candidates, OutfitCounts = GetCandidates()
    local CandidateSet = {}
    local PlayerRoot = GetPlayerRoot()
    local Stats = {
        Candidates = #Candidates,
        Confirmed = 0,
        Possible = 0,
        Nearest = "None",
        NearestDistance = nil
    }

    for _, Model in ipairs(Candidates) do
        CandidateSet[Model] = true
    end

    for Model in pairs(Visuals) do
        if not CandidateSet[Model] or not Model.Parent then
            RemoveVisual(Model)
        end
    end

    for _, Model in ipairs(Candidates) do
        local Status, AnomalyType = GetCandidateStatus(Model, OutfitCounts)
        local Root = GetRoot(Model)
        local Distance

        if Root and PlayerRoot then
            Distance = (Root.Position - PlayerRoot.Position).Magnitude
        end

        if Status == "Anomaly" then
            Stats.Confirmed = Stats.Confirmed + 1
        elseif Status == "Possible" then
            Stats.Possible = Stats.Possible + 1
        end

        if (Status == "Anomaly" or Status == "Possible")
            and Distance ~= nil
            and (Stats.NearestDistance == nil or Distance < Stats.NearestDistance) then
            Stats.Nearest = Model.Name
            Stats.NearestDistance = Distance
        end

        if Status and MatchesESPFilter(Status) then
            SetVisual(Model, Status, AnomalyType, Distance)
        else
            RemoveVisual(Model)
        end
    end

    LastESPStats = Stats
    return Stats
end

local function GetUpgradeRank(UpgradeId)
    if type(ProfileData) ~= "table" then
        return nil
    end

    local Record = GetRecord()
    local Ranks = Record and (Record.ranks or Record.Ranks)
    local Rank = type(Ranks) == "table" and Ranks[UpgradeId] or nil

    if type(Rank) ~= "number" then
        Rank = ProfileData[string.lower(UpgradeId)]
    end

    if type(Rank) == "number" then
        return math.clamp(math.floor(Rank), 0, 3)
    end

    return nil
end

local function HandleProfile(Data)
    if type(Data) ~= "table" then
        return
    end

    ProfileData = Data

    local Daily = Data.daily or Data.Daily

    if type(Daily) == "table" then
        if LastDailyDay ~= Daily.day then
            LastDailyDay = Daily.day
            DailyClaimedLocal = false
        end

        if Daily.ready ~= true then
            DailyPending = false
        end
    end

    if UpgradePending and PendingUpgradeId then
        local Rank = GetUpgradeRank(PendingUpgradeId)

        if Rank and PendingUpgradeRank and Rank > PendingUpgradeRank then
            local UpgradeId = PendingUpgradeId

            UpgradePending = false
            PendingUpgradeId = nil
            PendingUpgradeRank = nil
            PendingUpgradeAt = 0
            UpgradeNotice = nil
            UpgradePurchaseCount = UpgradePurchaseCount + 1

            Notify(
                "Upgrade Purchased",
                UpgradeId .. " is now rank " .. Rank .. "/3.",
                "check-circle"
            )
        end
    end

    if IsFreeClaimed() then
        FreeClaimedLocal = true
        FreeActionPending = nil
    end

    local Owned = GetOwnedItems()

    if type(Owned) == "table" then
        if not KnownOwnedEmotes then
            KnownOwnedEmotes = {}

            for ItemId in pairs(EmotePrices) do
                KnownOwnedEmotes[ItemId] = Owned[ItemId] == true
            end
        else
            local NewlyOwnedEmote

            for ItemId in pairs(EmotePrices) do
                local IsOwned = Owned[ItemId] == true
                local WasOwned = KnownOwnedEmotes[ItemId] == true
                KnownOwnedEmotes[ItemId] = IsOwned

                if IsOwned and not WasOwned and not NewlyOwnedEmote then
                    NewlyOwnedEmote = ItemId
                end
            end

            if NewlyOwnedEmote and AutoEquipNewEmotesEnabled then
                SelectedWearEmoteId = NewlyOwnedEmote

                if AutoWearItem then
                    AutoWearItem(NewlyOwnedEmote, "Emote")
                end
            end
        end
    end
end

local function GetUpgradeTargets()
    if UpgradeMode == "All (Priority Order)" then
        return UpgradePriorityOrders[UpgradePriority] or UpgradePriorityOrders["Focus > Radio > Overtime"]
    end

    return {SelectedUpgradeId}
end

local function ProcessAutoUpgrades()
    if not AutoUpgradesEnabled or UpgradeBlocked then
        return
    end

    local Now = os.clock()

    if UpgradePending then
        if Now - PendingUpgradeAt >= UpgradePendingTimeout then
            UpgradePending = false
            PendingUpgradeId = nil
            PendingUpgradeRank = nil
            PendingUpgradeAt = 0
            UpgradeBlocked = true

            Notify(
                "Auto Upgrades",
                "No upgrade confirmation received. Toggle Auto Upgrades off and on to retry.",
                "alert-triangle"
            )
        end

        return
    end

    if Now - LastUpgradeRequest < UpgradeRequestInterval then
        return
    end

    local Coins = GetCoins()

    if Coins == nil then
        if UpgradeNotice ~= "profile" then
            UpgradeNotice = "profile"
            Notify("Auto Upgrades", "Waiting for coin profile data.", "info")
        end

        return
    end

    local Targets = GetUpgradeTargets()
    local ChosenId
    local ChosenRank
    local HasUpgrade = false
    local MissingRank = false

    for _, UpgradeId in ipairs(Targets) do
        local Rank = GetUpgradeRank(UpgradeId)

        if Rank == nil then
            MissingRank = true
        elseif Rank < 3 then
            HasUpgrade = true
            local Cost = UpgradeCosts[UpgradeId][Rank + 1]

            if Coins - Cost >= UpgradeReserve then
                ChosenId = UpgradeId
                ChosenRank = Rank
                break
            end
        end
    end

    if not ChosenId then
        local NoticeKey
        local Message
        local Icon

        if MissingRank then
            NoticeKey = "profile-ranks"
            Message = "Waiting for upgrade rank profile data."
            Icon = "info"
        elseif not HasUpgrade then
            NoticeKey = "maxed"
            Message = "All upgrades in the selected target are maxed (3/3)."
            Icon = "check-circle"
        else
            NoticeKey = "reserve:" .. tostring(UpgradeReserve)
            Message = "No affordable upgrade remains above your " .. UpgradeReserve .. " coin reserve."
            Icon = "coins"
        end

        if UpgradeNotice ~= NoticeKey then
            UpgradeNotice = NoticeKey
            Notify("Auto Upgrades", Message, Icon)
        end

        return
    end

    UpgradeNotice = nil

    if FireRequest({kind = "Upgrade", id = ChosenId}) then
        UpgradePending = true
        PendingUpgradeId = ChosenId
        PendingUpgradeRank = ChosenRank
        PendingUpgradeAt = Now
        LastUpgradeRequest = Now
    else
        LastUpgradeRequest = Now
        Notify("Auto Upgrades", "Could not send the upgrade request.", "alert-triangle")
    end
end

local function BuySelectedItem(ItemId, Category)
    if type(ItemId) ~= "string" or ItemId == "" then
        Notify("Shop", "Select an item first.", "alert-triangle")
        return
    end

    local Now = os.clock()
    local LastPurchaseAt = Category == "Aura" and LastAuraPurchaseAt or LastEmotePurchaseAt

    if Now - LastPurchaseAt < ManualPurchaseCooldown then
        return
    end

    local Prices = Category == "Aura" and AuraPrices or EmotePrices
    local Cost = Prices[ItemId]
    local Coins = GetCoins()
    local Owned = GetOwnedItems()

    if Owned and Owned[ItemId] == true then
        Notify("Shop", ItemId .. " is already owned.", "check-circle")
        return
    end

    if Coins == nil then
        Notify("Shop", "Waiting for coin profile data.", "info")
        return
    end

    if Cost and Coins < Cost then
        Notify(
            "Shop",
            "Not enough coins. " .. ItemId .. " costs " .. Cost .. " coins.",
            "coins"
        )
        return
    end

    if FireRequest({kind = "Buy", id = ItemId}) then
        if Category == "Aura" then
            LastAuraPurchaseAt = Now
        else
            LastEmotePurchaseAt = Now
        end

        Notify("Shop", "Purchase request sent for " .. ItemId .. ".", "shopping-cart")
    else
        Notify("Shop", "Could not send the purchase request.", "alert-triangle")
    end
end

local function GetFreeEmoteSlot(Equipped)
    for _, Slot in ipairs(EmoteWheelSlots) do
        if Equipped[Slot] == nil or Equipped[Slot] == "" then
            return Slot
        end
    end

    return nil
end

AutoWearItem = function(ItemId, Category)
    if type(ItemId) ~= "string" or ItemId == "" then
        Notify("Wear Item", "Select an item first.", "alert-triangle")
        return
    end

    local Owned = GetOwnedItems()
    local Equipped = GetEquippedItems()

    if not Owned or not Equipped then
        Notify("Wear Item", "Waiting for inventory profile data.", "info")
        return
    end

    if Owned[ItemId] ~= true then
        Notify("Wear Item", ItemId .. " is not owned yet.", "alert-triangle")
        return
    end

    local Slot

    if Category == "Aura" then
        Slot = "Aura"

        if Equipped[Slot] == ItemId then
            Notify("Wear Aura", ItemId .. " is already equipped.", "check-circle")
            return
        end
    else
        for _, EmoteSlot in ipairs(EmoteWheelSlots) do
            if Equipped[EmoteSlot] == ItemId then
                Notify("Wear Emote", ItemId .. " is already on your emote wheel.", "check-circle")
                return
            end
        end

        if SelectedEmoteSlot == "First Free Slot" then
            Slot = GetFreeEmoteSlot(Equipped)

            if not Slot then
                Notify(
                    "Wear Emote",
                    "All emote slots are occupied. Select a slot before replacing an emote.",
                    "alert-triangle"
                )
                return
            end
        else
            Slot = SelectedEmoteSlot
            local Existing = Equipped[Slot]

            if Existing ~= nil and Existing ~= "" and Existing ~= ItemId and not AllowEmoteReplacement then
                Notify(
                    "Wear Emote",
                    Slot .. " is occupied by " .. tostring(Existing) .. ". Enable replacement or choose an empty slot.",
                    "alert-triangle"
                )
                return
            end
        end
    end

    if FireRequest({kind = "Equip", slot = Slot, id = ItemId}) then
        Notify(
            Category == "Aura" and "Wear Aura" or "Wear Emote",
            ItemId .. " equip request sent to " .. Slot .. ".",
            "check-circle"
        )
    else
        Notify("Wear Item", "Could not send the wear request.", "alert-triangle")
    end
end

local function GetCratePool()
    local TargetPool = CrateTargetPools[SelectedCrateTarget]

    if TargetPool then
        return TargetPool
    end

    if SelectedCrateMode == "Both" then
        return NextAutoCratePool
    end

    return SelectedCrateMode
end

local function StopAutoCrates(Reason)
    AutoBuyCratesEnabled = false
    CratePending = false
    CratePendingAt = 0
    Notify("Auto Crates", Reason, "check-circle")
end

local function HandleCase(Data)
    if not CratePending then
        return
    end

    CratePending = false
    CratePendingAt = 0
    CratesOpenedCount = CratesOpenedCount + 1
    NextCratePurchaseAt = os.clock() + CratePurchaseCooldown
    CrateNotice = nil

    local ItemId

    if type(Data) == "table" then
        ItemId = Data.Id or Data.id
    end

    if type(ItemId) == "string" and ItemId ~= "" then
        Notify("Crate Opened", "Received " .. ItemId .. ".", "gift")

        if SelectedCrateTarget == ItemId then
            StopAutoCrates("Target obtained: " .. ItemId .. ".")
        end
    else
        Notify("Crate Opened", "Case result received.", "gift")
    end
end

local function ProcessAutoCrates()
    if not AutoBuyCratesEnabled then
        return
    end

    local Now = os.clock()

    if CratePending then
        if Now - CratePendingAt < CratePendingTimeout then
            return
        end

        CratePending = false
        CratePendingAt = 0
        NextCratePurchaseAt = Now + CrateRetryDelay

        Notify(
            "Auto Crates",
            "No case response received. Retrying after a short cooldown.",
            "alert-triangle"
        )
        return
    end

    if Now < NextCratePurchaseAt then
        return
    end

    local Owned = GetOwnedItems()

    if SelectedCrateTarget ~= "No Target" then
        if not Owned then
            if CrateNotice ~= "inventory" then
                CrateNotice = "inventory"
                Notify("Auto Crates", "Waiting for inventory profile data.", "info")
            end
            return
        end

        if Owned[SelectedCrateTarget] == true then
            StopAutoCrates("Target obtained: " .. SelectedCrateTarget .. ".")
            return
        end
    end

    if MaxCrateCount and CrateAttemptsCount >= MaxCrateCount then
        StopAutoCrates("Maximum case count reached: " .. MaxCrateCount .. ".")
        return
    end

    if MaxCrateBudget and CrateSpentCoins + 300 > MaxCrateBudget then
        StopAutoCrates("Maximum crate budget reached: " .. MaxCrateBudget .. " coins.")
        return
    end

    local Coins = GetCoins()

    if Coins == nil then
        if CrateNotice ~= "profile" then
            CrateNotice = "profile"
            Notify("Auto Crates", "Waiting for coin profile data.", "info")
        end
        return
    end

    if Coins < 300 then
        if CrateNotice ~= "coins" then
            CrateNotice = "coins"
            Notify("Auto Crates", "Not enough coins. Each case costs 300 coins.", "coins")
        end
        return
    end

    local Pool = GetCratePool()

    if not Pool then
        return
    end

    CrateNotice = nil

    if FireRequest({kind = "Case", pool = Pool}) then
        CratePending = true
        CratePendingAt = Now
        NextCratePurchaseAt = Now + CratePurchaseCooldown
        CrateAttemptsCount = CrateAttemptsCount + 1
        CrateSpentCoins = CrateSpentCoins + 300

        if SelectedCrateMode == "Both" and SelectedCrateTarget == "No Target" then
            NextAutoCratePool = Pool == "Aura" and "Emote" or "Aura"
        end
    else
        NextCratePurchaseAt = Now + CrateRetryDelay
        Notify("Auto Crates", "Could not send the case request.", "alert-triangle")
    end
end

local function GetDailyData()
    if type(ProfileData) ~= "table" then
        return nil
    end

    local Daily = ProfileData.daily or ProfileData.Daily
    return type(Daily) == "table" and Daily or nil
end

local function ProcessAutoDaily()
    if not AutoDailyEnabled then
        return
    end

    local Now = os.clock()

    if DailyPending then
        if Now - DailyPendingAt < DailyPendingTimeout then
            return
        end

        DailyPending = false
        DailyRetryAt = Now + 10
        Notify("Daily Reward", "No claim confirmation received. Retrying later.", "alert-triangle")
        return
    end

    if Now < DailyRetryAt or DailyClaimedLocal then
        return
    end

    local Daily = GetDailyData()

    if not Daily then
        return
    end

    if Daily.ready ~= true then
        return
    end

    if FireRequest({kind = "Daily"}) then
        DailyPending = true
        DailyPendingAt = Now
    else
        DailyRetryAt = Now + 10
        Notify("Daily Reward", "Could not send the daily claim request.", "alert-triangle")
    end
end

local function GetQuestView()
    if type(ProfileData) ~= "table" then
        return nil
    end

    if JobsModule and type(JobsModule.view) == "function" then
        local Success, Result = pcall(function()
            return JobsModule.view(ProfileData, Workspace:GetServerTimeNow())
        end)

        if Success and type(Result) == "table" then
            return Result
        end
    end

    local Quests = ProfileData.quests or ProfileData.Quests
    return type(Quests) == "table" and Quests or nil
end

local function ProcessAutoQuests()
    if not AutoQuestsEnabled then
        return
    end

    local Now = os.clock()

    if QuestPendingId then
        if Now - QuestPendingAt < QuestPendingTimeout then
            return
        end

        QuestPendingId = nil
        QuestPendingAt = 0
        QuestRetryAt = Now + 8
        Notify("Quest Rewards", "No claim confirmation received. Retrying later.", "alert-triangle")
        return
    end

    if Now < QuestRetryAt then
        return
    end

    local QuestView = GetQuestView()

    if not QuestView then
        return
    end

    for _, QuestId in ipairs(QuestIds) do
        local Quest = QuestView[QuestId]

        if type(Quest) == "table" then
            local Ready = Quest.mark == "Ready"
                or (type(Quest.progress) == "number"
                    and type(Quest.goal) == "number"
                    and Quest.progress >= Quest.goal
                    and Quest.claimed ~= true)

            if Quest.claimed == true then
                QuestClaimedLocal[QuestId] = nil
            elseif Ready and not QuestClaimedLocal[QuestId] then
                if FireRequest({kind = "Quest", id = QuestId}) then
                    QuestPendingId = QuestId
                    QuestPendingAt = Now
                else
                    QuestRetryAt = Now + 8
                    Notify("Quest Rewards", "Could not send the claim request for " .. QuestId .. ".", "alert-triangle")
                end

                return
            end
        end
    end
end

IsFreeClaimed = function()
    if type(ProfileData) ~= "table" then
        return false
    end

    if ProfileData.freeClaimed == true then
        return true
    end

    local Record = GetRecord()
    return Record ~= nil and Record.freeClaimed == true
end

local function ProcessAutoFreeReward()
    local Claimed = IsFreeClaimed()

    if not AutoFreeRewardEnabled or FreeClaimedLocal or Claimed then
        if Claimed then
            FreeClaimedLocal = true
            AutoFreeRewardEnabled = false
        end
        return
    end

    local Now = os.clock()

    if FreeActionPending then
        if Now - FreeActionPendingAt < FreeActionPendingTimeout then
            return
        end

        FreeActionPending = nil
        FreeActionPendingAt = 0
        FreeRetryAt = Now + 10
        Notify("Free Reward", "The requirement check timed out. Retrying later.", "alert-triangle")
        return
    end

    if Now < FreeRetryAt then
        return
    end

    local Request

    if not FreeTasks.join then
        Request = {kind = "FreeTask", id = "join"}
        FreeActionPending = "join"
    elseif not FreeTasks.like then
        Request = {kind = "FreeTask", id = "like"}
        FreeActionPending = "like"
    else
        Request = {kind = "Free"}
        FreeActionPending = "claim"
    end

    if FireRequest(Request) then
        FreeActionPendingAt = Now
    else
        FreeActionPending = nil
        FreeActionPendingAt = 0
        FreeRetryAt = Now + 10
        Notify("Free Reward", "Could not send the verification request.", "alert-triangle")
    end
end

local function HandleReply(Request, Success, Message)
    if type(Request) ~= "table" then
        return
    end

    local Now = os.clock()

    if Request.kind == "Upgrade" then
        if Success then
            return
        end

        UpgradePending = false
        PendingUpgradeId = nil
        PendingUpgradeRank = nil
        PendingUpgradeAt = 0
        UpgradeBlocked = true
        Notify("Auto Upgrades", "Upgrade rejected: " .. tostring(Message or "Unknown response"), "alert-triangle")
        return
    end

    if Request.kind == "Daily" then
        DailyPending = false
        DailyPendingAt = 0

        if Success then
            DailyClaimedLocal = true
            Notify("Daily Reward", "Daily reward claimed.", "check-circle")
        else
            DailyRetryAt = Now + 15
            Notify("Daily Reward", "Claim not accepted: " .. tostring(Message or "Not ready"), "alert-triangle")
        end

        return
    end

    if Request.kind == "Quest" then
        local QuestId = Request.id
        QuestPendingId = nil
        QuestPendingAt = 0

        if Success then
            QuestClaimedLocal[QuestId] = true
            QuestClaimCount = QuestClaimCount + 1
            QuestRetryAt = Now + 1.5
            Notify("Quest Rewards", "Claimed " .. tostring(QuestId) .. ".", "check-circle")
        else
            QuestRetryAt = Now + 12
            Notify("Quest Rewards", "Claim not accepted: " .. tostring(Message or "Not ready"), "alert-triangle")
        end

        return
    end

    if Request.kind == "FreeTask" then
        local Id = Request.id
        FreeActionPending = nil
        FreeActionPendingAt = 0

        if Success then
            FreeTasks[Id] = true
            FreeRetryAt = Now + 0.5
        else
            FreeTasks[Id] = false
            FreeRetryAt = Now + 30
            Notify(
                "Free Reward",
                Id == "join" and "Join the required group first. The script will recheck later."
                    or "Like the game first. The script will recheck later.",
                "alert-triangle"
            )
        end

        return
    end

    if Request.kind == "Free" then
        FreeActionPending = nil
        FreeActionPendingAt = 0

        if Success then
            FreeClaimedLocal = true
            AutoFreeRewardEnabled = false
            Notify("Free Reward", "Free reward claimed.", "check-circle")
        else
            FreeRetryAt = Now + 30
            Notify("Free Reward", "Claim not accepted: " .. tostring(Message or "Requirements not met"), "alert-triangle")
        end
    end
end

local function CountOwned(Items)
    local Owned = GetOwnedItems()

    if not Owned then
        return 0
    end

    local Count = 0

    for ItemId in pairs(Items) do
        if Owned[ItemId] == true then
            Count = Count + 1
        end
    end

    return Count
end

local function GetDashboardText()
    local Coins = GetCoins()
    local Focus = GetUpgradeRank("Focus")
    local Radio = GetUpgradeRank("Radio")
    local Overtime = GetUpgradeRank("Overtime")
    local AuraCount = CountOwned(AuraPrices)
    local EmoteCount = CountOwned(EmotePrices)

    return string.format(
        "Coins: %s  |  Upgrades: F %s/3  R %s/3  O %s/3\nAuras: %d/%d  |  Emotes: %d/%d  |  Cases opened: %d\nUpgrade buys: %d  |  Daily: %s  |  Quest claims: %d  |  ESP: %d",
        Coins and tostring(math.floor(Coins)) or "?",
        Focus ~= nil and tostring(Focus) or "?",
        Radio ~= nil and tostring(Radio) or "?",
        Overtime ~= nil and tostring(Overtime) or "?",
        AuraCount,
        6,
        EmoteCount,
        6,
        CratesOpenedCount,
        UpgradePurchaseCount,
        DailyClaimedLocal and "1" or "0",
        QuestClaimCount,
        LastESPStats.Candidates
    )
end

local HUDGui
local HUDFrame
local HUDLabel

local function EnsureHUD()
    if HUDGui and HUDGui.Parent then
        return
    end

    HUDGui = Instance.new("ScreenGui")
    HUDGui.Name = "AnomalyElevatorHUD"
    HUDGui.ResetOnSpawn = false
    HUDGui.IgnoreGuiInset = true
    HUDGui.DisplayOrder = 20
    HUDGui.Parent = PlayerGui

    HUDFrame = Instance.new("Frame")
    HUDFrame.Name = "Panel"
    HUDFrame.AnchorPoint = Vector2.new(0, 1)
    HUDFrame.Position = UDim2.new(0, 12, 1, -14)
    HUDFrame.Size = UDim2.fromOffset(470, 92)
    HUDFrame.BackgroundColor3 = Color3.fromRGB(15, 18, 25)
    HUDFrame.BackgroundTransparency = 0.18
    HUDFrame.BorderSizePixel = 0
    HUDFrame.Visible = false
    HUDFrame.Parent = HUDGui

    local Corner = Instance.new("UICorner")
    Corner.CornerRadius = UDim.new(0, 8)
    Corner.Parent = HUDFrame

    local Stroke = Instance.new("UIStroke")
    Stroke.Color = Color3.fromRGB(100, 110, 130)
    Stroke.Transparency = 0.35
    Stroke.Parent = HUDFrame

    HUDLabel = Instance.new("TextLabel")
    HUDLabel.BackgroundTransparency = 1
    HUDLabel.Position = UDim2.fromOffset(10, 7)
    HUDLabel.Size = UDim2.new(1, -20, 1, -14)
    HUDLabel.Font = Enum.Font.GothamMedium
    HUDLabel.TextSize = 12
    HUDLabel.TextColor3 = Color3.fromRGB(235, 239, 245)
    HUDLabel.TextXAlignment = Enum.TextXAlignment.Left
    HUDLabel.TextYAlignment = Enum.TextYAlignment.Center
    HUDLabel.TextWrapped = true
    HUDLabel.Parent = HUDFrame
end

local function UpdateHUD()
    if not ShowESPInfo and not ShowStatsHUD then
        if HUDFrame then
            HUDFrame.Visible = false
        end
        return
    end

    EnsureHUD()

    local Lines = {}

    if ShowESPInfo then
        local Nearest = "None"

        if LastESPStats.NearestDistance then
            Nearest = string.format("%s (%.0fm)", LastESPStats.Nearest, LastESPStats.NearestDistance)
        end

        table.insert(
            Lines,
            string.format(
                "ESP  |  Candidates: %d  |  Anomalies: %d  |  Possible: %d  |  Nearest: %s",
                LastESPStats.Candidates,
                LastESPStats.Confirmed,
                LastESPStats.Possible,
                Nearest
            )
        )
    end

    if ShowStatsHUD then
        table.insert(Lines, GetDashboardText())
    end

    HUDLabel.Text = table.concat(Lines, "\n")

    local Camera = Workspace.CurrentCamera
    local ViewportWidth = Camera and Camera.ViewportSize.X or 470
    local Width = math.max(240, math.min(470, ViewportWidth - 24))
    local Height = ShowESPInfo and ShowStatsHUD and 176 or (ShowStatsHUD and 132 or 76)

    HUDFrame.Size = UDim2.fromOffset(Width, Height)
    HUDFrame.Visible = #Lines > 0
end

local function RefreshDashboard()
    local Message = GetDashboardText()
    Notify("Anomaly Elevator Dashboard", Message, "activity")
end

ESPTab:Toggle({
    Title = "Anomaly ESP",
    Desc = "Identify human candidates and highlight anomalies.",
    Value = false,
    Callback = function(State)
        ESPEnabled = State

        if State then
            RefreshESP()
            Notify("Anomaly ESP", "Enabled.", "scan-eye")
        else
            ClearVisuals()
            LastESPStats = {
                Candidates = 0,
                Confirmed = 0,
                Possible = 0,
                Nearest = "None",
                NearestDistance = nil
            }
            Notify("Anomaly ESP", "Disabled.", "eye-off")
        end

        UpdateHUD()
    end
})

ESPTab:Toggle({
    Title = "Show Distance",
    Desc = "Display distance from your character on each passenger label.",
    Value = true,
    Callback = function(State)
        ESPShowDistance = State
        if ESPEnabled then
            RefreshESP()
        end
    end
})

ESPTab:Dropdown({
    Title = "ESP Filter",
    Desc = "Choose which passenger statuses are highlighted.",
    Values = {"All", "Anomalies Only", "Anomalies + Possible", "Possible Only", "Humans Only"},
    Value = ESPFilter,
    AllowNone = false,
    SearchBarEnabled = false,
    Callback = function(Option)
        ESPFilter = Option
        if ESPEnabled then
            RefreshESP()
        end
    end
})

DashboardTab:Toggle({
    Title = "Show ESP Summary HUD",
    Desc = "Show candidate count, confirmed anomalies, possible anomalies, and nearest target.",
    Value = false,
    Callback = function(State)
        ShowESPInfo = State
        UpdateHUD()
    end
})

DashboardTab:Toggle({
    Title = "Show Stats HUD",
    Desc = "Show coins, upgrade ranks, owned items, and crate totals.",
    Value = false,
    Callback = function(State)
        ShowStatsHUD = State
        UpdateHUD()
    end
})

DashboardTab:Button({
    Title = "Refresh Dashboard",
    Desc = "Display your current profile and automation totals.",
    Callback = RefreshDashboard
})

UpgradeTab:Dropdown({
    Title = "Select Upgrade",
    Desc = "Used when Upgrade Target is set to Selected Upgrade.",
    Values = {"Focus", "Radio", "Overtime"},
    Value = SelectedUpgradeId,
    AllowNone = false,
    SearchBarEnabled = false,
    Callback = function(Option)
        if UpgradeCosts[Option] then
            SelectedUpgradeId = Option
            UpgradeNotice = nil
        end
    end
})

UpgradeTab:Dropdown({
    Title = "Upgrade Target",
    Desc = "Upgrade one selection or all upgrades in priority order.",
    Values = {"Selected Upgrade", "All (Priority Order)"},
    Value = UpgradeMode,
    AllowNone = false,
    SearchBarEnabled = false,
    Callback = function(Option)
        UpgradeMode = Option
        UpgradeNotice = nil
    end
})

UpgradeTab:Dropdown({
    Title = "Upgrade Priority",
    Desc = "Priority order used when upgrading all.",
    Values = {
        "Focus > Radio > Overtime",
        "Radio > Focus > Overtime",
        "Overtime > Focus > Radio"
    },
    Value = UpgradePriority,
    AllowNone = false,
    SearchBarEnabled = false,
    Callback = function(Option)
        if UpgradePriorityOrders[Option] then
            UpgradePriority = Option
            UpgradeNotice = nil
        end
    end
})

UpgradeTab:Dropdown({
    Title = "Keep Coin Reserve",
    Desc = "Auto Upgrades will not spend below this balance.",
    Values = {"0", "100", "250", "500", "1000"},
    Value = "0",
    AllowNone = false,
    SearchBarEnabled = false,
    Callback = function(Option)
        UpgradeReserve = tonumber(Option) or 0
        UpgradeNotice = nil
    end
})

UpgradeTab:Toggle({
    Title = "Auto Upgrades",
    Desc = "Automatically buys the next available upgrade while respecting your coin reserve.",
    Value = false,
    Callback = function(State)
        AutoUpgradesEnabled = State

        if State then
            UpgradeBlocked = false
            UpgradeNotice = nil
            Notify("Auto Upgrades", "Enabled.", "trending-up")
        else
            UpgradePending = false
            PendingUpgradeId = nil
            PendingUpgradeRank = nil
            PendingUpgradeAt = 0
            Notify("Auto Upgrades", "Disabled.", "toggle-left")
        end
    end
})

AuraTab:Dropdown({
    Title = "Select Aura",
    Desc = "Aura prices are shown using the game's rarity prices.",
    Values = AuraOptions,
    Value = "Graphite Flecks - 120 Coins",
    AllowNone = false,
    SearchBarEnabled = true,
    Callback = function(Option)
        local ItemId = AuraOptionToId[Option]
        if ItemId then
            SelectedAuraId = ItemId
        end
    end
})

AuraTab:Button({
    Title = "Buy Selected Aura",
    Desc = "Purchase the selected aura with coins.",
    Callback = function()
        BuySelectedItem(SelectedAuraId, "Aura")
    end
})

AuraTab:Dropdown({
    Title = "Select Aura to Wear",
    Desc = "Choose an owned aura to equip.",
    Values = AuraOptions,
    Value = "Graphite Flecks - 120 Coins",
    AllowNone = false,
    SearchBarEnabled = true,
    Callback = function(Option)
        local ItemId = AuraOptionToId[Option]
        if ItemId then
            SelectedWearAuraId = ItemId
        end
    end
})

AuraTab:Button({
    Title = "Wear Selected Aura",
    Desc = "Equip the selected aura.",
    Callback = function()
        AutoWearItem(SelectedWearAuraId, "Aura")
    end
})

EmoteTab:Dropdown({
    Title = "Select Emote",
    Desc = "Emote prices are shown using the game's rarity prices.",
    Values = EmoteOptions,
    Value = "Check Watch - 120 Coins",
    AllowNone = false,
    SearchBarEnabled = true,
    Callback = function(Option)
        local ItemId = EmoteOptionToId[Option]
        if ItemId then
            SelectedEmoteId = ItemId
        end
    end
})

EmoteTab:Button({
    Title = "Buy Selected Emote",
    Desc = "Purchase the selected emote with coins.",
    Callback = function()
        BuySelectedItem(SelectedEmoteId, "Emote")
    end
})

EmoteTab:Dropdown({
    Title = "Select Emote to Wear",
    Desc = "Choose an owned emote to add to your emote wheel.",
    Values = EmoteOptions,
    Value = "Check Watch - 120 Coins",
    AllowNone = false,
    SearchBarEnabled = true,
    Callback = function(Option)
        local ItemId = EmoteOptionToId[Option]
        if ItemId then
            SelectedWearEmoteId = ItemId
        end
    end
})

EmoteTab:Toggle({
    Title = "Auto Equip New Emotes",
    Desc = "Automatically equips emotes newly added to your inventory without replacing occupied slots by default.",
    Value = false,
    Callback = function(State)
        AutoEquipNewEmotesEnabled = State
        Notify("Auto Equip New Emotes", State and "Enabled for newly acquired emotes." or "Disabled.", State and "check-circle" or "toggle-left")
    end
})

EmoteTab:Dropdown({
    Title = "Emote Wheel Slot",
    Desc = "Choose the first free slot or a specific slot.",
    Values = EmoteSlotOptions,
    Value = SelectedEmoteSlot,
    AllowNone = false,
    SearchBarEnabled = false,
    Callback = function(Option)
        if table.find(EmoteSlotOptions, Option) then
            SelectedEmoteSlot = Option
        end
    end
})

EmoteTab:Toggle({
    Title = "Allow Slot Replacement",
    Desc = "Allow the selected emote to replace an occupied wheel slot.",
    Value = false,
    Callback = function(State)
        AllowEmoteReplacement = State
    end
})

EmoteTab:Button({
    Title = "Wear Selected Emote",
    Desc = "Equip the emote using the selected wheel slot rules.",
    Callback = function()
        AutoWearItem(SelectedWearEmoteId, "Emote")
    end
})

CratesTab:Dropdown({
    Title = "Select Crate",
    Desc = "Choose Aura, Emote, or alternate between both. Each case costs 300 coins.",
    Values = CrateOptions,
    Value = "Aura Case",
    AllowNone = false,
    SearchBarEnabled = false,
    Callback = function(Option)
        if Option == "Aura Case" then
            SelectedCrateMode = "Aura"
        elseif Option == "Emote Case" then
            SelectedCrateMode = "Emote"
        elseif Option == "Both Cases" then
            SelectedCrateMode = "Both"
        end

        NextAutoCratePool = "Aura"
        CrateNotice = nil
        NextCratePurchaseAt = 0
    end
})

CratesTab:Dropdown({
    Title = "Stop When Target Is Owned",
    Desc = "Choose an item to stop crate opening when it is acquired.",
    Values = CrateTargetOptions,
    Value = SelectedCrateTarget,
    AllowNone = false,
    SearchBarEnabled = true,
    Callback = function(Option)
        if table.find(CrateTargetOptions, Option) then
            SelectedCrateTarget = Option
            NextCratePurchaseAt = 0
        end
    end
})

CratesTab:Dropdown({
    Title = "Maximum Crate Budget",
    Desc = "Maximum gross coin spend for this auto crate session.",
    Values = {"Unlimited", "300", "600", "900", "1500", "3000"},
    Value = "Unlimited",
    AllowNone = false,
    SearchBarEnabled = false,
    Callback = function(Option)
        MaxCrateBudget = Option == "Unlimited" and nil or tonumber(Option)
        NextCratePurchaseAt = 0
    end
})

CratesTab:Dropdown({
    Title = "Maximum Case Count",
    Desc = "Maximum number of case requests in this auto crate session.",
    Values = {"Unlimited", "1", "3", "5", "10", "25"},
    Value = "Unlimited",
    AllowNone = false,
    SearchBarEnabled = false,
    Callback = function(Option)
        MaxCrateCount = Option == "Unlimited" and nil or tonumber(Option)
        NextCratePurchaseAt = 0
    end
})

CratesTab:Toggle({
    Title = "Auto Buy Selected Crate",
    Desc = "Automatically opens the selected case and stops at the target, budget, or case limit.",
    Value = false,
    Callback = function(State)
        AutoBuyCratesEnabled = State
        CrateNotice = nil
        NextCratePurchaseAt = 0

        if State then
            CrateSpentCoins = 0
            CrateAttemptsCount = 0
            CratesOpenedCount = 0
            CratePending = false
            CratePendingAt = 0
            NextAutoCratePool = "Aura"
            Notify("Auto Crates", "Enabled for " .. SelectedCrateMode .. ".", "gift")
        else
            CratePending = false
            CratePendingAt = 0
            Notify("Auto Crates", "Disabled.", "toggle-left")
        end
    end
})

RewardTab:Toggle({
    Title = "Auto Claim Daily Reward",
    Desc = "Claims only when the game's daily profile state reports ready.",
    Value = false,
    Callback = function(State)
        AutoDailyEnabled = State
        DailyRetryAt = 0

        if State then
            Notify("Daily Reward", "Automation enabled.", "calendar-check")
        else
            DailyPending = false
            DailyPendingAt = 0
            Notify("Daily Reward", "Automation disabled.", "toggle-left")
        end
    end
})

RewardTab:Toggle({
    Title = "Auto Claim Quest Rewards",
    Desc = "Claims daily and weekly quests only after their progress reaches the game-defined goal.",
    Value = false,
    Callback = function(State)
        AutoQuestsEnabled = State
        QuestRetryAt = 0

        if State then
            Notify("Quest Rewards", "Automation enabled.", "list-checks")
        else
            QuestPendingId = nil
            QuestPendingAt = 0
            Notify("Quest Rewards", "Automation disabled.", "toggle-left")
        end
    end
})

RewardTab:Toggle({
    Title = "Auto Claim Free Reward",
    Desc = "Checks group membership and game-like requirements, then claims only when both are verified.",
    Value = false,
    Callback = function(State)
        AutoFreeRewardEnabled = State
        FreeRetryAt = 0
        FreeActionPending = nil
        FreeActionPendingAt = 0

        if State then
            FreeTasks.join = false
            FreeTasks.like = false
            FreeClaimedLocal = IsFreeClaimed()
            Notify("Free Reward", "Verification enabled. The script will not join or like the game for you.", "gift")
        else
            Notify("Free Reward", "Automation disabled.", "toggle-left")
        end
    end
})

local Connected, ConnectionError = pcall(function()
    Events.view:connect(HandleView)
    Events.profile:connect(HandleProfile)
    Events.case:connect(HandleCase)
    Events.reply:connect(HandleReply)

    Events.command:fire(
        "Sync",
        "",
        0,
        "",
        false,
        false
    )
end)

if not Connected then
    warn("Anomaly Elevator connection error:", ConnectionError)
    Notify("Connection Error", "Could not connect to elevator data.", "alert-triangle")
    return
end

local UpdateInterval = 0.25
local UpdateElapsed = 0
local HUDElapsed = 0

RunService.Heartbeat:Connect(function(DeltaTime)
    if not ESPEnabled
        and not AutoUpgradesEnabled
        and not AutoBuyCratesEnabled
        and not AutoDailyEnabled
        and not AutoQuestsEnabled
        and not AutoFreeRewardEnabled
        and not ShowESPInfo
        and not ShowStatsHUD
        and not CratePending
        and not DailyPending
        and QuestPendingId == nil
        and FreeActionPending == nil then
        return
    end

    UpdateElapsed = UpdateElapsed + DeltaTime
    HUDElapsed = HUDElapsed + DeltaTime

    if UpdateElapsed < UpdateInterval then
        return
    end

    UpdateElapsed = 0

    if ESPEnabled then
        RefreshESP()
    end

    if AutoUpgradesEnabled then
        ProcessAutoUpgrades()
    end

    if AutoBuyCratesEnabled or CratePending then
        ProcessAutoCrates()
    end

    if AutoDailyEnabled or DailyPending then
        ProcessAutoDaily()
    end

    if AutoQuestsEnabled or QuestPendingId then
        ProcessAutoQuests()
    end

    if AutoFreeRewardEnabled or FreeActionPending then
        ProcessAutoFreeReward()
    end

    if HUDElapsed >= 0.5 then
        HUDElapsed = 0
        UpdateHUD()
    end
end)

Notify("Anomaly Elevator", "Ready.", "check-circle")
