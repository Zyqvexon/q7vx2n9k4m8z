local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
if not player then
    return
end

local environment = _G
if type(getgenv) == "function" then
    local ok, result = pcall(getgenv)
    if ok and type(result) == "table" then
        environment = result
    end
end

local previousWindow = environment.SpearHatchAutomationWindow
if type(environment.SpearHatchAutomationCleanup) == "function" then
    pcall(environment.SpearHatchAutomationCleanup)
end
if type(environment.AutoThrowSpearCleanup) == "function" then
    pcall(environment.AutoThrowSpearCleanup)
end
if previousWindow then
    pcall(function()
        if type(previousWindow.Destroy) == "function" then
            previousWindow:Destroy()
        end
    end)
end

local windVersion = "1.6.66"
local windUrl = "https://github.com/Footagesus/WindUI/releases/download/" .. windVersion .. "/main.lua"
local httpOk, windSource = pcall(function()
    return game:HttpGet(windUrl)
end)
if not httpOk or type(windSource) ~= "string" then
    return
end

if type(loadstring) ~= "function" then
    return
end

local windOk, WindUI = pcall(function()
    local loader = loadstring(windSource)
    assert(type(loader) == "function", "WindUI loader compilation failed")
    return loader()
end)
if not windOk or type(WindUI) ~= "table" then
    return
end

pcall(function()
    WindUI:SetNotificationLower(true)
end)

local stopped = false
local featureEnabled = {
    AutoSpin = false,
    AutoSellAllCreatures = false,
    AutoTapTrainBonus = false,
    AutoThrowSpear = false,
    AutoUpgradeMachine = false,
    AutoEquipBestCreatures = false,
    AutoBuySpear = false,
    AutoEquipBestSpear = false,
    AutoClaimDailyRewards = false,
    AutoClaimPlaytimeRewards = false
}

local featureBusy = {}
local nextRunAt = {}
local automationConnections = {}
local lastStatus = "All automations are off."
local statusParagraph
local scriptStartedAt = os.clock()
local creatureRemoteBusy = false
local sellTravelInProgress = false
local spearShopBusy = false
local lastTrainingTapAt = 0
local creatureEquipChangeRevision = 0

local function notify(title, content, icon)
    pcall(function()
        WindUI:Notify({
            Title = title,
            Content = content,
            Icon = icon or "info",
            Duration = 2.5
        })
    end)
end

local function setStatus(message)
    if type(message) ~= "string" or message == "" or message == lastStatus then
        return
    end
    lastStatus = message
    if statusParagraph then
        pcall(function()
            statusParagraph:SetDesc(message)
        end)
    end
end

local function getSharedModule(name)
    local shared = ReplicatedStorage:FindFirstChild("Shared")
    local moduleScript = shared and shared:FindFirstChild(name)
    if not moduleScript or not moduleScript:IsA("ModuleScript") then
        return nil
    end
    local ok, result = pcall(require, moduleScript)
    if ok and type(result) == "table" then
        return result
    end
    return nil
end

local dailyConfig = getSharedModule("DailyRewardConfig")
local economyConfig = getSharedModule("EconomyConfig")
local throwConfig = getSharedModule("ThrowConfig")
local mapConfig = getSharedModule("MapConfig")

local function getRemote(name)
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local remote = remotes and remotes:FindFirstChild(name)
    if remote and remote:IsA("RemoteFunction") then
        return remote
    end
    return nil
end

local function invokeRemote(remote, ...)
    if not remote or not remote:IsA("RemoteFunction") then
        return false, "Remote unavailable"
    end
    local args = table.pack(...)
    local ok, result = pcall(function()
        return remote:InvokeServer(table.unpack(args, 1, args.n))
    end)
    if not ok then
        return false, tostring(result)
    end
    return true, result
end

local function invokeBindable(api, action)
    if not api or not api:IsA("BindableFunction") then
        return false, "Spear shop API unavailable"
    end
    local ok, result = pcall(function()
        return api:Invoke(action)
    end)
    if not ok then
        return false, tostring(result)
    end
    return true, result
end

local function getControllerApi(controllerName, apiName)
    local playerScripts = player:FindFirstChild("PlayerScripts")
    local controllers = playerScripts and playerScripts:FindFirstChild("Controllers")
    local controller = controllers and controllers:FindFirstChild(controllerName)
    local api = controller and controller:FindFirstChild(apiName)
    if api and api:IsA("BindableFunction") then
        return api
    end
    return nil
end

local function isThrowBusy()
    if player:GetAttribute("IsThrowing") == true
        or player:GetAttribute("InThrowCinematic") == true
        or player:GetAttribute("ThrowMeterActive") == true
        or player:GetAttribute("GiantEggFight") ~= nil
        or player:GetAttribute("CatchBannerBusy") == true
        or ReplicatedStorage:GetAttribute("EventThrowLock") == true then
        return true
    end
    local mode = player:GetAttribute("ThrowMode")
    return mode == "aiming" or mode == "throwing" or mode == "returning" or mode == "entering"
end

local function characterRoot()
    local character = player.Character
    return character and character:FindFirstChild("HumanoidRootPart") or nil
end

local function hasOwnMachineStation()
    for _, station in ipairs(CollectionService:GetTagged("TrainingStation")) do
        if station:IsA("Model")
            and station:GetAttribute("OwnerUserId") == player.UserId
            and station:IsDescendantOf(Workspace) then
            return true
        end
    end
    return false
end

local function canUseSpearShop()
    if player:GetAttribute("IsThrowing") == true then
        return false
    end
    if player:GetAttribute("DataLoaded") == true
        and (tonumber(player:GetAttribute("TutorialStep")) or 0) > 0
        and os.clock() - scriptStartedAt >= 8 then
        return true
    end

    local root = characterRoot()
    local map = Workspace:FindFirstChild("Map")
    local shop = map and map:FindFirstChild("SpearShop")
    local zone = shop and shop:FindFirstChild("ShopZone", true)
    if not root or not zone or not zone:IsA("BasePart") then
        return false
    end
    return (root.Position - zone.Position).Magnitude < 34
end

local function tryAutoSpin()
    if isThrowBusy() then
        return nil, 2
    end

    local spinRemote = getRemote("RowanFalcon")
    if not spinRemote then
        return "Waiting for Lucky Spin service.", 8
    end

    local spinMap = Workspace:FindFirstChild("Map")
    local spinModel = spinMap and spinMap:FindFirstChild("LuckySpin")
    if spinModel then
        local state = spinModel:GetAttribute("SpinState")
        if state and state ~= "idle" then
            return nil, 2
        end
    end

    local spinTickets = tonumber(player:GetAttribute("SpinTickets")) or 0
    local freeAt = tonumber(player:GetAttribute("SpinFreeAt")) or 0
    local serverNow = Workspace:GetServerTimeNow()
    local freeReady = freeAt <= serverNow
    if spinTickets <= 0 and not freeReady then
        return nil, 10
    end

    local stateOk, spinState = invokeRemote(spinRemote, "State")
    if not stateOk then
        return "Lucky Spin state check failed: " .. tostring(spinState), 12
    end
    if type(spinState) ~= "table" or spinState.SpinsEnabled ~= true then
        return nil, 15
    end

    local spinOk, result = invokeRemote(spinRemote, "Spin")
    if not spinOk then
        return "Auto Spin failed: " .. tostring(result), 12
    end
    if type(result) == "table" and result.ok == true then
        return "Lucky Spin started.", 8
    end
    local reason = type(result) == "table" and (result.reason or result.msg) or nil
    return reason and ("Auto Spin: " .. tostring(reason)) or "Lucky Spin was not accepted; checking again.", 12
