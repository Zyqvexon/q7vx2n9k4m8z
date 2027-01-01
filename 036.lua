if not game:IsLoaded() then
    game.Loaded:Wait()
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer
local WindUI

if not LocalPlayer then
    return
end

local function safeWait(parent, childName, timeout)
    local child = parent:WaitForChild(childName, timeout or 15)
    if not child then
        error(("Missing %s under %s"):format(childName, parent:GetFullName()))
    end
    return child
end

local function safeRequire(parent, childName)
    local moduleScript = safeWait(parent, childName, 20)
    if not moduleScript:IsA("ModuleScript") then
        error((childName .. " is not a ModuleScript"))
    end
    return require(moduleScript)
end

local function notify(title, content, duration)
    pcall(function()
        WindUI:Notify({
            Title = title,
            Content = content,
            Duration = duration or 4,
        })
    end)
end

local windOk, windResult = pcall(function()
    local source = game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua")
    local loader = loadstring(source)
    assert(type(loader) == "function", "WindUI loader could not be compiled")
    return loader()
end)

if not windOk or not windResult then
    warn("[Height RNG] WindUI failed to load: " .. tostring(windResult))
    return
end

WindUI = windResult
pcall(function()
    WindUI:SetNotificationLower(true)
end)

local PlayerScripts = safeWait(LocalPlayer, "PlayerScripts", 20)
local UIController = safeWait(PlayerScripts, "UIController", 20)

local RollUI = safeRequire(UIController, "RollUI")
local InventoryUI = safeRequire(UIController, "InventoryUI")
local WorldUI = safeRequire(UIController, "WorldUI")

local Shared = safeWait(ReplicatedStorage, "Shared", 20)
local Remotes = safeWait(ReplicatedStorage, "Remotes", 20)

local GameConfig = safeRequire(Shared, "GameConfig")
local WorldConfig = safeRequire(Shared, "WorldConfig")
local UpgradeConfig = safeRequire(Shared, "UpgradeConfig")
local UpgradeTreeConfig = safeRequire(Shared, "UpgradeTreeConfig")
local RuneConfig = safeRequire(Shared, "RuneConfig")
local DailyConfig = safeRequire(Shared, "DailyConfig")

local UpgradeRequest = safeWait(Remotes, "UpgradeRequest", 15)
local RuneRequest = safeWait(Remotes, "RuneRequest", 15)
local DailyRequest = safeWait(Remotes, "DailyRequest", 15)
local WorldRequest = safeWait(Remotes, "WorldRequest", 15)

local function getAttributeNumber(attributeName, fallback)
    local value = LocalPlayer:GetAttribute(attributeName)
    if type(value) == "number" then
        return value
    end
    return fallback or 0
end

local function invokeRemote(remote, ...)
    local args = table.pack(...)
    local ok, result = pcall(function()
        return remote:InvokeServer(table.unpack(args, 1, args.n))
    end)
    if not ok then
        return false, nil, tostring(result)
    end
    if type(result) ~= "table" then
        return false, nil, "The server returned an unexpected response."
    end
    return true, result, nil
end

local Window = WindUI:CreateWindow({
    Title = "[♾️ENGAME] Height RNG📏",
    Author = "by Ovei",
    Icon = "chart-no-axes-combined",
    Folder = "HeightRNG",
    Theme = "Dark",
    Size = UDim2.fromOffset(560, 500),
    MinSize = Vector2.new(330, 390),
    MaxSize = Vector2.new(760, 650),
    Resizable = true,
    SideBarWidth = 175,
    HideSearchBar = false,
    ScrollBarEnabled = true,
    ToggleKey = Enum.KeyCode.RightControl,
})

local RollTab = Window:Tab({
    Title = "Roll",
    Icon = "dices",
})

local StudsTab = Window:Tab({
    Title = "Studs",
    Icon = "ruler",
})

local SkillTab = Window:Tab({
    Title = "Skill Tree",
    Icon = "git-branch",
})

local DailyTab = Window:Tab({
    Title = "Daily Rewards",
    Icon = "calendar-check",
})

local WorldTab = Window:Tab({
    Title = "Worlds",
    Icon = "globe",
})

