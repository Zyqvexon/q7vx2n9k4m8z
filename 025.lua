local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local ClimbClient = ReplicatedStorage:WaitForChild("ClimbClient", 15)
local ClimbShared = ReplicatedStorage:WaitForChild("ClimbShared", 15)

local function SafeRequire(module, name)
    if not module then
        warn("[Climb] " .. name .. " module not found")
        return nil
    end
    local ok, result = pcall(require, module)
    if not ok then
        warn("[Climb] " .. name .. " require failed: " .. tostring(result))
        return nil
    end
    return result
end

local Tap = SafeRequire(ClimbClient:FindFirstChild("Tap"), "Tap")
local State = SafeRequire(ClimbClient:FindFirstChild("State"), "State")
local Config = SafeRequire(ClimbShared:FindFirstChild("Config"), "Config")
local Hatch = SafeRequire(ClimbClient:FindFirstChild("Hatch"), "Hatch")
local Index = SafeRequire(ClimbClient:FindFirstChild("Index"), "Index")
local Net = SafeRequire(ClimbShared:FindFirstChild("Net"), "Net")
local Calc = nil
local CalcModule = ClimbShared:FindFirstChild("Calc")
if CalcModule then
    local ok, r = pcall(require, CalcModule)
    if ok and type(r) == "table" then Calc = r end
end

local function Notify(title, content)
    if WindUI and type(WindUI.Notify) == "function" then
        pcall(function()
            WindUI:Notify({
                Title = title,
                Content = content,
                Duration = 3
            })
        end)
    end
end

local SnowFlake, SnowGrab = nil, nil
if Net and type(Net.get) == "function" then
    pcall(function()
        SnowFlake = Net.get("SnowFlake")
        SnowGrab = Net.get("SnowGrab")
    end)
end

local SnowConfig = (Config and Config.XMAS and Config.XMAS.SNOW) or {}
local SnowPickRadius = tonumber(SnowConfig.PICK_R) or 7
local SnowFlakeLife = tonumber(SnowConfig.LIFE) or 30

local SnowAvailable = (
    SnowFlake and SnowFlake:IsA("RemoteEvent")
    and SnowGrab and SnowGrab:IsA("RemoteEvent")
)

local Features = {
    Tap = Tap and type(Tap.tap) == "function",
    Quests = State and Config and type(State.action) == "function" and type(Config.questProgress) == "function",
    Hatch = Hatch and Config
        and type(Hatch) == "table"
        and type(Hatch.isBusy) == "function"
        and type(Hatch.currentEggId) == "function"
        and type(Hatch.openStock) == "function"
        and type(Hatch.playResults) == "function"
        and type(State) == "table"
        and type(State.action) == "function"
        and type(State.clicks) == "function"
        and type(Config.EGGS) == "table",
    Index = Index and State
        and type(Index) == "table"
        and type(Index.claimable) == "function"
        and type(Index.claimAll) == "function"
        and type(State) == "table",
    Rebirth = State
        and type(State) == "table"
        and type(State.action) == "function"
        and type(State.clicks) == "function",
    Snow = SnowAvailable,
    Teleport = State
        and type(State) == "table"
        and type(State.action) == "function",
    Machines = State and Config
        and type(State) == "table"
        and type(State.action) == "function"
        and type(Config.MACHINES) == "table",
    PetEquip = State and Config
        and type(State) == "table"
        and type(State.action) == "function"
        and type(Config.PETS) == "table",
}

local AutoTap = false

if Features.Tap then
    task.spawn(function()
        while true do
            task.wait()
            if AutoTap then
                pcall(Tap.tap, nil)
            end
        end
    end)
end

local AutoClaimQuests = false
local questClaiming = {}

local function buildTapInfo()
    if not State or not State.loaded then return nil end
    local data = State.data
    if type(data) ~= "table" then return nil end
    local stats = data.stats
    local taps = (type(stats) == "table" and tonumber(stats.taps)) or 0
    local total = 0
    if State.total then
        local ok, t = pcall(State.total)
        if ok then total = t or 0 end
    end
    return { taps = taps, total = total }
end

local function getQuestsList()
    if not State or not State.loaded then return nil end
    local data = State.data
    if type(data) ~= "table" then return nil end
    local quests = data.quests
    if type(quests) ~= "table" then return nil end
    local list = quests.list
    if type(list) ~= "table" then return nil end
    return list, data
end

local function isQuestDone(data, quest, tapInfo)
    if not Config or not Config.questProgress then return false end
    local ok, cur, need, done = pcall(Config.questProgress, data, quest, tapInfo)
    return ok and done == true
end

local function tryClaimOneQuest()
    local list, data = getQuestsList()
    if not list then return false end
    local tapInfo = buildTapInfo()
    if not tapInfo then return false end
    for i, q in ipairs(list) do
        if type(q) == "table" and not questClaiming[i] and isQuestDone(data, q, tapInfo) then
            questClaiming[i] = true
            task.spawn(function()
                pcall(State.action, "quest", i)
                task.wait(0.35)
                questClaiming[i] = nil
            end)
            return true
        end
    end
    return false
end

if Features.Quests then
    task.spawn(function()
        while true do
            task.wait(0.35)
            if AutoClaimQuests then tryClaimOneQuest() end
        end
    end)
end

local function IsHatchController(value)
    return type(value) == "table"
        and type(value.runShow) == "function"
        and type(value.hasAutoPass) == "function"
        and type(value.lockText) == "function"
        and type(value.validAmt) == "function"
end

local function FindHatchController()
    if not Features.Hatch then return nil end
    local functionsToInspect = {}
    if type(Hatch.openStock) == "function" then table.insert(functionsToInspect, Hatch.openStock) end
    if type(Hatch.playResults) == "function" then table.insert(functionsToInspect, Hatch.playResults) end

    local function CheckCandidate(c)
        if IsHatchController(c) then return c end
        return nil
    end

    for _, targetFunction in ipairs(functionsToInspect) do
        if debug and type(debug.getupvalues) == "function" then
            local ok, upvalues = pcall(debug.getupvalues, targetFunction)
            if ok and type(upvalues) == "table" then
                for _, candidate in pairs(upvalues) do
                    local controller = CheckCandidate(candidate)
                    if controller then return controller end
                end
            end
        end
        local getUpvalue = debug and debug.getupvalue or getupvalue
        if type(getUpvalue) == "function" then
            for index = 1, 80 do
                local ok, first, second = pcall(getUpvalue, targetFunction, index)
                if not ok or (first == nil and second == nil) then break end
                local controller = CheckCandidate(second) or CheckCandidate(first)
                if controller then return controller end
            end
        end
    end
    return nil
end

local HatchController = FindHatchController()
local HatchAvailable = Features.Hatch and HatchController ~= nil

local AutoHatch = false
local SelectedEggId = nil
local SelectedEggLabel = nil
local SelectedAmount = 1
local EggIdByLabel = {}
local EggLabelById = {}
local EggOptions = {}
local AmountByOption = {}
local AmountOptionByValue = {}
local AmountOptions = {}
local HatchLastNotice = 0
local HatchLastErrorNotice = 0
local HatchCooldown = 0.10

-- Shared automation/teleport controller.
local StartUnifiedAutomation = nil
local HasLiveSnowflakes = nil
local GetMachineWorkState = nil
local teleportInProgress = false
local UnifiedTeleportBusy = false
local UnifiedCoordinatorRunning = false
local UnifiedStartCharacter = nil
local UnifiedStartCFrame = nil

local function BuildEggOptions()
    local newOptions, newIdByLabel, newLabelById = {}, {}, {}
    if Features.Hatch then
        for eggId, eggData in pairs(Config.EGGS) do
            if type(eggId) == "string" and type(eggData) == "table" then
                local eggName = tostring(eggData.name or eggId)
                local label = eggName .. " (" .. eggId .. ")"
                table.insert(newOptions, label)
                newIdByLabel[label] = eggId
                newLabelById[eggId] = label
            end
        end
    end
    table.sort(newOptions, function(a, b) return string.lower(a) < string.lower(b) end)
    EggOptions = newOptions
    EggIdByLabel = newIdByLabel
    EggLabelById = newLabelById
    if SelectedEggId and EggLabelById[SelectedEggId] then
        SelectedEggLabel = EggLabelById[SelectedEggId]
    else
        SelectedEggLabel = EggOptions[1]
        SelectedEggId = SelectedEggLabel and EggIdByLabel[SelectedEggLabel] or nil
    end
end

local function BuildAmountOptions()
    local multiAmount = 6
    local sourceAmounts = { 1, 3, 6 }
    if Features.Hatch then
        multiAmount = math.floor(tonumber(Hatch.MULTI) or tonumber(Config.HATCH_MULTI) or 6)
        sourceAmounts = type(Hatch.AUTO_AMTS) == "table" and Hatch.AUTO_AMTS or { 1, 3, multiAmount }
    end
    local seen = {}
    local newOptions, newAmountByOption, newOptionByAmount = {}, {}, {}
    for _, rawAmount in ipairs(sourceAmounts) do
        local amount = tonumber(rawAmount)
        if amount and amount > 0 then
            amount = math.floor(amount)
            if not seen[amount] then
                seen[amount] = true
                local label = tostring(amount) .. (amount == 1 and " Egg" or " Eggs")
                table.insert(newOptions, label)
                newAmountByOption[label] = amount
                newOptionByAmount[amount] = label
            end
        end
    end
    table.sort(newOptions, function(a, b) return (newAmountByOption[a] or 0) < (newAmountByOption[b] or 0) end)
    if #newOptions == 0 then
        newOptions = { "1 Egg" }
        newAmountByOption["1 Egg"] = 1
        newOptionByAmount[1] = "1 Egg"
    end
    AmountOptions = newOptions
    AmountByOption = newAmountByOption
    AmountOptionByValue = newOptionByAmount
    if not AmountOptionByValue[SelectedAmount] then
        SelectedAmount = AmountByOption[AmountOptions[1]] or 1
    end
