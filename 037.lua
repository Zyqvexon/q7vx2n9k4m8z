local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
    return
end

local ENV = _G
if type(getgenv) == "function" then
    local ok, sharedEnv = pcall(getgenv)
    if ok and type(sharedEnv) == "table" then
        ENV = sharedEnv
    end
end

if type(ENV.BLOX_LOOT_CLEANUP) == "function" then
    pcall(ENV.BLOX_LOOT_CLEANUP)
end

local LIBRARY_URL = "https://raw.githubusercontent.com/Zyqvexon/xrjrxjzkea/refs/heads/main/Zv7x-n0r4-k2mz"

local Library
local libraryOk, libraryResult = pcall(function()
    assert(type(loadstring) == "function", "loadstring is not available in this environment")
    local source = game:HttpGet(LIBRARY_URL)
    local loader = loadstring(source)
    assert(type(loader) == "function", "Graphite library did not compile")
    return loader()
end)

if not libraryOk or type(libraryResult) ~= "table" or type(libraryResult.CreateWindow) ~= "function" then
    warn("Could not load the Graphite UI library: " .. tostring(libraryResult))
    return
end
Library = libraryResult

local CONFIG = {
    AutoAttack = true,
    AttackInterval = 0.12,
    AttackRange = 12,
    NoAnimLock = true,

    AutoTargetPlayers = false,
    PlayerRange = 150,
    TargetPlayerIds = {},
    KillAuraPlayers = false,
    KillAuraRange = 40,

    AutoFarm = false,
    FarmRange = 500,
    FarmMovement = "Tween",
    FarmTweenSpeed = 100,
    FarmStandOff = 2.5,
    FarmEngageDistance = 3.5,
    FarmMobs = {},
    AutoBossFarm = false,
    AutoWorldBoss = false,
    PrioritizeBosses = true,
    BossEnemies = {},
    PrioritizeRareEnemies = false,

    AutoLoot = true,
    LootRange = 80,
    LootDelay = 0.30,
    PickupRunes = true,
    PickupMaterials = true,
    PickupAll = false,
    LootMinRarity = "Any",
    LootItems = {},
    LootNotifications = true,
    LootESPLabels = false,
    AutoChest = false,
    ChestRange = 100,
    ChestDelay = 0.4,

    AutoEquipBestWeapon = false,
    AutoUsePotions = false,
    PotionItems = {},
    PotionInterval = 8,

    PlayerESP = false,
    LootESP = false,
    WalkSpeedEnabled = false,
    WalkSpeed = 25,
    GodMode = false,
}

local CONFIG_PATH = "BloxLoot_Config.json"

local function listFromMap(map)
    local values = {}
    for key, enabled in pairs(map or {}) do
        if enabled then
            table.insert(values, tostring(key))
        end
    end
    table.sort(values)
    return values
end

local function saveConfig()
    if type(writefile) ~= "function" then
        return false, "File writing is unavailable in this executor"
    end

    local data = {}
    for key, value in pairs(CONFIG) do
        if type(value) == "boolean" or type(value) == "number" or type(value) == "string" then
            data[key] = value
        end
    end
    data.FarmMobs = listFromMap(CONFIG.FarmMobs)
    data.TargetPlayerIds = {}
    for userId, enabled in pairs(CONFIG.TargetPlayerIds) do
        if enabled then
            table.insert(data.TargetPlayerIds, tonumber(userId) or userId)
        end
    end
    data.LootItems = listFromMap(CONFIG.LootItems)
    data.PotionItems = listFromMap(CONFIG.PotionItems)
    data.BossEnemies = listFromMap(CONFIG.BossEnemies)

    local ok, encoded = pcall(function()
        return HttpService:JSONEncode(data)
    end)
    if not ok then
        return false, tostring(encoded)
    end

    local written, err = pcall(writefile, CONFIG_PATH, encoded)
    return written, written and "Configuration saved" or tostring(err)
end

local function loadConfig()
    if type(isfile) ~= "function" or type(readfile) ~= "function" then
        return false, "File reading is unavailable in this executor"
    end
    local exists, present = pcall(isfile, CONFIG_PATH)
    if not exists or not present then
        return false, "No saved configuration found"
    end

    local readOk, raw = pcall(readfile, CONFIG_PATH)
    if not readOk then
        return false, tostring(raw)
    end
    local decodeOk, data = pcall(function()
        return HttpService:JSONDecode(raw)
    end)
    if not decodeOk or type(data) ~= "table" then
        return false, "Saved configuration is invalid"
    end

    for key, value in pairs(data) do
        local current = CONFIG[key]
        if current ~= nil and type(current) == type(value)
            and key ~= "FarmMobs" and key ~= "TargetPlayerIds" and key ~= "LootItems" and key ~= "PotionItems" and key ~= "BossEnemies" then
            CONFIG[key] = value
        end
    end

    CONFIG.FarmMobs = {}
    for _, key in ipairs(type(data.FarmMobs) == "table" and data.FarmMobs or {}) do
        CONFIG.FarmMobs[tostring(key)] = true
    end
    CONFIG.TargetPlayerIds = {}
    for _, userId in ipairs(type(data.TargetPlayerIds) == "table" and data.TargetPlayerIds or {}) do
        CONFIG.TargetPlayerIds[tonumber(userId) or userId] = true
    end
    CONFIG.LootItems = {}
    for _, name in ipairs(type(data.LootItems) == "table" and data.LootItems or {}) do
        CONFIG.LootItems[tostring(name)] = true
    end
    CONFIG.PotionItems = {}
    for _, name in ipairs(type(data.PotionItems) == "table" and data.PotionItems or {}) do
        CONFIG.PotionItems[tostring(name)] = true
    end
    CONFIG.BossEnemies = {}
    for _, enemyId in ipairs(type(data.BossEnemies) == "table" and data.BossEnemies or {}) do
        CONFIG.BossEnemies[tostring(enemyId)] = true
    end
    return true, "Configuration loaded"
end

loadConfig()

local function sanitizeConfig()
    local bounds = {
        AttackInterval = { 0.05, 0.50, 0.12 },
        AttackRange = { 5, 30, 12 },
        PlayerRange = { 10, 300, 150 },
        KillAuraRange = { 5, 200, 40 },
        FarmRange = { 50, 1000, 500 },
        FarmTweenSpeed = { 20, 250, 100 },
        FarmStandOff = { 1.5, 8, 2.5 },
        FarmEngageDistance = { 3, 10, 3.5 },
        LootRange = { 10, 300, 80 },
        LootDelay = { 0.25, 2, 0.30 },
        ChestRange = { 10, 300, 100 },
        ChestDelay = { 0.25, 2, 0.4 },
        PotionInterval = { 3, 60, 8 },
        WalkSpeed = { 16, 120, 25 },
    }

    for key, range in pairs(bounds) do
        local value = tonumber(CONFIG[key])
        if not value or value ~= value then
            value = range[3]
        end
        CONFIG[key] = math.clamp(value, range[1], range[2])
    end

    if CONFIG.FarmMovement ~= "Tween" and CONFIG.FarmMovement ~= "Teleport" then
        CONFIG.FarmMovement = "Tween"
    end

    local rarities = {
        Any = true,
        Common = true,
        Uncommon = true,
        Rare = true,
        Epic = true,
        Legendary = true,
        Mythic = true,
    }
    if not rarities[CONFIG.LootMinRarity] then
        CONFIG.LootMinRarity = "Any"
    end
end

sanitizeConfig()

local S = {
    Running = true,
    Character = nil,
    Humanoid = nil,
    Root = nil,
    OriginalWalkSpeed = nil,
    GodMaxHealthBefore = nil,
    GodApplied = false,
    FarmTween = nil,
    FarmTweenTarget = nil,
    FarmTweenGoal = nil,
    FarmTweenConnection = nil,
    LootTween = nil,
    LootTweenTarget = nil,
    LootTweenGoal = nil,
    LootTweenConnection = nil,
    LootPriorityActive = false,
    LootPriorityLabel = nil,
    LastWorkspaceMobScan = 0,
    WorkspaceCandidates = setmetatable({}, { __mode = "k" }),
    WorkspaceCandidatesSeeded = false,
    LootMetadataCache = setmetatable({}, { __mode = "k" }),
    LastDashboardUpdate = 0,
    LastPotionDropdownRefresh = 0,
    MobCache = {},
    LootCache = {},
    LootAttempts = {},
    PlayerHighlights = {},
    LootHighlights = {},
    Connections = {},
    MobDropdown = nil,
    MobOptionSignature = nil,
    MobOptionToKey = {},
    PlayerDropdown = nil,
    PlayerOptionMap = {},
    LootItemDropdown = nil,
    PotionDropdown = nil,
    PotionOptionToId = {},
    BossDropdown = nil,
    BossOptionMap = {},
    BossOptionSignature = nil,
    AutoAssignLabel = nil,
    LootOptionSignature = nil,
    PotionOptionSignature = nil,
    LootBillboards = {},
    ChestCache = {},
    ChestAttempts = {},
    PendingLoot = {},
    TrackedMobHumanoids = {},
    SessionStarted = os.clock(),
    Kills = 0,
    LootCollected = 0,
    CurrentTarget = "Idle",
    TargetHumanoid = nil,
    LastPotionUse = 0,
    PotionBusy = false,
    LastEquipCheck = 0,
    StatusLabel = nil,
    TargetLabel = nil,
    StatsLabel = nil,
}

local Window
local refreshMobDropdown
local refreshBossDropdown

local function trackConnection(connection)
    table.insert(S.Connections, connection)
    return connection
end

local function addWorkspaceCandidate(instance)
    if instance:IsA("ProximityPrompt") or instance:IsA("ClickDetector") or instance:IsA("Model") then
        S.WorkspaceCandidates[instance] = true
    elseif instance:IsA("BasePart") and not instance:FindFirstAncestorOfClass("Model") then
        S.WorkspaceCandidates[instance] = true
    end
end

trackConnection(Workspace.DescendantAdded:Connect(addWorkspaceCandidate))
trackConnection(Workspace.DescendantRemoving:Connect(function(instance)
    S.WorkspaceCandidates[instance] = nil
    S.LootMetadataCache[instance] = nil
end))

local function seedWorkspaceCandidates()
    if S.WorkspaceCandidatesSeeded then
        return
    end
    S.WorkspaceCandidatesSeeded = true
    local stack = Workspace:GetChildren()
    local scanned = 0
    while #stack > 0 do
        local instance = table.remove(stack)
        addWorkspaceCandidate(instance)
        scanned = scanned + 1
        for _, child in ipairs(instance:GetChildren()) do
            stack[#stack + 1] = child
        end
        if scanned % 350 == 0 then
            task.wait()
        end
    end
    table.clear(stack)
end

local function cancelFarmTween()
    local tween = S.FarmTween
    local connection = S.FarmTweenConnection
    S.FarmTween = nil
    S.FarmTweenTarget = nil
    S.FarmTweenGoal = nil
    S.FarmTweenConnection = nil
    if connection then
        pcall(function()
            connection:Disconnect()
        end)
    end
    if tween then
        pcall(function()
            tween:Cancel()
        end)
    end
end

local function cancelLootTween()
    local tween = S.LootTween
    local connection = S.LootTweenConnection
    S.LootTween = nil
    S.LootTweenTarget = nil
    S.LootTweenGoal = nil
    S.LootTweenConnection = nil
    if connection then
        pcall(function()
            connection:Disconnect()
        end)
    end
    if tween then
        pcall(function()
            tween:Cancel()
        end)
    end
end

local function restoreGodMode()
    local humanoid = S.Humanoid
    if S.GodApplied and humanoid and humanoid.Parent and S.GodMaxHealthBefore then
        pcall(function()
            humanoid.MaxHealth = S.GodMaxHealthBefore
            humanoid.Health = math.min(humanoid.Health, S.GodMaxHealthBefore)
        end)
    end
    S.GodMaxHealthBefore = nil
    S.GodApplied = false
end

local function destroyHighlight(highlight)
    if highlight then
        pcall(function()
            highlight:Destroy()
        end)
    end
end

local function clearHighlights()
    for player, data in pairs(S.PlayerHighlights) do
        destroyHighlight(data.Highlight)
        S.PlayerHighlights[player] = nil
    end
    for object, highlight in pairs(S.LootHighlights) do
        destroyHighlight(highlight)
        S.LootHighlights[object] = nil
    end
    for object, gui in pairs(S.LootBillboards) do
        if gui then
            gui:Destroy()
        end
        S.LootBillboards[object] = nil
    end
    for humanoid, connection in pairs(S.TrackedMobHumanoids) do
        if connection then
            connection:Disconnect()
        end
        S.TrackedMobHumanoids[humanoid] = nil
    end
end

local function stop(unloadWindow)
    if not S.Running then
        return
    end

    S.Running = false
    S.LootPriorityActive = false
    S.LootPriorityLabel = nil
    cancelFarmTween()
    cancelLootTween()
    restoreGodMode()

    if S.Humanoid and S.OriginalWalkSpeed ~= nil then
        pcall(function()
            S.Humanoid.WalkSpeed = S.OriginalWalkSpeed
        end)
    end

    clearHighlights()

    for _, connection in ipairs(S.Connections) do
        pcall(function()
            connection:Disconnect()
        end)
    end
    table.clear(S.Connections)

    if ENV.BLOX_LOOT_CLEANUP == stop then
        ENV.BLOX_LOOT_CLEANUP = nil
    end

    if unloadWindow and Window and not Window.destroyed then
        pcall(function()
            Window:Destroy()
        end)
    end
end

ENV.BLOX_LOOT_CLEANUP = stop

local characterToken = 0
local function bindCharacter(character)
    characterToken = characterToken + 1
    local token = characterToken

    S.Character = character
    S.Humanoid = nil
    S.Root = nil
    S.OriginalWalkSpeed = nil
    S.GodMaxHealthBefore = nil
    S.GodApplied = false
    S.LootPriorityActive = false
    S.LootPriorityLabel = nil
    cancelFarmTween()
    cancelLootTween()

    task.spawn(function()
        local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 10)
        local root = character:FindFirstChild("HumanoidRootPart") or character:WaitForChild("HumanoidRootPart", 10)

        if not S.Running or token ~= characterToken or not character.Parent then
            return
        end

        S.Humanoid = humanoid
        S.Root = root
        if humanoid then
            S.OriginalWalkSpeed = humanoid.WalkSpeed
        end
    end)