local autoRollEnabled = false
local autoRollToken = 0
local autoEquipEnabled = false
local equipBusy = false
local equipPending = false
local autoUpgradeEnabled = false
local autoUpgradeToken = 0
local upgradeBusy = false
local autoDailyEnabled = false
local autoDailyToken = 0
local dailyBusy = false
local lastDailySuccessKey = nil
local nextDailyAttemptAt = 0

local AutoRollToggle = nil
local AutoUpgradeToggle = nil

local function setToggleOff(toggleObject)
    if toggleObject then
        task.defer(function()
            pcall(function()
                toggleObject:Set(false)
            end)
        end)
    end
end

local function stopAutoRoll(message)
    autoRollEnabled = false
    autoRollToken = autoRollToken + 1
    setToggleOff(AutoRollToggle)
    if message then
        notify("Auto Roll", message, 5)
    end
end

local function startAutoRoll()
    if type(RollUI.Roll) ~= "function" or type(RollUI.IsRolling) ~= "function" then
        stopAutoRoll("The normal roll function is unavailable.")
        return
    end

    if LocalPlayer:GetAttribute("AutoRolling") == true then
        stopAutoRoll("Turn off the built-in Auto Roll before using this one.")
        return
    end

    autoRollEnabled = true
    autoRollToken = autoRollToken + 1
    local myToken = autoRollToken

    notify("Auto Roll", "Started.", 3)

    task.spawn(function()
        while autoRollEnabled and myToken == autoRollToken do
            if LocalPlayer:GetAttribute("AutoRolling") == true then
                stopAutoRoll("Stopped because the built-in Auto Roll was enabled.")
                break
            end

            local stateOk, isRolling = pcall(RollUI.IsRolling)
            if not stateOk then
                stopAutoRoll("Unable to read the current roll state.")
                break
            end

            if isRolling then
                task.wait(0.08)
            else
                local rollOk, rollError = pcall(RollUI.Roll)
                if not rollOk then
                    stopAutoRoll("A roll failed: " .. tostring(rollError))
                    break
                end
                task.wait(0.08)
            end
        end
    end)
end

AutoRollToggle = RollTab:Toggle({
    Title = "Auto Roll",
    Desc = "Repeats regular single rolls without enabling the built-in Auto Roll.",
    Icon = "dices",
    Value = false,
    Callback = function(state)
        if state then
            startAutoRoll()
        else
            autoRollEnabled = false
            autoRollToken = autoRollToken + 1
            notify("Auto Roll", "Stopped. The current roll will finish normally.", 3)
        end
    end,
})

local function equipBestNow()
    if not autoEquipEnabled then
        return
    end
    if equipBusy then
        equipPending = true
        return
    end
    if type(InventoryUI.EquipBest) ~= "function" then
        notify("Auto Equip Best", "The game's EquipBest method was not found.", 5)
        return
    end

    equipBusy = true
    repeat
        equipPending = false
        local ok, err = pcall(function()
            InventoryUI.EquipBest()
        end)
        if not ok then
            warn("[Height RNG] EquipBest failed: " .. tostring(err))
        end
        if equipPending and autoEquipEnabled then
            task.wait(0.15)
        end
    until not equipPending or not autoEquipEnabled
    equipBusy = false
end

StudsTab:Toggle({
    Title = "Auto Equip Best Studs",
    Desc = "Automatically equips your best owned studs after a roll.",
    Icon = "ruler",
    Value = false,
    Callback = function(state)
        autoEquipEnabled = state
        if state then
            task.spawn(equipBestNow)
            notify("Auto Equip Best", "Enabled.", 4)
        else
            notify("Auto Equip Best", "Disabled.", 3)
        end
    end,
})

local equipScheduled = false
LocalPlayer:GetAttributeChangedSignal("TotalRolls"):Connect(function()
    if not autoEquipEnabled or equipScheduled then
        return
    end

    equipScheduled = true
    task.delay((GameConfig.EquipCooldown or 0.5) + 0.15, function()
        equipScheduled = false
        if autoEquipEnabled then
            task.spawn(equipBestNow)
        end
    end)
end)

local orderedUpgradeNodes = {}
for _, node in ipairs(UpgradeTreeConfig.Nodes or {}) do
    table.insert(orderedUpgradeNodes, node)
end
table.sort(orderedUpgradeNodes, function(a, b)
    local depthA = a.Depth or 0
    local depthB = b.Depth or 0
    if depthA == depthB then
        return tostring(a.Id or a.Kind) < tostring(b.Id or b.Kind)
    end
    return depthA < depthB
end)