end

local function GetClicks()
    if not State then return 0 end
    local ok, result = pcall(State.clicks)
    if ok then return tonumber(result) or 0 end
    return tonumber(LocalPlayer and LocalPlayer:GetAttribute("Clicks")) or 0
end

local function GetEggPrice(eggId)
    if Calc and type(Calc.eggPrice) == "function" then
        local ok, result = pcall(Calc.eggPrice, eggId)
        if ok and type(result) == "number" then return math.max(0, result) end
    end
    local eggData = Config and Config.EGGS and Config.EGGS[eggId]
    return math.max(0, tonumber(eggData and eggData.price) or 0)
end

local function OwnsSixHatchPass()
    if not Config or type(Config.ownsPass) ~= "function" then return false end
    local data = State and State.data or {}
    local ok, result = pcall(Config.ownsPass, data.passes, "hatch6")
    return ok and result == true
end

local function GetEffectiveAmount(amount)
    local multiAmount = 6
    if Features.Hatch then
        multiAmount = math.floor(tonumber(Hatch.MULTI) or tonumber(Config.HATCH_MULTI) or 6)
    end
    if amount == multiAmount and not OwnsSixHatchPass() then return 3 end
    return amount
end

local function GetLocalRoot()
    local character = LocalPlayer and LocalPlayer.Character
    return character and character:FindFirstChild("HumanoidRootPart") or nil
end

local function UnifiedTeleportToCFrame(TargetCFrame)
    if typeof(TargetCFrame) ~= "CFrame" then
        return false, "Invalid teleport destination."
    end
    if teleportInProgress or UnifiedTeleportBusy then
        return false, "Another teleport is in progress."
    end

    local Root = GetLocalRoot()
    if not Root then
        return false, "Your character is not ready yet."
    end

    UnifiedTeleportBusy = true
    local Success, ErrorMessage = pcall(function()
        Root.AssemblyLinearVelocity = Vector3.zero
        Root.AssemblyAngularVelocity = Vector3.zero
        Root.CFrame = TargetCFrame
    end)
    UnifiedTeleportBusy = false

    if not Success then
        return false, tostring(ErrorMessage)
    end
    return true
end

local function UnifiedTeleportToPosition(Position, Offset)
    if typeof(Position) ~= "Vector3" then
        return false, "Invalid teleport position."
    end

    local HeightOffset = typeof(Offset) == "Vector3" and Offset or Vector3.new(0, 3, 0)
    return UnifiedTeleportToCFrame(CFrame.new(Position + HeightOffset))
end

local function GetEggSpot(container)
    if not container then return nil end
    local spot = container:FindFirstChild("EggSpot") or container:FindFirstChild("EggSpot", true)
    if spot and spot:IsA("BasePart") and spot.Parent then return spot end
    return nil
end

local function FindSelectedEggStand(eggId)
    local world = workspace:FindFirstChild("World")
    if not world then return nil end
    local lobby = world:FindFirstChild("Lobby")
    if lobby then
        for _, stand in ipairs(lobby:GetChildren()) do
            if stand:GetAttribute("EggId") == eggId then
                local spot = GetEggSpot(stand)
                if spot then
                    local lobbyRange = Config and Config.LOBBY and tonumber(Config.LOBBY.EGG_RANGE) or 14
                    return { k = "L" .. tostring(eggId), eggId = eggId, stand = stand, spot = spot, lobby = true, near = math.min(16, lobbyRange - 1.5) }
                end
            end
        end
    end
    local zonesFolder = world:FindFirstChild("Zones")
    if zonesFolder and Config and type(Config.ZONES) == "table" then
        for index, zoneInfo in ipairs(Config.ZONES) do
            local zone = zonesFolder:FindFirstChild("Zone" .. tostring(index))
            local stand = zone and zone:FindFirstChild("EggStand")
            if stand then
                local standEggId = stand:GetAttribute("EggId") or (type(zoneInfo) == "table" and zoneInfo.egg)
                if standEggId == eggId then
                    local spot = GetEggSpot(stand)
                    if spot then return { k = index, eggId = eggId, stand = stand, spot = spot } end
                end
            end
        end
    end
    return nil
end

local function TeleportToSelectedEgg(standInfo)
    if not standInfo or not standInfo.spot or not standInfo.spot.Parent then
        return false, "Could not find that egg stand in the current map."
    end

    local moved, moveError = UnifiedTeleportToPosition(standInfo.spot.Position)
    if not moved then
        return false, "Teleport failed: " .. tostring(moveError)
    end

    for _ = 1, 50 do
        local ok, nearbyEggId = pcall(Hatch.currentEggId)
        if ok and nearbyEggId == SelectedEggId then
            return true
        end
        task.wait(0.10)
    end

    return false, "The game has not detected the selected egg stand yet."
end

local function IsHatchBusy()
    if not Features.Hatch then return false end
    local ok, result = pcall(Hatch.isBusy)
    return ok and result == true
end

local function TryHatch()
    if not Features.Hatch then return false, "Hatch module not loaded." end
    if State.loaded ~= true then return false, "Game data is not loaded yet." end
    if not SelectedEggId or type(Config.EGGS[SelectedEggId]) ~= "table" then
        return false, "Select a valid egg first."
    end
    if IsHatchBusy() then return false, "The previous hatch is still running." end
    local standInfo = FindSelectedEggStand(SelectedEggId)
    if not standInfo then return false, "That egg stand is not available in this map." end
    local nearbyOk, nearbyEggId = pcall(Hatch.currentEggId)
    if not nearbyOk or nearbyEggId ~= SelectedEggId then
        local teleported, teleportMessage = TeleportToSelectedEgg(standInfo)
        if not teleported then return false, teleportMessage end
    end
    local confirmOk, confirmedEggId = pcall(Hatch.currentEggId)
    if not confirmOk or confirmedEggId ~= SelectedEggId then
        return false, "The selected egg stand is not detected yet."
    end
    local hasAutoOk, hasAuto = pcall(HatchController.hasAutoPass)
    if not hasAutoOk or hasAuto ~= true then
        return false, "The game's Auto Hatch access is required for automatic tapping."
    end
    local tutorialOk, tutorialLocked = pcall(HatchController.tutLock)
    if tutorialOk and tutorialLocked == true then
        return false, "Complete the hatch tutorial first."
    end
    local lockOk, lockMessage = pcall(HatchController.lockText, SelectedEggId)
    if lockOk and type(lockMessage) == "string" and lockMessage ~= "" then
        return false, lockMessage .. " to open this egg."
    end
    local amount = GetEffectiveAmount(SelectedAmount)
    local validAmountOk, validAmount = pcall(HatchController.validAmt, amount)
    if not validAmountOk or validAmount ~= amount then
        return false, "That hatch quantity is not supported by the game."
    end
    local price = GetEggPrice(SelectedEggId)
    local requiredClicks = price * amount
    local availableClicks = GetClicks()
    if availableClicks < requiredClicks then
        return false, "Need " .. tostring(math.ceil(requiredClicks - availableClicks)) .. " more Clicks."
    end
    HatchController.lastFailWhy = nil
    local function RequestHatch()
        if not AutoHatch then
            HatchController.lastFailWhy = "Auto Hatch is paused."
            return false
        end

        if AutoSnow and HasLiveSnowflakes and HasLiveSnowflakes() then
            HatchController.lastFailWhy = "Paused while collecting snowflakes."
            return false
        end

        local GoldenPending = GetMachineWorkState and select(1, GetMachineWorkState("golden"))
        local RainbowPending = GetMachineWorkState and select(1, GetMachineWorkState("rainbow"))
        if GoldenPending or RainbowPending then
            HatchController.lastFailWhy = "Paused while a machine craft is waiting."
            return false
        end

        return State.action("hatch", SelectedEggId, amount)
    end
    local runOk, runResult = pcall(
        HatchController.runShow,
        standInfo,
        SelectedEggId,
        amount,
        true,
        RequestHatch,
        false
    )
    if not runOk then
        warn("[Climb] Native hatch sequence failed: " .. tostring(runResult))
        return false, "The game's native hatch sequence failed."
    end
    if runResult ~= true then
        local reason = HatchController.lastFailWhy
        if type(reason) == "string" and reason ~= "" then return false, reason end
        return false, "The game rejected the hatch request."
    end
    local now = os.clock()
    if now - HatchLastNotice > 3 then
        HatchLastNotice = now
        local amountText = amount == 1 and "1 egg" or (tostring(amount) .. " eggs")
        Notify("Auto Hatch Eggs", "Opened " .. amountText .. ".")
    end
    return true
end

local function RestartHatchWorker()
    if StartUnifiedAutomation then
        StartUnifiedAutomation()
    end
end

BuildEggOptions()
BuildAmountOptions()

local function SyncNearbyEgg()
    if not Features.Hatch then return false end
    local ok, nearbyEggId = pcall(Hatch.currentEggId)
    if ok and type(nearbyEggId) == "string" and EggLabelById[nearbyEggId] then
        SelectedEggId = nearbyEggId
        SelectedEggLabel = EggLabelById[nearbyEggId]
        return true
    end
    return false
end

SyncNearbyEgg()

local AutoClaimIndex = false
local IndexWorkerToken = 0
local IndexClaimInterval = 1.25
local IndexLastClaimRequest = 0

local function GetClaimableIndexCount()
    if not Features.Index then return 0 end
    local ok, result = pcall(Index.claimable)
    if not ok then
        warn("[Climb] Could not read index claimable: " .. tostring(result))
        return 0
    end
    return math.max(0, math.floor(tonumber(result) or 0))
end