end

if LocalPlayer.Character then
    bindCharacter(LocalPlayer.Character)
end

trackConnection(LocalPlayer.CharacterAdded:Connect(bindCharacter))
trackConnection(LocalPlayer.CharacterRemoving:Connect(function(character)
    if S.Character == character then
        characterToken = characterToken + 1
        S.Character = nil
        S.Humanoid = nil
        S.Root = nil
        S.OriginalWalkSpeed = nil
        S.GodMaxHealthBefore = nil
        S.GodApplied = false
        S.LootPriorityActive = false
            S.LootPriorityLabel = nil
        cancelFarmTween()
        cancelLootTween()
    end
end))

local function getEquippedTool()
    if not S.Character then
        return nil
    end
    return S.Character:FindFirstChildOfClass("Tool")
end

local function facePosition(position)
    local root = S.Root
    if not root or not root.Parent then
        return
    end

    local origin = root.Position
    local direction = Vector3.new(position.X - origin.X, 0, position.Z - origin.Z)
    if direction.Magnitude > 0.01 then
        root.CFrame = CFrame.lookAt(origin, origin + direction.Unit)
    end
end

local function stopIdleAnimations()
    local humanoid = S.Humanoid
    if not humanoid then
        return
    end

    local animator = humanoid:FindFirstChildOfClass("Animator")
    if not animator then
        return
    end

    local ok, tracks = pcall(function()
        return animator:GetPlayingAnimationTracks()
    end)
    if not ok or type(tracks) ~= "table" then
        return
    end

    for _, track in ipairs(tracks) do
        local name = track.Name
        if name == "Animation1" or name == "ToolNoneAnim" then
            pcall(function()
                track:Stop(0.10)
            end)
        end
    end
end

local function activateTool()
    local tool = getEquippedTool()
    if not tool then
        return
    end

    pcall(function()
        tool:Activate()
    end)
end

local function getPlayerRoot(player)
    local character = player and player.Character
    if not character then
        return nil
    end

    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local root = character:FindFirstChild("HumanoidRootPart")
    if not humanoid or humanoid.Health <= 0 or not root then
        return nil
    end
    return root
end

local function findNearestPlayer(range, selectedOnly)
    local root = S.Root
    if not root then
        return nil, nil, math.huge
    end

    local bestPlayer, bestRoot
    local bestDistance = range or math.huge
    local origin = root.Position

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local isSelected = CONFIG.TargetPlayerIds[player.UserId] == true
            if not selectedOnly or isSelected then
                local targetRoot = getPlayerRoot(player)
                if targetRoot then
                    local distance = (targetRoot.Position - origin).Magnitude
                    if distance <= bestDistance then
                        bestPlayer = player
                        bestRoot = targetRoot
                        bestDistance = distance
                    end
                end
            end
        end
    end

    return bestPlayer, bestRoot, bestDistance
end

local EnemyNameById = {}
local BossEnemyNameById = {}
local ConsumableConfig = {}
local LootNameById = {}
local LootTypeById = {}
local normalizeEnemyName

local function loadConsumableDefinitions()
    local configs = ReplicatedStorage:FindFirstChild("Configs")
    local module = configs and configs:FindFirstChild("ConsumableConfig")
    if not module or not module:IsA("ModuleScript") then
        return
    end
    local ok, data = pcall(require, module)
    if not ok or type(data) ~= "table" then
        return
    end
    ConsumableConfig = data
    for itemId, item in pairs(data) do
        if type(item) == "table" and item.Actor == "BossRune" and type(item.EnemyIds) == "string" then
            local bossName = normalizeEnemyName(item.Name) or tostring(itemId)
            bossName = bossName:gsub("%s+[Rr]une$", "")
            BossEnemyNameById[item.EnemyIds] = bossName
            EnemyNameById[item.EnemyIds] = bossName
        end
    end
end

normalizeEnemyName = function(value)
    if type(value) ~= "string" then
        return nil
    end
    value = value:gsub("^%s+", ""):gsub("%s+$", "")
    value = value:gsub("^[Dd]efeat%s+", ""):gsub("^[Kk]ill%s+", "")
    if value == "" then
        return nil
    end
    return value
end

local function loadEnemyNames()
    local configs = ReplicatedStorage:FindFirstChild("Configs")
    if not configs then
        return
    end

    local materialConfig = configs:FindFirstChild("MaterialConfig")
    if materialConfig and materialConfig:IsA("ModuleScript") then
        local ok, data = pcall(require, materialConfig)
        if ok and type(data) == "table" then
            for _, item in pairs(data) do
                if type(item) == "table" and type(item.Id) == "string" and type(item.ObtainMethod) == "string" then
                    local enemyId = item.Id:match("^(%d+_%d+_%d+)_%d+$")
                    local obtainedFrom = item.ObtainMethod:match("^[Ff]rom%s+(.+)$")
                    if enemyId and obtainedFrom and not EnemyNameById[enemyId] then
                        local name = obtainedFrom:match("^([^、,;]+)")
                        name = normalizeEnemyName(name)
                        if name then
                            EnemyNameById[enemyId] = name
                        end
                    end
                end
            end
        end
    end

    local questConfig = configs:FindFirstChild("QuestConfig")
    if questConfig and questConfig:IsA("ModuleScript") then
        local ok, data = pcall(require, questConfig)
        if ok and type(data) == "table" then
            for _, quest in pairs(data) do
                if type(quest) == "table" and quest.CondType == "DefeatEnemy" then
                    local name = normalizeEnemyName(quest.Description)
                    if name then
                        for index = 1, 4 do
                            local itemType = quest["CondItemType" .. index]
                            local enemyId = quest["CondItemId" .. index]
                            if itemType == "Enemy" and enemyId ~= nil then
                                EnemyNameById[tostring(enemyId)] = name
                            end
                        end
                    end
                end
            end
        end
    end
end

loadEnemyNames()
loadConsumableDefinitions()

local function loadLootDisplayNames()
    local configs = ReplicatedStorage:FindFirstChild("Configs")
    if not configs then
        return
    end

    for _, configName in ipairs({ "MaterialConfig", "ConsumableConfig" }) do
        local module = configs:FindFirstChild(configName)
        if module and module:IsA("ModuleScript") then
            local ok, data = pcall(require, module)
            if ok and type(data) == "table" then
                for key, definition in pairs(data) do
                    if type(definition) == "table" and type(definition.Name) == "string" then
                        local itemId = tostring(definition.Id or key)
                        LootNameById[itemId] = definition.Name
                        LootTypeById[itemId] = configName == "MaterialConfig" and "Material" or "Consumable"
                    end
                end
            end
        end
    end
end

loadLootDisplayNames()

local function getModelValue(model, name)
    local attribute = model:GetAttribute(name)
    if attribute ~= nil and tostring(attribute) ~= "" then
        return tostring(attribute)
    end
    local valueObject = model:FindFirstChild(name, true)
    if valueObject and valueObject:IsA("ValueBase") and valueObject.Value ~= nil then
        return tostring(valueObject.Value)
    end
    return nil
end

local function getMobSelectionKey(model, actor)
    local sources = { model }
    if actor then
        table.insert(sources, actor)
    end
    local idNames = { "EnemyId", "EnemyID", "EnemyKey", "ConfigId", "ConfigID", "MonsterId", "MonsterID", "Id", "ID" }
    for _, source in ipairs(sources) do
        for _, name in ipairs(idNames) do
            local value = getModelValue(source, name)
            if value and value:match("^%d+_%d+_%d+$") then
                return value
            end
        end
        local actorId = source:FindFirstChild("ActorId")
        if actorId and actorId:IsA("StringValue") then
            local value = actorId.Value
            if value and value:match("^%d+_%d+_%d+$") then
                return value
            end
        end
    end

    if model.Name ~= "" and model.Name ~= "Model" and model.Name ~= "Enemy" and model.Name ~= "NPC" then
        return model.Name
    end
    return actor and actor.Name or model.Name
end

local function getMobHumanoid(model)
    return model:FindFirstChildWhichIsA("Humanoid", true)
end

local function getMobRoot(model, humanoid)
    local root = model:FindFirstChild("HumanoidRootPart", true) or model.PrimaryPart
    if root and root:IsA("BasePart") then
        return root
    end
    if humanoid then
        local candidate = humanoid.Parent
        if candidate and candidate:IsA("BasePart") then
            return candidate
        end
    end
    return model:FindFirstChildWhichIsA("BasePart", true)
end

local function getClientActorFolders()
    local folders = {}
    local playerScripts = LocalPlayer:FindFirstChild("PlayerScripts")
    local localRuntime = playerScripts and playerScripts:FindFirstChild("Runtime")
    local localActors = localRuntime and localRuntime:FindFirstChild("Actors")
    if localActors then
        table.insert(folders, localActors)
    end

    local replicatedRuntime = ReplicatedStorage:FindFirstChild("Runtime")
    local replicatedActors = replicatedRuntime and replicatedRuntime:FindFirstChild("Actors")
    if replicatedActors then
        table.insert(folders, replicatedActors)
    end
    return folders
end

local function getLocalPlayerActor()
    local playerScripts = LocalPlayer:FindFirstChild("PlayerScripts")
    local runtime = playerScripts and playerScripts:FindFirstChild("Runtime")
    local actors = runtime and runtime:FindFirstChild("Actors")
    return actors and actors:FindFirstChild("Player_" .. tostring(LocalPlayer.UserId))
end

local function invokeLocalPlayerFunction(functionName, ...)
    local actor = getLocalPlayerActor()
    local functions = actor and actor:FindFirstChild("Functions")
    local bindable = functions and functions:FindFirstChild(functionName)
    if not bindable or not bindable:IsA("BindableFunction") then
        return nil
    end
    local args = table.pack(...)
    local ok, result = pcall(function()
        return bindable:Invoke(table.unpack(args, 1, args.n))
    end)
    if ok then
        return result
    end
    return nil
end

local function getPlayerDataValue(valueName)
    return invokeLocalPlayerFunction("GetValue", valueName)
end

local function invokePlayerRemote(functionName, ...)
    local runtime = ReplicatedStorage:FindFirstChild("Runtime")
    local actors = runtime and runtime:FindFirstChild("Actors")
    local actor = actors and actors:FindFirstChild("Player_" .. tostring(LocalPlayer.UserId))
    local functions = actor and actor:FindFirstChild("Functions")
    local remote = functions and functions:FindFirstChild(functionName)
    if not remote or not remote:IsA("RemoteFunction") then
        return false, "Game remote unavailable: " .. tostring(functionName)
    end
    local args = table.pack(...)
    local ok, first, second = pcall(function()
        return remote:InvokeServer(table.unpack(args, 1, args.n))
    end)
    if not ok then
        return false, tostring(first)
    end
    return true, first, second
end

local function getAutoAssignState()
    local state = getPlayerDataValue("AutoAssignPoints")
    if type(state) == "table" then
        if state.Selected ~= nil then
            return state.Selected == true
        end
    elseif type(state) == "boolean" then
        return state
    end
    return nil
end

local function addMobRecord(cache, seenModels, model, actorName, actor)
    if not model or not model:IsA("Model") or not model.Parent or seenModels[model] then
        return false
    end

    local humanoid = getMobHumanoid(model)
    local root = getMobRoot(model, humanoid)
    if not root then
        return false
    end

    seenModels[model] = true
    local key = getMobSelectionKey(model, actor)
    cache[key] = cache[key] or {}
    table.insert(cache[key], {
        Key = key,
        ActorId = actorName or model.Name,
        Actor = actor,
        Model = model,
        Humanoid = humanoid,
        Root = root,
    })
    if humanoid and not S.TrackedMobHumanoids[humanoid] then
        local deathConnection
        deathConnection = humanoid.Died:Connect(function()
            S.Kills = S.Kills + 1
            S.TrackedMobHumanoids[humanoid] = nil
            if deathConnection then
                deathConnection:Disconnect()
            end
        end)
        S.TrackedMobHumanoids[humanoid] = deathConnection
    end
    return true
end

local function refreshMobCache()
    local cache = {}
    local seenModels = {}

    for _, actorsFolder in ipairs(getClientActorFolders()) do
        for _, actor in ipairs(actorsFolder:GetChildren()) do
            if actor.Name:match("^Enemy_") then
                local subject = actor:FindFirstChild("ActorSubject", true)
                local model = subject and subject:IsA("ObjectValue") and subject.Value
                addMobRecord(cache, seenModels, model, actor.Name, actor)
            end
        end
    end

    if os.clock() - S.LastWorkspaceMobScan >= 2.5 then
        S.LastWorkspaceMobScan = os.clock()
        for instance in pairs(S.WorkspaceCandidates) do
            if instance.Parent and instance:IsA("Model") then
                local actorId = instance:FindFirstChild("ActorId")
                local actorValue = actorId and actorId:IsA("StringValue") and actorId.Value
                local configuredId = instance:GetAttribute("EnemyId") or instance:GetAttribute("EnemyID")
                    or instance:GetAttribute("ConfigId") or instance:GetAttribute("ConfigID")
                if configuredId == nil then
                    configuredId = getModelValue(instance, "EnemyId") or getModelValue(instance, "EnemyID") or getModelValue(instance, "ConfigId")
                end
                if (actorValue and actorValue:match("^Enemy_")) or (configuredId and tostring(configuredId):match("^%d+_%d+_%d+$")) then
                    addMobRecord(cache, seenModels, instance, actorValue or instance.Name)
                end
            end
        end
    end

    S.MobCache = cache
    return cache
end

