local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local WindUI_URL = "https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua"

local windUIOk, WindUI = pcall(function()
    local source = game:HttpGet(WindUI_URL)
    local loader = loadstring(source)
    assert(type(loader) == "function", "WindUI loader could not be compiled")
    return loader()
end)

if not windUIOk or not WindUI then
    warn("[Destroy Planets for Powers!] WindUI failed to load: " .. tostring(WindUI))
    return
end

local Window = WindUI:CreateWindow({
    Title = "Destroy Planets for Powers!",
    Author = "By Ovei",
    Icon = "globe",
    Folder = "DestroyPlanetsForPowers",
    Theme = "Dark",
    Size = UDim2.fromOffset(560, 420),
    ToggleKey = Enum.KeyCode.RightControl,
    HideSearchBar = true,
    Resizable = true,
})

local function notify(title, content, duration)
    pcall(function()
        WindUI:Notify({
            Title = tostring(title),
            Content = tostring(content),
            Duration = duration or 3,
        })
    end)
end

local function log(feature, message)
    print("[Destroy Planets for Powers!] [" .. tostring(feature) .. "] " .. tostring(message))
end

local TrainingTab = Window:Tab({ Title = "Training", Icon = "dumbbell" })
local UpgradesTab = Window:Tab({ Title = "Upgrades", Icon = "trending-up" })
local TravelTab = Window:Tab({ Title = "Travel", Icon = "globe" })
local CombatTab = Window:Tab({ Title = "Combat", Icon = "swords" })
local RewardsTab = Window:Tab({ Title = "Rewards", Icon = "gift" })

local function setupAutoX2Train()
    local TrainBoostOffer = Remotes:WaitForChild("TrainBoostOffer", 10)
    local TrainBoostClaim = Remotes:WaitForChild("TrainBoostClaim", 10)

    if not TrainBoostOffer or not TrainBoostOffer:IsA("RemoteEvent") then
        warn("[Destroy Planets for Powers!] TrainBoostOffer RemoteEvent was not found.")
        return
    end
    if not TrainBoostClaim or not TrainBoostClaim:IsA("RemoteEvent") then
        warn("[Destroy Planets for Powers!] TrainBoostClaim RemoteEvent was not found.")
        return
    end

    local enabled = false
    local recentOffers = {}
    local OFFER_CACHE_SECONDS = 120

    local function claimOffer(data)
        if not enabled or type(data) ~= "table" or typeof(data.Id) ~= "number" then
            return
        end
        if LocalPlayer:GetAttribute("TrainingBar") == nil then
            return
        end

        local offerId = data.Id
        if recentOffers[offerId] then
            return
        end

        local timestamp = os.clock()
        recentOffers[offerId] = timestamp

        local success, claimError = pcall(function()
            TrainBoostClaim:FireServer(offerId)
        end)

        if success then
            log("Auto X2 Train", "Claim request sent for offer " .. tostring(offerId))
            task.delay(OFFER_CACHE_SECONDS, function()
                if recentOffers[offerId] == timestamp then
                    recentOffers[offerId] = nil
                end
            end)
        else
            recentOffers[offerId] = nil
            warn("[Destroy Planets for Powers!] [Auto X2 Train] Claim failed: " .. tostring(claimError))
        end
    end

    TrainBoostOffer.OnClientEvent:Connect(claimOffer)

    TrainingTab:Toggle({
        Title = "Auto X2 Train",
        Desc = "Automatically claims free x2 training offers while you are training.",
        Value = false,
        Callback = function(value)
            enabled = value == true
            log("Auto X2 Train", enabled and "ON" or "OFF")
        end,
    })
end

local ok_autoX2, err_autoX2 = pcall(setupAutoX2Train)
if not ok_autoX2 then
    warn("[Destroy Planets for Powers!] Auto X2 Train initialization failed: " .. tostring(err_autoX2))
end

