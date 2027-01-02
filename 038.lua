local Graphite = loadstring(game:HttpGet("https://raw.githubusercontent.com/Zyqvexon/xrjrxjzkea/refs/heads/main/Zv7x-n0r4-k2mz"))()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RollRemote = Remotes:WaitForChild("RollerRollEvent")
local PurchaseRemote = Remotes:WaitForChild("RollerPurchaseEvent")
local BaseAction = Remotes:WaitForChild("BaseAction")
local QuestRemote = Remotes:WaitForChild("Quests")
local RewardsRemote = Remotes:WaitForChild("Rewards")
local QuestConfig = require(ReplicatedStorage:WaitForChild("QuestConfig"))

local CardMetadata = require(ReplicatedStorage:WaitForChild("CardMetadata"))
local EconomyConfig = require(ReplicatedStorage:WaitForChild("EconomyConfig"))
local MoneyMath = require(ReplicatedStorage:WaitForChild("MoneyMath"))
local NumberFormatter = require(ReplicatedStorage:WaitForChild("NumberFormatter"))

local Rarities = CardMetadata.Rarities or {}
local MaxFloors = tonumber(EconomyConfig.MaxFloorNumber) or 15
local SlotsPerFloor = tonumber(EconomyConfig.CardSlotsPerFloor) or 7

Graphite:SetTheme("Dark")
Graphite:SetAnimationSpeed(1)

local Window = Graphite:CreateWindow({
    Title = "[⚔️DUNGEONS] Roll Anime Cards!",
    Subtitle = "by Ovei",
    Icon = "grid",
    Width = 740,
    Height = 520,
    SidebarWidth = 170,
    ToggleKey = Enum.KeyCode.RightControl,
    Theme = "Dark",
    AnimationSpeed = 1,
    Resizable = true,
    OpenButton = true,
    ConfirmClose = false
})

local function installGraphiteCompatibility(window)
    local supportedIcons = {
        ["refresh-cw"] = "refresh",
        ["shopping-cart"] = "check",
        ["trending-up"] = "settings",
        ["gift"] = "bell",
        ["chart-no-axes-column"] = "grid"
    }

    function window:Tab(config)
        config = config or {}
        local title = config.Title or config.Name or "Tab"
        local tab = self:CreateTab({
            Name = title,
            Icon = supportedIcons[config.Icon] or config.Icon or "grid"
        })

        local activeSection

        local function getSection()
            if not activeSection then
                activeSection = tab:CreateSection({Name = title})
            end
            return activeSection
        end

        function tab:Section(sectionConfig)
            local sectionName
            if type(sectionConfig) == "table" then
                sectionName = sectionConfig.Title or sectionConfig.Name or "Section"
            else
                sectionName = sectionConfig or "Section"
            end

            activeSection = self:CreateSection({Name = tostring(sectionName)})
            return activeSection
        end

        function tab:Paragraph(controlConfig)
            controlConfig = controlConfig or {}
            local item = getSection():CreateParagraph({
                Title = controlConfig.Title or "Information",
                Description = controlConfig.Desc or controlConfig.Description or controlConfig.Content or ""
            })

            function item:SetDesc(description)
                self:Set(description)
            end

            return item
        end

        function tab:Button(controlConfig)
            controlConfig = controlConfig or {}
            return getSection():CreateButton({
                Name = controlConfig.Title or controlConfig.Name or "Action",
                Description = controlConfig.Desc or controlConfig.Description,
                Callback = controlConfig.Callback
            })
        end

        function tab:Toggle(controlConfig)
            controlConfig = controlConfig or {}
            return getSection():CreateToggle({
                Name = controlConfig.Title or controlConfig.Name or "Toggle",
                Description = controlConfig.Desc or controlConfig.Description,
                Default = controlConfig.Value == true,
                Callback = controlConfig.Callback
            })
        end

        function tab:Slider(controlConfig)
            controlConfig = controlConfig or {}
            local valueConfig = type(controlConfig.Value) == "table" and controlConfig.Value or {}
            local minimum = tonumber(valueConfig.Min) or 0
            local maximum = tonumber(valueConfig.Max) or 100
            local default = valueConfig.Default
            if default == nil then
                default = minimum
            end

            return getSection():CreateSlider({
                Name = controlConfig.Title or controlConfig.Name or "Slider",
                Description = controlConfig.Desc or controlConfig.Description,
                Min = minimum,
                Max = maximum,
                Default = tonumber(default) or minimum,
                Increment = tonumber(controlConfig.Step) or 1,
                Callback = controlConfig.Callback
            })
        end

        function tab:Dropdown(controlConfig)
            controlConfig = controlConfig or {}
            local multi = controlConfig.Multi == true
            local default = controlConfig.Value

            if multi and type(default) ~= "table" then
                default = default == nil and {} or {default}
            end

            local item = getSection():CreateDropdown({
                Name = controlConfig.Title or controlConfig.Name or "Dropdown",
                Description = controlConfig.Desc or controlConfig.Description,
                Options = controlConfig.Values or {},
                Default = default,
                MultiSelect = multi,
                Searchable = controlConfig.SearchBarEnabled == true,
                Callback = controlConfig.Callback
            })

            function item:Refresh(options)
                self:SetOptions(options or {})
            end

            function item:Select(value)
                self:Set(value, true)
            end

            return item
        end

        return tab
    end
end

installGraphiteCompatibility(Window)

local RollTab = Window:Tab({Title = "Roller", Icon = "refresh-cw"})
local BuyTab = Window:Tab({Title = "Auto Buy", Icon = "shopping-cart"})
local UpgradeTab = Window:Tab({Title = "Upgrades", Icon = "trending-up"})
local RewardsTab = Window:Tab({Title = "Rewards", Icon = "gift"})
local StatsTab = Window:Tab({Title = "Statistics", Icon = "chart-no-axes-column"})

local State = {
    AutoRoll = false,
    AutoBuy = false,
    CollectSell = false,
    AutoUpgradeCards = false,
    UnlockCardSlot = false,
    AutoUnlockFloor = false,
    AutoLuck = false,
    AutoPedestals = false,
    AutoScanSpeed = false,
    AutoScanYield = false,
    SelectedFloor = 1,
    AutoClaimQuest = false,
    AutoClaimDaily = false,
    SelectedRarities = {},
    SelectedCardNames = {},
    MaxRolls = 0,
    ExtraDelay = 0.25,
    UpgradeAmount = 1,
    Rolls = 0,
    TotalRolls = 0,
    CardsRolled = 0,
    Purchases = 0,
    PurchaseFailures = 0,
    UnaffordableSkipped = 0,
    UnpricedSkipped = 0,
    RollFailures = 0,
    TeleportFailures = 0,
    CollectionFailures = 0,
    CollectedCards = 0,
    SoldCards = 0,
    CardUpgradeLevels = 0,
    CardSlotsUnlocked = 0,
    FloorsUnlocked = 0,
    UpgradeFailures = 0,
    BoardUpgradeCounts = {Luck = 0, Pedestals = 0, ScanSpeed = 0, ScanYield = 0},
    QuestClaims = 0,
    QuestFailures = 0,
    DailyClaims = 0,
    DailyFailures = 0,
    RarityRollCounts = {},
    RarityPurchaseCounts = {},
    PendingBuyTargets = {},
    SessionStartedAt = os.clock(),
    AutoRollRetryCount = 0,
    WorkerRunning = false,
    CollectionWorkerRunning = false,
    UpgradeWorkerRunning = false,
    RewardsWorkerRunning = false,
    SyncingRollToggle = false
}

local BoardLevelsParagraph
local FloorDropdown
local StatsParagraphs = {}
local AutoRollToggle
local getBoardLevelsText
local buildStatisticsText
local getMoneyCents
local getMaxFloorUnlocked

local RollSerial = 0
local LatestRoll
local PurchaseResponseSerial = 0
local PurchaseResponses = {}

local TeleportLockOwner = "OveiDungeonsRollAnimeCards"
local KnownPreviousTeleportOwners = {
    OveiCustomRoller = true,
    OveiUpgradeAutomation = true
}

local CardByName = {}
local CardNames = {}
local UpgradeRetryState = {}
local UpgradeMoneyBlocked = {}
local UpgradePermanentBlocked = {}
local BoardUpgradeRetryAt = {}
local BoardUpgradeRetryCount = {}
local CardSuccessGuards = {}
local SlotSuccessGuards = {}
local QuestClaimGuards = {}
local QuestRetryAt = 0
local QuestRetryCount = 0
local DailyRetryAt = 0
local DailyRetryCount = 0
local DailyClaimGuardAt = 0
local DailyClaimGuardDay
local RarityRank = {}
for index, rarity in ipairs(Rarities) do
    RarityRank[rarity] = index
end

for _, card in pairs(CardMetadata.Cards or {}) do
    if type(card) == "table" and type(card.name) == "string" and not CardByName[card.name] then
        CardByName[card.name] = card
        table.insert(CardNames, card.name)
    end
end

table.sort(CardNames)


local function normalizeSelection(value)
    local selected = {}

    if type(value) == "table" then
        for key, item in pairs(value) do
            if type(item) == "string" then
                selected[item] = true
            elseif item == true and type(key) == "string" then
                selected[key] = true
            end
        end
    elseif type(value) == "string" then
        selected[value] = true
    end

    return selected
end

local function getCard(cardName)
    if type(cardName) ~= "string" then
        return nil
    end

    if type(CardMetadata.GetCard) == "function" then
        local success, card = pcall(CardMetadata.GetCard, cardName)

        if success and type(card) == "table" then
            return card
        end
    end

    return CardByName[cardName]
end

local function matchesBuyFilters(cardName)
    local rarityFilter = next(State.SelectedRarities) ~= nil
    local cardNameFilter = next(State.SelectedCardNames) ~= nil

    if cardNameFilter and not State.SelectedCardNames[cardName] then
        return false
    end

    if rarityFilter then
        local card = getCard(cardName)

        if not card or not State.SelectedRarities[card.rarity] then
            return false
        end
    end

    return true
end