local function getMobDisplayName(key, records)
    if BossEnemyNameById[key] then
        return BossEnemyNameById[key]
    end
    for _, record in ipairs(records or {}) do
        local model = record.Model
        if model and model.Parent then
            local attributeName = normalizeEnemyName(
                model:GetAttribute("DisplayName") or model:GetAttribute("EnemyName") or model:GetAttribute("Name")
            )
            if attributeName and not attributeName:match("^%d+_%d+_%d+$") and not attributeName:match("^Enemy_") then
                return attributeName
            end

            local humanoid = record.Humanoid
            local displayName = humanoid and normalizeEnemyName(humanoid.DisplayName)
            if displayName and displayName ~= "Humanoid" and not displayName:match("^%d+_%d+_%d+$")
                and not displayName:match("^Enemy_") then
                return displayName
            end

            local modelName = normalizeEnemyName(model.Name)
            if modelName and modelName ~= "Model" and modelName ~= "Enemy" and modelName ~= "NPC"
                and not modelName:match("^%d+_%d+_%d+$") and not modelName:match("^Enemy_") then
                return modelName
            end
        end
    end
    return EnemyNameById[key]
end

local function getMobOptionLabel(key, records)
    local world, area, enemy = tostring(key):match("^(%d+)_(%d+)_(%d+)$")
    local name = getMobDisplayName(key, records)

    if world and area and enemy then
        name = name or ("Enemy " .. enemy)
        return string.format("%s  •  World %s / Area %s  [%s]", name, world, area, key)
    end

    name = name or "Unknown Enemy"
    if tostring(key) == name then
        return name
    end
    return string.format("%s  [%s]", name, tostring(key))
end

local function getMetadata(instance, names)
    if not instance then
        return nil
    end
    for _, name in ipairs(names) do
        local value = instance:GetAttribute(name)
        if value ~= nil and tostring(value) ~= "" then
            return value
        end
        local object = instance:FindFirstChild(name, true)
        if object and object:IsA("ValueBase") and object.Value ~= nil then
            return object.Value
        end
    end
    return nil
end

local function getMobSearchText(record)
    local model = record and record.Model
    local humanoid = record and record.Humanoid
    local values = {}
    local function add(value)
        if value ~= nil and tostring(value) ~= "" then
            table.insert(values, tostring(value))
        end
    end
    add(model and model.Name)
    add(record and record.ActorId)
    add(humanoid and humanoid.DisplayName)
    for _, attributeName in ipairs({ "DisplayName", "EnemyName", "EnemyType", "Category", "Rarity", "Tier", "IsBoss", "Boss", "IsWorldBoss", "WorldBoss" }) do
        add(model and model:GetAttribute(attributeName))
    end
    return string.lower(table.concat(values, " "))
end

local function isWorldBossRecord(record)
    local model = record and record.Model
    local flag = getMetadata(model, { "IsWorldBoss", "WorldBoss" })
    if flag == true or tostring(flag):lower() == "true" or tostring(flag):lower():find("worldboss", 1, true) then
        return true
    end
    local text = getMobSearchText(record):gsub("[%s_%-]", "")
    return text:find("worldboss", 1, true) ~= nil
end

local function isBossRecord(record)
    if record and BossEnemyNameById[record.Key] then
        return true
    end
    local model = record and record.Model
    local flag = getMetadata(model, { "IsBoss", "Boss" })
    if flag == true or tostring(flag):lower() == "true" or tostring(flag):lower() == "boss" then
        return true
    end
    return getMobSearchText(record):match("%f[%a]boss%f[%A]") ~= nil
end

local function getRarityRank(value)
    local rarity = string.lower(tostring(value or ""))
    local ranks = {
        { "secret", 7 },
        { "mythic", 6 },
        { "legendary", 5 },
        { "epic", 4 },
        { "rare", 3 },
        { "uncommon", 2 },
        { "common", 1 },
    }
    for _, entry in ipairs(ranks) do
        if rarity:find(entry[1], 1, true) then
            return entry[2]
        end
    end
    local numeric = tonumber(value)
    return numeric and math.clamp(numeric, 0, 7) or 0
end

local function isRareRecord(record)
    local value = getMetadata(record and record.Model, { "Rarity", "Quality", "Tier", "EnemyRarity" })
    if getRarityRank(value) >= 3 then
        return true
    end
    local flag = getMetadata(record and record.Model, { "IsRare", "Rare" })
    return flag == true or tostring(flag):lower() == "true"
end

local function refreshMobTraits(record, now)
    if record.TraitsAt and now - record.TraitsAt < 1 then
        return
    end
    record.WorldBoss = isWorldBossRecord(record)
    record.Boss = isBossRecord(record) or record.WorldBoss
    record.Rare = isRareRecord(record)
    record.TraitsAt = now
end

local function findNearestMob(range, mode)
    local root = S.Root
    if not root or not root.Parent then
        return nil, math.huge
    end

    local hasSelection = next(CONFIG.FarmMobs) ~= nil
    local bestRecord
    local bestDistance = math.huge
    local maxDistance = range or math.huge
    local bestPriority = -1
    local origin = root.Position

    for key, records in pairs(S.MobCache) do
        if mode or not hasSelection or CONFIG.FarmMobs[key] then
            for _, record in ipairs(records) do
                local model = record.Model
                local humanoid = record.Humanoid
                local targetRoot = record.Root
                local alive = not humanoid or humanoid.Health > 0
                if model and model.Parent and alive and targetRoot and targetRoot.Parent then
                    local now = os.clock()
                    refreshMobTraits(record, now)
                    local worldBoss = record.WorldBoss
                    local boss = record.Boss
                    local rare = record.Rare
                    local selectedBosses = next(CONFIG.BossEnemies) ~= nil
                    local matchesMode = mode == nil
                        or (mode == "boss" and boss and (not selectedBosses or CONFIG.BossEnemies[record.Key]))
                        or (mode == "worldboss" and worldBoss)
                        or (mode == "anyboss" and (worldBoss or (boss and (not selectedBosses or CONFIG.BossEnemies[record.Key]))))
                    if matchesMode then
                        local distance = (targetRoot.Position - origin).Magnitude
                        local priority = 0
                        if CONFIG.PrioritizeBosses and boss then
                            priority = priority + 2
                        end
                        if CONFIG.PrioritizeRareEnemies and rare then
                            priority = priority + 1
                        end
                        if distance <= maxDistance and (priority > bestPriority or (priority == bestPriority and distance < bestDistance)) then
                            bestRecord = record
                            bestDistance = distance
                            bestPriority = priority
                        end
                    end
                end
            end
        end
    end

    return bestRecord, bestDistance
end

local function getMobApproachCFrame(record)
    local root = S.Root
    local targetRoot = record and record.Root
    if not root or not root.Parent or not targetRoot or not targetRoot.Parent then
        return nil
    end

    local targetPosition = targetRoot.Position
    local offset = Vector3.new(root.Position.X - targetPosition.X, 0, root.Position.Z - targetPosition.Z)
    if offset.Magnitude < 0.01 then
        local look = targetRoot.CFrame.LookVector
        offset = Vector3.new(-look.X, 0, -look.Z)
    end
    if offset.Magnitude < 0.01 then
        offset = Vector3.new(0, 0, 1)
    else
        offset = offset.Unit
    end

    local standOff = math.max(1.5, CONFIG.FarmStandOff)
    local destination = targetPosition + offset * standOff
    local ownOffset = (S.Humanoid and S.Humanoid.HipHeight or 2) + root.Size.Y * 0.5
    local targetHumanoid = record.Humanoid
    local targetOffset = (targetHumanoid and targetHumanoid.HipHeight or 2) + targetRoot.Size.Y * 0.5
    local expectedFloorY = targetPosition.Y - targetOffset
    local destinationY = expectedFloorY + ownOffset

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { S.Character, record.Model }
    params.IgnoreWater = true

    local rayOrigin = Vector3.new(destination.X, expectedFloorY + 8, destination.Z)
    local result = Workspace:Raycast(rayOrigin, Vector3.new(0, -28, 0), params)
    if result and math.abs(result.Position.Y - expectedFloorY) <= 8 then
        destinationY = result.Position.Y + ownOffset
    end

    destination = Vector3.new(destination.X, destinationY, destination.Z)
    local lookAt = Vector3.new(targetPosition.X, destination.Y, targetPosition.Z)
    return CFrame.lookAt(destination, lookAt)
end

local function tweenToMob(record)
    cancelLootTween()
    local root = S.Root
    local goal = getMobApproachCFrame(record)
    if not root or not root.Parent or not goal then
        cancelFarmTween()
        return
    end

    if S.FarmTween and S.FarmTweenTarget == record.Model
        and S.FarmTween.PlaybackState == Enum.PlaybackState.Playing
        and S.FarmTweenGoal
        and (goal.Position - S.FarmTweenGoal.Position).Magnitude < 2.5 then
        return
    end

    cancelFarmTween()

    local distance = (goal.Position - root.Position).Magnitude
    if distance <= 1 then
        return
    end

    local speed = math.max(20, CONFIG.FarmTweenSpeed)
    local duration = math.clamp(distance / speed, 0.12, 4)
    local tween = TweenService:Create(
        root,
        TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out),
        { CFrame = goal }
    )

    S.FarmTween = tween
    S.FarmTweenTarget = record.Model
    S.FarmTweenGoal = goal

    S.FarmTweenConnection = tween.Completed:Connect(function()
        if S.FarmTween == tween then
            S.FarmTween = nil
            S.FarmTweenTarget = nil
            S.FarmTweenGoal = nil
            S.FarmTweenConnection = nil
        end
    end)

    tween:Play()
end

local function getLootContainer(interaction)
    local holder = interaction and interaction.Parent
    if not holder then
        return nil
    end

    if holder:IsA("Attachment") then
        holder = holder.Parent
    end
    if not holder then
        return nil
    end

    local item
    if holder:IsA("Model") then
        item = holder
    elseif holder:IsA("BasePart") then
        item = holder:FindFirstAncestorOfClass("Model") or holder
    else
        item = holder:FindFirstAncestorOfClass("Model")
    end

    if item and (item:IsA("Model") or item:IsA("BasePart")) then
        return item
    end
    return nil
end

local LootMetadataNames = {
    ItemId = true, DropId = true, LootId = true, MaterialId = true, ConsumableId = true,
    DisplayName = true, ItemName = true, Name = true, Rarity = true, Quality = true,
    Tier = true, ItemRarity = true, ItemType = true, Type = true, Category = true,
    ItemCategory = true, EnemyName = true, IsChest = true, Chest = true,
    ChestType = true, ChestName = true, EnemyId = true, EnemyID = true,
    NPCId = true, NPCID = true, NPCType = true, NPCName = true,
    ActorId = true, ActorType = true, Actor = true, ActorName = true,
    IsNPC = true, NPC = true, IsEnemy = true, IsCharacter = true,
}

local function getLootMetadata(item, names)
    if not item then
        return nil
    end

    local now = os.clock()
    local cached = S.LootMetadataCache[item]
    if not cached or now - cached.Time >= 1.25 then
        local values = {}
        local directAttributes = item:GetAttributes()
        for name, value in pairs(directAttributes) do
            if LootMetadataNames[name] and value ~= nil and tostring(value) ~= "" then
                values[name] = value
            end
        end

        for _, descendant in ipairs(item:GetDescendants()) do
            if descendant:IsA("ValueBase") and LootMetadataNames[descendant.Name] and values[descendant.Name] == nil then
                local value = descendant.Value
                if value ~= nil and tostring(value) ~= "" then
                    values[descendant.Name] = value
                end
            end
            for name, value in pairs(descendant:GetAttributes()) do
                if LootMetadataNames[name] and values[name] == nil and value ~= nil and tostring(value) ~= "" then
                    values[name] = value
                end
            end
        end
        cached = { Time = now, Values = values }
        S.LootMetadataCache[item] = cached
    end

    for _, name in ipairs(names) do
        local value = cached.Values[name]
        if value ~= nil and tostring(value) ~= "" then
            return value
        end
    end
    return nil
end

local function getLootDisplayName(item)
    local itemId = getLootMetadata(item, { "ItemId", "DropId", "LootId", "MaterialId", "ConsumableId" })
    local configuredName = itemId and LootNameById[tostring(itemId)] or (item and LootNameById[item.Name])
    if configuredName then
        return configuredName
    end

    local display = getLootMetadata(item, { "DisplayName", "ItemName", "Name" })
    if display ~= nil and tostring(display) ~= "" then
        return tostring(display)
    end
    return item and item.Name or "Unknown Item"
end

local function getLootRarity(item)
    return getLootMetadata(item, { "Rarity", "Quality", "Tier", "ItemRarity" })
end

local function getLootModel(item)
    if not item then
        return nil
    end
    if item:IsA("Model") then
        return item
    end
    return item:FindFirstAncestorOfClass("Model")
end

local function isTruthyFlag(value)
    if value == true or value == 1 then
        return true
    end
    local normalized = string.lower(tostring(value or ""))
    return normalized == "true" or normalized == "1" or normalized == "yes"
end

