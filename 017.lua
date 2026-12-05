local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local SoundService = game:GetService("SoundService")
local Stats = game:GetService("Stats")
local VirtualUser = game:GetService("VirtualUser")
local MarketplaceService = game:GetService("MarketplaceService")

local Player = Players.LocalPlayer
local GUI_NAME = "VeloxHubCommands"
local VERSION = "v0.5"
local WIDTH, HEIGHT = 760, 470

local Env = (getgenv and getgenv()) or _G
if type(Env.VeloxHubCommandsUnload) == "function" then
    pcall(Env.VeloxHubCommandsUnload)
end
Env.VeloxHubCommandsUnload = nil

pcall(function()
    local targets = {CoreGui, Player:FindFirstChildOfClass("PlayerGui")}
    if gethui then table.insert(targets, gethui()) end
    for _, parent in ipairs(targets) do
        local old = parent and parent:FindFirstChild(GUI_NAME)
        if old then old:Destroy() end
    end
end)

local Owners = {["99intheforest40"] = true}
local function isOwner(name)
    return Owners[tostring(name):lower()] == true
end

local SAVE_FILE = "VeloxHubCommands_Settings.json"
local Settings = {BgImage = "", Glass = 0.25, Dim = 0.6, Tone = 1, UIScale = 1, Key = "RightShift", KeepFocus = false, Notify = true, Timestamps = false, Shortcuts = {}, Favorites = {}, CustomAliases = {}}
pcall(function()
    if isfile and isfile(SAVE_FILE) then
        for key, value in pairs(HttpService:JSONDecode(readfile(SAVE_FILE))) do
            if Settings[key] ~= nil and type(value) == type(Settings[key]) then
                Settings[key] = value
            end
        end
    end
end)

do
    local function stringMap(map)
        local clean = {}
        if type(map) == "table" then
            for key, value in pairs(map) do
                if type(key) == "string" and type(value) == "string" then clean[key] = value end
            end
        end
        return clean
    end
    Settings.Shortcuts = stringMap(Settings.Shortcuts)
    Settings.CustomAliases = stringMap(Settings.CustomAliases)
    local favorites = {}
    for _, name in ipairs(Settings.Favorites) do
        if type(name) == "string" then table.insert(favorites, name) end
    end
    Settings.Favorites = favorites
end

local saveQueued = false
local function queueSave()
    if saveQueued then return end
    saveQueued = true
    task.delay(0.6, function()
        saveQueued = false
        pcall(function()
            if writefile then writefile(SAVE_FILE, HttpService:JSONEncode(Settings)) end
        end)
    end)
end

local function gray(v)
    return Color3.fromRGB(v, v, v)
end

local Tones = {{"Snow", 245}, {"Silver", 190}, {"Steel", 140}, {"Ash", 100}}
local T = {
    Bg = gray(8), Panel = gray(13), Raised = gray(20), Hover = gray(31),
    Line = gray(40), LineStrong = gray(72),
    Text = gray(238), Sub = gray(138), Faint = gray(84), Black = gray(0),
    Accent = gray(245), OnAccent = gray(10),
}

local function make(class, props, children)
    local inst = Instance.new(class)
    local parent
    for key, value in pairs(props or {}) do
        if key == "Parent" then parent = value else inst[key] = value end
    end
    for _, child in ipairs(children or {}) do child.Parent = inst end
    inst.Parent = parent
    return inst
end

local function corner(radius)
    return make("UICorner", {CornerRadius = UDim.new(0, radius or 4)})
end

local function stroke(color, thickness, transparency)
    return make("UIStroke", {
        Color = color or T.Line, Thickness = thickness or 1, Transparency = transparency or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    })
end

local function esc(s)
    return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function colored(str, color)
    return string.format('<font color="#%s">%s</font>', color:ToHex(), str)
end

local function tween(obj, time, props, style, direction)
    local tw = TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end

local function text(parent, str, position, size, textSize, color, font, extra)
    local label = make("TextLabel", {
        Position = position, Size = size, BackgroundTransparency = 1, Text = str, TextSize = textSize or 12,
        TextColor3 = color or T.Text, Font = font or Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left,
        Parent = parent,
    })
    if extra then
        for key, value in pairs(extra) do label[key] = value end
    end
    return label
end

local Conns, Cleanups = {}, {}
local function bind(signal, fn)
    local connection = signal:Connect(fn)
    table.insert(Conns, connection)
    return connection
end
local function onCleanup(fn)
    table.insert(Cleanups, fn)
end

local GlassList = {}
local function glass(inst, offset)
    offset = offset or 0
    table.insert(GlassList, {inst, offset})
    inst.BackgroundTransparency = math.clamp(Settings.Glass + offset, 0, 1)
    return inst
end
local function applyGlass()
    for _, entry in ipairs(GlassList) do
        if entry[1].Parent then
            entry[1].BackgroundTransparency = math.clamp(Settings.Glass + entry[2], 0, 1)
        end
    end
end

local AccentFns = {}
local function onAccent(fn)
    fn()
    table.insert(AccentFns, fn)
end
local function applyTone(index)
    local tone = Tones[index] or Tones[1]
    T.Accent = gray(tone[2])
    T.OnAccent = tone[2] > 120 and gray(10) or gray(245)
    for _, fn in ipairs(AccentFns) do pcall(fn) end
end
applyTone(Settings.Tone)

local function hoverable(btn, base, hover)
    local function value(v)
        if typeof(v) == "function" then return v() end
        return v
    end
    btn.MouseEnter:Connect(function() tween(btn, 0.12, {BackgroundColor3 = value(hover)}) end)
    btn.MouseLeave:Connect(function() tween(btn, 0.12, {BackgroundColor3 = value(base)}) end)
end

local Commands, Aliases, Categories = {}, {}, {}
local CurrentCategory = "General"
local setBackground, playWelcome, execute, selectTab, Unload
local log, info, success, fail, muted
local Active, SettingSync = {}, {}
local HintLabel, ResultListener, toast
local Output, Input
local ToggleKey = Enum.KeyCode.RightShift
local ListeningForKey = false
local Shown, Minimized = false, false
local TOP_H = 46

pcall(function()
    ToggleKey = Enum.KeyCode[Settings.Key] or Enum.KeyCode.RightShift
end)


local Hub = {
    Errors = {}, Recent = {}, Jobs = {}, JobSeq = 0, Listeners = {}, Second = {}, Pending = nil,
    Fps = 0, Ping = "--", StartedAt = os.time(), Scan = {}, PageShow = {},
}
local Features = {List = {}, Order = {}}

do
    local dirtyTopics, flushQueued = {}, false

    function Hub.on(topic, fn)
        Hub.Listeners[topic] = Hub.Listeners[topic] or {}
        table.insert(Hub.Listeners[topic], fn)
    end

    function Hub.changed(topic)
        dirtyTopics[topic] = true
        if flushQueued then return end
        flushQueued = true
        task.defer(function()
            flushQueued = false
            local topics = dirtyTopics
            dirtyTopics = {}
            for name in pairs(topics) do
                for _, fn in ipairs(Hub.Listeners[name] or {}) do pcall(fn) end
            end
        end)
    end
end

function Hub.stamp(t)
    return os.date("%H:%M:%S", t or os.time())
end

function Hub.classify(message)
    local m = tostring(message):lower()
    if m:find("^usage") or m:find("must be between") or m:find("not a number") or m:find("unclosed") or m:find("too long")
        or m:find("already") or m:find("invalid") or m:find("expected") then
        return "argument"
    end
    if m:find("not found") or m:find("missing") or m:find("no other") or m:find("no spawn") or m:find("nobody")
        or m:find("no earlier") or m:find("no small") or m:find("not on") then
        return "missing"
    end
    if m:find("does not support") or m:find("lacks") or m:find("could not fetch") or m:find("unavailable") or m:find("not available") then
        return "unavailable"
    end
    return "execution"
end

