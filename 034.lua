local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Player = Players.LocalPlayer
local Client = Player:WaitForChild("PlayerScripts"):WaitForChild("PlantASeedClient")
local Game = ReplicatedStorage:WaitForChild("PlantASeed")

local State = require(Client:WaitForChild("State"))
local PullView = require(Client:WaitForChild("PullView"))
local Choice = require(Client.UI.Panels.Choice)

local Formula = require(Game:WaitForChild("Formula"))
local Config = require(Game:WaitForChild("Config"))
local Layout = require(Game:WaitForChild("Layout"))
local EggKinds = require(Game:WaitForChild("EggKinds"))

local WindUI = loadstring(game:HttpGet(
    "https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"
))()

local Window = WindUI:CreateWindow({
    Title = "Pull a Seed",
    Icon = "sprout",
    Author = "by Ovei",
    Folder = "PullASeed",
    Size = UDim2.fromOffset(540, 410),
    Theme = "Dark",
    Transparent = true,
    Resizable = true,
    SideBarWidth = 150,
    HideSearchBar = true
})

local HarvestTab = Window:Tab({
    Title = "Harvest",
    Icon = "sprout"
})

local PlantTab = Window:Tab({
    Title = "Planting",
    Icon = "flower-2"
})

local ShopTab = Window:Tab({
    Title = "Shop",
    Icon = "shopping-bag"
})

local InventoryTab = Window:Tab({
    Title = "Inventory",
    Icon = "package"
})

local DailyTab = Window:Tab({
    Title = "Daily",
    Icon = "calendar-days"
})

local UpgradeTab = Window:Tab({
    Title = "Upgrades",
    Icon = "wrench"
})

local Features = {
    AutoHarvest = false,
    AutoKeepPlant = false,
    AutoPlantSeeds = false,
    AutoEquipBestPlants = false,
    AutoBuySeed = false,
    AutoBuyEggs = false,
    AutoSellInventory = false,
    AutoClaimDaily = false,
    AutoUpgradeSeed = false,
    AutoUpgradeBucket = false
}

local SelectedRarities = {}
local ActiveRarities = {}
local ActiveKeepEnabled = false

local SeedValues = {}
local EggValues = {}

local SeedByName = {}
local EggByName = {}

local SelectedSeedName
local SelectedEggName
local SelectedPlantSeedName

local AutoHarvestToggle
local OriginalOnDone

local AutoHarvesting = false
local AutoPulling = false
local ManualChoicePending = false
local HarvestBusy = false
local PlantBusy = false
local ActionBusy = false

local AutoEquipNotified = false
local LastEquipIssue
local LastPlantIssue
local LastSellIssue

local Completed = 0
local LastDailyAttempt = 0

local function Notify(title, content)
    pcall(function()
        WindUI:Notify({
            Title = title,
            Content = content,
            Duration = 3
        })
    end)
end

local function CurrentShopTime()
    return workspace:GetServerTimeNow()
        + (workspace:GetAttribute("PAS_Shift") or 0)
end

local function RequestAction(action, showFailure, ...)
    while ActionBusy do
        task.wait(0.05)
    end

    ActionBusy = true

    local arguments = table.pack(...)
    local request = showFailure and State.Act or State.Quiet
    local success, result = pcall(function()
        return request(
            action,
            table.unpack(arguments, 1, arguments.n)
        )
    end)

    ActionBusy = false

    if not success then
        return false, {
            ok = false,
            msg = tostring(result)
        }
    end

    if type(result) ~= "table" then
        return false, {
            ok = false,
            msg = "Invalid server response"
        }
    end

    return result.ok == true, result
end

local function CallAction(action, ...)
    return RequestAction(action, false, ...)
end

local function ApplyBestPlants()
    return RequestAction("EquipBest", true, "apply")
end

local function AddOption(values, lookup, label, key, item, price)
    local name = tostring(label or key)

    if lookup[name] then
        name = name .. " (" .. tostring(key) .. ")"
    end

    table.insert(values, name)

    lookup[name] = {
        Key = key,
        Item = item,
        Price = price
    }
end

local function GetSeedTools()
    local tools = {}

    local function Collect(container)
        if not container then
            return
        end

        for _, tool in ipairs(container:GetChildren()) do
            if tool:IsA("Tool") and tool:GetAttribute("SeedRef") then
                table.insert(tools, tool)
            end
        end
    end

    Collect(Player.Character)
    Collect(Player:FindFirstChildOfClass("Backpack"))

    table.sort(tools, function(a, b)
        return a.Name < b.Name
    end)

    return tools