local StatTitles = {
    Session = "Session & Resources",
    Roller = "Roll Statistics",
    Purchases = "Auto Buy Statistics",
    Progress = "Collection & Upgrades",
    Reliability = "Rewards & Reliability"
}

local function setStatisticsDescription(key, description)
    local paragraph = StatsParagraphs[key]
    if paragraph then
        local updated = pcall(function()
            paragraph:SetDesc(description)
        end)
        if updated then
            return true
        end

        pcall(function()
            paragraph:Destroy()
        end)
    end

    local created
    local success = pcall(function()
        created = StatsTab:Paragraph({
            Title = StatTitles[key] or key,
            Desc = description
        })
    end)

    if success and created then
        StatsParagraphs[key] = created
        return true
    end

    return false
end

local function refreshStatistics()
    if not buildStatisticsText then
        return false
    end

    local success, statistics = pcall(buildStatisticsText)
    if not success or type(statistics) ~= "table" then
        local message = "Statistics calculation error: " .. tostring(statistics)
        for key in pairs(StatTitles) do
            setStatisticsDescription(key, message)
        end
        return false
    end

    local allUpdated = true
    for key in pairs(StatTitles) do
        local description = statistics[key]
        if type(description) ~= "string" or description == "" then
            description = "No statistics available yet."
        end

        if not setStatisticsDescription(key, description) then
            allUpdated = false
        end
    end

    return allUpdated
end

local function refreshUi()
    if BoardLevelsParagraph and getBoardLevelsText then
        pcall(function()
            BoardLevelsParagraph:SetDesc(getBoardLevelsText())
        end)
    end

    refreshStatistics()
end

local function setRollToggle(value)
    if not AutoRollToggle then
        return
    end

    State.SyncingRollToggle = true
    pcall(function()
        AutoRollToggle:Set(value, true)
    end)
    State.SyncingRollToggle = false
end

local function disableAutoRoll()
    State.AutoRoll = false
    setRollToggle(false)
end

local function getOwnBase()
    local baseName = LocalPlayer:GetAttribute("BaseName")

    if type(baseName) ~= "string" then
        return nil
    end

    local bases = Workspace:FindFirstChild("Bases")
    return bases and bases:FindFirstChild(baseName)
end

local function getFloorModels()
    local base = getOwnBase()
    local floors = {}

    if not base then
        return floors
    end

    for _, object in ipairs(base:GetDescendants()) do
        if object.Name == "UpgradeBoard" and object.Parent then
            local floorModel = object.Parent
            local floorNumber = tonumber(floorModel:GetAttribute("FloorNumber"))

            if floorNumber then
                floors[floorNumber] = floorModel
            end
        end
    end

    return floors
end

local function getFloorValues(floors)
    local numbers = {}

    for floorNumber in pairs(floors) do
        table.insert(numbers, floorNumber)
    end

    table.sort(numbers)

    local values = {}

    for _, floorNumber in ipairs(numbers) do
        table.insert(values, tostring(floorNumber))
    end

    if #values == 0 then
        values = {"1"}
    end

    return values
end

local function getFloorModel(floorNumber)
    return getFloorModels()[floorNumber]
end

local function getBoardUpgradeLevel(key, floorModel)
    if key == "Luck" then
        return tonumber(LocalPlayer:GetAttribute("RollingLuck")) or 1
    end

    if key == "Pedestals" then
        return tonumber(LocalPlayer:GetAttribute("RollingPedestals")) or 1
    end

    if not floorModel then
        return nil
    end

    if key == "ScanSpeed" then
        return tonumber(floorModel:GetAttribute("ScanSpeedLevel")) or 1
    end

    if key == "ScanYield" then
        return tonumber(floorModel:GetAttribute("ScanYieldLevel")) or 1
    end

    return nil
end

local function getBoardUpgradeMaximum(key)
    if key == "Pedestals" then
        return EconomyConfig.MaxNumberOfRollingPedestals or 6
    end

    if key == "ScanSpeed" then
        return EconomyConfig.MaxScanSpeedLevel
    end

    return nil
end

local function getBoardUpgradeName(key)
    local names = {
        Luck = "Card Luck",
        Pedestals = "Rolling Pedestals",
        ScanSpeed = "Scan Speed",
        ScanYield = "Card Yield"
    }

    return names[key] or key
end

getBoardLevelsText = function()
    local luck = getBoardUpgradeLevel("Luck")
    local pedestals = getBoardUpgradeLevel("Pedestals")
    local floorModel = getFloorModel(State.SelectedFloor)
    local scanSpeed = getBoardUpgradeLevel("ScanSpeed", floorModel)
    local scanYield = getBoardUpgradeLevel("ScanYield", floorModel)
    local pedestalMax = getBoardUpgradeMaximum("Pedestals")
    local speedMax = getBoardUpgradeMaximum("ScanSpeed")

    local pedestalText = tostring(pedestals)

    if pedestalMax then
        pedestalText = pedestalText .. " / " .. tostring(pedestalMax)
    end

    local speedText = scanSpeed and tostring(scanSpeed) or "Unavailable"

    if speedMax and scanSpeed then
        speedText = speedText .. " / " .. tostring(speedMax)
    end

    return "Card Luck: " .. tostring(luck) .. "x" ..
        "\nRolling Pedestals: " .. pedestalText ..
        "\nSelected Floor: " .. tostring(State.SelectedFloor) ..
        "\nScan Speed: " .. speedText ..
        "\nCard Yield: " .. tostring(scanYield or "Unavailable")
end

local function refreshFloorDropdown()
    local floors = getFloorModels()
    local values = getFloorValues(floors)

    if floors[State.SelectedFloor] == nil then
        State.SelectedFloor = tonumber(values[1]) or 1
    end

    if FloorDropdown then
        pcall(function()
            FloorDropdown:Refresh(values)
        end)

        pcall(function()
            FloorDropdown:Select(tostring(State.SelectedFloor))
        end)
    end

    refreshUi()
end

local function getBasePrompt(promptKind)
    local base = getOwnBase()

    if not base then
        return nil
    end

    local containerName

    if promptKind == "Tray" then
        containerName = "CollectionBin"
    elseif promptKind == "Sell" then
        containerName = "SellTable"
    else
        return nil
    end

    local container = base:FindFirstChild(containerName)

    if not container then
        return nil
    end

    for _, descendant in ipairs(container:GetDescendants()) do
        if descendant:IsA("ProximityPrompt")
            and descendant:GetAttribute("PromptKind") == promptKind then
            return descendant
        end
    end

    return nil
end

local function getCarryCount()
    return math.max(0, tonumber(LocalPlayer:GetAttribute("CarryCount")) or 0)
end

local function getCarryKind()
    return LocalPlayer:GetAttribute("CarryKind")
end

local function formatSessionDuration(seconds)
    seconds = math.max(0, math.floor(seconds))
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    local remaining = seconds % 60
    return string.format("%02d:%02d:%02d", hours, minutes, remaining)
end

local function countEnabledAutomations()
    local count = 0
    local flags = {
        State.AutoRoll,
        State.AutoBuy,
        State.CollectSell,
        State.AutoUpgradeCards,
        State.UnlockCardSlot,
        State.AutoUnlockFloor,
        State.AutoLuck,
        State.AutoPedestals,
        State.AutoScanSpeed,
        State.AutoScanYield,
        State.AutoClaimQuest,
        State.AutoClaimDaily
    }

    for _, enabled in ipairs(flags) do
        if enabled then
            count = count + 1
        end
    end

    return count
end

