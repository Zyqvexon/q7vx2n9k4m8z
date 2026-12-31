--!nocheck

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Library = { Version = "0.0.6", Windows = {} }
local Util, Maid, Anim, Theme = {}, {}, {}, {}
local Icons, Responsive, Input, Overlay = {}, {}, {}, {}
local Base, Components, Window = {}, {}, {}
Maid.__index = Maid
Base.__index = Base
Components.__index = Components
Window.__index = Window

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
	if value >= max then
		return max
	end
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
		Radius = 10,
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
		Background = 14, Secondary = 20, Component = 26, Hover = 40, Border = 46,
		Text = 244, SubText = 168, Accent = 255, AccentText = 12, Icon = 214, Disabled = 12,
	}),
	Light = palette({
		Background = 242, Secondary = 236, Component = 255, Hover = 230, Border = 220,
		Text = 17, SubText = 82, Accent = 17, AccentText = 255, Icon = 45, Disabled = 255,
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
	local ids = {}
	for id in pairs(Theme.binds) do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ipairs(ids) do
		local fn = Theme.binds[id]
		if fn then
			fn(Theme.Current)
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
	local function luma(color)
		return 0.299 * color.R + 0.587 * color.G + 0.114 * color.B
	end
	if changes.Accent and not changes.AccentText and math.abs(luma(result.Accent) - luma(result.AccentText)) < 0.4 then
		local value = luma(result.Accent) > 0.5 and 12 or 255
		result.AccentText = Color3.fromRGB(value, value, value)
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
	local shape = Icons.shapes[name] or Icons.shapes[Icons.aliases[name]]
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

local function centered(icon)
	icon.Frame.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Frame.Position = UDim2.fromScale(0.5, 0.5)
	return icon
end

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
		Row = 36,
		Gap = 8,
		Text = 14,
		Small = 12,
		Icon = 16,
		Title = touch and 44 or 48,
		Control = touch and 32 or 30,
	}
	if compact then
		m.Row = m.Row - 8
		m.Gap = m.Gap - 3
		m.Text = m.Text - 1
		m.Small = m.Small - 1
	end
	return m
end

local function hoverTint(button, rest)
	local restyle = Theme.bind(button, { BackgroundColor3 = rest })
	button.MouseEnter:Connect(function()
		if not Responsive.touch() then
			restyle({ BackgroundColor3 = "Hover" }, 0.12)
		end
	end)
	button.MouseLeave:Connect(function()
		restyle({ BackgroundColor3 = rest }, 0.15)
	end)
end

local function hoverFade(button, blocked)
	local restyle = Theme.bind(button, { BackgroundColor3 = "Hover" })
	local function show(alpha, token)
		restyle({ BackgroundColor3 = token or "Hover" })
		Anim.play(button, { BackgroundTransparency = alpha }, 0.12)
	end
	button.MouseEnter:Connect(function()
		if not Responsive.touch() and not (blocked and blocked()) then
			show(0)
		end
	end)
	button.MouseLeave:Connect(function()
		show(1)
	end)
	button.MouseButton1Down:Connect(function()
		if not (blocked and blocked()) then
			show(0, "Border")
		end
	end)
	button.MouseButton1Up:Connect(function()
		show(Responsive.touch() and 1 or 0)
	end)
end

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
		Input.cancelCapture = nil
		Input.endDrag()
	end
end

function Input.bind(bind)
	table.insert(Input.binds, bind)
	return function()
		local index = table.find(Input.binds, bind)
		if index then
			table.remove(Input.binds, index)
		end
	end
end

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

local function popIn(target)
	if Anim.on() then
		local scale = Util.create("UIScale", { Scale = 0.95, Parent = target })
		Anim.play(scale, { Scale = 1 }, 0.25, Enum.EasingStyle.Back)
		return scale
	end
	return nil
end

function Overlay.push(window, options)
	options = options or {}
	if not next(window.overlays) then
		window.z = 20
	end
	window.z = window.z + 10
	local scrim = Util.button(window.layer, {
		Name = "Overlay", Size = UDim2.fromScale(1, 1), ZIndex = window.z,
		BackgroundColor3 = Color3.new(0, 0, 0), Selectable = false,
	})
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
	if not window.destroyed then
		table.insert(Input.overlays, overlay)
		window.overlays[overlay] = true
	end
	return overlay
end

function Overlay.card(overlay, props)
	props.Selectable = false
	props.BackgroundTransparency = 0
	local card = Util.button(overlay.frame, props)
	Theme.bind(card, { BackgroundColor3 = "Component" })
	Theme.corner(card, 1.4)
	local edge = Theme.stroke(card, "SubText")
	edge.Transparency = 0.5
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
			if token == mine and target.Parent and window.visible then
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
			hoverFade(button, function()
				return item.Disabled
			end)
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
			button.Activated:Connect(function()
				if not item.Disabled and not overlay.closed then
					overlay.close()
					Util.call(item.Callback)
				end
			end)
		end
	end
	return overlay
end

local NOTICE_ICONS = { Info = "info", Success = "success", Warning = "warning", Error = "error", Custom = "bell" }

local function textButton(parent, window, label, solid, order, fn)
	local button = Util.button(parent, {
		Size = UDim2.fromOffset(0, window.metrics.Control), AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = order, BackgroundTransparency = 0,
	})
	if solid then
		Theme.bind(button, { BackgroundColor3 = "Accent" })
		button.MouseEnter:Connect(function()
			if not Responsive.touch() then
				Anim.play(button, { BackgroundTransparency = 0.12 }, 0.12)
			end
		end)
		button.MouseLeave:Connect(function()
			Anim.play(button, { BackgroundTransparency = 0 }, 0.12)
		end)
	else
		hoverTint(button, "Component")
	end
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
	local wrap, group
	local function limit()
		return math.clamp(math.floor(window:Screen().Y / 110), 1, 4)
	end
	function handle.Show()
		if handle.closed or window.destroyed then
			return
		end
		window.live = window.live + 1
		window.noteOrder = window.noteOrder + 1
		handle.shown = true
		window:PlaceNotifications()
		wrap = Util.frame(window.stack, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = window.noteOrder })
		group = Util.create("CanvasGroup", {
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
			GroupTransparency = 1, Position = UDim2.fromOffset(40, 0), Parent = wrap,
		})
		Util.pad(group, 1, 1, 7, 1)
		local card = Util.frame(group, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 0 })
		Theme.bind(card, { BackgroundColor3 = "Component" })
		Theme.corner(card)
		Theme.stroke(card)
		local body = Util.frame(card, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y })
		Util.pad(body, 9, 10)
		Util.list(body, 7)
		local row = Util.frame(body, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1 })
		Util.list(row, 8, true)
		local strong = kind == "Warning" or kind == "Error"
		local badge = Util.frame(row, { Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 0, LayoutOrder = 1 })
		Theme.bind(badge, { BackgroundColor3 = strong and "Accent" or "Hover" })
		Theme.corner(badge, 0.75)
		centered(Icons.make(badge, record.icon, 15, strong and "AccentText" or "Text"))
		local column = Util.frame(row, { Size = UDim2.new(1, -66, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2 })
		Util.list(column, 2)
		Util.text(column, record.title, { weight = "FontBold", size = 13, order = 1 })
		if record.body ~= "" then
			Util.text(column, record.body, { color = "SubText", size = 12, order = 2 })
		end
		local close = Util.button(row, { Size = UDim2.fromOffset(24, 24), LayoutOrder = 3 })
		centered(Icons.make(close, "x", 14, "SubText"))
		close.Activated:Connect(handle.Close)
		if config.Actions then
			local actions = Util.frame(body, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2 })
			Util.list(actions, 8, true, { Wraps = true })
			for index, action in ipairs(config.Actions) do
				textButton(actions, window, action.Name or "OK", index == 1, index, function()
					if handle.closed then
						return
					end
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
		Anim.play(group, { GroupTransparency = 0, Position = UDim2.fromOffset(0, 0) }, 0.28)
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
		wrap.Size = UDim2.new(1, 0, 0, wrap.AbsoluteSize.Y)
		wrap.AutomaticSize = Enum.AutomaticSize.None
		wrap.ClipsDescendants = true
		Anim.play(group, { GroupTransparency = 1, Position = UDim2.fromOffset(40, 0) }, 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		Anim.after(Anim.play(wrap, { Size = UDim2.new(1, 0, 0, 0) }, 0.24), function()
			wrap:Destroy()
		end)
		while #window.queue > 0 and window.live < limit() do
			table.remove(window.queue, 1).Show()
		end
	end

	if window.live >= limit() then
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
	toast.TextWrapped = true
	Util.create("UISizeConstraint", { MaxSize = Vector2.new(window:Screen().X - 24, math.huge), Parent = toast })
	local lift = window.stack.AnchorPoint.X == 0.5 and window.stackLayout.AbsoluteContentSize.Y or 0
	toast.Position = UDim2.new(0.5, 0, 1, -10 - lift)
	Theme.bind(toast, { BackgroundColor3 = "Accent", TextColor3 = "AccentText", Font = "FontMedium" })
	Theme.round(toast)
	Util.pad(toast, 9, 18)
	Anim.play(toast, { Position = UDim2.new(0.5, 0, 1, -24 - lift) }, 0.25)
	task.delay(duration or 2.2, function()
		if window.toast ~= toast then
			return
		end
		window.toast = nil
		Anim.after(Anim.play(toast, { Position = UDim2.new(0.5, 0, 1, 60) }, 0.2), function()
			toast:Destroy()
		end)
	end)
end

function Overlay.dialog(window, config)
	config = Util.check(config, "Dialog", {
		Title = "string", Content = "string", Type = "string", Icon = "string", ConfirmText = "string",
		CancelText = "string", OnConfirm = "function", OnCancel = "function", Build = "function", Dismissable = "boolean",
	})
	local kind = config.Type or "Confirm"
	local done = false
	local overlay
	local function confirm()
		if overlay.closed then
			return
		end
		done = true
		overlay.close()
		Util.call(config.OnConfirm)
	end
	overlay = Overlay.push(window, {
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
		Size = UDim2.fromOffset(math.min(window.metrics.Touch and 320 or 400, screen.X - 24), 0), AutomaticSize = Enum.AutomaticSize.Y,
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
	Util.pad(inner, 1, 1)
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

function Overlay.palette(window)
	if window.palette then
		return window.palette
	end
	local m, screen = window.metrics, window:Screen()
	local entries, shown, rows, selected = window:Entries(), {}, {}, 1
	local height = math.floor(math.min(220, screen.Y * 0.5))
	local overlay, list
	local function paintRows()
		for index, row in ipairs(rows) do
			row.paint(index == selected and not Responsive.touch())
		end
	end
	local function highlight()
		paintRows()
		local top = (selected - 1) * (m.Row + 2)
		local lowest = math.min(top, math.max(0, top + m.Row - height))
		list.CanvasPosition = Vector2.new(0, math.clamp(list.CanvasPosition.Y, lowest, top))
	end
	overlay = Overlay.push(window, {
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
	local card = Overlay.card(overlay, {
		Name = "Palette", AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(
			math.clamp(window.main.Position.X.Offset + window.size.X / 2, math.min(188, screen.X / 2), math.max(screen.X - 188, screen.X / 2)),
			math.clamp(window.main.Position.Y.Offset + 8, 8, math.max(8, screen.Y - height - m.Control - 36))),
		Size = UDim2.fromOffset(math.min(360, screen.X - 24), 0), AutomaticSize = Enum.AutomaticSize.Y,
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
	list = Util.scroller(card, { Size = UDim2.new(1, 0, 0, height), LayoutOrder = 2 })
	Util.list(list, 2)

	local function run(entry)
		if entry and not overlay.closed then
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
				local _, restyleName = Util.text(button, entry.name, { order = 2, box = UDim2.new(0.6, -(m.Icon + 10), 0, 0), wrap = false, weight = "FontMedium" })
				local _, restylePath = Util.text(button, entry.path or "", {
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
				local position = #shown
				button.MouseEnter:Connect(function()
					if not Responsive.touch() then
						selected = position
						paintRows()
					end
				end)
				button.Activated:Connect(function()
					run(entry)
				end)
			end
		end
		list.Size = UDim2.new(1, 0, 0, math.min(height, math.max(1, #shown) * (m.Row + 2)))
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
	local overlay = Overlay.push(window, {})
	local screen = window:Screen()
	local panel = Overlay.card(overlay, {
		Name = "NotificationCenter", AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(window.main.Position.X.Offset + window.size.X - 6,
			math.max(8, math.min(window.main.Position.Y.Offset + window.metrics.Title, screen.Y - math.max(200, window.size.Y - window.metrics.Title - 6) - 8))),
		Size = UDim2.fromOffset(math.min(270, window.size.X - 12), math.min(screen.Y - 16, math.max(200, window.size.Y - window.metrics.Title - 6))),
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

local COMMON = {
	Name = "string", Description = "string", Icon = "string", Visible = "boolean", Disabled = "boolean",
	Callback = "function", LayoutOrder = "number", Tooltip = "string", ContextMenu = "table",
}
local AUTO_Y = Enum.AutomaticSize.Y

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
	Util.pad(stack, 4, 4)
	self.row, self.stack = row, stack
	if not (opts.noLine or opts.bare) then
		stack.BackgroundTransparency = 0
		self.restyleCard = Theme.bind(stack, { BackgroundColor3 = "Component" })
		Theme.corner(stack)
		local _, restyleEdge = Theme.stroke(stack)
		self.restyleEdge = restyleEdge
	end

	if not opts.noHead then
		local m = window.metrics
		local make = opts.clickable and Util.button or Util.frame
		local head = make(stack, { Size = UDim2.new(1, 0, 0, m.Row), AutomaticSize = AUTO_Y, LayoutOrder = 2 })
		self.head = head
		local restyleHead = Theme.bind(head, { BackgroundColor3 = "Hover" })
		self.restyleHead = restyleHead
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
				if self.restyleEdge then
					self.restyleEdge({ Color = state == "rest" and (self.edgeRest or "Border") or "SubText" }, 0.12)
				end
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
			head.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.Touch then
					self.paintHead("rest")
				end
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
			if not self.dead and self.disabled then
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
		self.desc, self.restyleDesc = Util.text(self.column, "", { color = self.descColor or "SubText", order = 2, size = self.Window.metrics.Small })
		if self.descColor then
			self.desc.TextTransparency = 0.25
		end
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
		Theme.corner(blocker)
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

function Components:CreateButton(config)
	local item = Base.new(self, "Button", config, { clickable = true, control = 18, controlHeight = 18, spec = { Variant = "string" } })
	local variant = item.config.Variant or "Default"
	local primary = variant == "Primary"
	local arrow = centered(Icons.make(item.control, "arrow-right", 16, primary and "AccentText" or "SubText"))
	if primary then
		item.restyleCard({ BackgroundColor3 = "Accent" })
		item.restyleEdge({ Color = "Accent" })
		item.descColor = "AccentText"
		item.restyleTitle({ TextColor3 = "AccentText" })
		if item.desc then
			item.restyleDesc({ TextColor3 = "AccentText" })
			item.desc.TextTransparency = 0.25
		end
		if item.icon then
			item.icon:SetToken("AccentText")
		end
		item.paintHead = function(state)
			Anim.play(item.stack, { BackgroundTransparency = state == "rest" and 0 or (state == "hover" and 0.12 or 0.28) }, 0.1)
		end
	elseif variant == "Outline" then
		item.edgeRest = "SubText"
		item.restyleEdge({ Color = "SubText" })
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
	local pop = Util.create("UIScale", { Parent = check.Frame })
	local function paint(animate)
		local on = item.Value
		if on and animate then
			pop.Scale = 0.3
			Anim.play(pop, { Scale = 1 }, 0.25, Enum.EasingStyle.Back)
		end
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
	return (Util.text(item.control, "", {
		align = Enum.TextXAlignment.Right, color = "SubText", box = UDim2.fromScale(1, 1),
		auto = Enum.AutomaticSize.None, wrap = false,
	}))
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
		Anim.play(fill, { Size = UDim2.fromScale(alpha, 1) }, 0.08)
		Anim.play(knob, { Position = UDim2.fromScale(alpha, 0.5) }, 0.08)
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
	local held = false
	Input.dragArea(hit, function()
		return not item.disabled
	end, function(position)
		if not held then
			held = true
			Anim.play(knob, { Size = UDim2.fromOffset(knobSize + 4, knobSize + 4) }, 0.1)
		end
		local alpha = math.clamp((position.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
		item:Set(low + alpha * (high - low))
	end, function()
		held = false
		Anim.play(knob, { Size = UDim2.fromOffset(knobSize, knobSize) }, 0.15)
	end)
	paint()
	return item
end

local function miniButton(parent, window, iconName, order, fn)
	local size = window.metrics.Control
	local button = Util.button(parent, { Size = UDim2.fromOffset(size, size), LayoutOrder = order, BackgroundTransparency = 0 })
	hoverTint(button, "Secondary")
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
	hoverTint(header, "Secondary")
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
				if selected then
					Theme.bind(row, { BackgroundColor3 = "Accent" })
				else
					hoverFade(row)
				end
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
	hoverTint(chip, "Secondary")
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
		if bind.held then
			bind.held = false
			bind.up()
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
		if Input.cancelCapture then
			Input.cancelCapture()
		end
		label.Text = "Press a key"
		restyleStroke({ Color = "Accent" })
		Input.cancelCapture = paint
		Input.capture = function(key)
			Input.cancelCapture = nil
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
		if Input.cancelCapture == paint then
			Input.cancelCapture = nil
			Input.capture = nil
		end
	end)
	paint()
	return item
end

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

local function lockWhenDisabled(item, box)
	item.onDisabled = function(disabled)
		box.TextEditable = not disabled
	end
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
	item.Value = limit(cfg.Default or "")
	box.Text = item.Value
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
	lockWhenDisabled(item, box)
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
	lockWhenDisabled(item, box)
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
	lockWhenDisabled(item, box)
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
	local token, muted = 0, nil
	box:GetPropertyChangedSignal("Text"):Connect(function()
		item.Value = box.Text
		clear.Visible = box.Text ~= ""
		token = token + 1
		local skip = muted == box.Text
		muted = nil
		if skip then
			return
		end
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
		muted = silent and text or nil
		self.Value = text
		box.Text = text
	end
	function item:Get()
		return self.Value
	end
	lockWhenDisabled(item, box)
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
	lockWhenDisabled(item, box)
	update()
	return item
end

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
	local item = Base.new(self, "Heading", textConfig(config, "Text"), { spec = { Text = "string" }, titleSize = 19, bare = true })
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
	local item = Base.new(self, "Description", textConfig(config, "Text"), { spec = { Text = "string" }, titleSize = self.window.metrics.Small, bare = true })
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
		Theme.bind(label, { BackgroundColor3 = "Background", TextColor3 = "SubText", Font = "FontMedium" })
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
	local value = Util.text(body, "", { weight = "FontBold", size = 24, order = 1 })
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
	local item = Base.new(self, "EmptyState", config, { noHead = true, spec = { ActionText = "string" } })
	local cfg, window = item.config, item.Window
	local body = item:Body()
	local art = Util.frame(body, { Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 1 })
	local icon = Icons.make(art, cfg.Icon or "search", 30, "SubText")
	icon.Frame.AnchorPoint = Vector2.new(0.5, 1)
	icon.Frame.Position = UDim2.fromScale(0.5, 1)
	Util.text(body, cfg.Name or "Nothing here yet", { weight = "FontBold", align = Enum.TextXAlignment.Center, order = 2 })
	if cfg.Description then
		Util.text(body, cfg.Description, { color = "SubText", size = 13, align = Enum.TextXAlignment.Center, order = 3 })
	end
	if cfg.ActionText then
		local holder = Util.frame(body, { Size = UDim2.new(1, 0, 0, window.metrics.Control), LayoutOrder = 4 })
		local button = Util.button(holder, {
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), BackgroundTransparency = 0,
			Size = UDim2.fromOffset(0, window.metrics.Control), AutomaticSize = Enum.AutomaticSize.X,
		})
		Theme.bind(button, { BackgroundColor3 = "Accent" })
		Theme.corner(button, 0.75)
		Util.pad(button, 0, 16)
		Util.text(button, cfg.ActionText, {
			auto = Enum.AutomaticSize.X, box = UDim2.fromScale(0, 1), wrap = false, color = "AccentText", weight = "FontMedium",
		})
		button.Activated:Connect(function()
			if not item.disabled then
				item:Fire()
			end
		end)
	end
	return item
end

local function initials(name)
	local letters = {}
	for word in string.gmatch(name, "%S+") do
		table.insert(letters, string.upper(string.match(word, utf8.charpattern) or ""))
		if #letters == 2 then
			break
		end
	end
	return table.concat(letters)
end

function Components:CreateAvatar(config)
	local item = Base.new(self, "Avatar", config, { lead = 36, spec = { UserId = "number", Image = "string" } })
	local cfg = item.config
	local circle = Util.frame(item.head, { Size = UDim2.fromOffset(36, 36), BackgroundTransparency = 0, LayoutOrder = 1 })
	Theme.bind(circle, { BackgroundColor3 = "Hover" })
	Theme.round(circle)
	local letters = Util.text(circle, initials(item.Name), {
		box = UDim2.fromScale(1, 1), auto = Enum.AutomaticSize.None, align = Enum.TextXAlignment.Center, weight = "FontBold",
	})
	local image = Util.create("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = circle })
	Theme.round(image)
	local request = 0
	function item:SetName(name)
		Base.SetName(self, name)
		letters.Text = initials(self.Name)
	end
	function item:Set(source)
		request = request + 1
		local mine = request
		letters.Visible = true
		if type(source) == "number" then
			image.Image = ""
			task.spawn(function()
				local ok, url = pcall(function()
					return Players:GetUserThumbnailAsync(source, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
				end)
				if ok and not self.dead and mine == request then
					image.Image = url
					letters.Visible = false
				end
			end)
		else
			image.Image = source or ""
			letters.Visible = image.Image == ""
		end
	end
	item:Set(cfg.UserId or cfg.Image)
	return item
end

function Components:CreateNavigationMenu(config)
	local item = Base.new(self, "NavigationMenu", config, { spec = { Items = "table" } })
	local window, m = item.Window, item.Window.metrics
	local body = item:Body()
	local rows = {}
	function item:SetItems(entries)
		for _, row in ipairs(rows) do
			row:Destroy()
		end
		rows = {}
		self.Items = entries
		for index, entry in ipairs(entries) do
			local row = Util.button(body, { Size = UDim2.new(1, 0, 0, m.Control + 4), LayoutOrder = index, BackgroundTransparency = 0 })
			hoverTint(row, "Secondary")
			Theme.corner(row, 0.75)
			Util.pad(row, 0, 10)
			row.SelectionImageObject = window.focusRing
			Util.list(row, 10, true, { VerticalAlignment = Enum.VerticalAlignment.Center })
			if entry.Icon then
				Icons.make(row, entry.Icon, m.Icon, "Icon", 1)
			end
			local used = (entry.Icon and m.Icon + 10 or 0) + 26
			Util.text(row, entry.Name or "Item", { order = 2, box = UDim2.new(1, -used, 0, 0), wrap = false })
			Icons.make(row, "chevron-right", 16, "SubText", 3)
			row.Activated:Connect(function()
				if not self.disabled then
					Util.call(entry.Callback)
					self:Fire(entry.Name, index)
				end
			end)
			table.insert(rows, row)
		end
	end
	item:SetItems(item.config.Items or {})
	return item
end

function Components:CreateDataTable(config)
	local item = Base.new(self, "DataTable", config, { spec = { Columns = "table", Rows = "table", PageSize = "number" } })
	local cfg, window, m = item.config, item.Window, item.Window.metrics
	local columns = cfg.Columns
	if not columns or #columns == 0 then
		error("[Graphite] CreateDataTable: Columns must be a non-empty list", 2)
	end
	local pageSize = math.max(1, math.floor(cfg.PageSize or 6))
	local data, order, drawn = {}, {}, {}
	local page, sortColumn, descending = 1, nil, false
	local body = item:Body()
	local header = Util.frame(body, { Size = UDim2.new(1, 0, 0, m.Control), BackgroundTransparency = 0, LayoutOrder = 1 })
	Theme.bind(header, { BackgroundColor3 = "Secondary" })
	Theme.corner(header, 0.75)
	Util.list(header, 0, true)
	local rowsHolder = block(body, 2)
	Util.list(rowsHolder, 2)
	local pager = Util.frame(body, { Size = UDim2.new(1, 0, 0, m.Control), LayoutOrder = 3 })
	local status = Util.text(pager, "", { color = "SubText", size = m.Small, box = UDim2.new(1, -(m.Control * 2 + 16), 1, 0), auto = Enum.AutomaticSize.None })

	local function cells(parent, values, weight, color)
		for index = 1, #columns do
			local cell = Util.text(parent, values[index] ~= nil and tostring(values[index]) or "", {
				order = index, box = UDim2.new(1 / #columns, 0, 1, 0), auto = Enum.AutomaticSize.None,
				wrap = false, weight = weight, color = color, size = m.Small,
			})
			Util.pad(cell, 0, 8)
		end
	end
	local function precedes(x, y)
		local nx, ny = tonumber(x), tonumber(y)
		if nx and ny then
			return nx < ny
		end
		if nx or ny then
			return nx ~= nil
		end
		return string.lower(tostring(x)) < string.lower(tostring(y))
	end
	local headings = {}
	local function render()
		for _, row in ipairs(drawn) do
			row:Destroy()
		end
		drawn = {}
		local pages = math.max(1, math.ceil(#order / pageSize))
		page = math.clamp(page, 1, pages)
		for slot = (page - 1) * pageSize + 1, math.min(page * pageSize, #order) do
			local index = order[slot]
			local row = Util.button(rowsHolder, { Size = UDim2.new(1, 0, 0, m.Control), LayoutOrder = slot })
			hoverFade(row, function()
				return item.disabled
			end)
			Theme.corner(row, 0.5)
			Util.list(row, 0, true)
			cells(row, data[index], "Font", "Text")
			row.Activated:Connect(function()
				if not item.disabled then
					item:Fire(data[index], index)
				end
			end)
			table.insert(drawn, row)
		end
		if #order == 0 then
			table.insert(drawn, (Util.text(rowsHolder, "No rows to show", { color = "SubText", align = Enum.TextXAlignment.Center })))
		end
		status.Text = string.format("Page %d of %d, %d rows", page, pages, #order)
		for index, heading in ipairs(headings) do
			local mark = ""
			if index == sortColumn then
				mark = descending and " (Z-A)" or " (A-Z)"
			end
			heading.Text = tostring(columns[index]) .. mark
		end
	end
	local function arrange()
		order = {}
		for index = 1, #data do
			order[index] = index
		end
		if sortColumn then
			table.sort(order, function(a, b)
				local x, y = data[a][sortColumn], data[b][sortColumn]
				if precedes(x, y) then
					return not descending
				end
				if precedes(y, x) then
					return descending
				end
				return a < b
			end)
		end
		render()
	end
	for index, name in ipairs(columns) do
		local button = Util.button(header, { Size = UDim2.new(1 / #columns, 0, 1, 0), LayoutOrder = index })
		headings[index] = Util.text(button, tostring(name), {
			box = UDim2.fromScale(1, 1), auto = Enum.AutomaticSize.None, wrap = false, weight = "FontBold", size = m.Small,
		})
		Util.pad(headings[index], 0, 8)
		hoverFade(button)
		Theme.corner(button, 0.75)
		button.Activated:Connect(function()
			item:Sort(index, sortColumn == index and not descending)
		end)
	end
	local previous = miniButton(pager, window, "chevron-left", 1, function()
		item:SetPage(page - 1)
	end)
	previous.Position = UDim2.new(1, -(m.Control * 2 + 8), 0, 0)
	local following = miniButton(pager, window, "chevron-right", 2, function()
		item:SetPage(page + 1)
	end)
	following.Position = UDim2.new(1, -m.Control, 0, 0)

	function item:SetRows(rows)
		data = { table.unpack(rows) }
		page = 1
		arrange()
	end
	function item:AddRow(row)
		table.insert(data, row)
		arrange()
	end
	function item:RemoveRow(index)
		table.remove(data, index)
		arrange()
	end
	function item:Get()
		return { table.unpack(data) }
	end
	item.Set = item.SetRows
	function item:Sort(column, desc)
		if not columns[column] then
			error("[Graphite] DataTable:Sort: no such column", 2)
		end
		sortColumn, descending = column, desc == true
		arrange()
	end
	function item:SetPage(number)
		page = number
		render()
	end
	item:SetRows(cfg.Rows or {})
	return item
end

function Components:CreateContainer(config)
	local item = Base.new(self, "Container", config, { noHead = true, noLine = true, spec = { Columns = "number" } })
	local window = item.Window
	local wanted = math.clamp(math.floor(item.config.Columns or 2), 1, 4)
	local holder = block(item.stack, 2)
	Util.list(holder, 6, true)
	local inner = Components.container(window, holder)
	inner.section, inner.handle = item.section, item
	item.children = inner
	local columns = {}
	function inner:nextHolder()
		return columns[#self.items % #columns + 1]
	end
	local function relayout(count)
		if #columns == count then
			return
		end
		local old = columns
		columns = {}
		for index = 1, count do
			columns[index] = block(holder, index, { Size = UDim2.new(1 / count, -math.ceil(6 * (count - 1) / count), 0, 0) })
			Util.list(columns[index], 6)
		end
		for index, child in ipairs(inner.items) do
			child.row.Parent = columns[(index - 1) % count + 1]
		end
		for _, column in ipairs(old) do
			column:Destroy()
		end
	end
	window:Watch(holder, function(metrics)
		relayout(metrics.Mode == "Phone" and 1 or wanted)
	end)
	function inner:SetVisible(visible)
		item:SetVisible(visible)
	end
	function inner:Destroy()
		item:Destroy()
	end
	return inner
end

local THEME_KEYS = {
	{ "Background", "Primary background" }, { "Secondary", "Secondary background" }, { "Component", "Component background" },
	{ "Text", "Primary text" }, { "SubText", "Secondary text" }, { "Border", "Border" }, { "Accent", "Accent" },
	{ "AccentText", "Text on accent" }, { "Icon", "Icon" }, { "Hover", "Hover" }, { "Disabled", "Disabled overlay" },
}

local function exportTheme()
	local lines = {}
	for _, key in ipairs(THEME_KEYS) do
		local c = Theme.Current[key[1]]
		table.insert(lines, string.format("    %s = Color3.fromRGB(%d, %d, %d),", key[1],
			math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)))
	end
	table.insert(lines, string.format("    Radius = %d,", math.floor(Theme.Current.Radius)))
	table.insert(lines, "    Transparency = " .. Util.format(Theme.Current.Transparency) .. ",")
	return "{\n" .. table.concat(lines, "\n") .. "\n}"
end

function Components:CreateThemeEditor()
	local window = self.window
	local editor = { pickers = {} }
	local made = {}
	local function keep(item)
		table.insert(made, item)
		return item
	end
	local names = {}
	for name in pairs(Theme.Themes) do
		table.insert(names, name)
	end
	table.sort(names)
	local base = keep(self:CreateDropdown({
		Name = "Base theme", Options = names, Default = Theme.Themes[Theme.Name] and Theme.Name or nil,
		Callback = function(name)
			if name then
				Theme.set(name)
			end
		end,
	}))
	local pending, scheduled = {}, false

	local function queue(key, value)
		pending[key] = value
		if scheduled then
			return
		end
		scheduled = true
		task.delay(0.05, function()
			scheduled = false
			local changes = pending
			pending = {}
			Theme.update(changes)
		end)
	end
	for _, key in ipairs(THEME_KEYS) do
		editor.pickers[key[1]] = keep(self:CreateColorPicker({
			Name = key[2], Default = Theme.Current[key[1]],
			Callback = function(color)
				queue(key[1], color)
			end,
		}))
	end
	local radius = keep(self:CreateSlider({
		Name = "Corner radius", Min = 0, Max = 16, Default = Theme.Current.Radius,
		Callback = function(value)
			queue("Radius", value)
		end,
	}))
	local transparency = keep(self:CreateSlider({
		Name = "Window transparency", Min = 0, Max = 0.6, Increment = 0.05, Default = Theme.Current.Transparency,
		Callback = function(value)
			queue("Transparency", value)
		end,
	}))
	keep(self:CreateButton({
		Name = "Export theme", Description = "Show the current colors as a Luau table",
		Callback = function()
			window:Dialog({
				Title = "Theme table", Type = "Info", ConfirmText = "Done",
				Build = function(content)
					content:CreateMultilineTextbox({ Name = "Select and copy", Default = exportTheme(), Height = 220 })
				end,
			})
		end,
	}))
	Theme.watch(made[1].row, function(theme)
		if next(pending) then
			return
		end
		for key, picker in pairs(editor.pickers) do
			picker:Set(theme[key], true)
		end
		radius:Set(theme.Radius, true)
		transparency:Set(theme.Transparency, true)
		if Theme.Themes[Theme.Name] then
			base:Set(Theme.Name, true)
		end
	end)
	editor.Export = exportTheme
	function editor:Destroy()
		for _, item in ipairs(made) do
			item:Destroy()
		end
	end
	return editor
end

function Components:CreateIconGallery(config)
	local item = Base.new(self, "IconGallery", config or { Name = "Icons" }, {})
	local window = item.Window
	local body = item:Body()
	local _, box = makeField(window, body, { placeholder = "Search icons" })
	local grid = block(body, 2)
	Util.create("UIGridLayout", {
		CellSize = UDim2.fromOffset(76, 60), CellPadding = UDim2.fromOffset(6, 6),
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid,
	})
	local tiles = {}
	local function render()
		for _, tile in ipairs(tiles) do
			tile:Destroy()
		end
		tiles = {}
		for index, name in ipairs(Icons.Search(box.Text)) do
			local tile = Util.button(grid, { LayoutOrder = index, BackgroundTransparency = 0 })
			hoverTint(tile, "Secondary")
			Theme.corner(tile, 0.75)
			local icon = Icons.make(tile, name, 22, "Icon")
			icon.Frame.AnchorPoint = Vector2.new(0.5, 0)
			icon.Frame.Position = UDim2.new(0.5, 0, 0, 10)
			local label = Util.text(tile, name, {
				box = UDim2.new(1, -4, 0, 14), auto = Enum.AutomaticSize.None, wrap = false,
				align = Enum.TextXAlignment.Center, size = 11, color = "SubText",
			})
			label.Position = UDim2.new(0, 2, 1, -20)
			tile.Activated:Connect(function()
				window:Toast("Icon: " .. name)
				item:Fire(name)
			end)
			table.insert(tiles, tile)
		end
	end
	box:GetPropertyChangedSignal("Text"):Connect(render)
	render()
	return item
end

local function createPage(window, name)
	local frame = Util.scroller(window.pages, { Name = "Page_" .. name, Size = UDim2.fromScale(1, 1), Visible = false })
	Util.pad(frame, 2, 10, 14, 10)
	Util.list(frame, 10)
	local empty = Util.text(frame, "", { color = "SubText", align = Enum.TextXAlignment.Center, order = 100000 })
	empty.Visible = false
	return { frame = frame, sections = {}, count = 0, empty = empty }
end

local function createSection(window, tab, sub, page, config)
	if type(config) == "string" then
		config = { Name = config }
	end
	config = Util.check(config, "CreateSection", { Name = "string", Icon = "string", Collapsible = "boolean", Collapsed = "boolean" })
	page.count = page.count + 1
	local m = window.metrics
	local frame = Util.frame(page.frame, {
		Name = "Section", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = page.count,
	})
	Util.list(frame, 2)
	local wrap = Util.frame(frame, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ClipsDescendants = true, LayoutOrder = 2 })
	local body = block(wrap, 1)
	Util.list(body, 6)
	Util.pad(body, 1, 1, 1, 1)

	local section = Components.container(window, body)
	section.section = section
	section.name, section.frame, section.tab, section.sub, section.page = config.Name, frame, tab, sub, page
	section.userVisible, section.match, section.collapsed, section.forced = true, true, false, false

	local chevronDown, chevronUp, title
	if config.Name then
		local collapsible = config.Collapsible == true or config.Collapsed == true
		local header = Util.button(frame, { Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 1, Active = collapsible })
		Util.pad(header, 0, 6)
		Util.list(header, 8, true, { VerticalAlignment = Enum.VerticalAlignment.Center })
		if config.Icon then
			Icons.make(header, config.Icon, m.Icon, "Icon", 1)
		end
		local used = (config.Icon and m.Icon + 8 or 0) + (collapsible and 24 or 0)
		title = Util.text(header, config.Name, { order = 2, box = UDim2.new(1, -used, 0, 0), weight = "FontBold", wrap = false, size = m.Small, color = "SubText" })
		if collapsible then
			header.SelectionImageObject = window.focusRing
			chevronDown = Icons.make(header, "chevron-down", 16, "SubText", 3)
			chevronUp = Icons.make(header, "chevron-up", 16, "SubText", 4)
			chevronDown.Frame.Visible = false
			header.Activated:Connect(function()
				section:SetCollapsed(not section.collapsed)
			end)
		end
	end

	local function showChevron(collapsed)
		if chevronDown then
			chevronDown.Frame.Visible = collapsed
			chevronUp.Frame.Visible = not collapsed
		end
	end
	local function hide()
		wrap.Visible = false
	end
	local function close(instant)
		local height = body.AbsoluteSize.Y
		wrap.AutomaticSize = Enum.AutomaticSize.None
		if instant then
			Anim.set(wrap, { Size = UDim2.new(1, 0, 0, 0) })
			hide()
			return
		end
		wrap.Size = UDim2.new(1, 0, 0, height)
		Anim.after(Anim.play(wrap, { Size = UDim2.new(1, 0, 0, 0) }, 0.2), hide)
	end
	local function open(instant)
		wrap.Visible = true
		local function settle()
			wrap.AutomaticSize = Enum.AutomaticSize.Y
			wrap.Size = UDim2.new(1, 0, 0, 0)
		end
		if instant then
			Anim.cancel(wrap, { Size = true })
			settle()
			return
		end
		Anim.after(Anim.play(wrap, { Size = UDim2.new(1, 0, 0, body.AbsoluteSize.Y) }, 0.2), settle)
	end

	function section:SetCollapsed(collapsed, instant)
		collapsed = collapsed and true or false
		if collapsed == self.collapsed then
			return
		end
		self.collapsed = collapsed
		showChevron(collapsed)
		if collapsed then
			close(instant)
		else
			open(instant)
		end
	end

	function section:forceOpen(state)
		if state == self.forced then
			return
		end
		self.forced = state
		if self.collapsed then
			if state then
				open(true)
			else
				close(true)
			end
		end
	end
	function section:setMatch(match)
		self.match = match
		frame.Visible = self.userVisible and match
	end
	function section:SetVisible(visible)
		self.userVisible = visible and true or false
		frame.Visible = self.userVisible and self.match
	end
	function section:SetName(name)
		self.name = name
		if title then
			title.Text = name
		end
	end
	function section:Destroy()
		local index = table.find(page.sections, self)
		if index then
			table.remove(page.sections, index)
		end
		for _, item in ipairs({ table.unpack(self.items) }) do
			item:Destroy()
		end
		frame:Destroy()
	end

	table.insert(page.sections, section)
	if config.Collapsed then
		section:SetCollapsed(true, true)
	end
	return section
end

local TabMethods, SubMethods = {}, {}
TabMethods.__index = TabMethods
SubMethods.__index = SubMethods

function SubMethods:CreateSection(config)
	return createSection(self.Window, self.Tab, self, self.page, config)
end

function SubMethods:Select()
	self.Window:Select(self.Tab, self)
end

local function addSub(tab, config, page)
	local window = tab.Window
	local sub = setmetatable({ Window = window, Tab = tab, Name = config.Name or ("Page " .. (#tab.subs + 1)), Icon = config.Icon, page = page }, SubMethods)
	local m = window.metrics
	local button = Util.button(tab.subBar, {
		Size = UDim2.fromOffset(0, m.Control), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = #tab.subs + 1,
	})
	local restyle = Theme.bind(button, { BackgroundColor3 = "Accent" })
	Theme.corner(button, 0.75)
	button.SelectionImageObject = window.focusRing
	Util.pad(button, 0, 12)
	Util.list(button, 6, true, { VerticalAlignment = Enum.VerticalAlignment.Center })
	local icon = sub.Icon and Icons.make(button, sub.Icon, 14, "SubText", 1)
	local _, restyleLabel = Util.text(button, sub.Name, {
		order = 2, auto = Enum.AutomaticSize.X, box = UDim2.fromScale(0, 1), wrap = false, color = "SubText", weight = "FontMedium", size = m.Small,
	})
	button.MouseEnter:Connect(function()
		if not sub.selected and not Responsive.touch() then
			Anim.play(button, { BackgroundTransparency = 0 }, 0.1)
		end
	end)
	button.MouseLeave:Connect(function()
		sub.paint(sub.selected)
	end)
	sub.paint = function(active)
		sub.selected = active
		restyle({ BackgroundColor3 = active and "Accent" or "Hover" })
		if active then
			Anim.set(button, { BackgroundTransparency = 0 })
		else
			Anim.play(button, { BackgroundTransparency = 1 }, 0.15)
		end
		restyleLabel({ TextColor3 = active and "AccentText" or "SubText" })
		if icon then
			icon:SetToken(active and "AccentText" or "SubText")
		end
	end
	sub.paint(false)
	button.Activated:Connect(function()
		sub:Select()
	end)
	table.insert(tab.subs, sub)
	return sub
end

function TabMethods:CreateSubTab(config)
	if type(config) == "string" then
		config = { Name = config }
	end
	config = Util.check(config, "CreateSubTab", { Name = "string", Icon = "string" })

	if #self.subs == 0 and #self.page.sections > 0 then
		local overview = addSub(self, { Name = "Overview" }, self.page)
		for _, section in ipairs(self.page.sections) do
			section.sub = overview
		end
		self.active = overview
	end
	local page = createPage(self.Window, self.Name)
	local sub = addSub(self, config, page)
	if self.Window.current == self then
		self.Window:Select(self, self.active or self.subs[1])
	end
	return sub
end

function TabMethods:CreateSection(config)
	local sub = self.subs[1]
	if sub then
		return sub:CreateSection(config)
	end
	return createSection(self.Window, self, nil, self.page, config)
end

function TabMethods:Select()
	self.Window:Select(self)
end

function Window:CreateTab(config)
	if type(config) == "string" then
		config = { Name = config }
	end
	config = Util.check(config, "CreateTab", { Name = "string", Icon = "string" })
	local m = self.metrics
	self.tabCount = self.tabCount + 1
	local tab = setmetatable({
		Window = self, Name = config.Name or ("Tab " .. self.tabCount), Icon = config.Icon or "grid", subs = {},
	}, TabMethods)
	local button = Util.button(self.sidebarList, { Size = UDim2.new(1, 0, 0, m.Control + 2), LayoutOrder = self.tabCount })
	local restyle = Theme.bind(button, { BackgroundColor3 = "Accent" })
	Theme.corner(button)
	button.SelectionImageObject = self.focusRing
	local padding = Util.pad(button, 0, 10)
	local layout = Util.list(button, 10, true, { VerticalAlignment = Enum.VerticalAlignment.Center })
	local icon = Icons.make(button, tab.Icon, m.Icon, "Icon", 1)
	local label, restyleLabel = Util.text(button, tab.Name, {
		order = 2, box = UDim2.new(1, -(m.Icon + 10), 0, 0), wrap = false, weight = "FontMedium", size = m.Text,
	})

	local scale = Util.create("UIScale", { Parent = button })
	tab.paint = function(active)
		if active and not tab.selected and Anim.on() then
			scale.Scale = 0.96
			Anim.play(scale, { Scale = 1 }, 0.25, Enum.EasingStyle.Back)
		end
		tab.selected = active
		restyle({ BackgroundColor3 = active and "Accent" or "Hover" })
		if active then
			Anim.set(button, { BackgroundTransparency = 0 })
		else
			Anim.play(button, { BackgroundTransparency = 1 }, 0.15)
		end
		restyleLabel({ TextColor3 = active and "AccentText" or "Text" })
		icon:SetToken(active and "AccentText" or "Icon")
	end
	tab.setLabels = function(shown)
		label.Visible = shown
		padding.PaddingLeft = UDim.new(0, shown and 10 or 0)
		padding.PaddingRight = UDim.new(0, shown and 10 or 0)
		layout.HorizontalAlignment = shown and Enum.HorizontalAlignment.Left or Enum.HorizontalAlignment.Center
	end
	button.MouseEnter:Connect(function()
		if not tab.selected and not Responsive.touch() then
			restyle({ BackgroundColor3 = "Hover" })
			Anim.play(button, { BackgroundTransparency = 0 }, 0.1)
		end
	end)
	button.MouseLeave:Connect(function()
		tab.paint(tab.selected)
	end)
	button.Activated:Connect(function()
		tab:Select()
	end)
	Overlay.tooltip(self, button, tab.Name, function()
		return not label.Visible or not label.TextFits
	end)
	tab.page = createPage(self, tab.Name)
	tab.subBar = Util.scroller(self.subHolder, {
		Size = UDim2.fromScale(1, 1), Visible = false, ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.X, AutomaticCanvasSize = Enum.AutomaticSize.X,
	})
	Util.pad(tab.subBar, 0, 10)
	Util.list(tab.subBar, 6, true)
	table.insert(self.tabs, tab)
	tab.paint(false)
	tab.setLabels(self.labelsShown)
	if not self.current then
		self:Select(tab)
	end
	return tab
end

function Window:CurrentPage()
	local tab = self.current
	if not tab then
		return nil
	end
	return tab.active and tab.active.page or tab.page
end

function Window:Select(tab, sub)
	if self.destroyed then
		return
	end
	sub = sub or tab.active or tab.subs[1]
	if self.openDropdown then
		self.openDropdown:Close()
	end
	if self.query ~= "" then
		self.searchBox.Text = ""
		self:Filter("")
	end
	local previousPage = self:CurrentPage()
	if previousPage then
		previousPage.frame.Visible = false
	end
	if self.current then
		self.current.paint(false)
		self.current.subBar.Visible = false
		if self.current.active then
			self.current.active.paint(false)
		end
	end
	self.current = tab
	tab.active = sub
	tab.paint(true)
	if sub then
		sub.paint(true)
	end
	tab.subBar.Visible = #tab.subs > 0
	local page = self:CurrentPage()
	page.frame.Visible = true
	if page ~= previousPage then
		Anim.set(page.frame, { Position = UDim2.fromOffset(0, 10) })
		Anim.play(page.frame, { Position = UDim2.fromOffset(0, 0) }, 0.22)
	end
	if page ~= previousPage and Anim.on() then
		local index = 0
		for _, section in ipairs(page.sections) do
			for _, item in ipairs(section.items) do
				index = index + 1
				if index <= 8 then
					Anim.set(item.stack, { Position = UDim2.fromOffset(28, 0) })
					task.delay(index * 0.035, function()
						if not item.dead then
							Anim.play(item.stack, { Position = UDim2.fromOffset(0, 0) }, 0.28)
						end
					end)
				end
			end
		end
	end
	self.crumbTab.Text = tab.Name
	self.crumbSeparator.Visible = sub ~= nil
	self.crumbSub.Visible = sub ~= nil
	self.crumbSub.Text = sub and sub.Name or ""
	self.drawerOpen = false
	self:LayoutSidebar()
end

local function matchItem(item, query, force)
	if query == "" then
		item:SetMatch(true)
		if item.children then
			for _, child in ipairs(item.children.items) do
				matchItem(child, query, force)
			end
		end
		return true
	end
	if item.children then
		local found = false
		for _, child in ipairs(item.children.items) do
			found = matchItem(child, query, force) or found
		end
		item:SetMatch(found)
		return found
	end
	local decorative = item.Kind == "Divider" or item.Kind == "Separator"
	local hit = not decorative and (force or Util.matches(query, item.Name, item.Description))
	item:SetMatch(hit and true or false)
	return hit and item.userVisible
end

function Window:Filter(query)
	query = string.lower(tostring(query or ""))
	self.query = query
	local page = self:CurrentPage()
	if not page then
		return
	end
	local searching = query ~= ""
	local any = false
	for _, section in ipairs(page.sections) do
		local named = searching and section.name ~= nil and Util.matches(query, section.name)
		local found = false
		for _, item in ipairs(section.items) do
			found = matchItem(item, query, named) or found
		end
		section:setMatch(not searching or found or named)
		section:forceOpen(searching)
		any = any or (section.userVisible and (found or named))
	end
	page.empty.Visible = searching and not any
	page.empty.Text = "No controls match “" .. query .. "”"
end

function Window:Reveal(item)
	local section = item.section
	if not section or item.dead then
		return
	end
	self:SetVisible(true)
	self:SetMinimized(false)
	self:Select(section.tab, section.sub)
	section:SetCollapsed(false, true)
	local target = item.head or item.row
	task.defer(function()
		if item.dead or self.destroyed then
			return
		end
		local frame = section.page.frame
		local offset = item.row.AbsolutePosition.Y - frame.AbsolutePosition.Y + frame.CanvasPosition.Y - 12
		frame.CanvasPosition = Vector2.new(0, math.max(0, offset))
		local outline = Util.create("UIStroke", { Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = target })
		Theme.bind(outline, { Color = "Accent" })
		task.delay(1.2, function()
			outline:Destroy()
		end)
	end)
end

local WINDOW_SPEC = {
	Title = "string", Subtitle = "string", Icon = "string", Width = "number", Height = "number",
	MinSize = "Vector2", MaxSize = "Vector2", CornerRadius = "number", Transparency = "number",
	AnimationSpeed = "number", SidebarWidth = "number", Position = "UDim2", Visible = "boolean",
	Compact = "boolean", Resizable = "boolean", ConfirmClose = "boolean", OpenButton = "boolean", DisplayOrder = "number",
}

local function hotkey(value, default)
	if value == false then
		return nil
	end
	return parseKey(value == nil and default or value)
end

local function iconButton(window, parent, iconName, order, tip, fn)
	local size = window.metrics.Control
	local button = Util.button(parent, { Size = UDim2.fromOffset(size, size), LayoutOrder = order })
	hoverFade(button)
	Theme.corner(button, 0.75)
	button.SelectionImageObject = window.focusRing
	local glyph = centered(Icons.make(button, iconName, window.metrics.Icon, "Icon"))
	button.Activated:Connect(fn)
	Overlay.tooltip(window, button, tip)
	window:Watch(button, function(metrics)
		button.Size = UDim2.fromOffset(metrics.Control, metrics.Control)
	end)
	return button, glyph
end

function Window:Watch(owner, fn)
	self.watchId = self.watchId + 1
	local id = self.watchId
	self.watchers[id] = fn
	owner.Destroying:Connect(function()
		self.watchers[id] = nil
	end)
	fn(self.metrics)
end

function Window:Screen()
	return Responsive.screen(self.gui)
end

function Window.new(config)
	config = Util.check(config, "CreateWindow", WINDOW_SPEC)
	local parent = config.Parent
	if not parent then
		local player = Players.LocalPlayer
		if not player then
			error("[Graphite] CreateWindow must run on the client (LocalScript)", 3)
		end
		parent = player:WaitForChild("PlayerGui")
	end
	local title = config.Title or "Graphite"

	local self = setmetatable({
		title = title, z = 20, overlays = {}, history = {}, unread = 0, live = 0, noteOrder = 0, queue = {},
		items = {}, tabs = {}, tabCount = 0, watchers = {}, watchId = 0, maid = Maid.new(), commands = {},
		compact = config.Compact == true, query = "", fadeToken = 0, labelsShown = true,
		width = config.Width, height = config.Height,
		minSize = config.MinSize or Vector2.new(460, 300), maxSize = config.MaxSize or Vector2.new(1100, 760),
		sidebarWidth = config.SidebarWidth or 172, confirmClose = config.ConfirmClose ~= false,
		visible = true, minimized = false, maximized = false, drawerOpen = false,
	}, Window)
	self.toggleKey = hotkey(config.ToggleKey, "RightShift")
	self.paletteKey = hotkey(config.PaletteKey, "K")

	if config.Theme then
		Theme.set(config.Theme)
	end
	if config.CornerRadius then
		Theme.update({ Radius = config.CornerRadius })
	end
	if config.Transparency then
		Theme.update({ Transparency = config.Transparency })
	end
	if config.AnimationSpeed then
		Anim.Speed = config.AnimationSpeed
	end

	local name = "Graphite_" .. title
	for _, other in ipairs({ table.unpack(Library.Windows) }) do
		if other.title == title then
			other:Destroy()
		end
	end
	local stale = parent:FindFirstChild(name)
	if stale then
		stale:Destroy()
	end

	local gui = Util.create("ScreenGui", {
		Name = name, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = config.DisplayOrder or 100,
	})
	pcall(function()
		gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	end)
	gui.Parent = parent
	self.gui = gui
	local view = self:Screen()
	self.width = self.width or math.clamp(math.floor(view.X * 0.45), 640, 780)
	self.height = self.height or math.clamp(math.floor(view.Y * 0.6), 420, 540)
	self.metrics = Responsive.metrics(Responsive.mode(self:Screen(), Responsive.touch()), self.compact)
	self.appliedCompact = self.compact

	local ring = Util.create("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) })
	Theme.corner(ring)
	local ringStroke = Util.create("UIStroke", { Thickness = 2, Parent = ring })
	Theme.bind(ringStroke, { Color = "Accent" })
	self.focusRing = self.maid:Add(ring)

	self.layer = Util.frame(gui, { Name = "Layer", Size = UDim2.fromScale(1, 1), ZIndex = 10 })
	self.stack = Util.frame(self.layer, {
		Name = "Notifications", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -12), ZIndex = 700,
	})
	self.stackLayout = Util.list(self.stack, 0, false, { VerticalAlignment = Enum.VerticalAlignment.Bottom })

	local main = Util.frame(gui, { Name = "Window", BackgroundTransparency = 0, ClipsDescendants = true, Active = true, ZIndex = 1 })
	self.main = main
	Theme.bind(main, { BackgroundColor3 = "Background" })
	Theme.watch(main, function(theme)
		main.BackgroundTransparency = theme.Transparency
	end)
	Theme.corner(main, 1.5)
	Theme.stroke(main)

	self:BuildTitleBar(config)
	self:BuildBody()
	self:BuildExtras(config)

	Input.start()
	table.insert(Library.Windows, self)
	self.maid:Add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:Apply(false)
	end))
	gui.Destroying:Connect(function()
		self:Destroy()
	end)

	if config.Position then
		self.moved = true
		local screen = self:Screen()
		self.position = Vector2.new(
			config.Position.X.Scale * screen.X + config.Position.X.Offset,
			config.Position.Y.Scale * screen.Y + config.Position.Y.Offset)
	end
	self:Apply(false)

	if config.Visible == false then
		self.visible = false
		main.Visible = false
		self.openButton.Visible = self.showOpenButton
	elseif Anim.on() then
		self.visible = false
		main.Visible = false
		self:SetVisible(true)
	end
	return self
end

function Window:BuildTitleBar(config)
	local m = self.metrics
	local bar = Util.frame(self.main, { Name = "TitleBar", Size = UDim2.new(1, 0, 0, m.Title) })
	self.titleBar = bar
	local rule = Util.frame(bar, { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundTransparency = 0 })
	self.titleRule = rule
	Theme.bind(rule, { BackgroundColor3 = "Border" })

	local menu = iconButton(self, bar, "sidebar", 1, "Toggle sidebar", function()
		self:ToggleSidebar()
	end)
	menu.AnchorPoint = Vector2.new(0, 0.5)
	menu.Position = UDim2.new(0, 8, 0.5, 0)

	local drag = Util.button(bar, { Name = "DragHandle", Selectable = false })
	self.dragHandle = drag
	local badge = Util.frame(drag, { Size = UDim2.fromOffset(28, 28), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), BackgroundTransparency = 0 })
	Theme.bind(badge, { BackgroundColor3 = "Accent" })
	Theme.corner(badge, 0.75)
	centered(Icons.make(badge, config.Icon or "grid", 17, "AccentText"))
	self.badge = badge
	local names = Util.frame(drag, { Name = "Titles" })
	self.names = names
	Util.list(names, 0, false, { VerticalAlignment = Enum.VerticalAlignment.Center })
	self.titleLabel = Util.text(names, self.title, { weight = "FontBold", size = 15, wrap = false, order = 1 })
	self.subtitleLabel = Util.text(names, config.Subtitle or "", { color = "SubText", size = 12, wrap = false, order = 2 })
	self.subtitleLabel.Visible = config.Subtitle ~= nil

	local actions = Util.frame(bar, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0) })
	self.actions = actions
	Util.list(actions, 2, true, { HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center })
	iconButton(self, actions, "search", 1, "Search everything (Ctrl+K)", function()
		self:OpenPalette()
	end)
	local bell = iconButton(self, actions, "bell", 2, "Notifications", function()
		self:OpenNotifications()
	end)
	self.unreadDot = Util.frame(bell, { Size = UDim2.fromOffset(8, 8), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), BackgroundTransparency = 0, Visible = false, ZIndex = 3 })
	Theme.round(self.unreadDot)
	Theme.bind(self.unreadDot, { BackgroundColor3 = "Accent" })
	iconButton(self, actions, "minus", 3, "Minimize", function()
		self:SetMinimized(not self.minimized)
	end)
	local maximize, maximizeGlyph = iconButton(self, actions, "maximize", 4, "Maximize", function()
		self:SetMaximized(not self.maximized)
	end)
	local restoreGlyph = centered(Icons.make(maximize, "restore", m.Icon, "Icon"))
	restoreGlyph.Frame.Visible = false
	self.maximizeButton, self.maximizeGlyph, self.restoreGlyph = maximize, maximizeGlyph, restoreGlyph
	iconButton(self, actions, "x", 5, "Close", function()
		self:Close()
	end)

	drag.InputBegan:Connect(function(input)
		if not Util.isPointer(input) or self.maximized then
			return
		end
		local start = input.Position
		local origin = Vector2.new(self.main.Position.X.Offset, self.main.Position.Y.Offset)
		Input.beginDrag(input, function(position)
			local delta = position - start
			self.moved = true
			self.position = self:Clamp(origin + Vector2.new(delta.X, delta.Y), self.size)
			Anim.set(self.main, { Position = UDim2.fromOffset(self.position.X, self.position.Y) })
		end)
	end)
end

function Window:BuildBody()
	local body = Util.frame(self.main, { Name = "Body", ClipsDescendants = true })
	self.body = body
	local sidebar = Util.frame(body, { Name = "Sidebar", ZIndex = 6 })
	self.sidebar = sidebar
	Theme.bind(sidebar, { BackgroundColor3 = "Secondary" })
	Theme.corner(sidebar)
	self.sidebarList = Util.scroller(sidebar, { Size = UDim2.fromScale(1, 1), ScrollBarThickness = 0 })
	Util.pad(self.sidebarList, 6, 6)
	Util.list(self.sidebarList, 4)
	self.divider = Util.frame(body, { Size = UDim2.new(0, 1, 1, 0), BackgroundTransparency = 0, ZIndex = 7 })
	Theme.bind(self.divider, { BackgroundColor3 = "Border" })
	self.scrim = Util.button(body, { Size = UDim2.fromScale(1, 1), ZIndex = 5, Visible = false, BackgroundColor3 = Color3.new(0, 0, 0), Selectable = false })
	self.scrim.Activated:Connect(function()
		self.drawerOpen = false
		self:LayoutSidebar()
	end)

	local content = Util.frame(body, { Name = "Content", ZIndex = 1 })
	self.content = content
	local top = Util.frame(content, { Name = "Top" })
	self.topRow = top

	local crumbs = Util.frame(top, { Position = UDim2.fromOffset(12, 0), ClipsDescendants = true })
	self.crumbs = crumbs
	Util.list(crumbs, 6, true, { VerticalAlignment = Enum.VerticalAlignment.Center })
	local function crumb(order, color)
		local button = Util.button(crumbs, { Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = order })
		local label = Util.text(button, "", { auto = Enum.AutomaticSize.X, box = UDim2.fromScale(0, 1), wrap = false, color = color, weight = "FontMedium", size = 13 })
		return button, label
	end
	local tabCrumb, tabLabel = crumb(1, "SubText")
	local separator = Util.text(crumbs, "/", { order = 2, auto = Enum.AutomaticSize.XY, box = UDim2.fromOffset(0, 0), color = "SubText", size = 13 })
	local subCrumb, subLabel = crumb(3, "Text")
	self.crumbTab, self.crumbSeparator, self.crumbSub = tabLabel, separator, subLabel
	tabCrumb.Activated:Connect(function()
		if self.current then
			self:Select(self.current, self.current.subs[1])
		end
	end)
	subCrumb.Activated:Connect(function()
		local page = self:CurrentPage()
		if page then
			page.frame.CanvasPosition = Vector2.new(0, 0)
		end
	end)

	local field = Util.frame(top, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), BackgroundTransparency = 0 })
	self.searchField = field
	Theme.bind(field, { BackgroundColor3 = "Secondary" })
	Theme.corner(field, 0.75)
	local _, restyleEdge = Theme.stroke(field)
	local icon = Icons.make(field, "search", 14, "SubText")
	icon.Frame.AnchorPoint = Vector2.new(0, 0.5)
	icon.Frame.Position = UDim2.new(0, 8, 0.5, 0)
	local box = Util.create("TextBox", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -34, 1, 0), Text = "",
		PlaceholderText = "Filter", TextSize = 13, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left,
		ClipsDescendants = true, Parent = field,
	})
	Theme.bind(box, { TextColor3 = "Text", PlaceholderColor3 = "SubText", Font = "Font" })
	self.searchBox = box
	box.Focused:Connect(function()
		restyleEdge({ Color = "Accent" }, 0.12)
	end)
	box.FocusLost:Connect(function()
		restyleEdge({ Color = "Border" }, 0.12)
	end)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if box.Text ~= "" or self.query ~= "" then
			self:Filter(box.Text)
		end
	end)

	self.subHolder = Util.frame(content, { Name = "SubTabs" })
	self.pages = Util.frame(content, { Name = "Pages", ClipsDescendants = true })

	local grip = Util.button(self.main, { Name = "Resize", Size = UDim2.fromOffset(20, 20), AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), ZIndex = 30, Selectable = false })
	self.grip = grip
	for _, spot in ipairs({ { 13, 5 }, { 13, 9 }, { 9, 9 }, { 13, 13 }, { 9, 13 }, { 5, 13 } }) do
		local dot = Util.frame(grip, { Size = UDim2.fromOffset(2, 2), Position = UDim2.fromOffset(spot[1], spot[2]), BackgroundTransparency = 0 })
		Theme.bind(dot, { BackgroundColor3 = "SubText" })
	end
	grip.InputBegan:Connect(function(input)
		if not Util.isPointer(input) or self.maximized then
			return
		end
		local start = input.Position
		local origin = Vector2.new(self.main.Position.X.Offset, self.main.Position.Y.Offset)
		local width, height = self.size.X, self.size.Y
		self.position, self.moved = origin, true
		Input.beginDrag(input, function(position)
			local delta = position - start
			local screen = self:Screen()
			self.width = math.clamp(width + delta.X, self.minSize.X, math.max(self.minSize.X, math.min(self.maxSize.X, screen.X - origin.X - 8)))
			self.height = math.clamp(height + delta.Y, self.minSize.Y, math.max(self.minSize.Y, math.min(self.maxSize.Y, screen.Y - origin.Y - 8)))
			self:Apply(false)
		end)
	end)
end

function Window:BuildExtras(config)
	self.resizable = config.Resizable ~= false
	self.showOpenButton = config.OpenButton ~= false
	local open = Util.button(self.layer, {
		Name = "OpenButton", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Visible = false,
		Size = UDim2.fromOffset(0, 40), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 0, ZIndex = 600,
	})
	self.openButton = open
	Theme.bind(open, { BackgroundColor3 = "Accent" })
	Theme.round(open)
	Util.pad(open, 0, 16)
	Util.list(open, 8, true, { VerticalAlignment = Enum.VerticalAlignment.Center })
	Icons.make(open, config.Icon or "grid", 16, "AccentText", 1)
	self.openLabel = Util.text(open, self.title, { order = 2, auto = Enum.AutomaticSize.X, box = UDim2.fromScale(0, 1), wrap = false, color = "AccentText", weight = "FontBold" })
	local dragged = false
	open.InputBegan:Connect(function(input)
		if not Util.isPointer(input) then
			return
		end
		dragged = false
		local start, origin = input.Position, open.Position
		Input.beginDrag(input, function(position)
			local delta = position - start
			dragged = dragged or delta.X * delta.X + delta.Y * delta.Y > 36
			if dragged then
				local screen = self:Screen()
				local half = math.max(0, screen.X / 2 - 60)
				open.Position = UDim2.new(0.5, math.clamp(origin.X.Offset + delta.X, -half, half),
					0, math.clamp(origin.Y.Offset + delta.Y, 0, math.max(0, screen.Y - 40)))
			end
		end)
	end)
	open.Activated:Connect(function()
		if not dragged then
			self:SetVisible(true)
		end
		dragged = false
	end)

	if self.toggleKey then
		self.maid:Add(Input.bind({
			key = self.toggleKey,
			down = function()
				self:SetVisible(not self.visible)
			end,
		}))
	end
	if self.paletteKey then
		self.maid:Add(Input.bind({
			key = self.paletteKey, ctrl = true,
			down = function()
				self:SetVisible(true)
				self:OpenPalette()
			end,
		}))
	end
	self:AddCommand({
		Name = "Switch between dark and light", Icon = "moon",
		Callback = function()
			local radius, transparency = Theme.Current.Radius, Theme.Current.Transparency
			Theme.set(Theme.Name == "Light" and "Dark" or "Light")
			Theme.update({ Radius = radius, Transparency = transparency })
		end,
	})
	self:AddCommand({
		Name = "Toggle compact mode", Icon = "menu",
		Callback = function()
			self:SetCompact(not self.compact)
		end,
	})
	self:AddCommand({
		Name = "Open notifications", Icon = "bell",
		Callback = function()
			self:OpenNotifications()
		end,
	})
	self:AddCommand({
		Name = "Hide window", Icon = "x",
		Callback = function()
			self:SetVisible(false)
		end,
	})
end

function Window:Clamp(position, size)
	local screen = self:Screen()
	return Vector2.new(
		math.floor(math.clamp(position.X, 0, math.max(0, screen.X - size.X))),
		math.floor(math.clamp(position.Y, 0, math.max(0, screen.Y - size.Y))))
end

function Window:Geometry()
	local screen = self:Screen()
	local mode = Responsive.mode(screen, Responsive.touch())
	if mode ~= self.metrics.Mode or self.compact ~= self.appliedCompact then
		self.metrics = Responsive.metrics(mode, self.compact)
		self.appliedCompact = self.compact
		self.drawerOpen = false
		local snapshot = {}
		for _, fn in pairs(self.watchers) do
			table.insert(snapshot, fn)
		end
		for _, fn in ipairs(snapshot) do
			fn(self.metrics)
		end
	end
	local margin = 8
	local roomX, roomY = screen.X - margin * 2, screen.Y - margin * 2
	local width, height
	if self.maximized then
		width, height = roomX, roomY
	elseif mode == "Phone" then
		local wide = screen.X > screen.Y
		width = math.min(roomX, 600, wide and math.max(480, screen.X * 0.7) or 420)
		height = math.min(roomY, screen.Y * (wide and 0.9 or 0.72))
	else
		width = math.min(math.clamp(self.width, self.minSize.X, self.maxSize.X), roomX)
		height = math.min(math.clamp(self.height, self.minSize.Y, self.maxSize.Y), roomY)
	end
	local full = math.floor(height)
	if self.minimized then
		height = self.metrics.Title
		if mode == "Phone" then
			width = math.min(width, 340)
		end
	end
	local size = Vector2.new(math.floor(width), math.floor(height))
	local position
	if self.position and not self.maximized then
		position = self:Clamp(self.position, size)
	elseif self.maximized then
		position = Vector2.new(margin, margin)
	else
		position = Vector2.new(math.floor((screen.X - size.X) / 2), math.floor((screen.Y - (self.minimized and full or size.Y)) / 2))
	end
	return position, size
end

function Window:PlaceNotifications()
	local screen, touch = self:Screen(), self.metrics.Touch
	local width = math.min(touch and 240 or 290, screen.X - 16)
	local beside = screen.X - self.main.Position.X.Offset - self.size.X >= width + 10
	local top, middle = touch and beside, touch and not beside
	self.stack.Size = UDim2.new(0, width, 1, -12)
	self.stack.AnchorPoint = Vector2.new(middle and 0.5 or 1, top and 0 or 1)
	self.stack.Position = UDim2.new(middle and 0.5 or 1, middle and 0 or -8, top and 0 or 1, top and 8 or -4)
	self.stackLayout.VerticalAlignment = top and Enum.VerticalAlignment.Top or Enum.VerticalAlignment.Bottom
end

function Window:Apply(animate)
	if self.destroyed then
		return
	end
	local position, size = self:Geometry()
	self.size = size
	local goal = { Position = UDim2.fromOffset(position.X, position.Y), Size = UDim2.fromOffset(size.X, size.Y) }
	local tween
	if animate then
		tween = Anim.play(self.main, goal, 0.24)
	else
		Anim.set(self.main, goal)
	end
	self:LayoutSidebar()
	self:LayoutTitle()
	self.titleRule.Visible = not self.minimized
	self:PlaceNotifications()
	if self.minimized and not animate then
		self.body.Visible = false
	end
	self.grip.Visible = self.resizable and self.metrics.Mode ~= "Phone" and not self.minimized and not self.maximized
	return tween
end

function Window:LayoutTitle()
	local m = self.metrics
	local phone = m.Mode == "Phone"
	local count = phone and 4 or 5
	self.maximizeButton.Visible = not phone
	local actions = count * m.Control + (count - 1) * 2
	self.titleBar.Size = UDim2.new(1, 0, 0, m.Title)
	self.actions.Size = UDim2.fromOffset(actions, m.Title)
	local left = 8 + m.Control + 8
	self.dragHandle.Position = UDim2.fromOffset(left, 0)
	self.dragHandle.Size = UDim2.new(1, -(left + actions + 12), 1, 0)
	local showBadge = self.size.X >= 420
	self.badge.Visible = showBadge
	self.names.Position = UDim2.fromOffset(showBadge and 38 or 0, 0)
	self.names.Size = UDim2.new(1, showBadge and -38 or 0, 1, 0)
	self.body.Position = UDim2.fromOffset(0, m.Title)
	self.body.Size = UDim2.new(1, 0, 1, -m.Title)
end

function Window:IsSidebarCollapsed()
	if self.collapsed == nil then
		return self.size.X < 540
	end
	return self.collapsed
end

function Window:LayoutSidebar()
	if not self.size then
		return
	end
	local m, width = self.metrics, self.size.X
	local drawer = width < 480
	local collapsed = self:IsSidebarCollapsed()
	local rail = m.Control + 18
	local sidebarWidth = drawer and math.min(220, width - 56) or (collapsed and rail + 6 or math.min(self.sidebarWidth, math.floor(width * 0.28)))
	local offset = drawer and 0 or sidebarWidth
	self.sidebar.Position = UDim2.fromOffset(6, 6)
	self.sidebar.Size = UDim2.new(0, sidebarWidth - 6, 1, -12)
	self.sidebar.Visible = not drawer or self.drawerOpen
	self.sidebar.BackgroundTransparency = 0
	self.scrim.Visible = drawer and self.drawerOpen
	self.divider.Position = UDim2.fromOffset(sidebarWidth, 0)
	self.divider.Visible = false
	self.content.Position = UDim2.fromOffset(offset, 0)
	self.content.Size = UDim2.new(1, -offset, 1, 0)
	self.labelsShown = drawer or not collapsed
	for _, tab in ipairs(self.tabs) do
		tab.setLabels(self.labelsShown)
	end
	local top = m.Control + 6
	local searchWidth = math.min(160, math.floor((width - offset) * 0.36))
	self.topRow.Size = UDim2.new(1, 0, 0, top)
	self.searchField.Size = UDim2.fromOffset(searchWidth, m.Control - 4)
	self.crumbs.Size = UDim2.new(1, -(searchWidth + 34), 1, 0)
	local sub = (self.current and #self.current.subs > 0) and (m.Control + 6) or 0
	self.subHolder.Position = UDim2.fromOffset(0, top)
	self.subHolder.Size = UDim2.new(1, 0, 0, sub)
	self.pages.Position = UDim2.fromOffset(0, top + sub)
	self.pages.Size = UDim2.new(1, 0, 1, -(top + sub))
end

function Window:ToggleSidebar()
	if self.size.X < 480 then
		self.drawerOpen = not self.drawerOpen
	else
		self.collapsed = not self:IsSidebarCollapsed()
	end
	local parts, before = { self.sidebar, self.content }, {}
	for index, part in ipairs(parts) do
		before[index] = { Size = part.Size, Position = part.Position }
	end
	self:LayoutSidebar()
	if self.drawerOpen then
		before[1] = { Size = self.sidebar.Size, Position = UDim2.fromOffset(-230, 6) }
	end
	for index, part in ipairs(parts) do
		local goal = { Size = part.Size, Position = part.Position }
		Anim.set(part, before[index])
		Anim.play(part, goal, 0.24)
	end
end

function Window:SetMinimized(minimized)
	minimized = minimized and true or false
	if minimized == self.minimized or self.destroyed then
		return
	end

	if self.moved then
		self.position = Vector2.new(self.main.Position.X.Offset, self.main.Position.Y.Offset)
	end
	self.minimized = minimized
	if not minimized then
		self.body.Visible = true
	end
	local tween = self:Apply(true)
	if not minimized then
		self.titleRule.Visible = false
	end
	Anim.after(tween, function()
		self.body.Visible = not self.minimized
		self.titleRule.Visible = not self.minimized
	end)
end

function Window:SetMaximized(maximized)
	maximized = maximized and true or false
	if maximized == self.maximized or self.destroyed then
		return
	end
	if maximized then
		self:SetMinimized(false)
		self.restorePosition = self.position
	else
		self.position = self.restorePosition
	end
	self.maximized = maximized
	self.maximizeGlyph.Frame.Visible = not maximized
	self.restoreGlyph.Frame.Visible = maximized
	self:Apply(true)
end

function Window:CloseOverlays()
	for _, overlay in ipairs({ table.unpack(Input.overlays) }) do
		if self.overlays[overlay] then
			overlay.close()
		end
	end
end

function Window:SetVisible(visible)
	visible = visible and true or false
	if visible == self.visible or self.destroyed then
		return
	end
	self.visible = visible
	self.openButton.Visible = not visible and self.showOpenButton
	if not visible then
		self:CloseOverlays()
		Input.endDrag()
		for _, child in ipairs(self.layer:GetChildren()) do
			if child.Name == "Tooltip" then
				child:Destroy()
			end
		end
	end
	self.fadeToken = self.fadeToken + 1
	local token = self.fadeToken
	local main = self.main
	local function settle()
		if token ~= self.fadeToken or self.destroyed then
			return
		end
		main.Visible = self.visible
		main.Parent = self.gui
		if self.fader then
			self.fader:Destroy()
			self.fader = nil
		end
	end
	if not Anim.on() then
		settle()
		return
	end

	if not self.fader then
		self.fader = Util.create("CanvasGroup", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), GroupTransparency = visible and 1 or 0, Parent = self.gui,
		})
		self.fader.AnchorPoint = Vector2.new(0.5, 0.5)
		self.fader.Position = UDim2.fromScale(0.5, 0.5)
		self.zoom = Util.create("UIScale", { Scale = visible and 0.9 or 1, Parent = self.fader })
		main.Parent = self.fader
	end
	Anim.play(self.zoom, { Scale = visible and 1 or 0.92 }, 0.25, visible and Enum.EasingStyle.Back or Enum.EasingStyle.Quad)
	main.Visible = true
	Anim.after(Anim.play(self.fader, { GroupTransparency = visible and 0 or 1 }, 0.2), settle)
end

function Window:SetCompact(compact)
	self.compact = compact and true or false
	self:Apply(false)
end

function Window:SetTitle(title)
	self.titleLabel.Text = tostring(title)
	self.openLabel.Text = tostring(title)
end

function Window:SetSubtitle(subtitle)
	self.subtitleLabel.Text = tostring(subtitle)
	self.subtitleLabel.Visible = self.subtitleLabel.Text ~= ""
end

function Window:SetTheme(theme)
	Theme.set(theme)
end

function Window:SetUnread(count)
	self.unread = count
	self.unreadDot.Visible = count > 0
end

function Window:Notify(config)
	return Overlay.notify(self, config)
end

function Window:Toast(text, duration)
	Overlay.toast(self, text, duration)
end

function Window:Dialog(config)
	return Overlay.dialog(self, config)
end

function Window:Confirm(title, content, onConfirm, onCancel)
	return Overlay.dialog(self, { Title = title, Content = content, OnConfirm = onConfirm, OnCancel = onCancel })
end

function Window:ContextMenu(items, position)
	return Overlay.menu(self, items, position)
end

function Window:OpenPalette()
	return Overlay.palette(self)
end

function Window:OpenNotifications()
	return Overlay.history(self)
end

function Window:AddCommand(command)
	command = Util.check(command, "AddCommand", { Name = "string", Icon = "string", Callback = "function" })
	table.insert(self.commands, command)
end

local UNLISTED = { Divider = true, Separator = true, Container = true }

function Window:Entries()
	local entries = {}
	for _, command in ipairs(self.commands) do
		table.insert(entries, { name = command.Name or "Command", icon = command.Icon, path = "Command", run = command.Callback })
	end
	for _, tab in ipairs(self.tabs) do
		table.insert(entries, {
			name = tab.Name, icon = tab.Icon, path = "Tab",
			run = function()
				tab:Select()
			end,
		})
		for _, sub in ipairs(tab.subs) do
			table.insert(entries, {
				name = sub.Name, icon = sub.Icon or tab.Icon, path = tab.Name,
				run = function()
					sub:Select()
				end,
			})
		end
	end
	for _, item in ipairs(self.items) do
		local section = item.section
		if section and not UNLISTED[item.Kind] and item.userVisible and section.userVisible and (item.config.Name or item.title) then
			local path = section.tab.Name
			if section.name then
				path = path .. " / " .. section.name
			end
			table.insert(entries, {
				name = item.Name, icon = item.config.Icon, path = path,
				run = function()
					self:Reveal(item)
				end,
			})
		end
	end
	return entries
end

function Window:CreateFloatingMenu(config)
	config = Util.check(config, "CreateFloatingMenu", { Icon = "string", Items = "table" })
	local holder = Util.frame(self.body, {
		Name = "FloatingMenu", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -22),
		Size = UDim2.fromOffset(220, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 4,
	})
	Util.list(holder, 8, false, { HorizontalAlignment = Enum.HorizontalAlignment.Right })
	local menu, pills = { IsOpen = false }, {}
	local trigger = Util.button(holder, { Size = UDim2.fromOffset(46, 46), LayoutOrder = 1000, BackgroundTransparency = 0 })
	Theme.bind(trigger, { BackgroundColor3 = "Accent" })
	Theme.round(trigger)
	local openGlyph = centered(Icons.make(trigger, config.Icon or "plus", 20, "AccentText"))
	local closeGlyph = centered(Icons.make(trigger, "x", 20, "AccentText"))
	closeGlyph.Frame.Visible = false
	local function set(open)
		menu.IsOpen = open
		openGlyph.Frame.Visible = not open
		closeGlyph.Frame.Visible = open
		for _, pill in ipairs(pills) do
			pill.Visible = open
		end
	end
	for index, item in ipairs(config.Items or {}) do
		local pill = Util.button(holder, {
			Size = UDim2.fromOffset(0, 36), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = index,
			BackgroundTransparency = 0, Visible = false,
		})
		hoverTint(pill, "Component")
		Theme.round(pill)
		Theme.stroke(pill)
		Util.pad(pill, 0, 14)
		Util.list(pill, 8, true, { VerticalAlignment = Enum.VerticalAlignment.Center })
		if item.Icon then
			Icons.make(pill, item.Icon, 16, "Icon", 1)
		end
		Util.text(pill, item.Name or "Action", { order = 2, auto = Enum.AutomaticSize.X, box = UDim2.fromScale(0, 1), wrap = false, weight = "FontMedium", size = 13 })
		pill.Activated:Connect(function()
			set(false)
			Util.call(item.Callback)
		end)
		table.insert(pills, pill)
	end
	trigger.Activated:Connect(function()
		set(not menu.IsOpen)
	end)
	function menu:Open()
		set(true)
	end
	function menu:Close()
		set(false)
	end
	function menu:SetVisible(visible)
		holder.Visible = visible
	end
	function menu:Destroy()
		holder:Destroy()
	end
	return menu
end

function Window:Close()
	if not self.confirmClose then
		self:Destroy()
		return
	end
	self:Dialog({
		Title = "Close " .. self.title .. "?", Content = "The window and all of its controls will be removed.",
		Type = "Warning", ConfirmText = "Close window", CancelText = "Keep open",
		OnConfirm = function()
			self:Destroy()
		end,
	})
end

function Window:Destroy()
	if self.destroyed then
		return
	end
	self.destroyed = true
	for _, overlay in ipairs({ table.unpack(Input.overlays) }) do
		if self.overlays[overlay] then
			overlay.closed = true
			table.remove(Input.overlays, table.find(Input.overlays, overlay))
		end
	end
	self.overlays = {}
	Input.endDrag()
	for _, item in ipairs({ table.unpack(self.items) }) do
		item:cleanup()
	end
	self.maid:Clean()
	self.gui:Destroy()
	Input.stop()
	local index = table.find(Library.Windows, self)
	if index then
		table.remove(Library.Windows, index)
	end
end

Library.Icons = { Register = Icons.Register, Search = Icons.Search }

function Library:CreateWindow(config)
	return Window.new(config)
end

function Library:SetTheme(theme)
	Theme.set(theme)
end

function Library:UpdateTheme(changes)
	Theme.update(changes)
end

function Library:RegisterTheme(name, colors)
	if type(name) ~= "string" then
		error("[Graphite] RegisterTheme(name, colors): name must be a string", 2)
	end
	Theme.Themes[name] = Theme.merge(Theme.Themes.Dark, Util.check(colors, "RegisterTheme"), "RegisterTheme")
end

function Library:GetTheme()
	local copy = {}
	for key, value in pairs(Theme.Current) do
		copy[key] = value
	end
	return copy, Theme.Name
end

function Library:SetAnimationSpeed(speed)
	if type(speed) ~= "number" or speed <= 0 then
		error("[Graphite] SetAnimationSpeed expects a positive number", 2)
	end
	Anim.Speed = speed
end

function Library:SetAnimationsEnabled(enabled)
	Anim.Enabled = enabled and true or false
end

function Library:CreateLoadingScreen(config)
	config = Util.check(config, "CreateLoadingScreen", { Title = "string", Subtitle = "string" })
	local parent = config.Parent or Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = Util.create("ScreenGui", {
		Name = "Graphite_Loading", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 200, IgnoreGuiInset = true, Parent = parent,
	})
	local root = Util.create("CanvasGroup", { Size = UDim2.fromScale(1, 1), Parent = gui })
	Theme.bind(root, { BackgroundColor3 = "Background" })
	local column = Util.frame(root, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.8, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
	})
	Util.create("UISizeConstraint", { MaxSize = Vector2.new(320, math.huge), Parent = column })
	Util.list(column, 12, false, { HorizontalAlignment = Enum.HorizontalAlignment.Center })
	local art = Util.frame(column, { Size = UDim2.fromOffset(44, 44), LayoutOrder = 1 })
	spinner(art, 44)
	Util.text(column, config.Title or "Loading", { order = 2, align = Enum.TextXAlignment.Center, weight = "FontBold", size = 22 })
	if config.Subtitle then
		Util.text(column, config.Subtitle, { order = 3, align = Enum.TextXAlignment.Center, color = "SubText" })
	end
	local holder = Util.frame(column, { Size = UDim2.new(1, 0, 0, 4), LayoutOrder = 4 })
	local _, fill = makeBar(holder, 4)
	local status = Util.text(column, "", { order = 5, align = Enum.TextXAlignment.Center, color = "SubText", size = 12 })

	local screen = { Progress = 0 }
	function screen:SetProgress(progress, text)
		self.Progress = math.clamp(progress, 0, 1)
		Anim.play(fill, { Size = UDim2.fromScale(self.Progress, 1) }, 0.25)
		if text then
			status.Text = text
		end
	end
	function screen:Destroy()
		gui:Destroy()
	end
	function screen:Finish()
		self:SetProgress(1)
		Anim.after(Anim.play(root, { GroupTransparency = 1 }, 0.35), function()
			gui:Destroy()
		end)
	end
	return screen
end

function Library:Destroy()
	for _, window in ipairs({ table.unpack(Library.Windows) }) do
		window:Destroy()
	end
end

Library._internal = { Input = Input, Theme = Theme, Anim = Anim, Icons = Icons }

return Library