end

local function IsSelectedSeedTool(tool)
    local selection = SeedByName[SelectedPlantSeedName]

    if not selection or not tool or not tool:IsA("Tool") then
        return false
    end

    local seedRef = tool:GetAttribute("SeedRef")
    local seedName = selection.Item.Name
    local seedKey = selection.Key

    return tool.Name == seedName
        or tostring(seedRef) == tostring(seedKey)
        or tostring(seedRef) == tostring(seedName)
end

local function GetSelectedSeedTool()
    for _, tool in ipairs(GetSeedTools()) do
        if IsSelectedSeedTool(tool) then
            return tool
        end
    end
end

local function WaitForSelectedSeedTool(timeout)
    local deadline = os.clock() + (timeout or 3)

    repeat
        local tool = GetSelectedSeedTool()

        if tool then
            return tool
        end

        task.wait(0.1)
    until os.clock() >= deadline

    return GetSelectedSeedTool()
end

for index, seed in ipairs(Config.Seeds) do
    local price = Config.SeedPrices[index]

    if seed.Key and price then
        AddOption(
            SeedValues,
            SeedByName,
            seed.Name,
            seed.Key,
            seed,
            price
        )
    end
end

for _, egg in ipairs(EggKinds.List) do
    if egg.Hatch and egg.Price and egg.Id then
        AddOption(
            EggValues,
            EggByName,
            egg.Name,
            egg.Id,
            egg,
            egg.Price
        )
    end
end

if #SeedValues == 0 then
    table.insert(SeedValues, "Unavailable")
end

if #EggValues == 0 then
    table.insert(EggValues, "Unavailable")
end

SelectedSeedName = SeedValues[1]
SelectedEggName = EggValues[1]
SelectedPlantSeedName = SeedByName[SeedValues[1]] and SeedValues[1] or nil

for _, rarity in ipairs(Config.Rarities) do
    if rarity and rarity.Name then
        SelectedRarities[rarity.Name] = false
    end
end

local function StopAutoHarvest()
    Features.AutoHarvest = false

    if AutoHarvestToggle then
        pcall(function()
            AutoHarvestToggle:Set(false)
        end)
    end
end

local function GetOwnedPlot()
    local data = State.Data

    if not data or not data.plot then
        return
    end

    local map = workspace:FindFirstChild("Map")
    local plots = map and map:FindFirstChild("Plots")

    return plots and plots:FindFirstChild(
        "Plot" .. tostring(data.plot)
    )
end

local function IsSelectedRarity(record)
    if type(record) ~= "table" then
        return false
    end

    local rarityIndex = tonumber(record.rarity)
    local rarity = rarityIndex and Config.Rarities[rarityIndex]

    return rarity ~= nil
        and ActiveRarities[rarity.Name] == true
end

local function GetChoice(record)
    if ActiveKeepEnabled and IsSelectedRarity(record) then
        return "keep"
    end

    return "sell"
end

local function ExecuteChoice(record, mode)
    if type(record) ~= "table" or record.uid == nil then
        return false, "Missing plant UID"
    end

    local offered, offerResult = CallAction(
        "Offer",
        record.uid
    )

    if not offered or not offerResult.offer then
        return false, "Plant offer was rejected"
    end

    local chosen = CallAction(
        "Choose",
        record.uid,
        mode
    )

    if not chosen then
        return false, "Keep/Sell request was rejected"
    end

    return true
end

local function GuiVisible(object)
    if not object or not object.Parent then
        return false
    end

    local current = object

    while current do
        if current:IsA("GuiObject") and not current.Visible then
            return false
        end

        if current:IsA("ScreenGui") and not current.Enabled then
            return false
        end

        current = current.Parent
    end

    return true
end

local function IsChoiceOpen()
    return GuiVisible(Choice.KeepButton)
        or GuiVisible(Choice.SellButton)
end

local function WaitForManualChoice()
    task.spawn(function()
        local deadline = os.clock() + 10

        while not IsChoiceOpen() and os.clock() < deadline do
            task.wait(0.1)
        end

        if not IsChoiceOpen() then
            ManualChoicePending = false
            return
        end

        while IsChoiceOpen() do
            task.wait(0.15)
        end

        ManualChoicePending = false
    end)
end