local function ClaimAllIndex()
    if not Features.Index then return false, "Index module not loaded." end
    if State.loaded ~= true then return false, "Game data is not loaded yet." end
    local available = GetClaimableIndexCount()
    if available <= 0 then return false, "No index rewards are currently claimable." end
    local now = os.clock()
    if now - IndexLastClaimRequest < IndexClaimInterval then
        return false, "Claim request is on cooldown."
    end
    IndexLastClaimRequest = now
    local ok, result = pcall(Index.claimAll)
    if not ok then
        warn("[Climb] Claim function failed: " .. tostring(result))
        return false, "The game's claim function returned an error."
    end
    return true, "Claim-all request sent for " .. tostring(available) .. " reward(s)."
end

local function RestartIndexWorker()
    IndexWorkerToken = IndexWorkerToken + 1
    local token = IndexWorkerToken
    if not AutoClaimIndex or not Features.Index then return end
    task.spawn(function()
        while token == IndexWorkerToken and AutoClaimIndex do
            if State.loaded == true then
                local available = GetClaimableIndexCount()
                if available > 0 then
                    ClaimAllIndex()
                    task.wait(IndexClaimInterval)
                else
                    task.wait(0.6)
                end
            else
                task.wait(1)
            end
        end
    end)
end

local RebirthOptions = { "+1", "+10", "+100" }
local RebirthAmountByOption = { ["+1"] = 1, ["+10"] = 10, ["+100"] = 100 }
local RebirthSelectedAmount = 1
local RebirthAutoSelected = false
local RebirthAutoMax = false
local RebirthWorkerToken = 0
local RebirthLastNotice = 0

local function GetRebirthCount()
    if not State then return 0 end
    local data = State.data
    local amount = data and tonumber(data.rebirths)
    if not amount and type(State.attr) == "function" then
        local ok, result = pcall(State.attr, "Rebirths", 0)
        if ok then amount = tonumber(result) end
    end
    return amount or 0
end

local function GetRebirthCost(currentRebirths, amount)
    if Calc and type(Calc.rebirthCost) == "function" then
        local ok, result = pcall(Calc.rebirthCost, currentRebirths, amount)
        if ok and type(result) == "number" then return result end
    end
    local rebirthConfig = Config and Config.REBIRTH or {}
    local firstCost = tonumber(rebirthConfig.FIRST)
    local baseCost = tonumber(rebirthConfig.BASE) or 6000
    local stepCost = tonumber(rebirthConfig.STEP) or 0.2
    local total = 0
    for offset = 0, amount - 1 do
        local rebirthIndex = currentRebirths + offset
        if rebirthIndex == 0 and firstCost then
            total = total + firstCost
        else
            total = total + baseCost * (1 + stepCost * rebirthIndex)
        end
    end
    return total
end

local function CanAffordRebirth(amount)
    if not State or State.loaded ~= true then return false end
    local currentRebirths = GetRebirthCount()
    local clicks = GetClicks()
    local required = GetRebirthCost(currentRebirths, amount)
    return clicks >= required, clicks, required
end

local function TryRebirth(mode)
    if not Features.Rebirth then return false end
    if State.loaded ~= true then return false end
    local currentRebirths = GetRebirthCount()
    local amount = mode == "max" and 1 or mode
    if not CanAffordRebirth(amount) then return false end
    local request = mode == "max" and "max" or amount
    local ok, accepted = pcall(State.action, "rebirth", request)
    if ok and accepted then
        if os.clock() - RebirthLastNotice > 2.5 then
            RebirthLastNotice = os.clock()
            Notify("Auto Rebirth", mode == "max" and "Max rebirth request accepted." or ("+" .. tostring(amount) .. " rebirth request accepted."))
        end
        local deadline = os.clock() + 2.5
        repeat
            task.wait(0.1)
        until GetRebirthCount() ~= currentRebirths or os.clock() >= deadline
        return true
    end
    return false
end

local function RestartRebirthWorker()
    RebirthWorkerToken = RebirthWorkerToken + 1
    local token = RebirthWorkerToken
    if not RebirthAutoSelected and not RebirthAutoMax then return end
    task.spawn(function()
        while token == RebirthWorkerToken and (RebirthAutoSelected or RebirthAutoMax) do
            if RebirthAutoMax then TryRebirth("max")
            elseif RebirthAutoSelected then TryRebirth(RebirthSelectedAmount) end
            task.wait(0.5)
        end
    end)
end

local ActiveFlakes = {}
local SnowLastAttempt = {}
local SnowRetryAfter = {}

local function OnSnowFlake(Data)
    if type(Data) ~= "table" then return end
    if Data.op == "add" and type(Data.list) == "table" then
        local Now = os.clock()
        local Life = tonumber(Data.life) or SnowFlakeLife
        for Index = 1, #Data.list, 4 do
            local Id = Data.list[Index]
            local Position = Data.list[Index + 1]
            local Age = tonumber(Data.list[Index + 2]) or 0
            local Variant = tonumber(Data.list[Index + 3]) or 1
            if Id ~= nil and typeof(Position) == "Vector3" then
                ActiveFlakes[Id] = {
                    Position = Position,
                    SpawnedAt = Now - Age,
                    Life = Life,
                    Variant = Variant
                }
            end
        end
    elseif Data.op == "got" then
        ActiveFlakes[Data.id] = nil
        SnowLastAttempt[Data.id] = nil
        SnowRetryAfter[Data.id] = nil
    elseif Data.op == "miss" then
        SnowRetryAfter[Data.id] = os.clock() + 0.4
        SnowLastAttempt[Data.id] = nil
    elseif Data.op == "clear" then
        table.clear(ActiveFlakes)
        table.clear(SnowLastAttempt)
        table.clear(SnowRetryAfter)
    end
end

if SnowFlake and SnowFlake:IsA("RemoteEvent") then
    SnowFlake.OnClientEvent:Connect(OnSnowFlake)
end

local AutoSnow = false

local function FindNextFlake(Root)
    local Now = os.clock()
    local BestId, BestFlake, BestDistance = nil, nil, math.huge
    for Id, Flake in pairs(ActiveFlakes) do
        local Age = Now - Flake.SpawnedAt
        local Last = SnowLastAttempt[Id] or 0
        local Retry = SnowRetryAfter[Id] or 0
        if Age < Flake.Life and Now >= Retry and Now - Last >= 0.9 then
            local Distance = (Root.Position - Flake.Position).Magnitude
            if Distance < BestDistance then
                BestDistance = Distance
                BestId = Id
                BestFlake = Flake
            end
        elseif Age >= Flake.Life then
            ActiveFlakes[Id] = nil
            SnowLastAttempt[Id] = nil
            SnowRetryAfter[Id] = nil
        end
    end
    return BestId, BestFlake
end

local function SnowTeleportToFlake(Position)
    return UnifiedTeleportToPosition(Position)
end

local function RestartSnowWorker()
    if StartUnifiedAutomation then
        StartUnifiedAutomation()
    end
end

local function GetCurrentZone()
    if State and State.data then
        local z = tonumber(State.data.zone)
        if z then return z end
    end
    if State and type(State.attr) == "function" then
        local ok, z = pcall(State.attr, "Zone", 1)
        if ok then return tonumber(z) or 1 end
    end
    return 1
end

local function GetTotalZones()
    if Config and type(Config.ZONES) == "table" then
        return #Config.ZONES
    end
    return 0
end

local function GetZoneName(index)
    if index == 0 then
        return (Config and Config.LOBBY and Config.LOBBY.DISPLAY) or "Champions Plaza"
    end
    local zone = Config and Config.ZONES and Config.ZONES[index]
    if type(zone) == "table" then
        return tostring(zone.name or ("Zone " .. tostring(index)))
    end
    return "Zone " .. tostring(index)
end

local function IsZoneUnlocked(index)
    if index == 0 then return true end
    return index <= GetCurrentZone()
end

local function GetLockedReason(index)
    if index == 0 then return nil end
    if IsZoneUnlocked(index) then return nil end
    local zone = Config and Config.ZONES and Config.ZONES[index]
    if type(zone) ~= "table" then
        return "This zone is locked."
    end
    local need = tonumber(zone.need)
    if need then
        return "Reach " .. tostring(need) .. " clicks to unlock this zone."
    end
    local top = tonumber(zone.top)
    if top and top < 100 then
        return "Reach TOP " .. tostring(top) .. "% to unlock this zone."
    end
    return "This zone is locked."
end

local ZoneLabelById = {}
local ZoneIdByLabel = {}
local ZoneOptions = {}

local function BuildZoneOptions()
    ZoneLabelById = {}
    ZoneIdByLabel = {}
    ZoneOptions = {}

    local function add(index, name)
        local tag = index == 0 and "Lobby" or ("Zone " .. tostring(index))
        local label = name .. "  [" .. tag .. "]"
        table.insert(ZoneOptions, label)
        ZoneLabelById[index] = label
        ZoneIdByLabel[label] = index
    end

    add(0, GetZoneName(0))
    local total = GetTotalZones()
    for i = 1, total do
        add(i, GetZoneName(i))
    end
end

BuildZoneOptions()

local FadeGui = nil

local function EnsureFade()
    if FadeGui and FadeGui.Parent then return FadeGui end
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return nil end
    local gui = Instance.new("ScreenGui")
    gui.Name = "TeleportFadeLocal"
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 45
    gui.IgnoreGuiInset = true
    gui.Parent = pg
    local frame = Instance.new("Frame")
    frame.Name = "Fade"
    frame.BackgroundColor3 = Color3.new(0, 0, 0)
    frame.BackgroundTransparency = 1
    frame.BorderSizePixel = 0
    frame.Size = UDim2.fromScale(1, 1)
    frame.Visible = false
    frame.Active = true
    frame.Parent = gui
    FadeGui = gui
    return gui
end