buildStatisticsText = function()
    local rarityLines = {}
    for _, rarity in ipairs(Rarities) do
        local count = tonumber(State.RarityRollCounts[rarity]) or 0
        if count > 0 then
            table.insert(rarityLines, tostring(rarity) .. ": " .. tostring(count))
        end
    end
    local unknownRolls = tonumber(State.RarityRollCounts.Unknown) or 0
    if unknownRolls > 0 then
        table.insert(rarityLines, "Unknown: " .. tostring(unknownRolls))
    end
    if #rarityLines == 0 then
        table.insert(rarityLines, "No cards recorded yet")
    end

    local purchaseRarityLines = {}
    for _, rarity in ipairs(Rarities) do
        local count = tonumber(State.RarityPurchaseCounts[rarity]) or 0
        if count > 0 then
            table.insert(purchaseRarityLines, tostring(rarity) .. ": " .. tostring(count))
        end
    end
    local unknownPurchases = tonumber(State.RarityPurchaseCounts.Unknown) or 0
    if unknownPurchases > 0 then
        table.insert(purchaseRarityLines, "Unknown: " .. tostring(unknownPurchases))
    end
    if #purchaseRarityLines == 0 then
        table.insert(purchaseRarityLines, "No purchases recorded yet")
    end

    local moneyCents = tostring(LocalPlayer:GetAttribute("MoneyCents") or "0")
    local moneyText = "$" .. moneyCents
    local formatted, formattedValue = pcall(function()
        return NumberFormatter.FormatMoneyCents(moneyCents)
    end)
    if formatted and type(formattedValue) == "string" then
        moneyText = formattedValue
    end

    local unlockedFloors = math.clamp(
        math.floor(tonumber(LocalPlayer:GetAttribute("MaxFloorUnlocked")) or 1),
        1,
        MaxFloors
    )
    local sessionSeconds = math.max(os.clock() - State.SessionStartedAt, 1)
    local rollsPerMinute = (tonumber(State.TotalRolls) or 0) / (sessionSeconds / 60)
    local averageCardsPerRoll = (tonumber(State.TotalRolls) or 0) > 0 and
        ((tonumber(State.CardsRolled) or 0) / State.TotalRolls) or 0
    local purchaseAttempts = (tonumber(State.Purchases) or 0) + (tonumber(State.PurchaseFailures) or 0)
    local purchaseSuccessRate = purchaseAttempts > 0 and
        ((State.Purchases / purchaseAttempts) * 100) or 0
    local boardCounts = State.BoardUpgradeCounts or {}
    local totalBoardUpgrades = (tonumber(boardCounts.Luck) or 0) +
        (tonumber(boardCounts.Pedestals) or 0) +
        (tonumber(boardCounts.ScanSpeed) or 0) +
        (tonumber(boardCounts.ScanYield) or 0)
    local totalAutomationFailures = (tonumber(State.RollFailures) or 0) +
        (tonumber(State.PurchaseFailures) or 0) +
        (tonumber(State.UpgradeFailures) or 0) +
        (tonumber(State.QuestFailures) or 0) +
        (tonumber(State.DailyFailures) or 0) +
        (tonumber(State.CollectionFailures) or 0) +
        (tonumber(State.TeleportFailures) or 0)

    local carryCount = math.max(0, tonumber(LocalPlayer:GetAttribute("CarryCount")) or 0)
    local activeAutomations = countEnabledAutomations()
    local pendingBuys = #(State.PendingBuyTargets or {})

    return {
        Session = "Session Time: " .. formatSessionDuration(sessionSeconds) ..
            "\nActive Automations: " .. tostring(activeAutomations) ..
            "\nMoney: " .. moneyText ..
            "\nUnlocked Floors: " .. tostring(unlockedFloors) .. "/" .. tostring(MaxFloors) ..
            "\nCards In Carry: " .. tostring(carryCount) ..
            "\nPending Auto Buys: " .. tostring(pendingBuys) ..
            "\nAuto Roll Limit: " .. (State.MaxRolls == 0 and "Unlimited" or tostring(State.MaxRolls)) ..
            "\nCurrent Run Rolls: " .. tostring(State.Rolls) ..
            "\nAuto Roll Retries: " .. tostring(State.AutoRollRetryCount),
        Roller = "Rolls Completed: " .. tostring(State.TotalRolls) ..
            "\nCards Rolled: " .. tostring(State.CardsRolled) ..
            "\nRolls Per Minute: " .. string.format("%.1f", rollsPerMinute) ..
            "\nAverage Cards Per Roll: " .. string.format("%.2f", averageCardsPerRoll) ..
            "\nRarest Recorded Rarity: " .. tostring(State.RarestRarity or "None") ..
            "\n\nRarity Breakdown\n" .. table.concat(rarityLines, "\n"),
        Purchases = "Successful Purchases: " .. tostring(State.Purchases) ..
            "\nPurchase Failures: " .. tostring(State.PurchaseFailures) ..
            "\nSkipped - Not Enough Money: " .. tostring(State.UnaffordableSkipped) ..
            "\nSkipped - Price Unavailable: " .. tostring(State.UnpricedSkipped) ..
            "\nPurchase Success Rate: " .. string.format("%.1f%%", purchaseSuccessRate) ..
            "\n\nPurchases By Rarity\n" .. table.concat(purchaseRarityLines, "\n"),
        Progress = "Collected Cards: " .. tostring(State.CollectedCards) ..
            "\nSold Cards: " .. tostring(State.SoldCards) ..
            "\nCard Upgrade Levels: " .. tostring(State.CardUpgradeLevels) ..
            "\nSlots Unlocked: " .. tostring(State.CardSlotsUnlocked) ..
            "\nFloors Unlocked This Session: " .. tostring(State.FloorsUnlocked) ..
            "\nBoard Upgrades - Luck: " .. tostring(boardCounts.Luck or 0) ..
            ", Pedestals: " .. tostring(boardCounts.Pedestals or 0) ..
            "\nScan Speed: " .. tostring(boardCounts.ScanSpeed or 0) ..
            ", Card Yield: " .. tostring(boardCounts.ScanYield or 0) ..
            "\nSuccessful Board Upgrades: " .. tostring(totalBoardUpgrades),
        Reliability = "Quest Rewards Claimed: " .. tostring(State.QuestClaims) ..
            "\nDaily Rewards Claimed: " .. tostring(State.DailyClaims) ..
            "\nRoll Failures: " .. tostring(State.RollFailures) ..
            "\nUpgrade Failures: " .. tostring(State.UpgradeFailures) ..
            "\nQuest Failures: " .. tostring(State.QuestFailures) ..
            "\nDaily Reward Failures: " .. tostring(State.DailyFailures) ..
            "\nCollection Failures: " .. tostring(State.CollectionFailures) ..
            "\nTeleport Failures: " .. tostring(State.TeleportFailures) ..
            "\nTotal Automation Failures: " .. tostring(totalAutomationFailures)
    }
end

local function getLeverPrompt()
    local base = getOwnBase()

    if not base then
        return nil
    end

    local rollerArea = base:FindFirstChild("RollerArea")
    local roller = rollerArea and rollerArea:FindFirstChild("Roller")
    local lever = roller and roller:FindFirstChild("Lever")
    local prompt = lever and lever:FindFirstChildOfClass("ProximityPrompt")

    if prompt and prompt:IsA("ProximityPrompt") then
        return prompt
    end

    return nil
end

local function waitForLeverReady(timeout, stopWhenDisabled)
    local deadline = os.clock() + timeout

    repeat
        if stopWhenDisabled and not State.AutoRoll then
            return nil
        end

        local prompt = getLeverPrompt()

        if prompt and prompt.Parent and prompt.Enabled then
            return prompt
        end

        task.wait(0.1)
    until os.clock() >= deadline

    return nil
end

local function getPromptPosition(prompt)
    local parent = prompt and prompt.Parent

    if not parent then
        return nil
    end

    if parent:IsA("Attachment") then
        return parent.WorldPosition
    end

    local part

    if parent:IsA("BasePart") then
        part = parent
    else
        part = parent:FindFirstAncestorWhichIsA("BasePart")
    end

    return part and part.Position or nil
end

local function triggerPrompt(prompt)
    local fireFunction

    pcall(function()
        fireFunction = fireproximityprompt
    end)

    if type(fireFunction) == "function" then
        local success = pcall(fireFunction, prompt)

        if success then
            return true
        end
    end

    local began = pcall(function()
        prompt:InputHoldBegin()
    end)

    if not began then
        return false, "Prompt activation is unavailable."
    end

    task.wait(math.max(tonumber(prompt.HoldDuration) or 0, 0) + 0.1)

    local ended = pcall(function()
        prompt:InputHoldEnd()
    end)

    if not ended then
        return false, "Prompt release failed."
    end

    return true
end

local function canContinue(canProceed)
    if type(canProceed) ~= "function" then
        return true
    end

    local success, result = pcall(canProceed)
    return success and result == true
end

local function acquireSharedTeleport(canProceed)
    local lockStarted = os.clock()

    while shared.OveiTeleportBusy do
        local owner = shared.OveiTeleportOwner
        local started = tonumber(shared.OveiTeleportStarted)
        local age = started and (os.clock() - started) or 0

        if age >= 35 and (owner == TeleportLockOwner or KnownPreviousTeleportOwners[owner]) then
            shared.OveiTeleportBusy = false
            shared.OveiTeleportOwner = nil
            shared.OveiTeleportStarted = nil
            shared.OveiTeleportToken = nil
            break
        end

        if not canContinue(canProceed) then
            return false, "Cancelled."
        end

        if os.clock() - lockStarted >= 18 then
            return false, "Shared teleport lock timed out."
        end

        task.wait(0.1)
    end

    if not canContinue(canProceed) then
        return false, "Cancelled."
    end

    local token = {}
    shared.OveiTeleportBusy = true
    shared.OveiTeleportOwner = TeleportLockOwner
    shared.OveiTeleportStarted = os.clock()
    shared.OveiTeleportToken = token
    return true, token
end

local function releaseSharedTeleport(token)
    if shared.OveiTeleportOwner == TeleportLockOwner and shared.OveiTeleportToken == token then
        shared.OveiTeleportBusy = false
        shared.OveiTeleportOwner = nil
        shared.OveiTeleportStarted = nil
        shared.OveiTeleportToken = nil
    end
end

local function withSharedTeleport(position, canProceed, action)
    if typeof(position) ~= "Vector3" then
        return false, "Teleport destination is invalid."
    end

    if type(action) ~= "function" then
        return false, "Teleport action is invalid."
    end

    local locked, lockTokenOrError = acquireSharedTeleport(canProceed)
    if not locked then
        return false, lockTokenOrError
    end

    local root
    local originalCFrame
    local success, result = xpcall(function()
        if not canContinue(canProceed) then
            error("Action cancelled.")
        end

        local character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
        root = character:FindFirstChild("HumanoidRootPart")
        if not root then
            root = character:WaitForChild("HumanoidRootPart", 6)
        end
        if not root then
            error("HumanoidRootPart was not found.")
        end

        originalCFrame = root.CFrame
        root.CFrame = CFrame.lookAt(position + Vector3.new(0, 1, 2.5), position)
        task.wait(0.15)

        if not canContinue(canProceed) then
            error("Action cancelled.")
        end

        local actionSuccess, actionResult = action()
        if actionSuccess ~= true then
            error(tostring(actionResult or "Teleport action failed."))
        end

        return actionResult
    end, function(errorValue)
        return tostring(errorValue)
    end)

    if originalCFrame and root and root.Parent then
        pcall(function()
            root.CFrame = originalCFrame
        end)
    end

    releaseSharedTeleport(lockTokenOrError)

    if not success then
        local errorText = tostring(result)
        if not string.find(errorText, "Action cancelled", 1, true) then
            State.TeleportFailures = State.TeleportFailures + 1
            refreshUi()
        end
        return false, result
    end

    return true, result
end

local function teleportAndTriggerPrompt(prompt, canProceed)
    if not prompt or not prompt.Parent or not prompt.Enabled then
        return false, "The prompt is not ready."
    end

    local position = getPromptPosition(prompt)
    if not position then
        return false, "Prompt position could not be found."
    end

    return withSharedTeleport(position, canProceed, function()
        local activated, activationError = triggerPrompt(prompt)
        return activated, activationError
    end)
end

getMaxFloorUnlocked = function()
    local value = tonumber(LocalPlayer:GetAttribute("MaxFloorUnlocked")) or 1
    return math.clamp(math.floor(value), 1, MaxFloors)
end