local function OpenManualChoice(record)
    ManualChoicePending = true

    local success, err = pcall(
        OriginalOnDone,
        record
    )

    if not success then
        ManualChoicePending = false
        warn("[Pull a Seed] " .. tostring(err))
        return false
    end

    WaitForManualChoice()

    return true
end

repeat
    task.wait(0.1)
until type(PullView.OnDone) == "function"
    and typeof(Choice.KeepButton) == "Instance"
    and typeof(Choice.SellButton) == "Instance"

OriginalOnDone = PullView.OnDone

PullView.OnDone = function(record)
    if not AutoHarvesting then
        local success, err = pcall(
            OriginalOnDone,
            record
        )

        if not success then
            warn("[Pull a Seed] " .. tostring(err))
        end

        return
    end

    local success, err = ExecuteChoice(
        record,
        GetChoice(record)
    )

    if not success then
        StopAutoHarvest()
        warn("[Pull a Seed] " .. tostring(err))
        OpenManualChoice(record)
    end

    Completed += 1
end

local function FindReadyHole()
    local data = State.Data

    if not data
        or not data.plot
        or type(data.holes) ~= "table" then
        return
    end

    local plot = GetOwnedPlot()
    local holes = plot and plot:FindFirstChild("Holes")

    if not holes then
        return
    end

    local now = State.Now()

    for index = 1, Config.HoleCount or 12 do
        local plant = data.holes[index]

        if type(plant) == "table"
            and plant.tier ~= nil
            and plant.t0 ~= nil then

            local success, ready = pcall(function()
                local elapsed = Formula.Elapsed(
                    plant,
                    now,
                    data.growMult or 1
                )

                return Formula.IsReady(plant.tier, elapsed)
            end)

            if success and ready then
                local model = holes:FindFirstChild("Hole" .. index)
                local soil = model and model:FindFirstChild("Soil")
                local top = soil and soil:FindFirstChild("Top")

                if top then
                    return index, model
                end
            end
        end
    end
end

local function FindEmptyHole()
    local data = State.Data

    if not data
        or not data.plot
        or type(data.holes) ~= "table" then
        return
    end

    local unlocked = math.max(
        1,
        math.floor(tonumber(data.holesUnlocked) or 1)
    )

    local maximum = tonumber(Config.HoleCount) or unlocked
    local limit = math.min(unlocked, maximum)

    local plot = GetOwnedPlot()
    local holes = plot and plot:FindFirstChild("Holes")

    if not holes then
        return
    end

    for index = 1, limit do
        if not data.holes[index] then
            local model = holes:FindFirstChild("Hole" .. index)
            local soil = model and model:FindFirstChild("Soil")
            local prompt = soil and soil:FindFirstChild("HolePrompt", true)

            if model
                and soil
                and prompt
                and prompt:IsA("ProximityPrompt") then

                return index, model, prompt
            end
        end
    end
end

local function TeleportToHole(index, model)
    local data = State.Data
    local character = Player.Character

    if not data or not character then
        return false
    end

    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local root = character:FindFirstChild("HumanoidRootPart")

    local soil = model:FindFirstChild("Soil")
    local top = soil and soil:FindFirstChild("Top")
    local holeInfo = Layout.Holes[index]

    if not humanoid or not root or not top or not holeInfo then
        return false
    end

    local success, plotCF = pcall(function()
        return Layout.PlotCFrame(data.plot)
    end)

    if not success or not plotCF then
        return false
    end

    local inward = holeInfo.X < 0
        and plotCF.RightVector
        or -plotCF.RightVector

    local topPosition = top.WorldPosition
    local destination = topPosition + inward * 3.2

    local map = workspace:FindFirstChild("Map")
    local pulls = map and map:FindFirstChild("Pulls")

    local exclusions = {
        character,
        model
    }

    if pulls then
        table.insert(exclusions, pulls)
    end

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = exclusions
    params.IgnoreWater = true

    local result = workspace:Raycast(
        destination + Vector3.new(0, 20, 0),
        Vector3.new(0, -60, 0),
        params
    )

    local groundY = result and result.Position.Y or destination.Y

    local position = Vector3.new(
        destination.X,
        groundY + humanoid.HipHeight + root.Size.Y / 2,
        destination.Z
    )

    character:PivotTo(
        CFrame.lookAt(
            position,
            Vector3.new(topPosition.X, position.Y, topPosition.Z)
        )
    )

    task.wait(0.25)

    return character.Parent ~= nil