function Hub.log(kind, source, message, trace)
    local last = Hub.Errors[#Hub.Errors]
    local now = os.clock()
    if last and last.source == source and last.message == tostring(message) and now - last.at < 3 then
        last.count += 1
        last.at = now
        Hub.changed("errors")
        return false
    end
    table.insert(Hub.Errors, {
        kind = kind, source = source or "hub", message = tostring(message), trace = trace, time = os.time(), at = now,
        count = 1, class = Hub.classify(message),
    })
    if #Hub.Errors > 60 then table.remove(Hub.Errors, 1) end
    Hub.changed("errors")
    return true
end

function Hub.warn(source, message)
    return Hub.log("warning", source, message)
end

function Hub.record(line, ok)
    local last = Hub.Recent[#Hub.Recent]
    local now = os.time()
    if last and last.line == line and now - last.time <= 2 then
        last.time, last.ok, last.count = now, ok, (last.count or 1) + 1
    else
        table.insert(Hub.Recent, {line = line, time = now, ok = ok, count = 1})
        if #Hub.Recent > 50 then table.remove(Hub.Recent, 1) end
    end
    Hub.changed("recent")
end

function Hub.beginJob(name, onCancel)
    Hub.JobSeq += 1
    local job = {id = Hub.JobSeq, name = name, status = "running", cancelled = false, onCancel = onCancel, started = os.clock()}
    table.insert(Hub.Jobs, job)
    Hub.changed("jobs")
    return job
end

function Hub.endJob(job, status)
    if job.finished then return end
    job.finished = true
    job.status = status or (job.cancelled and "cancelled" or "done")
    job.ended = os.clock()
    Hub.changed("jobs")
    task.delay(12, function()
        local index = table.find(Hub.Jobs, job)
        if index then
            table.remove(Hub.Jobs, index)
            Hub.changed("jobs")
        end
    end)
end

function Hub.cancelJob(job)
    if job.finished then return false end
    job.cancelled = true
    if job.onCancel then
        local ok, err = pcall(job.onCancel)
        if not ok then Hub.warn(job.name, "cleanup after cancel failed: " .. tostring(err)) end
    end
    Hub.endJob(job, "cancelled")
    return true
end

function Hub.runningJobs()
    local list = {}
    for _, job in ipairs(Hub.Jobs) do
        if not job.finished then table.insert(list, job) end
    end
    return list
end

function Hub.cancelAllJobs()
    local count = 0
    for _, job in ipairs(Hub.runningJobs()) do
        if Hub.cancelJob(job) then count += 1 end
    end
    return count
end

function Hub.scan(className, job)
    local entry = Hub.Scan[className]
    if entry and os.clock() - entry.at < 8 then
        local alive = {}
        for _, inst in ipairs(entry.list) do
            if inst.Parent then table.insert(alive, inst) end
        end
        entry.list = alive
        return alive
    end
    local list, visited = {}, 0
    for _, inst in ipairs(workspace:GetDescendants()) do
        if inst:IsA(className) then table.insert(list, inst) end
        visited += 1
        if visited % 3000 == 0 then
            task.wait()
            if job and job.cancelled then return list end
        end
    end
    Hub.Scan[className] = {at = os.clock(), list = list}
    return list
end

function Hub.scanStats()
    local classes, total = 0, 0
    for _, entry in pairs(Hub.Scan) do
        classes += 1
        total += #entry.list
    end
    return classes, total
end

function Hub.clearScan()
    Hub.Scan = {}
end

do
    local PropLayers = setmetatable({}, {__mode = "k"})

    local function sameValue(a, b)
        if type(a) == "number" and type(b) == "number" then
            return math.abs(a - b) <= 1e-3 * math.max(1, math.abs(a))
        end
        return a == b
    end

    local function releaseProp(rec, obj, prop)
        local props = PropLayers[obj]
        local entry = props and props[prop]
        if not entry then return end
        local index
        for i, layer in ipairs(entry.layers) do
            if layer.rec == rec then
                index = i
                break
            end
        end
        if not index then return end
        local wasTop = index == #entry.layers
        table.remove(entry.layers, index)
        local top = entry.layers[#entry.layers]
        if top then
            if wasTop then
                pcall(function() obj[prop] = top.value end)
                entry.applied = top.value
            end
            return
        end
        local ok, current = pcall(function() return obj[prop] end)
        if ok and sameValue(current, entry.applied) then
            pcall(function() obj[prop] = entry.original end)
        end
        props[prop] = nil
        if next(props) == nil then PropLayers[obj] = nil end
    end

    function Features.setProp(rec, obj, prop, value)
        local okRead, current = pcall(function() return obj[prop] end)
        if not okRead then return false end
        local props = PropLayers[obj]
        if not props then
            props = {}
            PropLayers[obj] = props
        end
        local entry = props[prop]
        if not entry then
            entry = {original = current, layers = {}}
            props[prop] = entry
        end
        local layer
        for _, existing in ipairs(entry.layers) do
            if existing.rec == rec then
                layer = existing
                break
            end
        end
        if layer then
            layer.value = value
        else
            table.insert(entry.layers, {rec = rec, value = value})
            table.insert(rec.props, {obj, prop})
        end
        entry.applied = value
        return (pcall(function() obj[prop] = value end))
    end

    function Features.unsetProp(rec, obj, prop)
        releaseProp(rec, obj, prop)
        for i = #rec.props, 1, -1 do
            if rec.props[i][1] == obj and rec.props[i][2] == prop then table.remove(rec.props, i) end
        end
    end

    function Features.restoreProps(rec)
        for i = #rec.props, 1, -1 do
            releaseProp(rec, rec.props[i][1], rec.props[i][2])
        end
        rec.props = {}
    end
end

function Features.handle(rec)
    local h = {}

    function h.connect(signal, fn)
        local connection = signal:Connect(fn)
        table.insert(rec.conns, connection)
        return connection
    end

    function h.instance(inst)
        table.insert(rec.instances, inst)
        return inst
    end

    function h.cleanup(fn)
        table.insert(rec.cleanups, fn)
    end

    function h.alive()
        return rec.active
    end

    function h.set(obj, prop, value)
        return Features.setProp(rec, obj, prop, value)
    end

    function h.unset(obj, prop)
        Features.unsetProp(rec, obj, prop)
    end

    function h.render(fn) return h.connect(RunService.RenderStepped, fn) end
    function h.stepped(fn) return h.connect(RunService.Stepped, fn) end
    function h.heartbeat(fn) return h.connect(RunService.Heartbeat, fn) end

    function h.loop(interval, step)
        local token = {on = true, errors = 0}
        table.insert(rec.tasks, token)
        task.spawn(function()
            while token.on do
                local dt
                if interval then dt = task.wait(interval) else dt = RunService.Heartbeat:Wait() end
                if not token.on then return end
                local ok, err = pcall(step, dt)
                if ok then
                    token.errors = 0
                else
                    token.errors += 1
                    if token.errors == 1 then Hub.warn(rec.key, "loop error: " .. tostring(err)) end
                    if token.errors >= 25 then
                        Hub.warn(rec.key, "stopped after repeated errors")
                        task.defer(Features.deactivate, rec.key)
                        return
                    end
                end
            end
        end)
        return token
    end

    function h.every(fn)
        local entry = {fn = fn}
        table.insert(Hub.Second, entry)
        h.cleanup(function()
            local index = table.find(Hub.Second, entry)
            if index then table.remove(Hub.Second, index) end
        end)
    end

    function h.character(fn)
        local function run(char)
            task.spawn(function()
                local root = char:WaitForChild("HumanoidRootPart", 5)
                if root and rec.active and char.Parent then
                    local ok, err = pcall(fn, char)
                    if not ok then Hub.warn(rec.key, "respawn handler: " .. tostring(err)) end
                end
            end)
        end
        if Player.Character then
            local ok, err = pcall(fn, Player.Character)
            if not ok then Hub.warn(rec.key, tostring(err)) end
        end
        h.connect(Player.CharacterAdded, run)
    end

    return h
end

function Features.rec(key, label)
    local rec = Features.List[key]
    if not rec then
        rec = {key = key, label = label or key, active = false, conns = {}, tasks = {}, instances = {}, cleanups = {}, props = {}, since = 0}
        rec.h = Features.handle(rec)
        Features.List[key] = rec
        table.insert(Features.Order, key)
    elseif label then
        rec.label = label
    end
    return rec
end

function Features.isActive(key)
    local rec = Features.List[key]
    return rec ~= nil and rec.active
end

function Features.deactivate(key)
    local rec = Features.List[key]
    if not rec or not rec.active then return false end
    rec.active = false
    Active[key] = nil
    for i = #rec.cleanups, 1, -1 do
        local ok, err = pcall(rec.cleanups[i])
        if not ok then Hub.warn(key, "cleanup failed: " .. tostring(err)) end
    end
    rec.cleanups = {}
    for _, token in ipairs(rec.tasks) do token.on = false end
    rec.tasks = {}
    for _, connection in ipairs(rec.conns) do pcall(function() connection:Disconnect() end) end
    rec.conns = {}
    for _, inst in ipairs(rec.instances) do pcall(function() inst:Destroy() end) end
    rec.instances = {}
    Features.restoreProps(rec)
    Hub.changed("features")
    return true
end

function Features.activate(key, label, setup)
    local rec = Features.rec(key, label)
    if rec.active then Features.deactivate(key) end
    rec.active = true
    rec.since = os.clock()
    Active[key] = true
    local ok, result, reason = pcall(setup, rec.h)
    if not ok then
        Features.deactivate(key)
        Hub.log("error", key, "could not start: " .. tostring(result))
        error(result, 0)
    end
    if result == false then
        Features.deactivate(key)
        return false, reason
    end
    Hub.changed("features")
    return true
end

function Features.stopAll()
    local stopped = 0
    for _, key in ipairs(Features.Order) do
        if Features.deactivate(key) then stopped += 1 end
    end
    return stopped
end

function Features.activeList()
    local list = {}
    for _, key in ipairs(Features.Order) do
        local rec = Features.List[key]
        if rec.active then table.insert(list, rec) end
    end
    return list
end

function Features.counts()
    local counts = {features = 0, conns = 0, tasks = 0, instances = 0, props = 0}
    for _, rec in ipairs(Features.activeList()) do
        counts.features += 1
        counts.conns += #rec.conns
        counts.tasks += #rec.tasks
        counts.instances += #rec.instances
        counts.props += #rec.props
    end
    return counts
end

do
    local frames, last = 0, os.clock()
    bind(RunService.RenderStepped, function()
        frames += 1
        local now = os.clock()
        if now - last < 1 then return end
        Hub.Fps = frames / (now - last)
        frames, last = 0, now
        local ok, ping = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
        Hub.Ping = ok and string.format("%.0f ms", ping) or "--"
        for _, entry in ipairs(Hub.Second) do
            local okEntry, err = pcall(entry.fn, Hub)
            if not okEntry then Hub.warn("tick", tostring(err)) end
        end
        Hub.changed("second")
    end)
end

local function startLoop(name, interval, step)
    Features.activate(name, name, function(h) h.loop(interval, step) end)
end

local function stopLoop(name)
    return Features.deactivate(name)
end

local function applySetting(key, label, obj, prop, value, extra)
    return Features.activate(key, label, function(h)
        h.set(obj, prop, value)
        if extra then extra(h) end
        if Player.Character and typeof(obj) == "Instance" and obj:IsDescendantOf(Player.Character) then
            h.connect(Player.CharacterRemoving, function() Features.deactivate(key) end)
        end
    end)
end

Hub.Confirm = {
    delete = "Remove every object with that name from the map (only for you). This cannot be undone.",
    deleteclass = "Remove every object of that type from the map (only for you). This cannot be undone.",
    deletetools = "Delete all the tools in your backpack. This cannot be undone.",
    droptools = "Drop every tool from your backpack into the world.",
    clearwaypoints = "Delete all of your saved waypoints. This cannot be undone.",
    reset = "Reset your character. You will respawn.",
    rejoin = "Leave this server and rejoin it.",
    rejoinhere = "Leave this server and rejoin it, then return to this spot.",
    serverhop = "Leave this server and join a different one.",
    smallserver = "Leave this server and join a smaller one.",
    joinserver = "Leave this server and join the one you entered.",
    resetsettings = "Put every Velox Hub setting back to its default value.",
    importsettings = "Replace your current settings with the imported ones.",
}

Hub.Executor = "Unknown"
pcall(function()
    if identifyexecutor then Hub.Executor = tostring((identifyexecutor())) end
end)

function Hub.issueCount(window)
    local count, now = 0, os.time()
    for _, entry in ipairs(Hub.Errors) do
        if now - entry.time <= window then count += 1 end
    end
    return count
end

local Profiles = {}

function Hub.isFavorite(name)
    return table.find(Settings.Favorites, name) ~= nil
end

function Hub.setFavorite(name, on)
    local index = table.find(Settings.Favorites, name)
    if on and not index then
        table.insert(Settings.Favorites, name)
    elseif not on and index then
        table.remove(Settings.Favorites, index)
    else
        return false
    end
    queueSave()
    Hub.changed("favorites")
    return true
end

function Hub.buildIndex()
    local list, byName = {}, {}
    for name, cmd in pairs(Commands) do
        local entry = {
            cmd = cmd, name = name, aliasList = {}, usageText = cmd.usage:lower(), descText = cmd.desc:lower(), catText = cmd.cat:lower(),
        }
        byName[name] = entry
        table.insert(list, entry)
    end
    for alias, target in pairs(Aliases) do
        local entry = byName[target]
        if entry then table.insert(entry.aliasList, alias:lower()) end
    end
    for _, entry in ipairs(list) do entry.aliasText = table.concat(entry.aliasList, " ") end
    for name, line in pairs(Settings.Shortcuts) do
        table.insert(list, {
            cmd = {name = name, usage = name, desc = "Your shortcut: " .. line, cat = "Shortcuts", aliases = {}, required = 0, shortcut = true},
            name = name, aliasList = {}, aliasText = "", usageText = name, descText = line:lower(), catText = "shortcuts",
        })
    end
    Hub.Index = list
end

function Hub.invalidateIndex()
    Hub.Index = nil
end

function Hub.search(query, limit)
    if not Hub.Index then Hub.buildIndex() end
    query = query:lower():gsub("^%s+", ""):gsub("%s+$", "")
    local scored = {}
    local words = {}
    for word in query:gmatch("%S+") do table.insert(words, word) end
    for _, entry in ipairs(Hub.Index) do
        local score = 0
        if query == "" then
            score = 1
        elseif entry.name == query then
            score = 100
        elseif entry.name:sub(1, #query) == query then
            score = 90 - #entry.name * 0.1
        else
            for _, alias in ipairs(entry.aliasList) do
                if alias == query then score = math.max(score, 85)
                elseif alias:sub(1, #query) == query then score = math.max(score, 80) end
            end
            if score == 0 then
                if entry.name:find(query, 1, true) then score = 70
                elseif entry.aliasText:find(query, 1, true) then score = 60
                elseif entry.catText:find(query, 1, true) then score = 40
                elseif entry.descText:find(query, 1, true) or entry.usageText:find(query, 1, true) then score = 30
                elseif #words > 1 then
                    local haystack = entry.name .. " " .. entry.aliasText .. " " .. entry.catText .. " " .. entry.descText
                    local all = true
                    for _, word in ipairs(words) do
                        if not haystack:find(word, 1, true) then
                            all = false
                            break
                        end
                    end
                    if all then score = 20 end
                end
            end
        end
        if score > 0 then table.insert(scored, {entry = entry, score = score}) end
    end
    table.sort(scored, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.entry.name < b.entry.name
    end)
    local result = {}
    for i = 1, math.min(limit or 30, #scored) do result[i] = scored[i].entry end
    return result
end

local function syncSetting(key)
    local fn = SettingSync[key]
    if fn then fn() end
end

local CATEGORY_ORDER = {
    "Basics", "Movement", "Character", "Teleport", "Camera & Screen", "World", "ESP & Highlights", "Tools & Interaction",
    "Players", "Server & Safety", "Performance & Info", "Utilities", "System", "Command Management", "Configuration", "Panel Settings",
}
for _, name in ipairs(CATEGORY_ORDER) do table.insert(Categories, name) end

local function category(name)
    CurrentCategory = name
    if not table.find(Categories, name) then table.insert(Categories, name) end
end

local function addCmd(name, usage, desc, fn, aliases)
    aliases = aliases or {}
    local required = 0
    for _ in usage:gmatch("<[^>]+>") do required += 1 end
    Commands[name] = {name = name, usage = usage, desc = desc, fn = fn, cat = CurrentCategory, aliases = aliases, required = required}
    for _, alias in ipairs(aliases) do Aliases[alias] = name end
end

local LIMITS = {
    flyspeed = {1, 1000}, speed = {0, 1000}, jump = {0, 1000}, lockspeed = {0, 1000}, lockjump = {0, 1000},
    hipheight = {0, 100}, scale = {0.1, 10}, fov = {1, 120}, zoom = {0.5, 10000}, gravity = {0, 5000}, time = {0, 24},
    brightness = {0, 10}, ambient = {0, 255}, exposure = {-5, 5}, quality = {1, 21}, volume = {0, 10}, fpscap = {5, 1000},
    transparency = {0, 0.9}, panelsize = {0.7, 1.3}, up = {-5000, 5000}, down = {-5000, 5000}, forward = {-5000, 5000},
}

local function numeric(name, usage, desc, apply, aliases)
    addCmd(name, usage, desc, function(args)
        local n = tonumber(args[1])
        if not n or n ~= n or n == math.huge or n == -math.huge then
            if args[1] then return fail("'" .. args[1] .. "' is not a number. Usage: " .. usage) end
            return fail("Usage: " .. usage)
        end
        local limits = LIMITS[name]
        if limits and (n < limits[1] or n > limits[2]) then
            return fail(string.format("%s must be between %s and %s", name, limits[1], limits[2]))
        end
        apply(n)
    end, aliases)
end

local function listByCategory()
    local groups = {}
    for _, cat in ipairs(Categories) do
        local names = {}
        for name, cmd in pairs(Commands) do
            if cmd.cat == cat then table.insert(names, name) end
        end
        table.sort(names)
        if #names > 0 then table.insert(groups, {cat = cat, names = names}) end
    end
    return groups
end

local Gui = make("ScreenGui", {
    Name = GUI_NAME, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    IgnoreGuiInset = true, DisplayOrder = 999,
})
local parented = pcall(function() Gui.Parent = (gethui and gethui()) or CoreGui end)
if not parented or not Gui.Parent then
    Gui.Parent = Player:WaitForChild("PlayerGui")
end

local function calcScale()
    local cam = workspace.CurrentCamera
    local viewport = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local fit = math.min(viewport.X / (WIDTH + 30), viewport.Y / (HEIGHT + 30))
    return math.min(math.clamp(fit, 0.4, 1) * Settings.UIScale, math.max(fit, 0.4))
end

local Main = make("Frame", {
    Name = "Main", Size = UDim2.fromOffset(WIDTH, HEIGHT), Position = UDim2.fromScale(0.5, 0.5),
    AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = T.Bg, BorderSizePixel = 0, Visible = false, ClipsDescendants = true, Parent = Gui,
}, {corner(8), stroke(T.LineStrong, 1)})
glass(Main, 0)
local Scale = make("UIScale", {Scale = 0, Parent = Main})

local BgImage = make("ImageLabel", {
    Name = "Background", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop,
    ImageTransparency = 1, Visible = false, ZIndex = 0, Parent = Main,
}, {corner(8)})
local Shade = make("Frame", {
    Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.Black, BackgroundTransparency = 1 - Settings.Dim,
    BorderSizePixel = 0, Visible = false, ZIndex = 0, Parent = Main,
}, {corner(8)})

local function refreshScale()
    if Shown then tween(Scale, 0.15, {Scale = calcScale()}) end
end

local ToastHolder = make("Frame", {
    Name = "Toasts", Size = UDim2.fromOffset(290, 240), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16),
    BackgroundTransparency = 1, Parent = Gui,
}, {make("UIListLayout", {
    SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Bottom,
    HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 6),
})})
local toastOrder, toastList = 0, {}

toast = function(kind, message)
    if not Settings.Notify then return end
    if Main.Visible and not Minimized then return end
    toastOrder += 1
    local holder = make("Frame", {Size = UDim2.fromOffset(280, 52), BackgroundTransparency = 1, LayoutOrder = toastOrder, Parent = ToastHolder})
    local card = make("CanvasGroup", {
        Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(30, 0), BackgroundColor3 = T.Panel, BorderSizePixel = 0,
        GroupTransparency = 1, Parent = holder,
    }, {corner(4), stroke(T.LineStrong, 1)})
    local glyph, badgeColor, glyphColor, title
    if kind == "ok" then
        glyph, badgeColor, glyphColor, title = "✔", T.Text, T.Bg, "Done"
    elseif kind == "fail" then
        glyph, badgeColor, glyphColor, title = "✖", T.Bg, T.Text, "Error"
    else
        glyph, badgeColor, glyphColor, title = "·", T.Raised, T.Sub, "Info"
    end
    local badge = text(card, glyph, UDim2.fromOffset(12, 12), UDim2.fromOffset(28, 28), 14, glyphColor, Enum.Font.GothamBold, {
        BackgroundTransparency = 0, BackgroundColor3 = badgeColor, TextXAlignment = Enum.TextXAlignment.Center,
    })
    corner(3).Parent = badge
    if kind == "fail" then stroke(T.Text, 1).Parent = badge end
    text(card, title, UDim2.fromOffset(50, 8), UDim2.new(1, -62, 0, 16), 12, T.Text, Enum.Font.GothamBold)
    text(card, message, UDim2.fromOffset(50, 26), UDim2.new(1, -62, 0, 16), 11, T.Sub, Enum.Font.Gotham, {
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
    table.insert(toastList, holder)
    if #toastList > 3 then table.remove(toastList, 1):Destroy() end
    tween(card, 0.25, {GroupTransparency = 0, Position = UDim2.fromOffset(0, 0)}, Enum.EasingStyle.Quint)
    task.delay(2.6, function()
        if not holder.Parent then return end
        local out = tween(card, 0.25, {GroupTransparency = 1, Position = UDim2.fromOffset(30, 0)})
        out.Completed:Connect(function()
            local index = table.find(toastList, holder)
            if index then table.remove(toastList, index) end
            holder:Destroy()
        end)
    end)
end

local TopBar = make("Frame", {Name = "TopBar", Size = UDim2.new(1, 0, 0, TOP_H), BackgroundTransparency = 1, Active = true, Parent = Main})
make("Frame", {
    Size = UDim2.new(1, -20, 0, 1), Position = UDim2.new(0, 10, 1, 0), BackgroundColor3 = T.Line, BorderSizePixel = 0, Parent = TopBar,
})
local TabInfo = {
    Home = {"Dashboard", "Status & toggles"},
    Terminal = {"Run Commands", "Type & run"},
    Commands = {"All Commands", "Browse & search"},
    Activity = {"Activity", "Live status"},
    Settings = {"Settings", "Look & behavior"},
}
local TitleLabel = text(TopBar, "", UDim2.fromOffset(18, 0), UDim2.new(1, -240, 1, 0), 14, T.Text, Enum.Font.GothamBold, {
    RichText = true, TextTruncate = Enum.TextTruncate.AtEnd,
})
local function setCrumb(name)
    local title = TabInfo[name] and TabInfo[name][1] or name
    TitleLabel.Text = "VELOX HUB  " .. colored("COMMANDS", T.Sub) .. colored("   /   " .. title:upper(), T.Faint)
end
setCrumb("Home")
text(TopBar, VERSION, UDim2.new(1, -184, 0, 0), UDim2.fromOffset(66, TOP_H), 11, T.Faint, Enum.Font.Code, {TextXAlignment = Enum.TextXAlignment.Right})

local function topButton(kind, xOffset)
    local btn = make("TextButton", {
        Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, xOffset, 0.5, -14), BackgroundColor3 = T.Raised,
        Text = "", AutoButtonColor = false, Parent = TopBar,
    }, {corner(4), stroke(T.Line, 1)})
    glass(btn, 0.2)
    local parts = {}
    local function addBar(width, rotation, x, y)
        local bar = make("Frame", {
            Size = UDim2.fromOffset(width, 2), Position = UDim2.new(0.5, x or 0, 0.5, y or 0), AnchorPoint = Vector2.new(0.5, 0.5),
            Rotation = rotation, BackgroundColor3 = T.Sub, BorderSizePixel = 0, Parent = btn,
        })
        table.insert(parts, {bar, "BackgroundColor3"})
        return bar
    end
    local setRestoreIcon
    if kind == "min" then
        local line = addBar(10, 0)
        local box = make("Frame", {
            Size = UDim2.fromOffset(8, 8), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, Parent = btn,
        })
        local ring = stroke(T.Sub, 2)
        ring.Parent = box
        table.insert(parts, {ring, "Color"})
        setRestoreIcon = function(restore)
            line.Visible = not restore
            box.Visible = restore
        end
    elseif kind == "search" then
        local lens = make("Frame", {
            Size = UDim2.fromOffset(10, 10), Position = UDim2.new(0.5, -2, 0.5, -2), AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundTransparency = 1, BorderSizePixel = 0, Parent = btn,
        }, {make("UICorner", {CornerRadius = UDim.new(0.5, 0)})})
        local rim = stroke(T.Sub, 2)
        rim.Parent = lens
        table.insert(parts, {rim, "Color"})
        addBar(6, 45, 5, 5)
    else
        addBar(13, 45)
        addBar(13, -45)
    end
    btn.MouseEnter:Connect(function()
        tween(btn, 0.12, {BackgroundColor3 = T.Hover})
        for _, part in ipairs(parts) do tween(part[1], 0.12, {[part[2]] = T.Text}) end
    end)
    btn.MouseLeave:Connect(function()
        tween(btn, 0.12, {BackgroundColor3 = T.Raised})
        for _, part in ipairs(parts) do tween(part[1], 0.12, {[part[2]] = T.Sub}) end
    end)
    return btn, setRestoreIcon
end
local SearchBtn = topButton("search", -110)
local MinBtn, setMinIcon = topButton("min", -76)
local CloseBtn = topButton("close", -42)

do
    local dragging, dragStart, startCenter
    local function pointer(input)
        return Vector2.new(input.Position.X, input.Position.Y)
    end
    TopBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            local viewport = Gui.AbsoluteSize
            dragging = true
            dragStart = pointer(input)
            startCenter = Vector2.new(
                Main.Position.X.Scale * viewport.X + Main.Position.X.Offset,
                Main.Position.Y.Scale * viewport.Y + Main.Position.Y.Offset
            )
        end
    end)
    bind(UserInputService.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
    bind(UserInputService.InputChanged, function(input)
        if not dragging then return end
        if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then return end
        local viewport = Gui.AbsoluteSize
        local half = Main.AbsoluteSize / 2
        local target = startCenter + (pointer(input) - dragStart)
        Main.Position = UDim2.fromOffset(
            math.clamp(target.X, 90 - half.X, viewport.X - 90 + half.X),
            math.clamp(target.Y, half.Y, viewport.Y - 40 + half.Y)
        )
    end)
end

local Sidebar = make("Frame", {
    Size = UDim2.new(0, 168, 1, -64), Position = UDim2.fromOffset(10, 54), BackgroundColor3 = T.Panel, BorderSizePixel = 0, Parent = Main,
}, {corner(6), stroke(T.Line, 1)})
glass(Sidebar, 0.1)
text(Sidebar, "MENU", UDim2.fromOffset(16, 14), UDim2.new(1, -32, 0, 14), 10, T.Faint, Enum.Font.GothamBold)

local TAB_H, TAB_GAP, TAB_Y0 = 46, 4, 36
local function tabY(order)
    return TAB_Y0 + (order - 1) * (TAB_H + TAB_GAP)
end

local Pill = make("Frame", {
    Size = UDim2.new(1, -16, 0, TAB_H), Position = UDim2.fromOffset(8, tabY(1)), BackgroundColor3 = T.Hover, BorderSizePixel = 0, Parent = Sidebar,
}, {corner(4), stroke(T.LineStrong, 1)})

do
    local card = make("Frame", {
        Size = UDim2.new(1, -16, 0, 48), Position = UDim2.new(0, 8, 1, -80), BackgroundColor3 = T.Raised, BorderSizePixel = 0, Parent = Sidebar,
    }, {corner(4), stroke(T.Line, 1)})
    glass(card, 0.2)
    local badge = text(card, Player.Name:sub(1, 1):upper(), UDim2.fromOffset(8, 8), UDim2.fromOffset(32, 32), 16, T.Bg, Enum.Font.GothamBold, {
        BackgroundTransparency = 0, BackgroundColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Center,
    })
    corner(4).Parent = badge
    text(card, Player.Name, UDim2.fromOffset(48, 8), UDim2.new(1, -54, 0, 16), 12, T.Text, Enum.Font.GothamBold, {TextTruncate = Enum.TextTruncate.AtEnd})
    text(card, isOwner(Player.Name) and "OWNER" or "ONLINE", UDim2.fromOffset(48, 26), UDim2.new(1, -54, 0, 14), 10, T.Sub, Enum.Font.GothamMedium)
    HintLabel = text(Sidebar, "[" .. ToggleKey.Name .. "] toggle", UDim2.new(0, 8, 1, -26), UDim2.new(1, -16, 0, 14), 10, T.Faint, Enum.Font.Code, {TextXAlignment = Enum.TextXAlignment.Center})
end

local Content = make("Frame", {
    Size = UDim2.new(1, -198, 1, -64), Position = UDim2.fromOffset(188, 54), BackgroundTransparency = 1, Parent = Main,
})

local Pages, Tabs, CurrentTab = {}, {}, nil

local function newPage(name)
    local page = make("CanvasGroup", {
        Name = name, Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.Panel, BorderSizePixel = 0, Visible = false, Parent = Content,
    }, {corner(6), stroke(T.Line, 1)})
    glass(page, 0.05)
    Pages[name] = page
    return page
end

selectTab = function(name)
    if CurrentTab == name then return end
    CurrentTab = name
    for pageName, page in pairs(Pages) do
        if pageName ~= name then page.Visible = false end
    end
    local page = Pages[name]
    page.Position = UDim2.fromOffset(0, 12)
    page.GroupTransparency = 1
    page.Visible = true
    tween(page, 0.3, {GroupTransparency = 0, Position = UDim2.fromOffset(0, 0)}, Enum.EasingStyle.Quint)
    for tabName, tab in pairs(Tabs) do
        tween(tab.Label, 0.2, {TextColor3 = tabName == name and T.Text or T.Sub})
        tween(tab.Num, 0.2, {TextColor3 = tabName == name and T.Sub or T.Faint})
        tween(tab.Caption, 0.2, {TextColor3 = tabName == name and T.Sub or T.Faint})
        tween(tab.Marker, 0.2, {BackgroundTransparency = tabName == name and 0 or 1})
    end
    setCrumb(name)
    tween(Pill, 0.35, {Position = UDim2.fromOffset(8, tabY(Tabs[name].Order))}, Enum.EasingStyle.Quint)
    local onShow = Hub.PageShow[name]
    if onShow then onShow() end
    if name == "Home" and playWelcome then playWelcome() end
end

local function newTab(name, order)
    local btn = make("TextButton", {
        Size = UDim2.new(1, -16, 0, TAB_H), Position = UDim2.fromOffset(8, tabY(order)), BackgroundTransparency = 1,
        Text = "", AutoButtonColor = false, Parent = Sidebar,
    })
    local marker = make("Frame", {
        Size = UDim2.fromOffset(4, 4), Position = UDim2.new(0, 10, 0.5, -2), BackgroundColor3 = T.Accent, BackgroundTransparency = 1,
        BorderSizePixel = 0, Parent = btn,
    })
    onAccent(function() marker.BackgroundColor3 = T.Accent end)
    local num = text(btn, string.format("%02d", order), UDim2.fromOffset(22, 0), UDim2.fromOffset(22, TAB_H), 11, T.Faint, Enum.Font.Code)
    local info = TabInfo[name] or {name, ""}
    local label = text(btn, info[1], UDim2.fromOffset(46, 7), UDim2.new(1, -54, 0, 18), 13, T.Sub, Enum.Font.GothamMedium)
    local caption = text(btn, info[2], UDim2.fromOffset(46, 25), UDim2.new(1, -54, 0, 14), 10, T.Faint, Enum.Font.Gotham, {
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
    Tabs[name] = {Btn = btn, Label = label, Caption = caption, Num = num, Marker = marker, Order = order}
    btn.MouseButton1Click:Connect(function() selectTab(name) end)
    btn.MouseEnter:Connect(function()
        if CurrentTab ~= name then tween(label, 0.12, {TextColor3 = T.Text}) end
    end)
    btn.MouseLeave:Connect(function()
        if CurrentTab ~= name then tween(label, 0.12, {TextColor3 = T.Sub}) end
    end)
end

do
    local Page = newPage("Home")
    newTab("Home", 1)

    local function section(title, x, y, width)
        text(Page, title, UDim2.fromOffset(x, y), UDim2.fromOffset(width, 14), 10, T.Faint, Enum.Font.GothamBold)
        make("Frame", {
            Size = UDim2.fromOffset(width, 1), Position = UDim2.fromOffset(x, y + 18), BackgroundColor3 = T.Line, BorderSizePixel = 0, Parent = Page,
        })
    end

    local Greeting = text(Page, "", UDim2.fromOffset(22, 14), UDim2.new(1, -330, 0, 24), 16, T.Text, Enum.Font.GothamBold, {
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local Subtitle = text(Page, "", UDim2.fromOffset(22, 38), UDim2.new(1, -44, 0, 14), 11, T.Sub, Enum.Font.Gotham)
    local ResultLabel = text(Page, "Ready.", UDim2.new(1, -302, 0, 14), UDim2.fromOffset(280, 24), 11, T.Faint, Enum.Font.Code, {
        TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd,
    })
    ResultListener = function(message, strong)
        ResultLabel.Text = message
        ResultLabel.TextColor3 = strong and T.Text or T.Sub
    end

    local welcomeToken = 0
    playWelcome = function()
        welcomeToken += 1
        local token = welcomeToken
        Greeting.Text = ""
        task.spawn(function()
            local line = "Welcome back, " .. Player.Name
            for i = 1, #line do
                if token ~= welcomeToken then return end
                Greeting.Text = line:sub(1, i) .. (i < #line and "_" or "")
                task.wait(0.025)
            end
        end)
    end

    local Cards = make("Frame", {
        Size = UDim2.new(1, -44, 0, 92), Position = UDim2.fromOffset(22, 62), BackgroundTransparency = 1, Parent = Page,
    }, {make("UIGridLayout", {
        CellSize = UDim2.new(0.25, -6, 0, 42), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder,
    })})

    local function infoCard(title, order)
        local card = make("Frame", {BackgroundColor3 = T.Raised, BorderSizePixel = 0, LayoutOrder = order, Parent = Cards}, {corner(4), stroke(T.Line, 1)})
        glass(card, 0.15)
        text(card, title, UDim2.fromOffset(10, 5), UDim2.new(1, -20, 0, 12), 9, T.Faint, Enum.Font.GothamBold)
        return text(card, "--", UDim2.fromOffset(10, 19), UDim2.new(1, -20, 0, 18), 13, T.Text, Enum.Font.GothamBold, {
            TextTruncate = Enum.TextTruncate.AtEnd,
        })
    end

    local CommandsValue = infoCard("COMMANDS", 1)
    local CategoriesValue = infoCard("CATEGORIES", 2)
    local FeaturesValue = infoCard("ACTIVE FEATURES", 3)
    local ResourcesValue = infoCard("RESOURCES", 4)
    local FpsValue = infoCard("FRAME RATE", 5)
    local PingValue = infoCard("PING", 6)
    local PlayersValue = infoCard("PLAYERS ONLINE", 7)
    local SystemValue = infoCard("SYSTEM", 8)

    local dirty = false
    local function visible()
        return Page.Visible and Main.Visible and not Minimized
    end
    local function guarded(fn)
        return function(force)
            if force == true or visible() then fn() else dirty = true end
        end
    end

    local refreshCounts = guarded(function()
        local total = 0
        for _ in pairs(Commands) do total += 1 end
        CommandsValue.Text = tostring(total)
        CategoriesValue.Text = tostring(#listByCategory())
    end)

    local refreshFeatures = guarded(function()
        local counts = Features.counts()
        FeaturesValue.Text = tostring(counts.features)
        ResourcesValue.Text = string.format("%d conn  %d tasks", counts.conns, counts.tasks + #Hub.runningJobs())
    end)

    local refreshStatus = guarded(function()
        local issues = Hub.issueCount(600)
        local status = issues == 0 and "Stable" or (issues .. (issues == 1 and " issue" or " issues"))
        SystemValue.Text = status
        Subtitle.Text = "Velox Hub Commands " .. VERSION .. "  ·  " .. status .. "  ·  " .. Hub.Executor
    end)

    local refreshTick = guarded(function()
        FpsValue.Text = string.format("%.0f", Hub.Fps)
        PingValue.Text = Hub.Ping
        PlayersValue.Text = #Players:GetPlayers() .. "/" .. Players.MaxPlayers
    end)

    section("QUICK TOGGLES  -  tap to switch on or off", 22, 162, 518)
    local Chips = make("Frame", {
        Size = UDim2.new(1, -44, 0, 100), Position = UDim2.fromOffset(22, 186), BackgroundTransparency = 1, Parent = Page,
    }, {make("UIGridLayout", {
        CellSize = UDim2.new(0.25, -6, 0, 28), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder,
    })})

    local chipDefs = {
        {"Fly", "fly", "unfly", "fly"},
        {"No-Clip", "noclip", "unnoclip", "noclip"},
        {"Player ESP", "esp", "unesp", "esp"},
        {"Full Brightness", "fullbright", "unfullbright", "fullbright"},
        {"Infinite Jump", "infjump", "uninfjump", "infjump"},
        {"See Through Walls", "xray", "unxray", "xray"},
        {"Anti-AFK", "antiafk", "unantiafk", "antiafk"},
        {"Anti-Fling", "antifling", "unantifling", "antifling"},
        {"Anti-Void", "antivoid", "unantivoid", "antivoid"},
        {"Free Camera", "freecam", "unfreecam", "freecam"},
        {"Screen Info", "hud", "unhud", "hud"},
        {"Crosshair", "crosshair", "uncrosshair", "crosshair"},
    }
    local chipRefreshers = {}
    for index, def in ipairs(chipDefs) do
        local title, onCmd, offCmd, key = def[1], def[2], def[3], def[4]
        local chip = make("TextButton", {
            BackgroundColor3 = T.Raised, Text = title, Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = T.Sub,
            AutoButtonColor = false, LayoutOrder = index, Parent = Chips,
        }, {corner(4), stroke(T.Line, 1)})
        local function refresh()
            local on = Active[key] == true
            tween(chip, 0.15, {BackgroundColor3 = on and T.Accent or T.Raised, TextColor3 = on and T.OnAccent or T.Sub})
        end
        table.insert(chipRefreshers, refresh)
        onAccent(refresh)
        chip.MouseEnter:Connect(function()
            if not Active[key] then tween(chip, 0.12, {BackgroundColor3 = T.Hover, TextColor3 = T.Text}) end
        end)
        chip.MouseLeave:Connect(refresh)
        chip.MouseButton1Click:Connect(function()
            execute(Active[key] and offCmd or onCmd)
        end)
    end
    local refreshChips = guarded(function()
        for _, refresh in ipairs(chipRefreshers) do refresh() end
    end)

    section("FAVORITES", 22, 296, 253)
    section("RECENT COMMANDS", 287, 296, 253)

    local FavoriteArea = make("Frame", {
        Size = UDim2.fromOffset(253, 70), Position = UDim2.fromOffset(22, 322), BackgroundTransparency = 1, Parent = Page,
    }, {make("UIGridLayout", {
        CellSize = UDim2.new(0.5, -4, 0, 20), CellPadding = UDim2.fromOffset(8, 5), SortOrder = Enum.SortOrder.LayoutOrder,
    })})
    local FavoriteHint = text(Page, "No favorites yet. Press FAV on a command in All Commands.", UDim2.fromOffset(22, 322),
        UDim2.fromOffset(253, 30), 11, T.Faint, Enum.Font.Gotham, {TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top})
    local favoriteButtons = {}
    for i = 1, 6 do
        local btn = make("TextButton", {
            BackgroundColor3 = T.Raised, Text = "", Font = Enum.Font.Code, TextSize = 11, TextColor3 = T.Text, AutoButtonColor = false,
            LayoutOrder = i, Visible = false, Parent = FavoriteArea,
        }, {corner(4), stroke(T.Line, 1)})
        hoverable(btn, T.Raised, T.Hover)
        btn.MouseButton1Click:Connect(function()
            local cmd = Commands[btn.Text]
            if not cmd then return end
            if cmd.required > 0 then
                selectTab("Terminal")
                Input.Text = cmd.name .. " "
                task.defer(function() Input:CaptureFocus() end)
            else
                if cmd.confirm then selectTab("Terminal") end
                execute(cmd.name)
            end
        end)
        favoriteButtons[i] = btn
    end
    local refreshFavorites = guarded(function()
        local shown = 0
        for i, btn in ipairs(favoriteButtons) do
            local name = Settings.Favorites[i]
            btn.Visible = name ~= nil
            if name then
                btn.Text = name
                shown += 1
            end
        end
        FavoriteHint.Visible = shown == 0
    end)

    local RecentArea = make("Frame", {
        Size = UDim2.fromOffset(253, 76), Position = UDim2.fromOffset(287, 322), BackgroundTransparency = 1, Parent = Page,
    }, {make("UIListLayout", {Padding = UDim.new(0, 1), SortOrder = Enum.SortOrder.LayoutOrder})})
    local RecentHint = text(Page, "Nothing run yet.", UDim2.fromOffset(287, 322), UDim2.fromOffset(253, 20), 11, T.Faint, Enum.Font.Gotham)
    local recentButtons = {}
    for i = 1, 4 do
        local btn = make("TextButton", {
            Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Text = "", Font = Enum.Font.Code, TextSize = 11, TextColor3 = T.Sub,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, AutoButtonColor = false,
            LayoutOrder = i, Visible = false, Parent = RecentArea,
        })
        btn.MouseEnter:Connect(function() btn.TextColor3 = T.Text end)
        btn.MouseLeave:Connect(function() btn.TextColor3 = T.Sub end)
        btn.MouseButton1Click:Connect(function()
            if btn:GetAttribute("line") then execute(btn:GetAttribute("line")) end
        end)
        recentButtons[i] = btn
    end
    local refreshRecent = guarded(function()
        local total = #Hub.Recent
        for i, btn in ipairs(recentButtons) do
            local entry = Hub.Recent[total - i + 1]
            btn.Visible = entry ~= nil
            if entry then
                btn:SetAttribute("line", entry.line)
                btn.Text = Hub.stamp(entry.time):sub(1, 5) .. "  " .. (entry.ok and "+" or "x") .. "  " .. entry.line
            end
        end
        RecentHint.Visible = total == 0
    end)

    local function refreshAll()
        refreshCounts(true)
        refreshFeatures(true)
        refreshStatus(true)
        refreshTick(true)
        refreshChips(true)
        refreshFavorites(true)
        refreshRecent(true)
    end

    Hub.on("features", function()
        refreshFeatures()
        refreshChips()
    end)
    Hub.on("jobs", refreshFeatures)
    Hub.on("errors", refreshStatus)
    Hub.on("recent", function()
        refreshRecent()
        refreshStatus()
    end)
    Hub.on("favorites", refreshFavorites)
    Hub.on("commands", refreshCounts)
    Hub.on("second", refreshTick)
    Hub.PageShow.Home = function()
        dirty = false
        refreshAll()
    end
end

do
    local addLine, clearOutput, PlainLines, similarNames
    local History, HistoryIndex, LastCommand = {}, 0, nil

    do
        local Page = newPage("Terminal")
        newTab("Terminal", 2)

        local Header = make("Frame", {Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, Parent = Page})
        make("Frame", {
            Size = UDim2.new(1, -20, 0, 1), Position = UDim2.new(0, 10, 1, 0), BackgroundColor3 = T.Line, BorderSizePixel = 0, Parent = Header,
        })
        text(Header, "RUN COMMANDS", UDim2.fromOffset(16, 0), UDim2.new(0.5, 0, 1, 0), 10, T.Faint, Enum.Font.GothamBold)
        local ClearBtn = make("TextButton", {
            Size = UDim2.fromOffset(54, 22), Position = UDim2.new(1, -66, 0.5, -11), BackgroundColor3 = T.Raised, Text = "CLEAR",
            Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = T.Sub, AutoButtonColor = false, Parent = Header,
        }, {corner(4), stroke(T.Line, 1)})
        hoverable(ClearBtn, T.Raised, T.Hover)
        local StopBtn = make("TextButton", {
            Size = UDim2.fromOffset(66, 22), Position = UDim2.new(1, -140, 0.5, -11), BackgroundColor3 = T.Raised, Text = "STOP ALL",
            Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = T.Text, AutoButtonColor = false, Parent = Header,
        }, {corner(4), stroke(T.LineStrong, 1)})
        hoverable(StopBtn, T.Raised, T.Hover)
        StopBtn.MouseButton1Click:Connect(function() execute("stopall") end)
        local ActiveLabel = text(Header, "", UDim2.fromOffset(118, 0), UDim2.new(1, -270, 1, 0), 10, T.Faint, Enum.Font.Code, {
            TextTruncate = Enum.TextTruncate.AtEnd,
        })
        local function refreshActive()
            local names = {}
            for _, rec in ipairs(Features.activeList()) do table.insert(names, rec.label:lower()) end
            ActiveLabel.Text = #names > 0 and ("ACTIVE   " .. table.concat(names, "  ·  ")) or ""
        end
        Hub.on("features", refreshActive)

        Output = make("ScrollingFrame", {
            Size = UDim2.new(1, -20, 1, -90), Position = UDim2.fromOffset(10, 42), BackgroundTransparency = 1, BorderSizePixel = 0,
            ScrollBarThickness = 3, ScrollBarImageColor3 = T.Accent, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollingDirection = Enum.ScrollingDirection.Y, Parent = Page,
        }, {
            make("UIListLayout", {Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder}),
            make("UIPadding", {PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 8)}),
        })
        onAccent(function() Output.ScrollBarImageColor3 = T.Accent end)

        local Bar = make("Frame", {
            Size = UDim2.new(1, -20, 0, 36), Position = UDim2.new(0, 10, 1, -46), BackgroundColor3 = T.Bg, BorderSizePixel = 0, Parent = Page,
        }, {corner(4)})
        glass(Bar, 0.1)
        local BarStroke = stroke(T.Line, 1)
        BarStroke.Parent = Bar
        text(Bar, "›", UDim2.fromOffset(12, 0), UDim2.fromOffset(14, 36), 18, T.Sub, Enum.Font.GothamBold)
        Input = make("TextBox", {
            Size = UDim2.new(1, -40, 1, 0), Position = UDim2.fromOffset(30, 0), BackgroundTransparency = 1, Text = "",
            PlaceholderText = "Type a command, e.g. fly  (or help)", PlaceholderColor3 = T.Faint, Font = Enum.Font.Code, TextSize = 14,
            TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, Parent = Bar,
        })

        local Suggest = make("Frame", {
            Size = UDim2.new(1, -20, 0, 0), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -50),
            BackgroundColor3 = T.Raised, BorderSizePixel = 0, Visible = false, ZIndex = 10, ClipsDescendants = true, Parent = Page,
        }, {corner(4), stroke(T.LineStrong, 1), make("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder})})
        local SuggestRows = {}
        local MAX_SUGGEST = 5
        local updateSuggest

        for i = 1, MAX_SUGGEST do
            local btn = make("TextButton", {
                Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = T.Raised, Text = "", AutoButtonColor = false,
                LayoutOrder = i, Visible = false, Parent = Suggest,
            })
            hoverable(btn, T.Raised, T.Hover)
            local usage = text(btn, "", UDim2.fromOffset(12, 0), UDim2.new(0.45, 0, 1, 0), 12, T.Text, Enum.Font.Code, {
                TextTruncate = Enum.TextTruncate.AtEnd,
            })
            local desc = text(btn, "", UDim2.new(0.45, 16, 0, 0), UDim2.new(0.55, -28, 1, 0), 11, T.Sub, Enum.Font.Gotham, {
                TextTruncate = Enum.TextTruncate.AtEnd,
            })
            local row = {btn = btn, usage = usage, desc = desc}
            SuggestRows[i] = row
            btn.MouseButton1Click:Connect(function()
                if not row.cmd then return end
                Input.Text = row.cmd.name .. " "
                task.delay(0.03, function()
                    Input:CaptureFocus()
                    Input.CursorPosition = #Input.Text + 1
                    updateSuggest()
                end)
            end)
        end

        updateSuggest = function()
            local typed = (Input.Text:gsub("^%s+", "")):lower()
            local word = typed:match("^(%S*)")
            local list = {}
            if word == "" then
                for _, name in ipairs({"help", "fly", "noclip", "speed", "esp"}) do
                    if Commands[name] then table.insert(list, Commands[name]) end
                end
            else
                if typed:find("%s") then
                    local cmd = Commands[word] or Commands[Aliases[word]]
                    if cmd then list = {cmd} end
                else
                    local seen = {}
                    for name, cmd in pairs(Commands) do
                        if name:sub(1, #word) == word then
                            seen[name] = true
                            table.insert(list, cmd)
                        end
                    end
                    for alias, target in pairs(Aliases) do
                        if alias:sub(1, #word) == word and not seen[target] then
                            seen[target] = true
                            table.insert(list, Commands[target])
                        end
                    end
                    for shortcutName, line in pairs(Settings.Shortcuts) do
                        if shortcutName:sub(1, #word) == word then
                            table.insert(list, {name = shortcutName, usage = shortcutName, desc = "Your shortcut: " .. line, required = 0})
                        end
                    end
                    table.sort(list, function(a, b) return a.name < b.name end)
                end
            end
            for i, row in ipairs(SuggestRows) do
                local cmd = list[i]
                row.cmd = cmd
                row.btn.Visible = cmd ~= nil
                if cmd then
                    row.usage.Text = cmd.usage
                    row.desc.Text = cmd.desc
                end
            end
            local count = math.min(#list, MAX_SUGGEST)
            Suggest.Size = UDim2.new(1, -20, 0, count * 26)
            Suggest.Visible = count > 0 and Input:IsFocused()
        end

        Input.Focused:Connect(function()
            tween(BarStroke, 0.15, {Color = T.LineStrong})
            updateSuggest()
        end)

        local Lines = {}
        PlainLines = {}
        local lineOrder = 0
        local MAX_LINES = 300

        addLine = function(richText)
            lineOrder += 1
            local label = make("TextLabel", {
                Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, RichText = true,
                Text = richText, TextWrapped = true, Font = Enum.Font.Code, TextSize = 13, TextColor3 = T.Text, TextTransparency = 1,
                TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = lineOrder, Parent = Output,
            })
            tween(label, 0.2, {TextTransparency = 0})
            table.insert(Lines, label)
            table.insert(PlainLines, (richText:gsub("<[^>]+>", ""):gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&amp;", "&")))
            if #Lines > MAX_LINES then table.remove(Lines, 1):Destroy() end
            if #PlainLines > MAX_LINES then table.remove(PlainLines, 1) end
            task.delay(0.05, function() Output.CanvasPosition = Vector2.new(0, 1e6) end)
        end

        clearOutput = function()
            for _, label in ipairs(Lines) do label:Destroy() end
            Lines, PlainLines = {}, {}
        end
        ClearBtn.MouseButton1Click:Connect(clearOutput)

        Input.FocusLost:Connect(function(enter)
            tween(BarStroke, 0.15, {Color = T.Line})
            task.delay(0.3, function()
                if not Input:IsFocused() then Suggest.Visible = false end
            end)
            if not enter then return end
            local line = Input.Text
            Input.Text = ""
            execute(line)
            if Settings.KeepFocus and not (Active.fly or Active.freecam or Active.sprint) then
                task.delay(0.05, function()
                    if Main.Visible and CurrentTab == "Terminal" then Input:CaptureFocus() end
                end)
            end
        end)

        Input:GetPropertyChangedSignal("Text"):Connect(function()
            if Input.Text:find("\t", 1, true) then
                Input.Text = (Input.Text:gsub("\t", ""))
                return
            end
            updateSuggest()
        end)

        local function complete()
            local typed = Input.Text:gsub("\t", ""):lower()
            if typed == "" or typed:find("%s") then return end
            local matches = {}
            for name in pairs(Commands) do
                if name:sub(1, #typed) == typed then table.insert(matches, name) end
            end
            for alias in pairs(Aliases) do
                if alias:sub(1, #typed) == typed then table.insert(matches, alias) end
            end
            for shortcutName in pairs(Settings.Shortcuts) do
                if shortcutName:sub(1, #typed) == typed then table.insert(matches, shortcutName) end
            end
            if #matches == 0 then return end
            table.sort(matches)
            if #matches == 1 then
                Input.Text = matches[1] .. " "
            else
                local prefix = matches[1]
                for _, match in ipairs(matches) do
                    while match:sub(1, #prefix) ~= prefix do prefix = prefix:sub(1, -2) end
                end
                Input.Text = prefix
            end
            Input.CursorPosition = #Input.Text + 1
        end

        bind(UserInputService.InputBegan, function(input)
            if not Input:IsFocused() then return end
            if input.KeyCode == Enum.KeyCode.Up and #History > 0 then
                HistoryIndex = math.max(1, HistoryIndex - 1)
                Input.Text = History[HistoryIndex]
                Input.CursorPosition = #Input.Text + 1
            elseif input.KeyCode == Enum.KeyCode.Down and #History > 0 then
                HistoryIndex = math.min(#History + 1, HistoryIndex + 1)
                Input.Text = History[HistoryIndex] or ""
                Input.CursorPosition = #Input.Text + 1
            elseif input.KeyCode == Enum.KeyCode.Tab then
                complete()
            end
        end)
    end

    do
        local ResultPrefix = {info = "·  ", ok = "✔  ", fail = "✖  "}
        local function report(kind, message)
            if ResultListener then ResultListener(ResultPrefix[kind] .. message, kind ~= "info") end
            toast(kind, message)
        end

        local function trim(s)
            return (s:gsub("^%s+", ""):gsub("%s+$", ""))
        end

        local CurrentCommand, CommandFailed = nil, false

        log = function(message, color)
            addLine(colored(esc(message), color or T.Text))
        end
        info = function(message)
            addLine(colored("·  " .. esc(message), T.Sub))
            report("info", message)
        end
        success = function(message)
            addLine(colored("✔  " .. esc(message), T.Text))
            report("ok", message)
        end
        fail = function(message)
            CommandFailed = true
            if not Hub.log("error", CurrentCommand or "hub", message) then return end
            local kind = Hub.classify(message)
            local tag = kind == "execution" and "" or colored("   " .. kind, T.Faint)
            addLine("<b>" .. colored("✖  " .. esc(message), T.Text) .. "</b>" .. tag)
            report("fail", message)
        end
        muted = function(message)
            addLine(colored(esc(message), T.Faint))
        end

        local RAW_COMMANDS = {
            runlua = true, exec = true, run = true, shortcut = true, ["repeat"] = true, after = true,
            chat = true, say = true, echo = true, notify = true, background = true, bg = true, importsettings = true,
        }
        local shortcutDepth = 0

        local function tokenize(raw)
            local args, i, length = {}, 1, #raw
            while i <= length do
                local c = raw:sub(i, i)
                if c:match("%s") then
                    i += 1
                elseif c == '"' or c == "'" then
                    local close = raw:find(c, i + 1, true)
                    if not close then return nil, "Unclosed quote in command" end
                    table.insert(args, raw:sub(i + 1, close - 1))
                    i = close + 1
                else
                    local stop = raw:find("%s", i) or (length + 1)
                    table.insert(args, raw:sub(i, stop - 1))
                    i = stop
                end
            end
            return args
        end

        local function distance(a, b)
            local previous = {}
            for j = 0, #b do previous[j] = j end
            for i = 1, #a do
                local current = {[0] = i}
                for j = 1, #b do
                    local cost = a:sub(i, i) == b:sub(j, j) and 0 or 1
                    current[j] = math.min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
                end
                previous = current
            end
            return previous[#b]
        end

        similarNames = function(name)
            local found = {}
            local function consider(candidate)
                if math.abs(#candidate - #name) > 2 then return end
                local d = distance(name, candidate)
                if d <= 2 then table.insert(found, {candidate, d}) end
            end
            for candidate in pairs(Commands) do consider(candidate) end
            for candidate in pairs(Aliases) do consider(candidate) end
            table.sort(found, function(x, y) return x[2] < y[2] or (x[2] == y[2] and x[1] < y[1]) end)
            local names = {}
            for i = 1, math.min(3, #found) do names[i] = found[i][1] end
            return names
        end

        local function askConfirm(message, proceed)
            Hub.Pending = {message = message, proceed = proceed, expires = os.clock() + 20}
            addLine("<b>" .. colored("!  " .. esc(message), T.Text) .. "</b>")
            addLine(colored("   Type confirm to continue or no to cancel. This expires in 20 seconds.", T.Sub))
            Hub.changed("pending")
        end
        Hub.ask = askConfirm

        local function runCommand(cmd, args, raw)
            local previous = CurrentCommand
            CurrentCommand = cmd.name
            CommandFailed = false
            if cmd.name ~= "again" and cmd.name ~= "redo" then LastCommand = raw end
            local ok, err = xpcall(cmd.fn, function(problem)
                return {message = tostring(problem), trace = debug.traceback("", 2)}
            end, args)
            if not ok then
                CommandFailed = true
                local message = cmd.name .. " failed: " .. err.message
                if Hub.log("error", cmd.name, err.message, err.trace) then
                    addLine("<b>" .. colored("✖  " .. esc(message), T.Text) .. "</b>")
                    report("fail", message)
                end
            end
            Hub.record(raw, not CommandFailed)
            CurrentCommand = previous
        end

        local function runOne(raw, internal)
            raw = trim(raw)
            if raw == "" then return end
            if #raw > 500 then return fail("Command is too long (500 characters max)") end
            local first = (raw:match("^(%S+)") or ""):lower()
            local args
            if RAW_COMMANDS[first] then
                args = {}
                for word in raw:gmatch("%S+") do table.insert(args, word) end
            else
                local tokens, problem = tokenize(raw)
                if not tokens then return fail(problem) end
                args = tokens
            end
            local name = table.remove(args, 1):lower()
            local cmd = Commands[name] or Commands[Aliases[name]]
            if Hub.Pending and not (cmd and (cmd.name == "confirm" or cmd.name == "no")) then
                Hub.Pending = nil
                muted("Pending confirmation cancelled.")
            end
            if not cmd then
                local custom = Settings.Shortcuts[name]
                if custom and shortcutDepth < 5 then
                    shortcutDepth += 1
                    execute(custom .. (#args > 0 and (" " .. table.concat(args, " ")) or ""), true)
                    shortcutDepth -= 1
                    return
                end
                local near = similarNames(name)
                local hint = #near > 0 and ("  -  did you mean " .. table.concat(near, ", ") .. "?") or "  (type help)"
                return fail("Unknown command: " .. name .. hint)
            end
            local skipConfirm = false
            if #args > 0 and (args[#args] == "-y" or args[#args] == "--yes") then
                table.remove(args)
                skipConfirm = true
            end
            if #args < cmd.required then return fail("Usage: " .. cmd.usage) end
            if cmd.confirm and not skipConfirm then
                if internal then
                    return fail(cmd.name .. " needs confirmation. Add -y to run it without asking.")
                end
                askConfirm(cmd.confirm, function() runCommand(cmd, args, raw) end)
                return
            end
            runCommand(cmd, args, raw)
        end

        execute = function(raw, internal)
            raw = trim(raw)
            if raw == "" then return end
            if not internal then
                local stamp = Settings.Timestamps and colored("[" .. Hub.stamp() .. "]  ", T.Faint) or ""
                addLine(stamp .. colored("›  ", T.Faint) .. colored(esc(raw), T.Text))
                if History[#History] ~= raw then
                    table.insert(History, raw)
                    if #History > 100 then table.remove(History, 1) end
                end
                HistoryIndex = #History + 1
            end
            local first = (raw:match("^(%S+)") or ""):lower()
            if raw:find(";", 1, true) and not RAW_COMMANDS[first] then
                for part in raw:gmatch("[^;]+") do runOne(part, internal) end
            else
                runOne(raw, internal)
            end
        end
    end

    local function getHum()
        local char = Player.Character
        return char and char:FindFirstChildOfClass("Humanoid")
    end
    local function getRoot()
        local char = Player.Character
        return char and char:FindFirstChild("HumanoidRootPart")
    end
    local function withHum(fn)
        local hum = getHum()
        if not hum then return fail("Character not found") end
        return fn(hum)
    end
    local function withRoot(fn)
        local root = getRoot()
        if not root then return fail("Character not found") end
        return fn(root)
    end
    local function keyDown(key)
        return UserInputService:IsKeyDown(key)
    end
    local moveInput, showPad, hidePad
    do
        local controls
        local function getControls()
            if controls then return controls end
            pcall(function()
                local scripts = Player:FindFirstChild("PlayerScripts")
                local module = scripts and scripts:FindFirstChild("PlayerModule")
                if not module then return end
                local ok, result = pcall(function() return require(module):GetControls() end)
                if ok and result then
                    controls = result
                    return
                end
                local control = module:FindFirstChild("ControlModule")
                if control then controls = require(control) end
            end)
            return controls
        end

        local PadState = {up = false, down = false}

        moveInput = function(cf)
            local dir = Vector3.zero
            local ctrl = getControls()
            if ctrl then
                local ok, vector = pcall(function() return ctrl:GetMoveVector() end)
                if ok and typeof(vector) == "Vector3" then
                    dir = cf.RightVector * vector.X - cf.LookVector * vector.Z
                end
            end
            local typing = UserInputService:GetFocusedTextBox() ~= nil
            if dir.Magnitude < 0.01 then
                local hum = getHum()
                if hum and hum.MoveDirection.Magnitude > 0 then
                    local rel = cf:VectorToObjectSpace(hum.MoveDirection)
                    dir = cf.RightVector * rel.X - cf.LookVector * rel.Z
                elseif not typing then
                    if keyDown(Enum.KeyCode.W) then dir += cf.LookVector end
                    if keyDown(Enum.KeyCode.S) then dir -= cf.LookVector end
                    if keyDown(Enum.KeyCode.D) then dir += cf.RightVector end
                    if keyDown(Enum.KeyCode.A) then dir -= cf.RightVector end
                end
            end
            local vertical = 0
            if PadState.up then vertical += 1 end
            if PadState.down then vertical -= 1 end
            if not typing then
                if keyDown(Enum.KeyCode.E) or keyDown(Enum.KeyCode.Space) then vertical += 1 end
                if keyDown(Enum.KeyCode.Q) or keyDown(Enum.KeyCode.LeftControl) then vertical -= 1 end
            end
            dir += Vector3.new(0, math.clamp(vertical, -1, 1), 0)
            if dir.Magnitude > 1 then dir = dir.Unit end
            return dir
        end

        local Pad = make("Frame", {
            Name = "FlightPad", Size = UDim2.fromOffset(60, 156), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -18, 0.5, 0),
            BackgroundTransparency = 1, Visible = false, Parent = Gui,
        })
        local padStop
        local padHeld, padButtons = {}, {}
        local function padButton(label, y, key)
            local btn = make("TextButton", {
                Size = UDim2.fromOffset(60, 48), Position = UDim2.fromOffset(0, y), BackgroundColor3 = T.Panel, Text = label,
                Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = T.Text, AutoButtonColor = false, Parent = Pad,
            }, {corner(6), stroke(T.LineStrong, 1)})
            if key then
                padButtons[key] = btn
                btn.InputBegan:Connect(function(input)
                    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                        padHeld[input] = key
                        PadState[key] = true
                        tween(btn, 0.08, {BackgroundColor3 = T.Accent, TextColor3 = T.OnAccent})
                    end
                end)
            else
                btn.MouseButton1Click:Connect(function()
                    if padStop then padStop() end
                end)
            end
        end
        padButton("UP", 0, "up")
        padButton("DOWN", 54, "down")
        padButton("OFF", 108, nil)
        bind(UserInputService.InputEnded, function(input)
            local key = padHeld[input]
            if not key then return end
            padHeld[input] = nil
            PadState[key] = false
            tween(padButtons[key], 0.12, {BackgroundColor3 = T.Panel, TextColor3 = T.Text})
        end)
        showPad = function(stopCommand)
            padStop = function() execute(stopCommand) end
            Pad.Visible = true
        end
        hidePad = function()
            Pad.Visible = false
            padStop = nil
            padHeld = {}
            PadState.up, PadState.down = false, false
            for _, btn in pairs(padButtons) do
                btn.BackgroundColor3 = T.Panel
                btn.TextColor3 = T.Text
            end
        end
    end

    local function rootOf(player)
        return player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    end

    local LastSpot
    local function remember()
        local root = getRoot()
        if root then LastSpot = root.CFrame end
    end

    local function isProtected(obj)
        if obj == workspace.Terrain or obj:IsA("Camera") then return true end
        for _, p in ipairs(Players:GetPlayers()) do
            local char = p.Character
            if char and (obj == char or obj:IsDescendantOf(char)) then return true end
        end
        return false
    end

    local Alive = true
    onCleanup(function() Alive = false end)

    local function resolveCommand(name)
        return Commands[name] or Commands[Aliases[name]]
    end

    local function otherRoots()
        local list = {}
        for _, p in ipairs(Players:GetPlayers()) do
            local root = p ~= Player and rootOf(p)
            if root then table.insert(list, {player = p, root = root}) end
        end
        return list
    end

    local function findPlayer(query)
        query = query:lower()
        local partial
        for _, p in ipairs(Players:GetPlayers()) do
            local name, display = p.Name:lower(), p.DisplayName:lower()
            if name == query or display == query then return p end
            if not partial and (name:sub(1, #query) == query or display:sub(1, #query) == query) then partial = p end
        end
        return partial
    end
    local function needPlayer(args)
        local target = args[1] and findPlayer(args[1])
        if not target then fail("Player not found") end
        return target
    end

    local function copy(value)
        if setclipboard then
            setclipboard(tostring(value))
            return true
        end
        return false
    end
    local function onoff(args)
        local v = (args[1] or "on"):lower()
        return not (v == "off" or v == "false" or v == "0")
    end

    local function sendChat(message)
        local ok = pcall(function()
            local chat = game:GetService("TextChatService")
            if chat.ChatVersion == Enum.ChatVersion.TextChatService then
                chat.TextChannels.RBXGeneral:SendAsync(message)
            else
                game:GetService("ReplicatedStorage").DefaultChatSystemChatEvents.SayMessageRequest:FireServer(message, "All")
            end
        end)
        return ok
    end

    local function stopFeature(key, message, idle)
        if Features.deactivate(key) then success(message) else info(idle or "That is not switched on") end
    end

    local function enable(key, label, setup, message)
        local ok, reason = Features.activate(key, label, setup)
        if ok then
            success(message)
        else
            fail(reason or ("Could not start " .. label))
        end
        return ok
    end

    category("Basics")
    do
        addCmd("help", "help [command]", "List all commands or show details", function(args)
            if args[1] then
                local name = args[1]:lower()
                local cmd = Commands[name] or Commands[Aliases[name]]
                if not cmd then
                    local custom = Settings.Shortcuts[name]
                    if custom then
                        info(name)
                        log("Your shortcut for: " .. custom, T.Sub)
                        return
                    end
                    return fail("Unknown command: " .. name)
                end
                info(cmd.usage)
                log(cmd.desc, T.Sub)
                if #cmd.aliases > 0 then muted("aliases: " .. table.concat(cmd.aliases, ", ")) end
                return
            end
            for _, group in ipairs(listByCategory()) do
                addLine("<b>" .. colored(esc(group.cat:upper()), T.Text) .. "</b>")
                addLine(colored(esc(table.concat(group.names, "  ")), T.Sub))
            end
            muted("help <command> for details  ·  Tab to complete  ·  Up/Down for history")
        end, {"cmds", "commands"})

        addCmd("search", "search <text>", "Find commands by name or description", function(args)
            local query = table.concat(args, " ")
            local found = Hub.search(query, 25)
            if #found == 0 then return info("No commands match '" .. query .. "'") end
            for _, entry in ipairs(found) do
                local aliasText = #entry.aliasList > 0 and ("   (" .. table.concat(entry.aliasList, ", ") .. ")") or ""
                addLine(colored(esc(entry.cmd.usage), T.Text) .. colored("  -  " .. esc(entry.cmd.desc) .. esc(aliasText), T.Sub))
            end
        end, {"find"})

        addCmd("clear", "clear", "Clear everything in the output", function() clearOutput() end, {"cls"})

        addCmd("echo", "echo <text>", "Print text in the output", function(args)
            log(table.concat(args, " "))
        end)

        addCmd("calculate", "calculate <expression>", "Do a math calculation, e.g. calculate 5*(3+2)", function(args)
            local expr = table.concat(args, " ")
            if expr == "" or expr:find("[^%d%+%-%*/%%%^%(%)%.%s]") then
                return fail("Only numbers and + - * / % ^ ( ) are allowed")
            end
            if not loadstring then return fail("Executor does not support loadstring") end
            local fn = loadstring("return " .. expr)
            if not fn then return fail("Invalid expression") end
            local ok, result = pcall(fn)
            if ok then success(expr .. " = " .. tostring(result)) else fail("Could not evaluate") end
        end, {"calc", "math"})

        addCmd("runlua", "runlua <code>", "Run a line of Lua code", function(args)
            local code = table.concat(args, " ")
            if code == "" then return fail("Usage: runlua <code>") end
            if not loadstring then return fail("Executor does not support loadstring") end
            local fn, err = loadstring(code)
            if not fn then return fail(tostring(err)) end
            local ok, runtimeErr = pcall(fn)
            if ok then success("Executed") else fail(tostring(runtimeErr)) end
        end, {"exec", "run"})

        addCmd("notify", "notify <text>", "Show a Roblox notification", function(args)
            local message = table.concat(args, " ")
            if message == "" then return fail("Usage: notify <text>") end
            pcall(function()
                StarterGui:SetCore("SendNotification", {Title = "Velox Hub", Text = message, Duration = 5})
            end)
        end)
    end

    category("Movement")
    do
        local FlySpeed = 60

        local function startFly()
            return Features.activate("fly", "Fly", function(h)
                local root, hum = getRoot(), getHum()
                if not (root and hum) then return false, "Character not found" end
                local velocity = h.instance(make("BodyVelocity", {
                    MaxForce = Vector3.new(9e9, 9e9, 9e9), Velocity = Vector3.zero, P = 1e4, Parent = root,
                }))
                local gyro = h.instance(make("BodyGyro", {MaxTorque = Vector3.new(9e9, 9e9, 9e9), P = 9e4, CFrame = root.CFrame, Parent = root}))
                h.set(hum, "PlatformStand", true)
                h.render(function(dt)
                    if not (velocity.Parent and gyro.Parent) then
                        Features.deactivate("fly")
                        return
                    end
                    local cam = workspace.CurrentCamera
                    local current = getHum()
                    if current and not current.PlatformStand then current.PlatformStand = true end
                    velocity.Velocity = velocity.Velocity:Lerp(moveInput(cam.CFrame) * FlySpeed, math.clamp(dt * 12, 0, 1))
                    gyro.CFrame = cam.CFrame
                end)
                h.connect(Player.CharacterRemoving, function() Features.deactivate("fly") end)
                h.cleanup(hidePad)
                showPad("unfly")
            end)
        end

        addCmd("fly", "fly [speed]", "Fly around (WASD or thumbstick, on-screen UP/DOWN buttons)", function(args)
            local n = tonumber(args[1])
            if args[1] and not n then return fail("'" .. args[1] .. "' is not a number. Usage: fly [speed]") end
            if n then
                if n < 1 or n > 1000 then return fail("fly speed must be between 1 and 1000") end
                FlySpeed = n
            end
            local ok, reason = startFly()
            if ok then success("Fly enabled (speed " .. FlySpeed .. ")") else fail(reason or "Character not found") end
        end)
        addCmd("unfly", "unfly", "Disable flight", function()
            stopFeature("fly", "Fly disabled", "Fly is not on")
        end)
        numeric("flyspeed", "flyspeed <number>", "Set how fast you fly", function(n)
            FlySpeed = n
            success("Fly speed = " .. n)
        end)

        numeric("speed", "speed <number>", "Set how fast you walk", function(n)
            withHum(function(hum)
                applySetting("speed", "Walk speed", hum, "WalkSpeed", n)
                success("WalkSpeed = " .. n)
            end)
        end, {"ws", "walkspeed"})

        numeric("jump", "jump <number>", "Set how high you jump", function(n)
            withHum(function(hum)
                applySetting("jump", "Jump power", hum, "JumpPower", n, function(h) h.set(hum, "UseJumpPower", true) end)
                success("JumpPower = " .. n)
            end)
        end, {"jp", "jumppower"})

        addCmd("noclip", "noclip", "Walk through walls and objects", function()
            enable("noclip", "No-clip", function(h)
                local parts, character, listener = {}, nil, nil
                h.cleanup(function()
                    if listener then listener:Disconnect() end
                end)
                h.stepped(function()
                    local char = Player.Character
                    if not char then return end
                    if char ~= character then
                        character = char
                        if listener then listener:Disconnect() end
                        parts = {}
                        for _, obj in ipairs(char:GetDescendants()) do
                            if obj:IsA("BasePart") then table.insert(parts, obj) end
                        end
                        listener = char.DescendantAdded:Connect(function(obj)
                            if obj:IsA("BasePart") then table.insert(parts, obj) end
                        end)
                    end
                    for _, part in ipairs(parts) do
                        if part.Parent and part.CanCollide then h.set(part, "CanCollide", false) end
                    end
                end)
            end, "Noclip enabled")
        end, {"nc"})
        addCmd("unnoclip", "unnoclip", "Turn off noclip", function()
            stopFeature("noclip", "Noclip disabled", "Noclip is not on")
        end, {"clip"})

        addCmd("infjump", "infjump", "Jump again while in the air", function()
            enable("infjump", "Infinite jump", function(h)
                h.connect(UserInputService.JumpRequest, function()
                    local hum = getHum()
                    if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
                end)
            end, "Infinite jump enabled")
        end, {"ij"})
        addCmd("uninfjump", "uninfjump", "Disable infinite jump", function()
            stopFeature("infjump", "Infinite jump disabled", "Infinite jump is not on")
        end)

        addCmd("fastwalk", "fastwalk [boost]", "Walk faster by moving in tiny steps", function(args)
            local boost = tonumber(args[1]) or 1
            if boost <= 0 or boost > 50 then return fail("fastwalk boost must be between 0 and 50") end
            enable("fastwalk", "Fast walk", function(h)
                h.loop(nil, function(dt)
                    local hum, char = getHum(), Player.Character
                    if hum and char and hum.MoveDirection.Magnitude > 0 then
                        char:TranslateBy(hum.MoveDirection * boost * dt * 10)
                    end
                end)
            end, "Fast walk enabled (boost " .. boost .. ")")
        end, {"tpwalk", "tpw"})
        addCmd("unfastwalk", "unfastwalk", "Turn off fast walk", function()
            stopFeature("fastwalk", "Fast walk disabled", "Fast walk is not on")
        end, {"untpwalk"})

        numeric("lockspeed", "lockspeed <number>", "Keep your walk speed fixed, even if the game changes it", function(n)
            enable("lockspeed", "Locked walk speed", function(h)
                local last
                h.loop(nil, function()
                    local hum = getHum()
                    if not hum then return end
                    if hum ~= last then
                        last = hum
                        h.set(hum, "WalkSpeed", n)
                    elseif hum.WalkSpeed ~= n then
                        hum.WalkSpeed = n
                    end
                end)
            end, "Locked WalkSpeed = " .. n)
        end, {"loopspeed"})
        addCmd("unlockspeed", "unlockspeed", "Let the game control your walk speed again", function()
            stopFeature("lockspeed", "WalkSpeed unlocked", "Walk speed is not locked")
        end, {"unloopspeed"})

        numeric("lockjump", "lockjump <number>", "Keep your jump power fixed, even if the game changes it", function(n)
            enable("lockjump", "Locked jump power", function(h)
                local last
                h.loop(nil, function()
                    local hum = getHum()
                    if not hum then return end
                    if hum ~= last then
                        last = hum
                        h.set(hum, "UseJumpPower", true)
                        h.set(hum, "JumpPower", n)
                    elseif hum.JumpPower ~= n then
                        hum.JumpPower = n
                    end
                end)
            end, "Locked JumpPower = " .. n)
        end, {"loopjump"})
        addCmd("unlockjump", "unlockjump", "Let the game control your jump power again", function()
            stopFeature("lockjump", "JumpPower unlocked", "Jump power is not locked")
        end, {"unloopjump"})

        addCmd("autojump", "autojump", "Keep jumping automatically", function()
            enable("autojump", "Auto jump", function(h)
                h.loop(0.1, function()
                    local hum = getHum()
                    if hum then hum.Jump = true end
                end)
            end, "AutoJump enabled")
        end)
        addCmd("unautojump", "unautojump", "Stop jumping automatically", function()
            stopFeature("autojump", "AutoJump disabled", "AutoJump is not on")
        end)

        addCmd("autowalk", "autowalk", "Walk forward automatically", function()
            enable("autowalk", "Auto walk", function(h)
                h.loop(nil, function()
                    local hum = getHum()
                    if hum then hum:Move(Vector3.new(0, 0, -1), true) end
                end)
                h.cleanup(function()
                    local hum = getHum()
                    if hum then hum:Move(Vector3.zero, true) end
                end)
            end, "AutoWalk enabled")
        end)
        addCmd("unautowalk", "unautowalk", "Stop walking forward automatically", function()
            stopFeature("autowalk", "AutoWalk disabled", "AutoWalk is not on")
        end)

        addCmd("sprint", "sprint [speed]", "Hold Left Shift to run faster", function(args)
            local speed = tonumber(args[1]) or 32
            if speed < 1 or speed > 1000 then return fail("sprint speed must be between 1 and 1000") end
            enable("sprint", "Sprint", function(h)
                local held
                h.connect(UserInputService.InputBegan, function(input, processed)
                    if processed or input.KeyCode ~= Enum.KeyCode.LeftShift then return end
                    local hum = getHum()
                    if hum then
                        held = hum
                        h.set(hum, "WalkSpeed", speed)
                    end
                end)
                h.connect(UserInputService.InputEnded, function(input)
                    if input.KeyCode ~= Enum.KeyCode.LeftShift or not held then return end
                    h.unset(held, "WalkSpeed")
                    held = nil
                end)
                h.connect(Player.CharacterRemoving, function() held = nil end)
            end, "Sprint enabled (" .. speed .. ")")
        end)
        addCmd("unsprint", "unsprint", "Disable sprint", function()
            stopFeature("sprint", "Sprint disabled", "Sprint is not on")
        end)

        addCmd("airwalk", "airwalk", "Walk on an invisible platform that follows you", function()
            enable("airwalk", "Airwalk", function(h)
                if not getRoot() then return false, "Character not found" end
                local platform = h.instance(make("Part", {
                    Size = Vector3.new(7, 2, 7), Transparency = 1, Anchored = true, CanQuery = false, Parent = workspace,
                }))
                h.loop(nil, function()
                    local root = getRoot()
                    if root then platform.CFrame = root.CFrame * CFrame.new(0, -4, 0) end
                end)
            end, "Airwalk enabled")
        end)
        addCmd("unairwalk", "unairwalk", "Disable airwalk", function()
            stopFeature("airwalk", "Airwalk disabled", "Airwalk is not on")
        end)

        addCmd("spin", "spin [speed]", "Spin your character", function(args)
            local speed = tonumber(args[1]) or 10
            if speed < -200 or speed > 200 then return fail("spin speed must be between -200 and 200") end
            enable("spin", "Spin", function(h)
                if not getRoot() then return false, "Character not found" end
                h.character(function(char)
                    local root = char:FindFirstChild("HumanoidRootPart")
                    if root then
                        h.instance(make("BodyAngularVelocity", {
                            Name = "VeloxSpin", MaxTorque = Vector3.new(0, 9e9, 0), AngularVelocity = Vector3.new(0, speed, 0), Parent = root,
                        }))
                    end
                end)
            end, "Spinning")
        end)
        addCmd("unspin", "unspin", "Stop spinning", function()
            stopFeature("spin", "Spin stopped", "You are not spinning")
        end)

        addCmd("moonjump", "moonjump", "Low gravity and higher jumps", function()
            enable("moonjump", "Moon jump", function(h)
                h.set(workspace, "Gravity", 60)
                local hum = getHum()
                if hum then
                    h.set(hum, "UseJumpPower", true)
                    h.set(hum, "JumpPower", 70)
                    h.connect(Player.CharacterRemoving, function() Features.deactivate("moonjump") end)
                end
            end, "Moon jump on (gravity 60, jump 70)")
        end)

        addCmd("resetstats", "resetstats", "Put gravity, walk speed and jump back to normal", function()
            local restored = 0
            for _, key in ipairs({"moonjump", "gravity", "speed", "jump", "lockspeed", "lockjump", "sprint"}) do
                if Features.deactivate(key) then restored += 1 end
            end
            if restored == 0 then info("Gravity, walk speed and jump are already original") else success("Restored " .. restored .. " movement settings") end
        end, {"defaults"})

        addCmd("antivoid", "antivoid", "Save you from falling out of the map", function()
            enable("antivoid", "Anti-void", function(h)
                local safeSpot
                h.loop(0.1, function()
                    local root, hum = getRoot(), getHum()
                    if not (root and hum) then return end
                    local floor = workspace.FallenPartsDestroyHeight
                    if hum.FloorMaterial ~= Enum.Material.Air and root.Position.Y > floor + 100 then
                        safeSpot = root.CFrame
                    elseif safeSpot and root.Position.Y < floor + 60 then
                        root.AssemblyLinearVelocity = Vector3.zero
                        root.CFrame = safeSpot + Vector3.new(0, 3, 0)
                    end
                end)
            end, "Anti-void enabled")
        end)
        addCmd("unantivoid", "unantivoid", "Turn off anti-void", function()
            stopFeature("antivoid", "Anti-void disabled", "Anti-void is not on")
        end)
    end

    category("Character")
    do
        addCmd("reset", "reset", "Reset your character", function()
            withHum(function(hum)
                hum.Health = 0
                success("Character reset")
            end)
        end)

        addCmd("respawn", "respawn", "Respawn at your current position", function()
            withRoot(function(root)
                local cf = root.CFrame
                local hum = getHum()
                local job = Hub.beginJob("respawn")
                local newChar
                local connection = Player.CharacterAdded:Connect(function(char) newChar = char end)
                if hum then hum.Health = 0 end
                local deadline = os.clock() + 12
                while not newChar and os.clock() < deadline and not job.cancelled do task.wait(0.1) end
                connection:Disconnect()
                if job.cancelled then return end
                local newRoot = newChar and newChar:WaitForChild("HumanoidRootPart", 5)
                if newRoot then
                    task.wait(0.1)
                    newRoot.CFrame = cf
                    Hub.endJob(job)
                    success("Respawned")
                else
                    Hub.endJob(job, "failed")
                    fail("Your character did not respawn in time")
                end
            end)
        end)

        addCmd("setspawn", "setspawn", "Always respawn at your current position", function()
            withRoot(function(root)
                local saved = root.CFrame
                enable("spawnpoint", "Custom spawn point", function(h)
                    h.connect(Player.CharacterAdded, function(char)
                        local newRoot = char:WaitForChild("HumanoidRootPart", 5)
                        if newRoot then
                            task.wait(0.1)
                            newRoot.CFrame = saved
                        end
                    end)
                end, "Spawn point saved")
            end)
        end)
        addCmd("unsetspawn", "unsetspawn", "Use the default spawn again", function()
            stopFeature("spawnpoint", "Spawn point cleared", "No spawn point is set")
        end)

        addCmd("heal", "heal", "Restore your health", function()
            withHum(function(hum)
                hum.Health = hum.MaxHealth
                success("Healed")
            end)
        end)

        numeric("hipheight", "hipheight <number>", "Raise or lower your character off the ground", function(n)
            withHum(function(hum)
                applySetting("hipheight", "Hip height", hum, "HipHeight", n)
                success("HipHeight = " .. n)
            end)
        end)

        numeric("scale", "scale <number>", "Resize your character (R15 only)", function(n)
            withHum(function(hum)
                local changed = 0
                local ok, reason = Features.activate("scale", "Character scale", function(h)
                    for _, name in ipairs({"BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale"}) do
                        local value = hum:FindFirstChild(name)
                        if value then
                            h.set(value, "Value", n)
                            changed += 1
                        end
                    end
                    if changed == 0 then return false, "R15 scale values not found" end
                    h.connect(Player.CharacterRemoving, function() Features.deactivate("scale") end)
                end)
                if ok then success("Scale = " .. n) else fail(reason) end
            end)
        end)

        addCmd("sit", "sit", "Make your character sit", function()
            withHum(function(hum)
                hum.Sit = true
                success("Sitting")
            end)
        end)
        addCmd("stand", "stand", "Stand up from a seat", function()
            withHum(function(hum)
                hum.Sit = false
                hum.Jump = true
                success("Standing")
            end)
        end, {"unsit"})

        addCmd("invisible", "invisible", "Make your character invisible (only for you)", function()
            enable("invisible", "Invisible", function(h)
                if not Player.Character then return false, "Character not found" end
                h.character(function(char)
                    for _, part in ipairs(char:GetDescendants()) do
                        if (part:IsA("BasePart") or part:IsA("Decal")) and part.Name ~= "HumanoidRootPart" then
                            h.set(part, "Transparency", 1)
                        end
                    end
                end)
            end, "Invisible (client-side)")
        end, {"invis"})
        addCmd("visible", "visible", "Make your character visible again", function()
            stopFeature("invisible", "Visible", "You are not invisible")
        end, {"vis"})

        addCmd("freeze", "freeze", "Freeze your character in place", function()
            enable("freeze", "Frozen", function(h)
                local char = Player.Character
                if not char then return false, "Character not found" end
                for _, part in ipairs(char:GetDescendants()) do
                    if part:IsA("BasePart") then h.set(part, "Anchored", true) end
                end
                h.connect(Player.CharacterRemoving, function() Features.deactivate("freeze") end)
            end, "Frozen")
        end)
        addCmd("unfreeze", "unfreeze", "Unfreeze your character", function()
            stopFeature("freeze", "Unfrozen", "You are not frozen")
        end, {"thaw"})

        addCmd("god", "god", "Make nearby kill bricks harmless (only for you)", function()
            local changed = 0
            local ok, reason = Features.activate("god", "Kill bricks off", function(h)
                local root = getRoot()
                if not root then return false, "Character not found" end
                for _, part in ipairs(workspace:GetPartBoundsInRadius(root.Position, 12)) do
                    if part.CanTouch and not part:IsDescendantOf(Player.Character) and part ~= workspace.Terrain then
                        if h.set(part, "CanTouch", false) then changed += 1 end
                    end
                end
            end)
            if ok then success("Disabled touch on " .. changed .. " nearby parts") else fail(reason) end
        end)
        addCmd("ungod", "ungod", "Make kill bricks dangerous again", function()
            stopFeature("god", "God disabled", "God is not on")
        end)

        addCmd("norotate", "norotate", "Stop your character from turning by itself", function()
            withHum(function(hum)
                applySetting("autorotate", "Auto-rotate off", hum, "AutoRotate", false)
                success("AutoRotate off")
            end)
        end)
        addCmd("rotate", "rotate", "Let your character turn by itself again", function()
            withHum(function(hum)
                if not Features.deactivate("autorotate") then hum.AutoRotate = true end
                success("AutoRotate on")
            end)
        end)
        addCmd("platformstand", "platformstand", "Make your character go limp", function()
            withHum(function(hum)
                applySetting("platformstand", "Limp character", hum, "PlatformStand", true)
                success("PlatformStand on")
            end)
        end)
        addCmd("unplatformstand", "unplatformstand", "Make your character stand normally again", function()
            withHum(function(hum)
                if not Features.deactivate("platformstand") then hum.PlatformStand = false end
                success("PlatformStand off")
            end)
        end)

        addCmd("noanim", "noanim", "Turn off walking and jumping animations", function()
            local animate = Player.Character and Player.Character:FindFirstChild("Animate")
            if not animate then return fail("Animate script not found") end
            applySetting("animations", "Animations off", animate, "Disabled", true)
            success("Animations disabled")
        end)
        addCmd("anims", "anims", "Turn walking and jumping animations back on", function()
            local animate = Player.Character and Player.Character:FindFirstChild("Animate")
            if not animate then return fail("Animate script not found") end
            if not Features.deactivate("animations") then animate.Disabled = false end
            success("Animations enabled")
        end)

        addCmd("anim", "anim <id>", "Play an animation by ID", function(args)
            local id = args[1]:match("^%d+$")
            if not id then return fail("Usage: anim <animation id>") end
            enable("anim", "Animation " .. id, function(h)
                local hum = getHum()
                if not hum then return false, "Character not found" end
                local animation = h.instance(make("Animation", {AnimationId = "rbxassetid://" .. id}))
                local track = hum:LoadAnimation(animation)
                track:Play()
                h.cleanup(function() track:Stop() end)
            end, "Playing animation " .. id)
        end)
        addCmd("stopanim", "stopanim", "Stop all playing animations", function()
            Features.deactivate("anim")
            local hum = getHum()
            if hum then
                for _, track in ipairs(hum:GetPlayingAnimationTracks()) do track:Stop() end
            end
            success("Animations stopped")
        end)
    end

    category("Teleport")
    do
        local Waypoints = {}

        addCmd("goto", "goto <player>", "Teleport to a player", function(args)
            local target = needPlayer(args)
            if not target then return end
            local root, targetRoot = getRoot(), rootOf(target)
            if not (root and targetRoot) then return fail("Character missing") end
            remember()
            root.CFrame = targetRoot.CFrame * CFrame.new(0, 0, 3)
            success("Teleported to " .. target.Name)
        end, {"to", "tp"})

        addCmd("gotopos", "gotopos <x> <y> <z>", "Teleport to exact coordinates", function(args)
            local x, y, z = tonumber(args[1]), tonumber(args[2]), tonumber(args[3])
            if not (x and y and z) then return fail("Usage: gotopos <x> <y> <z>") end
            withRoot(function(root)
                remember()
                root.CFrame = CFrame.new(x, y, z)
                success("Teleported")
            end)
        end, {"tpto", "tppos"})

        addCmd("lookat", "lookat <player>", "Face a player", function(args)
            local target = needPlayer(args)
            if not target then return end
            local root, targetRoot = getRoot(), rootOf(target)
            if not (root and targetRoot) then return fail("Character missing") end
            root.CFrame = CFrame.lookAt(root.Position, Vector3.new(targetRoot.Position.X, root.Position.Y, targetRoot.Position.Z))
            success("Facing " .. target.Name)
        end)

        addCmd("position", "position", "Show and copy your current coordinates", function()
            withRoot(function(root)
                local p = root.Position
                local str = string.format("%.1f, %.1f, %.1f", p.X, p.Y, p.Z)
                info("Position: " .. str)
                if copy(str) then muted("Copied to clipboard") end
            end)
        end, {"pos"})

        addCmd("distance", "distance <player>", "Distance to a player", function(args)
            local target = needPlayer(args)
            if not target then return end
            local root, targetRoot = getRoot(), rootOf(target)
            if not (root and targetRoot) then return fail("Character missing") end
            success(string.format("%s is %.0f studs away", target.Name, (root.Position - targetRoot.Position).Magnitude))
        end, {"dist"})

        addCmd("savewaypoint", "savewaypoint <name>", "Save your current spot as a waypoint", function(args)
            if not args[1] then return fail("Usage: savewaypoint <name>") end
            withRoot(function(root)
                Waypoints[args[1]:lower()] = root.CFrame
                success("Waypoint '" .. args[1] .. "' saved")
            end)
        end, {"setwp"})

        addCmd("gotowaypoint", "gotowaypoint <name>", "Teleport to a saved waypoint", function(args)
            local cf = args[1] and Waypoints[args[1]:lower()]
            if not cf then return fail("Waypoint not found") end
            withRoot(function(root)
                remember()
                root.CFrame = cf
                success("Teleported to '" .. args[1] .. "'")
            end)
        end, {"gowp"})

        addCmd("deletewaypoint", "deletewaypoint <name>", "Delete one saved waypoint", function(args)
            if not (args[1] and Waypoints[args[1]:lower()]) then return fail("Waypoint not found") end
            Waypoints[args[1]:lower()] = nil
            success("Waypoint deleted")
        end, {"delwp"})

        addCmd("clearwaypoints", "clearwaypoints", "Delete all saved waypoints", function()
            Waypoints = {}
            success("Waypoints cleared")
        end, {"clearwps"})

        addCmd("waypoints", "waypoints", "List your saved waypoints", function()
            local any = false
            for name, cf in pairs(Waypoints) do
                any = true
                log(string.format("%s  (%.0f, %.0f, %.0f)", name, cf.X, cf.Y, cf.Z))
            end
            if not any then info("No waypoints saved") end
        end, {"wps"})

        addCmd("back", "back", "Return to where you were before your last teleport", function()
            if not LastSpot then return fail("No earlier position saved yet") end
            withRoot(function(root)
                local current = root.CFrame
                root.CFrame = LastSpot
                LastSpot = current
                success("Teleported back")
            end)
        end)

        numeric("up", "up <studs>", "Teleport straight up", function(n)
            withRoot(function(root)
                remember()
                root.CFrame = root.CFrame + Vector3.new(0, n, 0)
                success("Moved up " .. n .. " studs")
            end)
        end)

        numeric("down", "down <studs>", "Teleport straight down", function(n)
            withRoot(function(root)
                remember()
                root.CFrame = root.CFrame + Vector3.new(0, -n, 0)
                success("Moved down " .. n .. " studs")
            end)
        end)

        numeric("forward", "forward <studs>", "Teleport forward in the direction you face", function(n)
            withRoot(function(root)
                remember()
                root.CFrame = root.CFrame * CFrame.new(0, 0, -n)
                success("Moved forward " .. n .. " studs")
            end)
        end)

        addCmd("tospawn", "tospawn", "Teleport to the game's spawn point", function()
            local spawnPoint
            for _, obj in ipairs(workspace:GetDescendants()) do
                if obj:IsA("SpawnLocation") and obj.Enabled then
                    spawnPoint = obj
                    break
                end
            end
            if not spawnPoint then return fail("No spawn point found") end
            withRoot(function(root)
                remember()
                root.CFrame = spawnPoint.CFrame + Vector3.new(0, 4, 0)
                success("Teleported to the spawn point")
            end)
        end, {"spawn"})

        addCmd("tprandom", "tprandom", "Teleport to a random player", function()
            local list = otherRoots()
            if #list == 0 then return fail("No other players found") end
            local pick = list[math.random(#list)]
            withRoot(function(root)
                remember()
                root.CFrame = pick.root.CFrame * CFrame.new(0, 0, 3)
                success("Teleported to " .. pick.player.Name)
            end)
        end, {"randomtp"})

        addCmd("gotonearest", "gotonearest", "Teleport to the closest player", function()
            withRoot(function(root)
                local best, bestDistance
                for _, entry in ipairs(otherRoots()) do
                    local distance = (entry.root.Position - root.Position).Magnitude
                    if not bestDistance or distance < bestDistance then
                        best, bestDistance = entry, distance
                    end
                end
                if not best then return fail("No other players found") end
                remember()
                root.CFrame = best.root.CFrame * CFrame.new(0, 0, 3)
                success("Teleported to " .. best.player.Name)
            end)
        end)

        addCmd("follow", "follow <player>", "Walk after a player", function(args)
            local target = needPlayer(args)
            if not target then return end
            startLoop("follow", 0.2, function()
                local hum, targetRoot = getHum(), rootOf(target)
                if hum and targetRoot then hum:MoveTo(targetRoot.Position) end
            end)
            success("Following " .. target.Name)
        end)

        addCmd("unfollow", "unfollow", "Stop following", function()
            stopLoop("follow")
            success("Stopped following")
        end)

        addCmd("visit", "visit <player> [seconds]", "Teleport to a player and come back after a delay", function(args)
            local target = needPlayer(args)
            if not target then return end
            local seconds = tonumber(args[2]) or 1
            if seconds < 0 or seconds > 600 then return fail("visit delay must be between 0 and 600 seconds") end
            local root, targetRoot = getRoot(), rootOf(target)
            if not (root and targetRoot) then return fail("Character missing") end
            local home = root.CFrame
            local job = Hub.beginJob("visit " .. target.Name, function()
                local current = getRoot()
                if current then current.CFrame = home end
            end)
            root.CFrame = targetRoot.CFrame
            success("Visiting " .. target.Name .. " for " .. seconds .. "s")
            local deadline = os.clock() + seconds
            while os.clock() < deadline do
                if job.cancelled then return end
                task.wait(math.min(0.1, math.max(deadline - os.clock(), 0.01)))
            end
            local current = getRoot()
            if current then current.CFrame = home end
            Hub.endJob(job)
            success("Returned")
        end, {"tt"})

        addCmd("clicktp", "clicktp", "Get a tool that teleports you where you click", function()
            enable("clicktp", "Click teleport tool", function(h)
                local tool = h.instance(make("Tool", {Name = "ClickTP", RequiresHandle = false, Parent = Player.Backpack}))
                h.connect(tool.Activated, function()
                    local root, mouse = getRoot(), Player:GetMouse()
                    if root and mouse.Hit then
                        remember()
                        root.CFrame = CFrame.new(mouse.Hit.Position + Vector3.new(0, 3, 0))
                    end
                end)
            end, "ClickTP tool added to your backpack")
        end, {"ctp"})
        addCmd("unclicktp", "unclicktp", "Remove the click teleport tool", function()
            stopFeature("clicktp", "ClickTP tool removed", "You do not have the ClickTP tool")
        end)
    end

    category("Camera & Screen")
    do
        local spectateIndex = 0

        local function watch(target)
            local hum = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
            if not hum then return false, "Character missing" end
            return Features.activate("spectate", "Spectating " .. target.Name, function(h)
                h.set(workspace.CurrentCamera, "CameraSubject", hum)
                h.connect(Players.PlayerRemoving, function(leaving)
                    if leaving == target then Features.deactivate("spectate") end
                end)
            end)
        end

        addCmd("spectate", "spectate <player>", "Watch another player's view", function(args)
            local target = needPlayer(args)
            if not target then return end
            local ok, reason = watch(target)
            if ok then success("Viewing " .. target.Name) else fail(reason) end
        end, {"view"})
        addCmd("unspectate", "unspectate", "Go back to your own view", function()
            stopFeature("spectate", "Camera restored", "You are not spectating anyone")
        end, {"unview"})

        local function cycleSpectate(step)
            local list = {}
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= Player and p.Character and p.Character:FindFirstChildOfClass("Humanoid") then table.insert(list, p) end
            end
            if #list == 0 then return fail("No other players to watch") end
            spectateIndex = ((spectateIndex - 1 + step) % #list) + 1
            local target = list[spectateIndex]
            local ok, reason = watch(target)
            if ok then success("Watching " .. target.Name .. " (" .. spectateIndex .. "/" .. #list .. ")") else fail(reason) end
        end
        addCmd("spectatenext", "spectatenext", "Watch the next player in the server", function() cycleSpectate(1) end, {"snext"})
        addCmd("spectateprev", "spectateprev", "Watch the previous player in the server", function() cycleSpectate(-1) end, {"sprev"})

        numeric("fov", "fov <number>", "Set the camera field of view (lens zoom)", function(n)
            applySetting("fov", "Field of view", workspace.CurrentCamera, "FieldOfView", n)
            success("FOV = " .. n)
        end)
        numeric("zoom", "zoom <number>", "Set how far you can zoom the camera out", function(n)
            applySetting("zoom", "Max zoom distance", Player, "CameraMaxZoomDistance", n)
            success("Max zoom = " .. n)
        end)
        addCmd("firstperson", "firstperson", "Lock first-person view", function()
            applySetting("cameramode", "Camera mode", Player, "CameraMode", Enum.CameraMode.LockFirstPerson)
            success("First person")
        end)
        addCmd("thirdperson", "thirdperson", "Return to the normal camera", function()
            applySetting("cameramode", "Camera mode", Player, "CameraMode", Enum.CameraMode.Classic)
            success("Third person")
        end)
        addCmd("fixcamera", "fixcamera", "Fix a stuck or broken camera", function()
            Features.deactivate("freecam")
            Features.deactivate("spectate")
            Features.deactivate("cameramode")
            local cam = workspace.CurrentCamera
            cam.CameraType = Enum.CameraType.Custom
            local hum = getHum()
            if hum then cam.CameraSubject = hum end
            Player.CameraMinZoomDistance = 0.5
            Player.CameraMaxZoomDistance = 300
            success("Camera fixed")
        end, {"fixcam"})

        addCmd("freecam", "freecam", "Detach the camera (move like fly, right mouse or drag to look)", function()
            enable("freecam", "Free camera", function(h)
                local cam = workspace.CurrentCamera
                local root = getRoot()
                local pitch, yaw = cam.CFrame:ToOrientation()
                local position = cam.CFrame.Position
                local behavior = UserInputService.MouseBehavior
                h.set(cam, "CameraType", Enum.CameraType.Scriptable)
                if root then h.set(root, "Anchored", true) end
                h.render(function(dt)
                    if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
                        UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
                        local delta = UserInputService:GetMouseDelta()
                        yaw -= delta.X * 0.004
                        pitch = math.clamp(pitch - delta.Y * 0.004, -1.5, 1.5)
                    else
                        UserInputService.MouseBehavior = behavior
                    end
                    local look = CFrame.fromOrientation(pitch, yaw, 0)
                    local dir = moveInput(look)
                    if dir.Magnitude > 0 then
                        position += dir * (keyDown(Enum.KeyCode.LeftShift) and 120 or 40) * dt
                    end
                    cam.CFrame = CFrame.new(position) * look.Rotation
                end)
                h.connect(UserInputService.InputChanged, function(input, processed)
                    if processed or input.UserInputType ~= Enum.UserInputType.Touch then return end
                    yaw -= input.Delta.X * 0.005
                    pitch = math.clamp(pitch - input.Delta.Y * 0.005, -1.5, 1.5)
                end)
                h.cleanup(function()
                    UserInputService.MouseBehavior = behavior
                    hidePad()
                end)
                showPad("unfreecam")
            end, "Freecam enabled")
        end, {"fc"})
        addCmd("unfreecam", "unfreecam", "Return the camera to your character", function()
            stopFeature("freecam", "Freecam disabled", "Freecam is not on")
        end, {"unfc"})

        addCmd("hideui", "hideui", "Hide the game's own interface", function()
            local hidden = 0
            local ok, reason = Features.activate("hideui", "Game interface hidden", function(h)
                for _, gui in ipairs(Player.PlayerGui:GetChildren()) do
                    if gui:IsA("ScreenGui") and gui ~= Gui and gui.Enabled then
                        h.set(gui, "Enabled", false)
                        hidden += 1
                    end
                end
            end)
            if ok then success("Hid " .. hidden .. " game interfaces") else fail(reason) end
        end, {"hidegui"})
        addCmd("showui", "showui", "Bring the game's interface back", function()
            stopFeature("hideui", "Game interface restored", "The game interface is not hidden")
        end, {"showgui"})

        addCmd("crosshair", "crosshair [size]", "Show a crosshair in the middle of the screen", function(args)
            local size = tonumber(args[1]) or 10
            if size < 4 or size > 40 then return fail("crosshair size must be between 4 and 40") end
            enable("crosshair", "Crosshair", function(h)
                local gap = 4
                local frame = h.instance(make("Frame", {
                    Name = "Crosshair", Size = UDim2.fromOffset(1, 1), AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Parent = Gui,
                }))
                local function bar(width, height, x, y)
                    make("Frame", {
                        Size = UDim2.fromOffset(width, height), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y),
                        BackgroundColor3 = gray(255), BorderSizePixel = 0, Parent = frame,
                    }, {stroke(gray(0), 1)})
                end
                local offset = gap + size / 2
                bar(2, size, 0, -offset)
                bar(2, size, 0, offset)
                bar(size, 2, -offset, 0)
                bar(size, 2, offset, 0)
            end, "Crosshair shown")
        end)
        addCmd("uncrosshair", "uncrosshair", "Hide the crosshair", function()
            stopFeature("crosshair", "Crosshair hidden", "The crosshair is not shown")
        end)

        addCmd("hud", "hud", "Show FPS, ping and your coordinates on screen", function()
            enable("hud", "On-screen info", function(h)
                local frame = h.instance(make("Frame", {
                    Name = "Hud", Size = UDim2.fromOffset(176, 74), Position = UDim2.fromOffset(12, 64), BackgroundColor3 = T.Panel,
                    BackgroundTransparency = 0.2, BorderSizePixel = 0, Parent = Gui,
                }, {corner(4), stroke(T.LineStrong, 1)}))
                local label = text(frame, "", UDim2.fromOffset(10, 6), UDim2.new(1, -20, 1, -12), 12, T.Text, Enum.Font.Code, {
                    TextYAlignment = Enum.TextYAlignment.Top,
                })
                local function refresh()
                    local root = getRoot()
                    local position = root and root.Position or Vector3.zero
                    label.Text = string.format(
                        "FPS      %.0f\nPING     %s\nPOS      %.0f, %.0f, %.0f\nPLAYERS  %d",
                        Hub.Fps, Hub.Ping, position.X, position.Y, position.Z, #Players:GetPlayers()
                    )
                end
                refresh()
                h.every(refresh)
            end, "HUD shown")
        end)
        addCmd("unhud", "unhud", "Hide the on-screen info", function()
            stopFeature("hud", "HUD hidden", "The HUD is not shown")
        end)
    end

    category("World")
    do
        addCmd("fullbright", "fullbright", "Remove darkness and fog", function()
            enable("fullbright", "Full brightness", function(h)
                h.set(Lighting, "Brightness", 2)
                h.set(Lighting, "ClockTime", 14)
                h.set(Lighting, "FogEnd", 1e6)
                h.set(Lighting, "GlobalShadows", false)
                h.set(Lighting, "Ambient", gray(180))
            end, "Fullbright enabled")
        end, {"fb"})
        addCmd("unfullbright", "unfullbright", "Bring the normal lighting back", function()
            stopFeature("fullbright", "Lighting restored", "Fullbright is not on")
        end, {"unfb"})

        numeric("gravity", "gravity <number>", "Set workspace gravity", function(n)
            applySetting("gravity", "Gravity", workspace, "Gravity", n)
            success("Gravity = " .. n)
        end)
        numeric("time", "time <0-24>", "Set the time of day", function(n)
            applySetting("time", "Time of day", Lighting, "ClockTime", n)
            success("ClockTime = " .. n)
        end)
        addCmd("day", "day", "Set the time to day", function()
            applySetting("time", "Time of day", Lighting, "ClockTime", 14)
            success("It is day")
        end)
        addCmd("night", "night", "Set the time to night", function()
            applySetting("time", "Time of day", Lighting, "ClockTime", 0)
            success("It is night")
        end)
        numeric("brightness", "brightness <number>", "Set lighting brightness", function(n)
            applySetting("brightness", "Brightness", Lighting, "Brightness", n)
            success("Brightness = " .. n)
        end)
        addCmd("nofog", "nofog", "Remove fog", function()
            enable("fog", "Fog removed", function(h)
                h.set(Lighting, "FogStart", 1e9)
                h.set(Lighting, "FogEnd", 1e9)
            end, "Fog removed")
        end)
        addCmd("noshadows", "noshadows", "Disable global shadows", function()
            applySetting("shadows", "Shadows", Lighting, "GlobalShadows", false)
            success("Shadows off")
        end)
        addCmd("shadows", "shadows", "Enable global shadows", function()
            applySetting("shadows", "Shadows", Lighting, "GlobalShadows", true)
            success("Shadows on")
        end)

        addCmd("xray", "xray", "See through walls (client-side)", function()
            local job = Hub.beginJob("x-ray scan")
            local parts = Hub.scan("BasePart", job)
            if job.cancelled then return end
            local count = 0
            local ok, reason = Features.activate("xray", "See-through walls", function(h)
                local processed = 0
                for _, part in ipairs(parts) do
                    if not h.alive() or job.cancelled then return false, "cancelled" end
                    if part.Parent and not isProtected(part) then
                        h.set(part, "LocalTransparencyModifier", 0.7)
                        count += 1
                    end
                    processed += 1
                    if processed % 1500 == 0 then task.wait() end
                end
            end)
            Hub.endJob(job, ok and "done" or "cancelled")
            if ok then success("X-ray on (" .. count .. " parts)") elseif reason ~= "cancelled" then fail(reason or "X-ray failed") end
        end)
        addCmd("unxray", "unxray", "Disable x-ray", function()
            stopFeature("xray", "X-ray off", "X-ray is not on")
        end)

        addCmd("unlockparts", "unlockparts", "Unlock every locked part in the map", function()
            local job = Hub.beginJob("unlock scan")
            local parts = Hub.scan("BasePart", job)
            if job.cancelled then return end
            local count = 0
            local ok, reason = Features.activate("unlockparts", "Parts unlocked", function(h)
                for _, part in ipairs(parts) do
                    if not h.alive() or job.cancelled then return false, "cancelled" end
                    if part.Parent and part.Locked and part ~= workspace.Terrain then
                        h.set(part, "Locked", false)
                        count += 1
                    end
                end
            end)
            Hub.endJob(job, ok and "done" or "cancelled")
            if ok then success("Unlocked " .. count .. " parts") elseif reason ~= "cancelled" then fail(reason or "Unlock failed") end
        end, {"unlock"})

        addCmd("delete", "delete <name>", "Remove objects with this name (only you see the change)", function(args)
            local name = table.concat(args, " "):lower()
            local job = Hub.beginJob("delete " .. name)
            local count, visited = 0, 0
            for _, obj in ipairs(workspace:GetDescendants()) do
                if job.cancelled then break end
                if obj.Name:lower() == name and not isProtected(obj) then
                    pcall(function() obj:Destroy() end)
                    count += 1
                end
                visited += 1
                if visited % 3000 == 0 then task.wait() end
            end
            Hub.clearScan()
            Hub.endJob(job)
            success("Deleted " .. count .. " objects")
        end)
        addCmd("deleteclass", "deleteclass <ClassName>", "Remove every object of a type, e.g. Decal", function(args)
            local valid = pcall(function() return game:IsA(args[1]) end)
            if not valid then return fail("Unknown class name: " .. args[1]) end
            local job = Hub.beginJob("delete " .. args[1])
            local list = Hub.scan(args[1], job)
            local count = 0
            for index, obj in ipairs(list) do
                if job.cancelled then break end
                if obj.Parent and not isProtected(obj) then
                    pcall(function() obj:Destroy() end)
                    count += 1
                end
                if index % 1000 == 0 then task.wait() end
            end
            Hub.clearScan()
            Hub.endJob(job)
            success("Deleted " .. count .. " objects")
        end, {"delclass"})
        addCmd("countparts", "countparts", "Count the parts in the map", function()
            local parts = #Hub.scan("BasePart")
            success(parts .. " parts / " .. #workspace:GetDescendants() .. " objects")
        end, {"partcount"})

        numeric("ambient", "ambient <0-255>", "Set how bright the shadows are", function(n)
            Features.activate("ambient", "Ambient light", function(h)
                h.set(Lighting, "Ambient", gray(n))
                h.set(Lighting, "OutdoorAmbient", gray(n))
            end)
            success("Ambient light = " .. n)
        end)
        numeric("exposure", "exposure <number>", "Set the lighting exposure", function(n)
            applySetting("exposure", "Exposure", Lighting, "ExposureCompensation", n)
            success("Exposure = " .. n)
        end)

        addCmd("noeffects", "noeffects", "Turn off blur, bloom and other screen effects", function()
            local count = 0
            local ok, reason = Features.activate("effects", "Screen effects off", function(h)
                for _, container in ipairs({Lighting, workspace.CurrentCamera}) do
                    for _, obj in ipairs(container:GetChildren()) do
                        if obj:IsA("PostEffect") and obj.Enabled then
                            h.set(obj, "Enabled", false)
                            count += 1
                        end
                    end
                end
                if count == 0 then return false, "No screen effects found" end
            end)
            if ok then success("Turned off " .. count .. " screen effects") else info(reason) end
        end)
        addCmd("effects", "effects", "Turn the screen effects back on", function()
            stopFeature("effects", "Screen effects restored", "Screen effects are not turned off")
        end)

        addCmd("freezetime", "freezetime [0-24]", "Keep the time of day fixed", function(args)
            local hour = tonumber(args[1]) or Lighting.ClockTime
            if hour < 0 or hour > 24 then return fail("freezetime must be between 0 and 24") end
            enable("freezetime", "Time frozen", function(h)
                h.set(Lighting, "ClockTime", hour)
                h.loop(nil, function()
                    if Lighting.ClockTime ~= hour then Lighting.ClockTime = hour end
                end)
            end, string.format("Time frozen at %.1f", hour))
        end)
        addCmd("unfreezetime", "unfreezetime", "Let the time of day move again", function()
            stopFeature("freezetime", "Time is moving again", "Time is not frozen")
        end)
    end

    category("ESP & Highlights")
    do
        addCmd("esp", "esp", "See players through walls (outline and name)", function()
            enable("esp", "Player ESP", function(h)
                local function decorate(p, char)
                    local head = char:WaitForChild("Head", 5)
                    if not head or not h.alive() or not char.Parent then return end
                    h.instance(make("Highlight", {FillTransparency = 0.75, FillColor = gray(235), OutlineColor = gray(255), Parent = char}))
                    local board = h.instance(make("BillboardGui", {
                        Size = UDim2.fromOffset(110, 26), StudsOffset = Vector3.new(0, 2.5, 0), AlwaysOnTop = true, Adornee = head, Parent = head,
                    }))
                    text(board, p.DisplayName, UDim2.new(), UDim2.fromScale(1, 1), 14, gray(255), Enum.Font.GothamBold, {
                        TextScaled = true, TextStrokeTransparency = 0.4, TextStrokeColor3 = gray(0), TextXAlignment = Enum.TextXAlignment.Center,
                    })
                end
                local function track(p)
                    if p == Player then return end
                    if p.Character then task.spawn(decorate, p, p.Character) end
                    h.connect(p.CharacterAdded, function(char) decorate(p, char) end)
                end
                for _, p in ipairs(Players:GetPlayers()) do track(p) end
                h.connect(Players.PlayerAdded, track)
            end, "ESP enabled")
        end)
        addCmd("unesp", "unesp", "Disable ESP", function()
            stopFeature("esp", "ESP disabled", "ESP is not on")
        end)

        local function highlightFeature(key, label, className, targetOf)
            local job = Hub.beginJob(label .. " scan")
            local list = Hub.scan(className, job)
            if job.cancelled then return end
            local made = 0
            local ok, reason = Features.activate(key, label, function(h)
                for _, obj in ipairs(list) do
                    if not h.alive() then return false, "cancelled" end
                    local target = targetOf(obj)
                    if target and target.Parent and not target:FindFirstChild("VeloxHL") then
                        h.instance(make("Highlight", {
                            Name = "VeloxHL", FillColor = gray(235), OutlineColor = gray(255), FillTransparency = 0.7, Parent = target,
                        }))
                        made += 1
                        if made >= 200 then break end
                    end
                end
            end)
            Hub.endJob(job, ok and "done" or "cancelled")
            if ok then
                success("Highlighted " .. made .. (made >= 200 and " (limit reached)" or ""))
            elseif reason ~= "cancelled" then
                fail(reason or "Highlight failed")
            end
        end

        local function parentOf(obj)
            local target = obj.Parent
            if target and target:IsA("Attachment") then target = target.Parent end
            return target
        end

        addCmd("espclick", "espclick", "Highlight everything you can click", function()
            highlightFeature("espclick", "Click highlights", "ClickDetector", parentOf)
        end, {"cdesp"})
        addCmd("unespclick", "unespclick", "Remove the click highlights", function()
            stopFeature("espclick", "Click highlights removed", "Click highlights are not on")
        end, {"uncdesp"})
        addCmd("espprompt", "espprompt", "Highlight interaction prompts (the press-E things)", function()
            highlightFeature("espprompt", "Prompt highlights", "ProximityPrompt", parentOf)
        end, {"ppesp"})
        addCmd("unespprompt", "unespprompt", "Remove the prompt highlights", function()
            stopFeature("espprompt", "Prompt highlights removed", "Prompt highlights are not on")
        end, {"unppesp"})
        addCmd("esptouch", "esptouch", "Highlight parts that react when touched", function()
            highlightFeature("esptouch", "Touch highlights", "TouchTransmitter", parentOf)
        end, {"tiesp"})
        addCmd("unesptouch", "unesptouch", "Remove the touch highlights", function()
            stopFeature("esptouch", "Touch highlights removed", "Touch highlights are not on")
        end, {"untiesp"})

        addCmd("espobject", "espobject <name>", "Highlight every object with this name", function(args)
            local name = table.concat(args, " "):lower()
            local job = Hub.beginJob("highlight " .. name)
            local made = 0
            local ok, reason = Features.activate("espobject:" .. name, "Highlight: " .. name, function(h)
                local visited = 0
                for _, obj in ipairs(workspace:GetDescendants()) do
                    if job.cancelled or not h.alive() then return false, "cancelled" end
                    if obj.Name:lower() == name and (obj:IsA("BasePart") or obj:IsA("Model")) and not obj:FindFirstChild("VeloxHL") then
                        h.instance(make("Highlight", {
                            Name = "VeloxHL", FillColor = gray(235), OutlineColor = gray(255), FillTransparency = 0.7, Parent = obj,
                        }))
                        made += 1
                        if made >= 200 then break end
                    end
                    visited += 1
                    if visited % 3000 == 0 then task.wait() end
                end
                if made == 0 then return false, "No objects named '" .. name .. "' found" end
            end)
            Hub.endJob(job, ok and "done" or "cancelled")
            if ok then success("Highlighted " .. made .. " objects") elseif reason ~= "cancelled" then fail(reason) end
        end, {"partesp"})

        addCmd("clearhighlights", "clearhighlights", "Remove every highlight added by Velox Hub", function()
            local removed = 0
            for _, key in ipairs(Features.Order) do
                if key == "espclick" or key == "espprompt" or key == "esptouch" or key:sub(1, 10) == "espobject:" then
                    if Features.deactivate(key) then removed += 1 end
                end
            end
            success("Removed " .. removed .. " highlight sets")
        end, {"unpartesp"})
    end

    category("Tools & Interaction")
    do
        local function backpackTools()
            local list = {}
            for _, tool in ipairs(Player.Backpack:GetChildren()) do
                if tool:IsA("Tool") then table.insert(list, tool) end
            end
            return list
        end

        local function fireAll(name, className, available, action, noun)
            if not available then return fail("Executor does not support " .. name) end
            local job = Hub.beginJob(name)
            local list = Hub.scan(className, job)
            local count = 0
            for index, obj in ipairs(list) do
                if job.cancelled then break end
                if obj.Parent and action(obj) then count += 1 end
                if index % 100 == 0 then task.wait() end
            end
            Hub.endJob(job)
            if job.cancelled then info(name .. " cancelled after " .. count) else success(noun:format(count)) end
        end

        addCmd("clickall", "clickall", "Click every clickable object in the map", function()
            fireAll("fireclickdetector", "ClickDetector", fireclickdetector, function(obj) return (pcall(fireclickdetector, obj)) end, "Clicked %d click detectors")
        end, {"fcd"})
        addCmd("promptall", "promptall", "Trigger every interaction prompt in the map", function()
            fireAll("fireproximityprompt", "ProximityPrompt", fireproximityprompt, function(obj) return (pcall(fireproximityprompt, obj)) end, "Triggered %d proximity prompts")
        end, {"fpp"})
        addCmd("touchall", "touchall", "Touch every touch-sensitive part in the map", function()
            local root = getRoot()
            if not root then return fail("Character not found") end
            fireAll("firetouchinterest", "TouchTransmitter", firetouchinterest, function(obj)
                if not obj.Parent:IsA("BasePart") then return false end
                return (pcall(function()
                    firetouchinterest(root, obj.Parent, 0)
                    firetouchinterest(root, obj.Parent, 1)
                end))
            end, "Touched %d touch interests")
        end, {"fti"})

        addCmd("clickdelete", "clickdelete", "Get a tool that removes whatever you click (only you see it)", function()
            enable("clickdelete", "ClickDelete tool", function(h)
                local tool = h.instance(make("Tool", {Name = "ClickDelete", RequiresHandle = false, Parent = Player.Backpack}))
                h.connect(tool.Activated, function()
                    local target = Player:GetMouse().Target
                    if target and not isProtected(target) then target:Destroy() end
                end)
            end, "ClickDelete tool added to your backpack")
        end, {"clickdel"})
        addCmd("unclickdelete", "unclickdelete", "Remove the click delete tool", function()
            stopFeature("clickdelete", "ClickDelete tool removed", "You do not have the ClickDelete tool")
        end)

        addCmd("tools", "tools", "List the tools in your backpack", function()
            local list = backpackTools()
            if #list == 0 then return info("No tools in your backpack") end
            for _, tool in ipairs(list) do log(tool.Name) end
        end)
        addCmd("equiptools", "equiptools", "Equip every tool", function()
            withHum(function(hum)
                for _, tool in ipairs(backpackTools()) do hum:EquipTool(tool) end
                success("Tools equipped")
            end)
        end)
        addCmd("unequiptools", "unequiptools", "Unequip your tools", function()
            withHum(function(hum)
                hum:UnequipTools()
                success("Tools unequipped")
            end)
        end)
        addCmd("droptools", "droptools", "Drop every tool in your backpack", function()
            local char = Player.Character
            if not char then return fail("Character not found") end
            for _, tool in ipairs(backpackTools()) do tool.Parent = char end
            task.wait()
            for _, tool in ipairs(char:GetChildren()) do
                if tool:IsA("Tool") then tool.Parent = workspace end
            end
            success("Tools dropped")
        end)
        addCmd("grabtools", "grabtools", "Pick up every dropped tool", function()
            withHum(function(hum)
                for _, tool in ipairs(workspace:GetChildren()) do
                    if tool:IsA("Tool") then hum:EquipTool(tool) end
                end
                success("Grabbed dropped tools")
            end)
        end)
        addCmd("usetools", "usetools", "Equip and use all your tools at once", function()
            local char = Player.Character
            if not char then return fail("Character not found") end
            for _, tool in ipairs(backpackTools()) do
                tool.Parent = char
                tool:Activate()
            end
            success("Activated all tools")
        end, {"aat"})
        addCmd("deletetools", "deletetools", "Delete your tools (client-side)", function()
            local list = backpackTools()
            for _, tool in ipairs(list) do tool:Destroy() end
            success("Deleted " .. #list .. " tools")
        end)
        addCmd("clonetools", "clonetools", "Clone your tools (client-side)", function()
            local list = backpackTools()
            for _, tool in ipairs(list) do tool:Clone().Parent = Player.Backpack end
            success("Cloned " .. #list .. " tools")
        end)

        addCmd("autoclick", "autoclick [cps]", "Click automatically (needs mouse1click)", function(args)
            if not mouse1click then return fail("Executor does not support mouse1click") end
            local cps = math.clamp(tonumber(args[1]) or 10, 1, 50)
            enable("autoclick", "Auto click", function(h)
                h.loop(1 / cps, function() mouse1click() end)
            end, "AutoClick enabled (" .. cps .. " CPS)")
        end)
        addCmd("unautoclick", "unautoclick", "Disable AutoClick", function()
            stopFeature("autoclick", "AutoClick disabled", "AutoClick is not on")
        end)
    end

    category("Players")
    do
        addCmd("players", "players", "List all players in the server", function()
            for _, p in ipairs(Players:GetPlayers()) do
                log(p.Name .. " (" .. p.DisplayName .. ")")
            end
        end, {"plrs"})

        addCmd("playerinfo", "playerinfo <player>", "Show details about a player", function(args)
            local target = needPlayer(args)
            if not target then return end
            info(target.Name)
            log("Display name : " .. target.DisplayName)
            log("User ID      : " .. target.UserId)
            log("Account age  : " .. target.AccountAge .. " days")
            log("Team         : " .. tostring(target.Team))
            local root, targetRoot = getRoot(), rootOf(target)
            if root and targetRoot then
                log(string.format("Distance     : %.0f studs", (root.Position - targetRoot.Position).Magnitude))
            end
        end, {"whois"})

        addCmd("userid", "userid <player>", "Show and copy a player's user ID", function(args)
            local target = needPlayer(args)
            if not target then return end
            success(target.Name .. " = " .. target.UserId)
            copy(target.UserId)
        end, {"uid"})

        addCmd("friends", "friends", "List your friends in this server", function()
            local count = 0
            for _, p in ipairs(Players:GetPlayers()) do
                local ok, isFriend = pcall(function() return p ~= Player and p:IsFriendsWith(Player.UserId) end)
                if ok and isFriend then
                    count += 1
                    log(p.Name .. " (" .. p.DisplayName .. ")")
                end
            end
            if count == 0 then info("No friends in this server") end
        end)

        addCmd("teams", "teams", "List the game's teams", function()
            local list = game:GetService("Teams"):GetTeams()
            if #list == 0 then return info("This game has no teams") end
            for _, team in ipairs(list) do log(team.Name .. " (" .. #team:GetPlayers() .. ")") end
        end)

        addCmd("nearby", "nearby [radius]", "List players close to you (default 100 studs)", function(args)
            local radius = tonumber(args[1]) or 100
            withRoot(function(root)
                local found = {}
                for _, entry in ipairs(otherRoots()) do
                    local distance = (entry.root.Position - root.Position).Magnitude
                    if distance <= radius then table.insert(found, {entry.player.Name, distance}) end
                end
                table.sort(found, function(a, b) return a[2] < b[2] end)
                if #found == 0 then return info("Nobody within " .. radius .. " studs") end
                for _, item in ipairs(found) do
                    log(string.format("%s  -  %.0f studs", item[1], item[2]))
                end
            end)
        end)

        addCmd("nearest", "nearest", "Show the closest player to you", function()
            withRoot(function(root)
                local best, bestDistance
                for _, entry in ipairs(otherRoots()) do
                    local distance = (entry.root.Position - root.Position).Magnitude
                    if not bestDistance or distance < bestDistance then
                        best, bestDistance = entry, distance
                    end
                end
                if not best then return fail("No other players found") end
                success(string.format("%s is the closest (%.0f studs)", best.player.Name, bestDistance))
            end)
        end)

        addCmd("copyprofile", "copyprofile <player>", "Copy a player's Roblox profile link", function(args)
            local target = needPlayer(args)
            if not target then return end
            local link = "https://www.roblox.com/users/" .. target.UserId .. "/profile"
            if copy(link) then success("Profile link copied") else info(link) end
        end)

        addCmd("antifling", "antifling", "Stop other players from flinging you", function()
            enable("antifling", "Anti-fling", function(h)
                h.loop(nil, function()
                    for _, p in ipairs(Players:GetPlayers()) do
                        local char = p ~= Player and p.Character
                        if char then
                            for _, part in ipairs(char:GetChildren()) do
                                if part:IsA("BasePart") then
                                    if part.CanCollide then h.set(part, "CanCollide", false) end
                                    part.AssemblyLinearVelocity = Vector3.zero
                                    part.AssemblyAngularVelocity = Vector3.zero
                                end
                            end
                        end
                    end
                end)
            end, "AntiFling enabled")
        end)
        addCmd("unantifling", "unantifling", "Disable AntiFling", function()
            stopFeature("antifling", "AntiFling disabled", "AntiFling is not on")
        end)
    end

    category("Server & Safety")
    do
        local flags = {kick = false, teleport = false, bypass = false}
        local hooked = false

        local function ensureHook()
            if hooked then return true end
            if not (hookmetamethod and newcclosure and getnamecallmethod) then return false end
            local original
            original = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
                local method = getnamecallmethod():lower()
                if flags.kick and self == Player and method == "kick" then return end
                if flags.teleport and not flags.bypass and self == TeleportService
                    and (method == "teleport" or method == "teleporttoplaceinstance" or method == "teleportasync") then
                    return
                end
                return original(self, ...)
            end))
            hooked = true
            return true
        end

        local function teleportToServer(jobId)
            flags.bypass = true
            local ok, err = pcall(function()
                if jobId == game.JobId and #Players:GetPlayers() <= 1 then
                    TeleportService:Teleport(game.PlaceId, Player)
                else
                    TeleportService:TeleportToPlaceInstance(game.PlaceId, jobId, Player)
                end
            end)
            task.delay(3, function() flags.bypass = false end)
            return ok, err
        end

        local function guard(flag, key, label, message)
            enable(key, label, function(h)
                if not ensureHook() then return false, "Executor does not support hookmetamethod" end
                flags[flag] = true
                h.cleanup(function() flags[flag] = false end)
            end, message)
        end

        addCmd("antikick", "antikick", "Block attempts to kick you (client-side)", function()
            guard("kick", "antikick", "Anti-kick", "AntiKick enabled")
        end)
        addCmd("unantikick", "unantikick", "Stop blocking kick attempts", function()
            stopFeature("antikick", "AntiKick disabled (the hook stays installed but does nothing)", "AntiKick is not on")
        end)
        addCmd("antiteleport", "antiteleport", "Block attempts to teleport you away (client-side)", function()
            guard("teleport", "antiteleport", "Anti-teleport", "AntiTeleport enabled")
        end)
        addCmd("unantiteleport", "unantiteleport", "Stop blocking teleport attempts", function()
            stopFeature("antiteleport", "AntiTeleport disabled (the hook stays installed but does nothing)", "AntiTeleport is not on")
        end)

        addCmd("antiafk", "antiafk", "Stop the game from kicking you for being idle", function()
            enable("antiafk", "Anti-AFK", function(h)
                h.connect(Player.Idled, function()
                    VirtualUser:CaptureController()
                    VirtualUser:ClickButton2(Vector2.new())
                end)
            end, "AntiAFK enabled")
        end)
        addCmd("unantiafk", "unantiafk", "Disable AntiAFK", function()
            stopFeature("antiafk", "AntiAFK disabled", "AntiAFK is not on")
        end)

        local function hop(name, choose)
            success("Searching for a server...")
            local job = Hub.beginJob(name)
            task.spawn(function()
                local ok, result = pcall(function()
                    return HttpService:JSONDecode(game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"))
                end)
                if job.cancelled then return end
                if not ok or not result or not result.data then
                    Hub.endJob(job, "failed")
                    return fail("Could not fetch the server list")
                end
                local id = choose(result.data)
                if not id then
                    Hub.endJob(job, "failed")
                    return fail("No suitable server found")
                end
                local joined, err = teleportToServer(id)
                Hub.endJob(job, joined and "done" or "failed")
                if not joined then fail(tostring(err)) end
            end)
        end

        addCmd("serverhop", "serverhop", "Join a different public server", function()
            hop("serverhop", function(servers)
                local list = {}
                for _, server in ipairs(servers) do
                    if server.id ~= game.JobId and server.playing < server.maxPlayers then table.insert(list, server.id) end
                end
                return #list > 0 and list[math.random(#list)] or nil
            end)
        end, {"hop"})
        addCmd("smallserver", "smallserver", "Join the emptiest public server that still has players", function()
            hop("smallserver", function(servers)
                for _, server in ipairs(servers) do
                    if server.id ~= game.JobId and server.playing >= 1 and server.playing < server.maxPlayers then return server.id end
                end
            end)
        end)

        addCmd("rejoin", "rejoin", "Rejoin the current server", function()
            success("Rejoining...")
            local ok, err = teleportToServer(game.JobId)
            if not ok then fail(tostring(err)) end
        end, {"rj"})

        addCmd("rejoinhere", "rejoinhere", "Rejoin the server and return to this exact spot", function()
            local queue = (syn and syn.queue_on_teleport) or queue_on_teleport
            local root = getRoot()
            if not (queue and root) then return fail("Executor does not support queue_on_teleport") end
            local components = table.concat({root.CFrame:GetComponents()}, ",")
            queue("repeat task.wait() until game:IsLoaded() local p=game:GetService('Players').LocalPlayer local c=p.Character or p.CharacterAdded:Wait() c:WaitForChild('HumanoidRootPart').CFrame=CFrame.new(" .. components .. ")")
            success("Rejoining...")
            local ok, err = teleportToServer(game.JobId)
            if not ok then fail(tostring(err)) end
        end, {"rejoinre"})

        addCmd("joinserver", "joinserver <jobid>", "Join a specific server by its Job ID", function(args)
            success("Joining " .. args[1])
            local ok, err = teleportToServer(args[1])
            if not ok then fail(tostring(err)) end
        end, {"join"})

        addCmd("copyjobid", "copyjobid", "Copy the server Job ID", function()
            if copy(game.JobId) then success("Job ID copied") else fail("Executor does not support setclipboard") end
        end)

        addCmd("copyplaceid", "copyplaceid", "Copy the Place ID", function()
            if copy(game.PlaceId) then success("Place ID copied") else fail("Executor does not support setclipboard") end
        end)

        addCmd("serverinfo", "serverinfo", "Show info about this server", function()
            local name = "Unknown"
            pcall(function() name = MarketplaceService:GetProductInfo(game.PlaceId).Name end)
            info("SERVER")
            log("Game      : " .. name)
            log("Place ID  : " .. game.PlaceId)
            log("Job ID    : " .. game.JobId)
            log("Players   : " .. #Players:GetPlayers() .. "/" .. Players.MaxPlayers)
            log(string.format("Uptime    : %.0f min", workspace.DistributedGameTime / 60))
        end, {"server"})
    end

    category("Performance & Info")
    do
        local startClock = os.clock()

        addCmd("ping", "ping", "Show your ping", function()
            local ok, value = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
            if ok then success(string.format("Ping: %.0f ms", value)) else fail("Could not read ping") end
        end)

        addCmd("fps", "fps", "Show your current FPS", function()
            local ok, value = pcall(function() return 1 / RunService.RenderStepped:Wait() end)
            if ok then success(string.format("FPS: %.0f", value)) else fail("Could not read FPS") end
        end)

        addCmd("memory", "memory", "Show client memory usage", function()
            success(string.format("Memory: %.0f MB", Stats:GetTotalMemoryUsageMb()))
        end, {"mem"})

        addCmd("uptime", "uptime", "How long this panel has been running", function()
            success(string.format("Panel uptime: %.1f min", (os.clock() - startClock) / 60))
        end)

        addCmd("executor", "executor", "Show your executor name", function()
            local name = "Unknown"
            pcall(function() if identifyexecutor then name = tostring((identifyexecutor())) end end)
            success("Executor: " .. name)
        end)

        numeric("fpscap", "fpscap <number>", "Set the FPS cap", function(n)
            if setfpscap then
                setfpscap(n)
                success("FPS cap = " .. n)
            else
                fail("Executor does not support setfpscap")
            end
        end)

        addCmd("chat", "chat <message>", "Send a chat message", function(args)
            local message = table.concat(args, " ")
            if message == "" then return fail("Usage: chat <message>") end
            if not sendChat(message) then fail("Could not send message") end
        end, {"say"})

        addCmd("emote", "emote <name>", "Play an emote by chat command (e.g. dance)", function(args)
            if not args[1] then return fail("Usage: emote <name>") end
            if sendChat("/e " .. args[1]) then success("Emote: " .. args[1]) else fail("Could not send emote") end
        end, {"e"})

        local function qualityLevel(n)
            local ok, item = pcall(function() return Enum.QualityLevel:FromValue(n) end)
            return (ok and item) or n
        end

        addCmd("fpsboost", "fpsboost", "Lower graphics for more FPS (undo with unfpsboost)", function()
            local job = Hub.beginJob("fpsboost")
            local ok, reason = Features.activate("fpsboost", "FPS boost", function(h)
                h.set(settings().Rendering, "QualityLevel", qualityLevel(1))
                h.set(Lighting, "GlobalShadows", false)
                for _, effect in ipairs(Lighting:GetChildren()) do
                    if effect:IsA("PostEffect") then h.set(effect, "Enabled", false) end
                end
                local processed = 0
                for _, obj in ipairs(workspace:GetDescendants()) do
                    if job.cancelled or not h.alive() then return false, "cancelled" end
                    if obj:IsA("BasePart") and obj ~= workspace.Terrain then
                        if obj.Material ~= Enum.Material.Plastic then h.set(obj, "Material", Enum.Material.Plastic) end
                        if obj.Reflectance ~= 0 then h.set(obj, "Reflectance", 0) end
                    elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Fire") or obj:IsA("Smoke") or obj:IsA("Sparkles") then
                        if obj.Enabled then h.set(obj, "Enabled", false) end
                    end
                    processed += 1
                    if processed % 1000 == 0 then task.wait() end
                end
            end)
            Hub.endJob(job, ok and "done" or "cancelled")
            if ok then success("FPS boost applied (undo with unfpsboost)") elseif reason ~= "cancelled" then fail(reason or "FPS boost failed") end
        end)
        addCmd("unfpsboost", "unfpsboost", "Undo fpsboost and restore the original graphics", function()
            stopFeature("fpsboost", "Graphics restored", "FPS boost is not on")
        end)

        numeric("quality", "quality <1-21>", "Set the graphics quality level", function(n)
            applySetting("quality", "Graphics quality", settings().Rendering, "QualityLevel", qualityLevel(math.floor(n)))
            success("Quality = " .. math.floor(n))
        end)

        numeric("volume", "volume <0-10>", "Set master volume", function(n)
            local ok = pcall(function()
                applySetting("volume", "Master volume", UserSettings():GetService("UserGameSettings"), "MasterVolume", n / 10)
            end)
            if ok then success("Volume = " .. n) else fail("Volume settings are unavailable") end
        end)

        addCmd("playsound", "playsound <id>", "Play a sound by its audio ID (only you hear it)", function(args)
            local id = args[1]:match("^%d+$")
            if not id then return fail("Usage: playsound <audio id>") end
            enable("sound", "Sound " .. id, function(h)
                local sound = h.instance(make("Sound", {SoundId = "rbxassetid://" .. id, Volume = 1, Parent = SoundService}))
                sound:Play()
            end, "Playing " .. id)
        end, {"play"})
        addCmd("stopsound", "stopsound", "Stop the sound started with playsound", function()
            stopFeature("sound", "Audio stopped", "No sound is playing")
        end, {"stopsounds"})

        addCmd("performance", "performance", "Show FPS, ping, memory and what Velox Hub is running", function()
            local counts = Features.counts()
            local instances = "n/a"
            pcall(function() instances = tostring(Stats.InstanceCount) end)
            local classes, cached = Hub.scanStats()
            info("PERFORMANCE")
            log(string.format("Frame rate      : %.0f FPS", Hub.Fps))
            log("Ping            : " .. Hub.Ping)
            log(string.format("Memory          : %.0f MB", Stats:GetTotalMemoryUsageMb()))
            log("Game instances  : " .. instances)
            log(string.format("Active features : %d  (%d connections, %d loops, %d instances, %d saved properties)",
                counts.features, counts.conns, counts.tasks, counts.instances, counts.props))
            log("Running jobs    : " .. #Hub.runningJobs())
            log("Scan cache      : " .. cached .. " objects in " .. classes .. " lists")
        end, {"perf"})

        addCmd("graphics", "graphics <low|medium|high|default>", "Apply a graphics preset (default restores your settings)", function(args)
            local preset = args[1]:lower()
            if preset == "default" then return stopFeature("graphics", "Graphics restored", "No graphics preset is active") end
            local presets = {low = {1, false, true}, medium = {5, true, false}, high = {10, true, false}}
            local config = presets[preset]
            if not config then return fail("Usage: graphics <low|medium|high|default>") end
            enable("graphics", "Graphics: " .. preset, function(h)
                h.set(settings().Rendering, "QualityLevel", qualityLevel(config[1]))
                h.set(Lighting, "GlobalShadows", config[2])
                if config[3] then
                    for _, effect in ipairs(Lighting:GetChildren()) do
                        if effect:IsA("PostEffect") then h.set(effect, "Enabled", false) end
                    end
                end
            end, "Graphics preset: " .. preset)
        end, {"gfx"})

        addCmd("scanoptimizer", "scanoptimizer [clear]", "Show or clear the map scan cache that speeds up scanning commands", function(args)
            if args[1] and args[1]:lower() == "clear" then
                Hub.clearScan()
                return success("Scan cache cleared")
            end
            local classes, objects = Hub.scanStats()
            success(classes .. " scan lists cached (" .. objects .. " objects). Lists refresh after 8 seconds.")
        end, {"scancache"})

        addCmd("cleanup", "cleanup", "Free leftover resources: scan cache, finished jobs and stray highlights", function()
            Hub.clearScan()
            local finished = 0
            for i = #Hub.Jobs, 1, -1 do
                if Hub.Jobs[i].finished then
                    table.remove(Hub.Jobs, i)
                    finished += 1
                end
            end
            local stray = 0
            local highlightsInUse = Features.isActive("espclick") or Features.isActive("espprompt") or Features.isActive("esptouch")
            for _, key in ipairs(Features.Order) do
                if key:sub(1, 10) == "espobject:" and Features.isActive(key) then highlightsInUse = true end
            end
            if not highlightsInUse then
                local visited = 0
                for _, obj in ipairs(workspace:GetDescendants()) do
                    if obj.Name == "VeloxHL" then
                        obj:Destroy()
                        stray += 1
                    end
                    visited += 1
                    if visited % 3000 == 0 then task.wait() end
                end
            end
            Hub.changed("jobs")
            success(string.format("Cleaned up: scan cache cleared, %d finished jobs, %d stray highlights", finished, stray))
        end)
    end

    category("Utilities")
    do
        addCmd("again", "again", "Run your last command again", function()
            if not LastCommand then return info("Nothing to repeat yet") end
            execute(LastCommand)
        end, {"!!"})

        addCmd("history", "history", "Show the commands you typed recently", function()
            if #History == 0 then return info("You have not typed any commands yet") end
            for i = math.max(1, #History - 14), #History do
                muted(i .. "   " .. History[i])
            end
        end)

        addCmd("repeat", "repeat <times> <command>", "Run a command several times (up to 50)", function(args)
            local times = tonumber(args[1])
            if not times or #args < 2 then return fail("Usage: repeat <times> <command>") end
            local line = table.concat(args, " ", 2)
            local total = math.clamp(math.floor(times), 1, 50)
            local job = Hub.beginJob("repeat " .. line)
            for i = 1, total do
                if job.cancelled or not Alive then return end
                job.detail = i .. "/" .. total
                Hub.changed("jobs")
                execute(line, true)
                task.wait(0.1)
            end
            Hub.endJob(job)
        end)

        local function schedule(label, seconds, action)
            local job = Hub.beginJob(label)
            task.spawn(function()
                local deadline = os.clock() + seconds
                while os.clock() < deadline do
                    if job.cancelled or not Alive then return end
                    task.wait(math.min(0.25, math.max(deadline - os.clock(), 0.01)))
                end
                if job.cancelled or not Alive then return end
                Hub.endJob(job)
                action()
            end)
        end

        addCmd("after", "after <seconds> <command>", "Run a command after a delay", function(args)
            local seconds = tonumber(args[1])
            if not seconds or #args < 2 then return fail("Usage: after <seconds> <command>") end
            if seconds < 0 or seconds > 3600 then return fail("after delay must be between 0 and 3600 seconds") end
            local line = table.concat(args, " ", 2)
            schedule("after " .. seconds .. "s: " .. line, seconds, function() execute(line, true) end)
            success("Will run in " .. seconds .. "s: " .. line .. "  (cancel with: cancel all)")
        end, {"wait"})

        addCmd("timer", "timer <seconds> [label]", "Get a notice when the time is up", function(args)
            local seconds = tonumber(args[1])
            if not seconds or seconds <= 0 or seconds > 86400 then return fail("timer must be between 1 and 86400 seconds") end
            local label = #args > 1 and table.concat(args, " ", 2) or "Timer"
            schedule("timer: " .. label, seconds, function()
                success(label .. " - time is up")
                pcall(function()
                    StarterGui:SetCore("SendNotification", {Title = "Velox Hub", Text = label .. " - time is up", Duration = 6})
                end)
            end)
            success(label .. " set for " .. seconds .. "s")
        end)

        addCmd("shortcut", "shortcut <name> <commands>", "Save your own shortcut, e.g. shortcut boost speed 80; fly", function(args)
            local name = args[1]:lower()
            if #args < 2 then return fail("Usage: shortcut <name> <commands>") end
            if not name:match("^[%w_]+$") or #name > 20 then return fail("Shortcut names can only use letters, numbers and _ (20 characters max)") end
            if Commands[name] or Aliases[name] then return fail(name .. " is already a built-in command or alias") end
            Settings.Shortcuts[name] = table.concat(args, " ", 2)
            queueSave()
            Hub.invalidateIndex()
            success("Shortcut '" .. name .. "' saved")
        end)
        addCmd("unshortcut", "unshortcut <name>", "Delete one of your shortcuts", function(args)
            local name = args[1]:lower()
            if not Settings.Shortcuts[name] then return fail("Shortcut not found") end
            Settings.Shortcuts[name] = nil
            queueSave()
            Hub.invalidateIndex()
            success("Shortcut '" .. name .. "' deleted")
        end)
        addCmd("shortcuts", "shortcuts", "List your saved shortcuts", function()
            local any = false
            for name, line in pairs(Settings.Shortcuts) do
                any = true
                log(name .. "  =  " .. line)
            end
            if not any then info("No shortcuts yet. Try: shortcut boost speed 80; fly") end
        end)

        addCmd("copyoutput", "copyoutput", "Copy everything in the output to your clipboard", function()
            if copy(table.concat(PlainLines, "\n")) then success("Output copied") else fail("Executor does not support setclipboard") end
        end)

        addCmd("clock", "clock", "Show your local date and time", function()
            success(os.date("%H:%M:%S  -  %A %d %B %Y"))
        end)

        addCmd("roll", "roll [sides]", "Roll a dice (default 6 sides)", function(args)
            local sides = math.clamp(math.floor(tonumber(args[1]) or 6), 2, 1000)
            success("You rolled " .. math.random(sides) .. " (1-" .. sides .. ")")
        end, {"dice"})
    end

    category("System")
    do
        local function findFeature(query)
            query = query:lower()
            local active = Features.activeList()
            for _, rec in ipairs(active) do
                if rec.key == query or rec.label:lower() == query then return rec end
            end
            for _, rec in ipairs(active) do
                if rec.key:find(query, 1, true) or rec.label:lower():find(query, 1, true) then return rec end
            end
        end

        addCmd("stopall", "stopall", "Stop every running feature and background job and restore what they changed", function()
            Hub.Pending = nil
            local jobs = Hub.cancelAllJobs()
            local stopped = Features.stopAll()
            if stopped == 0 and jobs == 0 then return info("Nothing is running") end
            success("Stopped " .. stopped .. " features and cancelled " .. jobs .. " jobs")
        end, {"stop"})

        addCmd("resetall", "resetall", "Stop everything, restore all changes and clear caches", function()
            Hub.Pending = nil
            local jobs = Hub.cancelAllJobs()
            local stopped = Features.stopAll()
            Hub.clearScan()
            local camera = workspace.CurrentCamera
            if camera.CameraType == Enum.CameraType.Scriptable then camera.CameraType = Enum.CameraType.Custom end
            success("Reset complete: " .. stopped .. " features stopped, " .. jobs .. " jobs cancelled, caches cleared")
        end)

        addCmd("restore", "restore [feature|all]", "Undo one feature and restore what it changed (no name lists them)", function(args)
            if not args[1] then
                local list = Features.activeList()
                if #list == 0 then return info("Nothing to restore") end
                for _, rec in ipairs(list) do log(rec.key .. "  -  " .. rec.label) end
                return muted("Use: restore <feature>  or  restore all")
            end
            if args[1]:lower() == "all" then
                local stopped = Features.stopAll()
                return success("Restored " .. stopped .. " features")
            end
            local rec = findFeature(args[1])
            if not rec then return fail("Active feature not found: " .. args[1]) end
            Features.deactivate(rec.key)
            success("Restored " .. rec.label)
        end)

        addCmd("features", "features", "List the features that are running with their resources", function()
            local list = Features.activeList()
            if #list == 0 then return info("No features are running") end
            for _, rec in ipairs(list) do
                log(string.format("%s  -  %s  (%d connections, %d loops, %d instances, %d saved properties, %.0fs)",
                    rec.key, rec.label, #rec.conns, #rec.tasks, #rec.instances, #rec.props, os.clock() - rec.since))
            end
        end, {"active"})

        addCmd("tasks", "tasks", "List running background jobs and their status", function()
            local jobs = Hub.runningJobs()
            if #jobs == 0 then return info("No background jobs are running") end
            for _, job in ipairs(jobs) do
                log(string.format("#%d  %s  -  %s%s  (%.0fs)", job.id, job.name, job.status,
                    job.detail and (" " .. job.detail) or "", os.clock() - job.started))
            end
            muted("Cancel one with: cancel <number>  or  cancel all")
        end, {"jobs"})

        addCmd("cancel", "cancel <number|name|all>", "Cancel a running background job", function(args)
            local query = table.concat(args, " "):lower()
            if query == "all" then
                local count = Hub.cancelAllJobs()
                return count > 0 and success("Cancelled " .. count .. " jobs") or info("No background jobs are running")
            end
            local target = tonumber(query)
            for _, job in ipairs(Hub.runningJobs()) do
                if (target and job.id == target) or (not target and job.name:lower():find(query, 1, true)) then
                    Hub.cancelJob(job)
                    return success("Cancelled #" .. job.id .. " " .. job.name)
                end
            end
            fail("Job not found: " .. query)
        end)

        addCmd("confirm", "confirm", "Confirm the action Velox Hub just asked about", function()
            local pending = Hub.Pending
            if not pending then return info("Nothing is waiting for confirmation") end
            Hub.Pending = nil
            Hub.changed("pending")
            if os.clock() > pending.expires then return fail("That confirmation expired. Run the command again.") end
            pending.proceed()
        end, {"yes", "y"})
        addCmd("no", "no", "Cancel the action Velox Hub just asked about", function()
            if not Hub.Pending then return info("Nothing is waiting for confirmation") end
            Hub.Pending = nil
            Hub.changed("pending")
            success("Cancelled")
        end, {"n", "cancelconfirm"})

        addCmd("status", "status", "Show a summary of what Velox Hub is doing", function()
            local counts = Features.counts()
            local total = 0
            for _ in pairs(Commands) do total += 1 end
            info("VELOX HUB " .. VERSION)
            log(total .. " commands in " .. #listByCategory() .. " categories")
            log(string.format("Account         : %s (ID %d, %d days old)  -  %s", Player.Name, Player.UserId, Player.AccountAge, Hub.Executor))
            log("Active features : " .. counts.features)
            log(string.format("Resources       : %d connections, %d loops, %d instances, %d saved properties",
                counts.conns, counts.tasks, counts.instances, counts.props))
            log("Running jobs    : " .. #Hub.runningJobs())
            log("Issues (10 min) : " .. Hub.issueCount(600))
            log(string.format("Open for        : %.1f minutes", (os.time() - Hub.StartedAt) / 60))
        end, {"systemstatus"})

        addCmd("activity", "activity", "Open the live activity monitor", function()
            if Hub.showWindow then Hub.showWindow() end
            selectTab("Activity")
        end, {"monitor"})

        addCmd("debug", "debug [count]", "Show recent errors and warnings with timestamps and details", function(args)
            local count = math.clamp(math.floor(tonumber(args[1]) or 8), 1, 40)
            info("DEBUG  -  Velox Hub " .. VERSION .. "  -  " .. Hub.Executor)
            local total = #Hub.Errors
            if total == 0 then return muted("No errors or warnings recorded.") end
            for i = math.max(1, total - count + 1), total do
                local entry = Hub.Errors[i]
                addLine(colored("[" .. Hub.stamp(entry.time) .. "]  ", T.Faint)
                    .. colored(entry.kind:upper() .. "  " .. entry.source .. "  " .. entry.class .. "   ", T.Sub)
                    .. colored(esc(entry.message) .. (entry.count > 1 and ("  x" .. entry.count) or ""), T.Text))
                if entry.trace and entry.trace ~= "" then
                    muted("    " .. (entry.trace:gsub("\n", "  |  "):sub(1, 220)))
                end
            end
        end, {"errors"})
        addCmd("clearerrors", "clearerrors", "Clear the error and warning log", function()
            Hub.Errors = {}
            Hub.changed("errors")
            success("Error log cleared")
        end)

        addCmd("reloadui", "reloadui", "Refresh the interface: reset the window position and size and rebuild the lists", function()
            Hub.reloadUI()
            success("Interface refreshed")
        end, {"refreshui"})
    end

    category("Command Management")
    do
        addCmd("favorite", "favorite <command>", "Add a command to your favorites", function(args)
            local cmd = resolveCommand(args[1]:lower())
            if not cmd then return fail("Command not found: " .. args[1]) end
            if Hub.setFavorite(cmd.name, true) then success(cmd.name .. " added to your favorites") else info(cmd.name .. " is already a favorite") end
        end, {"fav"})
        addCmd("unfavorite", "unfavorite <command>", "Remove a command from your favorites", function(args)
            local cmd = resolveCommand(args[1]:lower())
            if not cmd then return fail("Command not found: " .. args[1]) end
            if Hub.setFavorite(cmd.name, false) then success(cmd.name .. " removed from your favorites") else info(cmd.name .. " is not a favorite") end
        end, {"unfav"})
        addCmd("favorites", "favorites", "List your favorite commands", function()
            if #Settings.Favorites == 0 then return info("No favorites yet. Try: favorite fly") end
            for _, name in ipairs(Settings.Favorites) do
                local cmd = Commands[name]
                if cmd then addLine(colored(esc(cmd.usage), T.Text) .. colored("  -  " .. esc(cmd.desc), T.Sub)) end
            end
        end, {"favs"})

        addCmd("recent", "recent [count]", "Show the commands you ran recently, with times", function(args)
            local count = math.clamp(math.floor(tonumber(args[1]) or 10), 1, 50)
            local total = #Hub.Recent
            if total == 0 then return info("No commands have been run yet") end
            for i = 1, math.min(count, total) do
                local entry = Hub.Recent[total - i + 1]
                addLine(colored(string.format("%2d  ", i), T.Faint)
                    .. colored("[" .. Hub.stamp(entry.time) .. "]  ", T.Faint)
                    .. colored(entry.ok and "✔  " or "✖  ", T.Sub)
                    .. colored(esc(entry.line) .. (entry.count > 1 and ("  x" .. entry.count) or ""), T.Text))
            end
            muted("Run one again with: redo <number>")
        end, {"recents"})
        addCmd("redo", "redo <number>", "Run one of your recent commands again (see recent)", function(args)
            local n = tonumber(args[1])
            local entry = n and Hub.Recent[#Hub.Recent - math.floor(n) + 1]
            if not entry or n < 1 then return fail("Recent command not found: " .. args[1]) end
            execute(entry.line)
        end)
        addCmd("clearhistory", "clearhistory", "Clear your command history", function()
            for i = #History, 1, -1 do History[i] = nil end
            Hub.Recent = {}
            LastCommand = nil
            Hub.changed("recent")
            success("Command history cleared")
        end)

        addCmd("alias", "alias <name> <command>", "Create your own short name for a command", function(args)
            local name, targetName = args[1]:lower(), args[2]:lower()
            if not name:match("^[%w_]+$") or #name > 20 then return fail("Alias names can only use letters, numbers and _ (20 characters max)") end
            local target = resolveCommand(targetName)
            if not target then return fail("Command not found: " .. targetName) end
            if Commands[name] or (Aliases[name] and not Settings.CustomAliases[name]) or Settings.Shortcuts[name] then
                return fail(name .. " is already in use")
            end
            Aliases[name] = target.name
            Settings.CustomAliases[name] = target.name
            queueSave()
            Hub.invalidateIndex()
            success("Alias '" .. name .. "' now runs " .. target.name)
        end)
        addCmd("unalias", "unalias <name>", "Remove one of your aliases", function(args)
            local name = args[1]:lower()
            if not Settings.CustomAliases[name] then return fail(name .. " is not one of your aliases (built-in aliases cannot be removed)") end
            Settings.CustomAliases[name] = nil
            Aliases[name] = nil
            queueSave()
            Hub.invalidateIndex()
            success("Alias '" .. name .. "' removed")
        end)
        addCmd("aliases", "aliases [all]", "List your aliases (add all to include the built-in ones)", function(args)
            local any = false
            for name, target in pairs(Settings.CustomAliases) do
                any = true
                log(name .. "  ->  " .. target)
            end
            if not any then info("You have no custom aliases yet. Try: alias f fly") end
            if args[1] and args[1]:lower() == "all" then
                local names = {}
                for name in pairs(Commands) do table.insert(names, name) end
                table.sort(names)
                for _, name in ipairs(names) do
                    local cmd = Commands[name]
                    if #cmd.aliases > 0 then log(name .. "  =  " .. table.concat(cmd.aliases, ", "), T.Sub) end
                end
            end
        end)

        addCmd("commandinfo", "commandinfo <command>", "Show full details about a command", function(args)
            local cmd = resolveCommand(args[1]:lower())
            if not cmd then
                local near = similarNames(args[1]:lower())
                return fail("Command not found: " .. args[1] .. (#near > 0 and ("  -  did you mean " .. table.concat(near, ", ") .. "?") or ""))
            end
            info(cmd.usage)
            log(cmd.desc, T.Sub)
            log("Category   : " .. cmd.cat)
            log("Aliases    : " .. (#cmd.aliases > 0 and table.concat(cmd.aliases, ", ") or "none"))
            local mine = {}
            for alias, target in pairs(Settings.CustomAliases) do
                if target == cmd.name then table.insert(mine, alias) end
            end
            if #mine > 0 then log("Your aliases: " .. table.concat(mine, ", ")) end
            log("Favorite   : " .. (Hub.isFavorite(cmd.name) and "yes" or "no"))
            log("Asks first : " .. (cmd.confirm and "yes" or "no"))
            log("Required   : " .. cmd.required .. " value(s)")
        end, {"cmdinfo", "about"})

        addCmd("palette", "palette", "Open the command palette (search and run commands)", function()
            if Hub.openPalette then Hub.openPalette() else fail("The command palette is unavailable") end
        end, {"finder"})
    end

    category("Configuration")
    do
        addCmd("profile", "profile <save|load|delete|rename|list> [name] [new name]", "Save, load, rename or delete setting profiles", function(args)
            local action = args[1]:lower()
            local name, newName = args[2], args[3]
            if action == "list" then
                local names = Profiles.list()
                if #names == 0 then return info("No profiles saved yet. Try: profile save mine") end
                for _, profileName in ipairs(names) do log(profileName) end
                if not Profiles.persistent then muted("Profiles last for this session only (file access is unavailable).") end
                return
            end
            if not name then return fail("Usage: profile " .. action .. " <name>") end
            if action == "save" then
                local ok, message = Profiles.save(name, false)
                if ok then
                    success(message)
                elseif message == "exists" then
                    Hub.ask("Profile '" .. name .. "' already exists. Overwrite it?", function()
                        local done, result = Profiles.save(name, true)
                        if done then success(result) else fail(result) end
                    end)
                else
                    fail(message)
                end
            elseif action == "load" then
                local ok, message = Profiles.load(name)
                if ok then success(message) else fail(message) end
            elseif action == "delete" then
                if not Profiles.exists(name) then return fail("Profile not found: " .. name) end
                Hub.ask("Delete the profile '" .. name .. "'? This cannot be undone.", function()
                    local ok, message = Profiles.delete(name)
                    if ok then success(message) else fail(message) end
                end)
            elseif action == "rename" then
                if not newName then return fail("Usage: profile rename <name> <new name>") end
                local ok, message = Profiles.rename(name, newName)
                if ok then success(message) else fail(message) end
            else
                fail("Usage: profile <save|load|delete|rename|list> [name] [new name]")
            end
        end)

        addCmd("profiles", "profiles", "List your saved setting profiles", function()
            local names = Profiles.list()
            if #names == 0 then return info("No profiles saved yet. Try: profile save mine") end
            for _, profileName in ipairs(names) do log(profileName) end
        end)

        addCmd("exportsettings", "exportsettings [profile]", "Copy your settings as text you can share or import later", function(args)
            local json, problem = Profiles.export(args[1])
            if not json then return fail(problem) end
            if copy(json) then
                success("Settings copied to your clipboard")
            else
                info("Clipboard is unavailable. Copy this text:")
                muted(json)
            end
        end)

        addCmd("importsettings", "importsettings <json>", "Import settings exported with exportsettings", function(args)
            local ok, message = Profiles.importText(table.concat(args, " "))
            if ok then success(message) else fail(message) end
        end)

        addCmd("resetsettings", "resetsettings", "Put every Velox Hub setting back to its default", function()
            local ok, message = Profiles.reset()
            if ok then success(message) else fail(message) end
        end)
    end

    category("Panel Settings")
    do
        addCmd("background", "background [id|url|file]", "Set the window background image (empty to remove)", function(args)
            setBackground(table.concat(args, " "))
        end, {"bg"})

        numeric("transparency", "transparency <0-0.9>", "Set how see-through the window is", function(n)
            Settings.Glass = math.clamp(n, 0, 0.9)
            applyGlass()
            syncSetting("Glass")
            queueSave()
            success("Transparency = " .. Settings.Glass)
        end, {"glass"})

        numeric("panelsize", "panelsize <0.7-1.3>", "Set the size of this window", function(n)
            Settings.UIScale = math.clamp(n, 0.7, 1.3)
            refreshScale()
            syncSetting("UIScale")
            queueSave()
            success("Interface scale = " .. Settings.UIScale)
        end, {"uiscale"})

        addCmd("theme", "theme <1-4|name>", "Choose the highlight shade: Snow, Silver, Steel or Ash", function(args)
            local query = args[1] and args[1]:lower()
            local index = tonumber(query)
            if not index and query then
                for i, tone in ipairs(Tones) do
                    if tone[1]:lower() == query then index = i end
                end
            end
            if not (index and Tones[index]) then return fail("Usage: theme <1-4|name>") end
            Settings.Tone = index
            applyTone(index)
            syncSetting("Tone")
            queueSave()
            success("Tone: " .. Tones[index][1])
        end)

        addCmd("keepfocus", "keepfocus [on|off]", "Keep the command box active after Enter (blocks WASD)", function(args)
            Settings.KeepFocus = onoff(args)
            syncSetting("KeepFocus")
            queueSave()
            success("Keep focus " .. (Settings.KeepFocus and "on" or "off"))
        end)

        addCmd("exit", "exit", "Close Velox Hub Commands and undo its changes", function()
            task.spawn(function() Unload(true) end)
        end, {"close", "unload"})

        addCmd("timestamps", "timestamps [on|off]", "Show the time next to every command you run", function(args)
            Settings.Timestamps = onoff(args)
            syncSetting("Timestamps")
            queueSave()
            success("Timestamps " .. (Settings.Timestamps and "on" or "off"))
        end)
    end

    for name, message in pairs(Hub.Confirm) do
        local cmd = Commands[name]
        if cmd then
            cmd.confirm = message
            cmd.desc = cmd.desc .. " (asks first)"
        end
    end

    for alias, target in pairs(Settings.CustomAliases) do
        if Commands[target] and not Commands[alias] and not Aliases[alias] and alias:match("^[%w_]+$") then
            Aliases[alias] = target
        else
            Settings.CustomAliases[alias] = nil
        end
    end
    for i = #Settings.Favorites, 1, -1 do
        if not Commands[Settings.Favorites[i]] then table.remove(Settings.Favorites, i) end
    end
    Hub.invalidateIndex()

    info("Velox Hub Commands " .. VERSION .. " loaded.")
    muted("Type help to see every command. Tab completes, Up/Down browse your history, Ctrl+K opens the command palette.")
    muted("")
end

do
    local Page = newPage("Commands")
    newTab("Commands", 3)

    text(Page, "All Commands", UDim2.fromOffset(20, 14), UDim2.new(1, -40, 0, 22), 18, T.Text, Enum.Font.GothamBold)
    local CountLabel = text(Page, "", UDim2.fromOffset(20, 36), UDim2.new(1, -40, 0, 14), 11, T.Sub)
    local Search = make("TextBox", {
        Size = UDim2.new(1, -40, 0, 32), Position = UDim2.fromOffset(20, 58), BackgroundColor3 = T.Bg, Text = "",
        PlaceholderText = "Search by name or what it does...", PlaceholderColor3 = T.Faint, Font = Enum.Font.Gotham, TextSize = 12,
        TextColor3 = T.Text, ClearTextOnFocus = false, ClipsDescendants = true, TextXAlignment = Enum.TextXAlignment.Left, Parent = Page,
    }, {corner(4), stroke(T.Line, 1), make("UIPadding", {PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12)})})
    glass(Search, 0.1)

    local CategoryFilter = "All"
    local ChipRow = make("ScrollingFrame", {
        Size = UDim2.new(1, -40, 0, 30), Position = UDim2.fromOffset(20, 96), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X,
        ScrollingDirection = Enum.ScrollingDirection.X, Parent = Page,
    }, {make("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
        VerticalAlignment = Enum.VerticalAlignment.Center,
    })})
    local ChipButtons = {}
    local applyFilter

    local function refreshChips()
        for name, chip in pairs(ChipButtons) do
            local on = name == CategoryFilter
            tween(chip, 0.15, {BackgroundColor3 = on and T.Accent or T.Raised, TextColor3 = on and T.OnAccent or T.Sub})
        end
    end
    local function addFilterChip(name, chipOrder)
        local chip = make("TextButton", {
            Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = T.Raised, Text = name,
            Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = T.Sub, AutoButtonColor = false, LayoutOrder = chipOrder, Parent = ChipRow,
        }, {corner(4), stroke(T.Line, 1), make("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10)})})
        ChipButtons[name] = chip
        chip.MouseButton1Click:Connect(function()
            CategoryFilter = name
            refreshChips()
            applyFilter()
        end)
    end
    addFilterChip("All", 0)
    addFilterChip("Favorites", 1)
    onAccent(refreshChips)

    local Scroll = make("ScrollingFrame", {
        Size = UDim2.new(1, -28, 1, -138), Position = UDim2.fromOffset(14, 130), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ScrollBarImageColor3 = T.Accent, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = Page,
    }, {make("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder})})
    onAccent(function() Scroll.ScrollBarImageColor3 = T.Accent end)

    local Groups, favoriteRenderers = {}, {}
    local order = 10
    for _, group in ipairs(listByCategory()) do
        order += 1
        addFilterChip(group.cat, order)
        local entry = {
            cat = group.cat,
            header = text(Scroll, group.cat:upper(), UDim2.new(), UDim2.new(1, -8, 0, 26), 10, T.Faint, Enum.Font.GothamBold, {
                LayoutOrder = order, TextYAlignment = Enum.TextYAlignment.Bottom,
            }),
            rows = {},
        }
        table.insert(Groups, entry)
        for _, name in ipairs(group.names) do
            order += 1
            local cmd = Commands[name]
            local row = make("TextButton", {
                Size = UDim2.new(1, -8, 0, 32), BackgroundColor3 = T.Raised, Text = "", AutoButtonColor = false, LayoutOrder = order, Parent = Scroll,
            }, {corner(4)})
            glass(row, 0.2)
            text(row, cmd.usage, UDim2.fromOffset(12, 0), UDim2.new(0.36, 0, 1, 0), 12, T.Text, Enum.Font.Code, {TextTruncate = Enum.TextTruncate.AtEnd})
            text(row, cmd.desc, UDim2.new(0.36, 12, 0, 0), UDim2.new(0.64, -140, 1, 0), 11, T.Sub, Enum.Font.Gotham, {TextTruncate = Enum.TextTruncate.AtEnd})
            hoverable(row, T.Raised, T.Hover)

            local fav = make("TextButton", {
                Size = UDim2.fromOffset(44, 20), Position = UDim2.new(1, -114, 0.5, -10), BackgroundColor3 = T.Bg, Text = "FAV",
                Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = T.Sub, AutoButtonColor = false, Parent = row,
            }, {corner(3), stroke(T.Line, 1)})
            local function renderFavorite()
                local on = Hub.isFavorite(name)
                fav.BackgroundColor3 = on and T.Accent or T.Bg
                fav.TextColor3 = on and T.OnAccent or T.Sub
            end
            renderFavorite()
            table.insert(favoriteRenderers, renderFavorite)
            fav.MouseButton1Click:Connect(function()
                Hub.setFavorite(name, not Hub.isFavorite(name))
            end)

            if cmd.required > 0 then
                text(row, "needs input", UDim2.new(1, -66, 0, 0), UDim2.fromOffset(56, 32), 10, T.Faint, Enum.Font.Gotham, {
                    TextXAlignment = Enum.TextXAlignment.Right,
                })
            else
                local runBtn = make("TextButton", {
                    Size = UDim2.fromOffset(52, 20), Position = UDim2.new(1, -62, 0.5, -10), BackgroundColor3 = T.Bg, Text = "RUN",
                    Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = T.Text, AutoButtonColor = false, Parent = row,
                }, {corner(3), stroke(T.LineStrong, 1)})
                hoverable(runBtn, T.Bg, T.Hover)
                runBtn.MouseButton1Click:Connect(function()
                    selectTab("Terminal")
                    execute(name)
                end)
            end
            row.MouseButton1Click:Connect(function()
                selectTab("Terminal")
                Input.Text = name .. " "
                task.defer(function() Input:CaptureFocus() end)
            end)
            table.insert(entry.rows, {
                row = row, name = name,
                haystack = (name .. " " .. cmd.usage .. " " .. cmd.desc .. " " .. cmd.cat .. " " .. table.concat(cmd.aliases, " ")):lower(),
            })
        end
    end

    applyFilter = function()
        local query = (Search.Text:lower():gsub("^%s+", ""):gsub("%s+$", ""))
        local visibleCount = 0
        for _, entry in ipairs(Groups) do
            local any = false
            for _, item in ipairs(entry.rows) do
                local inCategory = CategoryFilter == "All" or (CategoryFilter == "Favorites" and Hub.isFavorite(item.name)) or entry.cat == CategoryFilter
                local match = inCategory and (query == "" or item.haystack:find(query, 1, true) ~= nil)
                item.row.Visible = match
                if match then
                    any = true
                    visibleCount += 1
                end
            end
            entry.header.Visible = any
        end
        local note = CategoryFilter == "Favorites" and visibleCount == 0 and "  ·  press FAV on a command to add it here"
            or "  ·  click a command to place it in Run Commands"
        CountLabel.Text = visibleCount .. (visibleCount == 1 and " command" or " commands") .. note
    end
    Search:GetPropertyChangedSignal("Text"):Connect(applyFilter)
    refreshChips()
    applyFilter()

    local function refreshFavorites()
        for _, render in ipairs(favoriteRenderers) do render() end
        if CategoryFilter == "Favorites" then applyFilter() end
    end
    onAccent(refreshFavorites)
    Hub.on("favorites", refreshFavorites)
end

do
    local Page = newPage("Activity")
    newTab("Activity", 4)

    text(Page, "Activity", UDim2.fromOffset(20, 14), UDim2.new(1, -40, 0, 22), 18, T.Text, Enum.Font.GothamBold)
    text(Page, "Live view of what Velox Hub is running right now.", UDim2.fromOffset(20, 36), UDim2.new(1, -170, 0, 14), 11, T.Sub)
    local StopAll = make("TextButton", {
        Size = UDim2.fromOffset(100, 24), Position = UDim2.new(1, -120, 0, 16), BackgroundColor3 = T.Raised, Text = "STOP ALL",
        Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = T.Text, AutoButtonColor = false, Parent = Page,
    }, {corner(4), stroke(T.LineStrong, 1)})
    hoverable(StopAll, T.Raised, T.Hover)
    StopAll.MouseButton1Click:Connect(function() execute("stopall") end)

    local Perf = make("Frame", {
        Size = UDim2.new(1, -40, 0, 40), Position = UDim2.fromOffset(20, 60), BackgroundTransparency = 1, Parent = Page,
    }, {make("UIGridLayout", {
        CellSize = UDim2.new(0.25, -6, 0, 40), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder,
    })})
    local function perfCard(title, cardOrder)
        local card = make("Frame", {BackgroundColor3 = T.Raised, BorderSizePixel = 0, LayoutOrder = cardOrder, Parent = Perf}, {corner(4), stroke(T.Line, 1)})
        glass(card, 0.15)
        text(card, title, UDim2.fromOffset(10, 4), UDim2.new(1, -20, 0, 12), 9, T.Faint, Enum.Font.GothamBold)
        return text(card, "--", UDim2.fromOffset(10, 18), UDim2.new(1, -20, 0, 18), 13, T.Text, Enum.Font.GothamBold)
    end
    local FpsLabel = perfCard("FRAME RATE", 1)
    local PingLabel = perfCard("PING", 2)
    local MemoryLabel = perfCard("MEMORY", 3)
    local InstanceLabel = perfCard("GAME INSTANCES", 4)

    local Scroll = make("ScrollingFrame", {
        Size = UDim2.new(1, -28, 1, -116), Position = UDim2.fromOffset(14, 108), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ScrollBarImageColor3 = T.Accent, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = Page,
    }, {make("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder})})
    onAccent(function() Scroll.ScrollBarImageColor3 = T.Accent end)

    local order, live = 0, {}

    local function header(title, actionText, action)
        order += 1
        local holder = make("Frame", {Size = UDim2.new(1, -8, 0, 26), BackgroundTransparency = 1, LayoutOrder = order, Parent = Scroll})
        text(holder, title, UDim2.new(), UDim2.new(1, -90, 1, 0), 10, T.Faint, Enum.Font.GothamBold, {TextYAlignment = Enum.TextYAlignment.Bottom})
        if actionText then
            local btn = make("TextButton", {
                Size = UDim2.fromOffset(64, 18), Position = UDim2.new(1, -74, 1, -20), BackgroundColor3 = T.Raised, Text = actionText,
                Font = Enum.Font.GothamBold, TextSize = 9, TextColor3 = T.Sub, AutoButtonColor = false, Parent = holder,
            }, {corner(3), stroke(T.Line, 1)})
            hoverable(btn, T.Raised, T.Hover)
            btn.MouseButton1Click:Connect(action)
        end
    end

    local function row(left, detail, buttonText, onClick, dim)
        order += 1
        local frame = make("Frame", {
            Size = UDim2.new(1, -8, 0, 30), BackgroundColor3 = T.Raised, BackgroundTransparency = 0.2, BorderSizePixel = 0,
            LayoutOrder = order, Parent = Scroll,
        }, {corner(4)})
        local leftWidth = buttonText and -232 or -160
        local detailX = buttonText and -222 or -150
        text(frame, left, UDim2.fromOffset(10, 0), UDim2.new(1, leftWidth, 1, 0), 12, dim and T.Sub or T.Text, Enum.Font.Code, {
            TextTruncate = Enum.TextTruncate.AtEnd,
        })
        local detailLabel = text(frame, detail, UDim2.new(1, detailX, 0, 0), UDim2.fromOffset(140, 30), 10, T.Faint, Enum.Font.Code, {
            TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd,
        })
        if buttonText then
            local btn = make("TextButton", {
                Size = UDim2.fromOffset(64, 20), Position = UDim2.new(1, -74, 0.5, -10), BackgroundColor3 = T.Bg, Text = buttonText,
                Font = Enum.Font.GothamBold, TextSize = 9, TextColor3 = T.Text, AutoButtonColor = false, Parent = frame,
            }, {corner(3), stroke(T.LineStrong, 1)})
            hoverable(btn, T.Bg, T.Hover)
            btn.MouseButton1Click:Connect(onClick)
        end
        return detailLabel
    end

    local function rebuild()
        for _, child in ipairs(Scroll:GetChildren()) do
            if not child:IsA("UIListLayout") then child:Destroy() end
        end
        live, order = {}, 0

        local features = Features.activeList()
        local counts = Features.counts()
        header(string.format("ACTIVE FEATURES  (%d)  -  %d connections, %d loops, %d instances", #features, counts.conns, counts.tasks, counts.instances))
        if #features == 0 then row("Nothing is running.", "", nil, nil, true) end
        for _, rec in ipairs(features) do
            local label = row(rec.label, "", "STOP", function() Features.deactivate(rec.key) end)
            local function update()
                label.Text = string.format("%d res  %.0fs", #rec.conns + #rec.tasks + #rec.instances + #rec.props, os.clock() - rec.since)
            end
            update()
            table.insert(live, update)
        end

        local jobs = Hub.Jobs
        header("BACKGROUND TASKS  (" .. #Hub.runningJobs() .. " running)")
        if #jobs == 0 then row("No background tasks.", "", nil, nil, true) end
        for _, job in ipairs(jobs) do
            local running = not job.finished
            local label = row("#" .. job.id .. "  " .. job.name, "", running and "CANCEL" or nil, function() Hub.cancelJob(job) end, not running)
            local function update()
                local elapsed = (job.ended or os.clock()) - job.started
                label.Text = string.format("%s%s  %.0fs", job.status, job.detail and (" " .. job.detail) or "", elapsed)
            end
            update()
            if running then table.insert(live, update) end
        end

        header("RECENT COMMANDS")
        local total = #Hub.Recent
        if total == 0 then row("Nothing run yet.", "", nil, nil, true) end
        for i = total, math.max(1, total - 5), -1 do
            local entry = Hub.Recent[i]
            row((entry.ok and "+  " or "x  ") .. entry.line, Hub.stamp(entry.time) .. (entry.count > 1 and ("  x" .. entry.count) or ""), "AGAIN", function()
                execute(entry.line)
            end)
        end

        header("ERRORS AND WARNINGS  (" .. #Hub.Errors .. ")", #Hub.Errors > 0 and "CLEAR" or nil, function()
            Hub.Errors = {}
            Hub.changed("errors")
        end)
        local issues = #Hub.Errors
        if issues == 0 then row("No errors or warnings.", "", nil, nil, true) end
        for i = issues, math.max(1, issues - 5), -1 do
            local entry = Hub.Errors[i]
            row(entry.kind:upper() .. "  " .. entry.source .. "  -  " .. entry.message .. (entry.count > 1 and ("  x" .. entry.count) or ""),
                Hub.stamp(entry.time) .. "  " .. entry.class, nil, nil, entry.kind == "warning")
        end
    end

    local dirty, queued = true, false
    local function showing()
        return Page.Visible and Main.Visible and not Minimized
    end
    local function markDirty()
        dirty = true
        if queued or not showing() then return end
        queued = true
        task.delay(0.12, function()
            queued = false
            if dirty and showing() then
                dirty = false
                rebuild()
            end
        end)
    end
    for _, topic in ipairs({"features", "jobs", "recent", "errors"}) do Hub.on(topic, markDirty) end

    local function refreshPerformance()
        FpsLabel.Text = string.format("%.0f", Hub.Fps)
        PingLabel.Text = Hub.Ping
        MemoryLabel.Text = string.format("%.0f MB", Stats:GetTotalMemoryUsageMb())
        local ok, count = pcall(function() return Stats.InstanceCount end)
        InstanceLabel.Text = ok and tostring(count) or "n/a"
    end
    Hub.on("second", function()
        if not showing() then return end
        refreshPerformance()
        for _, update in ipairs(live) do update() end
    end)
    Hub.PageShow.Activity = function()
        dirty = false
        rebuild()
        refreshPerformance()
    end
end

do
    local FILE = "VeloxHubCommands_Profiles.json"
    local FIELDS = {
        Glass = {"number", 0, 0.9}, Dim = {"number", 0, 0.9}, Tone = {"number", 1, #Tones}, UIScale = {"number", 0.7, 1.3},
        Key = {"string"}, KeepFocus = {"boolean"}, Notify = {"boolean"}, Timestamps = {"boolean"}, BgImage = {"string"},
        Favorites = {"table"}, CustomAliases = {"table"}, Shortcuts = {"table"},
    }
    local DEFAULTS = {
        Glass = 0.25, Dim = 0.6, Tone = 1, UIScale = 1, Key = "RightShift", KeepFocus = false, Notify = true, Timestamps = false,
        BgImage = "", Favorites = {}, CustomAliases = {}, Shortcuts = {},
    }
    local KEPT_ON_RESET = {Key = true, Favorites = true, CustomAliases = true, Shortcuts = true}
    local store = {}

    Profiles.persistent = (writefile and readfile and isfile) ~= nil

    local function copyValue(value)
        if type(value) ~= "table" then return value end
        local copy = {}
        for key, item in pairs(value) do copy[key] = item end
        return copy
    end

    local function validName(name)
        return type(name) == "string" and #name >= 1 and #name <= 24 and name:match("^[%w _%-]+$") ~= nil
    end

    local function validate(source)
        if type(source) ~= "table" then return nil, "Those settings are not valid" end
        local clean = {}
        for key, rule in pairs(FIELDS) do
            local value = source[key]
            if value ~= nil then
                if type(value) ~= rule[1] then return nil, key .. " has the wrong type (expected " .. rule[1] .. ")" end
                if rule[1] == "number" and (value ~= value or value < rule[2] or value > rule[3]) then
                    return nil, string.format("%s must be between %s and %s", key, rule[2], rule[3])
                end
                clean[key] = copyValue(value)
            end
        end
        if clean.Key and not pcall(function() return Enum.KeyCode[clean.Key] end) then
            return nil, "Key is not a valid key name"
        end
        if clean.Favorites then
            local favorites = {}
            for _, name in ipairs(clean.Favorites) do
                if type(name) == "string" and Commands[name] and not table.find(favorites, name) then table.insert(favorites, name) end
            end
            clean.Favorites = favorites
        end
        if clean.CustomAliases then
            local map = {}
            for alias, target in pairs(clean.CustomAliases) do
                local builtin = Aliases[alias] and not Settings.CustomAliases[alias]
                if type(alias) == "string" and type(target) == "string" and alias:match("^[%w_]+$") and #alias <= 20
                    and Commands[target] and not Commands[alias] and not builtin then
                    map[alias] = target
                end
            end
            clean.CustomAliases = map
        end
        if clean.Shortcuts then
            local map = {}
            for name, line in pairs(clean.Shortcuts) do
                if type(name) == "string" and type(line) == "string" and name:match("^[%w_]+$") and #name <= 20
                    and not Commands[name] and not Aliases[name] then
                    map[name] = line
                end
            end
            clean.Shortcuts = map
        end
        return clean
    end

    local function complete(clean)
        local full = {}
        for key in pairs(FIELDS) do
            if clean[key] ~= nil then full[key] = copyValue(clean[key]) else full[key] = copyValue(DEFAULTS[key]) end
        end
        return full
    end

    local function persist()
        if not Profiles.persistent then return false end
        return (pcall(function()
            writefile(FILE, HttpService:JSONEncode({version = 1, profiles = store}))
        end))
    end

    pcall(function()
        if Profiles.persistent and isfile(FILE) then
            local decoded = HttpService:JSONDecode(readfile(FILE))
            for name, entry in pairs(decoded.profiles or {}) do
                if validName(name) and type(entry) == "table" then
                    local clean = validate(entry.settings)
                    if clean then store[name] = {settings = clean, saved = tonumber(entry.saved) or os.time()} end
                end
            end
        end
    end)

    function Profiles.snapshot()
        local snapshot = {}
        for key in pairs(FIELDS) do snapshot[key] = copyValue(Settings[key]) end
        return snapshot
    end

    function Profiles.exists(name)
        return store[name] ~= nil
    end

    function Profiles.list()
        local names = {}
        for name in pairs(store) do table.insert(names, name) end
        table.sort(names)
        return names
    end

    function Hub.applySettings(values)
        local previousAliases = {}
        local previousImage = Settings.BgImage
        for alias in pairs(Settings.CustomAliases) do table.insert(previousAliases, alias) end
        for key in pairs(FIELDS) do
            if values[key] ~= nil then Settings[key] = copyValue(values[key]) end
        end
        for _, alias in ipairs(previousAliases) do
            if not Settings.CustomAliases[alias] then Aliases[alias] = nil end
        end
        for alias, target in pairs(Settings.CustomAliases) do Aliases[alias] = target end
        applyTone(Settings.Tone)
        applyGlass()
        Shade.BackgroundTransparency = 1 - Settings.Dim
        refreshScale()
        pcall(function() ToggleKey = Enum.KeyCode[Settings.Key] end)
        HintLabel.Text = "[" .. ToggleKey.Name .. "] toggle"
        for _, key in ipairs({"Glass", "Dim", "Tone", "UIScale", "KeepFocus", "Notify", "Timestamps"}) do syncSetting(key) end
        if Settings.BgImage ~= previousImage then setBackground(Settings.BgImage, true) end
        Hub.invalidateIndex()
        Hub.changed("favorites")
        Hub.changed("commands")
        queueSave()
    end

    function Profiles.save(name, overwrite)
        if not validName(name) then return false, "Profile names can use letters, numbers, spaces, - and _ (24 characters max)" end
        if store[name] and not overwrite then return false, "exists" end
        local previous = store[name]
        store[name] = {settings = Profiles.snapshot(), saved = os.time()}
        local stored = persist()
        local verb = previous and "updated" or "saved"
        if stored or not Profiles.persistent then
            return true, "Profile '" .. name .. "' " .. verb .. (Profiles.persistent and "" or " for this session only (file access is unavailable)")
        end
        return true, "Profile '" .. name .. "' " .. verb .. " but could not be written to a file"
    end

    function Profiles.load(name)
        local entry = store[name]
        if not entry then return false, "Profile not found: " .. name end
        local clean, problem = validate(entry.settings)
        if not clean then return false, "Profile '" .. name .. "' is invalid: " .. problem end
        Hub.applySettings(complete(clean))
        return true, "Profile '" .. name .. "' loaded"
    end

    function Profiles.delete(name)
        if not store[name] then return false, "Profile not found: " .. name end
        store[name] = nil
        persist()
        return true, "Profile '" .. name .. "' deleted"
    end

    function Profiles.rename(name, newName)
        if not store[name] then return false, "Profile not found: " .. name end
        if not validName(newName) then return false, "Profile names can use letters, numbers, spaces, - and _ (24 characters max)" end
        if store[newName] then return false, "A profile named '" .. newName .. "' already exists" end
        store[newName] = store[name]
        store[name] = nil
        persist()
        return true, "Profile '" .. name .. "' renamed to '" .. newName .. "'"
    end

    function Profiles.export(name)
        local settings
        if name then
            local entry = store[name]
            if not entry then return nil, "Profile not found: " .. name end
            settings = complete(entry.settings)
        else
            settings = Profiles.snapshot()
        end
        return HttpService:JSONEncode({velox = VERSION, settings = settings})
    end

    function Profiles.importText(text)
        local ok, decoded = pcall(function() return HttpService:JSONDecode(text) end)
        if not ok or type(decoded) ~= "table" then return false, "That text is not valid exported settings" end
        local clean, problem = validate(decoded.settings or decoded)
        if not clean then return false, "Import rejected: " .. problem end
        Hub.applySettings(clean)
        return true, "Settings imported"
    end

    function Profiles.reset()
        local values = {}
        for key, default in pairs(DEFAULTS) do
            if not KEPT_ON_RESET[key] then values[key] = copyValue(default) end
        end
        Hub.applySettings(values)
        return true, "Settings reset (your key, favorites, aliases and shortcuts were kept)"
    end
end

local IgnoreToggleUntil = 0

do
    local Page = newPage("Settings")
    newTab("Settings", 5)

    text(Page, "Settings", UDim2.fromOffset(20, 14), UDim2.new(1, -40, 0, 22), 18, T.Text, Enum.Font.GothamBold)
    text(Page, "Everything here is saved automatically.", UDim2.fromOffset(20, 36), UDim2.new(1, -40, 0, 14), 11, T.Sub)

    local Scroll = make("ScrollingFrame", {
        Size = UDim2.new(1, -28, 1, -68), Position = UDim2.fromOffset(14, 60), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ScrollBarImageColor3 = T.Accent, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = Page,
    }, {make("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder})})
    onAccent(function() Scroll.ScrollBarImageColor3 = T.Accent end)

    local order = 0
    local function card(height)
        order += 1
        local frame = make("Frame", {
            Size = UDim2.new(1, -8, 0, height), BackgroundColor3 = T.Raised, BorderSizePixel = 0, LayoutOrder = order, Parent = Scroll,
        }, {corner(4), stroke(T.Line, 1)})
        glass(frame, 0.15)
        return frame
    end

    local function heading(title)
        order += 1
        text(Scroll, title, UDim2.new(), UDim2.new(1, -8, 0, 22), 10, T.Faint, Enum.Font.GothamBold, {
            LayoutOrder = order, TextYAlignment = Enum.TextYAlignment.Bottom,
        })
    end

    local function button(parent, label, position, size, primary)
        local btn = make("TextButton", {
            Size = size, Position = position, BackgroundColor3 = T.Raised, Text = label, Font = Enum.Font.GothamMedium, TextSize = 12,
            TextColor3 = T.Text, AutoButtonColor = false, Parent = parent,
        }, {corner(4), stroke(T.LineStrong, 1)})
        if primary then
            onAccent(function()
                btn.BackgroundColor3 = T.Accent
                btn.TextColor3 = T.OnAccent
            end)
            btn.MouseEnter:Connect(function() tween(btn, 0.12, {BackgroundColor3 = T.Accent:Lerp(gray(255), 0.25)}) end)
            btn.MouseLeave:Connect(function() tween(btn, 0.12, {BackgroundColor3 = T.Accent}) end)
        else
            hoverable(btn, T.Raised, T.Hover)
        end
        return btn
    end

    local function toggle(title, desc, key)
        local frame = card(58)
        text(frame, title, UDim2.fromOffset(14, 10), UDim2.new(1, -90, 0, 16), 13, T.Text, Enum.Font.GothamBold)
        text(frame, desc, UDim2.fromOffset(14, 30), UDim2.new(1, -90, 0, 16), 11, T.Sub, Enum.Font.Gotham, {
            TextTruncate = Enum.TextTruncate.AtEnd,
        })
        local track = make("TextButton", {
            Size = UDim2.fromOffset(40, 20), Position = UDim2.new(1, -56, 0.5, -10), BackgroundColor3 = T.Line, Text = "",
            AutoButtonColor = false, Parent = frame,
        }, {corner(4), stroke(T.LineStrong, 1)})
        local knob = make("Frame", {
            Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = T.Text, BorderSizePixel = 0, Parent = track,
        }, {corner(3)})
        local function render()
            local on = Settings[key] == true
            tween(track, 0.15, {BackgroundColor3 = on and T.Accent or T.Line})
            tween(knob, 0.15, {Position = UDim2.fromOffset(on and 23 or 3, 3), BackgroundColor3 = on and T.OnAccent or T.Text})
        end
        onAccent(render)
        SettingSync[key] = render
        track.MouseButton1Click:Connect(function()
            Settings[key] = not Settings[key]
            render()
            queueSave()
        end)
    end

    heading("APPEARANCE")
    local bgCard = card(134)
    text(bgCard, "Background Image", UDim2.fromOffset(14, 10), UDim2.new(1, -28, 0, 16), 13, T.Text, Enum.Font.GothamBold)
    text(bgCard, "Image ID, rbxassetid://..., a direct image URL, or a file name from your executor's workspace folder.",
        UDim2.fromOffset(14, 28), UDim2.new(1, -28, 0, 28), 11, T.Sub, Enum.Font.Gotham, {
            TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
        })
    local box = make("TextBox", {
        Size = UDim2.new(1, -28, 0, 30), Position = UDim2.fromOffset(14, 62), BackgroundColor3 = T.Bg, BackgroundTransparency = 0.3,
        Text = Settings.BgImage, PlaceholderText = "rbxassetid://123456789  or  https://i.imgur.com/xxxx.png", PlaceholderColor3 = T.Faint,
        Font = Enum.Font.Code, TextSize = 12, TextColor3 = T.Text, ClearTextOnFocus = false, ClipsDescendants = true,
        TextXAlignment = Enum.TextXAlignment.Left, Parent = bgCard,
    }, {corner(4), stroke(T.Line, 1), make("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10)})})
    local applyBtn = button(bgCard, "Apply", UDim2.fromOffset(14, 100), UDim2.fromOffset(90, 28), true)
    local removeBtn = button(bgCard, "Remove", UDim2.fromOffset(112, 100), UDim2.fromOffset(90, 28), false)
    local status = text(bgCard, "", UDim2.fromOffset(214, 100), UDim2.new(1, -228, 0, 28), 11, T.Sub, Enum.Font.Gotham, {
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local function setStatus(message, color)
        status.Text = message
        status.TextColor3 = color or T.Sub
    end

    local function resolveImage(source)
        source = (source:gsub("^%s+", ""):gsub("%s+$", ""))
        if source == "" then return nil, "Empty" end
        if source:match("^%d+$") then return "rbxassetid://" .. source end
        if source:match("^rbxassetid://") or source:match("^rbxasset://") or source:match("^rbxthumb://") then return source end
        local getAsset = getcustomasset or getsynasset
        if source:match("^https?://") then
            if not (writefile and getAsset) then return nil, "Executor lacks writefile or getcustomasset" end
            local okGet, data = pcall(function() return game:HttpGet(source) end)
            if not okGet or not data or #data == 0 then return nil, "Download failed" end
            local fileName = "velox_bg_" .. os.time() .. math.random(100, 999) .. ".png"
            if not pcall(writefile, fileName, data) then return nil, "Could not write file" end
            local okAsset, asset = pcall(getAsset, fileName)
            if okAsset and asset then return asset end
            return nil, "getcustomasset failed"
        end
        if isfile and getAsset and isfile(source) then
            local okAsset, asset = pcall(getAsset, source)
            if okAsset and asset then return asset end
        end
        return nil, "Unrecognized source"
    end

    setBackground = function(source, silent)
        source = ((source or ""):gsub("^%s+", ""):gsub("%s+$", ""))
        if source == "" then
            BgImage.Image = ""
            BgImage.Visible = false
            Shade.Visible = false
            Settings.BgImage = ""
            box.Text = ""
            queueSave()
            if not silent then setStatus("Background removed", T.Sub) end
            return
        end
        setStatus("Loading...", T.Sub)
        task.spawn(function()
            local asset, err = resolveImage(source)
            if not asset then
                setStatus("✖  " .. tostring(err), T.Text)
                if not silent then fail("Background: " .. tostring(err)) end
                return
            end
            BgImage.Image = asset
            BgImage.ImageTransparency = 1
            BgImage.Visible = true
            Shade.Visible = true
            tween(BgImage, 0.6, {ImageTransparency = 0})
            Settings.BgImage = source
            box.Text = source
            queueSave()
            setStatus("✔  Background applied", T.Text)
        end)
    end

    applyBtn.MouseButton1Click:Connect(function() setBackground(box.Text) end)
    removeBtn.MouseButton1Click:Connect(function() setBackground("") end)
    box.FocusLost:Connect(function(enter)
        if enter then setBackground(box.Text) end
    end)

    local function slider(title, minValue, maxValue, key, decimals, onChange)
        local frame = card(58)
        text(frame, title, UDim2.fromOffset(14, 10), UDim2.new(0.6, 0, 0, 16), 13, T.Text, Enum.Font.GothamBold)
        local valueLabel = text(frame, "", UDim2.new(1, -74, 0, 10), UDim2.fromOffset(60, 16), 12, T.Sub, Enum.Font.Code, {
            TextXAlignment = Enum.TextXAlignment.Right,
        })
        local track = make("Frame", {
            Size = UDim2.new(1, -28, 0, 4), Position = UDim2.fromOffset(14, 40), BackgroundColor3 = T.Line, BorderSizePixel = 0, Parent = frame,
        }, {corner(2)})
        local fill = make("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = T.Accent, BorderSizePixel = 0, Parent = track}, {corner(2)})
        onAccent(function() fill.BackgroundColor3 = T.Accent end)
        local knob = make("Frame", {
            Size = UDim2.fromOffset(8, 16), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5),
            BackgroundColor3 = T.Text, BorderSizePixel = 0, Parent = track,
        }, {corner(2)})
        local hit = make("TextButton", {
            Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0, 0, 0.5, -13), BackgroundTransparency = 1, Text = "", Parent = track,
        })

        local function render(value)
            local a = math.clamp((value - minValue) / (maxValue - minValue), 0, 1)
            fill.Size = UDim2.fromScale(a, 1)
            knob.Position = UDim2.fromScale(a, 0.5)
            valueLabel.Text = string.format("%." .. decimals .. "f", value)
        end
        SettingSync[key] = function() render(Settings[key]) end
        render(Settings[key])

        local dragging = false
        local function setFromX(x)
            local a = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
            local m = 10 ^ decimals
            local value = math.floor((minValue + (maxValue - minValue) * a) * m + 0.5) / m
            Settings[key] = value
            render(value)
            onChange(value)
        end
        hit.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                tween(knob, 0.1, {Size = UDim2.fromOffset(10, 20)})
                setFromX(input.Position.X)
            end
        end)
        bind(UserInputService.InputChanged, function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                setFromX(input.Position.X)
            end
        end)
        bind(UserInputService.InputEnded, function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
                dragging = false
                tween(knob, 0.12, {Size = UDim2.fromOffset(8, 16)})
            end
        end)
    end

    slider("Window Transparency", 0, 0.9, "Glass", 2, function()
        applyGlass()
        queueSave()
    end)
    slider("Background Darkness", 0, 0.9, "Dim", 2, function(value)
        Shade.BackgroundTransparency = 1 - value
        queueSave()
    end)
    slider("Window Size", 0.7, 1.3, "UIScale", 2, function()
        refreshScale()
        queueSave()
    end)

    local toneCard = card(92)
    text(toneCard, "Highlight Shade", UDim2.fromOffset(14, 10), UDim2.new(1, -28, 0, 16), 13, T.Text, Enum.Font.GothamBold)
    text(toneCard, "Shade used for switched-on buttons and sliders. Everything stays black and white.", UDim2.fromOffset(14, 28), UDim2.new(1, -28, 0, 14), 11, T.Sub)
    local swatches = {}
    local function refreshSwatches()
        for i, swatch in ipairs(swatches) do
            local selected = i == Settings.Tone
            swatch.btn.Text = (selected and "● " or "") .. swatch.name
            tween(swatch.ring, 0.15, {Transparency = selected and 0 or 1})
        end
    end
    for i, tone in ipairs(Tones) do
        local btn = make("TextButton", {
            Size = UDim2.fromOffset(74, 34), Position = UDim2.fromOffset(14 + (i - 1) * 82, 50), BackgroundColor3 = gray(tone[2]),
            Text = tone[1], Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = tone[2] > 120 and gray(10) or gray(245),
            AutoButtonColor = false, Parent = toneCard,
        }, {corner(4)})
        local ring = stroke(gray(255), 2, 1)
        ring.Parent = btn
        swatches[i] = {btn = btn, ring = ring, name = tone[1]}
        btn.MouseButton1Click:Connect(function()
            Settings.Tone = i
            applyTone(i)
            refreshSwatches()
            queueSave()
        end)
    end
    SettingSync.Tone = refreshSwatches
    refreshSwatches()

    heading("BEHAVIOR")
    local keyCard = card(54)
    text(keyCard, "Show / Hide Key", UDim2.fromOffset(14, 9), UDim2.new(0.6, 0, 0, 16), 13, T.Text, Enum.Font.GothamBold)
    text(keyCard, "Click the button, then press the key you want.", UDim2.fromOffset(14, 28), UDim2.new(0.6, 0, 0, 14), 11, T.Sub)
    local keyBtn = button(keyCard, ToggleKey.Name, UDim2.new(1, -134, 0.5, -14), UDim2.fromOffset(120, 28), false)
    keyBtn.MouseButton1Click:Connect(function()
        ListeningForKey = true
        keyBtn.Text = "Press a key..."
    end)
    bind(UserInputService.InputBegan, function(input)
        if not ListeningForKey or input.UserInputType ~= Enum.UserInputType.Keyboard then return end
        ListeningForKey = false
        IgnoreToggleUntil = os.clock() + 0.25
        if input.KeyCode ~= Enum.KeyCode.Escape then
            ToggleKey = input.KeyCode
            Settings.Key = input.KeyCode.Name
            queueSave()
            HintLabel.Text = "[" .. ToggleKey.Name .. "] toggle"
        end
        keyBtn.Text = ToggleKey.Name
    end)

    toggle("Notifications", "Show a small pop-up when the window is hidden or minimized.", "Notify")
    toggle("Stay in Command Box", "Keep typing after Enter. Game keys like WASD stay blocked while on.", "KeepFocus")
    toggle("Show Time in Output", "Put the time next to each command you run in Run Commands.", "Timestamps")

    heading("PROFILES")
    local profileCard = card(200)
    text(profileCard, "Setting Profiles", UDim2.fromOffset(14, 10), UDim2.new(1, -28, 0, 16), 13, T.Text, Enum.Font.GothamBold)
    text(profileCard, "Save your look and behavior, load it later, or share it as text.", UDim2.fromOffset(14, 28), UDim2.new(1, -28, 0, 14), 11, T.Sub)
    local function field(y, placeholder)
        return make("TextBox", {
            Size = UDim2.new(1, -28, 0, 28), Position = UDim2.fromOffset(14, y), BackgroundColor3 = T.Bg, BackgroundTransparency = 0.3, Text = "",
            PlaceholderText = placeholder, PlaceholderColor3 = T.Faint, Font = Enum.Font.Code, TextSize = 12, TextColor3 = T.Text,
            ClearTextOnFocus = false, ClipsDescendants = true, TextXAlignment = Enum.TextXAlignment.Left, Parent = profileCard,
        }, {corner(4), stroke(T.Line, 1), make("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10)})})
    end
    local nameBox = field(48, "Profile name")
    local extraBox = field(82, "New name (for Rename) or exported settings text (for Import)")
    local profileStatus = text(profileCard, "", UDim2.fromOffset(14, 178), UDim2.new(1, -28, 0, 14), 11, T.Sub, Enum.Font.Gotham, {
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local function say(ok, message)
        profileStatus.Text = message
        profileStatus.TextColor3 = ok and T.Text or T.Sub
    end
    local function trimText(value)
        return (value:gsub("^%s+", ""):gsub("%s+$", ""))
    end

    local buttons = {}
    for i, label in ipairs({"Save", "Load", "Delete", "Rename", "Export", "Import"}) do
        buttons[label] = button(profileCard, label, UDim2.fromOffset(14 + (i - 1) * 82, 116), UDim2.fromOffset(76, 28), false)
    end

    local chipRow = make("ScrollingFrame", {
        Size = UDim2.new(1, -28, 0, 24), Position = UDim2.fromOffset(14, 150), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X,
        ScrollingDirection = Enum.ScrollingDirection.X, Parent = profileCard,
    }, {make("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
        VerticalAlignment = Enum.VerticalAlignment.Center,
    })})
    local function refreshProfiles()
        for _, child in ipairs(chipRow:GetChildren()) do
            if child:IsA("TextButton") then child:Destroy() end
        end
        for index, name in ipairs(Profiles.list()) do
            local chip = make("TextButton", {
                Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = T.Bg, Text = name,
                Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = T.Sub, AutoButtonColor = false, LayoutOrder = index, Parent = chipRow,
            }, {corner(4), stroke(T.Line, 1), make("UIPadding", {PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9)})})
            hoverable(chip, T.Bg, T.Hover)
            chip.MouseButton1Click:Connect(function() nameBox.Text = name end)
        end
    end

    local armed = {}
    local function guardedClick(label, needsConfirm, action)
        local btn = buttons[label]
        btn.MouseButton1Click:Connect(function()
            if needsConfirm() and not armed[label] then
                armed[label] = true
                btn.Text = "Sure?"
                task.delay(3, function()
                    if armed[label] then
                        armed[label] = nil
                        btn.Text = label
                    end
                end)
                return
            end
            armed[label] = nil
            btn.Text = label
            action()
        end)
    end

    guardedClick("Save", function() return Profiles.exists(trimText(nameBox.Text)) end, function()
        local ok, message = Profiles.save(trimText(nameBox.Text), true)
        say(ok, message)
        refreshProfiles()
    end)
    guardedClick("Load", function() return false end, function()
        local ok, message = Profiles.load(trimText(nameBox.Text))
        say(ok, message)
    end)
    guardedClick("Delete", function() return Profiles.exists(trimText(nameBox.Text)) end, function()
        local ok, message = Profiles.delete(trimText(nameBox.Text))
        say(ok, message)
        refreshProfiles()
    end)
    guardedClick("Rename", function() return false end, function()
        local ok, message = Profiles.rename(trimText(nameBox.Text), trimText(extraBox.Text))
        if ok then
            nameBox.Text = trimText(extraBox.Text)
            extraBox.Text = ""
        end
        say(ok, message)
        refreshProfiles()
    end)
    guardedClick("Export", function() return false end, function()
        local name = trimText(nameBox.Text)
        local json, problem = Profiles.export(name ~= "" and name or nil)
        if not json then return say(false, problem) end
        if setclipboard then
            setclipboard(json)
            say(true, "Settings copied to your clipboard")
        else
            extraBox.Text = json
            say(true, "Clipboard unavailable. The settings text is in the box below.")
        end
    end)
    guardedClick("Import", function() return true end, function()
        local ok, message = Profiles.importText(extraBox.Text)
        say(ok, message)
    end)
    refreshProfiles()
    if not Profiles.persistent then say(true, "File access is unavailable, so profiles last for this session only.") end

    heading("RESET")
    local resetCard = card(54)
    text(resetCard, "Reset Settings", UDim2.fromOffset(14, 9), UDim2.new(0.6, 0, 0, 16), 13, T.Text, Enum.Font.GothamBold)
    text(resetCard, "Put the look and behavior back to normal. Key, favorites and shortcuts are kept.", UDim2.fromOffset(14, 28), UDim2.new(0.75, 0, 0, 14), 11, T.Sub)
    local resetBtn = button(resetCard, "Reset", UDim2.new(1, -104, 0.5, -14), UDim2.fromOffset(90, 28), false)
    local resetArmed = false
    resetBtn.MouseButton1Click:Connect(function()
        if not resetArmed then
            resetArmed = true
            resetBtn.Text = "Sure?"
            task.delay(3, function()
                if resetArmed then
                    resetArmed = false
                    resetBtn.Text = "Reset"
                end
            end)
            return
        end
        resetArmed = false
        resetBtn.Text = "Reset"
        local _, message = Profiles.reset()
        success(message)
    end)
end

do
    local function tagChar(char)
        local head = char:WaitForChild("Head", 5)
        if not head or head:FindFirstChild("VeloxOwnerTag") then return end
        local board = make("BillboardGui", {
            Name = "VeloxOwnerTag", Size = UDim2.fromOffset(84, 22), StudsOffset = Vector3.new(0, 3.2, 0), AlwaysOnTop = true,
            Adornee = head, Parent = head,
        })
        make("TextLabel", {
            Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.Bg, BackgroundTransparency = 0.1, Text = "OWNER", Font = Enum.Font.GothamBold,
            TextSize = 12, TextColor3 = T.Text, Parent = board,
        }, {corner(3), stroke(T.LineStrong, 1)})
    end
    local function watch(p)
        if not isOwner(p.Name) then return end
        if p.Character then task.spawn(tagChar, p.Character) end
        bind(p.CharacterAdded, tagChar)
    end
    for _, p in ipairs(Players:GetPlayers()) do watch(p) end
    bind(Players.PlayerAdded, watch)
    onCleanup(function()
        for _, p in ipairs(Players:GetPlayers()) do
            local head = p.Character and p.Character:FindFirstChild("Head")
            local tag = head and head:FindFirstChild("VeloxOwnerTag")
            if tag then tag:Destroy() end
        end
    end)
end

local function setVisible(visible)
    Shown = visible
    if visible then
        Main.Visible = true
        tween(Scale, 0.35, {Scale = calcScale()}, Enum.EasingStyle.Back)
    else
        local tw = tween(Scale, 0.18, {Scale = 0}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        tw.Completed:Connect(function()
            if not Shown then Main.Visible = false end
        end)
    end
end

Unload = function(animate)
    if animate then
        Shown = false
        tween(Scale, 0.2, {Scale = 0}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        task.wait(0.22)
    end
    pcall(Hub.cancelAllJobs)
    pcall(Features.stopAll)
    Hub.Pending = nil
    for _, fn in ipairs(Cleanups) do pcall(fn) end
    for _, connection in ipairs(Conns) do pcall(function() connection:Disconnect() end) end
    Hub.Second = {}
    pcall(function() Gui:Destroy() end)
    if Env.VeloxHubCommandsUnload == Unload then Env.VeloxHubCommandsUnload = nil end
end

local MinimizeBusy = false
local function setMinimized(value)
    if value == Minimized or MinimizeBusy then return end
    MinimizeBusy = true
    task.delay(0.32, function() MinimizeBusy = false end)
    Minimized = value
    setMinIcon(value)
    local shift = UDim2.fromOffset(0, (HEIGHT - TOP_H) / 2 * calcScale())
    if value then
        Sidebar.Visible = false
        Content.Visible = false
        tween(Main, 0.3, {Size = UDim2.fromOffset(WIDTH, TOP_H), Position = Main.Position - shift}, Enum.EasingStyle.Quint)
    else
        tween(Main, 0.3, {Size = UDim2.fromOffset(WIDTH, HEIGHT), Position = Main.Position + shift}, Enum.EasingStyle.Quint)
        task.delay(0.12, function()
            if not Minimized then
                Sidebar.Visible = true
                Content.Visible = true
                local onShow = Hub.PageShow[CurrentTab]
                if onShow then onShow() end
            end
        end)
    end
end
Hub.setMinimized = setMinimized

function Hub.showWindow()
    if not Shown then setVisible(true) end
end

function Hub.reloadUI()
    Minimized = false
    setMinIcon(false)
    Main.Size = UDim2.fromOffset(WIDTH, HEIGHT)
    Main.Position = UDim2.fromScale(0.5, 0.5)
    Sidebar.Visible = true
    Content.Visible = true
    Scale.Scale = calcScale()
    applyGlass()
    Hub.invalidateIndex()
    local tab = CurrentTab
    CurrentTab = nil
    selectTab(tab or "Home")
    for _, topic in ipairs({"features", "jobs", "recent", "errors", "favorites", "commands"}) do Hub.changed(topic) end
end

do
    local ROW_H, MAX_ROWS, POOL = 36, 8, 30
    local isOpen, results, selected = false, {}, 1

    local Backdrop = make("TextButton", {
        Name = "PaletteBackdrop", Size = UDim2.fromScale(1, 1), BackgroundColor3 = gray(0), BackgroundTransparency = 0.45, Text = "",
        AutoButtonColor = false, Visible = false, ZIndex = 50, Parent = Main,
    }, {corner(8)})
    local Panel = make("Frame", {
        Name = "Palette", Size = UDim2.fromOffset(470, 120), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 62),
        BackgroundColor3 = T.Panel, BorderSizePixel = 0, Visible = false, ZIndex = 51, Parent = Main,
    }, {corner(6), stroke(T.LineStrong, 1)})

    text(Panel, "›", UDim2.fromOffset(16, 0), UDim2.fromOffset(14, 42), 20, T.Sub, Enum.Font.GothamBold)
    local Box = make("TextBox", {
        Size = UDim2.new(1, -56, 0, 42), Position = UDim2.fromOffset(36, 0), BackgroundTransparency = 1, Text = "",
        PlaceholderText = "Search commands by name, alias or what they do", PlaceholderColor3 = T.Faint, Font = Enum.Font.Gotham,
        TextSize = 14, TextColor3 = T.Text, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, Parent = Panel,
    })
    make("Frame", {Size = UDim2.new(1, 0, 0, 1), Position = UDim2.fromOffset(0, 42), BackgroundColor3 = T.Line, BorderSizePixel = 0, Parent = Panel})
    local List = make("ScrollingFrame", {
        Size = UDim2.new(1, 0, 0, ROW_H), Position = UDim2.fromOffset(0, 46), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ScrollBarImageColor3 = T.Accent, CanvasSize = UDim2.new(), Parent = Panel,
    })
    onAccent(function() List.ScrollBarImageColor3 = T.Accent end)
    local Message = text(Panel, "", UDim2.fromOffset(16, 46), UDim2.new(1, -32, 0, ROW_H), 12, T.Faint, Enum.Font.Gotham, {Visible = false})
    local Footer = text(Panel, "", UDim2.new(0, 16, 1, -24), UDim2.new(1, -32, 0, 18), 10, T.Faint, Enum.Font.Code)

    local rows = {}
    local activate, setSelected

    local function getRow(index)
        if rows[index] then return rows[index] end
        local btn = make("TextButton", {
            Size = UDim2.new(1, -8, 0, ROW_H - 2), Position = UDim2.fromOffset(4, (index - 1) * ROW_H), BackgroundColor3 = T.Panel,
            Text = "", AutoButtonColor = false, Visible = false, Parent = List,
        }, {corner(4)})
        local usage = text(btn, "", UDim2.fromOffset(12, 0), UDim2.new(0.4, 0, 1, 0), 12, T.Text, Enum.Font.Code, {TextTruncate = Enum.TextTruncate.AtEnd})
        local desc = text(btn, "", UDim2.new(0.4, 16, 0, 0), UDim2.new(0.6, -110, 1, 0), 11, T.Sub, Enum.Font.Gotham, {TextTruncate = Enum.TextTruncate.AtEnd})
        local tag = text(btn, "", UDim2.new(1, -96, 0, 0), UDim2.fromOffset(86, ROW_H - 2), 9, T.Faint, Enum.Font.GothamBold, {
            TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd,
        })
        btn.MouseEnter:Connect(function() setSelected(index, false) end)
        btn.MouseButton1Click:Connect(function()
            selected = index
            activate()
        end)
        rows[index] = {btn = btn, usage = usage, desc = desc, tag = tag}
        return rows[index]
    end

    local function emptyResults()
        if not Hub.Index then Hub.buildIndex() end
        local byName = {}
        for _, entry in ipairs(Hub.Index) do byName[entry.name] = entry end
        local list, seen = {}, {}
        local function add(name)
            local entry = byName[name]
            if entry and not seen[name] then
                seen[name] = true
                table.insert(list, entry)
            end
        end
        for _, name in ipairs(Settings.Favorites) do add(name) end
        for i = #Hub.Recent, 1, -1 do
            local first = (Hub.Recent[i].line:match("^(%S+)") or ""):lower()
            local cmd = Commands[first] or Commands[Aliases[first]]
            if cmd then add(cmd.name) end
            if #list >= 14 then break end
        end
        for _, name in ipairs({"help", "fly", "noclip", "speed", "esp", "fullbright", "stopall"}) do add(name) end
        return list
    end

    setSelected = function(index, scroll)
        if #results == 0 then return end
        selected = math.clamp(index, 1, #results)
        for i = 1, math.min(#results, POOL) do
            rows[i].btn.BackgroundColor3 = i == selected and T.Hover or T.Panel
        end
        if scroll then
            local top, bottom = (selected - 1) * ROW_H, selected * ROW_H
            local current = List.CanvasPosition.Y
            if top < current then
                List.CanvasPosition = Vector2.new(0, top)
            elseif bottom > current + ROW_H * MAX_ROWS then
                List.CanvasPosition = Vector2.new(0, bottom - ROW_H * MAX_ROWS)
            end
        end
    end

    local function render()
        local query = Box.Text
        local searching = query:match("%S") ~= nil
        results = searching and Hub.search(query, POOL) or emptyResults()
        local count = math.min(#results, POOL)
        for i = 1, POOL do
            local row = rows[i]
            if i <= count then
                row = getRow(i)
                local entry = results[i]
                row.btn.Visible = true
                row.usage.Text = entry.cmd.usage
                row.desc.Text = entry.cmd.desc
                row.tag.Text = (not searching and Hub.isFavorite(entry.name)) and "FAVORITE" or entry.cmd.cat:upper()
            elseif row then
                row.btn.Visible = false
            end
        end
        Message.Visible = count == 0
        if count == 0 then Message.Text = "No commands match '" .. query .. "'. Try a shorter word." end
        List.CanvasSize = UDim2.fromOffset(0, count * ROW_H)
        List.CanvasPosition = Vector2.new(0, 0)
        local visibleRows = math.max(1, math.min(count, MAX_ROWS))
        List.Size = UDim2.new(1, 0, 0, visibleRows * ROW_H)
        Panel.Size = UDim2.fromOffset(470, 46 + visibleRows * ROW_H + 30)
        Footer.Text = (searching and (count .. (count == 1 and " result" or " results")) or "Favorites, recent and popular commands")
            .. "   ·   Up/Down move   ·   Enter run   ·   Esc close"
        setSelected(1, false)
    end

    local function closePalette()
        if not isOpen then return end
        isOpen = false
        Backdrop.Visible = false
        Panel.Visible = false
        Box:ReleaseFocus()
    end

    activate = function()
        local entry = results[selected]
        if not entry then return end
        closePalette()
        local cmd = entry.cmd
        selectTab("Terminal")
        if cmd.required > 0 then
            Input.Text = cmd.name .. " "
            task.defer(function() Input:CaptureFocus() end)
        else
            execute(cmd.name)
        end
    end

    function Hub.openPalette()
        Hub.showWindow()
        if Minimized then Hub.setMinimized(false) end
        isOpen = true
        Backdrop.Visible = true
        Panel.Visible = true
        Box.Text = ""
        render()
        task.defer(function() Box:CaptureFocus() end)
    end

    function Hub.togglePalette()
        if isOpen then closePalette() else Hub.openPalette() end
    end

    Backdrop.MouseButton1Click:Connect(closePalette)
    Box:GetPropertyChangedSignal("Text"):Connect(function()
        if isOpen then render() end
    end)
    Box.FocusLost:Connect(function(enter)
        if enter and isOpen then activate() end
    end)
    bind(UserInputService.InputBegan, function(input)
        if not isOpen then return end
        if input.KeyCode == Enum.KeyCode.Down then
            setSelected(selected + 1, true)
        elseif input.KeyCode == Enum.KeyCode.Up then
            setSelected(selected - 1, true)
        elseif input.KeyCode == Enum.KeyCode.Escape then
            closePalette()
        end
    end)
    Hub.on("commands", function() Hub.invalidateIndex() end)
end

MinBtn.MouseButton1Click:Connect(function() setMinimized(not Minimized) end)
SearchBtn.MouseButton1Click:Connect(function() Hub.togglePalette() end)

do
    local lastClick = 0
    TopBar.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
        local now = os.clock()
        if now - lastClick < 0.35 then
            lastClick = 0
            setMinimized(not Minimized)
        else
            lastClick = now
        end
    end)
end
CloseBtn.MouseButton1Click:Connect(function() Unload(true) end)

bind(UserInputService.InputBegan, function(input, processed)
    if input.KeyCode == Enum.KeyCode.K and Main.Visible
        and (UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)) then
        Hub.togglePalette()
        return
    end
    if processed or ListeningForKey or os.clock() < IgnoreToggleUntil then return end
    if input.KeyCode == ToggleKey then setVisible(not Shown) end
end)

local function hookCamera()
    local cam = workspace.CurrentCamera
    if cam then bind(cam:GetPropertyChangedSignal("ViewportSize"), refreshScale) end
end
hookCamera()
bind(workspace:GetPropertyChangedSignal("CurrentCamera"), hookCamera)

applyTone(Settings.Tone)
applyGlass()
if Settings.BgImage ~= "" then setBackground(Settings.BgImage, true) end
selectTab("Home")
setVisible(true)
Env.VeloxHubCommandsUnload = Unload
