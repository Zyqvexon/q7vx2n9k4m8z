local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/download/1.6.66/main.lua"))()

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

local Rarities = CardMetadata.Rarities or {}
local MaxFloors = tonumber(EconomyConfig.MaxFloorNumber) or 15
local SlotsPerFloor = tonumber(EconomyConfig.CardSlotsPerFloor) or 7

local Window = WindUI:CreateWindow({
    Title = "Custom Roller",
    Author = "By Ovei",
    Folder = "OveiCustomRoller",
    ToggleKey = Enum.KeyCode.RightControl
})

local RollTab = Window:Tab({Title = "Auto Roll", Icon = "refresh-cw"})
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
    Purchases = 0,
    QuestClaims = 0,
    DailyClaims = 0,
    WorkerRunning = false,
    CollectionWorkerRunning = false,
    UpgradeWorkerRunning = false,
    RewardsWorkerRunning = false,
    SyncingRollToggle = false,
    UpgradeStatus = "Idle",
    BoardUpgradeStatus = "Idle",
    QuestStatus = "Idle",
    DailyStatus = "Idle"
}

local StatusText = "Idle"
local StatusParagraph
local BuyStatusParagraph
local UpgradeStatusParagraph
local BoardLevelsParagraph
local BoardAutomationParagraph
local FloorDropdown
local RewardsStatusParagraph
local StatsParagraph
local AutoRollToggle
local getBoardLevelsText
local getBoardAutomationText

local RollSerial = 0
local LatestRoll
local PurchaseResponseSerial = 0
local PurchaseResponses = {}

local LockOwner = "OveiCustomRoller"
local UpgradeLockOwner = "OveiUpgradeAutomation"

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

for _, card in pairs(CardMetadata.Cards or {}) do
    if type(card) == "table" and type(card.name) == "string" and not CardByName[card.name] then
        CardByName[card.name] = card
        table.insert(CardNames, card.name)
    end
end

table.sort(CardNames)

local function notify(message)
    pcall(function()
        WindUI:Notify({
            Title = "Custom Roller",
            Content = tostring(message),
            Duration = 4
        })
    end)
end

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