end

local function TriggerPlantPrompt(prompt)
    if not prompt or not prompt.Parent or not prompt.Enabled then
        return false, "Planting prompt is unavailable."
    end

    if type(fireproximityprompt) == "function" then
        local success = pcall(fireproximityprompt, prompt)

        if success then
            return true
        end
    end

    local success, err = pcall(function()
        prompt:InputHoldBegin()
        task.wait(math.max(0.1, prompt.HoldDuration))
        prompt:InputHoldEnd()
    end)

    if not success then
        pcall(function()
            prompt:InputHoldEnd()
        end)

        return false, tostring(err)
    end

    return true
end

local function PlantSelectedSeed(index, model, prompt)
    if not SelectedPlantSeedName then
        return false, "Select a seed first."
    end

    local seedTool = WaitForSelectedSeedTool(3)

    if not seedTool then
        return false, "You do not have the selected seed in your inventory."
    end

    local character = Player.Character
    local humanoid = character
        and character:FindFirstChildOfClass("Humanoid")

    if not character or not humanoid then
        return false, "Character is not ready."
    end

    if seedTool.Parent ~= character then
        humanoid:EquipTool(seedTool)
        task.wait(0.2)
    end

    if seedTool.Parent ~= character then
        return false, "Could not equip the selected seed."
    end

    if not TeleportToHole(index, model) then
        return false, "Could not reach Hole " .. tostring(index) .. "."
    end

    task.wait(0.15)

    local triggered, triggerError = TriggerPlantPrompt(prompt)

    if not triggered then
        return false, triggerError
    end

    local deadline = os.clock() + 8

    while os.clock() < deadline do
        local data = State.Data

        if data
            and type(data.holes) == "table"
            and data.holes[index] then

            return true, index
        end

        task.wait(0.1)
    end

    return false, "Planting was not confirmed by the server."
end

local function PlantAllAvailable()
    local plantedCount = 0

    while Features.AutoPlantSeeds
        and not AutoHarvesting
        and not ManualChoicePending
        and not PullView.Active do

        local index, model, prompt = FindEmptyHole()

        if not index then
            return plantedCount
        end

        if not WaitForSelectedSeedTool(3) then
            return plantedCount, "You do not have the selected seed in your inventory."
        end

        local success, result = PlantSelectedSeed(
            index,
            model,
            prompt
        )

        if not success then
            return plantedCount, result
        end

        plantedCount += 1
        task.wait(0.35)
    end

    return plantedCount
end

local function SellInventoryAtStation()
    local stall = Layout.Stalls and Layout.Stalls.Sell
    local character = Player.Character

    if not stall or not stall.Teleport or not character then
        return false, {
            ok = false,
            msg = "Sell station or character is unavailable."
        }
    end

    local originalPivot = character:GetPivot()
    local destination = stall.Teleport
    local facing = stall.Face or Vector3.new(1, 0, 0)

    local moved, moveError = pcall(function()
        character:PivotTo(
            CFrame.lookAt(
                destination,
                destination + facing
            )
        )

        task.wait(0.4)
    end)

    if not moved then
        return false, {
            ok = false,
            msg = tostring(moveError)
        }
    end

    local callSuccess, success, result = pcall(function()
        local sold, response = CallAction("Sell", "all")
        return sold, response
    end)

    if Player.Character == character and character.Parent then
        pcall(function()
            character:PivotTo(originalPivot)
        end)
    end

    if not callSuccess then
        return false, {
            ok = false,
            msg = tostring(success)
        }
    end

    return success, result
end

local function ApplyHarvest(index, model)
    local before = Completed

    ActiveKeepEnabled = Features.AutoKeepPlant
    ActiveRarities = table.clone(SelectedRarities)

    if not TeleportToHole(index, model) then
        return false
    end

    AutoHarvesting = true
    AutoPulling = true

    local finished = false
    local callSuccess = false
    local callError

    task.spawn(function()
        callSuccess, callError = pcall(
            PullView.Start,
            index,
            model
        )

        finished = true
    end)

    local deadline = os.clock() + 180

    while not finished and os.clock() < deadline do
        task.wait(0.1)
    end

    AutoPulling = false
    AutoHarvesting = false

    if not finished then
        warn("[Pull a Seed] Harvest timed out")
        return false
    end

    if not callSuccess then
        warn("[Pull a Seed] " .. tostring(callError))
        return false
    end

    return Completed > before
