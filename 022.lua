--[[
    Pixel TD | Unified Automation Hub
    One WindUI window for match, inventory, mode, trait, and reward tools.
    Built from the supplied PixelTDClient decompiles and user-provided reward scripts.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer
local SharedRemoteFolder = ReplicatedStorage:FindFirstChild("PixelTDRemotes")

if type(_G.PixelTDUnifiedCleanup) == "function" then
    pcall(_G.PixelTDUnifiedCleanup)
end

local WindUILoaded, WindUI = pcall(function()
    return loadstring(game:HttpGet(
        "https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"
    ))()
end)

if not WindUILoaded or not WindUI then
    warn("[PixelTD Hub] Failed to load WindUI:", WindUI)
    return
end

local HubWindow = WindUI:CreateWindow({
    Title = "Pixel TD Hub",
    Author = "Unified Automation",
    Icon = "gamepad-2",
    Folder = "PixelTD_Unified",
    Theme = "Dark",
    Size = UDim2.fromOffset(390, 540),
    ToggleKey = Enum.KeyCode.RightShift,
})

local CleanupFunctions = {}
local function RegisterCleanup(callback)
    if type(callback) == "function" then
        table.insert(CleanupFunctions, callback)
    end
end

local function CleanupAll()
    for index = #CleanupFunctions, 1, -1 do
        pcall(CleanupFunctions[index])
        CleanupFunctions[index] = nil
    end
end

_G.PixelTDUnifiedCleanup = function()
    CleanupAll()
    if type(_G.PixelTDHudAutomationCleanup) == "function" then
        pcall(_G.PixelTDHudAutomationCleanup)
    end
end

if HubWindow.OnDestroy then
    pcall(function()
        HubWindow:OnDestroy(CleanupAll)
    end)
end

local function LoadClientState()
    local playerScripts = LocalPlayer:WaitForChild("PlayerScripts")
    local clientFolder = playerScripts:WaitForChild("PixelTDClient", 20)
    if not clientFolder then
        return nil, nil, "PixelTDClient folder was not found."
    end

    local clientModule = clientFolder:WaitForChild("ClientState", 15)
    if not clientModule or not clientModule:IsA("ModuleScript") then
        return nil, clientFolder, "ClientState module was not found."
    end

    local ok, state = pcall(require, clientModule)
    if not ok or type(state) ~= "table" then
        return nil, clientFolder, "ClientState could not be loaded: " .. tostring(state)
    end

    return state, clientFolder
end

local SharedState, SharedClientFolder, SharedStateError = LoadClientState()
if not SharedState then
    WindUI:Notify({
        Title = "Pixel TD Hub",
        Content = SharedStateError or "ClientState unavailable.",
        Icon = "x",
        Duration = 6,
    })
    return
end

local function EnsureClientModule(name)
    local module = SharedClientFolder:FindFirstChild(name)
    if module and module:IsA("ModuleScript") then
        local ok, result = pcall(require, module)
        if not ok then
            warn("[PixelTD Hub] " .. name .. " could not initialize:", result)
            return false
        end
        return true
    end
    return false
end

-- Ensure the game's own helpers are initialized before the tabs use them.
EnsureClientModule("Inventory")
EnsureClientModule("ModeSelect")
EnsureClientModule("QuickPlace")
EnsureClientModule("Hud")
EnsureClientModule("Screens")
EnsureClientModule("UnitManager")

local function HubNotify(title, content, icon, duration)
    pcall(function()
        WindUI:Notify({
            Title = title,
            Content = content,
            Icon = icon or "info",
            Duration = duration or 4,
        })
    end)
end



-- ================= MATCH AND HUD AUTOMATION =================
do
--[[
    Pixel TD | HUD Automation
    UI: WindUI
    Based on the uploaded QuickPlace, Hud, and Screens decompiles.

    Features:
      - Auto Place Equipped Units using State.startPlacing / State.canPlace / State.tryPlace
      - Auto Start and Auto Skip using the game's existing settings
      - Game Speed control using the game's speed rules and SetSetting remote
      - Auto Upgrade Placed Units using the game's autoUp priority system
      - Quick Place setting toggle
      - Auto Next after a verified victory screen
      - Auto Retry after a defeat screen
      - Confirmed manual Forfeit using State.confirmFirst / State.forfeit

    Notes:
      - This script uses the game's ClientState helpers. It does not invent
        RunAction payloads or send arbitrary placement/upgrade remotes.
      - Auto Place searches only positions accepted by the game's canPlace
        helper, then lets tryPlace perform its normal checks and RunAction.
      - Auto Next / Retry activate the game's existing end-screen buttons.
]]

--// Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Player = Players.LocalPlayer

-- Clean up a prior copy if this script is executed again.
if type(_G.PixelTDHudAutomationCleanup) == "function" then
    pcall(_G.PixelTDHudAutomationCleanup)
end

--// Find ClientState
local PlayerScripts = Player:WaitForChild("PlayerScripts")
local ClientFolder = PlayerScripts:WaitForChild("PixelTDClient", 15)

if not ClientFolder then
    warn("[PixelTD HUD] PixelTDClient folder was not found.")
    return
end

local ClientStateModule = ClientFolder:WaitForChild("ClientState", 15)

if not ClientStateModule or not ClientStateModule:IsA("ModuleScript") then
    warn("[PixelTD HUD] ClientState ModuleScript was not found.")
    return
end

local StateLoaded, State = pcall(require, ClientStateModule)
if not StateLoaded or type(State) ~= "table" then
    warn("[PixelTD HUD] ClientState could not be loaded: " .. tostring(State))
    return
end

-- The source separates QuickPlace, Hud, and Screens into client modules.
-- Requiring them is safe when already loaded because require is cached.
local function EnsureClientModule(name)
    local module = ClientFolder:FindFirstChild(name)
    if module and module:IsA("ModuleScript") then
        local ok, result = pcall(require, module)
        if not ok then
            warn("[PixelTD HUD] " .. name .. " failed to initialize: " .. tostring(result))
            return false
        end
        return true
    end
    return false
end

EnsureClientModule("QuickPlace")
EnsureClientModule("Hud")
EnsureClientModule("Screens")

local G = State.G
local Config = State.Config or {}
local Towers = State.Towers or {}
local RuntimeActive = true

if type(State.Data) ~= "table" or type(G) ~= "table" then
    warn("[PixelTD HUD] ClientState.Data or ClientState.G is unavailable.")
    return
end

--// Helpers
local function Notify(title, content, icon)
    pcall(function()
        WindUI:Notify({
            Title = title,
            Content = content,
            Icon = icon or "info",
            Duration = 4
        })
    end)
end


local function IsPlaying()
    return G.state == "playing" and not G.tutorial and not G.testMode
end

local function Allowed(action, ...)
    if type(State.allowed) ~= "function" then
        return false
    end

    local ok, result = pcall(State.allowed, action, ...)
    return ok and result == true
end

local function FindRemote(remoteName)
    -- Build this list without nil holes: ipairs stops at the first nil slot.
    local roots = {}
    if State.Remotes then
        table.insert(roots, State.Remotes)
    end

    local pixelRemotes = ReplicatedStorage:FindFirstChild("PixelTDRemotes")
    if pixelRemotes then
        table.insert(roots, pixelRemotes)
    end

    local fallbackRemotes = ReplicatedStorage:FindFirstChild("Remotes")
    if fallbackRemotes then
        table.insert(roots, fallbackRemotes)
    end

    for _, root in ipairs(roots) do
        if root then
            local ok, remote = pcall(function()
                return root:FindFirstChild(remoteName)
            end)

            if ok and remote then
                return remote
            end
        end
    end

    return nil
end

local function SendSetting(key, value)
    local remote = FindRemote("SetSetting")
    if not remote then
        return false, "SetSetting remote was not found"
    end

    local ok, err = pcall(function()
        remote:FireServer(key, value)
    end)

    return ok, err
end

local function EnsureSettings()
    if type(State.Data.settings) ~= "table" then
        State.Data.settings = {}
    end
    return State.Data.settings
end

local function GetQuickPlaceEnabled()
    if type(State.quickPlaceOn) == "function" then
        local ok, value = pcall(State.quickPlaceOn)
        if ok then
            return value == true
        end
    end

    return EnsureSettings().quickPlace ~= false
end

local function SetQuickPlaceEnabled(value)
    value = value == true

    if type(State.setQuickPlace) == "function" then
        local ok, err = pcall(State.setQuickPlace, value)
        if ok then
            return true
        end
        warn("[PixelTD HUD] setQuickPlace failed: " .. tostring(err))
    end

    EnsureSettings().quickPlace = value
    local g = G
    if value then
        g.pendingX = nil
        g.pendingY = nil
    end

    return SendSetting("quickPlace", value)
end

local function ApplyBuiltInSetting(settingName, value, helperName, permission)
    value = value == true

    -- Disabling a saved preference should remain possible from the lobby or
    -- after a mode change. Enabling still follows the game's in-match gates.
    if value then
        if not IsPlaying() then
            Notify("Match Required", "Enable this setting while a match is active.", "alert-circle")
            return false
        end

        if G.runVariant == "pvp" then
            Notify("Unavailable", "This setting is not available in PvP.", "lock")
            return false
        end

        if permission and not Allowed(permission) then
            Notify("Unavailable", "The game currently does not allow this setting.", "lock")
            return false
        end
    end

    if type(State[helperName]) == "function" then
        local ok, err = pcall(State[helperName], value)
        if ok then
            return true
        end
        warn("[PixelTD HUD] " .. helperName .. " failed: " .. tostring(err))
    end

    EnsureSettings()[settingName] = value
    local ok, err = SendSetting(settingName, value)
    if not ok then
        Notify("Setting Error", tostring(err), "alert-circle")
        return false
    end

    return true
end

local function GetMaxGameSpeed()
    local maximum = tonumber(Config.MaxGameSpeed) or 1

    if State.money and type(State.money.maxSpeed) == "function" then
        local ok, value = pcall(State.money.maxSpeed)
        if ok and tonumber(value) then
            maximum = tonumber(value)
        end
    end

    return math.max(1, math.floor(maximum))
end

local function SetGameSpeed(requestedSpeed)
    local speed = tonumber(requestedSpeed)
    if not speed then
        Notify("Invalid Speed", "Choose a valid game speed.", "alert-circle")
        return false
    end

    if G.runVariant == "pvp" then
        Notify("Unavailable", "Game speed cannot be changed in PvP.", "lock")
        return false
    end

    if not IsPlaying() then
        Notify("Match Required", "Start a match before changing live game speed.", "alert-circle")
        return false
    end

    if not Allowed("speed") then
        Notify("Unavailable", "The game currently does not allow speed changes.", "lock")
        return false
    end

    local maximum = GetMaxGameSpeed()
    speed = math.clamp(math.floor(speed), 1, maximum)

    G.speed = speed

    if State.speedButton then
        pcall(function()
            State.speedButton.Text = "x" .. tostring(speed)
        end)
    end

    if State.squad and type(State.squadSend) == "function" then
        pcall(State.squadSend, "speed", speed)
    end

    EnsureSettings().gameSpeed = speed
    local sent, sendError = SendSetting("gameSpeed", speed)

    if not sent then
        Notify("Speed Applied Locally", "Game speed set to x" .. speed .. ". Setting sync unavailable: " .. tostring(sendError), "alert-circle")
        return false
    end

    Notify("Game Speed", "Changed to x" .. tostring(speed) .. ".", "zap")
    return true
end

--// Auto-upgrade manager
local AutoUpgradeEnabled = false
local AutoUpgradePriority = 1
local ManagedAutoUp = {}
local AutoUpgradeWorkerRunning = false

local function IsAutoUpgradeEligible(tower)
    return type(tower) == "table"
        and tower.id ~= nil
        and tower.def ~= nil
        and not tower.remote
        and not tower.subtower
        and not (tower.def and tower.def.selfUpgrade)
end

local function RestoreManagedAutoUpgrades()
    for tower, record in pairs(ManagedAutoUp) do
        if type(tower) == "table" and tower.autoUp == record.applied then
            tower.autoUp = record.original
        end
    end
    table.clear(ManagedAutoUp)
end

local function ApplyAutoUpgradeToTower(tower)
    if not IsAutoUpgradeEligible(tower) then
        return
    end

    local record = ManagedAutoUp[tower]
    if record then
        -- Stop managing this tower if the player changed its priority manually.
        if tower.autoUp ~= record.applied then
            ManagedAutoUp[tower] = nil
            return
        end

        if record.applied ~= AutoUpgradePriority then
            tower.autoUp = AutoUpgradePriority
            record.applied = AutoUpgradePriority
        end
        return
    end

    -- Preserve any priority already assigned through the game's own UI.
    if tower.autoUp == nil then
        tower.autoUp = AutoUpgradePriority
        ManagedAutoUp[tower] = {
            original = nil,
            applied = AutoUpgradePriority
        }
    end
end

local function StartAutoUpgradeWatcher()
    if AutoUpgradeWorkerRunning then
        return
    end

    AutoUpgradeWorkerRunning = true
    task.spawn(function()
        while RuntimeActive do
            if AutoUpgradeEnabled
                and G.state == "playing"
                and not G.tutorial
                and type(G.towers) == "table" then
                for _, tower in ipairs(G.towers) do
                    ApplyAutoUpgradeToTower(tower)
                end
            end
            task.wait(0.35)
        end
        AutoUpgradeWorkerRunning = false
    end)
end

local function SetAutoUpgradeEnabled(value)
    AutoUpgradeEnabled = value == true

    if AutoUpgradeEnabled then
        StartAutoUpgradeWatcher()
        Notify(
            "Auto Upgrade Enabled",
            "The game's native autoUp system will upgrade eligible placed units when funds and permissions allow.",
            "trending-up"
        )
    else
        RestoreManagedAutoUpgrades()
        Notify("Auto Upgrade Disabled", "Priorities assigned by this script were cleared.", "pause")
    end
end

local function SetAutoUpgradePriority(value)
    local priority = tonumber(value)
    if not priority then
        return
    end

    AutoUpgradePriority = math.clamp(math.floor(priority), 1, 6)

    for tower, record in pairs(ManagedAutoUp) do
        if type(tower) == "table" and tower.autoUp == record.applied then
            tower.autoUp = AutoUpgradePriority
            record.applied = AutoUpgradePriority
        else
            ManagedAutoUp[tower] = nil
        end
    end
end

--// Auto placement
local AutoPlacementRunning = false

local function GetLoadoutUnitIds()
    if type(State.ownedLoadout) ~= "function" then
        return {}, "ownedLoadout helper is unavailable"
    end

    local ok, loadout = pcall(State.ownedLoadout)
    if not ok or type(loadout) ~= "table" then
        return {}, "Could not read the equipped loadout"
    end

    local ids = {}
    for _, entry in ipairs(loadout) do
        local id

        if type(entry) == "string" then
            id = entry
        elseif type(entry) == "table" then
            id = entry.id or entry.unit or entry.tower or entry[1]
        end

        if type(id) == "string" and Towers[id] then
            table.insert(ids, id)
        end
    end

    return ids
end

local function GetPlacementCandidate(unitId)
    if type(State.canPlace) ~= "function" then
        return nil
    end

    local towerDef = Towers[unitId]
    local stats = towerDef and towerDef.stats
    if type(stats) ~= "table" then
        return nil
    end

    local width = tonumber(State.VW) or 480
    local candidates = {}
    local pathDistance = State.distToPath
    local pathHalfWidth = tonumber(Config.PathHalfWidth) or 0
    local range = tonumber(stats.range) or 0

    -- These bounds match the game's own canPlace() function.
    for x = 16, math.floor(width - 16), 10 do
        for y = 40, 216, 10 do
            local placeOK, canPlace = pcall(State.canPlace, x, y, true)
            if placeOK and canPlace == true then
                local hillOK = true

                if stats.requiresHill then
                    if type(State.isOnHill) == "function" then
                        local ok, onHill = pcall(State.isOnHill, x, y)
                        hillOK = ok and onHill == true
                    else
                        hillOK = false
                    end
                end

                if hillOK then
                    local distance = math.huge

                    if type(pathDistance) == "function" then
                        local ok, value = pcall(pathDistance, x, y)
                        if ok and tonumber(value) then
                            distance = tonumber(value)
                        end
                    end

                    -- Prefer legal positions near the route and within range
                    -- when the unit definition exposes a range value.
                    local score = distance
                    if distance == math.huge then
                        score = (x - width / 2) ^ 2 + (y - 135) ^ 2
                    else
                        score = distance
                        if range > 0 and distance > range then
                            score = score + (distance - range) * 4
                        end
                        if distance < pathHalfWidth + 7 then
                            score = score + 100000
                        end
                    end

                    table.insert(candidates, {
                        x = x,
                        y = y,
                        score = score
                    })
                end
            end
        end
    end

    table.sort(candidates, function(a, b)
        return a.score < b.score
    end)

    if candidates[1] then
        return candidates[1]
    end

    return nil
end

local function AutoPlaceEquippedUnits()
    if AutoPlacementRunning then
        Notify("Auto Place", "Placement is already running.", "alert-circle")
        return
    end

    if not IsPlaying() then
        Notify("Auto Place", "Start a match before placing units.", "alert-circle")
        return
    end

    if type(State.startPlacing) ~= "function"
        or type(State.tryPlace) ~= "function"
        or type(State.canPlace) ~= "function" then
        Notify(
            "Auto Place Unavailable",
            "HUD placement helpers are not initialized. Make sure the game's Hud module has loaded.",
            "alert-circle"
        )
        return
    end

    local unitIds, loadoutError = GetLoadoutUnitIds()
    if #unitIds == 0 then
        Notify("Auto Place", loadoutError or "No equipped units were found.", "alert-circle")
        return
    end

    AutoPlacementRunning = true
    task.spawn(function()
        local placed = 0
        local skipped = 0
        local reason = nil

        for _, unitId in ipairs(unitIds) do
            if not AutoPlacementRunning then
                reason = "Cancelled by user."
                break
            end

            if G.state ~= "playing" or G.tutorial or G.testMode then
                reason = "Match ended or placement became unavailable."
                break
            end

            local candidate = GetPlacementCandidate(unitId)
            if not candidate then
                skipped += 1
                task.wait(0.1)
                continue
            end

            local oldTowerCount = type(G.towers) == "table" and #G.towers or 0

            local startOK, startError = pcall(State.startPlacing, unitId)
            if not startOK or G.placing ~= unitId then
                skipped += 1
                if not startOK then
                    warn("[PixelTD HUD] startPlacing failed for " .. unitId .. ": " .. tostring(startError))
                end
                pcall(function()
                    if type(State.cancelPlacing) == "function" then
                        State.cancelPlacing()
                    end
                end)
                task.wait(0.1)
                continue
            end

            local placeOK, placeError = pcall(State.tryPlace, candidate.x, candidate.y)
            local newTowerCount = type(G.towers) == "table" and #G.towers or oldTowerCount

            if placeOK and newTowerCount > oldTowerCount then
                placed += 1
            else
                skipped += 1
                if not placeOK then
                    warn("[PixelTD HUD] tryPlace failed for " .. unitId .. ": " .. tostring(placeError))
                end
                pcall(function()
                    if type(State.cancelPlacing) == "function" then
                        State.cancelPlacing()
                    end
                end)
            end

            task.wait(0.18)
        end

        AutoPlacementRunning = false

        Notify(
            "Auto Place Finished",
            string.format(
                "Placed: %d | Skipped: %d%s",
                placed,
                skipped,
                reason and ("\n" .. reason) or ""
            ),
            placed > 0 and "check-circle" or "info"
        )
    end)
end

local function CancelAutoPlacement()
    local wasRunning = AutoPlacementRunning
    AutoPlacementRunning = false
    if wasRunning and type(State.cancelPlacing) == "function" then
        pcall(State.cancelPlacing)
    end
end

--// Automatic end-screen progression
local AutoNextEnabled = false
local AutoRetryEnabled = false
local AutoNextDelay = 3
local AutoRetryDelay = 3
local AutoEndWorkerRunning = false
local LastAutoNextKey = nil
local LastAutoRetryKey = nil

local function GetRunKey()
    return table.concat({
        tostring(G.runMode),
        tostring(G.runMap),
        tostring(G.runAct),
        tostring(G.runVariant),
        tostring(G.state)
    }, "|")
end

local function ActivateEndButton(buttonName)
    local button = State[buttonName]
    if not button then
        return false, buttonName .. " is unavailable"
    end

    local ok, visible = pcall(function()
        return button.Visible
    end)

    if not ok or not visible then
        return false, buttonName .. " is not visible"
    end

    local activated, err = pcall(function()
        button:Activate()
    end)

    return activated, err
end

local function StartAutoEndWatcher()
    if AutoEndWorkerRunning then
        return
    end

    AutoEndWorkerRunning = true
    task.spawn(function()
        while RuntimeActive do
            if not AutoNextEnabled and not AutoRetryEnabled then
                task.wait(0.2)
                continue
            end
            local stateName = G.state
            local runKey = GetRunKey()

            -- Reset the one-shot guard between runs so the same stage can be
            -- advanced/retried again on a later attempt.
            if stateName ~= "won" then
                LastAutoNextKey = nil
            end
            if stateName ~= "lost" then
                LastAutoRetryKey = nil
            end

            if stateName == "won" and AutoNextEnabled then
                if LastAutoNextKey ~= runKey then
                    task.wait(AutoNextDelay)

                    if AutoNextEnabled
                        and G.state == "won"
                        and GetRunKey() == runKey then
                        local ok, err = ActivateEndButton("nextButton")
                        if ok then
                            LastAutoNextKey = runKey
                            Notify("Auto Next", "Activated the game's Next button.", "skip-forward")
                        elseif err then
                            warn("[PixelTD HUD] Auto Next: " .. tostring(err))
                        end
                    end
                end
            elseif stateName == "lost" and AutoRetryEnabled then
                if LastAutoRetryKey ~= runKey then
                    task.wait(AutoRetryDelay)

                    if AutoRetryEnabled
                        and G.state == "lost"
                        and GetRunKey() == runKey then
                        local ok, err = ActivateEndButton("retryButton")
                        if ok then
                            LastAutoRetryKey = runKey
                            Notify("Auto Retry", "Activated the game's Retry button.", "refresh-cw")
                        elseif err then
                            warn("[PixelTD HUD] Auto Retry: " .. tostring(err))
                        end
                    end
                end
            else
                task.wait(0.2)
            end

            task.wait(0.15)
        end

        AutoEndWorkerRunning = false
    end)
end

--// Forfeit with the game's own confirmation modal
local function ConfirmForfeit()
    if not IsPlaying() then
        Notify("Forfeit", "There is no active match to forfeit.", "alert-circle")
        return
    end

    if type(State.confirmFirst) ~= "function" then
        Notify("Forfeit Unavailable", "The game's confirmation helper is not loaded.", "alert-circle")
        return
    end

    local message
    if G.runVariant == "pvp" then
        message = "Are you sure? Forfeiting loses the PvP match."
    elseif G.runVariant == "infinite" then
        message = "Are you sure you want to do this? This action will immediately end the game."
    else
        message = "Are you sure you want to do this? This action will immediately end the game with no reward."
    end

    local ok, err = pcall(function()
        State.confirmFirst("forfeit", message, function()
            if G.state ~= "playing" then
                return
            end

            -- Match the game's own HUD behavior for squad votes.
            if State.squad and type(State.squadSend) == "function" then
                State.squadSend("vote", "forfeit")
            elseif type(State.forfeit) == "function" then
                State.forfeit()
            end
        end)
    end)

    if not ok then
        Notify("Forfeit Error", tostring(err), "alert-circle")
    end
end

--// WindUI window
local Window = HubWindow


local MainTab = Window:Tab({
    Title = "Match",
    Icon = "bot"
})

local PlacementTab = Window:Tab({
    Title = "Placement",
    Icon = "map-pin"
})

local SettingsTab = Window:Tab({
    Title = "Match Info",
    Icon = "settings"
})

--// Match flow controls
local MatchSection = MainTab:Section({
    Title = "Match Flow",
    Opened = true
})

local AutoStartToggle
AutoStartToggle = MatchSection:Toggle({
    Title = "Auto Start",
    Desc = "Use the game's built-in auto-start setting for the opening wave.",
    Value = EnsureSettings().autoStart == true,
    Callback = function(value)
        if value then
            local ok = ApplyBuiltInSetting("autoStart", true, "setAutoStart", "autostart")
            if not ok then
                task.defer(function()
                    pcall(function()
                        AutoStartToggle:Set(false)
                    end)
                end)
            end
        else
            ApplyBuiltInSetting("autoStart", false, "setAutoStart", nil)
        end
    end
})

local AutoSkipToggle
AutoSkipToggle = MatchSection:Toggle({
    Title = "Auto Skip",
    Desc = "Use the game's built-in early-wave skip setting.",
    Value = EnsureSettings().autoSkip == true,
    Callback = function(value)
        if value then
            local ok = ApplyBuiltInSetting("autoSkip", true, "setAutoSkip", "autoskip")
            if not ok then
                task.defer(function()
                    pcall(function()
                        AutoSkipToggle:Set(false)
                    end)
                end)
            end
        else
            ApplyBuiltInSetting("autoSkip", false, "setAutoSkip", nil)
        end
    end
})

MatchSection:Toggle({
    Title = "Quick Place",
    Desc = "Toggle the game's native quick-placement preference.",
    Value = GetQuickPlaceEnabled(),
    Callback = function(value)
        local ok, err = SetQuickPlaceEnabled(value)
        if ok then
            Notify("Quick Place", value and "Enabled." or "Disabled.", "check-circle")
        else
            Notify("Quick Place Error", tostring(err), "alert-circle")
        end
    end
})

MatchSection:Toggle({
    Title = "Auto Next",
    Desc = "After a victory, activate the game's Next button when it is available.",
    Value = false,
    Callback = function(value)
        AutoNextEnabled = value == true
        if AutoNextEnabled then
            StartAutoEndWatcher()
        end
        Notify("Auto Next", AutoNextEnabled and "Enabled." or "Disabled.", AutoNextEnabled and "skip-forward" or "pause")
    end
})

MatchSection:Toggle({
    Title = "Auto Retry",
    Desc = "After a defeat, activate the game's Retry button when it is available.",
    Value = false,
    Callback = function(value)
        AutoRetryEnabled = value == true
        if AutoRetryEnabled then
            StartAutoEndWatcher()
        end
        Notify("Auto Retry", AutoRetryEnabled and "Enabled." or "Disabled.", AutoRetryEnabled and "refresh-cw" or "pause")
    end
})

MatchSection:Dropdown({
    Title = "Auto Next Delay",
    Desc = "Wait this long after the victory screen appears.",
    Values = {"0 seconds", "2 seconds", "3 seconds", "5 seconds", "10 seconds"},
    Value = "3 seconds",
    Callback = function(value)
        AutoNextDelay = tonumber(tostring(value):match("%d+")) or 3
    end
})

MatchSection:Dropdown({
    Title = "Auto Retry Delay",
    Desc = "Wait this long after the defeat screen appears.",
    Values = {"0 seconds", "2 seconds", "3 seconds", "5 seconds", "10 seconds"},
    Value = "3 seconds",
    Callback = function(value)
        AutoRetryDelay = tonumber(tostring(value):match("%d+")) or 3
    end
})

--// Game speed
local SpeedSection = MainTab:Section({
    Title = "Game Speed",
    Opened = true
})

local function GetSpeedOptions()
    local options = {}
    local maximum = GetMaxGameSpeed()
    for speed = 1, maximum do
        table.insert(options, "x" .. tostring(speed))
    end
    return options
end

local speedNow = tonumber(G.speed) or tonumber(EnsureSettings().gameSpeed) or 1
local SpeedDropdown = SpeedSection:Dropdown({
    Title = "Select Speed",
    Desc = "Choose a speed allowed by the current game mode.",
    Values = GetSpeedOptions(),
    Value = "x" .. tostring(math.clamp(math.floor(speedNow), 1, GetMaxGameSpeed())),
    Callback = function(value)
        local speed = tonumber(tostring(value):match("%d+"))
        if speed then
            SetGameSpeed(speed)
        end
    end
})

SpeedSection:Button({
    Title = "Refresh Speed Options",
    Icon = "refresh-cw",
    Callback = function()
        local options = GetSpeedOptions()
        pcall(function()
            SpeedDropdown:Refresh(options)
        end)
        Notify("Game Speed", "Available speed options refreshed.", "check-circle")
    end
})

--// Upgrade units
local UpgradeSection = MainTab:Section({
    Title = "Upgrade Units",
    Opened = true
})

UpgradeSection:Dropdown({
    Title = "Auto Upgrade Priority",
    Desc = "Lower numbers are upgraded first. Equal priorities use the game's next-upgrade cost ordering.",
    Values = {"1", "2", "3", "4", "5", "6"},
    Value = "1",
    Callback = function(value)
        SetAutoUpgradePriority(value)
    end
})

local AutoUpgradeToggle
AutoUpgradeToggle = UpgradeSection:Toggle({
    Title = "Auto Upgrade Placed Units",
    Desc = "Assign the selected priority to eligible placed units. The game's native upgrade loop handles cash and permission checks.",
    Value = false,
    Callback = function(value)
        SetAutoUpgradeEnabled(value)
    end
})

UpgradeSection:Button({
    Title = "Clear Script Auto-Upgrade",
    Icon = "eraser",
    Callback = function()
        SetAutoUpgradeEnabled(false)
        pcall(function()
            AutoUpgradeToggle:Set(false)
        end)
    end
})

--// Forfeit
local ForfeitSection = MainTab:Section({
    Title = "Manual Controls",
    Opened = true
})

ForfeitSection:Button({
    Title = "Forfeit Match",
    Desc = "Opens the game's confirmation dialog. In squads, it sends the normal forfeit vote.",
    Icon = "flag",
    Callback = ConfirmForfeit
})

ForfeitSection:Button({
    Title = "Press Skip Now",
    Desc = "Use the game's native skip handler once.",
    Icon = "skip-forward",
    Callback = function()
        if type(State.pressSkip) ~= "function" then
            Notify("Skip Unavailable", "The game's pressSkip helper is not loaded.", "alert-circle")
            return
        end
        local ok, err = pcall(State.pressSkip)
        if not ok then
            Notify("Skip Error", tostring(err), "alert-circle")
        end
    end
})

--// Placement controls
local PlacementSection = PlacementTab:Section({
    Title = "Auto Place Units",
    Opened = true
})

PlacementSection:Button({
    Title = "Auto Place Equipped Loadout",
    Desc = "Place each equipped unit at a valid position found with the game's own placement validator.",
    Icon = "map-pin",
    Callback = AutoPlaceEquippedUnits
})

PlacementSection:Button({
    Title = "Cancel Auto Placement",
    Icon = "x-circle",
    Callback = function()
        CancelAutoPlacement()
        Notify("Auto Place", "Placement stopped.", "pause")
    end
})

PlacementSection:Paragraph({
    Title = "Placement Rules",
    Desc = "The placement search checks the game's legal placement zones, route clearance, gate clearance, tower spacing, placement limits, available cash, and hill-only requirement when the helper is available. The native tryPlace function performs the final placement checks."
})

--// Settings / diagnostics
local DiagnosticsSection = SettingsTab:Section({
    Title = "Runtime Status",
    Opened = true
})

DiagnosticsSection:Paragraph({
    Title = "Loaded Helpers",
    Desc = string.format(
        "startPlacing: %s | tryPlace: %s | canPlace: %s\nsetAutoStart: %s | setAutoSkip: %s | setQuickPlace: %s\nnextButton: %s | retryButton: %s | forfeit: %s",
        type(State.startPlacing) == "function" and "OK" or "Missing",
        type(State.tryPlace) == "function" and "OK" or "Missing",
        type(State.canPlace) == "function" and "OK" or "Missing",
        type(State.setAutoStart) == "function" and "OK" or "Fallback",
        type(State.setAutoSkip) == "function" and "OK" or "Fallback",
        type(State.setQuickPlace) == "function" and "OK" or "Fallback",
        State.nextButton and "OK" or "Missing",
        State.retryButton and "OK" or "Missing",
        type(State.forfeit) == "function" and "OK" or "Missing"
    )
})

DiagnosticsSection:Button({
    Title = "Refresh Runtime Status",
    Icon = "refresh-cw",
    Callback = function()
        local desc = string.format(
            "Game state: %s | Wave: %s\nAuto upgrade: %s | Auto next: %s | Auto retry: %s\nQuick Place: %s",
            tostring(G.state),
            tostring(G.wave or 0),
            tostring(AutoUpgradeEnabled),
            tostring(AutoNextEnabled),
            tostring(AutoRetryEnabled),
            tostring(GetQuickPlaceEnabled())
        )
        Notify("Pixel TD Status", desc, "activity")
    end
})

SettingsTab:Paragraph({
    Title = "Source-Based Behavior",
    Desc = "Auto Start, Auto Skip, Game Speed, Quick Place, auto-upgrade priorities, forfeit confirmation, and Next/Retry controls follow functions and state fields found in the supplied QuickPlace/Hud/Screens decompile."
})

--// Shutdown cleanup
local function Cleanup()
    RuntimeActive = false
    CancelAutoPlacement()
    AutoUpgradeEnabled = false
    RestoreManagedAutoUpgrades()
    AutoNextEnabled = false
    AutoRetryEnabled = false

    if _G.PixelTDHudAutomationCleanup == Cleanup then
        _G.PixelTDHudAutomationCleanup = nil
    end
end

_G.PixelTDHudAutomationCleanup = Cleanup

RegisterCleanup(Cleanup)
end


-- ================= INVENTORY AUTOMATION =================
do
--[[
    Pixel TD | Inventory Automation
    UI: WindUI
    Based on the uploaded PixelTDClient.Inventory decompile.

    Included:
      - Auto Evolve Units
      - Auto Equip Best
      - Unequip All (two-click confirmation)
      - Multi-select unit selling
      - Auto Sell selected entries (two-click confirmation for protected units)

    Team selection is intentionally not included:
    the supplied Inventory decompile contains no team data or team remote.
]]

--// Services
local Players = game:GetService("Players")
local Player = Players.LocalPlayer

--// ClientState
local PlayerScripts = Player:WaitForChild("PlayerScripts")
local ClientFolder = PlayerScripts:WaitForChild("PixelTDClient", 15)

if not ClientFolder then
    warn("[PixelTD Inventory] PixelTDClient was not found.")
    return
end

local ClientModule = ClientFolder:WaitForChild("ClientState", 15)

if not ClientModule then
    warn("[PixelTD Inventory] ClientState was not found.")
    return
end

local StateLoaded, State = pcall(require, ClientModule)

if not StateLoaded or type(State) ~= "table" then
    warn("[PixelTD Inventory] ClientState could not be loaded.")
    return
end

local Config = State.Config
local Towers = State.Towers

-- This game build exposes remotes in ReplicatedStorage.PixelTDRemotes.
-- The Inventory module's ClientState wrapper may not expose State.Remotes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RemoteFolder = ReplicatedStorage:FindFirstChild("PixelTDRemotes")
    or ReplicatedStorage:WaitForChild("PixelTDRemotes", 8)

local function ResolveRemote(name)
    local clientRemotes = State.Remotes

    if type(clientRemotes) == "table" then
        local remote = clientRemotes[name]
        if remote then
            return remote
        end
    elseif typeof(clientRemotes) == "Instance" then
        local remote = clientRemotes:FindFirstChild(name)
        if remote then
            return remote
        end
    end

    if RemoteFolder then
        return RemoteFolder:FindFirstChild(name)
    end

    return nil
end

local EvolveRemote = ResolveRemote("Evolve")
local SellUnitsRemote = ResolveRemote("SellUnits")
local SetEquippedRemote = ResolveRemote("SetEquipped")

-- Check the callable member used by the decompiled game client.
local function SupportsInvokeServer(remote)
    if remote == nil then
        return false
    end

    local ok, method = pcall(function()
        return remote.InvokeServer
    end)

    return ok and type(method) == "function"
end

local function SupportsFireServer(remote)
    if remote == nil then
        return false
    end

    local ok, method = pcall(function()
        return remote.FireServer
    end)

    return ok and type(method) == "function"
end

-- Only block startup for shared ClientState APIs. Remote access is resolved
-- independently from State.Remotes or ReplicatedStorage.PixelTDRemotes.
local CoreChecks = {
    {"State.Data", type(State.Data) == "table"},
    {"State.Config", type(Config) == "table"},
    {"State.Towers", type(Towers) == "table"},
    {"State.ownedEntries", type(State.ownedEntries) == "function"},
    {"State.adoptData", type(State.adoptData) == "function"}
}

local MissingCore = {}

for _, check in ipairs(CoreChecks) do
    if not check[2] then
        table.insert(MissingCore, check[1])
    end
end

if #MissingCore > 0 then
    warn(
        "[PixelTD Inventory] ClientState is missing: "
        .. table.concat(MissingCore, ", ")
    )
    return
end

local CanEvolve = SupportsInvokeServer(EvolveRemote)
local CanSell = SupportsInvokeServer(SellUnitsRemote)
local CanUnequip = type(State.setEquipped) == "function"

-- SetEquipped is detected for diagnostics, but its complete argument contract
-- is not inferred from a single observed call. Unequip uses the game's
-- State.setEquipped wrapper when available rather than guessing extra args.
local HasSetEquippedRemote = SupportsFireServer(SetEquippedRemote)

if not CanEvolve then
    warn("[PixelTD Inventory] Evolve remote is unavailable; Auto Evolve will be disabled.")
end

if not CanSell then
    warn("[PixelTD Inventory] SellUnits remote is unavailable; Auto Sell will be disabled.")
end

if not CanUnequip then
    if HasSetEquippedRemote then
        warn("[PixelTD Inventory] SetEquipped RemoteEvent was found, but State.setEquipped is unavailable. Unequip All is disabled because the complete event argument contract is not confirmed.")
    else
        warn("[PixelTD Inventory] State.setEquipped and PixelTDRemotes.SetEquipped are unavailable; Unequip All will be disabled.")
    end
end

-- Wait briefly for Inventory to register equipBestFor.
for _ = 1, 40 do
    if type(State.equipBestFor) == "function" then
        break
    end
    task.wait(0.25)
end

--// Helpers
local function Notify(title, content, icon)
    pcall(function()
        WindUI:Notify({
            Title = title,
            Content = content,
            Icon = icon or "info",
            Duration = 4
        })
    end)
end

local function RefreshInventory()
    if type(State.refreshInventory) == "function" then
        pcall(State.refreshInventory)
    end

    if type(State.onDataChanged) == "function" then
        pcall(State.onDataChanged)
    end
end

local function GetOwnedEntries()
    local ok, entries = pcall(State.ownedEntries)

    if not ok or type(entries) ~= "table" then
        return {}
    end

    return entries
end

local function GetUnitStats(unitId)
    local tower = Towers[unitId]
    return tower and tower.stats or nil
end

local function GetSellQuantity(entry)
    -- Matches the quantity rule in Inventory's multi-sell picker.
    if entry.uid and (not entry.shiny or entry.traits) then
        return 1
    end

    return math.max(1, tonumber(entry.count) or 1)
end

local function StableSerialize(value, depth)
    depth = depth or 0

    if type(value) ~= "table" then
        return tostring(value)
    end

    if depth >= 4 then
        return "{...}"
    end

    local keys = {}

    for key in pairs(value) do
        if type(key) == "string" or type(key) == "number" then
            table.insert(keys, key)
        end
    end

    table.sort(keys, function(a, b)
        return tostring(a) < tostring(b)
    end)

    local parts = {}

    for _, key in ipairs(keys) do
        table.insert(
            parts,
            tostring(key) .. "=" .. StableSerialize(value[key], depth + 1)
        )
    end

    return "{" .. table.concat(parts, ";") .. "}"
end

local function GetEquipSignature()
    local data = State.Data or {}

    return StableSerialize({
        owned = data.owned,
        traited = data.traited,
        equipped = data.equipped,
        equippedCopy = data.equippedCopy,
        questClaims = data.questClaims,
        exp = data.exp
    })
end

--// Window
local Window = HubWindow


local MainTab = Window:Tab({
    Title = "Inventory",
    Icon = "zap"
})

local SellTab = Window:Tab({
    Title = "Auto Sell",
    Icon = "trash-2"
})

local InfoTab = Window:Tab({
    Title = "Inventory Info",
    Icon = "info"
})

--// Auto Evolve
local EvolveSection = MainTab:Section({
    Title = "Evolution",
    Opened = true
})

local EvolveEnabled = false
local EvolveToken = 0
local EvolveToggle

local BranchPolicy = "Skip multiple routes"

EvolveSection:Dropdown({
    Title = "Multiple Evolution Routes",
    Desc = "Avoids choosing an evolution branch without your selection.",
    Values = {
        "Skip multiple routes",
        "Use first configured route"
    },
    Value = "Skip multiple routes",
    Callback = function(value)
        BranchPolicy = value
    end
})

local function GetEvolutionRoutes(unitId)
    local stats = GetUnitStats(unitId)

    if not stats then
        return {}
    end

    local routes = stats.evolutions

    if not routes then
        if type(stats.evolution) == "table" then
            routes = {stats.evolution}
        else
            routes = {}
        end
    end

    if type(routes) ~= "table" then
        return {}
    end

    local validRoutes = {}

    for _, route in ipairs(routes) do
        if type(route) == "table"
            and type(route.to) == "string"
            and Towers[route.to]
        then
            table.insert(validRoutes, route)
        end
    end

    return validRoutes
end

local function HasEvolutionMaterials(route)
    local requirements = route.requirements or {}
    local items = (State.Data and State.Data.items) or {}

    if type(requirements) ~= "table" then
        return false
    end

    for _, requirement in ipairs(requirements) do
        if type(requirement) ~= "table"
            or requirement.item == nil
            or type(requirement.count) ~= "number"
        then
            return false
        end

        local owned = tonumber(items[requirement.item]) or 0

        if owned < requirement.count then
            return false
        end
    end

    return true
end

local function FindEvolutionCandidate(policy)
    local entries = GetOwnedEntries()
    local ambiguousCount = 0
    local lockedByMaterials = 0

    for _, entry in ipairs(entries) do
        if type(entry) == "table" and entry.id then
            local routes = GetEvolutionRoutes(entry.id)

            if #routes > 0 then
                local route = nil

                if #routes == 1 then
                    route = routes[1]
                elseif policy == "Use first configured route" then
                    route = routes[1]
                else
                    ambiguousCount += 1
                end

                if route then
                    if HasEvolutionMaterials(route) then
                        return entry, route, ambiguousCount, lockedByMaterials
                    else
                        lockedByMaterials += 1
                    end
                end
            end
        end
    end

    return nil, nil, ambiguousCount, lockedByMaterials
end

local function SetEvolveToggle(value)
    if EvolveToggle then
        pcall(function()
            EvolveToggle:Set(value)
        end)
    end
end

local function StopAutoEvolve(token, reason, evolvedCount)
    if token ~= EvolveToken then
        return
    end

    EvolveEnabled = false
    SetEvolveToggle(false)

    Notify(
        "Auto Evolve Finished",
        string.format("%s\nUnits evolved: %d", reason, evolvedCount),
        "check-circle"
    )
end

local function StartAutoEvolve()
    if EvolveEnabled then
        return
    end

    if not CanEvolve then
        Notify("Unavailable", "The Evolve remote is not callable in this client build.", "alert-circle")
        SetEvolveToggle(false)
        return
    end

    EvolveEnabled = true
    EvolveToken += 1

    local token = EvolveToken
    local policyAtStart = BranchPolicy

    Notify(
        "Auto Evolve",
        "Checking owned units and their configured evolution requirements.",
        "play"
    )

    task.spawn(function()
        local evolvedCount = 0
        local skippedBranches = 0
        local insufficientMaterials = 0
        local reason = "No eligible evolution was found."

        while EvolveEnabled and token == EvolveToken and evolvedCount < 100 do
            local entry, route, ambiguous, insufficient = FindEvolutionCandidate(policyAtStart)

            skippedBranches = math.max(skippedBranches, ambiguous or 0)
            insufficientMaterials = math.max(
                insufficientMaterials,
                insufficient or 0
            )

            if not entry or not route then
                if skippedBranches > 0 and policyAtStart == "Skip multiple routes" then
                    reason = "Finished. Some units have multiple evolution paths; those were skipped."
                elseif insufficientMaterials > 0 then
                    reason = "Finished. Evolution materials are insufficient for the remaining units."
                else
                    reason = "No eligible evolution routes remain."
                end
                break
            end

            if not EvolveEnabled or token ~= EvolveToken then
                reason = "Stopped by user."
                break
            end

            local wasEquipped = false

            if type(State.isEquipped) == "function" then
                local equippedOK, equippedResult = pcall(
                    State.isEquipped,
                    entry.id
                )

                wasEquipped = equippedOK and equippedResult == true
            end

            State.evoAnimating = true

            local callOK, result = pcall(function()
                return EvolveRemote:InvokeServer(
                    entry.id,
                    entry.uid,
                    route.to
                )
            end)

            State.evoAnimating = false

            if not callOK then
                reason = "Evolution request failed: " .. tostring(result)
                break
            end

            if type(result) ~= "table" or not result.ok then
                reason = type(result) == "table"
                    and tostring(result.reason or "Evolution was rejected.")
                    or "Invalid evolution response."
                break
            end

            if type(result.data) ~= "table" or not result.to then
                reason = "The server returned an incomplete evolution result."
                break
            end

            local adoptOK, adoptError = pcall(
                State.adoptData,
                result.data
            )

            if not adoptOK then
                reason = "Could not update client data: " .. tostring(adoptError)
                break
            end

            -- Preserve equipped status using the same update used by Inventory.
            if wasEquipped and type(State.setEquipped) == "function" then
                pcall(
                    State.setEquipped,
                    result.to,
                    true,
                    result.uid
                )
            end

            evolvedCount += 1
            RefreshInventory()

            task.wait(0.35)
        end

        State.evoAnimating = false

        if evolvedCount >= 100 then
            reason = "Stopped at the 100-evolution safety limit."
        end

        if token == EvolveToken then
            StopAutoEvolve(token, reason, evolvedCount)
        end
    end)
end

EvolveToggle = EvolveSection:Toggle({
    Title = "Auto Evolve Units",
    Desc = "Evolves owned units when the configured route and required materials are available.",
    Value = false,
    Callback = function(enabled)
        if enabled then
            StartAutoEvolve()
        elseif EvolveEnabled then
            EvolveEnabled = false
            EvolveToken += 1
            State.evoAnimating = false
            Notify("Auto Evolve", "Stopping after any active server request completes.", "square")
        end
    end
})

EvolveSection:Paragraph({
    Title = "Evolution safety",
    Desc = "Units with multiple evolution routes are skipped by default. Select the first-route option only when you are comfortable using the first route configured by the game."
})

--// Auto Equip Best
local EquipSection = MainTab:Section({
    Title = "Equipment",
    Opened = true
})

local EquipEnabled = false
local EquipToken = 0
RegisterCleanup(function()
    EvolveEnabled = false
    EvolveToken += 1
    EquipEnabled = false
    EquipToken += 1
end)
local EquipToggle

local function ApplyBestEquipment()
    if type(State.equipBestFor) ~= "function" then
        return false, "Inventory has not registered equipBestFor yet."
    end

    local ok, changed, selected = pcall(State.equipBestFor)

    if not ok then
        return false, tostring(changed)
    end

    return true, tonumber(changed) or 0, selected
end

local function SetEquipToggle(value)
    if EquipToggle then
        pcall(function()
            EquipToggle:Set(value)
        end)
    end
end

local function StopAutoEquip(token, reason)
    if token ~= EquipToken then
        return
    end

    EquipEnabled = false
    SetEquipToggle(false)

    Notify("Auto Equip Best", reason, "check-circle")
end

local function StartAutoEquip()
    if EquipEnabled then
        return
    end

    EquipEnabled = true
    EquipToken += 1

    local token = EquipToken

    task.spawn(function()
        local registered = false

        for _ = 1, 40 do
            if not EquipEnabled or token ~= EquipToken then
                return
            end

            if type(State.equipBestFor) == "function" then
                registered = true
                break
            end

            task.wait(0.25)
        end

        if not registered then
            StopAutoEquip(token, "The game's equip-best function was not found.")
            return
        end

        local ok, changedOrError = ApplyBestEquipment()

        if not ok then
            StopAutoEquip(token, "Could not equip best units: " .. tostring(changedOrError))
            return
        end

        local lastSignature = GetEquipSignature()

        while EquipEnabled and token == EquipToken do
            task.wait(1)

            if not EquipEnabled or token ~= EquipToken then
                break
            end

            local signature = GetEquipSignature()

            if signature ~= lastSignature then
                local applyOK, result = ApplyBestEquipment()

                if not applyOK then
                    StopAutoEquip(token, "Could not refresh best equipment: " .. tostring(result))
                    return
                end

                lastSignature = GetEquipSignature()
            end
        end
    end)
end

EquipToggle = EquipSection:Toggle({
    Title = "Auto Equip Best",
    Desc = "Applies the game's own DPS-based best-unit selection when owned units, traits, or equipment change.",
    Value = false,
    Callback = function(enabled)
        if enabled then
            StartAutoEquip()
        elseif EquipEnabled then
            EquipEnabled = false
            EquipToken += 1
        end
    end
})

EquipSection:Button({
    Title = "Equip Best Now",
    Icon = "award",
    Callback = function()
        local ok, changedOrError = ApplyBestEquipment()

        if not ok then
            Notify("Equip Best", tostring(changedOrError), "alert-circle")
            return
        end

        Notify(
            "Equip Best",
            tostring(changedOrError) .. " equipment changes applied.",
            "check-circle"
        )
    end
})

local UnequipConfirmUntil = 0

EquipSection:Button({
    Title = "Unequip All",
    Icon = "shield-off",
    Callback = function()
        local now = os.clock()

        if now > UnequipConfirmUntil then
            UnequipConfirmUntil = now + 3
            Notify(
                "Confirm Unequip",
                "Press Unequip All again within 3 seconds to continue.",
                "alert-triangle"
            )
            return
        end

        UnequipConfirmUntil = 0

        if not CanUnequip then
            Notify("Unequip All", "The game's setEquipped function is unavailable.", "alert-circle")
            return
        end

        -- Avoid Auto Equip Best immediately re-equipping the same units.
        if EquipEnabled then
            EquipEnabled = false
            EquipToken += 1
            SetEquipToggle(false)
        end

        local data = State.Data or {}
        local owned = data.owned or {}
        local equipped = data.equipped or {}
        local toUnequip = {}

        for unitId, isEquipped in pairs(equipped) do
            if isEquipped
                and (tonumber(owned[unitId]) or 0) > 0
                and Towers[unitId]
            then
                table.insert(toUnequip, unitId)
            end
        end

        if #toUnequip == 0 then
            Notify("Unequip All", "No owned units are equipped.", "info")
            return
        end

        local failures = 0

        for _, unitId in ipairs(toUnequip) do
            local ok = pcall(State.setEquipped, unitId, false)

            if not ok then
                failures += 1
            end
        end

        RefreshInventory()

        Notify(
            "Unequip All",
            string.format(
                "Processed %d units. Failed updates: %d.",
                #toUnequip,
                failures
            ),
            failures == 0 and "check-circle" or "alert-circle"
        )
    end
})

--// Multi-select Auto Sell
local SellSection = SellTab:Section({
    Title = "Select Units",
    Opened = true
})

local SellDropdown
local SellOptions = {}
local SellEntryByLabel = {}
local SelectedSellLabels = {}
local SellConfirmUntil = 0
local SellBusy = false

local function BuildSellLabel(entry, stats, quantity)
    local name = stats.name or entry.id
    local rarity = stats.rarity or "Unknown"
    local markers = {}

    if entry.traits then
        table.insert(markers, "TRAITED")
    end

    if entry.shiny then
        table.insert(markers, "SHINY")
    end

    local markerText = #markers > 0
        and (" | " .. table.concat(markers, " "))
        or ""

    local identity = entry.uid
        and ("UID " .. tostring(entry.uid))
        or tostring(entry.key or entry.id)

    return string.format(
        "%s | %s | x%d%s | %s",
        tostring(name),
        tostring(rarity),
        quantity,
        markerText,
        identity
    )
end

local function GetSellableEntries()
    local entries = GetOwnedEntries()
    local sellable = {}

    for _, entry in ipairs(entries) do
        if type(entry) == "table" and entry.id and not entry.eq then
            local stats = GetUnitStats(entry.id)
            local sellExp = stats
                and type(Config.SellExp) == "table"
                and (tonumber(Config.SellExp[stats.rarity]) or 0)
                or 0

            if stats and sellExp > 0 then
                local quantity = GetSellQuantity(entry)
                local label = BuildSellLabel(entry, stats, quantity)

                table.insert(sellable, {
                    label = label,
                    entry = entry,
                    quantity = quantity,
                    rarity = stats.rarity,
                    shiny = entry.shiny == true,
                    traited = entry.traits ~= nil
                })
            end
        end
    end

    table.sort(sellable, function(a, b)
        return a.label < b.label
    end)

    return sellable
end

local function RefreshSellOptions()
    local previous = SelectedSellLabels
    local sellable = GetSellableEntries()

    local values = {}
    local map = {}

    for _, item in ipairs(sellable) do
        local label = item.label

        -- Keep display values unique if two inventory entries share a label.
        if map[label] then
            label = label .. " | " .. tostring(item.entry.key or item.entry.uid or #values + 1)
            item.label = label
        end

        table.insert(values, label)
        map[label] = item
    end

    if #values == 0 then
        values = {"No sellable units"}
    end

    SellOptions = values
    SellEntryByLabel = map

    local kept = {}

    for label in pairs(previous) do
        if map[label] then
            table.insert(kept, label)
        end
    end

    SelectedSellLabels = {}

    for _, label in ipairs(kept) do
        SelectedSellLabels[label] = true
    end

    if SellDropdown then
        SellDropdown:Refresh(values)

        task.defer(function()
            if SellDropdown then
                SellDropdown:Select(kept)
            end
        end)
    end

    return #sellable
end

SellDropdown = SellSection:Dropdown({
    Title = "Select Units To Sell",
    Desc = "Multi-select only the copies you intend to sell. Equipped units and units the game marks unsellable are excluded.",
    Values = {"Loading inventory..."},
    Value = {},
    Multi = true,
    AllowNone = true,
    SearchBarEnabled = true,
    Callback = function(selected)
        SelectedSellLabels = {}

        if type(selected) == "table" then
            for _, label in ipairs(selected) do
                if SellEntryByLabel[label] then
                    SelectedSellLabels[label] = true
                end
            end
        end

        SellConfirmUntil = 0
    end
})

SellSection:Button({
    Title = "Refresh Sell List",
    Icon = "refresh-cw",
    Callback = function()
        local count = RefreshSellOptions()

        Notify(
            "Sell List",
            tostring(count) .. " sellable entries found.",
            "check-circle"
        )
    end
})

local function IsProtectedSellEntry(item)
    local ranks = Config.RarityRank or {}
    local rarityRank = tonumber(ranks[item.rarity]) or 0
    local mythicRank = tonumber(ranks.MYTHIC)

    local highRarity = mythicRank ~= nil
        and rarityRank >= mythicRank

    return item.traited or item.shiny or highRarity
end

local function GetSelectedSellPayload()
    local selected = {}

    for label in pairs(SelectedSellLabels) do
        local item = SellEntryByLabel[label]

        if item and item.entry and not item.entry.eq then
            local entry = item.entry
            local stats = GetUnitStats(entry.id)

            local sellExp = stats
                and type(Config.SellExp) == "table"
                and (tonumber(Config.SellExp[stats.rarity]) or 0)
                or 0

            if stats and sellExp > 0 then
                table.insert(selected, item)
            end
        end
    end

    table.sort(selected, function(a, b)
        return a.label < b.label
    end)

    local payload = {}
    local hasProtected = false

    for _, item in ipairs(selected) do
        local entry = item.entry

        table.insert(payload, {
            entry.id,
            entry.uid,
            item.quantity
        })

        if IsProtectedSellEntry(item) then
            hasProtected = true
        end
    end

    return payload, hasProtected, #selected
end

SellSection:Button({
    Title = "Auto Sell Selected",
    Icon = "trash-2",
    Callback = function()
        if not CanSell then
            Notify("Auto Sell", "The SellUnits remote is unavailable in this client build.", "alert-circle")
            return
        end

        if SellBusy then
            return
        end

        local payload, hasProtected, selectedCount = GetSelectedSellPayload()

        if selectedCount == 0 then
            Notify("Auto Sell", "Select at least one sellable unit first.", "alert-circle")
            return
        end

        if hasProtected and os.clock() > SellConfirmUntil then
            SellConfirmUntil = os.clock() + 3

            Notify(
                "Confirm Protected Units",
                "Your selection includes traited, shiny, or Mythic+ units. Press Auto Sell Selected again within 3 seconds to confirm.",
                "alert-triangle"
            )

            return
        end

        SellConfirmUntil = 0
        SellBusy = true

        local callOK, result = pcall(function()
            return SellUnitsRemote:InvokeServer(payload)
        end)

        SellBusy = false

        if callOK and type(result) == "table" and type(result.data) == "table" then
            pcall(State.adoptData, result.data)
        end

        if callOK and type(result) == "table" and result.ok then
            SelectedSellLabels = {}
            RefreshInventory()
            RefreshSellOptions()

            Notify(
                "Auto Sell Complete",
                string.format(
                    "Sold %s units for %s EXP. Failed/kept: %s.",
                    tostring(result.sold or 0),
                    tostring(result.exp or 0),
                    tostring(result.failed or 0)
                ),
                "check-circle"
            )
        else
            RefreshSellOptions()

            local reason = not callOK
                and tostring(result)
                or (type(result) == "table" and tostring(result.reason or "Sell request failed."))
                or "Sell request failed."

            Notify("Auto Sell Failed", reason, "alert-circle")
        end
    end
})

SellSection:Paragraph({
    Title = "Selling protection",
    Desc = "Equipped units and units with zero sell EXP are excluded. Selling traited, shiny, or Mythic+ units requires a second confirmation."
})

--// Info
InfoTab:Paragraph({
    Title = "Source-verified functions",
    Desc = "Uses the game's ownedEntries(), equipBestFor() and setEquipped() APIs. Evolve and SellUnits are resolved from State.Remotes when present, otherwise from ReplicatedStorage.PixelTDRemotes."
})

InfoTab:Paragraph({
    Title = "Team controls",
    Desc = "Team selection and team activation are not included because the supplied Inventory source does not define team data or a team remote."
})

--// Initial inventory list
task.defer(function()
    local count = RefreshSellOptions()

    Notify(
        "Pixel TD Inventory",
        "Loaded. " .. tostring(count) .. " sellable entries found.",
        "check-circle"
    )
end)
end


-- ================= MODE AND PARTY AUTOMATION =================
do
--[[
    Pixel TD | Mode Select Automation
    UI: WindUI
    Based on the uploaded PixelTDClient.ModeSelect decompile.

    Included:
      - Story / Raid / Dungeon selector
      - Map, unlocked Act, and Difficulty selectors
      - Select Stage using the game's State.goToStage()
      - Auto Next Uncompleted Stage using Data.progression
      - Refresh progression summary
      - Optional AFK Chamber selection through State.afkSelect()
      - Open the selected stage through the native State.openLobby() flow
      - Auto Start through the verified PixelTDRemotes.PartyLaunch RemoteEvent
      - PartyLaunch is sent with no arguments, and only by the party host
]]

--// Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Player = Players.LocalPlayer

--// Client modules
local PlayerScripts = Player:WaitForChild("PlayerScripts")
local ClientFolder = PlayerScripts:WaitForChild("PixelTDClient", 15)

if not ClientFolder then
    warn("[PixelTD Mode Select] PixelTDClient folder was not found.")
    return
end

local ClientModule = ClientFolder:WaitForChild("ClientState", 15)

if not ClientModule then
    warn("[PixelTD Mode Select] ClientState was not found.")
    return
end

local StateLoaded, State = pcall(require, ClientModule)

if not StateLoaded or type(State) ~= "table" then
    warn("[PixelTD Mode Select] ClientState could not be loaded.")
    return
end

-- ModeSelect populates State.ModeCatalog and registers goToStage/openLobby.
-- Requiring it only when the shared catalog has not been initialized avoids
-- guessing mode/map data or duplicating an already-loaded module.
if type(State.ModeCatalog) ~= "table" then
    local ModeModule = ClientFolder:FindFirstChild("ModeSelect")

    if ModeModule and ModeModule:IsA("ModuleScript") then
        local ModeLoaded, ModeError = pcall(require, ModeModule)

        if not ModeLoaded then
            warn(
                "[PixelTD Mode Select] ModeSelect module failed: "
                .. tostring(ModeError)
            )
        end
    end
end

local function WaitForModeCatalog(timeout)
    local started = os.clock()

    repeat
        if type(State.ModeCatalog) == "table"
            and type(State.goToStage) == "function" then
            return true
        end

        task.wait(0.1)
    until os.clock() - started >= timeout

    return false
end

if not WaitForModeCatalog(8) then
    warn(
        "[PixelTD Mode Select] ModeCatalog/goToStage did not initialize. "
        .. "Make sure the game's ModeSelect module has loaded."
    )
    return
end

local Config = State.Config or {}
local ModeCatalog = State.ModeCatalog

if type(State.Data) ~= "table" then
    warn("[PixelTD Mode Select] State.Data is unavailable.")
    return
end

--// Helpers
local function Notify(title, content, icon)
    pcall(function()
        WindUI:Notify({
            Title = title,
            Content = content,
            Icon = icon or "info",
            Duration = 4
        })
    end)
end

local function SafePlayerLevel()
    if type(State.playerLevel) == "function" then
        local ok, level = pcall(State.playerLevel)

        if ok and type(level) == "number" then
            return level
        end
    end

    return 1
end

local function GetModes()
    local result = {}

    for _, modeName in ipairs({"Story", "Raid", "Dungeon"}) do
        if type(ModeCatalog[modeName]) == "table" then
            table.insert(result, modeName)
        end
    end

    return result
end

local function GetMaps(modeName)
    local modeData = ModeCatalog[modeName]

    if type(modeData) ~= "table" or type(modeData.maps) ~= "table" then
        return {}
    end

    return modeData.maps
end

local function GetCompletedActs(modeName, mapId)
    local progression = State.Data.progression

    if type(progression) ~= "table" then
        return 0
    end

    local modeProgress = progression[modeName]

    if type(modeProgress) ~= "table" then
        return 0
    end

    return tonumber(modeProgress[mapId]) or 0
end

local function IsActUnlocked(modeName, mapId, act)
    if type(State.isActUnlocked) == "function" then
        local ok, unlocked = pcall(
            State.isActUnlocked,
            modeName,
            mapId,
            act
        )

        if ok then
            return unlocked == true
        end
    end

    if act <= 1 then
        return true
    end

    return GetCompletedActs(modeName, mapId) >= act - 1
end

local function GetUnlockedActs(modeName, mapData)
    local result = {}

    if type(mapData) ~= "table" then
        return result
    end

    local maxActs = tonumber(mapData.acts) or 1

    for act = 1, maxActs do
        if IsActUnlocked(modeName, mapData.id, act) then
            table.insert(result, act)
        end
    end

    return result
end

local function FindMap(modeName, mapId)
    for _, mapData in ipairs(GetMaps(modeName)) do
        if mapData.id == mapId then
            return mapData
        end
    end

    return nil
end

local function GetNextUncompleted(modeName)
    local maps = GetMaps(modeName)

    for _, mapData in ipairs(maps) do
        local maxActs = tonumber(mapData.acts) or 1
        local completed = GetCompletedActs(modeName, mapData.id)

        if completed < maxActs then
            local nextAct = math.clamp(completed + 1, 1, maxActs)

            if IsActUnlocked(modeName, mapData.id, nextAct) then
                return mapData, nextAct
            end
        end
    end

    return nil, nil
end

local function GetProgress(modeName)
    local totalActs = 0
    local completedActs = 0
    local totalMaps = 0
    local completedMaps = 0

    for _, mapData in ipairs(GetMaps(modeName)) do
        local acts = tonumber(mapData.acts) or 1
        local completed = math.clamp(
            GetCompletedActs(modeName, mapData.id),
            0,
            acts
        )

        totalMaps += 1
        totalActs += acts
        completedActs += completed

        if completed >= acts then
            completedMaps += 1
        end
    end

    return {
        totalActs = totalActs,
        completedActs = completedActs,
        totalMaps = totalMaps,
        completedMaps = completedMaps
    }
end

local function GetModeLockReason(modeName)
    local modeLevel = Config.ModeLevel

    if type(modeLevel) ~= "table" then
        return nil
    end

    local required = modeLevel[modeName]

    if type(required) == "number" and SafePlayerLevel() < required then
        return string.format(
            "%s unlocks at level %d. Your level: %d.",
            tostring(modeName),
            required,
            SafePlayerLevel()
        )
    end

    return nil
end

--// Initial selection
local ModeOptions = GetModes()

if #ModeOptions == 0 then
    warn("[PixelTD Mode Select] No supported modes were found in ModeCatalog.")
    return
end

local SelectedMode = State.selectedMode

if not table.find(ModeOptions, SelectedMode) then
    SelectedMode = "Story"
end

if not ModeCatalog[SelectedMode] then
    SelectedMode = ModeOptions[1]
end

local SelectedMap = nil
local SelectedAct = 1
local SelectedDifficulty = "easy"
local AutoAFKSelect = false
local UpdatingUI = false

local function InitialMap(modeName)
    local current = State.selectedMap

    if type(current) == "table" then
        local match = FindMap(modeName, current.id)

        if match then
            return match
        end

        if current.insaneOf and type(current.insaneOf) == "table" then
            match = FindMap(modeName, current.insaneOf.id)

            if match then
                return match
            end
        end
    end

    local mapData = GetNextUncompleted(modeName)

    if mapData then
        return mapData
    end

    return GetMaps(modeName)[1]
end

SelectedMap = InitialMap(SelectedMode)

if SelectedMap then
    local unlockedActs = GetUnlockedActs(SelectedMode, SelectedMap)
    local preferredAct = tonumber(State.selectedAct)

    if preferredAct and table.find(unlockedActs, preferredAct) then
        SelectedAct = preferredAct
    elseif #unlockedActs > 0 then
        SelectedAct = unlockedActs[#unlockedActs]
    end
end

if State.selectedDifficulty == "hard"
    or State.selectedDifficulty == "easy" then
    SelectedDifficulty = State.selectedDifficulty
elseif State.selectedDifficulty == "insane" then
    SelectedDifficulty = "insane"
end

if SelectedDifficulty == "insane"
    and (not SelectedMap or not SelectedMap.insane) then
    SelectedDifficulty = "easy"
end

--// Window
local Window = HubWindow


local MainTab = Window:Tab({
    Title = "Modes",
    Icon = "map"
})

local ProgressTab = Window:Tab({
    Title = "Stage Progress",
    Icon = "chart-no-axes-column"
})

--// Dropdown references
local ModeDropdown
local MapDropdown
local ActDropdown
local DifficultyDropdown

local function RefreshControl(control, values, selected)
    if not control then
        return
    end

    pcall(function()
        control:Refresh(values)
    end)

    if selected ~= nil then
        pcall(function()
            control:Select(selected)
        end)
    end
end

local function GetMapOptions(modeName)
    local options = {}
    local mapByLabel = {}

    for _, mapData in ipairs(GetMaps(modeName)) do
        local label = string.format(
            "%s [%s]",
            tostring(mapData.name or mapData.id),
            tostring(mapData.id)
        )

        table.insert(options, label)
        mapByLabel[label] = mapData
    end

    return options, mapByLabel
end

local function GetActOptions(modeName, mapData)
    local options = {}
    local actByLabel = {}

    for _, act in ipairs(GetUnlockedActs(modeName, mapData)) do
        local label = "Act " .. tostring(act)

        table.insert(options, label)
        actByLabel[label] = act
    end

    return options, actByLabel
end

local function GetDifficultyOptions(mapData)
    local options = {
        "Easy",
        "Hard"
    }

    if mapData and mapData.insane then
        table.insert(options, "Insane")
    end

    return options
end

local function DifficultyToValue(label)
    if label == "Hard" then
        return "hard"
    elseif label == "Insane" then
        return "insane"
    end

    return "easy"
end

local function DifficultyToLabel(value)
    if value == "hard" then
        return "Hard"
    elseif value == "insane" then
        return "Insane"
    end

    return "Easy"
end

local CurrentMapOptions = {}
local CurrentMapByLabel = {}
local CurrentActOptions = {}
local CurrentActByLabel = {}

local function UpdateMapControls(preferredMapId, preferredAct)
    local options, mapByLabel = GetMapOptions(SelectedMode)

    CurrentMapOptions = options
    CurrentMapByLabel = mapByLabel

    local chosenLabel = nil

    if preferredMapId then
        for _, label in ipairs(options) do
            local mapData = mapByLabel[label]

            if mapData and mapData.id == preferredMapId then
                chosenLabel = label
                break
            end
        end
    end

    if not chosenLabel and SelectedMap then
        for _, label in ipairs(options) do
            local mapData = mapByLabel[label]

            if mapData and mapData.id == SelectedMap.id then
                chosenLabel = label
                break
            end
        end
    end

    chosenLabel = chosenLabel or options[1]
    SelectedMap = chosenLabel and mapByLabel[chosenLabel] or nil

    RefreshControl(MapDropdown, options, chosenLabel)

    if not SelectedMap then
        SelectedAct = 1
        CurrentActOptions = {}
        CurrentActByLabel = {}
        RefreshControl(ActDropdown, {"No maps available"}, "No maps available")
        RefreshControl(DifficultyDropdown, {"Easy", "Hard"}, "Easy")
        return
    end

    local acts, actByLabel = GetActOptions(SelectedMode, SelectedMap)

    CurrentActOptions = acts
    CurrentActByLabel = actByLabel

    local actLabel = nil

    if preferredAct then
        for _, label in ipairs(acts) do
            if actByLabel[label] == preferredAct then
                actLabel = label
                break
            end
        end
    end

    if not actLabel and SelectedAct then
        for _, label in ipairs(acts) do
            if actByLabel[label] == SelectedAct then
                actLabel = label
                break
            end
        end
    end

    actLabel = actLabel or acts[#acts] or acts[1]
    SelectedAct = actLabel and actByLabel[actLabel] or 1

    RefreshControl(ActDropdown, #acts > 0 and acts or {"No unlocked acts"}, actLabel)

    local difficulties = GetDifficultyOptions(SelectedMap)

    if SelectedDifficulty == "insane" and not SelectedMap.insane then
        SelectedDifficulty = "easy"
    end

    local difficultyLabel = DifficultyToLabel(SelectedDifficulty)

    if not table.find(difficulties, difficultyLabel) then
        difficultyLabel = "Easy"
        SelectedDifficulty = "easy"
    end

    RefreshControl(DifficultyDropdown, difficulties, difficultyLabel)
end

local function SetSelectedMode(modeName)
    if not ModeCatalog[modeName] then
        return
    end

    SelectedMode = modeName

    local lockReason = GetModeLockReason(modeName)

    if lockReason then
        Notify("Mode Locked", lockReason, "lock")
    end

    local nextMap, nextAct = GetNextUncompleted(modeName)

    if not nextMap then
        nextMap = GetMaps(modeName)[1]
        nextAct = 1
    end

    SelectedMap = nextMap
    SelectedAct = nextAct or 1
    SelectedDifficulty = "easy"

    UpdatingUI = true
    UpdateMapControls(SelectedMap and SelectedMap.id, SelectedAct)
    UpdatingUI = false
end

--// Selection section
local SelectionSection = MainTab:Section({
    Title = "Stage Selection",
    Opened = true
})

ModeDropdown = SelectionSection:Dropdown({
    Title = "Select Mode",
    Desc = "Story, Raid, or Dungeon.",
    Values = ModeOptions,
    Value = SelectedMode,

    Callback = function(value)
        if UpdatingUI then
            return
        end

        SetSelectedMode(value)
    end
})

MapDropdown = SelectionSection:Dropdown({
    Title = "Select Map",
    Desc = "Maps are read from the game's ModeCatalog.",
    Values = {"Loading maps"},
    Value = "Loading maps",

    Callback = function(value)
        if UpdatingUI then
            return
        end

        local mapData = CurrentMapByLabel[value]

        if not mapData then
            return
        end

        SelectedMap = mapData

        local unlockedActs = GetUnlockedActs(SelectedMode, mapData)
        local preferredAct = nil

        if #unlockedActs > 0 then
            preferredAct = unlockedActs[#unlockedActs]
        end

        if SelectedDifficulty == "insane" and not mapData.insane then
            SelectedDifficulty = "easy"
        end

        UpdatingUI = true
        UpdateMapControls(mapData.id, preferredAct)
        UpdatingUI = false
    end
})

ActDropdown = SelectionSection:Dropdown({
    Title = "Select Act",
    Desc = "Only unlocked acts are listed.",
    Values = {"Loading acts"},
    Value = "Loading acts",

    Callback = function(value)
        if UpdatingUI then
            return
        end

        local act = CurrentActByLabel[value]

        if act then
            SelectedAct = act
        end
    end
})

DifficultyDropdown = SelectionSection:Dropdown({
    Title = "Select Difficulty",
    Desc = "Insane appears only for maps that define an Insane variant.",
    Values = GetDifficultyOptions(SelectedMap),
    Value = DifficultyToLabel(SelectedDifficulty),

    Callback = function(value)
        if UpdatingUI then
            return
        end

        local difficulty = DifficultyToValue(value)

        if difficulty == "insane" and (not SelectedMap or not SelectedMap.insane) then
            Notify(
                "Difficulty Unavailable",
                "This map does not define an Insane variant.",
                "alert-circle"
            )
            return
        end

        SelectedDifficulty = difficulty
    end
})

-- Populate dependent dropdowns after all control objects exist.
UpdatingUI = true
UpdateMapControls(SelectedMap and SelectedMap.id, SelectedAct)
UpdatingUI = false

--// Stage actions
local ActionSection = MainTab:Section({
    Title = "Automation",
    Opened = true
})

local function SelectStage(modeName, mapData, act, difficulty, suppressAFKSelect)
    if not modeName or type(mapData) ~= "table" then
        Notify("Selection Missing", "Select a mode and map first.", "alert-circle")
        return false
    end

    local lockReason = GetModeLockReason(modeName)

    if lockReason then
        Notify("Mode Locked", lockReason, "lock")
        return false
    end

    act = tonumber(act)

    if not act or act < 1 or act > (tonumber(mapData.acts) or 1) then
        Notify("Invalid Act", "The selected act is not valid for this map.", "alert-circle")
        return false
    end

    if not IsActUnlocked(modeName, mapData.id, act) then
        Notify("Act Locked", "Complete the previous act to unlock this one.", "lock")
        return false
    end

    local destinationId = mapData.id

    if difficulty == "insane" then
        if not mapData.insane then
            Notify(
                "Insane Unavailable",
                "This map does not have an Insane variant.",
                "alert-circle"
            )
            return false
        end

        destinationId = mapData.insane
    end

    local callOK, selected, reason = pcall(
        State.goToStage,
        modeName,
        destinationId,
        act,
        difficulty
    )

    if not callOK then
        Notify(
            "Stage Selection Error",
            tostring(selected),
            "alert-circle"
        )
        return false
    end

    if selected ~= true then
        Notify(
            "Could Not Select Stage",
            tostring(reason or "The game's stage selector rejected this selection."),
            "alert-circle"
        )
        return false
    end

    SelectedMode = modeName
    SelectedMap = mapData
    SelectedAct = act
    SelectedDifficulty = difficulty

    State.selectedMode = modeName
    State.selectedAct = act
    State.selectedDifficulty = difficulty

    if AutoAFKSelect and not suppressAFKSelect and State.afkChamber
        and type(State.afkSelect) == "function" then

        local afkOK, accepted, afkReason = pcall(
            State.afkSelect,
            modeName,
            mapData,
            act,
            difficulty
        )

        if not afkOK or not accepted then
            Notify(
                "AFK Select",
                tostring(afkReason or accepted or "AFK selection was not accepted."),
                "alert-circle"
            )
        else
            Notify(
                "AFK Stage Selected",
                string.format(
                    "%s | Act %d | %s",
                    tostring(mapData.name or mapData.id),
                    act,
                    DifficultyToLabel(difficulty)
                ),
                "check-circle"
            )
        end
    else
        Notify(
            "Stage Selected",
            string.format(
                "%s | %s | Act %d | %s",
                tostring(modeName),
                tostring(mapData.name or mapData.id),
                act,
                DifficultyToLabel(difficulty)
            ),
            "check-circle"
        )
    end

    return true
end

ActionSection:Button({
    Title = "Select Stage",
    Desc = "Open the selected map and act in the game's stage screen.",
    Icon = "check",
    Callback = function()
        SelectStage(
            SelectedMode,
            SelectedMap,
            SelectedAct,
            SelectedDifficulty
        )
    end
})

ActionSection:Button({
    Title = "Auto Next Uncompleted",
    Desc = "Find the first map with an uncleared act and select its next act.",
    Icon = "skip-forward",
    Callback = function()
        local mapData, act = GetNextUncompleted(SelectedMode)

        if not mapData then
            Notify(
                "Mode Completed",
                "All listed maps and acts in " .. tostring(SelectedMode) .. " are completed.",
                "check-circle"
            )
            return
        end

        SelectedMap = mapData
        SelectedAct = act

        UpdatingUI = true
        UpdateMapControls(mapData.id, act)
        UpdatingUI = false

        local nextDifficulty = SelectedDifficulty

        if nextDifficulty == "insane" and not mapData.insane then
            nextDifficulty = "easy"
            SelectedDifficulty = "easy"

            UpdatingUI = true
            RefreshControl(DifficultyDropdown, GetDifficultyOptions(mapData), "Easy")
            UpdatingUI = false
        end

        SelectStage(
            SelectedMode,
            mapData,
            act,
            nextDifficulty
        )
    end
})

ActionSection:Button({
    Title = "Refresh Progress",
    Desc = "Re-read the game's progression data and unlocked acts.",
    Icon = "refresh-cw",
    Callback = function()
        local mapId = SelectedMap and SelectedMap.id
        local act = SelectedAct

        UpdatingUI = true
        UpdateMapControls(mapId, act)
        UpdatingUI = false

        local progress = GetProgress(SelectedMode)

        Notify(
            "Progress Refreshed",
            string.format(
                "%d/%d acts and %d/%d maps completed.",
                progress.completedActs,
                progress.totalActs,
                progress.completedMaps,
                progress.totalMaps
            ),
            "chart-no-axes-column"
        )
    end
})

local AFKToggle = ActionSection:Toggle({
    Title = "Use AFK Chamber Select",
    Desc = "After selecting a stage, call the game's afkSelect helper when the AFK Chamber is active.",
    Value = false,

    Callback = function(value)
        if value and not (
            State.afkChamber
            and type(State.afkSelect) == "function"
        ) then
            AutoAFKSelect = false

            task.defer(function()
                pcall(function()
                    AFKToggle:Set(false)
                end)
            end)

            Notify(
                "AFK Chamber Unavailable",
                "This client session does not expose the AFK Chamber selector.",
                "alert-circle"
            )

            return
        end

        AutoAFKSelect = value
    end
})

ActionSection:Paragraph({
    Title = "Stage Selection",
    Desc = "Stage selection uses the game's own goToStage function. Open Lobby uses the native State.openLobby flow after applying your selected mode, map, act, and difficulty."
})

--// Party lobby and verified Auto Start
local PartySection = MainTab:Section({
    Title = "Party & Auto Start",
    Opened = true
})

local AutoStartEnabled = false
local AutoStartDelay = 3
local AutoStartWorkerRunning = false
local AutoStartToken = 0
RegisterCleanup(function()
    AutoAFKSelect = false
    AutoStartEnabled = false
    AutoStartToken += 1
end)
local LastLaunchPartyKey = nil
local PendingLaunchPartyKey = nil

local function GetPartyLaunchRemote()
    local remoteFolder = ReplicatedStorage:FindFirstChild("PixelTDRemotes")
    if not remoteFolder then
        return nil, "ReplicatedStorage.PixelTDRemotes was not found."
    end

    local remote = remoteFolder:FindFirstChild("PartyLaunch")
    if not remote then
        return nil, "PixelTDRemotes.PartyLaunch was not found."
    end

    if not remote:IsA("RemoteEvent") then
        return nil, "PartyLaunch is not a RemoteEvent."
    end

    return remote
end

local function GetPartyKey(party)
    if type(party) ~= "table" then
        return nil
    end

    return table.concat({
        tostring(party.host or ""),
        tostring(party.mode or ""),
        tostring(party.mapId or ""),
        tostring(party.act or ""),
        tostring(party.difficulty or ""),
        tostring(party.variant or ""),
        tostring(party.week or ""),
        tostring(party.modifier or "")
    }, "|")
end

local function CanLaunchParty(party)
    if type(party) ~= "table" then
        return false, "No active party was found."
    end

    if party.host ~= Player.Name then
        return false, "Only the party host can start this party."
    end

    if type(party.members) ~= "table" or #party.members < 1 then
        return false, "The party has no valid members."
    end

    return true
end

local function SendPartyLaunch(party, source)
    local allowed, reason = CanLaunchParty(party)
    if not allowed then
        Notify("Party Not Ready", reason, "alert-circle")
        return false
    end

    local remote, remoteError = GetPartyLaunchRemote()
    if not remote then
        Notify("Launch Remote Missing", remoteError, "alert-circle")
        return false
    end

    -- Verified from ModeSelect: PartyLaunch is invoked with FireServer()
    -- and receives no arguments. The source UI sends it only as party host.
    local sent, sendError = pcall(function()
        remote:FireServer()
    end)

    if not sent then
        Notify("Party Launch Failed", tostring(sendError), "alert-circle")
        return false
    end

    local key = GetPartyKey(party)
    if key then
        LastLaunchPartyKey = key
    end

    Notify(
        "Party Launch Sent",
        (source or "Party") .. " launch request sent to the game.",
        "play-circle"
    )

    return true
end

local function OpenSelectedLobby()
    if type(State.openLobby) ~= "function" then
        Notify(
            "Lobby Unavailable",
            "The game's State.openLobby function is not available. Make sure ModeSelect has loaded.",
            "alert-circle"
        )
        return
    end

    if type(State.party) == "table" then
        Notify(
            "Party Already Open",
            "Leave the current party before opening another lobby.",
            "info"
        )
        return
    end

    local selected = SelectStage(
        SelectedMode,
        SelectedMap,
        SelectedAct,
        SelectedDifficulty,
        true -- Do not route party lobby selection through AFK Chamber selection.
    )

    if not selected then
        return
    end

    -- A new lobby is a new launch opportunity, even if it uses the same stage.
    LastLaunchPartyKey = nil
    PendingLaunchPartyKey = nil

    local opened, openError = pcall(State.openLobby)
    if not opened then
        Notify("Open Lobby Failed", tostring(openError), "alert-circle")
        return
    end

    if type(State.party) == "table" then
        Notify(
            "Party Lobby Opened",
            "The selected stage lobby is open. Auto Start will launch it after the configured delay if you are the host.",
            "users"
        )
    else
        Notify(
            "Game Start Flow Requested",
            "The game's native openLobby flow was called, but no party state was exposed. Auto Party Launch cannot run without a host party.",
            "info"
        )
    end
end

PartySection:Dropdown({
    Title = "Auto Start Delay",
    Desc = "Wait time after detecting a host party before sending PartyLaunch.",
    Values = {"Immediately", "3 seconds", "5 seconds", "10 seconds"},
    Value = "3 seconds",

    Callback = function(value)
        local delays = {
            ["Immediately"] = 0,
            ["3 seconds"] = 3,
            ["5 seconds"] = 5,
            ["10 seconds"] = 10
        }

        AutoStartDelay = delays[value] or 3
    end
})

local function StartAutoStartWatcher()
    if AutoStartWorkerRunning then
        return
    end

    AutoStartWorkerRunning = true
    AutoStartToken += 1
    local token = AutoStartToken

    task.spawn(function()
        while AutoStartEnabled and token == AutoStartToken do
            local party = State.party

            if type(party) ~= "table" then
                LastLaunchPartyKey = nil
                PendingLaunchPartyKey = nil
            else
                local key = GetPartyKey(party)
                local allowed = party.host == Player.Name

                if allowed and key and key ~= LastLaunchPartyKey
                    and key ~= PendingLaunchPartyKey then

                    PendingLaunchPartyKey = key
                    local deadline = os.clock() + AutoStartDelay
                    local stillValid = true

                    while os.clock() < deadline do
                        if not AutoStartEnabled or token ~= AutoStartToken then
                            stillValid = false
                            break
                        end

                        local currentParty = State.party
                        if type(currentParty) ~= "table"
                            or currentParty.host ~= Player.Name
                            or GetPartyKey(currentParty) ~= key then
                            stillValid = false
                            break
                        end

                        task.wait(0.1)
                    end

                    local currentParty = State.party
                    if stillValid and AutoStartEnabled
                        and token == AutoStartToken
                        and type(currentParty) == "table"
                        and currentParty.host == Player.Name
                        and GetPartyKey(currentParty) == key then

                        -- Record the attempt even if lookup/send fails, to avoid
                        -- repeatedly firing the same launch while in one lobby.
                        LastLaunchPartyKey = key
                        SendPartyLaunch(currentParty, "Auto Start")
                    end

                    PendingLaunchPartyKey = nil
                end
            end

            task.wait(0.2)
        end

        AutoStartWorkerRunning = false
    end)
end

local AutoStartToggle = PartySection:Toggle({
    Title = "Auto Start Party",
    Desc = "When a party appears and you are its host, send the verified PartyLaunch remote once after the selected delay.",
    Value = false,

    Callback = function(value)
        AutoStartEnabled = value == true

        if AutoStartEnabled then
            StartAutoStartWatcher()
            task.delay(0.3, function()
                if AutoStartEnabled and not AutoStartWorkerRunning then
                    StartAutoStartWatcher()
                end
            end)
            Notify(
                "Auto Start Enabled",
                "Waiting for a party hosted by you.",
                "play-circle"
            )
        else
            AutoStartToken += 1
            PendingLaunchPartyKey = nil
            Notify("Auto Start Disabled", "No automatic party launches will be sent.", "pause-circle")
        end
    end
})

PartySection:Button({
    Title = "Select Stage & Open Lobby",
    Desc = "Apply the current mode/map/act/difficulty, then use the game's native openLobby flow.",
    Icon = "users",
    Callback = OpenSelectedLobby
})

PartySection:Button({
    Title = "Launch Current Party Now",
    Desc = "Send PartyLaunch immediately. Only works when you are the party host.",
    Icon = "rocket",
    Callback = function()
        local party = State.party
        local sent = SendPartyLaunch(party, "Manual")
        if sent then
            LastLaunchPartyKey = GetPartyKey(party)
        end
    end
})

PartySection:Paragraph({
    Title = "Party Launch Details",
    Desc = "The game's ModeSelect source uses ReplicatedStorage.PixelTDRemotes.PartyLaunch:FireServer() with no arguments, and checks that the local player is the party host. Auto Start follows that same host check and launch signature. It does not attempt to start another player's party."
})

--// Progress tab
local ProgressSection = ProgressTab:Section({
    Title = "Mode Progress",
    Opened = true
})

local function BuildProgressText()
    local output = {}

    for _, modeName in ipairs(ModeOptions) do
        local progress = GetProgress(modeName)

        table.insert(
            output,
            string.format(
                "%s: %d/%d acts | %d/%d maps",
                modeName,
                progress.completedActs,
                progress.totalActs,
                progress.completedMaps,
                progress.totalMaps
            )
        )
    end

    return table.concat(output, "\n")
end

ProgressSection:Paragraph({
    Title = "Progress Snapshot",
    Desc = BuildProgressText() .. "\nUse Show Latest Progress for a fresh count."
})

ProgressSection:Button({
    Title = "Show Latest Progress",
    Icon = "list-check",
    Callback = function()
        local mapData, act = GetNextUncompleted(SelectedMode)

        if not mapData then
            Notify(
                "No Remaining Acts",
                "All listed acts in " .. tostring(SelectedMode) .. " are complete.",
                "check-circle"
            )
            return
        end

        Notify(
            "Next Uncompleted Stage",
            string.format(
                "%s | Act %d",
                tostring(mapData.name or mapData.id),
                act
            ),
            "map-pin"
        )
    end
})

--// Initialize visible selection labels
end

-- ============================================================
-- TRAIT AUTOMATION
-- ============================================================
do
    local State = SharedState
    local Traits = State.Traits
    local Config = State.Config or {}
    local Towers = State.Towers or {}
    local RemoteFolder = ReplicatedStorage:FindFirstChild("PixelTDRemotes")
    local TraitTab = HubWindow:Tab({ Title = "Traits", Icon = "sparkles" })
    local TraitSection = TraitTab:Section({ Title = "Auto Trait Reroll", Opened = true })

    local function ResolveRemote(name)
        local roots = {}
        if State.Remotes and typeof(State.Remotes) == "Instance" then
            table.insert(roots, State.Remotes)
        end
        if RemoteFolder then
            table.insert(roots, RemoteFolder)
        end
        for _, root in ipairs(roots) do
            local found = root:FindFirstChild(name)
            if found then
                return found
            end
        end
        return nil
    end

    local RollTraitRemote = ResolveRemote("RollTrait")
    local SetTraitFiltersRemote = ResolveRemote("SetTraitFilters")
    local TraitStatus = TraitSection:Paragraph({
        Title = "Status",
        Desc = "Select a unit and desired traits to begin.",
    })

    local function SetTraitStatus(value)
        pcall(function() TraitStatus:SetDesc(value) end)
    end

    local UnitEntries = {}
    local UnitMap = {}
    local UnitOptions = { "No eligible units" }
    local SelectedUnit
    local SelectedFilters = {}
    local DoubleTrait = State.Data and State.Data.traitDouble == true
    local TraitRunning = false
    local TraitToken = 0
    local UnitDropdown
    local AutoTraitToggle
    local DoubleTraitToggle

    local function RefreshTraitUnits()
        local options = {}
        local map = {}
        local ok, entries = pcall(State.ownedEntries or function() return {} end)
        if ok and type(entries) == "table" then
            for index, entry in ipairs(entries) do
                if type(entry) == "table" and entry.id and Towers[entry.id] then
                    local allowed = true
                    if type(State.placeable) == "function" then
                        local pOk, pValue = pcall(State.placeable, entry.id)
                        allowed = pOk and pValue == true
                    end
                    if allowed then
                        local tower = Towers[entry.id]
                        local unitName = tower.stats and tower.stats.name or entry.id
                        local copyName = entry.uid and ("UID " .. tostring(entry.uid)) or ("Plain #" .. tostring(index))
                        local label = tostring(unitName) .. " | " .. copyName
                        if map[label] then
                            label = label .. " [" .. tostring(entry.key or index) .. "]"
                        end
                        table.insert(options, label)
                        map[label] = {
                            id = entry.id,
                            uid = entry.uid,
                            key = tostring(entry.id) .. "#" .. tostring(entry.uid or "PLAIN"),
                            name = unitName,
                        }
                    end
                end
            end
        end
        if #options == 0 then
            options = { "No eligible units" }
        end
        UnitEntries = entries or {}
        UnitMap = map
        UnitOptions = options
        if UnitDropdown then
            pcall(function() UnitDropdown:Refresh(options) end)
            SelectedUnit = map[options[1]]
            if SelectedUnit then pcall(function() UnitDropdown:Select(options[1]) end) end
        end
        SetTraitStatus(tostring(#options == 1 and (map[options[1]] == nil and 0 or 1) or #options) .. " eligible unit option(s).")
    end

    local TraitIdByLabel = {}
    local TraitLabelById = {}
    local TraitOptions = {}
    if type(Traits) == "table" and type(Traits.List) == "table" then
        for _, trait in ipairs(Traits.List) do
            if type(trait) == "table" and trait.id then
                local label = string.format("%s [%s]", tostring(trait.name or trait.id), tostring(trait.id))
                table.insert(TraitOptions, label)
                TraitIdByLabel[label] = trait.id
                TraitLabelById[trait.id] = label
            end
        end
    end
    if #TraitOptions == 0 then
        TraitOptions = { "No traits available" }
    end

    UnitDropdown = TraitSection:Dropdown({
        Title = "Select Unit",
        Desc = "Choose the owned copy to reroll.",
        Values = UnitOptions,
        Value = UnitOptions[1],
        SearchBarEnabled = true,
        Callback = function(value)
            SelectedUnit = UnitMap[value]
        end,
    })

    TraitSection:Dropdown({
        Title = "Desired Traits",
        Desc = "Choose one or more traits that should stop the reroll.",
        Values = TraitOptions,
        Value = {},
        Multi = true,
        AllowNone = true,
        SearchBarEnabled = true,
        Callback = function(values)
            local updated = {}
            if type(values) == "table" then
                for _, label in ipairs(values) do
                    local id = TraitIdByLabel[label]
                    if id and Traits.byId[id] then
                        updated[id] = true
                    end
                end
            end
            SelectedFilters = updated
            if State.Data then
                State.Data.traitFilters = table.clone(updated)
            end
        end,
    })

    local requiredLevel = Config.DoubleTraitLevel or 20
    local function GetPlayerLevel()
        if type(Config.levelFromExp) == "function" then
            local ok, level = pcall(Config.levelFromExp, State.Data and State.Data.exp or 0)
            if ok and type(level) == "number" then return level end
        end
        return 0
    end

    DoubleTrait = DoubleTrait and GetPlayerLevel() >= requiredLevel
    DoubleTraitToggle = TraitSection:Toggle({
        Title = "Double Trait Filter",
        Desc = "Requires level " .. tostring(requiredLevel) .. ". When enabled, the game checks for a double-trait result.",
        Value = DoubleTrait,
        Callback = function(value)
            if value and GetPlayerLevel() < requiredLevel then
                DoubleTrait = false
                task.defer(function()
                    pcall(function() DoubleTraitToggle:Set(false) end)
                end)
                HubNotify("Double Trait Locked", "Reach level " .. tostring(requiredLevel) .. " first.", "lock")
                return
            end
            DoubleTrait = value == true
        end,
    })

    TraitSection:Button({
        Title = "Refresh Units",
        Icon = "refresh-cw",
        Callback = RefreshTraitUnits,
    })

    local function StopTrait(message)
        TraitRunning = false
        TraitToken += 1
        if AutoTraitToggle then
            task.defer(function() pcall(function() AutoTraitToggle:Set(false) end) end)
        end
        if message then SetTraitStatus(message) end
    end

    local function StartTrait()
        if TraitRunning then return true end
        if not SelectedUnit then
            HubNotify("Select a Unit", "Choose an eligible unit first.", "alert-circle")
            return false
        end
        local filterCount = 0
        local filters = table.clone(SelectedFilters)
        for id, enabled in pairs(filters) do
            if enabled and Traits.byId[id] then
                filterCount += 1
            else
                filters[id] = nil
            end
        end
        if filterCount == 0 then
            HubNotify("Select Traits", "Choose at least one desired trait.", "alert-circle")
            return false
        end
        if not RollTraitRemote or not SetTraitFiltersRemote then
            HubNotify("Trait Remotes Missing", "RollTrait or SetTraitFilters was not found.", "x")
            return false
        end
        if not State.Data or (State.Data.rerolls or 0) < 1 then
            HubNotify("No Rerolls", "You do not have any trait rerolls left.", "alert-circle")
            return false
        end
        local useDouble = DoubleTrait == true
        if useDouble and GetPlayerLevel() < requiredLevel then
            HubNotify("Double Trait Locked", "Reach level " .. tostring(requiredLevel) .. " first.", "lock")
            return false
        end
        local setOK, setError = pcall(function()
            SetTraitFiltersRemote:FireServer(filters, useDouble)
        end)
        if not setOK then
            HubNotify("Filter Error", tostring(setError), "x")
            return false
        end
        TraitRunning = true
        TraitToken += 1
        local token = TraitToken
        local target = { id = SelectedUnit.id, uid = SelectedUnit.uid }
        State.Data.traitFilters = table.clone(filters)
        State.Data.traitDouble = useDouble
        SetTraitStatus("Running on " .. tostring(SelectedUnit.name) .. ".")

        task.spawn(function()
            local attempts = 0
            local doubles = 0
            local stopReason = "Stopped."
            while TraitRunning and token == TraitToken do
                if not State.Data or (State.Data.rerolls or 0) < 1 then
                    stopReason = "No trait rerolls remaining."
                    break
                end
                local callOK, result = pcall(function()
                    return RollTraitRemote:InvokeServer(target.id, target.uid)
                end)
                if not callOK or type(result) ~= "table" or not result.ok then
                    stopReason = callOK and type(result) == "table" and tostring(result.reason or "Reroll failed.") or "Trait remote failed."
                    break
                end
                if type(result.traits) ~= "table" then
                    stopReason = "The server returned an invalid trait result."
                    break
                end
                local adoptOK, adoptError = pcall(State.adoptData, result.data)
                if not adoptOK then
                    stopReason = "Data update failed: " .. tostring(adoptError)
                    break
                end
                target.uid = result.uid
                SelectedUnit.uid = result.uid
                State.Data.traitFilters = table.clone(filters)
                State.Data.traitDouble = useDouble
                attempts += 1
                if #result.traits > 1 then doubles += 1 end
                if type(State.selectInventoryKey) == "function" and target.uid then
                    pcall(State.selectInventoryKey, tostring(target.id) .. "#" .. tostring(target.uid))
                end
                local hitOK, matched = pcall(Traits.hit, result.traits, filters, useDouble)
                if not hitOK then
                    stopReason = "Trait filter check failed."
                    break
                end
                SetTraitStatus(string.format("Rerolls: %d | Double traits: %d | Remaining: %d", attempts, doubles, State.Data.rerolls or 0))
                if matched then
                    stopReason = "Desired trait obtained!"
                    break
                end
                task.wait(0.12)
            end
            if token == TraitToken then
                TraitRunning = false
                if AutoTraitToggle then
                    task.defer(function() pcall(function() AutoTraitToggle:Set(false) end) end)
                end
                SetTraitStatus(string.format("%s Rerolls used: %d | Double traits: %d", stopReason, attempts, doubles))
            end
        end)
    end

    AutoTraitToggle = TraitSection:Toggle({
        Title = "Auto Trait Reroll",
        Desc = "Reroll until one of your selected traits is obtained, or rerolls run out.",
        Type = "Checkbox",
        Value = false,
        Callback = function(value)
            if value then
                if not StartTrait() then
                    task.defer(function() pcall(function() AutoTraitToggle:Set(false) end) end)
                end
            elseif TraitRunning then
                StopTrait("Stopped by user.")
            end
        end,
    })

    TraitSection:Button({
        Title = "Stop Auto Trait",
        Icon = "square",
        Callback = function() StopTrait("Stopped by user.") end,
    })

    RegisterCleanup(function()
        TraitRunning = false
        TraitToken += 1
    end)

    RefreshTraitUnits()
end

-- ============================================================
-- REWARDS: CODE REDEMPTION, PLAYTIME GIFTS, ADVENT
-- ============================================================
do
    local CODES = {
        "PATCH1!",
        "RESTART",
        "THANKYOUFORSUPPORT",
        "PRESENTS",
        "RELEASE",
    }
    local REDEEM_DELAY = 1.5
    local CHECK_INTERVAL = 3

    local RewardsTab = HubWindow:Tab({ Title = "Rewards", Icon = "gift" })
    local RedeemSection = RewardsTab:Section({ Title = "Code Redemption", Opened = true })
    local GiftsSection = RewardsTab:Section({ Title = "Playtime Gifts", Opened = true })
    local AdventSection = RewardsTab:Section({ Title = "Advent Calendar", Opened = true })

    local function Notify(title, content, icon, duration)
        HubNotify(title, content, icon, duration)
    end

    local function FormatReward(reward)
        if type(reward) ~= "table" then return "?" end
        local parts = {}
        if (reward.gems or 0) > 0 then table.insert(parts, reward.gems .. " gems") end
        if (reward.rerolls or 0) > 0 then table.insert(parts, reward.rerolls .. " rerolls") end
        if (reward.xmas or 0) > 0 then table.insert(parts, reward.xmas .. " snowflakes") end
        for id, count in pairs(reward.units or {}) do
            table.insert(parts, (count > 1 and count .. "x " or "") .. tostring(id))
        end
        for id, count in pairs(reward.items or {}) do
            table.insert(parts, (count > 1 and count .. "x " or "") .. tostring(id))
        end
        for id, count in pairs(reward.boosts or {}) do
            table.insert(parts, tostring(id) .. " " .. tostring(count) .. "s")
        end
        return #parts > 0 and table.concat(parts, ", ") or "nothing"
    end

    -- Code redemption remote can be exposed under ReplicatedStorage or player UI containers.
    local function FindRedeemRemote()
        local playerScripts = LocalPlayer:FindFirstChild("PlayerScripts")
        local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        for _, root in ipairs({ ReplicatedStorage, playerScripts, playerGui }) do
            if root then
                for _, object in ipairs(root:GetDescendants()) do
                    if object.Name == "RedeemCode" and object:IsA("RemoteFunction") then
                        return object
                    end
                end
            end
        end
        return nil
    end

    local RedeemRemote = FindRedeemRemote()
    if not RedeemRemote then
        task.wait(2)
        RedeemRemote = FindRedeemRemote()
    end

    local function RedeemCode(code)
        if not RedeemRemote then return false, "RedeemCode remote not found" end
        local callOK, result = pcall(RedeemRemote.InvokeServer, RedeemRemote, code)
        if not callOK then return false, "Remote error" end
        if type(result) ~= "table" then return false, "Bad response" end
        if result.ok then return true, FormatReward(result.reward) end
        return false, result.reason or (result.locked and "Locked" or "Failed")
    end

    local redeemRunning = false
    local redeemToken = 0
    local RedeemToggle
    local RedeemStatus = RedeemSection:Paragraph({
        Title = "Status",
        Desc = RedeemRemote and (tostring(#CODES) .. " codes ready.") or "RedeemCode remote not found. Re-execute in-game when available.",
    })

    local function SetRedeemStatus(value)
        pcall(function() RedeemStatus:SetDesc(value) end)
    end

    local function RunRedeem()
        if redeemRunning then return end
        if not RedeemRemote then
            Notify("Auto Redeem", "RedeemCode remote not found. Re-execute in-game.", "x", 5)
            return
        end
        redeemRunning = true
        redeemToken += 1
        local token = redeemToken
        SetRedeemStatus("Redeeming codes...")
        task.spawn(function()
            local processed = 0
            for _, originalCode in ipairs(CODES) do
                if token ~= redeemToken or not redeemRunning then break end
                local code = string.upper(originalCode)
                local success, message = RedeemCode(code)
                Notify(success and ("✔ " .. code) or ("✘ " .. code), message, success and "check" or "x", 3)
                processed += 1
                if processed < #CODES then
                    local elapsed = 0
                    while elapsed < REDEEM_DELAY and token == redeemToken and redeemRunning do
                        task.wait(0.1)
                        elapsed += 0.1
                    end
                end
            end
            if token == redeemToken then
                redeemRunning = false
                SetRedeemStatus(string.format("Processed %d/%d code(s).", processed, #CODES))
                if RedeemToggle then task.defer(function() pcall(function() RedeemToggle:Set(false) end) end) end
                Notify("Auto Redeem", "Processed " .. tostring(processed) .. "/" .. tostring(#CODES) .. " code(s).", "info")
            end
        end)
    end

    RedeemToggle = RedeemSection:Toggle({
        Title = "Auto Redeem Codes",
        Desc = ("Redeem %d codes automatically."):format(#CODES),
        Type = "Checkbox",
        Value = false,
        Callback = function(value)
            if value then
                RunRedeem()
            elseif redeemRunning then
                redeemRunning = false
                redeemToken += 1
                SetRedeemStatus("Stopped.")
            end
        end,
    })

    RedeemSection:Button({
        Title = "Redeem All Now",
        Icon = "ticket",
        Callback = RunRedeem,
    })

    -- Gifts and Advent follow the supplied ClientState/ReplicatedStorage modules.
    local GiftsState = SharedState
    local GiftsRemote
    local AdventRemote
    local GiftsModule
    local AdventModule
    local giftSetupError

    local okGiftsModule, giftsModuleResult = pcall(function()
        return require(ReplicatedStorage:WaitForChild("PixelTD"):WaitForChild("Gifts"))
    end)
    if okGiftsModule and type(giftsModuleResult) == "table" and type(giftsModuleResult.Times) == "table" then
        GiftsModule = giftsModuleResult
    else
        giftSetupError = "Gifts module not available."
    end

    local remotesRoot = GiftsState.Remotes
    if remotesRoot and typeof(remotesRoot) == "Instance" then
        local remoteOK, remoteValue = pcall(function() return remotesRoot:WaitForChild("Gifts", 5) end)
        if remoteOK then GiftsRemote = remoteValue end
        local adventOK, adventValue = pcall(function() return remotesRoot:WaitForChild("Advent", 5) end)
        if adventOK then AdventRemote = adventValue end
    end

    -- Some releases expose the rewards remotes in PixelTDRemotes instead.
    if not GiftsRemote and SharedRemoteFolder then GiftsRemote = SharedRemoteFolder:FindFirstChild("Gifts") end
    if not AdventRemote and SharedRemoteFolder then AdventRemote = SharedRemoteFolder:FindFirstChild("Advent") end

    local okAdventModule, adventModuleResult = pcall(function()
        return require(ReplicatedStorage:WaitForChild("PixelTD"):WaitForChild("Advent"))
    end)
    if okAdventModule and type(adventModuleResult) == "table" then
        AdventModule = adventModuleResult
    end

    local function GetGiftState()
        local data = GiftsState.Data
        if not data or not GiftsModule then return nil, 0, {}, nil end
        local now = workspace:GetServerTimeNow()
        local currentDay = GiftsModule.day(now)
        local playSeconds = 0
        if LocalPlayer:GetAttribute("PlayDay") == currentDay then
            playSeconds = tonumber(LocalPlayer:GetAttribute("PlaySecs")) or 0
        end
        local claimed = {}
        if data.pt and data.pt.d == currentDay and type(data.pt.g) == "table" then
            claimed = data.pt.g
        end
        local vipRemaining
        local vipCallOK, isVip = pcall(GiftsModule.isVip, data)
        if vipCallOK and isVip then
            if type(data.vip4) == "table" then
                vipRemaining = math.max(0, (tonumber(data.vip4.n) or 0) - now)
            else
                vipRemaining = 0
            end
        end
        return data, playSeconds, claimed, vipRemaining
    end

    local function ApplyGiftResponse(response)
        if type(response) == "table" and response.ok then
            if GiftsState.Data then
                if type(response.pt) == "table" then GiftsState.Data.pt = response.pt end
                if type(response.vip4) == "table" then GiftsState.Data.vip4 = response.vip4 end
            end
            return true
        end
        return false
    end

    local function CallGift(index)
        if not GiftsRemote then return nil end
        local callOK, response = pcall(function() return GiftsRemote:InvokeServer("gift", index) end)
        return callOK and response or nil
    end

    local function CallVip()
        if not GiftsRemote then return nil end
        local callOK, response = pcall(function() return GiftsRemote:InvokeServer("vip") end)
        return callOK and response or nil
    end

    local function ClaimAdvent()
        if not AdventRemote or not AdventModule or not AdventModule.Enabled then return nil end
        local now = workspace:GetServerTimeNow()
        local day = AdventModule.today(now)
        if not day then return nil end
        local adventData = {}
        if GiftsState.Data and type(GiftsState.Data.adv) == "table" then
            adventData = GiftsState.Data.adv
        end
        local stateOK, stateValue = pcall(AdventModule.state, adventData, day, now)
        if not stateOK or stateValue ~= "today" then return nil end
        local callOK, response = pcall(function() return AdventRemote:InvokeServer("claim") end)
        if not callOK or type(response) ~= "table" or not response.ok then return nil end
        if GiftsState.Data and type(response.adv) == "table" then
            GiftsState.Data.adv = response.adv
        end
        return response
    end

    local giftsRunning = false
    local giftsToken = 0
    local giftClaims = 0
    local GiftsToggle
    local GiftsStatus = GiftsSection:Paragraph({
        Title = "Status",
        Desc = GiftsRemote and GiftsModule and "Waiting for available playtime rewards." or (giftSetupError or "Gifts remote/module not available."),
    })

    local function SetGiftsStatus(value)
        pcall(function() GiftsStatus:SetDesc(value) end)
    end

    local function DoGiftRound()
        local data, playSeconds, claimed, vipRemaining = GetGiftState()
        if not data or not data.tutorialDone then return 0 end
        local collected = 0
        for index = 1, #GiftsModule.Times do
            if not giftsRunning then break end
            if not claimed[tostring(index)] then
                local readyOK, ready = pcall(GiftsModule.ready, index, playSeconds)
                if readyOK and ready then
                    local response = CallGift(index)
                    if ApplyGiftResponse(response) then
                        collected += 1
                        giftClaims += 1
                        local rarity = tostring(response.rarity or "")
                        Notify((rarity ~= "" and (rarity:upper() .. " ") or "") .. "Gift #" .. index, FormatReward(response.reward), "gift")
                        data, playSeconds, claimed, vipRemaining = GetGiftState()
                    end
                end
            end
        end
        if giftsRunning and vipRemaining and vipRemaining <= 0 then
            local response = CallVip()
            if ApplyGiftResponse(response) then
                collected += 1
                giftClaims += 1
                Notify("VIP Reward", FormatReward(response.reward), "crown")
            end
        end
        return collected
    end

    GiftsToggle = GiftsSection:Toggle({
        Title = "Auto Claim Playtime Gifts",
        Desc = "Claim available playtime gifts and VIP rewards.",
        Type = "Checkbox",
        Value = false,
        Callback = function(value)
            if not value then
                giftsRunning = false
                giftsToken += 1
                SetGiftsStatus("Stopped. Total claimed: " .. tostring(giftClaims))
                return
            end
            if giftsRunning then return end
            if not GiftsRemote or not GiftsModule then
                Notify("Auto Gifts", giftSetupError or "Gifts remote/module not available.", "x", 5)
                task.defer(function() pcall(function() GiftsToggle:Set(false) end) end)
                return
            end
            giftsRunning = true
            giftsToken += 1
            local token = giftsToken
            giftClaims = 0
            SetGiftsStatus("Running...")
            task.spawn(function()
                while giftsRunning and token == giftsToken do
                    DoGiftRound()
                    SetGiftsStatus("Running — " .. tostring(giftClaims) .. " claimed this session.")
                    local waited = 0
                    while waited < CHECK_INTERVAL and giftsRunning and token == giftsToken do
                        task.wait(0.25)
                        waited += 0.25
                    end
                end
            end)
        end,
    })

    local adventRunning = false
    local adventToken = 0
    local adventClaims = 0
    local AdventToggle
    local AdventStatus = AdventSection:Paragraph({
        Title = "Status",
        Desc = AdventRemote and AdventModule and "Waiting for today's Advent reward." or "Advent remote/module not available.",
    })

    local function SetAdventStatus(value)
        pcall(function() AdventStatus:SetDesc(value) end)
    end

    AdventToggle = AdventSection:Toggle({
        Title = "Auto Claim Advent",
        Desc = "Claim today's Advent reward as soon as it becomes available.",
        Type = "Checkbox",
        Value = false,
        Callback = function(value)
            if not value then
                adventRunning = false
                adventToken += 1
                SetAdventStatus("Stopped. Total claimed: " .. tostring(adventClaims))
                return
            end
            if adventRunning then return end
            if not AdventRemote or not AdventModule then
                Notify("Advent Unavailable", "Advent remote/module not loaded.", "x", 4)
                task.defer(function() pcall(function() AdventToggle:Set(false) end) end)
                return
            end
            adventRunning = true
            adventToken += 1
            local token = adventToken
            adventClaims = 0
            task.spawn(function()
                while adventRunning and token == adventToken do
                    local response = ClaimAdvent()
                    if response then
                        adventClaims += 1
                        local day = tonumber(response.day) or 0
                        local title = (day == (AdventModule.Last or 0)) and "Merry Christmas!" or ("Dec " .. tostring(day))
                        Notify("Advent — " .. title, FormatReward(response.reward), "calendar")
                    end
                    SetAdventStatus("Running — " .. tostring(adventClaims) .. " claimed this session.")
                    local waited = 0
                    while waited < CHECK_INTERVAL and adventRunning and token == adventToken do
                        task.wait(0.25)
                        waited += 0.25
                    end
                end
            end)
        end,
    })

    AdventSection:Button({
        Title = "Claim Today's Advent Gift",
        Icon = "calendar-check",
        Callback = function()
            if not AdventRemote or not AdventModule then
                Notify("Advent Unavailable", "Advent remote/module not loaded.", "x")
                return
            end
            local response = ClaimAdvent()
            if response then
                Notify("Advent Reward", FormatReward(response.reward), "gift")
            else
                Notify("Advent Reward", "Today's reward is not ready or has already been claimed.", "info")
            end
        end,
    })

    RegisterCleanup(function()
        redeemRunning = false
        redeemToken += 1
        giftsRunning = false
        giftsToken += 1
        adventRunning = false
        adventToken += 1
    end)
end

-- ============================================================
-- CHANGELOG
-- ============================================================
do
    local ChangelogTab = HubWindow:Tab({ Title = "Changelog", Icon = "scroll-text" })
    local Latest = ChangelogTab:Section({ Title = "Unified Hub", Opened = true })
    Latest:Paragraph({
        Title = "Unified Interface",
        Desc = "All available Pixel TD tools are now organized in one WindUI window with separate tabs.",
    })
    Latest:Paragraph({
        Title = "Battle & Placement",
        Desc = "Auto start, auto skip, speed control, automatic upgrades, quick placement, unit placement, forfeit, and automatic next or retry.",
    })
    Latest:Paragraph({
        Title = "Inventory & Traits",
        Desc = "Unit evolution, best-unit equipment, unequip all, multi-select selling, and automatic trait rerolling.",
    })
    Latest:Paragraph({
        Title = "Modes & Party",
        Desc = "Story, Raid, and Dungeon selection, stage progression, lobby controls, and party auto start.",
    })
    Latest:Paragraph({
        Title = "Rewards",
        Desc = "Code redemption, playtime gifts, VIP rewards, and Advent calendar claiming.",
    })
    Latest:Paragraph({
        Title = "Organization",
        Desc = "Controls are grouped into focused tabs with descriptions, dropdowns, toggles, and buttons.",
    })
end

HubNotify("Pixel TD Hub", "Unified automation loaded. Press RightShift to show or hide the window.", "check-circle", 5)
