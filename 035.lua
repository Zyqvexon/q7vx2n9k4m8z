local Env = (type(getgenv) == "function" and getgenv()) or _G
local MainWindow
local MainClosed = false
local WindUILibrary

local NativeWarn = warn
local RuntimeLogTimes = {}
local RuntimeLogOrder = {}

local function stringifyLogArguments(...)
    local parts = {}
    for index = 1, select("#", ...) do
        parts[index] = tostring(select(index, ...))
    end
    return table.concat(parts, " ")
end

local function emitRuntimeLog(level, ...)
    local message = stringifyLogArguments(...)
    if message == "" then
        return
    end

    local now = os.clock()
    local key = level .. "|" .. string.sub(message, 1, 160)
    local previous = RuntimeLogTimes[key]
    if previous and now - previous < 8 then
        return
    end

    RuntimeLogTimes[key] = now
    RuntimeLogOrder[#RuntimeLogOrder + 1] = key
    if #RuntimeLogOrder > 256 then
        local oldest = table.remove(RuntimeLogOrder, 1)
        RuntimeLogTimes[oldest] = nil
    end

    if level == "warning" then
        NativeWarn(message)
    end
end

local warn = function(...)
    emitRuntimeLog("warning", ...)
end

local function logRuntimeNotice(prefix, title, content)
    local titleText = tostring(title or "Notice")
    local contentText = tostring(content or "")
    local lowerTitle = string.lower(titleText)
    local isWarning = string.find(lowerTitle, "failed", 1, true)
        or string.find(lowerTitle, "error", 1, true)
        or string.find(lowerTitle, "unavailable", 1, true)
        or string.find(lowerTitle, "not enabled", 1, true)

    emitRuntimeLog(isWarning and "warning" or "info",
        string.format("[%s] %s%s", tostring(prefix), titleText,
            contentText ~= "" and (" — " .. contentText) or ""))
end

local function uiInvoke(action)
    assert(type(action) == "function", "UI action must be a function.")
    return action()
end

local function runGameTask(callback)
    assert(type(callback) == "function", "Game task must be a function.")
    local completed = false
    local result
    task.spawn(function()
        result = table.pack(pcall(callback))
        completed = true
    end)
    while not completed do
        task.wait()
    end
    return table.unpack(result, 1, result.n)
end

local function normalizeUiOptions(options, method)
    options = type(options) == "table" and options or {}
    local normalized = {
        Title = tostring(options.name or options.title or ""),
        Callback = options.callback,
        Desc = options.description
    }

    if options.icon then
        normalized.Icon = options.icon
    end

    if method == "CreateSlider" then
        local range = type(options.range) == "table" and options.range or {0, 100}
        normalized.Step = tonumber(options.increment) or 1
        normalized.Value = {
            Min = tonumber(range[1]) or 0,
            Max = tonumber(range[2]) or 100,
            Default = tonumber(options.value) or tonumber(range[1]) or 0
        }
    elseif method == "CreateDropdown" then
        normalized.Values = type(options.options) == "table" and options.options or {}
        normalized.Value = options.value
        normalized.Multi = options.multiSelect == true
        normalized.AllowNone = options.allowNone ~= false
    elseif method == "CreateToggle" then
        normalized.Value = options.value == true
    end

    return normalized
end

local function uiCreate(target, method, options)
    assert(type(target) == "table" and target.WindTab, "WindUI tab is unavailable: " .. tostring(method))

    if method == "CreateSection" then
        target.ActiveSection = target.WindTab:Section({
            Title = tostring((options and (options.name or options.title)) or target.DefaultSectionName),
            Opened = true
        })
        return target.ActiveSection
    end

    if not target.ActiveSection then
        target.ActiveSection = target.WindTab:Section({
            Title = target.DefaultSectionName,
            Opened = true
        })
    end

    local methods = {
        CreateToggle = "Toggle",
        CreateDropdown = "Dropdown",
        CreateSlider = "Slider",
        CreateButton = "Button",
        CreateText = "Paragraph"
    }
    local elementMethod = methods[method]
    assert(elementMethod, "Unsupported WindUI control: " .. tostring(method))

    local normalized = normalizeUiOptions(options, method)
    if method == "CreateText" then
        normalized.Desc = normalized.Desc or tostring((options and options.text) or "")
    end

    local callback = target.ActiveSection[elementMethod]
    assert(type(callback) == "function", "WindUI control is unavailable: " .. elementMethod)
    return callback(target.ActiveSection, normalized)
end

local function notifyWindow(title, content, duration)
    if not WindUILibrary then
        return false
    end

    WindUILibrary:Notify({
        Title = tostring(title or "Notice"),
        Content = tostring(content or ""),
        Duration = duration or 3,
        Icon = "check-circle"
    })
    return true
end

local function runCleanup(key)
    local callback = Env[key]
    if type(callback) == "function" then
        local ok, err = runGameTask(callback)
        if not ok then
            warn("[GODS] Cleanup failed for " .. key .. ":", err)
        end
    end
    Env[key] = nil
end

local function cleanupMain(destroyWindow)
    if MainClosed then
        return
    end
    MainClosed = true

    for _, key in ipairs({
        "FightChickensEquipmentCleanup",
        "FightChickensAutoQuestCleanup",
        "FightChickensAutoRebirthCleanup",
        "FightChickensWorldBossCleanup",
        "FightChickensFarmCleanup",
        "FightChickensRewardsCleanup"
    }) do
        runCleanup(key)
    end

    for _, key in ipairs({
        "FightChickensFarmConnection",
        "FightChickensCharacterConnection",
        "FightChickensEnemyKilledConnection"
    }) do
        local connection = Env[key]
        if connection then
            pcall(function()
                connection:Disconnect()
            end)
        end
        Env[key] = nil
    end

    for _, key in ipairs({
        "FightChickensEquipmentWindow",
        "FightChickensAutoQuestWindow",
        "FightChickensRewardsWindow"
    }) do
        local oldWindow = Env[key]
        if oldWindow and oldWindow ~= MainWindow then
            pcall(function()
                uiInvoke(function()
                    if type(oldWindow.Destroy) == "function" then
                        return oldWindow:Destroy()
                    elseif type(oldWindow.Unload) == "function" then
                        return oldWindow:Unload()
                    end
                end)
            end)
        end
        Env[key] = nil
    end

    if MainWindow then
        if destroyWindow ~= false then
            MainWindow:Destroy()
        end
        if Env.FightChickensMainWindow == MainWindow then
            Env.FightChickensMainWindow = nil
        end
        MainWindow = nil
    end

    if Env.FightChickensMainCleanup == cleanupMain then
        Env.FightChickensMainCleanup = nil
    end
end

local previousMainCleanup = Env.FightChickensMainCleanup
local previousMainWindow = Env.FightChickensMainWindow
local previousCleanupSucceeded = false
if type(previousMainCleanup) == "function" then
    previousCleanupSucceeded = pcall(previousMainCleanup)
end
if not previousCleanupSucceeded and previousMainWindow then
    pcall(function()
        if type(previousMainWindow.Destroy) == "function" then
            previousMainWindow:Destroy()
        elseif type(previousMainWindow.Unload) == "function" then
            previousMainWindow:Unload()
        end
    end)
end
Env.FightChickensMainWindow = nil

for _, key in ipairs({
    "FightChickensEquipmentCleanup",
    "FightChickensAutoQuestCleanup",
    "FightChickensAutoRebirthCleanup",
    "FightChickensWorldBossCleanup",
    "FightChickensFarmCleanup",
    "FightChickensRewardsCleanup"
}) do
    runCleanup(key)
end

Env.FightChickensMainCleanup = cleanupMain

local function createMainWindow()
    local source = game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua")
    local loader = loadstring(source)
    assert(type(loader) == "function", "WindUI library could not be compiled")

    WindUILibrary = loader()
    assert(WindUILibrary and type(WindUILibrary.CreateWindow) == "function", "WindUI failed to initialize")

    local window = WindUILibrary:CreateWindow({
        Title = "[GODS👑] Fight Chickens!!!",
        Author = "by Ovei",
        Folder = "GODS_FightChickens",
        Theme = "Dark",
        Size = UDim2.fromOffset(680, 560),
        MinSize = Vector2.new(340, 320),
        MaxSize = Vector2.new(980, 900),
        SideBarWidth = 154,
        Resizable = true,
        HideSearchBar = true,
        ScrollBarEnabled = true
    })
    assert(window, "WindUI failed to create the main window")
    return window
end

MainWindow = createMainWindow()
Env.FightChickensMainWindow = MainWindow
MainWindow:OnDestroy(function()
    if not MainClosed then
        cleanupMain(false)
    end
end)

local MainTabs = {}
local TabDefinitions = {
    {Key = "Equipment", Name = "Equipment", Description = "Manage melee, traits, and potions."},
    {Key = "Quest", Name = "Auto Quest", Description = "Claim completed quest rewards automatically."},
    {Key = "Upgrade", Name = "Upgrades", Description = "Auto Upgrade Skill Tree coming soon."},
    {Key = "Rebirth", Name = "Rebirth", Description = "Reset progress when enough Coins are available for rebirth."},
    {Key = "Bosses", Name = "Bosses", Description = "Automatically join world boss events and fight."},
    {Key = "Farming", Name = "Farming", Description = "Automate chicken farming and combat."},
    {Key = "Rewards", Name = "Rewards", Description = "Spin wheels and collect available rewards."},
    {Key = "Teleport", Name = "Teleport", Description = "Travel to unlocked worlds."}
}

for _, definition in ipairs(TabDefinitions) do
    local tab = MainWindow:Tab({Title = definition.Name, Desc = definition.Description})
    MainTabs[definition.Key] = {
        WindTab = tab,
        ActiveSection = nil,
        DefaultSectionName = definition.Name
    }
end

local function runFeatureSetup(name, callback)
    local ok, err = pcall(callback)
    if not ok then
        warn("[GODS] " .. tostring(name) .. " setup failed:", err)
    end
    return ok
end

local function setupEquipment()
    local tab = MainTabs.Equipment
    if not tab then
        return
    end

    local ReplicatedStorage = game:GetService("ReplicatedStorage")

    local State = {
        Alive = true,
        AutoEquipBestTraits = false,
        AutoEquipBestMelee = false,
        AutoUseSelectedPotions = false,
        SelectedPotions = {},
        PotionBusy = false,
        PotionLoopRunning = false,
        NextPotionUseAt = {},
        TraitQueued = false,
        MeleeQueued = false,
        TraitBestCount = 0,
        MeleeBestCount = 0,
        NextTraitEquipAt = 0,
        NextMeleeEquipAt = 0
    }

    local Networker
    local PlayerDataModule
    local Data
    local ItemConfig
    local InventoryNetworker
    local TraitNetworker
    local PotionOptions = {}
    local PotionByLabel = {}
    local PotionByKey = {}

    local function notify(title, content)
        logRuntimeNotice("Equipment", title, content)
    end

    local function safeRequire(module)
        if not module or not module:IsA("ModuleScript") then
            return nil
        end

        local ok, result = runGameTask(function() return require(module) end)
        if ok then
            return result
        end

        warn("[Equipment] Require failed:", module:GetFullName(), result)
        return nil
    end

    local function getModule(parent, name)
        return parent and parent:FindFirstChild(name)
    end

    local function createNetworker(name)
        if not Networker or not Networker.client or type(Networker.client.new) ~= "function" then
            return nil
        end

        local ok, result = runGameTask(function()
            return Networker.client.new(name, {})
        end)

        if ok then
            return result
        end

        warn("[Equipment] Networker creation failed:", name, result)
        return nil
    end

    local function readValue(source, key, fallback)
        if not source then
            return fallback
        end

        local ok, accessor = pcall(function()
            return source[key]
        end)

        if not ok or accessor == nil then
            return fallback
        end

        if typeof(accessor) == "Instance" and accessor:IsA("ValueBase") then
            return accessor.Value
        end

        local called, result = pcall(function()
            return accessor()
        end)

        if called and result ~= nil then
            return result
        end

        return accessor
    end

    local function connectChanged(key, callback)
        if not Data then
            return false
        end

        local ok, container = pcall(function()
            return Data[key]
        end)

        if not ok or container == nil then
            return false
        end

        local changedOk, changed = pcall(function()
            return container.Changed
        end)

        if not changedOk or type(changed) ~= "function" then
            return false
        end

        local connected, err = pcall(changed, callback)
        if not connected then
            warn("[Equipment] Change listener failed:", key, err)
        end

        return connected
    end

    local function sendAction(client, action, argument, hasArgument)
        if not client or type(client.fire) ~= "function" then
            return false, "Networker is not ready."
        end

        local ok, err = pcall(function()
            if hasArgument then
                client:fire(action, argument)
            else
                client:fire(action)
            end
        end)

        if not ok then
            warn("[Equipment] " .. action .. " failed:", err)
            return false, err
        end

        return true
    end

    local function countEquippedMelee()
        local equipped = readValue(Data, "Equipped", {})
        if type(equipped) ~= "table" then
            return 0
        end

        local count = 0
        for _, amount in pairs(equipped) do
            count = count + math.max(0, tonumber(amount) or 0)
        end
        return count
    end

    local function countEquippedTraits()
        local equipped = readValue(Data, "EquippedTraits", {})
        if type(equipped) ~= "table" then
            return 0
        end

        local count = 0
        for _, trait in pairs(equipped) do
            if trait ~= nil and trait ~= false and trait ~= "" then
                count = count + 1
            end
        end
        return count
    end

    local function requestBestMelee()
        if not State.Alive or not InventoryNetworker then
            return false
        end

        local ok = sendAction(InventoryNetworker, "EquipBest", nil, false)
        if ok then
            State.NextMeleeEquipAt = os.clock() + 1.25
        end
        return ok
    end

    local function requestBestTraits()
        if not State.Alive or not TraitNetworker then
            return false
        end

        local ok = sendAction(TraitNetworker, "EquipBest", nil, false)
        if ok then
            State.NextTraitEquipAt = os.clock() + 1.25
        end
        return ok
    end

    local function queueBestMelee(force)
        if not State.Alive or not State.AutoEquipBestMelee or State.MeleeQueued then
            return
        end

        State.MeleeQueued = true
        task.delay(0.35, function()
            State.MeleeQueued = false
            if not State.Alive or not State.AutoEquipBestMelee then
                return
            end

            local current = countEquippedMelee()
            if current > State.MeleeBestCount then
                State.MeleeBestCount = current
            end

            if (force or current < State.MeleeBestCount) and os.clock() >= State.NextMeleeEquipAt then
                requestBestMelee()
            end
        end)
    end

    local function queueBestTraits(force)
        if not State.Alive or not State.AutoEquipBestTraits or State.TraitQueued then
            return
        end

        State.TraitQueued = true
        task.delay(0.35, function()
            State.TraitQueued = false
            if not State.Alive or not State.AutoEquipBestTraits then
                return
            end

            local current = countEquippedTraits()
            if current > State.TraitBestCount then
                State.TraitBestCount = current
            end

            if (force or current < State.TraitBestCount) and os.clock() >= State.NextTraitEquipAt then
                requestBestTraits()
            end
        end)
    end

    local function watchMelee()
        if not State.AutoEquipBestMelee then
            return
        end

        local current = countEquippedMelee()
        if current > State.MeleeBestCount then
            State.MeleeBestCount = current
        elseif current < State.MeleeBestCount then
            queueBestMelee(false)
        end
    end

    local function watchTraits()
        if not State.AutoEquipBestTraits then
            return
        end

        local current = countEquippedTraits()
        if current > State.TraitBestCount then
            State.TraitBestCount = current
        elseif current < State.TraitBestCount then
            queueBestTraits(false)
        end
    end

    local function setAutoEquipBestMelee(enabled)
        enabled = enabled == true

        local ok, err = sendAction(InventoryNetworker, "SetAutoEquip", enabled, true)
        if not ok then
            notify("Auto Equip Best Melee failed", tostring(err), 5)
            return false
        end

        State.AutoEquipBestMelee = enabled
        if enabled then
            State.MeleeBestCount = countEquippedMelee()
            State.NextMeleeEquipAt = 0
            queueBestMelee(true)
            notify("Auto Equip Best Melee", "Enabled.")
        else
            notify("Auto Equip Best Melee", "Disabled.")
        end

        return true
    end

    local function setAutoEquipBestTraits(enabled)
        enabled = enabled == true
        if enabled and (not TraitNetworker or type(TraitNetworker.fire) ~= "function") then
            notify("Auto Equip Best Traits unavailable", "The game's Trait client is not ready.", 5)
            return false
        end

        State.AutoEquipBestTraits = enabled
        if State.AutoEquipBestTraits then
            State.TraitBestCount = countEquippedTraits()
            State.NextTraitEquipAt = 0
            queueBestTraits(true)
            notify("Auto Equip Best Traits", "Enabled.")
        else
            notify("Auto Equip Best Traits", "Disabled.")
        end
    end

    local function buildPotionOptions()
        local items = ItemConfig and ItemConfig.Items
        if type(items) ~= "table" then
            return
        end

        local definitions = {}
        for key, item in pairs(items) do
            if type(key) == "string"
                and type(item) == "table"
                and type(item.Use) == "table"
                and item.Use.Boost ~= nil then

                definitions[#definitions + 1] = {
                    Key = key,
                    Name = tostring(item.Name or key),
                    Order = tonumber(item.Order) or math.huge,
                    Multiplier = tonumber(item.Use.Multiplier) or 0,
                    UseSeconds = tonumber(item.Use.Seconds) or 0,
                    Boost = tostring(item.Use.Boost)
                }
            end
        end

        table.sort(definitions, function(a, b)
            if a.Order == b.Order then
                return a.Name < b.Name
            end
            return a.Order < b.Order
        end)

        local nameCounts = {}
        for _, definition in ipairs(definitions) do
            nameCounts[definition.Name] = (nameCounts[definition.Name] or 0) + 1
        end

        for _, definition in ipairs(definitions) do
            local label = definition.Name
            if nameCounts[label] > 1 then
                label = label .. " [" .. definition.Key .. "]"
            end

            PotionOptions[#PotionOptions + 1] = label
            PotionByLabel[label] = definition.Key
            PotionByKey[definition.Key] = definition
        end
    end

    local function updatePotionSelection(selection)
        local selected = {}
        if type(selection) == "string" then
            selection = {selection}
        end

        if type(selection) == "table" then
            for key, value in pairs(selection) do
                local label
                if type(key) == "number" then
                    label = value
                elseif value == true then
                    label = key
                elseif type(value) == "string" then
                    label = value
                end

                local potionKey = type(label) == "string" and PotionByLabel[label]
                if potionKey then
                    selected[potionKey] = true
                end
            end
        end

        State.SelectedPotions = selected
    end

    local function useSelectedPotions()
        if not State.Alive
            or not State.AutoUseSelectedPotions
            or State.PotionBusy
            or not InventoryNetworker
            or not ItemConfig
            or type(ItemConfig.Running) ~= "function" then
            return
        end

        local ownedItems = readValue(Data, "Items", {})
        local timers = readValue(Data, "PotionTimers", {})
        if type(ownedItems) ~= "table" or type(timers) ~= "table" then
            return
        end

        local runningOk, running = pcall(ItemConfig.Running, timers)
        if not runningOk or type(running) ~= "table" then
            return
        end

        local bestByBoost = {}
        for key in pairs(State.SelectedPotions) do
            local definition = PotionByKey[key]
            local owned = tonumber(ownedItems[key]) or 0
            local ownTimer = tonumber(timers[key]) or 0

            if definition and owned > 0 and ownTimer <= 0 then
                local activeKey = running[definition.Boost]
                local activeDefinition = activeKey and PotionByKey[activeKey]
                local activeMultiplier = activeDefinition and activeDefinition.Multiplier or 0

                if activeMultiplier < definition.Multiplier then
                    local current = bestByBoost[definition.Boost]
                    if not current or definition.Multiplier > current.Multiplier then
                        bestByBoost[definition.Boost] = definition
                    end
                end
            end
        end

        local candidates = {}
        for _, definition in pairs(bestByBoost) do
            candidates[#candidates + 1] = definition
        end

        table.sort(candidates, function(a, b)
            return a.Boost < b.Boost
        end)

        for _, definition in ipairs(candidates) do
            if not State.Alive or not State.AutoUseSelectedPotions then
                break
            end

            local key = definition.Key
            local boost = definition.Boost
            local now = os.clock()
            if now >= (State.NextPotionUseAt[boost] or 0) then
                State.PotionBusy = true
                local ok, result = pcall(function()
                    return InventoryNetworker:fetch("UseItem", key)
                end)
                State.PotionBusy = false

                if not ok or result == false or (type(result) == "string" and result ~= "") then
                    State.NextPotionUseAt[boost] = os.clock() + 5
                    warn("[Equipment] Potion use failed:", key, result)
                else
                    local activeKey = running[boost]
                    local activeRemaining = activeKey and (tonumber(timers[activeKey]) or 0) or 0
                    State.NextPotionUseAt[boost] = os.clock() + math.max(5, definition.UseSeconds + activeRemaining)
                end

                task.wait(0.3)
            end
        end
    end

    local function startPotionLoop()
        if State.PotionLoopRunning then
            return
        end

        State.PotionLoopRunning = true
        task.spawn(function()
            while State.Alive and State.AutoUseSelectedPotions do
                useSelectedPotions()
                task.wait(2)
            end
            State.PotionLoopRunning = false
            if State.Alive and State.AutoUseSelectedPotions then
                startPotionLoop()
            end
        end)
    end

    local Modules = ReplicatedStorage:FindFirstChild("Modules")
    local PlayerFolder = getModule(Modules, "Player")
    PlayerDataModule = safeRequire(getModule(PlayerFolder, "PlayerData"))
    local Packages = ReplicatedStorage:FindFirstChild("Packages")
    Networker = safeRequire(getModule(Packages, "Networker"))
    ItemConfig = safeRequire(getModule(getModule(Modules, "Game"), "ItemConfig"))
    Data = PlayerDataModule and PlayerDataModule.client

    InventoryNetworker = createNetworker("Inventory")
    TraitNetworker = createNetworker("Trait")
    local autoEquipReadOk, autoEquipValue = runGameTask(function()
        return readValue(Data, "AutoEquip", false)
    end)
    State.AutoEquipBestMelee = autoEquipReadOk and autoEquipValue == true

    buildPotionOptions()

    uiCreate(tab, "CreateToggle", {
            name = "Auto Equip Best Traits",
            description = "Automatically equip your strongest owned traits and restore them after a manual unequip.",
            value = false,
            callback = function(value)
                local ok, err = runGameTask(function()
                    return setAutoEquipBestTraits(value)
                end)
                if not ok then warn("[Equipment] Trait equip action failed:", err) end
            end
        })

    uiCreate(tab, "CreateToggle", {
            name = "Auto Equip Best Melee",
            description = "Automatically equip your strongest owned melee and re-equip it if you remove it manually.",
            value = State.AutoEquipBestMelee,
            callback = function(value)
                local ok, err = runGameTask(function()
                    return setAutoEquipBestMelee(value)
                end)
                if not ok then warn("[Equipment] Melee equip action failed:", err) end
            end
        })

    uiCreate(tab, "CreateDropdown", {
            name = "Select Potion To Use",
            description = "Choose one or more potion types that the automation is allowed to use.",
            multiSelect = true,
            options = PotionOptions,
            value = {},
            placeholder = "Select potions",
            callback = updatePotionSelection
        })

    uiCreate(tab, "CreateToggle", {
            name = "Auto Use Selected Potions",
            description = "Use selected potions when owned, avoiding unnecessary reuse and weaker active boosts.",
            value = false,
            callback = function(value)
                State.AutoUseSelectedPotions = value == true
                if State.AutoUseSelectedPotions then
                    startPotionLoop()
                    notify("Auto Use Selected Potions", "Enabled.")
                else
                    notify("Auto Use Selected Potions", "Disabled.")
                end
            end
        })
    local function cleanup()
        State.Alive = false
        State.AutoEquipBestTraits = false
        State.AutoEquipBestMelee = false
        State.AutoUseSelectedPotions = false

        if Env.FightChickensEquipmentCleanup == cleanup then
            Env.FightChickensEquipmentCleanup = nil
        end
    end

    Env.FightChickensEquipmentCleanup = cleanup

    local watchSetupOk, watchSetupError = runGameTask(function()
        connectChanged("Equipped", watchMelee)
        connectChanged("EquippedTraits", watchTraits)
        connectChanged("Weapons", function()
            queueBestMelee(true)
        end)
        connectChanged("Traits", function()
            queueBestTraits(true)
        end)
        connectChanged("TraitBest", function()
            queueBestTraits(true)
        end)
        if State.AutoEquipBestMelee then
            State.MeleeBestCount = countEquippedMelee()
        end
        return true
    end)
    if not watchSetupOk then
        warn("[Equipment] Inventory watchers could not be initialized:", watchSetupError)
    elseif State.AutoEquipBestMelee then
        queueBestMelee(true)
    end

    task.spawn(function()
        while State.Alive do
            watchMelee()
            watchTraits()
            task.wait(0.75)
        end
    end)

end

local function setupQuest()
    local tab = MainTabs.Quest
    if not tab then
        return
    end

    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local Players = game:GetService("Players")
    local LocalPlayer = Players.LocalPlayer
    local State = {
        Alive = true,
        Enabled = false,
        Generation = 0,
        Interval = 3,
        Busy = false,
        NextAttemptAt = 0,
        FailureCount = 0,
        LastError = nil,
        QuestClient = nil,
        QuestUtil = nil,
        PlayerData = nil,
        PlayerStats = nil,
        CurrencyClient = nil,
        ClaimedWeaponKeys = {},
        WeaponRetryAt = {},
        UnavailableWarned = false
    }

    local function notify(title, content)
        logRuntimeNotice("Auto Quest", title, content)
    end

    local function requireModule(parent, name)
        local module = parent and parent:FindFirstChild(name)
        if not module or not module:IsA("ModuleScript") then
            return nil
        end
        local ok, result = pcall(require, module)
        return ok and result or nil
    end

    local function loadQuestApis()
        if State.QuestClient and State.QuestUtil and State.PlayerData
            and State.PlayerStats and State.CurrencyClient then
            return true
        end

        local modules = ReplicatedStorage:FindFirstChild("Modules")
        local systems = ReplicatedStorage:FindFirstChild("Systems")
        local playerModules = modules and modules:FindFirstChild("Player")
        local currencySystem = systems and systems:FindFirstChild("CurrencySystem")
        local questSystem = systems and systems:FindFirstChild("QuestSystem")

        local playerDataModule = requireModule(playerModules, "PlayerData")
        local playerStatsModule = requireModule(playerModules, "PlayerStats")
        local currencyClient = requireModule(currencySystem, "CurrencyClient")
        local questUtil = requireModule(questSystem, "QuestUtil")
        local questClient = requireModule(questSystem, "QuestClient")

        local playerData = playerDataModule and playerDataModule.client
        local playerStats = playerStatsModule and playerStatsModule.client

        if type(questClient) ~= "table"
            or type(questClient.ClaimAll) ~= "function"
            or type(questClient.Claim) ~= "function"
            or type(questUtil) ~= "table"
            or type(questUtil.IsDone) ~= "function"
            or type(questUtil.GivesWeapon) ~= "function"
            or type(playerData) ~= "table"
            or type(playerStats) ~= "table"
            or type(currencyClient) ~= "table"
            or type(currencyClient.Get) ~= "function" then
            return false
        end

        State.QuestClient = questClient
        State.QuestUtil = questUtil
        State.PlayerData = playerData
        State.PlayerStats = playerStats
        State.CurrencyClient = currencyClient
        State.UnavailableWarned = false
        return true
    end

    local function readAccessor(container, key)
        if not container then
            return nil
        end
        local ok, value = pcall(function()
            return container[key]
        end)
        if not ok or value == nil then
            return nil
        end
        if type(value) == "function" then
            local callOk, result = pcall(value)
            return callOk and result or nil
        end
        return value
    end

    local function buildWeaponClaimables()
        local questUtil = State.QuestUtil
        local playerData = State.PlayerData
        local playerStats = State.PlayerStats
        local currencyClient = State.CurrencyClient
        local coinOk, coins = pcall(currencyClient.Get, "Coins")
        if not coinOk or coins == nil then
            error("Quest currency data is not ready")
        end

        local candidates = {}
        local currentKeys = {}

        local function addCandidate(slot, quest, count, identityPrefix)
            if type(quest) ~= "table" or type(quest.Rewards) ~= "table" then
                return
            end

            local weaponOk, givesWeapon = pcall(questUtil.GivesWeapon, quest.Rewards)
            if not weaponOk or not givesWeapon then
                return
            end

            local doneOk, done = pcall(questUtil.IsDone, quest, playerData, playerStats, count or 0, coins)
            if not doneOk or not done then
                return
            end

            local weaponId = ""
            for _, reward in ipairs(quest.Rewards) do
                if type(reward) == "table" and reward.Weapon then
                    weaponId = tostring(reward.Weapon)
                    break
                end
            end

            local key = table.concat({
                tostring(identityPrefix or slot),
                tostring(slot),
                tostring(quest.Kind or ""),
                tostring(quest.Target or ""),
                tostring(quest.Zone or ""),
                tostring(quest.Area or ""),
                weaponId
            }, "|")

            currentKeys[key] = true
            if not State.ClaimedWeaponKeys[key]
                and os.clock() >= (State.WeaponRetryAt[key] or 0) then
                candidates[#candidates + 1] = {
                    Key = key,
                    Slot = slot,
                    Rewards = quest.Rewards
                }
            end
        end

        local quests = playerData.Quests
        local mainIndex = tonumber(readAccessor(quests, "Main")) or 0
        local mainEntries = questUtil.Main
        local mainEntry = type(mainEntries) == "table" and mainEntries[mainIndex] or nil
        if type(mainEntry) == "table" then
            addCandidate("Main", mainEntry.quest, 0, "Main:" .. tostring(mainIndex))
        end

        local hourlySlots = questUtil.HourlySlots
        if type(hourlySlots) == "table" then
            for _, slot in ipairs(hourlySlots) do
                local questOk, quest = pcall(questUtil.HourlyQuest, playerData, slot)
                if questOk and quest then
                    local count = tonumber(readAccessor(quests, slot .. "Count")) or 0
                    addCandidate(slot, quest, count, "Hourly:" .. tostring(slot))
                end
            end
        end

        if readAccessor(playerData, "CompletedTutorial") == true then
            local starterOk, starterQuest = pcall(questUtil.StarterQuest, playerData)
            if starterOk and starterQuest then
                addCandidate("Starter", starterQuest, 0, "Starter")
            end
        end

        local rebirthShownOk, rebirthShown = pcall(questUtil.RebirthShown, playerData)
        if rebirthShownOk and rebirthShown then
            local rebirthQuestOk, rebirthQuest = pcall(questUtil.RebirthQuest, playerData)
            if rebirthQuestOk and rebirthQuest then
                addCandidate("Special", rebirthQuest, 0, "Special")
            end
        end

        local sideZone = readAccessor(quests, "SideZone")
        local sideEntriesOk, sideEntries = pcall(questUtil.SidesIn, sideZone)
        if sideEntriesOk and type(sideEntries) == "table" then
            for _, sideEntry in ipairs(sideEntries) do
                local stateOk, sideState = pcall(questUtil.SideState, sideEntry, playerData)
                if stateOk and sideState == "Open" then
                    local keyOk, sideKey = pcall(questUtil.SideKey, sideEntry)
                    if keyOk and sideKey then
                        local sideCounts = quests.SideCounts
                        local count = tonumber(readAccessor(sideCounts, sideKey)) or 0
                        addCandidate(sideKey, sideEntry.quest, count, "Side:" .. tostring(sideKey))
                    end
                end
            end
        end

        for key in pairs(State.ClaimedWeaponKeys) do
            if not currentKeys[key] then
                State.ClaimedWeaponKeys[key] = nil
            end
        end
        for key in pairs(State.WeaponRetryAt) do
            if not currentKeys[key] then
                State.WeaponRetryAt[key] = nil
            end
        end

        table.sort(candidates, function(a, b)
            return a.Key < b.Key
        end)
        return candidates
    end

    local function getClaimPosition()
        local playerGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
        local topHud = playerGui and playerGui:FindFirstChild("TopHUD")
        local questComplete = topHud and topHud:FindFirstChild("QuestComplete")
        if questComplete and questComplete:IsA("GuiObject") then
            return questComplete.AbsolutePosition + questComplete.AbsoluteSize / 2
        end
        return Vector2.zero
    end

    local function claimAvailableQuests()
        local now = os.clock()
        if not State.Alive or not State.Enabled or State.Busy or now < State.NextAttemptAt then
            return
        end

        local loadedOk, loaded = runGameTask(loadQuestApis)
        if not loadedOk or not loaded then
            State.NextAttemptAt = now + 5
            if not State.UnavailableWarned then
                State.UnavailableWarned = true
                warn("[Auto Quest] Native quest APIs are not ready. Claims will retry.")
            end
            return
        end

        State.Busy = true
        State.NextAttemptAt = now + math.max(3, State.Interval)
        local operationOk, mode, keyOrCount, result = runGameTask(function()
            local listOk, candidates = pcall(buildWeaponClaimables)
            if listOk and type(candidates) == "table" and #candidates > 0 then
                local candidate = candidates[1]
                local claimResult = State.QuestClient.Claim(
                    candidate.Slot,
                    candidate.Rewards,
                    getClaimPosition()
                )
                return "weapon", candidate.Key, claimResult == true
            end

            if not listOk then
                warn("[Auto Quest] Weapon-reward scan failed:", candidates)
            end
            return "all", State.QuestClient.ClaimAll()
        end)
        State.Busy = false

        if not operationOk then
            State.FailureCount = math.min(State.FailureCount + 1, 5)
            State.NextAttemptAt = os.clock() + math.min(30, 3 * (2 ^ State.FailureCount))
            local message = tostring(mode)
            if message ~= State.LastError then
                State.LastError = message
                warn("[Auto Quest] Quest claim failed:", message)
            end
            return
        end

        if mode == "weapon" then
            if result == true then
                State.ClaimedWeaponKeys[keyOrCount] = true
                State.WeaponRetryAt[keyOrCount] = nil
                State.FailureCount = 0
                State.LastError = nil
                State.NextAttemptAt = os.clock() + 2
            else
                State.WeaponRetryAt[keyOrCount] = os.clock() + 6
                State.NextAttemptAt = os.clock() + 3
            end
            return
        end

        local claimed = tonumber(keyOrCount)
        if not claimed then
            State.FailureCount = math.min(State.FailureCount + 1, 5)
            State.NextAttemptAt = os.clock() + math.min(30, 6 * State.FailureCount)
            local message = "The native ClaimAll function returned an unexpected result."
            if State.LastError ~= message then
                State.LastError = message
                warn("[Auto Quest]", message)
            end
            return
        end

        State.FailureCount = 0
        State.LastError = nil
        claimed = math.max(0, math.floor(claimed))
        State.NextAttemptAt = os.clock() + (claimed > 0 and 1 or math.max(3, State.Interval))
    end

    local function stop()
        State.Enabled = false
        State.Generation = State.Generation + 1
    end

    local function start()
        if State.Enabled then
            return
        end

        State.Enabled = true
        State.Generation = State.Generation + 1
        State.NextAttemptAt = 0

        local generation = State.Generation
        task.spawn(function()
            while State.Alive and State.Enabled and State.Generation == generation do
                claimAvailableQuests()
                task.wait(0.5)
            end
        end)
    end

    uiCreate(tab, "CreateSlider", {
        name = "Quest Check Interval",
        description = "Delay between checks when no completed rewards are available.",
        increment = 1,
        range = {3, 10},
        value = State.Interval,
        suffix = " sec",
        callback = function(value)
            State.Interval = math.clamp(tonumber(value) or 3, 3, 10)
        end
    })

    uiCreate(tab, "CreateToggle", {
        name = "Auto Claim Quest",
        description = "Claims completed quests, including weapon rewards, using the game's native claim handlers.",
        value = false,
        callback = function(value)
            if value == true then
                start()
                notify("Auto Claim Quest enabled", "Checking for completed quest rewards.")
            else
                stop()
                notify("Auto Claim Quest stopped", "Automatic quest claiming is disabled.")
            end
        end
    })

    local function cleanup()
        State.Alive = false
        stop()
        State.QuestClient = nil
        State.QuestUtil = nil
        State.PlayerData = nil
        State.PlayerStats = nil
        State.CurrencyClient = nil
        table.clear(State.ClaimedWeaponKeys)
        table.clear(State.WeaponRetryAt)
        if Env.FightChickensAutoQuestCleanup == cleanup then
            Env.FightChickensAutoQuestCleanup = nil
        end
    end

    Env.FightChickensAutoQuestCleanup = cleanup
end

local function setupUpgradeAnnouncement()
    local tab = MainTabs.Upgrade
    if not tab then
        return
    end

    uiCreate(tab, "CreateSection", {
        name = "Coming Soon"
    })
    uiCreate(tab, "CreateText", {
        name = "Auto Upgrade Skill Tree",
        text = "Coming Soon"
    })
end

local function setupAutoRebirth()
    local tab = MainTabs.Rebirth
    if not tab then
        return
    end

    local Players = game:GetService("Players")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local LocalPlayer = Players.LocalPlayer
    local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

    local Remote = ReplicatedStorage
        :WaitForChild("Packages")
        :WaitForChild("Networker")
        :WaitForChild("_remotes")
        :WaitForChild("Rebirth")
        :WaitForChild("RemoteFunction")

    local PlayerData = require(
        ReplicatedStorage:WaitForChild("Modules")
            :WaitForChild("Player")
            :WaitForChild("PlayerData")
    ).client

    local Signals = require(
        ReplicatedStorage:WaitForChild("Modules")
            :WaitForChild("Signals")
            :WaitForChild("ClientSignals")
    )

    local Notify = PlayerGui
        :WaitForChild("MainHUD")
        :WaitForChild("RightBar")
        :WaitForChild("Rebirth")
        :WaitForChild("Notify")

    local Running = true
    local Enabled = false
    local Busy = false
    local LastCount = nil

    local function getRebirthCount()
        local ok, value = pcall(PlayerData.Rebirths)
        return ok and tonumber(value) or nil
    end

    local function getAvailableAmount()
        if not Notify.Visible then
            return 0
        end

        return math.max(0, math.floor(tonumber(Notify.Text) or 0))
    end

    local function start()
        Enabled = true
    end

    local function stop()
        Enabled = false
    end

    uiCreate(tab, "CreateSection", {
        name = "Rebirth Automation"
    })

    uiCreate(tab, "CreateToggle", {
        name = "Auto Rebirth",
        description = "Uses the game's ready amount and native Rebirth remote.",
        value = false,
        callback = function(value)
            if value == true then
                start()
                notifyWindow("Auto Rebirth enabled", "Waiting for the Rebirth notification.", 3)
            else
                stop()
                notifyWindow("Auto Rebirth stopped", "Automatic rebirth is disabled.", 3)
            end
        end
    })

    local function cleanupAutoRebirth()
        Running = false
        Enabled = false
        Busy = false
        if Env.FightChickensAutoRebirthCleanup == cleanupAutoRebirth then
            Env.FightChickensAutoRebirthCleanup = nil
        end
    end

    Env.FightChickensAutoRebirthCleanup = cleanupAutoRebirth

    task.spawn(function()
        while Running do
            if Enabled then
                local amount = getAvailableAmount()
                local rebirthCount = getRebirthCount()

                if amount > 0 and rebirthCount ~= nil and not Busy then
                    Busy = true
                    LastCount = rebirthCount

                    LocalPlayer:SetAttribute("Rebirthing", true)
                    LocalPlayer:SetAttribute("CutsceneHold", true)

                    pcall(function()
                        Signals.Rebirthing:Fire()
                    end)

                    local success, result = pcall(function()
                        return Remote:InvokeServer("Rebirth", amount)
                    end)

                    if success and result then
                        local deadline = os.clock() + 10

                        repeat
                            task.wait(0.2)
                            local current = getRebirthCount()

                            if current and current > LastCount then
                                break
                            end
                        until not Running or os.clock() >= deadline
                    else
                        task.wait(3)
                    end

                    LocalPlayer:SetAttribute("Rebirthing", nil)
                    LocalPlayer:SetAttribute("CutsceneHold", nil)

                    Busy = false
                end
            end

            task.wait(0.5)
        end
    end)
end

local function setupFarming()
    local FarmingTab = MainTabs.Farming
    if not FarmingTab then
        return
    end

    local Players = game:GetService("Players")
    local CollectionService = game:GetService("CollectionService")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local RunService = game:GetService("RunService")
    local TweenService = game:GetService("TweenService")
    local Workspace = game:GetService("Workspace")

    local AREA_BOUNDARY_CHECK_INTERVAL = 0.4
    local AREA_RETURN_INTERVAL = 10

    local LocalPlayer = Players.LocalPlayer

    local function requireSafe(module)
        if typeof(module) ~= "Instance" or not module:IsA("ModuleScript") then
            return nil
        end

        local ok, result = runGameTask(function() return require(module) end)
        if ok then
            return result
        end

        warn("[Fight Chickens] Module load failed:", module:GetFullName(), result)
        return nil
    end

    local Modules = ReplicatedStorage:WaitForChild("Modules")
    local Packages = ReplicatedStorage:WaitForChild("Packages")
    local Systems = ReplicatedStorage:WaitForChild("Systems")

    local PlayerDataModule = requireSafe(Modules.Player.PlayerData)
    local ClientSignals = requireSafe(Modules.Signals.ClientSignals)
    local ZoneConfig = requireSafe(Modules.Game.ZoneConfig)
    local AreaConfig = requireSafe(Modules.Game.AreaConfig)
    local ZoneSystem = Systems:WaitForChild("ZoneSystem")
    local ZoneUtil = ZoneSystem:WaitForChild("ZoneUtil")
    local AreaUtil = requireSafe(ZoneUtil:WaitForChild("Areas"))
    local GateReach = requireSafe(ZoneUtil:WaitForChild("GateReach"))
    local BossUtil = requireSafe(Systems:WaitForChild("BossSystem"):WaitForChild("BossUtil"))
    local QuestUtil = requireSafe(Systems:WaitForChild("QuestSystem"):WaitForChild("QuestUtil"))
    local PlayerStatsModule = requireSafe(Modules.Player.PlayerStats)
    local PlayerStats = PlayerStatsModule and PlayerStatsModule.client
    local HugeUtil = requireSafe(Modules.Util.Huge)
    local GateHint = requireSafe(ZoneSystem:WaitForChild("ZoneController"):WaitForChild("Gates"):WaitForChild("Hint"))
    local Networker = requireSafe(Packages.Networker)
    local TeleportClient = requireSafe(Systems:WaitForChild("TeleportSystem"):WaitForChild("TeleportClient"))

    local BossSystem = Systems:WaitForChild("BossSystem")
    local BossClientFolder = BossSystem:WaitForChild("BossClient")
    local BossClientState = requireSafe(BossClientFolder:WaitForChild("State"))
    local HordeClient = requireSafe(ZoneSystem:WaitForChild("HordeClient"))

    local playerDataModule = PlayerDataModule
    local bossState = BossClientState
    local bossUtil = BossUtil
    local hordeClient = HordeClient
    local networkerPackage = Networker
    local stateError
    local networkerError
    if not bossState then
        stateError = "BossClient.State module is unavailable"
    end
    if type(networkerPackage) ~= "table"
        or type(networkerPackage.client) ~= "table"
        or type(networkerPackage.client.new) ~= "function" then
        networkerError = "Packages.Networker.client.new is unavailable"
    end
    local alive = true
    local lastStatus = ""
    local lastInside = nil
    local attemptedToken = nil
    local nextAttemptAt = 0

    local function notify(title, content)
        logRuntimeNotice("Fight Chickens", title, content)
    end

    local function setStatus(message)
        message = tostring(message)
        if message == lastStatus then
            return
        end
        lastStatus = message
        print("[Boss Internal Start Test v6] " .. message)
        notify("Auto Boss", message)
    end

    local function makeBossNetworker()
        if type(networkerPackage) ~= "table"
            or type(networkerPackage.client) ~= "table"
            or type(networkerPackage.client.new) ~= "function" then
            return nil, "Networker.client.new is unavailable: " .. tostring(networkerError)
        end

        local context = {}
        local ok, result = pcall(function()
            return networkerPackage.client.new("Boss", context)
        end)
        if not ok then
            return nil, "Could not initialize Boss Networker: " .. tostring(result)
        end
        if type(result) ~= "table" or type(result.fire) ~= "function" then
            return nil, "Boss Networker did not expose the expected fire method."
        end
        return result
    end

    local bossNetworker, bossNetworkerError = makeBossNetworker()

    local Data = PlayerDataModule and PlayerDataModule.client
    local Zones = ZoneConfig and ZoneConfig.Zones or {}
    local ZoneTag = ZoneConfig and ZoneConfig.Tag or "Zone"

    local function getPlayerData()
        local latest = PlayerDataModule and PlayerDataModule.client
        if latest then
            Data = latest
        end
        return Data
    end

    local function isInsideChallengeCircle()
        if type(bossUtil) ~= "table"
            or type(bossUtil.InChallengeCircle) ~= "function" then
            return false, "BossUtil.InChallengeCircle unavailable"
        end
        local data = getPlayerData()
        if not data then
            return false, "PlayerData.client is not ready"
        end
        local ok, result = pcall(bossUtil.InChallengeCircle, LocalPlayer, data)
        if not ok then
            return false, "Native circle check failed: " .. tostring(result)
        end
        return result == true, nil
    end

    local function tryStartLobby()
        if not alive then
            return
        end
        if type(bossState) == "table" and (bossState.phase == "Intro" or bossState.phase == "Fight") then
            return
        end
        if type(bossState) ~= "table" then
            setStatus("BossClient.State unavailable: " .. tostring(stateError))
            return
        end
        if not bossNetworker or type(bossNetworker.fire) ~= "function" then
            setStatus("Boss Networker unavailable: " .. tostring(bossNetworkerError))
            return
        end

        local inside, insideError = isInsideChallengeCircle()
        if not inside then
            if insideError then
                setStatus("Circle check unavailable: " .. insideError)
            else
                setStatus("Outside challenge circle. Step fully inside.")
            end
            lastInside = false
            return
        end

        if lastInside ~= true then
            lastInside = true
            setStatus("Inside challenge circle. Waiting for native Countdown state...")
        end

        local phase = bossState.phase
        if phase == "Idle" then
            setStatus("Inside circle, but native lobby is still Idle. Waiting for game challenge registration...")
            return
        end
        if phase ~= "Countdown" then
            setStatus("Inside circle. Native boss phase=" .. tostring(phase) .. "; waiting for Countdown...")
            return
        end

        if bossState.leader ~= true then
            setStatus("Countdown active, but this client is not the lobby leader. Native start is leader-only.")
            return
        end

        local fightToken = bossState.fightToken
        if fightToken == nil then
            setStatus("Countdown and leader confirmed, but fightToken is missing. No request sent.")
            return
        end
        if attemptedToken == fightToken then
            setStatus("StartLobby already requested for this fight token. Waiting for fight transition...")
            return
        end
        if os.clock() < nextAttemptAt then
            return
        end

        -- Mirror the native BossClient.StartButton action exactly:
        -- if phase == Countdown and leader and token unused, fire StartLobby.
        local ok, err = pcall(function()
            bossNetworker:fire("StartLobby")
        end)

        if ok then
            attemptedToken = fightToken
            nextAttemptAt = os.clock() + 2
            setStatus("Internal Boss Networker action sent: StartLobby (fightToken=" .. tostring(fightToken) .. ").")
        else
            nextAttemptAt = os.clock() + 2
            setStatus("StartLobby Networker call failed: " .. tostring(err))
            warn("[Boss Internal Start Test v6] StartLobby failed:", err)
        end
    end

    local SlashSignal = ClientSignals and ClientSignals.SlashPressed
    local AutoFarmToggle

    local function readValue(container, key, fallback)
        if container == nil then
            return fallback
        end

        local ok, value = pcall(function()
            return container[key]
        end)
        if not ok or value == nil then
            return fallback
        end

        if type(value) == "function" then
            local success, result = pcall(value)
            if success and result ~= nil then
                return result
            end
            return fallback
        end

        if typeof(value) == "Instance" and value:IsA("ValueBase") then
            return value.Value
        end

        return value
    end

    local function createNetworker(name, context)
        if not Networker or not Networker.client or type(Networker.client.new) ~= "function" then
            return nil
        end

        local ok, result = runGameTask(function()
            return Networker.client.new(name, context or {})
        end)
        if ok then
            return result
        end

        warn("[Fight Chickens] Networker failed:", name, result)
        return nil
    end

    local TeleportContext = {}
    if TeleportClient and type(TeleportClient.Init) == "function" then
        local initOk, initError = runGameTask(function()
            return TeleportClient.Init(TeleportContext)
        end)
        if not initOk then
            warn("[Fight Chickens] Teleport client initialization failed:", initError)
        end
    end

    local TeleportNetworker = TeleportContext.networker or createNetworker("Teleport", TeleportContext)
    local RollNetworker = createNetworker("Roll")


    local function readPlayerDataNumber(data, key)
        if not data then
            return nil
        end

        local ok, member = pcall(function()
            return data[key]
        end)
        if not ok or member == nil then
            return nil
        end

        if typeof(member) == "Instance" and member:IsA("ValueBase") then
            return tonumber(member.Value)
        end

        if type(member) == "function" or type(member) == "table" then
            local called, result = pcall(function()
                return member()
            end)
            if called and result ~= nil then
                return tonumber(result)
            end
        end

        return tonumber(member)
    end

    local function hasFarmableArea(zoneId)
        local list = AreaConfig and AreaConfig.Zones and AreaConfig.Zones[zoneId]
        if type(list) ~= "table" then
            return false
        end

        for _, entry in ipairs(list) do
            if type(entry) == "table" and entry.Enemy and not entry.Boss then
                return true
            end
        end

        return false
    end

    local zoneIds = {}
    local farmableZoneIds = {}
    for zoneId, zone in pairs(Zones) do
        if type(zoneId) == "number" and zoneId % 1 == 0 and type(zone) == "table" then
            table.insert(zoneIds, zoneId)
            if hasFarmableArea(zoneId) then
                table.insert(farmableZoneIds, zoneId)
            end
        end
    end
    table.sort(zoneIds)
    table.sort(farmableZoneIds)

    local function getUnlockedZone()
        local data = getPlayerData()
        local maximumFarmZone = farmableZoneIds[#farmableZoneIds] or 1
        local detectedOpenZone = 0

        if data and AreaUtil and type(AreaUtil.Open) == "function" then
            for _, zoneId in ipairs(farmableZoneIds) do
                local ok, openArea = pcall(AreaUtil.Open, data, zoneId)
                if ok and (tonumber(openArea) or 0) > 0 then
                    detectedOpenZone = math.max(detectedOpenZone, zoneId)
                end
            end
        end

        if detectedOpenZone > 0 then
            return detectedOpenZone
        end

        local unlocked = readPlayerDataNumber(data, "UnlockedZone")
        if unlocked and unlocked >= 1 then
            return math.floor(math.clamp(unlocked, 1, maximumFarmZone))
        end

        local highest = readPlayerDataNumber(data, "HighestZone")
        if highest and highest >= 1 then
            return math.floor(math.clamp(highest, 1, maximumFarmZone))
        end

        return 1
    end

    local function getZoneLabel(zoneId)
        local zone = Zones[zoneId]
        if zone and zone.Name then
            return string.format("%d - %s", zoneId, zone.Name)
        end
        return tostring(zoneId)
    end

    local AreaLists = AreaConfig and AreaConfig.Zones or {}
    local AreaTargets = {}
    local AreaOptions = {"Highest Unlocked Area"}

    local function getAreaEntry(zoneId, areaId)
        local list = AreaLists[zoneId]
        return type(list) == "table" and list[areaId] or nil
    end

    local function getAreaLabel(zoneId, areaId)
        local entry = getAreaEntry(zoneId, areaId)
        if entry and entry.Name then
            return entry.Name
        end
        return string.format("%s Area %d", getZoneLabel(zoneId), areaId)
    end

    for _, zoneId in ipairs(zoneIds) do
        local areaList = AreaLists[zoneId]
        if type(areaList) == "table" then
            for areaId, area in ipairs(areaList) do
                if type(area) == "table" and area.Enemy and not area.Boss then
                    local label = area.Name or string.format("%s Area %d", getZoneLabel(zoneId), areaId)
                    if AreaTargets[label] then
                        label = string.format("%s (%d-%d)", label, zoneId, areaId)
                    end
                    AreaTargets[label] = {zoneId = zoneId, areaId = areaId}
                    table.insert(AreaOptions, label)
                end
            end
        end
    end

    local State = {
        autoFarm = false,
        autoSwing = false,
        tweenToChickens = true,
        selectedArea = "Highest Unlocked Area",
        returnToSelectedArea = false,
        areaReady = false,
        traveling = false,
        travelToken = 0,
        farmLimitMinutes = 0,
        farmStartedAt = 0,
        nextSwing = 0,
        nextChickenCheck = 0,
        lastChickenTarget = nil,
        chickenTween = nil,
        chickenTweenTarget = nil,
        chickenTweenRoot = nil,
        chickenTweenTargetPosition = nil,
        chickenTweenToken = 0,
        activeAreaParts = nil,
        nextAreaCheck = 0,
        nextAreaReturn = 0,
        nextSessionCheck = 0,
        autoBreakWalls = false,
        breakingWall = false,
        wallTarget = nil,
        wallStartedAt = 0,
        nextWallCheck = 0,
        nextWallProgressCheck = 0,
        nextWallPositionCheck = 0,
        breakingBoss = false,
        bossTarget = nil,
        bossCompletedAt = 0,
        nextBossPositionCheck = 0,
        bossFightPhaseToken = nil,
        bossFightPhaseSince = 0,
        bossMovedFightToken = nil,
        bossTween = nil,
        bossTweenToken = 0,
        bossTweenRoot = nil,
        bossTweenHumanoid = nil,
        bossTweenPreviousAutoRotate = nil,
        bossTweenTargetToken = nil,
        bossTweenRetryAt = 0,
        bossStartWaitNoticeAt = 0
    }

    task.spawn(function()
        while alive do
            if State.autoFarm and State.autoBreakWalls then
                local ok, err = pcall(tryStartLobby)
                if not ok then
                    setStatus("Lobby diagnostic error: " .. tostring(err))
                    warn("[Boss Internal Start Test v6] Lobby error:", err)
                end
            end
            task.wait(0.1)
        end
    end)

    local cancelChickenTween
    local cancelBossTween
    local travelToSelectedArea

    local function getUnlockedArea(zoneId)
        if AreaUtil and type(AreaUtil.Open) == "function" then
            local ok, areaId = pcall(AreaUtil.Open, getPlayerData(), zoneId)
            areaId = ok and tonumber(areaId) or nil
            if areaId and areaId > 0 then
                return math.max(1, math.floor(areaId))
            end
        end

        local areas = readValue(getPlayerData(), "Areas", {})
        local value = readValue(areas, tostring(zoneId), nil)
        if value == nil then
            value = readValue(areas, zoneId, nil)
        end

        local savedArea = tonumber(value)
        if savedArea and savedArea > 0 then
            return math.max(1, math.floor(savedArea))
        end

        return 1
    end

    local function getHighestUnlockedFarmArea(zoneId)
        local areaList = AreaLists[zoneId]
        if type(areaList) ~= "table" then
            return 1
        end

        local highestOpen = math.min(getUnlockedArea(zoneId), #areaList)
        while highestOpen > 1 do
            local entry = areaList[highestOpen]
            if entry and entry.Enemy and not entry.Boss then
                break
            end
            highestOpen = highestOpen - 1
        end
        return math.max(1, highestOpen)
    end

    local function resolveSelectedArea()
        if State.selectedArea == "Highest Unlocked Area" or State.autoBreakWalls then
            local zoneId = getUnlockedZone()
            local areaId = getHighestUnlockedFarmArea(zoneId)
            return zoneId, areaId, getAreaLabel(zoneId, areaId)
        end

        local target = AreaTargets[State.selectedArea]
        if not target then
            return nil, nil, nil, "The selected area is no longer available."
        end

        return target.zoneId, target.areaId, State.selectedArea
    end

    local function validateAreaTarget(zoneId, areaId)
        if not zoneId or not areaId or not Zones[zoneId] or not getAreaEntry(zoneId, areaId) then
            return false, "That area does not exist in the game configuration."
        end

        local unlockedZone = getUnlockedZone()
        if zoneId > unlockedZone then
            return false, string.format("%s is locked. Your highest unlocked world is %s.", getZoneLabel(zoneId), getZoneLabel(unlockedZone))
        end

        local openArea = getUnlockedArea(zoneId)
        if areaId > openArea then
            return false, string.format("%s is locked. Unlock it in-game before selecting it.", getAreaLabel(zoneId, areaId))
        end

        local entry = getAreaEntry(zoneId, areaId)
        if not entry or not entry.Enemy or entry.Boss then
            return false, "This script farms regular chickens, not boss rooms."
        end

        return true
    end

    local function teleportToZone(zoneId)
        local numericZone = tonumber(zoneId)
        if not numericZone or numericZone % 1 ~= 0 or not Zones[numericZone] then
            notify("Teleport failed", "That world ID is invalid.")
            return false
        end

        local highestUnlockedZone = getUnlockedZone()
        if numericZone > highestUnlockedZone then
            notify("Zone locked", string.format("You have only unlocked up to %s.", getZoneLabel(highestUnlockedZone)))
            return false
        end

        if not TeleportNetworker or type(TeleportNetworker.fire) ~= "function" then
            notify("Teleport unavailable", "The game's Teleport client could not be initialized.")
            return false
        end

        local ok, err = pcall(function()
            TeleportNetworker:fire("Teleport", numericZone)
        end)
        if not ok then
            notify("Teleport failed", tostring(err))
            return false
        end

        return true
    end

    local function setAutoSwing(enabled)
        local desired = enabled == true
        local fireMethod
        if SlashSignal then
            pcall(function()
                fireMethod = SlashSignal.Fire
            end)
        end

        if desired and type(fireMethod) ~= "function" then
            State.autoSwing = false
            notify("Auto Swing unavailable", "SlashPressed or its Fire method was not found.")
            return false
        end

        State.autoSwing = desired
        State.nextSwing = 0
        return true
    end

    local function setAutoRoll(enabled)
        local desired = enabled == true
        if not RollNetworker or type(RollNetworker.fetch) ~= "function" then
            if desired then
                notify("Auto Roll unavailable", "The game's Roll client could not be initialized.")
            end
            return false
        end

        local ok, result = pcall(function()
            return RollNetworker:fetch("SetAuto", desired)
        end)
        if not ok or result == false then
            if desired then
                notify("Auto Roll not enabled", tostring(result or "The game rejected the request. Check the in-game unlock."))
            end
            return false
        end

        return true
    end

    local function getCharacterRoot()
        local character = LocalPlayer.Character
        if not character then
            return nil, nil, nil
        end

        local humanoid = character:FindFirstChildOfClass("Humanoid")
        local root = character:FindFirstChild("HumanoidRootPart")
        if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
            return nil, nil, nil
        end

        return character, root, humanoid
    end

    local function parseDamageNumber(value)
        if type(value) == "number" then
            return value
        end

        if type(value) == "string" then
            return tonumber(value)
        end

        if HugeUtil and type(HugeUtil.Parse) == "function" then
            local ok, parsed = pcall(HugeUtil.Parse, value)
            if ok and type(parsed) == "number" then
                return parsed
            end
        end

        return nil
    end

    local function meetsWallDamageRequirement(actualDamage, requiredDamage)
        if actualDamage == nil or requiredDamage == nil then
            return false
        end

        if type(actualDamage) ~= "number" then
            local ok, result = pcall(function()
                if type(actualDamage.IsGreaterOrEqual) == "function" then
                    return actualDamage:IsGreaterOrEqual(requiredDamage)
                end
                return nil
            end)
            if ok and type(result) == "boolean" then
                return result
            end
        end

        local actualNumber = parseDamageNumber(actualDamage)
        local requiredNumber = parseDamageNumber(requiredDamage)
        return actualNumber ~= nil and requiredNumber ~= nil and actualNumber >= requiredNumber
    end

    local function getNextWallPlan()
        if not AreaUtil or not GateReach or not QuestUtil or not PlayerStats or not GateHint then
            return nil, false
        end

        local data = getPlayerData()
        if not data then
            return nil, false
        end

        local zoneId = getUnlockedZone()
        local currentArea = getHighestUnlockedFarmArea(zoneId)
        if not zoneId or not currentArea or LocalPlayer:GetAttribute("BossFight") ~= nil then
            return nil, false
        end

        local ok, targetArea, gate = pcall(function()
            return GateReach.Target(data, LocalPlayer, zoneId, currentArea)
        end)
        if not ok or not targetArea or not gate or not gate:IsA("BasePart") or not gate:IsDescendantOf(Workspace) then
            return nil, false
        end

        local damageOk, actualDamage = pcall(QuestUtil.Damage, data, PlayerStats)
        local requirementOk, requiredDamage = pcall(GateHint.RecommendedDamage, zoneId, targetArea)
        if not damageOk or not requirementOk or actualDamage == nil or requiredDamage == nil then
            return nil, false
        end

        return {
            zoneId = zoneId,
            currentArea = currentArea,
            areaId = targetArea,
            gate = gate,
            actualDamage = actualDamage,
            requiredDamage = requiredDamage
        }, meetsWallDamageRequirement(actualDamage, requiredDamage)
    end

    local function getNextBossPlan()
        if not BossUtil or not AreaUtil or type(BossClientState) ~= "table"
            or type(BossUtil.BossRoomOpen) ~= "function"
            or type(BossUtil.Circle) ~= "function"
            or type(BossUtil.CircleShown) ~= "function"
            or type(BossUtil.Joinable) ~= "function"
            or type(BossUtil.CooldownLeft) ~= "function"
            or type(BossUtil.AutoBlocked) ~= "function"
            or type(BossUtil.InCircle) ~= "function"
            or type(BossUtil.Beaten) ~= "function" then
            return nil
        end

        if LocalPlayer:GetAttribute("BossFight") ~= nil then
            return nil
        end

        local data = getPlayerData()
        local zoneId = getUnlockedZone()
        if not data or not zoneId then
            return nil
        end

        local blockedOk, blocked = pcall(BossUtil.AutoBlocked, LocalPlayer)
        if not blockedOk or blocked == true then
            return nil
        end

        local beatenOk, beaten = pcall(BossUtil.Beaten, data, zoneId)
        if beatenOk and beaten == true then
            return nil
        end

        local roomOk, roomOpen = pcall(BossUtil.BossRoomOpen, data, zoneId)
        if not roomOk or roomOpen ~= true then
            return nil
        end

        local shownOk, shown = pcall(BossUtil.CircleShown, data, zoneId, LocalPlayer)
        local joinOk, joinable = pcall(BossUtil.Joinable, zoneId)
        if not ((shownOk and shown == true) or (joinOk and joinable == true)) then
            return nil
        end

        local cooldownOk, cooldown = pcall(BossUtil.CooldownLeft, data, zoneId)
        if not cooldownOk or (tonumber(cooldown) or math.huge) > 0 then
            return nil
        end

        local circleOk, circle = pcall(BossUtil.Circle, zoneId)
        if not circleOk or not circle or not circle:IsA("BasePart") or not circle:IsDescendantOf(Workspace) then
            return nil
        end

        local bossName
        if type(BossUtil.BossOf) == "function" then
            local nameOk, name = pcall(BossUtil.BossOf, zoneId)
            if nameOk then
                bossName = name
            end
        end

        return {
            zoneId = zoneId,
            circle = circle,
            bossName = tostring(bossName or getZoneLabel(zoneId))
        }
    end

    local function teleportToBossCircle(plan)
        if not plan or not plan.circle or not plan.circle:IsDescendantOf(Workspace) or not BossUtil then
            return false
        end

        local _, root, humanoid = getCharacterRoot()
        if not root or not humanoid then
            return false
        end

        local circle = plan.circle
        local rootHeight = humanoid.HipHeight + root.Size.Y * 0.5 + 0.15
        local destination = Vector3.new(circle.Position.X, circle.Position.Y + rootHeight, circle.Position.Z)
        local look = Vector3.new(circle.CFrame.LookVector.X, 0, circle.CFrame.LookVector.Z)
        if look.Magnitude < 0.01 then
            look = Vector3.new(0, 0, -1)
        else
            look = look.Unit
        end

        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        root.CFrame = CFrame.lookAt(destination, destination + look)

        local insideOk, inside = pcall(BossUtil.InCircle, circle, root.Position, 0)
        return insideOk and inside == true
    end

    local function beginBossProgression(plan)
        if not plan or not teleportToBossCircle(plan) then
            return false
        end

        cancelChickenTween()
        cancelBossTween()
        State.bossFightPhaseToken = nil
        State.bossFightPhaseSince = 0
        State.bossMovedFightToken = nil
        State.bossTweenRetryAt = 0
        plan.startToken = nil
        plan.startRetryAt = 0
        plan.leaderNoticeAt = 0
        State.breakingBoss = true
        State.bossTarget = plan
        State.bossCompletedAt = 0
        State.nextBossPositionCheck = os.clock() + 0.15
        State.lastChickenTarget = nil
        notify("Entering zone boss", "Joining the " .. tostring(plan.bossName) .. " challenge circle.", 5)
        return true
    end

    local function restoreBossMovementState()
        if State.bossTweenHumanoid and State.bossTweenPreviousAutoRotate ~= nil then
            pcall(function()
                State.bossTweenHumanoid.AutoRotate = State.bossTweenPreviousAutoRotate
            end)
        end
        State.bossTweenHumanoid = nil
        State.bossTweenPreviousAutoRotate = nil
    end

    cancelBossTween = function()
        State.bossTweenToken = State.bossTweenToken + 1
        local tween = State.bossTween
        State.bossTween = nil
        State.bossTweenRoot = nil
        State.bossTweenTargetToken = nil
        if tween then
            pcall(function()
                tween:Cancel()
            end)
        end
        restoreBossMovementState()
    end

    local function getBossModelAndPosition()
        if type(HordeClient) ~= "table" or type(HordeClient.GetModel) ~= "function" then
            return nil, nil, "HordeClient.GetModel is unavailable."
        end

        local bossId = type(BossClientState) == "table" and BossClientState.bossId or nil
        if bossId == nil then
            return nil, nil, "Boss fight started, but bossId has not replicated yet."
        end

        local modelOk, model = pcall(HordeClient.GetModel, bossId)
        if not modelOk then
            return nil, nil, "Boss model lookup failed: " .. tostring(model)
        end
        if typeof(model) ~= "Instance" or not model:IsA("Model") or not model.Parent then
            return nil, nil, "Boss model is not ready yet."
        end

        local position
        local pivotOk, pivot = pcall(function()
            return model:GetPivot()
        end)
        if pivotOk and typeof(pivot) == "CFrame" then
            position = pivot.Position
        end

        if not position and type(HordeClient.GetPosition) == "function" then
            local positionOk, value = pcall(HordeClient.GetPosition, bossId)
            if positionOk and typeof(value) == "Vector3" then
                position = value
            end
        end

        if not position then
            return nil, nil, "Boss model position is not available yet."
        end
        return model, position, nil
    end

    local function updateBossApproachTween(now)
        if type(BossClientState) ~= "table" or BossClientState.phase ~= "Fight" then
            State.bossFightPhaseToken = nil
            State.bossFightPhaseSince = 0
            return
        end

        local fightToken = BossClientState.fightToken
        if fightToken == nil then
            return
        end
        if State.bossFightPhaseToken ~= fightToken then
            State.bossFightPhaseToken = fightToken
            State.bossFightPhaseSince = now
            return
        end
        if now - State.bossFightPhaseSince < 1.25 then
            return
        end
        if State.bossMovedFightToken == fightToken then
            return
        end
        if now < State.bossTweenRetryAt then
            return
        end

        local model, bossPosition, targetError = getBossModelAndPosition()
        if not model then
            State.bossTweenRetryAt = now + 1
            if targetError then
                warn("[Farming] Boss approach is waiting:", targetError)
            end
            return
        end

        local _, root, humanoid = getCharacterRoot()
        if not root or not humanoid or humanoid.Health <= 0 then
            State.bossTweenRetryAt = now + 1
            return
        end

        local boxOk, _, boxSize = pcall(function()
            return model:GetBoundingBox()
        end)
        if not boxOk or typeof(boxSize) ~= "Vector3" then
            boxSize = Vector3.new(16, 16, 16)
        end

        local horizontalToBoss = Vector3.new(
            bossPosition.X - root.Position.X,
            0,
            bossPosition.Z - root.Position.Z
        )
        local horizontalDistance = horizontalToBoss.Magnitude
        local standOff = math.clamp(math.max(boxSize.X, boxSize.Z) * 0.35, 7, 18)

        if horizontalDistance <= standOff + 2 then
            State.bossMovedFightToken = fightToken
            notify("Boss approach", "Already within boss attack range.", 3)
            return
        end

        local direction
        if horizontalDistance > 0.01 then
            direction = horizontalToBoss.Unit
        else
            local pivotOk, pivot = pcall(function()
                return model:GetPivot()
            end)
            local look = pivotOk and pivot and pivot.LookVector or Vector3.new(0, 0, -1)
            direction = Vector3.new(look.X, 0, look.Z)
            if direction.Magnitude < 0.01 then
                direction = Vector3.new(0, 0, -1)
            else
                direction = direction.Unit
            end
        end

        local destination = bossPosition - direction * standOff
        destination = Vector3.new(destination.X, root.Position.Y, destination.Z)
        local targetCFrame = CFrame.lookAt(
            destination,
            Vector3.new(bossPosition.X, destination.Y, bossPosition.Z)
        )
        local duration = math.clamp(horizontalDistance / 65, 0.4, 4)
        local tweenInfo = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        local createOk, tweenOrError = pcall(function()
            return TweenService:Create(root, tweenInfo, {CFrame = targetCFrame})
        end)
        if not createOk or not tweenOrError then
            State.bossTweenRetryAt = now + 1
            warn("[Farming] Could not create boss approach tween:", tweenOrError)
            return
        end

        cancelChickenTween()
        cancelBossTween()
        State.bossTweenToken = State.bossTweenToken + 1
        local tweenToken = State.bossTweenToken
        State.bossTween = tweenOrError
        State.bossTweenRoot = root
        State.bossTweenHumanoid = humanoid
        State.bossTweenPreviousAutoRotate = humanoid.AutoRotate
        State.bossTweenTargetToken = fightToken
        State.bossMovedFightToken = fightToken
        humanoid.AutoRotate = false

        local thisTween = tweenOrError
        thisTween.Completed:Connect(function(playbackState)
            if State.bossTweenToken ~= tweenToken or State.bossTween ~= thisTween then
                return
            end
            State.bossTween = nil
            State.bossTweenRoot = nil
            State.bossTweenTargetToken = nil
            restoreBossMovementState()
            if playbackState == Enum.PlaybackState.Completed then
                notify("Boss approach complete", "Moved within attack range of " .. tostring(BossClientState.bossName or BossClientState.bossId) .. ".", 4)
            end
        end)

        local playOk, playError = pcall(function()
            thisTween:Play()
        end)
        if not playOk then
            cancelBossTween()
            State.bossMovedFightToken = nil
            State.bossTweenRetryAt = now + 1
            warn("[Farming] Boss approach tween failed:", playError)
            return
        end

        notify("Moving to boss", string.format("Tweening toward %s (%.0f studs, %.1fs).", tostring(BossClientState.bossName or BossClientState.bossId), horizontalDistance, duration), 4)
    end

    local function clearBossProgression()
        cancelBossTween()
        State.breakingBoss = false
        State.bossTarget = nil
        State.bossCompletedAt = 0
        State.nextBossPositionCheck = 0
        State.bossFightPhaseToken = nil
        State.bossFightPhaseSince = 0
        State.bossMovedFightToken = nil
        State.bossTweenRetryAt = 0
        State.bossStartWaitNoticeAt = 0
    end

    local function updateBossProgression(now)
        local plan = State.bossTarget
        if not plan then
            clearBossProgression()
            return
        end

        local bossPhase = type(BossClientState) == "table" and BossClientState.phase or nil
        if bossPhase == "Fight" then
            updateBossApproachTween(now)
        else
            State.bossFightPhaseToken = nil
            State.bossFightPhaseSince = 0
        end

        local bossFightActive = LocalPlayer:GetAttribute("BossFight") ~= nil
        if bossFightActive then
            State.bossCompletedAt = 0
            return
        end

        local data = getPlayerData()
        local beatenOk, beaten = pcall(BossUtil.Beaten, data, plan.zoneId)
        local currentZone = getUnlockedZone()
        local unlockedNextZone = currentZone > plan.zoneId
        if (beatenOk and beaten == true) or unlockedNextZone then
            if State.bossCompletedAt == 0 then
                State.bossCompletedAt = now + 3
                return
            end

            if now >= State.bossCompletedAt then
                clearBossProgression()
                State.selectedArea = "Highest Unlocked Area"
                State.nextWallCheck = now + 1.5
                State.lastChickenTarget = nil
                notify("Zone boss defeated", "The next zone is unlocked. Moving to your highest unlocked farming area.", 5)
                if State.autoFarm and State.autoBreakWalls then
                    travelToSelectedArea("boss-defeated")
                end
            end
            return
        end

        local bossPhase = type(BossClientState) == "table" and BossClientState.phase or nil
        if bossPhase == "Countdown" then
            State.bossCompletedAt = 0
            return
        elseif bossPhase and bossPhase ~= "Idle" then
            State.bossCompletedAt = 0
            return
        end

        if bossPhase == "Idle" and now >= State.bossStartWaitNoticeAt then
            State.bossStartWaitNoticeAt = now + 8
            notifyWindow("Auto Boss waiting", "Inside the eligible circle. Waiting for the game to finish its native challenge registration.", 5)
        end

        if now < State.nextBossPositionCheck then
            return
        end
        State.nextBossPositionCheck = now + 0.25

        local circleOk, currentCircle = pcall(BossUtil.Circle, plan.zoneId)
        if not circleOk or not currentCircle or not currentCircle:IsA("BasePart") or not currentCircle:IsDescendantOf(Workspace) then
            return
        end

        plan.circle = currentCircle
        local _, root = getCharacterRoot()
        local inCircle = false
        if root then
            local insideOk, inside = pcall(BossUtil.InCircle, currentCircle, root.Position, 0)
            inCircle = insideOk and inside == true
        end

        if not inCircle then
            teleportToBossCircle(plan)
        end
    end

    local function teleportToWallCircle(gate)
        if not GateReach or type(GateReach.Circle) ~= "function" or not gate or not gate:IsA("BasePart") then
            return false
        end

        local _, root, humanoid = getCharacterRoot()
        if not root or not humanoid then
            return false
        end

        local ok, circlePosition, circleDirection = pcall(GateReach.Circle, gate)
        if not ok or typeof(circlePosition) ~= "Vector3" or typeof(circleDirection) ~= "Vector3" then
            return false
        end

        local outward = Vector3.new(circleDirection.X, 0, circleDirection.Z)
        if outward.Magnitude < 0.01 then
            return false
        end
        outward = outward.Unit

        local standDistance = 10
        local floorPosition = circlePosition + outward * standDistance
        local rootHeight = humanoid.HipHeight + root.Size.Y * 0.5 + 0.15
        local destination = floorPosition + Vector3.new(0, rootHeight, 0)
        local lookAt = Vector3.new(gate.Position.X, destination.Y, gate.Position.Z)

        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        root.CFrame = CFrame.lookAt(destination, lookAt)

        local insideOk, inside = pcall(GateReach.InCircle, gate, root.Position, 0)
        if insideOk and inside then
            return true
        end

        local closerPosition = circlePosition + outward * 4 + Vector3.new(0, rootHeight, 0)
        root.CFrame = CFrame.lookAt(closerPosition, lookAt)
        local retryOk, retryInside = pcall(GateReach.InCircle, gate, root.Position, 0)
        return retryOk and retryInside == true
    end

    local function beginWallBreak(plan)
        if not plan or not plan.gate or not teleportToWallCircle(plan.gate) then
            return false
        end

        cancelChickenTween()
        State.breakingWall = true
        State.wallTarget = plan
        State.wallStartedAt = os.clock()
        State.nextWallProgressCheck = State.wallStartedAt + 0.5
        State.nextWallPositionCheck = State.wallStartedAt + 1.25
        State.lastChickenTarget = nil

        notify(
            "Breaking " .. getAreaLabel(plan.zoneId, plan.areaId),
            "Your damage meets the game's recommended requirement. Staying in the gate circle and attacking.",
            5
        )
        return true
    end

    local function finishWallBreak(success, now)
        local plan = State.wallTarget
        State.breakingWall = false
        State.wallTarget = nil
        State.wallStartedAt = 0
        State.nextWallProgressCheck = 0
        State.nextWallPositionCheck = 0
        State.nextWallCheck = now + (success and 1.5 or 20)
        State.lastChickenTarget = nil
        cancelChickenTween()

        if success and plan then
            notify("Wall broken", "Unlocked " .. getAreaLabel(plan.zoneId, plan.areaId) .. ". Moving to your highest unlocked area.", 5)
            travelToSelectedArea("wall")
        elseif State.autoFarm then
            notify("Wall attempt paused", "The wall did not unlock in time. Returning to the highest unlocked area before retrying.", 5)
            travelToSelectedArea("wall-retry")
        end
    end

    local function updateWallBreak(now)
        local plan = State.wallTarget
        if not plan then
            State.breakingWall = false
            return
        end

        if now >= State.nextWallProgressCheck then
            State.nextWallProgressCheck = now + 0.5
            local openedArea = getUnlockedArea(plan.zoneId)
            if openedArea >= plan.areaId then
                finishWallBreak(true, now)
                return
            end
        end

        if now - State.wallStartedAt >= 45 then
            finishWallBreak(false, now)
            return
        end

        if now >= State.nextWallPositionCheck then
            State.nextWallPositionCheck = now + 1.25
            local _, root = getCharacterRoot()
            local inCircle = false
            if root and plan.gate and plan.gate.Parent and GateReach and type(GateReach.InCircle) == "function" then
                local ok, result = pcall(GateReach.InCircle, plan.gate, root.Position, 0)
                inCircle = ok and result == true
            end

            if not inCircle and plan.gate and plan.gate.Parent then
                teleportToWallCircle(plan.gate)
            end
        end
    end

    local function adoptNativeBossChallenge(now)
        if State.breakingBoss or LocalPlayer:GetAttribute("BossFight") ~= nil
            or type(BossClientState) ~= "table"
            or type(BossUtil) ~= "table"
            or type(BossUtil.InChallengeCircle) ~= "function" then
            return false
        end

        local data = getPlayerData()
        if not data then
            if now >= State.bossStartWaitNoticeAt then
                State.bossStartWaitNoticeAt = now + 8
                notifyWindow("Auto Boss waiting", "PlayerData is not ready yet, so the native challenge-circle check cannot run.", 5)
            end
            return false
        end
        local insideOk, inside = pcall(BossUtil.InChallengeCircle, LocalPlayer, data)
        if not insideOk or inside ~= true then
            if BossClientState.phase == "Countdown" and BossClientState.leader == true
                and now >= State.bossStartWaitNoticeAt then
                State.bossStartWaitNoticeAt = now + 8
                local blockedOk, blocked = pcall(BossUtil.AutoBlocked, LocalPlayer)
                local reason = blockedOk and blocked == true
                    and "The game's Auto Attack / boss-call restriction is active. Turn off the blocking in-game setting, then re-enter the eligible circle."
                    or "The game's InChallengeCircle check has not confirmed this player inside an eligible circle."
                notifyWindow("Auto Boss waiting", reason .. " No StartLobby request was sent.", 6)
            end
            return false
        end

        local _, root = getCharacterRoot()
        local detectedZoneId, detectedCircle
        if root and type(BossUtil.Circle) == "function" and type(BossUtil.InCircle) == "function" then
            for _, candidateZoneId in ipairs(zoneIds) do
                local circleOk, circle = pcall(BossUtil.Circle, candidateZoneId)
                if circleOk and circle and circle:IsA("BasePart") and circle:IsDescendantOf(Workspace) then
                    local positionOk, inCircle = pcall(BossUtil.InCircle, circle, root.Position, 0)
                    if positionOk and inCircle == true then
                        detectedZoneId = tonumber(circle:GetAttribute("Level")) or candidateZoneId
                        detectedCircle = circle
                        break
                    end
                end
            end
        end

        detectedZoneId = detectedZoneId or getUnlockedZone()
        if not detectedZoneId then
            return false
        end

        if not detectedCircle and type(BossUtil.Circle) == "function" then
            local circleOk, circle = pcall(BossUtil.Circle, detectedZoneId)
            if circleOk and circle and circle:IsA("BasePart") then
                detectedCircle = circle
            end
        end

        local bossName = getZoneLabel(detectedZoneId)
        if type(BossUtil.BossOf) == "function" then
            local nameOk, name = pcall(BossUtil.BossOf, detectedZoneId)
            if nameOk and name ~= nil then
                bossName = tostring(name)
            end
        end

        cancelChickenTween()
        cancelBossTween()
        State.breakingWall = false
        State.wallTarget = nil
        State.wallStartedAt = 0
        State.nextWallProgressCheck = 0
        State.nextWallPositionCheck = 0
        State.breakingBoss = true
        State.bossTarget = {
            zoneId = detectedZoneId,
            circle = detectedCircle,
            bossName = bossName,
            startToken = nil,
            startRetryAt = 0,
            leaderNoticeAt = 0
        }
        State.bossCompletedAt = 0
        State.nextBossPositionCheck = now + 0.15
        State.bossFightPhaseToken = nil
        State.bossFightPhaseSince = 0
        State.bossMovedFightToken = nil
        State.bossTweenRetryAt = 0
        State.lastChickenTarget = nil
        notify("Native boss circle detected", "Using the game's confirmed challenge state for " .. bossName .. ".", 4)
        return true
    end

    local function updateWallProgression(now)
        if not State.autoFarm or not State.autoBreakWalls or State.traveling then
            return
        end

        if adoptNativeBossChallenge(now) then
            updateBossProgression(now)
            return
        end

        if State.breakingBoss then
            updateBossProgression(now)
            return
        end

        if State.breakingWall then
            updateWallBreak(now)
            return
        end

        if not State.areaReady then
            return
        end

        if now < State.nextWallCheck then
            return
        end
        State.nextWallCheck = now + 2.5

        local plan, enoughDamage = getNextWallPlan()
        if plan then
            if enoughDamage then
                beginWallBreak(plan)
            end
            return
        end

        local bossPlan = getNextBossPlan()
        if bossPlan then
            beginBossProgression(bossPlan)
        end
    end

    local function getTaggedAreaParts(zoneId, areaId)
        local matching = {}

        for _, part in ipairs(CollectionService:GetTagged(ZoneTag)) do
            if part:IsA("BasePart") and part:IsDescendantOf(Workspace) then
                local level = tonumber(part:GetAttribute("Level"))
                local area = tonumber(part:GetAttribute("Area")) or 1
                if level == zoneId and area == areaId then
                    table.insert(matching, part)
                end
            end
        end

        return matching
    end

    local function getPartBounds(part)
        local half = part.Size * 0.5
        local cf = part.CFrame
        local right = cf.RightVector
        local up = cf.UpVector
        local look = cf.LookVector
        local extent = Vector3.new(
            math.abs(right.X) * half.X + math.abs(up.X) * half.Y + math.abs(look.X) * half.Z,
            math.abs(right.Y) * half.X + math.abs(up.Y) * half.Y + math.abs(look.Y) * half.Z,
            math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(look.Z) * half.Z
        )

        return part.Position - extent, part.Position + extent
    end

    local function isInsideAreaPart(part, rootPosition, rootSize)
        local localPoint = part.CFrame:PointToObjectSpace(rootPosition)
        local half = part.Size * 0.5
        local rootHalf = rootSize * 0.5
        local safeX = math.max(0, half.X - rootHalf.X - 1)
        local safeZ = math.max(0, half.Z - rootHalf.Z - 1)
        return math.abs(localPoint.X) <= safeX
            and math.abs(localPoint.Y) <= half.Y + rootHalf.Y
            and math.abs(localPoint.Z) <= safeZ
    end

    local function findAreaSpawnCFrame(zoneId, areaId, character, root, humanoid, cachedParts)
        local parts = cachedParts or getTaggedAreaParts(zoneId, areaId)
        if #parts == 0 then
            return nil
        end

        local minBound = Vector3.new(math.huge, math.huge, math.huge)
        local maxBound = Vector3.new(-math.huge, -math.huge, -math.huge)
        local candidates = {}

        for _, part in ipairs(parts) do
            local partMin, partMax = getPartBounds(part)
            minBound = Vector3.new(
                math.min(minBound.X, partMin.X),
                math.min(minBound.Y, partMin.Y),
                math.min(minBound.Z, partMin.Z)
            )
            maxBound = Vector3.new(
                math.max(maxBound.X, partMax.X),
                math.max(maxBound.Y, partMax.Y),
                math.max(maxBound.Z, partMax.Z)
            )
            table.insert(candidates, Vector2.new(part.Position.X, part.Position.Z))
        end

        local centerX = (minBound.X + maxBound.X) * 0.5
        local centerZ = (minBound.Z + maxBound.Z) * 0.5
        table.insert(candidates, 1, Vector2.new(centerX, centerZ))

        local xInset = math.min(6, math.max(0, (maxBound.X - minBound.X) * 0.08))
        local zInset = math.min(6, math.max(0, (maxBound.Z - minBound.Z) * 0.08))
        for _, xScale in ipairs({0.25, 0.5, 0.75}) do
            for _, zScale in ipairs({0.25, 0.5, 0.75}) do
                local x = minBound.X + xInset + (maxBound.X - minBound.X - xInset * 2) * xScale
                local z = minBound.Z + zInset + (maxBound.Z - minBound.Z - zInset * 2) * zScale
                table.insert(candidates, Vector2.new(x, z))
            end
        end

        local filter = {character}
        local horde = Workspace:FindFirstChild("Horde")
        if horde then
            table.insert(filter, horde)
        end
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = filter
        params.IgnoreWater = true
        params.RespectCanCollide = true

        local tried = {}
        for _, candidate in ipairs(candidates) do
            local key = string.format("%.1f:%.1f", candidate.X, candidate.Y)
            if not tried[key] then
                tried[key] = true
                local rayOrigin = Vector3.new(candidate.X, maxBound.Y + 150, candidate.Y)
                local hit = Workspace:Raycast(rayOrigin, Vector3.new(0, -1000, 0), params)
                if hit then
                    local floorY = hit.Position.Y + humanoid.HipHeight + root.Size.Y * 0.5 + 0.15
                    local position = Vector3.new(candidate.X, floorY, candidate.Y)
                    for _, part in ipairs(parts) do
                        if isInsideAreaPart(part, position, root.Size) then
                            return CFrame.new(position) * root.CFrame.Rotation
                        end
                    end
                end
            end
        end

        return nil
    end

    local function isPositionInsideAreaParts(position, parts, padding)
        padding = padding or Vector3.zero

        for _, part in ipairs(parts or {}) do
            if part and part:IsA("BasePart") and part:IsDescendantOf(Workspace) then
                local localPosition = part.CFrame:PointToObjectSpace(position)
                local half = part.Size * 0.5
                local allowed = Vector3.new(
                    math.max(0, half.X - padding.X),
                    math.max(0, half.Y - padding.Y),
                    math.max(0, half.Z - padding.Z)
                )

                if math.abs(localPosition.X) <= allowed.X
                    and math.abs(localPosition.Y) <= allowed.Y
                    and math.abs(localPosition.Z) <= allowed.Z then
                    return true
                end
            end
        end

        return false
    end

    local function isCharacterInsideArea(root, zoneId, areaId, cachedParts)
        if not root or not root.Parent then
            return false
        end

        local parts = cachedParts or getTaggedAreaParts(zoneId, areaId)
        if #parts == 0 then
            return false
        end

        local params = OverlapParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {root.Parent}

        local ok, overlapping = pcall(function()
            return Workspace:GetPartsInPart(root, params)
        end)
        if ok then
            for _, part in ipairs(overlapping) do
                if CollectionService:HasTag(part, ZoneTag) then
                    local level = tonumber(part:GetAttribute("Level"))
                    local area = tonumber(part:GetAttribute("Area")) or 1
                    if level == zoneId and area == areaId then
                        return true
                    end
                end
            end
        end

        local padding = Vector3.new(root.Size.X * 0.2, root.Size.Y * 0.2, root.Size.Z * 0.2)
        return isPositionInsideAreaParts(root.Position, parts, padding)
    end

    local function waitForCharacterRoot(token, timeout)
        local deadline = os.clock() + timeout
        repeat
            if token ~= State.travelToken then
                return nil, nil, nil
            end
            local character, root, humanoid = getCharacterRoot()
            if character and root and humanoid then
                return character, root, humanoid
            end
            task.wait(0.2)
        until os.clock() >= deadline

        return nil, nil, nil
    end

    local function failAreaTravel(token, title, message)
        if token ~= State.travelToken then
            return
        end

        State.traveling = false
        State.areaReady = false
        State.activeAreaParts = nil
        State.lastChickenTarget = nil
        cancelChickenTween()

        if State.autoFarm then
            State.autoFarm = false
            State.farmStartedAt = 0
            State.breakingWall = false
            State.wallTarget = nil
            State.wallStartedAt = 0
            State.nextWallProgressCheck = 0
            setAutoSwing(false)
            if AutoFarmToggle then
                AutoFarmToggle:Set(false)
            end
        end

        notify(title, message, 6)
    end

    travelToSelectedArea = function(reason)
        State.travelToken = State.travelToken + 1
        local token = State.travelToken
        State.traveling = false
        State.areaReady = false
        State.activeAreaParts = nil
        State.lastChickenTarget = nil
        State.nextChickenCheck = os.clock() + 1
        cancelChickenTween()

        local zoneId, areaId, label, resolveError = resolveSelectedArea()
        if not zoneId or not areaId then
            notify("Area selection failed", tostring(resolveError or "No target area was selected."))
            return false
        end

        local valid, validationError = validateAreaTarget(zoneId, areaId)
        if not valid then
            notify("Area unavailable", validationError)
            return false
        end

        State.traveling = true

        if not teleportToZone(zoneId) then
            State.traveling = false
            return false
        end

        State.returnToSelectedArea = true

        if reason ~= "respawn" and reason ~= "periodic" then
            notify("Traveling", "Moving to " .. label .. ".", 3)
        end

        task.spawn(function()
            local ok, travelError = pcall(function()
                local character, root, humanoid = waitForCharacterRoot(token, 18)
                if not character or not root or not humanoid then
                    failAreaTravel(token, "Area travel timed out", "Your character did not become ready after the teleport.")
                    return
                end

                task.wait(1.1)
                if token ~= State.travelToken then
                    return
                end

                local deadline = os.clock() + 18
                local destination
                local areaParts
                repeat
                    if token ~= State.travelToken then
                        return
                    end

                    character, root, humanoid = getCharacterRoot()
                    if not areaParts then
                        local foundParts = getTaggedAreaParts(zoneId, areaId)
                        if #foundParts > 0 then
                            areaParts = foundParts
                        end
                    end
                    if character and root and humanoid and areaParts then
                        destination = findAreaSpawnCFrame(zoneId, areaId, character, root, humanoid, areaParts)
                    end

                    if not destination then
                        task.wait(0.35)
                    end
                until destination or os.clock() >= deadline

                if token ~= State.travelToken then
                    return
                end

                if not destination then
                    failAreaTravel(token, "Area not found", "The game did not load a safe position for " .. label .. ". Farming was stopped to prevent farming the wrong area.")
                    return
                end

                local currentCharacter, currentRoot = getCharacterRoot()
                if not currentCharacter or not currentRoot then
                    failAreaTravel(token, "Area travel interrupted", "Your character was not ready when the area position was found.")
                    return
                end

                currentRoot.AssemblyLinearVelocity = Vector3.zero
                currentRoot.AssemblyAngularVelocity = Vector3.zero
                currentRoot.CFrame = destination

                task.wait(0.6)
                if token ~= State.travelToken then
                    return
                end

                local _, verifyRoot = getCharacterRoot()
                if not verifyRoot or not isCharacterInsideArea(verifyRoot, zoneId, areaId, areaParts) then
                    failAreaTravel(token, "Area check failed", "The game has not registered " .. label .. " as your current area. Farming was stopped.")
                    return
                end

                State.traveling = false
                State.areaReady = true
                State.activeAreaParts = areaParts or getTaggedAreaParts(zoneId, areaId)
                State.lastChickenTarget = nil
                State.nextChickenCheck = os.clock() + 0.75
                State.nextAreaCheck = os.clock() + AREA_BOUNDARY_CHECK_INTERVAL
                State.nextAreaReturn = os.clock() + AREA_RETURN_INTERVAL

                if reason == "respawn" then
                    notify("Returned after respawn", "Back at " .. label .. ".", 4)
                elseif reason ~= "periodic" then
                    notify("Area ready", "Now at " .. label .. ".", 3)
                end
            end)

            if not ok then
                failAreaTravel(token, "Area travel error", tostring(travelError))
                warn("[Fight Chickens] Area travel failed:", travelError)
            end
        end)

        return true
    end

    local function horizontalDistance(a, b)
        local delta = Vector3.new(a.X - b.X, 0, a.Z - b.Z)
        return delta.Magnitude
    end

    local function getChickenPrimaryPart(model, hordeFolder)
        if not model or not model:IsA("Model") or model.Parent ~= hordeFolder then
            return nil
        end

        local primary = model.PrimaryPart
        if not primary or not primary:IsA("BasePart") or not primary:IsDescendantOf(model) then
            return nil
        end

        return primary
    end

    local function isChickenAlive(model, hordeFolder)
        local primary = getChickenPrimaryPart(model, hordeFolder)
        if not primary then
            return false, nil
        end

        local humanoid = model:FindFirstChildOfClass("Humanoid")
        if humanoid and humanoid.Health <= 0 then
            return false, nil
        end

        for _, key in ipairs({"Health", "CurrentHealth", "HP"}) do
            local attribute = model:GetAttribute(key)
            if typeof(attribute) == "number" and attribute <= 0 then
                return false, nil
            end

            local valueObject = model:FindFirstChild(key)
            if valueObject and valueObject:IsA("ValueBase") then
                local value = tonumber(valueObject.Value)
                if value and value <= 0 then
                    return false, nil
                end
            end
        end

        local healthBar = model:FindFirstChild("EnemyHealthBar", true)
        if healthBar then
            local amount = healthBar:FindFirstChild("Amount", true)
            if amount and amount:IsA("TextLabel") then
                local currentHealth = tonumber(amount.Text:match("^%s*([%d%.]+)"))
                if currentHealth and currentHealth <= 0 then
                    return false, nil
                end
            end

            local fill = healthBar:FindFirstChild("Fill", true)
            if fill and fill:IsA("GuiObject") then
                local width = fill.Size.X
                if width.Scale <= 0 and width.Offset <= 0 then
                    return false, nil
                end
            end
        end

        return true, primary
    end
    local function isPositionInSelectedArea(position, padding)
        local parts = State.activeAreaParts
        if type(parts) ~= "table" or #parts == 0 then
            return false
        end

        return isPositionInsideAreaParts(position, parts, padding or Vector3.zero)
    end

    local function isRootSafelyInsideSelectedArea(root)
        if not root or not root.Parent then
            return false
        end

        local padding = Vector3.new(
            root.Size.X * 0.5 + 0.65,
            root.Size.Y * 0.25,
            root.Size.Z * 0.5 + 0.65
        )
        return isPositionInSelectedArea(root.Position, padding)
    end

    local function getNearestChicken(playerPosition)
        local hordeFolder = Workspace:FindFirstChild("Horde")
        if not hordeFolder then
            return nil, nil, nil
        end

        local previousTarget = State.lastChickenTarget
        local previousAlive, previousPart = isChickenAlive(previousTarget, hordeFolder)
        if previousAlive and previousPart and isPositionInSelectedArea(previousPart.Position) then
            local previousPosition = previousPart.Position
            if horizontalDistance(previousPosition, playerPosition) <= 75 then
                return previousTarget, previousPosition
            end
        else
            State.lastChickenTarget = nil
        end

        local nearestModel
        local nearestPosition
        local nearestDistance = math.huge

        for _, model in ipairs(hordeFolder:GetChildren()) do
            if model:IsA("Model") then
                local alive, primary = isChickenAlive(model, hordeFolder)
                if alive and primary and isPositionInSelectedArea(primary.Position) then
                    local position = primary.Position
                    local distance = horizontalDistance(position, playerPosition)
                    if distance < nearestDistance and distance <= 2000 then
                        nearestDistance = distance
                        nearestModel = model
                        nearestPosition = position
                    end
                end
            end
        end

        return nearestModel, nearestPosition
    end

    cancelChickenTween = function()
        State.chickenTweenToken = State.chickenTweenToken + 1

        local tween = State.chickenTween
        State.chickenTween = nil
        State.chickenTweenTarget = nil
        State.chickenTweenRoot = nil
        State.chickenTweenTargetPosition = nil

        if tween then
            pcall(function()
                tween:Cancel()
            end)
        end
    end

    local function connectEnemyKilledSignal()
        local signal = ClientSignals and ClientSignals.EnemyKilled
        if not signal or type(signal.Connect) ~= "function" then
            return nil
        end

        local ok, connection = pcall(function()
            return signal:Connect(function(position)
                if not State.autoFarm or typeof(position) ~= "Vector3" then
                    return
                end

                local target = State.chickenTweenTarget or State.lastChickenTarget
                local folder = Workspace:FindFirstChild("Horde")
                local part = folder and getChickenPrimaryPart(target, folder)
                if part and (part.Position - position).Magnitude <= 25 then
                    State.lastChickenTarget = nil
                    if State.chickenTweenTarget == target then
                        cancelChickenTween()
                    end
                    State.nextChickenCheck = 0
                end
            end)
        end)

        if ok then
            return connection
        end

        warn("[Fight Chickens] Could not connect EnemyKilled signal:", connection)
        return nil
    end

    local function getChickenApproachCFrame(root, humanoid, chickenPosition)
        local current = root.Position
        local away = Vector3.new(current.X - chickenPosition.X, 0, current.Z - chickenPosition.Z)

        if away.Magnitude < 0.25 then
            local look = root.CFrame.LookVector
            away = Vector3.new(-look.X, 0, -look.Z)
        end

        if away.Magnitude < 0.25 then
            away = Vector3.new(0, 0, 1)
        else
            away = away.Unit
        end

        local destination = Vector3.new(chickenPosition.X, current.Y, chickenPosition.Z) + away * 5.5
        local filter = {}

        if LocalPlayer.Character then
            table.insert(filter, LocalPlayer.Character)
        end

        local hordeFolder = Workspace:FindFirstChild("Horde")
        if hordeFolder then
            table.insert(filter, hordeFolder)
        end

        local raycastParams = RaycastParams.new()
        raycastParams.FilterType = Enum.RaycastFilterType.Exclude
        raycastParams.FilterDescendantsInstances = filter
        raycastParams.IgnoreWater = true
        raycastParams.RespectCanCollide = true

        local rayOrigin = Vector3.new(destination.X, current.Y + 80, destination.Z)
        local ground = Workspace:Raycast(rayOrigin, Vector3.new(0, -300, 0), raycastParams)
        if not ground then
            return nil
        end

        local floorY = ground.Position.Y + humanoid.HipHeight + (root.Size.Y * 0.5)
        if math.abs(floorY - current.Y) > 22 then
            return nil
        end

        destination = Vector3.new(destination.X, floorY, destination.Z)
        local safePadding = Vector3.new(root.Size.X * 0.5 + 0.65, root.Size.Y * 0.25, root.Size.Z * 0.5 + 0.65)
        if not isPositionInSelectedArea(destination, safePadding) then
            return nil
        end

        return CFrame.lookAt(destination, Vector3.new(chickenPosition.X, destination.Y, chickenPosition.Z))
    end

    local function startChickenTween(root, humanoid, target, chickenPosition)
        if not root or not humanoid or not target or not chickenPosition then
            return false
        end

        cancelChickenTween()

        local goalOk, goalCFrame = pcall(getChickenApproachCFrame, root, humanoid, chickenPosition)
        if not goalOk or not goalCFrame then
            if not goalOk then
                warn("[Fight Chickens] Could not calculate chicken approach position:", goalCFrame)
            end
            State.nextChickenCheck = os.clock() + 1
            return false
        end

        local distance = (goalCFrame.Position - root.Position).Magnitude
        if distance < 1 then
            State.lastChickenTarget = target
            return true
        end

        local duration = math.clamp(distance / 34, 0.3, 4.5)
        local tweenInfo = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        local ok, tween = pcall(function()
            return TweenService:Create(root, tweenInfo, {CFrame = goalCFrame})
        end)

        if not ok or not tween then
            warn("[Fight Chickens] Could not create chicken movement tween:", tween)
            State.nextChickenCheck = os.clock() + 1
            return false
        end

        State.chickenTweenToken = State.chickenTweenToken + 1
        local token = State.chickenTweenToken
        State.chickenTween = tween
        State.chickenTweenTarget = target
        State.chickenTweenRoot = root
        State.chickenTweenTargetPosition = chickenPosition

        tween.Completed:Connect(function(playbackState)
            if token ~= State.chickenTweenToken or State.chickenTween ~= tween then
                return
            end

            State.chickenTween = nil
            State.chickenTweenTarget = nil
            State.chickenTweenRoot = nil
            State.chickenTweenTargetPosition = nil

            if playbackState == Enum.PlaybackState.Completed then
                local folder = Workspace:FindFirstChild("Horde")
                local alive = folder and isChickenAlive(target, folder)
                State.lastChickenTarget = alive and target or nil
            end
        end)

        local playOk, playError = pcall(function()
            tween:Play()
        end)
        if not playOk then
            cancelChickenTween()
            warn("[Fight Chickens] Chicken movement tween failed:", playError)
            State.nextChickenCheck = os.clock() + 1
            return false
        end

        return true
    end

    local function keepPlayerInsideSelectedArea(now)
        if not State.autoFarm or not State.areaReady or State.traveling or now < State.nextAreaCheck then
            return
        end

        State.nextAreaCheck = now + AREA_BOUNDARY_CHECK_INTERVAL

        local _, root = getCharacterRoot()
        if not root or isRootSafelyInsideSelectedArea(root) then
            return
        end

        notify("Returning to farming area", "You left the selected area. Moving you back inside.", 3)
        if not travelToSelectedArea("boundary") then
            State.nextAreaCheck = now + 2
        end
    end

    local function forcePeriodicAreaReturn(now)
        if not State.autoFarm or not State.areaReady or State.traveling or now < State.nextAreaReturn then
            return
        end

        State.nextAreaReturn = now + AREA_RETURN_INTERVAL
        if not travelToSelectedArea("periodic") then
            State.nextAreaReturn = now + 2
        end
    end

    local function updateChickenTween(now)
        if not State.autoFarm or not State.tweenToChickens then
            if State.chickenTween then
                cancelChickenTween()
            end
            return
        end

        if State.traveling or not State.areaReady then
            return
        end

        if now < State.nextChickenCheck then
            return
        end
        State.nextChickenCheck = now + 0.35

        local _, root, humanoid = getCharacterRoot()
        if not root then
            cancelChickenTween()
            State.lastChickenTarget = nil
            return
        end

        local target, targetPosition = getNearestChicken(root.Position)
        if not target or not targetPosition then
            cancelChickenTween()
            State.lastChickenTarget = nil
            return
        end

        if State.chickenTween then
            local sameTarget = State.chickenTweenTarget == target and State.chickenTweenRoot == root
            local targetMoved = State.chickenTweenTargetPosition and (State.chickenTweenTargetPosition - targetPosition).Magnitude > 6
            if sameTarget and not targetMoved then
                return
            end
            cancelChickenTween()
        end

        local distance = horizontalDistance(root.Position, targetPosition)
        if distance <= 8.5 then
            State.lastChickenTarget = target
            return
        end

        State.lastChickenTarget = target
        startChickenTween(root, humanoid, target, targetPosition)
    end

    local function isInsideNativeBossChallenge()
        if not BossUtil or type(BossUtil.InChallengeCircle) ~= "function" then
            return false
        end
        local data = getPlayerData()
        if not data then
            return false
        end
        local ok, inside = pcall(BossUtil.InChallengeCircle, LocalPlayer, data)
        return ok and inside == true
    end

    local function setAutoFarm(enabled)
        local desired = enabled == true
        if State.autoFarm == desired then
            if not desired then
                cancelChickenTween()
            end
            return true
        end

        if desired then

            local alreadyInBossChallenge = State.autoBreakWalls and isInsideNativeBossChallenge()
            if not alreadyInBossChallenge and not travelToSelectedArea("farm") then
                return false
            end

            State.autoFarm = true
            State.farmStartedAt = os.clock()
            State.nextChickenCheck = State.farmStartedAt + 2
            State.nextAreaReturn = State.farmStartedAt + AREA_RETURN_INTERVAL
            setAutoSwing(true)

            local _, _, areaLabel = resolveSelectedArea()
            if alreadyInBossChallenge then
                notify("Auto Farm enabled", "Already inside the native boss challenge circle; staying here for Auto Start.", 4)
            else
                notify("Auto Farm enabled", "Target: " .. tostring(areaLabel or State.selectedArea) .. ".", 4)
            end
        else
            State.autoFarm = false
            State.farmStartedAt = 0
            State.breakingWall = false
            State.wallTarget = nil
            State.wallStartedAt = 0
            State.nextWallProgressCheck = 0
            clearBossProgression()
            State.lastChickenTarget = nil
            cancelChickenTween()
            setAutoSwing(false)
            notify("Auto Farm disabled", "Farming and chicken targeting stopped.")
        end

        return true
    end
    local enemySignalOk, enemySignalConnection = runGameTask(connectEnemyKilledSignal)
    if enemySignalOk then
        Env.FightChickensEnemyKilledConnection = enemySignalConnection
    else
        warn("[Farming] Enemy death listener could not be initialized:", enemySignalConnection)
    end

    uiCreate(FarmingTab, "CreateSection", {
        name = "Main",
    })
    uiCreate(FarmingTab, "CreateDropdown", {
        name = "Farming Area",
        description = "Choose the unlocked farm area that Auto Farm should target.",
        options = AreaOptions,
        value = State.selectedArea,
        callback = function(value)
            if not AreaTargets[value] and value ~= "Highest Unlocked Area" then
                return
            end

            State.selectedArea = value
            local wasFarming = State.autoFarm
            local ok, moved = runGameTask(function()
                local success = travelToSelectedArea("selection")
                if not success and State.autoFarm then
                    setAutoFarm(false)
                end
                return success
            end)
            if not ok then
                warn("[Farming] Area selection failed:", moved)
            elseif wasFarming and not moved and AutoFarmToggle then
                AutoFarmToggle:Set(false)
            end
        end
    })
    uiCreate(FarmingTab, "CreateButton", {
        name = "Check Area Progression",
        description = "Shows detected world progress and the highest farmable area the script can identify.",
        callback = function()
            local ok, message = runGameTask(function()
                local data = getPlayerData()
                local unlocked = readPlayerDataNumber(data, "UnlockedZone")
                local highest = readPlayerDataNumber(data, "HighestZone")
                local muddyOpen = 0
                if data and AreaUtil and type(AreaUtil.Open) == "function" then
                    local readOk, value = pcall(AreaUtil.Open, data, 2)
                    if readOk then muddyOpen = tonumber(value) or 0 end
                end
                local zoneId = getUnlockedZone()
                local areaId = getHighestUnlockedFarmArea(zoneId)
                return string.format(
                    "UnlockedZone: %s | HighestZone: %s | Muddy Open: %s | Auto Target: %s",
                    tostring(unlocked or "unavailable"),
                    tostring(highest or "unavailable"),
                    tostring(muddyOpen),
                    getAreaLabel(zoneId, areaId)
                )
            end)
            if ok then
                notify("Area Progression", message, 8)
            else
                warn("[Farming] Area progression check failed:", message)
            end
        end
    })
    uiCreate(FarmingTab, "CreateButton", {
        name = "Teleport to Selected Area",
        description = "Travel to the selected farming area if it is unlocked.",
        callback = function()
            local ok, err = runGameTask(function()
                return travelToSelectedArea("manual")
            end)
            if not ok then warn("[Farming] Teleport request failed:", err) end
        end
    })
    uiCreate(FarmingTab, "CreateToggle", {
        name = "Move Between Chickens",
        description = "Automatically move toward active chickens while Auto Farm is running.",
        value = true,
        callback = function(value)
            State.tweenToChickens = value == true
            State.lastChickenTarget = nil
            runGameTask(cancelChickenTween)
            notify("Movement", State.tweenToChickens and "Automatic movement enabled." or "Automatic movement disabled.")
        end
    })
    uiCreate(FarmingTab, "CreateSection", {
        name = "Wall Progression",
    })
    local AutoBreakWallsToggle
    AutoBreakWallsToggle = uiCreate(FarmingTab, "CreateToggle", {
        name = "Auto Break Walls",
        description = "Breaks eligible gates, automatically starts an available zone boss when this client is the lobby leader, then tweens toward the boss after the fight begins. Requires Auto Farm.",
        value = false,
        callback = function(value)
            local desired = value == true
            if desired and (not GateReach or not QuestUtil or not PlayerStats or not GateHint or not AreaUtil or not BossUtil) then
                State.autoBreakWalls = false
                notify("Auto Break Walls unavailable", "The game's gate or damage modules could not be loaded.", 5)
                if AutoBreakWallsToggle then
                    pcall(function() AutoBreakWallsToggle:Set(false) end)
                end
                return
            end

            State.autoBreakWalls = desired
            State.nextWallCheck = 0

            if not desired and (State.breakingWall or State.breakingBoss) then
                State.breakingWall = false
                State.wallTarget = nil
                State.wallStartedAt = 0
                State.nextWallProgressCheck = 0
                clearBossProgression()
                if State.autoFarm then
                    travelToSelectedArea("wall-disabled")
                end
            elseif desired and State.autoFarm then
                local alreadyInBossChallenge = isInsideNativeBossChallenge()
                local ok, moved = true, true
                if not alreadyInBossChallenge then
                    ok, moved = runGameTask(function()
                        return travelToSelectedArea("wall-enabled")
                    end)
                else
                    notify("Auto Break Walls armed", "Already inside the native boss challenge circle; staying here for Auto Start.", 4)
                end
                if not ok or moved == false then
                    State.autoBreakWalls = false
                    if AutoBreakWallsToggle then
                        pcall(function() AutoBreakWallsToggle:Set(false) end)
                    end
                    notify("Auto Break Walls", "Could not move to the highest unlocked area.", 5)
                end
            elseif desired then
                notify("Auto Break Walls armed", "Turn on Auto Farm to begin checking the next gate.", 4)
            end
        end
    })
    uiCreate(FarmingTab, "CreateSection", {
        name = "Farming",
    })
    uiCreate(FarmingTab, "CreateToggle", {
        name = "Auto Swing",
        description = "Repeats the normal manual slash input without requiring the Auto Attack upgrade.",
        value = false,
        callback = function(value)
            local ok, err = runGameTask(function() return setAutoSwing(value) end)
            if not ok then warn("[Farming] Auto Swing could not be updated:", err) end
        end
    })
    uiCreate(FarmingTab, "CreateToggle", {
        name = "Auto Roll",
        description = "Enables the game's native automatic weapon rolling option.",
        value = false,
        callback = function(value)
            local ok, err = runGameTask(function() return setAutoRoll(value) end)
            if not ok then warn("[Farming] Auto Roll could not be updated:", err) end
        end
    })
    uiCreate(FarmingTab, "CreateSlider", {
        name = "Stop After (Minutes, 0 = Never)",
        description = "Automatically stop farming after this many minutes. Set to zero for no time limit.",
        increment = 1,
        range = {0, 240},
        value = 0,
        suffix = " min",
        callback = function(value)
            State.farmLimitMinutes = math.max(0, tonumber(value) or 0)
        end
    })
    AutoFarmToggle = uiCreate(FarmingTab, "CreateToggle", {
        name = "Auto Farm",
        description = "Farm active chickens in the selected unlocked area and retarget when a chicken is defeated.",
        value = false,
        callback = function(value)
            local ok, result = runGameTask(function()
                return setAutoFarm(value)
            end)
            if not ok or result == false then
                local message = ok and "The selected area could not be reached." or tostring(result)
                warn("[Farming] Auto Farm could not start:", message)
                State.autoFarm = false
                State.farmStartedAt = 0
                State.breakingWall = false
                State.wallTarget = nil
                State.wallStartedAt = 0
                State.nextWallProgressCheck = 0
                clearBossProgression()
                State.travelToken = State.travelToken + 1
                State.traveling = false
                State.areaReady = false
                State.activeAreaParts = nil
                State.lastChickenTarget = nil
                runGameTask(function()
                    pcall(cancelChickenTween)
                    pcall(setAutoSwing, false)
                end)
                if AutoFarmToggle then
                    AutoFarmToggle:Set(false)
                end
                notify("Auto Farm", message, 6)
            end
        end
    })
    uiCreate(FarmingTab, "CreateButton", {
        name = "Stop All Automation",
        description = "Stops farming, movement, auto swing, and auto roll immediately.",
        callback = function()
            local ok, err = runGameTask(function()
                setAutoFarm(false)
                State.returnToSelectedArea = false
                State.breakingWall = false
                State.wallTarget = nil
                State.wallStartedAt = 0
                State.nextWallProgressCheck = 0
                clearBossProgression()
                State.travelToken = State.travelToken + 1
                State.traveling = false
                State.areaReady = false
                State.activeAreaParts = nil
                State.lastChickenTarget = nil
                cancelChickenTween()
                setAutoRoll(false)
                setAutoSwing(false)
            end)
            if not ok then warn("[Farming] Stop All Automation failed:", err) end
            if AutoFarmToggle then
                AutoFarmToggle:Set(false)
            end
        end
    })

    Env.FightChickensFarmConnection = RunService.Heartbeat:Connect(function()
        local now = os.clock()

        local worldBossAttack = Env.FightChickensWorldBossAttack == true
            and LocalPlayer:GetAttribute("BossFight") ~= nil
        if (State.autoSwing or worldBossAttack) and SlashSignal and now >= State.nextSwing then
            State.nextSwing = now + 0.05
            local _, root = getCharacterRoot()
            if root then
                local ok, err = pcall(function()
                    SlashSignal:Fire(false, true)
                end)
                if not ok then
                    State.autoSwing = false
                    if worldBossAttack then
                        Env.FightChickensWorldBossAttack = false
                    end
                    warn("[Fight Chickens] Manual Auto Swing stopped:", err)
                    notify("Auto Swing stopped", tostring(err))
                end
            end
        end

        if State.autoFarm and State.autoBreakWalls and not State.traveling then
            local wallOk, wallError = pcall(updateWallProgression, now)
            if not wallOk then
                warn("[Fight Chickens] Wall progression update failed:", wallError)
                State.nextWallCheck = now + 3
            end
        end

        if State.autoFarm and State.areaReady and not State.traveling and not State.breakingWall and not State.breakingBoss then
            local boundaryOk, boundaryError = pcall(keepPlayerInsideSelectedArea, now)
            if not boundaryOk then
                warn("[Fight Chickens] Area boundary check failed:", boundaryError)
                State.nextAreaCheck = now + 1.5
            end
        end

        if State.autoFarm and State.areaReady and not State.traveling and not State.breakingWall and not State.breakingBoss
            and now >= State.nextAreaReturn then
            local refreshOk, refreshError = pcall(forcePeriodicAreaReturn, now)
            if not refreshOk then
                warn("[Fight Chickens] Periodic area return failed:", refreshError)
                State.nextAreaReturn = now + 2
            end
        end

        if State.autoFarm and State.tweenToChickens and State.areaReady
            and not State.traveling and not State.breakingWall and not State.breakingBoss and now >= State.nextChickenCheck then
            local movementOk, movementError = pcall(updateChickenTween, now)
            if not movementOk then
                cancelChickenTween()
                State.nextChickenCheck = now + 1
                warn("[Fight Chickens] Chicken movement update failed:", movementError)
            end
        end

        if State.autoFarm and State.farmLimitMinutes > 0 and State.farmStartedAt > 0
            and now >= State.nextSessionCheck then
            State.nextSessionCheck = now + 1
            if now - State.farmStartedAt >= State.farmLimitMinutes * 60 then
                setAutoFarm(false)
                notify("Farm Session", "Session time limit reached.")
            end
        end
    end)

    Env.FightChickensCharacterConnection = LocalPlayer.CharacterAdded:Connect(function()
        State.travelToken = State.travelToken + 1
        cancelChickenTween()
        State.lastChickenTarget = nil
        State.areaReady = false
        State.activeAreaParts = nil
        State.traveling = false
        State.breakingWall = false
        State.wallTarget = nil
        State.wallStartedAt = 0
        State.nextWallProgressCheck = 0
        clearBossProgression()
        State.nextWallCheck = os.clock() + 2
        State.nextChickenCheck = os.clock() + 2

        if State.returnToSelectedArea then
            task.delay(1.25, function()
                if State.returnToSelectedArea then
                    travelToSelectedArea("respawn")
                end
            end)
        end
    end)

    Env.FightChickensFarmCleanup = function()
        alive = false
        State.autoFarm = false
        State.autoSwing = false
        State.autoBreakWalls = false
        State.breakingWall = false
        State.wallTarget = nil
        State.wallStartedAt = 0
        State.nextWallProgressCheck = 0
        clearBossProgression()
        State.returnToSelectedArea = false
        State.areaReady = false
        State.activeAreaParts = nil
        State.traveling = false
        State.travelToken = State.travelToken + 1
        State.farmStartedAt = 0
        cancelChickenTween()

        if Env.FightChickensFarmConnection then
            pcall(function()
                Env.FightChickensFarmConnection:Disconnect()
            end)
            Env.FightChickensFarmConnection = nil
        end

        if Env.FightChickensCharacterConnection then
            pcall(function()
                Env.FightChickensCharacterConnection:Disconnect()
            end)
            Env.FightChickensCharacterConnection = nil
        end

        if Env.FightChickensEnemyKilledConnection then
            pcall(function()
                Env.FightChickensEnemyKilledConnection:Disconnect()
            end)
            Env.FightChickensEnemyKilledConnection = nil
        end

        if RollNetworker and type(RollNetworker.fetch) == "function" then
            pcall(function()
                RollNetworker:fetch("SetAuto", false)
            end)
        end
        if Env.FightChickensFarmCleanup then
            Env.FightChickensFarmCleanup = nil
        end
    end

end

local function setupAutoWorldBoss()
    local tab = MainTabs.Bosses
    if not tab then
        return
    end

    local Players = game:GetService("Players")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local LocalPlayer = Players.LocalPlayer
    local State = {
        Alive = true,
        Enabled = false,
        Token = 0,
        NextJoinAt = 0,
        SettingsNetworker = nil,
        TeleportWasDisabled = false,
        TeleportToggleRequested = false
    }

    local function safeRequire(module)
        if not module or not module:IsA("ModuleScript") then
            return nil
        end
        local ok, result = runGameTask(function()
            return require(module)
        end)
        return ok and result or nil
    end

    local Modules = ReplicatedStorage:FindFirstChild("Modules")
    local Packages = ReplicatedStorage:FindFirstChild("Packages")
    local PlayerFolder = Modules and Modules:FindFirstChild("Player")
    local PlayerDataModule = safeRequire(PlayerFolder and PlayerFolder:FindFirstChild("PlayerData"))
    local PlayerData = PlayerDataModule and PlayerDataModule.client
    local Networker = safeRequire(Packages and Packages:FindFirstChild("Networker"))

    if Networker and Networker.client and type(Networker.client.new) == "function" then
        local ok, result = runGameTask(function()
            return Networker.client.new("Settings", {})
        end)
        if ok then
            State.SettingsNetworker = result
        end
    end

    local function readValue(container, key, fallback)
        if not container then
            return fallback
        end
        local ok, value = pcall(function()
            return container[key]
        end)
        if not ok or value == nil then
            return fallback
        end
        if type(value) == "function" then
            local readOk, result = pcall(value)
            if readOk and result ~= nil then
                return result
            end
            return fallback
        end
        if typeof(value) == "Instance" and value:IsA("ValueBase") then
            return value.Value
        end
        return value
    end

    local function getWorldBossTeleportSetting()
        local settings = readValue(PlayerData, "Settings", nil)
        return readValue(settings, "WorldBossTeleport", nil)
    end

    local function enableWorldBossTeleport()
        local current = getWorldBossTeleportSetting()
        if current == false and not State.TeleportToggleRequested then
            if not State.SettingsNetworker or type(State.SettingsNetworker.fire) ~= "function" then
                return false
            end
            local ok = pcall(function()
                State.SettingsNetworker:fire("Toggle", "WorldBossTeleport")
            end)
            if ok then
                State.TeleportWasDisabled = true
                State.TeleportToggleRequested = true
            end
            return ok
        end
        return true
    end

    local function getWorldBossButton()
        local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
        local worldBossGui = playerGui and playerGui:FindFirstChild("WorldBossGui")
        return worldBossGui and worldBossGui:FindFirstChild("Yes", true) or nil
    end

    local function isGuiVisible(guiObject)
        if not guiObject or not guiObject:IsA("GuiObject") then
            return false
        end
        if not guiObject.Visible then
            return false
        end
        local parent = guiObject.Parent
        while parent do
            if parent:IsA("GuiObject") and not parent.Visible then
                return false
            end
            if parent:IsA("ScreenGui") and not parent.Enabled then
                return false
            end
            parent = parent.Parent
        end
        return true
    end

    local function attemptJoin()
        if not State.Alive or not State.Enabled or os.clock() < State.NextJoinAt then
            return
        end
        if LocalPlayer:GetAttribute("BossFight") ~= nil then
            return
        end

        local yesButton = getWorldBossButton()
        if not yesButton or not yesButton:IsA("GuiButton") or not isGuiVisible(yesButton) then
            return
        end

        local label = yesButton:FindFirstChild("Label", true)
        local textOk, textValue = pcall(function()
            if label then
                return label.Text
            end
            return yesButton.Text
        end)
        local buttonText = textOk and tostring(textValue or ""):upper() or ""
        if buttonText ~= "YES" or not yesButton.Active or not yesButton.AutoButtonColor then
            return
        end

        State.NextJoinAt = os.clock() + 3.5
        local ok, err = pcall(function()
            yesButton:Activate()
        end)
        if not ok then
            warn("[Auto World Boss] Native join button failed:", err)
            State.NextJoinAt = os.clock() + 5
        end
    end

    local function stop()
        State.Enabled = false
        State.Token = State.Token + 1
        Env.FightChickensWorldBossAttack = false

        if State.TeleportWasDisabled and getWorldBossTeleportSetting() == true
            and State.SettingsNetworker and type(State.SettingsNetworker.fire) == "function" then
            pcall(function()
                State.SettingsNetworker:fire("Toggle", "WorldBossTeleport")
            end)
        end
        State.TeleportWasDisabled = false
        State.TeleportToggleRequested = false
    end

    local function start()
        if State.Enabled then
            return
        end
        State.Enabled = true
        State.Token = State.Token + 1
        local token = State.Token
        Env.FightChickensWorldBossAttack = true
        enableWorldBossTeleport()

        task.spawn(function()
            while State.Alive and State.Enabled and State.Token == token do
                enableWorldBossTeleport()
                attemptJoin()
                task.wait(0.4)
            end
        end)
    end

    uiCreate(tab, "CreateSection", {
        name = "World Boss"
    })
    uiCreate(tab, "CreateToggle", {
        name = "Auto World Boss",
        description = "Automatically joins the live World Boss event, enables native auto-teleport, and attacks during the fight.",
        value = false,
        callback = function(value)
            if value == true then
                start()
            else
                stop()
            end
        end
    })

    local function cleanupAutoWorldBoss()
        State.Alive = false
        stop()
        if Env.FightChickensWorldBossCleanup == cleanupAutoWorldBoss then
            Env.FightChickensWorldBossCleanup = nil
        end
    end

    Env.FightChickensWorldBossCleanup = cleanupAutoWorldBoss
end

local function setupRewards()
    local tab = MainTabs.Rewards
    local teleportTab = MainTabs.Teleport
    if not tab or not teleportTab then
        return
    end

    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local Players = game:GetService("Players")
    local LocalPlayer = Players.LocalPlayer

    local State = {
        Alive = true,
        AutoDailyWheel = false,
        AutoTraitWheel = false,
        AutoStyleWheel = false,
        AutoPlaytime = false,
        AutoIndex = false,
        SpinBusy = false,
        PlaytimeBusy = false,
        IndexBusy = false,
        NextSpinAt = 0,
        NextIndexAt = 0,
        IndexPending = {},
        PlaytimeRetryAt = {},
        PlaytimeClaimedLocal = {},
        PlaytimeStartedAt = nil,
        SelectedArea = nil,
        Generations = {}
    }

    local Data
    local Stats
    local Networker
    local ApeiroNum
    local ZoneConfig
    local WheelConfig
    local PremiumConfig
    local PremiumUtil
    local PlaytimeConfig
    local PlaytimeUtil
    local IndexUtil
    local VariantConfig
    local UpgradeTreeUtil
    local AreaUtil
    local IndexVariants = {}
    local WheelNetworker
    local PlaytimeRemoteFunction
    local IndexNetworker
    local IndexRemoteEvent
    local TeleportNetworker
    local AreaOptions = {}
    local AreaIds = {}

    local function notify(title, content)
        logRuntimeNotice("Rewards", title, content)
    end

    local function findChild(parent, name)
        return parent and parent:FindFirstChild(name)
    end

    local function safeRequire(module)
        if not module or not module:IsA("ModuleScript") then
            return nil
        end
        local ok, result = runGameTask(function() return require(module) end)
        if ok then
            return result
        end
        warn("[Rewards] Require failed:", module:GetFullName(), result)
        return nil
    end

    local function makeNetworker(name, clientObject)
        if not Networker or not Networker.client or type(Networker.client.new) ~= "function" then
            return nil
        end
        local ok, result = runGameTask(function()
            return Networker.client.new(name, clientObject or {})
        end)
        if ok then
            return result
        end
        warn("[Rewards] Networker creation failed:", name, result)
        return nil
    end

    local function readValue(container, key)
        if not container then
            return nil
        end
        local ok, value = pcall(function()
            return container[key]
        end)
        if not ok or value == nil then
            return nil
        end
        if typeof(value) == "Instance" and value:IsA("ValueBase") then
            return value.Value
        end
        local success, result = pcall(function()
            return value()
        end)
        if success then
            return result
        end
        return value
    end

    local function toNumber(value)
        local direct = tonumber(value)
        if direct then
            return direct
        end
        if ApeiroNum and type(ApeiroNum.TryNew) == "function" then
            local ok, parsed = pcall(ApeiroNum.TryNew, value)
            if ok and parsed and type(parsed.ToNumber) == "function" then
                local success, result = pcall(function()
                    return parsed:ToNumber()
                end)
                if success then
                    return tonumber(result) or 0
                end
            end
        end
        return 0
    end

    local function wheelIsUnlocked(wheelData)
        local bossTickets = readValue(wheelData, "BossTickets")
        local unlockZone = 1
        if WheelConfig and WheelConfig.Tickets then
            unlockZone = tonumber(WheelConfig.Tickets.UnlockZone) or unlockZone
        end
        return readValue(bossTickets, tostring(unlockZone)) == true
    end

    local function goldenTickets()
        return toNumber(readValue(Data, "GoldenTickets"))
    end

    local function runWheel(kind)
        if not State.Alive or State.SpinBusy or os.clock() < State.NextSpinAt
            or not WheelNetworker or type(WheelNetworker.fetch) ~= "function" then
            return false
        end

        local wheelData = readValue(Data, "SpinWheel")
        if not wheelIsUnlocked(wheelData) then
            return false
        end

        if kind == "Normal" then
            local freeSpins = math.floor(toNumber(readValue(wheelData, "Free")))
            local ticketCost = tonumber(WheelConfig and WheelConfig.Cost) or 10
            if freeSpins < 1 and goldenTickets() < ticketCost then
                return false
            end
        elseif kind == "Trait" then
            local cost = tonumber(PremiumConfig and PremiumConfig.Trait and PremiumConfig.Trait.Cost) or 60
            local traitChance = readValue(Stats, "TraitChance")
            local traits = readValue(Data, "Traits")
            local open = false
            if PremiumUtil and type(PremiumUtil.TraitsOpen) == "function" then
                local ok, result = pcall(PremiumUtil.TraitsOpen, traitChance, traits)
                open = ok and result == true
            end
            if not open or goldenTickets() < cost then
                return false
            end
        elseif kind == "Style" then
            local cost = tonumber(PremiumConfig and PremiumConfig.Style and PremiumConfig.Style.Cost) or 50
            local openStyles = 0
            if PremiumUtil and type(PremiumUtil.OpenStyles) == "function" then
                local soulOk, soul = pcall(PremiumUtil.OpenStyles, Data, "Soul")
                local legendOk, legend = pcall(PremiumUtil.OpenStyles, Data, "Legend")
                if soulOk and type(soul) == "table" then
                    openStyles = openStyles + #soul
                end
                if legendOk and type(legend) == "table" then
                    openStyles = openStyles + #legend
                end
            end
            if openStyles <= 0 or goldenTickets() < cost then
                return false
            end
        else
            return false
        end

        local freeSpinsBefore = kind == "Normal" and math.floor(toNumber(readValue(wheelData, "Free"))) or nil
        local ticketsBefore = goldenTickets()
        State.SpinBusy = true
        local ok, result = pcall(function()
            if kind == "Normal" then
                return WheelNetworker:fetch("Spin")
            end
            return WheelNetworker:fetch("Spin", kind)
        end)
        State.SpinBusy = false

        if not ok then
            State.NextSpinAt = os.clock() + 3
            warn("[Rewards] " .. kind .. " wheel request failed:", result)
            return false
        end

        local updatedWheelData = readValue(Data, "SpinWheel")
        local freeSpinsAfter = kind == "Normal" and math.floor(toNumber(readValue(updatedWheelData, "Free"))) or nil
        local ticketsAfter = goldenTickets()
        local freeSpinConsumed = kind == "Normal" and freeSpinsBefore and freeSpinsAfter
            and freeSpinsAfter < freeSpinsBefore
        local ticketConsumed = ticketsAfter < ticketsBefore
        local spinAccepted = type(result) == "table" or result == true or freeSpinConsumed or ticketConsumed

        if spinAccepted then
            local spinSeconds = tonumber(WheelConfig and WheelConfig.SpinSeconds) or 5.5
            if kind ~= "Normal" then
                spinSeconds = tonumber(PremiumConfig and PremiumConfig.SpinSeconds) or spinSeconds
            end
            State.NextSpinAt = os.clock() + spinSeconds + 0.75
            return true
        end

        State.NextSpinAt = os.clock() + 3
        if type(result) == "string" and result ~= "" then
            warn("[Rewards] " .. kind .. " wheel was rejected:", result)
        end
        return false
    end

    local function getPlaytimeData()
        local daily = readValue(Data, "DailyRewards")
        local rawClaimed = readValue(daily, "Claimed")
        local claimed = {}

        if type(rawClaimed) == "table" then
            for key, value in pairs(rawClaimed) do
                local index = tonumber(key)
                if index and value == true then
                    claimed[math.floor(index)] = true
                end
            end
        end

        for index in pairs(State.PlaytimeClaimedLocal) do
            claimed[index] = true
        end

        local dailyStartedAt = tonumber(readValue(daily, "StartedAt"))
        local startTime = LocalPlayer:GetAttribute("PlaytimeStart")
        local elapsed = 0
        if type(startTime) == "number" and PlaytimeUtil and type(PlaytimeUtil.Played) == "function" then
            local ok, result = pcall(PlaytimeUtil.Played, startTime)
            if ok then
                elapsed = math.max(0, tonumber(result) or 0)
            end
        end

        return claimed, elapsed, dailyStartedAt
    end

    local function claimPlaytimeRewards()
        if not State.Alive or not State.AutoPlaytime or State.PlaytimeBusy
            or not PlaytimeRemoteFunction or not PlaytimeRemoteFunction:IsA("RemoteFunction")
            or type(PlaytimeConfig) ~= "table" or type(PlaytimeConfig.Rewards) ~= "table"
            or not PlaytimeUtil or type(PlaytimeUtil.Page) ~= "function"
            or type(PlaytimeUtil.PageOpen) ~= "function" then
            return
        end

        State.PlaytimeBusy = true
        local ok, err = xpcall(function()
            local claimed, elapsed, dailyStartedAt = getPlaytimeData()
            if dailyStartedAt ~= nil and State.PlaytimeStartedAt ~= dailyStartedAt then
                table.clear(State.PlaytimeRetryAt)
                table.clear(State.PlaytimeClaimedLocal)
                State.PlaytimeStartedAt = dailyStartedAt
            end

            local newlyClaimed = 0
            for index, reward in ipairs(PlaytimeConfig.Rewards) do
                if not State.Alive or not State.AutoPlaytime then
                    break
                end

                if type(reward) ~= "table" or claimed[index] == true
                    or os.clock() < (State.PlaytimeRetryAt[index] or 0) then
                    continue
                end

                local minutes = tonumber(reward.Minutes)
                if not minutes or elapsed < minutes * 60 then
                    continue
                end

                local pageOk, page = pcall(PlaytimeUtil.Page, index)
                if not pageOk or page == nil then
                    State.PlaytimeRetryAt[index] = os.clock() + 5
                    continue
                end

                local openOk, pageOpen = pcall(PlaytimeUtil.PageOpen, page, claimed)
                if not openOk or pageOpen ~= true then
                    continue
                end

                local claimOk, result = pcall(function()
                    return PlaytimeRemoteFunction:InvokeServer("Claim", index)
                end)

                if claimOk and result then
                    claimed[index] = true
                    State.PlaytimeClaimedLocal[index] = true
                    State.PlaytimeRetryAt[index] = os.clock() + 30
                    newlyClaimed = newlyClaimed + 1
                    task.wait(0.25)
                else
                    State.PlaytimeRetryAt[index] = os.clock() + 5
                    if not claimOk then
                        warn("[Rewards] Playtime claim failed:", index, result)
                    end
                end
            end

            if newlyClaimed > 0 then
                notify("Playtime Rewards", "Claimed: " .. tostring(newlyClaimed), 3)
            end
        end, debug.traceback)
        State.PlaytimeBusy = false
        if not ok then
            warn("[Rewards] Playtime loop error:", err)
        end
    end

    local function buildIndexVariants()
        table.clear(IndexVariants)
        if type(VariantConfig) ~= "table" then
            return
        end

        local ordered = {}
        for name, config in pairs(VariantConfig) do
            if type(name) == "string" and type(config) == "table" then
                ordered[#ordered + 1] = {
                    Name = name,
                    Order = tonumber(config.Order) or math.huge
                }
            end
        end

        table.sort(ordered, function(a, b)
            if a.Order == b.Order then
                return a.Name < b.Name
            end
            return a.Order < b.Order
        end)

        for _, entry in ipairs(ordered) do
            IndexVariants[#IndexVariants + 1] = entry.Name
        end
    end

    local function hasIndexUnlock(upgrades, unlockName)
        if not UpgradeTreeUtil or type(UpgradeTreeUtil.HasUnlock) ~= "function" then
            return false
        end
        local ok, unlocked = pcall(UpgradeTreeUtil.HasUnlock, upgrades, unlockName)
        return ok and unlocked == true
    end

    local function isIndexVariantUnlocked(config, variant, upgrades)
        local unlockName = config.Unlock
        if not unlockName and config.Group then
            unlockName = variant
        end
        if not unlockName then
            return true
        end
        return hasIndexUnlock(upgrades, unlockName)
    end

    local function claimIndexRewards()
        if not State.Alive or not State.AutoIndex or State.IndexBusy
            or not (IndexRemoteEvent or (IndexNetworker and type(IndexNetworker.fire) == "function"))
            or not IndexUtil or type(IndexUtil.Claimable) ~= "function" or #IndexVariants == 0 then
            return
        end

        if os.clock() < State.NextIndexAt then
            return
        end

        local statistics = readValue(Data, "Statistics")
        local rolls = readValue(statistics, "WeaponRolls")
        local weapons = readValue(Data, "Weapons")
        local milestones = readValue(Data, "IndexMilestones")
        local upgrades = readValue(Data, "Upgrades")
        if type(rolls) ~= "table" or type(weapons) ~= "table"
            or type(milestones) ~= "table" then
            return
        end
        if type(upgrades) ~= "table" then
            upgrades = {}
        end

        State.IndexBusy = true
        local sentCount = 0
        local ok, err = xpcall(function()
            for _, variant in ipairs(IndexVariants) do
                if not State.Alive or not State.AutoIndex then
                    break
                end

                local config = VariantConfig[variant]
                if type(config) ~= "table" or config.ComingSoon == true
                    or (variant ~= "Base" and not isIndexVariantUnlocked(config, variant, upgrades)) then
                    continue
                end

                local claimed = toNumber(readValue(milestones, variant))
                local pending = State.IndexPending[variant]
                if pending and claimed > pending.Claimed then
                    State.IndexPending[variant] = nil
                    pending = nil
                end

                local checkOk, claimable = pcall(IndexUtil.Claimable, variant, rolls, weapons, claimed)
                if not checkOk then
                    warn("[Rewards] " .. variant .. " index eligibility check failed:", claimable)
                    continue
                end

                if (tonumber(claimable) or 0) <= 0 then
                    if pending and os.clock() - pending.At >= 20 then
                        State.IndexPending[variant] = nil
                    end
                    continue
                end

                if pending and os.clock() - pending.At < 15 then
                    continue
                end

                local sendOk, sendError = false, "Weapon Index claim remote is unavailable"
                if IndexRemoteEvent then
                    sendOk, sendError = pcall(function()
                        IndexRemoteEvent:FireServer("Claim", variant)
                    end)
                end
                if not sendOk and IndexNetworker and type(IndexNetworker.fire) == "function" then
                    sendOk, sendError = pcall(function()
                        IndexNetworker:fire("Claim", variant)
                    end)
                end
                if sendOk then
                    State.IndexPending[variant] = {
                        Claimed = claimed,
                        At = os.clock()
                    }
                    sentCount = sentCount + 1
                    task.wait(0.2)
                else
                    warn("[Rewards] " .. variant .. " index claim failed:", sendError)
                end
            end
        end, debug.traceback)

        State.IndexBusy = false
        State.NextIndexAt = os.clock() + (sentCount > 0 and 4 or 2)
        if not ok then
            warn("[Rewards] Index claim loop failed:", err)
        elseif sentCount > 0 then
            notify("Index Rewards", "Claim requests sent: " .. tostring(sentCount), 3)
        end
    end

    local function buildAreaOptions()
        table.clear(AreaOptions)
        table.clear(AreaIds)

        local zones = ZoneConfig and ZoneConfig.Zones
        if type(zones) ~= "table" then
            return
        end

        local ordered = {}
        for zoneId, zone in pairs(zones) do
            local id = tonumber(zoneId)
            if id and type(zone) == "table" then
                ordered[#ordered + 1] = {
                    Id = id,
                    Name = tostring(zone.Name or ("Area " .. tostring(id)))
                }
            end
        end

        table.sort(ordered, function(a, b)
            return a.Id < b.Id
        end)

        for _, zone in ipairs(ordered) do
            local label = string.format("%d. %s", zone.Id, zone.Name)
            AreaOptions[#AreaOptions + 1] = label
            AreaIds[label] = zone.Id
        end
    end

    local function teleportToSelectedArea()
        local zoneId = State.SelectedArea and AreaIds[State.SelectedArea]
        if not zoneId then
            notify("Teleport", "Select an area first.", 3)
            return
        end

        local unlockedZone = 0
        if AreaUtil and type(AreaUtil.Open) == "function" then
            for id in pairs(ZoneConfig and ZoneConfig.Zones or {}) do
                local numericId = tonumber(id)
                if numericId then
                    local openOk, openArea = pcall(AreaUtil.Open, Data, numericId)
                    if openOk and (tonumber(openArea) or 0) > 0 then
                        unlockedZone = math.max(unlockedZone, numericId)
                    end
                end
            end
        end
        if unlockedZone <= 0 then
            unlockedZone = math.max(
                toNumber(readValue(Data, "UnlockedZone")),
                toNumber(readValue(Data, "HighestZone"))
            )
        end
        if zoneId > unlockedZone then
            notify("Teleport", "That area is locked. Unlock it in-game first.", 3)
            return
        end

        if not TeleportNetworker then
            notify("Teleport", "Teleport client is not ready.", 4)
            return
        end

        local ok, err = pcall(function()
            TeleportNetworker:fire("Teleport", zoneId)
        end)
        if ok then
            notify("Teleport", "Teleport request sent: " .. State.SelectedArea, 3)
        else
            warn("[Rewards] Teleport failed:", err)
            notify("Teleport failed", tostring(err), 5)
        end
    end

    local function startLoop(key, interval, callback)
        State.Generations[key] = (State.Generations[key] or 0) + 1
        local generation = State.Generations[key]
        task.spawn(function()
            while State.Alive and State[key] and State.Generations[key] == generation do
                local ok, err = pcall(callback)
                if not ok then
                    warn("[Rewards] " .. key .. " loop failed:", err)
                end
                task.wait(interval)
            end
        end)
    end

    local function setToggle(key, enabled, interval, callback)
        State[key] = enabled == true
        State.Generations[key] = (State.Generations[key] or 0) + 1
        if State[key] then
            startLoop(key, interval, callback)
            notify(key, "Enabled.", 2)
        else
            notify(key, "Disabled.", 2)
        end
    end

    local Modules = ReplicatedStorage:WaitForChild("Modules")
    local Systems = ReplicatedStorage:WaitForChild("Systems")
    local Packages = ReplicatedStorage:WaitForChild("Packages")
    local PlayerModules = findChild(Modules, "Player")
    local GameModules = findChild(Modules, "Game")
    local PlaytimeSystem = findChild(Systems, "PlaytimeRewardSystem")
    local IndexSystem = findChild(Systems, "WeaponIndexSystem")
    local WheelSystem = findChild(Systems, "SpinWheelSystem")
    local TeleportSystem = findChild(Systems, "TeleportSystem")

    Networker = safeRequire(findChild(Packages, "Networker"))
    ApeiroNum = safeRequire(findChild(Packages, "ApeiroNum"))
    local DataModule = safeRequire(findChild(PlayerModules, "PlayerData"))
    local StatsModule = safeRequire(findChild(PlayerModules, "PlayerStats"))
    Data = DataModule and DataModule.client
    Stats = StatsModule and StatsModule.client
    ZoneConfig = safeRequire(findChild(GameModules, "ZoneConfig"))
    WheelConfig = safeRequire(findChild(WheelSystem, "SpinWheelConfig"))
    PremiumConfig = safeRequire(findChild(WheelSystem, "SpinWheelPremiumConfig"))
    PremiumUtil = safeRequire(findChild(WheelSystem, "SpinWheelPremiumUtil"))
    PlaytimeConfig = safeRequire(findChild(PlaytimeSystem, "PlaytimeRewardConfig"))
    PlaytimeUtil = safeRequire(findChild(PlaytimeSystem, "PlaytimeRewardUtil"))
    IndexUtil = safeRequire(findChild(IndexSystem, "WeaponIndexUtil"))
    VariantConfig = safeRequire(findChild(GameModules, "VariantConfig"))
    local UpgradeTreeSystem = findChild(Systems, "UpgradeTreeSystem")
    UpgradeTreeUtil = safeRequire(findChild(UpgradeTreeSystem, "UpgradeTreeUtil"))
    local ZoneSystem = findChild(Systems, "ZoneSystem")
    local ZoneUtilFolder = findChild(ZoneSystem, "ZoneUtil")
    AreaUtil = safeRequire(findChild(ZoneUtilFolder, "Areas"))

    local TeleportClient = safeRequire(findChild(TeleportSystem, "TeleportClient"))

    WheelNetworker = makeNetworker("SpinWheel")
    IndexNetworker = makeNetworker("WeaponIndex")
    TeleportNetworker = makeNetworker("Teleport", TeleportClient)

    local RemoteRoot = Packages:WaitForChild("Networker"):WaitForChild("_remotes")
    local PlaytimeRewardRemotes = RemoteRoot:FindFirstChild("PlaytimeReward") or RemoteRoot:WaitForChild("PlaytimeReward", 8)
    PlaytimeRemoteFunction = PlaytimeRewardRemotes and (PlaytimeRewardRemotes:FindFirstChild("RemoteFunction") or PlaytimeRewardRemotes:WaitForChild("RemoteFunction", 8))
    local WeaponIndexRemote = RemoteRoot:FindFirstChild("WeaponIndex") or RemoteRoot:WaitForChild("WeaponIndex", 8)
    IndexRemoteEvent = WeaponIndexRemote and (WeaponIndexRemote:FindFirstChild("RemoteEvent") or WeaponIndexRemote:WaitForChild("RemoteEvent", 8))

    buildAreaOptions()
    buildIndexVariants()
    State.SelectedArea = AreaOptions[1]

    uiCreate(tab, "CreateSection", {
        name = "Spins",
    })
    uiCreate(tab, "CreateToggle", {
            name = "Auto Daily Wheel Spin",
            description = "Uses a free daily spin when available; otherwise spends the normal Golden Ticket cost if affordable.",
            value = false,
            callback = function(value)
                setToggle("AutoDailyWheel", value, 2, function()
                    runWheel("Normal")
                end)
            end
        })

    uiCreate(tab, "CreateToggle", {
            name = "Auto Trait Wheel Spin",
            description = "Automatically spins the Trait wheel when unlocked and the required Golden Tickets are available.",
            value = false,
            callback = function(value)
                setToggle("AutoTraitWheel", value, 6, function()
                    runWheel("Trait")
                end)
            end
        })

    uiCreate(tab, "CreateToggle", {
            name = "Auto Style Wheel",
            description = "Automatically spins the Style wheel when unlocked and the required Golden Tickets are available.",
            value = false,
            callback = function(value)
                setToggle("AutoStyleWheel", value, 6, function()
                    runWheel("Style")
                end)
            end
        })

    uiCreate(tab, "CreateToggle", {
            name = "Auto Claim Playtime Rewards",
            description = "Checks playtime milestones and claims every reward that is ready and not already claimed.",
            value = false,
            callback = function(value)
                setToggle("AutoPlaytime", value, 2, claimPlaytimeRewards)
            end
        })

    uiCreate(tab, "CreateToggle", {
            name = "Auto Claim Index Rewards",
            description = "Checks Base, Big, and other unlocked index variants, then claims available milestones.",
            value = false,
            callback = function(value)
                setToggle("AutoIndex", value, 3, claimIndexRewards)
            end
        })

    uiCreate(teleportTab, "CreateSection", {
        name = "Area Teleport",
    })
    uiCreate(teleportTab, "CreateDropdown", {
            name = "Select Area To Teleport",
            description = "Choose a configured world. Locked worlds remain visible but cannot be entered until unlocked.",
            options = AreaOptions,
            value = State.SelectedArea,
            placeholder = "Select an area",
            callback = function(value)
                State.SelectedArea = value
            end
        })

    uiCreate(teleportTab, "CreateButton", {
            name = "Teleport to Selected Area",
            description = "Requests travel to the selected unlocked world using the game's Teleport client.",
            callback = function()
                local ok, err = runGameTask(teleportToSelectedArea)
                if not ok then warn("[Rewards] Teleport action failed:", err) end
            end
        })
    local function cleanup()
        State.Alive = false
        for key in pairs(State.Generations) do
            State.Generations[key] = State.Generations[key] + 1
        end
        State.AutoDailyWheel = false
        State.AutoTraitWheel = false
        State.AutoStyleWheel = false
        State.AutoPlaytime = false
        State.AutoIndex = false
        table.clear(State.PlaytimeRetryAt)
        table.clear(State.PlaytimeClaimedLocal)
        if Env.FightChickensRewardsCleanup == cleanup then
            Env.FightChickensRewardsCleanup = nil
        end
    end

    Env.FightChickensRewardsCleanup = cleanup

    if not PlaytimeRemoteFunction then
        warn("[Rewards] PlaytimeReward RemoteFunction is unavailable; Auto Claim Playtime Rewards cannot send claims.")
    end

    if #IndexVariants == 0 then
        warn("[Rewards] Variant configuration is unavailable; Index auto-claim cannot scan variants.")
    elseif not IndexRemoteEvent and not (IndexNetworker and type(IndexNetworker.fire) == "function") then
        warn("[Rewards] Weapon Index claim client is unavailable; Index auto-claim cannot send claims.")
    end
end

runFeatureSetup("Equipment", setupEquipment)
runFeatureSetup("Auto Quest", setupQuest)
runFeatureSetup("Upgrades Announcement", setupUpgradeAnnouncement)
runFeatureSetup("Auto Rebirth", setupAutoRebirth)
runFeatureSetup("Farming", setupFarming)
runFeatureSetup("Auto World Boss", setupAutoWorldBoss)
runFeatureSetup("Rewards and Teleport", setupRewards)

local createdTabCount = 0
for _, tab in pairs(MainTabs) do
    if tab then
        createdTabCount = createdTabCount + 1
    end
end

if not MainClosed then
    local notificationOk, notificationError = pcall(function()
        notifyWindow("Script loaded successfully", string.format("Loaded %d of %d feature tabs.", createdTabCount, #TabDefinitions), 3)
    end)
    if not notificationOk then
        warn("[GODS] Startup notification could not be displayed:", notificationError)
    end
end