local function readNormalUpgradeLevels()
    local levels = {}
    for _, upgrade in ipairs(UpgradeConfig.List or {}) do
        levels[upgrade.Id] = getAttributeNumber("Upgrade" .. upgrade.Id, 0)
    end
    return levels
end

local function readRuneUpgradeLevels()
    local levels = {}
    for _, upgrade in ipairs(RuneConfig.Upgrades or {}) do
        levels[upgrade.Id] = getAttributeNumber("RuneUpgrade_" .. upgrade.Id, 0)
    end
    return levels
end

local function isUpgradeTreeComplete(normalLevels, runeLevels, runesUnlocked)
    for _, node in ipairs(orderedUpgradeNodes) do
        if node.Kind == "Upgrade" then
            local definition = UpgradeConfig.ById[node.Id]
            local level = normalLevels[node.Id] or 0
            if definition and level < definition.MaxLevel then
                return false
            end
        elseif node.Kind == "RuneUnlock" then
            if not runesUnlocked then
                return false
            end
        elseif node.Kind == "Rune" and runesUnlocked then
            local definition = RuneConfig.UpgradeById[node.Id]
            local level = runeLevels[node.Id] or 0
            if definition and level < definition.MaxLevel then
                return false
            end
        end
    end
    return true
end

local function getUpgradeCost(costFunction, ...)
    if type(costFunction) ~= "function" then
        return nil
    end
    local ok, cost = pcall(costFunction, ...)
    if ok and type(cost) == "number" and cost >= 0 then
        return cost
    end
    return nil
end

local function finishUpgradePurchase(response, previousCoins, cost)
    task.wait(math.max(0.25, (GameConfig.UpgradeCooldown or 0.2) + 0.05))
    if type(response.Coins) == "number" then
        return response.Coins
    end

    local deadline = os.clock() + 0.4
    repeat
        local replicatedCoins = LocalPlayer:GetAttribute("Coins")
        if type(replicatedCoins) == "number" and replicatedCoins ~= previousCoins then
            return replicatedCoins
        end
        task.wait(0.05)
    until os.clock() >= deadline

    return math.max(0, previousCoins - cost)
end

local function purchaseUpgradeNode(node, normalLevels, runeLevels, runesUnlocked, coins)
    if node.Kind == "Upgrade" then
        local definition = UpgradeConfig.ById[node.Id]
        if not definition then
            return false, coins, runesUnlocked, "Missing upgrade definition: " .. tostring(node.Id)
        end

        local level = normalLevels[node.Id] or 0
        if level >= definition.MaxLevel then
            return false, coins, runesUnlocked, nil
        end

        local hasMissingParent = false
        if type(UpgradeTreeConfig.MissingUpgrade) == "function" then
            local prerequisiteOk, missingParent = pcall(UpgradeTreeConfig.MissingUpgrade, node.Id, normalLevels)
            hasMissingParent = not prerequisiteOk or missingParent ~= nil
        end
        if hasMissingParent then
            return false, coins, runesUnlocked, nil
        end

        local cost = getUpgradeCost(UpgradeConfig.GetCost, node.Id, level)
        if type(cost) ~= "number" or cost > coins then
            return false, coins, runesUnlocked, nil
        end

        local coinsBeforePurchase = coins
        local ok, response, err = invokeRemote(UpgradeRequest, node.Id)
        if not ok then
            return false, coins, runesUnlocked, err
        end
        if not response.Success then
            return false, coins, runesUnlocked, response.Reason or "Upgrade was rejected by the server."
        end

        normalLevels[node.Id] = tonumber(response.Level) or (level + 1)
        coins = finishUpgradePurchase(response, coinsBeforePurchase, cost)
        return true, coins, runesUnlocked, nil

    elseif node.Kind == "RuneUnlock" then
        if runesUnlocked then
            return false, coins, runesUnlocked, nil
        end

        local cost = RuneConfig.UnlockCost
        if type(cost) ~= "number" or cost > coins then
            return false, coins, runesUnlocked, nil
        end

        local coinsBeforePurchase = coins
        local ok, response, err = invokeRemote(RuneRequest, "Unlock")
        if not ok then
            return false, coins, runesUnlocked, err
        end
        if not response.Success then
            return false, coins, runesUnlocked, response.Reason or "Rune unlock was rejected by the server."
        end

        runesUnlocked = true
        coins = finishUpgradePurchase(response, coinsBeforePurchase, cost)
        return true, coins, runesUnlocked, nil

    elseif node.Kind == "Rune" then
        if not runesUnlocked then
            return false, coins, runesUnlocked, nil
        end

        local definition = RuneConfig.UpgradeById[node.Id]
        if not definition then
            return false, coins, runesUnlocked, "Missing rune upgrade definition: " .. tostring(node.Id)
        end

        local level = runeLevels[node.Id] or 0
        if level >= definition.MaxLevel then
            return false, coins, runesUnlocked, nil
        end

        local cost = getUpgradeCost(RuneConfig.GetUpgradeCost, node.Id, level)
        if type(cost) ~= "number" or cost > coins then
            return false, coins, runesUnlocked, nil
        end

        local coinsBeforePurchase = coins
        local ok, response, err = invokeRemote(RuneRequest, "Upgrade", node.Id)
        if not ok then
            return false, coins, runesUnlocked, err
        end
        if not response.Success then
            return false, coins, runesUnlocked, response.Reason or "Rune upgrade was rejected by the server."
        end

        runeLevels[node.Id] = tonumber(response.Level) or (level + 1)
        coins = finishUpgradePurchase(response, coinsBeforePurchase, cost)
        return true, coins, runesUnlocked, nil
    end

    return false, coins, runesUnlocked, nil