end

local function IsSeedAvailable(seed)
    local success, available = pcall(
        Config.OnSale,
        seed,
        CurrentShopTime()
    )

    return success and available == true
end

local function IsEggAvailable(egg)
    local success, available = pcall(
        EggKinds.OnSale,
        egg.Id,
        CurrentShopTime()
    )

    return success and available == true
end

task.spawn(function()
    while true do
        if AutoPulling and PullView.Active then
            local tap = PullView.Tap

            if type(tap) == "function" then
                pcall(tap)
            end
        end

        RunService.Heartbeat:Wait()
    end
end)

task.spawn(function()
    while true do
        if Features.AutoHarvest
            and not HarvestBusy
            and not PlantBusy
            and not AutoHarvesting
            and not ManualChoicePending
            and not PullView.Active then

            local index, model = FindReadyHole()

            if index and model then
                HarvestBusy = true

                local success, result = pcall(
                    ApplyHarvest,
                    index,
                    model
                )

                if not success then
                    warn("[Pull a Seed] " .. tostring(result))
                    StopAutoHarvest()
                elseif result == false then
                    StopAutoHarvest()
                end

                HarvestBusy = false
                task.wait(0.8)
            else
                task.wait(0.35)
            end
        else
            task.wait(0.15)
        end
    end
end)

task.spawn(function()
    while true do
        if Features.AutoPlantSeeds
            and not PlantBusy
            and not HarvestBusy
            and not AutoHarvesting
            and not ManualChoicePending
            and not PullView.Active then

            PlantBusy = true

            local callSuccess, plantedCount, issue = pcall(
                PlantAllAvailable
            )

            if callSuccess then
                if plantedCount and plantedCount > 0 then
                    Notify(
                        "Seeds Planted",
                        tostring(plantedCount)
                            .. " seed(s) planted in available holes."
                    )

                    LastPlantIssue = nil
                end

                if issue then
                    if issue ~= LastPlantIssue then
                        Notify("Auto Plant", issue)
                        LastPlantIssue = issue
                    end
                else
                    LastPlantIssue = nil
                end
            else
                local message = tostring(plantedCount)

                if message ~= LastPlantIssue then
                    Notify("Auto Plant", message)
                    LastPlantIssue = message
                end

                warn("[Pull a Seed] " .. message)
            end

            PlantBusy = false
            task.wait(issue and 2 or 1.5)
        else
            task.wait(0.2)
        end
    end
end)

task.spawn(function()
    while true do
        if Features.AutoEquipBestPlants
            and not PlantBusy
            and not HarvestBusy
            and not AutoHarvesting
            and not ManualChoicePending
            and not PullView.Active then

            local success, result = ApplyBestPlants()

            if success then
                LastEquipIssue = nil

                if not AutoEquipNotified then
                    Notify(
                        "Best Plants Equipped",
                        "The best plant arrangement has been applied."
                    )

                    AutoEquipNotified = true
                end

                task.wait(25)
            else
                local issue = tostring(
                    result.msg or "Could not equip the best plants."
                )

                if issue ~= LastEquipIssue then
                    Notify("Auto Equip Best Plants", issue)
                    LastEquipIssue = issue
                end

                task.wait(5)
            end
        else
            if not Features.AutoEquipBestPlants then
                AutoEquipNotified = false
                LastEquipIssue = nil
            end

            task.wait(0.5)
        end
    end
end)

task.spawn(function()
    while true do
        if Features.AutoBuySeed
            and not AutoHarvesting
            and not PlantBusy
            and not HarvestBusy
            and not ManualChoicePending
            and not PullView.Active then

            local selection = SeedByName[SelectedSeedName]
            local data = State.Data

            if selection
                and data
                and (data.coins or 0) >= selection.Price
                and IsSeedAvailable(selection.Item) then

                local success, result = CallAction(
                    "BuySeed",
                    selection.Key,
                    1
                )

                if success then
                    Notify(
                        "Seed Purchased",
                        "+" .. tostring(result.qty or 1)
                            .. " " .. selection.Item.Name
                    )

                    task.wait(2.5)
                else
                    task.wait(5)
                end
            else
                task.wait(2)
            end
        else
            task.wait(0.3)
        end
    end
end)