local function getSlotModel(base, floorNumber, slotIndex)
    if not base then
        return nil
    end

    local floors = base:FindFirstChild("Floors")
    local floorModel = floors and floors:FindFirstChild("Floor" .. tostring(floorNumber))
    local holders = floorModel and floorModel:FindFirstChild("CardHolders")
    return holders and holders:FindFirstChild("CardSlotPedestal" .. tostring(slotIndex))
end

local function getSlotPosition(slot)
    if not slot then
        return nil
    end

    for _, descendant in ipairs(slot:GetDescendants()) do
        if descendant:IsA("ProximityPrompt")
            and descendant:GetAttribute("PromptKind") == "Slot" then
            local position = getPromptPosition(descendant)

            if position then
                return position
            end
        end
    end

    if slot:IsA("Model") then
        local success, pivot = pcall(function()
            return slot:GetPivot()
        end)

        if success and pivot then
            return pivot.Position
        end
    elseif slot:IsA("BasePart") then
        return slot.Position
    end

    for _, descendant in ipairs(slot:GetDescendants()) do
        if descendant:IsA("BasePart") then
            return descendant.Position
        end
    end

    return nil
end

getMoneyCents = function()
    local value = LocalPlayer:GetAttribute("MoneyCents")
    return value == nil and "0" or tostring(value)
end

local function getCardUpgradeCost(card, currentLevel, amount)
    if type(CardMetadata.GetUpgradePriceCents) ~= "function" then
        return nil
    end

    local total = "0"

    for offset = 0, amount - 1 do
        local success, price = pcall(CardMetadata.GetUpgradePriceCents, card, currentLevel + offset)

        if not success or price == nil then
            return nil
        end

        local addSuccess, newTotal = pcall(MoneyMath.Add, total, price)

        if not addSuccess or newTotal == nil then
            return nil
        end

        total = newTotal
    end

    return total
end

local function countUnlockedSlots(base, floorNumber)
    local count = 0

    for slotIndex = 1, SlotsPerFloor do
        local slot = getSlotModel(base, floorNumber, slotIndex)

        if slot and slot:GetAttribute("Unlocked") == true then
            count = count + 1
        end
    end

    return count
end

local function getSlotPrice(floorNumber, unlockedCount)
    if type(EconomyConfig.GetCardSlotPriceCents) ~= "function" then
        return nil
    end

    local success, price = pcall(EconomyConfig.GetCardSlotPriceCents, floorNumber, unlockedCount)
    return success and price or nil
end

local function getFloorPrice(floorNumber)
    if type(EconomyConfig.GetFloorPriceCents) ~= "function" then
        return nil
    end

    local success, price = pcall(EconomyConfig.GetFloorPriceCents, floorNumber)
    return success and price or nil
end

local function canAttemptUpgrade(key)
    if UpgradeMoneyBlocked[key] or UpgradePermanentBlocked[key] then
        return false
    end

    local retry = UpgradeRetryState[key]

    if retry and os.clock() < retry.retryAt then
        return false
    end

    return true
end

local function clearUpgradeRetry(key)
    UpgradeRetryState[key] = nil
    UpgradeMoneyBlocked[key] = nil
    UpgradePermanentBlocked[key] = nil
end

local function markUpgradeRetry(key, message)
    local previous = UpgradeRetryState[key]
    local attempts = previous and previous.attempts or 0
    attempts = attempts + 1

    local delay = math.min(1.5 * (2 ^ math.min(attempts - 1, 5)), 30)

    UpgradeRetryState[key] = {
        attempts = attempts,
        retryAt = os.clock() + delay
    }
    State.UpgradeFailures = State.UpgradeFailures + 1
    refreshUi()

end

local function markUpgradeMoneyBlocked(key, message)
    UpgradeMoneyBlocked[key] = true
    UpgradeRetryState[key] = nil
    refreshUi()
end

local function invokeAtSlot(actionName, floorNumber, slotIndex, amount, canProceed)
    local base = getOwnBase()
    local slot = getSlotModel(base, floorNumber, slotIndex)

    if not slot or not slot.Parent then
        return nil, "Card slot was not found."
    end

    local position = getSlotPosition(slot)
    if not position then
        return nil, "Card slot position could not be found."
    end

    local success, response = withSharedTeleport(position, canProceed, function()
        local invokeSuccess, result = pcall(function()
            if actionName == "UpgradeCard" then
                return BaseAction:InvokeServer("UpgradeCard", floorNumber, slotIndex, amount)
            elseif actionName == "BuySlot" then
                return BaseAction:InvokeServer("BuySlot", floorNumber, slotIndex)
            end
            error("Unsupported slot action.")
        end)

        if not invokeSuccess then
            return false, result
        end

        if type(result) ~= "table" then
            return false, "The server returned an invalid response."
        end

        return true, result
    end)

    if not success then
        return nil, response
    end

    return response
end

local function processCardUpgradeSlot(floorNumber, slotIndex, slot)
    if not State.AutoUpgradeCards or not slot or slot:GetAttribute("Unlocked") ~= true then
        return false
    end

    local cardName = slot:GetAttribute("CardName")

    if type(cardName) ~= "string" or cardName == "" then
        return false
    end

    local card = getCard(cardName)

    if not card then
        return false
    end

    local currentLevel = math.max(1, math.floor(tonumber(slot:GetAttribute("CardLevel")) or 1))
    local amount = State.UpgradeAmount
    local slotGuardKey = tostring(floorNumber) .. ":" .. tostring(slotIndex)
    local guard = CardSuccessGuards[slotGuardKey]

    if guard then
        if currentLevel <= guard.level and os.clock() < guard.expires then
            return false
        end

        CardSuccessGuards[slotGuardKey] = nil
    end

    local actionKey = table.concat({"UpgradeCard", floorNumber, slotIndex, cardName, currentLevel, amount}, ":")
    local price = getCardUpgradeCost(card, currentLevel, amount)

    if not price then
        markUpgradeRetry(actionKey)
        return false
    end

    if not canAttemptUpgrade(actionKey) then
        return false
    end

    local compareSuccess, comparison = pcall(MoneyMath.Compare, getMoneyCents(), price)

    if not compareSuccess or type(comparison) ~= "number" or comparison < 0 then
        markUpgradeMoneyBlocked(actionKey, "Not enough money to upgrade " .. cardName .. ".")
        return false
    end

    local response, invokeError = invokeAtSlot("UpgradeCard", floorNumber, slotIndex, amount, function()
        return State.AutoUpgradeCards
    end)

    if response and response.success == true then
        clearUpgradeRetry(actionKey)
        CardSuccessGuards[slotGuardKey] = {level = currentLevel, expires = os.clock() + 8}
        State.CardUpgradeLevels = State.CardUpgradeLevels + amount
        refreshUi()
        task.wait(0.25)
        return true
    end

    local reason = response and response.reason

    if reason == "NotEnoughMoney" then
        markUpgradeMoneyBlocked(actionKey, "Not enough money to upgrade " .. cardName .. ".")
    elseif reason == "MaxLevel" then
        UpgradePermanentBlocked[actionKey] = true
        UpgradeRetryState[actionKey] = nil
    else
        markUpgradeRetry(actionKey, "Upgrade failed for " .. cardName .. ": " .. tostring(reason or invokeError or "Unknown error"))
    end

    return false
end

local function processCardUpgradePass()
    if not State.AutoUpgradeCards then
        return
    end

    local base = getOwnBase()

    if not base then
        return
    end

    for floorNumber = 1, getMaxFloorUnlocked() do
        if not State.AutoUpgradeCards then
            return
        end

        for slotIndex = 1, SlotsPerFloor do
            if not State.AutoUpgradeCards then
                return
            end

            local slot = getSlotModel(base, floorNumber, slotIndex)

            if slot and slot:GetAttribute("Unlocked") == true then
                local cardName = slot:GetAttribute("CardName")

                if type(cardName) == "string" and cardName ~= "" then
                    processCardUpgradeSlot(floorNumber, slotIndex, slot)
                end
            end
        end
    end

end

local function processSlotUnlockPass()
    if not State.UnlockCardSlot then
        return
    end

    local base = getOwnBase()

    if not base then
        return
    end

    for floorNumber = 1, getMaxFloorUnlocked() do
        if not State.UnlockCardSlot then
            return
        end

        local unlockedCount = countUnlockedSlots(base, floorNumber)

        if unlockedCount < SlotsPerFloor then
            for slotIndex = 1, SlotsPerFloor do
                if not State.UnlockCardSlot then
                    return
                end

                local slot = getSlotModel(base, floorNumber, slotIndex)

                if slot and slot:GetAttribute("Unlocked") ~= true then
                    local slotGuardKey = tostring(floorNumber) .. ":" .. tostring(slotIndex)
                    local guard = SlotSuccessGuards[slotGuardKey]

                    if guard then
                        if os.clock() < guard.expires then
                            break
                        end

                        SlotSuccessGuards[slotGuardKey] = nil
                    end

                    local actionKey = table.concat({"BuySlot", floorNumber, slotIndex}, ":")

                    if not canAttemptUpgrade(actionKey) then
                        break
                    end

                    local price = getSlotPrice(floorNumber, slotIndex - 1)

                    if not price then
                        markUpgradeRetry(actionKey, "Could not calculate the price for Floor " .. tostring(floorNumber) .. ", Slot " .. tostring(slotIndex) .. ".")
                        break
                    end

                    local compareSuccess, comparison = pcall(MoneyMath.Compare, getMoneyCents(), price)

                    if not compareSuccess or type(comparison) ~= "number" or comparison < 0 then
                        markUpgradeMoneyBlocked(actionKey, "Not enough money to unlock a slot on Floor " .. tostring(floorNumber) .. ".")
                        break
                    end

                    local response, invokeError = invokeAtSlot("BuySlot", floorNumber, slotIndex, nil, function()
                        return State.UnlockCardSlot
                    end)

                    if response and response.success == true then
                        clearUpgradeRetry(actionKey)
                        SlotSuccessGuards[slotGuardKey] = {expires = os.clock() + 15}
                        State.CardSlotsUnlocked = State.CardSlotsUnlocked + 1
                        refreshUi()
                        task.wait(0.25)
                    else
                        local reason = response and response.reason

                        if reason == "NotEnoughMoney" then
                            markUpgradeMoneyBlocked(actionKey, "Not enough money to unlock the next card slot.")
                        else
                            markUpgradeRetry(actionKey, "Slot unlock failed: " .. tostring(reason or invokeError or "Unknown error"))
                        end
                    end

                    break
                end
            end
        end
    end

