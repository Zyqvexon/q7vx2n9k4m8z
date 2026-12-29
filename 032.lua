--!nocheck
--[[
	Graphite UI 0.0.1 - monochrome interface library for Roblox (client side)

	local Library = require(game:GetService("ReplicatedStorage").Graphite)

	Design rule: state is shown by inversion (solid accent with inverted text), not by hue.
	Modules: Util, Maid, Anim, Theme, Icons, Responsive, Input, Overlay, Base, Components, Window, Library.
]]

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Library = { Version = "0.0.1", Windows = {} }
local Util, Maid, Anim, Theme = {}, {}, {}, {}
local Icons, Responsive, Input, Overlay = {}, {}, {}, {}
local Base, Components, Window = {}, {}, {}
Maid.__index = Maid
Base.__index = Base
Components.__index = Components
Window.__index = Window

---------------------------------------------------------------- Utility
function Util.create(class, props)
	local inst = Instance.new(class)
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	local parent
	for key, value in pairs(props or {}) do
		if key == "Parent" then
			parent = value
		else
			inst[key] = value
		end
	end
	inst.Parent = parent
	return inst
end

function Util.frame(parent, props)
	props = props or {}
	if props.BackgroundTransparency == nil then
		props.BackgroundTransparency = 1
	end
	props.Parent = parent
	return Util.create("Frame", props)
end

function Util.button(parent, props)
	props = props or {}
	props.Text = props.Text or ""
	props.AutoButtonColor = false
	if props.BackgroundTransparency == nil then
		props.BackgroundTransparency = 1
	end
	props.Parent = parent
	return Util.create("TextButton", props)
end

function Util.scroller(parent, props)
	props.BackgroundTransparency = 1
	props.ScrollBarThickness = props.ScrollBarThickness or 3
	props.CanvasSize = UDim2.new(0, 0, 0, 0)
	props.AutomaticCanvasSize = props.AutomaticCanvasSize or Enum.AutomaticSize.Y
	props.ScrollingDirection = props.ScrollingDirection or Enum.ScrollingDirection.Y
	props.Parent = parent
	local scroller = Util.create("ScrollingFrame", props)
	Theme.bind(scroller, { ScrollBarImageColor3 = "Border" })
	return scroller
end

function Util.list(parent, gap, horizontal, extra)
	local props = {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap or 0),
		FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical,
		Parent = parent,
	}
	for key, value in pairs(extra or {}) do
		props[key] = value
	end
	return Util.create("UIListLayout", props)
end

function Util.pad(parent, top, right, bottom, left)
	return Util.create("UIPadding", {
		PaddingTop = UDim.new(0, top),
		PaddingRight = UDim.new(0, right or top),
		PaddingBottom = UDim.new(0, bottom or top),
		PaddingLeft = UDim.new(0, left or right or top),
		Parent = parent,
	})
end

-- returns the label and a restyle function
function Util.text(parent, text, opts)
	opts = opts or {}
	local label = Util.create("TextLabel", {
		BackgroundTransparency = 1,
		Text = text or "",
		TextSize = opts.size or 14,
		TextWrapped = opts.wrap ~= false,
		TextTruncate = opts.wrap == false and Enum.TextTruncate.AtEnd or Enum.TextTruncate.None,
		AutomaticSize = opts.auto or Enum.AutomaticSize.Y,
		Size = opts.box or UDim2.new(1, 0, 0, 0),
		TextXAlignment = opts.align or Enum.TextXAlignment.Left,
		LayoutOrder = opts.order or 0,
		Parent = parent,
	})
	local restyle = Theme.bind(label, { TextColor3 = opts.color or "Text", Font = opts.weight or "Font" })
	return label, restyle
end

-- every user callback runs isolated so one error cannot break the interface
function Util.call(fn, ...)
	if type(fn) ~= "function" then
		return
	end
	local args, count = { ... }, select("#", ...)
	task.spawn(function()
		local ok, err = pcall(fn, table.unpack(args, 1, count))
		if not ok then
			warn("[Graphite] callback error: " .. tostring(err))
		end
	end)
end

function Util.check(config, where, spec)
	if config == nil then
		config = {}
	end
	if type(config) ~= "table" then
		error("[Graphite] " .. where .. ": expected a config table, got " .. typeof(config), 3)
	end
	for key, expected in pairs(spec or {}) do
		local value = config[key]
		if value ~= nil and typeof(value) ~= expected then
			error(string.format("[Graphite] %s: '%s' must be a %s, got %s", where, key, expected, typeof(value)), 3)
		end
	end
	return config
end

function Util.format(n)
	local s = string.format("%.4f", n)
	s = s:gsub("0+$", "")
	s = s:gsub("%.$", "")
	if s == "-0" then
		s = "0"
	end
	return s
end

function Util.snap(value, min, max, step)
	value = math.clamp(value, min, max)
	if step and step > 0 then
		value = min + math.floor((value - min) / step + 0.5) * step
		value = math.floor(value * 10000 + 0.5) / 10000
	end
	return math.clamp(value, min, max)
end

function Util.isPointer(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

function Util.matches(query, ...)
	for i = 1, select("#", ...) do
		local value = select(i, ...)
		if value and string.find(string.lower(tostring(value)), query, 1, true) then
			return true
		end
	end
	return false
end

---------------------------------------------------------------- Cleanup
function Maid.new()
	return setmetatable({ items = {} }, Maid)
end

function Maid:Add(item)
	table.insert(self.items, item)
	return item
end

function Maid:Clean()
	local items = self.items
	self.items = {}
	for i = #items, 1, -1 do
		local item = items[i]
		local kind = typeof(item)
		if kind == "RBXScriptConnection" then
			item:Disconnect()
		elseif kind == "Instance" then
			item:Destroy()
		elseif kind == "function" then
			item()
		end
	end
end

---------------------------------------------------------------- Animation
Anim.Enabled = true
Anim.Speed = 1
Anim.active = setmetatable({}, { __mode = "k" })

function Anim.cancel(inst, props)
	local running = Anim.active[inst]
	if not running then
		return
	end
	for prop in pairs(props) do
		if running[prop] then
			running[prop]:Cancel()
			running[prop] = nil
		end
	end
end

function Anim.set(inst, props)
	Anim.cancel(inst, props)
	for prop, value in pairs(props) do
		inst[prop] = value
	end
end

function Anim.on()
	return Anim.Enabled and Anim.Speed > 0 and not GuiService.ReducedMotionEnabled
end

function Anim.play(inst, props, duration, style, direction)
	if not Anim.on() then
		Anim.set(inst, props)
		return nil
	end
	Anim.cancel(inst, props)
	local info = TweenInfo.new((duration or 0.18) / Anim.Speed, style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out)
	local tween = TweenService:Create(inst, info, props)
	local running = Anim.active[inst] or {}
	Anim.active[inst] = running
	for prop in pairs(props) do
		running[prop] = tween
	end
	tween:Play()
	return tween
end

function Anim.after(tween, fn)
	if not tween then
		fn()
		return
	end
	local connection
	connection = tween.Completed:Connect(function(state)
		connection:Disconnect()
		if state == Enum.PlaybackState.Completed then
			fn()
		end
	end)
end

---------------------------------------------------------------- Theme
local function pickFont(name, fallback)
	local ok, value = pcall(function()
		return Enum.Font[name]
	end)
	if ok and value then
		return value
	end
	return Enum.Font[fallback]
end

local function palette(colors)
	local theme = {
		Radius = 8,
		Transparency = 0,
		Font = pickFont("BuilderSans", "Gotham"),
		FontMedium = pickFont("BuilderSansMedium", "GothamMedium"),
		FontBold = pickFont("BuilderSansBold", "GothamBold"),
	}
	for key, value in pairs(colors) do
		theme[key] = Color3.fromRGB(value, value, value)
	end
	return theme
end

Theme.Themes = {
	Dark = palette({
		Background = 12, Secondary = 18, Component = 24, Hover = 38, Border = 48,
		Text = 244, SubText = 152, Accent = 255, AccentText = 12, Icon = 214, Disabled = 12,
	}),
	Light = palette({
		Background = 255, Secondary = 244, Component = 250, Hover = 234, Border = 218,
		Text = 17, SubText = 98, Accent = 17, AccentText = 255, Icon = 45, Disabled = 255,
	}),
}
Theme.Name = "Dark"
Theme.Current = Theme.Themes.Dark
Theme.binds = {}
Theme.nextId = 0

function Theme.watch(owner, fn)
	Theme.nextId = Theme.nextId + 1
	local id = Theme.nextId
	Theme.binds[id] = fn
	owner.Destroying:Connect(function()
		Theme.binds[id] = nil
	end)
	fn(Theme.Current)
end

-- binds properties to theme tokens; the returned function swaps tokens (state changes)
function Theme.bind(inst, map)
	local current = {}
	for prop, token in pairs(map) do
		current[prop] = token
	end
	local function resolve(theme)
		local props = {}
		for prop, token in pairs(current) do
			props[prop] = theme[token]
		end
		return props
	end
	Theme.watch(inst, function(theme)
		Anim.set(inst, resolve(theme))
	end)
	return function(changes, duration)
		for prop, token in pairs(changes) do
			current[prop] = token
		end
		if duration then
			Anim.play(inst, resolve(Theme.Current), duration)
		else
			Anim.set(inst, resolve(Theme.Current))
		end
	end
end

function Theme.corner(parent, factor)
	local corner = Util.create("UICorner", { Parent = parent })
	Theme.watch(corner, function(theme)
		corner.CornerRadius = UDim.new(0, math.floor(theme.Radius * (factor or 1) + 0.5))
	end)
	return corner
end

function Theme.round(parent)
	return Util.create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = parent })
end