end

local function tryAutoTapTrainBonus()
    if player:GetAttribute("IsTraining") ~= true then
        return nil, 1
    end

    local playerGui = player:FindFirstChildOfClass("PlayerGui")
    local trainingGui = playerGui and playerGui:FindFirstChild("TrainingBubbles")
    local bubbleFloat = trainingGui and trainingGui:FindFirstChild("BubbleFloat")
    local pivotY = bubbleFloat and bubbleFloat:FindFirstChild("PivotY")
    local pivotX = pivotY and pivotY:FindFirstChild("PivotX")
    local bubble = pivotX and pivotX:FindFirstChild("Bubble")
    local hitButton = bubble and bubble:FindFirstChild("Hit")

    if not trainingGui or trainingGui.Enabled ~= true
        or not hitButton or not hitButton:IsA("GuiButton") then
        return nil, 2
    end

    local visible = hitButton.Visible and hitButton.Active and bubble.Visible
    if not visible then
        return nil, 0.5
    end
    if os.clock() - lastTrainingTapAt < 0.45 then
        return nil, 0.25
    end

    lastTrainingTapAt = os.clock()

    local absolutePosition = hitButton.AbsolutePosition
    local absoluteSize = hitButton.AbsoluteSize
    local x = math.floor(absolutePosition.X + absoluteSize.X * 0.5)
    local y = math.floor(absolutePosition.Y + absoluteSize.Y * 0.5)

    local inputSent = false
    local managerOk, inputManager = pcall(function()
        return game:GetService("VirtualInputManager")
    end)
    if managerOk and inputManager then
        local downOk = pcall(function()
            inputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
        end)
        if downOk then
            task.wait(0.035)
            local upOk = pcall(function()
                inputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
            end)
            inputSent = upOk
        end
    end

    if not inputSent then
        local userOk, virtualUser = pcall(function()
            return game:GetService("VirtualUser")
        end)
        local camera = Workspace.CurrentCamera
        if userOk and virtualUser and camera then
            pcall(function()
                virtualUser:CaptureController()
            end)
            local point = Vector2.new(x, y)
            local downOk = pcall(function()
                virtualUser:Button1Down(point, camera.CFrame)
            end)
            if downOk then
                task.wait(0.035)
                local upOk = pcall(function()
                    virtualUser:Button1Up(point, camera.CFrame)
                end)
                inputSent = upOk
            end
        end
    end

    if not inputSent then
        return "Auto Tap Train Bonus could not send a tap; executor input support is unavailable.", 2
    end

    return "Tapped the free training bonus bubble.", 0.5
end

local function getCreatureSellPad()
    local map = Workspace:FindFirstChild("Map")
    local stall = map and map:FindFirstChild("SellStall")
    local pad = stall and stall:FindFirstChild("SellPad")
    if pad and pad:IsA("BasePart") then
        return pad
    end
    return nil
end

local function getCreatureSellPadRadius(pad)
    local scale = 0.84
    local padGui = pad:FindFirstChild("PadGui")
    local edge = padGui and padGui:FindFirstChild("Edge")
    if edge and edge:IsA("GuiObject") then
        local configuredScale = edge.Size.X.Scale
        if configuredScale > 0 then
            scale = configuredScale
        end
    end
    return math.min(pad.Size.X, pad.Size.Z) * scale * 0.5 + 1.1
end

local function isInsideCreatureSellPad(root, pad)
    if not root or not pad or not pad.Parent then
        return false
    end
    local offset = root.Position - pad.Position
    local horizontalDistance = Vector2.new(offset.X, offset.Z).Magnitude
    return horizontalDistance <= getCreatureSellPadRadius(pad)
        and offset.Y > -2
        and offset.Y < 8
end

local function teleportToCreatureSellPad()
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not character or not humanoid or humanoid.Health <= 0 or not root then
        return false, false, "Waiting for your character."
    end

    local pad = getCreatureSellPad()
    if not pad then
        return false, false, "Waiting for the creature Sell Pad to load."
    end

    if isInsideCreatureSellPad(root, pad) then
        return true, false
    end

    local floorY = pad.Position.Y + pad.Size.Y * 0.5
    local targetPosition = Vector3.new(
        pad.Position.X,
        floorY + humanoid.HipHeight + root.Size.Y * 0.5 + 0.08,
        pad.Position.Z
    )
    local targetRootCFrame = CFrame.new(targetPosition) * (root.CFrame - root.Position)
    local pivotToRoot = character:GetPivot():ToObjectSpace(root.CFrame)

    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
    character:PivotTo(targetRootCFrame * pivotToRoot:Inverse())
    return true, true
end

local function tryAutoSellAllCreatures()
    if isThrowBusy() then
        return nil, 2
    end
    if player:GetAttribute("DataLoaded") ~= true then
        return nil, 5
    end
    if creatureRemoteBusy or sellTravelInProgress then
        return nil, 2
    end

    local remote = getRemote("BeaconTundra")
    if not remote then
        return "Creature inventory service unavailable.", 10
    end

    sellTravelInProgress = true
    local callOk, message, delaySeconds = pcall(function()
        if stopped or not featureEnabled.AutoSellAllCreatures then
            return nil, 2
        end

        local reachedPad, didTeleport, movementReason = teleportToCreatureSellPad()
        if not reachedPad then
            return movementReason or "Waiting for the creature Sell Pad.", 6
        end

        if didTeleport then
            setStatus("Moved to the Sell Pad; waiting for its proximity check.")
            task.wait(0.45)
        end

        if stopped or not featureEnabled.AutoSellAllCreatures then
            return nil, 2
        end

        local root = characterRoot()
        local pad = getCreatureSellPad()
        if not isInsideCreatureSellPad(root, pad) then
            return "Waiting until you are inside the creature Sell Pad.", 3
        end

        creatureRemoteBusy = true
        local ok, result = invokeRemote(remote, "SellAll", false, nil)

        if ok and type(result) == "table" and result.busy == true then
            return nil, 4
        end

        if ok and type(result) == "table" and result.needConfirm then
            if not featureEnabled.AutoSellAllCreatures then
                return nil, 2
            end
            local confirmationCount = tonumber(result.count) or 0
            task.wait(0.1)
            if stopped or not featureEnabled.AutoSellAllCreatures then
                return nil, 2
            end
            ok, result = invokeRemote(remote, "SellAll", true, confirmationCount)
        end

        if not ok then
            return "Auto Sell All failed: " .. tostring(result), 15
        end
        if type(result) ~= "table" then
            return "Auto Sell All received an unexpected response.", 15
        end
        if result.busy == true then
            return nil, 5
        end
        if result.ok == true then
            local count = tonumber(result.count) or 0
            local total = tonumber(result.total) or 0
            return ("Sold %d eligible creature(s) for %s."):format(count, tostring(total)), 12
        end

        local reason = result.msg or result.reason
        if reason and tostring(reason) ~= "" then
            return "Auto Sell All: " .. tostring(reason), 20
        end
        return "No eligible creatures were found.", 20
    end)

    creatureRemoteBusy = false
    sellTravelInProgress = false
    if not callOk then
        return "Auto Sell All failed: " .. tostring(message), 15
    end
    return message, delaySeconds
end

