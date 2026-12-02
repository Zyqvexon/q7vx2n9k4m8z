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
local VERSION = "v0.4"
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
local Settings = {BgImage = "", Glass = 0.25, Dim = 0.6, Tone = 1, UIScale = 1, Key = "RightShift", KeepFocus = false, Notify = true, Shortcuts = {}}
pcall(function()
    if isfile and isfile(SAVE_FILE) then
        for key, value in pairs(HttpService:JSONDecode(readfile(SAVE_FILE))) do
            if Settings[key] ~= nil and type(value) == type(Settings[key]) then
                Settings[key] = value
            end
        end
    end
end)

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
local Active, ActiveListeners, SettingSync = {}, {}, {}
local HintLabel, ResultListener, toast
local ToggleKey = Enum.KeyCode.RightShift
local ListeningForKey = false
local Shown, Minimized = false, false
local TOP_H = 46

pcall(function()
    ToggleKey = Enum.KeyCode[Settings.Key] or Enum.KeyCode.RightShift
end)

local function setActive(key, value)
    Active[key] = value or nil
    for _, fn in ipairs(ActiveListeners) do pcall(fn) end
end

local function syncSetting(key)
    local fn = SettingSync[key]
    if fn then fn() end
end

local function category(name)
    CurrentCategory = name
    if not table.find(Categories, name) then table.insert(Categories, name) end
end

local function addCmd(name, usage, desc, fn, aliases)
    aliases = aliases or {}
    Commands[name] = {name = name, usage = usage, desc = desc, fn = fn, cat = CurrentCategory, aliases = aliases}
    for _, alias in ipairs(aliases) do Aliases[alias] = name end
end

local function numeric(name, usage, desc, apply, aliases)
    addCmd(name, usage, desc, function(args)
        local n = tonumber(args[1])
        if not n then return fail("Usage: " .. usage) end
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
    Settings = {"Settings", "Look & behavior"},
}
local TitleLabel = text(TopBar, "", UDim2.fromOffset(18, 0), UDim2.new(1, -170, 1, 0), 14, T.Text, Enum.Font.GothamBold, {
    RichText = true, TextTruncate = Enum.TextTruncate.AtEnd,
})
local function setCrumb(name)
    local title = TabInfo[name] and TabInfo[name][1] or name
    TitleLabel.Text = "VELOX HUB  " .. colored("COMMANDS", T.Sub) .. colored("   /   " .. title:upper(), T.Faint)
end
setCrumb("Home")
text(TopBar, VERSION, UDim2.new(1, -150, 0, 0), UDim2.fromOffset(66, TOP_H), 11, T.Faint, Enum.Font.Code, {TextXAlignment = Enum.TextXAlignment.Right})