function Theme.stroke(parent, token)
	local stroke = Util.create("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = 1, Parent = parent })
	return stroke, Theme.bind(stroke, { Color = token or "Border" })
end

function Theme.refresh()
	local snapshot = {}
	for _, fn in pairs(Theme.binds) do
		table.insert(snapshot, fn)
	end
	-- one failing control must not leave the rest of the interface half themed
	for _, fn in ipairs(snapshot) do
		local ok, err = pcall(fn, Theme.Current)
		if not ok then
			warn("[Graphite] theme update error: " .. tostring(err))
		end
	end
end

local function merge(base, changes, where)
	local result = {}
	for key, value in pairs(base) do
		result[key] = value
	end
	for key, value in pairs(changes) do
		local default = Theme.Themes.Dark[key]
		if default == nil then
			error("[Graphite] " .. where .. ": unknown theme key '" .. tostring(key) .. "'", 3)
		end
		if typeof(value) ~= typeof(default) then
			error(string.format("[Graphite] %s: '%s' must be a %s", where, key, typeof(default)), 3)
		end
		result[key] = value
	end
	return result
end
Theme.merge = merge

function Theme.set(theme)
	if type(theme) == "string" then
		if not Theme.Themes[theme] then
			error("[Graphite] SetTheme: unknown theme '" .. theme .. "'", 2)
		end
		Theme.Name = theme
		Theme.Current = merge(Theme.Themes[theme], {}, "SetTheme")
	else
		Theme.Current = merge(Theme.Themes.Dark, Util.check(theme, "SetTheme"), "SetTheme")
		Theme.Name = "Custom"
	end
	Theme.refresh()
end

function Theme.update(changes)
	Theme.Current = merge(Theme.Current, Util.check(changes, "UpdateTheme"), "UpdateTheme")
	Theme.refresh()
end

---------------------------------------------------------------- Icons
-- Drawn from primitives on a 24x24 grid, so no uploaded assets are needed.
-- p = polyline, c = circle, r = rounded rect, d = dot, a = arc (degrees, clockwise from 3 o'clock)
Icons.shapes = {
	["home"] = { { "p", 3, 10, 12, 3, 21, 10 }, { "p", 5, 9, 5, 21, 19, 21, 19, 9 }, { "p", 9, 21, 9, 14, 15, 14, 15, 21 } },
	["settings"] = { { "p", 3, 6, 10, 6 }, { "p", 16, 6, 21, 6 }, { "c", 13, 6, 3 }, { "p", 3, 17, 6, 17 }, { "p", 12, 17, 21, 17 }, { "c", 9, 17, 3 } },
	["user"] = { { "c", 12, 8, 4 }, { "p", 4, 21, 5, 17, 8, 15, 16, 15, 19, 17, 20, 21 } },
	["menu"] = { { "p", 4, 6, 20, 6 }, { "p", 4, 12, 20, 12 }, { "p", 4, 18, 20, 18 } },
	["search"] = { { "c", 11, 11, 7 }, { "p", 16, 16, 21, 21 } },
	["x"] = { { "p", 6, 6, 18, 18 }, { "p", 18, 6, 6, 18 } },
	["check"] = { { "p", 4, 12, 9, 17, 20, 6 } },
	["chevron-down"] = { { "p", 6, 9, 12, 15, 18, 9 } },
	["chevron-up"] = { { "p", 6, 15, 12, 9, 18, 15 } },
	["chevron-left"] = { { "p", 15, 6, 9, 12, 15, 18 } },
	["chevron-right"] = { { "p", 9, 6, 15, 12, 9, 18 } },
	["arrow-right"] = { { "p", 4, 12, 20, 12 }, { "p", 14, 6, 20, 12, 14, 18 } },
	["arrow-left"] = { { "p", 4, 12, 20, 12 }, { "p", 10, 6, 4, 12, 10, 18 } },
	["arrow-up"] = { { "p", 12, 4, 12, 20 }, { "p", 6, 10, 12, 4, 18, 10 } },
	["arrow-down"] = { { "p", 12, 4, 12, 20 }, { "p", 6, 14, 12, 20, 18, 14 } },
	["plus"] = { { "p", 12, 5, 12, 19 }, { "p", 5, 12, 19, 12 } },
	["minus"] = { { "p", 5, 12, 19, 12 } },
	["trash"] = { { "p", 4, 7, 20, 7 }, { "p", 9, 7, 9, 4, 15, 4, 15, 7 }, { "p", 6, 7, 7, 20, 17, 20, 18, 7 }, { "p", 10, 11, 10, 16 }, { "p", 14, 11, 14, 16 } },
	["edit"] = { { "p", 4, 20, 4, 16, 15, 5, 19, 9, 8, 20, 4, 20 }, { "p", 13, 7, 17, 11 } },
	["copy"] = { { "r", 9, 9, 11, 11, 2 }, { "p", 5, 15, 4, 15, 4, 4, 15, 4, 15, 5 } },
	["refresh"] = { { "a", 12, 12, 8, 20, 320 }, { "p", 18.5, 2.5, 18.2, 7, 14, 7.2 } },
	["info"] = { { "c", 12, 12, 9 }, { "p", 12, 11, 12, 16 }, { "d", 12, 8, 1.3 } },
	["warning"] = { { "p", 12, 4, 21, 20, 3, 20, 12, 4 }, { "p", 12, 10, 12, 14 }, { "d", 12, 17, 1.2 } },
	["error"] = { { "c", 12, 12, 9 }, { "p", 9, 9, 15, 15 }, { "p", 15, 9, 9, 15 } },
	["success"] = { { "c", 12, 12, 9 }, { "p", 8, 12, 11, 15, 16, 9 } },
	["download"] = { { "p", 12, 4, 12, 15 }, { "p", 7, 10, 12, 15, 17, 10 }, { "p", 4, 20, 20, 20 } },
	["upload"] = { { "p", 12, 15, 12, 4 }, { "p", 7, 9, 12, 4, 17, 9 }, { "p", 4, 20, 20, 20 } },
	["monitor"] = { { "r", 3, 4, 18, 12, 2 }, { "p", 8, 20, 16, 20 }, { "p", 12, 16, 12, 20 } },
	["smartphone"] = { { "r", 7, 2, 10, 20, 2 }, { "d", 12, 18, 1.2 } },
	["moon"] = { { "a", 12, 12, 9, 0, 270 }, { "a", 17, 7, 6.4, 51, 219 } },
	["sun"] = { { "c", 12, 12, 4 }, { "p", 12, 2, 12, 4 }, { "p", 12, 20, 12, 22 }, { "p", 2, 12, 4, 12 }, { "p", 20, 12, 22, 12 }, { "p", 5, 5, 6.5, 6.5 }, { "p", 17.5, 17.5, 19, 19 }, { "p", 19, 5, 17.5, 6.5 }, { "p", 6.5, 17.5, 5, 19 } },
	["bell"] = { { "p", 4, 17, 20, 17 }, { "p", 6, 17, 6, 10 }, { "a", 12, 10, 6, 180, 360 }, { "p", 18, 10, 18, 17 }, { "p", 10, 21, 14, 21 } },
	["sidebar"] = { { "r", 3, 3, 18, 18, 2 }, { "p", 9, 3, 9, 21 } },
	["maximize"] = { { "r", 5, 5, 14, 14, 2 } },
	["restore"] = { { "r", 4, 8, 12, 12, 2 }, { "p", 8, 8, 8, 4, 20, 4, 20, 16, 16, 16 } },
	["play"] = { { "p", 8, 5, 19, 12, 8, 19, 8, 5 } },
	["pause"] = { { "p", 9, 5, 9, 19 }, { "p", 15, 5, 15, 19 } },
	["grid"] = { { "r", 4, 4, 7, 7, 1 }, { "r", 13, 4, 7, 7, 1 }, { "r", 4, 13, 7, 7, 1 }, { "r", 13, 13, 7, 7, 1 } },
	["fallback"] = { { "c", 12, 12, 8 }, { "d", 12, 12, 2 } },
}
Icons.aliases = {
	house = "home", gear = "settings", close = "x", delete = "trash", chevron = "chevron-down",
	arrow = "arrow-right", ["alert-triangle"] = "warning", phone = "smartphone", pencil = "edit",
}
Icons.warned = {}

function Icons.Register(name, value)
	if type(name) ~= "string" or (type(value) ~= "string" and type(value) ~= "table") then
		error("[Graphite] Icons.Register(name, assetIdString | shapeTable)", 2)
	end
	Icons.shapes[name] = value
end

function Icons.Search(query)
	query = string.lower(query or "")
	local results = {}
	for name in pairs(Icons.shapes) do
		if string.find(name, query, 1, true) then
			table.insert(results, name)
		end
	end
	table.sort(results)
	return results
end

local function resolveIcon(name)
	if string.match(name, "^rbx") or string.match(name, "^http") then
		return name
	end
	local shape = Icons.shapes[Icons.aliases[name] or name]
	if not shape then
		if not Icons.warned[name] then
			Icons.warned[name] = true
			warn("[Graphite] unknown icon '" .. name .. "', using fallback")
		end
		shape = Icons.shapes.fallback
	end
	return shape
end

local function hasDiagonal(shape)
	for _, part in ipairs(shape) do
		if part[1] == "a" then
			return true
		end
		if part[1] == "p" then
			for i = 2, #part - 3, 2 do
				if part[i] ~= part[i + 2] and part[i + 1] ~= part[i + 3] then
					return true
				end
			end
		end
	end
	return false
end

function Icons.make(parent, name, size, token, order)
	size = size or 16
	local shape = resolveIcon(name)
	local icon = { Token = token or "Icon" }
	local painted = {}
	local image = type(shape) == "string"
	-- rotated frames escape ClipsDescendants, so diagonal glyphs are flattened in a CanvasGroup
	local class = image and "ImageLabel" or (hasDiagonal(shape) and "CanvasGroup" or "Frame")
	local holder = Util.create(class, {
		Name = "Icon_" .. name,
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		LayoutOrder = order or 0,
		Parent = parent,
	})
	icon.Frame = holder

	if image then
		holder.Image = shape
		table.insert(painted, { holder, "ImageColor3" })
	else
		local thickness = math.max(1.25, size * 1.8 / 24)
		local w = thickness / size * 24

		local function solid(x, y, width, height, rotation)
			local part = Util.frame(holder, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(x / 24, y / 24),
				Size = UDim2.fromScale(width / 24, height / 24),
				Rotation = rotation or 0,
				BackgroundTransparency = 0,
			})
			Theme.round(part)
			table.insert(painted, { part, "BackgroundColor3" })
		end

		local function segment(x1, y1, x2, y2)
			local dx, dy = x2 - x1, y2 - y1
			local length = math.sqrt(dx * dx + dy * dy) + w
			local x, y = (x1 + x2) / 2, (y1 + y2) / 2
			if dx == 0 then
				solid(x, y, w, length)
			elseif dy == 0 then
				solid(x, y, length, w)
			else
				solid(x, y, length, w, math.deg(math.atan2(dy, dx)))
			end
		end

		local function outline(x, y, width, height, radius)
			local part = Util.frame(holder, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(x / 24, y / 24),
				Size = UDim2.fromScale((width - w) / 24, (height - w) / 24),
			})
			Util.create("UICorner", { CornerRadius = radius, Parent = part })
			local stroke = Util.create("UIStroke", { Thickness = thickness, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = part })
			table.insert(painted, { stroke, "Color" })
		end

		for _, part in ipairs(shape) do
			local kind = part[1]
			if kind == "p" then
				for i = 2, #part - 3, 2 do
					segment(part[i], part[i + 1], part[i + 2], part[i + 3])
				end
			elseif kind == "c" then
				outline(part[2], part[3], part[4] * 2, part[4] * 2, UDim.new(1, 0))
			elseif kind == "r" then
				outline(part[2] + part[4] / 2, part[3] + part[5] / 2, part[4], part[5], UDim.new(part[6] / math.min(part[4], part[5]), 0))
			elseif kind == "d" then
				solid(part[2], part[3], part[4] * 2, part[4] * 2)
			elseif kind == "a" then
				local cx, cy, r, from, to = part[2], part[3], part[4], part[5], part[6]
				local steps = math.max(2, math.ceil((to - from) / 30))
				local px, py
				for i = 0, steps do
					local angle = math.rad(from + (to - from) * i / steps)
					local x, y = cx + r * math.cos(angle), cy + r * math.sin(angle)
					if px then
						segment(px, py, x, y)
					end
					px, py = x, y
				end
			end
		end
	end

	local function paint(theme)
		for _, entry in ipairs(painted) do
			entry[1][entry[2]] = theme[icon.Token]
		end
	end
	function icon:SetToken(newToken)
		self.Token = newToken
		paint(Theme.Current)
	end
	Theme.watch(holder, paint)
	return icon
end

---------------------------------------------------------------- Responsive layout
function Responsive.touch()
	return UserInputService.TouchEnabled and not UserInputService.MouseEnabled
end

function Responsive.screen(gui)
	local size = gui and gui.AbsoluteSize
	if not size or size.X <= 0 then
		local camera = workspace.CurrentCamera
		size = camera and camera.ViewportSize or Vector2.new(1280, 720)
	end
	return size
end

function Responsive.mode(size, touch)
	local short = math.min(size.X, size.Y)
	if (touch and short < 600) or short < 360 or size.X < 520 then
		return "Phone"
	end
	return touch and "Tablet" or "Desktop"
end

function Responsive.metrics(mode, compact)
	local touch = mode ~= "Desktop"
	local m = {
		Mode = mode,
		Touch = touch,
		Row = touch and 50 or 42,
		Gap = touch and 10 or 8,
		Text = touch and 15 or 14,
		Small = touch and 13 or 12,
		Icon = touch and 18 or 16,
		Title = touch and 52 or 48,
		Control = touch and 36 or 30,
	}
	if compact then
		m.Row = m.Row - 8
		m.Gap = m.Gap - 3
		m.Text = m.Text - 1
		m.Small = m.Small - 1
	end
	return m
end

---------------------------------------------------------------- Input (one set of global listeners)
Input.users = 0
Input.binds = {}
Input.overlays = {}

local function isDragInput(drag, input, moving)
	if drag.touch then
		return input == drag.input
	end
	if moving then
		return input.UserInputType == Enum.UserInputType.MouseMovement
	end
	return input.UserInputType == Enum.UserInputType.MouseButton1
end

function Input.endDrag()
	local drag = Input.drag
	Input.drag = nil
	if drag and drag.finish then
		drag.finish()
	end
end

function Input.beginDrag(input, move, finish)
	Input.endDrag()
	Input.drag = { input = input, touch = input.UserInputType == Enum.UserInputType.Touch, move = move, finish = finish }
end

local function releaseHeld(keyCode)
	for _, bind in ipairs({ table.unpack(Input.binds) }) do
		if bind.held and (keyCode == nil or bind.key == keyCode) then
			bind.held = false
			if bind.up then
				bind.up()
			end
		end
	end
end

function Input.began(input, processed)
	if input.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	local key = input.KeyCode
	if Input.capture then
		local capture = Input.capture
		Input.capture = nil
		capture(key)
		return
	end
	local top = Input.overlays[#Input.overlays]
	if top then
		if key == Enum.KeyCode.Escape and not top.locked then
			top.close()
		elseif top.key then
			top.key(key)
		end
		return
	end
	if processed or UserInputService:GetFocusedTextBox() then
		return
	end
	local ctrl = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
	for _, bind in ipairs({ table.unpack(Input.binds) }) do
		if bind.key == key and (not bind.ctrl or ctrl) and (not bind.active or bind.active()) then
			bind.held = true
			bind.down()
		end
	end
end

function Input.changed(input)
	local drag = Input.drag
	if drag and isDragInput(drag, input, true) then
		drag.move(input.Position)
	end
end

function Input.ended(input)
	if Input.drag and isDragInput(Input.drag, input, false) then
		Input.endDrag()
	end
	if input.UserInputType == Enum.UserInputType.Keyboard then
		releaseHeld(input.KeyCode)
	end
end

function Input.start()
	Input.users = Input.users + 1
	if Input.connections then
		return
	end
	Input.connections = {
		UserInputService.InputBegan:Connect(Input.began),
		UserInputService.InputChanged:Connect(Input.changed),
		UserInputService.InputEnded:Connect(Input.ended),
		UserInputService.WindowFocusReleased:Connect(function()
			Input.endDrag()
			releaseHeld(nil)
		end),
	}
end

function Input.stop()
	Input.users = math.max(0, Input.users - 1)
	if Input.users == 0 and Input.connections then
		for _, connection in ipairs(Input.connections) do
			connection:Disconnect()
		end
		Input.connections = nil
		Input.capture = nil
		Input.endDrag()
	end
end

-- returns a function that removes the bind
function Input.bind(bind)
	table.insert(Input.binds, bind)
	return function()
		local index = table.find(Input.binds, bind)
		if index then
			table.remove(Input.binds, index)
		end
	end
end

-- drag inside a control without also scrolling the page behind it
function Input.dragArea(area, enabled, move, done)
	area.InputBegan:Connect(function(input)
		if not Util.isPointer(input) or not enabled() then
			return
		end
		local scroller = area:FindFirstAncestorWhichIsA("ScrollingFrame")
		if scroller then
			scroller.ScrollingEnabled = false
		end
		move(input.Position)
		Input.beginDrag(input, move, function()
			if scroller then
				scroller.ScrollingEnabled = true
			end
			if done then
				done()
			end
		end)
	end)
end

-- touch replacement for right click and hover
function Input.longPress(target, onBegin, onHold)
	target.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		onBegin()
		local start = input.Position
		task.delay(0.5, function()
			local state = input.UserInputState
			if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
				return
			end
			if (input.Position - start).Magnitude > 10 or not target.Parent then
				return
			end
			onHold(input.Position)
		end)
	end)
