local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

local WindUI = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/Footagesus/WindUI/refs/heads/main/dist/main.lua"
))()

local Window = WindUI:CreateWindow({
    Title = "Huss for Eggs",
    Author = "by Ovei",
    Icon = "egg",
    Folder = "ValueHat",
    Theme = "Dark",
    ToggleKey = Enum.KeyCode.RightControl,
})

local MainTab = Window:Tab({
    Title = "Main",
    Icon = "house",
})

local ProgressionTab = Window:Tab({
    Title = "Progression",
    Icon = "trending-up",
})

local ZONE_LIST = {}

for i = 1, 12 do
    ZONE_LIST[#ZONE_LIST + 1] = "Zone" .. tostring(i)
end

local LOOP_DELAY = 0.20
local EQUIP_BEST_DELAY = 0.85
local UPGRADE_ALL_DELAY = 0.40
local AUTO_REBIRTH_DELAY = 0.85
local TRAIN_BONUS_DELAY = 0.40
local PROMPT_RADIUS = 5
local TELEPORT_SETTLE = 0.20

local selectedZone = "Zone1"
local STEAL_WAIT_TIME = 15

local autoHussStealEnabled = false
local equipBestEnabled = false
local upgradeAllEnabled = false
local autoRebirthEnabled = false
local trainBonusEnabled = false

local isRunningAutoHuss = false
local isRunningAutoSteal = false
local isRunningEquipBest = false
local isRunningUpgradeAll = false
local isRunningAutoRebirth = false
local isRunningTrainBonus = false

local function getCharacterParts()
    local char = LocalPlayer.Character

    if not char then
        return nil, nil, nil
    end

    local hum = char:FindFirstChildOfClass("Humanoid")
    local root = char:FindFirstChild("HumanoidRootPart")

    if not hum or not root or hum.Health <= 0 then
        return nil, nil, nil
    end

    return char, hum, root
end

local function zeroVelocities(char)
    if not char then
        return
    end

    for _, desc in ipairs(char:GetDescendants()) do
        if desc:IsA("BasePart") then
            desc.AssemblyLinearVelocity = Vector3.zero
            desc.AssemblyAngularVelocity = Vector3.zero
        end
    end
end

local function getObjectCFrame(obj)
    if not obj or not obj.Parent then
        return nil
    end

    if obj:IsA("BasePart") then
        return obj.CFrame

    elseif obj:IsA("Model") then
        local root = obj.PrimaryPart or obj:FindFirstChild("HumanoidRootPart")

        if root and root:IsA("BasePart") then
            return root.CFrame
        end

        local ok, pivot = pcall(function()
            return obj:GetPivot()
        end)

        if ok and pivot then
            return pivot
        end

        local part = obj:FindFirstChildWhichIsA("BasePart", true)

        if part then
            return part.CFrame
        end

    else
        local part = obj:FindFirstChildWhichIsA("BasePart", true)

        if part then
            return part.CFrame
        end
    end

    return nil
end

local function getSafeStripCFrame(fallbackCF)
    local mapFolder = Workspace:FindFirstChild("Map")
    local lobbyFolder = mapFolder and mapFolder:FindFirstChild("Lobby")

    local safeStrip = (lobbyFolder and lobbyFolder:FindFirstChild("SafeStrip"))
        or (mapFolder and mapFolder:FindFirstChild("SafeStrip", true))
        or Workspace:FindFirstChild("SafeStrip", true)

    if safeStrip then
        if safeStrip:IsA("BasePart") then
            return safeStrip.CFrame * CFrame.new(
                0,
                (safeStrip.Size.Y * 0.5) + 3,
                0
            )
        end

        local baseCF = getObjectCFrame(safeStrip)

        if baseCF then
            return baseCF * CFrame.new(0, 3, 0)
        end
    end

    return fallbackCF
end

local function getZoneFolder(zoneName)
    local gameFolder = Workspace:FindFirstChild("Game")
    local eggsFolder = gameFolder and gameFolder:FindFirstChild("Eggs")

    return eggsFolder and eggsFolder:FindFirstChild(zoneName) or nil
end

local function pickRandomZoneModel(zoneName)
    local zoneFolder = getZoneFolder(zoneName)

    if not zoneFolder then
        return nil
    end

    local candidates = {}

    for _, child in ipairs(zoneFolder:GetChildren()) do
        if child:IsA("Model") and getObjectCFrame(child) ~= nil then
            candidates[#candidates + 1] = child
        end
    end

    if #candidates == 0 then
        return nil
    end

    return candidates[math.random(1, #candidates)]
end

local function teleportToCFrame(targetCF)
    local char, hum, root = getCharacterParts()

    if not targetCF or not char or not hum or not root then
        return
    end

    pcall(function()
        if hum.Sit then
            hum.Sit = false
        end

        zeroVelocities(char)
        root.CFrame = targetCF
        zeroVelocities(char)
    end)
end

local function holdPosition(cf)
    local _, _, r0 = getCharacterParts()

    if not r0 then
        return function()
        end
    end

    local pos = cf.Position
    local rot = r0.CFrame.Rotation

    local conn = RunService.Heartbeat:Connect(function()
        local _, _, root = getCharacterParts()

        if not root then
            return
        end

        root.CFrame = CFrame.new(pos) * rot
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end)

    return function()
        conn:Disconnect()
    end
end

local function getPromptWorldPosition(prompt)
    local parent = prompt.Parent

    if parent and parent:IsA("BasePart") then
        return parent.Position

    elseif parent and parent:IsA("Attachment") then
        return parent.WorldPosition

    elseif parent and parent:IsA("Model") then
        local cf = getObjectCFrame(parent)

        if cf then
            return cf.Position
        end
    end

    local _, _, root = getCharacterParts()

    return root and root.Position or nil
end

local function triggerSinglePrompt(prompt)
    pcall(function()
        if type(fireproximityprompt) == "function" then
            fireproximityprompt(prompt)
        else
            prompt:InputHoldBegin()
            task.wait(math.max(prompt.HoldDuration, 0.05))
            prompt:InputHoldEnd()
        end
    end)
end

local function triggerNearbyPrompts(radius, targetModel)
    local _, _, root = getCharacterParts()

    if not root then
        return
    end

    local centerPos = root.Position
    local searchRoots = {}

    if targetModel and targetModel.Parent then
        searchRoots[#searchRoots + 1] = targetModel
    end

    local zoneFolder = getZoneFolder(selectedZone)

    if zoneFolder then
        searchRoots[#searchRoots + 1] = zoneFolder
    end

    local gameFolder = Workspace:FindFirstChild("Game")

    if gameFolder then
        searchRoots[#searchRoots + 1] = gameFolder
    end

    local triggeredSet = {}

    for _, rootObj in ipairs(searchRoots) do
        for _, desc in ipairs(rootObj:GetDescendants()) do
            if desc:IsA("ProximityPrompt")
                and desc.Enabled
                and not triggeredSet[desc] then

                local pPos = getPromptWorldPosition(desc)

                if pPos and (pPos - centerPos).Magnitude <= radius then
                    triggeredSet[desc] = true
                    triggerSinglePrompt(desc)
                end
            end
        end
    end
end

local function getRemote(name)
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    return remotes and remotes:FindFirstChild(name) or nil
end

local function fireRemote(name, ...)
    local remote = getRemote(name)

    if not remote then
        return
    end

    pcall(function(...)
        if remote:IsA("RemoteEvent") then
            remote:FireServer(...)
        elseif remote:IsA("RemoteFunction") then
            remote:InvokeServer(...)
        end
    end, ...)
end

local function activateGuiButton(btn)
    if not btn or not btn:IsA("GuiButton") then
        return
    end

    if btn.Visible == false or btn.Active == false then
        return
    end

    pcall(function()
        if type(firesignal) == "function" then
            firesignal(btn.MouseButton1Click)
            firesignal(btn.Activated)
        end
    end)

    pcall(function()
        btn:Activate()
    end)
end

local function triggerTrainBonus()
    local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")

    if not playerGui then
        return
    end

    local hussGui = playerGui:FindFirstChild("HussCourtX2")

    if not hussGui then
        return
    end

    if hussGui:IsA("LayerCollector") and not hussGui.Enabled then
        return
    end

    local rootFrame = hussGui:FindFirstChild("Root")

    if rootFrame and rootFrame:IsA("GuiObject") and not rootFrame.Visible then
        return
    end

    local target = (rootFrame and rootFrame:FindFirstChild("X2"))
        or hussGui:FindFirstChild("X2", true)

    if not target then
        return
    end

    if target:IsA("GuiButton") then
        activateGuiButton(target)
    else
        local innerBtn = target:FindFirstChildWhichIsA("GuiButton", true)

        if innerBtn then
            activateGuiButton(innerBtn)
        end
    end
end

local function waitInterruptible(seconds, shouldContinueFn)
    local started = os.clock()

    while os.clock() - started < seconds do
        if shouldContinueFn and not shouldContinueFn() then
            return false
        end

        task.wait(0.05)
    end

    return true
end

local function waitForStealDelay()
    local started = os.clock()

    while os.clock() - started < STEAL_WAIT_TIME do
        if not autoHussStealEnabled then
            return false
        end

        task.wait(0.05)
    end

    return true
end

local function runAutoHussLoop()
    if isRunningAutoHuss then
        return
    end

    isRunningAutoHuss = true

    while autoHussStealEnabled do
        fireRemote("BattleTap", math.huge)
        task.wait()
    end

    isRunningAutoHuss = false
end

local function runAutoStealLoop()
    if isRunningAutoSteal then
        return
    end

    isRunningAutoSteal = true

    while autoHussStealEnabled do
        local targetModel = pickRandomZoneModel(selectedZone)
        local targetCF = targetModel and getObjectCFrame(targetModel)
        local _, _, startRoot = getCharacterParts()

        if targetModel and targetCF and startRoot then
            local fallbackCF = startRoot.CFrame
            local destCF = targetCF * CFrame.new(0, 3, 4)

            teleportToCFrame(destCF)

            local stopHold = holdPosition(destCF)

            task.wait(TELEPORT_SETTLE)

            triggerNearbyPrompts(PROMPT_RADIUS, targetModel)

            local waited = waitForStealDelay()

            if waited then
                triggerNearbyPrompts(PROMPT_RADIUS, targetModel)
            end

            stopHold()

            local returnCF = getSafeStripCFrame(fallbackCF)

            if returnCF then
                teleportToCFrame(returnCF)
            end
        end

        task.wait(LOOP_DELAY)
    end

    isRunningAutoSteal = false
end

local function runEquipBestLoop()
    if isRunningEquipBest then
        return
    end

    isRunningEquipBest = true

    while equipBestEnabled do
        fireRemote("EquipBest")

        if not waitInterruptible(EQUIP_BEST_DELAY, function()
            return equipBestEnabled
        end) then
            break
        end
    end

    isRunningEquipBest = false
end

local function runUpgradeAllLoop()
    if isRunningUpgradeAll then
        return
    end

    isRunningUpgradeAll = true

    while upgradeAllEnabled do
        fireRemote("SignBuy", "Court")

        if not upgradeAllEnabled then
            break
        end

        fireRemote("SignBuy", "Pen")

        if not waitInterruptible(UPGRADE_ALL_DELAY, function()
            return upgradeAllEnabled
        end) then
            break
        end
    end

    isRunningUpgradeAll = false
end

local function runAutoRebirthLoop()
    if isRunningAutoRebirth then
        return
    end

    isRunningAutoRebirth = true

    while autoRebirthEnabled do
        fireRemote("Rebirth")

        if not waitInterruptible(AUTO_REBIRTH_DELAY, function()
            return autoRebirthEnabled
        end) then
            break
        end
    end

    isRunningAutoRebirth = false
end

local function runTrainBonusLoop()
    if isRunningTrainBonus then
        return
    end

    isRunningTrainBonus = true

    while trainBonusEnabled do
        triggerTrainBonus()

        if not waitInterruptible(TRAIN_BONUS_DELAY, function()
            return trainBonusEnabled
        end) then
            break
        end
    end

    isRunningTrainBonus = false
end

MainTab:Dropdown({
    Title = "Select Zone",
    Desc = "Choose which zone to huss and steal pets from.",
    Values = ZONE_LIST,
    Value = selectedZone,
    SearchBarEnabled = true,
    Callback = function(selected)
        if table.find(ZONE_LIST, selected) then
            selectedZone = selected
        end
    end,
})

MainTab:Toggle({
    Title = "Auto Huss And Steal Pet",
    Desc = "Automatically huss and steals pets in the selected zone.",
    Value = false,
    Callback = function(enabled)
        autoHussStealEnabled = enabled

        if enabled then
            if not isRunningAutoHuss then
                task.spawn(runAutoHussLoop)
            end

            if not isRunningAutoSteal then
                task.spawn(runAutoStealLoop)
            end
        end
    end,
})

MainTab:Slider({
    Title = "Auto Steal Wait",
    Desc = "Time to wait between activations.",
    Step = 1,
    Value = {
        Min = 10,
        Max = 30,
        Default = 15,
    },
    Callback = function(value)
        STEAL_WAIT_TIME = math.clamp(
            math.floor(tonumber(value) or 15),
            10,
            30
        )
    end,
})

MainTab:Toggle({
    Title = "Train Bonus",
    Desc = "Automatically activates the X2 training bonus.",
    Value = false,
    Callback = function(enabled)
        trainBonusEnabled = enabled

        if enabled and not isRunningTrainBonus then
            task.spawn(runTrainBonusLoop)
        end
    end,
})

ProgressionTab:Toggle({
    Title = "Equip Best",
    Desc = "Automatically equips your best available pets.",
    Value = false,
    Callback = function(enabled)
        equipBestEnabled = enabled

        if enabled and not isRunningEquipBest then
            task.spawn(runEquipBestLoop)
        end
    end,
})

ProgressionTab:Toggle({
    Title = "Upgrade All",
    Desc = "Automatically purchases all available Court and Pen upgrades.",
    Value = false,
    Callback = function(enabled)
        upgradeAllEnabled = enabled

        if enabled and not isRunningUpgradeAll then
            task.spawn(runUpgradeAllLoop)
        end
    end,
})

ProgressionTab:Toggle({
    Title = "Auto Rebirth",
    Desc = "Automatically performs rebirths when possible.",
    Value = false,
    Callback = function(enabled)
        autoRebirthEnabled = enabled

        if enabled and not isRunningAutoRebirth then
            task.spawn(runAutoRebirthLoop)
        end
    end,
})