local function tryAutoEquipBestCreatures()
    if isThrowBusy() then
        return nil, 2
    end
    if player:GetAttribute("DataLoaded") ~= true then
        return nil, 5
    end
    local carriedUid = player:GetAttribute("CarriedPetUid")
    if type(carriedUid) == "string" and carriedUid ~= "" then
        return nil, 1
    end
    if creatureRemoteBusy or sellTravelInProgress then
        return nil, 1.5
    end

    local remote = getRemote("BeaconTundra")
    if not remote then
        return "Creature inventory service unavailable.", 10
    end

    creatureRemoteBusy = true
    local ok, result = invokeRemote(remote, "EquipBest")
    creatureRemoteBusy = false

    if not ok then
        return "Auto Equip Best Creatures failed: " .. tostring(result), 12
    end
    if type(result) == "table" and result.busy == true then
        return nil, 3
    end
    if type(result) == "table" and result.ok == true then
        local placed = tonumber(result.placed) or 0
        return ("Best creatures equipped. Placed: %d."):format(placed), 4
    end
    local reason = type(result) == "table" and (result.msg or result.reason) or nil
    return reason and ("Equip Best Creatures: " .. tostring(reason)) or "No best-creature update was needed.", 4
end

local function tryAutoUpgradeMachine()
    if isThrowBusy() then
        return nil, 2
    end
    if player:GetAttribute("DataLoaded") ~= true then
        return nil, 5
    end
    if not hasOwnMachineStation() then
        return "Waiting for your machine station to load.", 15
    end

    local machineLevel = tonumber(player:GetAttribute("MachineLevel")) or 1
    local machineInfo = economyConfig and economyConfig.Machine
    local maxLevel = tonumber(machineInfo and machineInfo.MaxLevel)
    if maxLevel and machineLevel >= maxLevel then
        return "Machine is fully upgraded.", 60
    end

    if economyConfig and type(economyConfig.MachineCost) == "function" then
        local costOk, nextCost = pcall(economyConfig.MachineCost, machineLevel + 1)
        local money = tonumber(player:GetAttribute("Money")) or 0
        if costOk and type(nextCost) == "number" and money < nextCost then
            return ("Waiting for machine upgrade funds. Need: %s."):format(tostring(nextCost)), 20
        end
    end

    local remote = getRemote("LinenAsh")
    if not remote then
        return "Machine upgrade service unavailable.", 10
    end

    local ok, result = invokeRemote(remote, "Buy")
    if not ok then
        return "Auto Upgrade Machine failed: " .. tostring(result), 8
    end
    if type(result) == "table" and result.ok == true then
        local newLevel = tonumber(result.level) or (machineLevel + 1)
        return ("Machine upgraded to level %d."):format(newLevel), 4.5
    end
    local reason = type(result) == "table" and (result.reason or result.msg) or nil
    if reason and tostring(reason):lower():find("max", 1, true) then
        return "Machine is fully upgraded.", 60
    end
    if reason and tostring(reason):lower():find("money", 1, true) then
        return "Waiting for machine upgrade funds.", 20
    end
    return reason and ("Machine upgrade: " .. tostring(reason)) or "Machine upgrade was not accepted.", 8
end

local function trySpearShopAction(action)
    if isThrowBusy() then
        return nil, 2
    end
    if spearShopBusy then
        return nil, 2
    end
    if not canUseSpearShop() then
        return "Move near the Spear Shop to use spear automation.", 8
    end

    local api = getControllerApi("SpearShopController", "SpearShopApi")
    if not api then
        return "Waiting for the Spear Shop controller.", 6
    end

    spearShopBusy = true
    local beforeEquipped = player:GetAttribute("EquippedSpearId")
    local ok, result = invokeBindable(api, action)
    task.wait(0.35)
    local afterEquipped = player:GetAttribute("EquippedSpearId")
    spearShopBusy = false

    if not ok then
        return (action == "BuyBest" and "Auto Buy Spear failed: " or "Auto Equip Best Spear failed: ") .. tostring(result), 18
    end
    if type(result) == "table" and result.ok == false then
        local reason = result.reason or (result.need and "Not enough money") or "Action rejected"
        return "Spear shop: " .. tostring(reason), 20
    end
    if afterEquipped and afterEquipped ~= beforeEquipped then
        local label = action == "BuyBest" and "Best affordable spear purchased and equipped" or "Best owned spear equipped"
        return label .. ": " .. tostring(afterEquipped) .. ".", action == "BuyBest" and 15 or 25
    end
    if action == "BuyBest" then
        return "Buy Best Spear checked; no better affordable spear was reported.", 18
    end
    return "Equip Best Spear checked.", 25
end

local function tryAutoBuySpear()
    return trySpearShopAction("BuyBest")
end

local function tryAutoEquipBestSpear()
    return trySpearShopAction("EquipBest")
end

local function tryAutoClaimDailyRewards()
    if isThrowBusy() then
        return nil, 3
    end
    if player:GetAttribute("DataLoaded") ~= true then
        return nil, 8
    end

    local claimedValue = player:GetAttribute("DailyClaimed")
    if claimedValue == nil then
        return nil, 10
    end
    local maxDays = tonumber(dailyConfig and dailyConfig.MaxClaimDays) or 100000
    local claimed = math.clamp(tonumber(claimedValue) or 0, 0, maxDays)
    local nextDay = claimed + 1

    if dailyConfig and type(dailyConfig.IsReady) == "function" then
        local readyOk, ready = pcall(dailyConfig.IsReady, nextDay)
        if readyOk and ready ~= true then
            return nil, 60
        end
    end

    local nextAt = tonumber(player:GetAttribute("DailyNextAt")) or 0
    local clockOffset = tonumber(player:GetAttribute("DailyClockOffset")) or 0
    local serverNow = Workspace:GetServerTimeNow() + clockOffset
    if nextAt > serverNow then
        return nil, math.clamp(nextAt - serverNow, 30, 3600)
    end

    local remote = getRemote("CoconutLark")
    if not remote then
        return "Daily reward service unavailable.", 30
    end

    local ok, result = invokeRemote(remote, "Claim", nextDay)
    if not ok then
        return "Auto Claim Daily Rewards failed: " .. tostring(result), 60
    end
    if type(result) == "table" and result.ok == true then
        local day = tonumber(result.day) or nextDay
        return ("Daily reward claimed: day %d."):format(day), 60
    end
    local reason = type(result) == "table" and (result.reason or result.msg) or nil
    if reason then
        return "Daily reward: " .. tostring(reason), 60
    end
    return "Daily reward was not ready to claim.", 60
end

local function tryAutoClaimPlaytimeRewards()
    if isThrowBusy() then
        return nil, 3
    end
    if player:GetAttribute("TimeRewardsOn") ~= true then
        return nil, 15
    end

    local remote = getRemote("PecanBamboo")
    if not remote then
        return "Playtime reward service unavailable.", 15
    end

    local stateOk, state = invokeRemote(remote, "State")
    if not stateOk then
        return "Playtime reward state check failed: " .. tostring(state), 15
    end
    if type(state) ~= "table" or type(state.rewards) ~= "table" then
        return nil, 15
    end
    if state.rewardsOn == false then
        return nil, 15
    end

    local seconds = tonumber(state.seconds) or 0
    local readyIndices = {}
    for index, reward in ipairs(state.rewards) do
        if type(reward) == "table" and reward.claimed ~= true then
            local minutes = tonumber(reward.minutes)
            if minutes and seconds + 0.6 >= minutes * 60 then
                table.insert(readyIndices, index)
            end
        end
    end
    if #readyIndices == 0 then
        return nil, 13
    end

    local day = tonumber(state.day)
    if not day then
        return "Playtime reward state did not include a valid day.", 15
    end

    local ok, result
    if #readyIndices > 1 then
        ok, result = invokeRemote(remote, "ClaimAll", day)
    else
        ok, result = invokeRemote(remote, "Claim", readyIndices[1], day)
    end
    if not ok then
        return "Auto Claim Playtime Rewards failed: " .. tostring(result), 15
    end
    if type(result) == "table" and result.ok == true then
        local count = #readyIndices
        return ("Claimed %d ready playtime reward%s."):format(count, count == 1 and "" or "s"), 13
    end
    if type(result) == "table" and result.reason == "busy" then
        return nil, 13
    end
    local reason = type(result) == "table" and (result.reason or result.msg) or nil
    return reason and ("Playtime reward: " .. tostring(reason)) or "Playtime reward claim was not accepted.", 15