end

---------------------------------------------------------------- Overlays: modal layer, menus, tooltips
local function popIn(target)
	if Anim.on() then
		local scale = Util.create("UIScale", { Scale = 0.95, Parent = target })
		Anim.play(scale, { Scale = 1 }, 0.22)
		return scale
	end
end

function Overlay.push(window, options)
	options = options or {}
	window.z = window.z + 10
	local scrim = Util.button(window.layer, {
		Name = "Overlay", Size = UDim2.fromScale(1, 1), ZIndex = window.z,
		BackgroundColor3 = Color3.new(0, 0, 0), Selectable = false,
	})
	if options.dim then
		Anim.play(scrim, { BackgroundTransparency = 0.45 }, 0.2)
	end
	local overlay = { frame = scrim, key = options.key, locked = options.dismissable == false }
	function overlay.close()
		if overlay.closed then
			return
		end
		overlay.closed = true
		local index = table.find(Input.overlays, overlay)
		if index then
			table.remove(Input.overlays, index)
		end
		window.overlays[overlay] = nil
		if overlay.scale then
			Anim.play(overlay.scale, { Scale = 0.95 }, 0.12)
		end
		Anim.after(Anim.play(scrim, { BackgroundTransparency = 1 }, 0.12), function()
			scrim:Destroy()
		end)
		if options.onClose then
			options.onClose()
		end
	end
	scrim.Activated:Connect(function()
		if not overlay.locked then
			overlay.close()
		end
	end)
	table.insert(Input.overlays, overlay)
	window.overlays[overlay] = true
	return overlay
end

-- a card is a button so that clicks on it never reach the scrim behind
function Overlay.card(overlay, props)
	props.Selectable = false
	props.BackgroundTransparency = 0
	local card = Util.button(overlay.frame, props)
	Theme.bind(card, { BackgroundColor3 = "Component" })
	Theme.corner(card, 1.25)
	Theme.stroke(card)
	overlay.scale = popIn(card)
	return card
end

function Overlay.tooltip(window, target, text, when)
	local tip, token = nil, 0
	local function hide()
		token = token + 1
		if tip then
			tip:Destroy()
			tip = nil
		end
	end
	local function show()
		hide()
		local screen, origin = window:Screen(), window.layer.AbsolutePosition
		local width = math.min(230, #text * 7 + 24)
		local x = math.clamp(target.AbsolutePosition.X - origin.X + 8, 4, math.max(4, screen.X - width - 4))
		local y = target.AbsolutePosition.Y - origin.Y + target.AbsoluteSize.Y + 4
		if y + 44 > screen.Y then
			y = math.max(4, target.AbsolutePosition.Y - origin.Y - 36)
		end
		tip = Util.create("TextLabel", {
			Name = "Tooltip", Text = text, TextSize = 13, TextWrapped = true, ZIndex = 900,
			Size = UDim2.fromOffset(width, 0), AutomaticSize = Enum.AutomaticSize.Y,
			Position = UDim2.fromOffset(x, y), Parent = window.layer,
		})
		Theme.bind(tip, { BackgroundColor3 = "Accent", TextColor3 = "AccentText", Font = "FontMedium" })
		Theme.corner(tip, 0.75)
		Util.pad(tip, 6, 10)
	end
	target.MouseEnter:Connect(function()
		if Responsive.touch() or (when and not when()) then
			return
		end
		token = token + 1
		local mine = token
		task.delay(0.4, function()
			if token == mine and target.Parent then
				show()
			end
		end)
	end)
	target.MouseLeave:Connect(hide)
	target.Destroying:Connect(hide)
	return show, hide
end

function Overlay.menu(window, items, at)
	local overlay = Overlay.push(window, {})
	local height, m = 10, window.metrics
	for _, item in ipairs(items) do
		height = height + (item.Separator and 9 or m.Control + 2)
	end
	local screen, origin = window:Screen(), window.layer.AbsolutePosition
	local width = 200
	height = math.min(height, screen.Y - 16)
	at = at or Vector2.new(origin.X + screen.X / 2, origin.Y + screen.Y / 2)
	local card = Overlay.card(overlay, {
		Name = "ContextMenu", Size = UDim2.fromOffset(width, height),
		Position = UDim2.fromOffset(
			math.clamp(at.X - origin.X, 8, math.max(8, screen.X - width - 8)),
			math.clamp(at.Y - origin.Y, 8, math.max(8, screen.Y - height - 8))),
	})
	local list = Util.scroller(card, { Size = UDim2.fromScale(1, 1) })
	Util.pad(list, 5, 5)
	Util.list(list, 2)
	for index, item in ipairs(items) do
		if item.Separator then
			local line = Util.frame(list, { Size = UDim2.new(1, 0, 0, 7), LayoutOrder = index })
			local rule = Util.frame(line, { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.fromOffset(0, 3), BackgroundTransparency = 0 })
			Theme.bind(rule, { BackgroundColor3 = "Border" })
		else
			local button = Util.button(list, { Size = UDim2.new(1, 0, 0, m.Control), LayoutOrder = index })
			Theme.bind(button, { BackgroundColor3 = "Hover" })
			Theme.corner(button, 0.75)
			Util.pad(button, 0, 8)
			Util.list(button, 8, true, { VerticalAlignment = Enum.VerticalAlignment.Center })
			if item.Icon then
				Icons.make(button, item.Icon, m.Icon, item.Disabled and "SubText" or "Icon", 1)
			end
			Util.text(button, item.Name or "Item", {
				order = 2, box = UDim2.new(1, item.Icon and -(m.Icon + 8) or 0, 0, 0), size = m.Small,
				color = item.Disabled and "SubText" or "Text", wrap = false,
			})
			button.MouseEnter:Connect(function()
				button.BackgroundTransparency = item.Disabled and 1 or 0
			end)
			button.MouseLeave:Connect(function()
				button.BackgroundTransparency = 1
			end)
			button.Activated:Connect(function()
				if not item.Disabled then
					overlay.close()
					Util.call(item.Callback)
				end
			end)
		end
	end
	return overlay
end

---------------------------------------------------------------- Overlays: notifications and toasts
local NOTICE_ICONS = { Info = "info", Success = "success", Warning = "warning", Error = "error", Custom = "bell" }

local function textButton(parent, window, label, solid, order, fn)
	local button = Util.button(parent, {
		Size = UDim2.fromOffset(0, window.metrics.Control), AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = order, BackgroundTransparency = 0,
	})
	Theme.bind(button, { BackgroundColor3 = solid and "Accent" or "Component" })
	Theme.corner(button, 0.75)
	Theme.stroke(button, solid and "Accent" or "Border")
	Util.pad(button, 0, 14)
	local text = Util.text(button, label, {
		auto = Enum.AutomaticSize.X, box = UDim2.fromScale(0, 1), wrap = false, align = Enum.TextXAlignment.Center,
		color = solid and "AccentText" or "Text", weight = "FontMedium", size = window.metrics.Small,
	})
	button.Activated:Connect(fn)
	return button, text
end

function Overlay.notify(window, config)
	config = Util.check(config, "Notify", {
		Title = "string", Description = "string", Content = "string", Type = "string",
		Icon = "string", Duration = "number", Actions = "table",
	})
	local kind = config.Type or "Info"
	if not NOTICE_ICONS[kind] then
		error("[Graphite] Notify: Type must be Info, Success, Warning, Error or Custom", 2)
	end
	local record = {
		title = config.Title or "Notification", body = config.Description or config.Content or "",
		icon = config.Icon or NOTICE_ICONS[kind], time = os.date("%H:%M"),
	}
	table.insert(window.history, 1, record)
	window.history[51] = nil
	window:SetUnread(window.unread + 1)

	local handle = {}
	local wrap, card
	function handle.Show()
		if handle.closed or window.destroyed then
			return
		end
		window.live = window.live + 1
		window.noteOrder = window.noteOrder + 1
		handle.shown = true
		wrap = Util.frame(window.stack, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = window.noteOrder })
		card = Util.create("CanvasGroup", {
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			Position = UDim2.fromOffset(48, 0), GroupTransparency = 1, Parent = wrap,
		})
		Theme.bind(card, { BackgroundColor3 = "Component" })
		Theme.corner(card)
		Theme.stroke(card)
		local body = Util.frame(card, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y })
		Util.pad(body, 12, 12)
		Util.list(body, 10)
		local row = Util.frame(body, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1 })
		Util.list(row, 10, true)
		local strong = kind == "Warning" or kind == "Error"
		local badge = Util.frame(row, { Size = UDim2.fromOffset(32, 32), BackgroundTransparency = 0, LayoutOrder = 1 })
		Theme.bind(badge, { BackgroundColor3 = strong and "Accent" or "Hover" })
		Theme.corner(badge, 0.75)
		local icon = Icons.make(badge, record.icon, 18, strong and "AccentText" or "Text")
		icon.Frame.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Frame.Position = UDim2.fromScale(0.5, 0.5)
		local column = Util.frame(row, { Size = UDim2.new(1, -76, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2 })
		Util.list(column, 2)
		Util.text(column, record.title, { weight = "FontBold", size = 14, order = 1 })
		if record.body ~= "" then
			Util.text(column, record.body, { color = "SubText", size = 13, order = 2 })
		end
		local close = Util.button(row, { Size = UDim2.fromOffset(24, 24), LayoutOrder = 3 })
		local x = Icons.make(close, "x", 14, "SubText")
		x.Frame.AnchorPoint = Vector2.new(0.5, 0.5)
		x.Frame.Position = UDim2.fromScale(0.5, 0.5)
		close.Activated:Connect(handle.Close)
		if config.Actions then
			local actions = Util.frame(body, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2 })
			Util.list(actions, 8, true, { Wraps = true })
			for index, action in ipairs(config.Actions) do
				textButton(actions, window, action.Name or "OK", index == 1, index, function()
					handle.Close()
					Util.call(action.Callback)
				end)
			end
		end
		local duration = config.Duration or 5
		if duration > 0 then
			if Anim.on() then
				local bar = Util.frame(body, { Size = UDim2.new(1, 0, 0, 2), BackgroundTransparency = 0, LayoutOrder = 3 })
				Theme.bind(bar, { BackgroundColor3 = "SubText" })
				local info = TweenInfo.new(duration, Enum.EasingStyle.Linear)
				TweenService:Create(bar, info, { Size = UDim2.new(0, 0, 0, 2) }):Play()
			end
			task.delay(duration, handle.Close)
		end
		Anim.play(card, { Position = UDim2.fromOffset(0, 0), GroupTransparency = 0 }, 0.28)
	end
	function handle.Close()
		if handle.closed then
			return
		end
		handle.closed = true
		if not handle.shown or window.destroyed then
			return
		end
		window.live = window.live - 1
		local out = Anim.play(card, { Position = UDim2.fromOffset(48, 0), GroupTransparency = 1 }, 0.18)
		Anim.after(out, function()
			wrap:Destroy()
		end)
		while #window.queue > 0 and window.live < 4 do
			table.remove(window.queue, 1).Show()
		end
	end

	if window.live >= 4 then
		table.insert(window.queue, handle)
	else
		handle.Show()
	end
	return handle
end

function Overlay.toast(window, text, duration)
	if window.toast then
		window.toast:Destroy()
	end
	local toast = Util.create("TextLabel", {
		Name = "Toast", Text = tostring(text), TextSize = 14, AutomaticSize = Enum.AutomaticSize.XY,
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), ZIndex = 800, Parent = window.layer,
	})
	window.toast = toast
	Theme.bind(toast, { BackgroundColor3 = "Accent", TextColor3 = "AccentText", Font = "FontMedium" })
	Theme.round(toast)
	Util.pad(toast, 9, 18)
	Anim.play(toast, { Position = UDim2.new(0.5, 0, 1, -28) }, 0.25)
	task.delay(duration or 2.2, function()
		if window.toast == toast then
			window.toast = nil
		end
		toast:Destroy()
	end)
end