local function FadeIn()
    local gui = EnsureFade()
    if not gui then return end
    local frame = gui:FindFirstChild("Fade")
    if not frame then return end
    frame.Visible = true
    frame.BackgroundTransparency = 1
    local tween = TweenService:Create(frame, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        BackgroundTransparency = 0,
    })
    tween:Play()
    tween.Completed:Wait()
end

local function FadeOut()
    local gui = FadeGui
    if not gui then return end
    local frame = gui:FindFirstChild("Fade")
    if not frame then return end
    local tween = TweenService:Create(frame, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
        BackgroundTransparency = 1,
    })
    tween:Play()
    tween.Completed:Wait()
    frame.Visible = false
end

local function WaitForLanding(oldPos)
    local start = os.clock()
    local moved = oldPos == nil
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude

    while os.clock() - start < 1.2 do
        local character = LocalPlayer and LocalPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if root then
            if not moved then
                moved = ((root.Position - oldPos).Magnitude > 6) and true or (os.clock() - start > 0.35)
            end
            if moved then
                rayParams.FilterDescendantsInstances = { character }
                local hit = workspace:Raycast(root.Position, Vector3.new(0, -40, 0), rayParams)
                if hit then
                    return true
                end
            end
        end
        RunService.Heartbeat:Wait()
    end

    return false
end

local function TeleportToZone(index)
    if not State or type(State.action) ~= "function" then
        return false, "State module not loaded."
    end
    if State.loaded ~= true then
        return false, "Game data is not loaded yet."
    end
    if teleportInProgress then
        return false, "A teleport is already in progress."
    end
    local lockedReason = GetLockedReason(index)
    if lockedReason then
        return false, lockedReason
    end

    teleportInProgress = true
    local root = GetLocalRoot()
    local oldPos = root and root.Position or nil

    FadeIn()
    local ok, accepted = pcall(State.action, "teleport", index)
    if ok and accepted then
        WaitForLanding(oldPos)
        if UnifiedStartCharacter and LocalPlayer.Character == UnifiedStartCharacter then
            local CurrentRoot = GetLocalRoot()
            if CurrentRoot then
                UnifiedStartCFrame = CurrentRoot.CFrame
            end
        end
    end
    FadeOut()
    teleportInProgress = false

    if not ok then
        return false, "Teleport request failed."
    end
    if not accepted then
        return false, "The game rejected the teleport request."
    end
    return true, "Teleported to " .. GetZoneName(index) .. "."
end

local AutoGolden = false
local AutoRainbow = false
local AutoEquipBest = false
local AutoEquipBusy = false
local AutoEquipLastRun = 0
local AutoEquipRetryAfter = 0
local AutoEquipLastFailureNotice = 0
local AutoEquipLastFailure = nil
local IncludeHigherLevels = false
local SelectedPet = { golden = nil, rainbow = nil }
local AmountPerRoll = { golden = 1, rainbow = 1 }
local PetDropdowns = {}
local AmountInputs = {}
local PetOptionMaps = { golden = {}, rainbow = {} }
local MachineLastAttempt = {}
local MachineLastMissingMachineWarning = {}

local function GetMachineCategory(Definition)
    if Definition.output == "rainbow" or Definition.input == "golden" then
        return "rainbow"
    end
    return "golden"
end

local function GetMachineZones(Definition)
    if type(Definition.zones) == "table" then return Definition.zones end
    return { Definition.zone or 1 }
end

local function GetCategoryMachineDefinition(Category)
    if not Features.Machines then return nil, nil end
    local PlayerZone = GetCurrentZone()
    local FallbackKind, FallbackDefinition = nil, nil

    for _, MachineKind in ipairs(Config.MACHINE_ORDER or {}) do
        local Definition = Config.MACHINES and Config.MACHINES[MachineKind]
        if type(Definition) == "table" and GetMachineCategory(Definition) == Category then
            if not FallbackDefinition then
                FallbackKind, FallbackDefinition = MachineKind, Definition
            end
            if (tonumber(Definition.zone) or 1) <= PlayerZone then
                return MachineKind, Definition
            end
        end
    end

    return FallbackKind, FallbackDefinition
end

local function IsValidRingRadius(Value)
    return type(Value) == "number" and Value >= 2 and Value <= 30
end

local function GetMachineBounds(Model, Spot)
    local Center = Vector3.new(
        Spot.Position.X,
        Spot.Position.Y - Spot.Size.Y / 2,
        Spot.Position.Z
    )
    local FallbackRadius = math.min(Spot.Size.X, Spot.Size.Z) / 2 + 0.5
    local Radius = FallbackRadius
    local Ring = Model and Model:FindFirstChild("Ring")

    if Ring and (Ring:IsA("BasePart") or Ring:IsA("Model")) then
        local AttributeRadius = tonumber(Ring:GetAttribute("RingRadius"))
        if IsValidRingRadius(AttributeRadius) then
            Radius = AttributeRadius
        else
            Radius = nil
        end

        if Ring:IsA("BasePart") then
            Center = Ring.Position
            if not Radius then
                Radius = math.max(Ring.Size.X, Ring.Size.Y, Ring.Size.Z) / 2
            end
        else
            local PivotSuccess, Pivot = pcall(function() return Ring:GetPivot() end)
            if PivotSuccess and Pivot then Center = Pivot.Position end

            if not Radius then
                local BoundsSuccess, _, BoundsSize = pcall(function() return Ring:GetBoundingBox() end)
                if BoundsSuccess and BoundsSize then
                    Radius = math.max(BoundsSize.X, BoundsSize.Z) / 2
                end
            end
        end

        if not IsValidRingRadius(Radius) then Radius = FallbackRadius end
    end

    return Center, Radius
end

local function IsInsideMachine(Root, Machine)
    if not Root or not Machine or not Machine.Spot or not Machine.Spot.Parent then
        return false
    end

    local DeltaX = Root.Position.X - Machine.Center.X
    local DeltaZ = Root.Position.Z - Machine.Center.Z
    local HorizontalDistance = math.sqrt(DeltaX * DeltaX + DeltaZ * DeltaZ)
    local VerticalDistance = Root.Position.Y - Machine.Center.Y

    return HorizontalDistance <= Machine.Radius + 0.35
        and VerticalDistance > -3
        and VerticalDistance < 12
end

local function FindNearestMachine(Category)
    if not Features.Machines then return nil end
    local World = workspace:FindFirstChild("World")
    local ZonesFolder = World and World:FindFirstChild("Zones")
    if not ZonesFolder then return nil end

    local Root = GetLocalRoot()
    local BestMachine = nil
    local BestDistance = math.huge
    local PlayerZone = GetCurrentZone()

    for _, MachineKind in ipairs(Config.MACHINE_ORDER or {}) do
        local Definition = Config.MACHINES and Config.MACHINES[MachineKind]

        if type(MachineKind) == "string"
            and type(Definition) == "table"
            and GetMachineCategory(Definition) == Category
            and (tonumber(Definition.zone) or 1) <= PlayerZone then

            for _, ZoneValue in ipairs(GetMachineZones(Definition)) do
                local ZoneNumber = tonumber(ZoneValue)
                if ZoneNumber then
                    local ZoneFolder = ZonesFolder:FindFirstChild("Zone" .. tostring(ZoneNumber))
                    local Model = ZoneFolder and ZoneFolder:FindFirstChild("Machine_" .. MachineKind)
                    local Spot = Model and Model:FindFirstChild("Spot")

                    if Spot and Spot:IsA("BasePart") then
                        local Center, Radius = GetMachineBounds(Model, Spot)
                        local Distance = Root and (Root.Position - Center).Magnitude or 0

                        if Distance < BestDistance then
                            BestDistance = Distance
                            BestMachine = {
                                Kind = MachineKind,
                                Definition = Definition,
                                Model = Model,
                                Spot = Spot,
                                Center = Center,
                                Radius = Radius,
                                Zone = ZoneNumber
                            }
                        end
                    end
                end
            end
        end
    end

    return BestMachine
end

local function TeleportToMachine(Machine)
    if not Machine or not Machine.Center then return false end

    for _ = 1, 3 do
        local Root = GetLocalRoot()
        if not Root then
            task.wait(0.2)
        elseif IsInsideMachine(Root, Machine) then
            return true
        else
            local Moved = UnifiedTeleportToPosition(Machine.Center)
            if not Moved then return false end
            task.wait(0.3)

            Root = GetLocalRoot()
            if IsInsideMachine(Root, Machine) then
                return true
            end
        end
    end

    return false
end

local function GetRollLimit(Definition)
    local Chance = tonumber(Definition.CHANCE) or 0.04
    local ChanceLimit = Chance > 0 and math.ceil(1 / Chance - 1e-6) or 1
    local ConfiguredMaximum = tonumber(Definition.MAX) or ChanceLimit
    local Maximum = math.min(math.floor(ConfiguredMaximum), ChanceLimit)
    return math.max(1, Maximum)
end

local function IsPetAcceptedByMachine(Pet, Definition)
    if type(Pet) ~= "table" or type(Pet.id) ~= "string" or type(Definition) ~= "table" then
        return false
    end

    local PetDefinition = Config.PETS and Config.PETS[Pet.id]
    if type(PetDefinition) ~= "table" or PetDefinition.noMachine == true or Pet.r == true then
        return false
    end

    if Definition.input == "golden" then
        return Pet.g == true
    end

    return Pet.g ~= true
end

local function GetEquippedKeySet(Data)
    local Equipped = {}
    local EquippedList = type(Data) == "table" and type(Data.eq) == "table" and Data.eq or {}
    for _, InventoryKey in ipairs(EquippedList) do
        Equipped[tostring(InventoryKey)] = true
    end
    return Equipped
end