end

local throwEnabled = false
local throwSessionGeneration = 0
local autoThrowToggle
local throwMeterStartedAt
local throwMeterToken = 0
local throwFiredForMeter = false
local throwLastTeleportAt = 0
local throwLastUpdateAt = 0
local throwLastPromptCheckAt = 0
local throwLastSkipCheckAt = 0
local throwLastSkipAttemptAt = 0
local throwLastEggPatchCheckAt = 0
local activeClaimHandle
local activeClaimCapturedAt = 0
local activeClaimRetryAt = 0
local activeClaimInFlight = false
local handledClaimHandles = setmetatable({}, {__mode = "k"})
local claimPromptModule
local originalClaimPromptShow
local patchedClaimPromptShow
local claimPromptHookReady = false
local quickPreviewInFlight = false
local quickPreviewNextAttemptAt = 0
local skipClickInFlight = false
local autoEggSelectionPatches = {}
local autoEggSelectionReady = false
local virtualInputManager
pcall(function()
    virtualInputManager = game:GetService("VirtualInputManager")
end)

local meterHalfPeriod = tonumber(throwConfig and throwConfig.MeterHalfPeriod) or 1.05
local throwReleaseDelay = math.max(0.05, meterHalfPeriod - 0.02)
local fieldDirection = mapConfig and mapConfig.FieldDirection or Vector3.new(0, 0, -1)
if typeof(fieldDirection) ~= "Vector3" or fieldDirection.Magnitude < 0.001 then
    fieldDirection = Vector3.new(0, 0, -1)
else
    fieldDirection = fieldDirection.Unit
end

local function resetThrowMeter()
    throwMeterToken = throwMeterToken + 1
    throwMeterStartedAt = nil
    throwFiredForMeter = false
end

local function getThrowCharacterParts()
    local character = player.Character
    if not character then
        return nil
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local root = character:FindFirstChild("HumanoidRootPart")
    if not humanoid or humanoid.Health <= 0 or not root then
        return nil
    end
    return character, humanoid, root
end

local function getThrowZone()
    local map = Workspace:FindFirstChild("Map")
    local field = map and map:FindFirstChild("Field")
    local throwLine = field and field:FindFirstChild("ThrowLine")
    local zone = throwLine and throwLine:FindFirstChild("ThrowZone")
    if zone and zone:IsA("BasePart") then
        return zone
    end
    return nil
end

local function isThrowCharacterBusy()
    return sellTravelInProgress
        or player:GetAttribute("IsThrowing") == true
        or player:GetAttribute("InThrowCinematic") == true
        or player:GetAttribute("IsTraining") == true
        or player:GetAttribute("AutoTrainActive") == true
        or player:GetAttribute("GiantEggFight") ~= nil
        or ReplicatedStorage:GetAttribute("EventThrowLock") == true
end

local function getThrowReleaseBlockReason()
    if player:GetAttribute("IsThrowing") == true then
        return "Throw already started — waiting for meter reset"
    end
    if player:GetAttribute("GiantEggFight") ~= nil then
        return "Giant egg fight is active"
    end
    if player:GetAttribute("CatchBannerBusy") == true then
        return "Waiting for catch banner"
    end
    if ReplicatedStorage:GetAttribute("EventThrowLock") == true then
        return "Throwing is locked by the current event"
    end
    return nil
end

local function isThrowInventoryFull()
    local capacity = tonumber(player:GetAttribute("BackpackCap"))
    local inventory = player:FindFirstChild("PetInventory")
    if not capacity or capacity <= 0 or not inventory then
        return false
    end
    return #inventory:GetChildren() >= capacity
end

local function hasEquippedThrowSpear(character)
    return character ~= nil and character:FindFirstChild("EquippedSpear") ~= nil
end

local function isAtThrowLine(root, zone)
    if not root or not zone or not zone:IsA("BasePart") then
        return false
    end
    local offset = root.Position - zone.Position
    return offset.X * offset.X + offset.Z * offset.Z <= 25
        and math.abs(offset.Y) <= 8
end

local function teleportToThrowLine(force)
    if not force and os.clock() - throwLastTeleportAt < 2.5 then
        return false, "Approaching the throw line."
    end

    local character, humanoid, root = getThrowCharacterParts()
    if not character then
        return false, "Waiting for your character."
    end

    local zone = getThrowZone()
    if not zone then
        return false, "Waiting for the throw line to load."
    end

    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.FilterDescendantsInstances = {character}
    rayParams.RespectCanCollide = true

    local rayOrigin = zone.Position + Vector3.new(0, 100, 0)
    local rayResult = Workspace:Raycast(rayOrigin, Vector3.new(0, -250, 0), rayParams)
    local floorY = rayResult and rayResult.Position.Y or (zone.Position.Y + zone.Size.Y * 0.5)
    local targetPosition = Vector3.new(
        zone.Position.X,
        floorY + humanoid.HipHeight + root.Size.Y * 0.5 + 0.08,
        zone.Position.Z
    )
    local targetCFrame = CFrame.lookAt(targetPosition, targetPosition + fieldDirection)
    local pivotToRoot = character:GetPivot():ToObjectSpace(root.CFrame)

    throwLastTeleportAt = os.clock()
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
    character:PivotTo(targetCFrame * pivotToRoot:Inverse())
    setStatus("Moved to the throw line; waiting for the game to prepare.")
    return true
end

local function teleportAfterInternalLineClaim()
    local session = throwSessionGeneration
    task.spawn(function()
        task.wait(0.2)
        local lastReason = "Waiting for the throw line."
        for attempt = 1, 5 do
            if stopped or not throwEnabled or session ~= throwSessionGeneration then
                return
            end
            local moved, reason = teleportToThrowLine(true)
            if moved then
                task.wait(0.3)
                local _, _, root = getThrowCharacterParts()
                local zone = getThrowZone()
                if root and zone then
                    local dx = root.Position.X - zone.Position.X
                    local dz = root.Position.Z - zone.Position.Z
                    if dx * dx + dz * dz <= 100 then
                        setStatus("Returned to the throw line.")
                        return
                    end
                end
                lastReason = "Correcting your position."
            else
                lastReason = reason or lastReason
            end
            if attempt < 5 then
                task.wait(0.25)
            end
        end
        if not stopped and throwEnabled and session == throwSessionGeneration then
            setStatus(lastReason)
        end
    end)
end