end

local function stopAutoUpgrade(message)
    autoUpgradeEnabled = false
    autoUpgradeToken = autoUpgradeToken + 1
    setToggleOff(AutoUpgradeToggle)
    if message then
        notify("Auto Upgrade Skill", message, 6)
    end
end

local function startAutoUpgrade()
    if autoUpgradeEnabled then
        return
    end

    autoUpgradeEnabled = true
    autoUpgradeToken = autoUpgradeToken + 1
    local myToken = autoUpgradeToken

    notify("Auto Upgrade Skill", "Started.", 4)

    task.spawn(function()
        while upgradeBusy and autoUpgradeEnabled and myToken == autoUpgradeToken do
            task.wait(0.1)
        end
        if not autoUpgradeEnabled or myToken ~= autoUpgradeToken then
            return
        end

        upgradeBusy = true
        local workerOk, workerError = xpcall(function()
            local lastStatus = ""

            while autoUpgradeEnabled and myToken == autoUpgradeToken do
                local normalLevels = readNormalUpgradeLevels()
                local runeLevels = readRuneUpgradeLevels()
                local runesUnlocked = LocalPlayer:GetAttribute("RunesUnlocked") == true
                local coins = getAttributeNumber("Coins", 0)
                local boughtThisPass = false
                local purchasesThisPass = 0
                local hadIncompleteUpgrade = false
                local lastError = nil

                if isUpgradeTreeComplete(normalLevels, runeLevels, runesUnlocked) then
                    stopAutoUpgrade("All skill-tree upgrades are complete.")
                    return
                end

                for _, node in ipairs(orderedUpgradeNodes) do
                    if not autoUpgradeEnabled or myToken ~= autoUpgradeToken then
                        break
                    end

                    local replicatedCoins = LocalPlayer:GetAttribute("Coins")
                    if type(replicatedCoins) == "number" then
                        coins = math.min(coins, replicatedCoins)
                    end

                    if node.Kind == "Upgrade" then
                        local definition = UpgradeConfig.ById[node.Id]
                        if definition and (normalLevels[node.Id] or 0) < definition.MaxLevel then
                            hadIncompleteUpgrade = true
                        end
                    elseif node.Kind == "RuneUnlock" and not runesUnlocked then
                        hadIncompleteUpgrade = true
                    elseif node.Kind == "Rune" and runesUnlocked then
                        local definition = RuneConfig.UpgradeById[node.Id]
                        if definition and (runeLevels[node.Id] or 0) < definition.MaxLevel then
                            hadIncompleteUpgrade = true
                        end
                    end

                    local bought, newCoins, newRunesUnlocked, err = purchaseUpgradeNode(
                        node,
                        normalLevels,
                        runeLevels,
                        runesUnlocked,
                        coins
                    )

                    if bought then
                        boughtThisPass = true
                        purchasesThisPass = purchasesThisPass + 1
                        coins = newCoins
                        runesUnlocked = newRunesUnlocked
                        lastStatus = "Purchased"
                    elseif err then
                        lastError = err
                    end
                end

                if not autoUpgradeEnabled or myToken ~= autoUpgradeToken then
                    break
                end

                if boughtThisPass then
                    notify("Auto Upgrade Skill", ("Purchased %d upgrade(s)."):format(purchasesThisPass), 2)
                    task.wait(0.25)
                elseif hadIncompleteUpgrade then
                    local status = lastError and ("No purchase this pass. Last server response: " .. tostring(lastError))
                        or "No eligible node is currently affordable. Rechecking currency in 2 seconds."
                    if status ~= lastStatus then
                        lastStatus = status
                        notify("Auto Upgrade Skill", status, 4)
                    end
                    task.wait(2)
                else
                    stopAutoUpgrade("No remaining skill-tree upgrades were found.")
                    return
                end
            end
        end, function(err)
            return tostring(err)
        end)

        upgradeBusy = false
        if not workerOk and autoUpgradeEnabled and myToken == autoUpgradeToken then
            autoUpgradeEnabled = false
            autoUpgradeToken = autoUpgradeToken + 1
            setToggleOff(AutoUpgradeToggle)
            notify("Auto Upgrade Skill", "Stopped after an unexpected error: " .. tostring(workerError), 6)
        end
    end)