local function GetEligiblePetGroups(Definition)
    local Groups = {}
    local Data = State and State.data

    if type(Data) ~= "table" or type(Data.pets) ~= "table" then
        return Groups
    end

    local Equipped = GetEquippedKeySet(Data)

    for InventoryKey, Pet in pairs(Data.pets) do
        if IsPetAcceptedByMachine(Pet, Definition) then
            local Level = math.max(1, math.floor(tonumber(Pet.lv) or 1))
            local IsAllowedLevel = IncludeHigherLevels or Level == 1
            local IsEquipped = Equipped[tostring(InventoryKey)] == true

            if IsAllowedLevel and not IsEquipped then
                Groups[Pet.id] = Groups[Pet.id] or {}
                table.insert(Groups[Pet.id], {
                    Key = InventoryKey,
                    Level = Level
                })
            end
        end
    end

    for _, PetList in pairs(Groups) do
        table.sort(PetList, function(A, B)
            if A.Level ~= B.Level then return A.Level < B.Level end
            return tostring(A.Key) < tostring(B.Key)
        end)
    end

    return Groups
end

local function GetPetDropdownInventory(Definition)
    local Counts = {}
    local Data = State and State.data
    if type(Data) ~= "table" or type(Data.pets) ~= "table" then
        return Counts
    end

    local Equipped = GetEquippedKeySet(Data)
    for InventoryKey, Pet in pairs(Data.pets) do
        if IsPetAcceptedByMachine(Pet, Definition) then
            local Count = Counts[Pet.id]
            if not Count then
                Count = { Total = 0, Ready = 0, Equipped = 0, Protected = 0 }
                Counts[Pet.id] = Count
            end

            Count.Total = Count.Total + 1
            local Level = math.max(1, math.floor(tonumber(Pet.lv) or 1))
            local IsEquipped = Equipped[tostring(InventoryKey)] == true
            if IsEquipped then
                Count.Equipped = Count.Equipped + 1
            elseif not IncludeHigherLevels and Level > 1 then
                Count.Protected = Count.Protected + 1
            else
                Count.Ready = Count.Ready + 1
            end
        end
    end

    return Counts
end

local function GetPetDisplayName(PetId)
    local Definition = Config.PETS and Config.PETS[PetId]
    if type(Definition) == "table" then
        local Name = Definition.name or Definition.Name
            or Definition.displayName or Definition.DisplayName
            or Definition.title or Definition.Title
        if type(Name) == "string" and Name ~= "" then return Name end
    end
    return PetId
end

local function BuildPetOptions(Category)
    local _, Definition = GetCategoryMachineDefinition(Category)
    local Options = { "Select a pet" }
    local OptionMap = {}
    local LabelByPetId = {}

    if not Definition then
        return Options, OptionMap, LabelByPetId
    end

    -- Show every owned pet type that this machine accepts, including equipped
    -- and higher-level copies. Ready count still follows the safety filters.
    local Inventory = GetPetDropdownInventory(Definition)
    local PetIds = {}

    for PetId in pairs(Inventory) do table.insert(PetIds, PetId) end

    table.sort(PetIds, function(A, B)
        local NameA = GetPetDisplayName(A):lower()
        local NameB = GetPetDisplayName(B):lower()
        if NameA == NameB then return A < B end
        return NameA < NameB
    end)

    for _, PetId in ipairs(PetIds) do
        local Count = Inventory[PetId]
        local Label = string.format(
            "%s [%s] - Ready %d / Owned %d",
            GetPetDisplayName(PetId),
            PetId,
            Count.Ready,
            Count.Total
        )
        table.insert(Options, Label)
        OptionMap[Label] = PetId
        LabelByPetId[PetId] = Label
    end

    return Options, OptionMap, LabelByPetId
end

local function RefreshPetDropdown(Category)
    local Options, OptionMap, LabelByPetId = BuildPetOptions(Category)
    PetOptionMaps[Category] = OptionMap

    local CurrentPetId = SelectedPet[Category]
    local SelectedLabel = CurrentPetId and LabelByPetId[CurrentPetId] or nil

    if not SelectedLabel then
        SelectedPet[Category] = nil
        SelectedLabel = Options[1]
    end

    local Dropdown = PetDropdowns[Category]
    if Dropdown then
        local Success, ErrorMessage = pcall(function()
            Dropdown:Refresh(Options)
            Dropdown:Select(SelectedLabel)
        end)

        if not Success then
            warn("[Auto Craft] Could not refresh " .. Category .. " pet list:", ErrorMessage)
        end
    end
end

local function GetSelectedPetList(Category, Definition)
    local PetId = SelectedPet[Category]
    if not PetId then return nil, nil end
    local Groups = GetEligiblePetGroups(Definition)
    return PetId, Groups[PetId]
end

local function IsCategoryEnabled(Category)
    return (Category == "golden" and AutoGolden)
        or (Category == "rainbow" and AutoRainbow)
end