local function isReadyToRelease()
    if player:GetAttribute("ThrowMode") ~= "aiming" then
        return false, "Waiting for aim mode."
    end
    if player:GetAttribute("ThrowMeterActive") ~= true then
        return false, "Waiting for the power meter."
    end
    local blockReason = getThrowReleaseBlockReason()
    if blockReason then
        return false, blockReason
    end
    local character = getThrowCharacterParts()
    if not character then
        return false, "Waiting for your character."
    end
    if not hasEquippedThrowSpear(character) then
        return false, "Equip a spear before enabling Auto Throw Spear."
    end
    if isThrowInventoryFull() then
        return false, "Backpack full; sell creatures before throwing again."
    end
    if UserInputService:GetFocusedTextBox() then
        return false, "Close chat or text input before throwing."
    end
    return true
end

local function pressThrowInput()
    if not virtualInputManager then
        return false, "Virtual input is unavailable"
    end

    if UserInputService.TouchEnabled then
        local camera = Workspace.CurrentCamera
        if camera then
            local viewport = camera.ViewportSize
            local x = viewport.X * 0.5
            local y = viewport.Y * 0.52
            local touchDown = false
            local touchOk = pcall(function()
                virtualInputManager:SendTouchEvent(2, Enum.UserInputState.Begin.Value, x, y)
                touchDown = true
                task.wait(0.08)
                virtualInputManager:SendTouchEvent(2, Enum.UserInputState.End.Value, x, y)
                touchDown = false
            end)
            if touchDown then
                pcall(function()
                    virtualInputManager:SendTouchEvent(2, Enum.UserInputState.End.Value, x, y)
                end)
            end

            if touchOk then
                task.wait(0.18)
                if player:GetAttribute("ThrowMode") ~= "aiming"
                    or player:GetAttribute("ThrowMeterActive") ~= true then
                    return true, "touch"
                end
            end
        end
    end

    local ok, err = pcall(function()
        virtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
        task.wait(0.045)
        virtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
    end)

    if not ok then
        return false, tostring(err)
    end
    return true, UserInputService.TouchEnabled and "space fallback" or "space"
end

local function isGuiTreeVisible(object)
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

local function sendGuiTap(position)
    if not virtualInputManager then
        return false, "Virtual input is unavailable"
    end

    local touchDown = false
    local ok, err = pcall(function()
        virtualInputManager:SendTouchEvent(
            1,
            Enum.UserInputState.Begin.Value,
            position.X,
            position.Y
        )
        touchDown = true
        task.wait(0.09)
        virtualInputManager:SendTouchEvent(
            1,
            Enum.UserInputState.End.Value,
            position.X,
            position.Y
        )
        touchDown = false
    end)

    if touchDown then
        pcall(function()
            virtualInputManager:SendTouchEvent(
                1,
                Enum.UserInputState.End.Value,
                position.X,
                position.Y
            )
        end)
    end

    return ok, ok and "touch" or tostring(err)
end

local function hasSkipCaption(button)
    if not button then
        return false
    end
    for _, descendant in ipairs(button:GetDescendants()) do
        if descendant:IsA("TextLabel") or descendant:IsA("TextButton") then
            local caption = string.upper(tostring(descendant.Text or ""))
            if string.find(caption, "TAP ANYWHERE TO SKIP", 1, true)
                or string.find(caption, "CLICK ANYWHERE TO SKIP", 1, true)
                or string.find(caption, "SKIP", 1, true) then
                return true
            end
        end
    end
    if button:IsA("TextButton") then
        return string.find(string.upper(tostring(button.Text or "")), "SKIP", 1, true) ~= nil
    end
    return false
end

local function getVisibleSkipTarget()
    local playerGui = player:FindFirstChildOfClass("PlayerGui")
    if not playerGui then
        return nil
    end

    local huntGui = playerGui:FindFirstChild("HuntGui")
    if huntGui and huntGui:IsA("ScreenGui") and huntGui.Enabled then
        for _, name in ipairs({ "SkipFlight", "Skip" }) do
            local button = huntGui:FindFirstChild(name, true)
            if button and button:IsA("GuiButton") and button.Active
                and isGuiTreeVisible(button) and hasSkipCaption(button) then
                return button, "AnywhereSkip"
            end
        end
    end

    local encounterGui = playerGui:FindFirstChild("EggEncounterFocus")
    if encounterGui and encounterGui:IsA("ScreenGui") and encounterGui.Enabled then
        for _, name in ipairs({ "SkipFlight", "Skip" }) do
            local button = encounterGui:FindFirstChild(name, true)
            if button and button:IsA("GuiButton") and button.Active
                and isGuiTreeVisible(button) and hasSkipCaption(button) then
                return button, "AnywhereSkip"
            end
        end
    end

    for _, descendant in ipairs(playerGui:GetDescendants()) do
        if descendant:IsA("TextLabel") or descendant:IsA("TextButton") then
            local caption = string.upper(tostring(descendant.Text or ""))
            local isAnywherePrompt = string.find(caption, "TAP ANYWHERE TO SKIP", 1, true)
                or string.find(caption, "CLICK ANYWHERE TO SKIP", 1, true)
            if isAnywherePrompt and isGuiTreeVisible(descendant) then
                local ancestor = descendant.Parent
                while ancestor and ancestor ~= playerGui do
                    if ancestor:IsA("GuiButton") and ancestor.Active
                        and isGuiTreeVisible(ancestor) then
                        return ancestor, "AnywhereSkip"
                    end
                    ancestor = ancestor.Parent
                end
                return nil, "AnywhereSkip"
            end
        end
    end

    local hatchCineGui = playerGui:FindFirstChild("HatchCineGui")
    local hatchSkip = hatchCineGui and hatchCineGui:FindFirstChild("Skip", true)
    if hatchSkip and hatchSkip:IsA("GuiButton") and hatchSkip.Active
        and isGuiTreeVisible(hatchSkip) and hasSkipCaption(hatchSkip) then
        return hatchSkip, "HatchSkip"
    end

    return nil
end

local function tryTapVisibleSkip()
    if not throwEnabled or skipClickInFlight
        or os.clock() - throwLastSkipAttemptAt < 1.25 then
        return false
    end

    local skipButton, skipKind = getVisibleSkipTarget()
    if not skipButton and skipKind ~= "AnywhereSkip" then
        return false
    end

    local clickPosition
    if skipKind == "AnywhereSkip" then
        local camera = Workspace.CurrentCamera
        if not camera then
            return false
        end
        local viewport = camera.ViewportSize
        clickPosition = Vector2.new(viewport.X * 0.5, viewport.Y * 0.5)
    else
        if not skipButton or not skipButton.Parent then
            return false
        end
        local size = skipButton.AbsoluteSize
        if size.X <= 0 or size.Y <= 0 then
            return false
        end
        clickPosition = skipButton.AbsolutePosition + size * 0.5
    end

    throwLastSkipAttemptAt = os.clock()
    skipClickInFlight = true
    local session = throwSessionGeneration

    task.spawn(function()
        local clicked, method = sendGuiTap(clickPosition)
        task.wait(0.35)

        if not stopped and throwEnabled and session == throwSessionGeneration then
            local promptStillVisible = skipKind == "AnywhereSkip" and skipButton
                and skipButton.Parent and isGuiTreeVisible(skipButton)
            if clicked then
                if skipKind == "AnywhereSkip" then
                    setStatus(promptStillVisible and "Tapped anywhere-to-skip prompt — checking again"
                        or "Tapped anywhere-to-skip prompt")
                else
                    setStatus("Tapped the visible hatch SKIP button")
                end
            else
                setStatus("Skip tap failed: " .. tostring(method))
            end
        end

        skipClickInFlight = false
    end)
    return true
end

