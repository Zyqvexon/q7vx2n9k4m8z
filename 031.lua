local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("FirecrackerShared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = Shared:WaitForChild("Remotes")
local Request = Remotes:WaitForChild("Request")
local DataUpdated = Remotes:WaitForChild("DataUpdated")
local Zones = workspace:WaitForChild("Map"):WaitForChild("Zones")

local UseEvent = Player:WaitForChild("FC_Use", 15)

if not UseEvent or not UseEvent:IsA("BindableEvent") then
    warn("Firecracker controller unavailable")
    return
end

local Loaded, WindUI = pcall(function()
    return loadstring(game:HttpGet(
        "https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"
    ))()
end)

if not Loaded or not WindUI then
    warn("WindUI failed to load")
    return
end

local Window = WindUI:CreateWindow({
    Title = "[🎇] Firecracker Sim",
    Author = "Ovei",
    Folder = "FirecrackerAutomation",
    Theme = "Dark",
    Size = UDim2.fromOffset(520, 520),
    MinSize = Vector2.new(320, 340),
    ToggleKey = Enum.KeyCode.RightShift,
    Resizable = true
})

local PlacementTab = Window:Tab({
    Title = "Placement",
    Icon = "flame"
})

local ShopTab = Window:Tab({
    Title = "Shop",
    Icon = "shopping-cart"
})

local PropsTab = Window:Tab({
    Title = "Props",
    Icon = "package"
})

local UpgradesTab = Window:Tab({
    Title = "Upgrades",
    Icon = "zap"
})

local TravelTab = Window:Tab({
    Title = "Travel",
    Icon = "map-pin"
})

local RebirthTab = Window:Tab({
    Title = "Rebirth",
    Icon = "repeat"
})

local Items = Config.List()
local PropItems = Config.PropList()
local UpgradeItems = Config.Upgrades or {}
local Inventory = {}

local SelectedPlaceId
local SelectedBuyId
local SelectedPropId
local SelectedUpgradeId
local SelectedZoneName

local AutoPlace = false
local AutoLight = false
local AutoBuyFirecrackers = false
local AutoBuyProps = false
local AutoUpgrades = false
local AutoRebirth = false

local PlaceDelay = 0.42
local LightDelay = 0.30
local BuyFirecrackerDelay = 0.40
local BuyPropDelay = 1.45
local UpgradeDelay = 2.1
local RebirthDelay = 5

local LastPlace = 0
local LastLight = 0
local LastBuyFirecracker = 0
local LastBuyProp = 0
local LastUpgrade = 0
local LastRebirth = 0
local LastRefresh = 0

local Refreshing = false
local UpdatingPlaceDropdown = false
local UpdatingLocationDropdown = false
local SelectionLost = false

local HoldPending = {}
local LastHold = {}

local PlaceDropdown
local BuyFirecrackerDropdown
local BuyPropDropdown
local UpgradeDropdown
local LocationDropdown

local PlaceOptionToId = {}
local BuyFirecrackerOptionToId = {}
local BuyPropOptionToId = {}
local UpgradeOptionToId = {}
local LocationOptionToName = {}
local ZoneByName = {}

local ServerActions = {
    BuyFirecracker = "Buy",
    BuyProp = "BuyProp",
    Upgrade = "Upgrade",
    Travel = "Travel",
    Rebirth = "Rebirth"
}

local LastActionWarning = {}
local ActionQueue = {}
local PendingActions = {}
local ActionQueueRunning = false

local function IsCandle(Id)
    local Type = Config.Types and Config.Types[Id]
    return Type and Type.Candle == true
end

local function InvokeAction(Action, ...)
    local Arguments = table.pack(...)
    local OK, Success, Result = pcall(function()
        return Request:InvokeServer(Action, table.unpack(Arguments, 1, Arguments.n))
    end)

    if not OK then
        if os.clock() - (LastActionWarning[Action] or 0) >= 10 then
            LastActionWarning[Action] = os.clock()
            warn("Firecracker action failed: " .. tostring(Action))
        end
    elseif Success ~= true and type(Result) == "string" then
        if os.clock() - (LastActionWarning[Action] or 0) >= 10 then
            LastActionWarning[Action] = os.clock()
            warn(tostring(Action) .. ": " .. Result)
        end
    end

    return OK and Success == true, Result
end

local function QueueAction(Key, Action, ...)
    if PendingActions[Key] then
        return
    end

    PendingActions[Key] = true
    table.insert(ActionQueue, {
        Key = Key,
        Action = Action,
        Arguments = table.pack(...)
    })

    if ActionQueueRunning then
        return
    end

    ActionQueueRunning = true

    task.spawn(function()
        while #ActionQueue > 0 do
            local Job = table.remove(ActionQueue, 1)

            InvokeAction(
                Job.Action,
                table.unpack(Job.Arguments, 1, Job.Arguments.n)
            )

            PendingActions[Job.Key] = nil
            task.wait(0.15)
        end

        ActionQueueRunning = false
    end)
end

local function GetInventory()
    local OK, Success, Data = pcall(function()
        return Request:InvokeServer("Get")
    end)

    if not OK or not Success or type(Data) ~= "table" then
        return false
    end

    Inventory = type(Data.Inventory) == "table" and Data.Inventory or {}

    return true
end

local function BuildPlaceOptions()
    local Options = {}
    local OptionToId = {}
    local IdToOption = {}

    for _, Item in ipairs(Items) do
        local Id = Item.Id
        local Count = tonumber(Inventory[Id]) or 0

        if Id and not IsCandle(Id) and (Item.Unlimited or Count > 0) then
            local Stock = Item.Unlimited and "INF" or "x" .. tostring(Count)
            local Label = string.format(
                "%s | %s | %s",
                Item.DisplayName or Id,
                Id,
                Stock
            )

            table.insert(Options, Label)
            OptionToId[Label] = Id
            IdToOption[Id] = Label
        end
    end

    return Options, OptionToId, IdToOption
end

local function UpdatePlaceDropdown(AllowAutoSelect)
    if not PlaceDropdown then
        return
    end

    local Options, NewOptionToId, IdToOption = BuildPlaceOptions()

    if SelectedPlaceId and not IdToOption[SelectedPlaceId] then
        SelectedPlaceId = nil
        SelectionLost = true
    end

    PlaceOptionToId = NewOptionToId

    if #Options == 0 then
        Options = { "No owned firecrackers" }
    end

    UpdatingPlaceDropdown = true

    pcall(function()
        PlaceDropdown:Refresh(Options)

        if SelectedPlaceId then
            local Label = IdToOption[SelectedPlaceId]
            if Label then
                PlaceDropdown:Select(Label)
            end
        elseif AllowAutoSelect and not SelectionLost then
            local FirstLabel = Options[1]
            local FirstId = NewOptionToId[FirstLabel]

            if FirstId then
                SelectedPlaceId = FirstId
                SelectionLost = false
                PlaceDropdown:Select(FirstLabel)
            end
        end
    end)

    UpdatingPlaceDropdown = false
end

local function BuildBuyFirecrackerOptions()
    local Options = {}
    local OptionToId = {}

    for _, Item in ipairs(Items) do
        local Id = Item.Id
        local Price = tonumber(Item.Price) or 0

        if Id and Item.InShop and Price > 0 and not IsCandle(Id) then
            local Label = string.format(
                "%s | $%s | Lv.%s",
                Item.DisplayName or Id,
                tostring(Price),
                tostring(Item.RequiredLevel or 1)
            )

            table.insert(Options, Label)
            OptionToId[Label] = Id
        end
    end

    return Options, OptionToId
end

local function BuildBuyPropOptions()
    local Options = {}
    local OptionToId = {}

    for _, Item in ipairs(PropItems) do
        local Id = Item.Id
        local Price = tonumber(Item.Price) or 0

        if Id and Price > 0 and not Item.GroupOnly then
            local Label = string.format(
                "%s | $%s | Lv.%s",
                Item.DisplayName or Id,
                tostring(Price),
                tostring(Item.RequiredLevel or 1)
            )

            table.insert(Options, Label)
            OptionToId[Label] = Id
        end
    end

    return Options, OptionToId
end

local function BuildUpgradeOptions()
    local Options = {}
    local OptionToId = {}

    for _, Item in ipairs(UpgradeItems) do
        local Id = Item.Id
        local Levels = type(Item.Levels) == "table" and Item.Levels or {}

        if Id and #Levels > 0 then
            local Label = string.format("%s | %d levels", Item.Name or Id, #Levels)
            table.insert(Options, Label)
            OptionToId[Label] = Id
        end
    end

    return Options, OptionToId
end

local function RefreshLocationOptions(KeepSelection)
    local Options = {}
    local NewOptionToName = {}
    local NewZoneByName = {}

    for _, Zone in ipairs(Zones:GetChildren()) do
        if Zone:IsA("BasePart") then
            local Name = Zone.Name
            local Label = Name
            local Suffix = 2

            while NewOptionToName[Label] do
                Label = Name .. " " .. tostring(Suffix)
                Suffix += 1
            end

            table.insert(Options, Label)
            NewOptionToName[Label] = Name
            NewZoneByName[Name] = Zone
        end
    end

    table.sort(Options)

    LocationOptionToName = NewOptionToName
    ZoneByName = NewZoneByName

    if #Options == 0 then
        Options = { "No locations found" }
    end

    if not LocationDropdown then
        if not SelectedZoneName or not ZoneByName[SelectedZoneName] then
            SelectedZoneName = LocationOptionToName[Options[1]]
        end
        return
    end

    UpdatingLocationDropdown = true

    pcall(function()
        LocationDropdown:Refresh(Options)

        if KeepSelection and SelectedZoneName and ZoneByName[SelectedZoneName] then
            for Label, Name in pairs(LocationOptionToName) do
                if Name == SelectedZoneName then
                    LocationDropdown:Select(Label)
                    break
                end
            end
        elseif not SelectedZoneName or not ZoneByName[SelectedZoneName] then
            local FirstName = LocationOptionToName[Options[1]]
            SelectedZoneName = FirstName

            if FirstName then
                LocationDropdown:Select(Options[1])
            end
        end
    end)

    UpdatingLocationDropdown = false
end

local function RefreshInventory(Force)
    if Refreshing then
        return
    end

    if not Force and os.clock() - LastRefresh < 1.5 then
        return
    end

    Refreshing = true
    LastRefresh = os.clock()

    task.spawn(function()
        if GetInventory() then
            UpdatePlaceDropdown(not SelectionLost)
        end

        Refreshing = false
    end)
end

PlaceDropdown = PlacementTab:Dropdown({
    Title = "Select Firecracker",
    Desc = "Choose which firecracker Auto Place should equip and use.",
    Values = { "Loading inventory..." },
    Value = "Loading inventory...",
    AllowNone = true,
    SearchBarEnabled = true,
    Callback = function(Option)
        if UpdatingPlaceDropdown then
            return
        end

        SelectedPlaceId = type(Option) == "string" and PlaceOptionToId[Option] or nil
        SelectionLost = SelectedPlaceId == nil
    end
})

PlacementTab:Button({
    Title = "Refresh Inventory",
    Desc = "Reload your owned firecrackers.",
    Callback = function()
        RefreshInventory(true)
    end
})

PlacementTab:Toggle({
    Title = "Auto Place",
    Desc = "Automatically equips your selected firecracker and places it at valid aim locations.",
    Value = false,
    Callback = function(Value)
        AutoPlace = Value
        if Value then
            RefreshInventory()
        end
    end
})

PlacementTab:Toggle({
    Title = "Auto Light",
    Desc = "Automatically activates LIGHT when a firecracker is within reach.",
    Value = false,
    Callback = function(Value)
        AutoLight = Value
    end
})

local BuyFirecrackerOptions, BuyFirecrackerMap = BuildBuyFirecrackerOptions()
BuyFirecrackerOptionToId = BuyFirecrackerMap
SelectedBuyId = BuyFirecrackerOptionToId[BuyFirecrackerOptions[1]]

BuyFirecrackerDropdown = ShopTab:Dropdown({
    Title = "Select Firecracker",
    Desc = "Choose the firecracker to purchase automatically.",
    Values = #BuyFirecrackerOptions > 0 and BuyFirecrackerOptions or { "No shop firecrackers" },
    Value = BuyFirecrackerOptions[1] or "No shop firecrackers",
    AllowNone = true,
    SearchBarEnabled = true,
    Callback = function(Option)
        SelectedBuyId = BuyFirecrackerOptionToId[Option]
    end
})

ShopTab:Toggle({
    Title = "Auto Buy Firecrackers",
    Desc = "Repeatedly buys one unit of the selected firecracker while enabled.",
    Value = false,
    Callback = function(Value)
        AutoBuyFirecrackers = Value
    end
})

local BuyPropOptions, BuyPropMap = BuildBuyPropOptions()
BuyPropOptionToId = BuyPropMap
SelectedPropId = BuyPropOptionToId[BuyPropOptions[1]]

BuyPropDropdown = PropsTab:Dropdown({
    Title = "Select Prop",
    Desc = "Choose the prop to purchase automatically.",
    Values = #BuyPropOptions > 0 and BuyPropOptions or { "No purchasable props" },
    Value = BuyPropOptions[1] or "No purchasable props",
    AllowNone = true,
    SearchBarEnabled = true,
    Callback = function(Option)
        SelectedPropId = BuyPropOptionToId[Option]
    end
})

PropsTab:Toggle({
    Title = "Auto Buy Props",
    Desc = "Repeatedly buys one unit of the selected prop while enabled.",
    Value = false,
    Callback = function(Value)
        AutoBuyProps = Value
    end
})

local UpgradeOptions, UpgradeMap = BuildUpgradeOptions()
UpgradeOptionToId = UpgradeMap
SelectedUpgradeId = UpgradeOptionToId[UpgradeOptions[1]]

UpgradeDropdown = UpgradesTab:Dropdown({
    Title = "Select Upgrade",
    Desc = "Choose a permanent upgrade to buy level by level.",
    Values = #UpgradeOptions > 0 and UpgradeOptions or { "No upgrades available" },
    Value = UpgradeOptions[1] or "No upgrades available",
    AllowNone = true,
    SearchBarEnabled = true,
    Callback = function(Option)
        SelectedUpgradeId = UpgradeOptionToId[Option]
    end
})

UpgradesTab:Toggle({
    Title = "Auto Upgrades",
    Desc = "Buys the next level of the selected permanent upgrade while enabled.",
    Value = false,
    Callback = function(Value)
        AutoUpgrades = Value
    end
})

RefreshLocationOptions(false)

LocationDropdown = TravelTab:Dropdown({
    Title = "Select Location",
    Desc = "Choose a discovered town location.",
    Values = (function()
        local Values = {}
        for Label in pairs(LocationOptionToName) do
            table.insert(Values, Label)
        end
        table.sort(Values)
        return #Values > 0 and Values or { "No locations found" }
    end)(),
    Value = (function()
        for Label, Name in pairs(LocationOptionToName) do
            if Name == SelectedZoneName then
                return Label
            end
        end
        return "No locations found"
    end)(),
    AllowNone = true,
    SearchBarEnabled = true,
    Callback = function(Option)
        if UpdatingLocationDropdown then
            return
        end

        SelectedZoneName = LocationOptionToName[Option]
    end
})

TravelTab:Button({
    Title = "Travel",
    Desc = "Move to the selected town location.",
    Callback = function()
        local Zone = SelectedZoneName and ZoneByName[SelectedZoneName]

        if not Zone or not Zone:IsA("BasePart") then
            return
        end

        local Character = Player.Character
        local Root = Character and Character:FindFirstChild("HumanoidRootPart")
        local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")

        if not Root or not Humanoid or Humanoid.Health <= 0 then
            return
        end

        local Success = InvokeAction(ServerActions.Travel, SelectedZoneName)

        if not Success and Character.Parent then
            local Params = RaycastParams.new()
            Params.FilterType = Enum.RaycastFilterType.Exclude
            Params.FilterDescendantsInstances = { Character, Zones }
            Params.IgnoreWater = false

            local HalfX = math.max(0, Zone.Size.X * 0.22)
            local HalfZ = math.max(0, Zone.Size.Z * 0.22)
            local Offsets = {
                Vector3.zero,
                Vector3.new(HalfX, 0, 0),
                Vector3.new(-HalfX, 0, 0),
                Vector3.new(0, 0, HalfZ),
                Vector3.new(0, 0, -HalfZ)
            }

            local Destination

            for _, Offset in ipairs(Offsets) do
                local Sample = Zone.CFrame:PointToWorldSpace(Offset)
                local Origin = Sample + Vector3.new(0, 180, 0)
                local Result = workspace:Raycast(Origin, Vector3.new(0, -500, 0), Params)

                if Result and Result.Normal.Y > 0.45 then
                    Destination = Result.Position + Vector3.new(0, 3.5, 0)
                    break
                end
            end

            Destination = Destination or Zone.Position + Vector3.new(0, Zone.Size.Y * 0.5 + 5, 0)
            Character:PivotTo(CFrame.new(Destination, Destination + Root.CFrame.LookVector))
            Root.AssemblyLinearVelocity = Vector3.zero
            Root.AssemblyAngularVelocity = Vector3.zero
        end
    end
})

RebirthTab:Toggle({
    Title = "Auto Rebirth",
    Desc = "Automatically requests a rebirth when enabled.",
    Value = false,
    Callback = function(Value)
        AutoRebirth = Value
    end
})

local function GetHeldId()
    local Character = Player.Character
    local Tool = Character and Character:FindFirstChildOfClass("Tool")

    return Tool and Tool:GetAttribute("FirecrackerId") or nil
end

local function FindOwnedTool(Id)
    local Character = Player.Character
    local Backpack = Player:FindFirstChildOfClass("Backpack")

    if Character then
        for _, Tool in ipairs(Character:GetChildren()) do
            if Tool:IsA("Tool") and Tool:GetAttribute("FirecrackerId") == Id then
                return Tool
            end
        end
    end

    if Backpack then
        for _, Tool in ipairs(Backpack:GetChildren()) do
            if Tool:IsA("Tool") and Tool:GetAttribute("FirecrackerId") == Id then
                return Tool
            end
        end
    end

    return nil
end

local function RequestHold(Id)
    local Now = os.clock()

    if HoldPending[Id] or Now - (LastHold[Id] or 0) < 0.9 then
        return
    end

    LastHold[Id] = Now
    HoldPending[Id] = true

    task.spawn(function()
        pcall(function()
            Request:InvokeServer("Hold", Id)
        end)

        local Deadline = os.clock() + 1.25

        while AutoPlace and SelectedPlaceId == Id and os.clock() < Deadline do
            local Tool = FindOwnedTool(Id)
            local Character = Player.Character
            local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")

            if Tool and Humanoid and Humanoid.Health > 0 then
                pcall(function()
                    Humanoid:EquipTool(Tool)
                end)

                if GetHeldId() == Id then
                    break
                end
            end

            task.wait(0.05)
        end

        HoldPending[Id] = nil
    end)
end

local function EquipSelected(Id)
    local Character = Player.Character
    local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")

    if not Humanoid or Humanoid.Health <= 0 then
        return false
    end

    if GetHeldId() == Id then
        return true
    end

    local Tool = FindOwnedTool(Id)

    if Tool then
        local OK = pcall(function()
            Humanoid:EquipTool(Tool)
        end)

        return OK and GetHeldId() == Id
    end

    RequestHold(Id)
    return false
end

local function Use()
    if UseEvent.Parent ~= Player then
        return false
    end

    return pcall(function()
        UseEvent:Fire()
    end)
end

DataUpdated.OnClientEvent:Connect(function(Data)
    if type(Data) ~= "table" then
        return
    end

    if type(Data.Inventory) == "table" then
        Inventory = Data.Inventory
        UpdatePlaceDropdown(not SelectionLost)
    end

end)

Zones.ChildAdded:Connect(function()
    task.defer(function()
        RefreshLocationOptions(true)
    end)
end)

Zones.ChildRemoved:Connect(function()
    task.defer(function()
        RefreshLocationOptions(true)
    end)
end)

local function Start()
    task.spawn(function()
        while true do
            local Character = Player.Character
            local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
            local Now = os.clock()

            if Humanoid and Humanoid.Health > 0 then
                local Hint = Player:GetAttribute("FC_UseHint")

                if Hint == "LIGHT" then
                    if AutoLight and Now - LastLight >= LightDelay then
                        if Use() then
                            LastLight = os.clock()
                        end
                    end
                elseif AutoPlace then
                    local Id = SelectedPlaceId

                    if Id and EquipSelected(Id) then
                        if Player:GetAttribute("FC_UseHint") == "PLACE"
                            and Player:GetAttribute("FC_AimValid") == true
                            and os.clock() - LastPlace >= PlaceDelay then

                            if Use() then
                                LastPlace = os.clock()
                                RefreshInventory()
                            end
                        end
                    elseif not Id and not SelectionLost then
                        RefreshInventory()
                    end
                end
            end

            if AutoBuyFirecrackers and SelectedBuyId
                and Now - LastBuyFirecracker >= BuyFirecrackerDelay then
                LastBuyFirecracker = Now
                QueueAction("BuyFirecracker", ServerActions.BuyFirecracker, SelectedBuyId, 1)
            end

            if AutoBuyProps and SelectedPropId
                and Now - LastBuyProp >= BuyPropDelay then
                LastBuyProp = Now
                QueueAction("BuyProp", ServerActions.BuyProp, SelectedPropId, 1)
            end

            if AutoUpgrades and SelectedUpgradeId
                and Now - LastUpgrade >= UpgradeDelay then
                LastUpgrade = Now
                QueueAction("Upgrade", ServerActions.Upgrade, SelectedUpgradeId)
            end

            if AutoRebirth and Now - LastRebirth >= RebirthDelay then
                LastRebirth = Now
                QueueAction("Rebirth", ServerActions.Rebirth)
            end

            task.wait(0.04)
        end
    end)
end

RefreshInventory(true)
Start()