end

AutoUpgradeToggle = SkillTab:Toggle({
    Title = "Auto Upgrade Skill",
    Desc = "Buys available upgrades, unlocks Runes, and upgrades them when affordable.",
    Icon = "git-branch",
    Value = false,
    Callback = function(state)
        if state then
            startAutoUpgrade()
        else
            autoUpgradeEnabled = false
            autoUpgradeToken = autoUpgradeToken + 1
            notify("Auto Upgrade Skill", "Stopped. Any purchase already sent will finish its server response.", 3)
        end
    end,
})

local function getDailyStatus()
    local lastDay = LocalPlayer:GetAttribute("DailyLastDay")
    if lastDay == nil then
        return nil
    end
    local streak = getAttributeNumber("DailyStreak", 0)
    local ok, status = pcall(function()
        return DailyConfig.GetStatus(lastDay or 0, streak, workspace:GetServerTimeNow())
    end)
    if ok and type(status) == "table" then
        return status
    end
    return nil
end

local function tryClaimDailyReward()
    if not autoDailyEnabled or dailyBusy or os.clock() < nextDailyAttemptAt then
        return
    end

    local status = getDailyStatus()
    if not status or status.CanClaim ~= true then
        return
    end

    local claimKey = table.concat({
        tostring(LocalPlayer:GetAttribute("DailyLastDay") or 0),
        tostring(LocalPlayer:GetAttribute("DailyStreak") or 0),
        tostring(status.CycleDay or 0),
    }, ":")

    if lastDailySuccessKey == claimKey then
        return
    end

    dailyBusy = true
    local ok, response, err = invokeRemote(DailyRequest, "Claim")
    dailyBusy = false

    if ok and response.Success then
        lastDailySuccessKey = claimKey
        nextDailyAttemptAt = os.clock() + 3
        local day = tostring(response.Day or status.CycleDay or "?")
        local coins = tostring(response.Coins or "?")
        local detail = ("Claimed Day %s reward (+%s coins)."):format(day, coins)
        if type(response.LuckBoost) == "table" then
            detail = detail .. (" Luck boost: x%s for %s minutes."):format(
                tostring(response.LuckBoost.Multiplier),
                tostring(response.LuckBoost.Minutes)
            )
        end
        notify("Daily Reward Claimed", detail, 6)
    else
        nextDailyAttemptAt = os.clock() + 12
        local reason = err or (type(response) == "table" and response.Reason) or "Unknown server response."
        warn("[Height RNG] Daily claim failed: " .. tostring(reason))
        notify("Daily Reward", "Claim failed. Will retry later: " .. tostring(reason), 5)
    end
end