local function formatSelection(selection, values, emptyText)
    local selected = {}

    for _, value in ipairs(values) do
        if selection[value] then
            table.insert(selected, value)
        end
    end

    if #selected == 0 then
        return emptyText
    end

    local displayed = {}

    for index = 1, math.min(#selected, 4) do
        table.insert(displayed, selected[index])
    end

    local result = table.concat(displayed, ", ")

    if #selected > 4 then
        result = result .. " +" .. tostring(#selected - 4) .. " more"
    end

    return result
end

local function getSelectedRarityText()
    return formatSelection(State.SelectedRarities, Rarities, "All rarities")
end

local function getSelectedCardNameText()
    return formatSelection(State.SelectedCardNames, CardNames, "All cards")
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

local function getUpgradeToggleText(value)
    return value and "Enabled" or "Disabled"
end

local function refreshUi()
    if StatusParagraph then
        pcall(function()
            StatusParagraph:SetDesc(StatusText)
        end)
    end

    if BuyStatusParagraph then
        pcall(function()
            BuyStatusParagraph:SetDesc(
                "Auto Buy: " .. (State.AutoBuy and "Enabled" or "Disabled") ..
                "\nTarget Rarities: " .. getSelectedRarityText() ..
                "\nTarget Cards: " .. getSelectedCardNameText() ..
                "\n\n" .. StatusText
            )
        end)
    end

    if UpgradeStatusParagraph then
        pcall(function()
            UpgradeStatusParagraph:SetDesc(
                "Auto Upgrade Cards: " .. getUpgradeToggleText(State.AutoUpgradeCards) ..
                "\nUnlock Card Slot: " .. getUpgradeToggleText(State.UnlockCardSlot) ..
                "\nAuto Unlock Floor: " .. getUpgradeToggleText(State.AutoUnlockFloor) ..
                "\nUpgrade Amount: +" .. tostring(State.UpgradeAmount) ..
                "\n\n" .. State.UpgradeStatus
            )
        end)
    end

    if BoardLevelsParagraph and getBoardLevelsText then
        pcall(function()
            BoardLevelsParagraph:SetDesc(getBoardLevelsText())
        end)
    end

    if BoardAutomationParagraph and getBoardAutomationText then
        pcall(function()
            BoardAutomationParagraph:SetDesc(getBoardAutomationText())
        end)
    end

    if RewardsStatusParagraph then
        pcall(function()
            RewardsStatusParagraph:SetDesc(
                "Auto Claim Quest: " .. getUpgradeToggleText(State.AutoClaimQuest) ..
                "\nAuto Claim Daily Rewards: " .. getUpgradeToggleText(State.AutoClaimDaily) ..
                "\nQuest Claims: " .. tostring(State.QuestClaims) ..
                "\nDaily Claims: " .. tostring(State.DailyClaims) ..
                "\n\nQuest Status: " .. State.QuestStatus ..
                "\nDaily Reward Status: " .. State.DailyStatus
            )
        end)
    end

    if StatsParagraph then
        pcall(function()
            StatsParagraph:SetDesc(
                "Completed Rolls: " .. tostring(State.Rolls) ..
                "\nSuccessful Purchases: " .. tostring(State.Purchases) ..
                "\nAuto Roll: " .. (State.AutoRoll and "Running" or "Stopped") ..
                "\nAuto Buy: " .. getUpgradeToggleText(State.AutoBuy) ..
                "\nCollect Cards And Sell: " .. getUpgradeToggleText(State.CollectSell) ..
                "\nAuto Upgrade Cards: " .. getUpgradeToggleText(State.AutoUpgradeCards) ..
                "\nUnlock Card Slot: " .. getUpgradeToggleText(State.UnlockCardSlot) ..
                "\nAuto Unlock Floor: " .. getUpgradeToggleText(State.AutoUnlockFloor) ..
                "\nAuto Card Luck: " .. getUpgradeToggleText(State.AutoLuck) ..
                "\nAuto Rolling Pedestals: " .. getUpgradeToggleText(State.AutoPedestals) ..
                "\nAuto Scan Speed: " .. getUpgradeToggleText(State.AutoScanSpeed) ..
                "\nAuto Card Yield: " .. getUpgradeToggleText(State.AutoScanYield) ..
                "\nAuto Claim Quest: " .. getUpgradeToggleText(State.AutoClaimQuest) ..
                "\nAuto Claim Daily Rewards: " .. getUpgradeToggleText(State.AutoClaimDaily)
            )
        end)
    end
end

local function setStatus(message)
    StatusText = tostring(message)
    refreshUi()
end

local function setUpgradeStatus(message)
    State.UpgradeStatus = tostring(message)
    refreshUi()
end

local function setQuestStatus(message)
    State.QuestStatus = tostring(message)
    refreshUi()
end

local function setDailyStatus(message)
    State.DailyStatus = tostring(message)
    refreshUi()
end

StatusParagraph = RollTab:Paragraph({Title = "Status", Desc = "Idle"})
BuyStatusParagraph = BuyTab:Paragraph({
    Title = "Purchase Status",
    Desc = "Auto Buy: Disabled\nTarget Rarities: All rarities\nTarget Cards: All cards"
})
UpgradeStatusParagraph = UpgradeTab:Paragraph({Title = "Upgrade Status", Desc = "Idle"})
RewardsStatusParagraph = RewardsTab:Paragraph({Title = "Rewards Status", Desc = "Idle"})
StatsParagraph = StatsTab:Paragraph({Title = "Session Statistics", Desc = "Completed Rolls: 0\nSuccessful Purchases: 0"})

local function setRollToggle(value)
    if not AutoRollToggle then
        return
    end

    State.SyncingRollToggle = true
    pcall(function()
        AutoRollToggle:Set(value)
    end)
    State.SyncingRollToggle = false
end

local function disableAutoRoll(message)
    State.AutoRoll = false
    setRollToggle(false)
    setStatus(message)
    notify(message)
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

getBoardAutomationText = function()
    return "Card Luck: " .. (State.AutoLuck and "Running" or "Stopped") ..
        "\nRolling Pedestals: " .. (State.AutoPedestals and "Running" or "Stopped") ..
        "\nScan Speed: " .. (State.AutoScanSpeed and "Running" or "Stopped") ..
        "\nCard Yield: " .. (State.AutoScanYield and "Running" or "Stopped") ..
        "\nSelected Floor: " .. tostring(State.SelectedFloor) ..
        "\nStatus: " .. tostring(State.BoardUpgradeStatus)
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

    State.BoardUpgradeStatus = "Floor list refreshed. " .. tostring(#values) .. " floor option(s) available."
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

local function teleportAndTriggerPrompt(prompt, canProceed)
    local function allowed()
        if type(canProceed) ~= "function" then
            return true
        end

        local success, result = pcall(canProceed)
        return success and result == true
    end

    local lockStarted = os.clock()

    while shared.OveiTeleportBusy do
        if not allowed() then
            return false, "Cancelled."
        end

        if os.clock() - lockStarted >= 15 then
            return false, "Shared teleport lock timed out."
        end

        task.wait(0.1)
    end

    if not allowed() then
        return false, "Cancelled."
    end

    shared.OveiTeleportBusy = true
    shared.OveiTeleportOwner = LockOwner
    shared.OveiTeleportStarted = os.clock()

    local root
    local originalCFrame

    local success, result = xpcall(function()
        if not allowed() then
            error("Action cancelled.")
        end

        if not prompt or not prompt.Parent or not prompt.Enabled then
            error("The prompt is not ready.")
        end

        local character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
        root = character:FindFirstChild("HumanoidRootPart")

        if not root then
            root = character:WaitForChild("HumanoidRootPart", 6)
        end

        if not root then
            error("HumanoidRootPart was not found.")
        end

        local position = getPromptPosition(prompt)

        if not position then
            error("Prompt position could not be found.")
        end

        originalCFrame = root.CFrame
        root.CFrame = CFrame.lookAt(position + Vector3.new(0, 1, 2.5), position)
        task.wait(0.15)

        if not allowed() then
            error("Action cancelled.")
        end

        local activated, activationError = triggerPrompt(prompt)

        if not activated then
            error(activationError or "Prompt activation failed.")
        end

        task.wait(0.12)
    end, debug.traceback)

    if originalCFrame and root and root.Parent then
        pcall(function()
            root.CFrame = originalCFrame
        end)
    end

    if shared.OveiTeleportOwner == LockOwner then
        shared.OveiTeleportBusy = false
        shared.OveiTeleportOwner = nil
        shared.OveiTeleportStarted = nil
    end

    if not success then
        return false, result
    end

    return true
end

local function getMaxFloorUnlocked()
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

local function getMoneyCents()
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

    setUpgradeStatus(tostring(message) .. "\nRetrying in " .. string.format("%.1f", delay) .. " seconds.")
end

local function markUpgradeMoneyBlocked(key, message)
    UpgradeMoneyBlocked[key] = true
    UpgradeRetryState[key] = nil
    setUpgradeStatus(tostring(message) .. "\nWaiting for more money.")
end

local function invokeAtSlot(actionName, floorNumber, slotIndex, amount, canProceed)
    local function allowed()
        if type(canProceed) ~= "function" then
            return true
        end

        local success, result = pcall(canProceed)
        return success and result == true
    end

    local lockStarted = os.clock()

    while shared.OveiTeleportBusy do
        if not allowed() then
            return nil, "Cancelled."
        end

        if os.clock() - lockStarted >= 15 then
            return nil, "Shared teleport lock timed out."
        end

        task.wait(0.1)
    end

    if not allowed() then
        return nil, "Cancelled."
    end

    shared.OveiTeleportBusy = true
    shared.OveiTeleportOwner = UpgradeLockOwner
    shared.OveiTeleportStarted = os.clock()

    local root
    local originalCFrame

    local success, result = xpcall(function()
        if not allowed() then
            error("Action cancelled.")
        end

        local base = getOwnBase()
        local slot = getSlotModel(base, floorNumber, slotIndex)

        if not slot or not slot.Parent then
            error("Card slot was not found.")
        end

        local position = getSlotPosition(slot)

        if not position then
            error("Card slot position could not be found.")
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

        if not allowed() then
            error("Action cancelled.")
        end

        local response

        if actionName == "UpgradeCard" then
            response = BaseAction:InvokeServer("UpgradeCard", floorNumber, slotIndex, amount)
        elseif actionName == "BuySlot" then
            response = BaseAction:InvokeServer("BuySlot", floorNumber, slotIndex)
        else
            error("Unsupported slot action.")
        end

        if type(response) ~= "table" then
            error("The server returned an invalid response.")
        end

        return response
    end, debug.traceback)

    if originalCFrame and root and root.Parent then
        pcall(function()
            root.CFrame = originalCFrame
        end)
    end

    if shared.OveiTeleportOwner == UpgradeLockOwner then
        shared.OveiTeleportBusy = false
        shared.OveiTeleportOwner = nil
        shared.OveiTeleportStarted = nil
    end

    if not success then
        return nil, result
    end

    return result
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

    local price = getCardUpgradeCost(card, currentLevel, amount)

    if not price then
        return false
    end

    local actionKey = table.concat({"UpgradeCard", floorNumber, slotIndex, cardName, currentLevel, amount}, ":")

    if not canAttemptUpgrade(actionKey) then
        return false
    end

    local compareSuccess, comparison = pcall(MoneyMath.Compare, getMoneyCents(), price)

    if not compareSuccess or comparison < 0 then
        markUpgradeMoneyBlocked(actionKey, "Not enough money to upgrade " .. cardName .. ".")
        return false
    end

    setUpgradeStatus(
        "Upgrading " .. cardName .. " on Floor " .. tostring(floorNumber) ..
        ", Slot " .. tostring(slotIndex) .. " by +" .. tostring(amount) .. "."
    )

    local response, invokeError = invokeAtSlot("UpgradeCard", floorNumber, slotIndex, amount, function()
        return State.AutoUpgradeCards
    end)

    if response and response.success == true then
        clearUpgradeRetry(actionKey)
        CardSuccessGuards[slotGuardKey] = {level = currentLevel, expires = os.clock() + 8}
        setUpgradeStatus("Upgraded " .. cardName .. " on Floor " .. tostring(floorNumber) .. ", Slot " .. tostring(slotIndex) .. ".")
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
        setUpgradeStatus("Waiting for your base to load.")
        return
    end

    local foundCards = 0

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
                    foundCards = foundCards + 1
                    processCardUpgradeSlot(floorNumber, slotIndex, slot)
                end
            end
        end
    end

    if foundCards == 0 then
        setUpgradeStatus("No placed cards found. Waiting for cards to be placed.")
    end
end

local function processSlotUnlockPass()
    if not State.UnlockCardSlot then
        return
    end

    local base = getOwnBase()

    if not base then
        setUpgradeStatus("Waiting for your base to load.")
        return
    end

    local foundLockedSlot = false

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
                    foundLockedSlot = true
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

                    if not compareSuccess or comparison < 0 then
                        markUpgradeMoneyBlocked(actionKey, "Not enough money to unlock a slot on Floor " .. tostring(floorNumber) .. ".")
                        break
                    end

                    setUpgradeStatus("Unlocking Card Slot " .. tostring(slotIndex) .. " on Floor " .. tostring(floorNumber) .. ".")

                    local response, invokeError = invokeAtSlot("BuySlot", floorNumber, slotIndex, nil, function()
                        return State.UnlockCardSlot
                    end)

                    if response and response.success == true then
                        clearUpgradeRetry(actionKey)
                        SlotSuccessGuards[slotGuardKey] = {expires = os.clock() + 15}
                        setUpgradeStatus("Unlocked Card Slot " .. tostring(slotIndex) .. " on Floor " .. tostring(floorNumber) .. ".")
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

    if not foundLockedSlot then
        setUpgradeStatus("All card slots on your unlocked floors are unlocked. Waiting for another floor.")
    end
end

local function processFloorUnlock()
    if not State.AutoUnlockFloor then
        return
    end

    local base = getOwnBase()

    if not base then
        setUpgradeStatus("Waiting for your base to load.")
        return
    end

    local currentFloor = getMaxFloorUnlocked()
    local nextFloor = currentFloor + 1

    if nextFloor > MaxFloors then
        setUpgradeStatus("All floors are unlocked. Auto Unlock Floor remains enabled.")
        return
    end

    local unlockedCount = countUnlockedSlots(base, currentFloor)

    if unlockedCount < SlotsPerFloor then
        setUpgradeStatus(
            "Unlock all card slots on Floor " .. tostring(currentFloor) ..
            " before unlocking the next floor. Slots: " .. tostring(unlockedCount) .. "/" .. tostring(SlotsPerFloor)
        )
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

    if not compareSuccess or comparison < 0 then
        markUpgradeMoneyBlocked(actionKey, "Not enough money to unlock Floor " .. tostring(nextFloor) .. ".")
        return
    end

    setUpgradeStatus("Unlocking Floor " .. tostring(nextFloor) .. ".")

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
                setUpgradeStatus("Successfully unlocked Floor " .. tostring(nextFloor) .. ".")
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
    end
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

local function setBoardUpgradeStatus(message)
    State.BoardUpgradeStatus = tostring(message)
    refreshUi()
end

local function boardUpgradeRetry(key, message, fixedDelay)
    BoardUpgradeRetryCount[key] = (BoardUpgradeRetryCount[key] or 0) + 1
    local attempts = BoardUpgradeRetryCount[key]
    local delay = fixedDelay or math.min(2 * (2 ^ math.min(attempts - 1, 4)), 30)
    BoardUpgradeRetryAt[key] = os.clock() + delay

    setBoardUpgradeStatus(
        tostring(message) .. "\nRetrying in " .. tostring(delay) .. " seconds."
    )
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
            setBoardUpgradeStatus("Selected Floor " .. tostring(floorNumber) .. " is unavailable. Refresh the floor list.")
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
        setBoardUpgradeStatus(getBoardUpgradeName(key) .. " is already at maximum level. Automation remains enabled.")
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

    setBoardUpgradeStatus("Upgrading " .. getBoardUpgradeName(key) ..
        (floorModel and " on Floor " .. tostring(floorNumber) or "") .. ".")

    local requestSuccess, response = pcall(function()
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
            setBoardUpgradeStatus(getBoardUpgradeName(key) .. " upgraded to level " .. tostring(updatedLevel) .. ".")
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
                local success, errorMessage = pcall(processCardUpgradePass)

                if not success then
                    setUpgradeStatus("Auto Upgrade Cards error: " .. tostring(errorMessage) .. "\nRetrying automatically.")
                    task.wait(1.5)
                end
            end

            if State.UnlockCardSlot then
                local success, errorMessage = pcall(processSlotUnlockPass)

                if not success then
                    setUpgradeStatus("Unlock Card Slot error: " .. tostring(errorMessage) .. "\nRetrying automatically.")
                    task.wait(1.5)
                end
            end

            if State.AutoUnlockFloor then
                local success, errorMessage = pcall(processFloorUnlock)

                if not success then
                    setUpgradeStatus("Auto Unlock Floor error: " .. tostring(errorMessage) .. "\nRetrying automatically.")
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
        setQuestStatus("Waiting for player data to load.")
        return
    end

    if os.clock() < QuestRetryAt then
        return
    end

    local questState, dataError = requestQuestData()

    if not questState then
        QuestRetryCount = QuestRetryCount + 1
        local delay = math.min(2 ^ math.min(QuestRetryCount, 5), 30)
        QuestRetryAt = os.clock() + delay
        setQuestStatus("Could not read quest progress: " .. tostring(dataError) .. "\nRetrying in " .. tostring(delay) .. " seconds.")
        return
    end

    QuestRetryCount = 0
    QuestRetryAt = 0

    local readyCount = 0
    local claimedCount = 0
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

                    readyCount = readyCount + 1
                    local guardKey = tostring(tabName) .. ":" .. tostring(quest.Id)
                    local guardUntil = QuestClaimGuards[guardKey]

                    if not guardUntil or os.clock() >= guardUntil then
                        local callSuccess, response = claimQuest(tabName, quest.Id)

                        if callSuccess and type(response) == "table" and response.success == true then
                            QuestClaimGuards[guardKey] = os.clock() + 8
                            claimedCount = claimedCount + 1
                            State.QuestClaims = State.QuestClaims + 1
                            setQuestStatus("Claimed " .. tostring(tabName) .. " quest: " .. tostring(quest.Id) .. ".")
                            task.wait(0.2)
                        elseif callSuccess and type(response) == "table" and response.reason == "AlreadyClaimed" then
                            QuestClaimGuards[guardKey] = os.clock() + 8
                        else
                            local reason = callSuccess and getResponseReason(response, "ClaimQuest was rejected.") or response
                            QuestRetryCount = QuestRetryCount + 1
                            local delay = math.min(2 * (2 ^ math.min(QuestRetryCount - 1, 4)), 30)
                            QuestRetryAt = os.clock() + delay
                            setQuestStatus("Quest claim failed for " .. tostring(quest.Id) .. ": " .. tostring(reason or "Unknown error") .. "\nRetrying in " .. tostring(delay) .. " seconds.")
                            return
                        end
                    end
                end
            end
        end
    end

    if claimedCount > 0 then
        setQuestStatus("Claimed " .. tostring(claimedCount) .. " quest reward(s). Continuing to monitor Daily and Weekly quests.")
    elseif readyCount == 0 then
        setQuestStatus("No completed unclaimed Daily or Weekly quests. Monitoring progress.")
    else
        setQuestStatus("Completed quest rewards are waiting for confirmation. Checking again shortly.")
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
        setDailyStatus("Waiting for player data to load.")
        return
    end

    if os.clock() < DailyRetryAt then
        return
    end

    local daily, responseReceivedAt, dataError = requestRewardData()

    if not daily then
        DailyRetryCount = DailyRetryCount + 1
        local delay = math.min(2 * (2 ^ math.min(DailyRetryCount - 1, 4)), 30)
        DailyRetryAt = os.clock() + delay
        setDailyStatus("Could not read daily reward data: " .. tostring(dataError) .. "\nRetrying in " .. tostring(delay) .. " seconds.")
        return
    end

    local nextAt = tonumber(daily.NextAt)
    local serverTime = tonumber(daily.ServerTime)

    if not nextAt or not serverTime or not responseReceivedAt then
        DailyRetryAt = os.clock() + 5
        setDailyStatus("Daily reward timer data is incomplete. Checking again shortly.")
        return
    end

    DailyRetryCount = 0

    local serverOffset = serverTime - responseReceivedAt
    local serverNow = os.clock() + serverOffset
    local remaining = nextAt - serverNow
    local dayNumber = tonumber(daily.Day)
    local dayKey = tostring(daily.Day or "unknown")
    local currentDayReward = type(daily.Rewards) == "table" and dayNumber and daily.Rewards[dayNumber] or nil

    if type(currentDayReward) == "table" and currentDayReward.Claimed == true then
        DailyClaimGuardDay = dayKey
        DailyClaimGuardAt = os.clock()
        DailyRetryAt = os.clock() + 15
        setDailyStatus("Today's daily reward is already marked as claimed. Waiting for the next reward window.")
        return
    end

    if remaining > 0 then
        DailyRetryAt = os.clock() + math.clamp(remaining, 3, 30)
        setDailyStatus("Next daily reward in " .. tostring(math.ceil(remaining)) .. " seconds.")
        return
    end

    if dayKey == tostring(DailyClaimGuardDay or "") and os.clock() - DailyClaimGuardAt < 45 then
        DailyRetryAt = os.clock() + 5
        setDailyStatus("Daily reward claim was sent. Waiting for the reward state to refresh.")
        return
    end

    local callSuccess, response = pcall(function()
        return BaseAction:InvokeServer("ClaimDaily")
    end)

    if callSuccess and type(response) == "table" and response.success == true then
        State.DailyClaims = State.DailyClaims + 1
        DailyClaimGuardDay = dayKey
        DailyClaimGuardAt = os.clock()
        DailyRetryAt = os.clock() + 8
        setDailyStatus("Daily reward claimed successfully.")
        return
    end

    local reason = callSuccess and getResponseReason(response, "ClaimDaily was rejected.") or response

    if reason == "AlreadyClaimed" then
        DailyClaimGuardDay = dayKey
        DailyClaimGuardAt = os.clock()
        DailyRetryAt = os.clock() + 15
        setDailyStatus("The server reports today's daily reward is already claimed. Refreshing reward state.")
    elseif reason == "NotReady" then
        DailyRetryAt = os.clock() + 5
        setDailyStatus("The server reports the daily reward is not ready yet. Rechecking shortly.")
    else
        DailyRetryCount = DailyRetryCount + 1
        local delay = math.min(3 * (2 ^ math.min(DailyRetryCount - 1, 4)), 30)
        DailyRetryAt = os.clock() + delay
        setDailyStatus("Daily reward claim failed: " .. tostring(reason or "Unknown error") .. "\nRetrying in " .. tostring(delay) .. " seconds.")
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
                local success, errorMessage = pcall(processQuestClaims)

                if not success then
                    QuestRetryCount = QuestRetryCount + 1
                    local delay = math.min(2 * (2 ^ math.min(QuestRetryCount - 1, 4)), 30)
                    QuestRetryAt = os.clock() + delay
                    setQuestStatus("Automation error: " .. tostring(errorMessage) .. "\nRetrying automatically.")
                end
            end

            if State.AutoClaimDaily then
                local success, errorMessage = pcall(processDailyReward)

                if not success then
                    DailyRetryCount = DailyRetryCount + 1
                    local delay = math.min(3 * (2 ^ math.min(DailyRetryCount - 1, 4)), 30)
                    DailyRetryAt = os.clock() + delay
                    setDailyStatus("Automation error: " .. tostring(errorMessage) .. "\nRetrying automatically.")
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
                cardName = entry.cardName
            })
        end
    end

    RollSerial = RollSerial + 1
    LatestRoll = {results = results}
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
                    rarity = card and card.rarity or "Unknown"
                })
            end
        end
    end

    return targets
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

    for _, target in ipairs(targets) do
        if not State.AutoBuy then
            break
        end

        if matchesBuyFilters(target.cardName) then
            setStatus(
                "Matching card detected: " .. target.cardName .. " [" .. target.rarity ..
                "]. Auto Roll paused while Auto Buy processes it."
            )

            local prompt = findReadyPurchasePrompt(target.pedestalName, target.cardName, 20)

            if not prompt then
                if not State.AutoBuy then
                    return true
                end

                return false, "Purchase prompt did not become ready for " .. target.cardName .. "."
            end

            if not State.AutoBuy then
                return true
            end

            local previousSerial = PurchaseResponseSerial
            local activated, activationError = teleportAndTriggerPrompt(prompt, function()
                return State.AutoBuy
            end)

            if not activated then
                if not State.AutoBuy then
                    return true
                end

                return false, "Could not activate purchase prompt: " .. tostring(activationError)
            end

            local response = waitForPurchaseResponse(target.pedestalName, target.cardName, previousSerial, 12)

            if not response then
                return false, "Purchase confirmation timed out for " .. target.cardName .. "."
            end

            if response.success == true then
                State.Purchases = State.Purchases + 1
                refreshUi()
                setStatus("Purchased " .. target.cardName .. ". Auto Roll will resume.")
            elseif response.reason == "Expired" or response.reason == "Stolen" then
                setStatus(target.cardName .. " could not be purchased: " .. tostring(response.reason) .. ". Checking remaining matches.")
            elseif response.reason == "NotEnoughMoney" then
                return false, "Not enough money to purchase " .. target.cardName .. ". Auto Roll paused."
            else
                return false, "Purchase failed for " .. target.cardName .. ": " .. tostring(response.reason or "Unknown reason")
            end
        end
    end

    return true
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

        setStatus("Carrying " .. tostring(carryCount) .. " cards. Teleporting to sell.")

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
            setStatus("Cards sold. Checking the Collection Bin again.")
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

    setStatus("Cards are available. Teleporting to collect them.")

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
        setStatus("Cards collected. Preparing to sell.")
        return true
    end

    local currentTrayCount = base and (tonumber(base:GetAttribute("TrayCount")) or 0) or 0

    if currentTrayCount < previousTrayCount then
        setStatus("Collection registered. Waiting for carried-card information.")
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
            local success, stepSuccess, stepError = pcall(runCollectionStep)

            if not success then
                setStatus("Collect Cards And Sell error: " .. tostring(stepSuccess))
                task.wait(1.5)
            elseif not stepSuccess then
                if State.CollectSell then
                    setStatus(tostring(stepError or "Collection action failed."))
                end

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

    setStatus("Roll activated. Waiting for the server result.")

    local roll = waitForRollResult(previousSerial, 18)

    if not roll then
        return false, "No roll result was received. Auto Roll paused to prevent overlapping rolls."
    end

    State.Rolls = State.Rolls + 1
    refreshUi()

    local targets = collectMatchingTargets(roll.results)

    if #targets > 0 then
        local processed, processError = processMatchingTargets(targets)

        if not processed then
            return false, processError
        end
    end

    if not State.AutoRoll then
        return true
    end

    setStatus("Waiting for the roller to unlock.")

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
                disableAutoRoll("Maximum roll limit reached.")
                break
            end

            local success, cycleSuccess, cycleError = pcall(runOneRoll)

            if not success then
                disableAutoRoll("Auto Roll error: " .. tostring(cycleSuccess))
                break
            end

            if not cycleSuccess then
                disableAutoRoll(tostring(cycleError or "Auto Roll stopped."))
                break
            end

            if State.MaxRolls > 0 and State.Rolls >= State.MaxRolls then
                disableAutoRoll("Maximum roll limit reached.")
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
            setStatus("Auto Roll starting.")
            refreshUi()
            startWorker()
        else
            setStatus("Stopping after the current roll and any active purchase finish.")
        end
    end
})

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