end

local function processFloorUnlock()
    if not State.AutoUnlockFloor then
        return
    end

    local base = getOwnBase()

    if not base then
        return
    end

    local currentFloor = getMaxFloorUnlocked()
    local nextFloor = currentFloor + 1

    if nextFloor > MaxFloors then
        return
    end

    local unlockedCount = countUnlockedSlots(base, currentFloor)

    if unlockedCount < SlotsPerFloor then
        return
    end

    local actionKey = "UnlockFloor:" .. tostring(nextFloor)

    if not canAttemptUpgrade(actionKey) then
        return
    end

    local price = getFloorPrice(nextFloor)

    if not price then
        markUpgradeRetry(actionKey, "Could not calculate the price for Floor " .. tostring(nextFloor) .. ".")
        return
    end

    local compareSuccess, comparison = pcall(MoneyMath.Compare, getMoneyCents(), price)

    if not compareSuccess or type(comparison) ~= "number" or comparison < 0 then
        markUpgradeMoneyBlocked(actionKey, "Not enough money to unlock Floor " .. tostring(nextFloor) .. ".")
        return
    end

    local invokeSuccess, response = pcall(function()
        return BaseAction:InvokeServer("UnlockFloor")
    end)

    if not invokeSuccess or type(response) ~= "table" then
        markUpgradeRetry(actionKey, "Floor unlock request failed: " .. tostring(response or "Unknown error"))
        return
    end

    if response.success == true then
        clearUpgradeRetry(actionKey)
        local deadline = os.clock() + 5

        repeat
            if getMaxFloorUnlocked() >= nextFloor then
                State.FloorsUnlocked = State.FloorsUnlocked + 1
                refreshUi()
                return
            end

            task.wait(0.1)
        until os.clock() >= deadline

        markUpgradeRetry(actionKey, "Floor unlock was accepted. Waiting for the floor data to update.")
        return
    end

    if response.reason == "NotEnoughMoney" then
        markUpgradeMoneyBlocked(actionKey, "Not enough money to unlock Floor " .. tostring(nextFloor) .. ".")
    elseif response.reason == "UnlockAllSlotsFirst" then
        markUpgradeRetry(actionKey, "Unlock every card slot on your top floor first.")
    else
        markUpgradeRetry(actionKey, "Floor unlock failed: " .. tostring(response.reason or "Unknown error"))
    end
end

LocalPlayer:GetAttributeChangedSignal("MoneyCents"):Connect(function()
    for key in pairs(UpgradeMoneyBlocked) do
        UpgradeMoneyBlocked[key] = nil
        UpgradeRetryState[key] = nil
    end

    for _, key in ipairs({"Luck", "Pedestals", "ScanSpeed", "ScanYield"}) do
        BoardUpgradeRetryAt[key] = 0
        BoardUpgradeRetryCount[key] = 0
    end
    refreshUi()
end)

local BoardUpgradeOrder = {"Luck", "Pedestals", "ScanSpeed", "ScanYield"}

local function isBoardUpgradeEnabled(key)
    if key == "Luck" then
        return State.AutoLuck
    elseif key == "Pedestals" then
        return State.AutoPedestals
    elseif key == "ScanSpeed" then
        return State.AutoScanSpeed
    elseif key == "ScanYield" then
        return State.AutoScanYield
    end

    return false
end

local function boardUpgradeRetry(key, message, fixedDelay)
    BoardUpgradeRetryCount[key] = (BoardUpgradeRetryCount[key] or 0) + 1
    local attempts = BoardUpgradeRetryCount[key]
    local delay = fixedDelay or math.min(2 * (2 ^ math.min(attempts - 1, 4)), 30)
    BoardUpgradeRetryAt[key] = os.clock() + delay
    State.UpgradeFailures = State.UpgradeFailures + 1
    refreshUi()
end

local function processBoardUpgrade(key)
    if not isBoardUpgradeEnabled(key) then
        return
    end

    local floorNumber = State.SelectedFloor
    local floorModel

    if key == "ScanSpeed" or key == "ScanYield" then
        floorModel = getFloorModel(floorNumber)

        if not floorModel then
            BoardUpgradeRetryAt[key] = os.clock() + 5
            return
        end
    end

    if os.clock() < (BoardUpgradeRetryAt[key] or 0) then
        return
    end

    local currentLevel = getBoardUpgradeLevel(key, floorModel)
    local maximum = getBoardUpgradeMaximum(key)

    if not currentLevel then
        boardUpgradeRetry(key, "Could not read the current " .. getBoardUpgradeName(key) .. " level.")
        return
    end

    if maximum and currentLevel >= maximum then
        BoardUpgradeRetryAt[key] = os.clock() + 15
        return
    end

    local actionName
    local argument1
    local argument2

    if key == "Luck" then
        actionName = "UpgradeLuck"
    elseif key == "Pedestals" then
        actionName = "UpgradePedestals"
    elseif key == "ScanSpeed" then
        actionName = "UpgradeFloor"
        argument1 = floorNumber
        argument2 = "ScanSpeed"
    elseif key == "ScanYield" then
        actionName = "UpgradeFloor"
        argument1 = floorNumber
        argument2 = "ScanYield"
    end

    if not actionName then
        boardUpgradeRetry(key, "Unknown board upgrade action.")
        return
    end

    local requestSuccess, response = pcall(function()
        if key == "Luck" or key == "Pedestals" then
            return BaseAction:InvokeServer(actionName)
        end
        return BaseAction:InvokeServer(actionName, argument1, argument2)
    end)

    if not requestSuccess then
        boardUpgradeRetry(key, "Request error for " .. getBoardUpgradeName(key) .. ": " .. tostring(response))
        return
    end

    if type(response) ~= "table" then
        boardUpgradeRetry(key, "Unexpected response for " .. getBoardUpgradeName(key) .. ".")
        return
    end

    if response.success ~= true then
        local reason = tostring(response.reason or "Upgrade rejected.")

        if reason == "NotEnoughMoney" then
            boardUpgradeRetry(key, "Not enough money for " .. getBoardUpgradeName(key) .. ".", 10)
        else
            boardUpgradeRetry(key, getBoardUpgradeName(key) .. " failed: " .. reason)
        end

        return
    end

    local deadline = os.clock() + 7

    repeat
        local updatedLevel = getBoardUpgradeLevel(key, floorModel)

        if updatedLevel and updatedLevel > currentLevel then
            BoardUpgradeRetryAt[key] = 0
            BoardUpgradeRetryCount[key] = 0
            State.BoardUpgradeCounts[key] = (State.BoardUpgradeCounts[key] or 0) + 1
            refreshUi()
            return
        end

        task.wait(0.15)
    until os.clock() >= deadline

    boardUpgradeRetry(
        key,
        getBoardUpgradeName(key) .. " request was accepted, but the level update was not confirmed.",
        8
    )
end

local function hasActiveBoardUpgrade()
    return State.AutoLuck or State.AutoPedestals or State.AutoScanSpeed or State.AutoScanYield
end

local function hasActiveUpgradeToggle()
    return State.AutoUpgradeCards or State.UnlockCardSlot or State.AutoUnlockFloor or hasActiveBoardUpgrade()
end

local function startUpgradeWorker()
    if State.UpgradeWorkerRunning then
        return
    end

    State.UpgradeWorkerRunning = true

    task.spawn(function()
        while hasActiveUpgradeToggle() do
            if State.AutoUpgradeCards then
                local success = pcall(processCardUpgradePass)

                if not success then
                    State.UpgradeFailures = State.UpgradeFailures + 1
                    refreshUi()
                    task.wait(1.5)
                end
            end

            if State.UnlockCardSlot then
                local success = pcall(processSlotUnlockPass)

                if not success then
                    State.UpgradeFailures = State.UpgradeFailures + 1
                    refreshUi()
                    task.wait(1.5)
                end
            end

            if State.AutoUnlockFloor then
                local success = pcall(processFloorUnlock)

                if not success then
                    State.UpgradeFailures = State.UpgradeFailures + 1
                    refreshUi()
                    task.wait(1.5)
                end
            end

            for _, boardKey in ipairs(BoardUpgradeOrder) do
                if isBoardUpgradeEnabled(boardKey) then
                    local success, errorMessage = pcall(processBoardUpgrade, boardKey)

                    if not success then
                        boardUpgradeRetry(boardKey, getBoardUpgradeName(boardKey) .. " automation error: " .. tostring(errorMessage))
                    end

                    task.wait(0.35)
                end
            end

            task.wait(0.5)
        end

        State.UpgradeWorkerRunning = false
        refreshUi()

        if hasActiveUpgradeToggle() then
            startUpgradeWorker()
        end
    end)
end

local function getQuestTabs()
    local tabs = {}

    if type(QuestConfig.Tabs) == "table" then
        for _, tabName in ipairs(QuestConfig.Tabs) do
            if type(tabName) == "string" then
                table.insert(tabs, tabName)
            end
        end
    end

    if #tabs == 0 then
        tabs = {"Daily", "Weekly"}
    end

    return tabs
end

local function getResponseReason(response, fallback)
    if type(response) == "table" then
        return response.reason or response.error or fallback or "Unknown server response."
    end

    if response ~= nil then
        return response
    end

    return fallback or "Unknown server response."
end

local function requestQuestData()
    local success, response = pcall(function()
        return BaseAction:InvokeServer("GetQuests")
    end)

    if not success then
        return nil, tostring(response)
    end

    if type(response) ~= "table" then
        return nil, "GetQuests returned an invalid response."
    end

    if response.success ~= true then
        return nil, tostring(getResponseReason(response, "GetQuests was rejected."))
    end

    local state = response.state

    if type(state) ~= "table" or type(state.Daily) ~= "table" then
        return nil, "GetQuests did not return the expected state.Daily quest data."
    end

    return state