---------------------------------------------------------------- Overlays: dialogs
function Overlay.dialog(window, config)
	config = Util.check(config, "Dialog", {
		Title = "string", Content = "string", Type = "string", Icon = "string", ConfirmText = "string",
		CancelText = "string", OnConfirm = "function", OnCancel = "function", Build = "function", Dismissable = "boolean",
	})
	local kind = config.Type or "Confirm"
	local done = false
	local overlay
	local function confirm()
		done = true
		overlay.close()
		Util.call(config.OnConfirm)
	end
	overlay = Overlay.push(window, {
		dim = true,
		dismissable = config.Dismissable,
		onClose = function()
			if not done then
				Util.call(config.OnCancel)
			end
		end,
		key = function(key)
			if key == Enum.KeyCode.Return and not UserInputService:GetFocusedTextBox() then
				confirm()
			end
		end,
	})
	local screen = window:Screen()
	local card = Overlay.card(overlay, {
		Name = "Dialog", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(math.min(400, screen.X - 24), 0), AutomaticSize = Enum.AutomaticSize.Y,
	})
	Util.pad(card, 16, 16)
	Util.list(card, 12)
	local header = Util.frame(card, { Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 1 })
	Util.list(header, 10, true, { VerticalAlignment = Enum.VerticalAlignment.Center })
	local iconName = config.Icon or (kind == "Warning" and "warning") or (kind == "Info" and "info")
	if iconName then
		Icons.make(header, iconName, 20, "Text", 1)
	end
	Util.text(header, config.Title or "Confirm", { order = 2, weight = "FontBold", size = 17, box = UDim2.new(1, iconName and -30 or 0, 0, 0) })

	local body = Util.scroller(card, { Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 2, AutomaticCanvasSize = Enum.AutomaticSize.None })
	local inner = Util.frame(body, { Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y })
	Util.list(inner, 8)
	if config.Content then
		Util.text(inner, config.Content, { color = "SubText", order = 0 })
	end
	if config.Build then
		local container = Components.container(window, inner)
		local ok, err = pcall(config.Build, container)
		if not ok then
			warn("[Graphite] dialog Build error: " .. tostring(err))
		end
	end
	local function fit()
		local height = inner.AbsoluteSize.Y
		body.CanvasSize = UDim2.fromOffset(0, height)
		body.Size = UDim2.new(1, 0, 0, math.max(0, math.min(height, window:Screen().Y - 160)))
	end
	inner:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	local buttons = Util.frame(card, { Size = UDim2.new(1, 0, 0, window.metrics.Control), LayoutOrder = 3 })
	Util.list(buttons, 8, true, { HorizontalAlignment = Enum.HorizontalAlignment.Right })
	if kind ~= "Info" then
		textButton(buttons, window, config.CancelText or "Cancel", false, 1, function()
			overlay.close()
		end)
	end
	textButton(buttons, window, config.ConfirmText or (kind == "Info" and "OK" or "Confirm"), true, 2, confirm)

	return {
		Confirm = confirm,
		Cancel = overlay.close,
		Close = function()
			done = true
			overlay.close()
		end,
	}
end

---------------------------------------------------------------- Overlays: command palette and notification center
function Overlay.palette(window)
	if window.palette then
		return window.palette
	end
	local m, screen = window.metrics, window:Screen()
	local entries, shown, rows, selected = window:Entries(), {}, {}, 1
	local overlay
	local function highlight()
		for index, row in ipairs(rows) do
			row.paint(index == selected)
		end
	end
	overlay = Overlay.push(window, {
		dim = true,
		onClose = function()
			window.palette = nil
		end,
		key = function(key)
			if key == Enum.KeyCode.Down then
				selected = math.min(selected + 1, math.max(1, #shown))
				highlight()
			elseif key == Enum.KeyCode.Up then
				selected = math.max(selected - 1, 1)
				highlight()
			end
		end,
	})
	window.palette = overlay
	local height = math.floor(math.min(300, screen.Y * 0.5))
	local card = Overlay.card(overlay, {
		Name = "Palette", AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, math.max(10, math.floor(screen.Y * 0.12))),
		Size = UDim2.fromOffset(math.min(460, screen.X - 24), height + m.Control + 28),
	})
	Util.pad(card, 10, 10)
	Util.list(card, 8)
	local field = Util.frame(card, { Size = UDim2.new(1, 0, 0, m.Control), BackgroundTransparency = 0, LayoutOrder = 1 })
	Theme.bind(field, { BackgroundColor3 = "Secondary" })
	Theme.corner(field, 0.75)
	Util.pad(field, 0, 10)
	Util.list(field, 8, true, { VerticalAlignment = Enum.VerticalAlignment.Center })
	Icons.make(field, "search", m.Icon, "SubText", 1)
	local box = Util.create("TextBox", {
		BackgroundTransparency = 1, Size = UDim2.new(1, -(m.Icon + 8), 1, 0), Text = "",
		PlaceholderText = "Search controls and commands", TextSize = m.Text, ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 2, Parent = field,
	})
	Theme.bind(box, { TextColor3 = "Text", PlaceholderColor3 = "SubText", Font = "Font" })
	local list = Util.scroller(card, { Size = UDim2.new(1, 0, 0, height), LayoutOrder = 2 })
	Util.list(list, 2)

	local function run(entry)
		if entry then
			overlay.close()
			Util.call(entry.run)
		end
	end
	local function render(query)
		query = string.lower(query)
		for _, row in ipairs(rows) do
			row.frame:Destroy()
		end
		rows, shown, selected = {}, {}, 1
		for _, entry in ipairs(entries) do
			if #shown >= 30 then
				break
			end
			if Util.matches(query, entry.name, entry.path) then
				table.insert(shown, entry)
				local button = Util.button(list, { Size = UDim2.new(1, -6, 0, m.Row), LayoutOrder = #shown })
				local restyleBg = Theme.bind(button, { BackgroundColor3 = "Accent" })
				Theme.corner(button, 0.75)
				Util.pad(button, 0, 10)
				Util.list(button, 10, true, { VerticalAlignment = Enum.VerticalAlignment.Center })
				local icon = Icons.make(button, entry.icon or "arrow-right", m.Icon, "Icon", 1)
				local name, restyleName = Util.text(button, entry.name, { order = 2, box = UDim2.new(0.6, -(m.Icon + 10), 0, 0), wrap = false, weight = "FontMedium" })
				local path, restylePath = Util.text(button, entry.path or "", {
					order = 3, box = UDim2.new(0.4, -10, 0, 0), wrap = false, color = "SubText",
					size = m.Small, align = Enum.TextXAlignment.Right,
				})
				table.insert(rows, {
					frame = button,
					paint = function(active)
						button.BackgroundTransparency = active and 0 or 1
						restyleBg({ BackgroundColor3 = "Accent" })
						restyleName({ TextColor3 = active and "AccentText" or "Text" })
						restylePath({ TextColor3 = active and "AccentText" or "SubText" })
						icon:SetToken(active and "AccentText" or "Icon")
					end,
				})
				button.Activated:Connect(function()
					run(entry)
				end)
			end
		end
		highlight()
	end
	box:GetPropertyChangedSignal("Text"):Connect(function()
		render(box.Text)
	end)
	box.FocusLost:Connect(function(enter)
		if enter then
			run(shown[selected])
		end
	end)
	render("")
	if not Responsive.touch() then
		task.defer(function()
			if not overlay.closed then
				box:CaptureFocus()
			end
		end)
	end
	return overlay
end

function Overlay.history(window)
	local overlay = Overlay.push(window, { dim = true })
	local screen = window:Screen()
	local panel = Overlay.card(overlay, {
		Name = "NotificationCenter", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8),
		Size = UDim2.new(0, math.min(330, screen.X - 16), 1, -16),
	})
	Util.pad(panel, 12, 12)
	local header = Util.frame(panel, { Size = UDim2.new(1, 0, 0, window.metrics.Control) })
	Util.text(header, "Notifications", { weight = "FontBold", size = 16, box = UDim2.fromScale(0.6, 1), auto = Enum.AutomaticSize.None })
	local list = Util.scroller(panel, { Position = UDim2.fromOffset(0, window.metrics.Control + 8), Size = UDim2.new(1, 0, 1, -(window.metrics.Control + 8)) })
	Util.list(list, 8)
	local function render()
		for _, child in ipairs(list:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		if #window.history == 0 then
			Util.text(list, "Nothing here yet. New notifications are kept in this list.", { color = "SubText" })
		end
		for index, record in ipairs(window.history) do
			local item = Util.frame(list, { Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 0, LayoutOrder = index })
			Theme.bind(item, { BackgroundColor3 = "Secondary" })
			Theme.corner(item)
			Util.pad(item, 10, 10)
			Util.list(item, 2)
			Util.text(item, record.title, { weight = "FontMedium", order = 1 })
			if record.body ~= "" then
				Util.text(item, record.body, { color = "SubText", size = 13, order = 2 })
			end
			Util.text(item, record.time, { color = "SubText", size = 11, order = 3 })
		end
	end
	local clear = textButton(header, window, "Clear all", false, 1, function()
		window.history = {}
		render()
	end)
	clear.AnchorPoint = Vector2.new(1, 0)
	clear.Position = UDim2.fromScale(1, 0)
	render()
	window:SetUnread(0)
	return overlay
end

---------------------------------------------------------------- Component base
local COMMON = {
	Name = "string", Description = "string", Icon = "string", Visible = "boolean", Disabled = "boolean",
	Callback = "function", LayoutOrder = "number", Tooltip = "string", ContextMenu = "table",
}
local AUTO_Y = Enum.AutomaticSize.Y

local function centered(icon)
	icon.Frame.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Frame.Position = UDim2.fromScale(0.5, 0.5)
	return icon
end

local function block(parent, order, props)
	props = props or {}
	props.Size = props.Size or UDim2.new(1, 0, 0, 0)
	props.AutomaticSize = props.AutomaticSize or AUTO_Y
	props.LayoutOrder = order
	return Util.frame(parent, props)
end

function Components.container(window, holder)
	return setmetatable({ window = window, holder = holder, order = 0, items = {} }, Components)
end

function Components:nextHolder()
	return self.holder
end

function Base.new(container, kind, config, opts)
	opts = opts or {}
	local spec = {}
	for key, value in pairs(COMMON) do
		spec[key] = value
	end
	for key, value in pairs(opts.spec or {}) do
		spec[key] = value
	end
	config = Util.check(config, "Create" .. kind, spec)
	local window = container.window
	container.order = container.order + 1
	local self = setmetatable({
		Kind = kind, Name = config.Name or kind, Description = config.Description, Window = window,
		config = config, callback = config.Callback, maid = Maid.new(), container = container,
		userVisible = config.Visible ~= false, match = true, disabled = false,
	}, Base)

	local row = Util.frame(container:nextHolder(), {
		Name = kind, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = AUTO_Y,
		LayoutOrder = config.LayoutOrder or container.order, Visible = self.userVisible,
	})
	local stack = block(row, 0)
	Util.list(stack, 0)
	Util.pad(stack, 0, 4)
	self.row, self.stack = row, stack
	if not opts.noLine then
		local line = Util.frame(stack, { Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 0, LayoutOrder = 1 })
		Theme.bind(line, { BackgroundColor3 = "Border" })
	end

	if not opts.noHead then
		local m = window.metrics
		local make = opts.clickable and Util.button or Util.frame
		local head = make(stack, { Size = UDim2.new(1, 0, 0, m.Row), AutomaticSize = AUTO_Y, LayoutOrder = 2 })
		self.head = head
		local restyleHead = Theme.bind(head, { BackgroundColor3 = "Hover" })
		Theme.corner(head, 0.75)
		Util.pad(head, 5, 8)
		Util.list(head, m.Gap, true, { VerticalAlignment = Enum.VerticalAlignment.Center })
		window:Watch(head, function(metrics)
			head.Size = UDim2.new(1, 0, 0, metrics.Row)
		end)
		local lead = opts.lead or (config.Icon and m.Icon) or 0
		if config.Icon and not opts.lead then
			self.icon = Icons.make(head, config.Icon, m.Icon, "Icon", 1)
		end
		local control = opts.control or 0
		local used = (lead > 0 and lead + m.Gap or 0) + (control > 0 and control + m.Gap or 0)
		local column = block(head, 2, { Size = UDim2.new(1, -used, 0, 0) })
		Util.list(column, 2)
		self.column = column
		self.title, self.restyleTitle = Util.text(column, self.Name, { weight = "FontMedium", order = 1 })
		window:Watch(self.title, function(metrics)
			self.title.TextSize = opts.titleSize or metrics.Text
		end)
		if config.Description then
			self:SetDescription(config.Description)
		end
		if control > 0 then
			self.control = Util.frame(head, { Size = UDim2.fromOffset(control, opts.controlHeight or m.Control), LayoutOrder = 3 })
		end

		if opts.clickable then
			head.SelectionImageObject = window.focusRing
			self.paintHead = function(state)
				restyleHead({ BackgroundColor3 = state == "press" and "Border" or "Hover" })
				Anim.play(head, { BackgroundTransparency = state == "rest" and 1 or 0 }, 0.12)
			end
			head.MouseEnter:Connect(function()
				if not self.disabled and not Responsive.touch() then
					self.paintHead("hover")
				end
			end)
			head.MouseLeave:Connect(function()
				self.paintHead("rest")
			end)
			head.MouseButton1Down:Connect(function()
				if not self.disabled then
					self.paintHead("press")
				end
			end)
			head.MouseButton1Up:Connect(function()
				self.paintHead(Responsive.touch() and "rest" or "hover")
			end)
		end

		if config.ContextMenu then
			head.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton2 and not self.disabled then
					Overlay.menu(window, config.ContextMenu, Vector2.new(input.Position.X, input.Position.Y))
				end
			end)
			Input.longPress(head, function()
				self.held = false
			end, function(position)
				if not self.disabled then
					self.held = true
					Overlay.menu(window, config.ContextMenu, Vector2.new(position.X, position.Y))
				end
			end)
		end
		if config.Tooltip then
			local show, hide = Overlay.tooltip(window, head, config.Tooltip)
			if not config.ContextMenu then
				Input.longPress(head, function()
					self.held = false
				end, function()
					self.held = true
					show()
					task.delay(2, hide)
				end)
			end
		end
	end

	table.insert(container.items, self)
	table.insert(window.items, self)
	self.section = container.section
	row.Destroying:Connect(function()
		self:cleanup()
	end)
	if config.Disabled then
		task.defer(function()
			if not self.dead then
				self:SetDisabled(true)
			end
		end)
		self.disabled = true
	end
	return self
end

function Base:cleanup()
	if self.dead then
		return
	end
	self.dead = true
	self.maid:Clean()
	for _, list in ipairs({ self.container.items, self.Window.items }) do
		local index = table.find(list, self)
		if index then
			table.remove(list, index)
		end
	end
end

function Base:Destroy()
	self:cleanup()
	self.row:Destroy()
end

function Base:Body()
	if not self.body then
		self.body = block(self.stack, 3)
		Util.pad(self.body, 2, 8, 10, 8)
		Util.list(self.body, 6)
	end
	return self.body
end

function Base:OnClick(fn)
	self.head.Activated:Connect(function()
		if self.disabled then
			return
		end
		if self.held then
			self.held = false
			return
		end
		fn()
	end)
end

function Base:Fire(...)
	Util.call(self.callback, ...)
end

function Base:SetCallback(fn)
	self.callback = fn
end

function Base:SetName(name)
	self.Name = tostring(name)
	if self.title then
		self.title.Text = self.Name
	end
end

function Base:SetDescription(text)
	self.Description = tostring(text)
	if not self.desc and self.column then
		self.desc, self.restyleDesc = Util.text(self.column, "", { color = "SubText", order = 2, size = self.Window.metrics.Small })
		self.Window:Watch(self.desc, function(metrics)
			self.desc.TextSize = metrics.Small
		end)
	end
	if self.desc then
		self.desc.Text = self.Description
	end
end

function Base:SetVisible(visible)
	self.userVisible = visible and true or false
	self.row.Visible = self.userVisible and self.match
end

function Base:SetMatch(match)
	self.match = match
	self.row.Visible = self.userVisible and match
end

function Base:SetDisabled(disabled)
	self.disabled = disabled and true or false
	if self.disabled and not self.blocker then
		local blocker = Util.button(self.row, { Name = "Blocker", ZIndex = 20, BackgroundTransparency = 0.45, Selectable = false })
		Theme.bind(blocker, { BackgroundColor3 = "Disabled" })
		local function fit()
			blocker.Size = UDim2.new(1, 0, 0, self.stack.AbsoluteSize.Y)
		end
		self.stack:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		fit()
		self.blocker = blocker
	end
	if self.blocker then
		self.blocker.Visible = self.disabled
	end
	if self.onDisabled then
		self.onDisabled(self.disabled)
	end
end

---------------------------------------------------------------- Controls: button, toggle, checkbox, radio
function Components:CreateButton(config)
	local item = Base.new(self, "Button", config, { clickable = true, control = 18, controlHeight = 18, spec = { Variant = "string" } })
	local variant = item.config.Variant or "Default"
	local primary = variant == "Primary"
	local arrow = centered(Icons.make(item.control, "arrow-right", 16, primary and "AccentText" or "SubText"))
	if primary then
		local restyle = Theme.bind(item.head, { BackgroundColor3 = "Accent" })
		restyle({ BackgroundColor3 = "Accent" })
		item.head.BackgroundTransparency = 0
		item.restyleTitle({ TextColor3 = "AccentText" })
		if item.desc then
			item.restyleDesc({ TextColor3 = "AccentText" })
		end
		if item.icon then
			item.icon:SetToken("AccentText")
		end
		item.paintHead = function(state)
			restyle({ BackgroundColor3 = "Accent" })
			Anim.play(item.head, { BackgroundTransparency = state == "rest" and 0 or (state == "hover" and 0.12 or 0.28) }, 0.1)
		end
	elseif variant == "Outline" then
		Theme.stroke(item.head, "Border")
	end
	item.arrow = arrow
	function item:Press()
		if not self.disabled then
			self:Fire()
		end
	end
	item:OnClick(function()
		item:Press()
	end)
	return item
end

function Components:CreateToggle(config)
	local item = Base.new(self, "Toggle", config, { clickable = true, control = 40, controlHeight = 22, spec = { Default = "boolean" } })
	local track = Util.frame(item.control, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0 })
	Theme.round(track)
	local knob = Util.frame(track, { Size = UDim2.fromOffset(16, 16), BackgroundTransparency = 0 })
	Theme.round(knob)
	local restyleTrack = Theme.bind(track, { BackgroundColor3 = "Border" })
	local restyleKnob = Theme.bind(knob, { BackgroundColor3 = "SubText" })
	item.Value = item.config.Default or false
	local function paint(animate)
		local on = item.Value
		local duration = animate and 0.18 or nil
		restyleTrack({ BackgroundColor3 = on and "Accent" or "Border" }, duration)
		restyleKnob({ BackgroundColor3 = on and "AccentText" or "SubText" }, duration)
		local position = UDim2.new(on and 1 or 0, on and -19 or 3, 0.5, -8)
		if animate then
			Anim.play(knob, { Position = position }, 0.18)
		else
			Anim.set(knob, { Position = position })
		end
	end
	function item:Set(value, silent)
		value = value and true or false
		if value == self.Value then
			return
		end
		self.Value = value
		paint(true)
		if not silent then
			self:Fire(value)
		end
	end
	function item:Get()
		return self.Value
	end
	function item:Toggle()
		self:Set(not self.Value)
	end
	item:OnClick(function()
		item:Toggle()
	end)
	paint(false)
	return item
end

function Components:CreateCheckbox(config)
	local item = Base.new(self, "Checkbox", config, { clickable = true, control = 22, controlHeight = 22, spec = { Default = "boolean" } })
	local box = Util.frame(item.control, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0 })
	Theme.corner(box, 0.6)
	local _, restyleStroke = Theme.stroke(box, "Border")
	local restyleBox = Theme.bind(box, { BackgroundColor3 = "Secondary" })
	local check = centered(Icons.make(box, "check", 16, "AccentText"))
	item.Value = item.config.Default or false
	local function paint(animate)
		local on = item.Value
		restyleBox({ BackgroundColor3 = on and "Accent" or "Secondary" }, animate and 0.14 or nil)
		restyleStroke({ Color = on and "Accent" or "SubText" })
		check.Frame.Visible = on
	end
	function item:Set(value, silent)
		value = value and true or false
		if value == self.Value then
			return
		end
		self.Value = value
		paint(true)
		if not silent then
			self:Fire(value)
		end
	end
	function item:Get()
		return self.Value
	end
	item:OnClick(function()
		item:Set(not item.Value)
	end)
	paint(false)
	return item
