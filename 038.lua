local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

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

local Window = Rayfield:CreateWindow({
    name = "[⚔️DUNGEONS] Roll Anime Cards!",
    subtitle = "by Ovei",
    theme = "default",
    sidebarLayout = true,
    showName = "Ovei Dungeons",
    configuration = {
        autoSave = false,
        autoLoad = false,
        fileName = "OveiDungeonsRollAnimeCards"
    }
})

-- Keep the original RightControl menu shortcut from the previous version.
local MenuToggleConnection = UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then
        return
    end

    if input.KeyCode == Enum.KeyCode.RightControl and not UserInputService:GetFocusedTextBox() then
        Window:ToggleHide()
    end
end)

local RollTab = Window:CreateTab({name = "Roller", icon = "refresh-cw"})
local BuyTab = Window:CreateTab({name = "Auto Buy", icon = "shopping-cart"})
local UpgradeTab = Window:CreateTab({name = "Upgrades", icon = "trending-up"})
local RewardsTab = Window:CreateTab({name = "Rewards", icon = "gift"})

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
    PendingBuyTargets = {},
    AutoRollRetryCount = 0,
    WorkerRunning = false,
    CollectionWorkerRunning = false,
    UpgradeWorkerRunning = false,
    RewardsWorkerRunning = false,
    SyncingRollToggle = false
}

local FloorDropdown
local AutoRollToggle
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
            FloorDropdown:Set(tostring(State.SelectedFloor))
        end)
    end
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
end

local function markUpgradeMoneyBlocked(key, message)
    UpgradeMoneyBlocked[key] = true
    UpgradeRetryState[key] = nil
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
                    task.wait(1.5)
                end
            end

            if State.UnlockCardSlot then
                local success = pcall(processSlotUnlockPass)

                if not success then
                    task.wait(1.5)
                end
            end

            if State.AutoUnlockFloor then
                local success = pcall(processFloorUnlock)

                if not success then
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
                            task.wait(0.2)
                        elseif callSuccess and type(response) == "table" and response.reason == "AlreadyClaimed" then
                            QuestClaimGuards[guardKey] = os.clock() + 8
                        else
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
                    QuestRetryCount = QuestRetryCount + 1
                    local delay = math.min(2 * (2 ^ math.min(QuestRetryCount - 1, 4)), 30)
                    QuestRetryAt = os.clock() + delay
                end
            end

            if State.AutoClaimDaily then
                local success = pcall(processDailyReward)

                if not success then
                    DailyRetryCount = DailyRetryCount + 1
                    local delay = math.min(3 * (2 ^ math.min(DailyRetryCount - 1, 4)), 30)
                    DailyRetryAt = os.clock() + delay
                end
            end

            task.wait(1.5)
        end

        State.RewardsWorkerRunning = false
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
            table.remove(targets, index)
            continue
        end

        if not matchesBuyFilters(target.cardName) then
            table.remove(targets, index)
            continue
        end

        local affordable, priceOrReason = canAffordTarget(target)
        if not affordable then
            table.remove(targets, index)
            continue
        end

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

        local stillAffordable, currentPriceOrReason = canAffordTarget(target)
        if not stillAffordable then
            table.remove(targets, index)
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
                continue
            end

            if not State.AutoBuy then
                return true
            end
            return false, "Could not activate purchase prompt: " .. tostring(activationError)
        end

        local response = waitForPurchaseResponse(target.pedestalName, target.cardName, previousSerial, 12)
        if not response then
            if not State.AutoBuy then
                return true
            end
            return false, "Purchase confirmation timed out for " .. target.cardName .. "."
        end

        if response.success == true then
            table.remove(targets, index)
        elseif response.reason == "Expired" or response.reason == "Stolen" then
            table.remove(targets, index)
        elseif response.reason == "NotEnoughMoney" then
            table.remove(targets, index)
            continue
        else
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
                task.wait(1.5)
            elseif not stepSuccess then
                task.wait(1.5)
            else
                task.wait(0.35)
            end
        end

        State.CollectionWorkerRunning = false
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
                State.AutoRollRetryCount = State.AutoRollRetryCount + 1
                local delay = math.min(1.5 * (2 ^ math.min(State.AutoRollRetryCount - 1, 4)), 24)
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
        if State.AutoRoll then
            startWorker()
        end
    end)
end

AutoRollToggle = RollTab:CreateToggle({
    name = "Auto Roll",
    description = "Continuously roll. Pauses when Auto Buy detects a matching card.",
    value = false,
    callback = function(value)
        if State.SyncingRollToggle then
            return
        end

        if value and not State.AutoRoll then
            State.Rolls = 0
        end

        State.AutoRoll = value

        if value then
            startWorker()
        end
    end
})

RollTab:CreateSection({name = "Roll Settings"})

RollTab:CreateSlider({
    name = "Max Rolls",
    description = "Set to 0 for unlimited rolls.",
    increment = 1,
    range = {0, 1000},
    value = 0,
    callback = function(value)
        State.MaxRolls = math.max(0, math.floor(tonumber(value) or 0))
    end
})

RollTab:CreateSlider({
    name = "Extra Delay",
    description = "Additional delay between completed rolls.",
    increment = 0.05,
    range = {0, 3},
    value = 0.25,
    callback = function(value)
        State.ExtraDelay = math.clamp(tonumber(value) or 0.25, 0, 3)
    end
})

RollTab:CreateSection({name = "Collection"})