RollTab:Toggle({
    Title = "Collect Cards And Sell",
    Desc = "Automatically collect cards from the Collection Bin and sell carried cards.",
    Value = false,
    Callback = function(value)
        State.CollectSell = value

        if value then
            setStatus("Collect Cards And Sell starting.")
            startCollectionWorker()
        else
            setStatus("Collect Cards And Sell stopped.")
        end

        refreshUi()
    end
})

BuyTab:Toggle({
    Title = "Auto Buy",
    Desc = "Automatically purchase cards matching your optional filters.",
    Value = false,
    Callback = function(value)
        State.AutoBuy = value

        if value then
            setStatus("Auto Buy enabled. Rarities: " .. getSelectedRarityText() .. ". Cards: " .. getSelectedCardNameText() .. ".")
        else
            setStatus("Auto Buy disabled.")
        end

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
        setStatus("Rarity filter updated: " .. getSelectedRarityText() .. ".")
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
        setStatus("Card-name filter updated: " .. getSelectedCardNameText() .. ".")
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

BoardAutomationParagraph = UpgradeTab:Paragraph({
    Title = "Roller Upgrade Status",
    Desc = "Idle"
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
            setBoardUpgradeStatus("Selected Floor " .. tostring(floorNumber) .. ".")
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
            setBoardUpgradeStatus("Auto Card Luck started.")
            startUpgradeWorker()
        else
            setBoardUpgradeStatus("Auto Card Luck stopped.")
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
            setBoardUpgradeStatus("Auto Rolling Pedestals started.")
            startUpgradeWorker()
        else
            setBoardUpgradeStatus("Auto Rolling Pedestals stopped.")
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
            setBoardUpgradeStatus("Auto Scan Speed started for Floor " .. tostring(State.SelectedFloor) .. ".")
            startUpgradeWorker()
        else
            setBoardUpgradeStatus("Auto Scan Speed stopped.")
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
            setBoardUpgradeStatus("Auto Card Yield started for Floor " .. tostring(State.SelectedFloor) .. ".")
            startUpgradeWorker()
        else
            setBoardUpgradeStatus("Auto Card Yield stopped.")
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
            setUpgradeStatus("Upgrade amount set to +" .. tostring(amount) .. ".")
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
            setUpgradeStatus("Auto Upgrade Cards started.")
            startUpgradeWorker()
        elseif not hasActiveUpgradeToggle() then
            setUpgradeStatus("Upgrade automation stopped by you.")
        else
            setUpgradeStatus("Auto Upgrade Cards stopped.")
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
            setUpgradeStatus("Unlock Card Slot started.")
            startUpgradeWorker()
        elseif not hasActiveUpgradeToggle() then
            setUpgradeStatus("Upgrade automation stopped by you.")
        else
            setUpgradeStatus("Unlock Card Slot stopped.")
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
            setUpgradeStatus("Auto Unlock Floor started.")
            startUpgradeWorker()
        elseif not hasActiveUpgradeToggle() then
            setUpgradeStatus("Upgrade automation stopped by you.")
        else
            setUpgradeStatus("Auto Unlock Floor stopped.")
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
            setQuestStatus("Enabled. Checking Daily and Weekly quests.")
            startRewardsWorker()
        else
            setQuestStatus("Disabled by you.")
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
            setDailyStatus("Enabled. Checking the reward timer.")
            startRewardsWorker()
        else
            setDailyStatus("Disabled by you.")
        end

        refreshUi()
    end
})

refreshFloorDropdown()
refreshUi()