end

function Components:CreateRadio(config)
	local item = Base.new(self, "Radio", config, { spec = { Options = "table", Default = "string" } })
	local window = item.Window
	local body = item:Body()
	local rows = {}
	item.Options = item.config.Options or {}
	item.Value = item.config.Default
	if item.Value and not table.find(item.Options, item.Value) then
		error("[Graphite] CreateRadio: Default is not one of Options", 2)
	end
	local function paint()
		for _, row in ipairs(rows) do
			local on = row.option == item.Value
			row.dot.Visible = on
			row.restyle({ Color = on and "Accent" or "SubText" })
		end
	end
	function item:Set(option, silent)
		if option ~= nil and not table.find(self.Options, option) then
			error("[Graphite] Radio:Set: unknown option '" .. tostring(option) .. "'", 2)
		end
		if option == self.Value then
			return
		end
		self.Value = option
		paint()
		if not silent then
			self:Fire(option)
		end
	end
	function item:Get()
		return self.Value
	end
	for index, option in ipairs(item.Options) do
		local button = Util.button(body, { Size = UDim2.new(1, 0, 0, window.metrics.Control), LayoutOrder = index })
		button.SelectionImageObject = window.focusRing
		Util.list(button, 10, true, { VerticalAlignment = Enum.VerticalAlignment.Center })
		local ring = Util.frame(button, { Size = UDim2.fromOffset(16, 16), LayoutOrder = 1 })
		Theme.round(ring)
		local _, restyle = Theme.stroke(ring, "SubText")
		local dot = Util.frame(ring, { Size = UDim2.fromOffset(8, 8), Position = UDim2.fromOffset(4, 4), BackgroundTransparency = 0 })
		Theme.round(dot)
		Theme.bind(dot, { BackgroundColor3 = "Accent" })
		Util.text(button, tostring(option), { order = 2, box = UDim2.new(1, -30, 0, 0) })
		button.Activated:Connect(function()
			if not item.disabled then
				item:Set(option)
			end
		end)
		table.insert(rows, { option = option, dot = dot, restyle = restyle })
	end
	paint()
	return item
end

---------------------------------------------------------------- Controls: slider, stepper, progress
local function makeBar(parent, height)
	local track = Util.frame(parent, { Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 0 })
	Theme.bind(track, { BackgroundColor3 = "Border" })
	Theme.round(track)
	local fill = Util.frame(track, { Size = UDim2.fromScale(0, 1), BackgroundTransparency = 0 })
	Theme.bind(fill, { BackgroundColor3 = "Accent" })
	Theme.round(fill)
	return track, fill
end

local function readout(item)
	local label = Util.text(item.control, "", {
		align = Enum.TextXAlignment.Right, color = "SubText", box = UDim2.fromScale(1, 1),
		auto = Enum.AutomaticSize.None, wrap = false,
	})
	return label
end

local function range(config, kind)
	local low, high = config.Min or 0, config.Max or 100
	if high <= low then
		error("[Graphite] Create" .. kind .. ": Max must be greater than Min", 3)
	end
	return low, high
end