local function installInternalClaimHook()
    local playerScripts = player:FindFirstChild("PlayerScripts")
    local controllers = playerScripts and playerScripts:FindFirstChild("Controllers")
    local throwModules = controllers and controllers:FindFirstChild("ThrowModules")
    local claimModuleScript = throwModules and throwModules:FindFirstChild("ClaimPrompt")
    if not claimModuleScript or not claimModuleScript:IsA("ModuleScript") then
        claimPromptHookReady = false
        return false
    end

    local ok, module = pcall(require, claimModuleScript)
    if not ok or type(module) ~= "table" or type(module.Show) ~= "function" then
        claimPromptHookReady = false
        return false
    end

    if claimPromptModule == module and module.Show == patchedClaimPromptShow then
        claimPromptHookReady = true
        return true
    end

    local previousShow = module.Show
    local wrappedShow
    wrappedShow = function(...)
        local results = table.pack(previousShow(...))
        local handle = results[1]
        if type(handle) == "table" and type(handle.Claim) == "function" then
            activeClaimHandle = handle
            activeClaimCapturedAt = os.clock()
            activeClaimRetryAt = 0
            activeClaimInFlight = false
            handledClaimHandles[handle] = nil
        end
        return table.unpack(results, 1, results.n)
    end

    local assigned = pcall(function()
        module.Show = wrappedShow
    end)
    if not assigned or module.Show ~= wrappedShow then
        claimPromptHookReady = false
        return false
    end

    claimPromptModule = module
    originalClaimPromptShow = previousShow
    patchedClaimPromptShow = wrappedShow
    claimPromptHookReady = true
    return true
end

local function restoreInternalClaimHook()
    if claimPromptModule and patchedClaimPromptShow
        and claimPromptModule.Show == patchedClaimPromptShow
        and originalClaimPromptShow then
        pcall(function()
            claimPromptModule.Show = originalClaimPromptShow
        end)
    end
    claimPromptModule = nil
    originalClaimPromptShow = nil
    patchedClaimPromptShow = nil
    claimPromptHookReady = false
end

local function restoreAutoEggSelection()
    for _, patch in ipairs(autoEggSelectionPatches) do
        pcall(function()
            if patch.module and patch.module.Row == patch.patched then
                patch.module.Row = patch.original
            end
        end)
    end
    table.clear(autoEggSelectionPatches)
    autoEggSelectionReady = false
end

local function patchEggSelectionModule(moduleScript, rowField, autoBestField, defaultField)
    if not moduleScript or not moduleScript:IsA("ModuleScript") then
        return false
    end
    for _, patch in ipairs(autoEggSelectionPatches) do
        if patch.script == moduleScript then
            return true
        end
    end

    local ok, module = pcall(require, moduleScript)
    if not ok or type(module) ~= "table" or type(module.Row) ~= "function" then
        return false
    end

    local original = module.Row
    local patched
    patched = function(...)
        local results = table.pack(original(...))
        local row = results[1]
        if type(row) == "table" and type(row[rowField]) == "table" then
            row[autoBestField] = true
            local count = #row[rowField]
            local defaultIndex = tonumber(row[defaultField])
            if count > 0 and (not defaultIndex or defaultIndex % 1 ~= 0
                or defaultIndex < 1 or defaultIndex > count) then
                row[defaultField] = math.ceil(count / 2)
            end
        end
        return table.unpack(results, 1, results.n)
    end

    local assigned = pcall(function()
        module.Row = patched
    end)
    if not assigned or module.Row ~= patched then
        return false
    end

    table.insert(autoEggSelectionPatches, {
        script = moduleScript,
        module = module,
        original = original,
        patched = patched
    })
    return true
end

local function applyAutoEggSelection()
    local playerScripts = player:FindFirstChild("PlayerScripts")
    local controllers = playerScripts and playerScripts:FindFirstChild("Controllers")
    local throwModules = controllers and controllers:FindFirstChild("ThrowModules")
    if not throwModules then
        return false
    end

    local patchedAny = false
    if patchEggSelectionModule(throwModules:FindFirstChild("HuntLive"), "Eggs", "AutoBest", "Default") then
        patchedAny = true
    end
    if patchEggSelectionModule(throwModules:FindFirstChild("FlightEncounter"), "eggs", "autoBest", "default") then
        patchedAny = true
    end
    autoEggSelectionReady = patchedAny
    return patchedAny
end

local function autoClaimHatchRewardAndContinue()
    if not throwEnabled or stopped then
        return false
    end

    local handle = activeClaimHandle
    if handle then
        if handledClaimHandles[handle] or handle.Claimed then
            activeClaimHandle = nil
            activeClaimCapturedAt = 0
            activeClaimRetryAt = 0
            activeClaimInFlight = false
            return false
        end
        if activeClaimInFlight then
            return true
        end
        if os.clock() - activeClaimCapturedAt < 0.65 or os.clock() < activeClaimRetryAt then
            return true
        end
        if type(handle.Claim) ~= "function" then
            activeClaimHandle = nil
            setStatus("The internal return prompt is unavailable.")
            return false
        end

        activeClaimInFlight = true
        local session = throwSessionGeneration
        local ok, err = pcall(handle.Claim, "line")
        activeClaimInFlight = false
        if stopped then
            return true
        end
        if session ~= throwSessionGeneration or not throwEnabled then
            if ok then
                handledClaimHandles[handle] = true
                activeClaimHandle = nil
                activeClaimCapturedAt = 0
                activeClaimRetryAt = 0
            else
                activeClaimRetryAt = os.clock() + 0.8
            end
            return true
        end
        if ok then
            handledClaimHandles[handle] = true
            activeClaimHandle = nil
            activeClaimCapturedAt = 0
            activeClaimRetryAt = 0
            setStatus("Selected RETURN; moving back to the throw line.")
            teleportAfterInternalLineClaim()
        else
            activeClaimRetryAt = os.clock() + 0.8
            setStatus("RETURN selection failed: " .. tostring(err))
        end
        return true
    end

    local playerGui = player:FindFirstChildOfClass("PlayerGui")
    if not playerGui then
        return false
    end

    local quickPreview = playerGui:FindFirstChild("QuickHatchPreview")
    if quickPreview and quickPreview.Enabled then
        if quickPreviewInFlight or os.clock() < quickPreviewNextAttemptAt then
            return true
        end
        local camera = Workspace.CurrentCamera
        if not camera then
            setStatus("Waiting for the hatch preview camera.")
            return true
        end

        local viewport = camera.ViewportSize
        local position = Vector2.new(viewport.X * 0.5, viewport.Y * 0.44)
        quickPreviewInFlight = true
        quickPreviewNextAttemptAt = os.clock() + 0.9
        local session = throwSessionGeneration
        task.spawn(function()
            local clicked, method = sendGuiTap(position)
            task.wait(0.35)
            if not stopped and throwEnabled and session == throwSessionGeneration then
                setStatus(clicked and "Accepted the hatch preview." or ("Hatch preview input failed: " .. tostring(method)))
            end
            quickPreviewInFlight = false
        end)
        return true
    end

    local prompt = playerGui:FindFirstChild("ClaimPrompt")
    if prompt and prompt:IsA("ScreenGui") and prompt.Enabled then
        setStatus(claimPromptHookReady
            and "Waiting for the return prompt."
            or "Waiting for the return prompt controller.")
        return true
    end
    return false
end

