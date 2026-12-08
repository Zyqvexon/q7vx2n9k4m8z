local previous = getgenv().AnimePixelLegends
if previous and type(previous.Stop) == "function" then
    pcall(previous.Stop)
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local AnimePixelLegends = {
    Running = true,
    Flags = {},
    Conns = {},
    Threads = {},
    InStage = false,
    StartedAt = 0,
    SummonAt = 0,
    SummonBusy = false,
}

local Window
getgenv().AnimePixelLegends = AnimePixelLegends

local Defs
local Story

pcall(function()
    Defs = require(ReplicatedStorage.Shared.Defs)
end)

pcall(function()
    Story = require(ReplicatedStorage.Shared.Story)
end)

local PER_CHAPTER = tonumber(Story and Story.PerChapter) or 5

local KNOWN_CHAPTER_NAMES = {
    "Wisteria Shrine",
    "Dungeon Gate",
    "Leaf Village",
    "Devil City",
    "Sol Cathedral",
    "Marine Fortress",
    "Hollow Desert",
    "Death City",
    "Green Planet",
    "Sky Dungeon",
    "Cursed Station",
    "Monster Village",
    "Ant Nest",
}

local chapterSource = Story and Story.Chapters
local sourceChapterCount = type(chapterSource) == "table" and #chapterSource or 0
local CHAPTER_COUNT = math.max(sourceChapterCount, #KNOWN_CHAPTER_NAMES)

local DIFFICULTIES = {}
local difficultySource = Story and Story.Diffs

if type(difficultySource) == "table" then
    for id, data in pairs(difficultySource) do
        if type(data) == "table" then
            DIFFICULTIES[#DIFFICULTIES + 1] = {
                id = tonumber(id) or 1,
                name = tostring(data.name or id),
            }
        end
    end

    table.sort(DIFFICULTIES, function(a, b)
        return a.id < b.id
    end)
end

if #DIFFICULTIES == 0 then
    DIFFICULTIES = {
        { id = 1, name = "NORMAL" },
        { id = 2, name = "HARD" },
        { id = 3, name = "NIGHTMARE" },
        { id = 4, name = "ABYSS" },
    }
end

local CHAPTER_OPTIONS = {}
local DIFFICULTY_OPTIONS = {}
local CHAPTER_NAME_FIELDS = {
    "nameEn",
    "englishName",
    "en",
    "NameEn",
    "EnglishName",
    "titleEn",
    "TitleEn",
    "displayName",
    "DisplayName",
    "mapName",
    "MapName",
    "title",
    "Title",
    "name",
    "Name",
}

local function getChapterName(index)
    local chapterData = type(chapterSource) == "table" and chapterSource[index]
    local chapterName

    if type(chapterData) == "string" then
        chapterName = chapterData
    elseif type(chapterData) == "table" then
        for _, field in ipairs(CHAPTER_NAME_FIELDS) do
            local candidate = chapterData[field]

            if type(candidate) == "string" then
                candidate = candidate:gsub("^%s+", ""):gsub("%s+$", "")

                if candidate:match("%a")
                    and candidate:match("^[%w%s%p]+$")
                    and not candidate:match("^[Cc][Hh][Aa][Pp][Tt][Ee][Rr]%s*#?%s*%d+$") then
                    chapterName = candidate
                    break
                end
            end
        end
    end

    if type(chapterName) == "string" then
        chapterName = chapterName:gsub("^%s+", ""):gsub("%s+$", "")
        chapterName = chapterName:gsub("^[Cc][Hh][Aa][Pp][Tt][Ee][Rr]%s*#?%s*%d+%s*[:%-]?%s*", "")
    end

    if not chapterName or chapterName == "" then
        chapterName = KNOWN_CHAPTER_NAMES[index] or ("Chapter " .. index)
    end

    return chapterName
end

for index = 1, CHAPTER_COUNT do
    CHAPTER_OPTIONS[index] = string.format(
        "Chapter %d - %s",
        index,
        getChapterName(index)
    )
end

for index, difficulty in ipairs(DIFFICULTIES) do
    local difficultyName = tostring(difficulty.name or "")

    if not difficultyName:match("%a")
        or not difficultyName:match("^[%w%s%p]+$")
        or tonumber(difficultyName) then
        difficultyName = "Difficulty"
    end

    DIFFICULTY_OPTIONS[index] = string.format(
        "%s (#%d)",
        string.upper(difficultyName),
        difficulty.id
    )
end

local BANNER_OPTIONS = {}
local BANNER_IDS = {}
local BANNER_NAMES = {
    goldenage = "GOLDEN AGE",
    cloverrivals = "CLOVER RIVALS",
    tempest = "TEMPEST",
    magus = "MAGUS",
    greattomb = "GREAT TOMB",
    adolla = "ADOLLA",
}
local bannerSource = Defs and Defs.Banners

local function getBannerDisplayName(banner)
    local idText = tostring(banner.id)
    local suppliedName = type(banner.name) == "string" and banner.name or nil

    if suppliedName
        and suppliedName:match("%a")
        and suppliedName:match("^[%w%s%p]+$") then
        return string.upper(suppliedName)
    end

    return BANNER_NAMES[string.lower(idText)] or string.upper(idText)
end

if type(bannerSource) == "table" then
    for _, banner in ipairs(bannerSource) do
        if banner and banner.id then
            local id = banner.id
            local idText = tostring(id)
            BANNER_IDS[#BANNER_IDS + 1] = id
            BANNER_OPTIONS[#BANNER_OPTIONS + 1] = string.format(
                "%s (%s)",
                getBannerDisplayName(banner),
                idText
            )
        end
    end
end

if #BANNER_IDS == 0 then
    BANNER_IDS = {
        "goldenage",
        "cloverrivals",
        "tempest",
        "magus",
        "greattomb",
        "adolla",
    }

    for _, id in ipairs(BANNER_IDS) do
        BANNER_OPTIONS[#BANNER_OPTIONS + 1] = string.format(
            "%s (%s)",
            BANNER_NAMES[id] or string.upper(id),
            id
        )
    end
end

local DEFAULTS = {
    Chapter = 1,
    Stage = 1,
    Diff = DIFFICULTIES[1].id,
    StageDelay = 5,
    ModeDelay = 10,
    SummonAmt = 1,
    Banner = BANNER_IDS[1] or "goldenage",
    SummonDelay = 3,
    AutoRetry = true,
}

for key, value in pairs(DEFAULTS) do
    AnimePixelLegends.Flags[key] = value
end

local function notify(message)
    message = tostring(message)
    print("[AnimePixelLegends] " .. message)

    if Window and not Window.unloaded then
        pcall(function()
            Window:Notify({
                title = "AnimePixelLegends",
                content = message,
                duration = 2.5,
            })
        end)
    end
end

local function getRemote(name)
    return Remotes:FindFirstChild(name)
end

local function invoke(name, ...)
    local remote = getRemote(name)
    if not remote then
        return false, "no remote " .. name
    end

    local args = table.pack(...)
    local success, result = pcall(function()
        return remote:InvokeServer(table.unpack(args, 1, args.n))
    end)

    if not success then
        return false, tostring(result)
    end

    if type(result) == "table" then
        if result.ok ~= nil then
            return result.ok == true, result
        end

        return true, result
    end

    return true, result
end

local function fire(name, ...)
    local remote = getRemote(name)
    if not remote then
        return false, "no remote " .. name
    end

    local args = table.pack(...)
    local success, err = pcall(function()
        remote:FireServer(table.unpack(args, 1, args.n))
    end)

    if success then
        return true
    end

    return false, tostring(err)
end

function AnimePixelLegends.Data()
    if AnimePixelLegends._data and os.clock() - (AnimePixelLegends._dataAt or 0) < 3 then
        return AnimePixelLegends._data
    end

    if type(getgc) ~= "function" then
        return AnimePixelLegends._data
    end

    local success, objects = pcall(getgc, true)
    if not success or type(objects) ~= "table" then
        return AnimePixelLegends._data
    end

    for _, value in pairs(objects) do
        if type(value) == "table"
            and rawget(value, "gems")
            and rawget(value, "team")
            and rawget(value, "dupes") then
            AnimePixelLegends._data = value
            AnimePixelLegends._dataAt = os.clock()
            return value
        end
    end

    return AnimePixelLegends._data
end

local function getHud()
    local rollBrawl = PlayerGui:FindFirstChild("RollBrawl")
    return rollBrawl and rollBrawl:FindFirstChild("HUD")
end

local function getHudButtons()
    local buttons = {}
    local hud = getHud()

    if hud then
        for _, descendant in ipairs(hud:GetDescendants()) do
            if descendant:IsA("TextButton") or descendant:IsA("ImageButton") then
                buttons[#buttons + 1] = descendant
            end
        end
    end

    return buttons
end

local function fireButton(button)
    if not button or not button.Visible then
        return false
    end

    local fired = false

    if type(getconnections) == "function" then
        pcall(function()
            for _, connection in ipairs(getconnections(button.MouseButton1Click)) do
                if connection.Fire then
                    connection:Fire()
                    fired = true
                end
            end
        end)
    end

    if not fired and type(firesignal) == "function" then
        fired = pcall(firesignal, button.MouseButton1Click)
    end

    return fired
end

function AnimePixelLegends.ClickKeys(keys)
    local hits = {}

    for _, button in ipairs(getHudButtons()) do
        local buttonName = string.lower(button.Name)
        local buttonText = button:IsA("TextButton")
            and string.lower(tostring(button.Text))
            or ""

        for _, key in ipairs(keys) do
            local search = string.lower(key)
            local matches = string.find(buttonName, search, 1, true)
                or (buttonText ~= "" and string.find(buttonText, search, 1, true))

            if matches then
                if fireButton(button) then
                    hits[#hits + 1] = button.Name
                end
                break
            end
        end
    end

    return hits
end

function AnimePixelLegends.Flat(chapter, stage)
    chapter = math.clamp(tonumber(chapter) or 1, 1, CHAPTER_COUNT)
    stage = math.clamp(tonumber(stage) or 1, 1, PER_CHAPTER)
    return (chapter - 1) * PER_CHAPTER + stage
end

function AnimePixelLegends.StartStage(chapter, stage, difficulty)
    chapter = tonumber(chapter) or tonumber(AnimePixelLegends.Flags.Chapter) or 1
    stage = tonumber(stage) or tonumber(AnimePixelLegends.Flags.Stage) or 1
    difficulty = tonumber(difficulty) or tonumber(AnimePixelLegends.Flags.Diff) or 1

    local flatIndex = AnimePixelLegends.Flat(chapter, stage)
    local success, result = invoke("Story", "start", flatIndex, difficulty)

    AnimePixelLegends.StartedAt = os.clock()
    AnimePixelLegends.InStage = success == true

    if success then
        notify(string.format(
            "START %d-%d | Difficulty %d | Stage %d",
            chapter,
            stage,
            difficulty,
            flatIndex
        ))
    else
        local message = type(result) == "table" and result.msg or result
        notify("START FAILED: " .. tostring(message))
    end

    return success, flatIndex
end

function AnimePixelLegends.NextStage()
    return invoke("Story", "next")
end

function AnimePixelLegends.LeaveStage()
    AnimePixelLegends.InStage = false
    local success = invoke("Story", "leave")
    notify("LEAVE " .. (success and "OK" or "FAILED"))
    return success
end

function AnimePixelLegends.SyncAuto()
    local flags = AnimePixelLegends.Flags
    local mode = false

    if flags.FarmBest or flags.BossFarm then
        mode = "repeat"
    elseif flags.AllStages or flags.AutoNext then
        mode = true
    elseif flags.AutoWaves then
        mode = "repeat"
    end

    fire("Setting", "storyAuto", mode)
    return mode
end

function AnimePixelLegends.BestStage(difficulty)
    local data = AnimePixelLegends.Data()
    if not data or not Story or type(Story.Prog) ~= "function" then
        return 1, 1, 0
    end

    difficulty = tonumber(difficulty) or tonumber(AnimePixelLegends.Flags.Diff) or 1

    local success, progress = pcall(Story.Prog, data, difficulty)
    if not success or type(progress) ~= "table" then
        return 1, 1, 0
    end

    local best = 0
    for key, value in pairs(progress) do
        if type(key) == "number" and type(value) == "number" and value > 0 and key > best then
            best = key
        end
    end

    if best <= 0 then
        return 1, 1, 0
    end

    local flatIndex = math.min(best + 1, CHAPTER_COUNT * PER_CHAPTER)
    local chapter = math.floor((flatIndex - 1) / PER_CHAPTER) + 1
    local stage = (flatIndex - 1) % PER_CHAPTER + 1

    return chapter, stage, best
end

function AnimePixelLegends.Roll(count, banner, freeFlag)
    count = tonumber(count) or 1
    if count ~= 10 and count ~= 50 then
        count = 1
    end

    banner = banner or AnimePixelLegends.Flags.Banner or BANNER_IDS[1]

    local remote = getRemote("Roll")
    if not remote then
        return false, "no Roll remote"
    end

    if AnimePixelLegends.SummonBusy then
        return false, "summon already running"
    end

    AnimePixelLegends.SummonBusy = true

    local result
    local success = false

    for attempt = 1, 3 do
        local invoked, output = pcall(function()
            return remote:InvokeServer(count, banner, freeFlag, nil, nil)
        end)

        if not invoked then
            AnimePixelLegends.SummonBusy = false
            return false, "invoke error: " .. tostring(output)
        end

        result = output

        if type(result) == "table" and result.ok then
            success = true
            break
        end

        local message = type(result) == "table"
            and string.lower(tostring(result.msg or ""))
            or ""

        if string.find(message, "too fast", 1, true)
            or string.find(message, "wait", 1, true) then
            task.wait(1 + attempt * 0.8)
        else
            break
        end
    end

    AnimePixelLegends.SummonAt = os.clock()
    AnimePixelLegends.SummonBusy = false

    if success and type(result) == "table" then
        local amount = type(result.results) == "table" and #result.results or count
        notify(string.format("SUMMON x%d %s | %d card(s)", count, banner, amount))
        return true, amount
    end

    local keys = count >= 50 and { "pull50" }
        or (count >= 10 and { "pull10" } or { "pull1" })
    local hits = AnimePixelLegends.ClickKeys(keys)
    local message = type(result) == "table" and tostring(result.msg) or tostring(result)

    notify(string.format(
        "SUMMON FAILED: %s | UI: %s",
        message,
        #hits > 0 and table.concat(hits, ", ") or "none"
    ))

    return false, message
end

function AnimePixelLegends.SummonFree()
    local remote = getRemote("Roll")
    if not remote or AnimePixelLegends.SummonBusy then
        return false
    end

    AnimePixelLegends.SummonBusy = true
    local invoked, result = pcall(function()
        return remote:InvokeServer(1, AnimePixelLegends.Flags.Banner, "free", nil, nil)
    end)
    AnimePixelLegends.SummonAt = os.clock()
    AnimePixelLegends.SummonBusy = false

    local success = invoked and type(result) == "table" and result.ok == true
    local message = type(result) == "table" and result.msg or result
    notify("FREE PULL " .. (success and "OK" or tostring(message)))

    return success
end

local MODE_KEYS = {
    Dungeon = { "dungeonsolo", "dungeon", "solo" },
    Infinite = { "infinite", "endless" },
    Raid = { "raid" },
    Rush = { "bossrush", "rush" },
    Elem = { "elemrush", "elemental" },
    WorldBoss = { "worldboss", "world" },
    Dummy = { "dummy", "dps" },
}

function AnimePixelLegends.RunMode(key)
    local keys = MODE_KEYS[key]
    if not keys then
        return false, "unknown mode"
    end

    local hits = AnimePixelLegends.ClickKeys(keys)
    if #hits > 0 then
        return true, table.concat(hits, ", ")
    end

    return false, "no button found"
end

function AnimePixelLegends.EquipBest()
    fire("TeamSave", "best")
    task.wait(0.2)
    fire("TeamSave", "auto")
    task.wait(0.2)
    fire("TeamSave", "save")
    notify("EQUIP BEST TEAM")
    return true
end

function AnimePixelLegends.UpgradeHeroes()
    local hits = AnimePixelLegends.ClickKeys({ "upgradeall", "maxall", "upgrade", "levelup" })
    notify("UPGRADE " .. (#hits > 0 and table.concat(hits, ", ") or "NO BUTTON FOUND"))
    return #hits > 0
end

local CLAIM_KEYS = {
    all = { "claimall", "collectall", "claim" },
    daily = { "dailyclaim", "claimdaily", "daily", "login" },
    missions = { "missionclaim", "claimmission", "mission" },
    event = { "eventclaim", "claimevent", "event" },
}

function AnimePixelLegends.ClaimKind(kind)
    return AnimePixelLegends.ClickKeys(CLAIM_KEYS[kind] or { kind })
end

function AnimePixelLegends.ClaimAll()
    local total = 0

    for _, kind in ipairs({ "all", "daily", "missions", "event" }) do
        total = total + #AnimePixelLegends.ClaimKind(kind)
    end

    if total > 0 then
        notify("CLAIMED " .. total .. " BUTTON(S)")
    end

    return total
end

AnimePixelLegends.Threads[#AnimePixelLegends.Threads + 1] = task.spawn(function()
    while AnimePixelLegends.Running do
        local flags = AnimePixelLegends.Flags

        if flags.AutoStage then
            local delay = math.max(1, tonumber(flags.StageDelay) or 5)
            AnimePixelLegends.SyncAuto()

            if not AnimePixelLegends.InStage then
                AnimePixelLegends.StartStage(flags.Chapter, flags.Stage, flags.Diff)
            elseif os.clock() - AnimePixelLegends.StartedAt > delay * 4 and flags.AutoRetry then
                AnimePixelLegends.InStage = false
            end

            task.wait(delay)
        else
            task.wait(0.5)
        end
    end
end)

AnimePixelLegends.Threads[#AnimePixelLegends.Threads + 1] = task.spawn(function()
    while AnimePixelLegends.Running do
        if AnimePixelLegends.Flags.AutoMode and AnimePixelLegends.ActiveMode then
            local success, info = AnimePixelLegends.RunMode(AnimePixelLegends.ActiveMode)
            if not success then
                notify("MODE " .. AnimePixelLegends.ActiveMode .. " | " .. tostring(info))
            end

            task.wait(math.max(1, tonumber(AnimePixelLegends.Flags.ModeDelay) or 10))
        else
            task.wait(0.5)
        end
    end
end)

AnimePixelLegends.Threads[#AnimePixelLegends.Threads + 1] = task.spawn(function()
    while AnimePixelLegends.Running do
        if AnimePixelLegends.Flags.AutoSummon and not AnimePixelLegends.SummonBusy then
            local amount = tonumber(AnimePixelLegends.Flags.SummonAmt) or 1
            local delay = math.max(1.5, tonumber(AnimePixelLegends.Flags.SummonDelay) or 3)

            if amount >= 50 then
                delay = math.max(delay, 3)
            end

            if os.clock() - AnimePixelLegends.SummonAt >= delay then
                AnimePixelLegends.Roll(amount, AnimePixelLegends.Flags.Banner)
                task.wait(0.3)
            end
        end

        task.wait(0.25)
    end
end)

AnimePixelLegends.Threads[#AnimePixelLegends.Threads + 1] = task.spawn(function()
    while AnimePixelLegends.Running do
        local flags = AnimePixelLegends.Flags

        if flags.ClaimAll then
            AnimePixelLegends.ClaimAll()
        end
        if flags.ClaimDaily then
            AnimePixelLegends.ClaimKind("daily")
        end
        if flags.ClaimMissions then
            AnimePixelLegends.ClaimKind("missions")
        end
        if flags.ClaimEvent then
            AnimePixelLegends.ClaimKind("event")
        end

        task.wait(30)
    end
end)

AnimePixelLegends.Threads[#AnimePixelLegends.Threads + 1] = task.spawn(function()
    while AnimePixelLegends.Running do
        if AnimePixelLegends.Flags.EquipBest then
            AnimePixelLegends.EquipBest()
        end
        if AnimePixelLegends.Flags.UpgradeHeroes then
            AnimePixelLegends.UpgradeHeroes()
        end

        task.wait(15)
    end
end)

AnimePixelLegends.Conns[#AnimePixelLegends.Conns + 1] = LocalPlayer.Idled:Connect(function()
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
end)

local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))()

Window = Rayfield:CreateWindow({
    name = "AnimePixelLegends",
    subtitle = "Automation",
    sidebarLayout = true,
})

local StoryTab = Window:CreateTab({
    name = "Story",
    icon = "book-open",
})

local GameModesTab = Window:CreateTab({
    name = "Game Modes",
    icon = "gamepad-2",
})

local TeamTab = Window:CreateTab({
    name = "Team",
    icon = "users",
})

local SummoningTab = Window:CreateTab({
    name = "Summoning",
    icon = "sparkles",
})

local RewardsTab = Window:CreateTab({
    name = "Rewards",
    icon = "gift",
})

StoryTab:CreateSection({
    name = "Stage Setup",
})

StoryTab:CreateDropdown({
    name = "Chapter",
    flag = "AnimePixelLegends_Chapter",
    options = CHAPTER_OPTIONS,
    value = CHAPTER_OPTIONS[1],
    callback = function(value)
        if type(value) == "table" then
            value = value[1]
        end
        local selectedChapter = string.match(value or "", "[Cc]hapter%s*(%d+)")
            or string.match(value or "", "^(%d+)")
        AnimePixelLegends.Flags.Chapter = tonumber(selectedChapter) or 1
    end,
})

StoryTab:CreateDropdown({
    name = "Stage",
    flag = "AnimePixelLegends_Stage",
    options = { "1", "2", "3", "4", "5" },
    value = "1",
    callback = function(value)
        if type(value) == "table" then
            value = value[1]
        end
        AnimePixelLegends.Flags.Stage = tonumber(value) or 1
    end,
})

StoryTab:CreateDropdown({
    name = "Difficulty",
    flag = "AnimePixelLegends_Difficulty",
    options = DIFFICULTY_OPTIONS,
    value = DIFFICULTY_OPTIONS[1],
    callback = function(value)
        if type(value) == "table" then
            value = value[1]
        end
        AnimePixelLegends.Flags.Diff = tonumber(string.match(value or "", "#(%d+)")) or 1
    end,
})

StoryTab:CreateSection({
    name = "Story Automation",
})

StoryTab:CreateToggle({
    name = "Auto Waves",
    flag = "AnimePixelLegends_AutoWaves",
    value = false,
    callback = function(value)
        AnimePixelLegends.Flags.AutoWaves = value
        AnimePixelLegends.SyncAuto()
    end,
})

StoryTab:CreateToggle({
    name = "Auto Next Stage",
    flag = "AnimePixelLegends_AutoNext",
    value = false,
    callback = function(value)
        AnimePixelLegends.Flags.AutoNext = value
        AnimePixelLegends.SyncAuto()
    end,
})

StoryTab:CreateToggle({
    name = "Auto Progress All Stages",
    flag = "AnimePixelLegends_AllStages",
    value = false,
    callback = function(value)
        AnimePixelLegends.Flags.AllStages = value
        AnimePixelLegends.SyncAuto()
    end,
})

local autoStageControl
local farmBestControl

autoStageControl = StoryTab:CreateToggle({
    name = "Auto Stage",
    flag = "AnimePixelLegends_AutoStage",
    value = false,
    callback = function(value)
        AnimePixelLegends.Flags.AutoStage = value
        AnimePixelLegends.InStage = false

        if value then
            AnimePixelLegends.SyncAuto()
        else
            AnimePixelLegends.Flags.FarmBest = false
            AnimePixelLegends.Flags.BossFarm = false
            if farmBestControl then
                farmBestControl:Set(false, true)
            end
            AnimePixelLegends.SyncAuto()
        end

        notify("AUTO STAGE " .. (value and "ON" or "OFF"))
    end,
})

farmBestControl = StoryTab:CreateToggle({
    name = "Farm Best Stage",
    flag = "AnimePixelLegends_FarmBest",
    value = false,
    callback = function(value)
        AnimePixelLegends.Flags.FarmBest = value

        if value then
            local chapter, stage, best = AnimePixelLegends.BestStage(AnimePixelLegends.Flags.Diff)
            AnimePixelLegends.Flags.Chapter = chapter
            AnimePixelLegends.Flags.Stage = stage
            AnimePixelLegends.Flags.AutoStage = true
            AnimePixelLegends.InStage = false
            if autoStageControl then
                autoStageControl:Set(true, true)
            end
            AnimePixelLegends.SyncAuto()
            notify(string.format("BEST STAGE %d-%d | CLEARED %d", chapter, stage, best))
            AnimePixelLegends.StartStage(chapter, stage, AnimePixelLegends.Flags.Diff)
        else
            AnimePixelLegends.Flags.AutoStage = false
            AnimePixelLegends.Flags.BossFarm = false
            AnimePixelLegends.InStage = false
            if autoStageControl then
                autoStageControl:Set(false, true)
            end
            AnimePixelLegends.SyncAuto()
        end
    end,
})

StoryTab:CreateSlider({
    name = "Stage Interval",
    flag = "AnimePixelLegends_StageDelay",
    range = { 1, 20 },
    increment = 1,
    value = 5,
    suffix = "s",
    callback = function(value)
        AnimePixelLegends.Flags.StageDelay = value
    end,
})

StoryTab:CreateToggle({
    name = "Retry Failed Stage",
    flag = "AnimePixelLegends_AutoRetry",
    value = true,
    callback = function(value)
        AnimePixelLegends.Flags.AutoRetry = value
    end,
})

StoryTab:CreateSection({
    name = "Manual Stage Actions",
})

StoryTab:CreateButton({
    name = "Start Selected Stage",
    callback = function()
        AnimePixelLegends.InStage = false
        AnimePixelLegends.StartStage(AnimePixelLegends.Flags.Chapter, AnimePixelLegends.Flags.Stage, AnimePixelLegends.Flags.Diff)
    end,
})

StoryTab:CreateButton({
    name = "Leave Current Stage",
    callback = function()
        AnimePixelLegends.LeaveStage()
    end,
})

StoryTab:CreateButton({
    name = "Find Best Stage",
    callback = function()
        local chapter, stage, best = AnimePixelLegends.BestStage(AnimePixelLegends.Flags.Diff)
        notify(string.format("BEST STAGE %d-%d | CLEARED %d", chapter, stage, best))
    end,
})

StoryTab:CreateButton({
    name = "Farm Chapter Boss",
    callback = function()
        AnimePixelLegends.Flags.Stage = 5
        AnimePixelLegends.Flags.AutoStage = true
        AnimePixelLegends.Flags.BossFarm = true
        AnimePixelLegends.Flags.FarmBest = false
        AnimePixelLegends.InStage = false
        if autoStageControl then
            autoStageControl:Set(true, true)
        end
        if farmBestControl then
            farmBestControl:Set(false, true)
        end
        AnimePixelLegends.SyncAuto()
        AnimePixelLegends.StartStage(AnimePixelLegends.Flags.Chapter, 5, AnimePixelLegends.Flags.Diff)
    end,
})

GameModesTab:CreateSection({
    name = "Available Game Modes",
})

local modeControls = {}

local function setMode(key, enabled)
    if enabled then
        for otherKey, control in pairs(modeControls) do
            if otherKey ~= key then
                control:Set(false, true)
            end
        end

        AnimePixelLegends.ActiveMode = key
        AnimePixelLegends.Flags.AutoMode = true
    else
        if AnimePixelLegends.ActiveMode == key then
            AnimePixelLegends.ActiveMode = nil
        end

        if not AnimePixelLegends.ActiveMode then
            AnimePixelLegends.Flags.AutoMode = false
        end
    end
end

local modeOptions = {
    { name = "Auto Dungeon Solo", key = "Dungeon" },
    { name = "Auto Infinite", key = "Infinite" },
    { name = "Auto Raids", key = "Raid" },
    { name = "Auto Boss Rush", key = "Rush" },
    { name = "Auto Elemental Rush", key = "Elem" },
    { name = "Auto World Boss", key = "WorldBoss" },
    { name = "Auto DPS Dummy", key = "Dummy" },
}

for _, option in ipairs(modeOptions) do
    modeControls[option.key] = GameModesTab:CreateToggle({
        name = option.name,
        flag = "AnimePixelLegends_Mode_" .. option.key,
        value = false,
        callback = function(value)
            setMode(option.key, value)
        end,
    })
end

GameModesTab:CreateSection({
    name = "Mode Settings",
})

GameModesTab:CreateSlider({
    name = "Mode Interval",
    flag = "AnimePixelLegends_ModeDelay",
    range = { 1, 30 },
    increment = 1,
    value = 10,
    suffix = "s",
    callback = function(value)
        AnimePixelLegends.Flags.ModeDelay = value
    end,
})

TeamTab:CreateSection({
    name = "Team Automation",
})

TeamTab:CreateToggle({
    name = "Auto Equip Best Team",
    flag = "AnimePixelLegends_EquipBest",
    value = false,
    callback = function(value)
        AnimePixelLegends.Flags.EquipBest = value
    end,
})

TeamTab:CreateToggle({
    name = "Auto Upgrade Heroes",
    flag = "AnimePixelLegends_UpgradeHeroes",
    value = false,
    callback = function(value)
        AnimePixelLegends.Flags.UpgradeHeroes = value
    end,
})

TeamTab:CreateSection({
    name = "Manual Team Actions",
})

TeamTab:CreateButton({
    name = "Equip Best Team",
    callback = function()
        AnimePixelLegends.EquipBest()
    end,
})

TeamTab:CreateButton({
    name = "Upgrade Heroes",
    callback = function()
        AnimePixelLegends.UpgradeHeroes()
    end,
})

SummoningTab:CreateSection({
    name = "Summon Settings",
})

SummoningTab:CreateDropdown({
    name = "Summon Count",
    flag = "AnimePixelLegends_SummonAmount",
    options = { "1", "10", "50" },
    value = "1",
    callback = function(value)
        if type(value) == "table" then
            value = value[1]
        end
        AnimePixelLegends.Flags.SummonAmt = tonumber(value) or 1
    end,
})

SummoningTab:CreateDropdown({
    name = "Summon Banner",
    flag = "AnimePixelLegends_Banner",
    options = BANNER_OPTIONS,
    value = BANNER_OPTIONS[1],
    callback = function(value)
        if type(value) == "table" then
            value = value[1]
        end

        for _, id in ipairs(BANNER_IDS) do
            local idText = tostring(id)
            if value == idText or string.find(string.lower(value or ""), "(" .. string.lower(idText) .. ")", 1, true) then
                AnimePixelLegends.Flags.Banner = id
                return
            end
        end

        AnimePixelLegends.Flags.Banner = BANNER_IDS[1]
    end,
})

SummoningTab:CreateSlider({
    name = "Summon Interval",
    flag = "AnimePixelLegends_SummonDelay",
    range = { 2, 20 },
    increment = 1,
    value = 3,
    suffix = "s",
    callback = function(value)
        AnimePixelLegends.Flags.SummonDelay = value
    end,
})

SummoningTab:CreateToggle({
    name = "Auto Summon",
    flag = "AnimePixelLegends_AutoSummon",
    value = false,
    callback = function(value)
        AnimePixelLegends.Flags.AutoSummon = value
        notify("AUTO SUMMON " .. (value and "ON" or "OFF"))
    end,
})

SummoningTab:CreateSection({
    name = "Manual Summons",
})

SummoningTab:CreateButton({
    name = "Summon 1x",
    callback = function()
        AnimePixelLegends.Roll(1, AnimePixelLegends.Flags.Banner)
    end,
})

SummoningTab:CreateButton({
    name = "Summon 10x",
    callback = function()
        AnimePixelLegends.Roll(10, AnimePixelLegends.Flags.Banner)
    end,
})

SummoningTab:CreateButton({
    name = "Summon 50x",
    callback = function()
        AnimePixelLegends.Roll(50, AnimePixelLegends.Flags.Banner)
    end,
})

SummoningTab:CreateButton({
    name = "Free Summon",
    callback = function()
        AnimePixelLegends.SummonFree()
    end,
})

RewardsTab:CreateSection({
    name = "Automatic Collection",
})

RewardsTab:CreateToggle({
    name = "Auto Claim All",
    flag = "AnimePixelLegends_ClaimAll",
    value = false,
    callback = function(value)
        AnimePixelLegends.Flags.ClaimAll = value
    end,
})

RewardsTab:CreateToggle({
    name = "Auto Claim Daily",
    flag = "AnimePixelLegends_ClaimDaily",
    value = false,
    callback = function(value)
        AnimePixelLegends.Flags.ClaimDaily = value
    end,
})

RewardsTab:CreateToggle({
    name = "Auto Claim Missions",
    flag = "AnimePixelLegends_ClaimMissions",
    value = false,
    callback = function(value)
        AnimePixelLegends.Flags.ClaimMissions = value
    end,
})

RewardsTab:CreateToggle({
    name = "Auto Claim Event",
    flag = "AnimePixelLegends_ClaimEvent",
    value = false,
    callback = function(value)
        AnimePixelLegends.Flags.ClaimEvent = value
    end,
})

RewardsTab:CreateSection({
    name = "Manual Collection",
})

local claimOptions = {
    { name = "Claim All", key = "all" },
    { name = "Claim Daily", key = "daily" },
    { name = "Claim Missions", key = "missions" },
    { name = "Claim Event", key = "event" },
}

for _, option in ipairs(claimOptions) do
    RewardsTab:CreateButton({
        name = option.name,
        callback = function()
            local hits = AnimePixelLegends.ClaimKind(option.key)
            notify(string.format(
                "CLAIM %s | %s",
                string.upper(option.key),
                #hits > 0 and table.concat(hits, ", ") or "NO BUTTON FOUND"
            ))
        end,
    })
end

function AnimePixelLegends.Stop()
    if not AnimePixelLegends.Running then
        return
    end

    AnimePixelLegends.Running = false
    fire("Setting", "storyAuto", false)

    for _, connection in ipairs(AnimePixelLegends.Conns) do
        pcall(function()
            connection:Disconnect()
        end)
    end

    for _, thread in ipairs(AnimePixelLegends.Threads) do
        pcall(function()
            task.cancel(thread)
        end)
    end

    if Window and not Window.unloaded then
        pcall(function()
            Window:Unload()
        end)
    end

    if getgenv().AnimePixelLegends == AnimePixelLegends then
        getgenv().AnimePixelLegends = nil
    end
end

notify("AnimePixelLegends ready")