local function isNPCObject(item, interaction)
    if not item then
        return false
    end

    local model = getLootModel(item)
    if model then
        if model:FindFirstChildWhichIsA("Humanoid", true)
            or model:FindFirstChild("ActorSubject", true) then
            return true
        end
    end

    for _, metadataName in ipairs({ "IsNPC", "NPC", "IsEnemy", "IsCharacter" }) do
        local value = getLootMetadata(item, { metadataName })
        if isTruthyFlag(value) then
            return true
        end
        if metadataName == "NPC" and value ~= nil then
            local normalizedValue = string.lower(tostring(value))
            if normalizedValue ~= "" and normalizedValue ~= "false" and normalizedValue ~= "0" then
                return true
            end
        end
    end

    for _, metadataName in ipairs({ "EnemyId", "EnemyID", "EnemyName", "NPCId", "NPCID", "NPCType", "NPCName", "ActorId", "ActorType" }) do
        local value = getLootMetadata(item, { metadataName })
        if value ~= nil and tostring(value) ~= "" then
            return true
        end
    end

    for _, metadataName in ipairs({ "Actor", "ActorName" }) do
        local value = getLootMetadata(item, { metadataName })
        local normalizedValue = string.lower(tostring(value or "")):gsub("[^%w]", "")
        if normalizedValue:find("bossrune", 1, true)
            or normalizedValue:find("npc", 1, true)
            or normalizedValue:find("enemy", 1, true)
            or normalizedValue:find("character", 1, true) then
            return true
        end
    end

    local current = model or item
    while current and current ~= Workspace do
        local normalizedName = string.lower(tostring(current.Name)):gsub("[^%w]", "")
        if normalizedName == "npc" or normalizedName == "npcs"
            or normalizedName == "enemy" or normalizedName == "enemies"
            or normalizedName == "actors" or normalizedName == "characters"
            or normalizedName == "questnpcs" or normalizedName == "worldnpcs"
            or normalizedName:find("npc", 1, true)
            or normalizedName:match("^enemy")
            or normalizedName:find("bossrune", 1, true)
            or normalizedName:find("questgiver", 1, true)
            or normalizedName:find("shopkeeper", 1, true) then
            return true
        end

        if current:IsA("Folder") or current:IsA("Model") then
            for _, flagName in ipairs({ "IsNPC", "NPC", "IsEnemy", "IsCharacter" }) do
                if isTruthyFlag(current:GetAttribute(flagName)) then
                    return true
                end
            end
        end
        current = current.Parent
    end

    local prompt = interaction
    if not prompt or not prompt:IsA("ProximityPrompt") then
        prompt = item:FindFirstChildWhichIsA("ProximityPrompt", true)
    end
    if prompt then
        local promptText = string.lower(table.concat({
            tostring(prompt.Name),
            tostring(prompt.ActionText),
            tostring(prompt.ObjectText),
        }, " "))
        local normalizedPromptText = promptText:gsub("[^%w]", "")
        if normalizedPromptText:find("bossrune", 1, true)
            or promptText:find("talk", 1, true)
            or promptText:find("speak", 1, true)
            or promptText:find("question", 1, true)
            or promptText:find("dialog", 1, true)
            or promptText:find("quest", 1, true)
            or promptText:find("trade", 1, true)
            or promptText:find("shop", 1, true) then
            return true
        end
    end

    return false
end

local function lootPassesFilter(item)
    if not item or isNPCObject(item) then
        return false
    end

    local displayName = getLootDisplayName(item)
    local selectedItems = next(CONFIG.LootItems) ~= nil
    if selectedItems and not CONFIG.LootItems[displayName] then
        return false
    end

    local rarityRank = getRarityRank(getLootRarity(item))
    local minimumRank = getRarityRank(CONFIG.LootMinRarity)
    if CONFIG.LootMinRarity ~= "Any" and rarityRank < minimumRank then
        return false
    end

    if selectedItems or CONFIG.PickupAll then
        return true
    end

    local itemType = getLootMetadata(item, { "ItemType", "Type", "Category", "ItemCategory" })
    local itemId = getLootMetadata(item, { "ItemId", "DropId", "LootId", "MaterialId", "ConsumableId" })
    local definitionType = itemId and LootTypeById[tostring(itemId)]
        or (item and LootTypeById[item.Name])
    local terms = {
        item.Name,
        displayName,
        tostring(itemType or ""),
        tostring(itemId or ""),
    }
    for _, attributeName in ipairs({ "DisplayName", "EnemyName", "ItemName", "Rarity" }) do
        local value = getLootMetadata(item, { attributeName })
        if value ~= nil then
            table.insert(terms, tostring(value))
        end
    end

    local text = string.lower(table.concat(terms, " "))
    local normalizedType = string.lower(tostring(itemType or definitionType or ""))
    local isRune = text:find("rune", 1, true) ~= nil
    local isMaterial = normalizedType == "material" or text:find("material", 1, true) ~= nil

    return (CONFIG.PickupRunes and isRune)
        or (CONFIG.PickupMaterials and isMaterial)
end

local function isChestItem(item)
    if not item then
        return false
    end
    local flag = getLootMetadata(item, { "IsChest", "Chest" })
    if flag == true or tostring(flag):lower() == "true" then
        return true
    end
    local chestType = getLootMetadata(item, { "ChestType", "ChestName" })
    local text = string.lower(table.concat({ item.Name, tostring(flag or ""), tostring(chestType or "") }, " "))
    return text:find("chest", 1, true) ~= nil
end

local function refreshLootCache()
    local cache = {}
    local chestCache = {}

    for instance in pairs(S.WorkspaceCandidates) do
        if instance.Parent then
            if instance:IsA("ProximityPrompt") or instance:IsA("ClickDetector") then
                local item = getLootContainer(instance)
                if item and item.Parent and not isNPCObject(item, instance) then
                    if isChestItem(item) then
                        local record = chestCache[item] or { Object = item }
                        if instance:IsA("ProximityPrompt") then
                            record.Prompt = instance
                        else
                            record.ClickDetector = instance
                        end
                        chestCache[item] = record
                    else
                        local record = cache[item] or { Object = item }
                        if instance:IsA("ProximityPrompt") then
                            record.Prompt = instance
                        else
                            record.ClickDetector = instance
                        end
                        cache[item] = record
                    end
                end
            elseif instance:IsA("Model") or (instance:IsA("BasePart") and not instance:FindFirstAncestorOfClass("Model")) then
                local item = instance
                local nameText = string.lower(item.Name)
                local looksLikeNamedDrop = nameText:find("loot", 1, true) ~= nil
                    or nameText:find("drop", 1, true) ~= nil
                    or nameText:find("rune", 1, true) ~= nil
                    or nameText:find("material", 1, true) ~= nil
                local attributes = item:GetAttributes()
                local directItemId = attributes.ItemId or attributes.DropId or attributes.LootId
                    or attributes.MaterialId or attributes.ConsumableId
                local directItemType = attributes.ItemType or attributes.Type or attributes.Category or attributes.ItemCategory
                local mappedObjectName = LootNameById[item.Name] ~= nil
                if looksLikeNamedDrop or mappedObjectName or directItemId ~= nil or directItemType ~= nil then
                    local itemId = getLootMetadata(item, { "ItemId", "DropId", "LootId", "MaterialId", "ConsumableId" })
                    local itemType = getLootMetadata(item, { "ItemType", "Type", "Category", "ItemCategory" })
                    local mappedId = itemId and LootNameById[tostring(itemId)]
                    local mappedName = LootNameById[item.Name]
                    local normalizedType = string.lower(tostring(itemType or ""))
                    local looksLikeDrop = itemId ~= nil or mappedId ~= nil or mappedName ~= nil
                        or normalizedType == "material" or normalizedType == "consumable"
                        or looksLikeNamedDrop
                    if looksLikeDrop and not isChestItem(item) and not isNPCObject(item) then
                        cache[item] = cache[item] or { Object = item }
                    end
                end
            end
        end
    end

    S.LootCache = cache
    S.ChestCache = chestCache

    for item in pairs(S.LootAttempts) do
        if not cache[item] then
            S.LootAttempts[item] = nil
        end
    end
    for item in pairs(S.ChestAttempts) do
        if not chestCache[item] then
            S.ChestAttempts[item] = nil
        end
    end

    for item, pending in pairs(S.PendingLoot) do
        local stillInWorld = item and item.Parent and item:IsDescendantOf(Workspace)
        if not stillInWorld then
            S.PendingLoot[item] = nil
            S.LootCollected = S.LootCollected + 1
            if CONFIG.LootNotifications and Window then
                Window:Toast("Collected: " .. tostring(pending.Name), 2)
            end
        elseif os.clock() - pending.Time > 12 then
            S.PendingLoot[item] = nil
        end
    end
end

local function getLootPosition(item)
    if not item or not item.Parent then
        return nil
    end

    if item:IsA("BasePart") then
        return item.Position
    elseif item:IsA("Model") then
        local ok, pivot = pcall(function()
            return item:GetPivot()
        end)
        if ok and pivot then
            return pivot.Position
        end
    end
    return nil
end

local function getLootInteractionPosition(record)
    local prompt = record and record.Prompt
    if prompt and prompt.Parent then
        local parent = prompt.Parent
        if parent:IsA("Attachment") then
            return parent.WorldPosition
        elseif parent:IsA("BasePart") then
            return parent.Position
        elseif parent:IsA("Model") then
            local ok, pivot = pcall(function()
                return parent:GetPivot()
            end)
            if ok and pivot then
                return pivot.Position
            end
        end
    end

    local clickDetector = record and record.ClickDetector
    if clickDetector and clickDetector.Parent then
        local parent = clickDetector.Parent
        if parent:IsA("BasePart") then
            return parent.Position
        elseif parent:IsA("Model") then
            local ok, pivot = pcall(function()
                return parent:GetPivot()
            end)
            if ok and pivot then
                return pivot.Position
            end
        end
    end

    return getLootPosition(record and record.Object)
end

local function getLootInteractionRange(record)
    local range = 0
    local prompt = record and record.Prompt
    if prompt and prompt.Parent and prompt.Enabled then
        range = math.max(range, tonumber(prompt.MaxActivationDistance) or 0)
    end

    local clickDetector = record and record.ClickDetector
    if clickDetector and clickDetector.Parent and type(fireclickdetector) == "function" then
        range = math.max(range, tonumber(clickDetector.MaxActivationDistance) or 0)
    end
    if range <= 0 and type(firetouchinterest) == "function" then
        range = 6
    end
    return range
end

local function moveToLoot(record, targetPosition, interactionRange)
    local root = S.Root
    if not S.Running or not S.LootPriorityActive or not root or not root.Parent
        or not targetPosition or not record or not record.Object or not record.Object.Parent then
        return false
    end

    local horizontal = Vector3.new(root.Position.X - targetPosition.X, 0, root.Position.Z - targetPosition.Z)
    if horizontal.Magnitude < 0.05 then
        local look = root.CFrame.LookVector
        horizontal = Vector3.new(-look.X, 0, -look.Z)
    end
    if horizontal.Magnitude < 0.05 then
        horizontal = Vector3.new(0, 0, 1)
    else
        horizontal = horizontal.Unit
    end

    local standOff = math.clamp((interactionRange > 0 and interactionRange or 6) * 0.45, 1, 4)
    local destination = targetPosition + horizontal * standOff
    local rootOffset = (S.Humanoid and S.Humanoid.HipHeight or 2) + root.Size.Y * 0.5

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { S.Character, record.Object }
    params.IgnoreWater = true

    local rayOrigin = Vector3.new(destination.X, targetPosition.Y + 24, destination.Z)
    local result = Workspace:Raycast(rayOrigin, Vector3.new(0, -100, 0), params)
    local destinationY = result and (result.Position.Y + rootOffset) or (targetPosition.Y + rootOffset)
    destination = Vector3.new(destination.X, destinationY, destination.Z)
    local goal = CFrame.lookAt(destination, Vector3.new(targetPosition.X, destination.Y, targetPosition.Z))

    if S.LootTween and S.LootTweenTarget == record.Object
        and S.LootTween.PlaybackState == Enum.PlaybackState.Playing
        and S.LootTweenGoal
        and (goal.Position - S.LootTweenGoal.Position).Magnitude < 2 then
        return true, S.LootTween
    end

    cancelFarmTween()
    cancelLootTween()
    local distance = (goal.Position - root.Position).Magnitude
    if distance <= 1 then
        return true, nil
    end

    local duration = math.clamp(distance / math.max(CONFIG.FarmTweenSpeed, 30), 0.15, 5)
    local tween = TweenService:Create(
        root,
        TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out),
        { CFrame = goal }
    )
    S.LootTween = tween
    S.LootTweenTarget = record.Object
    S.LootTweenGoal = goal
    S.LootTweenConnection = tween.Completed:Connect(function()
        if S.LootTween == tween then
            S.LootTween = nil
            S.LootTweenTarget = nil
            S.LootTweenGoal = nil
            S.LootTweenConnection = nil
        end
    end)
    tween:Play()
    return true, tween
end

local function findNearestLoot(excluded)
    local root = S.Root
    if not root or not root.Parent then
        return nil, math.huge
    end

    local bestRecord
    local bestDistance = CONFIG.LootRange
    local origin = root.Position
    local now = os.clock()
    local retryDelay = math.max(CONFIG.LootDelay, 1)

    for item, record in pairs(S.LootCache) do
        local lastAttempt = S.LootAttempts[item]
        if item.Parent and not (excluded and excluded[item])
            and (not lastAttempt or now - lastAttempt >= retryDelay)
            and getLootInteractionRange(record) > 0 and lootPassesFilter(item) then
            local position = getLootInteractionPosition(record)
            if position then
                local distance = (position - origin).Magnitude
                if distance <= CONFIG.LootRange and distance < bestDistance then
                    bestRecord = record
                    bestDistance = distance
                end
            end
        end
    end

    return bestRecord, bestDistance
end

local function runPrompt(prompt)
    if not prompt or not prompt.Parent or not prompt.Enabled then
        return false
    end

    if type(fireproximityprompt) == "function" then
        local fired, result = pcall(fireproximityprompt, prompt)
        if fired and result ~= false then
            return true
        end
    end

    local began = pcall(function()
        prompt:InputHoldBegin()
    end)
    if not began then
        return false
    end

    local holdDuration = math.clamp(tonumber(prompt.HoldDuration) or 0, 0, 3)
    if holdDuration > 0 then
        task.wait(holdDuration + 0.05)
    end
    if prompt.Parent then
        pcall(function()
            prompt:InputHoldEnd()
        end)
    end
    return true
end

local function getLootTouchPart(item)
    if not item then
        return nil
    end
    if item:IsA("BasePart") then
        return item
    end
    if item:IsA("Model") then
        if item.PrimaryPart and item.PrimaryPart:IsA("BasePart") then
            return item.PrimaryPart
        end
        return item:FindFirstChildWhichIsA("BasePart", true)
    end
    return nil