local function syncThrowMeterState()
    if not throwEnabled or stopped then
        return
    end

    local mode = player:GetAttribute("ThrowMode")
    local meterActive = player:GetAttribute("ThrowMeterActive") == true
    if not meterActive then
        if throwMeterStartedAt then
            resetThrowMeter()
        end
        if mode == "throwing" or mode == "returning" or mode == "entering" then
            setStatus("Spear in flight; waiting for the hatch.")
        elseif mode == "aiming" then
            setStatus("Waiting for the power meter.")
        elseif mode == "idle" or mode == nil then
            setStatus("Waiting for the throw line.")
        end
        return
    end

    if mode ~= "aiming" then
        if throwMeterStartedAt then
            resetThrowMeter()
        end
        return
    end
    if throwMeterStartedAt then
        return
    end

    throwMeterStartedAt = os.clock()
    throwFiredForMeter = false
    throwMeterToken = throwMeterToken + 1
    local token = throwMeterToken
    local startedAt = throwMeterStartedAt
    setStatus("Power meter active; timing the release.")

    task.spawn(function()
        while throwEnabled and not stopped and token == throwMeterToken do
            if player:GetAttribute("ThrowMode") ~= "aiming"
                or player:GetAttribute("ThrowMeterActive") ~= true then
                return
            end
            if os.clock() - startedAt >= throwReleaseDelay then
                break
            end
            RunService.RenderStepped:Wait()
        end

        if not throwEnabled or stopped or token ~= throwMeterToken or throwFiredForMeter then
            return
        end
        local ready, reason = isReadyToRelease()
        if not ready then
            throwFiredForMeter = true
            setStatus(reason)
            return
        end

        throwFiredForMeter = true
        local ok, method = pressThrowInput()
        setStatus(ok
            and ("Throw input sent (" .. tostring(method) .. ").")
            or ("Throw input failed: " .. tostring(method)))
    end)
end

local function updateAutoThrowLoop()
    if not throwEnabled or stopped then
        return
    end
    if autoClaimHatchRewardAndContinue() then
        return
    end

    local mode = player:GetAttribute("ThrowMode")
    if mode == "aiming" then
        syncThrowMeterState()
        return
    end
    if mode == "throwing" or mode == "returning" or mode == "entering" then
        return
    end
    if isThrowCharacterBusy() then
        setStatus("Waiting for the current activity to finish.")
        return
    end

    local character, humanoid, root = getThrowCharacterParts()
    if not character or not humanoid or not root then
        setStatus("Waiting for your character.")
        return
    end
    if isThrowInventoryFull() then
        setStatus("Backpack full; sell creatures before throwing again.")
        return
    end
    local zone = getThrowZone()
    if not zone then
        setStatus("Waiting for the throw line to load.")
        return
    end
    if not isAtThrowLine(root, zone) then
        local moved, reason = teleportToThrowLine(false)
        if not moved and reason then
            setStatus(reason)
        end
        return
    end
    if not hasEquippedThrowSpear(character) then
        setStatus("Equip a spear before starting Auto Throw Spear.")
        return
    end
    setStatus("At the throw line; waiting for the next setup.")
end

local function setAutoThrowEnabled(value)
    local shouldEnable = value == true
    if shouldEnable == throwEnabled then
        if shouldEnable then
            installInternalClaimHook()
            applyAutoEggSelection()
            updateAutoThrowLoop()
        end
        return true
    end

    throwSessionGeneration = throwSessionGeneration + 1
    throwEnabled = shouldEnable
    resetThrowMeter()

    if throwEnabled then
        if not virtualInputManager then
            throwEnabled = false
            featureEnabled.AutoThrowSpear = false
            if autoThrowToggle and type(autoThrowToggle.Set) == "function" then
                pcall(function()
                    autoThrowToggle:Set(false)
                end)
            end
            setStatus("Virtual touch/key input is unavailable in this executor")
            return false
        end

        throwLastTeleportAt = os.clock() - 3
        throwLastUpdateAt = 0
        throwLastPromptCheckAt = 0
        throwLastSkipCheckAt = 0
        throwLastSkipAttemptAt = 0
        throwLastEggPatchCheckAt = 0
        quickPreviewNextAttemptAt = 0
        activeClaimRetryAt = 0
        installInternalClaimHook()
        applyAutoEggSelection()
        setStatus("Finding throw line")
        if player:GetAttribute("ThrowMode") == "aiming"
            and player:GetAttribute("ThrowMeterActive") == true then
            syncThrowMeterState()
        else
            updateAutoThrowLoop()
        end
        return true
    end

    setStatus("Disabled")
    return true
end

local function updateAutoThrowHeartbeat()
    if stopped then
        return
    end

    local now = os.clock()
    if now - throwLastSkipCheckAt >= 0.2 then
        throwLastSkipCheckAt = now
        tryTapVisibleSkip()
    end

    if now - throwLastEggPatchCheckAt >= 1 then
        throwLastEggPatchCheckAt = now
        installInternalClaimHook()
        applyAutoEggSelection()
    end

    if not throwEnabled then
        return
    end

    if now - throwLastPromptCheckAt >= 0.15 then
        throwLastPromptCheckAt = now
        autoClaimHatchRewardAndContinue()
    end

    if now - throwLastUpdateAt >= 0.5 then
        throwLastUpdateAt = now
        updateAutoThrowLoop()
    end
end

local featureDefinitions = {
    AutoSpin = {
        Title = "AUTO SPIN",
        Desc = "Use available tickets and free spins when they are ready.",
        Interval = 8,
        Action = tryAutoSpin
    },
    AutoSellAllCreatures = {
        Title = "AUTO SELL ALL CREATURES",
        Desc = "Automatically sell eligible creatures and confirm when required.",
        Interval = 12,
        Action = tryAutoSellAllCreatures
    },
    AutoEquipBestCreatures = {
        Title = "AUTO EQUIP BEST CREATURES",
        Desc = "Keep your strongest available creatures equipped, including after one is removed.",
        Interval = 4,
        Action = tryAutoEquipBestCreatures
    },
    AutoTapTrainBonus = {
        Title = "AUTO TAP TRAIN BONUS",
        Desc = "Tap available training bonus bubbles automatically. Paid options are left alone.",
        Interval = 0.5,
        Action = tryAutoTapTrainBonus
    },
    AutoThrowSpear = {
        Title = "AUTO THROW SPEAR",
        Desc = "Automate spear throws, returns, egg selection, and hatch-scene skipping.",
        Managed = true
    },
    AutoUpgradeMachine = {
        Title = "AUTO UPGRADE MACHINE",
        Desc = "Purchase machine upgrades with in-game cash when affordable.",
        Interval = 4.5,
        Action = tryAutoUpgradeMachine
    },
    AutoBuySpear = {
        Title = "AUTO BUY SPEAR",
        Desc = "Buy the strongest spear currently available to you.",
        Interval = 18,
        Action = tryAutoBuySpear
    },
    AutoEquipBestSpear = {
        Title = "AUTO EQUIP BEST SPEAR",
        Desc = "Equip your strongest owned spear.",
        Interval = 25,
        Action = tryAutoEquipBestSpear
    },
    AutoClaimDailyRewards = {
        Title = "AUTO CLAIM DAILY REWARDS",
        Desc = "Claim the next available daily reward automatically.",
        Interval = 60,
        Action = tryAutoClaimDailyRewards
    },
    AutoClaimPlaytimeRewards = {
        Title = "AUTO CLAIM PLAYTIME REWARDS",
        Desc = "Claim available playtime rewards as soon as they are ready.",
        Interval = 13,
        Action = tryAutoClaimPlaytimeRewards
    }
}