RollTab:CreateToggle({
    name = "Collect Cards And Sell",
    description = "Automatically collect cards from the Collection Bin and sell carried cards.",
    value = false,
    callback = function(value)
        State.CollectSell = value

        if value then
            startCollectionWorker()
        end
    end
})

BuyTab:CreateSection({name = "Purchase Rules"})

BuyTab:CreateToggle({
    name = "Auto Buy",
    description = "Automatically purchase cards matching your optional filters.",
    value = false,
    callback = function(value)
        State.AutoBuy = value
    end
})

BuyTab:CreateDropdown({
    name = "Target Rarity",
    description = "Optional filter. Empty means all rarities.",
    options = Rarities,
    value = {},
    multiSelect = true,
    callback = function(value)
        State.SelectedRarities = normalizeSelection(value)
    end
})

BuyTab:CreateDropdown({
    name = "Target Card Name",
    description = "Search and select specific cards. Empty means all card names.",
    options = CardNames,
    value = {},
    multiSelect = true,
    placeholder = "Select card names",
    callback = function(value)
        State.SelectedCardNames = normalizeSelection(value)
    end
})

UpgradeTab:CreateSection({name = "Roller Upgrades"})

FloorDropdown = UpgradeTab:CreateDropdown({
    name = "Select Floor",
    description = "Choose the floor for Scan Speed and Card Yield.",
    options = getFloorValues(getFloorModels()),
    value = tostring(State.SelectedFloor),
    callback = function(value)
        -- Gen2 stores dropdown values as a list; accept either form safely.
        if type(value) == "table" then
            value = value[1]
        end

        local floorNumber = tonumber(value)
        if floorNumber then
            State.SelectedFloor = floorNumber
        end
    end
})

UpgradeTab:CreateButton({
    name = "Refresh Floors",
    description = "Reload available floors for selection.",
    callback = function()
        refreshFloorDropdown()
    end
})

UpgradeTab:CreateToggle({
    name = "Auto Card Luck",
    description = "Automatically upgrades Card Luck. Retries failures and stays enabled.",
    value = false,
    callback = function(value)
        State.AutoLuck = value == true
        BoardUpgradeRetryAt.Luck = 0
        BoardUpgradeRetryCount.Luck = 0

        if value then
            startUpgradeWorker()
        end
    end
})

UpgradeTab:CreateToggle({
    name = "Auto Rolling Pedestals",
    description = "Automatically upgrades Rolling Pedestals until the maximum level. Retries failures.",
    value = false,
    callback = function(value)
        State.AutoPedestals = value == true
        BoardUpgradeRetryAt.Pedestals = 0
        BoardUpgradeRetryCount.Pedestals = 0

        if value then
            startUpgradeWorker()
        end
    end
})

UpgradeTab:CreateToggle({
    name = "Auto Scan Speed",
    description = "Automatically upgrades Scan Speed on the selected floor. Retries failures.",
    value = false,
    callback = function(value)
        State.AutoScanSpeed = value == true
        BoardUpgradeRetryAt.ScanSpeed = 0
        BoardUpgradeRetryCount.ScanSpeed = 0

        if value then
            startUpgradeWorker()
        end
    end
})

UpgradeTab:CreateToggle({
    name = "Auto Card Yield",
    description = "Automatically upgrades Card Yield on the selected floor. Retries failures.",
    value = false,
    callback = function(value)
        State.AutoScanYield = value == true
        BoardUpgradeRetryAt.ScanYield = 0
        BoardUpgradeRetryCount.ScanYield = 0

        if value then
            startUpgradeWorker()
        end
    end
})

UpgradeTab:CreateSection({name = "Card And Floor Upgrades"})

UpgradeTab:CreateDropdown({
    name = "Upgrade Amount",
    description = "Choose how many levels to upgrade each placed card.",
    options = {"1", "10"},
    value = "1",
    callback = function(value)
        if type(value) == "table" then
            value = value[1]
        end

        local amount = tonumber(value)
        if amount == 1 or amount == 10 then
            State.UpgradeAmount = amount
        end
    end
})

UpgradeTab:CreateToggle({
    name = "Auto Upgrade Cards",
    description = "Repeatedly upgrades every placed card across your unlocked floors.",
    value = false,
    callback = function(value)
        State.AutoUpgradeCards = value

        if value then
            startUpgradeWorker()
        end
    end
})

UpgradeTab:CreateToggle({
    name = "Unlock Card Slot",
    description = "Automatically buys locked card slots on your unlocked floors.",
    value = false,
    callback = function(value)
        State.UnlockCardSlot = value

        if value then
            startUpgradeWorker()
        end
    end
})

UpgradeTab:CreateToggle({
    name = "Auto Unlock Floor",
    description = "Automatically unlocks the next floor when all top-floor slots are unlocked. Does not teleport.",
    value = false,
    callback = function(value)
        State.AutoUnlockFloor = value

        if value then
            startUpgradeWorker()
        end
    end
})

RewardsTab:CreateToggle({
    name = "Auto Claim Quest",
    description = "Claims completed, unclaimed Daily and Weekly quest rewards.",
    value = false,
    callback = function(value)
        State.AutoClaimQuest = value
        QuestRetryAt = 0
        QuestRetryCount = 0

        if value then
            startRewardsWorker()
        end
    end
})

RewardsTab:CreateToggle({
    name = "Auto Claim Daily Rewards",
    description = "Checks the game's daily reward timer and claims only when ready.",
    value = false,
    callback = function(value)
        State.AutoClaimDaily = value
        DailyRetryAt = 0
        DailyRetryCount = 0

        if value then
            startRewardsWorker()
        end
    end
})

refreshFloorDropdown()