end

local function triggerLootTouch(item)
    if type(firetouchinterest) ~= "function" then
        return false
    end
    local root = S.Root
    local target = getLootTouchPart(item)
    if not root or not root.Parent or not target or not target.Parent then
        return false
    end

    local began = pcall(firetouchinterest, root, target, 0)
    if not began then
        return false
    end
    task.wait()
    local ended = pcall(firetouchinterest, root, target, 1)
    return ended
end

local function tryPickup(record)
    if not S.Running or not S.LootPriorityActive or not record
        or not record.Object or not record.Object.Parent then
        return false
    end

    local item = record.Object
    local root = S.Root
    local interactionRange = getLootInteractionRange(record)
    if not root or not root.Parent or interactionRange <= 0 then
        return false
    end

    local prompt = record.Prompt
    local clickDetector = record.ClickDetector
    local function getActivationRange()
        local range = 0
        if prompt and prompt.Parent and prompt.Enabled then
            range = math.max(range, tonumber(prompt.MaxActivationDistance) or 0)
        end
        if clickDetector and clickDetector.Parent and type(fireclickdetector) == "function" then
            range = math.max(range, tonumber(clickDetector.MaxActivationDistance) or 0)
        end
        if range <= 0 and type(firetouchinterest) == "function" then
            range = 6
        end
        return range
    end

    local position = getLootInteractionPosition(record)
    if not position then
        return false
    end

    local activationRange = getActivationRange()
    local distance = (position - root.Position).Magnitude
    if distance > math.max(1.5, activationRange - 0.5) then
        local moved, tween = moveToLoot(record, position, activationRange)
        if not moved then
            return false
        end

        if tween then
            local deadline = os.clock() + 5.5
            while S.Running and CONFIG.AutoLoot and S.LootPriorityActive
                and item.Parent and root.Parent and tween.PlaybackState == Enum.PlaybackState.Playing
                and os.clock() < deadline do
                task.wait(0.05)
            end
            if tween.PlaybackState == Enum.PlaybackState.Playing then
                cancelLootTween()
                return false
            end
        end
    end

    if not S.Running or not CONFIG.AutoLoot or not S.LootPriorityActive
        or not item.Parent or not root.Parent then
        cancelLootTween()
        return not item.Parent
    end

    position = getLootInteractionPosition(record)
    if not position then
        return false
    end

    distance = (position - root.Position).Magnitude
    activationRange = getActivationRange()
    if distance > activationRange + 0.5 then
        local moved, retryTween = moveToLoot(record, position, activationRange)
        if not moved then
            return false
        end
        if retryTween then
            local deadline = os.clock() + 5.5
            while S.Running and CONFIG.AutoLoot and S.LootPriorityActive
                and item.Parent and root.Parent and retryTween.PlaybackState == Enum.PlaybackState.Playing
                and os.clock() < deadline do
                task.wait(0.05)
            end
            if retryTween.PlaybackState == Enum.PlaybackState.Playing then
                cancelLootTween()
                return false
            end
        end
        if not item.Parent or not root.Parent then
            return not item.Parent
        end
        position = getLootInteractionPosition(record)
        distance = position and (position - root.Position).Magnitude or math.huge
    end

    cancelLootTween()
    local usedPrompt = prompt and prompt.Parent and prompt.Enabled
        and distance <= prompt.MaxActivationDistance + 0.5 and runPrompt(prompt)

    local usedClick = false
    if not usedPrompt and clickDetector and clickDetector.Parent
        and type(fireclickdetector) == "function"
        and distance <= clickDetector.MaxActivationDistance + 0.5 then
        local clicked, result = pcall(fireclickdetector, clickDetector)
        usedClick = clicked and result ~= false
    end

    local usedTouch = false
    if not usedPrompt and not usedClick and type(firetouchinterest) == "function" and distance <= 6 then
        usedTouch = triggerLootTouch(item)
    end

    local now = os.clock()
    S.LootAttempts[item] = now
    if not usedPrompt and not usedClick and not usedTouch then
        return false
    end

    S.PendingLoot[item] = {
        Time = now,
        Name = getLootDisplayName(item),
    }

    local confirmUntil = now + 1.25
    while S.Running and CONFIG.AutoLoot and item.Parent
        and item:IsDescendantOf(Workspace) and os.clock() < confirmUntil do
        task.wait(0.08)
    end

    return not item.Parent or not item:IsDescendantOf(Workspace) or usedPrompt or usedClick or usedTouch
end

local function getChestRootPart(item)
    if not item then
        return nil
    end
    if item:IsA("BasePart") then
        return item
    end
    if item:IsA("Model") then
        return item.PrimaryPart or item:FindFirstChild("HumanoidRootPart") or item:FindFirstChildWhichIsA("BasePart", true)
    end
    return nil
end

local function getChestInteractionRange(record)
    local range = 0
    local prompt = record and record.Prompt
    if prompt and prompt.Parent and prompt.Enabled then
        range = math.max(range, prompt.MaxActivationDistance)
    end
    local clickDetector = record and record.ClickDetector
    if clickDetector and clickDetector.Parent and type(fireclickdetector) == "function" then
        range = math.max(range, clickDetector.MaxActivationDistance)
    end
    return range > 0 and range or 10
end

local function findNearestChest()
    local root = S.Root
    if not root or not root.Parent then
        return nil, math.huge
    end
    local bestRecord
    local bestDistance = CONFIG.ChestRange
    local now = os.clock()
    for item, record in pairs(S.ChestCache) do
        local prompt = record.Prompt
        local clickDetector = record.ClickDetector
        local interactable = (prompt and prompt.Parent and prompt.Enabled)
            or (clickDetector and clickDetector.Parent and type(fireclickdetector) == "function")
        local lastAttempt = S.ChestAttempts[item]
        local cooldownComplete = not lastAttempt or now - lastAttempt >= 8
        local position = getLootPosition(item)
        if item.Parent and interactable and cooldownComplete and position then
            local distance = (position - root.Position).Magnitude
            if distance <= bestDistance then
                bestRecord = record
                bestDistance = distance
            end
        end
    end
    return bestRecord, bestDistance
end

local function tryOpenChest(record)
    if not record or not record.Object or not record.Object.Parent then
        return
    end
    local root = S.Root
    local position = getLootPosition(record.Object)
    if not root or not position then
        return
    end
    local prompt = record.Prompt
    local clickDetector = record.ClickDetector
    local retryDelay = math.max(CONFIG.ChestDelay, prompt and prompt.Parent and prompt.HoldDuration + 0.5 or 0.25)
    local now = os.clock()
    local lastAttempt = S.ChestAttempts[record.Object]
    if lastAttempt and now - lastAttempt < retryDelay then
        return
    end
    local interactionRange = getChestInteractionRange(record)
    local distance = (position - root.Position).Magnitude
    if distance > CONFIG.ChestRange or distance > interactionRange then
        return
    end
    local usedPrompt = prompt and prompt.Parent and prompt.Enabled
        and distance <= prompt.MaxActivationDistance and runPrompt(prompt)
    local usedClick = false
    if not usedPrompt and clickDetector and clickDetector.Parent
        and type(fireclickdetector) == "function"
        and distance <= clickDetector.MaxActivationDistance then
        local clicked, result = pcall(fireclickdetector, clickDetector)
        usedClick = clicked and result ~= false
    end
    if usedPrompt or usedClick then
        S.ChestAttempts[record.Object] = now
    end
end

local function createHighlight(adornee, fillColor, outlineColor)
    local highlight = Instance.new("Highlight")
    highlight.Name = "BloxLoot_ESP"
    highlight.Adornee = adornee
    highlight.FillColor = fillColor
    highlight.OutlineColor = outlineColor
    highlight.FillTransparency = 0.48
    highlight.OutlineTransparency = 0.05
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Parent = Workspace
    return highlight
end

local function updatePlayerESP()
    for player, data in pairs(S.PlayerHighlights) do
        if not CONFIG.PlayerESP or not player.Parent or player.Character ~= data.Character then
            destroyHighlight(data.Highlight)
            S.PlayerHighlights[player] = nil
        end
    end

    if not CONFIG.PlayerESP then
        return
    end

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character and not S.PlayerHighlights[player] then
            local highlight = createHighlight(
                player.Character,
                Color3.fromRGB(255, 90, 90),
                Color3.fromRGB(255, 255, 255)
            )
            S.PlayerHighlights[player] = {
                Character = player.Character,
                Highlight = highlight,
            }
        end
    end
end

local function getLootAdornee(item)
    if item and item:IsA("BasePart") then
        return item
    end
    if item and item:IsA("Model") then
        return item.PrimaryPart or item:FindFirstChild("HumanoidRootPart") or item:FindFirstChildWhichIsA("BasePart", true)
    end
    return nil
end

local function createLootBillboard(item)
    local adornee = getLootAdornee(item)
    if not adornee then
        return nil
    end
    local gui = Instance.new("BillboardGui")
    gui.Name = "BloxLoot_Label"
    gui.Adornee = adornee
    gui.Size = UDim2.fromOffset(170, 30)
    gui.StudsOffset = Vector3.new(0, 2.5, 0)
    gui.AlwaysOnTop = true
    gui.Parent = Workspace

    local label = Instance.new("TextLabel")
    label.BackgroundColor3 = Color3.fromRGB(15, 15, 18)
    label.BackgroundTransparency = 0.2
    label.Size = UDim2.fromScale(1, 1)
    label.Font = Enum.Font.GothamMedium
    label.TextSize = 12
    label.TextColor3 = Color3.fromRGB(255, 255, 255)
    label.TextStrokeTransparency = 0.5
    label.Text = getLootDisplayName(item)
    label.Parent = gui
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = label
    return gui
end

local function updateLootESP()
    for item, highlight in pairs(S.LootHighlights) do
        if not CONFIG.LootESP or not S.LootCache[item] or not item.Parent or not lootPassesFilter(item) then
            destroyHighlight(highlight)
            S.LootHighlights[item] = nil
        end
    end

    for item, gui in pairs(S.LootBillboards) do
        if not CONFIG.LootESPLabels or not S.LootCache[item] or not item.Parent or not lootPassesFilter(item) then
            if gui then
                gui:Destroy()
            end
            S.LootBillboards[item] = nil
        end
    end

    if not CONFIG.LootESP and not CONFIG.LootESPLabels then
        return
    end

    for item in pairs(S.LootCache) do
        if item.Parent and lootPassesFilter(item) then
            if CONFIG.LootESP and not S.LootHighlights[item] then
                S.LootHighlights[item] = createHighlight(
                    item,
                    Color3.fromRGB(60, 255, 100),
                    Color3.fromRGB(255, 255, 255)
                )
            end
            if CONFIG.LootESPLabels and not S.LootBillboards[item] then
                local gui = createLootBillboard(item)
                if gui then
                    S.LootBillboards[item] = gui
                end
            end
        end
    end
end

local function applyWalkSpeed()
    local humanoid = S.Humanoid
    if not humanoid or humanoid.Health <= 0 then
        return
    end

    if CONFIG.WalkSpeedEnabled then
        if S.OriginalWalkSpeed == nil then
            S.OriginalWalkSpeed = humanoid.WalkSpeed
        end
        if humanoid.WalkSpeed ~= CONFIG.WalkSpeed then
            pcall(function()
                humanoid.WalkSpeed = CONFIG.WalkSpeed
            end)
        end
    elseif S.OriginalWalkSpeed ~= nil then
        local original = S.OriginalWalkSpeed
        S.OriginalWalkSpeed = nil
        pcall(function()
            humanoid.WalkSpeed = original
        end)
    end
end

local function applyGodMode()
    local humanoid = S.Humanoid
    if not humanoid or not humanoid.Parent then
        return
    end

    if CONFIG.GodMode then
        if not S.GodApplied then
            S.GodMaxHealthBefore = humanoid.MaxHealth
            S.GodApplied = true
        end
        pcall(function()
            if humanoid.MaxHealth ~= math.huge then
                humanoid.MaxHealth = math.huge
            end
            if humanoid.Health ~= math.huge then
                humanoid.Health = math.huge
            end
        end)
    else
        restoreGodMode()
    end
end

local function getToolStat(tool, names)
    if not tool then
        return nil
    end
    for _, name in ipairs(names) do
        local value = tool:GetAttribute(name)
        if type(value) == "number" then
            return value
        end
        local object = tool:FindFirstChild(name, true)
        if object and object:IsA("ValueBase") and type(object.Value) == "number" then
            return object.Value
        end
    end
    return nil
end

local function getWeaponScore(tool)
    local explicit = getMetadata(tool, { "IsWeapon", "Weapon" })
    local name = string.lower(tool.Name)
    local looksLikeWeapon = explicit == true or tostring(explicit):lower() == "true"
        or name:find("weapon", 1, true) or name:find("sword", 1, true)
        or name:find("blade", 1, true) or name:find("katana", 1, true)
        or name:find("melee", 1, true) or name:find("staff", 1, true)
        or name:find("spear", 1, true) or name:find("axe", 1, true)
    local damage = getToolStat(tool, { "Damage", "AttackDamage", "BaseDamage", "Power", "Attack", "Strength", "DPS" })
    local level = getToolStat(tool, { "Level", "WeaponLevel", "UpgradeLevel" }) or 0
    if not looksLikeWeapon or (damage == nil and level == 0) then
        return nil
    end
    return (damage or 0) + level * 0.001
end

local function getAllTools()
    local tools = {}
    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    if backpack then
        for _, child in ipairs(backpack:GetChildren()) do
            if child:IsA("Tool") then
                table.insert(tools, child)
            end
        end
    end
    if S.Character then
        for _, child in ipairs(S.Character:GetChildren()) do
            if child:IsA("Tool") and not table.find(tools, child) then
                table.insert(tools, child)
            end
        end
    end
    return tools
end