local Window = WindUI:CreateWindow({
    Title = "Spear and Hatch",
    Icon = "wand-sparkles",
    Author = "by Ovei",
    Folder = "SpearAndHatch",
    Size = UDim2.fromOffset(590, 500),
    MinSize = Vector2.new(510, 390),
    MaxSize = Vector2.new(760, 650),
    ToggleKey = Enum.KeyCode.LeftControl,
    Theme = "Dark",
    Resizable = true,
    SideBarWidth = 185,
    HideSearchBar = true
})

environment.SpearHatchAutomationWindow = Window

local farmingTab = Window:Tab({Title = "FARMING", Icon = "paw-print"})
local trainingTab = Window:Tab({Title = "TRAINING", Icon = "activity"})
local spearTab = Window:Tab({Title = "SPEAR", Icon = "target"})
local progressionTab = Window:Tab({Title = "PROGRESSION", Icon = "trending-up"})
local rewardsTab = Window:Tab({Title = "REWARDS", Icon = "gift"})

statusParagraph = farmingTab:Paragraph({
    Title = "AUTOMATION STATUS",
    Desc = lastStatus,
    Color = "White"
})

local function setFeature(name, value)
    if stopped then
        return
    end
    featureEnabled[name] = value == true
    nextRunAt[name] = 0
    local definition = featureDefinitions[name]
    if name == "AutoThrowSpear" then
        local accepted = setAutoThrowEnabled(value == true)
        if not accepted then
            return
        end
    end
    if value then
        notify(definition.Title, "Enabled", "check-circle")
        setStatus(definition.Title .. " enabled.")
    else
        notify(definition.Title, "Disabled", "x-circle")
        setStatus(definition.Title .. " disabled.")
    end
end

local function addToggle(tab, name)
    local definition = featureDefinitions[name]
    local toggle = tab:Toggle({
        Title = definition.Title,
        Desc = definition.Desc,
        Value = false,
        Callback = function(value)
            setFeature(name, value)
        end
    })
    if name == "AutoThrowSpear" then
        autoThrowToggle = toggle
    end
end

addToggle(farmingTab, "AutoSpin")
addToggle(farmingTab, "AutoSellAllCreatures")
addToggle(farmingTab, "AutoEquipBestCreatures")
addToggle(farmingTab, "AutoThrowSpear")
addToggle(trainingTab, "AutoTapTrainBonus")
addToggle(spearTab, "AutoBuySpear")
addToggle(spearTab, "AutoEquipBestSpear")
addToggle(progressionTab, "AutoUpgradeMachine")
addToggle(rewardsTab, "AutoClaimDailyRewards")
addToggle(rewardsTab, "AutoClaimPlaytimeRewards")

installInternalClaimHook()
applyAutoEggSelection()
if autoEggSelectionReady then
    setStatus("Auto egg selection ready — using game default")
else
    setStatus("Waiting for egg-selection controller")
end

local function requestCreatureReequip()
    if stopped or not featureEnabled.AutoEquipBestCreatures then
        return
    end
    creatureEquipChangeRevision = creatureEquipChangeRevision + 1
    local requestedAt = os.clock() + 0.45
    if featureBusy.AutoEquipBestCreatures then
        nextRunAt.AutoEquipBestCreatures = requestedAt
    else
        nextRunAt.AutoEquipBestCreatures = math.min(nextRunAt.AutoEquipBestCreatures or math.huge, requestedAt)
    end
end

local function watchPetInventory(inventory)
    if not inventory then
        return
    end
    table.insert(automationConnections, inventory.ChildAdded:Connect(requestCreatureReequip))
    table.insert(automationConnections, inventory.ChildRemoved:Connect(requestCreatureReequip))
end

table.insert(automationConnections, player:GetAttributeChangedSignal("PlacedPets"):Connect(requestCreatureReequip))
table.insert(automationConnections, player:GetAttributeChangedSignal("CarriedPetUid"):Connect(requestCreatureReequip))
table.insert(automationConnections, player:GetAttributeChangedSignal("ThrowMode"):Connect(syncThrowMeterState))
table.insert(automationConnections, player:GetAttributeChangedSignal("ThrowMeterActive"):Connect(syncThrowMeterState))
table.insert(automationConnections, player.CharacterAdded:Connect(function()
    if featureEnabled.AutoEquipBestCreatures then
        requestCreatureReequip()
    end
    if throwEnabled then
        resetThrowMeter()
        throwLastTeleportAt = os.clock() - 3
        throwLastUpdateAt = 0
        setStatus("Character loaded; preparing the next throw.")
    end
end))
table.insert(automationConnections, RunService.Heartbeat:Connect(updateAutoThrowHeartbeat))
watchPetInventory(player:FindFirstChild("PetInventory"))
table.insert(automationConnections, player.ChildAdded:Connect(function(child)
    if child.Name == "PetInventory" then
        watchPetInventory(child)
        requestCreatureReequip()
    end
end))

local function cleanup()
    if stopped then
        return
    end
    stopped = true
    throwEnabled = false
    resetThrowMeter()
    restoreAutoEggSelection()
    restoreInternalClaimHook()
    activeClaimHandle = nil
    activeClaimInFlight = false
    for name in pairs(featureEnabled) do
        featureEnabled[name] = false
    end
    creatureRemoteBusy = false
    spearShopBusy = false
    for _, connection in ipairs(automationConnections) do
        pcall(function()
            connection:Disconnect()
        end)
    end
    table.clear(automationConnections)
    if environment.SpearHatchAutomationCleanup == cleanup then
        environment.SpearHatchAutomationCleanup = nil
    end
    if environment.SpearHatchAutomationWindow == Window then
        environment.SpearHatchAutomationWindow = nil
    end
    if environment.AutoThrowSpearCleanup == cleanup then
        environment.AutoThrowSpearCleanup = nil
    end
end

environment.SpearHatchAutomationCleanup = cleanup
environment.AutoThrowSpearCleanup = cleanup

pcall(function()
    Window:OnDestroy(cleanup)
end)

task.spawn(function()
    while not stopped do
        local now = os.clock()
        for name, definition in pairs(featureDefinitions) do
            if not definition.Managed and featureEnabled[name]
                and featureBusy[name] ~= true
                and now >= (nextRunAt[name] or 0) then
                local featureName = name
                local featureDefinition = definition
                local equipRevisionAtStart = featureName == "AutoEquipBestCreatures"
                    and creatureEquipChangeRevision or nil
                featureBusy[featureName] = true
                task.spawn(function()
                    local ok, message, delaySeconds = pcall(featureDefinition.Action)
                    featureBusy[featureName] = false
                    if stopped then
                        return
                    end
                    if not ok then
                        setStatus(featureDefinition.Title .. " error: " .. tostring(message))
                        nextRunAt[featureName] = os.clock() + math.max(featureDefinition.Interval, 10)
                        return
                    end
                    if type(message) == "string" then
                        setStatus(message)
                    end
                    local delay = tonumber(delaySeconds) or featureDefinition.Interval
                    local nextAllowedAt = os.clock() + math.max(0.25, delay)
                    if featureName == "AutoEquipBestCreatures"
                        and creatureEquipChangeRevision ~= equipRevisionAtStart then
                        nextRunAt[featureName] = math.min(nextRunAt[featureName] or math.huge, os.clock() + 0.45)
                    else
                        nextRunAt[featureName] = nextAllowedAt
                    end
                end)
            end
        end
        task.wait(0.25)
    end
end)

setStatus("Ready. All ten automations are off by default.")
notify("Spear and Hatch", "Loaded. Enable each feature independently.", "check-circle")