function Components:CreateSlider(config)
	local item = Base.new(self, "Slider", config, {
		control = 64, controlHeight = 18,
		spec = { Min = "number", Max = "number", Default = "number", Increment = "number", Suffix = "string" },
	})
	local cfg = item.config
	local low, high = range(cfg, "Slider")
	local step = cfg.Increment or 1
	local knobSize = item.Window.metrics.Touch and 18 or 14
	local label = readout(item)
	local hit = Util.button(item:Body(), { Size = UDim2.new(1, 0, 0, item.Window.metrics.Touch and 30 or 22) })
	hit.SelectionImageObject = item.Window.focusRing
	local track, fill = makeBar(hit, 4)
	track.Size = UDim2.new(1, -knobSize, 0, 4)
	track.Position = UDim2.new(0, knobSize / 2, 0.5, -2)
	local knob = Util.frame(track, { Size = UDim2.fromOffset(knobSize, knobSize), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 0 })
	Theme.round(knob)
	Theme.bind(knob, { BackgroundColor3 = "Accent" })
	item.Value = Util.snap(cfg.Default or low, low, high, step)
	local function paint()
		local alpha = (item.Value - low) / (high - low)
		fill.Size = UDim2.fromScale(alpha, 1)
		knob.Position = UDim2.fromScale(alpha, 0.5)
		label.Text = Util.format(item.Value) .. (cfg.Suffix or "")
	end
	function item:Set(value, silent)
		if type(value) ~= "number" then
			error("[Graphite] Slider:Set expects a number", 2)
		end
		value = Util.snap(value, low, high, step)
		if value == self.Value then
			return
		end
		self.Value = value
		paint()
		if not silent then
			self:Fire(value)
		end
	end
	function item:Get()
		return self.Value
	end
	Input.dragArea(hit, function()
		return not item.disabled
	end, function(position)
		local alpha = math.clamp((position.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
		item:Set(low + alpha * (high - low))
	end)
	paint()
	return item
end

local function miniButton(parent, window, iconName, order, fn)
	local size = window.metrics.Control
	local button = Util.button(parent, { Size = UDim2.fromOffset(size, size), LayoutOrder = order, BackgroundTransparency = 0 })
	Theme.bind(button, { BackgroundColor3 = "Secondary" })
	Theme.corner(button, 0.75)
	Theme.stroke(button)
	button.SelectionImageObject = window.focusRing
	local icon = centered(Icons.make(button, iconName, window.metrics.Icon, "Icon"))
	button.Activated:Connect(fn)
	return button, icon
end

function Components:CreateStepper(config)
	local m = self.window.metrics
	local width = m.Control * 2 + 44
	local item = Base.new(self, "Stepper", config, {
		control = width, spec = { Min = "number", Max = "number", Default = "number", Step = "number" },
	})
	local cfg = item.config
	local low, high = range(cfg, "Stepper")
	local step = cfg.Step or 1
	item.Value = Util.snap(cfg.Default or low, low, high, step)
	local value = Util.text(item.control, "", {
		align = Enum.TextXAlignment.Center, box = UDim2.new(0, 44, 1, 0), auto = Enum.AutomaticSize.None, wrap = false,
	})
	value.Position = UDim2.fromOffset(m.Control, 0)
	function item:Set(n, silent)
		if type(n) ~= "number" then
			error("[Graphite] Stepper:Set expects a number", 2)
		end
		n = Util.snap(n, low, high, step)
		if n == self.Value then
			return
		end
		self.Value = n
		value.Text = Util.format(n)
		if not silent then
			self:Fire(n)
		end
	end
	function item:Get()
		return self.Value
	end
	miniButton(item.control, item.Window, "minus", 1, function()
		if not item.disabled then
			item:Set(item.Value - step)
		end
	end)
	local plus = miniButton(item.control, item.Window, "plus", 2, function()
		if not item.disabled then
			item:Set(item.Value + step)
		end
	end)
	plus.Position = UDim2.new(1, -m.Control, 0, 0)
	value.Text = Util.format(item.Value)
	return item
end

function Components:CreateProgressBar(config)
	local item = Base.new(self, "ProgressBar", config, { control = 48, controlHeight = 18, spec = { Default = "number" } })
	local label = readout(item)
	local _, fill = makeBar(item:Body(), 6)
	item.Value = math.clamp(item.config.Default or 0, 0, 1)
	local function paint(animate)
		label.Text = math.floor(item.Value * 100 + 0.5) .. "%"
		local size = UDim2.fromScale(item.Value, 1)
		if animate then
			Anim.play(fill, { Size = size }, 0.25)
		else
			Anim.set(fill, { Size = size })
		end
	end
	function item:Set(n, silent, instant)
		n = math.clamp(n, 0, 1)
		if n == self.Value then
			return
		end
		self.Value = n
		paint(not instant)
		if not silent then
			self:Fire(n)
		end
	end
	function item:Get()
		return self.Value
	end
	paint(false)
	return item
end

function Components:CreateProgressControl(config)
	local m = self.window.metrics
	local item = Base.new(self, "ProgressControl", config, {
		control = m.Control * 2 + 6, spec = { Duration = "number", Default = "number", OnProgress = "function" },
	})
	local cfg = item.config
	local duration = math.max(0.1, cfg.Duration or 5)
	local _, fill = makeBar(item:Body(), 6)
	item.Value = math.clamp(cfg.Default or 0, 0, 1)
	item.Running = false
	local connection, playIcon, pauseIcon
	local function paint()
		fill.Size = UDim2.fromScale(item.Value, 1)
		playIcon.Frame.Visible = not item.Running
		pauseIcon.Frame.Visible = item.Running
	end
	function item:Pause()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		self.Running = false
		paint()
	end
	function item:Set(n)
		self.Value = math.clamp(n, 0, 1)
		paint()
		Util.call(cfg.OnProgress, self.Value)
	end
	function item:Get()
		return self.Value
	end
	function item:Start()
		if self.Running or self.dead then
			return
		end
		if self.Value >= 1 then
			self.Value = 0
		end
		self.Running = true
		connection = RunService.Heartbeat:Connect(function(delta)
			self:Set(self.Value + delta / duration)
			if self.Value >= 1 then
				self:Pause()
				self:Fire()
			end
		end)
		paint()
	end
	function item:Reset()
		self:Pause()
		self:Set(0)
	end
	local play, icon = miniButton(item.control, item.Window, "play", 1, function()
		if item.disabled then
			return
		end
		if item.Running then
			item:Pause()
		else
			item:Start()
		end
	end)
	playIcon = icon
	pauseIcon = centered(Icons.make(play, "pause", m.Icon, "Icon"))
	local reset = miniButton(item.control, item.Window, "refresh", 2, function()
		if not item.disabled then
			item:Reset()
		end
	end)
	reset.Position = UDim2.new(1, -m.Control, 0, 0)
	item.maid:Add(function()
		if connection then
			connection:Disconnect()
			connection = nil
		end
	end)
	paint()
	return item
end

---------------------------------------------------------------- Controls: dropdown
function Components:CreateDropdown(config)
	local item = Base.new(self, "Dropdown", config, {
		spec = { Options = "table", MultiSelect = "boolean", Searchable = "boolean", Placeholder = "string" },
	})
	local cfg, window, m = item.config, item.Window, item.Window.metrics
	local multi = cfg.MultiSelect == true
	local options = { table.unpack(cfg.Options or {}) }
	local placeholder = cfg.Placeholder or (multi and "Select options" or "Select an option")
	local body = item:Body()

	local header = Util.button(body, { Size = UDim2.new(1, 0, 0, m.Control), BackgroundTransparency = 0, LayoutOrder = 1 })
	Theme.bind(header, { BackgroundColor3 = "Secondary" })
	Theme.corner(header, 0.75)
	Theme.stroke(header)
	header.SelectionImageObject = window.focusRing
	Util.pad(header, 0, 10)
	local shown = Util.text(header, "", { box = UDim2.new(1, -24, 1, 0), auto = Enum.AutomaticSize.None, wrap = false })
	local down = Icons.make(header, "chevron-down", 16, "SubText")
	local up = Icons.make(header, "chevron-up", 16, "SubText")
	for _, chevron in ipairs({ down, up }) do
		chevron.Frame.AnchorPoint = Vector2.new(1, 0.5)
		chevron.Frame.Position = UDim2.fromScale(1, 0.5)
	end
	up.Frame.Visible = false

	local panel = block(body, 2, { Visible = false })
	Util.list(panel, 4)
	local query = ""
	local search
	if cfg.Searchable then
		local field = Util.frame(panel, { Size = UDim2.new(1, 0, 0, m.Control), BackgroundTransparency = 0, LayoutOrder = 1 })
		Theme.bind(field, { BackgroundColor3 = "Secondary" })
		Theme.corner(field, 0.75)
		Util.pad(field, 0, 10)
		search = Util.create("TextBox", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "", PlaceholderText = "Search options",
			TextSize = m.Text, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, Parent = field,
		})
		Theme.bind(search, { TextColor3 = "Text", PlaceholderColor3 = "SubText", Font = "Font" })
	end
	local list = Util.scroller(panel, { Size = UDim2.new(1, 0, 0, 0), LayoutOrder = 2 })
	Util.list(list, 2)

	local function sanitize(value)
		if multi then
			local result = {}
			for _, option in ipairs(options) do
				if type(value) == "table" and table.find(value, option) then
					table.insert(result, option)
				end
			end
			return result
		end
		if value ~= nil and table.find(options, value) then
			return value
		end
		return nil
	end
	local function paintHeader()
		local text = placeholder
		if multi and #item.Value > 3 then
			text = #item.Value .. " selected"
		elseif multi and #item.Value > 0 then
			local names = {}
			for _, value in ipairs(item.Value) do
				table.insert(names, tostring(value))
			end
			text = table.concat(names, ", ")
		elseif not multi and item.Value ~= nil then
			text = tostring(item.Value)
		end
		shown.Text = text
	end
	local rows = {}
	local choose
	local function render()
		for _, row in ipairs(rows) do
			row:Destroy()
		end
		rows = {}
		local count = 0
		for _, option in ipairs(options) do
			if query == "" or Util.matches(query, option) then
				count = count + 1
				local selected
				if multi then
					selected = table.find(item.Value, option) ~= nil
				else
					selected = item.Value == option
				end
				local row = Util.button(list, { Size = UDim2.new(1, -6, 0, m.Control), LayoutOrder = count, BackgroundTransparency = selected and 0 or 1 })
				Theme.bind(row, { BackgroundColor3 = "Accent" })
				Theme.corner(row, 0.75)
				Util.pad(row, 0, 10)
				row.SelectionImageObject = window.focusRing
				Util.text(row, tostring(option), {
					box = UDim2.new(1, -22, 1, 0), auto = Enum.AutomaticSize.None, wrap = false,
					color = selected and "AccentText" or "Text",
				})
				if selected then
					local check = Icons.make(row, "check", 15, "AccentText")
					check.Frame.AnchorPoint = Vector2.new(1, 0.5)
					check.Frame.Position = UDim2.fromScale(1, 0.5)
				end
				row.Activated:Connect(function()
					choose(option)
				end)
				table.insert(rows, row)
			end
		end
		if count == 0 then
			local none = Util.text(list, "No matching options", { color = "SubText", box = UDim2.new(1, 0, 0, m.Control), auto = Enum.AutomaticSize.None })
			table.insert(rows, none)
		end
		return math.min(math.max(count, 1), 5) * (m.Control + 2)
	end
	local function same(a, b)
		if not multi then
			return a == b
		end
		if #a ~= #b then
			return false
		end
		for i = 1, #a do
			if a[i] ~= b[i] then
				return false
			end
		end
		return true
	end

	item.Value = sanitize(cfg.Default)
	item.IsOpen = false
	function item:Set(value, silent)
		local clean = sanitize(value)
		if not multi and value ~= nil and clean == nil then
			error("[Graphite] Dropdown:Set: unknown option '" .. tostring(value) .. "'", 2)
		end
		if same(clean, self.Value) then
			return
		end
		self.Value = clean
		paintHeader()
		if self.IsOpen then
			list.Size = UDim2.new(1, 0, 0, render())
		end
		if not silent then
			self:Fire(multi and { table.unpack(clean) } or clean)
		end
	end
	function item:Get()
		if multi then
			return { table.unpack(self.Value) }
		end
		return self.Value
	end
	function item:Open()
		if self.IsOpen or self.disabled then
			return
		end
		if window.openDropdown and window.openDropdown ~= self then
			window.openDropdown:Close()
		end
		window.openDropdown = self
		self.IsOpen = true
		up.Frame.Visible, down.Frame.Visible = true, false
		panel.Visible = true
		local height = render()
		list.Size = UDim2.new(1, 0, 0, 0)
		Anim.play(list, { Size = UDim2.new(1, 0, 0, height) }, 0.2)
	end
	function item:Close()
		if not self.IsOpen then
			return
		end
		self.IsOpen = false
		if window.openDropdown == self then
			window.openDropdown = nil
		end
		up.Frame.Visible, down.Frame.Visible = false, true
		Anim.after(Anim.play(list, { Size = UDim2.new(1, 0, 0, 0) }, 0.14), function()
			panel.Visible = false
		end)
	end
	function item:SetOptions(newOptions)
		options = { table.unpack(newOptions) }
		self.Value = sanitize(self.Value)
		paintHeader()
		if self.IsOpen then
			list.Size = UDim2.new(1, 0, 0, render())
		end
	end
	choose = function(option)
		if item.disabled then
			return
		end
		if multi then
			local value = item:Get()
			local index = table.find(value, option)
			if index then
				table.remove(value, index)
			else
				table.insert(value, option)
			end
			item:Set(value)
		else
			item:Set(option)
			item:Close()
		end
	end
	header.Activated:Connect(function()
		if item.IsOpen then
			item:Close()
		elseif not item.disabled then
			item:Open()
		end
	end)
	if search then
		search:GetPropertyChangedSignal("Text"):Connect(function()
			query = string.lower(search.Text)
			if item.IsOpen then
				list.Size = UDim2.new(1, 0, 0, render())
			end
		end)
	end
	item.maid:Add(function()
		if window.openDropdown == item then
			window.openDropdown = nil
		end
	end)
	paintHeader()
	return item
end

function Components:CreateMultiDropdown(config)
	local copy = {}
	for key, value in pairs(config or {}) do
		copy[key] = value
	end
	copy.MultiSelect = true
	return self:CreateDropdown(copy)
end

---------------------------------------------------------------- Controls: keybind
local function parseKey(value)
	if value == nil or value == "None" then
		return nil
	end
	if typeof(value) == "EnumItem" then
		return value
	end
	local ok, key = pcall(function()
		return Enum.KeyCode[value]
	end)
	if not ok or not key then
		error("[Graphite] unknown key '" .. tostring(value) .. "'", 3)
	end
	return key
end

function Components:CreateKeybind(config)
	local item = Base.new(self, "Keybind", config, { control = 104, spec = { Mode = "string", OnChanged = "function" } })
	local cfg, window = item.config, item.Window
	local mode = cfg.Mode or "Press"
	if mode ~= "Press" and mode ~= "Toggle" and mode ~= "Hold" then
		error("[Graphite] CreateKeybind: Mode must be Press, Toggle or Hold", 2)
	end
	local chip = Util.button(item.control, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0 })
	Theme.bind(chip, { BackgroundColor3 = "Secondary" })
	Theme.corner(chip, 0.75)
	local _, restyleStroke = Theme.stroke(chip)
	chip.SelectionImageObject = window.focusRing
	local label = Util.text(chip, "", {
		align = Enum.TextXAlignment.Center, box = UDim2.fromScale(1, 1), auto = Enum.AutomaticSize.None,
		wrap = false, weight = "FontMedium", size = window.metrics.Small,
	})
	item.Key = parseKey(cfg.Default)
	item.State = false
	local bind = { key = item.Key }
	local function paint()
		if not UserInputService.KeyboardEnabled then
			label.Text = mode == "Toggle" and (item.State and "On" or "Off") or "Run"
		else
			label.Text = item.Key and item.Key.Name or "None"
		end
		restyleStroke({ Color = "Border" })
	end
	bind.active = function()
		return not item.disabled and not window.destroyed
	end
	bind.down = function()
		if mode == "Press" then
			item:Fire(item.Key)
		elseif mode == "Toggle" then
			item.State = not item.State
			paint()
			item:Fire(item.State)
		else
			item:Fire(true)
		end
	end
	bind.up = function()
		if mode == "Hold" then
			item:Fire(false)
		end
	end
	function item:Set(value, silent)
		local key = parseKey(value)
		if key and key == window.toggleKey then
			window:Toast(key.Name .. " is reserved for showing and hiding the window")
			paint()
			return
		end
		if key then
			for _, other in ipairs(window.items) do
				if other ~= self and other.Kind == "Keybind" and other.Key == key then
					other:Set(nil)
					window:Toast(other.Name .. " was unbound from " .. key.Name)
				end
			end
		end
		self.Key = key
		bind.key = key
		paint()
		if not silent then
			Util.call(cfg.OnChanged, key)
		end
	end
	function item:Get()
		return self.Key
	end
	chip.Activated:Connect(function()
		if item.disabled then
			return
		end
		if not UserInputService.KeyboardEnabled then
			bind.down()
			bind.up()
			return
		end
		if window.cancelCapture then
			window.cancelCapture()
		end
		label.Text = "Press a key"
		restyleStroke({ Color = "Accent" })
		window.cancelCapture = paint
		Input.capture = function(key)
			window.cancelCapture = nil
			if key == Enum.KeyCode.Escape then
				paint()
			elseif key == Enum.KeyCode.Backspace then
				item:Set(nil)
			else
				item:Set(key)
			end
		end
	end)
	local unbind = Input.bind(bind)
	item.maid:Add(function()
		unbind()
		if window.cancelCapture == paint then
			window.cancelCapture = nil
			Input.capture = nil
		end
	end)
	paint()
	return item