local function equipBestWeapon()
    local humanoid = S.Humanoid
    if not humanoid or humanoid.Health <= 0 then
        return
    end
    local bestTool
    local bestScore = -math.huge
    for _, tool in ipairs(getAllTools()) do
        local score = getWeaponScore(tool)
        if score and score > bestScore then
            bestTool = tool
            bestScore = score
        end
    end
    if bestTool and bestTool.Parent ~= S.Character then
        pcall(function()
            humanoid:EquipTool(bestTool)
        end)
    end
end

local function getConsumableDefinition(itemId)
    return ConsumableConfig[tostring(itemId)]
end

local function getConsumableDisplayName(itemId)
    local definition = getConsumableDefinition(itemId)
    return definition and tostring(definition.Name or itemId) or tostring(itemId)
end

local function getOwnedConsumables()
    local owned = {}
    local function addSlots(slots)
        if type(slots) ~= "table" then
            return
        end
        for index, slot in pairs(slots) do
            if type(slot) == "table" and slot.ItemType == "Consumable" and slot.ItemId ~= nil then
                local id = tostring(slot.ItemId)
                local definition = getConsumableDefinition(id)
                if definition and definition.Actor ~= "BossRune" then
                    local count = math.max(0, tonumber(slot.ItemCount) or 1)
                    if count > 0 then
                        local entry = owned[id] or { Id = id, Name = getConsumableDisplayName(id), Count = 0, BagSlotId = nil, ToolSlotId = nil }
                        entry.Count = entry.Count + count
                        if slot.SlotType == "BagSlots" or entry.BagSlotId == nil then
                            if slot.SlotId ~= nil then
                                entry.BagSlotId = tonumber(slot.SlotId) or slot.SlotId
                            elseif entry.BagSlotId == nil then
                                entry.BagSlotId = index
                            end
                        end
                        if slot.SlotType == "ToolSlots" and slot.SlotId ~= nil then
                            entry.ToolSlotId = tonumber(slot.SlotId) or slot.SlotId
                        end
                        owned[id] = entry
                    end
                end
            end
        end
    end
    addSlots(getPlayerDataValue("BagSlots"))
    addSlots(getPlayerDataValue("ToolSlots"))

    for _, tool in ipairs(getAllTools()) do
        local id = tool:GetAttribute("ConsumableId")
        if id ~= nil then
            id = tostring(id)
            local definition = getConsumableDefinition(id)
            if definition and definition.Actor ~= "BossRune" then
                local entry = owned[id] or { Id = id, Name = getConsumableDisplayName(id), Count = 0 }
                entry.Count = math.max(entry.Count, tonumber(tool:GetAttribute("ItemCount")) or 1)
                owned[id] = entry
            end
        end
    end
    return owned
end

local function refreshPotionDropdown()
    if not S.PotionDropdown then
        return
    end
    local owned = getOwnedConsumables()
    local options = {}
    local optionToId = {}
    local idByName = {}
    for id, entry in pairs(owned) do
        local option = string.format("%s  x%d  [%s]", entry.Name, entry.Count, id)
        optionToId[option] = id
        idByName[entry.Name] = id
        table.insert(options, option)
    end
    table.sort(options)
    local signature = table.concat(options, "\1")
    if signature == S.PotionOptionSignature then
        return
    end
    S.PotionOptionSignature = signature
    S.PotionOptionToId = optionToId

    local legacySelections = {}
    for key, enabled in pairs(CONFIG.PotionItems) do
        if enabled and not owned[key] and idByName[key] then
            table.insert(legacySelections, key)
        end
    end
    for _, key in ipairs(legacySelections) do
        CONFIG.PotionItems[idByName[key]] = true
        CONFIG.PotionItems[key] = nil
    end

    local selected = {}
    for option, id in pairs(optionToId) do
        if CONFIG.PotionItems[id] then
            table.insert(selected, option)
        end
    end
    table.sort(selected)
    S.PotionDropdown:SetOptions(options)
    S.PotionDropdown:Set(selected, true)
end

local function getPotionTool(itemId)
    for _, tool in ipairs(getAllTools()) do
        if tostring(tool:GetAttribute("ConsumableId") or "") == tostring(itemId) then
            return tool
        end
    end
    return nil
end

local function movePotionToToolSlot(itemId)
    local bagSlots = getPlayerDataValue("BagSlots")
    local toolSlots = getPlayerDataValue("ToolSlots")
    if type(bagSlots) ~= "table" or type(toolSlots) ~= "table" then
        return false
    end

    local bagSlotId
    for index, slot in pairs(bagSlots) do
        if type(slot) == "table" and slot.ItemType == "Consumable" and tostring(slot.ItemId) == tostring(itemId) then
            bagSlotId = tonumber(slot.SlotId) or index
            break
        end
    end
    if not bagSlotId then
        return false
    end

    local emptyToolSlotId
    for index, slot in pairs(toolSlots) do
        if type(slot) == "table" and slot.ItemId == nil then
            emptyToolSlotId = tonumber(slot.SlotId) or index
            break
        end
    end
    if not emptyToolSlotId then
        return false
    end

    local ok = invokePlayerRemote("MoveItem", "BagSlots", bagSlotId, "ToolSlots", emptyToolSlotId)
    if not ok then
        return false
    end
    task.wait(0.25)
    return getPotionTool(itemId) ~= nil
end

local function useSelectedPotions()
    if not CONFIG.AutoUsePotions or S.PotionBusy or os.clock() - S.LastPotionUse < CONFIG.PotionInterval then
        return
    end
    local humanoid = S.Humanoid
    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    if not humanoid or humanoid.Health <= 0 or not backpack then
        return
    end

    S.PotionBusy = true
    task.spawn(function()
        pcall(function()
            for itemId, enabled in pairs(CONFIG.PotionItems) do
                if not S.Running or not CONFIG.AutoUsePotions then
                    return
                end
                if enabled then
                    local tool = getPotionTool(itemId)
                    if not tool then
                        movePotionToToolSlot(itemId)
                        tool = getPotionTool(itemId)
                    end
                    if tool and tool.Parent then
                        local previous = getEquippedTool()
                        local equipped = tool.Parent == S.Character
                        if not equipped then
                            equipped = pcall(function()
                                humanoid:EquipTool(tool)
                            end)
                            if equipped then
                                task.wait(0.15)
                            end
                        end
                        if equipped and tool.Parent == S.Character and S.Running and CONFIG.AutoUsePotions then
                            local activated = pcall(function()
                                tool:Activate()
                            end)
                            if activated then
                                S.LastPotionUse = os.clock()
                                task.wait(1)
                            end
                        end
                        if previous and previous.Parent and previous ~= tool and previous.Parent ~= S.Character then
                            pcall(function()
                                humanoid:EquipTool(previous)
                            end)
                        end
                        if S.LastPotionUse > 0 and os.clock() - S.LastPotionUse < 1.5 then
                            return
                        end
                    end
                end
            end
        end)
        S.PotionBusy = false
    end)
end

local function refreshAutoAssignStatus()
    if not S.AutoAssignLabel then
        return
    end
    local enabled = getAutoAssignState()
    if enabled == nil then
        S.AutoAssignLabel:Set("Auto Assign status: unavailable")
    else
        S.AutoAssignLabel:Set("Auto Assign status: " .. (enabled and "Enabled" or "Disabled"))
    end
end

Window = Library:CreateWindow({
    Title = "[V13] Blox Loot",
    Subtitle = "By Ovei",
    Icon = "home",
    Width = 680,
    Height = 440,
    MinSize = Vector2.new(400, 300),
    MaxSize = Vector2.new(1000, 760),
    SidebarWidth = 160,
    CornerRadius = 10,
    AnimationSpeed = 1,
    Theme = "Dark",
    ToggleKey = "RightShift",
    PaletteKey = "K",
    Resizable = true,
    ConfirmClose = false,
})

if Window.gui then
    trackConnection(Window.gui.Destroying:Connect(function()
        stop(false)
    end))
end

local combatTab = Window:CreateTab({ Name = "Combat", Icon = "home" })
local farmTab = Window:CreateTab({ Name = "Auto Farm", Icon = "settings" })
local playersTab = Window:CreateTab({ Name = "Players", Icon = "user" })
local lootTab = Window:CreateTab({ Name = "Loot", Icon = "grid" })
local visualTab = Window:CreateTab({ Name = "Visuals", Icon = "grid" })
local dashboardTab = Window:CreateTab({ Name = "Dashboard", Icon = "home" })
local bossTab = Window:CreateTab({ Name = "Bosses", Icon = "grid" })
local equipmentTab = Window:CreateTab({ Name = "Equipment", Icon = "user" })
local progressionTab = Window:CreateTab({ Name = "Progression", Icon = "trophy" })

local combatSection = combatTab:CreateSection({ Name = "Combat Settings" })
combatSection:CreateToggle({
    Name = "Auto Attack",
    Description = "Attacks a valid nearby target when the game's cooldown allows it.",
    Default = CONFIG.AutoAttack,
    Callback = function(value)
        CONFIG.AutoAttack = value
    end,
})
combatSection:CreateSlider({
    Name = "Attack Attempt Interval",
    Description = "How often the script checks whether it can attack. The game still controls the real cooldown.",
    Min = 0.05,
    Max = 0.50,
    Default = CONFIG.AttackInterval,
    Increment = 0.01,
    Suffix = "s",
    Callback = function(value)
        CONFIG.AttackInterval = value
    end,
})
combatSection:CreateSlider({
    Name = "Attack Range",
    Min = 5,
    Max = 30,
    Default = CONFIG.AttackRange,
    Increment = 1,
    Suffix = " studs",
    Callback = function(value)
        CONFIG.AttackRange = value
    end,
})
combatSection:CreateToggle({
    Name = "No Idle Animation",
    Description = "Stops selected idle/tool-idle tracks only; it does not speed up the attack animation.",
    Default = CONFIG.NoAnimLock,
    Callback = function(value)
        CONFIG.NoAnimLock = value
    end,
})

local farmSection = farmTab:CreateSection({ Name = "Farm Settings" })
farmSection:CreateToggle({
    Name = "Auto Farm",
    Default = CONFIG.AutoFarm,
    Callback = function(value)
        CONFIG.AutoFarm = value
        if not value then
            cancelFarmTween()
        end
    end,
})
farmSection:CreateDropdown({
    Name = "Farm Movement",
    Options = { "Tween", "Teleport" },
    Default = CONFIG.FarmMovement,
    Callback = function(value)
        CONFIG.FarmMovement = value
        if value ~= "Tween" then
            cancelFarmTween()
        end
    end,
})
farmSection:CreateSlider({
    Name = "Farm Tween Speed",
    Min = 20,
    Max = 250,
    Default = CONFIG.FarmTweenSpeed,
    Increment = 5,
    Suffix = " studs/s",
    Callback = function(value)
        CONFIG.FarmTweenSpeed = value
    end,
})
farmSection:CreateSlider({
    Name = "Farm Scan Range",
    Min = 50,
    Max = 1000,
    Default = CONFIG.FarmRange,
    Increment = 10,
    Suffix = " studs",
    Callback = function(value)
        CONFIG.FarmRange = value
    end,
})
farmSection:CreateDescription({
    Text = "Enemy names use live model names and game configs. Tween movement follows the enemy ground height, including lower platforms. Clear selection to farm all detected enemies.",
})
S.MobDropdown = farmSection:CreateMultiDropdown({
    Name = "Select Enemies",
    Options = {},
    Default = {},
    Searchable = true,
    Placeholder = "All detected enemies",
    Callback = function(values)
        CONFIG.FarmMobs = {}
        for _, option in ipairs(values) do
            local key = S.MobOptionToKey[option]
            if key then
                CONFIG.FarmMobs[key] = true
            end
        end
    end,
})
farmSection:CreateSlider({
    Name = "Enemy Stand-off Distance",
    Description = "How close the tween approaches before stopping to attack.",
    Min = 1.5,
    Max = 8,
    Default = CONFIG.FarmStandOff,
    Increment = 0.5,
    Suffix = " studs",
    Callback = function(value)
        CONFIG.FarmStandOff = value
        cancelFarmTween()
    end,
})
farmSection:CreateSlider({
    Name = "Stop Moving At",
    Min = 3,
    Max = 10,
    Default = CONFIG.FarmEngageDistance,
    Increment = 0.5,
    Suffix = " studs",
    Callback = function(value)
        CONFIG.FarmEngageDistance = value
    end,
})
farmSection:CreateButton({
    Name = "Refresh Enemy List",
    Description = "Scans client actors and workspace enemy models.",
    Callback = function()
        refreshMobCache()
        if refreshMobDropdown then
            refreshMobDropdown(true)
        end
        local count = 0
        for _ in pairs(S.MobCache) do
            count = count + 1
        end
        Window:Toast(count > 0 and ("Detected " .. count .. " enemy types") or "No enemies detected", 2)
    end,
})

local bossSection = bossTab:CreateSection({ Name = "Boss Farming" })
bossSection:CreateToggle({
    Name = "Auto Boss Farm",
    Description = "Targets bosses recognized from the game's Boss Rune enemy IDs, model names, or boss flags.",
    Default = CONFIG.AutoBossFarm,
    Callback = function(value)
        CONFIG.AutoBossFarm = value
    end,
})
bossSection:CreateToggle({
    Name = "Auto World Boss",
    Description = "Targets enemies marked or named as world bosses by the live game model.",
    Default = CONFIG.AutoWorldBoss,
    Callback = function(value)
        CONFIG.AutoWorldBoss = value
    end,
})
bossSection:CreateToggle({
    Name = "Prioritize Bosses",
    Default = CONFIG.PrioritizeBosses,
    Callback = function(value)
        CONFIG.PrioritizeBosses = value
    end,
})
bossSection:CreateToggle({
    Name = "Prioritize Rare Enemies",
    Description = "Uses rarity attributes when the enemy model exposes them.",
    Default = CONFIG.PrioritizeRareEnemies,
    Callback = function(value)
        CONFIG.PrioritizeRareEnemies = value
    end,
})
S.BossDropdown = bossSection:CreateMultiDropdown({
    Name = "Bosses to Target",
    Options = {},
    Default = {},
    Searchable = true,
    Placeholder = "All detected bosses",
    Callback = function(values)
        CONFIG.BossEnemies = {}
        for _, option in ipairs(values) do
            local enemyId = S.BossOptionMap[option]
            if enemyId then
                CONFIG.BossEnemies[enemyId] = true
            end
        end
    end,
})
bossSection:CreateDescription({
    Text = "Boss Farm uses enemy IDs from the game's Boss Rune config plus live boss tags. Selecting no boss IDs targets every recognized boss. World Boss still requires a world-boss name or model flag.",
})