task.spawn(function()
    while true do
        if Features.AutoBuyEggs
            and not AutoHarvesting
            and not PlantBusy
            and not HarvestBusy
            and not ManualChoicePending
            and not PullView.Active then

            local selection = EggByName[SelectedEggName]
            local data = State.Data

            local eggsAllowed = false

            if type(State.EggsOK) == "function" then
                local success, allowed = pcall(State.EggsOK)
                eggsAllowed = success and allowed == true
            end

            if selection
                and data
                and eggsAllowed
                and (data.coins or 0) >= selection.Price
                and IsEggAvailable(selection.Item) then

                local success = CallAction(
                    "BuyEgg",
                    selection.Key
                )

                if success then
                    Notify(
                        "Egg Purchased",
                        "+1 " .. selection.Item.Name
                    )

                    task.wait(2.5)
                else
                    task.wait(5)
                end
            else
                task.wait(2)
            end
        else
            task.wait(0.3)
        end
    end
end)

task.spawn(function()
    while true do
        if Features.AutoSellInventory
            and not AutoHarvesting
            and not PlantBusy
            and not HarvestBusy
            and not ManualChoicePending
            and not PullView.Active then

            local success, result = SellInventoryAtStation()

            if success and (result.count or 0) > 0 then
                Notify(
                    "Inventory Sold",
                    tostring(result.count)
                        .. " plants sold for $"
                        .. tostring(result.total or 0)
                )

                LastSellIssue = nil
                task.wait(8)
            elseif not success
                and result.msg
                and result.msg ~= "Nothing to sell" then

                local issue = tostring(result.msg)

                if issue ~= LastSellIssue then
                    Notify("Auto Sell Inventory", issue)
                    LastSellIssue = issue
                end

                task.wait(6)
            else
                LastSellIssue = nil
                task.wait(5)
            end
        else
            task.wait(0.3)
        end
    end
end)

task.spawn(function()
    while true do
        if Features.AutoClaimDaily
            and not AutoHarvesting
            and not PlantBusy
            and not HarvestBusy
            and not ManualChoicePending
            and not PullView.Active
            and os.clock() - LastDailyAttempt >= 10 then

            local data = State.Data
            local daily = data and data.daily or {}
            local gap = Config.Daily and Config.Daily.Gap or 86400

            if data and State.Now() >= (daily.last or 0) + gap then
                LastDailyAttempt = os.clock()

                local success, result = CallAction("ClaimDaily")

                if success then
                    Notify(
                        "Daily Reward",
                        "Day " .. tostring(result.day)
                            .. ": " .. tostring(result.text)
                    )
                end
            end
        end

        task.wait(3)
    end
end)

task.spawn(function()
    while true do
        if Features.AutoUpgradeSeed
            and not AutoHarvesting
            and not PlantBusy
            and not HarvestBusy
            and not ManualChoicePending
            and not PullView.Active then

            local plot = GetOwnedPlot()
            local pens = plot and plot:FindFirstChild("Pens")
            local seeds = pens and pens:FindFirstChild("Seeds")
            local sign = seeds and seeds:FindFirstChild("Sign")

            local price = sign and sign:GetAttribute("SpotPrice")
            local data = State.Data

            if type(price) == "number"
                and data
                and (data.coins or 0) >= price then

                local success, result = CallAction(
                    "GrowPen",
                    "Seeds"
                )

                if success and result.spots then
                    Notify(
                        "Seed Area Expanded",
                        tostring(result.spots) .. " spots available."
                    )

                    task.wait(4)
                else
                    task.wait(6)
                end
            else
                task.wait(3)
            end
        else
            task.wait(0.3)
        end
    end
end)

task.spawn(function()
    while true do
        if Features.AutoUpgradeBucket
            and not AutoHarvesting
            and not PlantBusy
            and not HarvestBusy
            and not ManualChoicePending
            and not PullView.Active then

            local plot = GetOwnedPlot()
            local pens = plot and plot:FindFirstChild("Pens")
            local seeds = pens and pens:FindFirstChild("Seeds")
            local sign = seeds and seeds:FindFirstChild("BucketSign")

            local nextPlants = sign and sign:GetAttribute("NextPlants")
            local price = sign and sign:GetAttribute("Price")
            local data = State.Data

            if nextPlants ~= nil
                and type(price) == "number"
                and data
                and (data.coins or 0) >= price then

                local success, result = CallAction("UpgradeBucket")

                if success and result.plants then
                    Notify(
                        "Bucket Upgraded",
                        "Now waters " .. tostring(result.plants) .. " plants."
                    )

                    task.wait(4)
                else
                    task.wait(6)
                end
            else
                task.wait(3)
            end
        else
            task.wait(0.3)
        end
    end
end)