end

local function claimQuest(tabName, questId)
    return pcall(function()
        return BaseAction:InvokeServer("ClaimQuest", tabName, questId)
    end)
end

local function processQuestClaims()
    if not State.AutoClaimQuest then
        return
    end

    if LocalPlayer:GetAttribute("DataLoaded") ~= true then
        return
    end

    if os.clock() < QuestRetryAt then
        return
    end

    local questState = requestQuestData()

    if not questState then
        State.QuestFailures = State.QuestFailures + 1
        refreshUi()
        QuestRetryCount = QuestRetryCount + 1
        local delay = math.min(2 ^ math.min(QuestRetryCount, 5), 30)
        QuestRetryAt = os.clock() + delay
        return
    end

    QuestRetryCount = 0
    QuestRetryAt = 0

    local tabs = getQuestTabs()

    for _, tabName in ipairs(tabs) do
        if not State.AutoClaimQuest then
            return
        end

        local tabData = questState[tabName]
        local quests = type(tabData) == "table" and tabData.Quests or nil

        if type(quests) == "table" then
            for _, quest in ipairs(quests) do
                if not State.AutoClaimQuest then
                    return
                end

                if type(quest) == "table"
                    and quest.Id ~= nil
                    and quest.Done
                    and not quest.Claimed then

                    local guardKey = tostring(tabName) .. ":" .. tostring(quest.Id)
                    local guardUntil = QuestClaimGuards[guardKey]

                    if not guardUntil or os.clock() >= guardUntil then
                        local callSuccess, response = claimQuest(tabName, quest.Id)

                        if callSuccess and type(response) == "table" and response.success == true then
                            QuestClaimGuards[guardKey] = os.clock() + 8
                            State.QuestClaims = State.QuestClaims + 1
                            refreshUi()
                            task.wait(0.2)
                        elseif callSuccess and type(response) == "table" and response.reason == "AlreadyClaimed" then
                            QuestClaimGuards[guardKey] = os.clock() + 8
                        else
                            State.QuestFailures = State.QuestFailures + 1
                            refreshUi()
                            local reason = callSuccess and getResponseReason(response, "ClaimQuest was rejected.") or response
                            QuestRetryCount = QuestRetryCount + 1
                            local delay = math.min(2 * (2 ^ math.min(QuestRetryCount - 1, 4)), 30)
                            QuestRetryAt = os.clock() + delay
                            return
                        end
                    end
                end
            end
        end
    end

end

local function requestRewardData()
    local success, response = pcall(function()
        return BaseAction:InvokeServer("GetRewards")
    end)

    if not success then
        return nil, nil, tostring(response)
    end

    if type(response) ~= "table" then
        return nil, nil, "GetRewards returned an invalid response."
    end

    if response.success ~= true then
        return nil, nil, tostring(getResponseReason(response, "GetRewards was rejected."))
    end

    if type(response.Daily) ~= "table" then
        return nil, nil, "GetRewards did not return the expected Daily reward table."
    end

    return response.Daily, os.clock()
end

local function processDailyReward()
    if not State.AutoClaimDaily then
        return
    end

    if LocalPlayer:GetAttribute("DataLoaded") ~= true then
        return
    end

    if os.clock() < DailyRetryAt then
        return
    end

    local daily, responseReceivedAt = requestRewardData()

    if not daily then
        State.DailyFailures = State.DailyFailures + 1
        refreshUi()
        DailyRetryCount = DailyRetryCount + 1
        local delay = math.min(2 * (2 ^ math.min(DailyRetryCount - 1, 4)), 30)
        DailyRetryAt = os.clock() + delay
        return
    end

    local nextAt = tonumber(daily.NextAt)
    local serverTime = tonumber(daily.ServerTime)

    if not nextAt or not serverTime or not responseReceivedAt then
        DailyRetryAt = os.clock() + 5
        return
    end

    DailyRetryCount = 0

    local serverOffset = serverTime - responseReceivedAt
    local serverNow = os.clock() + serverOffset
    local remaining = nextAt - serverNow
    local dayNumber = tonumber(daily.Day)
    local dayKey = tostring(daily.Day or "unknown")
    local currentDayReward = nil
    if type(daily.Rewards) == "table" then
        currentDayReward = (dayNumber and daily.Rewards[dayNumber]) or daily.Rewards[dayKey]
    end

    if type(currentDayReward) == "table" and currentDayReward.Claimed == true then
        DailyClaimGuardDay = dayKey
        DailyClaimGuardAt = os.clock()
        DailyRetryAt = os.clock() + 15
        return
    end

    if remaining > 0 then
        DailyRetryAt = os.clock() + math.clamp(remaining, 3, 30)
        return
    end

    if dayKey == tostring(DailyClaimGuardDay or "") and os.clock() - DailyClaimGuardAt < 45 then
        DailyRetryAt = os.clock() + 5
        return
    end

    local callSuccess, response = pcall(function()
        return BaseAction:InvokeServer("ClaimDaily")
    end)

    if callSuccess and type(response) == "table" and response.success == true then
        State.DailyClaims = State.DailyClaims + 1
        refreshUi()
        DailyClaimGuardDay = dayKey
        DailyClaimGuardAt = os.clock()
        DailyRetryAt = os.clock() + 8
        return
    end

    local reason = callSuccess and getResponseReason(response, "ClaimDaily was rejected.") or response

    if reason == "AlreadyClaimed" then
        DailyClaimGuardDay = dayKey
        DailyClaimGuardAt = os.clock()
        DailyRetryAt = os.clock() + 15
    elseif reason == "NotReady" then
        DailyRetryAt = os.clock() + 5
    else
        State.DailyFailures = State.DailyFailures + 1
        refreshUi()
        DailyRetryCount = DailyRetryCount + 1
        local delay = math.min(3 * (2 ^ math.min(DailyRetryCount - 1, 4)), 30)
        DailyRetryAt = os.clock() + delay
    end
end

QuestRemote.OnClientEvent:Connect(function(message, state)
    if message == "State" and type(state) == "table" then
        QuestRetryAt = 0
    end
end)

RewardsRemote.OnClientEvent:Connect(function(message, state)
    if message == "Daily" and type(state) == "table" then
        DailyRetryAt = 0
    end
end)

local function hasActiveRewardsToggle()
    return State.AutoClaimQuest or State.AutoClaimDaily
end

local function startRewardsWorker()
    if State.RewardsWorkerRunning then
        return
    end

    State.RewardsWorkerRunning = true

    task.spawn(function()
        while hasActiveRewardsToggle() do
            if State.AutoClaimQuest then
                local success = pcall(processQuestClaims)

                if not success then
                    State.QuestFailures = State.QuestFailures + 1
                    QuestRetryCount = QuestRetryCount + 1
                    refreshUi()
                    local delay = math.min(2 * (2 ^ math.min(QuestRetryCount - 1, 4)), 30)
                    QuestRetryAt = os.clock() + delay
                end
            end

            if State.AutoClaimDaily then
                local success = pcall(processDailyReward)

                if not success then
                    State.DailyFailures = State.DailyFailures + 1
                    DailyRetryCount = DailyRetryCount + 1
                    refreshUi()
                    local delay = math.min(3 * (2 ^ math.min(DailyRetryCount - 1, 4)), 30)
                    DailyRetryAt = os.clock() + delay
                end
            end

            task.wait(1.5)
        end

        State.RewardsWorkerRunning = false
        refreshUi()

        if hasActiveRewardsToggle() then
            startRewardsWorker()
        end
    end)
end

RollRemote.OnClientEvent:Connect(function(data)
    if type(data) ~= "table" or type(data.results) ~= "table" then
        return
    end

    if data.restore == true or data.rollUnlocked == true then
        return
    end

    local results = {}

    for _, entry in ipairs(data.results) do
        if type(entry) == "table" then
            table.insert(results, {
                pedestalName = entry.pedestalName,
                cardName = entry.cardName,
                costCents = entry.costCents
            })

            if type(entry.cardName) == "string" then
                State.CardsRolled = State.CardsRolled + 1
                local card = getCard(entry.cardName)
                local rarity = card and card.rarity or "Unknown"
                State.RarityRollCounts[rarity] = (State.RarityRollCounts[rarity] or 0) + 1
                local rank = RarityRank[rarity] or 0
                local previousRank = RarityRank[State.RarestRarity] or 0
                if rank > previousRank then
                    State.RarestRarity = rarity
                end
            end
        end
    end

    RollSerial = RollSerial + 1
    State.TotalRolls = State.TotalRolls + 1
    LatestRoll = {results = results}
    refreshUi()
end)

PurchaseRemote.OnClientEvent:Connect(function(data)
    if type(data) ~= "table" or type(data.pedestalName) ~= "string" then
        return
    end

    PurchaseResponseSerial = PurchaseResponseSerial + 1
    table.insert(PurchaseResponses, {serial = PurchaseResponseSerial, data = data})

    if #PurchaseResponses > 80 then
        table.remove(PurchaseResponses, 1)
    end
end)

local function waitForRollResult(previousSerial, timeout)
    local deadline = os.clock() + timeout

    repeat
        if not State.AutoRoll then
            return nil
        end
        if RollSerial > previousSerial and LatestRoll then
            return LatestRoll
        end

        task.wait(0.05)
    until os.clock() >= deadline

    return nil
end

local function collectMatchingTargets(results)
    local targets = {}
    local seen = {}

    if not State.AutoBuy then
        return targets
    end

    for _, entry in ipairs(results) do
        if type(entry) == "table" then
            local pedestalName = entry.pedestalName
            local cardName = entry.cardName

            if type(pedestalName) == "string"
                and type(cardName) == "string"
                and not seen[pedestalName]
                and matchesBuyFilters(cardName) then

                seen[pedestalName] = true
                local card = getCard(cardName)

                table.insert(targets, {
                    pedestalName = pedestalName,
                    cardName = cardName,
                    rarity = card and card.rarity or "Unknown",
                    costCents = entry.costCents or (card and card.costCents),
                    detectedAt = os.clock()
                })
            end
        end
    end

    return targets