local playerSection = playersTab:CreateSection({ Name = "Player Targeting" })
playerSection:CreateToggle({
    Name = "Auto Target Selected Players",
    Default = CONFIG.AutoTargetPlayers,
    Callback = function(value)
        CONFIG.AutoTargetPlayers = value
    end,
})
playerSection:CreateSlider({
    Name = "Player Target Range",
    Min = 10,
    Max = 300,
    Default = CONFIG.PlayerRange,
    Increment = 5,
    Suffix = " studs",
    Callback = function(value)
        CONFIG.PlayerRange = value
    end,
})
playerSection:CreateToggle({
    Name = "Kill Aura Players",
    Default = CONFIG.KillAuraPlayers,
    Callback = function(value)
        CONFIG.KillAuraPlayers = value
    end,
})
playerSection:CreateSlider({
    Name = "Kill Aura Range",
    Min = 5,
    Max = 200,
    Default = CONFIG.KillAuraRange,
    Increment = 5,
    Suffix = " studs",
    Callback = function(value)
        CONFIG.KillAuraRange = value
    end,
})
playerSection:CreateDescription({
    Text = "The dropdown targets players by UserId, so duplicate display names and respawns do not leave stale Player references.",
})
S.PlayerDropdown = playerSection:CreateMultiDropdown({
    Name = "Select Players",
    Options = {},
    Default = {},
    Searchable = true,
    Placeholder = "No players selected",
    Callback = function(values)
        CONFIG.TargetPlayerIds = {}
        for _, option in ipairs(values) do
            local player = S.PlayerOptionMap[option]
            if player and player.Parent == Players then
                CONFIG.TargetPlayerIds[player.UserId] = true
            end
        end
    end,
})

local lootSection = lootTab:CreateSection({ Name = "Loot Collection" })
lootSection:CreateToggle({
    Name = "Auto Loot",
    Default = CONFIG.AutoLoot,
    Callback = function(value)
        CONFIG.AutoLoot = value
    end,
})
lootSection:CreateSlider({
    Name = "Loot Detection Range",
    Min = 10,
    Max = 300,
    Default = CONFIG.LootRange,
    Increment = 5,
    Suffix = " studs",
    Callback = function(value)
        CONFIG.LootRange = value
    end,
})
lootSection:CreateSlider({
    Name = "Loot Attempt Delay",
    Min = 0.25,
    Max = 2,
    Default = CONFIG.LootDelay,
    Increment = 0.05,
    Suffix = "s",
    Callback = function(value)
        CONFIG.LootDelay = value
    end,
})
lootSection:CreateToggle({
    Name = "Pickup Runes",
    Default = CONFIG.PickupRunes,
    Callback = function(value)
        CONFIG.PickupRunes = value
    end,
})
lootSection:CreateToggle({
    Name = "Pickup Materials",
    Default = CONFIG.PickupMaterials,
    Callback = function(value)
        CONFIG.PickupMaterials = value
    end,
})
lootSection:CreateToggle({
    Name = "Pickup All",
    Description = "Includes detected loot drops regardless of item type. Only detected drop objects are targeted.",
    Default = CONFIG.PickupAll,
    Callback = function(value)
        CONFIG.PickupAll = value
    end,
})
lootSection:CreateDescription({
    Text = "Auto Loot pauses Auto Farm and combat movement, approaches detected drops, and activates their prompt, click interaction, or touch pickup when supported. It collects eligible nearby drops before farming resumes. Pickup All includes every detected drop object.",
})