local function topButton(kind, xOffset)
    local btn = make("TextButton", {
        Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, xOffset, 0.5, -14), BackgroundColor3 = T.Raised,
        Text = "", AutoButtonColor = false, Parent = TopBar,
    }, {corner(4), stroke(T.Line, 1)})
    glass(btn, 0.2)
    local parts = {}
    local function addBar(width, rotation)
        local bar = make("Frame", {
            Size = UDim2.fromOffset(width, 2), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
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

    local function section(title, y)
        text(Page, title, UDim2.fromOffset(22, y), UDim2.new(1, -44, 0, 14), 10, T.Faint, Enum.Font.GothamBold)
        make("Frame", {
            Size = UDim2.new(1, -44, 0, 1), Position = UDim2.fromOffset(22, y + 18), BackgroundColor3 = T.Line, BorderSizePixel = 0, Parent = Page,
        })
    end

    text(Page, "VELOX HUB COMMANDS", UDim2.fromOffset(22, 18), UDim2.new(1, -44, 0, 14), 10, T.Faint, Enum.Font.GothamBold)
    local Greeting = text(Page, "", UDim2.fromOffset(22, 36), UDim2.new(1, -44, 0, 20), 16, T.Sub, Enum.Font.GothamMedium)
    local NameLabel = text(Page, "", UDim2.fromOffset(22, 56), UDim2.new(1, -44, 0, 32), 26, T.Text, Enum.Font.GothamBold, {
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
    text(Page, "Use Run Commands to type commands, All Commands to browse them, or tap a toggle below.",
        UDim2.fromOffset(22, 90), UDim2.new(1, -44, 0, 26), 12, T.Sub, Enum.Font.Gotham, {
            TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
        })

    local welcomeToken = 0
    playWelcome = function()
        welcomeToken += 1
        local token = welcomeToken
        Greeting.Text, NameLabel.Text = "", ""
        task.spawn(function()
            local greeting, name = "Welcome back,", Player.Name
            for i = 1, #greeting do
                if token ~= welcomeToken then return end
                Greeting.Text = greeting:sub(1, i)
                task.wait(0.03)
            end
            for i = 1, #name do
                if token ~= welcomeToken then return end
                NameLabel.Text = name:sub(1, i) .. "_"
                task.wait(0.04)
            end
            NameLabel.Text = name
        end)
    end

    section("YOUR STATUS", 122)
    local Cards = make("Frame", {
        Size = UDim2.new(1, -44, 0, 96), Position = UDim2.fromOffset(22, 148), BackgroundTransparency = 1, Parent = Page,
    }, {make("UIGridLayout", {
        CellSize = UDim2.new(1 / 3, -6, 0, 44), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder,
    })})

    local function infoCard(title, value, order)
        local card = make("Frame", {BackgroundColor3 = T.Raised, BorderSizePixel = 0, LayoutOrder = order, Parent = Cards}, {corner(4), stroke(T.Line, 1)})
        glass(card, 0.15)
        text(card, title, UDim2.fromOffset(12, 6), UDim2.new(1, -24, 0, 12), 9, T.Faint, Enum.Font.GothamBold)
        return text(card, tostring(value), UDim2.fromOffset(12, 20), UDim2.new(1, -24, 0, 20), 13, T.Text, Enum.Font.GothamBold, {
            TextTruncate = Enum.TextTruncate.AtEnd,
        })
    end

    local executor = "Unknown"
    pcall(function()
        if identifyexecutor then executor = tostring((identifyexecutor())) end
    end)
    infoCard("USER ID", Player.UserId, 1)
    infoCard("ACCOUNT AGE", Player.AccountAge .. " days", 2)
    infoCard("EXECUTOR", executor, 3)
    local FpsLabel = infoCard("FRAME RATE", "--", 4)
    local PingLabel = infoCard("PING", "--", 5)
    local PlayersLabel = infoCard("PLAYERS ONLINE", #Players:GetPlayers() .. "/" .. Players.MaxPlayers, 6)

    local frames, last = 0, os.clock()
    bind(RunService.RenderStepped, function()
        frames += 1
        local now = os.clock()
        if now - last < 1 then return end
        if Page.Visible and Main.Visible then
            FpsLabel.Text = tostring(frames)
            PlayersLabel.Text = #Players:GetPlayers() .. "/" .. Players.MaxPlayers
            local ok, ping = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
            PingLabel.Text = ok and string.format("%.0f ms", ping) or "--"
        end
        frames, last = 0, now
    end)

    section("QUICK TOGGLES  -  tap to switch on or off", 254)
    local Chips = make("Frame", {
        Size = UDim2.new(1, -44, 0, 100), Position = UDim2.fromOffset(22, 278), BackgroundTransparency = 1, Parent = Page,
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
        onAccent(refresh)
        table.insert(ActiveListeners, refresh)
        chip.MouseEnter:Connect(function()
            if not Active[key] then tween(chip, 0.12, {BackgroundColor3 = T.Hover, TextColor3 = T.Text}) end
        end)
        chip.MouseLeave:Connect(refresh)
        chip.MouseButton1Click:Connect(function()
            execute(Active[key] and offCmd or onCmd)
        end)
    end

    local ResultLabel = text(Page, "Ready.", UDim2.fromOffset(22, 386), UDim2.new(1, -44, 0, 14), 11, T.Faint, Enum.Font.Code, {
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
    ResultListener = function(message, strong)
        ResultLabel.Text = message
        ResultLabel.TextColor3 = strong and T.Text or T.Sub
    end
end

local Output, Input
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
    local ActiveLabel = text(Header, "", UDim2.fromOffset(118, 0), UDim2.new(1, -196, 1, 0), 10, T.Faint, Enum.Font.Code, {
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local function refreshActive()
        local names = {}
        for key in pairs(Active) do table.insert(names, key) end
        table.sort(names)
        ActiveLabel.Text = #names > 0 and ("ACTIVE   " .. table.concat(names, "  ·  ")) or ""
    end
    table.insert(ActiveListeners, refreshActive)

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

    local Lines, PlainLines = {}, {}
    local lineOrder = 0
    local MAX_LINES = 300

    local function addLine(richText)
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

    local function clearOutput()
        for _, label in ipairs(Lines) do label:Destroy() end
        Lines, PlainLines = {}, {}
    end
    ClearBtn.MouseButton1Click:Connect(clearOutput)

    local ResultPrefix = {info = "·  ", ok = "✔  ", fail = "✖  "}
    local function report(kind, message)
        if ResultListener then ResultListener(ResultPrefix[kind] .. message, kind ~= "info") end
        toast(kind, message)
    end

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
        addLine("<b>" .. colored("✖  " .. esc(message), T.Text) .. "</b>")
        report("fail", message)
    end
    muted = function(message)
        addLine(colored(esc(message), T.Faint))
    end

    local History, HistoryIndex = {}, 0

    local RAW_COMMANDS = {
        runlua = true, exec = true, run = true, shortcut = true, ["repeat"] = true, after = true,
        chat = true, say = true, echo = true, notify = true, background = true, bg = true,
    }
    local LastCommand
    local shortcutDepth = 0

    local function runOne(raw)
        raw = (raw:gsub("^%s+", ""):gsub("%s+$", ""))
        if raw == "" then return end
        local args = {}
        for word in raw:gmatch("%S+") do table.insert(args, word) end
        local name = table.remove(args, 1):lower()
        local cmd = Commands[name] or Commands[Aliases[name]]
        if not cmd then
            local custom = Settings.Shortcuts[name]
            if custom and shortcutDepth < 5 then
                shortcutDepth += 1
                execute(custom .. (#args > 0 and (" " .. table.concat(args, " ")) or ""), true)
                shortcutDepth -= 1
                return
            end
            return fail("Unknown command: " .. name .. "  (type help)")
        end
        if cmd.name ~= "again" then LastCommand = raw end
        local ok, err = pcall(cmd.fn, args)
        if not ok then fail("Error: " .. tostring(err)) end
    end

    execute = function(raw, internal)
        raw = (raw:gsub("^%s+", ""):gsub("%s+$", ""))
        if raw == "" then return end
        if not internal then
            addLine(colored("›  ", T.Faint) .. colored(esc(raw), T.Text))
            table.insert(History, raw)
            if #History > 100 then table.remove(History, 1) end
            HistoryIndex = #History + 1
        end
        local first = (raw:match("^(%S+)") or ""):lower()
        if raw:find(";", 1, true) and not RAW_COMMANDS[first] then
            for part in raw:gmatch("[^;]+") do runOne(part) end
        else
            runOne(raw)
        end
    end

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

    local Loops = {}
    local function stopLoop(name)
        local loop = Loops[name]
        if loop then
            loop.on = false
            Loops[name] = nil
            setActive(name, false)
        end
    end
    local function startLoop(name, interval, step)
        stopLoop(name)
        local loop = {on = true}
        Loops[name] = loop
        setActive(name, true)
        task.spawn(function()
            while loop.on do
                local dt
                if interval then dt = task.wait(interval) else dt = RunService.Heartbeat:Wait() end
                if not loop.on then return end
                pcall(step, dt)
            end
        end)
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

    local resetters = {}
    local function onReset(fn)
        table.insert(resetters, fn)
    end
    onCleanup(function()
        for _, fn in ipairs(resetters) do pcall(fn) end
        for name in pairs(Loops) do stopLoop(name) end
    end)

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
            local query = table.concat(args, " "):lower()
            if query == "" then return fail("Usage: search <text>") end
            local found = {}
            for name, cmd in pairs(Commands) do
                if name:find(query, 1, true) or cmd.desc:lower():find(query, 1, true) then table.insert(found, name) end
            end
            table.sort(found)
            if #found == 0 then return info("No commands match '" .. query .. "'") end
            for _, name in ipairs(found) do
                addLine(colored(esc(Commands[name].usage), T.Text) .. colored("  -  " .. esc(Commands[name].desc), T.Sub))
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

        local FlySpeed, flyConn, flyVel, flyGyro = 60, nil, nil, nil
        local function stopFly()
            if flyConn then flyConn:Disconnect() flyConn = nil end
            if flyVel then flyVel:Destroy() flyVel = nil end
            if flyGyro then flyGyro:Destroy() flyGyro = nil end
            local hum = getHum()
            if hum then hum.PlatformStand = false end
            hidePad()
            setActive("fly", false)
        end
        local function startFly()
            local root, hum = getRoot(), getHum()
            if not (root and hum) then return false end
            stopFly()
            flyVel = make("BodyVelocity", {MaxForce = Vector3.new(9e9, 9e9, 9e9), Velocity = Vector3.zero, P = 1e4, Parent = root})
            flyGyro = make("BodyGyro", {MaxTorque = Vector3.new(9e9, 9e9, 9e9), P = 9e4, CFrame = root.CFrame, Parent = root})
            hum.PlatformStand = true
            flyConn = RunService.RenderStepped:Connect(function(dt)
                if not (flyVel and flyGyro) then return end
                local cam = workspace.CurrentCamera
                local current = getHum()
                if current and not current.PlatformStand then current.PlatformStand = true end
                flyVel.Velocity = flyVel.Velocity:Lerp(moveInput(cam.CFrame) * FlySpeed, math.clamp(dt * 12, 0, 1))
                flyGyro.CFrame = cam.CFrame
            end)
            showPad("unfly")
            setActive("fly", true)
            return true
        end
        bind(Player.CharacterRemoving, function()
            if flyConn then stopFly() end
        end)
        onReset(stopFly)

        addCmd("fly", "fly [speed]", "Fly around (WASD or thumbstick, on-screen UP/DOWN buttons)", function(args)
            local n = tonumber(args[1])
            if n then FlySpeed = n end
            if startFly() then success("Fly enabled (speed " .. FlySpeed .. ")") else fail("Character not found") end
        end)
        addCmd("unfly", "unfly", "Disable flight", function()
            stopFly()
            success("Fly disabled")
        end)
        numeric("flyspeed", "flyspeed <number>", "Set how fast you fly", function(n)
            FlySpeed = n
            success("Fly speed = " .. n)
        end)

        numeric("speed", "speed <number>", "Set how fast you walk", function(n)
            withHum(function(hum)
                hum.WalkSpeed = n
                success("WalkSpeed = " .. n)
            end)
        end, {"ws", "walkspeed"})

        numeric("jump", "jump <number>", "Set how high you jump", function(n)
            withHum(function(hum)
                hum.UseJumpPower = true
                hum.JumpPower = n
                success("JumpPower = " .. n)
            end)
        end, {"jp", "jumppower"})

        local noclipConn
        local function setNoclip(on)
            if noclipConn then noclipConn:Disconnect() noclipConn = nil end
            if on then
                noclipConn = RunService.Stepped:Connect(function()
                    local char = Player.Character
                    if not char then return end
                    for _, part in ipairs(char:GetDescendants()) do
                        if part:IsA("BasePart") then part.CanCollide = false end
                    end
                end)
            end
            setActive("noclip", on)
        end
        addCmd("noclip", "noclip", "Walk through walls and objects", function()
            setNoclip(true)
            success("Noclip enabled")
        end, {"nc"})
        addCmd("unnoclip", "unnoclip", "Turn off noclip", function()
            setNoclip(false)
            success("Noclip disabled")
        end, {"clip"})

        local infJump = false
        bind(UserInputService.JumpRequest, function()
            if not infJump then return end
            local hum = getHum()
            if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
        end)
        addCmd("infjump", "infjump", "Jump again while in the air", function()
            infJump = true
            setActive("infjump", true)
            success("Infinite jump enabled")
        end, {"ij"})
        addCmd("uninfjump", "uninfjump", "Disable infinite jump", function()
            infJump = false
            setActive("infjump", false)
            success("Infinite jump disabled")
        end)
        onReset(function()
            setNoclip(false)
            infJump = false
            setActive("infjump", false)
        end)

        addCmd("fastwalk", "fastwalk [boost]", "Walk faster by moving in tiny steps", function(args)
            local speed = tonumber(args[1]) or 1
            startLoop("fastwalk", nil, function(dt)
                local hum, char = getHum(), Player.Character
                if hum and char and hum.MoveDirection.Magnitude > 0 then
                    char:TranslateBy(hum.MoveDirection * speed * dt * 10)
                end
            end)
            success("Fast walk enabled (boost " .. speed .. ")")
        end, {"tpwalk", "tpw"})
        addCmd("unfastwalk", "unfastwalk", "Turn off fast walk", function()
            stopLoop("fastwalk")
            success("Fast walk disabled")
        end, {"untpwalk"})

        numeric("lockspeed", "lockspeed <number>", "Keep your walk speed fixed, even if the game changes it", function(n)
            startLoop("lockspeed", nil, function()
                local hum = getHum()
                if hum then hum.WalkSpeed = n end
            end)
            success("Locked WalkSpeed = " .. n)
        end, {"loopspeed"})
        addCmd("unlockspeed", "unlockspeed", "Let the game control your walk speed again", function()
            stopLoop("lockspeed")
            success("WalkSpeed unlocked")
        end, {"unloopspeed"})
        numeric("lockjump", "lockjump <number>", "Keep your jump power fixed, even if the game changes it", function(n)
            startLoop("lockjump", nil, function()
                local hum = getHum()
                if hum then
                    hum.UseJumpPower = true
                    hum.JumpPower = n
                end
            end)
            success("Locked JumpPower = " .. n)
        end, {"loopjump"})
        addCmd("unlockjump", "unlockjump", "Let the game control your jump power again", function()
            stopLoop("lockjump")
            success("JumpPower unlocked")
        end, {"unloopjump"})

        addCmd("autojump", "autojump", "Keep jumping automatically", function()
            startLoop("autojump", 0.1, function()
                local hum = getHum()
                if hum then hum.Jump = true end
            end)
            success("AutoJump enabled")
        end)
        addCmd("unautojump", "unautojump", "Stop jumping automatically", function()
            stopLoop("autojump")
            success("AutoJump disabled")
        end)

        addCmd("autowalk", "autowalk", "Walk forward automatically", function()
            startLoop("autowalk", nil, function()
                local hum = getHum()
                if hum then hum:Move(Vector3.new(0, 0, -1), true) end
            end)
            success("AutoWalk enabled")
        end)
        addCmd("unautowalk", "unautowalk", "Stop walking forward automatically", function()
            stopLoop("autowalk")
            local hum = getHum()
            if hum then hum:Move(Vector3.zero, true) end
            success("AutoWalk disabled")
        end)

    end

    do
        local sprintOn, sprintSpeed, sprintBase = false, 32, nil
        bind(UserInputService.InputBegan, function(input, processed)
            if not sprintOn or processed or input.KeyCode ~= Enum.KeyCode.LeftShift then return end
            local hum = getHum()
            if hum and not sprintBase then
                sprintBase = hum.WalkSpeed
                hum.WalkSpeed = sprintSpeed
            end
        end)
        bind(UserInputService.InputEnded, function(input)
            if input.KeyCode ~= Enum.KeyCode.LeftShift or not sprintBase then return end
            local hum = getHum()
            if hum then hum.WalkSpeed = sprintBase end
            sprintBase = nil
        end)
        addCmd("sprint", "sprint [speed]", "Hold Left Shift to run faster", function(args)
            sprintSpeed = tonumber(args[1]) or 32
            sprintOn = true
            setActive("sprint", true)
            success("Sprint enabled (" .. sprintSpeed .. ")")
        end)
        addCmd("unsprint", "unsprint", "Disable sprint", function()
            sprintOn = false
            setActive("sprint", false)
            success("Sprint disabled")
        end)
        onReset(function()
            sprintOn = false
            setActive("sprint", false)
        end)

        local airPart
        local function stopAirwalk()
            stopLoop("airwalk")
            if airPart then airPart:Destroy() airPart = nil end
        end
        addCmd("airwalk", "airwalk", "Walk on an invisible platform that follows you", function()
            stopAirwalk()
            if not getRoot() then return fail("Character not found") end
            airPart = make("Part", {Size = Vector3.new(7, 2, 7), Transparency = 1, Anchored = true, CanQuery = false, Parent = workspace})
            startLoop("airwalk", nil, function()
                local root = getRoot()
                if root and airPart then airPart.CFrame = root.CFrame * CFrame.new(0, -4, 0) end
            end)
            success("Airwalk enabled")
        end)
        addCmd("unairwalk", "unairwalk", "Disable airwalk", function()
            stopAirwalk()
            success("Airwalk disabled")
        end)
        onReset(stopAirwalk)

        addCmd("spin", "spin [speed]", "Spin your character", function(args)
            withRoot(function(root)
                local old = root:FindFirstChild("VeloxSpin")
                if old then old:Destroy() end
                make("BodyAngularVelocity", {
                    Name = "VeloxSpin", MaxTorque = Vector3.new(0, 9e9, 0),
                    AngularVelocity = Vector3.new(0, tonumber(args[1]) or 10, 0), Parent = root,
                })
                success("Spinning")
            end)
        end)
        addCmd("unspin", "unspin", "Stop spinning", function()
            withRoot(function(root)
                local spin = root:FindFirstChild("VeloxSpin")
                if spin then spin:Destroy() end
                success("Spin stopped")
            end)
        end)
        onReset(function()
            local root = getRoot()
            local spin = root and root:FindFirstChild("VeloxSpin")
            if spin then spin:Destroy() end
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
                if hum then hum.Health = 0 end
                local char = Player.CharacterAdded:Wait()
                local newRoot = char:WaitForChild("HumanoidRootPart", 5)
                if newRoot then
                    task.wait(0.1)
                    newRoot.CFrame = cf
                    success("Respawned")
                end
            end)
        end)

        local spawnCFrame
        bind(Player.CharacterAdded, function(char)
            if not spawnCFrame then return end
            local root = char:WaitForChild("HumanoidRootPart", 5)
            if root then
                task.wait(0.1)
                root.CFrame = spawnCFrame
            end
        end)
        addCmd("setspawn", "setspawn", "Always respawn at your current position", function()
            withRoot(function(root)
                spawnCFrame = root.CFrame
                success("Spawn point saved")
            end)
        end)
        addCmd("unsetspawn", "unsetspawn", "Use the default spawn again", function()
            spawnCFrame = nil
            success("Spawn point cleared")
        end)
        onReset(function() spawnCFrame = nil end)

        addCmd("heal", "heal", "Restore your health", function()
            withHum(function(hum)
                hum.Health = hum.MaxHealth
                success("Healed")
            end)
        end)

        numeric("hipheight", "hipheight <number>", "Raise or lower your character off the ground", function(n)
            withHum(function(hum)
                hum.HipHeight = n
                success("HipHeight = " .. n)
            end)
        end)

        numeric("scale", "scale <number>", "Resize your character (R15 only)", function(n)
            withHum(function(hum)
                local changed = 0
                for _, name in ipairs({"BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale"}) do
                    local value = hum:FindFirstChild(name)
                    if value then
                        value.Value = n
                        changed += 1
                    end
                end
                if changed == 0 then fail("R15 scale values not found") else success("Scale = " .. n) end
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

        local invisStore = {}
        addCmd("invisible", "invisible", "Make your character invisible (only for you)", function()
            local char = Player.Character
            if not char then return fail("Character not found") end
            for _, part in ipairs(char:GetDescendants()) do
                if (part:IsA("BasePart") or part:IsA("Decal")) and part.Name ~= "HumanoidRootPart" then
                    if invisStore[part] == nil then invisStore[part] = part.Transparency end
                    part.Transparency = 1
                end
            end
            success("Invisible (client-side)")
        end, {"invis"})
        local function restoreVisible()
            for part, value in pairs(invisStore) do
                if part.Parent then part.Transparency = value end
            end
            invisStore = {}
        end
        addCmd("visible", "visible", "Make your character visible again", function()
            restoreVisible()
            success("Visible")
        end, {"vis"})
        onReset(restoreVisible)

        addCmd("freeze", "freeze", "Freeze your character in place", function()
            local char = Player.Character
            if not char then return fail("Character not found") end
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then part.Anchored = true end
            end
            success("Frozen")
        end)
        addCmd("unfreeze", "unfreeze", "Unfreeze your character", function()
            local char = Player.Character
            if not char then return fail("Character not found") end
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then part.Anchored = false end
            end
            success("Unfrozen")
        end, {"thaw"})

        local godParts = {}
        addCmd("god", "god", "Make nearby kill bricks harmless (only for you)", function()
            withRoot(function(root)
                local changed = 0
                for _, part in ipairs(workspace:GetPartBoundsInRadius(root.Position, 12)) do
                    if part.CanTouch and not part:IsDescendantOf(Player.Character) and part ~= workspace.Terrain then
                        local ok = pcall(function() part.CanTouch = false end)
                        if ok then
                            godParts[part] = true
                            changed += 1
                        end
                    end
                end
                success("Disabled touch on " .. changed .. " nearby parts")
            end)
        end)
        local function restoreGod()
            for part in pairs(godParts) do
                if part.Parent then pcall(function() part.CanTouch = true end) end
            end
            godParts = {}
        end
        addCmd("ungod", "ungod", "Make kill bricks dangerous again", function()
            restoreGod()
            success("God disabled")
        end)
        onReset(restoreGod)

        addCmd("norotate", "norotate", "Stop your character from turning by itself", function()
            withHum(function(hum)
                hum.AutoRotate = false
                success("AutoRotate off")
            end)
        end)
        addCmd("rotate", "rotate", "Let your character turn by itself again", function()
            withHum(function(hum)
                hum.AutoRotate = true
                success("AutoRotate on")
            end)
        end)
        addCmd("platformstand", "platformstand", "Make your character go limp", function()
            withHum(function(hum)
                hum.PlatformStand = true
                success("PlatformStand on")
            end)
        end)
        addCmd("unplatformstand", "unplatformstand", "Make your character stand normally again", function()
            withHum(function(hum)
                hum.PlatformStand = false
                success("PlatformStand off")
            end)
        end)

        addCmd("noanim", "noanim", "Turn off walking and jumping animations", function()
            local animate = Player.Character and Player.Character:FindFirstChild("Animate")
            if animate then
                animate.Disabled = true
                success("Animations disabled")
            else
                fail("Animate script not found")
            end
        end)
        addCmd("anims", "anims", "Turn walking and jumping animations back on", function()
            local animate = Player.Character and Player.Character:FindFirstChild("Animate")
            if animate then
                animate.Disabled = false
                success("Animations enabled")
            else
                fail("Animate script not found")
            end
        end)

        local animTrack
        addCmd("anim", "anim <id>", "Play an animation by ID", function(args)
            local id = args[1] and args[1]:match("^%d+$")
            if not id then return fail("Usage: anim <animation id>") end
            withHum(function(hum)
                if animTrack then animTrack:Stop() end
                local animation = make("Animation", {AnimationId = "rbxassetid://" .. id})
                local ok, track = pcall(function() return hum:LoadAnimation(animation) end)
                if not ok then return fail("Could not load animation") end
                animTrack = track
                track:Play()
                success("Playing animation " .. id)
            end)
        end)
        addCmd("stopanim", "stopanim", "Stop all playing animations", function()
            if animTrack then animTrack:Stop() animTrack = nil end
            local hum = getHum()
            if hum then
                for _, track in ipairs(hum:GetPlayingAnimationTracks()) do track:Stop() end
            end
            success("Animations stopped")
        end)
    end

    category("Teleport")
    do

        addCmd("goto", "goto <player>", "Teleport to a player", function(args)
            local target = needPlayer(args)
            if not target then return end
            local root, targetRoot = getRoot(), rootOf(target)
            if not (root and targetRoot) then return fail("Character missing") end
            remember()
            root.CFrame = targetRoot.CFrame * CFrame.new(0, 0, 3)
            success("Teleported to " .. target.Name)
        end, {"to", "tp"})

        addCmd("visit", "visit <player> [seconds]", "Teleport to a player and come back after a delay", function(args)
            local target = needPlayer(args)
            if not target then return end
            local root, targetRoot = getRoot(), rootOf(target)
            if not (root and targetRoot) then return fail("Character missing") end
            local back = root.CFrame
            root.CFrame = targetRoot.CFrame
            task.wait(tonumber(args[2]) or 1)
            root.CFrame = back
            success("Returned")
        end, {"tt"})

        addCmd("gotopos", "gotopos <x> <y> <z>", "Teleport to exact coordinates", function(args)
            local x, y, z = tonumber(args[1]), tonumber(args[2]), tonumber(args[3])
            if not (x and y and z) then return fail("Usage: gotopos <x> <y> <z>") end
            withRoot(function(root)
                remember()
                root.CFrame = CFrame.new(x, y, z)
                success("Teleported")
            end)
        end, {"tpto", "tppos"})

        addCmd("clicktp", "clicktp", "Get a tool that teleports you where you click", function()
            if Player.Backpack:FindFirstChild("ClickTP") then return info("ClickTP is already in your backpack") end
            local tool = make("Tool", {Name = "ClickTP", RequiresHandle = false, Parent = Player.Backpack})
            tool.Activated:Connect(function()
                local root, mouse = getRoot(), Player:GetMouse()
                if root and mouse.Hit then
                    remember()
                    root.CFrame = CFrame.new(mouse.Hit.Position + Vector3.new(0, 3, 0))
                end
            end)
            success("ClickTP tool added to your backpack")
        end, {"ctp"})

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

        local Waypoints = {}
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
    end

    category("Camera & Screen")
    do

        addCmd("spectate", "spectate <player>", "Watch another player's view", function(args)
            local target = needPlayer(args)
            if not target then return end
            local hum = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
            if not hum then return fail("Character missing") end
            workspace.CurrentCamera.CameraSubject = hum
            success("Viewing " .. target.Name)
        end, {"view"})
        addCmd("unspectate", "unspectate", "Go back to your own view", function()
            local hum = getHum()
            if hum then workspace.CurrentCamera.CameraSubject = hum end
            success("Camera restored")
        end, {"unview"})

        numeric("fov", "fov <number>", "Set the camera field of view (lens zoom)", function(n)
            workspace.CurrentCamera.FieldOfView = n
            success("FOV = " .. n)
        end)
        numeric("zoom", "zoom <number>", "Set how far you can zoom the camera out", function(n)
            Player.CameraMaxZoomDistance = n
            success("Max zoom = " .. n)
        end)
        addCmd("firstperson", "firstperson", "Lock first-person view", function()
            Player.CameraMode = Enum.CameraMode.LockFirstPerson
            success("First person")
        end)
        addCmd("thirdperson", "thirdperson", "Return to the normal camera", function()
            Player.CameraMode = Enum.CameraMode.Classic
            success("Third person")
        end)
        addCmd("fixcamera", "fixcamera", "Fix a stuck or broken camera", function()
            local cam = workspace.CurrentCamera
            cam.CameraType = Enum.CameraType.Custom
            local hum = getHum()
            if hum then cam.CameraSubject = hum end
            Player.CameraMode = Enum.CameraMode.Classic
            Player.CameraMinZoomDistance = 0.5
            Player.CameraMaxZoomDistance = 300
            success("Camera fixed")
        end, {"fixcam"})

        local freecam = {on = false}
        local function stopFreecam()
            if not freecam.on then return end
            freecam.on = false
            setActive("freecam", false)
            if freecam.conn then freecam.conn:Disconnect() freecam.conn = nil end
            if freecam.look then freecam.look:Disconnect() freecam.look = nil end
            hidePad()
            local cam = workspace.CurrentCamera
            cam.CameraType = Enum.CameraType.Custom
            local hum = getHum()
            if hum then cam.CameraSubject = hum end
            local root = getRoot()
            if root then root.Anchored = false end
            UserInputService.MouseBehavior = Enum.MouseBehavior.Default
        end
        addCmd("freecam", "freecam", "Detach the camera (move like fly, right mouse or drag to look)", function()
            stopFreecam()
            local cam = workspace.CurrentCamera
            local root = getRoot()
            if root then root.Anchored = true end
            local pitch, yaw = cam.CFrame:ToOrientation()
            local position = cam.CFrame.Position
            cam.CameraType = Enum.CameraType.Scriptable
            freecam.on = true
            setActive("freecam", true)
            freecam.conn = RunService.RenderStepped:Connect(function(dt)
                if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
                    UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
                    local delta = UserInputService:GetMouseDelta()
                    yaw -= delta.X * 0.004
                    pitch = math.clamp(pitch - delta.Y * 0.004, -1.5, 1.5)
                else
                    UserInputService.MouseBehavior = Enum.MouseBehavior.Default
                end
                local look = CFrame.fromOrientation(pitch, yaw, 0)
                local dir = moveInput(look)
                if dir.Magnitude > 0 then
                    position += dir * (keyDown(Enum.KeyCode.LeftShift) and 120 or 40) * dt
                end
                cam.CFrame = CFrame.new(position) * look.Rotation
            end)
            freecam.look = UserInputService.InputChanged:Connect(function(input, processed)
                if processed or input.UserInputType ~= Enum.UserInputType.Touch then return end
                yaw -= input.Delta.X * 0.005
                pitch = math.clamp(pitch - input.Delta.Y * 0.005, -1.5, 1.5)
            end)
            showPad("unfreecam")
            success("Freecam enabled")
        end, {"fc"})
        addCmd("unfreecam", "unfreecam", "Return the camera to your character", function()
            stopFreecam()
            success("Freecam disabled")
        end, {"unfc"})
        onReset(stopFreecam)

        addCmd("hideui", "hideui", "Hide the game's own interface", function()
            for _, gui in ipairs(Player.PlayerGui:GetChildren()) do
                if gui:IsA("ScreenGui") and gui ~= Gui and gui.Enabled then
                    gui.Enabled = false
                    gui:SetAttribute("VeloxHidden", true)
                end
            end
            success("Game GUIs hidden")
        end, {"hidegui"})
        local function restoreGui()
            for _, gui in ipairs(Player.PlayerGui:GetChildren()) do
                if gui:IsA("ScreenGui") and gui:GetAttribute("VeloxHidden") then
                    gui.Enabled = true
                    gui:SetAttribute("VeloxHidden", nil)
                end
            end
        end
        addCmd("showui", "showui", "Bring the game's interface back", function()
            restoreGui()
            success("Game GUIs restored")
        end, {"showgui"})
        onReset(restoreGui)
    end

    category("World")
    do

        local savedLight
        local function setFullbright(on)
            if on then
                savedLight = savedLight or {Lighting.Brightness, Lighting.ClockTime, Lighting.FogEnd, Lighting.GlobalShadows, Lighting.Ambient}
                Lighting.Brightness, Lighting.ClockTime, Lighting.FogEnd, Lighting.GlobalShadows = 2, 14, 1e6, false
                Lighting.Ambient = gray(180)
            elseif savedLight then
                Lighting.Brightness, Lighting.ClockTime, Lighting.FogEnd, Lighting.GlobalShadows, Lighting.Ambient = table.unpack(savedLight)
                savedLight = nil
            end
            setActive("fullbright", on)
        end
        addCmd("fullbright", "fullbright", "Remove darkness and fog", function()
            setFullbright(true)
            success("Fullbright enabled")
        end, {"fb"})
        addCmd("unfullbright", "unfullbright", "Bring the normal lighting back", function()
            setFullbright(false)
            success("Lighting restored")
        end, {"unfb"})
        onReset(function() setFullbright(false) end)

        numeric("gravity", "gravity <number>", "Set workspace gravity", function(n)
            workspace.Gravity = n
            success("Gravity = " .. n)
        end)
        numeric("time", "time <0-24>", "Set the time of day", function(n)
            Lighting.ClockTime = n
            success("ClockTime = " .. n)
        end)
        addCmd("day", "day", "Set the time to day", function()
            Lighting.ClockTime = 14
            success("It is day")
        end)
        addCmd("night", "night", "Set the time to night", function()
            Lighting.ClockTime = 0
            success("It is night")
        end)
        numeric("brightness", "brightness <number>", "Set lighting brightness", function(n)
            Lighting.Brightness = n
            success("Brightness = " .. n)
        end)
        addCmd("nofog", "nofog", "Remove fog", function()
            Lighting.FogStart = 1e9
            Lighting.FogEnd = 1e9
            success("Fog removed")
        end)
        addCmd("noshadows", "noshadows", "Disable global shadows", function()
            Lighting.GlobalShadows = false
            success("Shadows off")
        end)
        addCmd("shadows", "shadows", "Enable global shadows", function()
            Lighting.GlobalShadows = true
            success("Shadows on")
        end)

        local xray = {}
        addCmd("xray", "xray", "See through walls (client-side)", function()
            local count = 0
            for _, part in ipairs(workspace:GetDescendants()) do
                if part:IsA("BasePart") and not (Player.Character and part:IsDescendantOf(Player.Character)) then
                    if xray[part] == nil then xray[part] = part.LocalTransparencyModifier end
                    part.LocalTransparencyModifier = 0.7
                    count += 1
                end
            end
            setActive("xray", true)
            success("X-ray on (" .. count .. " parts)")
        end)
        local function stopXray()
            for part, value in pairs(xray) do
                if part.Parent then part.LocalTransparencyModifier = value end
            end
            xray = {}
            setActive("xray", false)
        end
        addCmd("unxray", "unxray", "Disable x-ray", function()
            stopXray()
            success("X-ray off")
        end)
        onReset(stopXray)

        addCmd("unlockparts", "unlockparts", "Unlock every locked part in the map", function()
            local count = 0
            for _, part in ipairs(workspace:GetDescendants()) do
                if part:IsA("BasePart") and part.Locked then
                    part.Locked = false
                    count += 1
                end
            end
            success("Unlocked " .. count .. " parts")
        end, {"unlock"})

        addCmd("delete", "delete <name>", "Remove objects with this name (only you see the change)", function(args)
            local name = (args[1] or ""):lower()
            if name == "" then return fail("Usage: delete <name>") end
            local count = 0
            for _, obj in ipairs(workspace:GetDescendants()) do
                if obj.Name:lower() == name and not isProtected(obj) then
                    pcall(function() obj:Destroy() end)
                    count += 1
                end
            end
            success("Deleted " .. count .. " objects")
        end)
        addCmd("deleteclass", "deleteclass <ClassName>", "Remove every object of a type, e.g. Decal", function(args)
            if not args[1] then return fail("Usage: deleteclass <ClassName>") end
            local count = 0
            for _, obj in ipairs(workspace:GetDescendants()) do
                local ok, match = pcall(function() return obj:IsA(args[1]) end)
                if ok and match and not isProtected(obj) then
                    pcall(function() obj:Destroy() end)
                    count += 1
                end
            end
            success("Deleted " .. count .. " objects")
        end, {"delclass"})
        addCmd("countparts", "countparts", "Count the parts in the map", function()
            local parts, total = 0, 0
            for _, obj in ipairs(workspace:GetDescendants()) do
                total += 1
                if obj:IsA("BasePart") then parts += 1 end
            end
            success(parts .. " parts / " .. total .. " objects")
        end, {"partcount"})
    end

    category("ESP & Highlights")
    do

        local espObjs, espConns = {}, {}
        local function stopESP()
            for _, connection in ipairs(espConns) do pcall(function() connection:Disconnect() end) end
            for _, obj in ipairs(espObjs) do pcall(function() obj:Destroy() end) end
            espConns, espObjs = {}, {}
            setActive("esp", false)
        end
        local function addESP(p)
            if p == Player then return end
            local function apply(char)
                local head = char:WaitForChild("Head", 5)
                if not head then return end
                local highlight = make("Highlight", {FillTransparency = 0.75, FillColor = gray(235), OutlineColor = gray(255), Parent = char})
                local board = make("BillboardGui", {
                    Size = UDim2.fromOffset(110, 26), StudsOffset = Vector3.new(0, 2.5, 0), AlwaysOnTop = true, Adornee = head, Parent = head,
                })
                text(board, p.DisplayName, UDim2.new(), UDim2.fromScale(1, 1), 14, gray(255), Enum.Font.GothamBold, {
                    TextScaled = true, TextStrokeTransparency = 0.4, TextStrokeColor3 = gray(0), TextXAlignment = Enum.TextXAlignment.Center,
                })
                table.insert(espObjs, highlight)
                table.insert(espObjs, board)
            end
            if p.Character then task.spawn(apply, p.Character) end
            table.insert(espConns, p.CharacterAdded:Connect(apply))
        end
        addCmd("esp", "esp", "See players through walls (outline and name)", function()
            stopESP()
            for _, p in ipairs(Players:GetPlayers()) do addESP(p) end
            table.insert(espConns, Players.PlayerAdded:Connect(addESP))
            setActive("esp", true)
            success("ESP enabled")
        end)
        addCmd("unesp", "unesp", "Disable ESP", function()
            stopESP()
            success("ESP disabled")
        end)
        onReset(stopESP)

        local function highlightKind(kind, on)
            local count = 0
            for _, obj in ipairs(workspace:GetDescendants()) do
                if obj:IsA(kind) and obj.Parent then
                    local target = obj.Parent
                    if target:IsA("Attachment") then target = target.Parent end
                    if target then
                        local existing = target:FindFirstChild("VeloxHL")
                        if on and not existing then
                            make("Highlight", {Name = "VeloxHL", FillColor = gray(235), OutlineColor = gray(255), FillTransparency = 0.7, Parent = target})
                            count += 1
                        elseif not on and existing then
                            existing:Destroy()
                            count += 1
                        end
                    end
                end
            end
            return count
        end
        addCmd("espclick", "espclick", "Highlight everything you can click", function() success("Highlighted " .. highlightKind("ClickDetector", true)) end, {"cdesp"})
        addCmd("unespclick", "unespclick", "Remove the click highlights", function() success("Removed " .. highlightKind("ClickDetector", false)) end, {"uncdesp"})
        addCmd("espprompt", "espprompt", "Highlight interaction prompts (the press-E things)", function() success("Highlighted " .. highlightKind("ProximityPrompt", true)) end, {"ppesp"})
        addCmd("unespprompt", "unespprompt", "Remove the prompt highlights", function() success("Removed " .. highlightKind("ProximityPrompt", false)) end, {"unppesp"})
        addCmd("esptouch", "esptouch", "Highlight parts that react when touched", function() success("Highlighted " .. highlightKind("TouchTransmitter", true)) end, {"tiesp"})
        addCmd("unesptouch", "unesptouch", "Remove the touch highlights", function() success("Removed " .. highlightKind("TouchTransmitter", false)) end, {"untiesp"})
        addCmd("espobject", "espobject <name>", "Highlight every object with this name", function(args)
            local name = (args[1] or ""):lower()
            if name == "" then return fail("Usage: espobject <name>") end
            local count = 0
            for _, obj in ipairs(workspace:GetDescendants()) do
                if obj.Name:lower() == name and (obj:IsA("BasePart") or obj:IsA("Model")) and not obj:FindFirstChild("VeloxHL") then
                    make("Highlight", {Name = "VeloxHL", FillColor = gray(235), OutlineColor = gray(255), FillTransparency = 0.7, Parent = obj})
                    count += 1
                end
            end
            success("Highlighted " .. count .. " objects")
        end, {"partesp"})
        local function clearHighlights()
            local count = 0
            for _, obj in ipairs(workspace:GetDescendants()) do
                if obj.Name == "VeloxHL" then
                    obj:Destroy()
                    count += 1
                end
            end
            return count
        end
        addCmd("clearhighlights", "clearhighlights", "Remove every highlight added by Velox Hub", function()
            success("Removed " .. clearHighlights() .. " highlights")
        end, {"unpartesp"})
        onReset(clearHighlights)
    end

    category("Tools & Interaction")
    do

        addCmd("clickall", "clickall", "Click every clickable object in the map", function()
            if not fireclickdetector then return fail("Executor does not support fireclickdetector") end
            local count = 0
            for _, obj in ipairs(workspace:GetDescendants()) do
                if obj:IsA("ClickDetector") then
                    count += 1
                    pcall(fireclickdetector, obj)
                end
            end
            success("Fired " .. count .. " click detectors")
        end, {"fcd"})
        addCmd("promptall", "promptall", "Trigger every interaction prompt in the map", function()
            if not fireproximityprompt then return fail("Executor does not support fireproximityprompt") end
            local count = 0
            for _, obj in ipairs(workspace:GetDescendants()) do
                if obj:IsA("ProximityPrompt") then
                    count += 1
                    pcall(fireproximityprompt, obj)
                end
            end
            success("Fired " .. count .. " proximity prompts")
        end, {"fpp"})
        addCmd("touchall", "touchall", "Touch every touch-sensitive part in the map", function()
            if not firetouchinterest then return fail("Executor does not support firetouchinterest") end
            local root = getRoot()
            if not root then return fail("Character not found") end
            local count = 0
            for _, obj in ipairs(workspace:GetDescendants()) do
                if obj:IsA("TouchTransmitter") and obj.Parent:IsA("BasePart") then
                    count += 1
                    pcall(function()
                        firetouchinterest(root, obj.Parent, 0)
                        firetouchinterest(root, obj.Parent, 1)
                    end)
                end
            end
            success("Fired " .. count .. " touch interests")
        end, {"fti"})

        local function backpackTools()
            local list = {}
            for _, tool in ipairs(Player.Backpack:GetChildren()) do
                if tool:IsA("Tool") then table.insert(list, tool) end
            end
            return list
        end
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
            startLoop("autoclick", 1 / cps, function() mouse1click() end)
            success("AutoClick enabled (" .. cps .. " CPS)")
        end)
        addCmd("unautoclick", "unautoclick", "Disable AutoClick", function()
            stopLoop("autoclick")
            success("AutoClick disabled")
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

        addCmd("antifling", "antifling", "Stop other players from flinging you", function()
            startLoop("antifling", nil, function()
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= Player and p.Character then
                        for _, part in ipairs(p.Character:GetChildren()) do
                            if part:IsA("BasePart") then
                                part.CanCollide = false
                                part.AssemblyLinearVelocity = Vector3.zero
                                part.AssemblyAngularVelocity = Vector3.zero
                            end
                        end
                    end
                end
            end)
            setActive("antifling", true)
            success("AntiFling enabled")
        end)
        addCmd("unantifling", "unantifling", "Disable AntiFling", function()
            stopLoop("antifling")
            setActive("antifling", false)
            success("AntiFling disabled")
        end)
        onReset(function() setActive("antifling", false) end)
    end

    category("Server & Safety")
    do

        local blockKick, blockTeleport, bypassTeleport, hooked = false, false, false, false
        local function ensureHook()
            if hooked then return true end
            if not (hookmetamethod and newcclosure and getnamecallmethod) then return false end
            local original
            original = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
                local method = getnamecallmethod():lower()
                if blockKick and self == Player and method == "kick" then return end
                if blockTeleport and not bypassTeleport and self == TeleportService
                    and (method == "teleport" or method == "teleporttoplaceinstance" or method == "teleportasync") then
                    return
                end
                return original(self, ...)
            end))
            hooked = true
            return true
        end
        local function teleportToServer(jobId)
            bypassTeleport = true
            local ok, err = pcall(function()
                if jobId == game.JobId and #Players:GetPlayers() <= 1 then
                    TeleportService:Teleport(game.PlaceId, Player)
                else
                    TeleportService:TeleportToPlaceInstance(game.PlaceId, jobId, Player)
                end
            end)
            task.delay(3, function() bypassTeleport = false end)
            return ok, err
        end

        addCmd("antikick", "antikick", "Block attempts to kick you (client-side)", function()
            if not ensureHook() then return fail("Executor does not support hookmetamethod") end
            blockKick = true
            success("AntiKick enabled")
        end)
        addCmd("unantikick", "unantikick", "Stop blocking kick attempts", function()
            blockKick = false
            success("AntiKick disabled")
        end)
        addCmd("antiteleport", "antiteleport", "Block attempts to teleport you away (client-side)", function()
            if not ensureHook() then return fail("Executor does not support hookmetamethod") end
            blockTeleport = true
            success("AntiTeleport enabled")
        end)
        addCmd("unantiteleport", "unantiteleport", "Stop blocking teleport attempts", function()
            blockTeleport = false
            success("AntiTeleport disabled")
        end)
        onReset(function()
            blockKick, blockTeleport = false, false
        end)

        local afkConn
        addCmd("antiafk", "antiafk", "Stop the game from kicking you for being idle", function()
            if afkConn then return info("AntiAFK is already enabled") end
            afkConn = Player.Idled:Connect(function()
                VirtualUser:CaptureController()
                VirtualUser:ClickButton2(Vector2.new())
            end)
            setActive("antiafk", true)
            success("AntiAFK enabled")
        end)
        addCmd("unantiafk", "unantiafk", "Disable AntiAFK", function()
            if afkConn then afkConn:Disconnect() afkConn = nil end
            setActive("antiafk", false)
            success("AntiAFK disabled")
        end)
        onReset(function()
            if afkConn then afkConn:Disconnect() afkConn = nil end
            setActive("antiafk", false)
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

        addCmd("serverhop", "serverhop", "Join a different public server", function()
            success("Searching for a server...")
            task.spawn(function()
                local ok, result = pcall(function()
                    return HttpService:JSONDecode(game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"))
                end)
                if not ok or not result or not result.data then return fail("Could not fetch the server list") end
                local list = {}
                for _, server in ipairs(result.data) do
                    if server.id ~= game.JobId and server.playing < server.maxPlayers then table.insert(list, server.id) end
                end
                if #list == 0 then return fail("No other servers found") end
                local joined, err = teleportToServer(list[math.random(#list)])
                if not joined then fail(tostring(err)) end
            end)
        end, {"hop"})

        addCmd("joinserver", "joinserver <jobid>", "Join a specific server by its Job ID", function(args)
            if not args[1] then return fail("Usage: joinserver <jobid>") end
            success("Joining " .. args[1])
            local ok, err = teleportToServer(args[1])
            if not ok then fail(tostring(err)) end
        end, {"join"})

        addCmd("smallserver", "smallserver", "Join the emptiest public server that still has players", function()
            success("Searching for a small server...")
            task.spawn(function()
                local ok, result = pcall(function()
                    return HttpService:JSONDecode(game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"))
                end)
                if not ok or not result or not result.data then return fail("Could not fetch the server list") end
                for _, server in ipairs(result.data) do
                    if server.id ~= game.JobId and server.playing >= 1 and server.playing < server.maxPlayers then
                        local joined, err = teleportToServer(server.id)
                        if not joined then fail(tostring(err)) end
                        return
                    end
                end
                fail("No small server found")
            end)
        end)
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

        addCmd("fpsboost", "fpsboost", "Lower graphics for more FPS (cannot be undone)", function()
            pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
            local processed = 0
            for _, obj in ipairs(workspace:GetDescendants()) do
                if obj:IsA("BasePart") then
                    obj.Material = Enum.Material.Plastic
                    obj.Reflectance = 0
                elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Fire") or obj:IsA("Smoke") or obj:IsA("Sparkles") then
                    obj.Enabled = false
                end
                processed += 1
                if processed % 1000 == 0 then task.wait() end
            end
            for _, effect in ipairs(Lighting:GetChildren()) do
                if effect:IsA("PostEffect") then effect.Enabled = false end
            end
            Lighting.GlobalShadows = false
            success("FPS boost applied")
        end)
        numeric("fpscap", "fpscap <number>", "Set the FPS cap", function(n)
            if setfpscap then
                setfpscap(n)
                success("FPS cap = " .. n)
            else
                fail("Executor does not support setfpscap")
            end
        end)
        numeric("quality", "quality <1-21>", "Set the graphics quality level", function(n)
            local ok = pcall(function() settings().Rendering.QualityLevel = math.clamp(math.floor(n), 1, 21) end)
            if ok then success("Quality = " .. n) else fail("Could not set quality") end
        end)
        numeric("volume", "volume <0-10>", "Set master volume", function(n)
            local ok = pcall(function() UserSettings():GetService("UserGameSettings").MasterVolume = math.clamp(n, 0, 10) / 10 end)
            if ok then success("Volume = " .. n) else fail("Could not set volume") end
        end)

        local sound
        addCmd("playsound", "playsound <id>", "Play a sound by its audio ID (only you hear it)", function(args)
            local id = args[1] and args[1]:match("^%d+$")
            if not id then return fail("Usage: playsound <audio id>") end
            if sound then sound:Destroy() end
            sound = make("Sound", {SoundId = "rbxassetid://" .. id, Volume = 1, Parent = SoundService})
            sound:Play()
            success("Playing " .. id)
        end, {"play"})
        addCmd("stopsound", "stopsound", "Stop the sound started with playsound", function()
            if sound then sound:Destroy() sound = nil end
            success("Audio stopped")
        end, {"stopsounds"})
        onReset(function()
            if sound then sound:Destroy() sound = nil end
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
    end

    category("Movement")
    do
        addCmd("moonjump", "moonjump", "Low gravity and higher jumps", function()
            workspace.Gravity = 60
            withHum(function(hum)
                hum.UseJumpPower = true
                hum.JumpPower = 70
                success("Moon jump on (gravity 60, jump 70)")
            end)
        end)

        addCmd("resetstats", "resetstats", "Put gravity, walk speed and jump back to normal", function()
            stopLoop("lockspeed")
            stopLoop("lockjump")
            workspace.Gravity = 196.2
            withHum(function(hum)
                hum.WalkSpeed = 16
                hum.UseJumpPower = true
                hum.JumpPower = 50
                success("Gravity, speed and jump are back to normal")
            end)
        end, {"defaults"})

        local safeSpot
        addCmd("antivoid", "antivoid", "Save you from falling out of the map", function()
            safeSpot = nil
            startLoop("antivoid", 0.1, function()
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
            success("Anti-void enabled")
        end)
        addCmd("unantivoid", "unantivoid", "Turn off anti-void", function()
            stopLoop("antivoid")
            safeSpot = nil
            success("Anti-void disabled")
        end)
    end

    category("Teleport")
    do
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
    end

    category("Camera & Screen")
    do
        local spectateIndex = 0
        local function cycleSpectate(step)
            local list = {}
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= Player and p.Character and p.Character:FindFirstChildOfClass("Humanoid") then
                    table.insert(list, p)
                end
            end
            if #list == 0 then return fail("No other players to watch") end
            spectateIndex = ((spectateIndex - 1 + step) % #list) + 1
            local target = list[spectateIndex]
            workspace.CurrentCamera.CameraSubject = target.Character:FindFirstChildOfClass("Humanoid")
            success("Watching " .. target.Name .. " (" .. spectateIndex .. "/" .. #list .. ")")
        end
        addCmd("spectatenext", "spectatenext", "Watch the next player in the server", function() cycleSpectate(1) end, {"snext"})
        addCmd("spectateprev", "spectateprev", "Watch the previous player in the server", function() cycleSpectate(-1) end, {"sprev"})

        local crosshair
        local function removeCrosshair()
            if crosshair then
                crosshair:Destroy()
                crosshair = nil
            end
            setActive("crosshair", false)
        end
        addCmd("crosshair", "crosshair [size]", "Show a crosshair in the middle of the screen", function(args)
            removeCrosshair()
            local size = math.clamp(tonumber(args[1]) or 10, 4, 40)
            local gap = 4
            crosshair = make("Frame", {
                Name = "Crosshair", Size = UDim2.fromOffset(1, 1), AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Parent = Gui,
            })
            local function bar(width, height, x, y)
                make("Frame", {
                    Size = UDim2.fromOffset(width, height), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y),
                    BackgroundColor3 = gray(255), BorderSizePixel = 0, Parent = crosshair,
                }, {stroke(gray(0), 1)})
            end
            local offset = gap + size / 2
            bar(2, size, 0, -offset)
            bar(2, size, 0, offset)
            bar(size, 2, -offset, 0)
            bar(size, 2, offset, 0)
            setActive("crosshair", true)
            success("Crosshair shown")
        end)
        addCmd("uncrosshair", "uncrosshair", "Hide the crosshair", function()
            removeCrosshair()
            success("Crosshair hidden")
        end)
        onReset(removeCrosshair)

        local hud
        local function stopHud()
            if hud then
                hud.conn:Disconnect()
                hud.frame:Destroy()
                hud = nil
            end
            setActive("hud", false)
        end
        addCmd("hud", "hud", "Show FPS, ping and your coordinates on screen", function()
            stopHud()
            local frame = make("Frame", {
                Name = "Hud", Size = UDim2.fromOffset(176, 74), Position = UDim2.fromOffset(12, 64), BackgroundColor3 = T.Panel,
                BackgroundTransparency = 0.2, BorderSizePixel = 0, Parent = Gui,
            }, {corner(4), stroke(T.LineStrong, 1)})
            local label = text(frame, "", UDim2.fromOffset(10, 6), UDim2.new(1, -20, 1, -12), 12, T.Text, Enum.Font.Code, {
                TextYAlignment = Enum.TextYAlignment.Top,
            })
            local frames, last = 0, os.clock()
            local conn = RunService.RenderStepped:Connect(function()
                frames += 1
                local now = os.clock()
                if now - last < 0.5 then return end
                local fps = frames / (now - last)
                frames, last = 0, now
                local ok, ping = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
                local root = getRoot()
                local position = root and root.Position or Vector3.zero
                label.Text = string.format(
                    "FPS      %.0f\nPING     %s\nPOS      %.0f, %.0f, %.0f\nPLAYERS  %d",
                    fps, ok and string.format("%.0f ms", ping) or "--", position.X, position.Y, position.Z, #Players:GetPlayers()
                )
            end)
            hud = {frame = frame, conn = conn}
            setActive("hud", true)
            success("HUD shown")
        end)
        addCmd("unhud", "unhud", "Hide the on-screen info", function()
            stopHud()
            success("HUD hidden")
        end)
        onReset(stopHud)
    end

    category("World")
    do
        numeric("ambient", "ambient <0-255>", "Set how bright the shadows are", function(n)
            local value = math.clamp(n, 0, 255)
            Lighting.Ambient = gray(value)
            Lighting.OutdoorAmbient = gray(value)
            success("Ambient light = " .. value)
        end)
        numeric("exposure", "exposure <number>", "Set the lighting exposure", function(n)
            Lighting.ExposureCompensation = n
            success("Exposure = " .. n)
        end)

        local disabledEffects = {}
        local function restoreEffects()
            for effect in pairs(disabledEffects) do
                if effect.Parent then effect.Enabled = true end
            end
            disabledEffects = {}
        end
        addCmd("noeffects", "noeffects", "Turn off blur, bloom and other screen effects", function()
            local count = 0
            for _, container in ipairs({Lighting, workspace.CurrentCamera}) do
                for _, obj in ipairs(container:GetChildren()) do
                    if obj:IsA("PostEffect") and obj.Enabled then
                        obj.Enabled = false
                        disabledEffects[obj] = true
                        count += 1
                    end
                end
            end
            success("Turned off " .. count .. " screen effects")
        end)
        addCmd("effects", "effects", "Turn the screen effects back on", function()
            restoreEffects()
            success("Screen effects restored")
        end)
        onReset(restoreEffects)

        addCmd("freezetime", "freezetime [0-24]", "Keep the time of day fixed", function(args)
            local hour = tonumber(args[1]) or Lighting.ClockTime
            startLoop("freezetime", nil, function() Lighting.ClockTime = hour end)
            success(string.format("Time frozen at %.1f", hour))
        end)
        addCmd("unfreezetime", "unfreezetime", "Let the time of day move again", function()
            stopLoop("freezetime")
            success("Time is moving again")
        end)
    end

    category("Tools & Interaction")
    do
        addCmd("clickdelete", "clickdelete", "Get a tool that removes whatever you click (only you see it)", function()
            if Player.Backpack:FindFirstChild("ClickDelete") then return info("ClickDelete is already in your backpack") end
            local tool = make("Tool", {Name = "ClickDelete", RequiresHandle = false, Parent = Player.Backpack})
            tool.Activated:Connect(function()
                local target = Player:GetMouse().Target
                if target and not isProtected(target) then target:Destroy() end
            end)
            success("ClickDelete tool added to your backpack")
        end, {"clickdel"})
    end

    category("Players")
    do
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
    end

    category("Utilities")
    do
        addCmd("again", "again", "Run your last command again", function()
            if not LastCommand then return info("Nothing to repeat yet") end
            execute(LastCommand, true)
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
            for _ = 1, math.clamp(math.floor(times), 1, 50) do
                if not Alive then return end
                execute(line, true)
                task.wait(0.1)
            end
        end)

        addCmd("after", "after <seconds> <command>", "Run a command after a delay", function(args)
            local seconds = tonumber(args[1])
            if not seconds or #args < 2 then return fail("Usage: after <seconds> <command>") end
            local line = table.concat(args, " ", 2)
            task.delay(math.max(seconds, 0), function()
                if Alive then execute(line, true) end
            end)
            success("Will run in " .. seconds .. "s: " .. line)
        end, {"wait"})

        addCmd("shortcut", "shortcut <name> <commands>", "Save your own shortcut, e.g. shortcut boost speed 80; fly", function(args)
            local name = args[1] and args[1]:lower()
            if not name or #args < 2 then return fail("Usage: shortcut <name> <commands>") end
            if Commands[name] or Aliases[name] then return fail(name .. " is already a built-in command") end
            Settings.Shortcuts[name] = table.concat(args, " ", 2)
            queueSave()
            success("Shortcut '" .. name .. "' saved")
        end)
        addCmd("unshortcut", "unshortcut <name>", "Delete one of your shortcuts", function(args)
            local name = args[1] and args[1]:lower()
            if not (name and Settings.Shortcuts[name]) then return fail("Shortcut not found") end
            Settings.Shortcuts[name] = nil
            queueSave()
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

        addCmd("timer", "timer <seconds> [label]", "Get a notice when the time is up", function(args)
            local seconds = tonumber(args[1])
            if not seconds or seconds <= 0 then return fail("Usage: timer <seconds> [label]") end
            local label = #args > 1 and table.concat(args, " ", 2) or "Timer"
            task.delay(seconds, function()
                if not Alive then return end
                success(label .. " - time is up")
                pcall(function()
                    StarterGui:SetCore("SendNotification", {Title = "Velox Hub", Text = label .. " - time is up", Duration = 6})
                end)
            end)
            success(label .. " set for " .. seconds .. "s")
        end)

        addCmd("roll", "roll [sides]", "Roll a dice (default 6 sides)", function(args)
            local sides = math.clamp(math.floor(tonumber(args[1]) or 6), 2, 1000)
            success("You rolled " .. math.random(sides) .. " (1-" .. sides .. ")")
        end, {"dice"})
    end

    category("Panel Settings")
    do

        addCmd("background", "background <id|url|file>", "Set the window background image (empty to remove)", function(args)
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
    end

    info("Velox Hub Commands " .. VERSION .. " loaded.")
    muted("Type help to see every command. Tab completes, Up/Down browse your history.")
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
    onAccent(refreshChips)

    local Scroll = make("ScrollingFrame", {
        Size = UDim2.new(1, -28, 1, -138), Position = UDim2.fromOffset(14, 130), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ScrollBarImageColor3 = T.Accent, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = Page,
    }, {make("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder})})
    onAccent(function() Scroll.ScrollBarImageColor3 = T.Accent end)

    local Groups = {}
    local order = 0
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
            text(row, cmd.usage, UDim2.fromOffset(12, 0), UDim2.new(0.42, 0, 1, 0), 12, T.Text, Enum.Font.Code, {TextTruncate = Enum.TextTruncate.AtEnd})
            text(row, cmd.desc, UDim2.new(0.42, 16, 0, 0), UDim2.new(0.58, -100, 1, 0), 11, T.Sub, Enum.Font.Gotham, {TextTruncate = Enum.TextTruncate.AtEnd})
            hoverable(row, T.Raised, T.Hover)
            if cmd.usage:find("<", 1, true) then
                text(row, "needs input", UDim2.new(1, -84, 0, 0), UDim2.fromOffset(72, 32), 10, T.Faint, Enum.Font.Gotham, {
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
                row = row,
                haystack = (name .. " " .. cmd.usage .. " " .. cmd.desc .. " " .. table.concat(cmd.aliases, " ")):lower(),
            })
        end
    end

    applyFilter = function()
        local query = (Search.Text:lower():gsub("^%s+", ""):gsub("%s+$", ""))
        local visibleCount = 0
        for _, entry in ipairs(Groups) do
            local any = false
            local inCategory = CategoryFilter == "All" or entry.cat == CategoryFilter
            for _, item in ipairs(entry.rows) do
                local match = inCategory and (query == "" or item.haystack:find(query, 1, true) ~= nil)
                item.row.Visible = match
                if match then
                    any = true
                    visibleCount += 1
                end
            end
            entry.header.Visible = any
        end
        CountLabel.Text = visibleCount .. (visibleCount == 1 and " command" or " commands") .. "  ·  click one to place it in Run Commands"
    end
    Search:GetPropertyChangedSignal("Text"):Connect(applyFilter)
    refreshChips()
    applyFilter()
end

local IgnoreToggleUntil = 0

do
    local Page = newPage("Settings")
    newTab("Settings", 4)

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

    heading("RESET")
    local resetCard = card(54)
    text(resetCard, "Reset Settings", UDim2.fromOffset(14, 9), UDim2.new(0.6, 0, 0, 16), 13, T.Text, Enum.Font.GothamBold)
    text(resetCard, "Put the look and behavior back to normal. Your key is kept.", UDim2.fromOffset(14, 28), UDim2.new(0.7, 0, 0, 14), 11, T.Sub)
    local resetBtn = button(resetCard, "Reset", UDim2.new(1, -104, 0.5, -14), UDim2.fromOffset(90, 28), false)
    resetBtn.MouseButton1Click:Connect(function()
        local defaults = {Glass = 0.25, Dim = 0.6, Tone = 1, UIScale = 1, KeepFocus = false, Notify = true}
        for key, value in pairs(defaults) do Settings[key] = value end
        applyTone(Settings.Tone)
        applyGlass()
        Shade.BackgroundTransparency = 1 - Settings.Dim
        refreshScale()
        for key in pairs(defaults) do syncSetting(key) end
        setBackground("")
        queueSave()
        success("Settings reset")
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
    for _, fn in ipairs(Cleanups) do pcall(fn) end
    for _, connection in ipairs(Conns) do pcall(function() connection:Disconnect() end) end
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
            end
        end)
    end
end

MinBtn.MouseButton1Click:Connect(function() setMinimized(not Minimized) end)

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