DailyTab:Toggle({
    Title = "Auto Claim Daily Rewards",
    Desc = "Claims the daily reward whenever it becomes available.",
    Icon = "calendar-check",
    Value = false,
    Callback = function(state)
        autoDailyEnabled = state
        autoDailyToken = autoDailyToken + 1
        local myToken = autoDailyToken
        if state then
            nextDailyAttemptAt = 0
            task.spawn(function()
                while autoDailyEnabled and myToken == autoDailyToken do
                    tryClaimDailyReward()
                    task.wait(2)
                end
            end)
            notify("Auto Daily Rewards", "Enabled.", 4)
        else
            notify("Auto Daily Rewards", "Disabled.", 3)
        end
    end,
})

local worldDropdown = nil
local selectedWorldName = nil
local worldNameToId = {}

local function worldIsUnlocked(worldId)
    if worldId == WorldConfig.Default then
        return true
    end
    return LocalPlayer:GetAttribute("WorldUnlocked_" .. worldId) == true
end

local function refreshWorldOptions()
    table.clear(worldNameToId)
    local options = {}

    for _, world in ipairs(WorldConfig.List or {}) do
        if worldIsUnlocked(world.Id) then
            worldNameToId[world.Name] = world.Id
            table.insert(options, world.Name)
        end
    end

    if #options == 0 then
        local defaultWorld = WorldConfig.ById[WorldConfig.Default]
        if defaultWorld then
            worldNameToId[defaultWorld.Name] = defaultWorld.Id
            table.insert(options, defaultWorld.Name)
        end
    end

    local currentWorldId = LocalPlayer:GetAttribute("World") or WorldConfig.Default
    local currentWorld = WorldConfig.ById[currentWorldId]
    local preferredName = currentWorld and currentWorld.Name or options[1]

    if not selectedWorldName or not worldNameToId[selectedWorldName] then
        selectedWorldName = worldNameToId[preferredName] and preferredName or options[1]
    end

    if worldDropdown then
        pcall(function()
            worldDropdown:Refresh(options)
            if selectedWorldName then
                worldDropdown:Select(selectedWorldName)
            end
        end)
    end
end

refreshWorldOptions()
worldDropdown = WorldTab:Dropdown({
    Title = "Select World",
    Desc = "Choose an unlocked destination.",
    Values = (function()
        local values = {}
        for name in pairs(worldNameToId) do
            table.insert(values, name)
        end
        table.sort(values, function(a, b)
            local aId = worldNameToId[a]
            local bId = worldNameToId[b]
            local aWorld = WorldConfig.ById[aId]
            local bWorld = WorldConfig.ById[bId]
            return (aWorld and aWorld.Order or 0) < (bWorld and bWorld.Order or 0)
        end)
        return values
    end)(),
    Value = selectedWorldName,
    AllowNone = false,
    Callback = function(value)
        if type(value) == "string" then
            selectedWorldName = value
        end
    end,
})

WorldTab:Button({
    Title = "Teleport",
    Desc = "Travel to the selected world.",
    Icon = "map-pin",
    Justify = "Center",
    Callback = function()
        local worldId = selectedWorldName and worldNameToId[selectedWorldName]
        if not worldId then
            notify("World Teleport", "Select an unlocked world first.", 4)
            return
        end

        if not worldIsUnlocked(worldId) then
            refreshWorldOptions()
            notify("World Teleport", "That world is still locked.", 4)
            return
        end

        local currentWorldId = LocalPlayer:GetAttribute("World") or WorldConfig.Default
        if worldId == currentWorldId then
            notify("World Teleport", "You are already in " .. selectedWorldName .. ".", 3)
            return
        end

        local ok, err = pcall(function()
            WorldUI.Travel(worldId)
        end)

        if not ok then
            local requestOk, response, requestErr = invokeRemote(WorldRequest, "Travel", worldId)
            if requestOk and response.Success then
                notify("World Teleport", "Travel request accepted for " .. selectedWorldName .. ".", 4)
            else
                notify("World Teleport", tostring(requestErr or (type(response) == "table" and response.Reason) or err), 5)
            end
        else
            notify("World Teleport", "Travel requested: " .. selectedWorldName .. ".", 3)
        end
    end,
})

for _, world in ipairs(WorldConfig.List or {}) do
    LocalPlayer:GetAttributeChangedSignal("WorldUnlocked_" .. world.Id):Connect(refreshWorldOptions)
end
LocalPlayer:GetAttributeChangedSignal("World"):Connect(refreshWorldOptions)

notify("Height RNG", "Loaded successfully.", 4)