end

---------------------------------------------------------------- Controls: text entry
local function makeField(window, parent, opts)
	local m = window.metrics
	local frame = Util.frame(parent, {
		Size = opts.size or UDim2.new(1, 0, 0, opts.height or m.Control),
		BackgroundTransparency = 0, LayoutOrder = opts.order or 1,
	})
	Theme.bind(frame, { BackgroundColor3 = "Secondary" })
	Theme.corner(frame, 0.75)
	local _, restyleStroke = Theme.stroke(frame)
	Util.pad(frame, 0, 10)
	local box = Util.create("TextBox", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = opts.text or "",
		PlaceholderText = opts.placeholder or "", TextSize = m.Text, ClearTextOnFocus = false,
		TextXAlignment = opts.align or Enum.TextXAlignment.Left, ClipsDescendants = true, Parent = frame,
	})
	Theme.bind(box, { TextColor3 = "Text", PlaceholderColor3 = "SubText", Font = "Font" })
	box.Focused:Connect(function()
		restyleStroke({ Color = "Accent" }, 0.12)
	end)
	box.FocusLost:Connect(function()
		restyleStroke({ Color = "Border" }, 0.12)
	end)
	return frame, box
end

local TEXT_SPEC = {
	Placeholder = "string", Default = "string", MaxLength = "number", ClearOnFocus = "boolean",
	Validate = "function", Height = "number",
}

local function textEntry(container, kind, config, multiline)
	local item = Base.new(container, kind, config, { spec = TEXT_SPEC })
	local cfg, window = item.config, item.Window
	local body = item:Body()
	local _, box = makeField(window, body, {
		placeholder = cfg.Placeholder, text = cfg.Default, height = multiline and (cfg.Height or 90) or nil,
	})
	box.ClearTextOnFocus = cfg.ClearOnFocus == true
	if multiline then
		box.MultiLine = true
		box.TextWrapped = true
		box.TextYAlignment = Enum.TextYAlignment.Top
		box.Position = UDim2.fromOffset(0, 8)
		box.Size = UDim2.new(1, 0, 1, -16)
	end
	item.Value = cfg.Default or ""
	local problem
	local function showProblem(message)
		if message and not problem then
			problem = Util.text(body, "", { size = window.metrics.Small, order = 2, weight = "FontMedium" })
		end
		if problem then
			problem.Visible = message ~= nil
			problem.Text = message and tostring(message) or ""
		end
	end
	local function limit(text)
		if cfg.MaxLength then
			local count = utf8.len(text)
			if count and count > cfg.MaxLength then
				return string.sub(text, 1, utf8.offset(text, cfg.MaxLength + 1) - 1)
			end
		end
		return text
	end
	local function commit(text, enter, silent)
		if cfg.Validate then
			local ok, valid, message = pcall(cfg.Validate, text)
			if not ok then
				warn("[Graphite] Validate error: " .. tostring(valid))
				valid, message = false, nil
			end
			if not valid then
				showProblem(message or "That value is not accepted")
				return false
			end
		end
		showProblem(nil)
		local changed = text ~= item.Value
		item.Value = text
		if not silent and (changed or enter) then
			item:Fire(text, enter)
		end
		return true
	end
	box:GetPropertyChangedSignal("Text"):Connect(function()
		local limited = limit(box.Text)
		if limited ~= box.Text then
			box.Text = limited
		end
	end)
	box.FocusLost:Connect(function(enter)
		if not item.disabled then
			commit(box.Text, enter)
		end
	end)
	function item:Set(text, silent)
		text = limit(tostring(text))
		box.Text = text
		return commit(text, false, silent)
	end
	function item:Get()
		return self.Value
	end
	item.onDisabled = function(disabled)
		box.TextEditable = not disabled
	end
	item.box = box
	return item
end

function Components:CreateTextbox(config)
	return textEntry(self, "Textbox", config, false)
end

function Components:CreateMultilineTextbox(config)
	return textEntry(self, "MultilineTextbox", config, true)
end

function Components:CreateInput(config)
	local item = Base.new(self, "Input", config, {
		spec = { Placeholder = "string", Default = "string", ButtonText = "string", ClearOnSubmit = "boolean" },
	})
	local cfg, window, m = item.config, item.Window, item.Window.metrics
	local row = Util.frame(item:Body(), { Size = UDim2.new(1, 0, 0, m.Control) })
	local width = 84
	local _, box = makeField(window, row, { size = UDim2.new(1, -(width + 8), 1, 0), placeholder = cfg.Placeholder, text = cfg.Default })
	local button = Util.button(row, { Position = UDim2.new(1, -width, 0, 0), Size = UDim2.new(0, width, 1, 0), BackgroundTransparency = 0 })
	Theme.bind(button, { BackgroundColor3 = "Accent" })
	Theme.corner(button, 0.75)
	button.SelectionImageObject = window.focusRing
	Util.text(button, cfg.ButtonText or "Apply", {
		box = UDim2.fromScale(1, 1), auto = Enum.AutomaticSize.None, align = Enum.TextXAlignment.Center,
		color = "AccentText", weight = "FontMedium", wrap = false, size = m.Small,
	})
	item.Value = cfg.Default or ""
	local function submit()
		if item.disabled then
			return
		end
		item.Value = box.Text
		item:Fire(box.Text)
		if cfg.ClearOnSubmit then
			box.Text = ""
		end
	end
	button.Activated:Connect(submit)
	box.FocusLost:Connect(function(enter)
		if enter then
			submit()
		end
	end)
	function item:Set(text)
		box.Text = tostring(text)
		self.Value = box.Text
	end
	function item:Get()
		return box.Text
	end
	item.Submit = submit
	item.onDisabled = function(disabled)
		box.TextEditable = not disabled
	end
	return item
end

function Components:CreateNumberInput(config)
	local item = Base.new(self, "NumberInput", config, {
		control = 96, spec = { Min = "number", Max = "number", Default = "number", Increment = "number" },
	})
	local cfg, window = item.config, item.Window
	local low, high = cfg.Min or -math.huge, cfg.Max or math.huge
	if high < low then
		error("[Graphite] CreateNumberInput: Max must not be less than Min", 2)
	end
	local function normalize(n)
		local step = cfg.Increment
		if step and step > 0 then
			local origin = cfg.Min or 0
			n = origin + math.floor((n - origin) / step + 0.5) * step
		end
		return math.clamp(n, low, high)
	end
	item.Value = normalize(cfg.Default or math.clamp(0, low, high))
	local _, box = makeField(window, item.control, {
		size = UDim2.fromScale(1, 1), text = Util.format(item.Value), align = Enum.TextXAlignment.Center,
	})
	function item:Set(n, silent)
		if type(n) ~= "number" or n ~= n then
			error("[Graphite] NumberInput:Set expects a number", 2)
		end
		n = normalize(n)
		box.Text = Util.format(n)
		if n == self.Value then
			return
		end
		self.Value = n
		if not silent then
			self:Fire(n)
		end
	end
	function item:Get()
		return self.Value
	end
	box:GetPropertyChangedSignal("Text"):Connect(function()
		local clean = string.gsub(box.Text, "[^%d%.%-]", "")
		if clean ~= box.Text then
			box.Text = clean
		end
	end)
	box.FocusLost:Connect(function()
		local n = tonumber(box.Text)
		if n and not item.disabled then
			item:Set(n)
		else
			box.Text = Util.format(item.Value)
		end
	end)
	item.onDisabled = function(disabled)
		box.TextEditable = not disabled
	end
	return item
end

function Components:CreateSearchbox(config)
	local item = Base.new(self, "Searchbox", config, { spec = { Placeholder = "string", Default = "string", Debounce = "number" } })
	local cfg, window, m = item.config, item.Window, item.Window.metrics
	local frame, box = makeField(window, item:Body(), { placeholder = cfg.Placeholder or "Search", text = cfg.Default })
	box.Position = UDim2.fromOffset(m.Icon + 8, 0)
	box.Size = UDim2.new(1, -(m.Icon + 36), 1, 0)
	local icon = Icons.make(frame, "search", m.Icon, "SubText")
	icon.Frame.AnchorPoint = Vector2.new(0, 0.5)
	icon.Frame.Position = UDim2.fromScale(0, 0.5)
	local clear = Util.button(frame, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(24, 24) })
	centered(Icons.make(clear, "x", 14, "SubText"))
	clear.Visible = box.Text ~= ""
	item.Value = box.Text
	-- compare with the last reported text: signals may be deferred, so a "quiet" flag would not work
	local token, last = 0, box.Text
	box:GetPropertyChangedSignal("Text"):Connect(function()
		item.Value = box.Text
		clear.Visible = box.Text ~= ""
		if box.Text == last then
			return
		end
		last = box.Text
		token = token + 1
		if cfg.Debounce and cfg.Debounce > 0 then
			local mine = token
			task.delay(cfg.Debounce, function()
				if mine == token and not item.dead then
					item:Fire(box.Text)
				end
			end)
		else
			item:Fire(box.Text)
		end
	end)
	clear.Activated:Connect(function()
		if not item.disabled then
			box.Text = ""
		end
	end)
	function item:Set(text, silent)
		text = tostring(text)
		if silent then
			last = text
			token = token + 1
		end
		box.Text = text
		self.Value = text
	end
	function item:Get()
		return self.Value
	end
	item.onDisabled = function(disabled)
		box.TextEditable = not disabled
	end
	return item
end