end

local function getPurchaseCostCents(target)
    local price = target and target.costCents
    if price == nil then
        local card = target and getCard(target.cardName)
        price = card and card.costCents
    end

    if price == nil then
        return nil
    end

    return tostring(price)
end

local function canAffordTarget(target)
    local priceCents = getPurchaseCostCents(target)
    if not priceCents then
        return false, "UnknownPrice"
    end

    local success, comparison = pcall(MoneyMath.Compare, getMoneyCents(), priceCents)
    if not success or type(comparison) ~= "number" then
        return false, "UnknownPrice"
    end

    return comparison >= 0, priceCents
end

local function findReadyPurchasePrompt(pedestalName, cardName, timeout)
    local deadline = os.clock() + timeout
    local displayName = "LocalRollingCardDisplay_" .. pedestalName

    repeat
        if not State.AutoBuy then
            return nil
        end

        local folder = Workspace:FindFirstChild("LocalCardRollerDisplays")
        local display = folder and folder:FindFirstChild(displayName)

        if display then
            local cardFound = display:GetAttribute("VfxCard") == cardName
            local purchasePrompt

            for _, descendant in ipairs(display:GetDescendants()) do
                if descendant:GetAttribute("VfxCard") == cardName then
                    cardFound = true
                end

                if descendant:IsA("ProximityPrompt") and descendant.Name == "PurchaseCardPrompt" then
                    purchasePrompt = descendant
                end
            end

            if cardFound and purchasePrompt and purchasePrompt.Parent and purchasePrompt.Enabled then
                return purchasePrompt
            end
        end

        task.wait(0.1)
    until os.clock() >= deadline

    return nil
end

local function waitForPurchaseResponse(pedestalName, cardName, previousSerial, timeout)
    local deadline = os.clock() + timeout

    repeat
        for _, item in ipairs(PurchaseResponses) do
            if item.serial > previousSerial then
                local data = item.data

                if data.pedestalName == pedestalName and (data.cardName == cardName or data.cardName == nil) then
                    return data
                end
            end
        end

        task.wait(0.05)
    until os.clock() >= deadline

    return nil
end

local function processMatchingTargets(targets)
    if not State.AutoBuy then
        return true
    end

    local index = 1
    while index <= #targets do
        if not State.AutoBuy then
            return true
        end

        local target = targets[index]
        if os.clock() - (tonumber(target.detectedAt) or os.clock()) > 45 then
            State.PurchaseFailures = State.PurchaseFailures + 1
            table.remove(targets, index)
            refreshUi()
            continue
        end

        if not matchesBuyFilters(target.cardName) then
            table.remove(targets, index)
            continue
        end

        local affordable, priceOrReason = canAffordTarget(target)
        if not affordable then
            table.remove(targets, index)
            if priceOrReason == "UnknownPrice" then
                State.UnpricedSkipped = State.UnpricedSkipped + 1
            else
                State.UnaffordableSkipped = State.UnaffordableSkipped + 1
            end
            refreshUi()
            continue
        end

        local prompt = findReadyPurchasePrompt(target.pedestalName, target.cardName, 20)
        if not prompt then
            if not State.AutoBuy then
                return true
            end
            State.PurchaseFailures = State.PurchaseFailures + 1
            refreshUi()
            return false, "Purchase prompt did not become ready for " .. target.cardName .. "."
        end

        if not State.AutoBuy then
            return true
        end

        local stillAffordable, currentPriceOrReason = canAffordTarget(target)
        if not stillAffordable then
            table.remove(targets, index)
            if currentPriceOrReason == "UnknownPrice" then
                State.UnpricedSkipped = State.UnpricedSkipped + 1
            else
                State.UnaffordableSkipped = State.UnaffordableSkipped + 1
            end
            refreshUi()
            continue
        end

        local previousSerial = PurchaseResponseSerial
        local blockedByFunds = false
        local activated, activationError = teleportAndTriggerPrompt(prompt, function()
            if not State.AutoBuy then
                return false
            end

            local affordableNow = canAffordTarget(target)
            if not affordableNow then
                blockedByFunds = true
                return false
            end

            return true
        end)

        if not activated then
            if blockedByFunds then
                table.remove(targets, index)
                State.UnaffordableSkipped = State.UnaffordableSkipped + 1
                refreshUi()
                continue
            end

            if not State.AutoBuy then
                return true
            end
            State.PurchaseFailures = State.PurchaseFailures + 1
            refreshUi()
            return false, "Could not activate purchase prompt: " .. tostring(activationError)
        end

        local response = waitForPurchaseResponse(target.pedestalName, target.cardName, previousSerial, 12)
        if not response then
            if not State.AutoBuy then
                return true
            end
            State.PurchaseFailures = State.PurchaseFailures + 1
            refreshUi()
            return false, "Purchase confirmation timed out for " .. target.cardName .. "."
        end

        if response.success == true then
            State.Purchases = State.Purchases + 1
            State.RarityPurchaseCounts[target.rarity] = (State.RarityPurchaseCounts[target.rarity] or 0) + 1
            table.remove(targets, index)
            refreshUi()
        elseif response.reason == "Expired" or response.reason == "Stolen" then
            State.PurchaseFailures = State.PurchaseFailures + 1
            table.remove(targets, index)
            refreshUi()
        elseif response.reason == "NotEnoughMoney" then
            State.UnaffordableSkipped = State.UnaffordableSkipped + 1
            table.remove(targets, index)
            refreshUi()
            continue
        else
            State.PurchaseFailures = State.PurchaseFailures + 1
            refreshUi()
            return false, "Purchase failed for " .. target.cardName .. ": " .. tostring(response.reason or "Unknown reason")
        end
    end

    return true
end

local function addPendingBuyTargets(targets)
    for _, target in ipairs(targets) do
        local exists = false
        for _, pending in ipairs(State.PendingBuyTargets) do
            if pending.pedestalName == target.pedestalName and pending.cardName == target.cardName then
                exists = true
                break
            end
        end
        if not exists then
            table.insert(State.PendingBuyTargets, target)
        end
    end
end

local function waitForCarryState(predicate, timeout)
    local deadline = os.clock() + timeout

    repeat
        if not State.CollectSell then
            return false
        end

        if predicate(getCarryCount(), getCarryKind()) then
            return true
        end

        task.wait(0.1)
    until os.clock() >= deadline

    return predicate(getCarryCount(), getCarryKind())
end

local function runCollectionStep()
    if not State.CollectSell then
        return true
    end

    local carryCount = getCarryCount()
    local carryKind = getCarryKind()

    if carryCount > 0 then
        if carryKind ~= "Cards" then
            return true
        end

        local sellPrompt = getBasePrompt("Sell")

        if not sellPrompt or not sellPrompt.Enabled then
            return true
        end

        local success, activationError = teleportAndTriggerPrompt(sellPrompt, function()
            return State.CollectSell
        end)

        if not success then
            if not State.CollectSell then
                return true
            end

            return false, "Sell action failed: " .. tostring(activationError)
        end

        local sold = waitForCarryState(function(count)
            return count <= 0
        end, 12)

        if not State.CollectSell then
            return true
        end

        if sold then
            State.SoldCards = State.SoldCards + carryCount
            refreshUi()
            return true
        end

        return false, "Sell prompt activated, but the carried-card count did not clear."
    end

    local trayPrompt = getBasePrompt("Tray")

    if not trayPrompt or not trayPrompt.Enabled then
        return true
    end

    local base = getOwnBase()
    local previousTrayCount = base and (tonumber(base:GetAttribute("TrayCount")) or 0) or 0

    local success, activationError = teleportAndTriggerPrompt(trayPrompt, function()
        return State.CollectSell
    end)

    if not success then
        if not State.CollectSell then
            return true
        end

        return false, "Collection action failed: " .. tostring(activationError)
    end

    local collected = waitForCarryState(function(count)
        return count > 0
    end, 12)

    if not State.CollectSell then
        return true
    end

    if collected then
        State.CollectedCards = State.CollectedCards + getCarryCount()
        refreshUi()
        return true
    end

    local currentTrayCount = base and (tonumber(base:GetAttribute("TrayCount")) or 0) or 0

    if currentTrayCount < previousTrayCount then
        return true
    end

    return false, "Collection prompt activated, but no carried cards were detected."
end

local function startCollectionWorker()
    if State.CollectionWorkerRunning then
        return
    end

    State.CollectionWorkerRunning = true

    task.spawn(function()
        while State.CollectSell do
            local success, stepSuccess = pcall(runCollectionStep)

            if not success then
                State.CollectionFailures = State.CollectionFailures + 1
                refreshUi()
                task.wait(1.5)
            elseif not stepSuccess then
                State.CollectionFailures = State.CollectionFailures + 1
                refreshUi()
                task.wait(1.5)
            else
                task.wait(0.35)
            end
        end

        State.CollectionWorkerRunning = false
        refreshUi()

        if State.CollectSell then
            startCollectionWorker()
        end
    end)
end

local function runOneRoll()
    if not State.AutoRoll then
        return true
    end

    if State.AutoBuy and #State.PendingBuyTargets > 0 then
        local processed, processError = processMatchingTargets(State.PendingBuyTargets)
        if not processed then
            return false, processError
        end
    end

    local leverPrompt = waitForLeverReady(25, true)

    if not State.AutoRoll then
        return true
    end

    if not leverPrompt then
        return false, "Roller lever did not become ready."
    end

    local previousSerial = RollSerial
    local activated, activationError = teleportAndTriggerPrompt(leverPrompt, function()
        return State.AutoRoll
    end)

    if not activated then
        if not State.AutoRoll then
            return true
        end

        return false, "Could not activate roller: " .. tostring(activationError)
    end

    local roll = waitForRollResult(previousSerial, 18)

    if not roll then
        if not State.AutoRoll then
            return true
        end
        return false, "No roll result was received."
    end

    State.Rolls = State.Rolls + 1
    refreshUi()

    local targets = collectMatchingTargets(roll.results)
    if #targets > 0 then
        addPendingBuyTargets(targets)
    end

    if State.AutoBuy and #State.PendingBuyTargets > 0 then
        local processed, processError = processMatchingTargets(State.PendingBuyTargets)
        if not processed then
            return false, processError
        end
    end

    if not State.AutoRoll then
        return true
    end

    local ready = waitForLeverReady(25, true)

    if not State.AutoRoll then
        return true
    end

    if not ready then
        return false, "Roller did not unlock after the result."
    end

    if State.ExtraDelay > 0 then
        task.wait(State.ExtraDelay)
    end

    return true