AutoHarvestToggle = HarvestTab:Toggle({
    Title = "Auto Harvest",
    Desc = "Harvests ready plants automatically.",
    Value = false,
    Callback = function(value)
        Features.AutoHarvest = value
    end
})

HarvestTab:Dropdown({
    Title = "Select Rarities",
    Desc = "Selected rarities are kept; the rest are sold.",
    Values = (function()
        local values = {}

        for _, rarity in ipairs(Config.Rarities) do
            if rarity and rarity.Name then
                table.insert(values, rarity.Name)
            end
        end

        return values
    end)(),
    Value = {},
    Multi = true,
    AllowNone = true,
    SearchBarEnabled = false,
    Callback = function(options)
        table.clear(SelectedRarities)

        if type(options) == "table" then
            for _, option in ipairs(options) do
                local name = type(option) == "table"
                    and (option.Title or option.Name)
                    or option

                if type(name) == "string" then
                    SelectedRarities[name] = true
                end
            end
        end
    end
})

HarvestTab:Toggle({
    Title = "Auto Keep Plant",
    Desc = "Keeps selected rarities and sells the rest.",
    Value = false,
    Callback = function(value)
        Features.AutoKeepPlant = value
    end
})

PlantTab:Dropdown({
    Title = "Select Seed to Plant",
    Desc = "Choose which seed type to plant.",
    Values = SeedValues,
    Value = SelectedPlantSeedName or SeedValues[1],
    SearchBarEnabled = true,
    Callback = function(value)
        if type(value) == "string" and SeedByName[value] then
            SelectedPlantSeedName = value
            LastPlantIssue = nil
        end
    end
})

PlantTab:Toggle({
    Title = "Auto Plant Seeds",
    Desc = "Plants your selected seed in every empty unlocked hole.",
    Value = false,
    Callback = function(value)
        Features.AutoPlantSeeds = value
        LastPlantIssue = nil
    end
})

PlantTab:Toggle({
    Title = "Auto Equip Best Plants",
    Desc = "Applies the best plant arrangement automatically.",
    Value = false,
    Callback = function(value)
        Features.AutoEquipBestPlants = value
        AutoEquipNotified = false
        LastEquipIssue = nil
    end
})

ShopTab:Dropdown({
    Title = "Seed Selection",
    Desc = "Choose which seed to buy.",
    Values = SeedValues,
    Value = SelectedSeedName,
    SearchBarEnabled = true,
    Callback = function(value)
        if type(value) == "string" then
            SelectedSeedName = value
        end
    end
})

ShopTab:Toggle({
    Title = "Auto Buy Seed",
    Desc = "Buys the selected seed with coins.",
    Value = false,
    Callback = function(value)
        Features.AutoBuySeed = value
    end
})

ShopTab:Dropdown({
    Title = "Egg Selection",
    Desc = "Choose which egg to buy.",
    Values = EggValues,
    Value = SelectedEggName,
    SearchBarEnabled = true,
    Callback = function(value)
        if type(value) == "string" then
            SelectedEggName = value
        end
    end
})

ShopTab:Toggle({
    Title = "Auto Buy Eggs",
    Desc = "Buys the selected egg with coins.",
    Value = false,
    Callback = function(value)
        Features.AutoBuyEggs = value
    end
})

InventoryTab:Toggle({
    Title = "Auto Sell Inventory",
    Desc = "Visits Barlow and sells your inventory.",
    Value = false,
    Callback = function(value)
        Features.AutoSellInventory = value
        LastSellIssue = nil
    end
})

DailyTab:Toggle({
    Title = "Auto Claim Daily",
    Desc = "Claims your daily reward when ready.",
    Value = false,
    Callback = function(value)
        Features.AutoClaimDaily = value
    end
})

UpgradeTab:Toggle({
    Title = "Auto Upgrade Seed",
    Desc = "Expands your seed area when affordable.",
    Value = false,
    Callback = function(value)
        Features.AutoUpgradeSeed = value
    end
})

UpgradeTab:Toggle({
    Title = "Auto Upgrade Bucket",
    Desc = "Improves watering capacity when available.",
    Value = false,
    Callback = function(value)
        Features.AutoUpgradeBucket = value
    end
})