function Components:CreateEditor(config)
	local item = Base.new(self, "Editor", config, { spec = { Default = "string", Placeholder = "string", Height = "number" } })
	local cfg, window, m = item.config, item.Window, item.Window.metrics
	local body = item:Body()
	local height = cfg.Height or 160
	local size, line = 14, 14
	local frame = Util.frame(body, { Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 0, ClipsDescendants = true, LayoutOrder = 1 })
	Theme.bind(frame, { BackgroundColor3 = "Secondary" })
	Theme.corner(frame, 0.75)
	Theme.stroke(frame)
	local scroll = Util.scroller(frame, {
		Size = UDim2.fromScale(1, 1), ScrollingDirection = Enum.ScrollingDirection.XY,
		AutomaticCanvasSize = Enum.AutomaticSize.None,
	})
	local numbers = Util.create("TextLabel", {
		BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = size, Text = "1",
		TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(0, 8), Size = UDim2.fromOffset(32, line), Parent = scroll,
	})
	Theme.bind(numbers, { TextColor3 = "SubText" })
	local box = Util.create("TextBox", {
		BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = size, Text = cfg.Default or "",
		PlaceholderText = cfg.Placeholder or "", MultiLine = true, ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(42, 8), Size = UDim2.new(1, -48, 1, -12), Parent = scroll,
	})
	Theme.bind(box, { TextColor3 = "Text", PlaceholderColor3 = "SubText" })
	local footer = Util.frame(body, { Size = UDim2.new(1, 0, 0, m.Control), LayoutOrder = 2 })
	local status = Util.text(footer, "", { color = "SubText", size = m.Small, box = UDim2.new(1, -40, 1, 0), auto = Enum.AutomaticSize.None })
	local clear = miniButton(footer, window, "trash", 1, function()
		if not item.disabled then
			box.Text = ""
			item:Commit()
		end
	end)
	clear.AnchorPoint = Vector2.new(1, 0)
	clear.Position = UDim2.fromScale(1, 0)
	local function update()
		local count, longest, marks = 0, 0, {}
		for text in string.gmatch(box.Text .. "\n", "([^\n]*)\n") do
			count = count + 1
			longest = math.max(longest, #text)
			marks[count] = tostring(count)
		end
		numbers.Text = table.concat(marks, "\n")
		numbers.Size = UDim2.fromOffset(32, count * line + 4)
		local canvasHeight = math.max(height, count * line + 24)
		local canvasWidth = math.max(scroll.AbsoluteSize.X, 42 + longest * 8 + 24)
		box.Size = UDim2.fromOffset(canvasWidth - 48, canvasHeight - 12)
		scroll.CanvasSize = UDim2.fromOffset(canvasWidth, canvasHeight)
		status.Text = string.format("%d %s, %d characters", count, count == 1 and "line" or "lines", #box.Text)
	end
	item.Value = box.Text
	function item:Commit()
		if self.Value ~= box.Text then
			self.Value = box.Text
			self:Fire(box.Text)
		end
	end
	function item:Set(text, silent)
		box.Text = tostring(text)
		update()
		if silent then
			self.Value = box.Text
		else
			self:Commit()
		end
	end
	function item:Get()
		return box.Text
	end
	box:GetPropertyChangedSignal("Text"):Connect(update)
	box.FocusLost:Connect(function()
		item:Commit()
	end)
	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	item.onDisabled = function(disabled)
		box.TextEditable = not disabled
	end
	update()
	return item
end

---------------------------------------------------------------- Controls: color picker
function Components:CreateColorPicker(config)
	local item = Base.new(self, "ColorPicker", config, { clickable = true, control = 44, controlHeight = 22, spec = { Default = "Color3" } })
	local window = item.Window
	local swatch = Util.frame(item.control, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0 })
	Theme.corner(swatch, 0.75)
	Theme.stroke(swatch)
	item.Value = item.config.Default or Color3.new(1, 1, 1)
	local hue, sat, val = item.Value:ToHSV()
	local panel, field, cursor, marker, hex

	local function paint()
		swatch.BackgroundColor3 = item.Value
		if not panel then
			return
		end
		field.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
		cursor.Position = UDim2.fromScale(sat, 1 - val)
		marker.Position = UDim2.fromScale(hue, 0.5)
		hex.Text = "#" .. string.upper(item.Value:ToHex())
	end
	local function pick()
		item.Value = Color3.fromHSV(hue, sat, val)
		paint()
		item:Fire(item.Value)
	end
	local function enabled()
		return not item.disabled
	end
	local function ratio(position, size, value)
		return math.clamp((value - position) / math.max(1, size), 0, 1)
	end
	-- built on first open so that closed pickers stay cheap
	local function build()
		panel = block(item:Body(), 1, { Visible = false })
		Util.list(panel, 10)
		field = Util.frame(panel, { Size = UDim2.new(1, 0, 0, 130), BackgroundTransparency = 0, LayoutOrder = 1 })
		Theme.corner(field, 0.5)
		for _, layer in ipairs({ { 0, Color3.new(1, 1, 1), 0, 1 }, { 90, Color3.new(0, 0, 0), 1, 0 } }) do
			local shade = Util.frame(field, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BackgroundColor3 = layer[2] })
			Theme.corner(shade, 0.5)
			Util.create("UIGradient", { Rotation = layer[1], Transparency = NumberSequence.new(layer[3], layer[4]), Parent = shade })
		end
		cursor = Util.frame(field, { Size = UDim2.fromOffset(12, 12), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 3 })
		Theme.round(cursor)
		Util.create("UIStroke", { Thickness = 2, Color = Color3.new(1, 1, 1), Parent = cursor })
		local area = Util.button(field, { Size = UDim2.fromScale(1, 1), ZIndex = 4, Selectable = false })
		Input.dragArea(area, enabled, function(position)
			sat = ratio(field.AbsolutePosition.X, field.AbsoluteSize.X, position.X)
			val = 1 - ratio(field.AbsolutePosition.Y, field.AbsoluteSize.Y, position.Y)
			pick()
		end)
		local bar = Util.frame(panel, { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1), LayoutOrder = 2 })
		Theme.round(bar)
		local stops = {}
		for i = 0, 6 do
			table.insert(stops, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 1, 1)))
		end
		Util.create("UIGradient", { Color = ColorSequence.new(stops), Parent = bar })
		marker = Util.frame(bar, { Size = UDim2.fromOffset(6, 22), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 3 })
		Theme.round(marker)
		Util.create("UIStroke", { Thickness = 1, Color = Color3.new(0, 0, 0), Parent = marker })
		local hueArea = Util.button(bar, { Size = UDim2.fromScale(1, 1), ZIndex = 4, Selectable = false })
		Input.dragArea(hueArea, enabled, function(position)
			hue = ratio(bar.AbsolutePosition.X, bar.AbsoluteSize.X, position.X)
			pick()
		end)
		local _, box = makeField(window, panel, { order = 3 })
		hex = box
		box.FocusLost:Connect(function()
			local text = string.gsub(box.Text, "#", "")
			if #text == 6 and string.match(text, "^%x+$") and enabled() then
				item:Set(Color3.fromHex(text))
			else
				paint()
			end
		end)
	end
	function item:Set(color, silent)
		if typeof(color) ~= "Color3" then
			error("[Graphite] ColorPicker:Set expects a Color3", 2)
		end
		-- equal colors are skipped so that dragging through grays does not lose the hue
		if color == self.Value then
			return
		end
		self.Value = color
		local h, s, v = color:ToHSV()
		if s > 0 and v > 0 then
			hue = h
		end
		sat, val = s, v
		paint()
		if not silent then
			self:Fire(color)
		end
	end
	function item:Get()
		return self.Value
	end
	function item:Open()
		if not panel then
			build()
		end
		panel.Visible = true
		self.IsOpen = true
		paint()
	end
	function item:Close()
		if panel then
			panel.Visible = false
		end
		self.IsOpen = false
	end
	item:OnClick(function()
		if item.IsOpen then
			item:Close()
		else
			item:Open()
		end
	end)
	paint()
	return item
end

---------------------------------------------------------------- Display components
local function textConfig(config, key)
	if type(config) ~= "table" then
		return { Name = config ~= nil and tostring(config) or nil }
	end
	local copy = {}
	for k, v in pairs(config) do
		copy[k] = v
	end
	if copy.Name == nil then
		copy.Name = copy[key]
	end
	return copy
end

local function textMethods(item)
	function item:Set(text)
		self:SetName(text)
	end
	function item:Get()
		return self.Name
	end
	return item
end

function Components:CreateLabel(config)
	return textMethods(Base.new(self, "Label", textConfig(config, "Text"), { spec = { Text = "string" } }))
end

function Components:CreateHeading(config)
	local item = Base.new(self, "Heading", textConfig(config, "Text"), { spec = { Text = "string" }, titleSize = 19 })
	item.restyleTitle({ Font = "FontBold" })
	return textMethods(item)
end

function Components:CreateParagraph(config)
	config = textConfig(config, "Title")
	config.Description = config.Description or config.Content
	local item = Base.new(self, "Paragraph", config, { spec = { Title = "string", Content = "string" } })
	function item:Set(content)
		self:SetDescription(content)
	end
	function item:Get()
		return self.Description
	end
	return item
end

function Components:CreateDescription(config)
	local item = Base.new(self, "Description", textConfig(config, "Text"), { spec = { Text = "string" }, titleSize = self.window.metrics.Small })
	item.restyleTitle({ TextColor3 = "SubText", Font = "Font" })
	return textMethods(item)
end

function Components:CreateDivider(config)
	local item = Base.new(self, "Divider", config, { noHead = true, noLine = true })
	local holder = Util.frame(item.stack, { Size = UDim2.new(1, 0, 0, 17), LayoutOrder = 2 })
	local rule = Util.frame(holder, { Size = UDim2.new(1, -16, 0, 2), Position = UDim2.fromOffset(8, 8), BackgroundTransparency = 0 })
	Theme.bind(rule, { BackgroundColor3 = "Border" })
	Theme.round(rule)
	return item
end

function Components:CreateSeparator(config)
	local item = Base.new(self, "Separator", textConfig(config, "Text"), { noHead = true, noLine = true, spec = { Text = "string" } })
	local text = item.config.Name
	local holder = Util.frame(item.stack, { Size = UDim2.new(1, 0, 0, text and 26 or 12), LayoutOrder = 2 })
	if text then
		local rule = Util.frame(holder, { Size = UDim2.new(1, -16, 0, 1), Position = UDim2.new(0, 8, 0.5, 0), BackgroundTransparency = 0 })
		Theme.bind(rule, { BackgroundColor3 = "Border" })
		local label = Util.create("TextLabel", {
			Text = text, TextSize = 12, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 18),
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = holder,
		})
		Theme.bind(label, { BackgroundColor3 = "Component", TextColor3 = "SubText", Font = "FontMedium" })
		Util.pad(label, 0, 10)
	end
	return item
end

function Components:CreateBadge(config)
	config = config or {}
	local item = Base.new(self, "Badge", config, { noHead = config.Name == nil, spec = { Items = "table", Text = "string" } })
	local holder = item:Body()
	local flow = block(holder, 1)
	Util.list(flow, 6, true, { Wraps = true })
	if not item.head then
		Util.pad(flow, 6, 0, 0, 0)
	end
	local badges = {}
	function item:Set(entries)
		if type(entries) ~= "table" then
			entries = { entries }
		end
		for _, badge in ipairs(badges) do
			badge:Destroy()
		end
		badges = {}
		self.Value = entries
		for index, entry in ipairs(entries) do
			local data = type(entry) == "table" and entry or { Text = entry }
			local badge = Util.create("TextLabel", {
				Text = tostring(data.Text), TextSize = 12, AutomaticSize = Enum.AutomaticSize.XY, LayoutOrder = index, Parent = flow,
			})
			Theme.bind(badge, {
				BackgroundColor3 = data.Solid and "Accent" or "Secondary",
				TextColor3 = data.Solid and "AccentText" or "Text", Font = "FontMedium",
			})
			Theme.round(badge)
			Util.pad(badge, 4, 10)
			table.insert(badges, badge)
		end
	end
	function item:Get()
		return self.Value
	end
	item:Set(item.config.Items or { item.config.Text or "Badge" })
	return item
end

-- status is carried by shape and text, so it reads without color
local STATUS = {
	Online = { fill = "Accent", stroke = "Accent", width = 1 },
	Busy = { fill = "Accent", stroke = "SubText", width = 3 },
	Idle = { fill = "SubText", stroke = "SubText", width = 1 },
	Offline = { fill = "Component", stroke = "SubText", width = 2 },
}

function Components:CreateStatus(config)
	local item = Base.new(self, "Status", config, { control = 92, controlHeight = 18, spec = { Status = "string", Text = "string" } })
	local holder = item.control
	Util.list(holder, 8, true, { HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center })
	local dot = Util.frame(holder, { Size = UDim2.fromOffset(9, 9), BackgroundTransparency = 0, LayoutOrder = 1 })
	Theme.round(dot)
	local restyleDot = Theme.bind(dot, { BackgroundColor3 = "Accent" })
	local stroke, restyleStroke = Theme.stroke(dot, "Accent")
	local label = Util.text(holder, "", { order = 2, auto = Enum.AutomaticSize.XY, box = UDim2.fromOffset(0, 0), wrap = false, color = "SubText", size = 13 })
	function item:Set(status, text)
		local look = STATUS[status]
		if not look then
			error("[Graphite] Status must be Online, Busy, Idle or Offline", 2)
		end
		self.Value = status
		restyleDot({ BackgroundColor3 = look.fill })
		restyleStroke({ Color = look.stroke })
		stroke.Thickness = look.width
		label.Text = text or status
	end
	function item:Get()
		return self.Value
	end
	item:Set(item.config.Status or "Online", item.config.Text)
	return item
end

function Components:CreateInfoCard(config)
	local item = Base.new(self, "InfoCard", config, { spec = { Caption = "string" } })
	local body = item:Body()
	local value = Util.text(body, "", { weight = "FontBold", size = 28, order = 1 })
	local caption = Util.text(body, "", { color = "SubText", size = 13, order = 2 })
	function item:Set(newValue, newCaption)
		self.Value = newValue
		value.Text = tostring(newValue)
		if newCaption then
			caption.Text = newCaption
		end
		caption.Visible = caption.Text ~= ""
	end
	function item:Get()
		return self.Value
	end
	item:Set(item.config.Value or "-", item.config.Caption)
	return item
end

local function spinner(parent, size)
	local ring = Util.frame(parent, {
		Size = UDim2.fromOffset(size - 5, size - 5), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	})
	Theme.round(ring)
	local stroke = Util.create("UIStroke", { Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = ring })
	Theme.bind(stroke, { Color = "Accent" })
	local gradient = Util.create("UIGradient", { Transparency = NumberSequence.new(0, 1), Parent = stroke })
	local tween
	local function stop()
		if tween then
			tween:Cancel()
			tween = nil
		end
	end
	local function start()
		if tween or not Anim.on() then
			return
		end
		gradient.Rotation = 0
		tween = TweenService:Create(gradient, TweenInfo.new(0.9, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Rotation = 360 })
		tween:Play()
	end
	ring.Destroying:Connect(stop)
	start()
	return ring, start, stop
end

function Components:CreateLoadingIndicator(config)
	local item = Base.new(self, "LoadingIndicator", config, { control = 24, controlHeight = 24 })
	local ring, start, stop = spinner(item.control, 24)
	item.Value = true
	function item:SetActive(active)
		self.Value = active and true or false
		ring.Visible = self.Value
		if self.Value then
			start()
		else
			stop()
		end
	end
	function item:Set(text)
		self:SetName(text)
	end
	function item:Get()
		return self.Value
	end
	item.maid:Add(stop)
	return item
end

function Components:CreateEmptyState(config)
	local item = Base.new(self, "EmptyState", config, { noHead = true, spec = { ActionText = "strin