local function CraftCategory(Category)
    if not IsCategoryEnabled(Category) then return false end

    local Machine = FindNearestMachine(Category)
    if not Machine then
        if not MachineLastMissingMachineWarning[Category]
            or os.clock() - MachineLastMissingMachineWarning[Category] > 8 then
            MachineLastMissingMachineWarning[Category] = os.clock()
            warn("[Auto Craft] No unlocked " .. Category .. " machine or Spot was found.")
        end
        return false
    end

    MachineLastMissingMachineWarning[Category] = nil

    local PetId, PetList = GetSelectedPetList(Category, Machine.Definition)
    if not PetId then return false end

    if not PetList or #PetList == 0 then
        RefreshPetDropdown(Category)
        return false
    end

    local RollLimit = GetRollLimit(Machine.Definition)
    local RequestedAmount = math.max(1, math.floor(tonumber(AmountPerRoll[Category]) or 1))
    local Amount = math.min(RequestedAmount, #PetList, RollLimit)
    local AttemptKey = tostring(Machine.Kind) .. ":" .. PetId
    local LastTime = MachineLastAttempt[AttemptKey] or 0

    if Amount < 1 or os.clock() - LastTime < 5 then return false end

    if not TeleportToMachine(Machine) then
        warn("[Auto Craft] Could not enter the machine's pickup range:", Machine.Kind)
        return false
    end

    task.wait(0.15)
    if not IsCategoryEnabled(Category) then return false end
    if AutoSnow and HasLiveSnowflakes and HasLiveSnowflakes() then
        return false
    end

    MachineLastAttempt[AttemptKey] = os.clock()
    local RequestSuccess, ActionSuccess, Result, ErrorMessage = pcall(function()
        return State.action("machine", Machine.Kind, PetId, Amount)
    end)

    if RequestSuccess and ActionSuccess == true and type(Result) == "table" then
        print(string.format(
            "[Auto Craft] %s machine | %s x%d | %s",
            Category, PetId, Amount,
            Result.win == true and "Win" or "No win"
        ))
        task.wait(0.35)
        RefreshPetDropdown(Category)
        task.wait(0.45)
        return true
    end

    warn("[Auto Craft] Machine request failed:", Machine.Kind, PetId, ErrorMessage or Result or ActionSuccess)
    task.wait(1)
    return false
end

local function SetAmountPerRoll(Category, Text)
    local Requested = tonumber(Text)
    if not Requested then
        warn("[Auto Craft] Enter a valid number for " .. Category .. " pets per roll.")
        return
    end

    local _, Definition = GetCategoryMachineDefinition(Category)
    local Maximum = Definition and GetRollLimit(Definition) or 1
    local Amount = math.clamp(math.floor(Requested), 1, Maximum)
    AmountPerRoll[Category] = Amount

    if Amount ~= math.floor(Requested) then
        warn(string.format(
            "[Auto Craft] %s amount was limited to %d by the machine.",
            Category, Amount
        ))
    end
end

local function GetPetVariantRank(Pet)
    if Pet.r == true then return 3 end
    if Pet.g == true then return 2 end
    return 1
end

local function GetPetPowerScore(Pet)
    local PetDefinition = Config.PETS and Config.PETS[Pet.id]
    local Variant = Pet.r == true and "r" or (Pet.g == true)

    local CandidatePower = tonumber(Pet.power or Pet.Power)
    if not CandidatePower and type(Calc) == "table" and type(Calc.petPower) == "function" then
        local Success, Result = pcall(Calc.petPower, Pet.id, Variant)
        if Success and type(Result) == "number" then
            CandidatePower = Result
        end
        if not CandidatePower then
            local BaseSuccess, BaseResult = pcall(Calc.petPower, Pet.id, false)
            if BaseSuccess and type(BaseResult) == "number" then
                CandidatePower = BaseResult
            end
        end
    end

    if not CandidatePower and type(PetDefinition) == "table" then
        CandidatePower = tonumber(
            PetDefinition.power or PetDefinition.Power
            or PetDefinition.basePower or PetDefinition.BasePower
            or PetDefinition.value or PetDefinition.Value
        )
    end

    return CandidatePower or 0
end

local function GetEquipCapacity(Data)
    local Keys = {
        "maxEquipped", "maxEq", "eqMax", "equipSlots", "petSlots",
        "maxPetSlots", "petEquipSlots", "maxPetsEquipped"
    }

    local function ReadCapacity(Source)
        if type(Source) ~= "table" then return nil end
        for _, Key in ipairs(Keys) do
            local Value = tonumber(Source[Key])
            if Value and Value >= 1 then return math.floor(Value) end
        end
        return nil
    end

    local Capacity = ReadCapacity(Data)
    if not Capacity then Capacity = ReadCapacity(Data and Data.passes) end
    if not Capacity then
        Capacity = tonumber(
            Config.PET_SLOTS or Config.MAX_EQUIPPED_PETS
            or Config.EQUIP_SLOTS or Config.PET_EQUIP_SLOTS
            or Config.MAX_PET_SLOTS
        )
    end
    if not Capacity and LocalPlayer then
        for _, Attribute in ipairs({ "PetSlots", "MaxPetSlots", "EquipSlots", "MaxEquippedPets" }) do
            local Value = tonumber(LocalPlayer:GetAttribute(Attribute))
            if Value and Value >= 1 then
                Capacity = Value
                break
            end
        end
    end

    local Equipped = type(Data) == "table" and type(Data.eq) == "table" and #Data.eq or 0
    Capacity = math.max(tonumber(Capacity) or 3, Equipped)
    return math.max(1, math.floor(Capacity))
end

local function IsReservedForMachine(Pet)
    if AutoGolden and SelectedPet.golden == Pet.id then
        local _, Definition = GetCategoryMachineDefinition("golden")
        if Definition and IsPetAcceptedByMachine(Pet, Definition) then return true end
    end
    if AutoRainbow and SelectedPet.rainbow == Pet.id then
        local _, Definition = GetCategoryMachineDefinition("rainbow")
        if Definition and IsPetAcceptedByMachine(Pet, Definition) then return true end
    end
    return false
end

local function BuildBestEquipPlan()
    local Data = State and State.data
    if type(Data) ~= "table" or type(Data.pets) ~= "table" then
        return {}, {}, 0
    end

    local Candidates = {}
    for InventoryKey, Pet in pairs(Data.pets) do
        if type(Pet) == "table" and type(Pet.id) == "string"
            and type(Config.PETS and Config.PETS[Pet.id]) == "table"
            and not IsReservedForMachine(Pet) then
            table.insert(Candidates, {
                Key = InventoryKey,
                Power = GetPetPowerScore(Pet),
                Level = math.max(1, math.floor(tonumber(Pet.lv) or 1)),
                Variant = GetPetVariantRank(Pet),
                Id = Pet.id,
            })
        end
    end

    table.sort(Candidates, function(A, B)
        if A.Power ~= B.Power then return A.Power > B.Power end
        if A.Level ~= B.Level then return A.Level > B.Level end
        if A.Variant ~= B.Variant then return A.Variant > B.Variant end
        return tostring(A.Key) < tostring(B.Key)
    end)

    local Capacity = GetEquipCapacity(Data)
    local Targets, TargetSet = {}, {}
    for Index = 1, math.min(Capacity, #Candidates) do
        local Key = Candidates[Index].Key
        Targets[#Targets + 1] = Key
        TargetSet[tostring(Key)] = true
    end

    local CurrentSet = GetEquippedKeySet(Data)
    local Changes = {}
    for _, Key in ipairs(type(Data.eq) == "table" and Data.eq or {}) do
        if not TargetSet[tostring(Key)] then
            Changes[#Changes + 1] = Key
        end
    end
    for _, Key in ipairs(Targets) do
        if not CurrentSet[tostring(Key)] then
            Changes[#Changes + 1] = Key
        end
    end

    return Changes, TargetSet, Capacity
end

local function HasBestEquipWork()
    if not AutoEquipBest or not Features.PetEquip or State.loaded ~= true
        or os.clock() < AutoEquipRetryAfter then
        return false
    end
    local Changes = BuildBestEquipPlan()
    return #Changes > 0
end

local function TryEquipBestPets()
    if not AutoEquipBest or AutoEquipBusy or not Features.PetEquip or State.loaded ~= true then
        return false, "Pet inventory is not ready."
    end

    if os.clock() - AutoEquipLastRun < 2 or os.clock() < AutoEquipRetryAfter then
        return false, "Equip cooldown."
    end

    local Changes = BuildBestEquipPlan()
    if #Changes == 0 then return false, "Your best pets are already equipped." end

    AutoEquipBusy = true
    AutoEquipLastRun = os.clock()
    local Changed = 0

    for _, InventoryKey in ipairs(Changes) do
        if not AutoEquipBest then break end

        local BeforeSet = GetEquippedKeySet(State.data)
        local WasEquipped = BeforeSet[tostring(InventoryKey)] == true
        local ShouldBeEquipped = not WasEquipped
        local CallSuccess, ActionSuccess, Result, ActionError = pcall(
            State.action,
            "equip",
            InventoryKey
        )

        local Updated = false
        if CallSuccess and ActionSuccess == true then
            for _ = 1, 6 do
                task.wait(0.12)
                local CurrentSet = GetEquippedKeySet(State.data)
                if (CurrentSet[tostring(InventoryKey)] == true) == ShouldBeEquipped then
                    Updated = true
                    break
                end
            end
        end

        if CallSuccess and ActionSuccess == true and Updated then
            Changed = Changed + 1
        else
            local Reason = tostring(
                ActionError or Result or ActionSuccess
                or "The equipped-pet list did not update after the request."
            )
            AutoEquipRetryAfter = os.clock() + 20
            if os.clock() - AutoEquipLastFailureNotice > 8 or AutoEquipLastFailure ~= Reason then
                AutoEquipLastFailureNotice = os.clock()
                AutoEquipLastFailure = Reason
                warn("[Auto Equip Best] Equip request was rejected or not confirmed: " .. Reason)
                Notify("Auto Equip Best", "The game did not confirm the equip change. Check the output.")
            end
            break
        end
    end

    AutoEquipBusy = false
    if Changed > 0 then
        AutoEquipRetryAfter = 0
        AutoEquipLastFailure = nil
        RefreshPetDropdown("golden")
        RefreshPetDropdown("rainbow")
        return true, "Updated " .. tostring(Changed) .. " pet slot(s)."
    end
    return false, "No equip changes were accepted."
end

HasLiveSnowflakes = function()
    if not AutoSnow or not SnowAvailable then return false end

    local Now = os.clock()
    local HasLive = false

    for Id, Flake in pairs(ActiveFlakes) do
        local SpawnedAt = tonumber(Flake.SpawnedAt) or Now
        local Life = tonumber(Flake.Life) or SnowFlakeLife

        if Now - SpawnedAt >= Life then
            ActiveFlakes[Id] = nil
            SnowLastAttempt[Id] = nil
            SnowRetryAfter[Id] = nil
        else
            HasLive = true
        end
    end

    return HasLive
end

local function CollectNextSnowflake()
    if not AutoSnow or not SnowAvailable then return false end

    local Root = GetLocalRoot()
    if not Root then return false end

    local Id, Flake = FindNextFlake(Root)
    if not Id or not Flake then return false end

    local TargetPosition = Flake.Position
    local HorizontalDistance = Vector2.new(
        Root.Position.X - TargetPosition.X,
        Root.Position.Z - TargetPosition.Z
    ).Magnitude
    local VerticalDistance = math.abs(Root.Position.Y - TargetPosition.Y)

    if HorizontalDistance > SnowPickRadius or VerticalDistance >= 12 then
        local Moved, MoveError = SnowTeleportToFlake(TargetPosition)
        if not Moved then
            warn("[Climb] Snowflake teleport failed: " .. tostring(MoveError))
            return false
        end
        task.wait(0.22)
    end

    if not AutoSnow or not ActiveFlakes[Id] then return false end

    task.wait(0.22)
    if not AutoSnow or not ActiveFlakes[Id] then return false end

    SnowLastAttempt[Id] = os.clock()
    local Success, ErrorMessage = pcall(function()
        SnowGrab:FireServer(Id)
    end)

    if not Success then
        warn("[Climb] Snowflake claim failed: " .. tostring(ErrorMessage))
        task.wait(0.35)
    else
        task.wait(0.25)
    end

    return true
end

GetMachineWorkState = function(Category)
    if not IsCategoryEnabled(Category) then return false, false end

    local Machine = FindNearestMachine(Category)
    if not Machine then return false, false end

    local PetId, PetList = GetSelectedPetList(Category, Machine.Definition)
    if not PetId or not PetList or #PetList < 1 then
        return false, false
    end

    local AttemptKey = tostring(Machine.Kind) .. ":" .. tostring(PetId)
    local LastTime = MachineLastAttempt[AttemptKey] or 0
    local Ready = os.clock() - LastTime >= 5

    return true, Ready
end

local function AnyPriorityAutomationEnabled()
    return AutoHatch or AutoSnow or AutoGolden or AutoRainbow or AutoEquipBest
end

local function AnyTeleportAutomationEnabled()
    return AutoHatch or AutoSnow or AutoGolden or AutoRainbow
end

local function RestoreUnifiedStartPosition()
    while teleportInProgress or UnifiedTeleportBusy do
        task.wait(0.1)
    end

    if UnifiedStartCharacter and LocalPlayer.Character == UnifiedStartCharacter and UnifiedStartCFrame then
        UnifiedTeleportToCFrame(UnifiedStartCFrame)
    end

    UnifiedStartCharacter = nil
    UnifiedStartCFrame = nil
end

local function RunUnifiedAutomation()
    while AnyPriorityAutomationEnabled() do
        if not AnyTeleportAutomationEnabled() and UnifiedStartCFrame then
            RestoreUnifiedStartPosition()
        end

        if AnyTeleportAutomationEnabled() and not UnifiedStartCFrame then
            local SessionRoot = GetLocalRoot()
            if SessionRoot then
                UnifiedStartCharacter = LocalPlayer.Character
                UnifiedStartCFrame = SessionRoot.CFrame
            end
        end

        if teleportInProgress or UnifiedTeleportBusy then
            task.wait(0.1)
        elseif AutoSnow and HasLiveSnowflakes() then
            -- Priority 1: collect every live snowflake before other travel tasks.
            local Success, Result = pcall(CollectNextSnowflake)
            if not Success then
                warn("[Climb] Unified snowflake task failed: " .. tostring(Result))
            end
            task.wait(0.08)
        else
            local GoldenPending, GoldenReady = GetMachineWorkState("golden")
            local RainbowPending, RainbowReady = GetMachineWorkState("rainbow")

            if GoldenPending and GoldenReady then
                -- Priority 2: Golden machine.
                local Success, Result = pcall(CraftCategory, "golden")
                if not Success then
                    warn("[Climb] Golden machine task failed: " .. tostring(Result))
                    task.wait(0.5)
                else
                    task.wait(Result and 0.12 or 0.25)
                end
            elseif RainbowPending and RainbowReady then
                -- Priority 2: Rainbow machine.
                local Success, Result = pcall(CraftCategory, "rainbow")
                if not Success then
                    warn("[Climb] Rainbow machine task failed: " .. tostring(Result))
                    task.wait(0.5)
                else
                    task.wait(Result and 0.12 or 0.25)
                end
            elseif GoldenPending or RainbowPending then
                -- A machine has eligible pets but is still in its request cooldown.
                task.wait(0.15)
            elseif AutoEquipBest and HasBestEquipWork() then
                -- Equip maintenance runs after snowflakes and machine crafting,
                -- but before hatching; the scheduler resumes hatching once stable.
                local Success, Changed, Message = pcall(TryEquipBestPets)
                if not Success then
                    warn("[Climb] Auto Equip Best failed: " .. tostring(Changed))
                    task.wait(0.75)
                elseif Changed then
                    task.wait(0.35)
                else
                    task.wait(0.8)
                end
            elseif AutoHatch then
                -- Priority 3: hatch only when snow and machine work are not pending.
                if State.loaded ~= true or not SelectedEggId or not HatchAvailable or IsHatchBusy() then
                    task.wait(0.15)
                else
                    local Success, Opened, Message = pcall(TryHatch)
                    if not Success then
                        warn("[Climb] Unified hatch task failed: " .. tostring(Opened))
                        task.wait(0.5)
                    elseif not Opened then
                        if Message and os.clock() - HatchLastErrorNotice > 5 then
                            HatchLastErrorNotice = os.clock()
                            Notify("Auto Hatch Eggs", Message)
                        end
                        task.wait(Message and string.find(Message, "Need ", 1, true) == 1 and 1 or 0.75)
                    else
                        task.wait(HatchCooldown)
                    end
                end
            else
                task.wait(0.15)
            end
        end
    end

    if not AnyPriorityAutomationEnabled() then
        RestoreUnifiedStartPosition()
    end

    UnifiedCoordinatorRunning = false

    if AnyPriorityAutomationEnabled() then
        StartUnifiedAutomation()
    end
end

StartUnifiedAutomation = function()
    if not AnyPriorityAutomationEnabled() then
        return
    end

    if AnyTeleportAutomationEnabled() and not UnifiedStartCFrame then
        local Root = GetLocalRoot()
        if Root then
            UnifiedStartCharacter = LocalPlayer.Character
            UnifiedStartCFrame = Root.CFrame
        end
    end

    if UnifiedCoordinatorRunning then
        return
    end

    UnifiedCoordinatorRunning = true
    task.spawn(RunUnifiedAutomation)
end

local function StartMachineWorker()
    if StartUnifiedAutomation then
        StartUnifiedAutomation()
    end
end

local Window = WindUI:CreateWindow({
    Title = "[🌲] Climb The Leaderboard",
    Icon = "lucide:sparkles",
    Author = "by Ovei",
    Folder = "ClimbTheLeaderboard",
    Size = UDim2.fromOffset(560, 540),
    Theme = "Dark",
    Resizable = true,
    ToggleKey = Enum.KeyCode.RightShift,
})

local callbacksReady = false

local MainTab = Window:Tab({ Title = "Main", Icon = "lucide:mouse-pointer-click" })

MainTab:Toggle({
    Title = "Auto Tap",
    Desc = Features.Tap and "Automatically taps as fast as the game allows." or "Tap module not loaded.",
    Icon = "lucide:mouse-pointer-click",
    Type = "Checkbox",
    Value = false,
    Flag = "AutoTap",
    Callback = function(state)
        AutoTap = state
        if callbacksReady then
            Notify("Auto Tap", state and "Enabled" or "Disabled")
        end
    end,
})

MainTab:Divider()

MainTab:Toggle({
    Title = "Auto Equip Best",
    Desc = Features.PetEquip and "Automatically equips your highest-power pets after snowflake and machine tasks." or "Pet equip data is unavailable.",
    Icon = "lucide:award",
    Type = "Checkbox",
    Value = false,
    Flag = "AutoEquipBest",
    Callback = function(state)
        if state and not Features.PetEquip then
            Notify("Auto Equip Best", "Pet inventory or equip action is unavailable.")
            return
        end
        AutoEquipBest = state
        if state then
            AutoEquipRetryAfter = 0
            AutoEquipLastFailure = nil
        end
        StartMachineWorker()
        if callbacksReady then
            Notify("Auto Equip Best", state and "Enabled" or "Disabled")
        end
    end,
})

MainTab:Divider()

MainTab:Toggle({
    Title = "Auto Claim Quest Rewards",
    Desc = Features.Quests and "Automatically claims completed quests as soon as they are ready." or "Quest modules not loaded.",
    Icon = "lucide:gift",
    Type = "Checkbox",
    Value = false,
    Flag = "AutoClaimQuests",
    Callback = function(state)
        AutoClaimQuests = state
        if callbacksReady then
            Notify("Auto Claim Quests", state and "Enabled" or "Disabled")
        end
    end,
})

MainTab:Button({
    Title = "Claim All Quests Now",
    Desc = "Claims every completed quest immediately.",
    Icon = "lucide:gift",
    Callback = function()
        if not Features.Quests then
            Notify("Claim Quests", "Quest modules not loaded yet.")
            return
        end
        task.spawn(function()
            local count = 0
            for _ = 1, 20 do
                if tryClaimOneQuest() then
                    count = count + 1
                    task.wait(0.35)
                else
                    break
                end
            end
            Notify("Claim Quests", count > 0 and ("Claimed " .. count .. " quest(s).") or "No claimable quests.")
        end)
    end,
})

local HatchTab = Window:Tab({ Title = "Eggs", Icon = "lucide:egg" })

local EggDropdown = HatchTab:Dropdown({
    Title = "Select Egg",
    Desc = HatchAvailable and "Choose which egg to hatch. The script moves to its stand automatically." or "Hatch feature unavailable in this executor.",
    Values = #EggOptions > 0 and EggOptions or { "No eggs found" },
    Value = SelectedEggLabel or "No eggs found",
    Callback = function(option)
        SelectedEggLabel = option
        SelectedEggId = EggIdByLabel[option]
        RestartHatchWorker()
    end,
})

local AmountDropdown = HatchTab:Dropdown({
    Title = "Eggs Per Request",
    Desc = "Choose how many eggs to open each time.",
    Values = AmountOptions,
    Value = AmountOptionByValue[SelectedAmount] or AmountOptions[1],
    Callback = function(option)
        SelectedAmount = AmountByOption[option] or SelectedAmount
    end,
})

HatchTab:Button({
    Title = "Refresh Eggs",
    Desc = "Reload the available eggs and select a nearby egg when detected.",
    Icon = "lucide:refresh-cw",
    Callback = function()
        BuildEggOptions()
        BuildAmountOptions()
        local found = SyncNearbyEgg()
        EggDropdown:Refresh(#EggOptions > 0 and EggOptions or { "No eggs found" })
        if SelectedEggLabel then EggDropdown:Select(SelectedEggLabel) end
        AmountDropdown:Refresh(AmountOptions)
        AmountDropdown:Select(AmountOptionByValue[SelectedAmount] or AmountOptions[1])
        Notify("Eggs Refreshed", found and "Selected the egg stand you are near." or "Choose an egg from the refreshed list.")
    end,
})

HatchTab:Toggle({
    Title = "Auto Hatch",
    Desc = HatchAvailable and "Lowest priority: pauses while live snowflakes or eligible machine crafts are waiting." or "Hatch feature unavailable in this executor.",
    Icon = "lucide:egg",
    Type = "Checkbox",
    Value = false,
    Flag = "AutoHatch",
    Callback = function(state)
        if state and not HatchAvailable then
            Notify("Auto Hatch", "Hatch feature unavailable in this executor.")
            return
        end
        AutoHatch = state
        RestartHatchWorker()
        if callbacksReady then
            Notify("Auto Hatch", state and "Enabled" or "Disabled")
        end
    end,
})

local IndexTab = Window:Tab({ Title = "Index", Icon = "lucide:book-open" })

IndexTab:Button({
    Title = "Refresh Index Rewards",
    Desc = "Check how many index rewards are currently claimable.",
    Icon = "lucide:refresh-cw",
    Callback = function()
        if not Features.Index then
            Notify("Index Rewards", "Index module not loaded.")
            return
        end
        local count = GetClaimableIndexCount()
        Notify("Index Rewards Refreshed", "Claimable rewards: " .. tostring(count))
    end,
})

IndexTab:Button({
    Title = "Claim All Index Rewards",
    Desc = "Claim all currently available index rewards once.",
    Icon = "lucide:gift",
    Callback = function()
        local _, message = ClaimAllIndex()
        Notify("Index Claim", message)
    end,
})

IndexTab:Toggle({
    Title = "Auto Claim Index Rewards",
    Desc = Features.Index and "Automatically claim all rewards whenever the game reports claimable index rewards." or "Index module not loaded.",
    Icon = "lucide:book-open-check",
    Type = "Checkbox",
    Value = false,
    Flag = "AutoClaimIndex",
    Callback = function(state)
        if state and not Features.Index then
            Notify("Auto Claim Index", "Index module not loaded.")
            return
        end
        AutoClaimIndex = state
        RestartIndexWorker()
        if callbacksReady then
            Notify("Auto Claim Index", state and "Enabled" or "Disabled")
        end
    end,
})

local EventTab = Window:Tab({ Title = "Event", Icon = "lucide:snowflake" })

EventTab:Toggle({
    Title = "Auto Claim Snowflakes",
    Desc = SnowAvailable and "Highest priority: pauses hatching and machines while live snowflakes remain." or "Winter event modules not loaded.",
    Icon = "lucide:snowflake",
    Type = "Checkbox",
    Value = false,
    Flag = "AutoSnow",
    Callback = function(state)
        if state and not SnowAvailable then
            Notify("Auto Claim Snowflakes", "Winter event modules not loaded.")
            return
        end
        if state and not (Config and Config.XMAS and Config.XMAS.ON == true) then
            Notify("Auto Claim Snowflakes", "Winter event is not active.")
            return
        end
        AutoSnow = state
        RestartSnowWorker()
        if callbacksReady then
            Notify("Auto Claim Snowflakes", state and "Enabled" or "Disabled")
        end
    end,
})

local TeleportTab = Window:Tab({ Title = "Teleport", Icon = "lucide:map-pin" })

local selectedZoneId = GetCurrentZone()

local ZoneDropdown = TeleportTab:Dropdown({
    Title = "Select Zone",
    Desc = "Choose a zone to teleport to. Locked zones show their requirement when tried.",
    Values = ZoneOptions,
    Value = ZoneLabelById[selectedZoneId] or ZoneLabelById[0] or ZoneOptions[1] or "",
    Callback = function(option)
        selectedZoneId = ZoneIdByLabel[option] or 0
    end,
})

TeleportTab:Button({
    Title = "Refresh Zone List",
    Desc = "Reload the zone list from current game data and show your current zone.",
    Icon = "lucide:refresh-cw",
    Callback = function()
        BuildZoneOptions()
        if ZoneDropdown then
            pcall(function() ZoneDropdown:Refresh(ZoneOptions) end)
            local label = ZoneLabelById[selectedZoneId]
            if label then
                pcall(function() ZoneDropdown:Select(label) end)
            end
        end
        local current = GetCurrentZone()
        Notify("Zones Refreshed", "Current zone: " .. GetZoneName(current) .. " [Zone " .. tostring(current) .. "]")
    end,
})

TeleportTab:Divider()

TeleportTab:Button({
    Title = "Teleport Now",
    Desc = "Teleport to the selected zone.",
    Icon = "lucide:map-pin",
    Callback = function()
        if not State or not Config then
            Notify("Teleport", "Game modules not loaded yet.")
            return
        end
        task.spawn(function()
            local _, msg = TeleportToZone(selectedZoneId)
            Notify("Teleport", msg)
        end)
    end,
})

local RebirthTab = Window:Tab({ Title = "Rebirth", Icon = "lucide:refresh-cw" })

local RebirthDropdown = RebirthTab:Dropdown({
    Title = "Select Rebirth",
    Desc = "Choose how many rebirths to request each cycle.",
    Values = RebirthOptions,
    Value = "+1",
    Callback = function(option)
        RebirthSelectedAmount = RebirthAmountByOption[option] or RebirthSelectedAmount
        RebirthWorkerToken = RebirthWorkerToken + 1
        RestartRebirthWorker()
    end,
})

RebirthTab:Button({
    Title = "Refresh Rebirth Info",
    Desc = "Reload the amount list and read your current totals.",
    Icon = "lucide:refresh-cw",
    Callback = function()
        RebirthDropdown:Refresh(RebirthOptions)
        RebirthDropdown:Select(RebirthSelectedAmount == 10 and "+10" or (RebirthSelectedAmount == 100 and "+100" or "+1"))
        Notify("Rebirth Info", "Rebirths: " .. tostring(GetRebirthCount()) .. " | Clicks: " .. tostring(GetClicks()))
    end,
})

local RebirthAutoSelectedToggle
local RebirthAutoMaxToggle

RebirthAutoSelectedToggle = RebirthTab:Toggle({
    Title = "Auto Rebirth Selected",
    Desc = Features.Rebirth and "Automatically rebirth using the selected amount." or "Rebirth unavailable.",
    Icon = "lucide:repeat",
    Type = "Checkbox",
    Value = false,
    Flag = "RebirthAutoSelected",
    Callback = function(state)
        RebirthAutoSelected = state
        if RebirthAutoSelected and RebirthAutoMax then
            RebirthAutoMax = false
            if RebirthAutoMaxToggle then RebirthAutoMaxToggle:Set(false) end
        end
        RestartRebirthWorker()
        if callbacksReady then
            Notify("Auto Rebirth", state and "Selected amount enabled" or "Selected amount disabled")
        end
    end,
})

RebirthAutoMaxToggle = RebirthTab:Toggle({
    Title = "Auto Rebirth Max",
    Desc = Features.Rebirth and "Automatically request the maximum affordable rebirths." or "Rebirth unavailable.",
    Icon = "lucide:fast-forward",
    Type = "Checkbox",
    Value = false,
    Flag = "RebirthAutoMax",
    Callback = function(state)
        RebirthAutoMax = state
        if RebirthAutoMax and RebirthAutoSelected then
            RebirthAutoSelected = false
            if RebirthAutoSelectedToggle then RebirthAutoSelectedToggle:Set(false) end
        end
        RestartRebirthWorker()
        if callbacksReady then
            Notify("Auto Rebirth", state and "Max mode enabled" or "Max mode disabled")
        end
    end,
})

local MachinesTab = Window:Tab({ Title = "Machines", Icon = "lucide:star" })

local GoldenSection = MachinesTab:Section({
    Title = "Golden Machine",
    TextSize = 16,
})

local RainbowSection = MachinesTab:Section({
    Title = "Rainbow Machine",
    TextSize = 16,
})

local MachineOptionsSection = MachinesTab:Section({
    Title = "Options",
    TextSize = 16,
})

local GoldenOptions, GoldenOptionMap = BuildPetOptions("golden")
PetOptionMaps.golden = GoldenOptionMap

PetDropdowns.golden = GoldenSection:Dropdown({
    Title = "Select Pet",
    Desc = Features.Machines and "All owned regular pets accepted by the Golden machine are listed here." or "Machines module not loaded.",
    Values = GoldenOptions,
    Value = GoldenOptions[1],
    AllowNone = true,
    SearchBarEnabled = true,
    Callback = function(Option)
        SelectedPet.golden = PetOptionMaps.golden[Option]
    end,
})

AmountInputs.golden = GoldenSection:Input({
    Title = "Pets per Roll",
    Desc = "Number of copies to use in one Golden machine roll.",
    Value = "1",
    Type = "Input",
    Placeholder = "Enter amount",
    Callback = function(Value)
        SetAmountPerRoll("golden", Value)
    end,
})

GoldenSection:Toggle({
    Title = "Auto Craft Golden",
    Desc = "Runs after snowflake collection and before hatching when selected pets are available.",
    Icon = "lucide:sparkles",
    Type = "Checkbox",
    Value = false,
    Flag = "AutoGolden",
    Callback = function(Value)
        if Value and not Features.Machines then
            Notify("Auto Craft", "Machines module not loaded.")
            return
        end
        AutoGolden = Value
        StartMachineWorker()
        if callbacksReady then
            Notify("Auto Craft Golden", Value and "Enabled" or "Disabled")
        end
    end,
})

local RainbowOptions, RainbowOptionMap = BuildPetOptions("rainbow")
PetOptionMaps.rainbow = RainbowOptionMap

PetDropdowns.rainbow = RainbowSection:Dropdown({
    Title = "Select Pet",
    Desc = Features.Machines and "All owned Golden pets accepted by the Rainbow machine are listed here." or "Machines module not loaded.",
    Values = RainbowOptions,
    Value = RainbowOptions[1],
    AllowNone = true,
    SearchBarEnabled = true,
    Callback = function(Option)
        SelectedPet.rainbow = PetOptionMaps.rainbow[Option]
    end,
})

AmountInputs.rainbow = RainbowSection:Input({
    Title = "Pets per Roll",
    Desc = "Number of Golden copies to use in one Rainbow machine roll.",
    Value = "1",
    Type = "Input",
    Placeholder = "Enter amount",
    Callback = function(Value)
        SetAmountPerRoll("rainbow", Value)
    end,
})

RainbowSection:Toggle({
    Title = "Auto Craft Rainbow",
    Desc = "Runs after snowflake collection and before hatching when selected pets are available.",
    Icon = "lucide:sparkles",
    Type = "Checkbox",
    Value = false,
    Flag = "AutoRainbow",
    Callback = function(Value)
        if Value and not Features.Machines then
            Notify("Auto Craft", "Machines module not loaded.")
            return
        end
        AutoRainbow = Value
        StartMachineWorker()
        if callbacksReady then
            Notify("Auto Craft Rainbow", Value and "Enabled" or "Disabled")
        end
    end,
})

MachineOptionsSection:Toggle({
    Title = "Include Higher-Level Pets",
    Desc = "Off by default to protect pets above level 1.",
    Icon = "lucide:layers",
    Type = "Checkbox",
    Value = false,
    Flag = "IncludeHigherLevels",
    Callback = function(Value)
        IncludeHigherLevels = Value
        RefreshPetDropdown("golden")
        RefreshPetDropdown("rainbow")
        if callbacksReady then
            Notify("Auto Craft", Value and "Higher-level pets allowed" or "Only level 1 pets will be used")
        end
    end,
})

MachineOptionsSection:Button({
    Title = "Refresh Pet Lists",
    Desc = "Update the available pets and their inventory counts.",
    Icon = "lucide:refresh-cw",
    Callback = function()
        RefreshPetDropdown("golden")
        RefreshPetDropdown("rainbow")
        Notify("Auto Craft", "Pet lists refreshed.")
    end,
})

callbacksReady = true

Notify("[🌲] Climb The Leaderboard", "Loaded. Press Right Shift to toggle the UI.")
Window:Open()