local function setupAutoUpgradeShip()
    local ShipConfig = require(Shared:WaitForChild("ShipConfig"))
    local UiKit = require(Shared:WaitForChild("UiKit"))
    local ShipUpgrade = Remotes:WaitForChild("ShipUpgrade", 10)
    local Levels = ShipConfig.Levels

    if type(Levels) ~= "table" or #Levels == 0 then
        warn("[Auto Upgrade Ship] ShipConfig.Levels is missing or empty")
        return
    end

    if not ShipUpgrade or not ShipUpgrade:IsA("RemoteFunction") then
        warn("[Auto Upgrade Ship] ShipUpgrade RemoteFunction was not found")
        return
    end


    local enabled = false
    local runToken = 0
    local requestInFlight = false
    local nextAttemptAt = 0
    local pendingLevel = nil
    local pendingUntil = 0
    local maxLevelLogged = false
    local comingSoonLogged = false

    local function getShipLevel()
        local value = LocalPlayer:GetAttribute("ShipLevel")
        if typeof(value) == "number" then
            return math.max(1, math.floor(value))
        end
        return 1
    end

    local function getOre()
        local ok, value = pcall(function()
            return UiKit.ore()
        end)

        if ok then
            return tonumber(value)
        end

        return nil
    end

    local function runAutoUpgrade(token)
        log("Auto Upgrade Ship", "Auto Upgrade Ship enabled")

        while enabled and runToken == token do
            local ok, err = pcall(function()
                local currentLevel = getShipLevel()

                if pendingLevel then
                    if currentLevel >= pendingLevel then
                        log("Auto Upgrade Ship", "Upgraded to " .. tostring(Levels[pendingLevel].Name or ("Level " .. pendingLevel)))
                        pendingLevel = nil
                        pendingUntil = 0
                        maxLevelLogged = false
                        comingSoonLogged = false
                    elseif os.clock() >= pendingUntil then
                        pendingLevel = nil
                        pendingUntil = 0
                    else
                        return
                    end
                end

                local nextLevel = currentLevel + 1
                local definition = Levels[nextLevel]

                if not definition then
                    if not maxLevelLogged then
                        log("Auto Upgrade Ship", "Maximum ship level reached")
                        maxLevelLogged = true
                    end
                    return
                end

                if definition.ComingSoon then
                    if not comingSoonLogged then
                        log("Auto Upgrade Ship", "Next ship level is marked Coming Soon")
                        comingSoonLogged = true
                    end
                    return
                end

                comingSoonLogged = false
                local cost = tonumber(definition.Cost)
                local ore = getOre()

                if not cost or ore == nil or ore < cost or os.clock() < nextAttemptAt then
                    return
                end

                if requestInFlight then
                    return
                end

                requestInFlight = true
                nextAttemptAt = os.clock() + 2
                local invokeOk, result = pcall(function()
                    return ShipUpgrade:InvokeServer()
                end)
                requestInFlight = false

                if invokeOk and type(result) == "table" and result.Ok == true then
                    pendingLevel = nextLevel
                    pendingUntil = os.clock() + 6
                    log("Auto Upgrade Ship", "Upgrade requested: " .. tostring(definition.Name or ("Level " .. nextLevel)))
                elseif invokeOk and type(result) == "table" then
                    local reason = tostring(result.Reason or "Unknown reason")
                    if reason == "NotEnoughCoins" then
                        nextAttemptAt = os.clock() + 5
                        log("Auto Upgrade Ship", "Not enough Ore; waiting for more")
                    else
                        nextAttemptAt = os.clock() + 3
                        log("Auto Upgrade Ship", "Upgrade rejected: " .. reason)
                    end
                else
                    nextAttemptAt = os.clock() + 3
                    log("Auto Upgrade Ship", "Upgrade request failed: " .. tostring(result))
                end
            end)

            if not ok then
                requestInFlight = false
                nextAttemptAt = os.clock() + 3
                warn("[Auto Upgrade Ship] Error: " .. tostring(err))
            end

            task.wait(0.5)
        end

        requestInFlight = false
        log("Auto Upgrade Ship", "Auto Upgrade Ship disabled")
    end

    UpgradesTab:Toggle({
        Title = "Auto Upgrade Ship",
        Desc = "Automatically upgrades to the next ship level when you have enough Ore.",
        Value = false,
        Callback = function(value)
            enabled = value == true
            runToken += 1
            if enabled then
                task.spawn(runAutoUpgrade, runToken)
            end
        end,
    })

    log("Auto Upgrade Ship", "Loaded " .. tostring(#Levels) .. " ship levels")
end

local ok_setupAutoUpgradeShip, err_setupAutoUpgradeShip = pcall(setupAutoUpgradeShip)
if not ok_setupAutoUpgradeShip then
    warn("[Destroy Planets for Powers!] Auto Upgrade Ship initialization failed: " .. tostring(err_setupAutoUpgradeShip))
end

local function setupAutoBuyAndEquipBag()
    local TrainConfig = require(Shared:WaitForChild("TrainConfig"))
    local Bars = TrainConfig.Bars
    local BuyBar = Remotes:WaitForChild("BuyBar")

    if type(Bars) ~= "table" or #Bars == 0 then
        warn("[Auto Buy Bag] TrainConfig.Bars is missing or empty")
        return
    end

    local function getOwnedBags()
        local owned = { [1] = true }
        local encoded = LocalPlayer:GetAttribute("OwnedBags")

        if typeof(encoded) == "string" then
            local ok, decoded = pcall(function()
                return HttpService:JSONDecode(encoded)
            end)

            if ok and type(decoded) == "table" then
                for _, tier in pairs(decoded) do
                    local index = tonumber(tier)
                    if index and index >= 1 and index % 1 == 0 then
                        owned[index] = true
                    end
                end
            else
                local currentTier = math.max(1, tonumber(LocalPlayer:GetAttribute("BarTier")) or 1)
                for index = 1, currentTier do
                    owned[index] = true
                end
            end
        else
            local currentTier = math.max(1, tonumber(LocalPlayer:GetAttribute("BarTier")) or 1)
            for index = 1, currentTier do
                owned[index] = true
            end
        end

        return owned
    end

    local function getNextBag(owned)
        for index = 2, #Bars do
            if not owned[index] then
                return index, Bars[index]
            end
        end
        return nil, nil
    end

    local function getBestOwnedBag(owned)
        local best = 1
        for index = 1, #Bars do
            if owned[index] then
                best = index
            end
        end
        return best
    end

    local function getOreValue()
        local stats = LocalPlayer:FindFirstChild("Stats")
        local ore = stats and stats:FindFirstChild("Ore")
        if ore and (ore:IsA("IntValue") or ore:IsA("NumberValue")) then
            return ore.Value
        end
        return nil
    end

    local autoBuyEnabled = false
    local autoBuyToken = 0
    local autoEquipEnabled = false
    local autoEquipToken = 0
    local nextBuyAttemptAt = 0
    local pendingTier = nil
    local pendingUntil = 0
    local noMoreBagsLogged = false
    local equipRetryAt = 0

    local function runAutoBuy(token)
        log("Auto Buy Bag", "Auto Buy Bag enabled")

        while autoBuyEnabled and autoBuyToken == token do
            local ok, err = pcall(function()
                local owned = getOwnedBags()

                if pendingTier then
                    if owned[pendingTier] then
                        log("Auto Buy Bag", "Purchased " .. tostring(Bars[pendingTier].Name or ("Bag " .. pendingTier)))
                        pendingTier = nil
                        pendingUntil = 0
                        noMoreBagsLogged = false
                    elseif os.clock() >= pendingUntil then
                        pendingTier = nil
                        pendingUntil = 0
                    end
                end

                if pendingTier then
                    return
                end

                local tier, definition = getNextBag(owned)
                if not tier then
                    if not noMoreBagsLogged then
                        log("Auto Buy Bag", "All bags are already owned")
                        noMoreBagsLogged = true
                    end
                    return
                end

                noMoreBagsLogged = false
                local cost = tonumber(definition.Cost)
                local ore = getOreValue()

                if not cost or ore == nil or ore < cost or os.clock() < nextBuyAttemptAt then
                    return
                end

                nextBuyAttemptAt = os.clock() + 2
                local result = BuyBar:InvokeServer(tier)

                if type(result) == "table" and result.Ok == true then
                    pendingTier = tier
                    pendingUntil = os.clock() + 5
                    log("Auto Buy Bag", "Purchase requested: " .. tostring(definition.Name or ("Bag " .. tier)))
                elseif type(result) == "table" then
                    local reason = tostring(result.Reason or "Unknown reason")
                    if reason == "NotEnoughCoins" then
                        nextBuyAttemptAt = os.clock() + 5
                        log("Auto Buy Bag", "Waiting for more Ore")
                    else
                        log("Auto Buy Bag", "Purchase rejected for tier " .. tier .. ": " .. reason)
                    end
                else
                    log("Auto Buy Bag", "Unexpected purchase response for tier " .. tier)
                end
            end)

            if not ok then
                warn("[Auto Buy Bag] Error: " .. tostring(err))
                nextBuyAttemptAt = os.clock() + 3
            end

            task.wait(0.4)
        end

        log("Auto Buy Bag", "Auto Buy Bag disabled")
    end

    local function runAutoEquip(token)
        log("Auto Buy Bag", "Auto Equip Best Bag enabled")

        while autoEquipEnabled and autoEquipToken == token do
            local ok, err = pcall(function()
                local owned = getOwnedBags()
                local bestTier = getBestOwnedBag(owned)
                local currentTier = tonumber(LocalPlayer:GetAttribute("BarTier")) or 1

                if bestTier <= currentTier or os.clock() < equipRetryAt then
                    return
                end

                local EquipBag = Remotes:FindFirstChild("EquipBag")
                if not EquipBag then
                    equipRetryAt = os.clock() + 3
                    log("Auto Buy Bag", "EquipBag remote is not available yet")
                    return
                end

                equipRetryAt = os.clock() + 2
                local result = EquipBag:InvokeServer(bestTier)

                if type(result) == "table" and result.Ok == true then
                    local definition = Bars[bestTier]
                    log("Auto Buy Bag", "Equipped best bag: " .. tostring(definition and definition.Name or ("Bag " .. bestTier)))
                elseif type(result) == "table" then
                    log("Auto Buy Bag", "Equip rejected for tier " .. bestTier .. ": " .. tostring(result.Reason or "Unknown reason"))
                else
                    log("Auto Buy Bag", "Unexpected equip response for tier " .. bestTier)
                end
            end)

            if not ok then
                warn("[Auto Equip Best Bag] Error: " .. tostring(err))
                equipRetryAt = os.clock() + 3
            end

            task.wait(0.75)
        end

        log("Auto Buy Bag", "Auto Equip Best Bag disabled")
    end

    UpgradesTab:Toggle({
        Title = "Auto Buy Bag",
        Desc = "Automatically buys the next unowned bag when you have enough Ore.",
        Value = false,
        Callback = function(value)
            autoBuyEnabled = value == true
            autoBuyToken += 1
            if autoBuyEnabled then
                task.spawn(runAutoBuy, autoBuyToken)
            end
        end,
    })

    UpgradesTab:Toggle({
        Title = "Auto Equip Best Bag",
        Desc = "Automatically equips your highest owned bag.",
        Value = false,
        Callback = function(value)
            autoEquipEnabled = value == true
            autoEquipToken += 1
            if autoEquipEnabled then
                task.spawn(runAutoEquip, autoEquipToken)
            end
        end,
    })

    log("Auto Buy Bag", "Loaded " .. tostring(#Bars) .. " bag tiers")
end

local ok_setupAutoBuyAndEquipBag, err_setupAutoBuyAndEquipBag = pcall(setupAutoBuyAndEquipBag)
if not ok_setupAutoBuyAndEquipBag then
    warn("[Destroy Planets for Powers!] Auto Buy Bag initialization failed: " .. tostring(err_setupAutoBuyAndEquipBag))
end

local function setupTeleportToPlanets()
    local PlayerScripts = LocalPlayer:WaitForChild("PlayerScripts")
    local PlanetConfig = require(Shared:WaitForChild("PlanetConfig"))


    local entries = {}
    for key, planet in pairs(PlanetConfig.Planets or {}) do
        if type(planet) == "table" then
            local id = planet.Id or key
            if type(id) == "string" then
                table.insert(entries, {
                    Id = id,
                    Name = tostring(planet.DisplayName or planet.Name or id),
                    Galaxy = tonumber(planet.Galaxy) or 1,
                    Definition = planet,
                })
            end
        end
    end

    table.sort(entries, function(a, b)
        if a.Galaxy == b.Galaxy then
            return a.Name:lower() < b.Name:lower()
        end
        return a.Galaxy < b.Galaxy
    end)

    if #entries == 0 then
        warn("[Teleport To Planets] No planets were found in PlanetConfig.Planets")
        return
    end

    local values = {}
    local entryByValue = {}
    local usedNames = {}
    for _, entry in ipairs(entries) do
        local label = entry.Name
        if usedNames[label] then
            label = label .. " [" .. entry.Id .. "]"
        end
        usedNames[label] = true
        entry.Label = label
        entryByValue[label] = entry
        table.insert(values, label)
    end

    local selectedValue = values[1]
    local ships = workspace:FindFirstChild("Ships")
    local playerShip = ships and ships:FindFirstChild(tostring(LocalPlayer.UserId))
    local currentPlanetId = playerShip and playerShip:GetAttribute("Planet")
    if typeof(currentPlanetId) == "string" then
        for _, entry in ipairs(entries) do
            if entry.Id == currentPlanetId then
                selectedValue = entry.Label
                break
            end
        end
    end

    local selectedPlanet = selectedValue
    TravelTab:Dropdown({
        Title = "Select Planet",
        Desc = "Choose one destination",
        Values = values,
        Value = selectedValue,
        Multi = false,
        AllowNone = false,
        SearchBarEnabled = true,
        Callback = function(value)
            if typeof(value) == "string" and entryByValue[value] then
                selectedPlanet = value
            end
        end,
    })

    local travelBusy = false
    TravelTab:Button({
        Title = "Teleport to Selected Planet",
        Desc = "Travel to the selected unlocked planet",
        Icon = "map-pin",
        Callback = function()
            if travelBusy then
                return
            end

            local entry = entryByValue[selectedPlanet]
            if not entry then
                notify("Select a Planet", "Choose a destination from the dropdown first.")
                return
            end

            local unlockedOk, isUnlocked = pcall(PlanetConfig.Unlocked, LocalPlayer, entry.Definition)
            if unlockedOk and not isUnlocked then
                notify("Planet Locked", entry.Name .. " is not unlocked yet.")
                return
            end

            if entry.Definition.Raid then
                local raidState = ReplicatedStorage:FindFirstChild("RaidState")
                if not raidState or raidState:GetAttribute("State") ~= "Active" then
                    notify("Raid Inactive", "This destination is available only while the raid is active.")
                    return
                end
            end

            local travelEvent = PlayerScripts:FindFirstChild("TravelToPlanet")
            if not travelEvent then
                local ok, result = pcall(function()
                    return PlayerScripts:WaitForChild("TravelToPlanet", 10)
                end)
                if ok then
                    travelEvent = result
                end
            end

            if not travelEvent or not travelEvent:IsA("BindableEvent") then
                warn("[Teleport To Planets] PlayerScripts.TravelToPlanet is unavailable")
                notify("Travel Unavailable", "The game's travel handler has not loaded yet. Try again shortly.")
                return
            end

            travelBusy = true
            local fired, fireError = pcall(function()
                travelEvent:Fire(entry.Id)
            end)

            if fired then
                notify("Travel Requested", "Destination: " .. entry.Name)
            else
                warn("[Teleport To Planets] Travel event error: " .. tostring(fireError))
                notify("Travel Error", tostring(fireError))
            end

            task.delay(2, function()
                travelBusy = false
            end)
        end,
    })

    print("[Teleport To Planets] Loaded " .. tostring(#entries) .. " planet destinations.")
end

local ok_setupTeleportToPlanets, err_setupTeleportToPlanets = pcall(setupTeleportToPlanets)
if not ok_setupTeleportToPlanets then
    warn("[Destroy Planets for Powers!] Teleport To Planets initialization failed: " .. tostring(err_setupTeleportToPlanets))
end

local function setupAutoUseSkills()
    local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
    local WeaponUse = Remotes:WaitForChild("WeaponUse")

    local function loadModule(name)
        local module = Shared:WaitForChild(name, 10)
        assert(module, "Missing Shared." .. name)
        return require(module)
    end

    local WeaponConfig = loadModule("WeaponConfig")
    local WeaponMenu = loadModule("WeaponMenu")
    local PlanetConfig = loadModule("PlanetConfig")
    local PlanetAim = loadModule("PlanetAim")
    local RaidConfig = loadModule("RaidConfig")

    local enabled = false
    local workerToken = 0
    local nextUseAt = {}
    local lastWeaponId
    local lastForm
    local lastDebugAt = 0
    local tiltSign = 1
    local cooldownLabels = {}
    local cooldownButtons = {}

    local function cacheAbilityBar(bar)
        for slot = 1, 6 do
            local slotIndex = slot
            local button = bar:FindFirstChild("Ability" .. slotIndex)
            if button then
                cooldownButtons[slotIndex] = button
                cooldownLabels[slotIndex] = button:FindFirstChild("Secs")
                button.ChildAdded:Connect(function(child)
                    if child.Name == "Secs" then
                        cooldownLabels[slotIndex] = child
                    end
                end)
            end
        end

        bar.ChildAdded:Connect(function(button)
            local slot = tonumber(string.match(button.Name, "^Ability(%d+)$"))
            if slot then
                cooldownButtons[slot] = button
                cooldownLabels[slot] = button:FindFirstChild("Secs")
                button.ChildAdded:Connect(function(child)
                    if child.Name == "Secs" then
                        cooldownLabels[slot] = child
                    end
                end)
            end
        end)
    end

    local function bindAbilityGui(gui)
        local bar = gui:FindFirstChild("Bar")
        if bar then
            cacheAbilityBar(bar)
            return
        end

        local connection
        connection = gui.ChildAdded:Connect(function(child)
            if child.Name == "Bar" then
                connection:Disconnect()
                cacheAbilityBar(child)
            end
        end)
    end

    local currentAbilityGui = PlayerGui:FindFirstChild("AbilityBar")
    if currentAbilityGui then
        bindAbilityGui(currentAbilityGui)
    end

    PlayerGui.ChildAdded:Connect(function(child)
        if child.Name == "AbilityBar" then
            bindAbilityGui(child)
        end
    end)

    local function getCurrentStyle()
        local weaponId = LocalPlayer:GetAttribute("Weapon")
        if typeof(weaponId) ~= "string" then
            return nil, nil
        end

        local style = WeaponConfig.ById[weaponId]
        if not style then
            return nil, weaponId
        end

        if style.Forms then
            local formIndex = tonumber(LocalPlayer:GetAttribute("SukunaForm")) or 1
            style = style.Forms[formIndex]
        end

        if not style or style.Kind ~= "Abilities" then
            return nil, weaponId
        end

        return style, weaponId
    end

    local function getWeaponLevel(weaponId)
        local ok, level = pcall(WeaponMenu.LevelOf, LocalPlayer, weaponId)
        if not ok then
            log("Auto Use Skills", "LevelOf error: " .. tostring(level))
            return 0
        end
        return tonumber(level) or 0
    end

    local function getAbilityCooldown(style, ability)
        if ability.ReadyAttribute then
            return tonumber(ability.Cooldown) or 1, true
        end

        local isPrimaryAttack = not style.Punches and style.Abilities and style.Abilities[1] == ability
        local cooldownName = isPrimaryAttack and "Attack" or "Cooldown"
        local baseCooldown = tonumber(ability.Cooldown) or 1

        if ability.SmallCooldown and LocalPlayer:GetAttribute("TitanForm") ~= true then
            baseCooldown = tonumber(ability.SmallCooldown) or baseCooldown
        end

        local ok, multiplier = pcall(PlanetConfig.Get, LocalPlayer, cooldownName)
        if ok and typeof(multiplier) == "number" then
            return math.max(0.1, baseCooldown * multiplier), false
        end

        return math.max(0.1, baseCooldown), false
    end

    local function isSlotCoolingDown(slot)
        local label = slot and cooldownLabels[slot]
        if (not label or not label.Parent) and slot then
            local button = cooldownButtons[slot]
            label = button and button:FindFirstChild("Secs")
            cooldownLabels[slot] = label
        end
        if not label or not label.Parent then
            return false
        end

        local remaining = tonumber(label.Text)
        if remaining and remaining > 0.05 then
            return true, "game cooldown UI: " .. label.Text
        end

        return false
    end

    local function getAimRay()
        local camera = workspace.CurrentCamera
        if not camera then
            return nil, "CurrentCamera unavailable"
        end

        local viewport = camera.ViewportSize
        if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
            return camera:ViewportPointToRay(viewport.X * 0.5, viewport.Y * 0.5)
        end

        if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
            return camera:ViewportPointToRay(viewport.X * 0.5, viewport.Y * 0.5)
        end

        local mouse = UserInputService:GetMouseLocation()
        return camera:ViewportPointToRay(mouse.X, mouse.Y)
    end

    local function pickPlanet(ability, root)
        local ray, rayError = getAimRay()
        if not ray then
            return nil, nil, rayError
        end

        local baseRange = tonumber(ability.Range) or 100000
        local reach = 1
        local reachOk, reachValue = pcall(PlanetConfig.Get, LocalPlayer, "Reach")
        if reachOk and typeof(reachValue) == "number" then
            reach = reachValue
        end

        local stats = LocalPlayer:FindFirstChild("Stats")
        local powerStat = stats and stats:FindFirstChild("Power")
        local playerPower = math.max(powerStat and tonumber(powerStat.Value) or 0, 1)
        local raidPower = RaidConfig.Power

        local function rangeFor(planetId)
            local planet = PlanetConfig.ById[planetId]
            if not planet then
                return baseRange * reach
            end

            local power = planet.Raid and raidPower or playerPower
            local ok, range = pcall(PlanetConfig.RangeFor, baseRange, ability.Grow, planet, power)
            if ok and typeof(range) == "number" then
                return range * reach
            end

            return baseRange * reach
        end

        local ok, planetId, hitPosition = pcall(
            PlanetAim.Pick,
            ray.Origin,
            ray.Direction.Unit,
            root.Position,
            rangeFor
        )

        if ok and planetId and typeof(hitPosition) == "Vector3" then
            return planetId, hitPosition
        end

        local nearOk, nearPlanetId, nearPosition = pcall(
            PlanetAim.Near,
            root.Position,
            ray.Origin,
            ray.Direction.Unit,
            rangeFor
        )

        if nearOk and nearPlanetId and typeof(nearPosition) == "Vector3" then
            return nearPlanetId, nearPosition
        end

        if not ok then
            return nil, nil, "PlanetAim.Pick error: " .. tostring(planetId)
        end
        if not nearOk then
            return nil, nil, "PlanetAim.Near error: " .. tostring(nearPlanetId)
        end

        return nil, nil, "No planet found under the current aim"
    end

    local function getAbilityReady(ability, slot)
        local now = os.clock()
        local cooldownKey = ability.CooldownKey or ability.Id
        local readyAt = nextUseAt[cooldownKey] or 0

        if now < readyAt then
            return false
        end

        if ability.ReadyAttribute then
            local serverReadyAt = tonumber(LocalPlayer:GetAttribute(ability.ReadyAttribute)) or 0
            if serverReadyAt > workspace:GetServerTimeNow() then
                return false
            end
        end

        if isSlotCoolingDown(slot) then
            return false
        end

        return true
    end

    local function fireAbility(style, ability, root)
        local camera = workspace.CurrentCamera
        if not camera then
            return false, "CurrentCamera unavailable"
        end

        local patternKind = ability.Pattern and ability.Pattern.Kind
        local planetId
        local hitPosition
        local rightVector = camera.CFrame.RightVector

        if ability.Tilt then
            tiltSign = -tiltSign
            rightVector = (camera.CFrame.RightVector * tiltSign + camera.CFrame.UpVector * 0.55).Unit
        end

        if patternKind == "Form" or patternKind == "Haki" or patternKind == "Clone" then
            planetId = ""
            hitPosition = root.Position
            rightVector = Vector3.new(1, 0, 0)
        else
            local targetError
            planetId, hitPosition, targetError = pickPlanet(ability, root)
            if not planetId or not hitPosition then
                return false, targetError or "No valid target"
            end
        end

        local ok, err = pcall(function()
            WeaponUse:FireServer(ability.Id, planetId, hitPosition, rightVector)
        end)
        if not ok then
            return false, tostring(err)
        end

        local cooldown, usesReadyAttribute = getAbilityCooldown(style, ability)
        local cooldownKey = ability.CooldownKey or ability.Id
        nextUseAt[cooldownKey] = os.clock() + (usesReadyAttribute and 0.4 or cooldown + 0.12)

        return true, tostring(planetId)
    end

    local function tryUseAbility(style, ability, weaponLevel, slot, label, root)
        if not ability then
            return false
        end

        local abilityInfo = WeaponConfig.AbilityById[ability.Id]
        local requiredLevel = abilityInfo and tonumber(abilityInfo.Level) or 1
        if weaponLevel < requiredLevel then
            return false
        end

        if not getAbilityReady(ability, slot) then
            return false
        end

        local sent, result = fireAbility(style, ability, root)
        if sent then
            log("Auto Use Skills", "Used " .. label .. " | " .. tostring(ability.Name or ability.Id) .. " | target=" .. result)
            return true
        end

        local now = os.clock()
        if now - lastDebugAt >= 1.5 then
            lastDebugAt = now
            log("Auto Use Skills", "Skipped " .. label .. " " .. tostring(ability.Id) .. ": " .. tostring(result))
        end
        return false
    end

    local function runLoop(token)
        log("Auto Use Skills", "Enabled")

        while enabled and workerToken == token do
            local ok, err = pcall(function()
                if LocalPlayer:GetAttribute("TrainingBar") ~= nil or LocalPlayer:GetAttribute("Gunner") ~= nil then
                    task.wait(0.35)
                    return
                end

                local style, weaponId = getCurrentStyle()
                local formIndex = LocalPlayer:GetAttribute("SukunaForm")
                if weaponId ~= lastWeaponId or formIndex ~= lastForm then
                    lastWeaponId = weaponId
                    lastForm = formIndex
                    table.clear(nextUseAt)
                    log("Auto Use Skills", "Equipped style changed: " .. tostring(weaponId) .. " | form " .. tostring(formIndex))
                end

                if not style then
                    task.wait(0.35)
                    return
                end

                local character = LocalPlayer.Character
                local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                local root = character and character:FindFirstChild("HumanoidRootPart")
                if not humanoid or humanoid.Health <= 0 or not root then
                    task.wait(0.35)
                    return
                end

                local weaponLevel = getWeaponLevel(weaponId)
                local abilities = style.Abilities or {}

                if not style.Punches and abilities[1] then
                    tryUseAbility(style, abilities[1], weaponLevel, nil, "Basic attack", root)
                    task.wait(0.06)
                end

                local firstAbilityIndex = style.Punches and 1 or 2
                for abilityIndex = firstAbilityIndex, #abilities do
                    if not enabled or workerToken ~= token then
                        break
                    end

                    local slot = style.Punches and abilityIndex or abilityIndex - 1
                    tryUseAbility(style, abilities[abilityIndex], weaponLevel, slot, "Skill slot " .. slot, root)
                    task.wait(0.07)
                end
            end)

            if not ok then
                local now = os.clock()
                if now - lastDebugAt >= 1.5 then
                    lastDebugAt = now
                    warn("[Auto Use Skills] Loop error: " .. tostring(err))
                end
            end

            task.wait(0.12)
        end

        log("Auto Use Skills", "Disabled")
    end

    CombatTab:Toggle({
        Title = "Auto Use Skills",
        Desc = "Uses the primary attack and all unlocked skill slots when their cooldowns are ready.",
        Value = false,
        Callback = function(value)
            enabled = value == true
            workerToken += 1
            local token = workerToken

            if enabled then
                task.spawn(runLoop, token)
            else
                table.clear(nextUseAt)
            end
        end,
    })

    log("Auto Use Skills", "Loaded. Enable the single toggle to start.")
end

local ok_setupAutoUseSkills, err_setupAutoUseSkills = pcall(setupAutoUseSkills)
if not ok_setupAutoUseSkills then
    warn("[Destroy Planets for Powers!] Auto Use Skills initialization failed: " .. tostring(err_setupAutoUseSkills))
end

local function setupAutoTrain()
    local TrainConfigModule = Shared:WaitForChild("TrainConfig")
    local TrainConfig = require(TrainConfigModule)
    local TrainStop = Remotes:WaitForChild("TrainStop", 10)

    if type(TrainConfig.PickStandPoint) ~= "function"
        or type(TrainConfig.StandCFrame) ~= "function" then
        warn("[Auto Train] TrainConfig is missing stand-point functions.")
        return
    end

    if not TrainStop or not TrainStop:IsA("RemoteEvent") then
        warn("[Auto Train] TrainStop RemoteEvent was not found.")
        return
    end


    local AutoTrain = false
    local LastMoveStation = nil
    local LastMoveMode = nil
    local NextMoveAt = 0
    local NoStationNotified = false
    local SavedPosition = nil
    local SavedCharacter = nil
    local TeleportedToStation = false

    local function isForeignOwnedStation(station)
        local ships = workspace:FindFirstChild("Ships")
        if not ships or not station:IsDescendantOf(ships) then
            return false
        end

        local container = station
        while container.Parent and container.Parent ~= ships do
            container = container.Parent
        end

        local ownerUserId = container:GetAttribute("OwnerUserId")
        if ownerUserId == nil then
            ownerUserId = tonumber(container.Name)
        end

        return ownerUserId ~= nil and ownerUserId ~= LocalPlayer.UserId
    end

    local function getCharacterParts()
        local character = LocalPlayer.Character
        if not character then
            return nil, nil, nil
        end

        local root = character:FindFirstChild("HumanoidRootPart")
        local humanoid = character:FindFirstChildOfClass("Humanoid")

        if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
            return nil, nil, nil
        end

        return character, root, humanoid
    end

    local function getNearestStation(character, root)
        local nearest = nil
        local nearestDistance = math.huge

        for _, station in ipairs(CollectionService:GetTagged("PunchBag")) do
            if station:IsA("Model")
                and station:IsDescendantOf(workspace)
                and not isForeignOwnedStation(station) then

                local base = station:FindFirstChild("Base")
                if base and base:IsA("BasePart") then
                    local ok, standPoint = pcall(function()
                        return TrainConfig.PickStandPoint(base, root.Position, nil)
                    end)

                    if ok and standPoint and standPoint:IsA("Attachment") then
                        local frameOk, standCFrame = pcall(function()
                            return TrainConfig.StandCFrame(base, standPoint, character)
                        end)

                        if frameOk and typeof(standCFrame) == "CFrame" then
                            local distance = (base.Position - root.Position).Magnitude
                            if distance < nearestDistance then
                                nearestDistance = distance
                                nearest = {
                                    Model = station,
                                    Base = base,
                                    StandPoint = standPoint,
                                    Target = standCFrame,
                                }
                            end
                        end
                    end
                end
            end
        end

        return nearest
    end

    local function isInsideTrainingTrigger(station, root)
        local base = station.Base
        if not base or not base:IsA("BasePart") then
            return false
        end

        local walkIn = TrainConfig.WalkIn or {}
        local radius = type(walkIn.Radius) == "number" and walkIn.Radius or 12.5
        local height = type(walkIn.Height) == "number" and walkIn.Height or 9

        local localPosition = base.CFrame:PointToObjectSpace(root.Position)
        local horizontal = Vector2.new(localPosition.X, localPosition.Z).Magnitude
        local vertical = localPosition.Y + base.Size.Y / 2

        if horizontal <= radius and vertical >= -1 and vertical <= height then
            return true
        end

        local ring = station.Model:FindFirstChild("Ring")
        local collider = ring and ring:FindFirstChild("TileCollider")
        if collider and collider:IsA("BasePart") then
            local ringPosition = collider.CFrame:PointToObjectSpace(root.Position)
            if math.abs(ringPosition.X) <= collider.Size.X / 2 + 0.5
                and math.abs(ringPosition.Z) <= collider.Size.Z / 2 + 0.5
                and ringPosition.Y >= 0
                and ringPosition.Y <= height then
                return true
            end
        end

        return false
    end

    local function saveCurrentPosition()
        local character, root = getCharacterParts()
        if character and root then
            SavedPosition = root.CFrame
            SavedCharacter = character
            TeleportedToStation = false
        end
    end

    local function teleportToStation(station, character, root)
        if not station or not station.Target or not character or not root then
            return false
        end

        local ok, err = pcall(function()
            character:PivotTo(station.Target)
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end)

        if not ok then
            warn("[Auto Train] Teleport failed:", err)
            return false
        end

        TeleportedToStation = true
        return true
    end

    local function restoreSavedPosition()
        local character, root = getCharacterParts()
        if SavedPosition and character and root then
            if character == SavedCharacter then
                pcall(function()
                    character:PivotTo(SavedPosition)
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.AssemblyAngularVelocity = Vector3.zero
                end)
            end
        end

        SavedPosition = nil
        SavedCharacter = nil
        TeleportedToStation = false
    end

    local function stopCurrentTraining()
        if LocalPlayer:GetAttribute("TrainingBar") ~= nil then
            pcall(function()
                TrainStop:FireServer()
            end)
        end

        local _, root, humanoid = getCharacterParts()
        if root and humanoid then
            pcall(function()
                humanoid:MoveTo(root.Position)
            end)
        end

        restoreSavedPosition()

        LastMoveStation = nil
        LastMoveMode = nil
        NextMoveAt = 0
    end

    TrainingTab:Toggle({
        Title = "Auto Train",
        Desc = "Teleports to the nearest training bag; when disabled, stops training and returns to your saved position.",
        Value = false,
        Callback = function(value)
            AutoTrain = value
            if value then
                saveCurrentPosition()
            end
            LastMoveStation = nil
            LastMoveMode = nil
            NextMoveAt = 0
            NoStationNotified = false

            if value then
                notify("Auto Train", "Enabled. Moving to the nearest training bag.")
            else
                stopCurrentTraining()
                notify("Auto Train", "Disabled. Training stopped.")
            end
        end,
    })

    task.spawn(function()
        while task.wait(0.5) do
            if not AutoTrain then
                continue
            end

            if LocalPlayer:GetAttribute("TrainingBar") ~= nil then
                LastMoveStation = nil
                LastMoveMode = "Training"
                NoStationNotified = false
                continue
            end

            local character, root, humanoid = getCharacterParts()
            if not character or not root or not humanoid then
                LastMoveStation = nil
                LastMoveMode = nil
                continue
            end

            if root.Anchored or humanoid.Sit then
                continue
            end

            local station = getNearestStation(character, root)
            if not station then
                if not NoStationNotified then
                    NoStationNotified = true
                    notify("Auto Train", "No valid training bag was found nearby in the game world.")
                end
                continue
            end

            NoStationNotified = false

            if isInsideTrainingTrigger(station, root) then
                if LastMoveStation ~= station.Model or LastMoveMode ~= "WaitForNativeStart" then
                    pcall(function()
                        humanoid:MoveTo(root.Position)
                    end)
                    LastMoveStation = station.Model
                    LastMoveMode = "WaitForNativeStart"
                end
            elseif LastMoveStation ~= station.Model or LastMoveMode ~= "Teleport" then
                if teleportToStation(station, character, root) then
                    LastMoveStation = station.Model
                    LastMoveMode = "Teleport"
                    NextMoveAt = os.clock() + 1
                end
            end
        end
    end)

    LocalPlayer:GetAttributeChangedSignal("TrainingBar"):Connect(function()
        if not AutoTrain then
            return
        end

        if LocalPlayer:GetAttribute("TrainingBar") ~= nil then
            LastMoveStation = nil
            LastMoveMode = "Training"
            NoStationNotified = false
        else
            LastMoveStation = nil
            LastMoveMode = nil
            NextMoveAt = 0
        end
    end)

    LocalPlayer.CharacterAdded:Connect(function()
        SavedPosition = nil
        SavedCharacter = nil
        TeleportedToStation = false
        LastMoveStation = nil
        LastMoveMode = nil
        NextMoveAt = 0
    end)
end

local ok_setupAutoTrain, err_setupAutoTrain = pcall(setupAutoTrain)
if not ok_setupAutoTrain then
    warn("[Destroy Planets for Powers!] Auto Train initialization failed: " .. tostring(err_setupAutoTrain))
end

local function setupAutoUpgradeSkillTree()
    local UpgradeConfigModule = Shared:WaitForChild("UpgradeConfig", 10)
    local UpgradeAction = Remotes:WaitForChild("UpgradeAction", 10)

    if not UpgradeConfigModule then
        warn("[Auto Upgrade Skill Tree] UpgradeConfig was not found.")
        return
    end

    if not UpgradeAction or not UpgradeAction:IsA("RemoteFunction") then
        warn("[Auto Upgrade Skill Tree] UpgradeAction RemoteFunction was not found.")
        return
    end

    local configSuccess, UpgradeConfig = pcall(require, UpgradeConfigModule)
    if not configSuccess or type(UpgradeConfig) ~= "table"
        or type(UpgradeConfig.Nodes) ~= "table"
        or type(UpgradeConfig.CanBuy) ~= "function"
        or type(UpgradeConfig.AllWeapons) ~= "function" then
        warn("[Auto Upgrade Skill Tree] UpgradeConfig is missing required data.")
        return
    end


    local AutoUpgrade = false
    local RequestBusy = false
    local ScanBusy = false
    local RetryAfter = 0
    local LastNoWorkNotice = false
    local LocallyPurchased = {}

    local function getOwnedUpgrades()
        local owned = {
            Core = true,
        }

        local rawUpgrades = LocalPlayer:GetAttribute("Upgrades")
        if typeof(rawUpgrades) == "string" and rawUpgrades ~= "" then
            local decodeSuccess, decoded = pcall(
                HttpService.JSONDecode,
                HttpService,
                rawUpgrades
            )

            if decodeSuccess and type(decoded) == "table" then
                for _, upgradeId in pairs(decoded) do
                    if type(upgradeId) == "string" then
                        owned[upgradeId] = true
                    end
                end
            end
        end

        for upgradeId in pairs(LocallyPurchased) do
            owned[upgradeId] = true
        end

        local allWeaponsSuccess, hasAllWeapons = pcall(UpgradeConfig.AllWeapons, owned)
        if allWeaponsSuccess and hasAllWeapons then
            owned.AllWeapons = true
        end

        return owned
    end

    local function getShards()
        local shards = LocalPlayer:GetAttribute("Shards")
        if typeof(shards) ~= "number" then
            return 0
        end
        return math.max(0, shards)
    end

    local function canBuyNode(owned, nodeId)
        local success, result = pcall(UpgradeConfig.CanBuy, owned, nodeId)
        return success and result == true
    end

    local function getTreeStatus()
        local owned = getOwnedUpgrades()
        local shards = getShards()
        local total = 0
        local ownedCount = 0
        local readyCount = 0
        local needShardsCount = 0
        local lockedCount = 0
        local allWeaponsOwned = owned.AllWeapons == true
        local weaponOwned = 0
        local weaponTotal = #(UpgradeConfig.WeaponIds or {})

        for _, weaponId in ipairs(UpgradeConfig.WeaponIds or {}) do
            if owned["W_" .. weaponId] then
                weaponOwned = weaponOwned + 1
            end
        end

        for _, node in ipairs(UpgradeConfig.Nodes) do
            if node.Id ~= "Core" and not node.Bonus then
                total = total + 1

                if owned[node.Id] then
                    ownedCount = ownedCount + 1
                elseif canBuyNode(owned, node.Id) then
                    if shards >= (tonumber(node.Cost) or 0) then
                        readyCount = readyCount + 1
                    else
                        needShardsCount = needShardsCount + 1
                    end
                else
                    lockedCount = lockedCount + 1
                end
            end
        end

        return {
            Owned = ownedCount,
            Total = total,
            Ready = readyCount,
            NeedShards = needShardsCount,
            Locked = lockedCount,
            WeaponOwned = weaponOwned,
            WeaponTotal = weaponTotal,
            AllWeapons = allWeaponsOwned,
            Shards = shards,
        }
    end

    local function checkSkillTree()
        local status = getTreeStatus()
        local bonusStatus = status.AllWeapons and "Unlocked" or string.format(
            "%d/%d weapons",
            status.WeaponOwned,
            status.WeaponTotal
        )

        local message = string.format(
            "Owned: %d/%d | Ready: %d | Need Shards: %d | Locked: %d | All Weapons: %s | Shards: %s",
            status.Owned,
            status.Total,
            status.Ready,
            status.NeedShards,
            status.Locked,
            bonusStatus,
            tostring(math.floor(status.Shards))
        )

        print("[Auto Upgrade Skill Tree] " .. message)
        notify("Skill Tree Check", message)
        return status
    end

    local function buyNode(node)
        if RequestBusy then
            return false, "Busy"
        end

        RequestBusy = true
        local requestSuccess, result = pcall(function()
            return UpgradeAction:InvokeServer("Buy", node.Id)
        end)
        RequestBusy = false

        if not requestSuccess then
            warn("[Auto Upgrade Skill Tree] Purchase request failed:", result)
            return false, "RequestError"
        end

        if type(result) == "table" and result.Ok == true then
            return true, result
        end

        if type(result) == "table" then
            return false, result.Reason or "Rejected"
        end

        return false, "InvalidResponse"
    end

    local function runAutoUpgrade()
        if not AutoUpgrade or ScanBusy or os.clock() < RetryAfter then
            return
        end

        ScanBusy = true
        local boughtCount = 0
        local stopReason = nil
        local budget = getShards()
        local maxPasses = #UpgradeConfig.Nodes

        for _ = 1, maxPasses do
            if not AutoUpgrade then
                break
            end

            local owned = getOwnedUpgrades()
            local actualShards = getShards()
            budget = math.min(budget, actualShards)

            local purchasedThisPass = false

            for _, node in ipairs(UpgradeConfig.Nodes) do
                if not AutoUpgrade then
                    break
                end

                if node.Id ~= "Core" and not node.Bonus and not owned[node.Id]
                    and canBuyNode(owned, node.Id) then
                    local cost = tonumber(node.Cost) or 0

                    if budget >= cost then
                        local success, resultOrReason = buyNode(node)

                        if success then
                            boughtCount = boughtCount + 1
                            budget = math.max(0, budget - cost)
                            owned[node.Id] = true
                            LocallyPurchased[node.Id] = true

                            local allWeaponsSuccess, hasAllWeapons = pcall(
                                UpgradeConfig.AllWeapons,
                                owned
                            )
                            if allWeaponsSuccess and hasAllWeapons then
                                owned.AllWeapons = true
                            end

                            purchasedThisPass = true
                            task.wait(0.3)
                            break
                        else
                            stopReason = resultOrReason
                            if stopReason == "NotEnoughShards" then
                                budget = 0
                            else
                                break
                            end
                        end
                    end
                end
            end

            if not purchasedThisPass then
                break
            end
        end

        ScanBusy = false

        if boughtCount > 0 then
            RetryAfter = os.clock() + 1
            LastNoWorkNotice = false
            notify("Skill Tree Upgraded", "Purchased " .. tostring(boughtCount) .. " upgrade(s).")
        elseif stopReason == "RequestError" or stopReason == "InvalidResponse" then
            RetryAfter = os.clock() + 5
        elseif stopReason and stopReason ~= "NotEnoughShards" and stopReason ~= "Busy" then
            RetryAfter = os.clock() + 3
        else
            local status = getTreeStatus()
            if status.Ready == 0 and not LastNoWorkNotice then
                LastNoWorkNotice = true
                if status.Owned >= status.Total then
                    notify("Skill Tree", "All purchasable upgrades are complete.")
                elseif status.NeedShards > 0 then
                    notify("Skill Tree", "Waiting for more Star Shards.")
                end
            elseif status.Ready > 0 then
                LastNoWorkNotice = false
            end
            RetryAfter = os.clock() + 2
        end
    end

    UpgradesTab:Toggle({
        Title = "Auto Upgrade Skill Tree",
        Desc = "Automatically buys available upgrades when you have enough Star Shards.",
        Value = false,
        Callback = function(value)
            AutoUpgrade = value
            RetryAfter = 0
            LastNoWorkNotice = false

            if value then
                notify("Auto Upgrade Skill Tree", "Enabled.")
                task.spawn(runAutoUpgrade)
            else
                notify("Auto Upgrade Skill Tree", "Disabled.")
            end
        end,
    })

    UpgradesTab:Button({
        Title = "Check Skill Tree",
        Desc = "Checks owned, unlocked, affordable, and locked upgrades.",
        Callback = function()
            checkSkillTree()
        end,
    })

    task.spawn(function()
        while task.wait(1) do
            if AutoUpgrade then
                runAutoUpgrade()
            end
        end
    end)
end

local ok_setupAutoUpgradeSkillTree, err_setupAutoUpgradeSkillTree = pcall(setupAutoUpgradeSkillTree)
if not ok_setupAutoUpgradeSkillTree then
    warn("[Destroy Planets for Powers!] Auto Upgrade Skill Tree initialization failed: " .. tostring(err_setupAutoUpgradeSkillTree))
end

local function setupAutoRankUp()
    local RebirthConfigModule = Shared:WaitForChild("RebirthConfig")
    local RebirthConfig = require(RebirthConfigModule)
    local RebirthAction = Remotes:WaitForChild("RebirthAction", 10)

    if not RebirthAction or not RebirthAction:IsA("RemoteFunction") then
        warn("[Auto Rank Up] RebirthAction RemoteFunction was not found.")
        return
    end

    if type(RebirthConfig.Power) ~= "table"
        or type(RebirthConfig.Next) ~= "function"
        or type(RebirthConfig.Of) ~= "function"
        or type(RebirthConfig.RankName) ~= "function" then
        warn("[Auto Rank Up] RebirthConfig is missing required data.")
        return
    end

    local Stats = LocalPlayer:WaitForChild("Stats", 30)
    local PowerStat = Stats and Stats:WaitForChild("Power", 30)

    if not PowerStat or not PowerStat:IsA("NumberValue") then
        warn("[Auto Rank Up] Stats.Power NumberValue was not found.")
        return
    end


    local AutoRankUp = false
    local RequestBusy = false
    local LastAttemptRank = nil
    local NextAttemptAt = 0
    local MaxRankNotified = false

    local function getCurrentRank()
        local success, rank = pcall(RebirthConfig.Of, LocalPlayer)
        if not success or type(rank) ~= "number" then
            return nil
        end

        return math.max(0, math.floor(rank))
    end

    local function tryRankUp()
        if not AutoRankUp or RequestBusy or os.clock() < NextAttemptAt then
            return
        end

        local currentRank = getCurrentRank()
        if currentRank == nil then
            return
        end

        if LastAttemptRank == currentRank then
            return
        end

        local nextRequirement
        local configSuccess, requirement = pcall(RebirthConfig.Next, currentRank)
        if configSuccess then
            nextRequirement = requirement
        end

        if type(nextRequirement) ~= "number" then
            if not MaxRankNotified then
                MaxRankNotified = true
                notify("Auto Rank Up", "You have reached the maximum rank.")
            end
            return
        end

        MaxRankNotified = false

        local currentPower = PowerStat.Value
        if type(currentPower) ~= "number" or currentPower < nextRequirement then
            return
        end

        RequestBusy = true
        local requestSuccess, result = pcall(function()
            return RebirthAction:InvokeServer("Rebirth")
        end)
        RequestBusy = false

        if requestSuccess and type(result) == "table" and result.Ok == true then
            LastAttemptRank = currentRank
            NextAttemptAt = 0

            local nextRankName = RebirthConfig.RankName(currentRank + 1)
            if type(nextRankName) ~= "string" or nextRankName == "" then
                nextRankName = "Rank " .. tostring(currentRank + 1)
            end

            notify("Rank Up Complete", "Reached " .. nextRankName .. ".")
        elseif requestSuccess and type(result) == "table" and result.Reason == "Max" then
            if not MaxRankNotified then
                MaxRankNotified = true
                notify("Auto Rank Up", "You have reached the maximum rank.")
            end
        else
            NextAttemptAt = os.clock() + 3
            if not requestSuccess then
                warn("[Auto Rank Up] Rebirth request failed:", result)
            end
        end
    end

    UpgradesTab:Toggle({
        Title = "Auto Rank Up",
        Desc = "Automatically ranks up whenever you meet the next Power requirement.",
        Value = false,
        Callback = function(value)
            AutoRankUp = value
            if value then
                LastAttemptRank = nil
                NextAttemptAt = 0
                MaxRankNotified = false
                notify("Auto Rank Up", "Enabled.")
            else
                notify("Auto Rank Up", "Disabled.")
            end
        end,
    })

    LocalPlayer:GetAttributeChangedSignal("Rebirths"):Connect(function()
        NextAttemptAt = 0
    end)

    task.spawn(function()
        while task.wait(0.75) do
            if AutoRankUp then
                tryRankUp()
            end
        end
    end)
end

local ok_setupAutoRankUp, err_setupAutoRankUp = pcall(setupAutoRankUp)
if not ok_setupAutoRankUp then
    warn("[Destroy Planets for Powers!] Auto Rank Up initialization failed: " .. tostring(err_setupAutoRankUp))
end

local function setupDailyRewards()
    local RewardConfigModule = Shared:WaitForChild("RewardConfig")
    local RewardAction = Remotes:WaitForChild("RewardAction")
    local RewardConfig = require(RewardConfigModule)

    if not RewardAction:IsA("RemoteFunction") then
        warn("[Daily Rewards] RewardAction is not a RemoteFunction.")
        return
    end


    local AutoClaimDaily = false
    local AutoClaimPlaytime = false

    local RequestBusy = false
    local DailyBusy = false
    local PlaytimeBusy = false
    local DailyClaimedThisReadyState = false

    local CurrentPlayStart = nil
    local LocallyClaimedPlaytime = {}

    local function invokeReward(action, rewardIndex)
        if RequestBusy then
            return nil
        end

        RequestBusy = true
        local success, result = pcall(function()
            if rewardIndex ~= nil then
                return RewardAction:InvokeServer(action, rewardIndex)
            end
            return RewardAction:InvokeServer(action)
        end)
        RequestBusy = false

        if not success then
            warn("[Daily Rewards] Reward request failed:", result)
            return nil
        end

        return result
    end

    local function isDailyReady()
        local dailyNext = LocalPlayer:GetAttribute("DailyNext")
        if typeof(dailyNext) ~= "number" then
            return false
        end

        return dailyNext == 0 or dailyNext <= workspace:GetServerTimeNow()
    end

    local function tryClaimDaily()
        if not AutoClaimDaily or DailyBusy then
            return
        end

        if not isDailyReady() then
            DailyClaimedThisReadyState = false
            return
        end

        if DailyClaimedThisReadyState then
            return
        end

        DailyBusy = true
        local result = invokeReward("Daily")

        if type(result) == "table" and result.Ok == true then
            DailyClaimedThisReadyState = true
            notify("Daily Gift", "Your daily gift was claimed.")
        elseif type(result) == "table" and result.Reason == "Already" then
            DailyClaimedThisReadyState = true
        end

        DailyBusy = false
    end

    local function getPlaytimeClaimedSet(playStart, serverNow)
        local claimed = {}
        local playCooldown = tonumber(RewardConfig.PlayCooldown) or 0

        if typeof(playStart) == "number" and playStart > 0
            and playStart + playCooldown <= serverNow then
            return claimed
        end

        local rawClaimed = LocalPlayer:GetAttribute("PlayClaimed")
        if typeof(rawClaimed) == "string" then
            local success, decoded = pcall(HttpService.JSONDecode, HttpService, rawClaimed)
            if success and type(decoded) == "table" then
                for _, rewardIndex in pairs(decoded) do
                    if type(rewardIndex) == "number" then
                        claimed[rewardIndex] = true
                    end
                end
            end
        end

        return claimed
    end

    local function getPendingPlaytimeRewards()
        local serverNow = workspace:GetServerTimeNow()
        local playStart = LocalPlayer:GetAttribute("PlayStart")

        if typeof(playStart) ~= "number" then
            playStart = nil
        end

        if CurrentPlayStart ~= playStart then
            CurrentPlayStart = playStart
            LocallyClaimedPlaytime = {}
        end

        local playCooldown = tonumber(RewardConfig.PlayCooldown) or 0
        local cooldownExpired = playStart ~= nil and playStart > 0
            and playStart + playCooldown <= serverNow

        local earnedSeconds = 0
        if not cooldownExpired then
            local playBase = LocalPlayer:GetAttribute("PlayBase")
            if typeof(playBase) ~= "number" then
                playBase = 0
            end

            local playStamp = LocalPlayer:GetAttribute("PlayStamp")
            if typeof(playStamp) ~= "number" then
                playStamp = nil
            end

            local elapsed = 0
            if playStamp ~= nil then
                elapsed = math.max(0, serverNow - playStamp)
            end

            local maxSeconds = tonumber(RewardConfig.MaxSeconds) or math.huge
            earnedSeconds = math.min(playBase + elapsed, maxSeconds)
        end

        local claimed = getPlaytimeClaimedSet(playStart, serverNow)
        local pending = {}

        for index, rewardInfo in ipairs(RewardConfig.Playtime or {}) do
            if rewardInfo.Seconds <= earnedSeconds
                and not claimed[index]
                and not LocallyClaimedPlaytime[index] then
                table.insert(pending, index)
            end
        end

        return pending
    end

    local function tryClaimPlaytimeRewards()
        if not AutoClaimPlaytime or PlaytimeBusy then
            return
        end

        PlaytimeBusy = true
        local pending = getPendingPlaytimeRewards()

        for position, rewardIndex in ipairs(pending) do
            if not AutoClaimPlaytime then
                break
            end

            local result = invokeReward("Play", rewardIndex)
            if type(result) == "table" and result.Ok == true then
                LocallyClaimedPlaytime[rewardIndex] = true
                notify("Playtime Reward", "Claimed reward " .. tostring(rewardIndex) .. ".")

                if type(result.Reward) == "table" and result.Reward.Kind == "Weapon" then
                    break
                end
            elseif type(result) == "table" and result.Reason == "Already" then
                LocallyClaimedPlaytime[rewardIndex] = true
            else
                task.wait(3)
                break
            end

            if position < #pending then
                task.wait((tonumber(RewardConfig.ClaimCooldown) or 0.25) + 0.05)
            end
        end

        PlaytimeBusy = false
    end

    RewardsTab:Toggle({
        Title = "Auto Claim Daily Gifts",
        Desc = "Automatically claims your daily gift when it becomes available.",
        Value = false,
        Callback = function(value)
            AutoClaimDaily = value
            if value then
                notify("Auto Daily Gifts", "Enabled.")
            else
                notify("Auto Daily Gifts", "Disabled.")
            end
        end,
    })

    RewardsTab:Toggle({
        Title = "Auto Claim Playtime Rewards",
        Desc = "Automatically claims each playtime reward when it is unlocked.",
        Value = false,
        Callback = function(value)
            AutoClaimPlaytime = value
            if value then
                notify("Auto Playtime Rewards", "Enabled.")
            else
                notify("Auto Playtime Rewards", "Disabled.")
            end
        end,
    })

    task.spawn(function()
        while task.wait(1) do
            if AutoClaimDaily then
                tryClaimDaily()
            end
        end
    end)

    task.spawn(function()
        while task.wait(1.5) do
            if AutoClaimPlaytime then
                tryClaimPlaytimeRewards()
            end
        end
    end)
end

local ok_setupDailyRewards, err_setupDailyRewards = pcall(setupDailyRewards)
if not ok_setupDailyRewards then
    warn("[Destroy Planets for Powers!] Daily Rewards initialization failed: " .. tostring(err_setupDailyRewards))
end

local function setupAchievementAutoClaim()
    local LOG_PREFIX = "[Achievement Auto Claim] "


    if not Shared then
        warn(LOG_PREFIX .. "ReplicatedStorage.Shared was not found.")
        return
    end

    local AchievementConfigModule = Shared:WaitForChild("AchievementConfig", 10)
    if not AchievementConfigModule then
        warn(LOG_PREFIX .. "AchievementConfig was not found.")
        return
    end

    local configLoaded, AchievementConfig = pcall(require, AchievementConfigModule)
    if not configLoaded or type(AchievementConfig) ~= "table" or type(AchievementConfig.All) ~= "table" then
        warn(LOG_PREFIX .. "Could not load AchievementConfig.All: " .. tostring(AchievementConfig))
        return
    end

    local AchievementClaim = Remotes and Remotes:WaitForChild("AchievementClaim", 10)
    if not AchievementClaim or not AchievementClaim:IsA("RemoteFunction") then
        warn(LOG_PREFIX .. "Remotes.AchievementClaim RemoteFunction was not found.")
        return
    end

    local State = {
        AutoClaimAchievements = false,
        ClaimBusy = false,
        LastClaimSignature = nil,
        NextClaimAttempt = 0,
    }

    local function decodeAchievementSet(attributeName)
        local raw = LocalPlayer:GetAttribute(attributeName)
        if type(raw) ~= "string" or raw == "" then
            return {}
        end

        local ok, decoded = pcall(function()
            return HttpService:JSONDecode(raw)
        end)
        if not ok or type(decoded) ~= "table" then
            return {}
        end

        local result = {}
        for _, achievementId in pairs(decoded) do
            if type(achievementId) == "string" then
                result[achievementId] = true
            end
        end
        return result
    end

    local function getPendingAchievements()
        local achieved = decodeAchievementSet("Achieved")
        local claimed = decodeAchievementSet("Claimed")
        local pending = {}

        for _, achievement in ipairs(AchievementConfig.All) do
            local id = type(achievement) == "table" and achievement.Id
            if type(id) == "string" and achieved[id] and not claimed[id] then
                table.insert(pending, id)
            end
        end

        table.sort(pending)
        return pending, table.concat(pending, "|")
    end

    local function tryClaimAchievements()
        if not State.AutoClaimAchievements or State.ClaimBusy then
            return
        end

        local pending, signature = getPendingAchievements()
        if #pending == 0 then
            State.LastClaimSignature = nil
            return
        end

        if signature == State.LastClaimSignature or os.clock() < State.NextClaimAttempt then
            return
        end

        State.ClaimBusy = true
        local callSucceeded, response = pcall(function()
            return AchievementClaim:InvokeServer("All")
        end)
        State.ClaimBusy = false

        if callSucceeded and type(response) == "table" and response.Ok == true then
            State.LastClaimSignature = signature
            State.NextClaimAttempt = 0
            local message = string.format("Claimed %d achievement reward(s).", #pending)
            print(LOG_PREFIX .. message)

            if WindUI.Notify then
                WindUI:Notify({
                    Title = "Auto Claim Achievements",
                    Content = message,
                    Duration = 3,
                })
            end
        else
            State.NextClaimAttempt = os.clock() + 5
            if not callSucceeded then
                warn(LOG_PREFIX .. "Claim request failed: " .. tostring(response))
            elseif type(response) == "table" then
                warn(LOG_PREFIX .. "The server did not confirm the claim: " .. tostring(response.Error or response.Message or "Unknown response"))
            end
        end
    end

    RewardsTab:Toggle({
        Title = "Auto Claim Achievements",
        Desc = "Automatically claims completed achievement rewards.",
        Value = false,
        Callback = function(value)
            State.AutoClaimAchievements = value == true
            if WindUI.Notify then
                WindUI:Notify({
                    Title = "Auto Claim Achievements",
                    Content = State.AutoClaimAchievements and "Enabled" or "Disabled",
                    Duration = 2,
                })
            end
        end,
    })

    task.spawn(function()
        while true do
            if State.AutoClaimAchievements then
                local ok, err = pcall(tryClaimAchievements)
                if not ok then
                    State.ClaimBusy = false
                    State.NextClaimAttempt = os.clock() + 5
                    warn(LOG_PREFIX .. tostring(err))
                end
            end
            task.wait(1.5)
        end
    end)
end

local ok_setupAchievementAutoClaim, err_setupAchievementAutoClaim = pcall(setupAchievementAutoClaim)
if not ok_setupAchievementAutoClaim then
    warn("[Destroy Planets for Powers!] Achievement Auto Claim initialization failed: " .. tostring(err_setupAchievementAutoClaim))
end
print("[Destroy Planets for Powers!] Loaded. Press RightControl to toggle the UI.")