end

local function startWorker()
    if State.WorkerRunning then
        return
    end

    State.WorkerRunning = true

    task.spawn(function()
        while State.AutoRoll do
            if State.MaxRolls > 0 and State.Rolls >= State.MaxRolls then
                disableAutoRoll()
                break
            end

            local success, cycleSuccess = pcall(runOneRoll)

            if not success or not cycleSuccess then
                State.RollFailures = State.RollFailures + 1
                State.AutoRollRetryCount = State.AutoRollRetryCount + 1
                local delay = math.min(1.5 * (2 ^ math.min(State.AutoRollRetryCount - 1, 4)), 24)
                refreshUi()
                task.wait(delay)
            else
                State.AutoRollRetryCount = 0
            end

            if State.MaxRolls > 0 and State.Rolls >= State.MaxRolls then
                disableAutoRoll()
                break
            end
        end

        State.WorkerRunning = false
        refreshUi()

        if State.AutoRoll then
            startWorker()
        end
    end)
end

local initialStatsSuccess, initialStatistics = pcall(buildStatisticsText)
if not initialStatsSuccess or type(initialStatistics) ~= "table" then
    initialStatistics = {}
end

StatsParagraphs.Session = StatsTab:Paragraph({Title = "Session & Resources", Desc = initialStatistics.Session or "Statistics are initializing."})
StatsParagraphs.Roller = StatsTab:Paragraph({Title = "Roll Statistics", Desc = initialStatistics.Roller or "Statistics are initializing."})
StatsParagraphs.Purchases = StatsTab:Paragraph({Title = "Auto Buy Statistics", Desc = initialStatistics.Purchases or "Statistics are initializing."})
StatsParagraphs.Progress = StatsTab:Paragraph({Title = "Collection & Upgrades", Desc = initialStatistics.Progress or "Statistics are initializing."})
StatsParagraphs.Reliability = StatsTab:Paragraph({Title = "Rewards & Reliability", Desc = initialStatistics.Reliability or "Statistics are initializing."})

StatsTab:Button({
    Title = "Refresh Statistics",
    Callback = function()
        refreshStatistics()
    end
})

refreshStatistics()

AutoRollToggle = RollTab:Toggle({
    Title = "Auto Roll",
    Desc = "Continuously roll. Pauses when Auto Buy detects a matching card.",
    Value = false,
    Callback = function(value)
        if State.SyncingRollToggle then
            return
        end

        if value and not State.AutoRoll then
            State.Rolls = 0
        end

        State.AutoRoll = value

        if value then
            refreshUi()
            startWorker()
        end
    end
})

RollTab:Section({Title = "Roll Settings"})

RollTab:Slider({
    Title = "Max Rolls",
    Desc = "Set to 0 for unlimited rolls.",
    Step = 1,
    Value = {Min = 0, Max = 1000, Default = 0},
    Callback = function(value)
        State.MaxRolls = math.max(0, math.floor(tonumber(value) or 0))
        refreshUi()
    end
})

RollTab:Slider({
    Title = "Extra Delay",
    Desc = "Additional delay between completed rolls.",
    Step = 0.05,
    Value = {Min = 0, Max = 3, Default = 0.25},
    Callback = function(value)
        State.ExtraDelay = math.clamp(tonumber(value) or 0.25, 0, 3)
    end
})

RollTab:Section({Title = "Collection"})

RollTab:Toggle({
    Title = "Collect Cards And Sell",
    Desc = "Automatically collect cards from the Collection Bin and sell carried cards.",
    Value = false,
    Callback = function(value)
        State.CollectSell = value

        if value then
            startCollectionWorker()
        end

        refreshUi()
    end
})

BuyTab:Section({Title = "Purchase Rules"})

BuyTab:Toggle({
    Title = "Auto Buy",
    Desc = "Automatically purchase cards matching your optional filters.",
    Value = false,
    Callback = function(value)
        State.AutoBuy = value

        refreshUi()
    end
})

BuyTab:Dropdown({
    Title = "Target Rarity",
    Desc = "Optional filter. Empty means all rarities.",
    Values = Rarities,
    Value = {},
    Multi = true,
    AllowNone = true,
    Callback = function(value)
        State.SelectedRarities = normalizeSelection(value)
        refreshUi()
    end
})

BuyTab:Dropdown({
    Title = "Target Card Name",
    Desc = "Search and select specific cards. Empty means all card names.",
    Values = CardNames,
    Value = {},
    Multi = true,
    AllowNone = true,
    SearchBarEnabled = true,
    Callback = function(value)
        State.SelectedCardNames = normalizeSelection(value)
        refreshUi()
    end
})

UpgradeTab:Section({
    Title = "Roller Upgrades"
})

BoardLevelsParagraph = UpgradeTab:Paragraph({
    Title = "Current Upgrade Levels",
    Desc = "Loading..."
})

FloorDropdown = UpgradeTab:Dropdown({
    Title = "Select Floor",
    Desc = "Choose the floor for Scan Speed and Card Yield.",
    Values = getFloorValues(getFloorModels()),
    Value = tostring(State.SelectedFloor),
    Callback = function(value)
        local floorNumber = tonumber(value)

        if floorNumber then
            State.SelectedFloor = floorNumber
        end
    end
})

UpgradeTab:Button({
    Title = "Refresh Floors And Levels",
    Desc = "Reload available floors and current board upgrade levels.",
    Callback = function()
        refreshFloorDropdown()
    end
})

UpgradeTab:Toggle({
    Title = "Auto Card Luck",
    Desc = "Automatically upgrades Card Luck. Retries failures and stays enabled.",
    Value = false,
    Callback = function(value)
        State.AutoLuck = value == true
        BoardUpgradeRetryAt.Luck = 0
        BoardUpgradeRetryCount.Luck = 0

        if value then
            startUpgradeWorker()
        end

        refreshUi()
    end
})

UpgradeTab:Toggle({
    Title = "Auto Rolling Pedestals",
    Desc = "Automatically upgrades Rolling Pedestals until the maximum level. Retries failures.",
    Value = false,
    Callback = function(value)
        State.AutoPedestals = value == true
        BoardUpgradeRetryAt.Pedestals = 0
        BoardUpgradeRetryCount.Pedestals = 0

        if value then
            startUpgradeWorker()
        end

        refreshUi()
    end
})

UpgradeTab:Toggle({
    Title = "Auto Scan Speed",
    Desc = "Automatically upgrades Scan Speed on the selected floor. Retries failures.",
    Value = false,
    Callback = function(value)
        State.AutoScanSpeed = value == true
        BoardUpgradeRetryAt.ScanSpeed = 0
        BoardUpgradeRetryCount.ScanSpeed = 0

        if value then
            startUpgradeWorker()
        end

        refreshUi()
    end
})

UpgradeTab:Toggle({
    Title = "Auto Card Yield",
    Desc = "Automatically upgrades Card Yield on the selected floor. Retries failures.",
    Value = false,
    Callback = function(value)
        State.AutoScanYield = value == true
        BoardUpgradeRetryAt.ScanYield = 0
        BoardUpgradeRetryCount.ScanYield = 0

        if value then
            startUpgradeWorker()
        end

        refreshUi()
    end
})

UpgradeTab:Section({
    Title = "Card And Floor Upgrades"
})

UpgradeTab:Dropdown({
    Title = "Upgrade Amount",
    Desc = "Choose how many levels to upgrade each placed card.",
    Values = {"1", "10"},
    Value = "1",
    AllowNone = false,
    Callback = function(value)
        local amount = tonumber(value)

        if amount == 1 or amount == 10 then
            State.UpgradeAmount = amount
        end
    end
})

UpgradeTab:Toggle({
    Title = "Auto Upgrade Cards",
    Desc = "Repeatedly upgrades every placed card across your unlocked floors.",
    Value = false,
    Callback = function(value)
        State.AutoUpgradeCards = value

        if value then
            startUpgradeWorker()
        end

        refreshUi()
    end
})

UpgradeTab:Toggle({
    Title = "Unlock Card Slot",
    Desc = "Automatically buys locked card slots on your unlocked floors.",
    Value = false,
    Callback = function(value)
        State.UnlockCardSlot = value

        if value then
            startUpgradeWorker()
        end

        refreshUi()
    end
})

UpgradeTab:Toggle({
    Title = "Auto Unlock Floor",
    Desc = "Automatically unlocks the next floor when all top-floor slots are unlocked. Does not teleport.",
    Value = false,
    Callback = function(value)
        State.AutoUnlockFloor = value

        if value then
            startUpgradeWorker()
        end

        refreshUi()
    end
})

RewardsTab:Toggle({
    Title = "Auto Claim Quest",
    Desc = "Claims completed, unclaimed Daily and Weekly quest rewards.",
    Value = false,
    Callback = function(value)
        State.AutoClaimQuest = value
        QuestRetryAt = 0
        QuestRetryCount = 0

        if value then
            startRewardsWorker()
        end

        refreshUi()
    end
})

RewardsTab:Toggle({
    Title = "Auto Claim Daily Rewards",
    Desc = "Checks the game's daily reward timer and claims only when ready.",
    Value = false,
    Callback = function(value)
        State.AutoClaimDaily = value
        DailyRetryAt = 0
        DailyRetryCount = 0

        if value then
            startRewardsWorker()
        end

        refreshUi()
    end
})

refreshFloorDropdown()
refreshUi()

task.spawn(function()
    while true do
        task.wait(1)
        refreshUi()
        refreshStatistics()
    end
end)