lootSection:CreateDropdown({
    Name = "Minimum Loot Rarity",
    Options = { "Any", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" },
    Default = CONFIG.LootMinRarity,
    Callback = function(value)
        CONFIG.LootMinRarity = value
    end,
})
S.LootItemDropdown = lootSection:CreateMultiDropdown({
    Name = "Specific Items",
    Options = {},
    Default = {},
    Searchable = true,
    Placeholder = "All matching items",
    Callback = function(values)
        CONFIG.LootItems = {}
        for _, name in ipairs(values) do
            CONFIG.LootItems[name] = true
        end
    end,
})
lootSection:CreateToggle({
    Name = "Loot Notifications",
    Default = CONFIG.LootNotifications,
    Callback = function(value)
        CONFIG.LootNotifications = value
    end,
})
lootSection:CreateToggle({
    Name = "Loot ESP Labels",
    Default = CONFIG.LootESPLabels,
    Callback = function(value)
        CONFIG.LootESPLabels = value
        if not value then
            for item, gui in pairs(S.LootBillboards) do
                if gui then
                    gui:Destroy()
                end
                S.LootBillboards[item] = nil
            end
        end
    end,
})
lootSection:CreateToggle({
    Name = "Auto Chest Collection",
    Default = CONFIG.AutoChest,
    Callback = function(value)
        CONFIG.AutoChest = value
    end,
})
lootSection:CreateSlider({
    Name = "Chest Detection Range",
    Min = 10,
    Max = 300,
    Default = CONFIG.ChestRange,
    Increment = 5,
    Suffix = " studs",
    Callback = function(value)
        CONFIG.ChestRange = value
    end,
})

local visualSection = visualTab:CreateSection({ Name = "ESP" })
visualSection:CreateToggle({
    Name = "Player ESP",
    Default = CONFIG.PlayerESP,
    Callback = function(value)
        CONFIG.PlayerESP = value
        if not value then
            for player, data in pairs(S.PlayerHighlights) do
                destroyHighlight(data.Highlight)
                S.PlayerHighlights[player] = nil
            end
        end
    end,
})
visualSection:CreateToggle({
    Name = "Loot ESP",
    Default = CONFIG.LootESP,
    Callback = function(value)
        CONFIG.LootESP = value
        if not value then
            for item, highlight in pairs(S.LootHighlights) do
                destroyHighlight(highlight)
                S.LootHighlights[item] = nil
            end
        end
    end,
})

local movementSection = visualTab:CreateSection({ Name = "Movement" })
movementSection:CreateToggle({
    Name = "Enable WalkSpeed",
    Default = CONFIG.WalkSpeedEnabled,
    Callback = function(value)
        CONFIG.WalkSpeedEnabled = value
        if not value then
            applyWalkSpeed()
        end
    end,
})
movementSection:CreateSlider({
    Name = "WalkSpeed",
    Min = 16,
    Max = 120,
    Default = CONFIG.WalkSpeed,
    Increment = 1,
    Callback = function(value)
        CONFIG.WalkSpeed = value
        if CONFIG.WalkSpeedEnabled then
            applyWalkSpeed()
        end
    end,
})
movementSection:CreateToggle({
    Name = "God Mode",
    Description = "Restores the original local health override. Server-side damage checks may still apply.",
    Default = CONFIG.GodMode,
    Callback = function(value)
        CONFIG.GodMode = value
        applyGodMode()
    end,
})

local equipmentSection = equipmentTab:CreateSection({ Name = "Equipment Automation" })
equipmentSection:CreateToggle({
    Name = "Auto Equip Best Weapon",
    Description = "Ranks carried Tools using visible Damage, Power, Attack, Strength, DPS, and Level values.",
    Default = CONFIG.AutoEquipBestWeapon,
    Callback = function(value)
        CONFIG.AutoEquipBestWeapon = value
    end,
})
equipmentSection:CreateToggle({
    Name = "Auto Use Selected Potions",
    Default = CONFIG.AutoUsePotions,
    Callback = function(value)
        CONFIG.AutoUsePotions = value
    end,
})
S.PotionDropdown = equipmentSection:CreateMultiDropdown({
    Name = "Select Potions",
    Options = {},
    Default = {},
    Searchable = true,
    Placeholder = "Select owned potions",
    Callback = function(values)
        CONFIG.PotionItems = {}
        for _, option in ipairs(values) do
            local itemId = S.PotionOptionToId[option]
            if itemId then
                CONFIG.PotionItems[itemId] = true
            end
        end
    end,
})
equipmentSection:CreateSlider({
    Name = "Potion Use Interval",
    Min = 3,
    Max = 60,
    Default = CONFIG.PotionInterval,
    Increment = 1,
    Suffix = "s",
    Callback = function(value)
        CONFIG.PotionInterval = value
    end,
})
equipmentSection:CreateDescription({
    Text = "Potion choices are populated from owned BagSlots and ToolSlots using the game's ConsumableConfig. Selected potions are moved into an empty tool slot when needed, then activated through their normal Tool behavior.",
})

local progressionSection = progressionTab:CreateSection({ Name = "Stat Point Allocation" })
local initialAutoAssign = getAutoAssignState()
local autoAssignInitializing = true
S.AutoAssignLabel = progressionSection:CreateLabel({
    Text = initialAutoAssign == nil and "Auto Assign status: Checking" or ("Auto Assign status: " .. (initialAutoAssign and "Enabled" or "Disabled"))
})
progressionSection:CreateToggle({
    Name = "Auto Assign Points",
    Description = "Uses the game's native ToggleAutoAssignPoints function. It distributes new stat points according to the game's own assignment rules.",
    Default = initialAutoAssign == true,
    Callback = function(enabled)
        if autoAssignInitializing then
            return
        end
        local current = getAutoAssignState()
        if current ~= nil and current == enabled then
            refreshAutoAssignStatus()
            return
        end
        local ok, result = invokePlayerRemote("ToggleAutoAssignPoints")
        if not ok then
            Window:Toast("Auto Assign failed: " .. tostring(result), 3)
        end
        task.delay(0.35, refreshAutoAssignStatus)
    end,
})
autoAssignInitializing = false
progressionSection:CreateButton({
    Name = "Refresh Auto Assign Status",
    Callback = function()
        refreshAutoAssignStatus()
    end,
})
progressionSection:CreateDescription({
    Text = "Left Points are the unspent stat points. The game's assignment categories are AttackPoints, HealthPoints, and LoadPoints. This control does not trigger Rebirth.",
})

local advancedSection = equipmentTab:CreateSection({ Name = "Game-Dependent Systems" })
advancedSection:CreateDescription({
    Text = "Auto Equip Best Traits — not wired: trait storage and equip remote are not present in the supplied source.",
})
advancedSection:CreateDescription({
    Text = "Auto Quest Claim — not wired: quest state and claim remote are not present in the supplied source.",
})

local systemSection = visualTab:CreateSection({ Name = "Script" })
systemSection:CreateButton({
    Name = "Unload Script",
    Description = "Stops all loops, removes ESP, restores WalkSpeed, and closes this window.",
    Callback = function()
        stop(true)
    end,
})

local dashboardSection = dashboardTab:CreateSection({ Name = "Live Overview" })
S.StatusLabel = dashboardSection:CreateLabel({ Text = "Status: Starting" })
S.TargetLabel = dashboardSection:CreateLabel({ Text = "Target: Idle" })
S.StatsLabel = dashboardSection:CreateLabel({ Text = "Kills: 0  |  Loot: 0  |  Session: 00:00:00" })

dashboardSection:CreateButton({
    Name = "Start All",
    Description = "Starts combat, farming, loot, chest, weapon, and potion systems that are configured.",
    Callback = function()
        CONFIG.AutoAttack = true
        CONFIG.AutoFarm = true
        CONFIG.AutoLoot = true
        CONFIG.AutoChest = true
        CONFIG.AutoEquipBestWeapon = true
        CONFIG.AutoUsePotions = next(CONFIG.PotionItems) ~= nil
        Window:Toast("Automation started", 2)
    end,
})
dashboardSection:CreateButton({
    Name = "Stop All",
    Description = "Stops active automation without unloading the interface.",
    Callback = function()
        CONFIG.AutoAttack = false
        CONFIG.AutoFarm = false
        CONFIG.AutoBossFarm = false
        CONFIG.AutoWorldBoss = false
        CONFIG.AutoLoot = false
        CONFIG.AutoChest = false
        CONFIG.AutoTargetPlayers = false
        CONFIG.KillAuraPlayers = false
        CONFIG.AutoEquipBestWeapon = false
        CONFIG.AutoUsePotions = false
        CONFIG.PlayerESP = false
        CONFIG.LootESP = false
        CONFIG.LootESPLabels = false
        CONFIG.WalkSpeedEnabled = false
        CONFIG.GodMode = false
        applyWalkSpeed()
        applyGodMode()
        cancelFarmTween()
        cancelLootTween()
        S.CurrentTarget = "Idle"
        S.TargetHumanoid = nil
        Window:Toast("Automation stopped", 2)
    end,
})

local configSection = dashboardTab:CreateSection({ Name = "Configuration" })
configSection:CreateButton({
    Name = "Save Configuration",
    Callback = function()
        local _, message = saveConfig()
        Window:Toast(message, 3)
    end,
})
configSection:CreateButton({
    Name = "Load Configuration",
    Description = "Loads saved values for the next script run; restart the script to refresh all control states.",
    Callback = function()
        local ok, message = loadConfig()
        Window:Toast(message .. (ok and " — restart recommended" or ""), 3)
    end,
})

local function refreshLootItemDropdown()
    if not S.LootItemDropdown then
        return
    end
    local names = {}
    local seen = {}
    for item in pairs(S.LootCache) do
        if item and item.Parent then
            local name = getLootDisplayName(item)
            if not seen[name] then
                seen[name] = true
                table.insert(names, name)
            end
        end
    end
    table.sort(names)
    local signature = table.concat(names, "\1")
    if signature == S.LootOptionSignature then
        return
    end
    S.LootOptionSignature = signature
    local selected = {}
    for name in pairs(CONFIG.LootItems) do
        if seen[name] then
            table.insert(selected, name)
        end
    end
    S.LootItemDropdown:SetOptions(names)
    S.LootItemDropdown:Set(selected, true)
end

refreshBossDropdown = function(force)
    if not S.BossDropdown then
        return
    end
    local selectedIds = {}
    for enemyId, enabled in pairs(CONFIG.BossEnemies) do
        if enabled then
            selectedIds[enemyId] = true
        end
    end
    for _, option in ipairs(S.BossDropdown:Get()) do
        local enemyId = S.BossOptionMap[option]
        if enemyId then
            selectedIds[enemyId] = true
        end
    end

    local options = {}
    local optionMap = {}
    for enemyId, bossName in pairs(BossEnemyNameById) do
        local option = string.format("%s  [%s]", bossName, enemyId)
        optionMap[option] = enemyId
        table.insert(options, option)
    end
    table.sort(options)
    local signature = table.concat(options, "\1")
    if not force and signature == S.BossOptionSignature then
        return
    end
    S.BossOptionSignature = signature
    S.BossOptionMap = optionMap

    local selection = {}
    CONFIG.BossEnemies = {}
    for _, option in ipairs(options) do
        local enemyId = optionMap[option]
        if selectedIds[enemyId] then
            table.insert(selection, option)
            CONFIG.BossEnemies[enemyId] = true
        end
    end
    S.BossDropdown:SetOptions(options)
    S.BossDropdown:Set(selection, true)
end

refreshMobDropdown = function(force)
    if not S.MobDropdown then
        return
    end

    local selectedKeys = {}
    for key, enabled in pairs(CONFIG.FarmMobs) do
        if enabled then
            selectedKeys[key] = true
        end
    end
    for _, option in ipairs(S.MobDropdown:Get()) do
        local key = S.MobOptionToKey[option]
        if key then
            selectedKeys[key] = true
        end
    end

    local options = {}
    local optionToKey = {}
    for key, records in pairs(S.MobCache) do
        local option = getMobOptionLabel(key, records)
        if optionToKey[option] and optionToKey[option] ~= key then
            option = option .. " <" .. tostring(key) .. ">"
        end
        optionToKey[option] = key
        table.insert(options, option)
    end
    table.sort(options)

    local signature = table.concat(options, "\1")
    if not force and signature == S.MobOptionSignature then
        return
    end
    S.MobOptionSignature = signature
    S.MobOptionToKey = optionToKey

    local validSelection = {}
    CONFIG.FarmMobs = {}
    for _, option in ipairs(options) do
        local key = optionToKey[option]
        if selectedKeys[key] then
            table.insert(validSelection, option)
            CONFIG.FarmMobs[key] = true
        end
    end

    S.MobDropdown:SetOptions(options)
    S.MobDropdown:Set(validSelection, true)
end

local function refreshPlayerDropdown()
    if not S.PlayerDropdown then
        return
    end

    local options = {}
    local optionMap = {}
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local option = string.format("%s (%d)", player.Name, player.UserId)
            table.insert(options, option)
            optionMap[option] = player
        end
    end
    table.sort(options)

    local selectedBefore = {}
    for _, option in ipairs(S.PlayerDropdown:Get()) do
        table.insert(selectedBefore, option)
    end
    if #selectedBefore == 0 then
        for option, player in pairs(optionMap) do
            if CONFIG.TargetPlayerIds[player.UserId] then
                table.insert(selectedBefore, option)
            end
        end
    end
    S.PlayerDropdown:SetOptions(options)

    local validSelection = {}
    for _, option in ipairs(selectedBefore) do
        if optionMap[option] then
            table.insert(validSelection, option)
        end
    end
    S.PlayerDropdown:Set(validSelection, true)

    S.PlayerOptionMap = optionMap
    CONFIG.TargetPlayerIds = {}
    for _, option in ipairs(validSelection) do
        local player = optionMap[option]
        if player then
            CONFIG.TargetPlayerIds[player.UserId] = true
        end
    end
end

local function updateDashboard()
    if not S.StatusLabel then
        return
    end
    local now = os.clock()
    if now - S.LastDashboardUpdate < 0.5 then
        return
    end
    S.LastDashboardUpdate = now
    local active = {}
    if CONFIG.AutoAttack then table.insert(active, "Attack") end
    if CONFIG.AutoFarm then table.insert(active, "Farm") end
    if CONFIG.AutoBossFarm then table.insert(active, "Boss") end
    if CONFIG.AutoWorldBoss then table.insert(active, "World Boss") end
    if CONFIG.AutoLoot then table.insert(active, "Loot") end
    if CONFIG.AutoChest then table.insert(active, "Chest") end
    if CONFIG.AutoEquipBestWeapon then table.insert(active, "Equip") end
    if CONFIG.AutoUsePotions then table.insert(active, "Potions") end
    if CONFIG.AutoTargetPlayers then table.insert(active, "Player Target") end
    if CONFIG.KillAuraPlayers then table.insert(active, "Player Aura") end
    S.StatusLabel:Set("Active: " .. (#active > 0 and table.concat(active, " / ") or "Idle"))

    local humanoid = S.TargetHumanoid
    local healthText = ""
    if humanoid and humanoid.Parent then
        healthText = string.format("  |  HP: %d/%d", math.max(0, math.floor(humanoid.Health)), math.max(1, math.floor(humanoid.MaxHealth)))
    end
    S.TargetLabel:Set("Target: " .. tostring(S.CurrentTarget) .. healthText)

    local elapsed = math.max(0, math.floor(os.clock() - S.SessionStarted))
    local hours = math.floor(elapsed / 3600)
    local minutes = math.floor((elapsed % 3600) / 60)
    local seconds = elapsed % 60
    S.StatsLabel:Set(string.format("Defeated: %d  |  Loot collected: %d  |  Session: %02d:%02d:%02d", S.Kills, S.LootCollected, hours, minutes, seconds))
end

seedWorkspaceCandidates()
refreshMobCache()
refreshMobDropdown()
refreshBossDropdown(true)
refreshPlayerDropdown()
refreshLootCache()
refreshLootItemDropdown()
refreshPotionDropdown()
refreshAutoAssignStatus()

trackConnection(Players.PlayerAdded:Connect(function()
    task.defer(refreshPlayerDropdown)
end))
trackConnection(Players.PlayerRemoving:Connect(function()
    task.defer(refreshPlayerDropdown)
end))

task.spawn(function()
    local lastIdleCleanup = 0
    local lastAutoAssignCheck = 0

    while S.Running do
        local root = S.Root
        local humanoid = S.Humanoid
        local tool = getEquippedTool()
        S.TargetHumanoid = nil
        S.CurrentTarget = S.LootPriorityActive and (S.LootPriorityLabel or "Collecting Loot") or "Idle"
        local now = os.clock()

        if root and root.Parent and humanoid and humanoid.Health > 0 then
            if S.LootPriorityActive then
                cancelFarmTween()
            else
                local targetRoot
                local attemptedAttack = false
                local chestRecord
                local chestDistance = math.huge
                if CONFIG.AutoChest then
                    chestRecord, chestDistance = findNearestChest()
                end

                if CONFIG.AutoTargetPlayers then
                    local player, selectedRoot = findNearestPlayer(CONFIG.PlayerRange, true)
                    targetRoot = selectedRoot
                    if player then
                        S.CurrentTarget = player.Name .. " (Player)"
                        S.TargetHumanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
                    end
                end
                if not targetRoot and CONFIG.KillAuraPlayers then
                    local player, auraRoot = findNearestPlayer(CONFIG.KillAuraRange, false)
                    targetRoot = auraRoot
                    if player then
                        S.CurrentTarget = player.Name .. " (Player)"
                        S.TargetHumanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
                    end
                end

                if targetRoot and targetRoot.Parent then
                    cancelLootTween()
                    cancelFarmTween()
                    local distance = (targetRoot.Position - root.Position).Magnitude
                    facePosition(targetRoot.Position)
                    if CONFIG.AutoAttack and tool and distance <= CONFIG.AttackRange then
                        activateTool()
                        attemptedAttack = true
                    end
                elseif chestRecord then
                    cancelLootTween()
                    local chestPart = getChestRootPart(chestRecord.Object)
                    local interactionRange = getChestInteractionRange(chestRecord)
                    S.CurrentTarget = "Chest: " .. getLootDisplayName(chestRecord.Object)
                    attemptedAttack = true
                    if chestPart and chestDistance > math.max(1.5, interactionRange - 1) then
                        local chestTarget = {
                            Model = chestRecord.Object,
                            Root = chestPart,
                            Humanoid = nil,
                        }
                        if CONFIG.FarmMovement == "Teleport" then
                            cancelFarmTween()
                            local destination = getMobApproachCFrame(chestTarget)
                            if destination then
                                pcall(function()
                                    root.CFrame = destination
                                end)
                            end
                        else
                            tweenToMob(chestTarget)
                        end
                    else
                        cancelFarmTween()
                        tryOpenChest(chestRecord)
                    end
                elseif CONFIG.AutoWorldBoss or CONFIG.AutoBossFarm or CONFIG.AutoFarm then
                    local mode = CONFIG.AutoWorldBoss and CONFIG.AutoBossFarm and "anyboss"
                        or (CONFIG.AutoWorldBoss and "worldboss" or (CONFIG.AutoBossFarm and "boss" or nil))
                    local mob, distance = findNearestMob(CONFIG.FarmRange, mode)
                    if mob and mob.Root and mob.Root.Parent then
                        local displayName = getMobDisplayName(mob.Key, { mob }) or mob.Model.Name
                        S.CurrentTarget = displayName
                        S.TargetHumanoid = mob.Humanoid
                        if distance > CONFIG.FarmEngageDistance then
                            if CONFIG.FarmMovement == "Teleport" then
                                cancelFarmTween()
                                local destination = getMobApproachCFrame(mob)
                                if destination then
                                    pcall(function()
                                        root.CFrame = destination
                                    end)
                                end
                            else
                                tweenToMob(mob)
                            end
                        else
                            cancelFarmTween()
                            facePosition(mob.Root.Position)
                            if CONFIG.AutoAttack and tool and distance <= CONFIG.AttackRange then
                                activateTool()
                                attemptedAttack = true
                            end
                        end
                    else
                        cancelFarmTween()
                        S.CurrentTarget = (mode == "worldboss" and "No world boss detected")
                            or ((mode == "boss" or mode == "anyboss") and "No boss detected" or "No enemy in range")
                    end
                else
                    cancelFarmTween()
                end

                if CONFIG.AutoAttack and tool and not attemptedAttack
                    and not targetRoot and not chestRecord
                    and not CONFIG.AutoFarm and not CONFIG.AutoBossFarm and not CONFIG.AutoWorldBoss then
                    local mob, distance = findNearestMob(CONFIG.AttackRange)
                    if mob and mob.Root and mob.Root.Parent and distance <= CONFIG.AttackRange then
                        S.CurrentTarget = getMobDisplayName(mob.Key, { mob }) or mob.Model.Name
                        S.TargetHumanoid = mob.Humanoid
                        facePosition(mob.Root.Position)
                        activateTool()
                        attemptedAttack = true
                    end
                end

            end

            if CONFIG.NoAnimLock and now - lastIdleCleanup >= 0.30 then
                stopIdleAnimations()
                lastIdleCleanup = now
            end

            if now - S.LastEquipCheck >= 2 then
                S.LastEquipCheck = now
                if CONFIG.AutoEquipBestWeapon then
                    equipBestWeapon()
                end
                useSelectedPotions()
                if now - S.LastPotionDropdownRefresh >= 8 then
                    S.LastPotionDropdownRefresh = now
                    refreshPotionDropdown()
                end
            end
        end

        updateDashboard()
        if os.clock() - lastAutoAssignCheck >= 2 then
            lastAutoAssignCheck = os.clock()
            refreshAutoAssignStatus()
        end
        task.wait(math.clamp(CONFIG.AttackInterval, 0.05, 0.75))
    end
end)

task.spawn(function()
    while S.Running do
        refreshMobCache()
        refreshMobDropdown()
        refreshBossDropdown()

        if CONFIG.AutoLoot or CONFIG.LootESP or CONFIG.LootESPLabels or CONFIG.AutoChest then
            refreshLootCache()
            refreshLootItemDropdown()
        else
            S.LootCache = {}
            S.ChestCache = {}
        end

        task.wait(1.75)
    end
end)

task.spawn(function()
    while S.Running do
        if CONFIG.AutoLoot and S.Root and not S.LootPriorityActive then
            local record = findNearestLoot()
            if record and record.Object and record.Object.Parent then
                S.LootPriorityActive = true
                cancelFarmTween()
                local visited = {}
                pcall(function()
                    while S.Running and CONFIG.AutoLoot and record and record.Object and record.Object.Parent do
                        local item = record.Object
                        visited[item] = true
                        S.LootPriorityLabel = "Loot: " .. getLootDisplayName(item)
                        cancelLootTween()
                        local ok, collected = pcall(tryPickup, record)
                        if not ok or not collected then
                            S.LootAttempts[item] = os.clock()
                        end
                        cancelLootTween()
                        record = findNearestLoot(visited)
                    end
                end)
                S.LootPriorityActive = false
                S.LootPriorityLabel = nil
            else
                cancelLootTween()
            end
        elseif not CONFIG.AutoLoot or not S.Root then
            cancelLootTween()
        end
        task.wait(math.max(CONFIG.LootDelay, 0.25))
    end
end)

task.spawn(function()
    while S.Running do
        updatePlayerESP()
        updateLootESP()
        task.wait(0.50)
    end
end)

task.spawn(function()
    while S.Running do
        applyWalkSpeed()
        applyGodMode()
        updateDashboard()
        task.wait(0.20)
    end
end)

Window:Toast("[V13] Blox Loot loaded", 3)
