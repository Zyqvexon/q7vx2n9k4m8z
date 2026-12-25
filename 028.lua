GlobalEnv = _G
if type(getgenv) == "function" then
	local getGenOk, executorEnv = pcall(getgenv)
	if getGenOk and type(executorEnv) == "table" then
		GlobalEnv = executorEnv
	end
end

function _VH_GetExecutorName()
	local function readName(globalName)
		local ok, value = pcall(function()
			local getter = type(GlobalEnv) == "table" and GlobalEnv[globalName] or nil
			if type(getter) ~= "function" then getter = _G[globalName] end
			if type(getter) ~= "function" then return nil end
			return getter()
		end)
		if not ok or type(value) ~= "string" then return nil end
		value = string.gsub(value, "^%s*(.-)%s*$", "%1")
		if value == "" then return nil end
		return string.sub(value, 1, 64)
	end
	return readName("identifyexecutor") or readName("getexecutorname") or "Unknown Executor"
end

HubVersion = "2.1.0"
HomeFallbackGameImage = ""
VeloxThemeMode = "Auto"
if type(GlobalEnv.VeloxTheme) == "string" then VeloxThemeMode = GlobalEnv.VeloxTheme end
function _VH_IsChristmasActive()
	local mode = string.lower(tostring(VeloxThemeMode or "Default"))
	if mode == "christmas" then return true end
	if mode == "auto" then
		local ok, month, day = pcall(function() return tonumber(os.date("%m")), tonumber(os.date("%d")) end)
		if ok and month and day then return month == 12 or (month == 1 and day <= 1) end
	end
	return false
end
IsChristmas = _VH_IsChristmasActive()
ChristmasPalette = {
	[592402] = {9, 19, 14},
	[723989] = {11, 23, 17},
	[789524] = {12, 22, 17},
	[855576] = {13, 26, 19},
	[921370] = {14, 28, 21},
	[986908] = {15, 30, 22},
	[1052958] = {15, 32, 24},
	[1184545] = {17, 36, 27},
	[1250084] = {18, 39, 29},
	[1316132] = {20, 39, 29},
	[1447976] = {21, 43, 32},
	[1579564] = {23, 48, 35},
	[1711152] = {25, 52, 39},
	[1840696] = {70, 32, 35},
	[1841462] = {68, 35, 38},
	[1842738] = {27, 54, 41},
	[1971784] = {90, 34, 38},
	[1972792] = {70, 36, 39},
	[1972794] = {72, 36, 39},
	[1974324] = {34, 56, 45},
	[1974326] = {34, 58, 46},
	[2234420] = {46, 38, 16},
	[2282478] = {242, 190, 60},
	[2501186] = {43, 71, 57},
	[2629210] = {90, 33, 38},
	[2632518] = {45, 76, 60},
	[2891586] = {60, 50, 20},
	[2895944] = {49, 78, 63},
	[3023460] = {100, 37, 43},
	[3023468] = {108, 38, 44},
	[3027534] = {51, 84, 68},
	[3290706] = {56, 89, 72},
	[3417710] = {110, 42, 47},
	[3685468] = {62, 99, 81},
	[4075148] = {126, 29, 35},
	[4080482] = {69, 106, 87},
	[4211816] = {71, 112, 92},
	[4343402] = {73, 114, 94},
	[4343404] = {74, 117, 95},
	[5522090] = {153, 45, 53},
	[5525644] = {80, 130, 104},
	[5782733] = {185, 34, 44},
	[6571745] = {202, 42, 53},
	[6580876] = {104, 140, 122},
	[6834411] = {211, 43, 54},
	[6835360] = {176, 146, 56},
	[6966512] = {216, 46, 58},
	[7755504] = {216, 57, 67},
	[8018682] = {214, 48, 62},
	[9072378] = {225, 80, 90},
	[9212852] = {142, 175, 158},
	[9335039] = {230, 81, 91},
	[9599231] = {230, 90, 99},
	[9860863] = {230, 88, 97},
	[9862655] = {230, 95, 104},
	[10519807] = {230, 102, 111},
	[10528452] = {160, 190, 175},
	[10923208] = {166, 194, 180},
	[11581138] = {176, 204, 190},
	[12495615] = {255, 204, 207},
	[12890879] = {255, 209, 212},
	[13418751] = {255, 217, 220},
	[13549823] = {255, 217, 220},
	[14077695] = {255, 224, 224},
	[14607090] = {242, 238, 230},
	[14867199] = {255, 233, 234},
	[14869750] = {246, 242, 234},
	[14870260] = {244, 240, 232},
	[15262463] = {255, 238, 239},
	[15987964] = {252, 248, 239}
}
DefaultPalette = {
	[592402] = {6, 6, 6},
	[723989] = {8, 8, 8},
	[789524] = {10, 10, 10},
	[855576] = {11, 11, 11},
	[921370] = {13, 13, 13},
	[1052958] = {16, 16, 16},
	[1184545] = {17, 17, 17},
	[1447976] = {23, 23, 23},
	[1579564] = {26, 26, 26},
	[1841462] = {28, 28, 28},
	[1842738] = {30, 30, 30},
	[1974324] = {34, 34, 34},
	[1974326] = {31, 31, 31},
	[2282478] = {196, 196, 196},
	[2632518] = {42, 42, 42},
	[3023460] = {44, 44, 44},
	[3027534] = {54, 54, 54},
	[3290706] = {60, 60, 60},
	[4080482] = {70, 70, 70},
	[5525644] = {86, 86, 86},
	[5782733] = {84, 84, 84},
	[6054530] = {98, 98, 98},
	[6571745] = {92, 92, 92},
	[6580876] = {110, 110, 110},
	[6834411] = {100, 100, 100},
	[6966512] = {106, 106, 106},
	[8018682] = {118, 118, 118},
	[9212852] = {150, 150, 150},
	[9335039] = {142, 142, 142},
	[9860863] = {156, 156, 156},
	[9862655] = {160, 160, 160},
	[10519807] = {172, 172, 172},
	[10528452] = {160, 160, 160},
	[11032055] = {170, 170, 170},
	[11562751] = {112, 112, 112},
	[12495615] = {192, 192, 192},
	[12890879] = {202, 202, 202},
	[13418751] = {212, 212, 212},
	[14077695] = {226, 226, 226},
	[14870260] = {226, 226, 226},
	[15262463] = {232, 232, 232},
	[15987964] = {244, 244, 244}
}
function _VH_RGB(r, g, b)
	if type(r) == "number" and type(g) == "number" and type(b) == "number" then
		local mapped = (IsChristmas and ChristmasPalette or DefaultPalette)[r * 65536 + g * 256 + b]
		if mapped then return Color3.fromRGB(mapped[1], mapped[2], mapped[3]) end
	end
	return Color3.fromRGB(r, g, b)
end
function _VH_GenerateRandomString(length)
	length = math.floor(tonumber(length) or 16)
	if length < 1 then length = 1 end
	local chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
	local parts = {}
	for i = 1, length do
		local index = math.random(1, #chars)
		parts[i] = string.sub(chars, index, index)
	end
	return table.concat(parts)
end
function _VH_GenerateUniqueGuiName(parent, length)
	local name
	repeat
		name = _VH_GenerateRandomString(length)
	until not parent or not parent:FindFirstChild(name)
	return name
end
_G_Identifier = "VeloxHub_Core_Cleanup_V3_6"
if GlobalEnv[_G_Identifier] then
	pcall(function() GlobalEnv[_G_Identifier]() end)
end
GlobalEnv.__VELOX_HUB_AUTH = nil
Services = setmetatable({}, {
	__index = function(self, key)
		local success, service = pcall(function() return game:GetService(key) end)
		if not success or not service then return nil end
		local final = service
		if type(cloneref) == "function" then
			local cloneOk, cloneResult = pcall(cloneref, service)
			if cloneOk and cloneResult then final = cloneResult end
		end
		self[key] = final
		return final
	end
})
Players = Services.Players
UserInputService = Services.UserInputService
HttpService = Services.HttpService
StarterGui = Services.StarterGui
RunService = Services.RunService
CoreGui = Services.CoreGui
TweenService = Services.TweenService
GuiService = Services.GuiService
if not Players or not UserInputService or not HttpService or not RunService or not TweenService then
	pcall(warn, "[Velox Hub] Startup stopped: one or more required Roblox services are unavailable.")
	return
end
LocalPlayer = Players.LocalPlayer
local playerWaitDeadline = os.clock() + 15
while not LocalPlayer and os.clock() < playerWaitDeadline do
	task.wait(0.1)
	LocalPlayer = Players.LocalPlayer
end
if not LocalPlayer then
	pcall(warn, "[Velox Hub] Startup stopped: LocalPlayer was not ready after 15 seconds.")
	return
end
PlaceId = game.PlaceId
GameId = game.GameId
gethui = type(gethui) == "function" and gethui or function() return nil end
protectgui = type(protectgui) == "function" and protectgui or (type(protect_gui) == "function" and protect_gui or ((type(syn) == "table" and type(syn.protect_gui) == "function") and syn.protect_gui or function(...) return ... end))
exec_request = nil
if type(request) == "function" then
	exec_request = request
elseif type(request) == "table" and type(request.request) == "function" then
	exec_request = request.request
elseif type(requestfunc) == "function" then
	exec_request = requestfunc
elseif type(http_request) == "function" then
	exec_request = http_request
elseif type(http) == "table" and type(http.request) == "function" then
	exec_request = http.request
elseif type(syn) == "table" and type(syn.request) == "function" then
	exec_request = syn.request
elseif type(fluxus) == "table" and type(fluxus.request) == "function" then
	exec_request = fluxus.request
elseif type(krnl) == "table" and type(krnl.request) == "function" then
	exec_request = krnl.request
end
write_file = type(writefile) == "function" and writefile or nil
read_file = type(readfile) == "function" and readfile or nil
is_file = type(isfile) == "function" and isfile or nil
CompileFunction = nil
function _VH_TryCompiler(fn, source, chunkName)
	if type(fn) ~= "function" then return false, nil end
	local ok, chunk, err = pcall(fn, source, chunkName)
	if ok and type(chunk) == "function" then
		return true, chunk, nil
	end
	local okSingle, chunkSingle, errSingle = pcall(fn, source)
	if okSingle and type(chunkSingle) == "function" then
		return true, chunkSingle, nil
	end
	return false, nil, tostring(err or errSingle or chunk or chunkSingle or "compiler rejected source")
end
if type(loadstring) == "function" then
	CompileFunction = function(source, chunkName)
		local ok, chunk, err = _VH_TryCompiler(loadstring, source, chunkName)
		if ok then return chunk end
		return nil, err
	end
elseif type(load) == "function" then
	CompileFunction = function(source, chunkName)
		local ok, chunk, err = _VH_TryCompiler(load, source, chunkName)
		if ok then return chunk end
		return nil, err
	end
end
Theme = {
	Accent = _VH_RGB(122, 90, 250),
	AccentAlt = _VH_RGB(34, 211, 238),
	AccentSoft = _VH_RGB(46, 34, 100),
	AccentText = _VH_RGB(214, 206, 255),
	BackgroundMain = _VH_RGB(13, 14, 24),
	BackgroundSecondary = _VH_RGB(18, 19, 33),
	Card = _VH_RGB(22, 24, 40),
	CardHover = _VH_RGB(30, 32, 52),
	TextPrimary = _VH_RGB(243, 244, 252),
	TextSecondary = _VH_RGB(160, 166, 196),
	Success = _VH_RGB(22, 180, 128),
	Error = _VH_RGB(225, 60, 85),
	Warning = _VH_RGB(240, 150, 20),
	Info = _VH_RGB(56, 189, 248),
	System = _VH_RGB(176, 110, 255),
	Execution = _VH_RGB(122, 90, 250),
	Stroke = _VH_RGB(46, 50, 78),
	ToggleOff = _VH_RGB(62, 67, 98)
}
VeloxIcons = {
	Changelog = "rbxassetid://132233084740467",
	Scripts = "rbxassetid://71381493834012",
	Settings = "rbxassetid://72089331699313",
	HowToUse = "rbxassetid://121204007268320",
	ToggleUI = "rbxassetid://90339742588515",
	UIScale = "rbxassetid://99583318883826",
	RefreshCatalog = "rbxassetid://129652027568082",
	UnloadHub = "rbxassetid://125903368538682",
	ClearUICache = "rbxassetid://115335545782295",
	Community = "rbxassetid://72421199461362",
	Video = "rbxassetid://109292590008276",
	Search = "rbxassetid://110668972393459",
	Filter = "rbxassetid://107670284051546",
	Favorite = "rbxassetid://106060923892368",
	Sort = "rbxassetid://75323379119979",
	Close = "rbxassetid://104914974782570",
	Check = "rbxassetid://98454659316573",
	Info = "rbxassetid://75677911587690",
	Minus = "rbxassetid://133760664135962",
	Plus = "rbxassetid://140457254849499",
	ChevronLeft = "rbxassetid://109697704628633",
	ChevronRight = "rbxassetid://78509085870539",
	Flame = "rbxassetid://103638645213690",
	Sparkles = "rbxassetid://100914317336916",
	Heart = "rbxassetid://91267011731946",
	Tag = "rbxassetid://125986815165844",
	Book = "rbxassetid://128971810128936",
	Checklist = "rbxassetid://109837415710773",
	PlayCircle = "rbxassetid://109292590008276",
	AppBadge = "rbxassetid://124163824604013",
	RefreshGames = "rbxassetid://90287169568964",
	RefreshUtilities = "rbxassetid://96504473642584",
	RefreshAll = "rbxassetid://137146389676408",
	ChevronDown = "rbxassetid://97045880141942",
	Globe = "rbxassetid://84596747718088",
	Character = "rbxassetid://71205921945680",
	NotificationSuccess = "rbxassetid://98454659316573",
	NotificationError = "rbxassetid://138405666905027",
	NotificationWarning = "rbxassetid://138405666905027",
	NotificationInfo = "rbxassetid://78205748034374",
	NotificationSystem = "rbxassetid://78205748034374",
	NotificationExecution = "rbxassetid://103305143354572"
}
function CreateVeloxIcon(parent, asset, size, color, position, anchor, zIndex, name)
	local img = Instance.new("ImageLabel", parent)
	img.Name = name or "VeloxIcon"
	img.Size = UDim2.new(0, size or 18, 0, size or 18)
	if position then img.Position = position else img.Position = UDim2.new(0, 0, 0, 0) end
	if anchor then img.AnchorPoint = anchor end
	img.BackgroundTransparency = 1
	img.BorderSizePixel = 0
	img.Image = asset or ""
	img.ImageColor3 = color or Theme.TextPrimary
	img.ScaleType = Enum.ScaleType.Fit
	img.ZIndex = zIndex or 1
	img.Active = false
	return img
end
VeloxConnections = {}
RegisteredScripts = {}
PendingTasks = {}
ActiveTweens = setmetatable({}, { __mode = "k" })
CatalogGeneration = 0
LastCatalogRefreshAt = 0
currentScriptCategory = "Games"
ManualRefreshSelection = "All"
GAMES_CATALOG_URL = "https://raw.githubusercontent.com/Zyqvexon/xrjrxjzkea/refs/heads/main/primary.json"
UTILITIES_CATALOG_URL = "https://raw.githubusercontent.com/Zyqvexon/xrjrxjzkea/refs/heads/main/secondary.json"
CategoryCatalogStates = {
	Games = { Entries = {}, ByKey = {}, Fingerprint = nil, LastRefreshAt = 0, Loaded = false },
	Utilities = { Entries = {}, ByKey = {}, Fingerprint = nil, LastRefreshAt = 0, Loaded = false }
}
CatalogStatusByCategory = { Games = nil, Utilities = nil }
CatalogDiagnostics = {}
CATALOG_CACHE_FILES = { Games = "VeloxHubCatalogCache_Games.json", Utilities = "VeloxHubCatalogCache_Utilities.json" }
CATALOG_ISSUE_LIMIT = 6
CARD_BUILD_CHUNK = 8
RecommendationGeneration = 0
RecommendationItems = {}
RecommendationConnections = {}
RecommendationPanel = nil
RecommendationList = nil
RecommendationSubtitle = nil
RecommendationPage = 1
RecommendationPageSize = 3
RecommendationPageCount = 1
RecommendationRenderSignature = ""
RecommendationLastItems, RecommendationLastCount, RecommendationResizeToken = nil, 0, 0
_VH_TextService = nil
FavoriteRecommendationLimit = 8
FavoriteRecommendationMaxBoost = 12
FavoriteRecommendationRefreshDelay = 0.35
FavoriteRecommendationRefreshGeneration = 0
InteractiveElements = setmetatable({}, { __mode = "k" })
isDestroying = false
isMinimized = false
isTransitioning = false
PanelScaleLayoutGeneration = 0
SearchDebounceGeneration = 0
IsBindingKey = false
local tenFootOk, tenFootResult = pcall(function()
	return GuiService and GuiService:IsTenFootInterface() == true
end)
local tenFootInterface = tenFootOk and tenFootResult == true
local smallViewport = false
local cameraOk, cameraHeight = pcall(function()
	local camera = workspace.CurrentCamera
	return camera and camera.ViewportSize.Y or nil
end)
if cameraOk and type(cameraHeight) == "number" then smallViewport = cameraHeight <= 800 end
IsMobile = UserInputService.TouchEnabled and (not UserInputService.MouseEnabled or smallViewport or tenFootInterface)
CARD_BUILD_CHUNK = IsMobile and 3 or 6
NETWORK_REQUEST_LIMIT = IsMobile and 2 or 3
NetworkRequestActive = 0
NetworkDiagnostics = { Total = 0, Failed = 0, Timeouts = 0, Retries = 0, Rejected = 0, LastRequestSeconds = 0 }
PerformanceDiagnostics = {
	FPS = 0, MinFPS = nil, Ping = 0, MemoryMB = nil, LuaHeapKB = nil, LastMemoryCheck = 0,
	ActiveTasks = 0, ActiveConnections = 0, CatalogCards = 0,
	LastRenderSeconds = 0, LastRenderCreated = 0, LastRenderProcessed = 0, LastRenderAt = 0
}
_VH_CleanupDone = false
mainDragConnection, floatDragConnection = nil, nil
activeMainDragInput, activeFloatDragInput = nil, nil
ToggleKeybindConnection = nil
KeybindCaptureConnection = nil
DropdownContainer = nil
LanguageDropdown = nil
LanguageDropdownConnection = nil
FilterPanel = nil
ToastContainer = nil
PendingNotifications = {}
NotificationFlushBusy = false
ConfirmOverlay = nil
ScriptDetailsOverlay = nil
ScriptDetailsUIScale = nil
GlobalCooldownBanner = nil
GlobalCooldownLoopVersion = 0
GlobalActionCooldownEndTime = 0
OriginalCache = setmetatable({}, { __mode = "k" })
function _VH_CacheInstanceAndDescendants(root)
	local function CacheObj(obj)
		if not obj or OriginalCache[obj] then return end
		local c = {}
		if obj:IsA("GuiObject") then
			c.BackgroundTransparency = obj.BackgroundTransparency
			c.Size = obj.Size
			c.Position = obj.Position
			c.AnchorPoint = obj.AnchorPoint
			c.Visible = obj.Visible
		end
		if obj:IsA("TextLabel") or obj:IsA("TextBox") or obj:IsA("TextButton") then
			c.TextTransparency = obj.TextTransparency
		end
		if obj:IsA("ImageLabel") or obj:IsA("ImageButton") then
			c.ImageTransparency = obj.ImageTransparency
		end
		if obj:IsA("ScrollingFrame") then
			c.ScrollBarImageTransparency = obj.ScrollBarImageTransparency
		end
		if obj:IsA("UIStroke") or obj:IsA("UIGradient") then
			c.Transparency = obj.Transparency
		end
		OriginalCache[obj] = c
	end
	CacheObj(root)
	for _, desc in ipairs(root:GetDescendants()) do
		CacheObj(desc)
	end
end
function _VH_RegConn(connection)
	if connection and typeof(connection) == "RBXScriptConnection" then
		if isDestroying then
			pcall(function() connection:Disconnect() end)
			return nil
		end
		table.insert(VeloxConnections, connection)
	end
	return connection
end
function _VH_UnregConn(connection)
	if not connection then return end
	for i = #VeloxConnections, 1, -1 do
		if VeloxConnections[i] == connection then
			table.remove(VeloxConnections, i)
			break
		end
	end
	pcall(function()
		if typeof(connection) == "RBXScriptConnection" and connection.Connected then
			connection:Disconnect()
		end
	end)
end
VeloxLogBuffer = {}
VELOX_LOG_LIMIT = 60
function _VH_Log(level, message)
	local line = string.format("[%s] %s: %s", os.date("%H:%M:%S"), string.upper(tostring(level)), tostring(message))
	VeloxLogBuffer[#VeloxLogBuffer + 1] = line
	if #VeloxLogBuffer > VELOX_LOG_LIMIT then table.remove(VeloxLogBuffer, 1) end
	if level == "warn" or level == "error" then pcall(warn, "[Velox Hub] " .. tostring(message)) end
end
function _VH_TrackTask(fn, taskLabel)
	if type(fn) ~= "function" or isDestroying then return nil end
	local thread
	thread = task.defer(function()
		local ok, err = pcall(fn)
		if not ok and not isDestroying then
			_VH_Log("error", tostring(taskLabel or "background task") .. " failed: " .. tostring(err))
		end
		local runningThread = coroutine.running()
		if runningThread then PendingTasks[runningThread] = nil end
	end)
	if type(thread) == "thread" then PendingTasks[thread] = true end
	return thread
end
function _VH_CountTrackedTasks()
	local count = 0
	for key, active in pairs(PendingTasks) do
		if active and type(key) == "thread" then count = count + 1 end
	end
	return count
end
function _VH_IsTaskCurrent(generation)
	return not isDestroying and generation == CatalogGeneration
end
function _VH_CancelTrackedTasks()
	if type(task.cancel) == "function" then
		for thread in pairs(PendingTasks) do
			if type(thread) == "thread" then pcall(task.cancel, thread) end
		end
	end
	table.clear(PendingTasks)
end
typingTask = nil
function _VH_CleanUpMemory()
	if _VH_CleanupDone then return end
	_VH_CleanupDone = true
	LastNotificationSignature = nil
	LastNotificationAt = 0
	isDestroying = true
	PanelScaleLayoutGeneration = PanelScaleLayoutGeneration + 1
	SearchDebounceGeneration = SearchDebounceGeneration + 1
	GlobalEnv[_G_Identifier] = nil
	if typingTask then
		if type(task.cancel) == "function" then pcall(task.cancel, typingTask) end
		typingTask = nil
	end
	_VH_CancelTrackedTasks()
	if mainDragConnection then pcall(function() mainDragConnection:Disconnect() end) end
	if floatDragConnection then pcall(function() floatDragConnection:Disconnect() end) end
	if ToggleKeybindConnection then _VH_UnregConn(ToggleKeybindConnection); ToggleKeybindConnection = nil end
	if KeybindCaptureConnection then _VH_UnregConn(KeybindCaptureConnection); KeybindCaptureConnection = nil end
	for _, conn in ipairs(VeloxConnections) do
		pcall(function()
			if typeof(conn) == "RBXScriptConnection" and conn.Connected then conn:Disconnect() end
		end)
	end
	table.clear(VeloxConnections)
	for _, connection in ipairs(FilterPanelConnections or {}) do
		if typeof(connection) == "RBXScriptConnection" and connection.Connected then pcall(function() connection:Disconnect() end) end
	end
	table.clear(FilterPanelConnections or {})
	for _, tweenData in pairs(ActiveTweens) do
		if type(tweenData) == "table" then
			if tweenData.Connection then pcall(function() tweenData.Connection:Disconnect() end) end
			if tweenData.Tween then
				pcall(function()
					tweenData.Tween:Cancel()
					tweenData.Tween:Destroy()
				end)
			end
		end
	end
	if DropdownContainer and DropdownContainer.Parent then pcall(function() DropdownContainer:Destroy() end) end
	if LanguageDropdownConnection then _VH_UnregConn(LanguageDropdownConnection); LanguageDropdownConnection = nil end
	if LanguageDropdown and LanguageDropdown.Parent then pcall(function() LanguageDropdown:Destroy() end) end
	if FilterPanel and FilterPanel.Parent then pcall(function() FilterPanel:Destroy() end) end
	if ToastContainer and ToastContainer.Parent then pcall(function() ToastContainer:Destroy() end) end
	table.clear(PendingNotifications)
	NotificationFlushBusy = false
	if ConfirmOverlay and ConfirmOverlay.Parent then pcall(function() ConfirmOverlay:Destroy() end) end
	if ScriptDetailsOverlay and ScriptDetailsOverlay.Parent then pcall(function() ScriptDetailsOverlay:Destroy() end) end
	if GlobalCooldownBanner and GlobalCooldownBanner.Parent then pcall(function() GlobalCooldownBanner:Destroy() end) end
	for _, connection in ipairs(RecommendationConnections) do
		if typeof(connection) == "RBXScriptConnection" and connection.Connected then pcall(function() connection:Disconnect() end) end
	end
	table.clear(RecommendationConnections)
	if RecommendationPanel and RecommendationPanel.Parent then pcall(function() RecommendationPanel:Destroy() end) end
	local cleanedEntries = {}
	local function disconnectEntryConnections(entries)
		if type(entries) ~= "table" then return end
		for _, entry in ipairs(entries) do
			if entry and not cleanedEntries[entry] then
				cleanedEntries[entry] = true
				if type(entry.DisconnectConnections) == "function" then
					pcall(entry.DisconnectConnections)
				end
			end
		end
	end
	disconnectEntryConnections(RegisteredScripts)
	for _, state in pairs(CategoryCatalogStates or {}) do
		disconnectEntryConnections(state and state.Entries)
		if type(state) == "table" then
			if type(state.Entries) == "table" then table.clear(state.Entries) end
			if type(state.ByKey) == "table" then table.clear(state.ByKey) end
		end
	end
	table.clear(CategoryCatalogStates)
	for obj, hoverTween in pairs(HoverTweens or {}) do
		if hoverTween then
			pcall(function()
				hoverTween:Cancel()
				hoverTween:Destroy()
			end)
		end
		HoverTweens[obj] = nil
	end
	table.clear(RegisteredScripts)
	table.clear(ActiveTweens)
	table.clear(InteractiveElements)
	table.clear(OriginalCache)
	CardPressActive = nil
	table.clear(CatalogDiagnostics)
	table.clear(VeloxLogBuffer)
end
function _VH_SafeTween(instance, tweenInfo, properties)
	if not instance or not instance.Parent then return nil end
	local oldData
	local tween
	local conn
	if ActiveTweens[instance] then
		oldData = ActiveTweens[instance]
		if oldData and type(oldData) == "table" then
			if oldData.Connection then pcall(function() oldData.Connection:Disconnect() end) end
			if oldData.Tween then
				pcall(function()
					oldData.Tween:Cancel()
					oldData.Tween:Destroy()
				end)
			end
		end
	end
	local tweenOk, tweenResult = pcall(function()
		tween = TweenService:Create(instance, tweenInfo, properties)
		conn = tween.Completed:Connect(function()
			if conn then pcall(function() conn:Disconnect() end) end
			if ActiveTweens[instance] and ActiveTweens[instance].Tween == tween then
				ActiveTweens[instance] = nil
			end
			pcall(function() tween:Destroy() end)
		end)
		ActiveTweens[instance] = { Tween = tween, Connection = conn }
		tween:Play()
		return tween
	end)
	if not tweenOk then
		ActiveTweens[instance] = nil
		_VH_Log("warn", "animation could not start: " .. tostring(tweenResult))
		return nil
	end
	return tweenResult
end
function _VH_CreateDebounce(cooldown, func)
	local isRunning = false
	return function(...)
		if isRunning or isDestroying or type(func) ~= "function" then return end
		isRunning = true
		local args = table.pack(...)
		task.spawn(function()
			local ok, err = xpcall(function()
				func(table.unpack(args, 1, args.n))
			end, function(message) return tostring(message) end)
			if not ok then _VH_Log("error", "UI action failed: " .. tostring(err)) end
			if not isDestroying then task.wait(math.max(0, tonumber(cooldown) or 0)) end
			isRunning = false
		end)
	end
end
DATA_FILE = "VeloxHubConfiguration.json"
CONFIG_BACKUP_FILE = "VeloxHubConfiguration.backup.json"
CONFIG_VERSION = 2
ConfigurationNotice = nil
make_folder = type(makefolder) == "function" and makefolder or nil
SavedData = {
	Favorites = {},
	AutoExecutes = {},
	ToggleKeybind = "RightControl",
	Settings = { UIScale = 1, Language = "English" }
}
SavedConfigExtras = {}
ConfigurationLoaded = false
ConfigurationLoadError = nil

function _VH_EnsureConfigDirectory(path)
	if type(make_folder) ~= "function" or type(path) ~= "string" then return true end
	local dir = string.match(path, "^(.*)[/\\][^/\\]+$")
	if not dir or dir == "" then return true end
	local ok = pcall(function() make_folder(dir) end)
	return ok
end

function _VH_SanitizeForJSON(data, seen, depth)
	depth = (tonumber(depth) or 0) + 1
	if depth > 64 then return nil end
	local valueType = type(data)
	if valueType == "string" or valueType == "boolean" then return data end
	if valueType == "number" then
		if data ~= data or data == math.huge or data == -math.huge then return nil end
		return data
	end
	if valueType ~= "table" then return nil end
	seen = seen or {}
	if seen[data] then return nil end
	seen[data] = true
	local out = {}
	for k, v in pairs(data) do
		local keyType = type(k)
		if keyType == "string" or keyType == "number" then
			local cleanVal = _VH_SanitizeForJSON(v, seen, depth)
			if cleanVal ~= nil then out[tostring(k)] = cleanVal end
		end
	end
	seen[data] = nil
	return out
end

function _VH_JsonEscapeString(value)
	local s = tostring(value)
	s = string.gsub(s, "\\", "\\\\")
	s = string.gsub(s, '"', '\\"')
	s = string.gsub(s, "\b", "\\b")
	s = string.gsub(s, "\f", "\\f")
	s = string.gsub(s, "\n", "\\n")
	s = string.gsub(s, "\r", "\\r")
	s = string.gsub(s, "\t", "\\t")
	return '"' .. s .. '"'
end

function _VH_NumberToJSON(value)
	local n = tonumber(value)
	if not n or n ~= n or n == math.huge or n == -math.huge then return nil end
	local s = string.format("%.17g", n)
	if string.find(s, "[^%d%+%-%eE%.]", 1) then return nil end
	return s
end

function _VH_EncodeJSONFallback(value, stack, depth)
	depth = (tonumber(depth) or 0) + 1
	if depth > 64 then return nil end
	local t = type(value)
	if t == "nil" then return "null" end
	if t == "boolean" then return value and "true" or "false" end
	if t == "string" then return _VH_JsonEscapeString(value) end
	if t == "number" then return _VH_NumberToJSON(value) end
	if t ~= "table" then return nil end
	stack = stack or {}
	if stack[value] then return nil end
	stack[value] = true
	local parts = {}
	for k, v in pairs(value) do
		local keyType = type(k)
		if keyType ~= "string" and keyType ~= "number" then stack[value] = nil return nil end
		local encodedValue = _VH_EncodeJSONFallback(v, stack, depth)
		if not encodedValue then stack[value] = nil return nil end
		parts[#parts + 1] = _VH_JsonEscapeString(tostring(k)) .. ":" .. encodedValue
	end
	stack[value] = nil
	return "{" .. table.concat(parts, ",") .. "}"
end

function _VH_EncodeConfiguration(data)
	local sanitized = _VH_SanitizeForJSON(data)
	if type(sanitized) ~= "table" then return nil, "configuration sanitization failed" end
	local ok, encoded = pcall(function()
		return HttpService:JSONEncode(sanitized)
	end)
	if ok and type(encoded) == "string" and encoded ~= "" then return encoded, nil end
	local fallbackOk, fallback = pcall(function()
		return _VH_EncodeJSONFallback(sanitized)
	end)
	if fallbackOk and type(fallback) == "string" and fallback ~= "" then return fallback, nil end
	return nil, "configuration JSON encoding failed"
end

function _VH_BuildConfigurationData()
	local cleanData = _VH_SanitizeForJSON(SavedConfigExtras)
	if type(cleanData) ~= "table" then cleanData = {} end
	cleanData.ConfigVersion = CONFIG_VERSION
	cleanData.HubVersion = HubVersion
	cleanData.Favorites = {}
	cleanData.AutoExecutes = {}
	cleanData.ToggleKeybind = tostring(SavedData.ToggleKeybind or "RightControl")
	local savedLanguage = type(SavedData.Settings.Language) == "string" and SavedData.Settings.Language or "English"
	if savedLanguage ~= "English" and savedLanguage ~= "Filipino" and savedLanguage ~= "Chinese" then savedLanguage = "English" end
	cleanData.Settings = {
		UIScale = math.clamp(tonumber(SavedData.Settings.UIScale) or 1, 0.8, 1.2),
		Language = savedLanguage
	}
	for k, v in pairs(SavedData.Favorites) do
		if v then cleanData.Favorites[tostring(k)] = true end
	end
	for k, v in pairs(SavedData.AutoExecutes) do
		if type(v) == "table" then
			local place = tonumber(v.PlaceId)
			local gameId = tonumber(v.GameId)
			local entry = { Name = type(v.Name) == "string" and v.Name or nil }
			if place then entry.PlaceId = place end
			if gameId then entry.GameId = gameId end
			if entry.PlaceId or entry.GameId then cleanData.AutoExecutes[tostring(k)] = entry end
		end
	end
	return cleanData
end

function SaveConfiguration()
	if type(write_file) ~= "function" then
		return false, "this executor does not expose a usable writefile() API"
	end
	if not _VH_EnsureConfigDirectory(DATA_FILE) then
		return false, "the configuration directory could not be created"
	end
	local cleanData = _VH_BuildConfigurationData()
	local result, encodeError = _VH_EncodeConfiguration(cleanData)
	if not result then return false, encodeError end
	local writeOk, writeResult = pcall(function() return write_file(DATA_FILE, result) end)
	if not writeOk or writeResult == false then
		return false, "writefile() failed for " .. tostring(DATA_FILE)
	end
	if type(read_file) == "function" then
		local verifyOk, verifyResult = pcall(function()
			local check = read_file(DATA_FILE)
			if type(check) ~= "string" or check == "" then return false end
			local decoded = HttpService:JSONDecode(check)
			return type(decoded) == "table"
		end)
		if not verifyOk or verifyResult ~= true then
			return false, "writefile() completed but the saved configuration could not be verified"
		end
	end
	return true, nil
end

function _VH_IsArrayTable(value)
	if type(value) ~= "table" then return false end
	local count = 0
	for key in pairs(value) do
		if type(key) ~= "number" then return false end
		count = count + 1
	end
	return count > 0
end

function _VH_IsValidKeyName(name)
	if type(name) ~= "string" or name == "" then return false end
	local ok, key = pcall(function() return Enum.KeyCode[name] end)
	return ok and key ~= nil
end

function _VH_BackupRawConfiguration(raw)
	if type(write_file) ~= "function" or type(raw) ~= "string" then return false end
	local ok, result = pcall(write_file, CONFIG_BACKUP_FILE, raw)
	return ok and result ~= false
end

ConfigMigrations = {
	[1] = function(data)
		if _VH_IsArrayTable(data.Favorites) then
			local map = {}
			for _, name in pairs(data.Favorites) do
				if type(name) == "string" and name ~= "" then map[name] = true end
			end
			data.Favorites = map
		end
		if _VH_IsArrayTable(data.AutoExecutes) then
			local map = {}
			for _, name in pairs(data.AutoExecutes) do
				if type(name) == "string" and name ~= "" then map[name] = true end
			end
			data.AutoExecutes = map
		end
		if type(data.AutoExecutes) == "table" then
			for key, value in pairs(data.AutoExecutes) do
				if value == true and type(key) == "string" then
					data.AutoExecutes[key] = { Name = key, PlaceId = 0, GameId = 0 }
				end
			end
		end
		if type(data.Settings) ~= "table" then data.Settings = {} end
		local settings = data.Settings
		if settings.UIScale == nil and data.UIScale ~= nil then settings.UIScale = data.UIScale end
		if settings.Language == nil and type(data.Language) == "string" then settings.Language = data.Language end
		data.UIScale = nil
		data.Language = nil
		local scale = tonumber(settings.UIScale)
		if scale and scale > 2 then settings.UIScale = scale / 100 end
	end
}

function LoadConfiguration()
	ConfigurationLoaded = false
	ConfigurationLoadError = nil
	if type(read_file) ~= "function" then
		ConfigurationLoadError = "this executor does not expose readfile()"
		return false, ConfigurationLoadError
	end
	local exists = nil
	if type(is_file) == "function" then
		local existsOk, existsResult = pcall(function() return is_file(DATA_FILE) end)
		if existsOk then exists = existsResult == true end
	end
	if exists == false then
		ConfigurationLoaded = true
		return true, nil
	end
	local readOk, raw = pcall(function() return read_file(DATA_FILE) end)
	if not readOk or type(raw) ~= "string" or raw == "" then
		if exists == nil then ConfigurationLoadError = "the configuration file could not be read" return false, ConfigurationLoadError end
		ConfigurationLoaded = true
		return true, nil
	end
	local decodeOk, result = pcall(function() return HttpService:JSONDecode(raw) end)
	if not decodeOk or type(result) ~= "table" then
		ConfigurationLoadError = "the configuration file contains invalid JSON"
		_VH_Log("warn", "configuration file contains invalid JSON")
		if _VH_BackupRawConfiguration(raw) then
			ConfigurationNotice = "Saved settings could not be read. Defaults were loaded and a backup copy was kept."
			ConfigurationLoaded = true
			return true, nil
		end
		return false, ConfigurationLoadError
	end
	local fromVersion = tonumber(result.ConfigVersion)
	if not fromVersion or fromVersion ~= fromVersion then fromVersion = 1 end
	fromVersion = math.max(1, math.floor(fromVersion))
	local migrated = fromVersion < CONFIG_VERSION
	if migrated then
		for version = fromVersion, CONFIG_VERSION - 1 do
			local migrate = ConfigMigrations[version]
			if migrate then
				local migrateOk, migrateError = pcall(migrate, result)
				if not migrateOk then _VH_Log("warn", "configuration migration " .. tostring(version) .. " failed: " .. tostring(migrateError)) end
			end
		end
	end
	SavedConfigExtras = {}
	for k, v in pairs(result) do
		if k ~= "Favorites" and k ~= "AutoExecutes" and k ~= "ToggleKeybind" and k ~= "Settings" and k ~= "ConfigVersion" and k ~= "HubVersion" then
			SavedConfigExtras[tostring(k)] = _VH_SanitizeForJSON(v)
		end
	end
	SavedData.Favorites = {}
	SavedData.AutoExecutes = {}
	if type(result.Favorites) == "table" then
		for k, v in pairs(result.Favorites) do if v then SavedData.Favorites[tostring(k)] = true end end
	end
	if type(result.AutoExecutes) == "table" then
		for k, v in pairs(result.AutoExecutes) do
			if type(k) == "string" and type(v) == "table" then
				local savedPlace = tonumber(v.PlaceId)
				local savedGame = tonumber(v.GameId)
				local savedName = type(v.Name) == "string" and v.Name or nil
				if savedPlace or savedGame then
					SavedData.AutoExecutes[tostring(k)] = { PlaceId = savedPlace, GameId = savedGame, Name = savedName }
				end
			end
		end
	end
	if _VH_IsValidKeyName(result.ToggleKeybind) then SavedData.ToggleKeybind = result.ToggleKeybind end
	if type(result.Settings) == "table" then
		if result.Settings.UIScale ~= nil then SavedData.Settings.UIScale = result.Settings.UIScale end
		if type(result.Settings.Language) == "string" then SavedData.Settings.Language = result.Settings.Language end
	end
	SavedData.Settings.UIScale = math.clamp(tonumber(SavedData.Settings.UIScale) or 1, 0.8, 1.2)
	if SavedData.Settings.Language ~= "English" and SavedData.Settings.Language ~= "Filipino" and SavedData.Settings.Language ~= "Chinese" then
		SavedData.Settings.Language = "English"
	end
	ConfigurationLoaded = true
	if migrated then
		_VH_BackupRawConfiguration(raw)
		local saveOk, saveError = SaveConfiguration()
		_VH_Log(saveOk and "info" or "warn", "configuration migrated from version " .. tostring(fromVersion) .. " to " .. tostring(CONFIG_VERSION) .. (saveOk and "" or (" but could not be saved: " .. tostring(saveError))))
	end
	return true, nil
end

LoadConfiguration()

SupportedLanguages = { "English", "Filipino", "Chinese" }
LanguageTranslations = {
	English = {
		["Changelog"] = "Changelog", ["Scripts"] = "Scripts", ["Settings"] = "Settings", ["How to Use"] = "How to Use",
		["Updates"] = "Updates", ["Scripts Catalog"] = "Scripts Catalog", ["Settings Hub"] = "Settings Hub",
		["Home"] = "Home", ["Dashboard"] = "Dashboard", ["Welcome back"] = "Welcome back", ["Current Game"] = "Current Game", ["Quick Actions"] = "Quick Actions", ["What's New"] = "What's New", ["View Changelog"] = "View Changelog", ["Browse Scripts"] = "Browse Scripts", ["Latest"] = "Latest", ["Report on Discord"] = "Report on Discord",
		["Games"] = "Games", ["Utilities"] = "Utilities", ["Search scripts, games, tags..."] = "Search scripts, games, tags...",
		["Recommended for You"] = "Recommended for You", ["Based on your current game"] = "Based on your current game",
		["Discover other games in Velox Hub"] = "Discover other games in Velox Hub", ["No other recommendations found yet"] = "No other recommendations found yet",
		["See More"] = "See More", ["Filters"] = "Filters", ["Refine your script results"] = "Refine your script results", ["Clear"] = "Clear",
		["Favorites"] = "Favorites", ["Categories"] = "Categories", ["Tags"] = "Tags", ["Status"] = "Status", ["Compatible"] = "Compatible", ["Game Only"] = "Game Only",
		["Auto Execute ON"] = "Auto Execute ON", ["Auto Execute OFF"] = "Auto Execute OFF", ["Sort Scripts"] = "Sort Scripts", ["Choose how scripts are ordered"] = "Choose how scripts are ordered",
		["Most Relevant"] = "Most Relevant", ["A-Z"] = "A-Z", ["Z-A"] = "Z-A", ["Newest"] = "Newest", ["Oldest"] = "Oldest",
		["Updated Today"] = "Updated Today", ["Updated This Week"] = "Updated This Week", ["Updated This Month"] = "Updated This Month",
		["User Preferences"] = "User Preferences", ["Toggle UI"] = "Toggle UI", ["Keybind to show or hide hub."] = "Keybind to show or hide hub.",
		["UI Scale"] = "UI Scale", ["Adjust the hub size from 80% to 120%."] = "Adjust the hub size from 80% to 120%.",
		["Language"] = "Language", ["Change the hub language."] = "Change the hub language.", ["System Actions"] = "System Actions",
		["Manual Refresh"] = "Manual Refresh", ["Choose a catalog to refresh."] = "Choose a catalog to refresh.",
		["All"] = "All",
		["Refresh Catalog"] = "Refresh Catalog", ["Refreshes both Games and Utilities catalogs."] = "Refreshes both Games and Utilities catalogs.",
		["Refresh"] = "Refresh", ["Refreshing"] = "Refreshing", ["Retry"] = "Retry", ["Unload Hub"] = "Unload Hub", ["Removes Velox Hub completely."] = "Removes Velox Hub completely.", ["Unload"] = "Unload",
		["User Data"] = "User Data", ["Clear UI Cache"] = "Clear UI Cache", ["Resets layout position."] = "Resets layout position.", ["Reset"] = "Reset",
		["No scripts currently available in catalog."] = "No scripts currently available in catalog.", ["No scripts matched your search or filters."] = "No scripts matched your search or filters.",
		["Quick Start"] = "Quick Start", ["When Something Looks Wrong"] = "When Something Looks Wrong", ["Quick Reference"] = "Quick Reference",
		["Online"] = "Online", ["Offline"] = "Offline", ["Empty"] = "Empty", ["Connecting..."] = "Connecting...", ["Data Error"] = "Data Error", ["Cached"] = "Cached", ["Copy Diagnostics"] = "Copy Diagnostics", ["Copies catalog and UI status for bug reports."] = "Copies catalog and UI status for bug reports.", ["Copy"] = "Copy", ["Catalog Error"] = "Catalog Error", ["Wrong Game"] = "Wrong Game",
		["Cancel"] = "Cancel", ["Execute"] = "Execute", ["Execute Script"] = "Execute Script", ["Script Details"] = "Script Details", ["View Details"] = "View Details", ["Close"] = "Close", ["Auto Execute"] = "Auto Execute",
	},
	Filipino = {
		["Changelog"] = "Mga Update", ["Scripts"] = "Scripts", ["Settings"] = "Mga Setting", ["How to Use"] = "Paano Gamitin",
		["Updates"] = "Mga Update", ["Scripts Catalog"] = "Script Catalog", ["Settings Hub"] = "Settings Hub",
		["Home"] = "Home", ["Dashboard"] = "Dashboard", ["Welcome back"] = "Maligayang pagbabalik", ["Current Game"] = "Kasalukuyang Laro", ["Quick Actions"] = "Mabilis na Aksyon", ["What's New"] = "Mga Bago", ["View Changelog"] = "Tingnan ang Changelog", ["Browse Scripts"] = "Mag-browse ng Scripts", ["Latest"] = "Pinakabago", ["Report on Discord"] = "Mag-ulat sa Discord",
		["Games"] = "Mga Laro", ["Utilities"] = "Utilities", ["Search scripts, games, tags..."] = "Maghanap ng scripts, laro, tags...",
		["Recommended for You"] = "Inirerekomenda Para sa Iyo", ["Based on your current game"] = "Batay sa kasalukuyan mong laro",
		["Discover other games in Velox Hub"] = "Tumuklas ng iba pang laro sa Velox Hub", ["No other recommendations found yet"] = "Wala pang ibang rekomendasyon",
		["See More"] = "Tingnan Pa", ["Filters"] = "Mga Filter", ["Refine your script results"] = "Ayusin ang resulta ng scripts", ["Clear"] = "I-clear",
		["Favorites"] = "Mga Paborito", ["Categories"] = "Mga Kategorya", ["Tags"] = "Mga Tag", ["Status"] = "Status", ["Compatible"] = "Compatible", ["Game Only"] = "Laro Lamang",
		["Auto Execute ON"] = "Auto Execute NAKA-ON", ["Auto Execute OFF"] = "Auto Execute NAKA-OFF", ["Sort Scripts"] = "Ayusin ang Scripts", ["Choose how scripts are ordered"] = "Piliin kung paano aayusin ang scripts",
		["Most Relevant"] = "Pinakaangkop", ["A-Z"] = "A-Z", ["Z-A"] = "Z-A", ["Newest"] = "Pinakabago", ["Oldest"] = "Pinakaluma",
		["Updated Today"] = "Na-update Ngayon", ["Updated This Week"] = "Na-update Ngayong Linggo", ["Updated This Month"] = "Na-update Ngayong Buwan",
		["User Preferences"] = "Mga Kagustuhan", ["Toggle UI"] = "I-toggle ang UI", ["Keybind to show or hide hub."] = "Keybind para ipakita o itago ang hub.",
		["UI Scale"] = "Laki ng UI", ["Adjust the hub size from 80% to 120%."] = "Ayusin ang laki ng hub mula 80% hanggang 120%.",
		["Language"] = "Wika", ["Change the hub language."] = "Palitan ang wika ng hub.", ["System Actions"] = "Mga System Action",
		["Manual Refresh"] = "Manual Refresh", ["Choose a catalog to refresh."] = "Pumili ng catalog na ire-refresh.",
		["All"] = "Lahat",
		["Refresh Catalog"] = "I-refresh ang Catalog", ["Refreshes both Games and Utilities catalogs."] = "Ire-refresh ang Games at Utilities catalog.",
		["Refresh"] = "Refresh", ["Refreshing"] = "Nire-refresh", ["Retry"] = "Ulitin", ["Unload Hub"] = "Alisin ang Hub", ["Removes Velox Hub completely."] = "Tuluyang aalisin ang Velox Hub.", ["Unload"] = "Alisin",
		["User Data"] = "User Data", ["Clear UI Cache"] = "I-clear ang UI Cache", ["Resets layout position."] = "Ire-reset ang posisyon ng layout.", ["Reset"] = "I-reset",
		["No scripts currently available in catalog."] = "Walang available na scripts sa catalog.", ["No scripts matched your search or filters."] = "Walang script na tumugma sa paghahanap o filter.",
		["Quick Start"] = "Mabilis na Simula", ["When Something Looks Wrong"] = "Kapag May Mukhang Mali", ["Quick Reference"] = "Mabilis na Gabay",
		["Online"] = "Online", ["Offline"] = "Offline", ["Empty"] = "Walang laman", ["Connecting..."] = "Kumokonekta...", ["Data Error"] = "Data Error", ["Cached"] = "Naka-cache", ["Copy Diagnostics"] = "Kopyahin ang Diagnostics", ["Copies catalog and UI status for bug reports."] = "Kinokopya ang status ng catalog at UI para sa bug report.", ["Copy"] = "Kopyahin", ["Catalog Error"] = "Catalog Error", ["Wrong Game"] = "Maling Laro",
		["Cancel"] = "Kanselahin", ["Execute"] = "I-execute", ["Execute Script"] = "I-execute ang Script", ["Script Details"] = "Detalye ng Script", ["View Details"] = "Tingnan ang Detalye", ["Close"] = "Isara", ["Auto Execute"] = "Auto Execute",
	},
	Chinese = {
		["Changelog"] = "更新日志", ["Scripts"] = "脚本", ["Settings"] = "设置", ["How to Use"] = "使用方法",
		["Updates"] = "更新", ["Scripts Catalog"] = "脚本目录", ["Settings Hub"] = "设置中心",
		["Home"] = "首页", ["Dashboard"] = "仪表盘", ["Welcome back"] = "欢迎回来", ["Current Game"] = "当前游戏", ["Quick Actions"] = "快捷操作", ["What's New"] = "最新动态", ["View Changelog"] = "查看更新日志", ["Browse Scripts"] = "浏览脚本", ["Latest"] = "最新", ["Report on Discord"] = "在 Discord 反馈",
		["Games"] = "游戏", ["Utilities"] = "工具", ["Search scripts, games, tags..."] = "搜索脚本、游戏、标签...",
		["Recommended for You"] = "为你推荐", ["Based on your current game"] = "根据你当前的游戏",
		["Discover other games in Velox Hub"] = "发现 Velox Hub 中的其他游戏", ["No other recommendations found yet"] = "暂时没有其他推荐",
		["See More"] = "查看更多", ["Filters"] = "筛选", ["Refine your script results"] = "筛选脚本结果", ["Clear"] = "清除",
		["Favorites"] = "收藏", ["Categories"] = "分类", ["Tags"] = "标签", ["Status"] = "状态", ["Compatible"] = "兼容", ["Game Only"] = "仅游戏",
		["Auto Execute ON"] = "自动执行 开启", ["Auto Execute OFF"] = "自动执行 关闭", ["Sort Scripts"] = "排序脚本", ["Choose how scripts are ordered"] = "选择脚本排序方式",
		["Most Relevant"] = "最相关", ["A-Z"] = "A-Z", ["Z-A"] = "Z-A", ["Newest"] = "最新", ["Oldest"] = "最旧",
		["Updated Today"] = "今天更新", ["Updated This Week"] = "本周更新", ["Updated This Month"] = "本月更新",
		["User Preferences"] = "用户偏好", ["Toggle UI"] = "切换界面", ["Keybind to show or hide hub."] = "用于显示或隐藏中心的快捷键。",
		["UI Scale"] = "界面缩放", ["Adjust the hub size from 80% to 120%."] = "将中心大小调整为 80% 到 120%。",
		["Language"] = "语言", ["Change the hub language."] = "更改中心语言。", ["System Actions"] = "系统操作",
		["Manual Refresh"] = "手动刷新", ["Choose a catalog to refresh."] = "选择要刷新的目录。",
		["All"] = "全部",
		["Refresh Catalog"] = "刷新目录", ["Refreshes both Games and Utilities catalogs."] = "刷新游戏和工具目录。",
		["Refresh"] = "刷新", ["Refreshing"] = "刷新中", ["Retry"] = "重试", ["Unload Hub"] = "卸载中心", ["Removes Velox Hub completely."] = "完全移除 Velox Hub。", ["Unload"] = "卸载",
		["User Data"] = "用户数据", ["Clear UI Cache"] = "清除界面缓存", ["Resets layout position."] = "重置布局位置。", ["Reset"] = "重置",
		["No scripts currently available in catalog."] = "目录中目前没有可用脚本。", ["No scripts matched your search or filters."] = "没有符合搜索或筛选条件的脚本。",
		["Quick Start"] = "快速开始", ["When Something Looks Wrong"] = "出现问题时", ["Quick Reference"] = "快速参考",
		["Online"] = "在线", ["Offline"] = "离线", ["Empty"] = "空", ["Connecting..."] = "连接中...", ["Data Error"] = "数据错误", ["Cached"] = "已缓存", ["Copy Diagnostics"] = "复制诊断信息", ["Copies catalog and UI status for bug reports."] = "复制目录和界面状态，用于问题反馈。", ["Copy"] = "复制", ["Catalog Error"] = "目录错误", ["Wrong Game"] = "游戏不匹配",
		["Cancel"] = "取消", ["Execute"] = "执行", ["Execute Script"] = "执行脚本", ["Script Details"] = "脚本详情", ["View Details"] = "查看详情", ["Close"] = "关闭", ["Auto Execute"] = "自动执行",
	}
}
CurrentLanguage = SavedData.Settings.Language or "English"
if not LanguageTranslations[CurrentLanguage] then CurrentLanguage = "English" end
function L(key)
	local lang = LanguageTranslations[CurrentLanguage] or LanguageTranslations.English
	return (lang and lang[key]) or (LanguageTranslations.English and LanguageTranslations.English[key]) or tostring(key)
end
function _VH_ApplyTranslations(root)
	if not root then return end
	local objects = { root }
	for _, obj in ipairs(root:GetDescendants()) do objects[#objects + 1] = obj end
	for _, obj in ipairs(objects) do
		if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
			local key = obj:GetAttribute("VeloxTranslationKey")
			if type(key) ~= "string" or key == "" then
				local currentText = obj.Text
				if type(currentText) == "string" and LanguageTranslations.English[currentText] then
					key = currentText
					obj:SetAttribute("VeloxTranslationKey", key)
				end
			end
			if type(key) == "string" and key ~= "" and LanguageTranslations.English[key] then
				obj.Text = L(key)
			end
			local placeholder = obj:IsA("TextBox") and obj.PlaceholderText or nil
			if type(placeholder) == "string" and LanguageTranslations.English[placeholder] then
				obj:SetAttribute("VeloxPlaceholderTranslationKey", placeholder)
				obj.PlaceholderText = L(placeholder)
			elseif obj:IsA("TextBox") then
				local placeholderKey = obj:GetAttribute("VeloxPlaceholderTranslationKey")
				if type(placeholderKey) == "string" and LanguageTranslations.English[placeholderKey] then obj.PlaceholderText = L(placeholderKey) end
			end
		end
	end
end
function GetLocalizedTabName(name)
	return L(name)
end
function GetLocalizedSectionHeader(name)
	local map = { Home = "Dashboard", Changelog = "Updates", Scripts = "Scripts Catalog", Settings = "Settings Hub", ["How to Use"] = "How to Use" }
	return L(map[name] or name)
end

function _VH_UniversalHttpGetRaw(url)
	if type(url) ~= "string" or url == "" then return nil, nil, "invalid url" end
	if type(exec_request) == "function" then
		local reqSuccess, reqResult = pcall(function() return exec_request({Url = url, Method = "GET"}) end)
		if not reqSuccess or not reqResult then
			reqSuccess, reqResult = pcall(function() return exec_request({url = url, method = "GET"}) end)
		end
		if reqSuccess and reqResult then
			local body = type(reqResult) == "table" and (reqResult.Body or reqResult.body or reqResult.ResponseBody or reqResult.Response or reqResult.response) or (type(reqResult) == "string" and reqResult or nil)
			local status = type(reqResult) == "table" and tonumber(reqResult.StatusCode or reqResult.Status or reqResult.status_code or reqResult.Code) or 200
			if status == nil and body then status = 200 end
			if body and tostring(body) ~= "" then
				if status and status >= 200 and status < 300 then return tostring(body), status, nil end
				return nil, status, "http " .. tostring(status or 0)
			end
		end
	end
	if type(httpget) == "function" then
		local success, result = pcall(httpget, url)
		if success and type(result) == "string" and result ~= "" then return result, 200, nil end
	end
	local success, result = pcall(function() return game:HttpGet(url) end)
	if success and type(result) == "string" and result ~= "" then return result, 200, nil end
	success, result = pcall(function() return game:HttpGetAsync(url) end)
	if success and type(result) == "string" and result ~= "" then return result, 200, nil end
	if HttpService and type(HttpService.GetAsync) == "function" then
		success, result = pcall(function() return HttpService:GetAsync(url, true) end)
		if success and type(result) == "string" and result ~= "" then return result, 200, nil end
	end
	return nil, nil, "request failed"
end
function UniversalHttpGet(url, cancelCheck)
	if type(url) ~= "string" or url == "" then return nil, nil, "invalid url" end
	local function requestCancelled()
		if isDestroying then return true end
		if type(cancelCheck) == "function" then
			local ok, cancelled = pcall(cancelCheck)
			if ok and cancelled == true then return true end
		end
		return false
	end
	local limit = math.max(1, tonumber(NETWORK_REQUEST_LIMIT) or 2)
	local queueDeadline = os.clock() + 5
	while NetworkRequestActive >= limit and not requestCancelled() and os.clock() < queueDeadline do
		task.wait(0.05)
	end
	if requestCancelled() then return nil, nil, "request cancelled before start" end
	if NetworkRequestActive >= limit then
		NetworkDiagnostics.Rejected = (NetworkDiagnostics.Rejected or 0) + 1
		return nil, nil, "request queue is full"
	end
	NetworkRequestActive = NetworkRequestActive + 1
	NetworkDiagnostics.Total = (NetworkDiagnostics.Total or 0) + 1
	local startedAt = os.clock()
	local ok, body, status, err = pcall(_VH_UniversalHttpGetRaw, url)
	NetworkRequestActive = math.max(0, NetworkRequestActive - 1)
	NetworkDiagnostics.LastRequestSeconds = os.clock() - startedAt
	if not ok then
		NetworkDiagnostics.Failed = (NetworkDiagnostics.Failed or 0) + 1
		return nil, nil, tostring(body or "request failed")
	end
	if type(body) ~= "string" or body == "" then
		NetworkDiagnostics.Failed = (NetworkDiagnostics.Failed or 0) + 1
		return nil, status, err or "request returned an empty response"
	end
	return body, status, nil
end
function AddCacheBuster(url)
	if type(url) ~= "string" or url == "" then return url end
	local separator = string.find(url, "?", 1, true) and "&" or "?"
	local nonce = tostring(os.time()) .. "_" .. tostring(math.random(100000, 999999))
	return url .. separator .. "velox_cache=" .. nonce
end
function _VH_HttpGetWithTimeout(url, timeoutSeconds)
	local timeout = math.max(1, math.min(15, tonumber(timeoutSeconds) or 8))
	local finished, response, status, requestError = false, nil, nil, nil
	local callerTimedOut = false
	local spawnOk, thread = pcall(function()
		return _VH_TrackTask(function()
			local ok, body, code, err = pcall(UniversalHttpGet, url, function() return callerTimedOut end)
			if ok then
				response, status, requestError = body, code, err
			else
				requestError = tostring(body or "request failed")
			end
			finished = true
		end, "network request")
	end)
	if not spawnOk or type(thread) ~= "thread" then return nil, nil, "request could not start: " .. tostring(thread) end
	local deadline = os.clock() + timeout
	while not finished and os.clock() < deadline do task.wait(0.05) end
	if not finished then
		callerTimedOut = true
		NetworkDiagnostics.Timeouts = (NetworkDiagnostics.Timeouts or 0) + 1
		return nil, nil, "request timed out"
	end
	if type(response) == "string" and response ~= "" then return response, status, nil end
	return nil, status, requestError or "request failed"
end
function FetchWithRetry(url, retries, cacheBust, timeoutSeconds)
	retries = math.max(1, math.min(4, math.floor(tonumber(retries) or 3)))
	local lastStatus, lastError = nil, nil
	for i = 1, retries do
		if i > 1 then NetworkDiagnostics.Retries = (NetworkDiagnostics.Retries or 0) + 1 end
		local requestUrl = cacheBust and AddCacheBuster(url) or url
		local response, status, err = _VH_HttpGetWithTimeout(requestUrl, timeoutSeconds or 8)
		lastStatus, lastError = status, err
		if response and type(response) == "string" and #response > 0 then
			return response, status, nil
		end
		if i < retries then task.wait(math.min(math.pow(2, i - 1), 2)) end
	end
	return nil, lastStatus, lastError
end
TagTypeConfig = {
	UPDATED = {
		Priority = 5,
		BadgeColor = Theme.Success,
		CardColor = Theme.Card,
		HoverColor = Theme.CardHover,
		StrokeColor = Theme.Stroke
	},
	HOT = {
		Priority = 4,
		BadgeColor = Theme.Error,
		CardColor = Theme.Card,
		HoverColor = Theme.CardHover,
		StrokeColor = Theme.Stroke
	},
	NEW = {
		Priority = 3,
		BadgeColor = Theme.Info,
		CardColor = Theme.Card,
		HoverColor = Theme.CardHover,
		StrokeColor = Theme.Stroke
	},
	FEATURED = {
		Priority = 2,
		BadgeColor = Theme.System,
		CardColor = Theme.Card,
		HoverColor = Theme.CardHover,
		StrokeColor = Theme.Stroke
	},
	NONE = {
		Priority = 1,
		BadgeColor = _VH_RGB(100, 106, 140),
		CardColor = Theme.Card,
		HoverColor = Theme.CardHover,
		StrokeColor = Theme.Stroke
	}
}
function NormalizeTagType(value)
	if type(value) ~= "string" then return "NONE" end
	local normalized = string.upper(string.gsub(value, "^%s*(.-)%s*$", "%1"))
	if TagTypeConfig[normalized] then return normalized end
	return "NONE"
end

RecommendationStopWords = {
	["the"] = true, ["and"] = true, ["for"] = true, ["with"] = true, ["from"] = true, ["this"] = true, ["that"] = true, ["your"] = true, ["you"] = true, ["are"] = true,
	["can"] = true, ["into"] = true, ["more"] = true, ["script"] = true, ["scripts"] = true, ["roblox"] = true, ["game"] = true, ["games"] = true, ["play"] = true,
	["playing"] = true, ["player"] = true, ["players"] = true, ["auto"] = true, ["beta"] = true, ["currently"] = true, ["features"] = true, ["feature"] = true,
	["use"] = true, ["using"] = true, ["while"] = true, ["through"] = true, ["convenient"] = true, ["progress"] = true
}
RecommendationTopicKeywords = {
	combat = {"murder", "mystery", "rivals", "arsenal", "shooter", "shooting", "gun", "pvp", "combat", "sword", "katana", "hunter", "fight", "battle", "enemy"},
	eggs = {"egg", "eggs", "hatch", "hatching", "steal an egg", "lucky egg"},
	brainrot = {"brainrot", "brainrots"},
	anime = {"anime"},
	rng = {"rng", "luck", "lucky", "dice", "roll", "random"},
	obby = {"obby", "escape", "wall hop", "moonwalk", "keyboard escape", "backflip", "bottle flip", "web swing", "high jump", "jump crunch", "jump for"},
	speed = {"speed", "fast", "run", "running", "moonwalk", "high jump", "jump"},
	farming = {"farm", "farming", "grow", "garden", "collect", "collection", "bucket", "chicken farm", "tree", "axe", "pickaxe"},
	clicker = {"click", "clicker", "tap", "money", "followers", "per click", "per jump"},
	soccer = {"soccer", "football", "player squad", "squad"},
	tycoon = {"tycoon", "city", "build a", "building", "base", "party"},
	asmr = {"asmr"},
	paint = {"paint", "painting", "seek"},
	animals = {"animal", "animals", "chicken", "dino", "dinosaur", "crab", "fish"},
	crafting = {"craft", "crafting", "unbox", "loot", "card"}
}
RecommendationDataCache = setmetatable({}, {__mode = "k"})
RecommendationTagFingerprintCache = setmetatable({}, {__mode = "k"})

function _VH_RecommendationListFingerprint(value)
	if type(value) == "table" then
		local cached = RecommendationTagFingerprintCache[value]
		if cached then return cached end
		local list = {}
		for index, item in ipairs(value) do list[index] = item end
		table.sort(list)
		local fingerprint = table.concat(list, "|")
		RecommendationTagFingerprintCache[value] = fingerprint
		return fingerprint
	end
	local list = _VH_NormalizeRecommendationList(value)
	table.sort(list)
	return table.concat(list, "|")
end

function _VH_NormalizeRecommendationList(value)
	local list = {}
	local seen = {}
	local function add(v)
		if type(v) ~= "string" then return end
		local cleaned = string.lower(string.gsub(v, "^%s*(.-)%s*$", "%1"))
		if cleaned == "" or seen[cleaned] then return end
		seen[cleaned] = true
		list[#list + 1] = cleaned
	end
	if type(value) == "string" then
		for item in string.gmatch(value, "[^,;|]+") do add(item) end
	elseif type(value) == "table" then
		for _, item in ipairs(value) do add(item) end
	end
	return list
end

function _VH_GetRecommendationTokenSet(data)
	if type(data) ~= "table" then return {} end
	local cached = RecommendationDataCache[data]
	if cached and cached.Tokens then return cached.Tokens end
	local set = {}
	local function addText(value)
		if type(value) ~= "string" then return end
		value = string.gsub(string.lower(value), "[^%w%s]", " ")
		for word in string.gmatch(value, "%S+") do
			if #word >= 3 and not RecommendationStopWords[word] then set[word] = true end
		end
	end
	addText(data.Name)
	addText(data.Description)
	addText(data.Category)
	addText(data.Author)
	addText(data.TagType)
	if type(data.Tags) == "table" then
		for _, tag in ipairs(data.Tags) do addText(tag) end
	elseif type(data.Tags) == "string" then
		addText(data.Tags)
	end
	cached = cached or {}
	cached.Tokens = set
	RecommendationDataCache[data] = cached
	return set
end

function _VH_GetRecommendationTopicSet(data)
	if type(data) ~= "table" then return {} end
	local cached = RecommendationDataCache[data]
	if cached and cached.Topics then return cached.Topics end
	local topics = {}
	local textParts = {}
	local function add(value)
		if type(value) == "string" and value ~= "" then textParts[#textParts + 1] = string.lower(value) end
	end
	add(data.Name)
	add(data.Description)
	add(data.Category)
	add(data.Author)
	if type(data.Tags) == "table" then
		for _, tag in ipairs(data.Tags) do add(tag) end
	elseif type(data.Tags) == "string" then
		add(data.Tags)
	end
	local textValue = table.concat(textParts, " ")
	for topic, keywords in pairs(RecommendationTopicKeywords) do
		for _, keyword in ipairs(keywords) do
			if string.find(textValue, keyword, 1, true) then
				topics[topic] = true
				break
			end
		end
	end
	cached = cached or {}
	cached.Topics = topics
	RecommendationDataCache[data] = cached
	return topics
end

function _VH_CountTopicOverlap(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return 0 end
	local count = 0
	for topic in pairs(a) do
		if b[topic] then count = count + 1 end
	end
	return count
end

function _VH_CountTokenOverlap(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return 0 end
	local count = 0
	for token in pairs(a) do
		if b[token] then count = count + 1 end
	end
	return count
end

function _VH_GetRecommendationContext(entries)
	local currentSet = {}
	local favoriteSet = {}
	local currentCategories = {}
	local currentTags = {}
	local currentTopics = {}
	local favoriteTopics = {}
	local favoriteEntries = {}
	local currentCount = 0
	for _, entry in ipairs(entries or {}) do
		local data = entry and entry.Data or entry
		if type(data) == "table" then
			local placeId = tonumber(data.PlaceId) or 0
			local tokens = _VH_GetRecommendationTokenSet(data)
			local topics = _VH_GetRecommendationTopicSet(data)
			if placeId ~= 0 and placeId == PlaceId then
				currentCount = currentCount + 1
				for token in pairs(tokens) do currentSet[token] = true end
				for topic in pairs(topics) do currentTopics[topic] = true end
				local category = type(data.Category) == "string" and string.lower(string.gsub(data.Category, "^%s*(.-)%s*$", "%1")) or ""
				if category ~= "" then currentCategories[category] = true end
				for _, tag in ipairs(_VH_NormalizeRecommendationList(data.Tags)) do currentTags[tag] = true end
			end
			local id = tostring(data.Id or StableScriptId(data) or "")
			if id ~= "" and SavedData.Favorites[id] then
				favoriteEntries[#favoriteEntries + 1] = { Id = id, Tokens = tokens, Topics = topics }
			end
		end
	end
	table.sort(favoriteEntries, function(a, b) return a.Id < b.Id end)
	local favoriteLimit = math.min(#favoriteEntries, FavoriteRecommendationLimit)
	for index = 1, favoriteLimit do
		local favorite = favoriteEntries[index]
		for token in pairs(favorite.Tokens) do favoriteSet[token] = true end
		for topic in pairs(favorite.Topics) do favoriteTopics[topic] = true end
	end
	return currentSet, favoriteSet, currentCategories, currentTags, currentTopics, favoriteTopics, currentCount
end
function GetOrCreateCardStroke(card)
	if not card or not card:IsA("GuiObject") then return nil end
	local stroke = card:FindFirstChild("TagTypeStroke")
	if stroke and stroke:IsA("UIStroke") then return stroke end
	if stroke then pcall(function() stroke:Destroy() end) end
	stroke = Instance.new("UIStroke")
	stroke.Name = "TagTypeStroke"
	stroke.Parent = card
	return stroke
end
function ApplyTagBorder(card, tagType, stroke)
	if not card or not card.Parent then return end
	stroke = stroke or GetOrCreateCardStroke(card)
	if not stroke or not stroke.Parent then return end
	local normalized = NormalizeTagType(tagType)
	local config = TagTypeConfig[normalized] or TagTypeConfig.NONE
	stroke.Color = config.StrokeColor
	stroke.Transparency = 0.45
	stroke.Thickness = 1
	stroke.Enabled = true
end
function GetSafeTimestamp(value)
	local timestamp = tonumber(value)
	if type(timestamp) ~= "number" or timestamp ~= timestamp then return 0 end
	return timestamp
end
function GetRelativeTime(timestamp)
	local value = tonumber(timestamp)
	if type(value) ~= "number" or value ~= value then return "Now" end
	local diff = os.time() - value
	if diff <= 0 or diff < 60 then return "Now" end
	local minutes = math.floor(diff / 60)
	if minutes < 60 then return tostring(minutes) .. "m ago" end
	local hours = math.floor(diff / 3600)
	if hours < 24 then return tostring(hours) .. "h ago" end
	local days = math.floor(diff / 86400)
	if days == 1 then return "1d ago" end
	if days < 7 then return tostring(days) .. "d ago" end
	local weeks = math.floor(days / 7)
	if weeks < 4 then return tostring(weeks) .. "w ago" end
	local months = math.floor(days / 30.44)
	if months < 12 then return tostring(months) .. "mo ago" end
	local years = math.floor(days / 365.25)
	return tostring(years) .. "y ago"
end
function FormatLastUpdatedLabel(value)
	local compact = nil
	if type(value) == "number" or tonumber(value) then
		compact = GetRelativeTime(value)
	else
		local text = tostring(value or "")
		text = string.gsub(text, "^%s*[Uu]pdated%s+", "")
		text = string.gsub(text, "^%s*(.-)%s*$", "%1")
		local n = string.match(text, "^(%d+)%s+minutes?%s+ago$")
		if n then compact = n .. "m ago" end
		if not compact then
			n = string.match(text, "^(%d+)%s+hours?%s+ago$")
			if n then compact = n .. "h ago" end
		end
		if not compact then
			n = string.match(text, "^(%d+)%s+days?%s+ago$")
			if n then compact = n .. "d ago" end
		end
		if not compact then
			n = string.match(text, "^(%d+)%s+weeks?%s+ago$")
			if n then compact = n .. "w ago" end
		end
		if not compact then
			n = string.match(text, "^(%d+)%s+months?%s+ago$")
			if n then compact = n .. "mo ago" end
		end
		if not compact then
			n = string.match(text, "^(%d+)%s+years?%s+ago$")
			if n then compact = n .. "y ago" end
		end
		if not compact and (text == "Now" or text == "now") then compact = "Now" end
		if not compact then
			local compactMatch = string.match(text, "^(%d+[mhdw])%s+ago$") or string.match(text, "^(%d+mo)%s+ago$") or string.match(text, "^(%d+y)%s+ago$")
			if compactMatch then compact = compactMatch .. " ago" end
		end
	end
	compact = compact or "Now"
	if compact == "Now" then return "Updated Now" end
	local amount, shortUnit = string.match(compact, "^(%d+)(%a+)%s+ago$")
	local unitNames = { m = "Minute", h = "Hour", d = "Day", w = "Week", mo = "Month", y = "Year" }
	local unitName = amount and unitNames[shortUnit]
	if unitName then
		if tonumber(amount) ~= 1 then unitName = unitName .. "s" end
		return "Updated " .. amount .. " " .. unitName .. " Ago"
	end
	return "Updated " .. compact
end
function GetSecureParent()
	local huiSuccess, huiTarget = pcall(gethui)
	if huiSuccess and huiTarget and typeof(huiTarget) == "Instance" then return huiTarget end
	local coreTarget = CoreGui
	if coreTarget then
		local testAccess = pcall(function()
			local temp = Instance.new("Folder")
			temp.Parent = coreTarget
			temp:Destroy()
		end)
		if testAccess then return coreTarget end
	end
	if LocalPlayer then
		local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if playerGui then return playerGui end
	end
	return nil
end
TargetParent = GetSecureParent()
if not TargetParent then return end
do
	local parents, seenParents = {}, {}
	local function AddCleanupParent(parent)
		if parent and typeof(parent) == "Instance" and not seenParents[parent] then
			seenParents[parent] = true
			parents[#parents + 1] = parent
		end
	end
	AddCleanupParent(TargetParent)
	AddCleanupParent(CoreGui)
	if LocalPlayer then AddCleanupParent(LocalPlayer:FindFirstChildOfClass("PlayerGui")) end
	if type(gethui) == "function" then
		local ok, parent = pcall(gethui)
		if ok then AddCleanupParent(parent) end
	end
	for _, parent in ipairs(parents) do
		for _, child in ipairs(parent:GetChildren()) do
			if child:IsA("ScreenGui") and (child.Name == "VeloxHub_Main" or child:GetAttribute("VeloxHubManaged") == true) then
				pcall(function() child:Destroy() end)
			end
		end
	end
end
ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = _VH_GenerateUniqueGuiName(TargetParent, 20)
ScreenGui:SetAttribute("VeloxHubManaged", true)
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 100
ScreenGui.Parent = TargetParent

TextObjectClasses = { TextLabel = true, TextButton = true, TextBox = true }
function _VH_NormalizeTextStroke(stroke)
	if not stroke or not stroke.Parent then return end
	local parentClass = stroke.Parent.ClassName
	if not TextObjectClasses[parentClass] then return end
	if stroke.ApplyStrokeMode ~= Enum.ApplyStrokeMode.Contextual then return end
	if parentClass == "TextButton" then
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	else
		stroke:Destroy()
	end
end
function _VH_DisableTextOutline(object)
	if not object then return end
	local className = object.ClassName
	if TextObjectClasses[className] then
		object.TextStrokeTransparency = 1
	elseif className == "UIStroke" then
		_VH_NormalizeTextStroke(object)
	end
end
function _VH_ClearTextOutlines(root)
	if not root then return end
	_VH_DisableTextOutline(root)
	for _, object in ipairs(root:GetDescendants()) do
		_VH_DisableTextOutline(object)
	end
end
_VH_ClearTextOutlines(ScreenGui)
StrokeNormalizeQueue = {}
StrokeNormalizeScheduled = false
function _VH_FlushStrokeQueue()
	StrokeNormalizeScheduled = false
	local queue = StrokeNormalizeQueue
	StrokeNormalizeQueue = {}
	for index = 1, #queue do _VH_NormalizeTextStroke(queue[index]) end
end
_VH_RegConn(ScreenGui.DescendantAdded:Connect(function(object)
	if object.ClassName == "UIStroke" then
		StrokeNormalizeQueue[#StrokeNormalizeQueue + 1] = object
		if not StrokeNormalizeScheduled then
			StrokeNormalizeScheduled = true
			task.defer(_VH_FlushStrokeQueue)
		end
	else
		_VH_DisableTextOutline(object)
	end
end))
pcall(function() protectgui(ScreenGui) end)
GlobalEnv[_G_Identifier] = function()
	_VH_CleanUpMemory()
	if ScreenGui and ScreenGui.Parent then pcall(function() ScreenGui:Destroy() end) end
end
function _VH_ToGuiSpace(point)
	if not OriginProbe or not OriginProbe.Parent then
		OriginProbe = Instance.new("Frame")
		OriginProbe.Name = "OriginProbe"
		OriginProbe.Size = UDim2.new(0, 0, 0, 0)
		OriginProbe.BackgroundTransparency = 1
		OriginProbe.BorderSizePixel = 0
		OriginProbe.Active = false
		OriginProbe.Parent = ScreenGui
	end
	return point - OriginProbe.AbsolutePosition
end

function GetPanelSize()
	local camera = workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
	local fit = math.clamp(tonumber(PanelUIScale and PanelUIScale.Scale or SavedData.Settings.UIScale) or 1, 1, 1.2)
	local maxWidth = IsMobile and 600 or 1120
	local maxHeight = IsMobile and 360 or 580
	local width = math.max(180, math.min(maxWidth, (viewport.X - 12) / fit))
	local height = math.max(220, math.min(maxHeight, (viewport.Y - 12) / fit))
	return UDim2.fromOffset(width, height)
end
HoverTweens = setmetatable({}, { __mode = "k" })
function _VH_CancelHoverTween(obj)
	local old = HoverTweens[obj]
	if old then
		HoverTweens[obj] = nil
		pcall(function() old:Cancel(); old:Destroy() end)
	end
end
function _VH_HoverTween(obj, props)
	if not obj or not obj.Parent or isDestroying then return end
	_VH_CancelHoverTween(obj)
	local ok, tween = pcall(function()
		return TweenService:Create(obj, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	end)
	if ok and tween then
		HoverTweens[obj] = tween
		local completedConnection
		completedConnection = tween.Completed:Connect(function()
			if completedConnection then pcall(function() completedConnection:Disconnect() end) end
			if HoverTweens[obj] == tween then HoverTweens[obj] = nil end
			pcall(function() tween:Destroy() end)
		end)
		local playOk = pcall(function() tween:Play() end)
		if not playOk then
			if completedConnection then pcall(function() completedConnection:Disconnect() end) end
			if HoverTweens[obj] == tween then HoverTweens[obj] = nil end
			pcall(function() tween:Destroy() end)
		end
	end
end
function ApplyInteractiveAnimations(gui, originalColor, hoverColor, clickColor, strokeObj, originalStroke, hoverStroke, connectionRegistry)
	if not gui:IsA("GuiObject") then return end
	connectionRegistry = connectionRegistry or VeloxConnections
	InteractiveElements[gui] = {BaseColor = originalColor, BaseStroke = originalStroke, StrokeObj = strokeObj}
	local function RegInteractive(connection)
		if type(connectionRegistry) == "table" then
			connectionRegistry[#connectionRegistry + 1] = connection
			return connection
		end
		return _VH_RegConn(connection)
	end
	if not IsMobile and (originalColor and hoverColor or strokeObj and hoverStroke) then
		RegInteractive(gui.MouseEnter:Connect(function()
			if isDestroying or isTransitioning then return end
			if originalColor and hoverColor then _VH_HoverTween(gui, { BackgroundColor3 = hoverColor }) end
			if strokeObj and hoverStroke then _VH_HoverTween(strokeObj, { Color = hoverStroke }) end
		end))
		RegInteractive(gui.MouseLeave:Connect(function()
			if isDestroying or isTransitioning then return end
			if originalColor then _VH_HoverTween(gui, { BackgroundColor3 = originalColor }) end
			if strokeObj and originalStroke then _VH_HoverTween(strokeObj, { Color = originalStroke }) end
		end))
	end
	if clickColor and gui:IsA("GuiButton") then
		RegInteractive(gui.Activated:Connect(function()
			if isDestroying or isTransitioning then return end
			_VH_CancelHoverTween(gui)
			gui.BackgroundColor3 = clickColor
			task.delay(0.08, function()
				if isDestroying or not gui.Parent then return end
				if not IsMobile and hoverColor then
					_VH_HoverTween(gui, { BackgroundColor3 = hoverColor })
				elseif originalColor then
					_VH_HoverTween(gui, { BackgroundColor3 = originalColor })
				end
			end)
		end))
	end
end
_VH_RegConn(UserInputService.WindowFocusReleased:Connect(function()
	if isDestroying then return end
	for element, data in pairs(InteractiveElements) do
		if element and element.Parent then
			if data.BaseColor then pcall(function() element.BackgroundColor3 = data.BaseColor end) end
			if data.StrokeObj and data.BaseStroke then pcall(function() data.StrokeObj.Color = data.BaseStroke end) end
		end
	end
end))
FloatingBtn = Instance.new("ImageButton", ScreenGui)
FloatingBtn.Name = "VeloxHub_Float"
FloatingBtn.AnchorPoint = Vector2.new(0.5, 0.5)
FloatingBtn.Position = UDim2.new(0.5, 0, 0, 42.5)
FloatingBtn.Size = UDim2.new(0, 45, 0, 45)
FloatingBtn.BackgroundColor3 = Theme.BackgroundMain
FloatingBtn.Image = "rbxassetid://124635602201411"
FloatingBtn.ScaleType = Enum.ScaleType.Fit
FloatingBtn.Visible = false
FloatingBtn.ZIndex = 100
FloatingBtn.Active = true
FloatingBtn.AutoButtonColor = false
FloatPadding = Instance.new("UIPadding", FloatingBtn)
FloatPadding.PaddingLeft = UDim.new(0, 6); FloatPadding.PaddingRight = UDim.new(0, 6)
FloatPadding.PaddingTop = UDim.new(0, 6); FloatPadding.PaddingBottom = UDim.new(0, 6)
Instance.new("UICorner", FloatingBtn).CornerRadius = UDim.new(1, 0)
FloatStroke = Instance.new("UIStroke", FloatingBtn)
FloatStroke.Color = Theme.Accent; FloatStroke.Thickness = 2

floatStart, floatPos = nil, nil
_VH_RegConn(FloatingBtn.InputBegan:Connect(function(input)
	if (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) and not activeFloatDragInput then
		activeFloatDragInput = input
		floatStart = input.Position
		floatPos = FloatingBtn.Position
		if floatDragConnection then _VH_UnregConn(floatDragConnection); floatDragConnection = nil end
		floatDragConnection = _VH_RegConn(UserInputService.InputChanged:Connect(function(moveInput)
			if isDestroying then return end
			if moveInput == activeFloatDragInput or moveInput.UserInputType == Enum.UserInputType.MouseMovement then
				local delta = moveInput.Position - floatStart
				local camera = workspace.CurrentCamera
				local viewport = camera and camera.ViewportSize or Vector2.new(1920, 1080)
				local targetX = floatPos.X.Scale * viewport.X + floatPos.X.Offset + delta.X
				local targetY = floatPos.Y.Scale * viewport.Y + floatPos.Y.Offset + delta.Y
				local halfX = FloatingBtn.AbsoluteSize.X * FloatingBtn.AnchorPoint.X
				local halfY = FloatingBtn.AbsoluteSize.Y * FloatingBtn.AnchorPoint.Y

				targetX = math.max(halfX, math.min(targetX, math.max(halfX, viewport.X - (FloatingBtn.AbsoluteSize.X - halfX))))
				targetY = math.max(halfY, math.min(targetY, math.max(halfY, viewport.Y - (FloatingBtn.AbsoluteSize.Y - halfY))))
				FloatingBtn.Position = UDim2.new(0, targetX, 0, targetY)
			end
			if MainPanel and MainPanel.Parent then
				local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(800, 600)
				_VH_ClampGuiToViewport(MainPanel, viewport)
			end
		end))
	end
end))
MainPanel = Instance.new("Frame", ScreenGui)
MainPanel.Size = GetPanelSize()
MainPanel.Position = UDim2.new(0.5, 0, 0.5, 0)
MainPanel.AnchorPoint = Vector2.new(0.5, 0.5)
MainPanel.BackgroundColor3 = Color3.new(1, 1, 1)
MainPanel.BorderSizePixel = 0
MainPanel.ClipsDescendants = true
MainPanel.Visible = true
MainPanel.Active = true
MainPanel.ZIndex = 1
MainModalBtn = Instance.new("TextButton", MainPanel)
MainModalBtn.Size = UDim2.new(0, 0, 0, 0)
MainModalBtn.Visible = true
MainModalBtn.Modal = true
MainModalBtn.Text = ""
MainGradient = Instance.new("UIGradient", MainPanel)
MainGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Theme.BackgroundMain),
	ColorSequenceKeypoint.new(1, Theme.BackgroundSecondary)
})
MainGradient.Rotation = 45
PanelGroup = Instance.new("Frame", MainPanel)
PanelGroup.Size = UDim2.new(1, 0, 1, 0)
PanelGroup.BackgroundTransparency = 1
PanelGroup.Active = false
SideWidth = IsMobile and 148 or 208
MainContent = Instance.new("Frame", PanelGroup)
MainContent.Size = UDim2.new(1, -SideWidth, 1, 0)
MainContent.Position = UDim2.new(0, SideWidth, 0, 0)
MainContent.BackgroundTransparency = 1
MainContent.ClipsDescendants = true
Sidebar = Instance.new("Frame", PanelGroup)
Sidebar.Size = UDim2.new(0, SideWidth, 1, 0)
Sidebar.Position = UDim2.new(0, 0, 0, 0)
Sidebar.BackgroundColor3 = _VH_RGB(11, 12, 21)
Sidebar.BackgroundTransparency = 0
Sidebar.BorderSizePixel = 0
Sidebar.ClipsDescendants = true
Instance.new("UICorner", Sidebar).CornerRadius = UDim.new(0, 18)
SidebarSquareEdge = Instance.new("Frame", Sidebar)
SidebarSquareEdge.Name = "SidebarSquareEdge"
SidebarSquareEdge.Size = UDim2.new(0, 28, 1, 0)
SidebarSquareEdge.Position = UDim2.new(1, -28, 0, 0)
SidebarSquareEdge.BackgroundColor3 = _VH_RGB(11, 12, 21)
SidebarSquareEdge.BorderSizePixel = 0
SidebarSquareEdge.Active = false
SidebarSquareEdge.ZIndex = 0
SidebarDivider = Instance.new("Frame", Sidebar)
SidebarDivider.Size = UDim2.new(0, 1, 1, 0)
SidebarDivider.Position = UDim2.new(1, -1, 0, 0)
SidebarDivider.BackgroundColor3 = Theme.Stroke
SidebarDivider.BackgroundTransparency = 0.3
SidebarDivider.BorderSizePixel = 0
SidebarDivider.ZIndex = 3
SidebarDragHandle = Instance.new("TextButton", Sidebar)
SidebarDragHandle.Name = "SidebarDragHandle"
SidebarDragHandle.Size = UDim2.new(1, 0, 1, 0)
SidebarDragHandle.Position = UDim2.new(0, 0, 0, 0)
SidebarDragHandle.BackgroundTransparency = 1
SidebarDragHandle.BorderSizePixel = 0
SidebarDragHandle.Text = ""
SidebarDragHandle.AutoButtonColor = false
SidebarDragHandle.Active = true
SidebarDragHandle.ZIndex = 1
SidebarBrand = Instance.new("Frame", Sidebar)
SidebarBrand.Size = UDim2.new(1, -20, 0, 40)
SidebarBrand.Position = UDim2.new(0, 10, 0, 10)
SidebarBrand.BackgroundTransparency = 1
SidebarBrand.Active = false
SidebarBrand.ZIndex = 5
SidebarLogo = Instance.new("ImageLabel", SidebarBrand)
SidebarLogo.Name = "VeloxLogo"
SidebarLogo.Size = UDim2.new(0, IsMobile and 30 or 34, 0, IsMobile and 30 or 34)
SidebarLogo.Position = UDim2.new(0, 0, 0.5, -(IsMobile and 15 or 17))
SidebarLogo.BackgroundTransparency = 1
SidebarLogo.BorderSizePixel = 0
SidebarLogo.Image = "rbxassetid://97589005673854"
SidebarLogo.ScaleType = Enum.ScaleType.Fit
SidebarLogo.Active = false
SidebarLogoCorner = Instance.new("UICorner", SidebarLogo)
SidebarLogoCorner.CornerRadius = UDim.new(0, 10)
SidebarLogoStroke = Instance.new("UIStroke", SidebarLogo)
SidebarLogoStroke.Color = Theme.Accent
SidebarLogoStroke.Transparency = 0.55
SidebarLogoStroke.Thickness = 1
Instance.new("UICorner", MainPanel).CornerRadius = UDim.new(0, 18)
do
	local panelStroke = Instance.new("UIStroke", MainPanel)
	panelStroke.Name = "VeloxPanelStroke"
	panelStroke.Color = Color3.new(1, 1, 1)
	panelStroke.Thickness = 1
	panelStroke.Transparency = 0.35
	pcall(function() panelStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end)
	local panelStrokeGradient = Instance.new("UIGradient", panelStroke)
	panelStrokeGradient.Rotation = 120
	panelStrokeGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Theme.Accent),
		ColorSequenceKeypoint.new(0.45, Theme.Stroke),
		ColorSequenceKeypoint.new(1, Theme.AccentAlt)
	})
end
PanelUIScale = Instance.new("UIScale", MainPanel)
PanelUIScale.Scale = math.clamp(tonumber(SavedData.Settings.UIScale) or 1, 0.8, 1.2)
_VH_RegConn(PanelUIScale:GetPropertyChangedSignal("Scale"):Connect(function()
	if isDestroying or not MainPanel or not MainPanel.Parent then return end
	local size = GetPanelSize()
	if MainPanel.Size ~= size then MainPanel.Size = size end
end))
function ApplyPanelUIScale(scaleValue)
	local nextScale = math.clamp(tonumber(scaleValue) or 1, 0.8, 1.2)
	PanelScaleLayoutGeneration = PanelScaleLayoutGeneration + 1
	local layoutGeneration = PanelScaleLayoutGeneration
	SavedData.Settings.UIScale = nextScale
	if PanelUIScale and PanelUIScale.Parent then
		_VH_SafeTween(PanelUIScale, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Scale = nextScale})
	end
	if ScriptDetailsUIScale and ScriptDetailsUIScale.Parent then
		_VH_SafeTween(ScriptDetailsUIScale, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Scale = nextScale})
	end
	task.delay(0.24, function()
		if isDestroying or layoutGeneration ~= PanelScaleLayoutGeneration or not MainPanel or not MainPanel.Parent then return end
		local layoutScale = tonumber(PanelUIScale and PanelUIScale.Scale) or nextScale
		if layoutScale <= 0 then layoutScale = 1 end
		local camera = workspace.CurrentCamera
		local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
		local baseWidth, baseHeight = MainPanel.Size.X.Offset, MainPanel.Size.Y.Offset
		if baseWidth <= 0 or baseHeight <= 0 then baseWidth, baseHeight = MainPanel.AbsoluteSize.X / layoutScale, MainPanel.AbsoluteSize.Y / layoutScale end
		local visualWidth, visualHeight = baseWidth * layoutScale, baseHeight * layoutScale
		local halfX, halfY = visualWidth * MainPanel.AnchorPoint.X, visualHeight * MainPanel.AnchorPoint.Y
		local position = MainPanel.Position
		local currentX = position.X.Scale * viewport.X + position.X.Offset
		local currentY = position.Y.Scale * viewport.Y + position.Y.Offset
		local minX, minY = halfX, halfY
		local maxX = math.max(minX, viewport.X - (visualWidth - halfX))
		local maxY = math.max(minY, viewport.Y - (visualHeight - halfY))
		MainPanel.Position = UDim2.new(0, math.clamp(currentX, minX, maxX), 0, math.clamp(currentY, minY, maxY))
		if FilterPanel and FilterPanel.Visible and RebuildFilterPanel then
			RebuildFilterPanel()
		elseif PositionOpenPanels then
			PositionOpenPanels()
		end
	end)
end
SearchInput = nil
function RestoreCachedProperties()
	for obj, c in pairs(OriginalCache) do
		if obj and obj.Parent and (obj == MainPanel or obj == FloatingBtn or obj == FloatStroke) then
			if c.BackgroundTransparency ~= nil then pcall(function() obj.BackgroundTransparency = c.BackgroundTransparency end) end
			if c.TextTransparency ~= nil then pcall(function() obj.TextTransparency = c.TextTransparency end) end
			if c.ImageTransparency ~= nil then pcall(function() obj.ImageTransparency = c.ImageTransparency end) end
			if c.ScrollBarImageTransparency ~= nil then pcall(function() obj.ScrollBarImageTransparency = c.ScrollBarImageTransparency end) end
			if c.Transparency ~= nil then pcall(function() obj.Transparency = c.Transparency end) end
			if c.Size ~= nil and obj ~= MainPanel then pcall(function() obj.Size = c.Size end) end
			if c.Position ~= nil then pcall(function() obj.Position = c.Position end) end
			if c.AnchorPoint ~= nil then pcall(function() obj.AnchorPoint = c.AnchorPoint end) end
		end
	end
end
function ToggleUI()
	if isDestroying or isTransitioning then return end
	isTransitioning = true
	if DropdownContainer and DropdownContainer.Visible then
		DropdownContainer.Visible = false
	end
	if FilterPanel and FilterPanel.Visible then
		FilterPanel.Visible = false
	end
	if not isMinimized then
		isMinimized = true
		if SearchInput and SearchInput.Parent then pcall(function() SearchInput:ReleaseFocus() end) end
		MainPanel.Visible = false
		RestoreCachedProperties()
		FloatingBtn.Visible = true
		FloatingBtn.Size = UDim2.new(0, 45, 0, 45)
		FloatingBtn.ImageTransparency = 0
		FloatStroke.Transparency = 0
	else
		isMinimized = false
		FloatingBtn.Visible = false
		MainPanel.Visible = true
		RestoreCachedProperties()
	end
	isTransitioning = false
end
ToastWidth = IsMobile and 256 or 296
ToastMargin = 12
ToastBottomInset = IsMobile and 12 or 16
ToastDismissers = setmetatable({}, { __mode = "k" })
function _VH_GetToastWidth()
	local camera = workspace.CurrentCamera
	local viewportX = camera and camera.ViewportSize.X or 800
	return math.max(160, math.min(ToastWidth, viewportX - ToastMargin * 2))
end
function _VH_FitToastContainer()
	local width = _VH_GetToastWidth()
	if ToastContainer and ToastContainer.Parent then
		ToastContainer.Size = UDim2.new(0, width, 1, -(ToastBottomInset * 2))
		ToastContainer.Position = UDim2.new(1, -ToastMargin, 1, -ToastBottomInset)
	end
	return width
end
ToastContainer = Instance.new("Frame", ScreenGui)
ToastContainer.Name = "ToastContainer"
ToastContainer.AnchorPoint = Vector2.new(1, 1)
ToastContainer.BackgroundTransparency = 1
ToastContainer.Active = false
ToastContainer.ZIndex = 2000
ToastContainer.ClipsDescendants = false
ToastLayout = Instance.new("UIListLayout", ToastContainer)
ToastLayout.Name = "NotificationLayout"
ToastLayout.SortOrder = Enum.SortOrder.LayoutOrder
ToastLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
ToastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
ToastLayout.Padding = UDim.new(0, 6)
ToastLayout.FillDirection = Enum.FillDirection.Vertical
_VH_FitToastContainer()

NOTIF_DURATION = 3.0
MAX_VISIBLE_NOTIFICATIONS = IsMobile and 3 or 5
NotificationSequence = 0
LastNotificationSignature = nil
LastNotificationAt = 0

NotificationTypeInfo = {
	Success = {
		Title = "Completed",
		Color = Theme.Success
	},
	Error = {
		Title = "Something went wrong",
		Color = Theme.Error
	},
	Warning = {
		Title = "Needs your attention",
		Color = Theme.Warning
	},
	Info = {
		Title = "Information",
		Color = Theme.Info
	},
	System = {
		Title = "System update",
		Color = Theme.System
	},
	Execution = {
		Title = "Script execution",
		Color = Theme.Execution
	}
}

function NormalizeNotificationType(value)
	if type(value) == "boolean" then
		return value and "Success" or "Error"
	end
	if type(value) ~= "string" then
		return "Info"
	end
	if NotificationTypeInfo[value] then
		return value
	end
	local normalized = string.lower(string.gsub(value, "^%s*(.-)%s*$", "%1"))
	for key, _ in pairs(NotificationTypeInfo) do
		if string.lower(key) == normalized then
			return key
		end
	end
	return "Info"
end

function GetNotificationMessage(msg)
	local message = tostring(msg == nil and "" or msg)
	message = string.gsub(message, "^%s+", "")
	message = string.gsub(message, "%s+$", "")
	if message == "" then
		return "No additional details were provided."
	end
	return message
end

function GetNotificationTitle(notifType, message)
	local info = NotificationTypeInfo[notifType] or NotificationTypeInfo.Info
	local lowerMessage = string.lower(message)
	if notifType == "Success" and string.find(lowerMessage, "execut", 1, true) then return "Execution complete" end
	if notifType == "Success" and (string.find(lowerMessage, "refresh", 1, true) or string.find(lowerMessage, "catalog", 1, true)) then return "Update complete" end
	if notifType == "Error" and (string.find(lowerMessage, "download", 1, true) or string.find(lowerMessage, "connect", 1, true)) then return "Connection failed" end
	if notifType == "Error" and (string.find(lowerMessage, "compile", 1, true) or string.find(lowerMessage, "loadstring", 1, true) or string.find(lowerMessage, "execution error", 1, true)) then return "Execution failed" end
	if notifType == "Warning" and string.find(lowerMessage, "cancel", 1, true) then return "Canceled" end
	if notifType == "Warning" and string.find(lowerMessage, "compatible", 1, true) then return "Compatibility" end
	if notifType == "System" and string.find(lowerMessage, "catalog", 1, true) then return "Catalog update" end
	if notifType == "Execution" and string.find(lowerMessage, "starting", 1, true) then return "Starting script" end
	if notifType == "Execution" then return "Script execution" end
	return info.Title
end

function TrimNotificationStack()
	if not ToastContainer or not ToastContainer.Parent then return end
	local active = {}
	for _, child in ipairs(ToastContainer:GetChildren()) do
		if child:IsA("Frame") and child:GetAttribute("VeloxNotification") == true and child:GetAttribute("VeloxClosing") ~= true then
			active[#active + 1] = child
		end
	end
	table.sort(active, function(a, b) return (a:GetAttribute("VeloxSeq") or 0) < (b:GetAttribute("VeloxSeq") or 0) end)
	for index = 1, #active - MAX_VISIBLE_NOTIFICATIONS do
		local oldest = active[index]
		local dismiss = ToastDismissers[oldest]
		if dismiss then dismiss() else pcall(function() oldest:Destroy() end) end
	end
end

function _VH_IsVeloxNotificationReady()
	return ToastContainer and ToastContainer.Parent and ScreenGui and ScreenGui.Parent and not isDestroying
end

function _VH_FlushNotificationQueue()
	if NotificationFlushBusy or #PendingNotifications == 0 then return end
	NotificationFlushBusy = true
	task.spawn(function()
		for _ = 1, 10 do
			if isDestroying then
				NotificationFlushBusy = false
				return
			end
			if _VH_IsVeloxNotificationReady() then
				while #PendingNotifications > 0 do
					local item = table.remove(PendingNotifications, 1)
					if item then ShowNotification(item.Message, item.Type) end
				end
				NotificationFlushBusy = false
				return
			end
			task.wait(0.1)
		end
		while #PendingNotifications > 0 do
			local item = table.remove(PendingNotifications, 1)
			if item then StandaloneBannerNotification(item.Message, item.Type) end
		end
		NotificationFlushBusy = false
	end)
end

function _VH_QueueNotification(message, notifType)
	if #PendingNotifications >= 12 then
		table.remove(PendingNotifications, 1)
	end
	table.insert(PendingNotifications, {Message = message, Type = notifType})
	_VH_FlushNotificationQueue()
end

function _VH_BuildToastCard(parent, nType, typeInfo, title, message, width)
	local color = typeInfo.Color
	local iconAsset = ({
		Success = VeloxIcons.NotificationSuccess,
		Error = VeloxIcons.NotificationError,
		Warning = VeloxIcons.NotificationWarning,
		Info = VeloxIcons.NotificationInfo,
		System = VeloxIcons.NotificationSystem,
		Execution = VeloxIcons.NotificationExecution
	})[nType] or VeloxIcons.NotificationInfo
	local titleSize = IsMobile and 11 or 12
	local messageSize = IsMobile and 10 or 11
	local tileSize = IsMobile and 30 or 34
	local iconSize = IsMobile and 14 or 16
	local closeSize = IsMobile and 24 or 22
	local pad = 10
	local textX = pad + tileSize + 10
	local titleHeight = titleSize + 4
	local messageWidth = width - textX - pad
	local messageHeight = messageSize + 4
	local okMeasure, bounds = pcall(function()
		return game:GetService("TextService"):GetTextSize(message, messageSize, Enum.Font.GothamMedium, Vector2.new(messageWidth, 1000))
	end)
	if okMeasure and bounds then messageHeight = math.ceil(bounds.Y) end
	messageHeight = math.clamp(messageHeight, messageSize + 4, messageSize * 3 + 10)
	local blockHeight = titleHeight + 3 + messageHeight
	local cardHeight = math.max(tileSize, blockHeight) + pad * 2
	local textTop = math.floor((cardHeight - blockHeight) / 2)

	local okGroup, box = pcall(Instance.new, "CanvasGroup")
	if not okGroup or not box then box = Instance.new("Frame") end
	box.Name = "Card"
	box.Size = UDim2.new(1, 0, 0, cardHeight)
	box.BackgroundColor3 = Theme.Card
	box.BorderSizePixel = 0
	box.Active = true
	box.ZIndex = 2002
	box:SetAttribute("VeloxNotificationType", nType)
	box.Parent = parent
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 8)
	local stroke = Instance.new("UIStroke", box)
	stroke.Color = IsChristmas and Theme.Accent or Theme.Stroke
	stroke.Thickness = 1
	stroke.Transparency = IsChristmas and 0.45 or 0.1

	local tile = Instance.new("Frame", box)
	tile.Name = "IconTile"
	tile.Size = UDim2.new(0, tileSize, 0, tileSize)
	tile.AnchorPoint = Vector2.new(0, 0.5)
	tile.Position = UDim2.new(0, pad, 0.5, 0)
	tile.BackgroundColor3 = color
	tile.BackgroundTransparency = 0.84
	tile.BorderSizePixel = 0
	tile.ZIndex = 2004
	Instance.new("UICorner", tile).CornerRadius = UDim.new(0, 8)
	CreateVeloxIcon(tile, iconAsset, iconSize, color, UDim2.new(0.5, 0, 0.5, 0), Vector2.new(0.5, 0.5), 2005, "NotificationIcon")

	local titleLabel = Instance.new("TextLabel", box)
	titleLabel.Name = "Title"
	titleLabel.Size = UDim2.new(1, -(textX + closeSize + pad), 0, titleHeight)
	titleLabel.Position = UDim2.new(0, textX, 0, textTop)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Text = title
	titleLabel.TextColor3 = Theme.TextPrimary
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.TextSize = titleSize
	titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.ZIndex = 2004

	local description = Instance.new("TextLabel", box)
	description.Name = "Description"
	description.Size = UDim2.new(0, messageWidth, 0, messageHeight)
	description.Position = UDim2.new(0, textX, 0, textTop + titleHeight + 3)
	description.BackgroundTransparency = 1
	description.Text = message
	description.TextColor3 = Theme.TextSecondary
	description.Font = Enum.Font.GothamMedium
	description.TextSize = messageSize
	description.TextWrapped = true
	description.TextTruncate = Enum.TextTruncate.AtEnd
	description.TextXAlignment = Enum.TextXAlignment.Left
	description.TextYAlignment = Enum.TextYAlignment.Top
	description.ZIndex = 2004

	local closeButton = Instance.new("TextButton", box)
	closeButton.Name = "Close"
	closeButton.Size = UDim2.new(0, closeSize, 0, closeSize)
	closeButton.AnchorPoint = Vector2.new(1, 0.5)
	closeButton.Position = UDim2.new(1, -(pad - 2), 0, textTop + titleHeight / 2)
	closeButton.BackgroundColor3 = Theme.CardHover
	closeButton.BackgroundTransparency = 1
	closeButton.BorderSizePixel = 0
	closeButton.AutoButtonColor = false
	closeButton.Text = ""
	closeButton.ZIndex = 2006
	Instance.new("UICorner", closeButton).CornerRadius = UDim.new(0, 6)
	local closeIcon = CreateVeloxIcon(closeButton, VeloxIcons.Close, 10, Theme.TextSecondary, UDim2.new(0.5, 0, 0.5, 0), Vector2.new(0.5, 0.5), 2007, "CloseIcon")

	local progressTrack = Instance.new("Frame", box)
	progressTrack.Name = "TimerProgressTrack"
	progressTrack.Size = UDim2.new(1, -16, 0, 2)
	progressTrack.Position = UDim2.new(0, 8, 1, -5)
	progressTrack.BackgroundTransparency = 1
	progressTrack.BorderSizePixel = 0
	progressTrack.ZIndex = 2005
	local progressFill = Instance.new("Frame", progressTrack)
	progressFill.Name = "TimerProgress"
	progressFill.Size = UDim2.new(1, 0, 1, 0)
	progressFill.BackgroundColor3 = Theme.Accent
	progressFill.BackgroundTransparency = 0.2
	progressFill.BorderSizePixel = 0
	progressFill.ZIndex = 2006
	Instance.new("UICorner", progressFill).CornerRadius = UDim.new(1, 0)

	if IsChristmas then
		for i = 1, 7 do
			local cap = Instance.new("Frame", box)
			cap.Name = "SnowCap"
			local capSize = 7 + ((i * 5) % 4) * 2
			cap.Size = UDim2.new(0, capSize, 0, capSize)
			cap.AnchorPoint = Vector2.new(0.5, 0.5)
			cap.Position = UDim2.new(0.07 + (i - 1) * 0.143, 0, 0, 0)
			cap.BackgroundColor3 = Color3.fromRGB(244, 250, 252)
			cap.BackgroundTransparency = 0.05
			cap.BorderSizePixel = 0
			cap.Active = false
			cap.ZIndex = 2008
			Instance.new("UICorner", cap).CornerRadius = UDim.new(1, 0)
		end
	end

	return box, closeButton, closeIcon, progressFill, cardHeight
end

function _VH_RunToast(box, closeButton, closeIcon, progressFill, holder, cardHeight, onClosing, onRemove)
	local closed = false
	local progressTween = nil
	local isGroup = box:IsA("CanvasGroup")
	local hiddenPosition = UDim2.new(0, 28, 0, 0)
	local function Dismiss()
		if closed then return end
		closed = true
		if onClosing then onClosing() end
		if progressTween then pcall(function() progressTween:Cancel() end) end
		if not box.Parent then
			onRemove()
			return
		end
		local outProps = { Position = hiddenPosition }
		if isGroup then outProps.GroupTransparency = 1 end
		local outTween = TweenService:Create(box, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), outProps)
		outTween.Completed:Connect(function()
			box.Visible = false
			if holder and holder.Parent then
				local collapse = TweenService:Create(holder, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.new(1, 0, 0, 0) })
				collapse.Completed:Connect(function() onRemove() end)
				collapse:Play()
			else
				onRemove()
			end
		end)
		outTween:Play()
	end
	closeButton.Activated:Connect(Dismiss)
	box.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then Dismiss() end
	end)
	if not IsMobile then
		closeButton.MouseEnter:Connect(function()
			if closed then return end
			closeIcon.ImageColor3 = Theme.TextPrimary
			_VH_SafeTween(closeButton, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.3 })
		end)
		closeButton.MouseLeave:Connect(function()
			if closed then return end
			closeIcon.ImageColor3 = Theme.TextSecondary
			_VH_SafeTween(closeButton, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
		end)
		box.MouseEnter:Connect(function()
			if closed then return end
			if progressTween then progressTween:Pause() end
			_VH_SafeTween(box, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundColor3 = Theme.CardHover })
		end)
		box.MouseLeave:Connect(function()
			if closed then return end
			if progressTween then progressTween:Play() end
			_VH_SafeTween(box, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundColor3 = Theme.Card })
		end)
	end
	box.Position = hiddenPosition
	local inProps = { Position = UDim2.new(0, 0, 0, 0) }
	if isGroup then
		box.GroupTransparency = 1
		inProps.GroupTransparency = 0
	end
	TweenService:Create(box, TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), inProps):Play()
	if holder then
		holder.Size = UDim2.new(1, 0, 0, 0)
		TweenService:Create(holder, TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = UDim2.new(1, 0, 0, cardHeight) }):Play()
	end
	progressTween = TweenService:Create(progressFill, TweenInfo.new(NOTIF_DURATION, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 1, 0) })
	progressTween.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed then Dismiss() end
	end)
	progressTween:Play()
	return Dismiss
end

function EmergencyFallbackNotification(msg, title)
	local payload = {
		Title = title or "Velox Hub Notice",
		Text = tostring(msg),
		Duration = NOTIF_DURATION
	}
	task.spawn(function()
		for attempt = 1, 3 do
			if isDestroying then return end
			local sent = false
			if StarterGui and type(StarterGui.SetCore) == "function" then
				sent = pcall(function()
					StarterGui:SetCore("SendNotification", payload)
				end)
			end
			if sent then return end
			if attempt < 3 then task.wait(0.2) end
		end
	end)
end

function StandaloneBannerNotification(msg, notifType)
	local parent = GetSecureParent()
	local nType = NormalizeNotificationType(notifType)
	local message = GetNotificationMessage(msg)
	local typeInfo = NotificationTypeInfo[nType] or NotificationTypeInfo.Info
	local title = GetNotificationTitle(nType, message)
	if not parent then
		EmergencyFallbackNotification(message, title)
		return
	end
	local bannerGui = nil
	local success = pcall(function()
		bannerGui = Instance.new("ScreenGui")
		bannerGui.Name = "VeloxBanner_" .. _VH_GenerateRandomString(8)
		bannerGui.DisplayOrder = 9999
		bannerGui.ResetOnSpawn = false
		bannerGui.IgnoreGuiInset = true
		bannerGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		bannerGui.Parent = parent
		local width = _VH_GetToastWidth()
		local container = Instance.new("Frame", bannerGui)
		container.Name = "Notification"
		container.AnchorPoint = Vector2.new(1, 1)
		container.BackgroundTransparency = 1
		container.Position = UDim2.new(1, -ToastMargin, 1, -ToastBottomInset)
		local box, closeButton, closeIcon, progressFill, cardHeight = _VH_BuildToastCard(container, nType, typeInfo, title, message, width)
		container.Size = UDim2.new(0, width, 0, cardHeight)
		_VH_ClearTextOutlines(bannerGui)
		_VH_RunToast(box, closeButton, closeIcon, progressFill, nil, cardHeight, nil, function()
			if bannerGui and bannerGui.Parent then bannerGui:Destroy() end
		end)
	end)
	if not success then
		if bannerGui and bannerGui.Parent then pcall(function() bannerGui:Destroy() end) end
		EmergencyFallbackNotification(message, title)
	end
end

function ShowNotification(msg, notifType)
	if isDestroying then return end
	local nType = NormalizeNotificationType(notifType)
	local typeInfo = NotificationTypeInfo[nType] or NotificationTypeInfo.Info
	local message = GetNotificationMessage(msg)

	if not _VH_IsVeloxNotificationReady() then
		for _, item in ipairs(PendingNotifications) do
			if item and item.Type == nType and item.Message == message then return end
		end
		_VH_QueueNotification(message, nType)
		return
	end

	local signature = nType .. "\31" .. message
	local now = os.clock()
	if signature == LastNotificationSignature and now - LastNotificationAt < 0.18 then return end
	LastNotificationSignature = signature
	LastNotificationAt = now

	local wrapper = nil
	local success = pcall(function()
		NotificationSequence = NotificationSequence + 1
		local width = _VH_FitToastContainer()
		wrapper = Instance.new("Frame", ToastContainer)
		wrapper.Name = "Notification_" .. tostring(NotificationSequence)
		wrapper:SetAttribute("VeloxNotification", true)
		wrapper:SetAttribute("VeloxSeq", NotificationSequence)
		wrapper.LayoutOrder = NotificationSequence
		wrapper.BackgroundTransparency = 1
		wrapper.Size = UDim2.new(1, 0, 0, 0)
		wrapper.ZIndex = 2001
		local box, closeButton, closeIcon, progressFill, cardHeight = _VH_BuildToastCard(wrapper, nType, typeInfo, GetNotificationTitle(nType, message), message, width)
		_VH_ClearTextOutlines(wrapper)
		local owner = wrapper
		ToastDismissers[owner] = _VH_RunToast(box, closeButton, closeIcon, progressFill, owner, cardHeight, function()
			if owner.Parent then owner:SetAttribute("VeloxClosing", true) end
		end, function()
			if owner.Parent then owner:Destroy() end
		end)
		TrimNotificationStack()
	end)

	if not success then
		if wrapper and wrapper.Parent then pcall(function() wrapper:Destroy() end) end
		StandaloneBannerNotification(message, nType)
	end
end

function AttemptActionWithCooldown(actionFunc)
	local now = tick()
	if now < GlobalActionCooldownEndTime then
		if not GlobalCooldownBanner or not GlobalCooldownBanner.Parent then
			GlobalCooldownLoopVersion = GlobalCooldownLoopVersion + 1
			local currentLoop = GlobalCooldownLoopVersion
			local parent = GetSecureParent()
			if not parent then return end
			local bannerGui = Instance.new("ScreenGui")
			bannerGui.Name = "VeloxCooldown_" .. _VH_GenerateRandomString(8)
			bannerGui.DisplayOrder = 10000
			bannerGui.ResetOnSpawn = false
			bannerGui.IgnoreGuiInset = true
			bannerGui.Parent = parent
			GlobalCooldownBanner = bannerGui
			local width = _VH_GetToastWidth()
			local stackHeight = 0
			if ToastLayout and ToastLayout.Parent and ToastLayout.AbsoluteContentSize.Y > 0 then
				stackHeight = ToastLayout.AbsoluteContentSize.Y + 6
			end
			local holder = Instance.new("Frame", bannerGui)
			holder.AnchorPoint = Vector2.new(1, 1)
			holder.Position = UDim2.new(1, -ToastMargin, 1, -(ToastBottomInset + stackHeight))
			holder.BackgroundTransparency = 1
			local card, closeButton, _, progressFill, cardHeight = _VH_BuildToastCard(holder, "Warning", NotificationTypeInfo.Warning, "Please wait", "Please try again in a moment.", width)
			holder.Size = UDim2.new(0, width, 0, cardHeight)
			closeButton:Destroy()
			progressFill.Parent:Destroy()
			local titleLabel = card:FindFirstChild("Title")
			local txt = card:FindFirstChild("Description")
			local tile = card:FindFirstChild("IconTile")
			local icon = card:FindFirstChild("NotificationIcon", true)
			local isGroup = card:IsA("CanvasGroup")
			_VH_ClearTextOutlines(bannerGui)
			card.Position = UDim2.new(0, 28, 0, 0)
			local inProps = { Position = UDim2.new(0, 0, 0, 0) }
			if isGroup then
				card.GroupTransparency = 1
				inProps.GroupTransparency = 0
			end
			TweenService:Create(card, TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), inProps):Play()
			task.spawn(function()
				while currentLoop == GlobalCooldownLoopVersion do
					local rem = math.ceil(GlobalActionCooldownEndTime - tick())
					if rem > 1 then
						if txt and txt.Parent then txt.Text = "Please try again in " .. rem .. " seconds" end
					elseif rem == 1 then
						if txt and txt.Parent then txt.Text = "Please try again in 1 second" end
					else
						if txt and txt.Parent then
							titleLabel.Text = "Ready"
							txt.Text = "You can try again now."
							tile.BackgroundColor3 = Theme.Success
							icon.Image = VeloxIcons.NotificationSuccess
							icon.ImageColor3 = Theme.Success
						end
						task.wait(1)
						if currentLoop == GlobalCooldownLoopVersion then
							if card and card.Parent then
								local outProps = { Position = UDim2.new(0, 28, 0, 0) }
								if isGroup then outProps.GroupTransparency = 1 end
								local outro = TweenService:Create(card, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), outProps)
								outro:Play()
								outro.Completed:Wait()
							end
							if bannerGui and bannerGui.Parent then bannerGui:Destroy() end
							if GlobalCooldownBanner == bannerGui then
								GlobalCooldownBanner = nil
							end
						end
						break
					end
					task.wait(0.1)
				end
			end)
		end
		return
	end
	GlobalActionCooldownEndTime = tick() + 3
	if GlobalCooldownBanner and GlobalCooldownBanner.Parent then
		GlobalCooldownLoopVersion = GlobalCooldownLoopVersion + 1
		pcall(function() GlobalCooldownBanner:Destroy() end)
		GlobalCooldownBanner = nil
	end
	task.spawn(actionFunc)
end
ConfirmOverlay = Instance.new("Frame", ScreenGui)
ConfirmOverlay.Size = UDim2.new(1, 0, 1, 0)
ConfirmOverlay.Position = UDim2.new(0, 0, 0, 0)
ConfirmOverlay.BackgroundColor3 = _VH_RGB(0, 0, 0)
ConfirmOverlay.BackgroundTransparency = 1
ConfirmOverlay.Visible = false
ConfirmOverlay.ZIndex = 400
ConfirmOverlay.Active = false

ConfirmBox = Instance.new("Frame", ConfirmOverlay)
ConfirmBox.Size = IsMobile and UDim2.new(0, 300, 0, 256) or UDim2.new(0, 372, 0, 266)
ConfirmBox.Position = UDim2.new(0.5, 0, 0.5, 0)
ConfirmBox.AnchorPoint = Vector2.new(0.5, 0.5)
ConfirmBox.BackgroundColor3 = Color3.new(1, 1, 1)
ConfirmBox.BorderSizePixel = 0
ConfirmBox.ClipsDescendants = true
ConfirmBox.ZIndex = 401
Instance.new("UICorner", ConfirmBox).CornerRadius = UDim.new(0, 20)

ConfirmBoxScale = Instance.new("UIScale", ConfirmBox)
ConfirmBoxGradient = Instance.new("UIGradient", ConfirmBox)
ConfirmBoxGradient.Rotation = 120
ConfirmBoxGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Theme.AccentSoft:Lerp(Theme.BackgroundSecondary, 0.5)),
	ColorSequenceKeypoint.new(0.5, Theme.BackgroundSecondary),
	ColorSequenceKeypoint.new(1, Theme.BackgroundMain)
})

ConfirmBoxStroke = Instance.new("UIStroke", ConfirmBox)
ConfirmBoxStroke.Color = Color3.new(1, 1, 1)
ConfirmBoxStroke.Thickness = 1
ConfirmBoxStroke.Transparency = 0.3
pcall(function() ConfirmBoxStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end)
ConfirmBoxStrokeGradient = Instance.new("UIGradient", ConfirmBoxStroke)
ConfirmBoxStrokeGradient.Rotation = 120
ConfirmBoxStrokeGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Theme.Accent),
	ColorSequenceKeypoint.new(0.5, Theme.Stroke),
	ColorSequenceKeypoint.new(1, Theme.AccentAlt)
})

ConfirmAccent = Instance.new("Frame", ConfirmBox)
ConfirmAccent.Size = UDim2.new(1, -56, 0, 2)
ConfirmAccent.Position = UDim2.new(0, 28, 0, 0)
ConfirmAccent.BackgroundColor3 = Color3.new(1, 1, 1)
ConfirmAccent.BorderSizePixel = 0
ConfirmAccent.ZIndex = 403
ConfirmAccentGradient = Instance.new("UIGradient", ConfirmAccent)
ConfirmAccentGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Theme.Accent),
	ColorSequenceKeypoint.new(1, Theme.AccentAlt)
})
ConfirmAccentGradient.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.2, 0.05),
	NumberSequenceKeypoint.new(0.8, 0.05),
	NumberSequenceKeypoint.new(1, 1)
})

ConfirmContent = Instance.new("Frame", ConfirmBox)
ConfirmContent.Size = UDim2.new(1, -36, 1, -44)
ConfirmContent.Position = UDim2.new(0, 18, 0, 24)
ConfirmContent.BackgroundTransparency = 1
ConfirmContent.ZIndex = 402

ConfirmHeader = Instance.new("Frame", ConfirmContent)
ConfirmHeader.Size = UDim2.new(1, 0, 0, 86)
ConfirmHeader.BackgroundTransparency = 1
ConfirmHeader.LayoutOrder = 1
ConfirmHeader.ZIndex = 402

ConfirmIconGlow = Instance.new("Frame", ConfirmHeader)
ConfirmIconGlow.Size = UDim2.new(0, 58, 0, 58)
ConfirmIconGlow.Position = UDim2.new(0.5, -29, 0, -9)
ConfirmIconGlow.BackgroundColor3 = Theme.Accent
ConfirmIconGlow.BackgroundTransparency = 0.84
ConfirmIconGlow.BorderSizePixel = 0
ConfirmIconGlow.ZIndex = 402
Instance.new("UICorner", ConfirmIconGlow).CornerRadius = UDim.new(1, 0)

ConfirmIcon = Instance.new("Frame", ConfirmHeader)
ConfirmIcon.Size = UDim2.new(0, 40, 0, 40)
ConfirmIcon.Position = UDim2.new(0.5, -20, 0, 0)
ConfirmIcon.BackgroundColor3 = Color3.new(1, 1, 1)
ConfirmIcon.BorderSizePixel = 0
ConfirmIcon.ZIndex = 403
Instance.new("UICorner", ConfirmIcon).CornerRadius = UDim.new(1, 0)
ConfirmIconGradient = Instance.new("UIGradient", ConfirmIcon)
ConfirmIconGradient.Rotation = 45
ConfirmIconGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Theme.Accent),
	ColorSequenceKeypoint.new(1, Theme.Accent:Lerp(Color3.new(0, 0, 0), 0.4))
})
ConfirmIconStroke = Instance.new("UIStroke", ConfirmIcon)
ConfirmIconStroke.Color = Theme.AccentText
ConfirmIconStroke.Transparency = 0.6
ConfirmIconStroke.Thickness = 1

CreateVeloxIcon(ConfirmIcon, VeloxIcons.HowToUse, 20, Color3.new(1, 1, 1), UDim2.new(0.5, -10, 0.5, -10), nil, 404, "ConfirmIconImage")

ConfirmTitle = Instance.new("TextLabel", ConfirmHeader)
ConfirmTitle.Size = UDim2.new(1, 0, 0, 20)
ConfirmTitle.Position = UDim2.new(0, 0, 0, 48)
ConfirmTitle.BackgroundTransparency = 1
ConfirmTitle.Text = "Execute Script"
ConfirmTitle.TextColor3 = Theme.TextPrimary
ConfirmTitle.Font = Enum.Font.GothamBold
ConfirmTitle.TextSize = IsMobile and 14 or 16
ConfirmTitle.TextXAlignment = Enum.TextXAlignment.Center
ConfirmTitle.TextYAlignment = Enum.TextYAlignment.Center
ConfirmTitle.ZIndex = 403

ConfirmSubtitle = Instance.new("TextLabel", ConfirmHeader)
ConfirmSubtitle.Size = UDim2.new(1, 0, 0, 14)
ConfirmSubtitle.Position = UDim2.new(0, 0, 0, 70)
ConfirmSubtitle.BackgroundTransparency = 1
ConfirmSubtitle.Text = "Review the selected script before continuing."
ConfirmSubtitle.TextColor3 = Theme.TextSecondary
ConfirmSubtitle.Font = Enum.Font.GothamMedium
ConfirmSubtitle.TextSize = IsMobile and 8 or 9
ConfirmSubtitle.TextXAlignment = Enum.TextXAlignment.Center
ConfirmSubtitle.ZIndex = 403

ConfirmMessage = Instance.new("TextLabel", ConfirmContent)
ConfirmMessage.Size = UDim2.new(1, 0, 0, 24)
ConfirmMessage.Position = UDim2.new(0, 0, 0, 94)
ConfirmMessage.BackgroundTransparency = 1
ConfirmMessage.Text = "Are you sure you want to run this script?"
ConfirmMessage.TextColor3 = Theme.TextPrimary
ConfirmMessage.Font = Enum.Font.Gotham
ConfirmMessage.TextSize = IsMobile and 10 or 11
ConfirmMessage.TextXAlignment = Enum.TextXAlignment.Center
ConfirmMessage.TextYAlignment = Enum.TextYAlignment.Center
ConfirmMessage.TextWrapped = true
ConfirmMessage.ZIndex = 403

ConfirmScriptNameFrame = Instance.new("Frame", ConfirmContent)
ConfirmScriptNameFrame.Size = UDim2.new(1, 0, 0, 36)
ConfirmScriptNameFrame.Position = UDim2.new(0, 0, 0, 124)
ConfirmScriptNameFrame.BackgroundColor3 = Theme.BackgroundMain
ConfirmScriptNameFrame.BorderSizePixel = 0
ConfirmScriptNameFrame.ZIndex = 403
Instance.new("UICorner", ConfirmScriptNameFrame).CornerRadius = UDim.new(1, 0)
ConfirmScriptNameStroke = Instance.new("UIStroke", ConfirmScriptNameFrame)
ConfirmScriptNameStroke.Color = Theme.Accent
ConfirmScriptNameStroke.Transparency = 0.5
ConfirmScriptNameStroke.Thickness = 1
ConfirmScriptNameDot = Instance.new("Frame", ConfirmScriptNameFrame)
ConfirmScriptNameDot.Size = UDim2.new(0, 6, 0, 6)
ConfirmScriptNameDot.Position = UDim2.new(0, 14, 0.5, -3)
ConfirmScriptNameDot.BackgroundColor3 = Theme.Accent
ConfirmScriptNameDot.BorderSizePixel = 0
ConfirmScriptNameDot.ZIndex = 404
Instance.new("UICorner", ConfirmScriptNameDot).CornerRadius = UDim.new(1, 0)

ConfirmScriptName = Instance.new("TextLabel", ConfirmScriptNameFrame)
ConfirmScriptName.Size = UDim2.new(1, -44, 1, 0)
ConfirmScriptName.Position = UDim2.new(0, 28, 0, 0)
ConfirmScriptName.BackgroundTransparency = 1
ConfirmScriptName.Text = ""
ConfirmScriptName.TextColor3 = Theme.AccentText
ConfirmScriptName.Font = Enum.Font.GothamBold
ConfirmScriptName.TextSize = IsMobile and 10 or 11
ConfirmScriptName.TextXAlignment = Enum.TextXAlignment.Center
ConfirmScriptName.TextYAlignment = Enum.TextYAlignment.Center
ConfirmScriptName.TextWrapped = false
ConfirmScriptName.TextTruncate = Enum.TextTruncate.AtEnd
ConfirmScriptName.ZIndex = 404

ConfirmButtonRow = Instance.new("Frame", ConfirmContent)
ConfirmButtonRow.Size = UDim2.new(1, 0, 0, 40)
ConfirmButtonRow.Position = UDim2.new(0, 0, 1, -40)
ConfirmButtonRow.BackgroundTransparency = 1
ConfirmButtonRow.ZIndex = 402

ConfirmRowLayout = Instance.new("UIListLayout", ConfirmButtonRow)
ConfirmRowLayout.FillDirection = Enum.FillDirection.Horizontal
ConfirmRowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
ConfirmRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
ConfirmRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
ConfirmRowLayout.Padding = UDim.new(0, 12)

ConfirmCancelBtn = Instance.new("TextButton", ConfirmButtonRow)
ConfirmCancelBtn.Size = UDim2.new(0.5, -6, 1, 0)
ConfirmCancelBtn.BackgroundColor3 = Theme.Card
ConfirmCancelBtn.Text = "Cancel"
ConfirmCancelBtn.TextColor3 = Theme.TextPrimary
ConfirmCancelBtn.Font = Enum.Font.GothamBold
ConfirmCancelBtn.TextSize = IsMobile and 10 or 11
ConfirmCancelBtn.AutoButtonColor = false
ConfirmCancelBtn.LayoutOrder = 1
ConfirmCancelBtn.ZIndex = 403
Instance.new("UICorner", ConfirmCancelBtn).CornerRadius = UDim.new(0, 12)
CancelStroke = Instance.new("UIStroke", ConfirmCancelBtn)
CancelStroke.Color = Theme.Stroke
CancelStroke.Transparency = 0.2
CancelStroke.Thickness = 1

ConfirmExecuteBtn = Instance.new("TextButton", ConfirmButtonRow)
ConfirmExecuteBtn.Size = UDim2.new(0.5, -6, 1, 0)
ConfirmExecuteBtn.BackgroundColor3 = Theme.Accent
ConfirmExecuteBtn.Text = "Execute"
ConfirmExecuteBtn.TextColor3 = Color3.new(1, 1, 1)
ConfirmExecuteBtn.Font = Enum.Font.GothamBold
ConfirmExecuteBtn.TextSize = IsMobile and 10 or 11
ConfirmExecuteBtn.AutoButtonColor = false
ConfirmExecuteBtn.LayoutOrder = 2
ConfirmExecuteBtn.ZIndex = 403
Instance.new("UICorner", ConfirmExecuteBtn).CornerRadius = UDim.new(0, 12)
ConfirmExecuteStroke = Instance.new("UIStroke", ConfirmExecuteBtn)
ConfirmExecuteStroke.Color = Theme.AccentText
ConfirmExecuteStroke.Transparency = 0.65
ConfirmExecuteStroke.Thickness = 1

ApplyInteractiveAnimations(ConfirmCancelBtn, Theme.Card, Theme.CardHover, Theme.BackgroundMain, CancelStroke, CancelStroke.Color, Theme.Accent)
ApplyInteractiveAnimations(ConfirmExecuteBtn, Theme.Accent, Theme.Accent:Lerp(Color3.new(1, 1, 1), 0.18), Theme.Accent:Lerp(Color3.new(0, 0, 0), 0.25))

isConfirming = false
pendingExecuteCallback = nil
function OpenConfirmDialog(scriptName, onExecute)
	if isConfirming or isTransitioning then return end
	isConfirming = true
	pendingExecuteCallback = onExecute
	ConfirmScriptName.Text = scriptName
	ConfirmExecuteBtn.Active = true
	ConfirmExecuteBtn.AutoButtonColor = false
	ConfirmExecuteBtn.Text = "Execute"
	ConfirmOverlay.BackgroundTransparency = 1
	ConfirmOverlay.Visible = true
	ConfirmOverlay.Active = true
	_VH_SafeTween(ConfirmOverlay, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.48 })
	ConfirmBoxScale.Scale = 0.9
	_VH_SafeTween(ConfirmBoxScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
end
function CloseConfirmDialog(shouldExecute)
	if not isConfirming then return end
	ConfirmExecuteBtn.Active = false
	ConfirmOverlay.BackgroundTransparency = 1
	ConfirmOverlay.Visible = false
	ConfirmOverlay.Active = false
	isConfirming = false
	local cb = pendingExecuteCallback
	pendingExecuteCallback = nil
	if shouldExecute and type(cb) == "function" then task.spawn(cb) end
end
_VH_RegConn(ConfirmCancelBtn.Activated:Connect(_VH_CreateDebounce(0.1, function() CloseConfirmDialog(false) end)))
_VH_RegConn(ConfirmExecuteBtn.Activated:Connect(function()
	AttemptActionWithCooldown(function()
		CloseConfirmDialog(true)
	end)
end))
_VH_RegConn(ConfirmOverlay.InputBegan:Connect(function(input)
	if not isConfirming then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		local pos = input.Position
		local bPos, bSize = ConfirmBox.AbsolutePosition, ConfirmBox.AbsoluteSize
		local inside = pos.X >= bPos.X and pos.X <= bPos.X + bSize.X and pos.Y >= bPos.Y and pos.Y <= bPos.Y + bSize.Y
		if not inside then CloseConfirmDialog(false) end
	end
end))
ScriptDetailsOverlay = Instance.new("Frame", ScreenGui)
ScriptDetailsOverlay.Name = "ScriptDetailsOverlay"
ScriptDetailsOverlay.Size = UDim2.new(1, 0, 1, 0)
ScriptDetailsOverlay.BackgroundColor3 = _VH_RGB(0, 0, 0)
ScriptDetailsOverlay.BackgroundTransparency = 1
ScriptDetailsOverlay.Visible = false
ScriptDetailsOverlay.Active = false
ScriptDetailsOverlay.ZIndex = 500
ScriptDetailsBox = Instance.new("Frame", ScriptDetailsOverlay)
ScriptDetailsBox.Size = IsMobile and UDim2.new(0, 322, 0, 470) or UDim2.new(0, 420, 0, 500)
ScriptDetailsBox.Position = UDim2.new(0.5, 0, 0.5, 0)
ScriptDetailsBox.AnchorPoint = Vector2.new(0.5, 0.5)
ScriptDetailsBox.BackgroundColor3 = Color3.new(1, 1, 1)
ScriptDetailsBox.BorderSizePixel = 0
ScriptDetailsBox.ClipsDescendants = true
ScriptDetailsBox.ZIndex = 501
Instance.new("UICorner", ScriptDetailsBox).CornerRadius = UDim.new(0, 18)
ScriptDetailsStroke = Instance.new("UIStroke", ScriptDetailsBox)
ScriptDetailsStroke.Color = Theme.Accent
ScriptDetailsStroke.Transparency = 0.2
ScriptDetailsStroke.Thickness = 0.8
pcall(function() ScriptDetailsStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end)
ScriptDetailsGradient = Instance.new("UIGradient", ScriptDetailsBox)
ScriptDetailsGradient.Rotation = 135
ScriptDetailsGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, _VH_RGB(28, 25, 54)),
	ColorSequenceKeypoint.new(0.55, Theme.BackgroundSecondary),
	ColorSequenceKeypoint.new(1, _VH_RGB(14, 15, 26))
})
ScriptDetailsUIScale = Instance.new("UIScale", ScriptDetailsBox)
ScriptDetailsUIScale.Scale = math.clamp(tonumber(SavedData.Settings.UIScale) or 1, 0.8, 1.2)
do
	local bannerH = IsMobile and 70 or 84
	local thumb = IsMobile and 60 or 72
	local thumbY = bannerH - (IsMobile and 30 or 34)
	local nameY = bannerH + 4
	local nameH = IsMobile and 30 or 34
	local badgeY = nameY + nameH + 2
	local headerH = badgeY + 28
	local textX = 16 + thumb + 12
	local footerH = 64

	ScriptDetailsAccent = Instance.new("Frame", ScriptDetailsBox)
	ScriptDetailsAccent.Size = UDim2.new(1, -32, 0, 1)
	ScriptDetailsAccent.Position = UDim2.new(0, 16, 0, headerH)
	ScriptDetailsAccent.BackgroundColor3 = Theme.Stroke
	ScriptDetailsAccent.BackgroundTransparency = 0.45
	ScriptDetailsAccent.BorderSizePixel = 0
	ScriptDetailsAccent.ZIndex = 503

	ScriptDetailsHeader = Instance.new("Frame", ScriptDetailsBox)
	ScriptDetailsHeader.Size = UDim2.new(1, 0, 0, headerH)
	ScriptDetailsHeader.Position = UDim2.new(0, 0, 0, 0)
	ScriptDetailsHeader.BackgroundTransparency = 1
	ScriptDetailsHeader.ZIndex = 502

	ScriptDetailsBanner = Instance.new("ImageLabel", ScriptDetailsHeader)
	ScriptDetailsBanner.Name = "Banner"
	ScriptDetailsBanner.Size = UDim2.new(1, 0, 0, bannerH)
	ScriptDetailsBanner.BackgroundColor3 = Theme.AccentSoft
	ScriptDetailsBanner.BorderSizePixel = 0
	ScriptDetailsBanner.ScaleType = Enum.ScaleType.Crop
	ScriptDetailsBanner.ImageTransparency = 0.2
	ScriptDetailsBanner.ZIndex = 1
	Instance.new("UICorner", ScriptDetailsBanner).CornerRadius = UDim.new(0, 18)
	ScriptDetailsBannerFade = Instance.new("UIGradient", ScriptDetailsBanner)
	ScriptDetailsBannerFade.Rotation = 90
	ScriptDetailsBannerFade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(0.55, 0.55),
		NumberSequenceKeypoint.new(1, 1)
	})

	ScriptDetailsImageGlow = Instance.new("Frame", ScriptDetailsHeader)
	ScriptDetailsImageGlow.Size = UDim2.new(0, thumb + 10, 0, thumb + 10)
	ScriptDetailsImageGlow.Position = UDim2.new(0, 11, 0, thumbY - 5)
	ScriptDetailsImageGlow.BackgroundColor3 = Theme.Accent
	ScriptDetailsImageGlow.BackgroundTransparency = 0.82
	ScriptDetailsImageGlow.BorderSizePixel = 0
	ScriptDetailsImageGlow.ZIndex = 2
	Instance.new("UICorner", ScriptDetailsImageGlow).CornerRadius = UDim.new(0, 18)

	ScriptDetailsImage = Instance.new("ImageLabel", ScriptDetailsHeader)
	ScriptDetailsImage.Size = UDim2.new(0, thumb, 0, thumb)
	ScriptDetailsImage.Position = UDim2.new(0, 16, 0, thumbY)
	ScriptDetailsImage.BackgroundColor3 = Theme.BackgroundMain
	ScriptDetailsImage.BorderSizePixel = 0
	ScriptDetailsImage.ScaleType = Enum.ScaleType.Crop
	ScriptDetailsImage.ZIndex = 3
	Instance.new("UICorner", ScriptDetailsImage).CornerRadius = UDim.new(0, 14)
	ScriptDetailsImageStroke = Instance.new("UIStroke", ScriptDetailsImage)
	ScriptDetailsImageStroke.Color = Theme.Accent
	ScriptDetailsImageStroke.Transparency = 0.3
	ScriptDetailsImageStroke.Thickness = 1.5

	ScriptDetailsName = Instance.new("TextLabel", ScriptDetailsHeader)
	ScriptDetailsName.Size = UDim2.new(1, -(textX + 16), 0, nameH)
	ScriptDetailsName.Position = UDim2.new(0, textX, 0, nameY)
	ScriptDetailsName.BackgroundTransparency = 1
	ScriptDetailsName.Text = "Script Details"
	ScriptDetailsName.TextColor3 = Theme.TextPrimary
	ScriptDetailsName.Font = Enum.Font.GothamBold
	ScriptDetailsName.TextSize = IsMobile and 13 or 16
	ScriptDetailsName.TextWrapped = true
	ScriptDetailsName.TextTruncate = Enum.TextTruncate.AtEnd
	ScriptDetailsName.TextXAlignment = Enum.TextXAlignment.Left
	ScriptDetailsName.TextYAlignment = Enum.TextYAlignment.Center
	ScriptDetailsName.ZIndex = 3

	ScriptDetailsBadgeRow = Instance.new("Frame", ScriptDetailsHeader)
	ScriptDetailsBadgeRow.Size = UDim2.new(1, -(textX + 16), 0, 20)
	ScriptDetailsBadgeRow.Position = UDim2.new(0, textX, 0, badgeY)
	ScriptDetailsBadgeRow.BackgroundTransparency = 1
	ScriptDetailsBadgeRow.ZIndex = 3
	ScriptDetailsBadgeLayout = Instance.new("UIListLayout", ScriptDetailsBadgeRow)
	ScriptDetailsBadgeLayout.FillDirection = Enum.FillDirection.Horizontal
	ScriptDetailsBadgeLayout.SortOrder = Enum.SortOrder.LayoutOrder
	ScriptDetailsBadgeLayout.Padding = UDim.new(0, 6)
	ScriptDetailsBadgeLayout.VerticalAlignment = Enum.VerticalAlignment.Center

	ScriptDetailsBadge = Instance.new("Frame", ScriptDetailsBadgeRow)
	ScriptDetailsBadge.Size = UDim2.new(0, IsMobile and 82 or 94, 0, 20)
	ScriptDetailsBadge.BackgroundColor3 = _VH_RGB(104, 72, 235)
	ScriptDetailsBadge.BorderSizePixel = 0
	ScriptDetailsBadge.Visible = false
	ScriptDetailsBadge.LayoutOrder = 1
	ScriptDetailsBadge.ZIndex = 3
	Instance.new("UICorner", ScriptDetailsBadge).CornerRadius = UDim.new(0, 10)
	ScriptDetailsBadgeText = Instance.new("TextLabel", ScriptDetailsBadge)
	ScriptDetailsBadgeText.Size = UDim2.new(1, 0, 1, 0)
	ScriptDetailsBadgeText.BackgroundTransparency = 1
	ScriptDetailsBadgeText.TextColor3 = _VH_RGB(255, 255, 255)
	ScriptDetailsBadgeText.Font = Enum.Font.GothamBold
	ScriptDetailsBadgeText.TextSize = 8
	ScriptDetailsBadgeText.TextXAlignment = Enum.TextXAlignment.Center
	ScriptDetailsBadgeText.ZIndex = 4

	ScriptDetailsTagBadge = Instance.new("Frame", ScriptDetailsBadgeRow)
	ScriptDetailsTagBadge.Size = UDim2.new(0, IsMobile and 78 or 88, 0, 20)
	ScriptDetailsTagBadge.BackgroundColor3 = _VH_RGB(50, 54, 82)
	ScriptDetailsTagBadge.BorderSizePixel = 0
	ScriptDetailsTagBadge.Visible = false
	ScriptDetailsTagBadge.LayoutOrder = 2
	ScriptDetailsTagBadge.ZIndex = 3
	Instance.new("UICorner", ScriptDetailsTagBadge).CornerRadius = UDim.new(0, 10)
	ScriptDetailsTagBadgeText = Instance.new("TextLabel", ScriptDetailsTagBadge)
	ScriptDetailsTagBadgeText.Size = UDim2.new(1, 0, 1, 0)
	ScriptDetailsTagBadgeText.BackgroundTransparency = 1
	ScriptDetailsTagBadgeText.TextColor3 = _VH_RGB(255, 255, 255)
	ScriptDetailsTagBadgeText.Font = Enum.Font.GothamBold
	ScriptDetailsTagBadgeText.TextSize = 8
	ScriptDetailsTagBadgeText.TextXAlignment = Enum.TextXAlignment.Center
	ScriptDetailsTagBadgeText.ZIndex = 4

	ScriptDetailsClose = Instance.new("TextButton", ScriptDetailsHeader)
	ScriptDetailsClose.Size = UDim2.new(0, 30, 0, 30)
	ScriptDetailsClose.Position = UDim2.new(1, -44, 0, 12)
	ScriptDetailsClose.BackgroundColor3 = Theme.BackgroundMain
	ScriptDetailsClose.BackgroundTransparency = 0.2
	ScriptDetailsClose.BorderSizePixel = 0
	ScriptDetailsClose.AutoButtonColor = false
	ScriptDetailsClose.Text = ""
	ScriptDetailsClose.ZIndex = 5
	CreateVeloxIcon(ScriptDetailsClose, VeloxIcons.Close, 13, Theme.TextPrimary, UDim2.new(0.5, -6.5, 0.5, -6.5), nil, 1, "CloseIcon")
	Instance.new("UICorner", ScriptDetailsClose).CornerRadius = UDim.new(1, 0)
	ScriptDetailsCloseStroke = Instance.new("UIStroke", ScriptDetailsClose)
	ScriptDetailsCloseStroke.Color = Theme.Stroke
	ScriptDetailsCloseStroke.Transparency = 0.2
	ApplyInteractiveAnimations(ScriptDetailsClose, Theme.BackgroundMain, Theme.CardHover, Theme.BackgroundSecondary, ScriptDetailsCloseStroke, Theme.Stroke, Theme.Accent)

	ScriptDetailsContent = Instance.new("ScrollingFrame", ScriptDetailsBox)
	ScriptDetailsContent.Size = UDim2.new(1, -32, 1, -(headerH + 6 + footerH))
	ScriptDetailsContent.Position = UDim2.new(0, 16, 0, headerH + 6)
	ScriptDetailsContent.BackgroundTransparency = 1
	ScriptDetailsContent.BorderSizePixel = 0
	ScriptDetailsContent.ScrollBarThickness = 3
	ScriptDetailsContent.ScrollBarImageColor3 = Theme.Stroke
	ScriptDetailsContent.AutomaticCanvasSize = Enum.AutomaticSize.None
	ScriptDetailsContent.CanvasSize = UDim2.new(0, 0, 0, 0)
	ScriptDetailsContent.ClipsDescendants = true
	ScriptDetailsContent.ZIndex = 502
	ScriptDetailsLayout = Instance.new("UIListLayout", ScriptDetailsContent)
	ScriptDetailsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	ScriptDetailsLayout.Padding = UDim.new(0, 10)
	local ScriptDetailsCanvasSyncQueued = false
	function _VH_SyncScriptDetailsCanvas()
		if isDestroying or not ScriptDetailsContent or not ScriptDetailsContent.Parent or not ScriptDetailsLayout then return end
		local scale = ScriptDetailsUIScale and tonumber(ScriptDetailsUIScale.Scale) or 1
		if not scale or scale <= 0 then scale = 1 end
		local windowHeight = ScriptDetailsContent.AbsoluteWindowSize.Y / scale
		local contentHeight = ScriptDetailsLayout.AbsoluteContentSize.Y / scale
		local canvasHeight = math.max(windowHeight, math.ceil(contentHeight + 4))
		if math.abs(ScriptDetailsContent.CanvasSize.Y.Offset - canvasHeight) > 1 then
			ScriptDetailsContent.CanvasSize = UDim2.new(0, 0, 0, canvasHeight)
		end
		local maxScroll = math.max(0, canvasHeight - windowHeight)
		if ScriptDetailsContent.CanvasPosition.Y > maxScroll then
			ScriptDetailsContent.CanvasPosition = Vector2.new(0, maxScroll)
		end
	end
	function _VH_QueueScriptDetailsCanvasSync()
		if ScriptDetailsCanvasSyncQueued or isDestroying then return end
		ScriptDetailsCanvasSyncQueued = true
		task.defer(function()
			ScriptDetailsCanvasSyncQueued = false
			_VH_SyncScriptDetailsCanvas()
		end)
	end
	_VH_RegConn(ScriptDetailsLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(_VH_QueueScriptDetailsCanvasSync))
	_VH_RegConn(ScriptDetailsContent:GetPropertyChangedSignal("AbsoluteSize"):Connect(_VH_QueueScriptDetailsCanvasSync))
	pcall(function() _VH_RegConn(ScriptDetailsContent:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(_VH_QueueScriptDetailsCanvasSync)) end)
	if ScriptDetailsUIScale and ScriptDetailsUIScale.Parent then
		_VH_RegConn(ScriptDetailsUIScale:GetPropertyChangedSignal("Scale"):Connect(_VH_QueueScriptDetailsCanvasSync))
	end
	_VH_QueueScriptDetailsCanvasSync()

	ScriptDetailsAbout = Instance.new("Frame", ScriptDetailsContent)
	ScriptDetailsAbout.Size = UDim2.new(1, -2, 0, 0)
	ScriptDetailsAbout.AutomaticSize = Enum.AutomaticSize.Y
	ScriptDetailsAbout.BackgroundColor3 = Theme.Card
	ScriptDetailsAbout.BorderSizePixel = 0
	ScriptDetailsAbout.LayoutOrder = 1
	Instance.new("UICorner", ScriptDetailsAbout).CornerRadius = UDim.new(0, 12)
	ScriptDetailsAboutStroke = Instance.new("UIStroke", ScriptDetailsAbout)
	ScriptDetailsAboutStroke.Color = Theme.Stroke
	ScriptDetailsAboutStroke.Transparency = 0.6
	ScriptDetailsAboutPad = Instance.new("UIPadding", ScriptDetailsAbout)
	ScriptDetailsAboutPad.PaddingTop = UDim.new(0, 12)
	ScriptDetailsAboutPad.PaddingBottom = UDim.new(0, 12)
	ScriptDetailsAboutPad.PaddingLeft = UDim.new(0, 14)
	ScriptDetailsAboutPad.PaddingRight = UDim.new(0, 14)
	ScriptDetailsAboutLayout = Instance.new("UIListLayout", ScriptDetailsAbout)
	ScriptDetailsAboutLayout.SortOrder = Enum.SortOrder.LayoutOrder
	ScriptDetailsAboutLayout.Padding = UDim.new(0, 6)
	ScriptDetailsAboutLabel = Instance.new("TextLabel", ScriptDetailsAbout)
	ScriptDetailsAboutLabel.Size = UDim2.new(1, 0, 0, 10)
	ScriptDetailsAboutLabel.BackgroundTransparency = 1
	ScriptDetailsAboutLabel.Text = "ABOUT"
	ScriptDetailsAboutLabel.TextColor3 = Theme.AccentText
	ScriptDetailsAboutLabel.Font = Enum.Font.GothamBold
	ScriptDetailsAboutLabel.TextSize = 8
	ScriptDetailsAboutLabel.TextXAlignment = Enum.TextXAlignment.Left
	ScriptDetailsAboutLabel.LayoutOrder = 1
	ScriptDetailsDescription = Instance.new("TextLabel", ScriptDetailsAbout)
	ScriptDetailsDescription.Size = UDim2.new(1, 0, 0, 0)
	ScriptDetailsDescription.AutomaticSize = Enum.AutomaticSize.Y
	ScriptDetailsDescription.BackgroundTransparency = 1
	ScriptDetailsDescription.TextColor3 = Theme.TextSecondary
	ScriptDetailsDescription.Font = Enum.Font.Gotham
	ScriptDetailsDescription.TextSize = IsMobile and 10 or 12
	ScriptDetailsDescription.TextWrapped = true
	ScriptDetailsDescription.TextXAlignment = Enum.TextXAlignment.Left
	ScriptDetailsDescription.TextYAlignment = Enum.TextYAlignment.Top
	ScriptDetailsDescription.LayoutOrder = 2

	ScriptDetailsMeta = Instance.new("Frame", ScriptDetailsContent)
	ScriptDetailsMeta.Size = UDim2.new(1, -2, 0, 0)
	ScriptDetailsMeta.AutomaticSize = Enum.AutomaticSize.Y
	ScriptDetailsMeta.BackgroundTransparency = 1
	ScriptDetailsMeta.BorderSizePixel = 0
	ScriptDetailsMeta.LayoutOrder = 2
	ScriptDetailsMetaLayout = Instance.new("UIGridLayout", ScriptDetailsMeta)
	ScriptDetailsMetaLayout.SortOrder = Enum.SortOrder.LayoutOrder
	ScriptDetailsMetaLayout.FillDirection = Enum.FillDirection.Horizontal
	ScriptDetailsMetaLayout.CellSize = UDim2.new(0.5, -4, 0, IsMobile and 40 or 44)
	ScriptDetailsMetaLayout.CellPadding = UDim2.new(0, 8, 0, 8)

	ScriptDetailsTagsFrame = Instance.new("Frame", ScriptDetailsContent)
	ScriptDetailsTagsFrame.Size = UDim2.new(1, -2, 0, 0)
	ScriptDetailsTagsFrame.AutomaticSize = Enum.AutomaticSize.Y
	ScriptDetailsTagsFrame.BackgroundColor3 = Theme.Card
	ScriptDetailsTagsFrame.BorderSizePixel = 0
	ScriptDetailsTagsFrame.LayoutOrder = 3
	Instance.new("UICorner", ScriptDetailsTagsFrame).CornerRadius = UDim.new(0, 12)
	ScriptDetailsTagsStroke = Instance.new("UIStroke", ScriptDetailsTagsFrame)
	ScriptDetailsTagsStroke.Color = Theme.Stroke
	ScriptDetailsTagsStroke.Transparency = 0.6
	ScriptDetailsTagsPad = Instance.new("UIPadding", ScriptDetailsTagsFrame)
	ScriptDetailsTagsPad.PaddingTop = UDim.new(0, 12)
	ScriptDetailsTagsPad.PaddingBottom = UDim.new(0, 12)
	ScriptDetailsTagsPad.PaddingLeft = UDim.new(0, 14)
	ScriptDetailsTagsPad.PaddingRight = UDim.new(0, 14)
	ScriptDetailsTagsLayout = Instance.new("UIListLayout", ScriptDetailsTagsFrame)
	ScriptDetailsTagsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	ScriptDetailsTagsLayout.Padding = UDim.new(0, 8)
	ScriptDetailsTagsLabel = Instance.new("TextLabel", ScriptDetailsTagsFrame)
	ScriptDetailsTagsLabel.Size = UDim2.new(1, 0, 0, 10)
	ScriptDetailsTagsLabel.BackgroundTransparency = 1
	ScriptDetailsTagsLabel.Text = "TAGS"
	ScriptDetailsTagsLabel.TextColor3 = Theme.AccentText
	ScriptDetailsTagsLabel.Font = Enum.Font.GothamBold
	ScriptDetailsTagsLabel.TextSize = 8
	ScriptDetailsTagsLabel.TextXAlignment = Enum.TextXAlignment.Left
	ScriptDetailsTagsLabel.LayoutOrder = 1
	ScriptDetailsTagChips = Instance.new("Frame", ScriptDetailsTagsFrame)
	ScriptDetailsTagChips.Size = UDim2.new(1, 0, 0, 0)
	ScriptDetailsTagChips.AutomaticSize = Enum.AutomaticSize.Y
	ScriptDetailsTagChips.BackgroundTransparency = 1
	ScriptDetailsTagChips.LayoutOrder = 2
	ScriptDetailsTagChipsLayout = Instance.new("UIListLayout", ScriptDetailsTagChips)
	ScriptDetailsTagChipsLayout.FillDirection = Enum.FillDirection.Horizontal
	ScriptDetailsTagChipsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	ScriptDetailsTagChipsLayout.Padding = UDim.new(0, 6)
	ScriptDetailsTagsWrapOk = pcall(function() ScriptDetailsTagChipsLayout.Wraps = true end)
	ScriptDetailsTagsText = Instance.new("TextLabel", ScriptDetailsTagsFrame)
	ScriptDetailsTagsText.Size = UDim2.new(1, 0, 0, 0)
	ScriptDetailsTagsText.AutomaticSize = Enum.AutomaticSize.Y
	ScriptDetailsTagsText.BackgroundTransparency = 1
	ScriptDetailsTagsText.TextColor3 = Theme.TextPrimary
	ScriptDetailsTagsText.Font = Enum.Font.GothamMedium
	ScriptDetailsTagsText.TextSize = 10
	ScriptDetailsTagsText.TextWrapped = true
	ScriptDetailsTagsText.TextXAlignment = Enum.TextXAlignment.Left
	ScriptDetailsTagsText.TextYAlignment = Enum.TextYAlignment.Top
	ScriptDetailsTagsText.LayoutOrder = 3

	ScriptDetailsActions = Instance.new("Frame", ScriptDetailsBox)
	ScriptDetailsActions.Size = UDim2.new(1, -32, 0, 40)
	ScriptDetailsActions.Position = UDim2.new(0, 16, 1, -54)
	ScriptDetailsActions.BackgroundTransparency = 1
	ScriptDetailsActions.ZIndex = 503
	ScriptDetailsCloseBottom = Instance.new("TextButton", ScriptDetailsActions)
	ScriptDetailsCloseBottom.Size = UDim2.new(1, 0, 1, 0)
	ScriptDetailsCloseBottom.BackgroundColor3 = Theme.Accent
	ScriptDetailsCloseBottom.BorderSizePixel = 0
	ScriptDetailsCloseBottom.AutoButtonColor = false
	ScriptDetailsCloseBottom.Text = "Close"
	ScriptDetailsCloseBottom.TextColor3 = _VH_RGB(255, 255, 255)
	ScriptDetailsCloseBottom.Font = Enum.Font.GothamBold
	ScriptDetailsCloseBottom.TextSize = 11
	ScriptDetailsCloseBottom.ZIndex = 504
	Instance.new("UICorner", ScriptDetailsCloseBottom).CornerRadius = UDim.new(0, 12)
	ScriptDetailsCloseBottomStroke = Instance.new("UIStroke", ScriptDetailsCloseBottom)
	ScriptDetailsCloseBottomStroke.Color = Theme.Accent
	ApplyInteractiveAnimations(ScriptDetailsCloseBottom, Theme.Accent, _VH_RGB(142, 112, 255), _VH_RGB(100, 70, 225), ScriptDetailsCloseBottomStroke, Theme.Accent, Theme.Accent)

	if IsChristmas then
		for i = 1, 13 do
			local capSize = 8 + ((i * 7) % 5) * 2
			local cap = Instance.new("Frame", ScriptDetailsBox)
			cap.Name = "SnowCap"
			cap.Size = UDim2.new(0, capSize, 0, capSize)
			cap.AnchorPoint = Vector2.new(0.5, 0.5)
			cap.Position = UDim2.new(0.06 + (i - 1) * 0.0733, 0, 0, 0)
			cap.BackgroundColor3 = Color3.fromRGB(244, 250, 252)
			cap.BackgroundTransparency = 0.05
			cap.BorderSizePixel = 0
			cap.Active = false
			cap.ZIndex = 510
			Instance.new("UICorner", cap).CornerRadius = UDim.new(1, 0)
		end
	end
end
function _VH_SetDetailsMetaRow(order, labelText, valueText, valueColor)
	local tile = Instance.new("Frame", ScriptDetailsMeta)
	tile.BackgroundColor3 = Theme.Card
	tile.BorderSizePixel = 0
	tile.LayoutOrder = order
	tile.ZIndex = 502
	Instance.new("UICorner", tile).CornerRadius = UDim.new(0, 11)
	local tileStroke = Instance.new("UIStroke", tile)
	tileStroke.Color = Theme.Stroke
	tileStroke.Transparency = 0.6
	local pip = Instance.new("Frame", tile)
	pip.Size = UDim2.new(0, 3, 0, IsMobile and 18 or 20)
	pip.Position = UDim2.new(0, 0, 0.5, -(IsMobile and 9 or 10))
	pip.BackgroundColor3 = valueColor or Theme.Stroke
	pip.BorderSizePixel = 0
	pip.ZIndex = 503
	Instance.new("UICorner", pip).CornerRadius = UDim.new(1, 0)
	local label = Instance.new("TextLabel", tile)
	label.Size = UDim2.new(1, -22, 0, 10)
	label.Position = UDim2.new(0, 12, 0, IsMobile and 7 or 8)
	label.BackgroundTransparency = 1
	label.Text = string.upper(tostring(labelText))
	label.TextColor3 = Theme.TextSecondary
	label.Font = Enum.Font.GothamBold
	label.TextSize = 8
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.ZIndex = 503
	local value = Instance.new("TextLabel", tile)
	value.Size = UDim2.new(1, -22, 0, 16)
	value.Position = UDim2.new(0, 12, 0, IsMobile and 19 or 22)
	value.BackgroundTransparency = 1
	value.Text = tostring(valueText)
	value.TextColor3 = valueColor or Theme.TextPrimary
	value.Font = Enum.Font.GothamBold
	value.TextSize = IsMobile and 10 or 11
	value.TextXAlignment = Enum.TextXAlignment.Left
	value.TextTruncate = Enum.TextTruncate.AtEnd
	value.ZIndex = 503
	return tile
end
function _VH_ClearDetailsTagChips()
	for _, child in ipairs(ScriptDetailsTagChips:GetChildren()) do
		if child:IsA("Frame") then child:Destroy() end
	end
end
function _VH_AddDetailsTagChip(tagText, order)
	local chip = Instance.new("Frame", ScriptDetailsTagChips)
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.Size = UDim2.new(0, 0, 0, 22)
	chip.BackgroundColor3 = Theme.AccentSoft
	chip.BorderSizePixel = 0
	chip.LayoutOrder = order
	chip.ZIndex = 503
	Instance.new("UICorner", chip).CornerRadius = UDim.new(1, 0)
	local chipStroke = Instance.new("UIStroke", chip)
	chipStroke.Color = Theme.Accent
	chipStroke.Transparency = 0.65
	local chipPad = Instance.new("UIPadding", chip)
	chipPad.PaddingLeft = UDim.new(0, 10)
	chipPad.PaddingRight = UDim.new(0, 10)
	local chipLabel = Instance.new("TextLabel", chip)
	chipLabel.AutomaticSize = Enum.AutomaticSize.X
	chipLabel.Size = UDim2.new(0, 0, 1, 0)
	chipLabel.BackgroundTransparency = 1
	chipLabel.Text = tagText
	chipLabel.TextColor3 = Theme.AccentText
	chipLabel.Font = Enum.Font.GothamMedium
	chipLabel.TextSize = 9
	chipLabel.ZIndex = 504
	return chip
end
function _VH_ClearDetailsMetadata()
	for _, child in ipairs(ScriptDetailsMeta:GetChildren()) do
		if child:IsA("Frame") then child:Destroy() end
	end
end
function _VH_CloseScriptDetails()
	ScriptDetailsOverlay.Visible = false
	ScriptDetailsOverlay.Active = false
	ScriptDetailsOverlay.BackgroundTransparency = 1
end
function _VH_OpenScriptDetails(data, entry)
	if isDestroying or type(data) ~= "table" or not ScriptDetailsOverlay then return end
	ScriptDetailsImage.Image = type(data.ImageAssetId) == "string" and data.ImageAssetId or ""
	ScriptDetailsBanner.Image = ScriptDetailsImage.Image
	ScriptDetailsName.Text = tostring(data.Name or "Unnamed Script")
	local recommendationKind = entry and tostring(entry.RecommendationType or "") or ""
	local recommended = entry and entry.Recommended == true
	ScriptDetailsBadge.Visible = recommended
	ScriptDetailsBadgeText.Text = recommendationKind == "SMART" and "YOU MAY LIKE" or "FOR YOU"
	ScriptDetailsBadge.BackgroundColor3 = recommendationKind == "SMART" and _VH_RGB(104, 72, 235) or _VH_RGB(88, 60, 205)
	local quickStatus = NormalizeTagType(data.TagType)
	ScriptDetailsTagBadgeText.Text = quickStatus ~= "NONE" and quickStatus or "STANDARD"
	ScriptDetailsTagBadge.Visible = quickStatus ~= "NONE"
	local tagBadgeConfig = TagTypeConfig[quickStatus] or TagTypeConfig.NONE
	ScriptDetailsTagBadge.BackgroundColor3 = tagBadgeConfig.BadgeColor
	ScriptDetailsDescription.Text = type(data.Description) == "string" and data.Description ~= "" and data.Description or "No description provided."
	_VH_ClearDetailsMetadata()
	local compatibility = IsScriptCompatible(data)
	local placeId = tonumber(data.PlaceId) or 0
	local gameText = placeId == 0 and "Any game" or (placeId == PlaceId and "Current game" or "PlaceId " .. tostring(placeId))
	_VH_SetDetailsMetaRow(1, "Category", type(data.Category) == "string" and data.Category ~= "" and data.Category or "General")
	_VH_SetDetailsMetaRow(2, "Author", type(data.Author) == "string" and data.Author ~= "" and data.Author or "Not specified")
	_VH_SetDetailsMetaRow(3, "Updated", FormatLastUpdatedLabel(data.LastUpdated))
	_VH_SetDetailsMetaRow(4, "Game", gameText, placeId == 0 and Theme.Success or (placeId == PlaceId and Theme.Success or Theme.Warning))
	_VH_SetDetailsMetaRow(5, "Compatibility", compatibility and "Compatible" or "Configured for another game", compatibility and Theme.Success or Theme.Warning)
	local entryId = entry and entry.Id
	local favorited = (entryId ~= nil and SavedData.Favorites[entryId]) and true or false
	_VH_SetDetailsMetaRow(6, "Favorite", favorited and "Favorited" or "Not favorited", favorited and _VH_RGB(250, 204, 21) or Theme.TextPrimary)
	local autoOn = compatibility and entryId ~= nil and _VH_IsAutoExecuteActive(entryId)
	_VH_SetDetailsMetaRow(7, "Auto Execute", autoOn and "ON" or "OFF", autoOn and Theme.Success or Theme.TextPrimary)
	local tagTypeValue = NormalizeTagType(data.TagType)
	_VH_SetDetailsMetaRow(8, "Status", tagTypeValue ~= "NONE" and tagTypeValue or "Standard")
	local tagValues = _VH_NormalizeRecommendationList(data.Tags)
	_VH_ClearDetailsTagChips()
	local useChips = ScriptDetailsTagsWrapOk and #tagValues > 0
	ScriptDetailsTagChips.Visible = useChips
	ScriptDetailsTagsText.Visible = not useChips
	if useChips then
		for index, tagName in ipairs(tagValues) do
			if index > 14 then break end
			_VH_AddDetailsTagChip(tostring(tagName), index)
		end
	else
		ScriptDetailsTagsText.Text = #tagValues > 0 and table.concat(tagValues, "  •  ") or "No tags"
		ScriptDetailsTagsText.TextColor3 = #tagValues > 0 and Theme.TextPrimary or Theme.TextSecondary
	end
	ScriptDetailsContent.CanvasPosition = Vector2.new(0, 0)
	_VH_QueueScriptDetailsCanvasSync()
	local camera = workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
	local uiScale = math.max(0.8, math.min(1.2, tonumber(ScriptDetailsUIScale.Scale) or 1))
	local baseWidth = IsMobile and 322 or 420
	local baseHeight = IsMobile and 470 or 500
	local fittedWidth = math.min(baseWidth, math.max(240, (viewport.X - 24) / uiScale))
	local fittedHeight = math.min(baseHeight, math.max(260, (viewport.Y - 24) / uiScale))
	ScriptDetailsBox.Size = UDim2.fromOffset(fittedWidth, fittedHeight)
	ScriptDetailsOverlay.BackgroundTransparency = 1
	ScriptDetailsOverlay.Visible = true
	ScriptDetailsOverlay.Active = true
	_VH_SafeTween(ScriptDetailsOverlay, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.5 })
	local detailsTargetScale = math.clamp(tonumber(SavedData.Settings.UIScale) or 1, 0.8, 1.2)
	ScriptDetailsUIScale.Scale = detailsTargetScale * 0.92
	_VH_SafeTween(ScriptDetailsUIScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = detailsTargetScale })
end
_VH_RegConn(ScriptDetailsClose.Activated:Connect(_VH_CreateDebounce(0.1, _VH_CloseScriptDetails)))
_VH_RegConn(ScriptDetailsCloseBottom.Activated:Connect(_VH_CreateDebounce(0.1, _VH_CloseScriptDetails)))
_VH_RegConn(ScriptDetailsOverlay.InputBegan:Connect(function(input)
	if not ScriptDetailsOverlay.Visible then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		local pos = input.Position
		local bPos, bSize = ScriptDetailsBox.AbsolutePosition, ScriptDetailsBox.AbsoluteSize
		local inside = pos.X >= bPos.X and pos.X <= bPos.X + bSize.X and pos.Y >= bPos.Y and pos.Y <= bPos.Y + bSize.Y
		if not inside then _VH_CloseScriptDetails() end
	end
end))
ToggleKeybind = Enum.KeyCode.RightControl
savedKeyCode = _VH_IsValidKeyName(SavedData.ToggleKeybind) and Enum.KeyCode[SavedData.ToggleKeybind] or nil
if savedKeyCode then ToggleKeybind = savedKeyCode else SavedData.ToggleKeybind = ToggleKeybind.Name end
KeybindButtonRef = nil
function BindToggleKey(keyCode)
	if ToggleKeybindConnection then
		_VH_UnregConn(ToggleKeybindConnection)
		ToggleKeybindConnection = nil
	end
	ToggleKeybindConnection = _VH_RegConn(UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or isConfirming or IsBindingKey or isTransitioning or isDestroying then return end
		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == keyCode then
			if SearchInput and SearchInput:IsFocused() then
				SearchInput:ReleaseFocus()
			end
			ToggleUI()
		end
	end))
end
BindToggleKey(ToggleKeybind)
_VH_RegConn(UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if isConfirming then
		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Escape then
			CloseConfirmDialog(false)
			return
		end
	elseif ScriptDetailsOverlay and ScriptDetailsOverlay.Visible then
		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Escape then
			_VH_CloseScriptDetails()
		end
	end
end))
function CloseUI()
	if isDestroying then return end
	if SearchInput and SearchInput.Parent then pcall(function() SearchInput:ReleaseFocus() end) end
	local cleanup = GlobalEnv[_G_Identifier]
	if type(cleanup) == "function" then
		local ok, err = pcall(cleanup)
		if not ok then
			_VH_Log("error", "unload cleanup failed: " .. tostring(err))
			pcall(_VH_CleanUpMemory)
			if ScreenGui and ScreenGui.Parent then pcall(function() ScreenGui:Destroy() end) end
		end
	else
		pcall(_VH_CleanUpMemory)
		if ScreenGui and ScreenGui.Parent then pcall(function() ScreenGui:Destroy() end) end
	end
end
HeaderContainer = Instance.new("Frame", MainContent)
HeaderContainer.Size = UDim2.new(1, -28, 0, IsMobile and 48 or 56)
HeaderContainer.Position = UDim2.new(0, 14, 0, IsMobile and 6 or 10)
HeaderContainer.BackgroundTransparency = 1
HeaderContainer.Active = true
mainDragStart, mainStartPos = nil, nil
function _VH_BeginPanelDrag(input)
	if isDestroying or activeMainDragInput then return end
	activeMainDragInput = input
	mainDragStart = input.Position
	mainStartPos = MainPanel.Position
	if mainDragConnection then _VH_UnregConn(mainDragConnection); mainDragConnection = nil end
	mainDragConnection = _VH_RegConn(UserInputService.InputChanged:Connect(function(moveInput)
		if isDestroying then return end
		if moveInput == activeMainDragInput or moveInput.UserInputType == Enum.UserInputType.MouseMovement then
			local delta = moveInput.Position - mainDragStart
			local camera = workspace.CurrentCamera
			local viewport = camera and camera.ViewportSize or Vector2.new(1920, 1080)
			local targetX = mainStartPos.X.Scale * viewport.X + mainStartPos.X.Offset + delta.X
			local targetY = mainStartPos.Y.Scale * viewport.Y + mainStartPos.Y.Offset + delta.Y
			local halfX = MainPanel.AbsoluteSize.X * MainPanel.AnchorPoint.X
			local halfY = MainPanel.AbsoluteSize.Y * MainPanel.AnchorPoint.Y
			targetX = math.max(halfX, math.min(targetX, math.max(halfX, viewport.X - (MainPanel.AbsoluteSize.X - halfX))))
			targetY = math.max(halfY, math.min(targetY, math.max(halfY, viewport.Y - (MainPanel.AbsoluteSize.Y - halfY))))
			MainPanel.Position = UDim2.new(0, targetX, 0, targetY)
		end
	end))
end
_VH_RegConn(HeaderContainer.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		_VH_BeginPanelDrag(input)
	end
end))
_VH_RegConn(SidebarDragHandle.InputBegan:Connect(function(input)
	if not SidebarDragHandle.Visible then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		_VH_BeginPanelDrag(input)
	end
end))
_VH_RegConn(UserInputService.InputEnded:Connect(function(input)
	if isDestroying then return end
	if activeMainDragInput and (input == activeMainDragInput or input.UserInputType == Enum.UserInputType.MouseButton1) then
		activeMainDragInput = nil
		if mainDragConnection then
			_VH_UnregConn(mainDragConnection)
			mainDragConnection = nil
		end
		if OriginalCache[MainPanel] then OriginalCache[MainPanel].Position = MainPanel.Position end
	end
	if activeFloatDragInput and (input == activeFloatDragInput or input.UserInputType == Enum.UserInputType.MouseButton1) then
		activeFloatDragInput = nil
		if floatDragConnection then
			_VH_UnregConn(floatDragConnection)
			floatDragConnection = nil
		end
		if floatStart then
			local dist = (input.Position - floatStart).Magnitude
			if dist < 12 then
				ToggleUI()
			else
				if OriginalCache[FloatingBtn] then OriginalCache[FloatingBtn].Position = FloatingBtn.Position end
			end
		end
	end
end))
LeftHeaderFrame = Instance.new("Frame", HeaderContainer)
LeftHeaderFrame.Size = UDim2.new(0.6, 0, 1, 0); LeftHeaderFrame.BackgroundTransparency = 1; LeftHeaderFrame.Active = false
LHLay = Instance.new("UIListLayout", LeftHeaderFrame)
LHLay.SortOrder = Enum.SortOrder.LayoutOrder; LHLay.Padding = UDim.new(0, 4); LHLay.VerticalAlignment = Enum.VerticalAlignment.Center
TopLeftRow = Instance.new("Frame", LeftHeaderFrame)
TopLeftRow.Size = UDim2.new(1, 0, 0, 24); TopLeftRow.BackgroundTransparency = 1; TopLeftRow.LayoutOrder = 1
TLRowLay = Instance.new("UIListLayout", TopLeftRow)
TLRowLay.FillDirection = Enum.FillDirection.Horizontal; TLRowLay.SortOrder = Enum.SortOrder.LayoutOrder; TLRowLay.Padding = UDim.new(0, 8); TLRowLay.VerticalAlignment = Enum.VerticalAlignment.Center
Title = Instance.new("TextLabel", TopLeftRow)
Title.AutomaticSize = Enum.AutomaticSize.X; Title.Size = UDim2.new(0, 0, 1, 0); Title.BackgroundTransparency = 1
Title.Text = "Velox Hub"; Title.TextColor3 = Theme.TextPrimary
Title.Font = Enum.Font.GothamBold; Title.TextSize = IsMobile and 16 or 19; Title.LayoutOrder = 1
StatusDot = Instance.new("Frame", TopLeftRow)
StatusDot.Size = UDim2.new(0, 8, 0, 8); StatusDot.LayoutOrder = 2
Instance.new("UICorner", StatusDot).CornerRadius = UDim.new(1, 0)
StatusText = Instance.new("TextLabel", TopLeftRow)
StatusText.AutomaticSize = Enum.AutomaticSize.X; StatusText.Size = UDim2.new(0, 0, 1, 0); StatusText.BackgroundTransparency = 1
StatusText.Font = Enum.Font.GothamBold; StatusText.TextSize = 11; StatusText.LayoutOrder = 3
HubStatusKey = "Online"
function SetHubStatus(key, color, category)
	local nextKey = tostring(key or "Online")
	local nextColor = color or Theme.Success
	if category == "Games" or category == "Utilities" then
		CatalogStatusByCategory[category] = { Key = nextKey, Color = nextColor }
		if category ~= currentScriptCategory then return end
	end
	HubStatusKey = nextKey
	StatusDot.BackgroundColor3 = nextColor
	StatusText.Text = L(HubStatusKey)
	StatusText.TextColor3 = nextColor
	StatusText:SetAttribute("VeloxTranslationKey", HubStatusKey)
end
function _VH_ApplyCatalogStatus(category, fallbackKey, fallbackColor)
	local savedStatus = CatalogStatusByCategory[category]
	if savedStatus then
		SetHubStatus(savedStatus.Key, savedStatus.Color, category)
	else
		SetHubStatus(fallbackKey or "Connecting...", fallbackColor or Theme.Warning, category)
	end
end
BtmLeftRow = Instance.new("Frame", LeftHeaderFrame)
BtmLeftRow.Size = UDim2.new(1, 0, 0, 14); BtmLeftRow.BackgroundTransparency = 1; BtmLeftRow.LayoutOrder = 2
BLRowLay = Instance.new("UIListLayout", BtmLeftRow)
BLRowLay.FillDirection = Enum.FillDirection.Horizontal; BLRowLay.SortOrder = Enum.SortOrder.LayoutOrder; BLRowLay.Padding = UDim.new(0, 6)
VersionLabel = Instance.new("TextLabel", BtmLeftRow)
VersionLabel.AutomaticSize = Enum.AutomaticSize.X; VersionLabel.Size = UDim2.new(0, 0, 1, 0)
VersionLabel.BackgroundTransparency = 1; VersionLabel.Text = "v" .. HubVersion .. " | " .. _VH_GetExecutorName()
VersionLabel.TextColor3 = Theme.Accent; VersionLabel.Font = Enum.Font.GothamMedium; VersionLabel.TextSize = IsMobile and 10 or 12; VersionLabel.LayoutOrder = 1
DiagnosticsLabel = Instance.new("TextLabel", BtmLeftRow)
DiagnosticsLabel.AutomaticSize = Enum.AutomaticSize.X; DiagnosticsLabel.Size = UDim2.new(0, 0, 1, 0); DiagnosticsLabel.BackgroundTransparency = 1
DiagnosticsLabel.TextColor3 = Theme.TextSecondary; DiagnosticsLabel.Font = Enum.Font.GothamMedium; DiagnosticsLabel.TextSize = IsMobile and 9 or 11
DiagnosticsLabel.Text = "FPS: -- | Ping: --ms"; DiagnosticsLabel.LayoutOrder = 2
RightHeaderFrame = Instance.new("Frame", HeaderContainer)
RightHeaderFrame.Size = UDim2.new(0.4, 0, 1, 0); RightHeaderFrame.Position = UDim2.new(1, 0, 0, 0); RightHeaderFrame.AnchorPoint = Vector2.new(1, 0)
RightHeaderFrame.BackgroundTransparency = 1; RightHeaderFrame.Active = false
RHLay = Instance.new("UIListLayout", RightHeaderFrame)
RHLay.FillDirection = Enum.FillDirection.Horizontal; RHLay.SortOrder = Enum.SortOrder.LayoutOrder; RHLay.HorizontalAlignment = Enum.HorizontalAlignment.Right; RHLay.VerticalAlignment = Enum.VerticalAlignment.Center; RHLay.Padding = UDim.new(0, 8)
UserInfoFrame = Instance.new("Frame", RightHeaderFrame)
UserInfoFrame.Size = UDim2.new(0, (IsMobile and MainPanel.Size.X.Offset < 560) and 56 or (IsMobile and 70 or 90), 1, 0); UserInfoFrame.BackgroundTransparency = 1; UserInfoFrame.LayoutOrder = 1
UILay = Instance.new("UIListLayout", UserInfoFrame)
UILay.SortOrder = Enum.SortOrder.LayoutOrder; UILay.VerticalAlignment = Enum.VerticalAlignment.Center
UI_DisplayName = Instance.new("TextLabel", UserInfoFrame)
UI_DisplayName.Size = UDim2.new(1, 0, 0, 0); UI_DisplayName.AutomaticSize = Enum.AutomaticSize.Y; UI_DisplayName.BackgroundTransparency = 1
UI_DisplayName.Text = LocalPlayer.DisplayName ~= "" and LocalPlayer.DisplayName or LocalPlayer.Name; UI_DisplayName.TextColor3 = Theme.TextPrimary
UI_DisplayName.Font = Enum.Font.GothamBold; UI_DisplayName.TextSize = IsMobile and 10 or 12
UI_DisplayName.TextXAlignment = Enum.TextXAlignment.Right; UI_DisplayName.LayoutOrder = 1
UI_DisplayName.TextTruncate = Enum.TextTruncate.AtEnd
UI_Username = Instance.new("TextLabel", UserInfoFrame)
UI_Username.Size = UDim2.new(1, 0, 0, 0); UI_Username.AutomaticSize = Enum.AutomaticSize.Y; UI_Username.BackgroundTransparency = 1
UI_Username.Text = "@" .. LocalPlayer.Name; UI_Username.TextColor3 = Theme.TextSecondary
UI_Username.Font = Enum.Font.Gotham; UI_Username.TextSize = IsMobile and 9 or 10
UI_Username.TextXAlignment = Enum.TextXAlignment.Right; UI_Username.LayoutOrder = 2
UI_Username.TextTruncate = Enum.TextTruncate.AtEnd
AvatarFrame = Instance.new("ImageLabel", RightHeaderFrame)
AvatarFrame.Size = UDim2.new(0, IsMobile and 26 or 32, 0, IsMobile and 26 or 32); AvatarFrame.BackgroundColor3 = Theme.CardHover
AvatarFrame.Image = "rbxasset://textures/ui/GuiImagePlaceholder.png"; AvatarFrame.LayoutOrder = 2
Instance.new("UICorner", AvatarFrame).CornerRadius = UDim.new(1, 0)
AvatarStroke = Instance.new("UIStroke", AvatarFrame); AvatarStroke.Color = Theme.Accent; AvatarStroke.Thickness = 1.5
task.spawn(function()
	local attempts = 0
	while attempts < 3 and not isDestroying do
		attempts = attempts + 1
		local success, content = pcall(function() return Players:GetUserThumbnailAsync(LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150) end)
		if success and content then
			if isDestroying then return end
			if AvatarFrame and AvatarFrame.Parent then AvatarFrame.Image = content end
			break
		else
			task.wait(2)
		end
	end
end)
UserChip = Instance.new("Frame", RightHeaderFrame)
UserChip.Name = "UserChip"
UserChip.AutomaticSize = Enum.AutomaticSize.X
UserChip.Size = UDim2.new(0, 0, 0, IsMobile and 34 or 40)
UserChip.BackgroundColor3 = Theme.Card
UserChip.BackgroundTransparency = 0.15
UserChip.BorderSizePixel = 0
UserChip.LayoutOrder = 1
Instance.new("UICorner", UserChip).CornerRadius = UDim.new(1, 0)
UserChipStroke = Instance.new("UIStroke", UserChip)
UserChipStroke.Color = Theme.Stroke
UserChipStroke.Transparency = 0.35
UserChipStroke.Thickness = 1
UserChipPad = Instance.new("UIPadding", UserChip)
UserChipPad.PaddingLeft = UDim.new(0, 12)
UserChipPad.PaddingRight = UDim.new(0, IsMobile and 4 or 5)
UserChipLayout = Instance.new("UIListLayout", UserChip)
UserChipLayout.FillDirection = Enum.FillDirection.Horizontal
UserChipLayout.SortOrder = Enum.SortOrder.LayoutOrder
UserChipLayout.VerticalAlignment = Enum.VerticalAlignment.Center
UserChipLayout.Padding = UDim.new(0, 8)
UserInfoFrame.Parent = UserChip
AvatarFrame.Parent = UserChip

MinBtn = Instance.new("TextButton", RightHeaderFrame)
MinBtn.Size = UDim2.new(0, IsMobile and 34 or 40, 0, IsMobile and 34 or 40)
MinBtn.BackgroundColor3 = Theme.AccentSoft
MinBtn.BackgroundTransparency = 0.1
MinBtn.BorderSizePixel = 0
MinBtn.AutoButtonColor = false
MinBtn.Text = ""
MinBtn.LayoutOrder = 3
MinGlyph = Instance.new("Frame", MinBtn)
MinGlyph.Name = "MinimizeIcon"
MinGlyph.AnchorPoint = Vector2.new(0.5, 0.5)
MinGlyph.Position = UDim2.new(0.5, 0, 0.5, 0)
MinGlyph.Size = UDim2.new(0, IsMobile and 12 or 14, 0, 2)
MinGlyph.BackgroundColor3 = Color3.new(1, 1, 1)
MinGlyph.BorderSizePixel = 0
MinGlyph.Active = false
MinGlyph.ZIndex = 2
Instance.new("UICorner", MinGlyph).CornerRadius = UDim.new(1, 0)
Instance.new("UICorner", MinBtn).CornerRadius = UDim.new(1, 0)
MinStroke = Instance.new("UIStroke", MinBtn)
MinStroke.Color = Theme.Accent
MinStroke.Transparency = 0.35
MinStroke.Thickness = 1
_VH_RegConn(MinBtn.Activated:Connect(function() ToggleUI() end))
ApplyInteractiveAnimations(MinBtn, Theme.AccentSoft, Theme.Accent:Lerp(Theme.AccentSoft, 0.5), Theme.Accent:Lerp(Theme.AccentSoft, 0.75), MinStroke, Theme.Accent, Theme.AccentText)
fpsCount = 0
diagnosticsElapsed = 0
PingStat = nil
function _VH_UpdatePerformanceDiagnostics(fps, ping)
	local snapshot = PerformanceDiagnostics
	snapshot.FPS = tonumber(fps) or 0
	snapshot.MinFPS = snapshot.MinFPS and math.min(snapshot.MinFPS, snapshot.FPS) or snapshot.FPS
	snapshot.Ping = tonumber(ping) or 0
	snapshot.ActiveTasks = _VH_CountTrackedTasks()
	snapshot.ActiveConnections = #VeloxConnections
	snapshot.CatalogCards = #RegisteredScripts
	local now = os.clock()
	if now - (snapshot.LastMemoryCheck or 0) >= 15 then
		snapshot.LastMemoryCheck = now
		local memoryOk, memoryValue = pcall(function() return Services.Stats:GetTotalMemoryUsageMb() end)
		if memoryOk and type(memoryValue) == "number" then snapshot.MemoryMB = memoryValue end
		if type(gcinfo) == "function" then
			local heapOk, heapValue = pcall(gcinfo)
			if heapOk and type(heapValue) == "number" then snapshot.LuaHeapKB = heapValue end
		end
	end
end
_VH_RegConn(RunService.Heartbeat:Connect(function(deltaTime)
	if isDestroying then return end
	if isMinimized or isTransitioning then
		fpsCount = 0
		diagnosticsElapsed = 0
		return
	end
	fpsCount = fpsCount + 1
	diagnosticsElapsed = diagnosticsElapsed + deltaTime
	if diagnosticsElapsed < 1 then return end
	local fps = math.floor(fpsCount / diagnosticsElapsed + 0.5)
	fpsCount = 0
	diagnosticsElapsed = 0
	local success, ping = pcall(function()
		if not PingStat then PingStat = Services.Stats.Network.ServerStatsItem["Data Ping"] end
		return math.floor(PingStat:GetValue())
	end)
	_VH_UpdatePerformanceDiagnostics(fps, success and ping or 0)
	if DiagnosticsLabel and DiagnosticsLabel.Parent then
		DiagnosticsLabel.Text = string.format("FPS: %d | Ping: %dms", fps, success and ping or 0)
	end
end))
TabContainer = Instance.new("Frame", Sidebar)
TabContainer.Size = UDim2.new(1, -20, 0, IsMobile and 180 or 212)
TabContainer.Position = UDim2.new(0, 10, 0, IsMobile and 58 or 86)
TabContainer.BackgroundTransparency = 1
TabContainer.Active = true
TabContainer.ClipsDescendants = true
TabContainer.ZIndex = 10
SectionHeaderLabel = Instance.new("TextLabel", MainContent)
SectionHeaderLabel.Size = UDim2.new(1, -28, 0, IsMobile and 18 or 22)
SectionHeaderLabel.Position = UDim2.new(0, 24, 0, IsMobile and 72 or 82)
SectionHeaderLabel.BackgroundTransparency = 1
SectionHeaderLabel.Text = "Dashboard"
SectionHeaderLabel.TextColor3 = Theme.TextPrimary
SectionHeaderLabel.Font = Enum.Font.GothamBold
SectionHeaderLabel.TextSize = IsMobile and 14 or 18
SectionHeaderLabel.TextXAlignment = Enum.TextXAlignment.Left
SectionHeaderBar = Instance.new("Frame", MainContent)
SectionHeaderBar.Name = "SectionHeaderBar"
SectionHeaderBar.Size = UDim2.new(0, 3, 0, IsMobile and 14 or 18)
SectionHeaderBar.Position = UDim2.new(0, 14, 0, (IsMobile and 72 or 82) + 2)
SectionHeaderBar.BackgroundColor3 = Color3.new(1, 1, 1)
SectionHeaderBar.BorderSizePixel = 0
SectionHeaderBar.Active = false
Instance.new("UICorner", SectionHeaderBar).CornerRadius = UDim.new(1, 0)
SectionHeaderBarGradient = Instance.new("UIGradient", SectionHeaderBar)
SectionHeaderBarGradient.Rotation = 90
SectionHeaderBarGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Theme.AccentAlt),
	ColorSequenceKeypoint.new(1, Theme.Accent)
})
_VH_RegConn(SectionHeaderLabel:GetPropertyChangedSignal("Visible"):Connect(function()
	SectionHeaderBar.Visible = SectionHeaderLabel.Visible
end))
do
	local headerDivider = Instance.new("Frame", MainContent)
	headerDivider.Name = "HeaderDivider"
	headerDivider.Size = UDim2.new(1, -28, 0, 1)
	headerDivider.Position = UDim2.new(0, 14, 0, IsMobile and 59 or 72)
	headerDivider.BackgroundColor3 = Color3.new(1, 1, 1)
	headerDivider.BorderSizePixel = 0
	headerDivider.Active = false
	local headerDividerGradient = Instance.new("UIGradient", headerDivider)
	headerDividerGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Theme.Accent),
		ColorSequenceKeypoint.new(0.5, Theme.Stroke),
		ColorSequenceKeypoint.new(1, Theme.Stroke)
	})
	headerDividerGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1)
	})
end

if IsChristmas then
	MainGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Theme.BackgroundMain),
		ColorSequenceKeypoint.new(0.62, Theme.BackgroundSecondary),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(40, 18, 24))
	})
	if not IsMobile and TopLeftRow then
		local greeting = Instance.new("TextLabel", TopLeftRow)
		greeting.Name = "ChristmasGreeting"
		greeting.AutomaticSize = Enum.AutomaticSize.X
		greeting.Size = UDim2.new(0, 0, 1, 0)
		greeting.BackgroundTransparency = 1
		greeting.Text = "\u{00B7}  Merry Christmas"
		greeting.Font = Enum.Font.GothamMedium
		greeting.TextSize = 11
		greeting.TextColor3 = Theme.AccentAlt
		greeting.TextXAlignment = Enum.TextXAlignment.Left
		greeting.LayoutOrder = 4
		local okWidth, greetingSize = pcall(function()
			return game:GetService("TextService"):GetTextSize(greeting.Text, 11, Enum.Font.GothamMedium, Vector2.new(1000, 24))
		end)
		local greetingWidth = okWidth and greetingSize.X or 100
		local function fitGreeting()
			if isDestroying or not greeting.Parent then return end
			local scale = (PanelUIScale and PanelUIScale.Scale) or 1
			local used = Title.AbsoluteSize.X + StatusDot.AbsoluteSize.X + StatusText.AbsoluteSize.X + (greetingWidth + 32) * scale
			greeting.Visible = LeftHeaderFrame.AbsoluteSize.X >= used
		end
		for _, object in ipairs({ LeftHeaderFrame, Title, StatusText }) do
			_VH_RegConn(object:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitGreeting))
		end
		task.defer(fitGreeting)
	end

	local treeModel, treeStar = nil, {}
	local treeSize = IsMobile and 30 or 34
	local treeOk = pcall(function()
		local vp = Instance.new("ViewportFrame")
		vp.Name = "ChristmasTree3D"
		vp.Size = UDim2.new(0, treeSize, 0, treeSize)
		vp.AnchorPoint = Vector2.new(0, 0.5)
		vp.Position = UDim2.new(0, 0, 0.5, 0)
		vp.BackgroundTransparency = 1
		vp.BorderSizePixel = 0
		vp.Active = false
		vp.ZIndex = 6
		vp.Ambient = Color3.fromRGB(105, 115, 125)
		vp.LightColor = Color3.fromRGB(255, 244, 224)
		vp.LightDirection = Vector3.new(-0.55, -0.9, -0.75)

		local camera = Instance.new("Camera")
		camera.FieldOfView = 36
		camera.CFrame = CFrame.lookAt(Vector3.new(0, 3.2, 8.4), Vector3.new(0, 1.95, 0))
		camera.Parent = vp
		vp.CurrentCamera = camera

		local tree = Instance.new("Model")
		tree.Name = "Tree"

		local function part(shape, size, cf, color, material)
			local p = Instance.new("Part")
			p.Anchored = true
			p.CanCollide = false
			p.Shape = shape
			p.Size = size
			p.CFrame = cf
			p.Color = color
			p.Material = material or Enum.Material.SmoothPlastic
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			p.Parent = tree
			return p
		end

		local upright = CFrame.Angles(0, 0, math.rad(90))
		part(Enum.PartType.Cylinder, Vector3.new(0.8, 0.7, 0.7), CFrame.new(0, 0.4, 0) * upright, Color3.fromRGB(96, 62, 36))

		local tiers = 7
		local tierRadius, tierY = {}, {}
		for i = 1, tiers do
			local t = (i - 1) / (tiers - 1)
			local diameter = 3.3 - t * 2.7
			local y = 0.95 + (i - 1) * 0.42
			tierRadius[i] = diameter / 2
			tierY[i] = y
			local green = Color3.fromRGB(math.floor(20 + t * 28), math.floor(104 + t * 46), math.floor(50 + t * 22))
			part(Enum.PartType.Cylinder, Vector3.new(0.5, diameter, diameter), CFrame.new(0, y, 0) * upright, green)
			part(Enum.PartType.Cylinder, Vector3.new(0.06, diameter * 0.985, diameter * 0.985), CFrame.new(0, y + 0.265, 0) * upright, Color3.fromRGB(238, 247, 252))
		end

		part(Enum.PartType.Cylinder, Vector3.new(0.14, 3.7, 3.7), CFrame.new(0, 0.06, 0) * upright, Color3.fromRGB(238, 247, 252))
		local gifts = {
			{ angle = 0.35, radius = 1.45, size = 0.5, box = Color3.fromRGB(214, 40, 56), ribbon = Color3.fromRGB(255, 214, 80) },
			{ angle = 2.35, radius = 1.4, size = 0.42, box = Color3.fromRGB(60, 130, 220), ribbon = Color3.fromRGB(245, 248, 255) },
			{ angle = 4.3, radius = 1.5, size = 0.36, box = Color3.fromRGB(240, 190, 60), ribbon = Color3.fromRGB(214, 40, 56) }
		}
		for _, gift in ipairs(gifts) do
			local gx, gz = math.cos(gift.angle) * gift.radius, math.sin(gift.angle) * gift.radius
			local giftCF = CFrame.new(gx, 0.13 + gift.size / 2, gz) * CFrame.Angles(0, -gift.angle, 0)
			part(Enum.PartType.Block, Vector3.new(gift.size, gift.size, gift.size), giftCF, gift.box)
			part(Enum.PartType.Block, Vector3.new(gift.size + 0.02, gift.size + 0.02, 0.07), giftCF, gift.ribbon)
			part(Enum.PartType.Block, Vector3.new(0.07, gift.size + 0.02, gift.size + 0.02), giftCF, gift.ribbon)
			part(Enum.PartType.Ball, Vector3.new(0.15, 0.15, 0.15), giftCF * CFrame.new(0, gift.size / 2 + 0.05, 0), gift.ribbon)
		end

		local baubleColors = { Color3.fromRGB(226, 48, 62), Color3.fromRGB(250, 205, 80), Color3.fromRGB(80, 150, 235) }
		for i = 1, tiers - 1 do
			for k = 0, 1 do
				local angle = i * 1.7 + k * math.pi
				local r = tierRadius[i] - 0.04
				part(Enum.PartType.Ball, Vector3.new(0.3, 0.3, 0.3),
					CFrame.new(math.cos(angle) * r, tierY[i] - 0.08, math.sin(angle) * r),
					baubleColors[((i + k) % #baubleColors) + 1], Enum.Material.Metal)
			end
		end

		local gold = Color3.fromRGB(255, 214, 80)
		treeStar[1] = part(Enum.PartType.Block, Vector3.new(0.62, 0.62, 0.16), CFrame.new(0, 4.0, 0), gold, Enum.Material.Neon)
		treeStar[2] = part(Enum.PartType.Block, Vector3.new(0.62, 0.62, 0.16), CFrame.new(0, 4.0, 0) * CFrame.Angles(0, 0, math.rad(45)), gold, Enum.Material.Neon)

		tree.WorldPivot = CFrame.new(0, 2.1, 0)
		tree.Parent = vp
		treeModel = tree
		vp.Parent = SidebarBrand
	end)
	if not treeOk then
		treeModel = nil
		local fallback = Instance.new("TextLabel", SidebarBrand)
		fallback.Name = "ChristmasTree"
		fallback.Size = UDim2.new(0, treeSize, 0, treeSize)
		fallback.AnchorPoint = Vector2.new(0, 0.5)
		fallback.Position = UDim2.new(0, 0, 0.5, 0)
		fallback.BackgroundTransparency = 1
		fallback.Text = "\u{1F384}"
		fallback.TextSize = IsMobile and 16 or 19
		fallback.Font = Enum.Font.GothamBold
		fallback.TextColor3 = Color3.new(1, 1, 1)
		fallback.ZIndex = 6
	end
	SidebarLogo.Position = UDim2.new(0, treeSize + 6, 0.5, -(treeSize / 2))
	local function makeSnowLayer(name, z)
		local layer = Instance.new("Frame", MainPanel)
		layer.Name = name
		layer.Size = UDim2.new(1, -10, 1, -10)
		layer.Position = UDim2.new(0, 5, 0, 5)
		layer.BackgroundTransparency = 1
		layer.BorderSizePixel = 0
		layer.Active = false
		layer.ClipsDescendants = true
		layer.ZIndex = z
		return layer
	end
	local snowBack = makeSnowLayer("ChristmasSnowBack", 0)
	local depthLayers = {
		{ layer = snowBack, count = IsMobile and 5 or 9, size = { 2, 2 }, alpha = { 0.4, 0.6 }, speed = { 0.03, 0.055 }, amp = { 2, 5 } },
		{ layer = snowBack, count = IsMobile and 4 or 7, size = { 3, 3 }, alpha = { 0.28, 0.45 }, speed = { 0.07, 0.11 }, amp = { 5, 10 } },
		{ layer = snowBack, count = IsMobile and 2 or 4, size = { 4, 5 }, alpha = { 0.15, 0.3 }, speed = { 0.12, 0.18 }, amp = { 9, 16 } }
	}
	local flakes = {}
	for _, d in ipairs(depthLayers) do
		for _ = 1, d.count do
			local size = math.random(d.size[1], d.size[2])
			local obj = Instance.new("Frame", d.layer)
			obj.Name = "Flake"
			obj.Size = UDim2.new(0, size, 0, size)
			obj.BackgroundColor3 = Color3.new(1, 1, 1)
			obj.BackgroundTransparency = d.alpha[1] + math.random() * (d.alpha[2] - d.alpha[1])
			obj.BorderSizePixel = 0
			obj.Active = false
			obj.ZIndex = d.layer.ZIndex
			Instance.new("UICorner", obj).CornerRadius = UDim.new(1, 0)
			flakes[#flakes + 1] = {
				obj = obj, x = math.random(), y = math.random(),
				speed = d.speed[1] + math.random() * (d.speed[2] - d.speed[1]),
				sway = 0.6 + math.random() * 1.2, phase = math.random() * 6.28,
				amp = d.amp[1] + math.random() * (d.amp[2] - d.amp[1])
			}
		end
	end

	local christmasClock = 0
	local holidayAccumulator = 0
	local holidayFrameInterval = IsMobile and 0.083 or 0.05
	_VH_RegConn(RunService.Heartbeat:Connect(function(dt)
		if isDestroying or isMinimized or not MainPanel or not MainPanel.Parent or not MainPanel.Visible then return end
		holidayAccumulator = holidayAccumulator + dt
		if holidayAccumulator < holidayFrameInterval then return end
		local step = math.min(holidayAccumulator, 0.12)
		holidayAccumulator = 0
		christmasClock = christmasClock + step
		for i = 1, #flakes do
			local flake = flakes[i]
			flake.y = flake.y + flake.speed * step
			if flake.y > 1.03 then flake.y = -0.03; flake.x = math.random() end
			flake.obj.Position = UDim2.new(flake.x, math.floor(math.sin(christmasClock * flake.sway + flake.phase) * flake.amp), flake.y, 0)
		end
		if treeModel and treeModel.Parent then
			treeModel:PivotTo(CFrame.new(0, 2.1 + math.sin(christmasClock * 1.6) * 0.05, 0) * CFrame.Angles(0, christmasClock * 0.9, 0))
			local starPulse = 0.85 + 0.15 * math.sin(christmasClock * 3)
			for i = 1, #treeStar do
				treeStar[i].Color = Color3.fromRGB(255 * starPulse, 214 * starPulse, 80 * starPulse)
			end
		end
	end))
end
TabViews = {}
currentTab = "Home"
function CreateCanvas(name)
	local scroll = Instance.new("ScrollingFrame", MainContent)
	scroll.Size = UDim2.new(1, -28, 1, IsMobile and -112 or -120)
	scroll.Position = UDim2.new(0, 14, 0, IsMobile and 98 or 112)
	scroll.BackgroundTransparency = 1; scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 3; scroll.ScrollBarImageColor3 = Theme.Stroke
	scroll.Visible = (name == currentTab)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.None; scroll.CanvasSize = UDim2.new(0, 0, 0, 0); scroll.Active = true
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	local layout = Instance.new("UIListLayout", scroll)
	layout.Padding = UDim.new(0, IsMobile and 8 or 12); layout.SortOrder = Enum.SortOrder.LayoutOrder; layout.HorizontalAlignment = Enum.HorizontalAlignment.Left; layout.VerticalAlignment = Enum.VerticalAlignment.Top
	local pad = Instance.new("UIPadding", scroll)
	pad.PaddingLeft = UDim.new(0, 3); pad.PaddingRight = UDim.new(0, 6); pad.PaddingBottom = UDim.new(0, 16)
	TabViews[name] = scroll
	do
		local syncQueued = false
		local function syncCanvas()
			if isDestroying or not scroll.Parent then return end
			local scale = PanelUIScale and tonumber(PanelUIScale.Scale) or 1
			if not scale or scale <= 0 then scale = 1 end
			local logicalHeight = scroll.AbsoluteSize.Y / scale
			local windowHeight = scroll.AbsoluteWindowSize.Y / scale
			local paddingTop = pad.PaddingTop.Offset + pad.PaddingTop.Scale * logicalHeight
			local paddingBottom = pad.PaddingBottom.Offset + pad.PaddingBottom.Scale * logicalHeight
			local contentHeight = layout.AbsoluteContentSize.Y / scale
			local canvasHeight = math.max(windowHeight, math.ceil(contentHeight + paddingTop + paddingBottom + 2))
			if math.abs(scroll.CanvasSize.Y.Offset - canvasHeight) > 1 then
				scroll.CanvasSize = UDim2.new(0, 0, 0, canvasHeight)
			end
			local maxScroll = math.max(0, canvasHeight - windowHeight)
			if scroll.CanvasPosition.Y > maxScroll then
				scroll.CanvasPosition = Vector2.new(0, maxScroll)
			end
		end
		local function queueSync()
			if syncQueued or isDestroying then return end
			syncQueued = true
			task.defer(function()
				syncQueued = false
				if not isDestroying and scroll.Parent then syncCanvas() end
			end)
		end
		_VH_RegConn(layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(queueSync))
		_VH_RegConn(scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(queueSync))
		pcall(function() _VH_RegConn(scroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(queueSync)) end)
		if PanelUIScale and PanelUIScale.Parent then
			_VH_RegConn(PanelUIScale:GetPropertyChangedSignal("Scale"):Connect(queueSync))
		end
		queueSync()
	end
	return scroll
end
HomeView = CreateCanvas("Home")
ChangelogsView = CreateCanvas("Changelog")
ScriptsView = CreateCanvas("Scripts")
SettingsView = CreateCanvas("Settings")
HowToUseView = CreateCanvas("How to Use")

ChangelogsView:FindFirstChildOfClass("UIPadding").PaddingTop = UDim.new(0, IsMobile and 7 or 8)
HomeView:FindFirstChildOfClass("UIPadding").PaddingTop = UDim.new(0, IsMobile and 7 or 8)
SettingsView:FindFirstChildOfClass("UIPadding").PaddingTop = UDim.new(0, IsMobile and 7 or 8)
HowToUseView:FindFirstChildOfClass("UIPadding").PaddingTop = UDim.new(0, IsMobile and 7 or 8)
HowToUseView.Position = UDim2.new(0, 14, 0, IsMobile and 98 or 112)
HowToUseView.Size = UDim2.new(1, -28, 1, IsMobile and -112 or -120)
ScriptsView:FindFirstChildOfClass("UIPadding").PaddingTop = UDim.new(0, 4)
ScriptsView.AnchorPoint = Vector2.new(0, 0)
ScriptsView.Position = IsMobile and UDim2.new(0, 14, 0, 174) or UDim2.new(0, 14, 0, 198)
ScriptsView.Size = IsMobile and UDim2.new(1, -28, 1, -188) or UDim2.new(1, -28, 1, -206)
EmptyStateMessage = Instance.new("TextLabel", ScriptsView)
EmptyStateMessage.Name = "EmptyStateMessage"
EmptyStateMessage.Size = UDim2.new(1, 0, 0, 40)
EmptyStateMessage.BackgroundTransparency = 1
EmptyStateMessage.Text = "No scripts currently available in catalog."
EmptyStateMessage.TextColor3 = Theme.TextSecondary
EmptyStateMessage.Font = Enum.Font.GothamMedium
EmptyStateMessage.TextSize = IsMobile and 11 or 13
EmptyStateMessage.TextWrapped = true
EmptyStateMessage.TextXAlignment = Enum.TextXAlignment.Center
EmptyStateMessage.TextYAlignment = Enum.TextYAlignment.Center
EmptyStateMessage.LayoutOrder = -1
EmptyStateMessage.Visible = false

local function SetScriptEmptyState(state, category, message)
	category = category or currentScriptCategory or "Games"
	state = state or "blank"

	local text = "No scripts currently available in catalog."
	if state == "no_matches" then
		text = "No scripts matched your search or filters."
	elseif state == "loading" then
		text = "Loading " .. category .. " catalog..."
	elseif state == "error" then
		text = message or "Unable to load catalog."
	end

	if state == "loading" then
		local loadingByLanguage = { English = "Loading %s catalog...", Filipino = "Nilo-load ang %s catalog...", Chinese = "正在加载%s目录..." }
		EmptyStateMessage.Text = string.format(loadingByLanguage[CurrentLanguage] or loadingByLanguage.English, tostring(category))
	elseif state == "error" then
		EmptyStateMessage.Text = message or L("Catalog Error")
	else
		EmptyStateMessage.Text = L(text)
	end
	EmptyStateMessage.Visible = true
end

local function HideScriptEmptyState()
	if EmptyStateMessage and EmptyStateMessage.Parent then
		EmptyStateMessage.Visible = false
		EmptyStateMessage.Text = ""
	end
end

ScriptCategoryRow = Instance.new("Frame", MainContent)
ScriptCategoryRow.Name = "ScriptCategoryTabs"
ScriptCategoryRow.AnchorPoint = Vector2.new(0, 0)
ScriptCategoryRow.Size = UDim2.new(1, -28, 0, IsMobile and 30 or 36)
ScriptCategoryRow.Position = UDim2.new(0, 14, 0, IsMobile and 98 or 112)
ScriptCategoryRow.BackgroundColor3 = Theme.BackgroundMain
ScriptCategoryRow.BackgroundTransparency = 0
ScriptCategoryRow.BorderSizePixel = 0
ScriptCategoryRow.Visible = false
ScriptCategoryRow.ZIndex = 49

Instance.new("UICorner", ScriptCategoryRow).CornerRadius = UDim.new(0, 12)
ScriptCategoryTrackStroke = Instance.new("UIStroke", ScriptCategoryRow)
ScriptCategoryTrackStroke.Color = Theme.Stroke
ScriptCategoryTrackStroke.Transparency = 0.35
ScriptCategoryTrackStroke.Thickness = 1
pcall(function() ScriptCategoryTrackStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end)
ScriptCategoryTrackPadding = Instance.new("UIPadding", ScriptCategoryRow)
ScriptCategoryTrackPadding.PaddingLeft = UDim.new(0, 3); ScriptCategoryTrackPadding.PaddingRight = UDim.new(0, 3)
ScriptCategoryTrackPadding.PaddingTop = UDim.new(0, 3); ScriptCategoryTrackPadding.PaddingBottom = UDim.new(0, 3)

ScriptCategoryButtons = {}
CategoryIndex = { Games = 1, Utilities = 2 }
CategoryPending = nil
CategoryThumbReady = false
ScriptCategoryThumb = Instance.new("Frame", ScriptCategoryRow)
ScriptCategoryThumb.Name = "CategoryThumb"
ScriptCategoryThumb.Size = UDim2.new(0.5, -2, 1, 0)
ScriptCategoryThumb.Position = UDim2.new(0, 0, 0, 0)
ScriptCategoryThumb.BackgroundColor3 = Color3.new(1, 1, 1)
ScriptCategoryThumb.BorderSizePixel = 0
ScriptCategoryThumb.Active = false
ScriptCategoryThumb.ZIndex = 49
Instance.new("UICorner", ScriptCategoryThumb).CornerRadius = UDim.new(0, 9)
ScriptCategoryThumbGradient = Instance.new("UIGradient", ScriptCategoryThumb)
ScriptCategoryThumbGradient.Rotation = 0
ScriptCategoryThumbGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, _VH_RGB(150, 118, 255)),
	ColorSequenceKeypoint.new(1, _VH_RGB(106, 76, 240))
})
ScriptCategoryThumbStroke = Instance.new("UIStroke", ScriptCategoryThumb)
ScriptCategoryThumbStroke.Color = _VH_RGB(196, 178, 255)
ScriptCategoryThumbStroke.Transparency = 0.55
ScriptCategoryThumbStroke.Thickness = 1

function _VH_MoveCategoryThumb(category, pending)
	local thumb = ScriptCategoryThumb
	local index = CategoryIndex[category]
	if not thumb or not thumb.Parent or not index then return end
	local target = index == 1 and UDim2.new(0, 0, 0, 0) or UDim2.new(0.5, 2, 0, 0)
	if not CategoryThumbReady then
		thumb.Position = target
		CategoryThumbReady = true
	else
		_VH_SafeTween(thumb, TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = target })
	end
	if ScriptCategoryThumbStroke and ScriptCategoryThumbStroke.Parent then
		if pending then
			_VH_SafeTween(ScriptCategoryThumbStroke, TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.05 })
		else
			_VH_SafeTween(ScriptCategoryThumbStroke, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 0.55 })
		end
	end
end

function _VH_PaintCategoryLabels(activeCategory)
	for category, button in pairs(ScriptCategoryButtons) do
		if button and button.Parent then
			local label = button:FindFirstChild("CategoryLabel")
			if label and label:IsA("TextLabel") then
				local color = category == activeCategory and Color3.new(1, 1, 1) or Theme.TextSecondary
				_VH_SafeTween(label, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextColor3 = color })
			end
		end
	end
end

local function UpdateScriptCategoryButtons()
	CategoryPending = nil
	for category, button in pairs(ScriptCategoryButtons) do
		if button and button.Parent then
			local label = button:FindFirstChild("CategoryLabel")
			if label and label:IsA("TextLabel") then
				label.Text = GetLocalizedTabName(category)
				label:SetAttribute("VeloxTranslationKey", category)
			end
		end
	end
	_VH_PaintCategoryLabels(currentScriptCategory)
	_VH_MoveCategoryThumb(currentScriptCategory, false)
end

function _VH_MarkCategoryPending(category)
	if not CategoryIndex[category] then return end
	CategoryPending = category
	_VH_PaintCategoryLabels(category)
	_VH_MoveCategoryThumb(category, true)
	task.delay(10, function()
		if isDestroying then return end
		if CategoryPending == category and currentScriptCategory ~= category then
			UpdateScriptCategoryButtons()
		end
	end)
end

local function CreateScriptCategoryButton(category, layoutOrder)
	local button = Instance.new("TextButton", ScriptCategoryRow)
	button.Name = category .. "Tab"
	button.Size = UDim2.new(0.5, -2, 1, 0)
	button.Position = layoutOrder == 1 and UDim2.new(0, 0, 0, 0) or UDim2.new(0.5, 2, 0, 0)
	button.BackgroundColor3 = Theme.BackgroundSecondary
	button.BackgroundTransparency = 1
	button.BorderSizePixel = 0
	button.Text = ""
	button.AutoButtonColor = false
	button.ClipsDescendants = true
	button.LayoutOrder = layoutOrder
	button.ZIndex = 50
	Instance.new("UICorner", button).CornerRadius = UDim.new(0, 9)

	local label = Instance.new("TextLabel", button)
	label.Name = "CategoryLabel"
	label.Size = UDim2.new(1, -12, 1, 0)
	label.Position = UDim2.new(0, 6, 0, 0)
	label.BackgroundTransparency = 1
	label.Text = GetLocalizedTabName(category)
	label:SetAttribute("VeloxTranslationKey", category)
	label.TextColor3 = Theme.TextSecondary
	label.Font = Enum.Font.GothamBold
	label.TextSize = IsMobile and 9 or 11
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Active = false
	label.ZIndex = 51

	ScriptCategoryButtons[category] = button
	if not IsMobile then
		_VH_RegConn(button.MouseEnter:Connect(function()
			if isDestroying or category == (CategoryPending or currentScriptCategory) then return end
			_VH_SafeTween(label, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextColor3 = Theme.TextPrimary })
		end))
		_VH_RegConn(button.MouseLeave:Connect(function()
			if isDestroying or category == (CategoryPending or currentScriptCategory) then return end
			_VH_SafeTween(label, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextColor3 = Theme.TextSecondary })
		end))
	end

	_VH_RegConn(button.Activated:Connect(function()
		if isDestroying or currentTab ~= "Scripts" then return end
		if currentScriptCategory == category then return end
		if DropdownContainer then DropdownContainer.Visible = false end
		if FilterPanel then FilterPanel.Visible = false end
		if dbRefreshing then
			CatalogRefreshQueued = true
			CatalogRefreshQueuedCategory = category
					PendingTasks.__CatalogRefreshForce = PendingTasks.__CatalogRefreshForce or false
			PendingTasks.__CatalogRefreshAuto = PendingTasks.__CatalogRefreshAuto or false
			SetScriptEmptyState("loading", category)
			SetHubStatus("Connecting...", Theme.Warning, category)
			_VH_MarkCategoryPending(category)
			ShowNotification("Loading " .. category .. " catalog when the current refresh finishes...", "Info")
			return
		end

		local previousCategory = currentScriptCategory
		local previousState = CategoryCatalogStates[previousCategory]
		if previousState then
			previousState.Entries = RegisteredScripts
			previousState.ByKey = RegisteredScripts.__ByKey or {}
			previousState.Fingerprint = LastCatalogFingerprint
			previousState.LastRefreshAt = LastCatalogRefreshAt
			previousState.Loaded = previousState.Loaded or LastCatalogFingerprint ~= nil or #RegisteredScripts > 0
			for _, entry in ipairs(RegisteredScripts) do
				if entry and entry.Instance and entry.Instance.Parent then
					entry.Instance.Visible = false
				end
			end
		end

		currentScriptCategory = category
		UpdateScriptCategoryButtons()

		for _, connection in ipairs(RecommendationConnections) do
			if typeof(connection) == "RBXScriptConnection" and connection.Connected then
				pcall(function() connection:Disconnect() end)
			end
		end
		table.clear(RecommendationConnections)
		RecommendationItems = {}
		RecommendationLastItems = nil
		RecommendationRenderSignature = ""
		if RecommendationPanel and RecommendationPanel.Parent then
			RecommendationPanel.Visible = false
		end

		filterVersion = filterVersion + 1
		HideScriptEmptyState()
		EmptyStateMessage.Text = ""
		ScriptsView.CanvasPosition = Vector2.new(0, 0)

		local categoryState = CategoryCatalogStates[category]
		if not categoryState then
			categoryState = { Entries = {}, ByKey = {}, Fingerprint = nil, LastRefreshAt = 0, Loaded = false }
			CategoryCatalogStates[category] = categoryState
		end
		RegisteredScripts = categoryState.Entries or {}
		RegisteredScripts.__ByKey = categoryState.ByKey or {}
		LastCatalogFingerprint = categoryState.Fingerprint
		LastCatalogRefreshAt = categoryState.LastRefreshAt or 0
		for _, entry in ipairs(RegisteredScripts) do
			if entry and entry.Instance and entry.Instance.Parent then
				entry.Instance.Visible = true
			end
		end

		local catalogUrl = category == "Utilities" and UTILITIES_CATALOG_URL or GAMES_CATALOG_URL
		if type(catalogUrl) ~= "string" then catalogUrl = "" end
		catalogUrl = string.gsub(catalogUrl, "^%s*(.-)%s*$", "%1")

		if catalogUrl == "" then
			SetHubStatus("Empty", Theme.Info, category)
			SetScriptEmptyState("blank", category)
			UpdateFilter()
			return
		end

		if categoryState.Loaded then
			if #RegisteredScripts == 0 then
				SetScriptEmptyState("blank", category)
			else
				HideScriptEmptyState()
			end
			if categoryState.Source == "cache" then
				SetHubStatus("Cached", Theme.Warning, category)
			else
				SetHubStatus("Online", Theme.Success, category)
			end
			UpdateFilter()
			RefreshAllCardStates()
			_VH_RefreshRecommendations()
			return
		end

		SetScriptEmptyState("loading", category)
		SetHubStatus("Connecting...", Theme.Warning, category)
		ShowNotification("Loading " .. category .. " catalog...", "Info")
		PendingTasks.__LoadCatalog(false, false, category, category == "Utilities" and true or false)
	end))
	return button
end

CreateScriptCategoryButton("Games", 1)
CreateScriptCategoryButton("Utilities", 2)
UpdateScriptCategoryButtons()

SearchRow = Instance.new("Frame", MainContent)
SearchRow.AnchorPoint = Vector2.new(0, 0)
SearchRow.Size = UDim2.new(1, -28, 0, IsMobile and 30 or 34); SearchRow.Position = UDim2.new(0, 14, 0, IsMobile and 136 or 156)
SearchRow.BackgroundTransparency = 1; SearchRow.Visible = false; SearchRow.Active = false; SearchRow.ZIndex = 50

filterBtnWidth = IsMobile and 38 or 42
sortBtnWidth = IsMobile and 30 or 34
gap = IsMobile and 6 or 8

SearchContainer = Instance.new("Frame", SearchRow)
SearchContainer.Size = UDim2.new(1, -(filterBtnWidth + sortBtnWidth + gap * 2), 1, 0); SearchContainer.BackgroundColor3 = _VH_RGB(24, 26, 44)
SearchContainer.ClipsDescendants = true; SearchContainer.ZIndex = 51
Instance.new("UICorner", SearchContainer).CornerRadius = UDim.new(0, 10)
SearchStroke = Instance.new("UIStroke", SearchContainer); SearchStroke.Color = Theme.Stroke; SearchStroke.Thickness = 0.8
pcall(function() SearchStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end)

SearchIcon = Instance.new("ImageLabel", SearchContainer)
SearchIcon.Name = "SearchIcon"
SearchIcon.Size = UDim2.new(0, 16, 0, 16); SearchIcon.Position = UDim2.new(0, 10, 0.5, -8)
SearchIcon.BackgroundTransparency = 1; SearchIcon.Image = VeloxIcons.Search; SearchIcon.ImageColor3 = Theme.TextSecondary; SearchIcon.ScaleType = Enum.ScaleType.Fit

SearchInput = Instance.new("TextBox", SearchContainer)
SearchInput.Size = UDim2.new(1, -64, 1, 0); SearchInput.Position = UDim2.new(0, 34, 0, 0); SearchInput.BackgroundTransparency = 1
SearchInput.Text = ""; SearchInput.PlaceholderText = L("Search scripts, games, tags..."); SearchInput:SetAttribute("VeloxPlaceholderTranslationKey", "Search scripts, games, tags...")
SearchInput.PlaceholderColor3 = _VH_RGB(140, 147, 180); SearchInput.TextColor3 = _VH_RGB(243, 244, 252)
SearchInput.Font = Enum.Font.Gotham; SearchInput.TextSize = IsMobile and 11 or 12; SearchInput.TextXAlignment = Enum.TextXAlignment.Left
SearchInput.ClearTextOnFocus = false
pcall(function() SearchInput.TextEditable = true end)
pcall(function() SearchInput.Interactable = true end)
SearchInput.ZIndex = 52
Instance.new("UIPadding", SearchInput).PaddingRight = UDim.new(0, 10)
_VH_RegConn(SearchInput.Focused:Connect(function()
	if isDestroying then return end
	_VH_SafeTween(SearchStroke, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Color = Theme.Accent, Thickness = 1.5 })
	_VH_SafeTween(SearchIcon, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { ImageColor3 = Theme.Accent })
end))
_VH_RegConn(SearchInput.FocusLost:Connect(function()
	if isDestroying then return end
	_VH_SafeTween(SearchStroke, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Color = Theme.Stroke, Thickness = 0.8 })
	_VH_SafeTween(SearchIcon, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { ImageColor3 = Theme.TextSecondary })
end))

ClearSearchBtn = Instance.new("TextButton", SearchContainer)
ClearSearchBtn.Size = UDim2.new(0, 24, 0, 24)
ClearSearchBtn.Position = UDim2.new(1, -28, 0.5, -12)
ClearSearchBtn.BackgroundTransparency = 1
ClearSearchBtn.Text = ""
ClearSearchIcon = Instance.new("ImageLabel", ClearSearchBtn)
ClearSearchIcon.Size = UDim2.new(0, 13, 0, 13); ClearSearchIcon.Position = UDim2.new(0.5, -6.5, 0.5, -6.5)
ClearSearchIcon.BackgroundTransparency = 1; ClearSearchIcon.Image = VeloxIcons.Close; ClearSearchIcon.ImageColor3 = Theme.TextSecondary; ClearSearchIcon.ScaleType = Enum.ScaleType.Fit
ClearSearchBtn.ZIndex = 53
ClearSearchBtn.Visible = (SearchInput.Text ~= "")

FilterBtn = Instance.new("TextButton", SearchRow)
FilterBtn.Size = UDim2.new(0, filterBtnWidth, 1, 0); FilterBtn.Position = UDim2.new(1, -(filterBtnWidth + sortBtnWidth + gap), 0, 0)
FilterBtn.BackgroundColor3 = _VH_RGB(28, 30, 50); FilterBtn.Text = ""
FilterBtn.ZIndex = 51; FilterBtn.AutoButtonColor = false
Instance.new("UICorner", FilterBtn).CornerRadius = UDim.new(0, 10)
FilterBtnStroke = Instance.new("UIStroke", FilterBtn); FilterBtnStroke.Color = Theme.Stroke; FilterBtnStroke.Thickness = 1

FilterIcon = CreateVeloxIcon(FilterBtn, VeloxIcons.Filter, 16, Theme.TextSecondary, UDim2.new(0.5, -8, 0.5, -8), nil, 52, "FilterIcon")

FilterBadge = Instance.new("TextLabel", FilterBtn)
FilterBadge.Name = "FilterBadge"
FilterBadge.Size = UDim2.new(0, 14, 0, 14); FilterBadge.Position = UDim2.new(1, -15, 0, -2)
FilterBadge.BackgroundColor3 = Theme.Accent; FilterBadge.TextColor3 = Color3.new(1, 1, 1)
FilterBadge.Font = Enum.Font.GothamBold; FilterBadge.TextSize = 8; FilterBadge.Text = ""
FilterBadge.Visible = false; FilterBadge.ZIndex = 54
Instance.new("UICorner", FilterBadge).CornerRadius = UDim.new(1, 0)

SortDropdownBtn = Instance.new("TextButton", SearchRow)
SortDropdownBtn.Size = UDim2.new(0, sortBtnWidth, 1, 0); SortDropdownBtn.Position = UDim2.new(1, -sortBtnWidth, 0, 0)
SortDropdownBtn.BackgroundColor3 = _VH_RGB(30, 32, 54); SortDropdownBtn.Text = ""
SortDropdownBtn.ZIndex = 51; SortDropdownBtn.ClipsDescendants = true; SortDropdownBtn.AutoButtonColor = false
SortIcon = Instance.new("ImageLabel", SortDropdownBtn)
SortIcon.Name = "SortIcon"
SortIcon.Size = UDim2.new(0, 15, 0, 15); SortIcon.Position = UDim2.new(0.5, -7.5, 0.5, -7.5)
SortIcon.BackgroundTransparency = 1; SortIcon.Image = VeloxIcons.Sort; SortIcon.ImageColor3 = Theme.TextSecondary; SortIcon.ScaleType = Enum.ScaleType.Fit
Instance.new("UICorner", SortDropdownBtn).CornerRadius = UDim.new(0, 10)
SortBtnStroke = Instance.new("UIStroke", SortDropdownBtn); SortBtnStroke.Color = Theme.Stroke; SortBtnStroke.Thickness = 0.8
SortActiveDot = Instance.new("Frame", SortDropdownBtn)
SortActiveDot.Name = "SortActiveDot"
SortActiveDot.Size = UDim2.new(0, 6, 0, 6)
SortActiveDot.Position = UDim2.new(1, -10, 0, 4)
SortActiveDot.BackgroundColor3 = Theme.Accent
SortActiveDot.BorderSizePixel = 0
SortActiveDot.Visible = false
SortActiveDot.ZIndex = 53
Instance.new("UICorner", SortActiveDot).CornerRadius = UDim.new(1, 0)
pcall(function() SortBtnStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end)
ApplyInteractiveAnimations(SortDropdownBtn, _VH_RGB(30, 32, 54), _VH_RGB(40, 43, 70), Theme.BackgroundSecondary, SortBtnStroke, Theme.Stroke, Theme.Accent)

_VH_RegConn(SearchInput.Focused:Connect(function() SearchStroke.Color = Theme.Accent end))
_VH_RegConn(SearchInput.FocusLost:Connect(function() SearchStroke.Color = Theme.Stroke end))

RecommendationPanel = Instance.new("Frame", ScriptsView)
RecommendationPanel.Name = "RecommendedForYouPanel"
RecommendationPanel.Size = UDim2.new(1, -4, 0, IsMobile and 136 or 148)
RecommendationPanel.Position = UDim2.new(0, 2, 0, 0)
RecommendationPanel.BackgroundColor3 = Color3.new(1, 1, 1)
RecommendationPanel.BorderSizePixel = 0
RecommendationPanel.LayoutOrder = 0
RecommendationPanel.Visible = false
RecommendationPanel.ClipsDescendants = true
Instance.new("UICorner", RecommendationPanel).CornerRadius = UDim.new(0, 16)

RecommendationBorder = Instance.new("Frame", RecommendationPanel)
RecommendationBorder.Name = "InsetBorder"
RecommendationBorder.Size = UDim2.new(1, -2, 1, -2)
RecommendationBorder.Position = UDim2.new(0, 1, 0, 1)
RecommendationBorder.BackgroundTransparency = 1
RecommendationBorder.BorderSizePixel = 0
RecommendationBorder.ZIndex = 3
Instance.new("UICorner", RecommendationBorder).CornerRadius = UDim.new(0, 15)
RecommendationPanelStroke = Instance.new("UIStroke", RecommendationBorder)
RecommendationPanelStroke.Color = Color3.new(1, 1, 1)
RecommendationPanelStroke.Transparency = 0.3
RecommendationPanelStroke.Thickness = 1
RecommendationPanelStrokeGradient = Instance.new("UIGradient", RecommendationPanelStroke)
RecommendationPanelStrokeGradient.Rotation = 20
RecommendationPanelStrokeGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Theme.Accent),
	ColorSequenceKeypoint.new(0.5, Theme.Stroke),
	ColorSequenceKeypoint.new(1, Theme.AccentAlt)
})

RecommendationPanelGradient = Instance.new("UIGradient", RecommendationPanel)
RecommendationPanelGradient.Rotation = 90
RecommendationPanelGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Theme.AccentSoft:Lerp(Theme.BackgroundSecondary, 0.55)),
	ColorSequenceKeypoint.new(0.55, Theme.BackgroundSecondary),
	ColorSequenceKeypoint.new(1, Theme.BackgroundMain)
})

RecommendationAccent = Instance.new("Frame", RecommendationPanel)
RecommendationAccent.Size = UDim2.new(1, -36, 0, 2)
RecommendationAccent.Position = UDim2.new(0, 18, 0, 8)
RecommendationAccent.BackgroundColor3 = Color3.new(1, 1, 1)
RecommendationAccent.BorderSizePixel = 0
RecommendationAccent.ZIndex = 5
RecommendationAccentGradient = Instance.new("UIGradient", RecommendationAccent)
RecommendationAccentGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Theme.Accent),
	ColorSequenceKeypoint.new(1, Theme.AccentAlt)
})
RecommendationAccentGradient.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.18, 0.1),
	NumberSequenceKeypoint.new(0.82, 0.1),
	NumberSequenceKeypoint.new(1, 1)
})

RecommendationIcon = Instance.new("Frame", RecommendationPanel)
RecommendationIcon.Size = UDim2.new(0, IsMobile and 28 or 32, 0, IsMobile and 28 or 32)
RecommendationIcon.Position = UDim2.new(0, 12, 0, IsMobile and 17 or 19)
RecommendationIcon.BackgroundColor3 = Color3.new(1, 1, 1)
RecommendationIcon.BorderSizePixel = 0
RecommendationIcon.ZIndex = 6
Instance.new("UICorner", RecommendationIcon).CornerRadius = UDim.new(1, 0)
RecommendationIconGradient = Instance.new("UIGradient", RecommendationIcon)
RecommendationIconGradient.Rotation = 45
RecommendationIconGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Theme.Accent),
	ColorSequenceKeypoint.new(1, Theme.Accent:Lerp(Color3.new(0, 0, 0), 0.4))
})
RecommendationIconStroke = Instance.new("UIStroke", RecommendationIcon)
RecommendationIconStroke.Color = Theme.AccentText
RecommendationIconStroke.Transparency = 0.55
RecommendationIconStroke.Thickness = 1
RecommendationSparkBack = Instance.new("Frame", RecommendationIcon)
RecommendationSparkBack.Size = UDim2.new(0, IsMobile and 10 or 12, 0, IsMobile and 10 or 12)
RecommendationSparkBack.Position = UDim2.new(0.5, -(IsMobile and 5 or 6), 0.5, -(IsMobile and 5 or 6))
RecommendationSparkBack.BackgroundColor3 = Color3.new(1, 1, 1)
RecommendationSparkBack.BorderSizePixel = 0
RecommendationSparkBack.Rotation = 45
RecommendationSparkBack.ZIndex = 7
Instance.new("UICorner", RecommendationSparkBack).CornerRadius = UDim.new(0, 3)
RecommendationSparkCore = Instance.new("Frame", RecommendationIcon)
RecommendationSparkCore.Size = UDim2.new(0, IsMobile and 4 or 5, 0, IsMobile and 4 or 5)
RecommendationSparkCore.Position = UDim2.new(0.5, -(IsMobile and 2 or 2.5), 0.5, -(IsMobile and 2 or 2.5))
RecommendationSparkCore.BackgroundColor3 = Theme.Accent
RecommendationSparkCore.BorderSizePixel = 0
RecommendationSparkCore.ZIndex = 8
Instance.new("UICorner", RecommendationSparkCore).CornerRadius = UDim.new(1, 0)

RecommendationTitle = Instance.new("TextLabel", RecommendationPanel)
RecommendationTitle.Size = UDim2.new(1, -(IsMobile and 150 or 170), 0, 18)
RecommendationTitle.Position = UDim2.new(0, IsMobile and 48 or 52, 0, IsMobile and 16 or 18)
RecommendationTitle.BackgroundTransparency = 1
RecommendationTitle.Text = L("Recommended for You"); RecommendationTitle:SetAttribute("VeloxTranslationKey", "Recommended for You")
RecommendationTitle.TextColor3 = Theme.TextPrimary
RecommendationTitle.Font = Enum.Font.GothamBold
RecommendationTitle.TextSize = IsMobile and 12 or 14
RecommendationTitle.TextXAlignment = Enum.TextXAlignment.Left
RecommendationTitle.TextTruncate = Enum.TextTruncate.AtEnd
RecommendationTitle.ZIndex = 6

RecommendationSubtitle = Instance.new("TextLabel", RecommendationPanel)
RecommendationSubtitle.Size = UDim2.new(1, -(IsMobile and 155 or 175), 0, 15)
RecommendationSubtitle.Position = UDim2.new(0, IsMobile and 48 or 52, 0, IsMobile and 34 or 36)
RecommendationSubtitle.BackgroundTransparency = 1
RecommendationSubtitle.Text = L("Based on your current game")
RecommendationSubtitle.TextColor3 = Theme.TextSecondary
RecommendationSubtitle.Font = Enum.Font.GothamMedium
RecommendationSubtitle.TextSize = IsMobile and 8 or 9
RecommendationSubtitle.TextXAlignment = Enum.TextXAlignment.Left
RecommendationSubtitle.TextTruncate = Enum.TextTruncate.AtEnd
RecommendationSubtitle.ZIndex = 6

RecommendationSeeMoreButton = Instance.new("TextButton", RecommendationPanel)
RecommendationSeeMoreButton.Size = UDim2.new(0, IsMobile and 76 or 88, 0, IsMobile and 24 or 26)
RecommendationSeeMoreButton.Position = UDim2.new(1, -(IsMobile and 88 or 100), 0, IsMobile and 18 or 20)
RecommendationSeeMoreButton.BackgroundColor3 = Theme.AccentSoft
RecommendationSeeMoreButton.BorderSizePixel = 0
RecommendationSeeMoreButton.AutoButtonColor = false
RecommendationSeeMoreButton.Text = L("See More"); RecommendationSeeMoreButton:SetAttribute("VeloxTranslationKey", "See More")
RecommendationSeeMoreButton.TextColor3 = Theme.AccentText
RecommendationSeeMoreButton.Font = Enum.Font.GothamBold
RecommendationSeeMoreButton.TextSize = IsMobile and 8 or 9
RecommendationSeeMoreButton.ZIndex = 7
Instance.new("UICorner", RecommendationSeeMoreButton).CornerRadius = UDim.new(1, 0)
RecommendationSeeMoreStroke = Instance.new("UIStroke", RecommendationSeeMoreButton)
RecommendationSeeMoreStroke.Color = Theme.Accent
RecommendationSeeMoreStroke.Transparency = 0.4
RecommendationSeeMoreStroke.Thickness = 1

RecommendationList = Instance.new("Frame", RecommendationPanel)
RecommendationList.Size = UDim2.new(1, IsMobile and -80 or -88, 0, IsMobile and 66 or 76)
RecommendationList.Position = UDim2.new(0, IsMobile and 40 or 44, 0, IsMobile and 58 or 61)
RecommendationList.BackgroundTransparency = 1
RecommendationList.BorderSizePixel = 0
RecommendationList.ClipsDescendants = true
RecommendationList.ZIndex = 5
RecommendationListLayout = Instance.new("UIListLayout", RecommendationList)
RecommendationListLayout.FillDirection = Enum.FillDirection.Horizontal
RecommendationListLayout.SortOrder = Enum.SortOrder.LayoutOrder
RecommendationListLayout.Padding = UDim.new(0, IsMobile and 7 or 8)
RecommendationListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
RecommendationListLayout.VerticalAlignment = Enum.VerticalAlignment.Center
RecommendationListPadding = Instance.new("UIPadding", RecommendationList)
RecommendationListPadding.PaddingLeft = UDim.new(0, 0)
RecommendationListPadding.PaddingRight = UDim.new(0, 0)

RecommendationPrevButton = Instance.new("TextButton", RecommendationPanel)
RecommendationPrevButton.Size = UDim2.new(0, IsMobile and 24 or 28, 0, IsMobile and 24 or 28)
RecommendationPrevButton.Position = UDim2.new(0, IsMobile and 6 or 7, 0, IsMobile and 79 or 85)
RecommendationPrevButton.BackgroundColor3 = Theme.Card
RecommendationPrevButton.BorderSizePixel = 0
RecommendationPrevButton.AutoButtonColor = false
RecommendationPrevButton.Text = ""
RecommendationPrevButton.ZIndex = 10
CreateVeloxIcon(RecommendationPrevButton, VeloxIcons.ChevronLeft, 12, Theme.TextPrimary, UDim2.new(0.5, -6, 0.5, -6), nil, 11, "PrevIcon")
Instance.new("UICorner", RecommendationPrevButton).CornerRadius = UDim.new(1, 0)
RecommendationPrevStroke = Instance.new("UIStroke", RecommendationPrevButton)
RecommendationPrevStroke.Color = Theme.Stroke
RecommendationPrevStroke.Transparency = 0.2
RecommendationPrevStroke.Thickness = 1

RecommendationNextButton = Instance.new("TextButton", RecommendationPanel)
RecommendationNextButton.Size = UDim2.new(0, IsMobile and 24 or 28, 0, IsMobile and 24 or 28)
RecommendationNextButton.Position = UDim2.new(1, -(IsMobile and 30 or 35), 0, IsMobile and 79 or 85)
RecommendationNextButton.BackgroundColor3 = Theme.Card
RecommendationNextButton.BorderSizePixel = 0
RecommendationNextButton.AutoButtonColor = false
RecommendationNextButton.Text = ""
RecommendationNextButton.ZIndex = 10
CreateVeloxIcon(RecommendationNextButton, VeloxIcons.ChevronRight, 12, Theme.TextPrimary, UDim2.new(0.5, -6, 0.5, -6), nil, 11, "NextIcon")
Instance.new("UICorner", RecommendationNextButton).CornerRadius = UDim.new(1, 0)
RecommendationNextStroke = Instance.new("UIStroke", RecommendationNextButton)
RecommendationNextStroke.Color = Theme.Stroke
RecommendationNextStroke.Transparency = 0.2
RecommendationNextStroke.Thickness = 1

RecommendationPageLabel = Instance.new("TextLabel", RecommendationPanel)
RecommendationPageLabel.Size = UDim2.new(0, 60, 0, 11)
RecommendationPageLabel.Position = UDim2.new(0.5, -30, 1, -(IsMobile and 13 or 14))
RecommendationPageLabel.BackgroundTransparency = 1
RecommendationPageLabel.Text = ""
RecommendationPageLabel.TextColor3 = Theme.TextSecondary
RecommendationPageLabel.Font = Enum.Font.GothamMedium
RecommendationPageLabel.TextSize = 8
RecommendationPageLabel.TextXAlignment = Enum.TextXAlignment.Center
RecommendationPageLabel.ZIndex = 6

ApplyInteractiveAnimations(RecommendationSeeMoreButton, Theme.AccentSoft, Theme.Accent:Lerp(Theme.AccentSoft, 0.55), Theme.Accent:Lerp(Theme.AccentSoft, 0.8), RecommendationSeeMoreStroke, RecommendationSeeMoreStroke.Color, Theme.AccentText)
ApplyInteractiveAnimations(RecommendationPrevButton, Theme.Card, Theme.CardHover, Theme.BackgroundMain, RecommendationPrevStroke, RecommendationPrevStroke.Color, Theme.Accent)
ApplyInteractiveAnimations(RecommendationNextButton, Theme.Card, Theme.CardHover, Theme.BackgroundMain, RecommendationNextStroke, RecommendationNextStroke.Color, Theme.Accent)

SortPanelColumns = 4
SortTileWidth = IsMobile and 40 or 44
SortTileHeight = IsMobile and 40 or 42
SortTileGap = 6
SortPanelWidth = 20 + SortPanelColumns * SortTileWidth + (SortPanelColumns - 1) * SortTileGap
SortPanelHeight = 40 + SortTileHeight * 2 + SortTileGap + 12

DropdownContainer = Instance.new("Frame", MainContent)
DropdownContainer.Name = "SortScriptsPanel"
DropdownContainer.Size = UDim2.new(0, SortPanelWidth, 0, SortPanelHeight)
DropdownContainer.BackgroundColor3 = _VH_RGB(16, 17, 30)
DropdownContainer.Visible = false
DropdownContainer.ZIndex = 1600
DropdownContainer.BorderSizePixel = 0
DropdownContainer.ClipsDescendants = true
Instance.new("UICorner", DropdownContainer).CornerRadius = UDim.new(0, 14)
SortPanelStroke = Instance.new("UIStroke", DropdownContainer)
SortPanelStroke.Color = _VH_RGB(150, 125, 255)
SortPanelStroke.Transparency = 0.18
SortPanelStroke.Thickness = 0.8
pcall(function() SortPanelStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end)

SortPanelHeader = Instance.new("Frame", DropdownContainer)
SortPanelHeader.Name = "SortHeader"
SortPanelHeader.Size = UDim2.new(1, -20, 0, 26)
SortPanelHeader.Position = UDim2.new(0, 10, 0, 8)
SortPanelHeader.BackgroundTransparency = 1
SortPanelHeader.ZIndex = 1602
CreateVeloxIcon(SortPanelHeader, VeloxIcons.Sort, 15, Theme.AccentText, UDim2.new(0, 0, 0.5, -7.5), nil, 1603, "SortHeaderIcon")
SortPanelCaption = Instance.new("TextLabel", SortPanelHeader)
SortPanelCaption.Name = "SortCaption"
SortPanelCaption.Size = UDim2.new(1, -24, 1, 0)
SortPanelCaption.Position = UDim2.new(0, 24, 0, 0)
SortPanelCaption.BackgroundTransparency = 1
SortPanelCaption.Text = L("Most Relevant")
SortPanelCaption.TextColor3 = Theme.TextPrimary
SortPanelCaption.Font = Enum.Font.GothamBold
SortPanelCaption.TextSize = IsMobile and 11 or 12
SortPanelCaption.TextXAlignment = Enum.TextXAlignment.Left
SortPanelCaption.TextTruncate = Enum.TextTruncate.AtEnd
SortPanelCaption.ZIndex = 1603

SortGrid = Instance.new("ScrollingFrame", DropdownContainer)
SortGrid.Name = "SortGrid"
SortGrid.Size = UDim2.new(1, -16, 1, -44)
SortGrid.Position = UDim2.new(0, 8, 0, 38)
SortGrid.BackgroundTransparency = 1
SortGrid.BorderSizePixel = 0
SortGrid.ScrollBarThickness = 2
SortGrid.ScrollBarImageColor3 = _VH_RGB(84, 80, 140)
SortGrid.AutomaticCanvasSize = Enum.AutomaticSize.None
SortGrid.CanvasSize = UDim2.new(0, 0, 0, SortTileHeight * 2 + SortTileGap + 4)
SortGrid.ScrollingDirection = Enum.ScrollingDirection.Y
SortGrid.ZIndex = 1602

FilterPanelWidth = IsMobile and 244 or 268
FilterPanelDesiredHeight = 160
FilterListWidth = FilterPanelWidth - 30
FilterPanelColor = _VH_RGB(16, 17, 30)

FilterPanel = Instance.new("Frame", MainContent)
FilterPanel.Name = "ScriptFilterPanel"
FilterPanel.Size = UDim2.new(0, FilterPanelWidth, 0, FilterPanelDesiredHeight)
FilterPanel.BackgroundColor3 = FilterPanelColor
FilterPanel.Visible = false
FilterPanel.ZIndex = 1550
FilterPanel.BorderSizePixel = 0
FilterPanel.ClipsDescendants = true
Instance.new("UICorner", FilterPanel).CornerRadius = UDim.new(0, 14)
FilterPanelStroke = Instance.new("UIStroke", FilterPanel)
FilterPanelStroke.Color = _VH_RGB(150, 125, 255)
FilterPanelStroke.Transparency = 0.18
FilterPanelStroke.Thickness = 0.8
pcall(function() FilterPanelStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end)

FilterHeader = Instance.new("Frame", FilterPanel)
FilterHeader.Name = "FilterHeader"
FilterHeader.Size = UDim2.new(1, -20, 0, 27)
FilterHeader.Position = UDim2.new(0, 10, 0, 3)
FilterHeader.BackgroundTransparency = 1
FilterHeader.ZIndex = 1552
CreateVeloxIcon(FilterHeader, VeloxIcons.Filter, 14, Theme.AccentText, UDim2.new(0, 0, 0.5, -7.5), nil, 1553, "FilterHeaderIcon")
FilterHeaderCount = Instance.new("TextLabel", FilterHeader)
FilterHeaderCount.Name = "FilterHeaderCount"
FilterHeaderCount.Size = UDim2.new(0, 20, 0, 16)
FilterHeaderCount.Position = UDim2.new(0, 24, 0.5, -8)
FilterHeaderCount.BackgroundColor3 = Theme.Accent
FilterHeaderCount.BorderSizePixel = 0
FilterHeaderCount.TextColor3 = Color3.new(1, 1, 1)
FilterHeaderCount.Font = Enum.Font.GothamBold
FilterHeaderCount.TextSize = 9
FilterHeaderCount.Text = ""
FilterHeaderCount.Visible = false
FilterHeaderCount.ZIndex = 1553
Instance.new("UICorner", FilterHeaderCount).CornerRadius = UDim.new(1, 0)

function _VH_MakeHeaderIconButton(parent, name, asset, iconSize, rightOffset)
	local button = Instance.new("TextButton", parent)
	button.Name = name
	button.Size = UDim2.new(0, 25, 0, 25)
	button.Position = UDim2.new(1, -(25 + rightOffset + 2), 0.5, -12.5)
	button.BackgroundColor3 = _VH_RGB(28, 30, 50)
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Text = ""
	button.ZIndex = 1554
	Instance.new("UICorner", button).CornerRadius = UDim.new(1, 0)
	local stroke = Instance.new("UIStroke", button)
	stroke.Color = Theme.Stroke
	stroke.Thickness = 1
	pcall(function() stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end)
	local icon = CreateVeloxIcon(button, asset, iconSize, Theme.TextSecondary, UDim2.new(0.5, -iconSize / 2, 0.5, -iconSize / 2), nil, 1555, name .. "Icon")
	return button, icon, stroke
end
FilterFavButton, FilterFavIcon, FilterFavStroke = _VH_MakeHeaderIconButton(FilterHeader, "FavoritesToggle", VeloxIcons.Favorite, 12, 30)
FilterClearButton, FilterClearIcon, FilterClearStroke = _VH_MakeHeaderIconButton(FilterHeader, "ClearFilters", VeloxIcons.Close, 11, 0)

FilterHeaderDivider = Instance.new("Frame", FilterPanel)
FilterHeaderDivider.Name = "HeaderDivider"
FilterHeaderDivider.Size = UDim2.new(1, -20, 0, 1)
FilterHeaderDivider.Position = UDim2.new(0, 10, 0, 33)
FilterHeaderDivider.BackgroundColor3 = Theme.Stroke
FilterHeaderDivider.BackgroundTransparency = 0.4
FilterHeaderDivider.BorderSizePixel = 0
FilterHeaderDivider.ZIndex = 1552

FilterScroll = Instance.new("ScrollingFrame", FilterPanel)
FilterScroll.Name = "FilterScroll"
FilterScroll.Size = UDim2.new(1, -20, 1, -47)
FilterScroll.Position = UDim2.new(0, 10, 0, 38)
FilterScroll.BackgroundTransparency = 1
FilterScroll.BorderSizePixel = 0
FilterScroll.ScrollBarThickness = 1
FilterScroll.ScrollBarImageColor3 = _VH_RGB(84, 80, 140)
FilterScroll.AutomaticCanvasSize = Enum.AutomaticSize.None
FilterScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
FilterScroll.ScrollingDirection = Enum.ScrollingDirection.Y
FilterScroll.ZIndex = 1552

FilterList = Instance.new("Frame", FilterScroll)
FilterList.Name = "FilterList"
FilterList.Size = UDim2.new(0, FilterListWidth, 0, 0)
FilterList.Position = UDim2.new(0, 2, 0, 2)
FilterList.BackgroundTransparency = 1
FilterList.ZIndex = 1553

FilterFade = Instance.new("Frame", FilterPanel)
FilterFade.Name = "FilterFade"
FilterFade.Size = UDim2.new(1, -20, 0, 16)
FilterFade.Position = UDim2.new(0, 10, 1, -23)
FilterFade.BackgroundColor3 = FilterPanelColor
FilterFade.BorderSizePixel = 0
FilterFade.Active = false
FilterFade.Visible = false
FilterFade.ZIndex = 1553
FilterFadeGradient = Instance.new("UIGradient", FilterFade)
FilterFadeGradient.Rotation = 90
FilterFadeGradient.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })

PopupRowBottom = SearchRow.Position.Y.Offset + SearchRow.Size.Y.Offset
PopupCatcher = Instance.new("TextButton", MainContent)
PopupCatcher.Name = "PopupCatcher"
PopupCatcher.Size = UDim2.new(1, 0, 1, -PopupRowBottom)
PopupCatcher.Position = UDim2.new(0, 0, 0, PopupRowBottom)
PopupCatcher.BackgroundTransparency = 1
PopupCatcher.BorderSizePixel = 0
PopupCatcher.AutoButtonColor = false
PopupCatcher.Text = ""
PopupCatcher.Visible = false
PopupCatcher.ZIndex = 1540

FilterState = {
	Favorites = false,
	Categories = {},
	Tags = {},
	Status = {}
}
FilterPanelConnections = {}
function _VH_FilterRegConn(connection)
	if connection and typeof(connection) == "RBXScriptConnection" then
		table.insert(FilterPanelConnections, connection)
	end
	return connection
end

function _VH_NormalizeFilterKey(value)
	if type(value) ~= "string" then return "" end
	value = string.lower(string.gsub(value, "^%s*(.-)%s*$", "%1"))
	value = string.gsub(value, "%s+", " ")
	return value
end

function _VH_GetScriptTags(data)
	local result, seen = {}, {}
	local function add(value)
		local clean = _VH_NormalizeFilterKey(value)
		if clean ~= "" and not seen[clean] then
			seen[clean] = true
			result[#result + 1] = clean
		end
	end
	if type(data) == "table" then
		if type(data.Tags) == "table" then
			for _, item in ipairs(data.Tags) do add(item) end
		elseif type(data.Tags) == "string" then
			for item in string.gmatch(data.Tags, "[^,;|]+") do add(item) end
		end
	end
	return result
end

function _VH_GetFilterOptions()
	local categories, tags, status = {}, {}, {}
	local categoryLabels, tagLabels = {}, {}
	local function add(map, labels, value)
		local key = _VH_NormalizeFilterKey(value)
		if key == "" then return end
		map[key] = true
		labels[key] = value
	end
	for _, scr in ipairs(RegisteredScripts) do
		local data = scr and scr.Data
		if type(data) == "table" then
			add(categories, categoryLabels, data.Category)
			for _, tag in ipairs(_VH_GetScriptTags(data)) do add(tags, tagLabels, tag) end
			local tagType = NormalizeTagType(data.TagType)
			if tagType ~= "NONE" then add(status, status, tagType) end
		end
		if scr then
			if scr.Compatible then add(status, status, "Compatible") else add(status, status, "Game Only") end
			if _VH_IsAutoExecuteActive(scr.Id) then add(status, status, "Auto Execute ON") end
			if scr.Compatible and not _VH_IsAutoExecuteActive(scr.Id) then add(status, status, "Auto Execute OFF") end
		end
	end
	local function toList(map, labels)
		local out = {}
		for key in pairs(map) do out[#out + 1] = { Key = key, Label = labels[key] or key } end
		table.sort(out, function(a, b) return string.lower(a.Label) < string.lower(b.Label) end)
		return out
	end
	return toList(categories, categoryLabels), toList(tags, tagLabels), toList(status, status)
end

function _VH_FilterMapHasSelection(map)
	for _, enabled in pairs(map or {}) do
		if enabled then return true end
	end
	return false
end

function _VH_StatusPass(scr)
	if not _VH_FilterMapHasSelection(FilterState.Status) then return true end
	for key, enabled in pairs(FilterState.Status) do
		if enabled then
			local pass = false
			if key == "compatible" then
				pass = scr.Compatible == true
			elseif key == "game only" then
				pass = scr.Compatible ~= true
			elseif key == "auto execute on" then
				pass = _VH_IsAutoExecuteActive(scr.Id) == true
			elseif key == "auto execute off" then
				pass = scr.Compatible == true and not _VH_IsAutoExecuteActive(scr.Id)
			elseif key == string.lower(NormalizeTagType(scr.TagType)) then
				pass = true
			end
			if pass then return true end
		end
	end
	return false
end

function _VH_GetFilterCount()
	local count = FilterState.Favorites and 1 or 0
	for _, enabled in pairs(FilterState.Categories) do
		if enabled then count = count + 1 end
	end
	for _, enabled in pairs(FilterState.Tags) do
		if enabled then count = count + 1 end
	end
	for _, enabled in pairs(FilterState.Status) do
		if enabled then count = count + 1 end
	end
	return count
end

FilterStatusIcons = {
	["compatible"] = VeloxIcons.Check,
	["game only"] = VeloxIcons.Globe,
	["auto execute on"] = VeloxIcons.PlayCircle,
	["auto execute off"] = VeloxIcons.Minus,
	["new"] = VeloxIcons.Plus,
	["featured"] = VeloxIcons.Sparkles,
	["hot"] = VeloxIcons.Flame,
	["updated"] = VeloxIcons.RefreshCatalog
}

function _VH_MeasureTextWidth(text, size, font)
	local ok, bounds = pcall(function()
		return game:GetService("TextService"):GetTextSize(tostring(text), size, font, Vector2.new(1000, size + 8))
	end)
	if ok and bounds then return bounds.X end
	return #tostring(text) * size * 0.58
end

function _VH_UpdateFilterControl()
	local count = _VH_GetFilterCount()
	local active = count > 0
	FilterBtn.BackgroundColor3 = active and _VH_RGB(46, 34, 100) or _VH_RGB(28, 30, 50)
	FilterBtnStroke.Color = active and Theme.Accent or Theme.Stroke
	FilterBadge.Visible = active
	FilterBadge.Text = count > 9 and "9+" or tostring(count)
	if FilterIcon and FilterIcon.Parent then
		FilterIcon.ImageColor3 = active and _VH_RGB(204, 192, 255) or Theme.TextSecondary
	end
	if FilterHeaderCount and FilterHeaderCount.Parent then
		FilterHeaderCount.Visible = active
		FilterHeaderCount.Text = count > 9 and "9+" or tostring(count)
	end
	if FilterClearButton and FilterClearButton.Parent then
		FilterClearButton.BackgroundTransparency = active and 0 or 0.45
		FilterClearIcon.ImageColor3 = active and Theme.TextPrimary or _VH_RGB(92, 98, 130)
		FilterClearStroke.Color = active and Theme.Accent or Theme.Stroke
	end
	if FilterFavButton and FilterFavButton.Parent then
		local favoritesOn = FilterState.Favorites == true
		FilterFavButton.BackgroundColor3 = favoritesOn and _VH_RGB(46, 34, 100) or _VH_RGB(28, 30, 50)
		FilterFavStroke.Color = favoritesOn and Theme.Accent or Theme.Stroke
		FilterFavIcon.ImageColor3 = favoritesOn and _VH_RGB(250, 204, 21) or Theme.TextSecondary
	end
end

function _VH_ClearFilterButtons()
	for _, connection in ipairs(FilterPanelConnections) do
		if typeof(connection) == "RBXScriptConnection" and connection.Connected then pcall(function() connection:Disconnect() end) end
	end
	table.clear(FilterPanelConnections)
	for _, child in ipairs(FilterList:GetChildren()) do child:Destroy() end
end

function _VH_MakeFilterChip(parent, x, y, width, height, label, key, stateMap, iconAsset)
	local chip = Instance.new("TextButton", parent)
	chip.Name = "FilterChip"
	chip.Size = UDim2.new(0, width, 0, height)
	chip.Position = UDim2.new(0, x, 0, y)
	chip.BackgroundColor3 = Theme.BackgroundSecondary
	chip.BorderSizePixel = 0
	chip.AutoButtonColor = false
	chip.Text = ""
	chip.ZIndex = 1556
	Instance.new("UICorner", chip).CornerRadius = UDim.new(0, math.floor(height / 2))
	local stroke = Instance.new("UIStroke", chip)
	stroke.Color = Theme.Stroke
	stroke.Transparency = 0.35
	stroke.Thickness = 1
	pcall(function() stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end)
	local textX = 9
	local icon = nil
	if iconAsset then
		icon = CreateVeloxIcon(chip, iconAsset, 10, Theme.TextSecondary, UDim2.new(0, 7, 0.5, -5), nil, 1557, "ChipIcon")
		textX = 20
	end
	local labelObject = Instance.new("TextLabel", chip)
	labelObject.Name = "ChipLabel"
	labelObject.Size = UDim2.new(1, -(textX + 7), 1, 0)
	labelObject.Position = UDim2.new(0, textX, 0, 0)
	labelObject.BackgroundTransparency = 1
	labelObject.Text = L(label)
	labelObject:SetAttribute("VeloxTranslationKey", label)
	labelObject.TextColor3 = Theme.TextPrimary
	labelObject.Font = Enum.Font.GothamMedium
	labelObject.TextSize = 9
	labelObject.TextXAlignment = Enum.TextXAlignment.Left
	labelObject.TextTruncate = Enum.TextTruncate.AtEnd
	labelObject.ZIndex = 1557

	local hovering = false
	local function refresh()
		local active = stateMap[key] == true
		chip.BackgroundColor3 = active and _VH_RGB(46, 34, 100) or ((hovering and not IsMobile) and Theme.CardHover or Theme.BackgroundSecondary)
		stroke.Color = active and Theme.Accent or Theme.Stroke
		stroke.Transparency = active and 0.1 or 0.35
		labelObject.TextColor3 = active and _VH_RGB(232, 226, 255) or Theme.TextPrimary
		if icon then icon.ImageColor3 = active and _VH_RGB(204, 192, 255) or Theme.TextSecondary end
	end
	refresh()
	if not IsMobile then
		_VH_FilterRegConn(chip.MouseEnter:Connect(function() hovering = true; refresh() end))
		_VH_FilterRegConn(chip.MouseLeave:Connect(function() hovering = false; refresh() end))
	end
	_VH_FilterRegConn(chip.Activated:Connect(function()
		if stateMap[key] then stateMap[key] = nil else stateMap[key] = true end
		refresh()
		_VH_UpdateFilterControl()
		UpdateFilter()
	end))
	return chip
end

function _VH_AddFilterSection(sectionIcon, options, stateMap, startY, chipIcons)
	if #options == 0 then return startY end
	local header = Instance.new("Frame", FilterList)
	header.Name = "SectionHeader"
	header.Size = UDim2.new(1, 0, 0, 12)
	header.Position = UDim2.new(0, 0, 0, startY)
	header.BackgroundTransparency = 1
	header.ZIndex = 1554
	CreateVeloxIcon(header, sectionIcon, 11, Theme.TextSecondary, UDim2.new(0, 0, 0.5, -5.5), nil, 1555, "SectionIcon")
	local line = Instance.new("Frame", header)
	line.Name = "SectionLine"
	line.Size = UDim2.new(1, -18, 0, 1)
	line.Position = UDim2.new(0, 18, 0.5, 0)
	line.BackgroundColor3 = Theme.Stroke
	line.BackgroundTransparency = 0.35
	line.BorderSizePixel = 0
	line.ZIndex = 1554

	local chipHeight = 20
	local gapPx = 3
	local x, y = 0, startY + 12 + 3
	for _, option in ipairs(options) do
		local iconAsset = chipIcons and chipIcons[option.Key] or nil
		local labelText = L(option.Label)
		local chipWidth = math.ceil(_VH_MeasureTextWidth(labelText, 9, Enum.Font.GothamMedium)) + 16 + (iconAsset and 12 or 0)
		chipWidth = math.min(chipWidth, FilterListWidth)
		if x > 0 and x + chipWidth > FilterListWidth then
			x = 0
			y = y + chipHeight + gapPx
		end
		_VH_MakeFilterChip(FilterList, x, y, chipWidth, chipHeight, option.Label, option.Key, stateMap, iconAsset)
		x = x + chipWidth + gapPx
	end
	return y + chipHeight + 4
end

function _VH_UpdateFilterPanelWidth()
	local scale = (PanelUIScale and PanelUIScale.Scale) or 1
	if scale <= 0 then scale = 1 end
	local contentWidth = MainContent.AbsoluteSize.X / scale
	if contentWidth <= 0 then contentWidth = MainPanel.Size.X.Offset - SideWidth end
	local rowWidth = math.max(120, contentWidth * SearchRow.Size.X.Scale + SearchRow.Size.X.Offset)
	local maxWidth = math.min(IsMobile and 360 or 420, rowWidth)
	local minWidth = math.min(IsMobile and 250 or 290, maxWidth)
	local widthRatio = IsMobile and 0.8 or 0.84
	FilterPanelWidth = math.floor(math.clamp(rowWidth * widthRatio, minWidth, maxWidth))
	FilterListWidth = math.max(96, FilterPanelWidth - 24)
end

function _VH_UpdateFilterFade()
	if not FilterFade or not FilterFade.Parent or not FilterScroll or not FilterScroll.Parent then return end
	local scale = (PanelUIScale and PanelUIScale.Scale) or 1
	if scale <= 0 then scale = 1 end
	local windowHeight = FilterScroll.AbsoluteWindowSize.Y / scale
	local remaining = FilterScroll.CanvasSize.Y.Offset - windowHeight - FilterScroll.CanvasPosition.Y
	FilterFade.Visible = FilterPanel.Visible and windowHeight > 0 and remaining > 6
end

function RebuildFilterPanel()
	if not FilterPanel or not FilterPanel.Parent then return end
	_VH_UpdateFilterPanelWidth()
	_VH_ClearFilterButtons()
	local categories, tags, status = _VH_GetFilterOptions()
	local y = 0
	y = _VH_AddFilterSection(VeloxIcons.Book, categories, FilterState.Categories, y, nil)
	y = _VH_AddFilterSection(VeloxIcons.Tag, tags, FilterState.Tags, y, nil)
	y = _VH_AddFilterSection(VeloxIcons.Checklist, status, FilterState.Status, y, FilterStatusIcons)
	if y == 0 then
		local emptyIcon = CreateVeloxIcon(FilterList, VeloxIcons.Info, 18, _VH_RGB(92, 98, 130), UDim2.new(0, FilterListWidth / 2 - 9, 0, 11), nil, 1555, "FilterEmptyIcon")
		emptyIcon.Name = "FilterEmptyIcon"
		y = 40
	end
	FilterList.Size = UDim2.new(0, FilterListWidth, 0, y)
	FilterScroll.CanvasSize = UDim2.new(0, 0, 0, y + 4)
	FilterScroll.CanvasPosition = Vector2.new(0, 0)
	FilterPanelDesiredHeight = math.clamp(y + 4 + 46, 100, IsMobile and 190 or 240)
	_VH_UpdateFilterControl()
	if FilterPanel.Visible then PositionOpenPanels() end
	_VH_UpdateFilterFade()
end

_VH_RegConn(FilterScroll:GetPropertyChangedSignal("CanvasPosition"):Connect(_VH_UpdateFilterFade))
pcall(function() _VH_RegConn(FilterScroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(_VH_UpdateFilterFade)) end)
_VH_RegConn(FilterPanel:GetPropertyChangedSignal("Visible"):Connect(_VH_UpdateFilterFade))

function _VH_SetPopupPosition(panel, anchor, preferredWidth, preferredHeight, margin)
	if not panel or not panel.Parent or not SearchRow or not SearchRow.Parent then return end
	margin = margin or 10
	local scale = (PanelUIScale and PanelUIScale.Scale) or 1
	if scale <= 0 then scale = 1 end
	local contentSize = MainContent.AbsoluteSize
	local contentWidth, contentHeight = contentSize.X / scale, contentSize.Y / scale
	if contentWidth <= 0 or contentHeight <= 0 then
		local panelSize = MainPanel.Size
		contentWidth, contentHeight = panelSize.X.Offset - SideWidth, panelSize.Y.Offset
	end
	local rowBottom = SearchRow.Position.Y.Offset + SearchRow.Size.Y.Offset
	local rowRight = contentWidth * (SearchRow.Position.X.Scale + SearchRow.Size.X.Scale) + SearchRow.Position.X.Offset + SearchRow.Size.X.Offset
	local top = rowBottom + 6
	local width = math.min(preferredWidth, math.max(120, contentWidth - margin * 2))
	local minHeight = 96
	local height = math.min(preferredHeight, math.max(minHeight, contentHeight - margin - top))
	if top + height > contentHeight - margin then
		top = math.max(margin, contentHeight - margin - height)
	end
	panel.Size = UDim2.new(0, width, 0, height)
	panel.Position = UDim2.new(0, math.max(margin, rowRight - width), 0, top)
end

function PositionOpenPanels()
	if DropdownContainer and DropdownContainer.Visible then
		_VH_SetPopupPosition(DropdownContainer, SortDropdownBtn, SortPanelWidth, SortPanelHeight, 10)
	end
	if FilterPanel and FilterPanel.Visible then
		_VH_SetPopupPosition(FilterPanel, FilterBtn, FilterPanelWidth, FilterPanelDesiredHeight, 10)
		_VH_UpdateFilterFade()
	end
	if PositionManualRefreshDropdown and ManualRefreshDropdown and ManualRefreshDropdown.Visible then
		PositionManualRefreshDropdown()
	end
end

function _VH_ClampGuiToViewport(gui, viewport)
	if not gui or not gui.Parent then return end
	local size = gui.AbsoluteSize
	local anchor = gui.AnchorPoint or Vector2.new(0.5, 0.5)
	local halfX = size.X * anchor.X
	local halfY = size.Y * anchor.Y
	local currentX = gui.Position.X.Scale * viewport.X + gui.Position.X.Offset
	local currentY = gui.Position.Y.Scale * viewport.Y + gui.Position.Y.Offset
	local minX = halfX
	local maxX = math.max(minX, viewport.X - (size.X - halfX))
	local minY = halfY
	local maxY = math.max(minY, viewport.Y - (size.Y - halfY))
	gui.Position = UDim2.new(0, math.clamp(currentX, minX, maxX), 0, math.clamp(currentY, minY, maxY))
end

function RefreshViewportLayout()
	if isDestroying or not MainPanel or not MainPanel.Parent then return end
	MainPanel.Size = GetPanelSize()
	local camera = workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
	_VH_ClampGuiToViewport(MainPanel, viewport)
	if FilterPanel and FilterPanel.Visible and RebuildFilterPanel then
		RebuildFilterPanel()
	elseif PositionOpenPanels then
		PositionOpenPanels()
	end
end

viewportConn = nil
function BindCamera()
	if viewportConn then _VH_UnregConn(viewportConn); viewportConn = nil end
	local cam = workspace.CurrentCamera
	if not cam then return end
	viewportConn = _VH_RegConn(cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		if isDestroying then return end
		local viewport = cam.ViewportSize
		_VH_ClampGuiToViewport(MainPanel, viewport)
		_VH_ClampGuiToViewport(FloatingBtn, viewport)
		RefreshViewportLayout()
		PositionOpenPanels()
	end))
end

BindCamera()
RefreshViewportLayout()
_VH_RegConn(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	if isDestroying then return end
	BindCamera()
	RefreshViewportLayout()
end))
filterVersion = 0
SortMode = "Most Relevant"
SortOptions = {
	"Most Relevant", "A-Z", "Z-A", "Newest", "Oldest",
	"Updated Today", "Updated This Week", "Updated This Month"
}

function _VH_NormalizeSearchText(value)
	if type(value) ~= "string" then return "" end
	value = string.lower(value)
	value = string.gsub(value, "[^%w%s%._%-]+", " ")
	value = string.gsub(value, "_", " ")
	value = string.gsub(value, "%s+", " ")
	return (string.gsub(value, "^%s*(.-)%s*$", "%1"))
end

function _VH_FieldMatchScore(field, token, exactWeight, prefixWeight, containsWeight)
	if type(field) ~= "string" or field == "" then return 0 end
	if field == token then return exactWeight end
	if string.sub(field, 1, #token) == token then return prefixWeight end
	if string.find(field, token, 1, true) then return containsWeight end
	return 0
end

function _VH_SearchRelevance(scr, query, isNormalized)
	if not scr then return 0, false end
	if not isNormalized then query = _VH_NormalizeSearchText(query) end
	if query == "" then return 0, true end

	local fieldsTitle = scr.SearchTitleNormalized or _VH_NormalizeSearchText(scr.SearchTitle)
	local fieldsGame = scr.SearchGame or ""
	local fieldsDescription = scr.SearchDesc or ""
	local fieldsCategory = scr.SearchCategory or ""
	local fieldsTags = scr.SearchTags or ""
	local score = 0
	local fullPhrase = query
	if fieldsTitle == fullPhrase then score = score + 1400
	elseif string.sub(fieldsTitle, 1, #fullPhrase) == fullPhrase then score = score + 1050
	elseif string.find(fieldsTitle, fullPhrase, 1, true) then score = score + 850 end
	if fieldsGame == fullPhrase then score = score + 900
	elseif string.sub(fieldsGame, 1, #fullPhrase) == fullPhrase then score = score + 680
	elseif string.find(fieldsGame, fullPhrase, 1, true) then score = score + 520 end
	if string.find(fieldsCategory, fullPhrase, 1, true) then score = score + 360 end
	if string.find(fieldsTags, fullPhrase, 1, true) then score = score + 380 end
	if string.find(fieldsDescription, fullPhrase, 1, true) then score = score + 200 end

	local allTokensMatched = true
	for token in string.gmatch(query, "%S+") do
		local best = 0
		best = math.max(best, _VH_FieldMatchScore(fieldsTitle, token, 220, 180, 150))
		best = math.max(best, _VH_FieldMatchScore(fieldsGame, token, 180, 145, 120))
		best = math.max(best, _VH_FieldMatchScore(fieldsTags, token, 165, 135, 110))
		best = math.max(best, _VH_FieldMatchScore(fieldsCategory, token, 150, 120, 95))
		best = math.max(best, _VH_FieldMatchScore(fieldsDescription, token, 95, 70, 50))
		if best <= 0 then
			allTokensMatched = false
			break
		end
		score = score + best
	end
	return score, allTokensMatched
end

local function _VH_MapMatch(map, key)
	if not _VH_FilterMapHasSelection(map) then return true end
	return map[_VH_NormalizeFilterKey(key)] == true
end

local function _VH_HasSelectedTag(data, selectedTags)
	local tags = type(data) == "table" and data.Tags or nil
	if type(tags) == "table" then
		for _, tag in ipairs(tags) do
			local key = _VH_NormalizeFilterKey(tag)
			if key ~= "" and selectedTags[key] == true then return true end
		end
	elseif type(tags) == "string" then
		for tag in string.gmatch(tags, "[^,;|]+") do
			local key = _VH_NormalizeFilterKey(tag)
			if key ~= "" and selectedTags[key] == true then return true end
		end
	end
	return false
end

function _VH_ScriptPassesFilters(scr)
	if FilterState.Favorites and SavedData.Favorites[scr.Id] ~= true then return false end

	local data = scr.Data or {}
	if _VH_FilterMapHasSelection(FilterState.Categories) then
		if not _VH_MapMatch(FilterState.Categories, data.Category) then return false end
	end

	if _VH_FilterMapHasSelection(FilterState.Tags) and not _VH_HasSelectedTag(data, FilterState.Tags) then
		return false
	end

	if not _VH_StatusPass(scr) then return false end
	return true
end

function _VH_IsInSortWindow(timestamp, mode)
	if mode == "Updated Today" then return IsCalendarDay(timestamp) end
	if mode == "Updated This Week" then return IsCalendarWeek(timestamp) end
	if mode == "Updated This Month" then return IsCalendarMonth(timestamp) end
	return false
end

function _VH_SortPriority(scr, mode)
	if not mode or mode == "Most Relevant" then return 0 end
	return _VH_IsInSortWindow(scr.LastUpdatedNumber, mode) and 1 or 0
end

function UpdateFilter()
	if isDestroying then return end
	filterVersion = filterVersion + 1
	local currentVersion = filterVersion
	task.defer(function()
		local ok, err = xpcall(function()
			if isDestroying or currentVersion ~= filterVersion then return end
			local query = _VH_NormalizeSearchText(SearchInput.Text or "")
			if RecommendationPanel and RecommendationPanel.Parent then
				RecommendationPanel.Visible = #RecommendationItems > 0 and currentTab == "Scripts" and currentScriptCategory == "Games" and query == "" and _VH_GetFilterCount() == 0
			end

			local matches = {}
			local currentSort = SortMode
			local windowSort = currentSort == "Updated Today" or currentSort == "Updated This Week" or currentSort == "Updated This Month"

			for _, scr in ipairs(RegisteredScripts) do
				if currentVersion ~= filterVersion then return end
				local relevance, searchMatch = _VH_SearchRelevance(scr, query, true)
				local visible = searchMatch and _VH_ScriptPassesFilters(scr)
				scr.SearchRelevance = relevance
				if scr.Instance.Visible ~= visible then scr.Instance.Visible = visible end
				if visible then
					if windowSort then scr.SortWindow = _VH_SortPriority(scr, currentSort) end
					matches[#matches + 1] = scr
				end
			end

			if currentVersion ~= filterVersion then return end

			table.sort(matches, function(a, b)
				if currentSort == "Most Relevant" and query ~= "" then
					if a.SearchRelevance ~= b.SearchRelevance then return a.SearchRelevance > b.SearchRelevance end
				end

				if currentSort == "Most Relevant" then
					if a.Recommended ~= b.Recommended then return a.Recommended == true end
					if a.RecommendationScore ~= b.RecommendationScore then return a.RecommendationScore > b.RecommendationScore end
					if a.RecommendationRank ~= b.RecommendationRank then return a.RecommendationRank < b.RecommendationRank end
					if a.TagPriority ~= b.TagPriority then return a.TagPriority > b.TagPriority end
					if a.LastUpdatedNumber ~= b.LastUpdatedNumber then return a.LastUpdatedNumber > b.LastUpdatedNumber end
				elseif currentSort == "A-Z" then
					if a.SearchTitle ~= b.SearchTitle then return a.SearchTitle < b.SearchTitle end
				elseif currentSort == "Z-A" then
					if a.SearchTitle ~= b.SearchTitle then return a.SearchTitle > b.SearchTitle end
				elseif currentSort == "Oldest" then
					if a.LastUpdatedNumber ~= b.LastUpdatedNumber then return a.LastUpdatedNumber < b.LastUpdatedNumber end
				elseif windowSort then
					if a.SortWindow ~= b.SortWindow then return a.SortWindow > b.SortWindow end
					if a.LastUpdatedNumber ~= b.LastUpdatedNumber then return a.LastUpdatedNumber > b.LastUpdatedNumber end
				else
					if a.LastUpdatedNumber ~= b.LastUpdatedNumber then return a.LastUpdatedNumber > b.LastUpdatedNumber end
				end

				if a.SearchTitle ~= b.SearchTitle then return a.SearchTitle < b.SearchTitle end
				return a.Id < b.Id
			end)

			for order, scr in ipairs(matches) do scr.Instance.LayoutOrder = order end
			local shouldShowEmpty = #matches == 0
			if dbRefreshing then
				HideScriptEmptyState()
			elseif shouldShowEmpty then
				if #RegisteredScripts > 0 then
					SetScriptEmptyState("no_matches", currentScriptCategory)
				else
					SetScriptEmptyState("blank", currentScriptCategory)
				end
			else
				HideScriptEmptyState()
			end
			EmptyStateMessage.Text = shouldShowEmpty and "No scripts matched your search or filters." or ""
				AppliedSearchQuery = query
				_VH_ScheduleImageLoad()
		end, function(message) return tostring(message) end)
		if not ok then _VH_Log("error", "catalog filter feature failed: " .. tostring(err)) end
	end)
end

_VH_RegConn(SearchInput:GetPropertyChangedSignal("Text"):Connect(function()
	ClearSearchBtn.Visible = (SearchInput.Text ~= "")
	SearchDebounceGeneration = SearchDebounceGeneration + 1
	local debounceGeneration = SearchDebounceGeneration
	if typingTask then
		if type(task.cancel) == "function" then pcall(task.cancel, typingTask) end
		typingTask = nil
	end
	typingTask = task.delay(0.16, function()
		if debounceGeneration ~= SearchDebounceGeneration then return end
		typingTask = nil
		if isDestroying or not SearchInput or not SearchInput.Parent then return end
		if _VH_NormalizeSearchText(SearchInput.Text or "") ~= AppliedSearchQuery then UpdateFilter() end
	end)
end))

_VH_RegConn(ClearSearchBtn.Activated:Connect(function()
	SearchInput.Text = ""
	if SearchInput:IsFocused() then SearchInput:ReleaseFocus() end
end))

_VH_RegConn(FilterBtn.Activated:Connect(function()
	if isDestroying then return end
	if DropdownContainer then DropdownContainer.Visible = false end
	if FilterPanel and FilterPanel.Visible then
		FilterPanel.Visible = false
	else
		RebuildFilterPanel()
		FilterPanel.Visible = true
		PositionOpenPanels()
	end
end))

_VH_RegConn(FilterClearButton.Activated:Connect(function()
	if _VH_GetFilterCount() == 0 then return end
	FilterState.Favorites = false
	table.clear(FilterState.Categories)
	table.clear(FilterState.Tags)
	table.clear(FilterState.Status)
	RebuildFilterPanel()
	UpdateFilter()
end))

_VH_RegConn(FilterFavButton.Activated:Connect(function()
	FilterState.Favorites = not FilterState.Favorites
	_VH_UpdateFilterControl()
	UpdateFilter()
end))

SortOptionVisuals = {
	["Most Relevant"] = { Icon = VeloxIcons.Sparkles },
	["A-Z"] = { Icon = VeloxIcons.Sort, Badge = "A-Z" },
	["Z-A"] = { Icon = VeloxIcons.Sort, Badge = "Z-A", Rotation = 180 },
	["Newest"] = { Icon = VeloxIcons.Flame },
	["Oldest"] = { Icon = VeloxIcons.Book },
	["Updated Today"] = { Icon = VeloxIcons.RefreshCatalog, Badge = "24H" },
	["Updated This Week"] = { Icon = VeloxIcons.RefreshCatalog, Badge = "7D" },
	["Updated This Month"] = { Icon = VeloxIcons.RefreshCatalog, Badge = "30D" }
}

function _VH_SetSortCaption(option)
	if not SortPanelCaption or not SortPanelCaption.Parent then return end
	SortPanelCaption.Text = L(option)
	SortPanelCaption:SetAttribute("VeloxTranslationKey", option)
end

function _VH_RefreshSortButtons()
	for _, child in ipairs(SortGrid:GetChildren()) do
		if child:IsA("TextButton") then
			local active = child:GetAttribute("SortMode") == SortMode
			child.BackgroundColor3 = active and _VH_RGB(46, 34, 100) or Theme.BackgroundSecondary
			local stroke = child:FindFirstChild("SortStroke")
			if stroke and stroke:IsA("UIStroke") then
				stroke.Color = active and Theme.Accent or Theme.Stroke
				stroke.Transparency = active and 0.05 or 0.35
			end
			local icon = child:FindFirstChild("SortTileIcon")
			if icon and icon:IsA("ImageLabel") then
				icon.ImageColor3 = active and _VH_RGB(214, 206, 255) or Theme.TextSecondary
			end
			local badge = child:FindFirstChild("SortTileBadge")
			if badge and badge:IsA("TextLabel") then
				badge.TextColor3 = active and _VH_RGB(232, 226, 255) or Theme.TextSecondary
			end
		end
	end
	_VH_SetSortCaption(SortMode)
	local nonDefault = SortMode ~= "Most Relevant"
	if SortIcon and SortIcon.Parent then
		SortIcon.ImageColor3 = nonDefault and _VH_RGB(204, 192, 255) or Theme.TextSecondary
	end
	if SortActiveDot and SortActiveDot.Parent then SortActiveDot.Visible = nonDefault end
end

function _VH_BuildSortTile(order, option)
	local visual = SortOptionVisuals[option] or { Icon = VeloxIcons.Sort }
	local column = (order - 1) % SortPanelColumns
	local row = math.floor((order - 1) / SortPanelColumns)
	local btn = Instance.new("TextButton", SortGrid)
	btn.Name = "Sort_" .. tostring(order)
	btn.Size = UDim2.new(0, SortTileWidth, 0, SortTileHeight)
	btn.Position = UDim2.new(0, 2 + column * (SortTileWidth + SortTileGap), 0, 2 + row * (SortTileHeight + SortTileGap))
	btn.BackgroundColor3 = Theme.BackgroundSecondary
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.ZIndex = 1604
	btn.LayoutOrder = order
	btn:SetAttribute("SortMode", option)
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 11)
	local stroke = Instance.new("UIStroke", btn)
	stroke.Name = "SortStroke"
	stroke.Color = Theme.Stroke
	stroke.Transparency = 0.35
	stroke.Thickness = 1
	pcall(function() stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end)

	local hasBadge = visual.Badge ~= nil
	local iconSize = hasBadge and 15 or 18
	local iconPosition = hasBadge and UDim2.new(0.5, -iconSize / 2, 0, 7) or UDim2.new(0.5, -iconSize / 2, 0.5, -iconSize / 2)
	local icon = CreateVeloxIcon(btn, visual.Icon, iconSize, Theme.TextSecondary, iconPosition, nil, 1605, "SortTileIcon")
	if visual.Rotation then icon.Rotation = visual.Rotation end
	if hasBadge then
		local badge = Instance.new("TextLabel", btn)
		badge.Name = "SortTileBadge"
		badge.Size = UDim2.new(1, 0, 0, 10)
		badge.Position = UDim2.new(0, 0, 1, -(IsMobile and 15 or 16))
		badge.BackgroundTransparency = 1
		badge.Text = visual.Badge
		badge.TextColor3 = Theme.TextSecondary
		badge.Font = Enum.Font.GothamBold
		badge.TextSize = 8
		badge.TextXAlignment = Enum.TextXAlignment.Center
		badge.ZIndex = 1605
	end

	if not IsMobile then
		_VH_RegConn(btn.MouseEnter:Connect(function()
			if isDestroying then return end
			_VH_SetSortCaption(option)
			if SortMode ~= option then btn.BackgroundColor3 = Theme.CardHover end
		end))
		_VH_RegConn(btn.MouseLeave:Connect(function()
			if isDestroying then return end
			_VH_RefreshSortButtons()
		end))
	end
	_VH_RegConn(btn.Activated:Connect(function()
		SortMode = option
		DropdownContainer.Visible = false
		_VH_RefreshSortButtons()
		UpdateFilter()
	end))
	return btn
end

for order, option in ipairs(SortOptions) do
	_VH_BuildSortTile(order, option)
end
_VH_RefreshSortButtons()

_VH_RegConn(SortDropdownBtn.Activated:Connect(function()
	if isDestroying then return end
	if FilterPanel then FilterPanel.Visible = false end
	if DropdownContainer.Visible then
		DropdownContainer.Visible = false
	else
		_VH_RefreshSortButtons()
		DropdownContainer.Visible = true
		PositionOpenPanels()
	end
end))

function _VH_ClosePopups()
	if DropdownContainer then DropdownContainer.Visible = false end
	if FilterPanel then FilterPanel.Visible = false end
end

function _VH_SyncPopupCatcher()
	if PopupCatcher and PopupCatcher.Parent then
		PopupCatcher.Visible = (DropdownContainer and DropdownContainer.Visible) or (FilterPanel and FilterPanel.Visible) or false
	end
end

_VH_RegConn(DropdownContainer:GetPropertyChangedSignal("Visible"):Connect(_VH_SyncPopupCatcher))
_VH_RegConn(FilterPanel:GetPropertyChangedSignal("Visible"):Connect(_VH_SyncPopupCatcher))
_VH_RegConn(PopupCatcher.Activated:Connect(_VH_ClosePopups))
_VH_RegConn(SearchInput.Focused:Connect(_VH_ClosePopups))

TabIndicator = Instance.new("Frame", TabContainer)
TabIndicator.Size = UDim2.new(0, 3, 0, IsMobile and 26 or 30)
TabIndicator.Position = UDim2.new(0, 0, 0, 5)
TabIndicator.BackgroundColor3 = Color3.new(1, 1, 1)
TabIndicator.BorderSizePixel = 0
TabIndicator.ZIndex = 8
Instance.new("UICorner", TabIndicator).CornerRadius = UDim.new(1, 0)
do
	local indicatorGradient = Instance.new("UIGradient", TabIndicator)
	indicatorGradient.Rotation = 90
	indicatorGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Theme.AccentAlt),
		ColorSequenceKeypoint.new(1, Theme.Accent)
	})
end
TabIconAssetIds = { Changelog = VeloxIcons.Changelog, Scripts = VeloxIcons.Scripts, Settings = VeloxIcons.Settings, ["How to Use"] = VeloxIcons.HowToUse }
TabOrder = { "Home", "Scripts", "Changelog", "Settings", "How to Use" }
TabButtonCache = {}
TabIndexByName = {}
TabLayout = { Height = IsMobile and 36 or 40, Step = IsMobile and 40 or 46 }
TabViewBasePositions = setmetatable({}, { __mode = "k" })

function _VH_BuildHomeGlyph(icon, color)
	icon.Image = ""
	icon:SetAttribute("Glyph", true)
	local function roofBar(px, rotation)
		local bar = Instance.new("Frame", icon)
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.new(px, 0, 0.31, 0)
		bar.Size = UDim2.new(0.56, 0, 0, 1.6)
		bar.Rotation = rotation
		bar.BackgroundColor3 = color
		bar.BorderSizePixel = 0
		bar.Active = false
		bar.ZIndex = 7
		Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)
		bar:SetAttribute("GlyphPart", true)
	end
	roofBar(0.3, -43.5)
	roofBar(0.7, 43.5)
	local body = Instance.new("Frame", icon)
	body.Position = UDim2.new(0.22, 0, 0.5, 0)
	body.Size = UDim2.new(0.56, 0, 0.38, 0)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Active = false
	body.ZIndex = 7
	Instance.new("UICorner", body).CornerRadius = UDim.new(0, 2)
	local bodyStroke = Instance.new("UIStroke", body)
	bodyStroke.Color = color
	bodyStroke.Thickness = 1.6
	bodyStroke:SetAttribute("GlyphPart", true)
	local door = Instance.new("Frame", icon)
	door.Position = UDim2.new(0.43, 0, 0.66, 0)
	door.Size = UDim2.new(0.14, 0, 0.22, 0)
	door.BackgroundColor3 = color
	door.BorderSizePixel = 0
	door.Active = false
	door.ZIndex = 7
	Instance.new("UICorner", door).CornerRadius = UDim.new(0, 1)
	door:SetAttribute("GlyphPart", true)
end

function _VH_TintTabIcon(icon, color, animate)
	if not icon then return end
	local info = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if icon:GetAttribute("Glyph") then
		for _, part in ipairs(icon:GetDescendants()) do
			if part:GetAttribute("GlyphPart") then
				local props = part:IsA("UIStroke") and { Color = color } or { BackgroundColor3 = color }
				if animate then
					_VH_SafeTween(part, info, props)
				else
					for key, value in pairs(props) do part[key] = value end
				end
			end
		end
	elseif icon:IsA("ImageLabel") then
		if animate then _VH_SafeTween(icon, info, { ImageColor3 = color }) else icon.ImageColor3 = color end
	end
end

function _VH_LayoutTabs()
	if not TabContainer or not TabContainer.Parent then return end
	local count = #TabOrder
	local panelHeight = MainPanel.Size.Y.Offset
	if panelHeight <= 0 then panelHeight = IsMobile and 360 or 580 end
	local top = TabContainer.Position.Y.Offset
	local cardHeight = IsMobile and 106 or 126
	local compact = false
	local available = panelHeight - top - cardHeight - 20
	if available < count * (IsMobile and 30 or 34) then
		compact = true
		cardHeight = IsMobile and 52 or 56
		available = panelHeight - top - cardHeight - 20
	end
	local gap = IsMobile and 4 or 6
	local step = math.clamp(math.floor(available / count), IsMobile and 26 or 30, IsMobile and 42 or 48)
	local height = math.max(IsMobile and 22 or 24, math.min(step - gap, IsMobile and 36 or 40))
	TabLayout.Height = height
	TabLayout.Step = step
	TabContainer.Size = UDim2.new(1, -20, 0, step * count)
	for name, btn in pairs(TabButtonCache) do
		local index = TabIndexByName[name]
		if btn and btn.Parent and index then
			btn.Size = UDim2.new(1, -10, 0, height)
			btn.Position = UDim2.new(0, 5, 0, (index - 1) * step)
		end
	end
	local indicatorHeight = math.max(12, height - 10)
	TabIndicator.Size = UDim2.new(0, 3, 0, indicatorHeight)
	local activeButton = TabButtonCache[currentTab]
	if activeButton and activeButton.Parent then
		local indicatorY = activeButton.Position.Y.Offset + (activeButton.Size.Y.Offset - indicatorHeight) / 2
		_VH_SafeTween(TabIndicator, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(0, 0, 0, indicatorY) })
	end
	if SidebarCredits then
		SidebarCredits.Size = UDim2.new(1, -20, 0, compact and cardHeight or (IsMobile and 106 or 126))
		if SidebarCreditRole then SidebarCreditRole.Visible = not compact end
		if SidebarSubscribe then SidebarSubscribe.Visible = not compact end
		if SidebarDiscord then SidebarDiscord.Visible = not compact end
	end
end

function _VH_SwitchTab(name)
	if isDestroying then return end
	local index = TabIndexByName[name]
	if not index then return end
	local indicatorButton = TabButtonCache[name]
	local indicatorY = indicatorButton and indicatorButton.Position.Y.Offset + (indicatorButton.Size.Y.Offset - TabIndicator.Size.Y.Offset) / 2
		or (index - 1) * TabLayout.Step + (TabLayout.Height - TabIndicator.Size.Y.Offset) / 2
	if currentTab == name then
		_VH_SafeTween(TabIndicator, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(0, 0, 0, indicatorY) })
		return
	end
	currentTab = name
	if name == "How to Use" then _VH_EnsureHowToContent() end
	if name == "Changelog" then _VH_EnsureChangelogContent() end
	DropdownContainer.Visible = false
	if FilterPanel then FilterPanel.Visible = false end
	_VH_SafeTween(TabIndicator, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(0, 0, 0, indicatorY) })
	SectionHeaderLabel.Text = GetLocalizedSectionHeader(name)
	SectionHeaderLabel.Visible = true
	SectionHeaderLabel.TextTransparency = 1
	_VH_SafeTween(SectionHeaderLabel, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextTransparency = 0 })
	ScriptCategoryRow.Visible = (name == "Scripts")
	SearchRow.Visible = (name == "Scripts")
	if name == "Scripts" then
		UpdateScriptCategoryButtons()
		UpdateFilter()
		SearchRow.BackgroundTransparency = 1
	elseif SearchInput and SearchInput.Parent then
		pcall(function() SearchInput:ReleaseFocus() end)
	end
	for tName, view in pairs(TabViews) do
		view.Visible = (tName == name)
		if view.Visible then
			view.CanvasPosition = Vector2.new(0, 0)
			local basePos = TabViewBasePositions[view]
			if not basePos then basePos = view.Position; TabViewBasePositions[view] = basePos end
			view.Position = UDim2.new(basePos.X.Scale, basePos.X.Offset, basePos.Y.Scale, basePos.Y.Offset + 14)
			_VH_SafeTween(view, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = basePos })
		end
	end
	for tName, tBtn in pairs(TabButtonCache) do
		local active = tName == currentTab
		local activeColor = active and Theme.TextPrimary or Theme.TextSecondary
		_VH_CancelHoverTween(tBtn)
		_VH_SafeTween(tBtn, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundColor3 = active and Theme.AccentSoft or Theme.BackgroundSecondary,
			BackgroundTransparency = active and 0.1 or 1
		})
		local tabOutline = tBtn:FindFirstChild("TabOutline")
		if tabOutline and tabOutline:IsA("UIStroke") then
			tabOutline.Color = Theme.Accent
			_VH_SafeTween(tabOutline, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = active and 0.55 or 1 })
		end
		_VH_TintTabIcon(tBtn:FindFirstChild("TabIcon"), activeColor, true)
		local childLabel = tBtn:FindFirstChild("TabLabel")
		if childLabel then _VH_SafeTween(childLabel, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextColor3 = activeColor }) end
	end
	if name == "Home" and type(_VH_RefreshHome) == "function" then _VH_RefreshHome() end
end

function CreateTab(name, index)
	TabIndexByName[name] = index
	local isActive = name == currentTab
	local btn = Instance.new("TextButton", TabContainer)
	btn.Name = "Tab_" .. name
	btn.Size = UDim2.new(1, -10, 0, TabLayout.Height)
	btn.Position = UDim2.new(0, 5, 0, (index - 1) * TabLayout.Step)
	btn.BackgroundColor3 = isActive and Theme.AccentSoft or Theme.BackgroundSecondary
	btn.BackgroundTransparency = isActive and 0.1 or 1
	btn.BorderSizePixel = 0
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.ClipsDescendants = true
	btn.ZIndex = 12
	btn.Active = true
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)
	local tabStroke = Instance.new("UIStroke", btn)
	tabStroke.Name = "TabOutline"
	tabStroke.Color = Theme.Accent
	tabStroke.Transparency = isActive and 0.55 or 1
	tabStroke.Thickness = 1

	local icon = Instance.new("ImageLabel", btn)
	icon.Name = "TabIcon"
	icon.Size = UDim2.new(0, IsMobile and 18 or 20, 0, IsMobile and 18 or 20)
	icon.Position = UDim2.new(0, IsMobile and 10 or 12, 0.5, -(IsMobile and 9 or 10))
	icon.BackgroundTransparency = 1
	icon.BorderSizePixel = 0
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Active = false
	icon.ZIndex = 6
	local iconColor = isActive and Theme.TextPrimary or Theme.TextSecondary
	if name == "Home" then
		_VH_BuildHomeGlyph(icon, iconColor)
	else
		icon.Image = TabIconAssetIds[name] or ""
		icon.ImageColor3 = iconColor
	end

	local label = Instance.new("TextLabel", btn)
	label.Name = "TabLabel"
	label.Size = UDim2.new(1, -(IsMobile and 40 or 46), 1, 0)
	label.Position = UDim2.new(0, IsMobile and 36 or 40, 0, 0)
	label.BackgroundTransparency = 1
	label.Text = GetLocalizedTabName(name)
	label:SetAttribute("VeloxTranslationKey", name)
	label.TextColor3 = iconColor
	label.Font = Enum.Font.GothamMedium
	label.TextSize = IsMobile and 10 or 13
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Active = false
	label.ZIndex = 6

	TabButtonCache[name] = btn
	ApplyInteractiveAnimations(btn, nil, nil, nil, nil, nil, nil)
	if not IsMobile then
		_VH_RegConn(btn.MouseEnter:Connect(function()
			if isDestroying or currentTab == name then return end
			_VH_HoverTween(btn, { BackgroundColor3 = Theme.CardHover, BackgroundTransparency = 0.78 })
		end))
		_VH_RegConn(btn.MouseLeave:Connect(function()
			if isDestroying or currentTab == name then return end
			_VH_HoverTween(btn, { BackgroundTransparency = 1 })
		end))
	end
	_VH_RegConn(btn.Activated:Connect(function() _VH_SwitchTab(name) end))
end
for index, tabName in ipairs(TabOrder) do CreateTab(tabName, index) end
_VH_RegConn(MainPanel:GetPropertyChangedSignal("Size"):Connect(function() _VH_LayoutTabs() end))
_VH_LayoutTabs()
_VH_UpdateFilterControl()

HubChangelog = {
	{
		Version = "v" .. HubVersion,
		Title = "Card Animations, Catalog Reliability & Stability",
		Items = {
			"Script cards now react to presses with a smooth scale-down and soft fade that returns instantly. It handles rapid taps and scrolling without delaying the card action.",
			"Catalog loading validates every entry, skips broken ones without breaking the list, and tells you how many were skipped.",
			"Added a backup catalog mirror and an offline saved copy, so the hub still loads when the main source is unreachable.",
			"Settings are now versioned and migrate automatically. A damaged settings file is backed up instead of silently reset.",
			"Large catalogs build in small batches and card images load as you scroll, keeping the hub responsive and lighter on memory.",
			"Search skips redundant refreshes, and recommendation updates no longer redraw cards that did not change.",
			"Added Copy Diagnostics in Settings, a Cached status for offline catalogs, and clearer catalog and background error messages.",
			"Card buttons are taller on mobile for easier tapping.",
			"Executor detection now uses protected calls and a shared fallback, so an unsupported executor-name API cannot interrupt startup or diagnostics.",
			"Startup now validates required services and stops cleanly if LocalPlayer is not available within 15 seconds.",
			"Script downloads now use bounded timeouts, limited retries, and shorter maximum backoff delays; catalog requests retain their existing timeout and mirror fallback.",
			"Cleanup is idempotent, connection disconnections are protected, and new connections are rejected after unload begins.",
			"UI action errors are logged instead of being silently discarded, and tween creation failures no longer interrupt the caller.",
			"Mobile devices build catalog cards in smaller batches and use a lower update rate for decorative Christmas animations."
		}
	},
	{
		Version = "v2.0.9",
		Title = "Optimization & Stability",
		Items = {
			"Sped up search and sorting: each query is processed once per search, filters run only on matching scripts, and date-based sorts no longer recalculate dates on every comparison.",
			"Fixed the panel and open popups not following screen-size changes after the game replaced the camera.",
			"Made the FPS counter more accurate by measuring over the exact sampling interval, and cached the ping reading.",
			"Reduced idle work: the Home refresh loop now sleeps longer while Home is not open.",
			"Removed unused assignments and redundant layout code while keeping every fallback and compatibility check."
		}
	},
	{
		Version = "v2.0.8",
		Title = "UI Redesign, Optimization & Stability",
		Items = {
			"Redesigned notifications as compact rectangular cards in the bottom-right corner, with a status icon, title, and message; fade-and-slide animations; stacking; hover-to-pause timers; and tap-to-dismiss. Cards follow the active theme, with snow caps on Christmas.",
			"Refreshed the default theme with a black, graphite, and white palette. Christmas theme colors are unchanged.",
			"Aligned the Christmas and Default themes: the tree and logo share the same size and vertical position, and the header keeps identical dimensions in both.",
			"Fixed the minimize button so its symbol is centered inside the circle at every UI scale.",
			"Redesigned Filters and Sort Scripts with compact icon-first layouts, wrapping chips, one-tap Favorites and Clear controls, and a clear selected-order indicator.",
			"Recommended For You pills now fit their text at every UI scale: names wrap or shrink cleanly, reason labels stay visible, and narrow screens show fewer pills per page.",
			"Improved panel positioning on smaller displays at higher UI scales, and open popups re-fit after a scale change.",
			"Filters, Sort, language, and refresh popups stay in position and close when the catalog category changes.",
			"Fixed clipped outlines and card controls, and improved spacing and button sizing on narrow screens.",
			"Fixed minimizing and restoring resetting tab highlights and the panel size after Clear UI Cache on mobile.",
			"Removed the How to Use auto-navigation bar so the guide uses the full content area, and updated the guide to match the current Filters and Sort controls.",
			"Added a current-game thumbnail to Home with an automatic fallback image.",
			"Reduced background work: holiday animations update in a single step, catalog auto-refresh sleeps in longer intervals, and the How to Use guide and Changelog are built on first open.",
			"Removed animated Christmas light strings and tree bulbs while keeping the tree, ornaments, snowfall, greeting, and theme colors.",
			"Hardened search debounce handling, prevented stale UI-scale layout callbacks, and corrected relative last-updated labels.",
			"Improved cleanup of catalog-card connections while preserving catalog, image, configuration, and compatibility fallbacks."
		}
	},
	{
		Version = "v2.0.7",
		Title = "Final Security, Compatibility & Stability Update",
		Items = {
			"Improved launch validation and compatibility checks for more consistent script initialization.",
			"Strengthened execution safeguards and launch-context cleanup.",
			"Fixed connection-status handling for Games and Utilities to prevent duplicate displays and conflicting updates.",
			"Improved status restoration and error handling when switching catalog categories.",
			"Improved GUI cleanup to prevent duplicate Velox Hub interfaces on re-execution.",
			"Improved compiler-error reporting for compatibility and local-register-limit failures.",
			"Improved initialization stability while keeping the interface design and refresh behavior unchanged.",
			"Preserved catalog browsing, script execution, search, filters, favorites, Auto Execute, settings, and existing fallbacks."
		}
	}
}
function _VH_SurfaceCard(parent, order, accent)
	local card = Instance.new("Frame", parent)
	card.Size = UDim2.new(1, -2, 0, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = Theme.Card
	card.BorderSizePixel = 0
	card.LayoutOrder = order or 0
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 14)
	local stroke = Instance.new("UIStroke", card)
	stroke.Color = accent and Color3.new(1, 1, 1) or Theme.Stroke
	stroke.Transparency = accent and 0.3 or 0.4
	stroke.Thickness = 1
	if accent then
		local strokeGradient = Instance.new("UIGradient", stroke)
		strokeGradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Theme.Accent),
			ColorSequenceKeypoint.new(0.35, Theme.Stroke),
			ColorSequenceKeypoint.new(1, Theme.Stroke)
		})
	end
	local pad = Instance.new("UIPadding", card)
	pad.PaddingLeft = UDim.new(0, IsMobile and 11 or 14)
	pad.PaddingRight = UDim.new(0, IsMobile and 11 or 14)
	pad.PaddingTop = UDim.new(0, IsMobile and 11 or 13)
	pad.PaddingBottom = UDim.new(0, IsMobile and 11 or 13)
	local layout = Instance.new("UIListLayout", card)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, IsMobile and 7 or 9)
	return card
end

function _VH_Chip(parent, text, bgColor, order, textColor)
	local chip = Instance.new("Frame", parent)
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.Size = UDim2.new(0, 0, 0, IsMobile and 20 or 22)
	chip.BackgroundColor3 = bgColor or Theme.BackgroundMain
	chip.BackgroundTransparency = 0.1
	chip.BorderSizePixel = 0
	chip.LayoutOrder = order or 0
	Instance.new("UICorner", chip).CornerRadius = UDim.new(1, 0)
	local chipStroke = Instance.new("UIStroke", chip)
	chipStroke.Color = Theme.Stroke
	chipStroke.Transparency = 0.5
	chipStroke.Thickness = 1
	local chipPad = Instance.new("UIPadding", chip)
	chipPad.PaddingLeft = UDim.new(0, 9)
	chipPad.PaddingRight = UDim.new(0, 9)
	local label = Instance.new("TextLabel", chip)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.new(0, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = textColor or Theme.TextPrimary
	label.Font = Enum.Font.GothamBold
	label.TextSize = IsMobile and 8 or 9
	return chip, label
end

function _VH_BulletRow(parent, text, order)
	local row = Instance.new("Frame", parent)
	row.Size = UDim2.new(1, 0, 0, 0)
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.BackgroundTransparency = 1
	row.LayoutOrder = order or 0
	local dot = Instance.new("Frame", row)
	dot.Size = UDim2.new(0, 5, 0, 5)
	dot.Position = UDim2.new(0, 2, 0, IsMobile and 5 or 6)
	dot.BackgroundColor3 = Theme.Accent
	dot.BorderSizePixel = 0
	Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
	local label = Instance.new("TextLabel", row)
	label.Size = UDim2.new(1, -16, 0, 0)
	label.Position = UDim2.new(0, 16, 0, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = Theme.TextSecondary
	label.Font = Enum.Font.Gotham
	label.TextSize = IsMobile and 10 or 11
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.LineHeight = 1.1
	return row
end

function _VH_CardHeader(card, title, order, iconAsset)
	local row = Instance.new("Frame", card)
	row.Size = UDim2.new(1, 0, 0, IsMobile and 24 or 26)
	row.BackgroundTransparency = 1
	row.LayoutOrder = order
	local tileSize = IsMobile and 22 or 24
	local tile = Instance.new("Frame", row)
	tile.Size = UDim2.new(0, tileSize, 0, tileSize)
	tile.Position = UDim2.new(0, 0, 0.5, -tileSize / 2)
	tile.BackgroundColor3 = Theme.AccentSoft
	tile.BorderSizePixel = 0
	Instance.new("UICorner", tile).CornerRadius = UDim.new(0, 8)
	if iconAsset then
		local iconSize = IsMobile and 13 or 14
		CreateVeloxIcon(tile, iconAsset, iconSize, Theme.AccentText, UDim2.new(0.5, -iconSize / 2, 0.5, -iconSize / 2), nil, 3, "HeaderIcon")
	end
	local slotWidth = IsMobile and 120 or 150
	local label = Instance.new("TextLabel", row)
	label.Size = UDim2.new(1, -(tileSize + 8 + slotWidth), 1, 0)
	label.Position = UDim2.new(0, tileSize + 8, 0, 0)
	label.BackgroundTransparency = 1
	label.Text = L(title)
	label:SetAttribute("VeloxTranslationKey", title)
	label.TextColor3 = Theme.TextPrimary
	label.Font = Enum.Font.GothamBold
	label.TextSize = IsMobile and 12 or 13
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	local slot = Instance.new("Frame", row)
	slot.Size = UDim2.new(0, slotWidth, 1, 0)
	slot.Position = UDim2.new(1, -slotWidth, 0, 0)
	slot.BackgroundTransparency = 1
	local slotLayout = Instance.new("UIListLayout", slot)
	slotLayout.FillDirection = Enum.FillDirection.Horizontal
	slotLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	slotLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	slotLayout.SortOrder = Enum.SortOrder.LayoutOrder
	slotLayout.Padding = UDim.new(0, 6)
	return row, slot, label
end

function _VH_ActionButton(parent, text, order, primary, callback)
	local btn = Instance.new("TextButton", parent)
	btn.Size = UDim2.new(1, 0, 0, IsMobile and 32 or 34)
	btn.LayoutOrder = order
	btn.AutoButtonColor = false
	btn.BorderSizePixel = 0
	btn.Text = L(text)
	btn:SetAttribute("VeloxTranslationKey", text)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = IsMobile and 10 or 11
	btn.TextColor3 = primary and Color3.new(1, 1, 1) or Theme.TextPrimary
	btn.BackgroundColor3 = primary and Theme.Accent or Theme.BackgroundMain
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)
	local btnStroke = Instance.new("UIStroke", btn)
	btnStroke.Color = primary and Theme.AccentText or Theme.Stroke
	btnStroke.Transparency = primary and 0.65 or 0.3
	btnStroke.Thickness = 1
	if primary then
		ApplyInteractiveAnimations(btn, Theme.Accent, Theme.Accent:Lerp(Color3.new(1, 1, 1), 0.18), Theme.Accent:Lerp(Color3.new(0, 0, 0), 0.25), btnStroke, btnStroke.Color, Theme.AccentText)
	else
		ApplyInteractiveAnimations(btn, Theme.BackgroundMain, Theme.CardHover, Theme.BackgroundSecondary, btnStroke, btnStroke.Color, Theme.Accent)
	end
	_VH_RegConn(btn.Activated:Connect(_VH_CreateDebounce(0.15, function()
		if isDestroying then return end
		if type(callback) == "function" then callback() end
	end)))
	return btn
end

function CreateHomeContent()
	HomeRefs = { Stats = {} }
	local refs = HomeRefs

	local hero = Instance.new("Frame", HomeView)
	hero.Name = "HomeHero"
	hero.Size = UDim2.new(1, -2, 0, IsMobile and 96 or 108)
	hero.BackgroundColor3 = Color3.new(1, 1, 1)
	hero.BorderSizePixel = 0
	hero.LayoutOrder = 1
	Instance.new("UICorner", hero).CornerRadius = UDim.new(0, 16)
	local heroGradient = Instance.new("UIGradient", hero)
	heroGradient.Rotation = 25
	heroGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Theme.AccentSoft:Lerp(Theme.BackgroundSecondary, 0.3)),
		ColorSequenceKeypoint.new(1, Theme.BackgroundSecondary)
	})
	local heroStroke = Instance.new("UIStroke", hero)
	heroStroke.Color = Color3.new(1, 1, 1)
	heroStroke.Transparency = 0.3
	heroStroke.Thickness = 1
	local heroStrokeGradient = Instance.new("UIGradient", heroStroke)
	heroStrokeGradient.Rotation = 20
	heroStrokeGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Theme.Accent),
		ColorSequenceKeypoint.new(0.5, Theme.Stroke),
		ColorSequenceKeypoint.new(1, Theme.AccentAlt)
	})
	local avatarSize = IsMobile and 44 or 52
	refs.Avatar = Instance.new("ImageLabel", hero)
	refs.Avatar.Size = UDim2.new(0, avatarSize, 0, avatarSize)
	refs.Avatar.Position = UDim2.new(0, 14, 0, 14)
	refs.Avatar.BackgroundColor3 = Theme.BackgroundMain
	refs.Avatar.BorderSizePixel = 0
	refs.Avatar.Image = "rbxasset://textures/ui/GuiImagePlaceholder.png"
	refs.Avatar.ScaleType = Enum.ScaleType.Crop
	Instance.new("UICorner", refs.Avatar).CornerRadius = UDim.new(1, 0)
	local avatarStroke = Instance.new("UIStroke", refs.Avatar)
	avatarStroke.Color = Theme.Accent
	avatarStroke.Thickness = 1.5
	local textX = 14 + avatarSize + 12
	refs.Greeting = Instance.new("TextLabel", hero)
	refs.Greeting.Size = UDim2.new(1, -(textX + 14), 0, IsMobile and 20 or 24)
	refs.Greeting.Position = UDim2.new(0, textX, 0, IsMobile and 14 or 15)
	refs.Greeting.BackgroundTransparency = 1
	refs.Greeting.Text = L("Welcome back")
	refs.Greeting.TextColor3 = Theme.TextPrimary
	refs.Greeting.Font = Enum.Font.GothamBold
	refs.Greeting.TextSize = IsMobile and 14 or 17
	refs.Greeting.TextXAlignment = Enum.TextXAlignment.Left
	refs.Greeting.TextTruncate = Enum.TextTruncate.AtEnd
	refs.Sub = Instance.new("TextLabel", hero)
	refs.Sub.Size = UDim2.new(1, -(textX + 14), 0, 16)
	refs.Sub.Position = UDim2.new(0, textX, 0, (IsMobile and 14 or 15) + (IsMobile and 22 or 27))
	refs.Sub.BackgroundTransparency = 1
	refs.Sub.Text = ""
	refs.Sub.TextColor3 = Theme.TextSecondary
	refs.Sub.Font = Enum.Font.GothamMedium
	refs.Sub.TextSize = IsMobile and 9 or 10
	refs.Sub.TextXAlignment = Enum.TextXAlignment.Left
	refs.Sub.TextTruncate = Enum.TextTruncate.AtEnd
	local chipRow = Instance.new("Frame", hero)
	chipRow.Size = UDim2.new(1, -28, 0, IsMobile and 20 or 22)
	chipRow.Position = UDim2.new(0, 14, 1, -((IsMobile and 20 or 22) + 12))
	chipRow.BackgroundTransparency = 1
	local chipLayout = Instance.new("UIListLayout", chipRow)
	chipLayout.FillDirection = Enum.FillDirection.Horizontal
	chipLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	chipLayout.SortOrder = Enum.SortOrder.LayoutOrder
	chipLayout.Padding = UDim.new(0, 6)
	local onlineChip = _VH_Chip(chipRow, "Online", Theme.Success:Lerp(Theme.BackgroundMain, 0.65), 1, Theme.Success)
	local fpsChip, fpsLabel = _VH_Chip(chipRow, "FPS --", nil, 2)
	local pingChip, pingLabel = _VH_Chip(chipRow, "Ping --", nil, 3)
	local playersChip, playersLabel = _VH_Chip(chipRow, "Players --", nil, 4)
	refs.FpsLabel, refs.PingLabel, refs.PlayersLabel = fpsLabel, pingLabel, playersLabel
	refs.ChipRow = chipRow
	refs.Chips = { onlineChip, fpsChip, pingChip, playersChip }
	_VH_RegConn(chipRow:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() _VH_FitHeroChips() end))

	local gameCard = _VH_SurfaceCard(HomeView, 2)
	local _, gameSlot = _VH_CardHeader(gameCard, "Current Game", 1, VeloxIcons.PlayCircle)
	refs.GamePill, refs.GamePillLabel = _VH_Chip(gameSlot, "Loading", Theme.BackgroundMain, 1, Theme.TextSecondary)
	local thumbSize = IsMobile and 60 or 72
	local gameRow = Instance.new("Frame", gameCard)
	gameRow.Name = "GameRow"
	gameRow.Size = UDim2.new(1, 0, 0, thumbSize)
	gameRow.AutomaticSize = Enum.AutomaticSize.Y
	gameRow.BackgroundTransparency = 1
	gameRow.LayoutOrder = 2
	local thumbFrame = Instance.new("Frame", gameRow)
	thumbFrame.Name = "GameThumbFrame"
	thumbFrame.Size = UDim2.new(0, thumbSize, 0, thumbSize)
	thumbFrame.BackgroundColor3 = Theme.BackgroundMain
	thumbFrame.BorderSizePixel = 0
	Instance.new("UICorner", thumbFrame).CornerRadius = UDim.new(0, 12)
	local thumbStroke = Instance.new("UIStroke", thumbFrame)
	thumbStroke.Color = Theme.Stroke
	thumbStroke.Transparency = 0.35
	thumbStroke.Thickness = 1
	refs.GameThumb = Instance.new("ImageLabel", thumbFrame)
	refs.GameThumb.Name = "GameThumb"
	refs.GameThumb.Size = UDim2.new(1, 0, 1, 0)
	refs.GameThumb.BackgroundTransparency = 1
	refs.GameThumb.BorderSizePixel = 0
	refs.GameThumb.Image = ""
	refs.GameThumb.ScaleType = Enum.ScaleType.Fit
	Instance.new("UICorner", refs.GameThumb).CornerRadius = UDim.new(0, 12)
	local textColumn = Instance.new("Frame", gameRow)
	textColumn.Name = "GameText"
	textColumn.Size = UDim2.new(1, -(thumbSize + 12), 0, 0)
	textColumn.Position = UDim2.new(0, thumbSize + 12, 0, 0)
	textColumn.AutomaticSize = Enum.AutomaticSize.Y
	textColumn.BackgroundTransparency = 1
	local textLayout = Instance.new("UIListLayout", textColumn)
	textLayout.SortOrder = Enum.SortOrder.LayoutOrder
	textLayout.Padding = UDim.new(0, 3)
	refs.GameName = Instance.new("TextLabel", textColumn)
	refs.GameName.Size = UDim2.new(1, 0, 0, IsMobile and 18 or 20)
	refs.GameName.BackgroundTransparency = 1
	refs.GameName.Text = "..."
	refs.GameName.TextColor3 = Theme.TextPrimary
	refs.GameName.Font = Enum.Font.GothamBold
	refs.GameName.TextSize = IsMobile and 13 or 15
	refs.GameName.TextXAlignment = Enum.TextXAlignment.Left
	refs.GameName.TextTruncate = Enum.TextTruncate.AtEnd
	refs.GameName.LayoutOrder = 1
	refs.GameId = Instance.new("TextLabel", textColumn)
	refs.GameId.Size = UDim2.new(1, 0, 0, 12)
	refs.GameId.BackgroundTransparency = 1
	refs.GameId.Text = ""
	refs.GameId.TextColor3 = Theme.TextSecondary
	refs.GameId.Font = Enum.Font.GothamMedium
	refs.GameId.TextSize = 9
	refs.GameId.TextXAlignment = Enum.TextXAlignment.Left
	refs.GameId.LayoutOrder = 2
	refs.GameInfo = Instance.new("TextLabel", textColumn)
	refs.GameInfo.Size = UDim2.new(1, 0, 0, 0)
	refs.GameInfo.AutomaticSize = Enum.AutomaticSize.Y
	refs.GameInfo.BackgroundTransparency = 1
	refs.GameInfo.Text = ""
	refs.GameInfo.TextColor3 = Theme.TextSecondary
	refs.GameInfo.Font = Enum.Font.Gotham
	refs.GameInfo.TextSize = IsMobile and 10 or 11
	refs.GameInfo.TextWrapped = true
	refs.GameInfo.TextXAlignment = Enum.TextXAlignment.Left
	refs.GameInfo.TextYAlignment = Enum.TextYAlignment.Top
	refs.GameInfo.LayoutOrder = 3
	_VH_ActionButton(gameCard, "Browse Scripts", 5, true, function() _VH_SwitchTab("Scripts") end)

	local statsGrid = Instance.new("Frame", HomeView)
	statsGrid.Name = "HomeStats"
	statsGrid.Size = UDim2.new(1, -2, 0, 0)
	statsGrid.AutomaticSize = Enum.AutomaticSize.Y
	statsGrid.BackgroundTransparency = 1
	statsGrid.LayoutOrder = 3
	local statsLayout = Instance.new("UIGridLayout", statsGrid)
	statsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	statsLayout.FillDirection = Enum.FillDirection.Horizontal
	statsLayout.CellSize = IsMobile and UDim2.new(0.5, -4, 0, 52) or UDim2.new(0.25, -6, 0, 58)
	statsLayout.CellPadding = UDim2.new(0, 8, 0, 8)
	local statDefs = {
		{ "Games", "Games", VeloxIcons.PlayCircle },
		{ "Utilities", "Utilities", VeloxIcons.Checklist },
		{ "Favorites", "Favorites", VeloxIcons.Favorite },
		{ "Auto", "Auto Execute", VeloxIcons.Flame }
	}
	for order, def in ipairs(statDefs) do
		local tile = Instance.new("Frame", statsGrid)
		tile.BackgroundColor3 = Theme.Card
		tile.BorderSizePixel = 0
		tile.LayoutOrder = order
		Instance.new("UICorner", tile).CornerRadius = UDim.new(0, 12)
		local tileStroke = Instance.new("UIStroke", tile)
		tileStroke.Color = Theme.Stroke
		tileStroke.Transparency = 0.4
		local value = Instance.new("TextLabel", tile)
		value.Size = UDim2.new(1, -40, 0, 24)
		value.Position = UDim2.new(0, 12, 0, IsMobile and 7 or 9)
		value.BackgroundTransparency = 1
		value.Text = "--"
		value.TextColor3 = Theme.TextPrimary
		value.Font = Enum.Font.GothamBold
		value.TextSize = IsMobile and 16 or 19
		value.TextXAlignment = Enum.TextXAlignment.Left
		local caption = Instance.new("TextLabel", tile)
		caption.Size = UDim2.new(1, -20, 0, 12)
		caption.Position = UDim2.new(0, 12, 0, IsMobile and 31 or 35)
		caption.BackgroundTransparency = 1
		caption.Text = L(def[2])
		caption:SetAttribute("VeloxTranslationKey", def[2])
		caption.TextColor3 = Theme.TextSecondary
		caption.Font = Enum.Font.GothamMedium
		caption.TextSize = 9
		caption.TextXAlignment = Enum.TextXAlignment.Left
		caption.TextTruncate = Enum.TextTruncate.AtEnd
		CreateVeloxIcon(tile, def[3], 15, Theme.Accent, UDim2.new(1, -27, 0, 11), nil, 3, "StatIcon")
		refs.Stats[def[1]] = value
	end

	local actionsCard = _VH_SurfaceCard(HomeView, 4)
	_VH_CardHeader(actionsCard, "Quick Actions", 1, VeloxIcons.Sparkles)
	local actionGrid = Instance.new("Frame", actionsCard)
	actionGrid.Size = UDim2.new(1, 0, 0, 0)
	actionGrid.AutomaticSize = Enum.AutomaticSize.Y
	actionGrid.BackgroundTransparency = 1
	actionGrid.LayoutOrder = 2
	local actionLayout = Instance.new("UIGridLayout", actionGrid)
	actionLayout.SortOrder = Enum.SortOrder.LayoutOrder
	actionLayout.FillDirection = Enum.FillDirection.Horizontal
	actionLayout.CellSize = IsMobile and UDim2.new(0.5, -4, 0, 36) or UDim2.new(0.25, -6, 0, 40)
	actionLayout.CellPadding = UDim2.new(0, 8, 0, 8)
	local actionDefs = {
		{ "Scripts", VeloxIcons.Scripts, function() _VH_SwitchTab("Scripts") end },
		{ "Settings", VeloxIcons.Settings, function() _VH_SwitchTab("Settings") end },
		{ "How to Use", VeloxIcons.HowToUse, function() _VH_SwitchTab("How to Use") end },
		{ "Discord", VeloxIcons.Community, function() _VH_OpenCreditLink("https://discord.gg/duXxnUp4Vq", "Discord link opened.") end }
	}
	for order, def in ipairs(actionDefs) do
		local btn = Instance.new("TextButton", actionGrid)
		btn.BackgroundColor3 = Theme.BackgroundMain
		btn.BorderSizePixel = 0
		btn.AutoButtonColor = false
		btn.Text = ""
		btn.LayoutOrder = order
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)
		local btnStroke = Instance.new("UIStroke", btn)
		btnStroke.Color = Theme.Stroke
		btnStroke.Transparency = 0.35
		CreateVeloxIcon(btn, def[2], 16, Theme.AccentText, UDim2.new(0, 12, 0.5, -8), nil, 3, "QuickIcon")
		local caption = Instance.new("TextLabel", btn)
		caption.Size = UDim2.new(1, -44, 1, 0)
		caption.Position = UDim2.new(0, 36, 0, 0)
		caption.BackgroundTransparency = 1
		caption.Text = L(def[1])
		caption:SetAttribute("VeloxTranslationKey", def[1])
		caption.TextColor3 = Theme.TextPrimary
		caption.Font = Enum.Font.GothamBold
		caption.TextSize = IsMobile and 10 or 11
		caption.TextXAlignment = Enum.TextXAlignment.Left
		caption.TextTruncate = Enum.TextTruncate.AtEnd
		ApplyInteractiveAnimations(btn, Theme.BackgroundMain, Theme.CardHover, Theme.BackgroundSecondary, btnStroke, btnStroke.Color, Theme.Accent)
		_VH_RegConn(btn.Activated:Connect(_VH_CreateDebounce(0.15, function()
			if isDestroying then return end
			def[3]()
		end)))
	end

	local latest = HubChangelog[1]
	if latest then
		local newsCard = _VH_SurfaceCard(HomeView, 5)
		local _, newsSlot = _VH_CardHeader(newsCard, "What's New", 1, VeloxIcons.Flame)
		_VH_Chip(newsSlot, "Latest", Theme.AccentSoft, 1, Theme.AccentText)
		local newsTitle = Instance.new("TextLabel", newsCard)
		newsTitle.Size = UDim2.new(1, 0, 0, 0)
		newsTitle.AutomaticSize = Enum.AutomaticSize.Y
		newsTitle.BackgroundTransparency = 1
		newsTitle.Text = latest.Version .. "  \u{2022}  " .. latest.Title
		newsTitle.TextColor3 = Theme.TextPrimary
		newsTitle.Font = Enum.Font.GothamBold
		newsTitle.TextSize = IsMobile and 11 or 12
		newsTitle.TextWrapped = true
		newsTitle.TextXAlignment = Enum.TextXAlignment.Left
		newsTitle.TextYAlignment = Enum.TextYAlignment.Top
		newsTitle.LayoutOrder = 2
		for index = 1, math.min(3, #latest.Items) do
			_VH_BulletRow(newsCard, latest.Items[index], 2 + index)
		end
		_VH_ActionButton(newsCard, "View Changelog", 10, false, function() _VH_SwitchTab("Changelog") end)
	end

	_VH_TrackTask(function()
		while not isDestroying do
			task.wait(currentTab == "Home" and 1.5 or 5)
			if currentTab == "Home" and MainPanel and MainPanel.Parent and MainPanel.Visible and not isMinimized then
				_VH_RefreshHome()
			end
		end
	end)
end

function _VH_RefreshHome()
	if isDestroying or not HomeRefs or not HomeRefs.Greeting or not HomeRefs.Greeting.Parent then return end
	local refs = HomeRefs
	pcall(function()
		local playerName = LocalPlayer.DisplayName
		if type(playerName) ~= "string" or playerName == "" then playerName = LocalPlayer.Name end
		refs.Greeting.Text = L("Welcome back") .. ", " .. playerName
		refs.Sub.Text = (string.gsub(VersionLabel.Text or "", "%s*|%s*", "  \u{2022}  "))
		if AvatarFrame and AvatarFrame.Image ~= "" then refs.Avatar.Image = AvatarFrame.Image end
		local diagnostics = DiagnosticsLabel and DiagnosticsLabel.Text or ""
		local fps = string.match(diagnostics, "FPS:%s*(%-?%d+)")
		local ping = string.match(diagnostics, "Ping:%s*(%-?%d+)")
		refs.FpsLabel.Text = "FPS " .. (fps or "--")
		refs.PingLabel.Text = "Ping " .. (ping and (ping .. "ms") or "--")
		refs.PlayersLabel.Text = "Players " .. tostring(#Players:GetPlayers())

		local function entryCount(category)
			local state = CategoryCatalogStates[category]
			if not state or type(state.Entries) ~= "table" then return nil end
			local count = #state.Entries
			if count > 0 or state.Loaded then return count end
			return nil
		end
		local function setStat(key, value)
			local label = refs.Stats[key]
			if label then label.Text = value ~= nil and tostring(value) or "--" end
		end
		setStat("Games", entryCount("Games"))
		setStat("Utilities", entryCount("Utilities"))
		local favorites, autos = 0, 0
		for _ in pairs(SavedData.Favorites or {}) do favorites = favorites + 1 end
		for _ in pairs(SavedData.AutoExecutes or {}) do autos = autos + 1 end
		setStat("Favorites", favorites)
		setStat("Auto", autos)

		refs.GameId.Text = "Place ID " .. tostring(PlaceId)
		if not refs.GameNameRequested then
			refs.GameNameRequested = true
			_VH_TrackTask(function()
				local ok, info = pcall(function() return game:GetService("MarketplaceService"):GetProductInfo(PlaceId) end)
				if isDestroying or not refs.GameName or not refs.GameName.Parent then return end
				if ok and type(info) == "table" and type(info.Name) == "string" and info.Name ~= "" then
					refs.GameName.Text = info.Name
				else
					refs.GameName.Text = "Unknown game"
				end
			end)
		end
		local gameState = CategoryCatalogStates.Games
		local loaded = gameState and type(gameState.Entries) == "table" and (#gameState.Entries > 0 or gameState.Loaded) or false
		local entryTotal = (gameState and type(gameState.Entries) == "table") and #gameState.Entries or 0
		local gameKey = tostring(loaded) .. ":" .. tostring(entryTotal) .. ":" .. tostring(PlaceId)
		if refs.GameKey ~= gameKey then
			refs.GameKey = gameKey
			local dedicated, universal = 0, 0
			if loaded then
				for _, entry in ipairs(gameState.Entries) do
					local place = tonumber(entry.PlaceId) or 0
					if place ~= 0 and place == PlaceId then dedicated = dedicated + 1 elseif place == 0 then universal = universal + 1 end
				end
			end
			local pillText, pillColor, pillTextColor
			if not loaded then
				pillText, pillColor, pillTextColor = "Loading", Theme.BackgroundMain, Theme.TextSecondary
			elseif dedicated > 0 then
				pillText, pillColor, pillTextColor = "Supported", Theme.Success:Lerp(Theme.BackgroundMain, 0.65), Theme.Success
			else
				pillText, pillColor, pillTextColor = "Universal only", Theme.Warning:Lerp(Theme.BackgroundMain, 0.7), Theme.Warning
			end
			refs.GamePillLabel.Text = pillText
			refs.GamePillLabel.TextColor3 = pillTextColor
			refs.GamePill.BackgroundColor3 = pillColor
			if loaded then
				refs.GameInfo.Text = string.format("%d dedicated script%s for this game  \u{2022}  %d universal", dedicated, dedicated == 1 and "" or "s", universal)
			else
				refs.GameInfo.Text = "The catalog is still loading. Counts appear as soon as it is ready."
			end
		end
		_VH_FitHeroChips()
	end)
end

function _VH_FitHeroChips()
	local refs = HomeRefs
	if not refs or not refs.ChipRow or not refs.ChipRow.Parent or not refs.Chips then return end
	local scale = (PanelUIScale and PanelUIScale.Scale) or 1
	local available = refs.ChipRow.AbsoluteSize.X / scale
	if available <= 0 then return end
	local chipKey = tostring(math.floor(available)) .. "|" .. refs.FpsLabel.Text .. "|" .. refs.PingLabel.Text .. "|" .. refs.PlayersLabel.Text
	if refs.ChipKey == chipKey then return end
	refs.ChipKey = chipKey
	local TextService = game:GetService("TextService")
	local used = 0
	local overflowed = false
	for index, chip in ipairs(refs.Chips) do
		local label = chip:FindFirstChildOfClass("TextLabel")
		local width = 48
		if label then
			local ok, size = pcall(function()
				return TextService:GetTextSize(label.Text, label.TextSize, label.Font, Vector2.new(1000, 40))
			end)
			if ok and size then width = size.X + 18 end
		end
		local needed = used + width + (index > 1 and 6 or 0)
		if overflowed or needed > available then
			overflowed = true
			chip.Visible = false
		else
			chip.Visible = true
			used = needed
		end
	end
end

function _VH_LoadHomeThumbnail()
	local refs = HomeRefs
	if not refs or not refs.GameThumb or refs.ThumbRequested then return end
	refs.ThumbRequested = true
	local thumb = refs.GameThumb
	local function useFallback()
		if thumb and thumb.Parent then thumb.Image = HomeFallbackGameImage or "" end
	end
	if type(GameId) ~= "number" or GameId <= 0 then
		useFallback()
		return
	end
	thumb.Image = "rbxthumb://type=GameIcon&id=" .. tostring(GameId) .. "&w=150&h=150"
	_VH_TrackTask(function()
		pcall(function() game:GetService("ContentProvider"):PreloadAsync({ thumb }) end)
		for _ = 1, 20 do
			if isDestroying or not thumb.Parent then return end
			if thumb.IsLoaded then return end
			task.wait(0.15)
		end
		useFallback()
	end)
end

CreateHomeContent()
_VH_LoadHomeThumbnail()
SidebarCredits = Instance.new("Frame", Sidebar)
SidebarCredits.Size = UDim2.new(1, -20, 0, IsMobile and 106 or 126)
SidebarCredits.AnchorPoint = Vector2.new(0.5, 1)
SidebarCredits.Position = UDim2.new(0.5, 0, 1, -8)
SidebarCredits.BackgroundColor3 = Theme.Card
SidebarCredits.BackgroundTransparency = 0.2
SidebarCredits.BorderSizePixel = 0
Instance.new("UICorner", SidebarCredits).CornerRadius = UDim.new(0, 14)
SidebarCreditsStroke = Instance.new("UIStroke", SidebarCredits)
SidebarCreditsStroke.Color = Theme.Stroke
SidebarCreditsStroke.Transparency = 0.45
SidebarCreditsStroke.Thickness = 1
SidebarCredits.ZIndex = 6
SidebarCreditsLine = Instance.new("Frame", Sidebar)
SidebarCreditsLine.Size = UDim2.new(1, -24, 0, 1)
SidebarCreditsLine.Position = UDim2.new(0, 12, 1, -(IsMobile and 132 or 148))
SidebarCreditsLine.BackgroundColor3 = Theme.Stroke
SidebarCreditsLine.BackgroundTransparency = 0.35
SidebarCreditsLine.BorderSizePixel = 0
SidebarCreditsLine.Visible = false
SidebarCreditsLine.ZIndex = 6
SidebarCreditAvatar = Instance.new("ImageLabel", SidebarCredits)
SidebarCreditAvatar.Size = UDim2.new(0, IsMobile and 38 or 42, 0, IsMobile and 38 or 42)
SidebarCreditAvatar.Position = UDim2.new(0, 10, 0, 9)
SidebarCreditAvatar.BackgroundColor3 = Theme.BackgroundSecondary
SidebarCreditAvatar.BackgroundTransparency = 0
SidebarCreditAvatar.BorderSizePixel = 0
SidebarCreditAvatar.Image = "rbxassetid://124635602201411"
SidebarCreditAvatar.ImageColor3 = _VH_RGB(255, 255, 255)
SidebarCreditAvatar.ScaleType = Enum.ScaleType.Fit
SidebarCreditAvatar.ZIndex = 7
Instance.new("UICorner", SidebarCreditAvatar).CornerRadius = UDim.new(1, 0)
SidebarCreditAvatarStroke = Instance.new("UIStroke", SidebarCreditAvatar)
SidebarCreditAvatarStroke.Color = Theme.Accent
SidebarCreditAvatarStroke.Thickness = 1

SidebarCreditTitle = Instance.new("TextLabel", SidebarCredits)
SidebarCreditTitle.Size = UDim2.new(1, -(IsMobile and 58 or 64), 0, IsMobile and 16 or 18)
SidebarCreditTitle.Position = UDim2.new(0, IsMobile and 56 or 62, 0, 11)
SidebarCreditTitle.BackgroundTransparency = 1
SidebarCreditTitle.Text = "Ovei"
SidebarCreditTitle.TextColor3 = Theme.TextPrimary
SidebarCreditTitle.Font = Enum.Font.GothamBold
SidebarCreditTitle.TextSize = IsMobile and 11 or 13
SidebarCreditTitle.TextXAlignment = Enum.TextXAlignment.Left
SidebarCreditTitle.ZIndex = 7

SidebarCreditRole = Instance.new("TextLabel", SidebarCredits)
SidebarCreditRole.Size = UDim2.new(1, -(IsMobile and 58 or 64), 0, IsMobile and 12 or 14)
SidebarCreditRole.Position = UDim2.new(0, IsMobile and 56 or 62, 0, 30)
SidebarCreditRole.BackgroundTransparency = 1
SidebarCreditRole.Text = "Velox Hub Developer"
SidebarCreditRole.TextColor3 = Theme.TextSecondary
SidebarCreditRole.Font = Enum.Font.GothamMedium
SidebarCreditRole.TextSize = IsMobile and 7 or 8
SidebarCreditRole.TextXAlignment = Enum.TextXAlignment.Left
SidebarCreditRole.ZIndex = 7

SidebarSubscribe = Instance.new("TextButton", SidebarCredits)
SidebarSubscribe.Size = UDim2.new(1, -14, 0, IsMobile and 22 or 26)
SidebarSubscribe.Position = UDim2.new(0, 7, 0, IsMobile and 53 or 59)
SidebarSubscribe.BackgroundColor3 = _VH_RGB(220, 38, 38)
SidebarSubscribe.BackgroundTransparency = 0.02
SidebarSubscribe.BorderSizePixel = 0
SidebarSubscribe.Text = "Subscribe"
SidebarSubscribe.TextColor3 = _VH_RGB(255, 255, 255)
SidebarSubscribe.Font = Enum.Font.GothamBold
SidebarSubscribe.TextSize = IsMobile and 8 or 9
SidebarSubscribe.AutoButtonColor = false
SidebarSubscribe.ZIndex = 7
Instance.new("UICorner", SidebarSubscribe).CornerRadius = UDim.new(0, 8)
SidebarSubscribeStroke = Instance.new("UIStroke", SidebarSubscribe)
SidebarSubscribeStroke.Color = _VH_RGB(239, 68, 68)
SidebarSubscribeStroke.Transparency = 0.35
SidebarSubscribeStroke.Thickness = 1
SidebarSubscribeIcon = Instance.new("ImageLabel", SidebarSubscribe)
SidebarSubscribeIcon.Size = UDim2.new(0, IsMobile and 11 or 13, 0, IsMobile and 11 or 13)
SidebarSubscribeIcon.Position = UDim2.new(0, IsMobile and 10 or 12, 0.5, -(IsMobile and 5.5 or 6.5))
SidebarSubscribeIcon.BackgroundTransparency = 1
SidebarSubscribeIcon.BorderSizePixel = 0
SidebarSubscribeIcon.Image = VeloxIcons.Video
SidebarSubscribeIcon.ImageColor3 = _VH_RGB(255, 255, 255)
SidebarSubscribeIcon.ScaleType = Enum.ScaleType.Fit
SidebarSubscribeIcon.ZIndex = 8

SidebarDiscord = Instance.new("TextButton", SidebarCredits)
SidebarDiscord.Size = UDim2.new(1, -14, 0, IsMobile and 22 or 26)
SidebarDiscord.Position = UDim2.new(0, 7, 0, IsMobile and 78 or 88)
SidebarDiscord.BackgroundColor3 = _VH_RGB(37, 99, 235)
SidebarDiscord.BackgroundTransparency = 0.02
SidebarDiscord.BorderSizePixel = 0
SidebarDiscord.Text = "Join Discord"
SidebarDiscord.TextColor3 = _VH_RGB(255, 255, 255)
SidebarDiscord.Font = Enum.Font.GothamBold
SidebarDiscord.TextSize = IsMobile and 8 or 9
SidebarDiscord.AutoButtonColor = false
SidebarDiscord.ZIndex = 7
Instance.new("UICorner", SidebarDiscord).CornerRadius = UDim.new(0, 8)
SidebarDiscordStroke = Instance.new("UIStroke", SidebarDiscord)
SidebarDiscordStroke.Color = _VH_RGB(96, 165, 250)
SidebarDiscordStroke.Transparency = 0.35
SidebarDiscordStroke.Thickness = 1
SidebarDiscordIcon = Instance.new("ImageLabel", SidebarDiscord)
SidebarDiscordIcon.Size = UDim2.new(0, IsMobile and 11 or 13, 0, IsMobile and 11 or 13)
SidebarDiscordIcon.Position = UDim2.new(0, IsMobile and 10 or 12, 0.5, -(IsMobile and 5.5 or 6.5))
SidebarDiscordIcon.BackgroundTransparency = 1
SidebarDiscordIcon.BorderSizePixel = 0
SidebarDiscordIcon.Image = VeloxIcons.Community
SidebarDiscordIcon.ImageColor3 = _VH_RGB(255, 255, 255)
SidebarDiscordIcon.ScaleType = Enum.ScaleType.Fit
SidebarDiscordIcon.ZIndex = 8

ApplyInteractiveAnimations(SidebarSubscribe, _VH_RGB(220, 38, 38), _VH_RGB(239, 68, 68), _VH_RGB(185, 28, 28), SidebarSubscribeStroke, _VH_RGB(239, 68, 68), _VH_RGB(255, 255, 255))
ApplyInteractiveAnimations(SidebarDiscord, _VH_RGB(37, 99, 235), _VH_RGB(59, 130, 246), _VH_RGB(29, 78, 216), SidebarDiscordStroke, _VH_RGB(96, 165, 250), _VH_RGB(255, 255, 255))
_VH_RegConn(SidebarSubscribe.Activated:Connect(_VH_CreateDebounce(0.2, function()
	_VH_OpenCreditLink("https://www.youtube.com/@Ovei-d5s", "YouTube link opened.")
end)))
_VH_RegConn(SidebarDiscord.Activated:Connect(_VH_CreateDebounce(0.2, function()
	_VH_OpenCreditLink("https://discord.gg/duXxnUp4Vq", "Discord link opened.")
end)))
function _VH_CreateVersionCard(parent, entry, order, isLatest)
	local card = _VH_SurfaceCard(parent, order, isLatest)
	local head = Instance.new("Frame", card)
	head.Size = UDim2.new(1, 0, 0, IsMobile and 22 or 24)
	head.BackgroundTransparency = 1
	head.LayoutOrder = 1
	local headLayout = Instance.new("UIListLayout", head)
	headLayout.FillDirection = Enum.FillDirection.Horizontal
	headLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	headLayout.SortOrder = Enum.SortOrder.LayoutOrder
	headLayout.Padding = UDim.new(0, 6)
	local versionChip = Instance.new("Frame", head)
	versionChip.AutomaticSize = Enum.AutomaticSize.X
	versionChip.Size = UDim2.new(0, 0, 0, IsMobile and 20 or 22)
	versionChip.BackgroundColor3 = Color3.new(1, 1, 1)
	versionChip.BorderSizePixel = 0
	versionChip.LayoutOrder = 1
	Instance.new("UICorner", versionChip).CornerRadius = UDim.new(1, 0)
	local versionGradient = Instance.new("UIGradient", versionChip)
	versionGradient.Rotation = 0
	versionGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Theme.Accent),
		ColorSequenceKeypoint.new(1, Theme.Accent:Lerp(Color3.new(0, 0, 0), 0.3))
	})
	local versionPad = Instance.new("UIPadding", versionChip)
	versionPad.PaddingLeft = UDim.new(0, 10)
	versionPad.PaddingRight = UDim.new(0, 10)
	local versionLabel = Instance.new("TextLabel", versionChip)
	versionLabel.AutomaticSize = Enum.AutomaticSize.X
	versionLabel.Size = UDim2.new(0, 0, 1, 0)
	versionLabel.BackgroundTransparency = 1
	versionLabel.Text = entry.Version
	versionLabel.TextColor3 = Color3.new(1, 1, 1)
	versionLabel.Font = Enum.Font.GothamBold
	versionLabel.TextSize = IsMobile and 9 or 10
	if isLatest then _VH_Chip(head, "Latest", Theme.AccentSoft, 2, Theme.AccentText) end
	_VH_Chip(head, tostring(#entry.Items) .. " changes", nil, 3, Theme.TextSecondary)
	local title = Instance.new("TextLabel", card)
	title.Size = UDim2.new(1, 0, 0, 0)
	title.AutomaticSize = Enum.AutomaticSize.Y
	title.BackgroundTransparency = 1
	title.Text = entry.Title
	title.TextColor3 = Theme.TextPrimary
	title.Font = Enum.Font.GothamBold
	title.TextSize = IsMobile and 12 or 14
	title.TextWrapped = true
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextYAlignment = Enum.TextYAlignment.Top
	title.LayoutOrder = 2
	for index, item in ipairs(entry.Items) do
		_VH_BulletRow(card, item, 2 + index)
	end
	return card
end

function _VH_CreateCalloutCard(parent, title, body, buttonText, order, callback)
	local card = _VH_SurfaceCard(parent, order, true)
	_VH_CardHeader(card, title, 1, VeloxIcons.Info)
	local text = Instance.new("TextLabel", card)
	text.Size = UDim2.new(1, 0, 0, 0)
	text.AutomaticSize = Enum.AutomaticSize.Y
	text.BackgroundTransparency = 1
	text.Text = body
	text.TextColor3 = Theme.TextSecondary
	text.Font = Enum.Font.Gotham
	text.TextSize = IsMobile and 10 or 11
	text.TextWrapped = true
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.TextYAlignment = Enum.TextYAlignment.Top
	text.LayoutOrder = 2
	_VH_ActionButton(card, buttonText, 3, true, callback)
	return card
end

function CreateChangelogContent()
	for index, entry in ipairs(HubChangelog) do
		_VH_CreateVersionCard(ChangelogsView, entry, index, index == 1)
	end
	_VH_CreateCalloutCard(ChangelogsView, "Found a Bug?", "Spotted a bug or something that doesn't look right? Report it on our Discord. Even small details help us find and fix issues faster.", "Report on Discord", #HubChangelog + 1, function()
		_VH_OpenCreditLink("https://discord.gg/duXxnUp4Vq", "Discord link opened.")
	end)
end
function _VH_HowToCard(parent, title, desc, order, iconAsset)
	local block = Instance.new("Frame", parent)
	block.Size = UDim2.new(1, -2, 0, 0)
	block.AutomaticSize = Enum.AutomaticSize.Y
	block.BackgroundColor3 = Theme.Card
	block.LayoutOrder = order or 0
	block.ClipsDescendants = false
	Instance.new("UICorner", block).CornerRadius = UDim.new(0, 14)
	local stroke = Instance.new("UIStroke", block)
	stroke.Color = Theme.Stroke
	stroke.Transparency = 0.38
	stroke.Thickness = 0.9
	pcall(function() stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end)
	local pad = Instance.new("UIPadding", block)
	pad.PaddingLeft = UDim.new(0, IsMobile and 11 or 14)
	pad.PaddingRight = UDim.new(0, IsMobile and 11 or 14)
	pad.PaddingTop = UDim.new(0, IsMobile and 11 or 13)
	pad.PaddingBottom = UDim.new(0, IsMobile and 11 or 13)
	local lay = Instance.new("UIListLayout", block)
	lay.Padding = UDim.new(0, IsMobile and 7 or 9)
	lay.SortOrder = Enum.SortOrder.LayoutOrder

	local titleRow = Instance.new("Frame", block)
	titleRow.Size = UDim2.new(1, 0, 0, IsMobile and 36 or 28)
	titleRow.BackgroundTransparency = 1
	titleRow.LayoutOrder = 1
	local iconTile = Instance.new("Frame", titleRow)
	iconTile.Size = UDim2.new(0, 26, 0, 26)
	iconTile.Position = UDim2.new(0, 0, 0.5, -13)
	iconTile.BackgroundColor3 = Theme.AccentSoft
	iconTile.BorderSizePixel = 0
	Instance.new("UICorner", iconTile).CornerRadius = UDim.new(0, 9)
	CreateVeloxIcon(iconTile, iconAsset or VeloxIcons.Info, 15, Theme.AccentText, UDim2.new(0.5, -7.5, 0.5, -7.5), nil, 3, "SectionIcon")
	local t = Instance.new("TextLabel", titleRow)
	t.Size = UDim2.new(1, -36, 1, 0)
	t.Position = UDim2.new(0, 36, 0, 0)
	t.BackgroundTransparency = 1
	t.Text = L(title); t:SetAttribute("VeloxTranslationKey", title)
	t.TextColor3 = Theme.TextPrimary
	t.Font = Enum.Font.GothamBold
	t.TextSize = IsMobile and 13 or 14
	t.TextWrapped = true
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center

	local d = Instance.new("TextLabel", block)
	d.Size = UDim2.new(1, 0, 0, 0)
	d.AutomaticSize = Enum.AutomaticSize.Y
	d.BackgroundTransparency = 1
	d.Text = L(desc); d:SetAttribute("VeloxTranslationKey", desc)
	d.TextColor3 = Theme.TextSecondary
	d.Font = Enum.Font.Gotham
	d.TextSize = IsMobile and 11 or 11.5
	d.TextWrapped = true
	d.TextXAlignment = Enum.TextXAlignment.Left
	d.TextYAlignment = Enum.TextYAlignment.Top
	d.LayoutOrder = 2
	return block
end

function _VH_HowToExplain(parent, whatText, howText)
	local wrap = Instance.new("Frame", parent)
	wrap.Size = UDim2.new(1, 0, 0, 0)
	wrap.AutomaticSize = Enum.AutomaticSize.Y
	wrap.BackgroundTransparency = 1
	wrap.LayoutOrder = 3
	local list = Instance.new("UIListLayout", wrap)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 6)

	local function createLine(labelText, bodyText, iconAsset, accentColor, order)
		local box = Instance.new("Frame", wrap)
		box.Size = UDim2.new(1, 0, 0, 0)
		box.AutomaticSize = Enum.AutomaticSize.Y
		box.BackgroundColor3 = Theme.BackgroundSecondary
		box.BackgroundTransparency = 0.28
		box.LayoutOrder = order
		box.ClipsDescendants = false
		Instance.new("UICorner", box).CornerRadius = UDim.new(0, 10)
		local lineStroke = Instance.new("UIStroke", box)
		lineStroke.Color = accentColor
		lineStroke.Transparency = 0.68
		lineStroke.Thickness = 0.8
		pcall(function() lineStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end)
		local boxPad = Instance.new("UIPadding", box)
		boxPad.PaddingLeft = UDim.new(0, 10)
		boxPad.PaddingRight = UDim.new(0, 10)
		boxPad.PaddingTop = UDim.new(0, 8)
		boxPad.PaddingBottom = UDim.new(0, 8)

		local inner = Instance.new("Frame", box)
		inner.Size = UDim2.new(1, 0, 0, 0)
		inner.AutomaticSize = Enum.AutomaticSize.Y
		inner.BackgroundTransparency = 1
		local innerList = Instance.new("UIListLayout", inner)
		innerList.SortOrder = Enum.SortOrder.LayoutOrder
		innerList.Padding = UDim.new(0, 3)

		local head = Instance.new("Frame", inner)
		head.Size = UDim2.new(1, 0, 0, 20)
		head.BackgroundTransparency = 1
		head.LayoutOrder = 1
		CreateVeloxIcon(head, iconAsset, 13, accentColor, UDim2.new(0, 0, 0.5, -6.5), nil, 3, "ExplainIcon")
		local headLabel = Instance.new("TextLabel", head)
		headLabel.Size = UDim2.new(1, -22, 1, 0)
		headLabel.Position = UDim2.new(0, 20, 0, 0)
		headLabel.BackgroundTransparency = 1
		headLabel.Text = labelText
		headLabel.TextColor3 = Theme.TextPrimary
		headLabel.Font = Enum.Font.GothamBold
		headLabel.TextSize = 10
		headLabel.TextXAlignment = Enum.TextXAlignment.Left
		headLabel.TextYAlignment = Enum.TextYAlignment.Center

		local body = Instance.new("TextLabel", inner)
		body.Size = UDim2.new(1, 0, 0, 0)
		body.AutomaticSize = Enum.AutomaticSize.Y
		body.BackgroundTransparency = 1
		body.Text = bodyText
		body.TextColor3 = Theme.TextSecondary
		body.Font = Enum.Font.Gotham
		body.TextSize = IsMobile and 10 or 10.5
		body.TextWrapped = true
		body.TextXAlignment = Enum.TextXAlignment.Left
		body.TextYAlignment = Enum.TextYAlignment.Top
		body.LayoutOrder = 2
		return box
	end

	createLine("What is this?", whatText, VeloxIcons.Info, Theme.Info, 1)
	createLine("How do I use it?", howText, VeloxIcons.HowToUse, Theme.Accent, 2)
	return wrap
end

function _VH_HowToPill(parent, text, background, textColor, width, order, iconAsset)
	local pill = Instance.new("Frame", parent)
	pill.Size = UDim2.new(0, width or 82, 0, 30)
	pill.BackgroundColor3 = background
	pill.LayoutOrder = order or 0
	pill.ClipsDescendants = false
	Instance.new("UICorner", pill).CornerRadius = UDim.new(0, 10)
	local st = Instance.new("UIStroke", pill)
	st.Color = textColor
	st.Transparency = 0.42
	st.Thickness = 0.7
	pcall(function() st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end)
	local textOffset = iconAsset and 22 or 0
	if iconAsset then
		CreateVeloxIcon(pill, iconAsset, 12, textColor, UDim2.new(0, 7, 0.5, -6), nil, 3, "PillIcon")
	end
	local lbl = Instance.new("TextLabel", pill)
	lbl.Size = UDim2.new(1, -(textOffset + 8), 1, 0)
	lbl.Position = UDim2.new(0, textOffset + 3, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = textColor
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = IsMobile and 8 or 9
	lbl.TextWrapped = true
	lbl.TextXAlignment = iconAsset and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	return pill
end

local function _VH_ApplySafeBorderStroke(stroke, thickness)
	if not stroke or not stroke:IsA("UIStroke") then return end
	pcall(function() stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end)
	pcall(function() stroke.Thickness = math.min(tonumber(stroke.Thickness) or 1, thickness or 0.9) end)
end

local function _VH_SafeTabBorders(root)
	if not root then return end
	for _, obj in ipairs(root:GetDescendants()) do
		if obj:IsA("UIStroke") then
			_VH_ApplySafeBorderStroke(obj, 0.9)
		end
	end
end

function CreateHowToUseContent()
	local intro = _VH_HowToCard(HowToUseView, "Welcome to Velox Hub", "This page explains what the main controls mean and how to use them. The examples use the same colors, icon assets, badges, outlines, and states used by the live hub.", 1, VeloxIcons.HowToUse)
	_VH_HowToExplain(intro,
		"The How to Use tab is a built-in guide. It does not change your current Scripts, Filters, Sort, or Settings.",
		"Scroll from top to bottom. Each section explains what a control means and then shows the same control style you will see in the live hub.")

	local tabs = _VH_HowToCard(HowToUseView, "Navigation Tabs", "These five tabs are the main sections of Velox Hub.", 2, VeloxIcons.AppBadge)
	_VH_HowToExplain(tabs,
		"Home is your dashboard. Scripts is the main catalog. Changelog shows recent updates. Settings contains preferences and actions. How to Use is this guide.",
		"Tap a tab once to open it. The active tab is highlighted with your theme color so you can quickly see where you are.")
	local tabsRow = Instance.new("Frame", tabs)
	tabsRow.Size = UDim2.new(1, 0, 0, 0)
	tabsRow.AutomaticSize = Enum.AutomaticSize.Y
	tabsRow.BackgroundTransparency = 1
	tabsRow.LayoutOrder = 4
	local tabsLayout = Instance.new("UIGridLayout", tabsRow)
	tabsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabsLayout.CellSize = IsMobile and UDim2.new(0.5, -4, 0, 34) or UDim2.new(0, 112, 0, 34)
	tabsLayout.CellPadding = UDim2.new(0, 7, 0, 7)
	tabsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	tabsLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	local tabInfo = {{"Home", VeloxIcons.AppBadge}, {"Scripts", VeloxIcons.Scripts}, {"Changelog", VeloxIcons.Changelog}, {"Settings", VeloxIcons.Settings}, {"How to Use", VeloxIcons.HowToUse}}
	for i, item in ipairs(tabInfo) do
		local name, asset = item[1], item[2]
		local active = name == "Scripts"
		local width = name == "How to Use" and 108 or 96
		local b = Instance.new("Frame", tabsRow)
		b.Size = IsMobile and UDim2.new(1, 0, 0, 34) or UDim2.new(0, width, 0, 34)
		b.BackgroundColor3 = active and Theme.CardHover or Theme.BackgroundSecondary
		b.BackgroundTransparency = active and 0.03 or 0.34
		b.LayoutOrder = i
		b.ClipsDescendants = false
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 9)
		local bs = Instance.new("UIStroke", b)
		bs.Color = active and Theme.Accent or _VH_RGB(255, 255, 255)
		bs.Transparency = active and 0.22 or 0.64
		bs.Thickness = 1
		CreateVeloxIcon(b, asset, 15, active and Theme.TextPrimary or Theme.TextSecondary, UDim2.new(0, 8, 0.5, -7.5), nil, 3, "TabLegendIcon")
		local l = Instance.new("TextLabel", b)
		l.Size = UDim2.new(1, -30, 1, 0)
		l.Position = UDim2.new(0, 27, 0, 0)
		l.BackgroundTransparency = 1
		l.Text = name
		l.TextColor3 = active and Theme.TextPrimary or Theme.TextSecondary
		l.Font = Enum.Font.GothamMedium
		l.TextSize = 9
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextYAlignment = Enum.TextYAlignment.Center
	end

	local search = _VH_HowToCard(HowToUseView, "Search", "Search is for finding scripts naturally. You do not need special commands or search prefixes.", 3, VeloxIcons.Search)
	_VH_HowToExplain(search,
		"Search checks the script name, game name, description, category, and tags, then ranks closer matches higher.",
		"Tap the search box and type normal words such as auto farm coins or esp. The catalog updates as you type. Clear the text to return to the normal catalog order.")
	local searchRow = Instance.new("Frame", search)
	searchRow.Size = UDim2.new(1, 0, 0, 42)
	searchRow.BackgroundTransparency = 1
	searchRow.LayoutOrder = 4
	local searchLayout = Instance.new("UIListLayout", searchRow)
	searchLayout.FillDirection = Enum.FillDirection.Horizontal
	searchLayout.Padding = UDim.new(0, 8)
	searchLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	local searchBox = Instance.new("Frame", searchRow)
	searchBox.Size = UDim2.new(1, -70, 0, 36)
	searchBox.BackgroundColor3 = Theme.BackgroundSecondary
	Instance.new("UICorner", searchBox).CornerRadius = UDim.new(0, 10)
	local searchStroke = Instance.new("UIStroke", searchBox)
	searchStroke.Color = Theme.Stroke
	searchStroke.Transparency = 0.06
	searchStroke.Thickness = 1
	CreateVeloxIcon(searchBox, VeloxIcons.Search, 15, Theme.TextSecondary, UDim2.new(0, 10, 0.5, -7.5), nil, 3, "SearchLegendIcon")
	local searchText = Instance.new("TextLabel", searchBox)
	searchText.Size = UDim2.new(1, -40, 1, 0)
	searchText.Position = UDim2.new(0, 32, 0, 0)
	searchText.BackgroundTransparency = 1
	searchText.Text = "auto farm coins"
	searchText.TextColor3 = Theme.TextSecondary
	searchText.Font = Enum.Font.Gotham
	searchText.TextSize = 10
	searchText.TextXAlignment = Enum.TextXAlignment.Left
	searchText.TextYAlignment = Enum.TextYAlignment.Center
	_VH_HowToPill(searchRow, "Relevant", Theme.Accent, _VH_RGB(255, 255, 255), 62, 2, VeloxIcons.Search)

	local filters = _VH_HowToCard(HowToUseView, "Filters", "Filters narrow the catalog so you only see scripts that match the choices you selected.", 4, VeloxIcons.Filter)
	_VH_HowToExplain(filters,
		"The heart button matches saved Favorites. The book, tag, and checklist rows hold Categories, Tags, and Status, which can match compatibility, update status, or Auto Execute state.",
		"Tap a chip to select it. Tap the same chip again to remove it. Multiple choices in the same group can match any selected choice; different groups work together, so every selected group must pass. The X button clears everything.")
	local filterRow = Instance.new("Frame", filters)
	filterRow.Size = UDim2.new(1, 0, 0, IsMobile and 72 or 34)
	filterRow.BackgroundTransparency = 1
	filterRow.LayoutOrder = 4
	local filterLayout
	if IsMobile then
		filterLayout = Instance.new("UIGridLayout", filterRow)
		filterLayout.CellSize = UDim2.new(0.32, -5, 0, 30)
		filterLayout.CellPadding = UDim2.new(0, 6, 0, 6)
		filterLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
		filterLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	else
		filterLayout = Instance.new("UIListLayout", filterRow)
		filterLayout.FillDirection = Enum.FillDirection.Horizontal
		pcall(function() filterLayout.Wraps = true end)
		filterRow.AutomaticSize = Enum.AutomaticSize.Y
		filterLayout.Padding = UDim.new(0, 6)
		filterLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	end
	_VH_HowToPill(filterRow, "Category", Theme.BackgroundSecondary, Theme.TextPrimary, 78, 1, VeloxIcons.Filter)
	_VH_HowToPill(filterRow, "Favorites", _VH_RGB(104, 72, 235), _VH_RGB(255, 255, 255), 88, 2, VeloxIcons.Favorite)
	_VH_HowToPill(filterRow, "Anime", _VH_RGB(104, 72, 235), _VH_RGB(255, 255, 255), 70, 3, VeloxIcons.Tag)
	_VH_HowToPill(filterRow, "HOT", _VH_RGB(185, 45, 65), _VH_RGB(255, 255, 255), 56, 4, VeloxIcons.Flame)
	_VH_HowToPill(filterRow, "Clear", Theme.BackgroundSecondary, Theme.TextSecondary, 60, 5, VeloxIcons.Close)

	local sort = _VH_HowToCard(HowToUseView, "Sort Scripts", "Sort changes the order of the same results; it does not add or remove scripts by itself.", 5, VeloxIcons.Sort)
	_VH_HowToExplain(sort,
		"Tap a tile to see its name at the top of the panel. Most Relevant uses relevance order. A-Z and Z-A use the script name. Newest and Oldest use update time. The 24H, 7D, and 30D tiles focus on recent update windows.",
		"Open Sort, tap one tile, and look for the indigo highlight. A dot on the Sort button means a custom order is active. The selected order stays active until you choose another one.")
	local sortBox = Instance.new("Frame", sort)
	sortBox.Size = UDim2.new(1, 0, 0, 2 * 38 + 6 + 12)
	sortBox.BackgroundColor3 = Theme.BackgroundSecondary
	sortBox.LayoutOrder = 4
	sortBox.ClipsDescendants = false
	Instance.new("UICorner", sortBox).CornerRadius = UDim.new(0, 10)
	local sortStroke = Instance.new("UIStroke", sortBox)
	sortStroke.Color = Theme.Stroke
	sortStroke.Transparency = 0.25
	sortStroke.Thickness = 1
	local sortPad = Instance.new("UIPadding", sortBox)
	sortPad.PaddingLeft = UDim.new(0, 6)
	sortPad.PaddingRight = UDim.new(0, 6)
	sortPad.PaddingTop = UDim.new(0, 6)
	sortPad.PaddingBottom = UDim.new(0, 6)
	local sortGrid = Instance.new("UIGridLayout", sortBox)
	sortGrid.CellSize = UDim2.new(0, 40, 0, 38)
	sortGrid.CellPadding = UDim2.new(0, 6, 0, 6)
	sortGrid.FillDirectionMaxCells = 4
	sortGrid.SortOrder = Enum.SortOrder.LayoutOrder
	sortGrid.HorizontalAlignment = Enum.HorizontalAlignment.Left
	local sortItems = {"Most Relevant", "A-Z", "Z-A", "Newest", "Oldest", "Updated Today", "Updated This Week", "Updated This Month"}
	for i, opt in ipairs(sortItems) do
		local visual = SortOptionVisuals[opt] or { Icon = VeloxIcons.Sort }
		local tile = Instance.new("Frame", sortBox)
		tile.LayoutOrder = i
		tile.BackgroundColor3 = i == 1 and _VH_RGB(46, 34, 100) or Theme.Card
		tile.BorderSizePixel = 0
		Instance.new("UICorner", tile).CornerRadius = UDim.new(0, 10)
		local tileStroke = Instance.new("UIStroke", tile)
		tileStroke.Color = i == 1 and Theme.Accent or Theme.Stroke
		tileStroke.Transparency = i == 1 and 0.05 or 0.4
		tileStroke.Thickness = 1
		local hasBadge = visual.Badge ~= nil
		local iconSize = hasBadge and 14 or 17
		local iconPos = hasBadge and UDim2.new(0.5, -iconSize / 2, 0, 6) or UDim2.new(0.5, -iconSize / 2, 0.5, -iconSize / 2)
		local tileIcon = CreateVeloxIcon(tile, visual.Icon, iconSize, i == 1 and _VH_RGB(214, 206, 255) or Theme.TextSecondary, iconPos, nil, 3, "SortRowIcon")
		if visual.Rotation then tileIcon.Rotation = visual.Rotation end
		if hasBadge then
			local tileBadge = Instance.new("TextLabel", tile)
			tileBadge.Size = UDim2.new(1, 0, 0, 10)
			tileBadge.Position = UDim2.new(0, 0, 1, -15)
			tileBadge.BackgroundTransparency = 1
			tileBadge.Text = visual.Badge
			tileBadge.TextColor3 = Theme.TextSecondary
			tileBadge.Font = Enum.Font.GothamBold
			tileBadge.TextSize = 8
			tileBadge.TextXAlignment = Enum.TextXAlignment.Center
			tileBadge.ZIndex = 3
		end
	end

	local badges = _VH_HowToCard(HowToUseView, "Script Card Labels", "These labels explain why a card is shown or what kind of catalog update it has.", 6, VeloxIcons.Tag)
	_VH_HowToExplain(badges,
		"FOR YOU is used for scripts that match the current game. YOU MAY LIKE is a recommendation label. HOT and NEW come from catalog status labels.",
		"Read the label together with the card description and compatibility state. A recommendation label does not replace the actual compatibility check.")
	local badgeRow = Instance.new("Frame", badges)
	badgeRow.Size = UDim2.new(1, 0, 0, IsMobile and 68 or 34)
	badgeRow.BackgroundTransparency = 1
	badgeRow.LayoutOrder = 4
	local badgeLayout
	if IsMobile then
		badgeLayout = Instance.new("UIGridLayout", badgeRow)
		badgeLayout.CellSize = UDim2.new(0.5, -4, 0, 30)
		badgeLayout.CellPadding = UDim2.new(0, 7, 0, 7)
		badgeLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
		badgeLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	else
		badgeLayout = Instance.new("UIListLayout", badgeRow)
		badgeLayout.FillDirection = Enum.FillDirection.Horizontal
		pcall(function() badgeLayout.Wraps = true end)
		badgeRow.AutomaticSize = Enum.AutomaticSize.Y
		badgeLayout.Padding = UDim.new(0, 7)
		badgeLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	end
	_VH_HowToPill(badgeRow, "YOU MAY LIKE", _VH_RGB(104, 72, 235), _VH_RGB(255, 255, 255), 112, 1, VeloxIcons.Heart)
	_VH_HowToPill(badgeRow, "FOR YOU", _VH_RGB(104, 72, 235), _VH_RGB(255, 255, 255), 82, 2, VeloxIcons.Sparkles)
	_VH_HowToPill(badgeRow, "HOT", _VH_RGB(185, 45, 65), _VH_RGB(255, 255, 255), 56, 3, VeloxIcons.Flame)
	_VH_HowToPill(badgeRow, "NEW", Theme.Success, _VH_RGB(255, 255, 255), 58, 4, VeloxIcons.Sparkles)

	local compat = _VH_HowToCard(HowToUseView, "Game Compatibility & Script Actions", "The action area tells you whether a script is set up for the game you are currently playing and gives access to common actions.", 7, VeloxIcons.PlayCircle)
	_VH_HowToExplain(compat,
		"Wrong Game means the script is not compatible with the current experience. View Details opens script information. Favorite saves the script. ON and OFF show Auto Execute state.",
		"Check compatibility first. Open details when you need more information, tap Favorite to save a script, and use Auto Execute only when the script is compatible and you want that behavior.")
	local compatRow = Instance.new("Frame", compat)
	compatRow.Size = UDim2.new(1, 0, 0, IsMobile and 118 or 38)
	compatRow.BackgroundTransparency = 1
	compatRow.LayoutOrder = 4
	local compatLayout
	if IsMobile then
		compatLayout = Instance.new("UIGridLayout", compatRow)
		compatLayout.CellSize = UDim2.new(0.5, -4, 0, 34)
		compatLayout.CellPadding = UDim2.new(0, 7, 0, 7)
		compatLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
		compatLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	else
		compatLayout = Instance.new("UIListLayout", compatRow)
		compatLayout.FillDirection = Enum.FillDirection.Horizontal
		pcall(function() compatLayout.Wraps = true end)
		compatRow.AutomaticSize = Enum.AutomaticSize.Y
		compatLayout.Padding = UDim.new(0, 7)
		compatLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	end
	local action = Instance.new("Frame", compatRow)
	action.Size = IsMobile and UDim2.new(1, 0, 0, 34) or UDim2.new(0, 124, 0, 34)
	action.BackgroundColor3 = Theme.BackgroundMain
	action.LayoutOrder = 1
	action.ClipsDescendants = false
	Instance.new("UICorner", action).CornerRadius = UDim.new(0, 9)
	local actionStroke = Instance.new("UIStroke", action)
	actionStroke.Color = Theme.Warning
	actionStroke.Transparency = 0.3
	actionStroke.Thickness = 1
	CreateVeloxIcon(action, VeloxIcons.Close, 11, Theme.Warning, UDim2.new(1, -31, 0.5, -5.5), nil, 3, "WrongGameIcon")
	local actionText = Instance.new("TextLabel", action)
	actionText.Size = UDim2.new(1, -38, 1, 0)
	actionText.Position = UDim2.new(0, 9, 0, 0)
	actionText.BackgroundTransparency = 1
	actionText.Text = "Wrong Game"
	actionText.TextColor3 = Theme.TextPrimary
	actionText.Font = Enum.Font.GothamBold
	actionText.TextSize = 9
	actionText.TextXAlignment = Enum.TextXAlignment.Left
	actionText.TextYAlignment = Enum.TextYAlignment.Center
	_VH_HowToPill(compatRow, "View Details", Theme.BackgroundMain, Theme.TextPrimary, 92, 2, VeloxIcons.Info)
	_VH_HowToPill(compatRow, "Favorite", Theme.BackgroundMain, _VH_RGB(250, 204, 21), 84, 3, VeloxIcons.Favorite)
	_VH_HowToPill(compatRow, "ON", Theme.Success, _VH_RGB(255, 255, 255), 46, 4, VeloxIcons.Check)
	_VH_HowToPill(compatRow, "OFF", Theme.ToggleOff, _VH_RGB(226, 230, 244), 50, 5, VeloxIcons.Close)

	local states = _VH_HowToCard(HowToUseView, "Status Colors & States", "The hub reuses the same color and icon language so you can understand a state quickly.", 8, VeloxIcons.Info)
	_VH_HowToExplain(states,
		"The accent color means active or selected. White outline means available or not selected. Green means enabled or successful. Orange means warning or Wrong Game. Red means error. Blue means information.",
		"Use the color together with the label. The color is the quick cue; the text and icon tell you the exact state.")
	local stateRow = Instance.new("Frame", states)
	stateRow.Size = UDim2.new(1, 0, 0, IsMobile and 104 or 70)
	stateRow.BackgroundTransparency = 1
	stateRow.LayoutOrder = 4
	local stateGrid = Instance.new("UIGridLayout", stateRow)
	stateGrid.CellSize = UDim2.new(IsMobile and 0.5 or 0.33, IsMobile and -4 or -5, 0, 30)
	stateGrid.CellPadding = UDim2.new(0, 7, 0, 7)
	stateGrid.HorizontalAlignment = Enum.HorizontalAlignment.Left
	stateGrid.VerticalAlignment = Enum.VerticalAlignment.Top
	local stateItems = {{"ACTIVE", Theme.Accent, "Selected", VeloxIcons.Check}, {"AVAILABLE", _VH_RGB(255, 255, 255), "Not selected", VeloxIcons.Info}, {"ON", Theme.Success, "Enabled", VeloxIcons.Check}, {"WARNING", Theme.Warning, "Attention", VeloxIcons.AppBadge}, {"ERROR", Theme.Error, "Failed", VeloxIcons.Close}, {"INFO", Theme.Info, "Information", VeloxIcons.Info}}
	for _, item in ipairs(stateItems) do
		local box = Instance.new("Frame", stateRow)
		box.BackgroundColor3 = Theme.BackgroundSecondary
		box.ClipsDescendants = false
		Instance.new("UICorner", box).CornerRadius = UDim.new(0, 9)
		local ss = Instance.new("UIStroke", box)
		ss.Color = item[2]
		ss.Transparency = item[1] == "AVAILABLE" and 0.58 or 0.34
		ss.Thickness = 1
		CreateVeloxIcon(box, item[4], 11, item[2], UDim2.new(0, 8, 0.5, -5.5), nil, 3, "StateIcon")
		local text = Instance.new("TextLabel", box)
		text.Size = UDim2.new(1, -30, 1, 0)
		text.Position = UDim2.new(0, 23, 0, 0)
		text.BackgroundTransparency = 1
		text.Text = item[1] .. "   " .. item[3]
		text.TextColor3 = Theme.TextSecondary
		text.Font = Enum.Font.GothamMedium
		text.TextSize = 8.5
		text.TextXAlignment = Enum.TextXAlignment.Left
		text.TextYAlignment = Enum.TextYAlignment.Center
	end

	local misc = _VH_HowToCard(HowToUseView, "Other Common Elements", "These small controls appear throughout the hub and have simple meanings.", 9, VeloxIcons.AppBadge)
	_VH_HowToExplain(misc,
		"Info means more information. Favorite means a saved script. Check means selected or enabled. Online and FPS/Ping describe the current hub status.",
		"When you see one of these icons beside a label or inside a button, read the nearby text first and use the icon as the quick visual cue.")
	local miscRow = Instance.new("Frame", misc)
	miscRow.Size = UDim2.new(1, 0, 0, IsMobile and 86 or 44)
	miscRow.BackgroundTransparency = 1
	miscRow.LayoutOrder = 4
	local miscLayout
	if IsMobile then
		miscLayout = Instance.new("UIGridLayout", miscRow)
		miscLayout.CellSize = UDim2.new(0.333, -4, 0, 38)
		miscLayout.CellPadding = UDim2.new(0, 6, 0, 7)
		miscLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
		miscLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	else
		miscLayout = Instance.new("UIListLayout", miscRow)
		miscLayout.FillDirection = Enum.FillDirection.Horizontal
		pcall(function() miscLayout.Wraps = true end)
		miscRow.AutomaticSize = Enum.AutomaticSize.Y
		miscLayout.Padding = UDim.new(0, 9)
		miscLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	end
	local info = Instance.new("Frame", miscRow)
	info.Size = IsMobile and UDim2.new(1, 0, 0, 38) or UDim2.new(0, 36, 0, 36)
	info.BackgroundColor3 = Theme.BackgroundSecondary
	Instance.new("UICorner", info).CornerRadius = UDim.new(0, 10)
	local infoStroke = Instance.new("UIStroke", info)
	infoStroke.Color = _VH_RGB(255, 255, 255)
	infoStroke.Transparency = 0.56
	infoStroke.Thickness = 1
	CreateVeloxIcon(info, VeloxIcons.Info, 16, Theme.TextSecondary, UDim2.new(0.5, -8, 0.5, -8), nil, 3, "InfoIcon")
	local star = Instance.new("Frame", miscRow)
	star.Size = IsMobile and UDim2.new(1, 0, 0, 38) or UDim2.new(0, 36, 0, 36)
	star.BackgroundTransparency = 1
	CreateVeloxIcon(star, VeloxIcons.Favorite, 21, _VH_RGB(250, 204, 21), UDim2.new(0.5, -10.5, 0.5, -10.5), nil, 3, "StarIcon")
	local check = Instance.new("Frame", miscRow)
	check.Size = IsMobile and UDim2.new(1, 0, 0, 38) or UDim2.new(0, 36, 0, 36)
	check.BackgroundTransparency = 1
	CreateVeloxIcon(check, VeloxIcons.Check, 20, Theme.Accent, UDim2.new(0.5, -10, 0.5, -10), nil, 3, "CheckIcon")
	local online = Instance.new("Frame", miscRow)
	online.Size = IsMobile and UDim2.new(1, 0, 0, 38) or UDim2.new(0, 78, 0, 32)
	online.BackgroundTransparency = 1
	local onlineDot = Instance.new("Frame", online)
	onlineDot.Size = UDim2.new(0, 8, 0, 8)
	onlineDot.Position = UDim2.new(0, 4, 0.5, -4)
	onlineDot.BackgroundColor3 = Theme.Success
	Instance.new("UICorner", onlineDot).CornerRadius = UDim.new(1, 0)
	local onlineText = Instance.new("TextLabel", online)
	onlineText.Size = UDim2.new(1, -18, 1, 0)
	onlineText.Position = UDim2.new(0, 16, 0, 0)
	onlineText.BackgroundTransparency = 1
	onlineText.Text = "Online"
	onlineText.TextColor3 = Theme.Success
	onlineText.Font = Enum.Font.GothamBold
	onlineText.TextSize = 10
	onlineText.TextXAlignment = Enum.TextXAlignment.Left
	onlineText.TextYAlignment = Enum.TextYAlignment.Center
	local metrics = Instance.new("TextLabel", miscRow)
	metrics.Size = IsMobile and UDim2.new(1, 0, 0, 38) or UDim2.new(0, 130, 0, 32)
	metrics.BackgroundTransparency = 1
	metrics.Text = "FPS: 57 | Ping: 88ms"
	metrics.TextColor3 = Theme.TextSecondary
	metrics.Font = Enum.Font.GothamMedium
	metrics.TextSize = 9
	metrics.TextWrapped = IsMobile
	metrics.TextXAlignment = Enum.TextXAlignment.Left
	metrics.TextYAlignment = Enum.TextYAlignment.Center

	local quick = _VH_HowToCard(HowToUseView, "Quick Start", "A simple flow for using the hub without getting lost.", 10, VeloxIcons.Checklist)
	_VH_HowToExplain(quick,
		"Search finds a script. Filters narrow the list. Sort changes the order. Badges explain recommendations and updates. Compatibility and status indicators tell you what you can do.",
		"1. Open Scripts. 2. Search for a game or feature. 3. Add Filters when the list is too large. 4. Use Sort when you want a different order. 5. Check compatibility before using script actions. 6. Open View Details when you need more information.")

	local help = _VH_HowToCard(HowToUseView, "When Something Looks Wrong", "This guide is also a quick way to understand whether you are seeing a state or a layout problem.", 11, VeloxIcons.Info)
	_VH_HowToExplain(help,
		"A clipped label, button, or panel is a layout problem, not a new UI state. A red error state means the hub reported a failure. An orange Wrong Game state means the script is not configured for the current experience.",
		"Scroll this page instead of squeezing every element into one screen. The layout intentionally uses extra spacing so text and controls remain readable on smaller screens.")

	_VH_HowToCard(HowToUseView, "Quick Reference", "Search finds relevant scripts. Filters narrow results. Sort changes order. Favorite saves a script. Info opens details. Check means selected or enabled. The accent color means active. White outline means available. Green means enabled or success. Orange means warning or Wrong Game. Red means error. Blue means information. Online and FPS/Ping show live status.", 12, VeloxIcons.Checklist)
end
HowToContentBuilt = false
function _VH_EnsureHowToContent()
	if HowToContentBuilt or isDestroying then return end
	HowToContentBuilt = true
	CreateHowToUseContent()
	_VH_SafeTabBorders(HowToUseView)
end
_VH_SafeTabBorders(HomeView)
ChangelogContentBuilt = false
function _VH_EnsureChangelogContent()
	if ChangelogContentBuilt or isDestroying then return end
	ChangelogContentBuilt = true
	CreateChangelogContent()
	_VH_SafeTabBorders(ChangelogsView)
end
_VH_SafeTabBorders(ScriptsView)
_VH_SafeTabBorders(SettingsView)

function _VH_OpenCreditLink(url, successText)
	local opened = false
	if GuiService and type(GuiService.OpenBrowserWindow) == "function" then
		opened = pcall(function() GuiService:OpenBrowserWindow(url) end)
	end
	if not opened and type(setclipboard) == "function" then
		pcall(setclipboard, url)
		ShowNotification("Link copied to clipboard.", "Info")
		return
	end
	ShowNotification(successText or "Opening link...", "Success")
end
function StableScriptId(data)
	if type(data) ~= "table" then return nil end
	if type(data.Id) == "string" and string.gsub(data.Id, "^%s*(.-)%s*$", "%1") ~= "" then
		return (string.gsub(data.Id, "^%s*(.-)%s*$", "%1"))
	end
	local source = type(data.RawUrl) == "string" and string.gsub(data.RawUrl, "^%s*(.-)%s*$", "%1") or ""
	if source ~= "" then return "url:" .. source end
	local name = type(data.Name) == "string" and string.gsub(data.Name, "^%s*(.-)%s*$", "%1") or "Unnamed Script"
	return "name:" .. string.lower(name) .. ":" .. tostring(tonumber(data.PlaceId) or 0)
end
function IsScriptCompatible(data)
	local allowedPlaceId = tonumber(data and data.PlaceId) or 0
	return allowedPlaceId == 0 or allowedPlaceId == PlaceId
end
function IsRecommendedForCurrentPlace(data)
	local allowedPlaceId = tonumber(data and data.PlaceId) or 0
	return PlaceId ~= 0 and allowedPlaceId == PlaceId
end

function _VH_GetRecommendationReason(reasonType, overlapCount, favoriteOverlap, topicOverlap, favoriteTopicOverlap, isRecent, tagType)
	if reasonType == "CURRENT" then return "Matches your current game" end
	if topicOverlap and topicOverlap > 0 then return "Similar to your current game" end
	if favoriteTopicOverlap and favoriteTopicOverlap > 0 then return "Related to your favorites" end
	if favoriteOverlap and favoriteOverlap > 0 then return "Similar to your favorites" end
	if overlapCount and overlapCount > 0 then return "Shares similar game details" end
	if tagType == "HOT" or tagType == "FEATURED" then return "Featured in Velox Hub" end
	if isRecent then return "Recently updated" end
	return "More games in Velox Hub"
end

function _VH_BuildRecommendationState()
	if currentScriptCategory ~= "Games" then
		RecommendationGeneration = RecommendationGeneration + 1
		for _, entry in ipairs(RegisteredScripts or {}) do
			entry.Recommended = false
			entry.RecommendationRank = nil
			entry.RecommendationScore = 0
			entry.RecommendationReason = ""
			entry.RecommendationType = "OTHER"
			if type(entry.SetRecommendation) == "function" then
				entry.SetRecommendation(false, "", "OTHER", 0)
			end
		end
		return {}, 0
	end
	RecommendationGeneration = RecommendationGeneration + 1
	local generation = RecommendationGeneration
	local currentSet, favoriteSet, currentCategories, currentTags, currentTopics, favoriteTopics, currentCount = _VH_GetRecommendationContext(RegisteredScripts)
	local candidates = {}
	local selected = {}
	local selectedPlaces = {}
	local otherCandidates = {}
	local now = os.time()

	for _, entry in ipairs(RegisteredScripts) do
		if generation ~= RecommendationGeneration then return {}, nil end
		local data = entry and entry.Data or nil
		if type(data) == "table" then
			local placeId = tonumber(data.PlaceId) or 0
			local samePlace = PlaceId ~= 0 and placeId ~= 0 and placeId == PlaceId
			local score = 0
			local reasonType = "FALLBACK"
			local tokens = _VH_GetRecommendationTokenSet(data)
			local topics = _VH_GetRecommendationTopicSet(data)
			local overlapCount = _VH_CountTokenOverlap(tokens, currentSet)
			local favoriteOverlap = _VH_CountTokenOverlap(tokens, favoriteSet)
			local topicOverlap = _VH_CountTopicOverlap(topics, currentTopics)
			local favoriteTopicOverlap = _VH_CountTopicOverlap(topics, favoriteTopics)
			local category = type(data.Category) == "string" and string.lower(string.gsub(data.Category, "^%s*(.-)%s*$", "%1")) or ""
			local categoryMatch = category ~= "" and currentCategories[category] == true
			local isRecent = false
			local tagType = NormalizeTagType(data.TagType)

			if samePlace then
				score = 1000
				reasonType = "CURRENT"
			else
				if topicOverlap > 0 then
					score = score + math.min(topicOverlap * 32, 96)
					reasonType = "TOPIC"
				end
				if categoryMatch then score = score + 28; reasonType = reasonType == "FALLBACK" and "CATEGORY" or reasonType end
				if overlapCount > 0 then score = score + math.min(overlapCount * 5, 35) end
				local favoriteBoost = 0
				if favoriteTopicOverlap > 0 then favoriteBoost = favoriteBoost + math.min(favoriteTopicOverlap * 2, 6); if reasonType == "FALLBACK" then reasonType = "FAVORITE_TOPIC" end end
				if favoriteOverlap > 0 then favoriteBoost = favoriteBoost + math.min(favoriteOverlap, 6); if reasonType == "FALLBACK" then reasonType = "FAVORITE" end end
				score = score + math.min(favoriteBoost, FavoriteRecommendationMaxBoost)
				local tags = _VH_NormalizeRecommendationList(data.Tags)
				local matchingTags = 0
				for _, tag in ipairs(tags) do
					if currentTags[tag] then matchingTags = matchingTags + 1 end
				end
				if matchingTags > 0 then score = score + math.min(matchingTags * 12, 24) end
				local age = now - GetSafeTimestamp(data.LastUpdated)
				if age >= 0 and age <= 7 * 86400 then score = score + 12; isRecent = true
				elseif age > 7 * 86400 and age <= 30 * 86400 then score = score + 5; isRecent = true end
				if tagType == "HOT" then score = score + 10
				elseif tagType == "FEATURED" then score = score + 9
				elseif tagType == "UPDATED" then score = score + 7
				elseif tagType == "NEW" then score = score + 6 end
				if placeId ~= 0 then score = score + 2 end
				if score <= 0 then score = 1 end
			end
			local reason = _VH_GetRecommendationReason(reasonType, overlapCount, favoriteOverlap, topicOverlap, favoriteTopicOverlap, isRecent, tagType)
			if reason == "Recently updated" then
				reason = GetRelativeTime(data.LastUpdated)
			end
			entry.RecommendationScore = score
			entry.RecommendationReason = reason
			entry.RecommendationType = samePlace and "CURRENT" or "OTHER"
			entry.Recommended = samePlace
			if not samePlace then
				otherCandidates[#otherCandidates + 1] = {
					Entry = entry,
					Score = score,
					PlaceId = placeId,
					Reason = reason,
					TopicOverlap = topicOverlap,
					LastUpdated = GetSafeTimestamp(data.LastUpdated),
				}
			end
		end
	end

	table.sort(otherCandidates, function(a, b)
		if a.Score ~= b.Score then return a.Score > b.Score end
		if a.TopicOverlap ~= b.TopicOverlap then return a.TopicOverlap > b.TopicOverlap end
		if a.LastUpdated ~= b.LastUpdated then return a.LastUpdated > b.LastUpdated end
		return a.Entry.SearchTitle < b.Entry.SearchTitle
	end)

	for _, candidate in ipairs(otherCandidates) do
		if #selected < 6 and (candidate.PlaceId == 0 or not selectedPlaces[candidate.PlaceId]) then
			if candidate.PlaceId ~= 0 then selectedPlaces[candidate.PlaceId] = true end
			selected[#selected + 1] = candidate
		end
		if #selected >= 6 then break end
	end

	for index, candidate in ipairs(selected) do
		if candidate and candidate.Entry then
			candidate.Entry.RecommendationRank = index
			candidate.Entry.RecommendationScore = candidate.Score
			candidate.Entry.RecommendationReason = candidate.Reason
			candidate.Entry.RecommendationType = "SMART"
			candidate.Entry.Recommended = true
			candidates[#candidates + 1] = candidate
		end
	end

	return candidates, currentCount
end

function _VH_FitText(label, maxWidth, maxHeight, maxSize, minSize, singleLine)
	label.TextSize = maxSize
	label.TextTruncate = Enum.TextTruncate.AtEnd
	if maxWidth <= 8 then return end
	if not _VH_TextService then
		local ok, service = pcall(function() return game:GetService("TextService") end)
		if not ok or not service then return end
		_VH_TextService = service
	end
	local text, font, width = label.Text, label.Font, maxWidth - 2
	local size = maxSize
	while size > minSize do
		local ok, bounds = pcall(_VH_TextService.GetTextSize, _VH_TextService, text, size, font, Vector2.new(singleLine and 10000 or width, 10000))
		if not ok or not bounds then break end
		if singleLine then
			if bounds.X <= width then break end
		elseif bounds.Y <= maxHeight then
			break
		end
		size = size - 1
	end
	label.TextSize = size
end

function _VH_GetRecommendationLayout()
	local panelWidth = MainPanel and MainPanel.Size.X.Offset or 0
	local maxPageSize = math.max(1, tonumber(RecommendationPageSize) or 3)
	if panelWidth <= 0 then return 0, maxPageSize end
	local listWidth = panelWidth - SideWidth - 28 - 9 - 4 - (IsMobile and 80 or 88)
	local gap = IsMobile and 7 or 8
	local minCardWidth = IsMobile and 152 or 170
	return listWidth, math.clamp(math.floor((listWidth + gap) / (minCardWidth + gap)), 1, maxPageSize)
end

function _VH_FitRecommendationHeader()
	if not RecommendationPanel or not RecommendationPanel.Parent then return end
	local listWidth = _VH_GetRecommendationLayout()
	local panelWidth = listWidth + (IsMobile and 80 or 88)
	_VH_FitText(RecommendationTitle, panelWidth - (IsMobile and 150 or 170), 18, IsMobile and 12 or 14, IsMobile and 9 or 10, true)
	_VH_FitText(RecommendationSubtitle, panelWidth - (IsMobile and 155 or 175), 15, IsMobile and 8 or 9, 7, true)
end

function _VH_GetRecommendationShortReason(reason)
	local text = tostring(reason or "")
	if text == "Similar to your current game" then return "Similar game" end
	if text == "Matches your current game" then return "Current game" end
	if text == "Related to your favorites" then return "From favorites" end
	if text == "Similar to your favorites" then return "Similar favorites" end
	if text == "Shares similar game details" then return "Similar" end
	if text == "Featured in Velox Hub" then return "Featured" end
	if text == "More games in Velox Hub" then return "Explore" end
	if text == "No other recommendations found yet" then return "No matches" end
	if text == "Now" then return "Now" end
	if string.match(text, "^%d+[mhdw] ago$") or string.match(text, "^%d+mo ago$") or string.match(text, "^%d+y ago$") then return text end
	return "Explore"
end
function _VH_RefreshRecommendationPanel(items, currentCount)
	if not RecommendationPanel or not RecommendationPanel.Parent or not RecommendationList then return end

	local allItems = {}
	for _, item in ipairs(items or {}) do
		if item and item.Entry and item.Entry.Instance and item.Entry.Instance.Parent then
			allItems[#allItems + 1] = item
		end
	end

	RecommendationLastItems, RecommendationLastCount = items, currentCount
	local listWidth, pageSize = _VH_GetRecommendationLayout()
	RecommendationPageCount = math.max(1, math.ceil(#allItems / pageSize))
	RecommendationPage = math.clamp(tonumber(RecommendationPage) or 1, 1, RecommendationPageCount)
	local previewStart = ((RecommendationPage - 1) * pageSize) + 1
	local previewEnd = math.min(previewStart + pageSize - 1, #allItems)
	local previewParts = { tostring(RecommendationPage), tostring(RecommendationPageCount), tostring(currentCount or 0), tostring(pageSize) .. ":" .. tostring(math.floor(listWidth)) }
	for index = previewStart, previewEnd do
		local item = allItems[index]
		if item then
			previewParts[#previewParts + 1] = tostring(item.Entry and (item.Entry.Id or item.Entry.EntryFingerprint or item.Entry.Name) or "")
			previewParts[#previewParts + 1] = tostring(item.Reason or "")
		end
	end
	local previewSignature = table.concat(previewParts, "\31")
	if RecommendationRenderSignature == previewSignature then
		local visible = #allItems > 0 and currentTab == "Scripts" and string.gsub(SearchInput.Text or "", "%s", "") == "" and _VH_GetFilterCount() == 0
		RecommendationPanel.Visible = visible
		RecommendationPrevButton.Visible = RecommendationPageCount > 1 and #allItems > 0
		RecommendationNextButton.Visible = RecommendationPageCount > 1 and #allItems > 0
		RecommendationSeeMoreButton.Visible = RecommendationPageCount > 1 and #allItems > 0
		RecommendationPageLabel.Visible = RecommendationPageCount > 1 and #allItems > 0
		RecommendationPageLabel.Text = RecommendationPageCount > 1 and (tostring(RecommendationPage) .. " / " .. tostring(RecommendationPageCount)) or ""
		if currentCount and currentCount > 0 then
			RecommendationSubtitle.Text = L("Based on your current game")
		elseif #allItems > 0 then
			RecommendationSubtitle.Text = L("Discover other games in Velox Hub")
		else
			RecommendationSubtitle.Text = L("No other recommendations found yet")
		end
		_VH_FitRecommendationHeader()
		return
	end

	for _, connection in ipairs(RecommendationConnections) do
		if typeof(connection) == "RBXScriptConnection" and connection.Connected then
			pcall(function() connection:Disconnect() end)
		end
	end
	table.clear(RecommendationConnections)

	for _, child in ipairs(RecommendationList:GetChildren()) do
		if child:IsA("GuiButton") or child:IsA("TextLabel") or child:IsA("Frame") or child:IsA("ImageLabel") then
			child:Destroy()
		end
	end
	table.clear(RecommendationItems)

	local startIndex = ((RecommendationPage - 1) * pageSize) + 1
	local endIndex = math.min(startIndex + pageSize - 1, #allItems)
	local visibleCount = math.max(0, endIndex - startIndex + 1)
	local visibleIndex = 0

	local gap = IsMobile and 7 or 8
	local totalGaps = math.max(0, visibleCount - 1) * gap
	local cardWidth = visibleCount > 0 and (listWidth - totalGaps) / visibleCount or listWidth
	local cardHeight = IsMobile and 64 or 72
	local cardWidthScale = visibleCount > 0 and (1 / visibleCount) or 1
	local cardWidthOffset = visibleCount > 0 and -(totalGaps / visibleCount) or 0

	for index = startIndex, endIndex do
		local item = allItems[index]
		local entry = item.Entry
		if entry and entry.Instance and entry.Instance.Parent then
			visibleIndex = visibleIndex + 1
			RecommendationItems[visibleIndex] = entry

			local button = Instance.new("TextButton", RecommendationList)
			button.Size = UDim2.new(cardWidthScale, cardWidthOffset, 0, cardHeight)
			button.BackgroundColor3 = Theme.Card
			button.BorderSizePixel = 0
			button.AutoButtonColor = false
			button.Text = ""
			button.LayoutOrder = visibleIndex
			button.ClipsDescendants = true
			button.ZIndex = 6
			Instance.new("UICorner", button).CornerRadius = UDim.new(0, 11)
			local buttonStroke = Instance.new("UIStroke", button)
			buttonStroke.Color = Theme.Stroke
			buttonStroke.Transparency = 0.35
			buttonStroke.Thickness = 1
			ApplyInteractiveAnimations(button, Theme.Card, Theme.CardHover, Theme.BackgroundSecondary, buttonStroke, Theme.Stroke, Theme.Accent, RecommendationConnections)
			local reasonAccent = Instance.new("Frame", button)
			reasonAccent.Name = "ReasonAccent"
			reasonAccent.Size = UDim2.new(0, 3, 1, -24)
			reasonAccent.Position = UDim2.new(0, 0, 0, 12)
			reasonAccent.BackgroundColor3 = Theme.Accent
			reasonAccent.BorderSizePixel = 0
			reasonAccent.ZIndex = 8
			Instance.new("UICorner", reasonAccent).CornerRadius = UDim.new(1, 0)

			local imageSize = IsMobile and 42 or 50
			local image = Instance.new("ImageLabel", button)
			image.Size = UDim2.new(0, imageSize, 0, imageSize)
			image.Position = UDim2.new(0, 7, 0.5, -(imageSize / 2))
			image.BackgroundColor3 = Theme.BackgroundMain
			image.BorderSizePixel = 0
			image.Image = type(entry.Data) == "table" and tostring(entry.Data.ImageAssetId or "") or ""
			image.ScaleType = Enum.ScaleType.Crop
			image.ZIndex = 7
			Instance.new("UICorner", image).CornerRadius = UDim.new(0, 10)
			local imageStroke = Instance.new("UIStroke", image)
			imageStroke.Color = Theme.Accent
			imageStroke.Transparency = 0.55
			imageStroke.Thickness = 1

			local textX = imageSize + 15
			local nameLabel = Instance.new("TextLabel", button)
			nameLabel.Size = UDim2.new(1, -textX - 7, 0, IsMobile and 25 or 28)
			nameLabel.Position = UDim2.new(0, textX, 0, 7)
			nameLabel.BackgroundTransparency = 1
			nameLabel.Text = tostring(entry.ExactName or entry.Name or "Unknown Game")
			nameLabel.TextColor3 = Theme.TextPrimary
			nameLabel.Font = Enum.Font.GothamBold
			nameLabel.TextSize = IsMobile and 8 or 10
			nameLabel.TextWrapped = true
			nameLabel.TextXAlignment = Enum.TextXAlignment.Left
			nameLabel.TextYAlignment = Enum.TextYAlignment.Top
			nameLabel.ZIndex = 7
			_VH_FitText(nameLabel, cardWidth - textX - 7, IsMobile and 25 or 28, IsMobile and 8 or 10, IsMobile and 7 or 8, false)

			local reasonChip = Instance.new("Frame", button)
			reasonChip.Size = UDim2.new(1, -textX - 8, 0, IsMobile and 17 or 19)
			reasonChip.Position = UDim2.new(0, textX, 1, -(IsMobile and 22 or 24))
			reasonChip.BackgroundColor3 = Theme.BackgroundMain
			reasonChip.BorderSizePixel = 0
			reasonChip.ZIndex = 7
			Instance.new("UICorner", reasonChip).CornerRadius = UDim.new(1, 0)
			local reasonStroke = Instance.new("UIStroke", reasonChip)
			reasonStroke.Color = Theme.Stroke
			reasonStroke.Transparency = 0.3
			reasonStroke.Thickness = 1

			local reasonDot = Instance.new("Frame", reasonChip)
			reasonDot.Size = UDim2.new(0, 5, 0, 5)
			reasonDot.Position = UDim2.new(0, 6, 0.5, -2.5)
			local reasonTextValue = tostring(item.Reason or "")
			local reasonDotColor = _VH_RGB(160, 132, 255)
			if reasonTextValue == "Related to your favorites" or reasonTextValue == "Similar to your favorites" then
				reasonDotColor = _VH_RGB(250, 204, 21)
			elseif reasonTextValue == "Now" or string.match(reasonTextValue, "^%d+[mhdw] ago$") or string.match(reasonTextValue, "^%d+mo ago$") or string.match(reasonTextValue, "^%d+y ago$") then
				reasonDotColor = _VH_RGB(52, 211, 153)
			elseif reasonTextValue == "Featured in Velox Hub" then
				reasonDotColor = _VH_RGB(168, 85, 247)
			end
			reasonDot.BackgroundColor3 = reasonDotColor
			reasonAccent.BackgroundColor3 = reasonDotColor
			reasonDot.BorderSizePixel = 0
			reasonDot.ZIndex = 8
			Instance.new("UICorner", reasonDot).CornerRadius = UDim.new(1, 0)

			local reasonLabel = Instance.new("TextLabel", reasonChip)
			reasonLabel.Size = UDim2.new(1, -18, 1, 0)
			reasonLabel.Position = UDim2.new(0, 15, 0, 0)
			reasonLabel.BackgroundTransparency = 1
			reasonLabel.Text = _VH_GetRecommendationShortReason(item.Reason)
			reasonLabel.TextColor3 = Theme.TextPrimary
			reasonLabel.Font = Enum.Font.GothamMedium
			reasonLabel.TextSize = IsMobile and 7 or 8
			reasonLabel.TextXAlignment = Enum.TextXAlignment.Left
			reasonLabel.TextWrapped = false
			reasonLabel.ZIndex = 8
			_VH_FitText(reasonLabel, cardWidth - textX - 8 - 18, IsMobile and 17 or 19, IsMobile and 7 or 8, IsMobile and 5 or 6, true)

			RecommendationConnections[#RecommendationConnections + 1] = button.Activated:Connect(function()
				if isDestroying or not entry.Instance or not entry.Instance.Parent then return end
				local offset = entry.Instance.AbsolutePosition.Y - ScriptsView.AbsolutePosition.Y + ScriptsView.CanvasPosition.Y - 10
				ScriptsView.CanvasPosition = Vector2.new(0, math.max(0, offset))
			end)
		end
	end

	local hasMultiplePages = RecommendationPageCount > 1
	RecommendationPrevButton.Visible = hasMultiplePages and #RecommendationItems > 0
	RecommendationNextButton.Visible = hasMultiplePages and #RecommendationItems > 0
	RecommendationSeeMoreButton.Visible = hasMultiplePages and #RecommendationItems > 0
	RecommendationPageLabel.Visible = hasMultiplePages and #RecommendationItems > 0
	RecommendationPageLabel.Text = hasMultiplePages and (tostring(RecommendationPage) .. " / " .. tostring(RecommendationPageCount)) or ""

	local visible = #RecommendationItems > 0 and currentTab == "Scripts" and currentScriptCategory == "Games" and string.gsub(SearchInput.Text or "", "%s", "") == "" and _VH_GetFilterCount() == 0
	RecommendationPanel.Visible = visible
	if currentCount and currentCount > 0 then
		RecommendationSubtitle.Text = L("Based on your current game")
	elseif #RecommendationItems > 0 then
		RecommendationSubtitle.Text = L("Discover other games in Velox Hub")
	else
		RecommendationSubtitle.Text = L("No other recommendations found yet")
	end

	_VH_FitRecommendationHeader()
	RecommendationRenderSignature = previewSignature

	local function GoToRecommendationPage(nextPage)
		if RecommendationPageCount <= 1 then return end
		RecommendationPage = math.clamp(nextPage, 1, RecommendationPageCount)
		_VH_RefreshRecommendationPanel(allItems, currentCount)
	end
	RecommendationConnections[#RecommendationConnections + 1] = RecommendationPrevButton.Activated:Connect(function()
		if RecommendationPageCount <= 1 then return end
		local target = RecommendationPage - 1
		if target < 1 then target = RecommendationPageCount end
		GoToRecommendationPage(target)
	end)
	RecommendationConnections[#RecommendationConnections + 1] = RecommendationNextButton.Activated:Connect(function()
		if RecommendationPageCount <= 1 then return end
		local target = RecommendationPage + 1
		if target > RecommendationPageCount then target = 1 end
		GoToRecommendationPage(target)
	end)
	RecommendationConnections[#RecommendationConnections + 1] = RecommendationSeeMoreButton.Activated:Connect(function()
		if RecommendationPageCount <= 1 then return end
		local target = RecommendationPage + 1
		if target > RecommendationPageCount then target = 1 end
		GoToRecommendationPage(target)
	end)
end

_VH_RegConn(MainPanel:GetPropertyChangedSignal("Size"):Connect(function()
	RecommendationResizeToken = RecommendationResizeToken + 1
	local token = RecommendationResizeToken
	task.delay(0.15, function()
		if isDestroying or token ~= RecommendationResizeToken or not RecommendationLastItems then return end
		_VH_RefreshRecommendationPanel(RecommendationLastItems, RecommendationLastCount)
	end)
end))

function _VH_RefreshRecommendations()
	RecommendationRenderSignature = ""
	local items, currentCount = _VH_BuildRecommendationState()
	for _, entry in ipairs(RegisteredScripts) do
		if type(entry.SetRecommendation) == "function" then
			local ok, err = pcall(entry.SetRecommendation, entry.Recommended == true, entry.RecommendationReason or "", entry.RecommendationType or "OTHER", entry.RecommendationScore or 0)
			if not ok then _VH_Log("warn", "recommendation card update failed: " .. tostring(err)) end
		end
	end
	local ok, err = pcall(_VH_RefreshRecommendationPanel, items, currentCount)
	if not ok then _VH_Log("warn", "recommendation panel update failed: " .. tostring(err)) end
end
function _VH_NormalizeAutoExecuteName(value)
	if type(value) ~= "string" then return "" end
	return string.lower(string.gsub(value, "^%s*(.-)%s*$", "%1"))
end
AutoConfigSaveQueued = false
function _VH_QueueConfigurationSave()
	if AutoConfigSaveQueued or isDestroying or not ConfigurationLoaded or type(write_file) ~= "function" then return end
	AutoConfigSaveQueued = true
	task.delay(0.25, function()
		AutoConfigSaveQueued = false
		if isDestroying or not ConfigurationLoaded then return end
		local ok = SaveConfiguration()
		if not ok then
			ShowNotification("Configuration changes could not be saved to disk.", "Warning")
		end
	end)
end

function _VH_GetSavedAutoExecute(scriptData)
	if type(scriptData) ~= "table" then return nil, false end
	local scriptId = tostring(scriptData.Id or "")
	local catalogPlaceId = tonumber(scriptData.PlaceId) or 0
	local function NormalizeSavedEntry(entry)
		if type(entry) ~= "table" then return false end
		local changed = false
		if (tonumber(entry.PlaceId) or 0) ~= catalogPlaceId then entry.PlaceId = catalogPlaceId; changed = true end
		if (tonumber(entry.GameId) or 0) ~= 0 then entry.GameId = 0; changed = true end
		if entry.Name ~= scriptData.Name then entry.Name = scriptData.Name; changed = true end
		return changed
	end
	local direct = scriptId ~= "" and SavedData.AutoExecutes[scriptId] or nil
	if type(direct) == "table" then
		return direct, NormalizeSavedEntry(direct)
	end
	local stableId = StableScriptId(scriptData)
	if type(stableId) == "string" and SavedData.AutoExecutes[stableId] then
		local entry = SavedData.AutoExecutes[stableId]
		local changed = NormalizeSavedEntry(entry)
		if scriptId ~= "" and stableId ~= scriptId then
			SavedData.AutoExecutes[scriptId] = entry
			SavedData.AutoExecutes[stableId] = nil
			changed = true
		end
		return entry, changed
	end
	local targetName = _VH_NormalizeAutoExecuteName(scriptData.ExactName or scriptData.Name)
	if targetName == "" then return nil, false end
	local candidate, candidateKey, candidateCount = nil, nil, 0
	for key, entry in pairs(SavedData.AutoExecutes) do
		if type(entry) == "table" then
			local savedName = _VH_NormalizeAutoExecuteName(entry.Name)
			local keyName = _VH_NormalizeAutoExecuteName(key)
			if (savedName ~= "" and savedName == targetName) or keyName == targetName then
				candidate, candidateKey = entry, key
				candidateCount = candidateCount + 1
			end
		end
	end
	if candidateCount ~= 1 then return nil, false end
	if scriptId ~= "" then
		SavedData.AutoExecutes[scriptId] = candidate
		SavedData.AutoExecutes[candidateKey] = nil
		NormalizeSavedEntry(candidate)
	end
	return candidate, true
end
function _VH_AutoExecuteGameMatches(entry)
	if type(entry) ~= "table" then return false end
	local savedGame = tonumber(entry.GameId) or 0
	local savedPlace = tonumber(entry.PlaceId) or 0
	if savedGame ~= 0 then return savedGame == GameId end
	if savedPlace ~= 0 then return savedPlace == PlaceId end
	return true
end
function _VH_IsAutoExecuteActive(scriptId)
	local entry = type(scriptId) == "string" and SavedData.AutoExecutes[scriptId] or nil
	return type(entry) == "table" and _VH_AutoExecuteGameMatches(entry)
end
function IsCalendarDay(timestamp)
	local value = tonumber(timestamp)
	if not value or value <= 0 then return false end
	local nowDate = os.date("*t", os.time())
	local valueDate = os.date("*t", value)
	return nowDate.year == valueDate.year and nowDate.month == valueDate.month and nowDate.day == valueDate.day
end
function IsCalendarWeek(timestamp)
	local value = tonumber(timestamp)
	if not value or value <= 0 then return false end
	local now = os.time()
	local nowDate = os.date("*t", now)
	local currentDay = nowDate.wday == 1 and 7 or nowDate.wday - 1
	local start = os.time({year = nowDate.year, month = nowDate.month, day = nowDate.day, hour = 0, min = 0, sec = 0}) - ((currentDay - 1) * 86400)
	return value >= start and value <= now
end
function IsCalendarMonth(timestamp)
	local value = tonumber(timestamp)
	if not value or value <= 0 then return false end
	local nowDate = os.date("*t", os.time())
	local valueDate = os.date("*t", value)
	return nowDate.year == valueDate.year and nowDate.month == valueDate.month and value <= os.time()
end
function _VH_ScheduleFavoriteRecommendationRefresh()
	FavoriteRecommendationRefreshGeneration = FavoriteRecommendationRefreshGeneration + 1
	local generation = FavoriteRecommendationRefreshGeneration
	task.delay(FavoriteRecommendationRefreshDelay, function()
		if isDestroying or generation ~= FavoriteRecommendationRefreshGeneration then return end
		SaveConfiguration()
		_VH_RefreshRecommendations()
		RefreshAllCardStates()
		UpdateFilter()
	end)
end
function MigrateSavedEntries(entries)
	local changed = false
	local nameCounts = {}
	for _, data in ipairs(entries) do
		local name = type(data.Name) == "string" and string.lower(string.gsub(data.Name, "^%s*(.-)%s*$", "%1")) or ""
		if name ~= "" then nameCounts[name] = (nameCounts[name] or 0) + 1 end
	end
	for _, data in ipairs(entries) do
		local id = data.Id
		local name = data.Name
		local nameKey = type(name) == "string" and string.lower(string.gsub(name, "^%s*(.-)%s*$", "%1")) or ""
		if id and name and id ~= name and nameKey ~= "" and nameCounts[nameKey] == 1 then
			if SavedData.Favorites[id] == nil and SavedData.Favorites[name] ~= nil then
				SavedData.Favorites[id] = SavedData.Favorites[name]
				SavedData.Favorites[name] = nil
				changed = true
			end
			if SavedData.AutoExecutes[id] == nil and SavedData.AutoExecutes[name] ~= nil then
				SavedData.AutoExecutes[id] = SavedData.AutoExecutes[name]
				SavedData.AutoExecutes[name] = nil
				changed = true
			end
		end
	end
	return changed
end
function RefreshAllCardStates()
	for _, scrData in ipairs(RegisteredScripts) do
		local ok, err = pcall(function()
			if currentScriptCategory ~= "Games" and scrData.Recommended then
				if type(scrData.SetRecommendation) == "function" then
					scrData.SetRecommendation(false, "", "OTHER", 0)
				else
					scrData.Recommended = false
					if type(scrData.UpdateUI) == "function" then scrData.UpdateUI() end
				end
			elseif type(scrData.UpdateUI) == "function" then
				scrData.UpdateUI()
			end
			if scrData.TimeLabel and scrData.TimeLabel.Parent then
				scrData.TimeLabel.Text = FormatLastUpdatedLabel(scrData.LastUpdatedNumber)
			end
		end)
		if not ok then _VH_Log("warn", "card state update failed for " .. tostring(scrData.ExactName or scrData.Name or "unknown card") .. ": " .. tostring(err)) end
	end
end
local VELOX_LAUNCH_CONTEXT_KEY = "__VELOX_HUB_AUTH"
local VELOX_LAUNCH_CONTEXT_TTL = 30
local VELOX_LAUNCH_PROTOCOL_TOKEN = "vX7mQ2pL9nR4kT8wB6zH3cY5sF1dJ0aN"
local function _VH_ClearLaunchContext(expectedNonce)
	local current = GlobalEnv[VELOX_LAUNCH_CONTEXT_KEY]
	if type(current) == "table" and (expectedNonce == nil or current.nonce == expectedNonce) then
		GlobalEnv[VELOX_LAUNCH_CONTEXT_KEY] = nil
	end
end
local function _VH_CreateLaunchContext(scriptName, scriptId)
	local cleanName = type(scriptName) == "string" and string.gsub(scriptName, "^%s*(.-)%s*$", "%1") or "Unnamed Script"
	local scriptKey = string.lower(cleanName)
	local cleanId = type(scriptId) == "string" and scriptId ~= "" and scriptId or ("name:" .. scriptKey)
	local now = os.time()
	local nonce = _VH_GenerateRandomString(32)
	local context = {
		issuer = "Velox Hub",
		protocol = 1.0,
		protocolVersion = 1.0,
		contextVersion = 1.0,
		protocolToken = VELOX_LAUNCH_PROTOCOL_TOKEN,
		hubVersion = HubVersion,
		hubRelease = HubVersion,
		scriptId = cleanId,
		scriptName = cleanName,
		scriptKey = scriptKey,
		issuedAt = now,
		expiresAt = now + VELOX_LAUNCH_CONTEXT_TTL,
		nonce = nonce,
		launchType = "catalog",
		mode = "local-launch-context",
		serverValidated = false
	}
	GlobalEnv[VELOX_LAUNCH_CONTEXT_KEY] = context
	task.delay(VELOX_LAUNCH_CONTEXT_TTL, function()
		_VH_ClearLaunchContext(nonce)
	end)
	return context
end
function ExecuteSandboxed(code, scriptName, suppressSuccessNotification, scriptId)
	if type(CompileFunction) ~= "function" then
		ShowNotification("Execution unavailable: executor has no loadstring/load.", "Error")
		return false, "no compatible Lua compiler"
	end
	if type(code) ~= "string" or code == "" then
		ShowNotification("Execution unavailable: empty script source.", "Error")
		return false, "empty script source"
	end

	local ok, chunk, compileErr = pcall(CompileFunction, code, "=" .. tostring(scriptName))
	if ok and type(chunk) == "function" then
		_VH_TrackTask(function()
			local launchContext = _VH_CreateLaunchContext(scriptName, scriptId)
			local success = pcall(chunk)
			_VH_ClearLaunchContext(launchContext.nonce)
			if not isDestroying then
				if success then
					if not suppressSuccessNotification then
						ShowNotification("Successfully executed [" .. tostring(scriptName) .. "]!", "Success")
					end
				else
					ShowNotification("Execution failed [" .. tostring(scriptName) .. "]. Check F9.", "Error")
				end
			end
		end)
		return true, "Script started successfully"
	end

	local detail = tostring(compileErr or chunk or "unknown compiler error")
	local normalized = string.lower(detail)
	if string.find(normalized, "out of local", 1, true)
		or string.find(normalized, "registers", 1, true)
		or (string.find(normalized, "register", 1, true) and string.find(normalized, "limit", 1, true)) then
		ShowNotification("Compile failed [" .. tostring(scriptName) .. "]: compiler limit exceeded.", "Error")
		return false, detail
	end

	ShowNotification("Compile failed [" .. tostring(scriptName) .. "]: " .. detail, "Error")
	return false, detail
end
AppliedSearchQuery = nil
ImageLoadQueued = false
CardPressActive = nil
CARD_PRESS_SCALE = 0.98
CARD_PRESS_FADE = 0.16
CARD_PRESS_MIN_HOLD = 0.06
function _VH_LoadVisibleImages()
	if isDestroying or not ScriptsView or not ScriptsView.Parent then return end
	local viewTop = ScriptsView.AbsolutePosition.Y
	local viewHeight = ScriptsView.AbsoluteSize.Y
	local margin = viewHeight * 0.5 + 120
	local loadLimit = IsMobile and 2 or 4
	local loadedCount = 0
	local moreVisibleImages = false
	for _, entry in ipairs(RegisteredScripts) do
		local pending = entry.PendingImage
		local holder = entry.Instance
		if pending and holder and holder.Parent and holder.Visible then
			local top = holder.AbsolutePosition.Y
			if viewHeight <= 0 or (top < viewTop + viewHeight + margin and top + holder.AbsoluteSize.Y > viewTop - margin) then
				if loadedCount >= loadLimit then
					moreVisibleImages = true
					break
				end
				local label = entry.ImageLabel
				if label and label.Parent then
					label.Image = pending
					entry.PendingImage = nil
					loadedCount = loadedCount + 1
				end
			end
		end
	end
	if moreVisibleImages and not isDestroying then task.delay(0.04, _VH_ScheduleImageLoad) end
end
function _VH_ScheduleImageLoad()
	if ImageLoadQueued or isDestroying then return end
	ImageLoadQueued = true
	task.delay(0.08, function()
		ImageLoadQueued = false
		_VH_LoadVisibleImages()
	end)
end
function _VH_ReleaseActiveCardPress()
	local release = CardPressActive
	if release then
		CardPressActive = nil
		release()
	end
end
function CreateScriptCard(data, renderParent, registerImmediately, originalIndex)
	local tagType = NormalizeTagType(data and data.TagType)
	local tagConfig = TagTypeConfig[tagType]
	local exactName = type(data.Name) == "string" and data.Name or "Unnamed Script"
	local isRecommended = currentScriptCategory == "Games" and IsRecommendedForCurrentPlace(data)
	local recommendationReason = isRecommended and "Matches your current game" or ""
	local recommendationType = isRecommended and "CURRENT" or "OTHER"
	local recommendationScore = isRecommended and 1000 or 0
	local scriptId = StableScriptId(data) or ("name:" .. string.lower(exactName))
	local safeImageAssetId = type(data.ImageAssetId) == "string" and data.ImageAssetId or "rbxassetid://99657752206675"
	local entryConnections = {}
	local function RegEntryConn(connection)
		if connection and typeof(connection) == "RBXScriptConnection" then entryConnections[#entryConnections + 1] = connection end
		return connection
	end
	local shell = Instance.new("Frame")
	shell.Name = "ScriptCardShell"
	shell.BackgroundTransparency = 1; shell.BorderSizePixel = 0
	shell.Size = UDim2.new(1, 0, 0, 0); shell.AutomaticSize = Enum.AutomaticSize.Y
	local card = Instance.new("TextButton")
	card.AnchorPoint = Vector2.new(0, 0)
	card.Size = UDim2.new(1, 0, 0, 0); card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = tagConfig.CardColor; card.Text = ""
	card.AutoButtonColor = false; card.ClipsDescendants = true
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 14)
	local cardStroke = GetOrCreateCardStroke(card)
	ApplyTagBorder(card, tagType, cardStroke)
	local pad = Instance.new("UIPadding", card)
	pad.PaddingLeft = UDim.new(0, 12); pad.PaddingRight = UDim.new(0, 12)
	pad.PaddingTop = UDim.new(0, 12); pad.PaddingBottom = UDim.new(0, 12)
	local img = Instance.new("ImageLabel", card)
	img.Size = UDim2.new(0, 68, 0, 68); img.BackgroundColor3 = Theme.BackgroundMain
	img.BorderSizePixel = 0
	img.ScaleType = Enum.ScaleType.Crop
	Instance.new("UICorner", img).CornerRadius = UDim.new(0, 12)
	local content = Instance.new("Frame", card)
	content.Size = UDim2.new(1, -76, 0, 0); content.Position = UDim2.new(0, 76, 0, 0)
	content.AutomaticSize = Enum.AutomaticSize.Y; content.BackgroundTransparency = 1
	local cLay = Instance.new("UIListLayout", content)
	cLay.SortOrder = Enum.SortOrder.LayoutOrder; cLay.Padding = UDim.new(0, 4)
	local topRow = Instance.new("Frame", content)
	topRow.Size = UDim2.new(1, 0, 0, 0); topRow.AutomaticSize = Enum.AutomaticSize.Y
	topRow.BackgroundTransparency = 1; topRow.LayoutOrder = 1
	local trLay = Instance.new("UIListLayout", topRow)
	trLay.FillDirection = Enum.FillDirection.Horizontal; trLay.SortOrder = Enum.SortOrder.LayoutOrder; trLay.VerticalAlignment = Enum.VerticalAlignment.Top
	local metaWidth = IsMobile and 212 or 250
	local titleContainer = Instance.new("Frame", topRow)
	titleContainer.Size = UDim2.new(1, -metaWidth, 0, 0); titleContainer.AutomaticSize = Enum.AutomaticSize.Y
	titleContainer.BackgroundTransparency = 1; titleContainer.LayoutOrder = 1
	local titleContainerLay = Instance.new("UIListLayout", titleContainer)
	titleContainerLay.FillDirection = Enum.FillDirection.Vertical
	titleContainerLay.HorizontalAlignment = Enum.HorizontalAlignment.Left
	titleContainerLay.VerticalAlignment = Enum.VerticalAlignment.Top
	titleContainerLay.SortOrder = Enum.SortOrder.LayoutOrder
	titleContainerLay.Padding = UDim.new(0, 5)

	local titleLine = Instance.new("Frame", titleContainer)
	titleLine.Size = UDim2.new(1, 0, 0, 0); titleLine.AutomaticSize = Enum.AutomaticSize.Y
	titleLine.BackgroundTransparency = 1; titleLine.LayoutOrder = 1
	local titleLineLay = Instance.new("UIListLayout", titleLine)
	titleLineLay.FillDirection = Enum.FillDirection.Horizontal
	titleLineLay.HorizontalAlignment = Enum.HorizontalAlignment.Left
	titleLineLay.VerticalAlignment = Enum.VerticalAlignment.Top
	titleLineLay.SortOrder = Enum.SortOrder.LayoutOrder
	titleLineLay.Padding = UDim.new(0, 6)

	local titleLbl = Instance.new("TextLabel", titleLine)
	titleLbl.Size = UDim2.new(1, 0, 0, 0); titleLbl.AutomaticSize = Enum.AutomaticSize.Y
	titleLbl.BackgroundTransparency = 1; titleLbl.Text = data.Name or "Unnamed Script"
	titleLbl.TextColor3 = Theme.TextPrimary; titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = IsMobile and 12 or 13; titleLbl.TextWrapped = true; titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.LayoutOrder = 1; titleLbl.ZIndex = 3

	local badgeRow, recommendBadge, recommendText = nil, nil, nil
	local function EnsureBadgeRow()
		if badgeRow then return badgeRow end
		badgeRow = Instance.new("Frame", titleContainer)
		badgeRow.Size = UDim2.new(1, 0, 0, 20)
		badgeRow.BackgroundTransparency = 1
		badgeRow.LayoutOrder = 2
		local badgeLay = Instance.new("UIListLayout", badgeRow)
		badgeLay.FillDirection = Enum.FillDirection.Horizontal
		badgeLay.HorizontalAlignment = Enum.HorizontalAlignment.Left
		badgeLay.VerticalAlignment = Enum.VerticalAlignment.Center
		badgeLay.SortOrder = Enum.SortOrder.LayoutOrder
		badgeLay.Padding = UDim.new(0, 5)
		return badgeRow
	end
	local function EnsureRecommendBadge()
		if recommendBadge then return recommendBadge end
		recommendBadge = Instance.new("Frame", EnsureBadgeRow())
		recommendBadge.Size = UDim2.new(0, IsMobile and 88 or 96, 0, 20)
		recommendBadge.BackgroundColor3 = _VH_RGB(104, 72, 235)
		recommendBadge.LayoutOrder = 1
		recommendBadge.ZIndex = 4
		Instance.new("UICorner", recommendBadge).CornerRadius = UDim.new(0, 9)
		local recommendStroke = Instance.new("UIStroke", recommendBadge)
		recommendStroke.Color = _VH_RGB(190, 170, 255)
		recommendStroke.Transparency = 0.05
		recommendStroke.Thickness = 1
		local recommendGradient = Instance.new("UIGradient", recommendBadge)
		recommendGradient.Rotation = 0
		recommendGradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, _VH_RGB(160, 132, 255)),
			ColorSequenceKeypoint.new(1, _VH_RGB(104, 72, 235))
		})
		recommendText = Instance.new("TextLabel", recommendBadge)
		recommendText.Size = UDim2.new(1, 0, 1, 0)
		recommendText.BackgroundTransparency = 1
		recommendText.TextColor3 = _VH_RGB(255, 255, 255)
		recommendText.Font = Enum.Font.GothamBold
		recommendText.TextSize = IsMobile and 8 or 9
		recommendText.TextXAlignment = Enum.TextXAlignment.Center
		recommendText.ZIndex = 5
		return recommendBadge
	end
	local function SyncBadges()
		local needsRow = isRecommended or tagType ~= "NONE"
		if needsRow then EnsureBadgeRow() end
		if badgeRow then badgeRow.Visible = needsRow end
		if isRecommended then
			EnsureRecommendBadge().Visible = true
			recommendText.Text = recommendationType == "SMART" and "YOU MAY LIKE" or "FOR YOU"
		elseif recommendBadge then
			recommendBadge.Visible = false
		end
	end

	if tagType ~= "NONE" then
		local tag = Instance.new("Frame", EnsureBadgeRow())
		tag.AutomaticSize = Enum.AutomaticSize.X; tag.Size = UDim2.new(0, 0, 0, 20)
		Instance.new("UICorner", tag).CornerRadius = UDim.new(0, 8)
		local tPad = Instance.new("UIPadding", tag)
		tPad.PaddingLeft = UDim.new(0, 7); tPad.PaddingRight = UDim.new(0, 7)
		local tText = Instance.new("TextLabel", tag)
		tText.AutomaticSize = Enum.AutomaticSize.X; tText.Size = UDim2.new(0, 0, 1, 0)
		tText.BackgroundTransparency = 1; tText.Text = tagType
		tText.TextColor3 = _VH_RGB(255, 255, 255); tText.Font = Enum.Font.GothamBold; tText.TextSize = IsMobile and 8 or 9
		tag.BackgroundColor3 = tagConfig.BadgeColor
		tag.LayoutOrder = 2
		tag.ZIndex = 4
	end
	SyncBadges()

	local metaRightContainer = Instance.new("Frame", topRow)
	metaRightContainer.Size = UDim2.new(0, metaWidth, 0, 18); metaRightContainer.BackgroundTransparency = 1; metaRightContainer.LayoutOrder = 2
	local mrLay = Instance.new("UIListLayout", metaRightContainer)
	mrLay.FillDirection = Enum.FillDirection.Horizontal; mrLay.HorizontalAlignment = Enum.HorizontalAlignment.Right; mrLay.VerticalAlignment = Enum.VerticalAlignment.Center; mrLay.SortOrder = Enum.SortOrder.LayoutOrder; mrLay.Padding = UDim.new(0, 3)
	local dateLbl = Instance.new("TextLabel", metaRightContainer)
	dateLbl.Size = UDim2.new(0, IsMobile and 130 or 150, 1, 0)
	dateLbl.BackgroundTransparency = 1; dateLbl.Text = FormatLastUpdatedLabel(data.LastUpdated)
	dateLbl.TextColor3 = Theme.TextSecondary; dateLbl.Font = Enum.Font.GothamMedium
	dateLbl.TextSize = 9; dateLbl.LayoutOrder = 1; dateLbl.TextXAlignment = Enum.TextXAlignment.Right
	dateLbl.TextWrapped = false; dateLbl.TextTruncate = Enum.TextTruncate.AtEnd
	local function UpdateCardMetaLayout()
		local available = topRow.AbsoluteSize.X
		if available <= 0 then return end
		local target = metaWidth
		if available < 440 then target = math.min(target, math.max(145, math.floor(available * 0.46))) end
		if tagType == "NONE" then target = math.max(125, target - 34) end
		titleContainer.Size = UDim2.new(1, -target, 0, 0)
		metaRightContainer.Size = UDim2.new(0, target, 0, 18)
		SyncBadges()
	end
	RegEntryConn(topRow:GetPropertyChangedSignal("AbsoluteSize"):Connect(UpdateCardMetaLayout))
	UpdateCardMetaLayout()
	local descLbl = Instance.new("TextLabel", content)
	descLbl.Size = UDim2.new(1, 0, 0, 0); descLbl.AutomaticSize = Enum.AutomaticSize.Y
	descLbl.BackgroundTransparency = 1; descLbl.Text = type(data.Description) == "string" and data.Description or "No description provided."
	descLbl.TextColor3 = Theme.TextSecondary; descLbl.Font = Enum.Font.Gotham; descLbl.TextSize = 11
	descLbl.TextWrapped = true; descLbl.TextXAlignment = Enum.TextXAlignment.Left; descLbl.LayoutOrder = 2
	local btnH = IsMobile and 30 or 26
	local btmRow = Instance.new("Frame", content)
	btmRow.Size = UDim2.new(1, 0, 0, btnH); btmRow.BackgroundTransparency = 1; btmRow.LayoutOrder = 3
	local brLay = Instance.new("UIListLayout", btmRow)
	brLay.FillDirection = Enum.FillDirection.Horizontal; brLay.SortOrder = Enum.SortOrder.LayoutOrder; brLay.Padding = UDim.new(0, IsMobile and 6 or 8); brLay.VerticalAlignment = Enum.VerticalAlignment.Center
	local autoExecBtn = Instance.new("TextButton", btmRow)
	autoExecBtn.Size = UDim2.new(0, IsMobile and 112 or 124, 0, btnH); autoExecBtn.BackgroundColor3 = Theme.BackgroundMain
	autoExecBtn.Text = ""; autoExecBtn.AutoButtonColor = false; autoExecBtn.ClipsDescendants = true; autoExecBtn.LayoutOrder = 1; autoExecBtn.ZIndex = 2
	Instance.new("UICorner", autoExecBtn).CornerRadius = UDim.new(0, 10)
	local autoExecStroke = Instance.new("UIStroke", autoExecBtn)
	autoExecStroke.Color = Theme.Stroke
	autoExecStroke.Transparency = 0.5
	autoExecStroke.Thickness = 0.75
	local aeLbl = Instance.new("TextLabel", autoExecBtn)
	aeLbl.Size = UDim2.new(1, -42, 1, 0); aeLbl.Position = UDim2.new(0, 8, 0, 0); aeLbl.BackgroundTransparency = 1
	aeLbl.Text = "Auto Execute"; aeLbl.TextColor3 = Theme.TextPrimary
	aeLbl.Font = Enum.Font.GothamBold; aeLbl.TextSize = 10; aeLbl.TextXAlignment = Enum.TextXAlignment.Left; aeLbl.ZIndex = 2
	local aeState = Instance.new("Frame", autoExecBtn)
	aeState.Size = UDim2.new(0, 30, 0, 14); aeState.Position = UDim2.new(1, -34, 0.5, -7); aeState.ZIndex = 2
	Instance.new("UICorner", aeState).CornerRadius = UDim.new(0, 6)
	local aeStateStroke = Instance.new("UIStroke", aeState)
	aeStateStroke.Transparency = 0.45
	aeStateStroke.Thickness = 0.75
	local aeStateTxt = Instance.new("TextLabel", aeState)
	aeStateTxt.Size = UDim2.new(1, 0, 1, 0); aeStateTxt.BackgroundTransparency = 1
	aeStateTxt.TextColor3 = _VH_RGB(255, 255, 255); aeStateTxt.Font = Enum.Font.GothamBold; aeStateTxt.TextSize = 8; aeStateTxt.TextXAlignment = Enum.TextXAlignment.Center; aeStateTxt.TextYAlignment = Enum.TextYAlignment.Center; aeStateTxt.ZIndex = 2
	local detailsBtn = Instance.new("TextButton", btmRow)
	detailsBtn.Size = UDim2.new(0, IsMobile and 88 or 98, 0, btnH)
	detailsBtn.BackgroundColor3 = Theme.BackgroundMain
	detailsBtn.Text = "View Details"
	detailsBtn.TextColor3 = Theme.TextPrimary
	detailsBtn.Font = Enum.Font.GothamBold
	detailsBtn.TextSize = 9
	detailsBtn.AutoButtonColor = false
	detailsBtn.LayoutOrder = 2
	detailsBtn.ZIndex = 2
	Instance.new("UICorner", detailsBtn).CornerRadius = UDim.new(0, 10)
	local detailsBtnStroke = Instance.new("UIStroke", detailsBtn)
	detailsBtnStroke.Color = Theme.Stroke
	detailsBtnStroke.Transparency = 0.45
	detailsBtnStroke.Thickness = 0.75
	local starBtn = Instance.new("TextButton", btmRow)
	starBtn.Size = UDim2.new(0, btnH, 0, btnH); starBtn.BackgroundTransparency = 1
	starBtn.Font = Enum.Font.GothamBold; starBtn.TextSize = 15; starBtn.LayoutOrder = 3; starBtn.ZIndex = 2
	local function FitCardButtons()
		local available = btmRow.AbsoluteSize.X
		if available <= 0 then return end
		local spacing = IsMobile and 6 or 8
		local autoWidth = IsMobile and 112 or 124
		local detailsWidth = IsMobile and 88 or 98
		local overflow = autoWidth + detailsWidth + btnH + spacing * 2 - available
		if overflow > 0 then
			local autoShrink = math.min(overflow, autoWidth - 104)
			autoWidth = autoWidth - autoShrink
			overflow = overflow - autoShrink
			if overflow > 0 then detailsWidth = math.max(62, detailsWidth - overflow) end
		end
		autoExecBtn.Size = UDim2.new(0, autoWidth, 0, btnH)
		detailsBtn.Size = UDim2.new(0, detailsWidth, 0, btnH)
	end
	RegEntryConn(btmRow:GetPropertyChangedSignal("AbsoluteSize"):Connect(FitCardButtons))
	FitCardButtons()
	ApplyInteractiveAnimations(card, tagConfig.CardColor, tagConfig.HoverColor, _VH_RGB(16, 17, 30), nil, nil, nil, entryConnections)
	ApplyInteractiveAnimations(autoExecBtn, Theme.BackgroundMain, Theme.BackgroundSecondary, _VH_RGB(9, 10, 18), autoExecStroke, autoExecStroke.Color, Theme.Accent, entryConnections)
	ApplyInteractiveAnimations(detailsBtn, Theme.BackgroundMain, Theme.BackgroundSecondary, _VH_RGB(9, 10, 18), detailsBtnStroke, detailsBtnStroke.Color, Theme.Accent, entryConnections)
	ApplyInteractiveAnimations(starBtn, nil, nil, nil, nil, nil, nil, entryConnections)
	local description = type(data.Description) == "string" and data.Description or ""
	local gameName = type(data.GameName) == "string" and data.GameName or (type(data.GameTitle) == "string" and data.GameTitle or (type(data.ExperienceName) == "string" and data.ExperienceName or (type(data.Game) == "string" and data.Game or (type(data.PlaceName) == "string" and data.PlaceName or ""))))
	local categorySearch = type(data.Category) == "string" and data.Category or ""
	local tagsSearch = type(data.Tags) == "table" and table.concat(data.Tags, " ") or (type(data.Tags) == "string" and data.Tags or "")
	local compatibleAtCreate = IsScriptCompatible(data)
	local scriptEntry = {
		Instance = card, SearchTitle = string.lower(exactName), SearchTitleNormalized = _VH_NormalizeSearchText(exactName),
		SearchGame = _VH_NormalizeSearchText(gameName), SearchDesc = _VH_NormalizeSearchText(description),
		SearchCategory = _VH_NormalizeSearchText(categorySearch), SearchTags = _VH_NormalizeSearchText(tagsSearch),
		Data = data,
		Id = scriptId, ExactName = exactName, PlaceId = tonumber(data.PlaceId) or 0, Compatible = compatibleAtCreate, Recommended = isRecommended, RecommendationReason = recommendationReason, RecommendationType = recommendationType, RecommendationScore = recommendationScore, RecommendationRank = 999, LastUpdated = data.LastUpdated, LastUpdatedNumber = GetSafeTimestamp(data.LastUpdated), TagType = tagType, TagPriority = tagConfig.Priority, OriginalIndex = originalIndex or (#RegisteredScripts + 1), EntryFingerprint = table.concat({ tostring(data.Id or StableScriptId(data) or ""), tostring(data.Name or ""), tostring(data.Description or ""), tostring(data.RawUrl or ""), tostring(data.ImageAssetId or ""), tostring(data.GameName or data.GameTitle or data.ExperienceName or data.Game or data.PlaceName or ""), tostring(NormalizeTagType(data.TagType)), tostring(GetSafeTimestamp(data.LastUpdated)), tostring(tonumber(data.PlaceId) or 0), tostring(data.Category or ""), tostring(data.Author or ""), _VH_RecommendationListFingerprint(data.Tags) }, "\31"), TimeLabel = dateLbl
	}
	local pressScale, pressDown, pressUp, releasePress
	local pressHeld, pressLocked, pressSeen, pressStamp, pressToken = false, false, false, 0, 0
	scriptEntry.Instance = shell
	scriptEntry.PendingImage = safeImageAssetId
	scriptEntry.ImageLabel = img
	scriptEntry.DisconnectConnections = function()
		if pressScale then
			pcall(function() pressDown:Cancel(); pressUp:Cancel(); pressDown:Destroy(); pressUp:Destroy() end)
			pressDown, pressUp, pressScale = nil, nil, nil
		end
		pressHeld = false
		if CardPressActive == releasePress then CardPressActive = nil end
		for i = #entryConnections, 1, -1 do
			local connection = entryConnections[i]
			if typeof(connection) == "RBXScriptConnection" and connection.Connected then pcall(function() connection:Disconnect() end) end
			entryConnections[i] = nil
		end
	end
	local innerActionTime = 0
	scriptEntry.UpdateUI = function()
		local isFav = SavedData.Favorites[scriptId]
		local compatible = IsScriptCompatible(data)
		if compatible then
			local _, migrated = _VH_GetSavedAutoExecute(data)
			if migrated then _VH_QueueConfigurationSave() end
		end
		local isON = compatible and _VH_IsAutoExecuteActive(scriptId)
		ApplyTagBorder(card, tagType, cardStroke)
		card.BackgroundColor3 = tagConfig.CardColor
		SyncBadges()
		scriptEntry.Compatible = compatible
		starBtn.Text = isFav and "★" or "☆"; starBtn.TextColor3 = isFav and _VH_RGB(250, 204, 21) or Theme.TextSecondary
		aeLbl.Text = compatible and "Auto Execute" or "Wrong Game"
		aeStateTxt.Text = compatible and (isON and "ON" or "OFF") or "X"
		if not compatible then
			aeState.Size = UDim2.new(0, 30, 0, 14)
			aeState.Position = UDim2.new(1, -34, 0.5, -7)
			aeState.BackgroundColor3 = Theme.Warning
			aeStateStroke.Color = Theme.Warning
			aeStateTxt.TextColor3 = _VH_RGB(12, 12, 20)
		elseif isON then
			aeState.Size = UDim2.new(0, 30, 0, 14)
			aeState.Position = UDim2.new(1, -34, 0.5, -7)
			aeState.BackgroundColor3 = Theme.Success
			aeStateStroke.Color = Theme.Success
			aeStateTxt.TextColor3 = _VH_RGB(255, 255, 255)
		else
			aeState.Size = UDim2.new(0, 30, 0, 14)
			aeState.Position = UDim2.new(1, -34, 0.5, -7)
			aeState.BackgroundColor3 = Theme.ToggleOff
			aeStateStroke.Color = Theme.ToggleOff
			aeStateTxt.TextColor3 = _VH_RGB(226, 230, 244)
		end
	end
	scriptEntry.SetRecommendation = function(enabled, reason, kind, score)
		local nextRecommended, nextReason = enabled == true, tostring(reason or "")
		local nextType, nextScore = tostring(kind or "OTHER"), tonumber(score) or 0
		if nextRecommended == isRecommended and nextReason == recommendationReason and nextType == recommendationType and nextScore == recommendationScore then return end
		isRecommended, recommendationReason, recommendationType, recommendationScore = nextRecommended, nextReason, nextType, nextScore
		scriptEntry.Recommended = isRecommended
		scriptEntry.RecommendationReason = recommendationReason
		scriptEntry.RecommendationType = recommendationType
		scriptEntry.RecommendationScore = recommendationScore
		if type(scriptEntry.UpdateUI) == "function" then scriptEntry.UpdateUI() end
	end
	scriptEntry.UpdateUI()
	local detailsBtnScale = Instance.new("UIScale", detailsBtn)
	detailsBtnScale.Scale = 1
	RegEntryConn(detailsBtn.Activated:Connect(_VH_CreateDebounce(0.1, function()
		if isDestroying then return end
		innerActionTime = tick()
		_VH_SafeTween(detailsBtnScale, TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Scale = 0.95})
		task.delay(0.07, function()
			if detailsBtnScale and detailsBtnScale.Parent and not isDestroying then
				_VH_SafeTween(detailsBtnScale, TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Scale = 1})
			end
		end)
		_VH_OpenScriptDetails(data, scriptEntry)
	end)))
	RegEntryConn(starBtn.Activated:Connect(_VH_CreateDebounce(0.1, function()
		if isDestroying then return end
		innerActionTime = tick()
		if SavedData.Favorites[scriptId] then
			SavedData.Favorites[scriptId] = nil; ShowNotification("Removed from favorites.", "Info")
		else
			SavedData.Favorites[scriptId] = true; ShowNotification("Added to favorites.", "Success")
		end
		_VH_ScheduleFavoriteRecommendationRefresh()
	end)))
	RegEntryConn(autoExecBtn.Activated:Connect(_VH_CreateDebounce(0.1, function()
		if isDestroying then return end
		innerActionTime = tick()
		if not IsScriptCompatible(data) then
			ShowNotification("This script is only compatible with its configured Roblox experience.", "Warning")
			return
		end
		local existingEntry = SavedData.AutoExecutes[scriptId]
		local previousEntry = _VH_IsAutoExecuteActive(scriptId) and existingEntry or nil
		if previousEntry then
			SavedData.AutoExecutes[scriptId] = nil
		else
			local catalogPlaceId = tonumber(data.PlaceId) or 0
			SavedData.AutoExecutes[scriptId] = {
				PlaceId = catalogPlaceId,
				GameId = 0,
				Name = exactName
			}
		end
		local saveOk, saveError = SaveConfiguration()
		if not saveOk then
			SavedData.AutoExecutes[scriptId] = previousEntry
			ShowNotification("Auto-execute setting could not be saved: " .. tostring(saveError), "Error")
		else
			ShowNotification(previousEntry and "Auto-execute disabled." or "Auto-execute enabled.", previousEntry and "Warning" or "Success")
		end
		RefreshAllCardStates()
		UpdateFilter()
	end)))
	local baseTransparency = card.BackgroundTransparency
	local function unlockShell()
		if not pressLocked then return end
		pressLocked = false
		shell.AutomaticSize = Enum.AutomaticSize.Y
		shell.Size = UDim2.new(1, 0, 0, 0)
		card.AnchorPoint = Vector2.new(0, 0)
		card.Position = UDim2.new(0, 0, 0, 0)
		card.BackgroundTransparency = baseTransparency
	end
	local function lockShell()
		if pressLocked then return true end
		local panelScale = PanelUIScale and PanelUIScale.Scale or 1
		if panelScale <= 0 then panelScale = 1 end
		local height = shell.AbsoluteSize.Y / panelScale
		if height <= 0 then return false end
		pressLocked = true
		shell.AutomaticSize = Enum.AutomaticSize.None
		shell.Size = UDim2.new(1, 0, 0, height)
		card.AnchorPoint = Vector2.new(0.5, 0.5)
		card.Position = UDim2.new(0.5, 0, 0.5, 0)
		return true
	end
	releasePress = function()
		if not pressHeld then return end
		pressHeld = false
		if CardPressActive == releasePress then CardPressActive = nil end
		local token = pressToken
		local function play()
			if token ~= pressToken or pressHeld or isDestroying or not pressUp then return end
			pressDown:Cancel()
			pressUp:Play()
		end
		local remaining = CARD_PRESS_MIN_HOLD - (os.clock() - pressStamp)
		if remaining > 0 then task.delay(remaining, play) else play() end
	end
	local function startPress()
		if isDestroying or not shell.Parent or not lockShell() then return end
		if CardPressActive and CardPressActive ~= releasePress then _VH_ReleaseActiveCardPress() end
		if not pressScale then
			pressScale = Instance.new("UIScale")
			pressScale.Scale = 1
			pressScale.Parent = card
			pressDown = TweenService:Create(pressScale, TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = CARD_PRESS_SCALE })
			pressUp = TweenService:Create(pressScale, TweenInfo.new(0.13, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 })
			RegEntryConn(pressScale:GetPropertyChangedSignal("Scale"):Connect(function()
				if not pressLocked then return end
				local depth = math.clamp((1 - pressScale.Scale) / (1 - CARD_PRESS_SCALE), 0, 1)
				card.BackgroundTransparency = baseTransparency + (1 - baseTransparency) * CARD_PRESS_FADE * depth
			end))
			RegEntryConn(pressUp.Completed:Connect(function(state)
				if state == Enum.PlaybackState.Completed and not pressHeld then unlockShell() end
			end))
		end
		pressToken = pressToken + 1
		pressStamp = os.clock()
		pressHeld = true
		CardPressActive = releasePress
		pressUp:Cancel()
		pressDown:Play()
		local token = pressToken
		task.delay(4, function()
			if token == pressToken and pressHeld then releasePress() end
		end)
	end
	RegEntryConn(card.MouseButton1Down:Connect(function()
		pressSeen = true
		startPress()
	end))
	RegEntryConn(card.MouseLeave:Connect(function()
		if pressHeld then releasePress() end
	end))
	RegEntryConn(card.Activated:Connect(function()
		if isDestroying then return end
		if pressSeen then pressSeen = false else startPress(); releasePress() end
		if tick() - innerActionTime < 0.2 then return end
		local function executeScript()
			if not IsScriptCompatible(data) then
				ShowNotification("This script is not compatible with this game.", "Warning")
				return
			end
			if type(CompileFunction) ~= "function" then
				ShowNotification("Execution unavailable: executor has no loadstring/load.", "Error")
				return
			end
			ShowNotification("Starting [" .. exactName .. "]...", "Execution")
			titleLbl.Text = "Running script..."; titleLbl.TextColor3 = Theme.Accent
			_VH_TrackTask(function()
				local raw, status = FetchWithRetry(type(data.RawUrl) == "string" and data.RawUrl or "", 2)
				if isDestroying then return end
				if not raw then
					ShowNotification("Could not download [" .. exactName .. "]" .. (status and " (" .. tostring(status) .. ")" or "") .. ".", "Error")
				elseif #string.gsub(raw, "%s+", "") == 0 then
					ShowNotification("Empty script source for [" .. exactName .. "].", "Error")
				else
					ExecuteSandboxed(raw, exactName, false, scriptId)
				end
				if titleLbl and titleLbl.Parent then
					titleLbl.Text = exactName; titleLbl.TextColor3 = Theme.TextPrimary
				end
			end, "script download")
		end
		if _VH_IsAutoExecuteActive(scriptId) then
			AttemptActionWithCooldown(executeScript)
		else
			OpenConfirmDialog(exactName, executeScript)
		end
	end))
	card.Parent = shell
	shell.Parent = renderParent

	if registerImmediately ~= false then table.insert(RegisteredScripts, scriptEntry) end
	return scriptEntry
end
_VH_RegConn(UserInputService.InputEnded:Connect(function(input)
	local inputType = input.UserInputType
	if inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch then _VH_ReleaseActiveCardPress() end
end))
_VH_RegConn(UserInputService.WindowFocusReleased:Connect(_VH_ReleaseActiveCardPress))
_VH_RegConn(ScriptsView:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
	_VH_ReleaseActiveCardPress()
	_VH_ScheduleImageLoad()
end))
_VH_RegConn(ScriptsView:GetPropertyChangedSignal("AbsoluteSize"):Connect(_VH_ScheduleImageLoad))
_VH_RegConn(ScriptsView:GetPropertyChangedSignal("Visible"):Connect(_VH_ScheduleImageLoad))
CATALOG_REFRESH_INTERVAL = 300
function GetActiveCatalogUrl(category)
	category = category or currentScriptCategory
	local url = category == "Utilities" and UTILITIES_CATALOG_URL or GAMES_CATALOG_URL
	if type(url) ~= "string" then return "" end
	return (string.gsub(url, "^%s*(.-)%s*$", "%1"))
end
function _VH_DeriveMirrorUrl(url)
	if type(url) ~= "string" then return nil end
	local user, repo, branch, path = string.match(url, "^https://raw%.githubusercontent%.com/([^/]+)/([^/]+)/refs/heads/([^/]+)/(.+)$")
	if not user then
		user, repo, branch, path = string.match(url, "^https://raw%.githubusercontent%.com/([^/]+)/([^/]+)/([^/]+)/(.+)$")
	end
	if not user then return nil end
	return string.format("https://cdn.jsdelivr.net/gh/%s/%s@%s/%s", user, repo, branch, path)
end
function _VH_GetCatalogSources(category, primaryUrl)
	local sources = { { Label = "primary", Url = primaryUrl, CacheBust = true, Timeout = category == "Utilities" and 5 or 6 } }
	local mirror = _VH_DeriveMirrorUrl(primaryUrl)
	if mirror then sources[2] = { Label = "mirror", Url = mirror, CacheBust = false, Timeout = 8 } end
	return sources
end
function _VH_FetchCatalogUrl(url, timeout, cacheBust)
	if type(url) ~= "string" or url == "" then return nil, nil, "no catalog URL" end
	local requestUrl = cacheBust and AddCacheBuster(url) or url
	return _VH_HttpGetWithTimeout(requestUrl, timeout or 8)
end
function _VH_ParseCatalog(raw)
	local result = { Entries = {}, Issues = {}, IssueCount = 0, Total = 0, Version = 0 }
	local function issue(message)
		result.IssueCount = result.IssueCount + 1
		if #result.Issues < CATALOG_ISSUE_LIMIT then result.Issues[#result.Issues + 1] = message end
	end
	if type(raw) ~= "string" then
		result.Error = "empty response"
		return result
	end
	if string.gsub(raw, "%s+", "") == "" then return result end
	local decodeOk, parsed = pcall(function() return HttpService:JSONDecode(raw) end)
	if not decodeOk or type(parsed) ~= "table" then
		result.Error = "invalid JSON"
		return result
	end
	local list = parsed
	if type(parsed.Scripts) == "table" then
		list = parsed.Scripts
		result.Version = tonumber(parsed.CatalogVersion) or 0
	elseif next(parsed) ~= nil and not _VH_IsArrayTable(parsed) then
		result.Error = "unrecognized catalog format"
		return result
	end
	if next(list) ~= nil and not _VH_IsArrayTable(list) then
		result.Error = "Scripts must be a list"
		return result
	end
	local count = 0
	for key in pairs(list) do
		if type(key) == "number" and key > count then count = key end
	end
	result.Total = count
	local seenIds = {}
	for index = 1, count do
		local entry = list[index]
		if type(entry) ~= "table" then
			issue("entry #" .. index .. " is not an object")
		else
			local name = type(entry.Name) == "string" and string.gsub(entry.Name, "^%s*(.-)%s*$", "%1") or ""
			local rawUrl = type(entry.RawUrl) == "string" and string.gsub(entry.RawUrl, "^%s*(.-)%s*$", "%1") or ""
			local label = name ~= "" and name or ("entry #" .. index)
			local id = StableScriptId(entry)
			local problem = nil
			if name == "" then problem = "missing Name"
			elseif rawUrl == "" then problem = "missing RawUrl"
			elseif not string.match(rawUrl, "^https?://") then problem = "RawUrl must start with http:// or https://"
			elseif entry.PlaceId ~= nil and tonumber(entry.PlaceId) == nil then problem = "PlaceId is not a number"
			elseif seenIds[id] then problem = "duplicate Id" end
			if problem then
				issue(label .. ": " .. problem)
			else
				seenIds[id] = true
				local image = entry.ImageAssetId
				if type(image) == "number" then image = "rbxassetid://" .. tostring(math.floor(image)) end
				if type(image) ~= "string" or image == "" then image = "rbxassetid://99657752206675" end
				local gameName = entry.GameName or entry.GameTitle or entry.ExperienceName or entry.Game or entry.PlaceName
				result.Entries[#result.Entries + 1] = {
					Id = id,
					Name = name,
					Description = type(entry.Description) == "string" and entry.Description or "No description provided.",
					RawUrl = rawUrl,
					ImageAssetId = image,
					TagType = NormalizeTagType(entry.TagType),
					LastUpdated = GetSafeTimestamp(entry.LastUpdated),
					PlaceId = tonumber(entry.PlaceId) or 0,
					Category = type(entry.Category) == "string" and entry.Category or "",
					Author = type(entry.Author) == "string" and entry.Author or "",
					Tags = _VH_NormalizeRecommendationList(entry.Tags),
					GameName = type(gameName) == "string" and gameName or nil
				}
			end
		end
	end
	return result
end
function _VH_ReadCatalogCache(category)
	local file = CATALOG_CACHE_FILES[category]
	if not file or type(read_file) ~= "function" then return nil end
	if type(is_file) == "function" then
		local ok, exists = pcall(is_file, file)
		if ok and exists ~= true then return nil end
	end
	local ok, raw = pcall(read_file, file)
	if ok and type(raw) == "string" and raw ~= "" then return raw end
	return nil
end
function _VH_WriteCatalogCache(category, raw)
	local file = CATALOG_CACHE_FILES[category]
	if not file or type(write_file) ~= "function" or type(raw) ~= "string" then return false end
	local ok, result = pcall(write_file, file, raw)
	return ok and result ~= false
end
function _VH_RecordCatalogDiagnostics(category, parsed, source, startedAt)
	CatalogDiagnostics[category] = {
		Source = source, Entries = #parsed.Entries, Listed = parsed.Total, Skipped = parsed.IssueCount,
		Issues = parsed.Issues, At = os.time(), Seconds = os.clock() - startedAt
	}
end
function _VH_RecordCatalogFailure(category, reason, startedAt)
	local record = CatalogDiagnostics[category] or { Source = "none", Entries = 0, Listed = 0, Skipped = 0, Issues = {} }
	record.Error = tostring(reason)
	record.ErrorAt = os.time()
	record.Seconds = os.clock() - startedAt
	CatalogDiagnostics[category] = record
end
function _VH_BuildDiagnosticsReport()
	_VH_UpdatePerformanceDiagnostics(PerformanceDiagnostics.FPS, PerformanceDiagnostics.Ping)
	local lines = {}
	local executorName = _VH_GetExecutorName()
	lines[#lines + 1] = "Velox Hub v" .. HubVersion .. " | config v" .. CONFIG_VERSION .. " | " .. tostring(executorName)
	lines[#lines + 1] = "PlaceId " .. tostring(PlaceId) .. " | GameId " .. tostring(GameId) .. " | Mobile " .. tostring(IsMobile) .. " | " .. tostring(CurrentLanguage) .. " | UI scale " .. tostring(SavedData.Settings.UIScale)
	local favorites, autos = 0, 0
	for _ in pairs(SavedData.Favorites) do favorites = favorites + 1 end
	for _ in pairs(SavedData.AutoExecutes) do autos = autos + 1 end
	lines[#lines + 1] = "Config loaded: " .. tostring(ConfigurationLoaded) .. (ConfigurationLoadError and (" (" .. ConfigurationLoadError .. ")") or "") .. " | favorites " .. favorites .. " | auto-execute " .. autos
	local perf = PerformanceDiagnostics or {}
	local network = NetworkDiagnostics or {}
	lines[#lines + 1] = string.format("Performance: FPS %s | min FPS %s | Ping %sms | tracked tasks %s | connections %s | catalog cards %s", tostring(perf.FPS or "--"), tostring(perf.MinFPS or "--"), tostring(perf.Ping or "--"), tostring(_VH_CountTrackedTasks()), tostring(#VeloxConnections), tostring(#RegisteredScripts))
	lines[#lines + 1] = "Memory: " .. (type(perf.MemoryMB) == "number" and string.format("%.1f MB total", perf.MemoryMB) or "total memory unavailable") .. " | " .. (type(perf.LuaHeapKB) == "number" and string.format("%.0f KB Lua heap", perf.LuaHeapKB) or "Lua heap unavailable")
	lines[#lines + 1] = string.format("Network: %s requests | %s failed | %s timed out | %s retries | %s rejected | active %s | last request %.2fs", tostring(network.Total or 0), tostring(network.Failed or 0), tostring(network.Timeouts or 0), tostring(network.Retries or 0), tostring(network.Rejected or 0), tostring(NetworkRequestActive or 0), tonumber(network.LastRequestSeconds) or 0)
	lines[#lines + 1] = string.format("Last catalog render: %.2fs | %s cards created | %s entries processed", tonumber(perf.LastRenderSeconds) or 0, tostring(perf.LastRenderCreated or 0), tostring(perf.LastRenderProcessed or 0))
	for _, category in ipairs({ "Games", "Utilities" }) do
		local record = CatalogDiagnostics[category]
		local state = CategoryCatalogStates[category]
		local shown = state and type(state.Entries) == "table" and #state.Entries or 0
		if record then
			lines[#lines + 1] = string.format("%s: source %s | %d shown of %d listed | %d skipped | %.1fs%s", category, tostring(record.Source), shown, record.Listed or 0, record.Skipped or 0, record.Seconds or 0, record.Error and (" | last error: " .. record.Error) or "")
			for _, text in ipairs(record.Issues or {}) do lines[#lines + 1] = "  - " .. text end
		else
			lines[#lines + 1] = category .. ": not loaded yet"
		end
	end
	if #VeloxLogBuffer > 0 then
		lines[#lines + 1] = "Recent log:"
		for _, line in ipairs(VeloxLogBuffer) do lines[#lines + 1] = line end
	end
	return table.concat(lines, "\n")
end
dbRefreshing = false
CatalogBatchRefreshing = false
CatalogBatchGeneration = 0
CatalogRefreshQueued = false
CatalogRefreshQueueScheduled = false
CatalogRefreshQueuedCategory = nil
LastCatalogFingerprint = nil
CatalogRefreshResults = { Games = nil, Utilities = nil }
function GetCategoryCatalogState(category)
	category = category or currentScriptCategory or "Games"
	local state = CategoryCatalogStates[category]
	if not state then
		state = { Entries = {}, ByKey = {}, Fingerprint = nil, LastRefreshAt = 0, Loaded = false }
		CategoryCatalogStates[category] = state
	end
	return state
end
function SaveActiveCatalogState()
	local state = GetCategoryCatalogState(currentScriptCategory)
	state.Entries = RegisteredScripts
	state.ByKey = RegisteredScripts.__ByKey or {}
	state.Fingerprint = LastCatalogFingerprint
	state.LastRefreshAt = LastCatalogRefreshAt
	state.Loaded = state.Loaded or LastCatalogFingerprint ~= nil or #RegisteredScripts > 0
end
function BuildCatalogFingerprint(entries)
	local parts = {}
	for index, entry in ipairs(entries) do
		if type(entry) == "table" then
			parts[#parts + 1] = table.concat({
				tostring(entry.Id or StableScriptId(entry) or ""), tostring(entry.Name or ""), tostring(entry.Description or ""), tostring(entry.RawUrl or ""),
				tostring(entry.ImageAssetId or ""), tostring(entry.GameName or ""), tostring(NormalizeTagType(entry.TagType)),
				tostring(GetSafeTimestamp(entry.LastUpdated)), tostring(tonumber(entry.PlaceId) or 0),
				tostring(entry.Category or ""), tostring(entry.Author or ""), _VH_RecommendationListFingerprint(entry.Tags), tostring(index)
			}, "\31")
		end
	end
	return table.concat(parts, "\30")
end
function ClearCatalogCardsForRefresh()

	filterVersion = filterVersion + 1
	for _, entry in ipairs(RegisteredScripts) do
		if entry and entry.Instance and entry.Instance.Parent then
			entry.Instance.Visible = false
		end
	end
	HideScriptEmptyState()
	EmptyStateMessage.Text = ""
	if RecommendationPanel then RecommendationPanel.Visible = false end
	ScriptsView.CanvasPosition = Vector2.new(0, 0)
end
function RestoreCatalogCardsAfterRefreshFailure()
	for _, entry in ipairs(RegisteredScripts) do
		if entry and entry.Instance and entry.Instance.Parent then
			entry.Instance.Visible = true
		end
	end
	UpdateFilter()
end
function _VH_ScheduleQueuedCatalogRefresh()
	if CatalogRefreshQueueScheduled or isDestroying then return end
	local queuedCategory = CatalogRefreshQueuedCategory or currentScriptCategory or "Games"
	local queuedState = GetCategoryCatalogState(queuedCategory)
	local queuedLastAt = queuedState.LastRefreshAt or 0
	CatalogRefreshQueueScheduled = true
	task.delay(math.max(0, 5 - (os.clock() - queuedLastAt)), function()
		CatalogRefreshQueueScheduled = false
		if isDestroying or dbRefreshing or not CatalogRefreshQueued then return end
		local queuedForce = PendingTasks.__CatalogRefreshForce == true
		local queuedAuto = PendingTasks.__CatalogRefreshAuto == true
		local targetCategory = CatalogRefreshQueuedCategory or currentScriptCategory or "Games"
		CatalogRefreshQueued = false
		CatalogRefreshQueuedCategory = nil
		PendingTasks.__CatalogRefreshForce = false
		PendingTasks.__CatalogRefreshAuto = false
		PendingTasks.__LoadCatalog(queuedForce, queuedAuto, targetCategory)
	end)
end
PendingTasks.__LoadCatalog = function(force, isAutoRefresh, expectedCategory)
	if isDestroying then return false end
	local refreshCategory = expectedCategory or currentScriptCategory
	CatalogRefreshResults[refreshCategory] = nil
	if dbRefreshing then
		CatalogRefreshQueued = true
		CatalogRefreshQueuedCategory = expectedCategory or currentScriptCategory
		PendingTasks.__CatalogRefreshForce = PendingTasks.__CatalogRefreshForce or force == true
		PendingTasks.__CatalogRefreshAuto = PendingTasks.__CatalogRefreshAuto or isAutoRefresh == true
		return false
	end
	local now = os.clock()
	local refreshState = GetCategoryCatalogState(refreshCategory)
	local refreshLastAt = refreshState.LastRefreshAt or 0
	if not force and now - refreshLastAt < 5 then
		CatalogRefreshQueued = true
		CatalogRefreshQueuedCategory = expectedCategory or refreshCategory
		PendingTasks.__CatalogRefreshForce = PendingTasks.__CatalogRefreshForce or force == true
		PendingTasks.__CatalogRefreshAuto = PendingTasks.__CatalogRefreshAuto or isAutoRefresh == true
		_VH_ScheduleQueuedCatalogRefresh()
		return false
	end
	LastCatalogRefreshAt = now
	dbRefreshing = true
	CatalogGeneration = CatalogGeneration + 1
	local generation = CatalogGeneration
	local savedScroll = ScriptsView.CanvasPosition
	if force == true then
		ClearCatalogCardsForRefresh()
	end
	SetHubStatus("Connecting...", Theme.Warning, refreshCategory)
	local function FinishRefresh()
		if generation ~= CatalogGeneration then return end
		dbRefreshing = false
		local finishedAt = os.clock()
		local finishedState = GetCategoryCatalogState(refreshCategory)
		if not isAutoRefresh then finishedState.LastRefreshAt = finishedAt end
		if refreshCategory == currentScriptCategory and not isAutoRefresh then
			LastCatalogRefreshAt = finishedAt
		end
		if CatalogRefreshQueued and not isDestroying then
			_VH_ScheduleQueuedCatalogRefresh()
		end
	end
	activeBuildFolder = nil
	activeNewEntries = {}
	_VH_TrackTask(function()
		local taskOk
		local raw, catalogStatus, catalogFetchError, fingerprint
		local catalogVersion, validEntries, parsedCatalog, sourceLabel, acceptedRaw, loadStartedAt
		local previousByKey, nextByKey, nextEntries, nextKeys, replacedEntries
		local key, entryFingerprint, existing, entry
		local autoQueue, autoConfigMigrated
		taskOk = xpcall(function()
			local catalogUrl = GetActiveCatalogUrl(refreshCategory)
			if catalogUrl == "" then
				CatalogRefreshResults[refreshCategory] = "skipped"
				ClearCatalogCardsForRefresh()
				SetHubStatus("Empty", Theme.Info, refreshCategory)
				SetScriptEmptyState("blank", refreshCategory)
				FinishRefresh()
				return
			end
			loadStartedAt = os.clock()
			local failureKind, failureNote, primaryStatus, primaryError
			for sourceIndex, source in ipairs(_VH_GetCatalogSources(refreshCategory, catalogUrl)) do
				raw, catalogStatus, catalogFetchError = _VH_FetchCatalogUrl(source.Url, source.Timeout, source.CacheBust)
				if not _VH_IsTaskCurrent(generation) then return end
				if sourceIndex == 1 then primaryStatus, primaryError = catalogStatus, catalogFetchError end
				local reason
				if raw then
					local candidate = _VH_ParseCatalog(raw)
					reason = candidate.Error
					if not reason and candidate.Total > 0 and #candidate.Entries == 0 then reason = "no usable entries" end
					if not reason then
						parsedCatalog, sourceLabel, acceptedRaw = candidate, source.Label, raw
						break
					end
					failureKind = "data"
				else
					reason = catalogStatus and ("HTTP " .. tostring(catalogStatus)) or tostring(catalogFetchError or "request failed")
				end
				failureNote = failureNote or (source.Label .. " source: " .. reason)
				_VH_Log("warn", refreshCategory .. " catalog " .. source.Label .. " source failed: " .. reason)
			end
			raw = nil
			if not parsedCatalog and not refreshState.Loaded then
				local cachedRaw = _VH_ReadCatalogCache(refreshCategory)
				if cachedRaw then
					local candidate = _VH_ParseCatalog(cachedRaw)
					if not candidate.Error and #candidate.Entries > 0 then
						parsedCatalog, sourceLabel = candidate, "cache"
						_VH_Log("warn", refreshCategory .. " catalog loaded from the saved copy")
					end
				end
			end
			if not parsedCatalog then
				CatalogRefreshResults[refreshCategory] = false
				RestoreCatalogCardsAfterRefreshFailure()
				_VH_RecordCatalogFailure(refreshCategory, failureNote or "request failed", loadStartedAt)
				local hasCards = #RegisteredScripts > 0
				if not hasCards then
					local reason = failureKind == "data" and (failureNote or "invalid data") or (tonumber(primaryStatus) and ("HTTP " .. tostring(primaryStatus)) or tostring(primaryError or "request failed"))
					SetScriptEmptyState("error", refreshCategory, failureKind == "data" and ("The catalog data could not be read: " .. reason) or ("Unable to load the catalog: " .. reason))
				end
				if failureKind == "data" then
					SetHubStatus("Data Error", Theme.Error, refreshCategory)
				else
					SetHubStatus(tonumber(primaryStatus) and ("HTTP " .. tostring(primaryStatus)) or "Offline", Theme.Error, refreshCategory)
				end
				if not isAutoRefresh or not hasCards then
					ShowNotification(failureKind == "data" and (refreshCategory .. " catalog data could not be read.") or (refreshCategory .. " catalog: could not connect to the server."), "Error")
				end
				FinishRefresh()
				return
			end
			catalogVersion = parsedCatalog.Version
			validEntries = parsedCatalog.Entries
			local savedEntriesMigrated = MigrateSavedEntries(validEntries)
			if savedEntriesMigrated and ConfigurationLoaded then SaveConfiguration() end
			fingerprint = BuildCatalogFingerprint(validEntries) .. "\30" .. tostring(catalogVersion)
			_VH_RecordCatalogDiagnostics(refreshCategory, parsedCatalog, sourceLabel, loadStartedAt)
			if sourceLabel ~= "cache" and acceptedRaw and #validEntries > 0 and fingerprint ~= refreshState.CachedFingerprint then
				if _VH_WriteCatalogCache(refreshCategory, acceptedRaw) then refreshState.CachedFingerprint = fingerprint end
			end
			acceptedRaw = nil
			if fingerprint == LastCatalogFingerprint and force ~= true then
				CatalogRefreshResults[refreshCategory] = true
				for _, existingEntry in ipairs(RegisteredScripts) do
					if existingEntry and existingEntry.Instance and existingEntry.Instance.Parent then existingEntry.Instance.Visible = true end
				end
				_VH_RefreshRecommendations()
				RefreshAllCardStates()
				if #RegisteredScripts == 0 then
					SetHubStatus("Empty", Theme.Info, refreshCategory)
					SetScriptEmptyState("blank", refreshCategory)
				else
					SetHubStatus("Online", Theme.Success, refreshCategory)
					HideScriptEmptyState()
				end
				if not isAutoRefresh and not CatalogBatchRefreshing then
					ShowNotification(refreshCategory .. " catalog is already up to date.", "Info")
				end
				FinishRefresh()
				return
			end
			previousByKey = RegisteredScripts.__ByKey or {}
			nextByKey = {}
			nextEntries = {}
			nextKeys = {}
			replacedEntries = {}
			table.clear(activeNewEntries)
			local cardFailures = 0
			local renderStartedAt = os.clock()
			local processedEntries = 0
			activeBuildFolder = Instance.new("Folder")
			activeBuildFolder.Name = "__VeloxCatalogBuild"
			activeBuildFolder.Parent = ScriptsView
			local function BuildEntryFingerprint(data)
				return table.concat({ tostring(data.Id or StableScriptId(data) or ""), tostring(data.Name or ""), tostring(data.Description or ""), tostring(data.RawUrl or ""), tostring(data.ImageAssetId or ""), tostring(data.GameName or ""), tostring(NormalizeTagType(data.TagType)), tostring(GetSafeTimestamp(data.LastUpdated)), tostring(tonumber(data.PlaceId) or 0), tostring(data.Category or ""), tostring(data.Author or ""), _VH_RecommendationListFingerprint(data.Tags) }, "\31")
			end
			local function DestroyEntry(entry)
				if not entry or not entry.Instance then return end
				if entry.DisconnectConnections then pcall(entry.DisconnectConnections) end
				if entry.Instance.Parent then pcall(function() entry.Instance:Destroy() end) end
			end
			local function CleanupNewEntries()
				for _, entry in ipairs(activeNewEntries) do DestroyEntry(entry) end
				if activeBuildFolder and activeBuildFolder.Parent then activeBuildFolder:Destroy() end
				activeBuildFolder = nil
				table.clear(activeNewEntries)
				RestoreCatalogCardsAfterRefreshFailure()
			end
			for index, scriptData in ipairs(validEntries) do
				if not _VH_IsTaskCurrent(generation) then CleanupNewEntries(); FinishRefresh(); return end
				processedEntries = processedEntries + 1
				key = tostring(scriptData.Id or StableScriptId(scriptData) or scriptData.Name or "")
				entryFingerprint = BuildEntryFingerprint(scriptData)
				existing = previousByKey[key]
				entry = nil
				if existing and existing.EntryFingerprint == entryFingerprint and existing.Instance and existing.Instance.Parent then
					entry = existing
					entry.OriginalIndex = index
				else
					if existing then replacedEntries[#replacedEntries + 1] = existing end
					local cardOk, builtEntry = pcall(CreateScriptCard, scriptData, activeBuildFolder, false, index)
					if cardOk and type(builtEntry) == "table" and builtEntry.Instance then
						entry = builtEntry
						entry.Instance.Visible = false
						entry.EntryFingerprint = entryFingerprint
						entry.OriginalIndex = index
						activeNewEntries[#activeNewEntries + 1] = entry
					else
						cardFailures = cardFailures + 1
						_VH_Log("error", "card for " .. tostring(scriptData.Name) .. " could not be built: " .. tostring(builtEntry))
						if existing then replacedEntries[#replacedEntries] = nil; entry = existing end
					end
				end
				if processedEntries % CARD_BUILD_CHUNK == 0 then task.wait() end
				if entry then
					nextEntries[#nextEntries + 1] = entry
					nextByKey[key] = entry
					nextKeys[key] = true
				end
			end
			PerformanceDiagnostics.LastRenderSeconds = os.clock() - renderStartedAt
			PerformanceDiagnostics.LastRenderCreated = #activeNewEntries
			PerformanceDiagnostics.LastRenderProcessed = processedEntries
			PerformanceDiagnostics.LastRenderAt = os.time()
			if not _VH_IsTaskCurrent(generation) then CleanupNewEntries(); FinishRefresh(); return end
			for key, oldEntry in pairs(previousByKey) do
				if not nextKeys[key] then DestroyEntry(oldEntry) end
			end
			for _, entry in ipairs(replacedEntries) do DestroyEntry(entry) end
			for _, entry in ipairs(nextEntries) do
				if entry.Instance and entry.Instance.Parent ~= ScriptsView then entry.Instance.Parent = ScriptsView end
				entry.Instance.LayoutOrder = entry.OriginalIndex
				entry.Instance.Visible = true
			end
			if activeBuildFolder and activeBuildFolder.Parent then activeBuildFolder:Destroy() end
			activeBuildFolder = nil
			table.clear(activeNewEntries)
			CatalogRefreshResults[refreshCategory] = sourceLabel ~= "cache"
			local activeState = GetCategoryCatalogState(refreshCategory)
			activeState.Source = sourceLabel
			if sourceLabel == "cache" then activeState.CachedFingerprint = fingerprint end
			activeState.Entries = nextEntries
			activeState.Entries.__ByKey = nextByKey
			activeState.ByKey = nextByKey
			activeState.Fingerprint = fingerprint
			activeState.Loaded = true
			if refreshCategory == currentScriptCategory then
				RegisteredScripts = nextEntries
				RegisteredScripts.__ByKey = nextByKey
				LastCatalogFingerprint = fingerprint
				if refreshCategory == "Games" then
					_VH_RefreshRecommendations()
				elseif RecommendationPanel then
					RecommendationPanel.Visible = false
				end
				RefreshAllCardStates()
				UpdateFilter()
			end
			task.defer(function()
				if _VH_IsTaskCurrent(generation) and ScriptsView and ScriptsView.Parent then ScriptsView.CanvasPosition = savedScroll end
			end)
			local categoryState = GetCategoryCatalogState(refreshCategory)
			if not isAutoRefresh and not categoryState.AutoExecuteProcessed then
				categoryState.AutoExecuteProcessed = true
				autoQueue = {}
				autoConfigMigrated = false
				if ConfigurationLoaded then
					for _, scriptData in ipairs(validEntries) do
						local auto, migrated = _VH_GetSavedAutoExecute(scriptData)
						if migrated then autoConfigMigrated = true end
						if type(auto) == "table" and _VH_AutoExecuteGameMatches(auto) and IsScriptCompatible(scriptData) then
							autoQueue[#autoQueue + 1] = scriptData
						end
					end
					if autoConfigMigrated then
						local migrationSaved = SaveConfiguration()
						if not migrationSaved then
							ShowNotification("Auto-execute migration could not be persisted; the current session can still use the saved entry.", "Warning")
						end
					end
				end
				if #autoQueue > 0 then
					_VH_TrackTask(function()
						if type(CompileFunction) ~= "function" then ShowNotification("Auto-execute skipped: executor lacks loadstring/load support.", "Error"); return end
						local startedList, failList = {}, {}
						for _, scriptData in ipairs(autoQueue) do
							if not _VH_IsTaskCurrent(generation) then return end
							local scrRaw = FetchWithRetry(scriptData.RawUrl, 2)
							if not _VH_IsTaskCurrent(generation) then return end
							if scrRaw and #string.gsub(scrRaw, "%s+", "") > 0 then
								if ExecuteSandboxed(scrRaw, scriptData.Name, true, StableScriptId(scriptData)) then startedList[#startedList + 1] = scriptData.Name else failList[#failList + 1] = scriptData.Name end
							else
								failList[#failList + 1] = scriptData.Name
							end
							task.wait(0.3)
						end
						if #startedList > 0 and #failList == 0 then
							ShowNotification("Auto-started " .. #startedList .. " script" .. (#startedList == 1 and "" or "s") .. ".", "Success")
						elseif #startedList > 0 then
							ShowNotification("Auto-started " .. #startedList .. "; " .. #failList .. " failed to start.", "Warning")
						elseif #failList > 0 then
							ShowNotification("Auto-execute: " .. #failList .. " script" .. (#failList == 1 and "" or "s") .. " failed to start.", "Warning")
						end
					end)
				end
			end
			if refreshCategory == currentScriptCategory then
				if #RegisteredScripts == 0 then
					SetHubStatus("Empty", Theme.Info, refreshCategory)
					SetScriptEmptyState("blank", refreshCategory)
				elseif sourceLabel == "cache" then
					SetHubStatus("Cached", Theme.Warning, refreshCategory)
					HideScriptEmptyState()
				else
					SetHubStatus("Online", Theme.Success, refreshCategory)
					HideScriptEmptyState()
				end
			end
			if sourceLabel == "cache" then
				ShowNotification(refreshCategory .. " catalog loaded from your saved copy (offline).", "Warning")
			elseif sourceLabel == "mirror" then
				ShowNotification(refreshCategory .. " catalog loaded from the backup mirror.", "Info")
			end
			local skippedCount = parsedCatalog.IssueCount + cardFailures
			if skippedCount > 0 then
				ShowNotification(refreshCategory .. " catalog: " .. skippedCount .. (skippedCount == 1 and " entry was" or " entries were") .. " skipped. Copy Diagnostics in Settings lists them.", "Warning")
			end
			if not CatalogBatchRefreshing and sourceLabel == "primary" then
				if isAutoRefresh then
					ShowNotification(refreshCategory .. " catalog updated.", "Success")
				elseif force == true then
					ShowNotification("Successfully refreshed " .. refreshCategory .. " catalog.", "Success")
				else
					ShowNotification(refreshCategory .. " catalog loaded successfully!", "Success")
				end
			end
		end, function(err)
			local trace = type(debug) == "table" and type(debug.traceback) == "function" and debug.traceback() or ""
			_VH_Log("error", refreshCategory .. " catalog refresh error: " .. tostring(err) .. (trace ~= "" and ("\n" .. string.sub(trace, 1, 500)) or ""))
			return tostring(err)
		end)
		if not taskOk then
			CatalogRefreshResults[refreshCategory] = false
			if activeBuildFolder and activeBuildFolder.Parent then activeBuildFolder:Destroy() end
			activeBuildFolder = nil
			table.clear(activeNewEntries)
			RestoreCatalogCardsAfterRefreshFailure()
		end
		if not taskOk and not isDestroying and generation == CatalogGeneration then
			CatalogRefreshResults[refreshCategory] = false
			SetHubStatus("Catalog Error", Theme.Error, refreshCategory)
			ShowNotification(refreshCategory .. " catalog refresh failed safely.", "Error")
		end
		FinishRefresh()
	end)
	return true
end

local function _VH_LoadRuntimeCategoryState(category)
	local state = GetCategoryCatalogState(category)
	RegisteredScripts = state.Entries or {}
	RegisteredScripts.__ByKey = state.ByKey or {}
	LastCatalogFingerprint = state.Fingerprint
	LastCatalogRefreshAt = state.LastRefreshAt or 0
	return state
end

local function _VH_HideCategoryEntries(entries)
	if type(entries) ~= "table" then return end
	for _, entry in ipairs(entries) do
		if entry and entry.Instance and entry.Instance.Parent then
			entry.Instance.Visible = false
		end
	end
end

local function _VH_RestoreSelectedCategoryState(category)
	currentScriptCategory = category
	local state = _VH_LoadRuntimeCategoryState(category)
	UpdateScriptCategoryButtons()
	for name, categoryState in pairs(CategoryCatalogStates) do
		if name ~= category then
			_VH_HideCategoryEntries(categoryState.Entries)
		end
	end
	for _, entry in ipairs(RegisteredScripts) do
		if entry and entry.Instance and entry.Instance.Parent then
			entry.Instance.Visible = true
		end
	end
	local savedCatalogStatus = CatalogStatusByCategory[category]
	local statusKey = savedCatalogStatus and savedCatalogStatus.Key or ""
	local hasConnectionError = statusKey == "Offline" or statusKey == "Data Error" or statusKey == "Catalog Error" or string.sub(statusKey, 1, 5) == "HTTP "
	if GetActiveCatalogUrl() == "" then
		SetHubStatus("Empty", Theme.Info, category)
		SetScriptEmptyState("blank", category)
	elseif hasConnectionError then
		_VH_ApplyCatalogStatus(category)
		if #RegisteredScripts == 0 then SetScriptEmptyState("error", category) else HideScriptEmptyState() end
	elseif state.Loaded and #RegisteredScripts == 0 then
		SetHubStatus("Empty", Theme.Info, category)
		SetScriptEmptyState("blank", category)
	elseif savedCatalogStatus then
		_VH_ApplyCatalogStatus(category)
		HideScriptEmptyState()
	elseif state.Loaded then
		SetHubStatus("Online", Theme.Success, category)
		HideScriptEmptyState()
	else
		_VH_ApplyCatalogStatus(category, "Connecting...", Theme.Warning)
	end
	UpdateFilter()
	RefreshAllCardStates()
	if category == "Games" then
		_VH_RefreshRecommendations()
	elseif RecommendationPanel then
		RecommendationPanel.Visible = false
	end
end

function RefreshAllCatalogs(force, isAutoRefresh, refreshSelection)
	if isDestroying or CatalogBatchRefreshing then return false end
	if dbRefreshing then return false end
	CatalogBatchRefreshing = true
	CatalogBatchGeneration = CatalogBatchGeneration + 1
	local batchGeneration = CatalogBatchGeneration
	local originalCategory = currentScriptCategory or "Games"
	SaveActiveCatalogState()
	CatalogRefreshQueued = false
	CatalogRefreshQueueScheduled = false
	CatalogRefreshQueuedCategory = nil
		PendingTasks.__CatalogRefreshForce = false
	PendingTasks.__CatalogRefreshAuto = false
	for _, state in pairs(CategoryCatalogStates) do
		_VH_HideCategoryEntries(state.Entries)
	end
	_VH_TrackTask(function()
		local completed = 0
		local successful = 0
		local skipped = 0
		local categories = refreshSelection == "Games" and { "Games" } or (refreshSelection == "Utilities" and { "Utilities" } or { "Games", "Utilities" })
		for _, category in ipairs(categories) do
			if isDestroying or batchGeneration ~= CatalogBatchGeneration then break end
			local url = category == "Utilities" and UTILITIES_CATALOG_URL or GAMES_CATALOG_URL
			url = type(url) == "string" and string.gsub(url, "^%s*(.-)%s*$", "%1") or ""
			if url ~= "" then
				currentScriptCategory = category
				local state = _VH_LoadRuntimeCategoryState(category)
				_VH_HideCategoryEntries(state.Entries)
				if PendingTasks.__LoadCatalog(force == true, isAutoRefresh == true, category) then
					completed = completed + 1
					while not isDestroying and dbRefreshing do
						task.wait(0.1)
					end
					if CatalogRefreshResults[category] == true then
						successful = successful + 1
					end
				end
			else
				skipped = skipped + 1
			end
			_VH_HideCategoryEntries((GetCategoryCatalogState(category)).Entries)
		end
		if not isDestroying and batchGeneration == CatalogBatchGeneration then
			_VH_RestoreSelectedCategoryState(originalCategory)
			CatalogBatchRefreshing = false
			if not isAutoRefresh then
				if completed > 0 and successful == completed and skipped == 0 then
					if refreshSelection == "Games" or refreshSelection == "Utilities" then
						ShowNotification(refreshSelection .. " catalog refreshed.", "Success")
					else
						ShowNotification("Games and Utilities catalogs refreshed.", "Success")
					end
				elseif completed > 0 or skipped > 0 then
					ShowNotification("Catalog refresh finished with some errors or skipped catalogs.", "Warning")
				else
					ShowNotification("No catalog URLs are configured.", "Info")
				end
			end
		end
	end)
	return true
end

_VH_TrackTask(function()
	task.defer(function()
		if not isDestroying then
			RefreshAllCatalogs(false, false)
		end
	end)
end)

_VH_TrackTask(function()
	local nextAutoRefreshAt = os.clock() + CATALOG_REFRESH_INTERVAL
	while not isDestroying do
		local waitTime = nextAutoRefreshAt - os.clock()
		if waitTime > 0 then
			task.wait(math.min(waitTime, 10))
		else
			if not isDestroying and not CatalogBatchRefreshing and not dbRefreshing then
				RefreshAllCatalogs(false, true)
			end
			nextAutoRefreshAt = os.clock() + CATALOG_REFRESH_INTERVAL
			task.wait(0.5)
		end
	end
end)
_VH_TrackTask(function()
	while not isDestroying do
		task.wait(60)
		if isDestroying then break end
		for _, scrData in ipairs(RegisteredScripts) do
			if scrData.TimeLabel and scrData.TimeLabel.Parent then
				scrData.TimeLabel.Text = FormatLastUpdatedLabel(scrData.LastUpdatedNumber)
			end
		end
	end
end)
function CreateSettingsGroup(titleText, parentView, order)
	local container = Instance.new("Frame", parentView)
	container.Size = UDim2.new(1, 0, 0, 0)
	container.AutomaticSize = Enum.AutomaticSize.Y
	container.BackgroundTransparency = 1
	container.LayoutOrder = order
	local groupLayout = Instance.new("UIListLayout", container)
	groupLayout.SortOrder = Enum.SortOrder.LayoutOrder
	groupLayout.Padding = UDim.new(0, 8)
	local header = Instance.new("Frame", container)
	header.Size = UDim2.new(1, 0, 0, 18)
	header.BackgroundTransparency = 1
	header.LayoutOrder = 1
	local headerBar = Instance.new("Frame", header)
	headerBar.Size = UDim2.new(0, 3, 0, 12)
	headerBar.Position = UDim2.new(0, 3, 0.5, -6)
	headerBar.BackgroundColor3 = Theme.Accent
	headerBar.BorderSizePixel = 0
	Instance.new("UICorner", headerBar).CornerRadius = UDim.new(1, 0)
	local headerLabel = Instance.new("TextLabel", header)
	headerLabel.Size = UDim2.new(1, -16, 1, 0)
	headerLabel.Position = UDim2.new(0, 14, 0, 0)
	headerLabel.BackgroundTransparency = 1
	headerLabel.Text = string.upper(L(titleText))
	headerLabel:SetAttribute("VeloxTranslationKey", titleText)
	headerLabel.TextColor3 = Theme.TextSecondary
	headerLabel.Font = Enum.Font.GothamBold
	headerLabel.TextSize = 10
	headerLabel.TextXAlignment = Enum.TextXAlignment.Left
	local card = Instance.new("Frame", container)
	card.Size = UDim2.new(1, 0, 0, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = Color3.new(1, 1, 1)
	card.BorderSizePixel = 0
	card.LayoutOrder = 2
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 14)
	local cardGradient = Instance.new("UIGradient", card)
	cardGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Theme.CardHover),
		ColorSequenceKeypoint.new(1, Theme.Card)
	})
	cardGradient.Rotation = 45
	local cardStroke = Instance.new("UIStroke", card)
	cardStroke.Color = Theme.Stroke
	cardStroke.Transparency = 0.45
	cardStroke.Thickness = 1
	local cardLayout = Instance.new("UIListLayout", card)
	cardLayout.SortOrder = Enum.SortOrder.LayoutOrder
	cardLayout.Padding = UDim.new(0, 0)
	return card
end
function CreateSettingRowInGroup(groupCard, title, desc, iconAsset, order)
	local TextService = game:GetService("TextService")
	if order > 1 then
		local divider = Instance.new("Frame", groupCard)
		divider.Size = UDim2.new(1, -24, 0, 1)
		divider.Position = UDim2.new(0, 12, 0, 0)
		divider.BackgroundColor3 = Theme.Stroke
		divider.BackgroundTransparency = 0.6
		divider.BorderSizePixel = 0
		divider.LayoutOrder = (order - 1) * 2
	end
	local minHeight = IsMobile and 56 or 60
	local row = Instance.new("Frame", groupCard)
	row.Name = "SettingRow"
	row.Size = UDim2.new(1, 0, 0, minHeight)
	row.BackgroundTransparency = 1
	row.LayoutOrder = (order * 2) - 1
	local rowPad = Instance.new("UIPadding", row)
	rowPad.PaddingLeft = UDim.new(0, 12)
	rowPad.PaddingRight = UDim.new(0, 12)
	rowPad.PaddingTop = UDim.new(0, 8)
	rowPad.PaddingBottom = UDim.new(0, 8)
	local iconContainer = Instance.new("Frame", row)
	iconContainer.Size = UDim2.new(0, 32, 0, 32)
	iconContainer.Position = UDim2.new(0, 0, 0.5, -16)
	iconContainer.BackgroundColor3 = Theme.AccentSoft
	iconContainer.BackgroundTransparency = 0.15
	iconContainer.BorderSizePixel = 0
	Instance.new("UICorner", iconContainer).CornerRadius = UDim.new(0, 10)
	local iconImg = Instance.new("ImageLabel", iconContainer)
	iconImg.Size = UDim2.new(0, 18, 0, 18)
	iconImg.Position = UDim2.new(0.5, -9, 0.5, -9)
	iconImg.BackgroundTransparency = 1
	iconImg.Image = iconAsset or VeloxIcons.Scripts
	iconImg.ImageColor3 = Theme.AccentText
	local textContainer = Instance.new("Frame", row)
	textContainer.Name = "TextContainer"
	textContainer.Size = UDim2.new(1, -165, 1, 0)
	textContainer.Position = UDim2.new(0, 42, 0, 0)
	textContainer.BackgroundTransparency = 1
	local tLay = Instance.new("UIListLayout", textContainer)
	tLay.SortOrder = Enum.SortOrder.LayoutOrder
	tLay.Padding = UDim.new(0, 2)
	tLay.VerticalAlignment = Enum.VerticalAlignment.Center
	local titleLabel = Instance.new("TextLabel", textContainer)
	titleLabel.Name = "SettingTitle"
	titleLabel.Size = UDim2.new(1, 0, 0, 16)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Text = title
	titleLabel.TextColor3 = Theme.TextPrimary
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.TextSize = 12
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
	titleLabel.LayoutOrder = 1
	local descLabel = Instance.new("TextLabel", textContainer)
	descLabel.Name = "SettingDescription"
	descLabel.Size = UDim2.new(1, 0, 0, 14)
	descLabel.BackgroundTransparency = 1
	descLabel.Text = desc
	descLabel.TextColor3 = Theme.TextSecondary
	descLabel.Font = Enum.Font.Gotham
	descLabel.TextSize = 10
	descLabel.TextXAlignment = Enum.TextXAlignment.Left
	descLabel.TextYAlignment = Enum.TextYAlignment.Top
	descLabel.LayoutOrder = 2
	descLabel.TextWrapped = true
	local rightContainer = Instance.new("Frame", row)
	rightContainer.Name = "RightContainer"
	rightContainer.Size = UDim2.new(0, 110, 1, 0)
	rightContainer.Position = UDim2.new(1, -110, 0, 0)
	rightContainer.BackgroundTransparency = 1
	local fitPending = false
	local function fit()
		fitPending = false
		if isDestroying or not row.Parent then return end
		local width = textContainer.AbsoluteSize.X
		if width <= 0 then return end
		local scale = (PanelUIScale and PanelUIScale.Scale) or 1
		local ok, bounds = pcall(function()
			return TextService:GetTextSize(descLabel.Text, descLabel.TextSize, descLabel.Font, Vector2.new(math.max(40, width / scale), 10000))
		end)
		if not ok or not bounds then return end
		local descHeight = math.max(14, math.ceil(bounds.Y))
		descLabel.Size = UDim2.new(1, 0, 0, descHeight)
		row.Size = UDim2.new(1, 0, 0, math.max(minHeight, descHeight + 34))
	end
	local function queueFit()
		if fitPending then return end
		fitPending = true
		task.defer(fit)
	end
	_VH_RegConn(textContainer:GetPropertyChangedSignal("AbsoluteSize"):Connect(queueFit))
	_VH_RegConn(descLabel:GetPropertyChangedSignal("Text"):Connect(queueFit))
	queueFit()
	return row, rightContainer
end
function _VH_PolishSettingControls()
	if not SettingsView then return end
	for _, obj in ipairs(SettingsView:GetDescendants()) do
		if obj:IsA("Frame") and obj.Name == "RightContainer" then
			for _, child in ipairs(obj:GetChildren()) do
				if child:IsA("TextButton") or child:IsA("Frame") then
					local corner = child:FindFirstChildOfClass("UICorner")
					if corner and corner.CornerRadius.Scale == 0 and corner.CornerRadius.Offset > 0 and corner.CornerRadius.Offset < 10 then
						corner.CornerRadius = UDim.new(0, 10)
					end
				end
			end
		end
	end
end
function CreateButtonSettingInGroup(groupCard, title, desc, iconAsset, btnText, order, isDestructive, callback)
	local rightContainer = select(2, CreateSettingRowInGroup(groupCard, title, desc, iconAsset, order))
	local btn = Instance.new("TextButton", rightContainer)
	btn.Size = UDim2.new(0, 95, 0, 26)
	btn.Position = UDim2.new(1, -95, 0.5, -13)
	btn.BackgroundColor3 = Theme.BackgroundMain
	btn.BackgroundTransparency = 0.4
	btn.Text = L(btnText); btn:SetAttribute("VeloxTranslationKey", btnText)
	btn.TextColor3 = isDestructive and Theme.Error or Theme.TextPrimary
	btn.Font = Enum.Font.GothamMedium
	btn.TextSize = 11
	btn.AutoButtonColor = false
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
	local btnStroke = Instance.new("UIStroke", btn)
	btnStroke.Color = isDestructive and Theme.Error or Theme.Stroke
	btnStroke.Thickness = 1
	local hoverColor = isDestructive and _VH_RGB(55, 25, 25) or Theme.CardHover
	local hoverStroke = isDestructive and Theme.Error or Theme.Accent
	ApplyInteractiveAnimations(btn, Theme.BackgroundMain, hoverColor, _VH_RGB(9, 10, 18), btnStroke, btnStroke.Color, hoverStroke)
	_VH_RegConn(btn.Activated:Connect(_VH_CreateDebounce(0.1, function()
		if isDestroying then return end
		if type(callback) == "function" then task.spawn(callback, btn) end
	end)))
	return btn
end
function AnimateRefreshButton(button, state)
	if not button or not button.Parent then return end
	local scaleObj = button:FindFirstChild("VeloxRefreshScale")
	if not scaleObj then
		scaleObj = Instance.new("UIScale")
		scaleObj.Name = "VeloxRefreshScale"
		scaleObj.Scale = 1
		scaleObj.Parent = button
	end
	local iconOnly = button.Name == "ManualRefreshButton"
	local icon = iconOnly and button:FindFirstChild("ManualRefreshIcon") or nil
	if state == true or state == "refreshing" then
		button.Text = iconOnly and "" or L("Refreshing")
		if icon then _VH_SafeTween(icon, TweenInfo.new(0.45, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut), {Rotation = 180}) end
		_VH_SafeTween(scaleObj, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Scale = 0.96})
		_VH_SafeTween(button, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundTransparency = 0.1})
	elseif state == "success" then
		button.Text = iconOnly and "" or L("Refresh")
		if icon then _VH_SafeTween(icon, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Rotation = 0}) end
		_VH_SafeTween(scaleObj, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1})
		_VH_SafeTween(button, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundTransparency = 0.4})
	elseif state == "error" then
		button.Text = iconOnly and "" or L("Retry")
		if icon then _VH_SafeTween(icon, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Rotation = 0}) end
		_VH_SafeTween(scaleObj, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1})
		_VH_SafeTween(button, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundTransparency = 0.25})
	else
		button.Text = iconOnly and "" or L("Refresh")
		if icon then _VH_SafeTween(icon, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Rotation = 0}) end
		_VH_SafeTween(scaleObj, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1})
		_VH_SafeTween(button, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundTransparency = 0.4})
	end
end
function BuildSettings()
prefGroup = CreateSettingsGroup("User Preferences", SettingsView, 1)
_, kbRightContainer = CreateSettingRowInGroup(prefGroup, "Toggle UI", "Keybind to show or hide hub.", VeloxIcons.ToggleUI, 1)
KeybindButton = Instance.new("TextButton", kbRightContainer)
KeybindButton.Size = UDim2.new(0, 95, 0, 26)
KeybindButton.Position = UDim2.new(1, -95, 0.5, -13)
KeybindButton.BackgroundColor3 = Theme.BackgroundMain
KeybindButton.BackgroundTransparency = 0.4
KeybindButton.Text = ToggleKeybind.Name
KeybindButton.TextColor3 = Theme.TextPrimary
KeybindButton.Font = Enum.Font.GothamMedium
KeybindButton.TextSize = 11
KeybindButton.AutoButtonColor = false
Instance.new("UICorner", KeybindButton).CornerRadius = UDim.new(0, 8)
kbBtnStroke = Instance.new("UIStroke", KeybindButton)
kbBtnStroke.Color = Theme.Stroke
KeybindButtonRef = KeybindButton
ApplyInteractiveAnimations(KeybindButton, Theme.BackgroundMain, Theme.CardHover, _VH_RGB(9, 10, 18), kbBtnStroke, Theme.Stroke, Theme.Accent)
_VH_RegConn(KeybindButton.Activated:Connect(_VH_CreateDebounce(0.1, function()
	if isDestroying or IsBindingKey then return end
	IsBindingKey = true
	KeybindButton.Text = "Press Any..."
	ShowNotification("Press any key to bind (Press Escape to cancel).", "System")
	if KeybindCaptureConnection then
		_VH_UnregConn(KeybindCaptureConnection)
		KeybindCaptureConnection = nil
	end
	KeybindCaptureConnection = _VH_RegConn(UserInputService.InputBegan:Connect(function(input)
		if isDestroying then return end
		if input.UserInputType == Enum.UserInputType.Keyboard then
			if input.KeyCode == Enum.KeyCode.Escape then
				IsBindingKey = false
				if KeybindButtonRef then KeybindButtonRef.Text = ToggleKeybind.Name end
				ShowNotification("Keybind mapping canceled.", "Warning")
				if KeybindCaptureConnection then
					_VH_UnregConn(KeybindCaptureConnection)
					KeybindCaptureConnection = nil
				end
				return
			end
			if input.KeyCode.Name ~= "Unknown" then
				ToggleKeybind = input.KeyCode
				IsBindingKey = false
				SavedData.ToggleKeybind = ToggleKeybind.Name
				SaveConfiguration()
				if KeybindButtonRef then KeybindButtonRef.Text = ToggleKeybind.Name end
				ShowNotification("Keybind successfully updated to: " .. input.KeyCode.Name, "Success")
				BindToggleKey(ToggleKeybind)
				if KeybindCaptureConnection then
					_VH_UnregConn(KeybindCaptureConnection)
					KeybindCaptureConnection = nil
				end
			end
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			IsBindingKey = false
			if KeybindButtonRef then KeybindButtonRef.Text = ToggleKeybind.Name end
			ShowNotification("Keybind mapping canceled.", "Warning")
			if KeybindCaptureConnection then
				_VH_UnregConn(KeybindCaptureConnection)
				KeybindCaptureConnection = nil
			end
		end
	end))
end)))
languageRow, languageRight = CreateSettingRowInGroup(prefGroup, "Language", "Change the hub language.", VeloxIcons.Book, 2)
languageTextContainer = languageRow:FindFirstChild("TextContainer")
languageRightWidth = IsMobile and 138 or 148
if languageTextContainer then
	languageTextContainer.Size = UDim2.new(1, -(languageRightWidth + 52), 1, 0)
	languageTextContainer.Position = UDim2.new(0, 42, 0, 0)
	for _, languageText in ipairs(languageTextContainer:GetChildren()) do
		if languageText:IsA("TextLabel") then
			languageText.TextTruncate = Enum.TextTruncate.AtEnd
			if languageText.LayoutOrder == 2 then languageText.TextWrapped = false end
		end
	end
end
languageRight.Size = UDim2.new(0, languageRightWidth, 1, 0)
languageRight.Position = UDim2.new(1, -languageRightWidth, 0, 0)
languageButton = Instance.new("TextButton", languageRight)
languageButton.Size = UDim2.new(0, IsMobile and 126 or 134, 0, 28)
languageButton.Position = UDim2.new(0, 0, 0.5, -14)
languageButton.BackgroundColor3 = Theme.BackgroundMain
languageButton.BackgroundTransparency = 0.35
languageButton.BorderSizePixel = 0
languageButton.Text = ""
languageButton.AutoButtonColor = false
languageButton.ClipsDescendants = false
languageButton.ZIndex = 300
Instance.new("UICorner", languageButton).CornerRadius = UDim.new(0, 9)
languageButtonStroke = Instance.new("UIStroke", languageButton)
languageButtonStroke.Color = Theme.Stroke
languageButtonStroke.Thickness = 1
languageButtonStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
CreateVeloxIcon(languageButton, VeloxIcons.Globe, IsMobile and 14 or 15, Theme.TextPrimary, UDim2.new(0, 9, 0.5, -(IsMobile and 7 or 7.5)), nil, 302, "LanguageIcon")
languageButtonLabel = Instance.new("TextLabel", languageButton)
languageButtonLabel.Name = "LanguageButtonLabel"
languageButtonLabel.Size = UDim2.new(1, -48, 1, 0)
languageButtonLabel.Position = UDim2.new(0, 31, 0, 0)
languageButtonLabel.BackgroundTransparency = 1
languageButtonLabel.Text = CurrentLanguage
languageButtonLabel.TextColor3 = Theme.TextPrimary
languageButtonLabel.Font = Enum.Font.GothamMedium
languageButtonLabel.TextSize = IsMobile and 9 or 10
languageButtonLabel.TextXAlignment = Enum.TextXAlignment.Left
languageButtonLabel.TextYAlignment = Enum.TextYAlignment.Center
languageButtonLabel.TextTruncate = Enum.TextTruncate.AtEnd
languageButtonLabel.Active = false
languageButtonLabel.ZIndex = 303
CreateVeloxIcon(languageButton, VeloxIcons.ChevronDown, IsMobile and 11 or 12, Theme.TextSecondary, UDim2.new(1, -(IsMobile and 18 or 19), 0.5, -(IsMobile and 5.5 or 6)), nil, 303, "LanguageChevron")
function CloseLanguageDropdown()
	if LanguageDropdown and LanguageDropdown.Parent then LanguageDropdown.Visible = false end
	if LanguageDropdownConnection then _VH_UnregConn(LanguageDropdownConnection); LanguageDropdownConnection = nil end
end
function PositionLanguageDropdown()
	if not LanguageDropdown or not LanguageDropdown.Parent or not LanguageDropdown.Visible or not languageButton or not languageButton.Parent then return end
	local camera = workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
	local abs = _VH_ToGuiSpace(languageButton.AbsolutePosition)
	local size = languageButton.AbsoluteSize
	local width, height = IsMobile and 156 or 170, 142
	local x = math.clamp(abs.X + size.X - width, 8, math.max(8, viewport.X - width - 8))
	local y = abs.Y + size.Y + 6
	if y + height > viewport.Y - 8 then y = math.max(8, abs.Y - height - 6) end
	LanguageDropdown.Position = UDim2.new(0, x, 0, y)
	LanguageDropdown.Size = UDim2.new(0, width, 0, height)
end
function UpdateLanguageDropdownSelection()
	if not LanguageDropdown or not LanguageDropdown.Parent then return end
	if languageButtonLabel then languageButtonLabel.Text = CurrentLanguage end
	for _, option in ipairs(LanguageDropdown:GetChildren()) do
		if option:IsA("TextButton") then
			local selected = option:GetAttribute("LanguageName") == CurrentLanguage
			local stroke = option:FindFirstChild("LanguageOutline")
			option.BackgroundColor3 = selected and Theme.CardHover or Theme.BackgroundMain
			option.BackgroundTransparency = selected and 0.12 or 0.35
			if stroke then
				stroke.Color = selected and _VH_RGB(255, 255, 255) or Theme.Stroke
				stroke.Thickness = selected and 1.5 or 1
			end
		end
	end
end
function OpenLanguageDropdown()
	if isDestroying then return end
	if not LanguageDropdown then
		LanguageDropdown = Instance.new("Frame", ScreenGui)
		LanguageDropdown.Name = "VeloxLanguageDropdown"
		LanguageDropdown.BackgroundColor3 = Theme.BackgroundSecondary
		LanguageDropdown.BorderSizePixel = 0
		LanguageDropdown.ClipsDescendants = false
		LanguageDropdown.ZIndex = 1700
		Instance.new("UICorner", LanguageDropdown).CornerRadius = UDim.new(0, 11)
		local outer = Instance.new("UIStroke", LanguageDropdown)
		outer.Color = Theme.Stroke
		outer.Thickness = 1
		outer.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		local layout = Instance.new("UIListLayout", LanguageDropdown)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, 4)
		local pad = Instance.new("UIPadding", LanguageDropdown)
		pad.PaddingTop = UDim.new(0, 8); pad.PaddingBottom = UDim.new(0, 8); pad.PaddingLeft = UDim.new(0, 8); pad.PaddingRight = UDim.new(0, 8)
		for index, language in ipairs(SupportedLanguages) do
			local option = Instance.new("TextButton", LanguageDropdown)
			option.Name = "Language_" .. language
			option.Size = UDim2.new(1, 0, 0, 38)
			option.BackgroundColor3 = Theme.BackgroundMain
			option.BackgroundTransparency = 0.35
			option.BorderSizePixel = 0
			option.ClipsDescendants = false
			option.AutoButtonColor = false
			option.Text = ""
			option.LayoutOrder = index
			option.ZIndex = 1701
			Instance.new("UICorner", option).CornerRadius = UDim.new(0, 9)
			local optionStroke = Instance.new("UIStroke", option)
			optionStroke.Name = "LanguageOutline"
			optionStroke.Color = Theme.Stroke
			optionStroke.Thickness = 1
			optionStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			option:SetAttribute("LanguageName", language)
			CreateVeloxIcon(option, VeloxIcons.Character, 15, Theme.TextPrimary, UDim2.new(0, 10, 0.5, -7.5), nil, 1702, "LanguageOptionIcon")
			local optionLabel = Instance.new("TextLabel", option)
			optionLabel.Name = "LanguageOptionLabel"
			optionLabel.Size = UDim2.new(1, -42, 1, 0)
			optionLabel.Position = UDim2.new(0, 34, 0, 0)
			optionLabel.BackgroundTransparency = 1
			optionLabel.Text = language
			optionLabel:SetAttribute("VeloxTranslationKey", language)
			optionLabel.TextColor3 = Theme.TextPrimary
			optionLabel.Font = Enum.Font.GothamMedium
			optionLabel.TextSize = IsMobile and 9 or 10
			optionLabel.TextXAlignment = Enum.TextXAlignment.Left
			optionLabel.TextYAlignment = Enum.TextYAlignment.Center
			optionLabel.ZIndex = 1702
			optionLabel.Active = false
			_VH_RegConn(option.Activated:Connect(function()
				if isDestroying then return end
				SetLanguage(language)
				CloseLanguageDropdown()
			end))
		end
	end
	LanguageDropdown.Visible = true
	UpdateLanguageDropdownSelection()
	PositionLanguageDropdown()
	if LanguageDropdownConnection then _VH_UnregConn(LanguageDropdownConnection); LanguageDropdownConnection = nil end
	LanguageDropdownConnection = _VH_RegConn(UserInputService.InputBegan:Connect(function(input)
		if isDestroying or not LanguageDropdown or not LanguageDropdown.Visible then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local pos = input.Position
			local p = LanguageDropdown.AbsolutePosition
			local sz = LanguageDropdown.AbsoluteSize
			local b = languageButton.AbsolutePosition
			local bs = languageButton.AbsoluteSize
			local inDrop = pos.X >= p.X and pos.X <= p.X + sz.X and pos.Y >= p.Y and pos.Y <= p.Y + sz.Y
			local inButton = pos.X >= b.X and pos.X <= b.X + bs.X and pos.Y >= b.Y and pos.Y <= b.Y + bs.Y
			if not inDrop and not inButton then CloseLanguageDropdown() end
		end
	end))
end
function SetLanguage(language)
	if not LanguageTranslations[language] then return end
	CurrentLanguage = language
	SavedData.Settings.Language = language
	if languageButtonLabel and languageButtonLabel.Parent then languageButtonLabel.Text = language end
	UpdateLanguageDropdownSelection()
	_VH_ApplyTranslations(ScreenGui)
	SetHubStatus(HubStatusKey, StatusText.TextColor3)
	if ScriptCategoryButtons then UpdateScriptCategoryButtons() end
	if RecommendationPanel and RecommendationPanel.Parent then RecommendationTitle.Text = L("Recommended for You"); RecommendationSeeMoreButton.Text = L("See More"); _VH_FitRecommendationHeader() end
	if RecommendationPanel and RecommendationPanel.Visible then _VH_RefreshRecommendations() end
	if currentTab then SectionHeaderLabel.Text = GetLocalizedSectionHeader(currentTab) end
	SaveConfiguration()
	ShowNotification("Language: " .. language, "Success")
end
ApplyInteractiveAnimations(languageButton, Theme.BackgroundMain, Theme.CardHover, _VH_RGB(9, 10, 18), languageButtonStroke, Theme.Stroke, Theme.Accent)
_VH_RegConn(languageButton.Activated:Connect(_VH_CreateDebounce(0.1, function()
	if LanguageDropdown and LanguageDropdown.Visible then CloseLanguageDropdown() else OpenLanguageDropdown() end
end)))

scaleRight = select(2, CreateSettingRowInGroup(prefGroup, "UI Scale", "Adjust the hub size from 80% to 120%.", VeloxIcons.UIScale, 3))
scaleValue = math.clamp(tonumber(SavedData.Settings.UIScale) or 1, 0.8, 1.2)
scaleFrame = Instance.new("Frame", scaleRight)
scaleFrame.Size = UDim2.new(1, 0, 1, 0)
scaleFrame.BackgroundTransparency = 1
scaleMinus = Instance.new("TextButton", scaleFrame)
scaleMinus.Size = UDim2.new(0, 28, 0, 26)
scaleMinus.Position = UDim2.new(0, 0, 0.5, -13)
scaleMinus.BackgroundColor3 = Theme.BackgroundMain
scaleMinus.Text = ""
scaleMinus.AutoButtonColor = false
CreateVeloxIcon(scaleMinus, VeloxIcons.Minus, 11, Theme.TextPrimary, UDim2.new(0.5, -5.5, 0.5, -5.5), nil, 2, "MinusIcon")
Instance.new("UICorner", scaleMinus).CornerRadius = UDim.new(0, 8)
scaleMinusStroke = Instance.new("UIStroke", scaleMinus)
scaleMinusStroke.Color = Theme.Stroke
scaleLabel = Instance.new("TextLabel", scaleFrame)
scaleLabel.Size = UDim2.new(0, 48, 0, 26)
scaleLabel.Position = UDim2.new(0.5, -24, 0.5, -13)
scaleLabel.BackgroundTransparency = 1
scaleLabel.TextColor3 = Theme.Accent
scaleLabel.Font = Enum.Font.GothamBold
scaleLabel.TextSize = 11
scaleLabel.TextXAlignment = Enum.TextXAlignment.Center
scalePlus = Instance.new("TextButton", scaleFrame)
scalePlus.Size = UDim2.new(0, 28, 0, 26)
scalePlus.Position = UDim2.new(1, -28, 0.5, -13)
scalePlus.BackgroundColor3 = Theme.BackgroundMain
scalePlus.Text = ""
scalePlus.AutoButtonColor = false
CreateVeloxIcon(scalePlus, VeloxIcons.Plus, 11, Theme.TextPrimary, UDim2.new(0.5, -5.5, 0.5, -5.5), nil, 2, "PlusIcon")
Instance.new("UICorner", scalePlus).CornerRadius = UDim.new(0, 8)
scalePlusStroke = Instance.new("UIStroke", scalePlus)
scalePlusStroke.Color = Theme.Stroke
function RefreshScaleLabel()
	scaleLabel.Text = tostring(math.floor(scaleValue * 100 + 0.5)) .. "%"
end
function SetUIScaleFromSetting(nextValue)
	scaleValue = math.clamp(math.floor(((tonumber(nextValue) or 1) * 20) + 0.5) / 20, 0.8, 1.2)
	SavedData.Settings.UIScale = scaleValue
	RefreshScaleLabel()
	ApplyPanelUIScale(scaleValue)
	SaveConfiguration()
	ShowNotification("UI scale: " .. tostring(math.floor(scaleValue * 100 + 0.5)) .. "%.", "Success")
end
RefreshScaleLabel()
ApplyInteractiveAnimations(scaleMinus, Theme.BackgroundMain, Theme.CardHover, _VH_RGB(9, 10, 18), scaleMinusStroke, Theme.Stroke, Theme.Accent)
ApplyInteractiveAnimations(scalePlus, Theme.BackgroundMain, Theme.CardHover, _VH_RGB(9, 10, 18), scalePlusStroke, Theme.Stroke, Theme.Accent)
_VH_RegConn(scaleMinus.Activated:Connect(_VH_CreateDebounce(0.08, function() SetUIScaleFromSetting(scaleValue - 0.05) end)))
_VH_RegConn(scalePlus.Activated:Connect(_VH_CreateDebounce(0.08, function() SetUIScaleFromSetting(scaleValue + 0.05) end)))

actionGroup = CreateSettingsGroup("System Actions", SettingsView, 2)
manualRefreshRow, manualRefreshRight = CreateSettingRowInGroup(actionGroup, "Manual Refresh", "Choose a catalog to refresh.", VeloxIcons.RefreshCatalog, 1)
manualRefreshTextContainer = manualRefreshRow:FindFirstChild("TextContainer")
manualRefreshRightWidth = IsMobile and 188 or 202
if manualRefreshTextContainer then
	manualRefreshTextContainer.Size = UDim2.new(1, -(manualRefreshRightWidth + 52), 1, 0)
	manualRefreshTextContainer.Position = UDim2.new(0, 42, 0, 0)
	manualRefreshTextContainer.ClipsDescendants = true
	manualRefreshTitle = manualRefreshTextContainer:FindFirstChild("SettingTitle")
	manualRefreshDesc = manualRefreshTextContainer:FindFirstChild("SettingDescription")
	if manualRefreshTitle and manualRefreshTitle:IsA("TextLabel") then
		manualRefreshTitle.Text = L("Manual Refresh")
		manualRefreshTitle:SetAttribute("VeloxTranslationKey", "Manual Refresh")
		manualRefreshTitle.TextWrapped = false
		manualRefreshTitle.TextTruncate = Enum.TextTruncate.AtEnd
	end
	if manualRefreshDesc and manualRefreshDesc:IsA("TextLabel") then
		manualRefreshDesc.Text = L("Choose a catalog to refresh.")
		manualRefreshDesc:SetAttribute("VeloxTranslationKey", "Choose a catalog to refresh.")
		manualRefreshDesc.TextWrapped = false
		manualRefreshDesc.TextTruncate = Enum.TextTruncate.AtEnd
	end
end
manualRefreshRight.Size = UDim2.new(0, manualRefreshRightWidth, 1, 0)
manualRefreshRight.Position = UDim2.new(1, -manualRefreshRightWidth, 0, 0)
manualRefreshRight.ClipsDescendants = false
manualRefreshRightLayout = Instance.new("UIListLayout", manualRefreshRight)
manualRefreshRightLayout.FillDirection = Enum.FillDirection.Horizontal
manualRefreshRightLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
manualRefreshRightLayout.VerticalAlignment = Enum.VerticalAlignment.Center
manualRefreshRightLayout.SortOrder = Enum.SortOrder.LayoutOrder
manualRefreshRightLayout.Padding = UDim.new(0, IsMobile and 10 or 12)
manualRefreshRightPadding = Instance.new("UIPadding", manualRefreshRight)
manualRefreshRightPadding.PaddingRight = UDim.new(0, IsMobile and 12 or 12)
if manualRefreshRow then manualRefreshRow.Size = UDim2.new(1, 0, 0, IsMobile and 64 or 68) end
manualRefreshDropdownWidth = IsMobile and 118 or 126
manualRefreshButtonWidth = IsMobile and 38 or 40
ManualRefreshTargetButton = Instance.new("TextButton", manualRefreshRight)
ManualRefreshTargetButton.Name = "RefreshTargetButton"
ManualRefreshTargetButton.Size = UDim2.new(0, manualRefreshDropdownWidth, 0, 28)
ManualRefreshTargetButton.LayoutOrder = 1
ManualRefreshTargetButton.BackgroundColor3 = Theme.BackgroundMain
ManualRefreshTargetButton.BackgroundTransparency = 0.35
ManualRefreshTargetButton.BorderSizePixel = 0
ManualRefreshTargetButton.AutoButtonColor = false
ManualRefreshTargetButton.Text = ""
ManualRefreshTargetButton.ClipsDescendants = false
ManualRefreshTargetButton.ZIndex = 300
Instance.new("UICorner", ManualRefreshTargetButton).CornerRadius = UDim.new(0, 9)
ManualRefreshTargetStroke = Instance.new("UIStroke", ManualRefreshTargetButton)
ManualRefreshTargetStroke.Color = Theme.Stroke
ManualRefreshTargetStroke.Thickness = 1
ManualRefreshTargetStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
ManualRefreshTargetIcon = CreateVeloxIcon(ManualRefreshTargetButton, VeloxIcons.RefreshAll, IsMobile and 14 or 15, Theme.TextPrimary, UDim2.new(0, 9, 0.5, -(IsMobile and 7 or 7.5)), nil, 302, "RefreshTargetIcon")
ManualRefreshTargetLabel = Instance.new("TextLabel", ManualRefreshTargetButton)
ManualRefreshTargetLabel.Name = "RefreshTargetLabel"
ManualRefreshTargetLabel.Size = UDim2.new(1, -48, 1, 0)
ManualRefreshTargetLabel.Position = UDim2.new(0, 31, 0, 0)
ManualRefreshTargetLabel.BackgroundTransparency = 1
ManualRefreshTargetLabel.Text = L(ManualRefreshSelection)
ManualRefreshTargetLabel:SetAttribute("VeloxTranslationKey", ManualRefreshSelection)
ManualRefreshTargetLabel.TextColor3 = Theme.TextPrimary
ManualRefreshTargetLabel.Font = Enum.Font.GothamMedium
ManualRefreshTargetLabel.TextSize = IsMobile and 9 or 10
ManualRefreshTargetLabel.TextXAlignment = Enum.TextXAlignment.Left
ManualRefreshTargetLabel.TextYAlignment = Enum.TextYAlignment.Center
ManualRefreshTargetLabel.TextTruncate = Enum.TextTruncate.AtEnd
ManualRefreshTargetLabel.Active = false
ManualRefreshTargetLabel.ZIndex = 303
CreateVeloxIcon(ManualRefreshTargetButton, VeloxIcons.ChevronDown, IsMobile and 11 or 12, Theme.TextSecondary, UDim2.new(1, -(IsMobile and 18 or 19), 0.5, -(IsMobile and 5.5 or 6)), nil, 303, "RefreshTargetChevron")
ManualRefreshButton = Instance.new("TextButton", manualRefreshRight)
ManualRefreshButton.Name = "ManualRefreshButton"
ManualRefreshButton.Size = UDim2.new(0, manualRefreshButtonWidth, 0, 28)
ManualRefreshButton.LayoutOrder = 2
ManualRefreshButton.BackgroundColor3 = Theme.BackgroundMain
ManualRefreshButton.BackgroundTransparency = 0.35
ManualRefreshButton.BorderSizePixel = 0
ManualRefreshButton.AutoButtonColor = false
ManualRefreshButton.Text = ""
ManualRefreshButton.ClipsDescendants = false
ManualRefreshButton.ZIndex = 300
Instance.new("UICorner", ManualRefreshButton).CornerRadius = UDim.new(0, 9)
ManualRefreshButtonStroke = Instance.new("UIStroke", ManualRefreshButton)
ManualRefreshButtonStroke.Color = Theme.Stroke
ManualRefreshButtonStroke.Thickness = 1
ManualRefreshButtonStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
CreateVeloxIcon(ManualRefreshButton, VeloxIcons.RefreshCatalog, IsMobile and 14 or 15, Theme.TextPrimary, UDim2.new(0.5, -(IsMobile and 7 or 7.5), 0.5, -(IsMobile and 7 or 7.5)), nil, 302, "ManualRefreshIcon")
ApplyInteractiveAnimations(ManualRefreshTargetButton, Theme.BackgroundMain, Theme.CardHover, _VH_RGB(9, 10, 18), ManualRefreshTargetStroke, Theme.Stroke, Theme.Accent)
ApplyInteractiveAnimations(ManualRefreshButton, Theme.BackgroundMain, Theme.CardHover, _VH_RGB(9, 10, 18), ManualRefreshButtonStroke, Theme.Stroke, Theme.Accent)

ManualRefreshDropdown = nil
ManualRefreshDropdownConnection = nil
ManualRefreshOptions = { "Games", "Utilities", "All" }
ManualRefreshIcons = { Games = VeloxIcons.RefreshGames, Utilities = VeloxIcons.RefreshUtilities, All = VeloxIcons.RefreshAll }
function CloseManualRefreshDropdown()
	if ManualRefreshDropdown and ManualRefreshDropdown.Parent then ManualRefreshDropdown.Visible = false end
	if ManualRefreshDropdownConnection then _VH_UnregConn(ManualRefreshDropdownConnection); ManualRefreshDropdownConnection = nil end
end
function UpdateManualRefreshSelection()
	if not ManualRefreshTargetButton or not ManualRefreshTargetButton.Parent then return end
	ManualRefreshTargetLabel.Text = L(ManualRefreshSelection)
	ManualRefreshTargetLabel:SetAttribute("VeloxTranslationKey", ManualRefreshSelection)
	ManualRefreshTargetIcon.Image = ManualRefreshIcons[ManualRefreshSelection] or VeloxIcons.RefreshAll
	if ManualRefreshDropdown and ManualRefreshDropdown.Parent then
		for _, option in ipairs(ManualRefreshDropdown:GetChildren()) do
			if option:IsA("TextButton") then
				local selected = option:GetAttribute("RefreshTarget") == ManualRefreshSelection
				local stroke = option:FindFirstChild("RefreshTargetOutline")
				option.BackgroundColor3 = selected and Theme.CardHover or Theme.BackgroundMain
				option.BackgroundTransparency = selected and 0.12 or 0.35
				if stroke then
					stroke.Color = selected and _VH_RGB(255, 255, 255) or Theme.Stroke
					stroke.Thickness = selected and 1.5 or 1
				end
			end
		end
	end
end
function PositionManualRefreshDropdown()
	if not ManualRefreshDropdown or not ManualRefreshDropdown.Parent or not ManualRefreshDropdown.Visible then return end
	local camera = workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
	local abs = _VH_ToGuiSpace(ManualRefreshTargetButton.AbsolutePosition)
	local size = ManualRefreshTargetButton.AbsoluteSize
	local width, height = IsMobile and 156 or 170, 142
	local x = math.clamp(abs.X + size.X - width, 8, math.max(8, viewport.X - width - 8))
	local y = abs.Y + size.Y + 6
	if y + height > viewport.Y - 8 then y = math.max(8, abs.Y - height - 6) end
	ManualRefreshDropdown.Position = UDim2.new(0, x, 0, y)
	ManualRefreshDropdown.Size = UDim2.new(0, width, 0, height)
end
function OpenManualRefreshDropdown()
	if isDestroying then return end
	if not ManualRefreshDropdown then
		ManualRefreshDropdown = Instance.new("Frame", ScreenGui)
		ManualRefreshDropdown.Name = "VeloxManualRefreshDropdown"
		ManualRefreshDropdown.BackgroundColor3 = Theme.BackgroundSecondary
		ManualRefreshDropdown.BorderSizePixel = 0
		ManualRefreshDropdown.ClipsDescendants = false
		ManualRefreshDropdown.ZIndex = 1700
		Instance.new("UICorner", ManualRefreshDropdown).CornerRadius = UDim.new(0, 11)
		local outer = Instance.new("UIStroke", ManualRefreshDropdown)
		outer.Color = Theme.Stroke
		outer.Thickness = 1
		outer.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		local layout = Instance.new("UIListLayout", ManualRefreshDropdown)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, 4)
		local pad = Instance.new("UIPadding", ManualRefreshDropdown)
		pad.PaddingTop = UDim.new(0, 8); pad.PaddingBottom = UDim.new(0, 8); pad.PaddingLeft = UDim.new(0, 8); pad.PaddingRight = UDim.new(0, 8)
		for index, target in ipairs(ManualRefreshOptions) do
			local option = Instance.new("TextButton", ManualRefreshDropdown)
			option.Name = "RefreshTarget_" .. target
			option.Size = UDim2.new(1, 0, 0, 38)
			option.BackgroundColor3 = Theme.BackgroundMain
			option.BackgroundTransparency = 0.35
			option.BorderSizePixel = 0
			option.ClipsDescendants = false
			option.AutoButtonColor = false
			option.Text = ""
			option.LayoutOrder = index
			option.ZIndex = 1701
			Instance.new("UICorner", option).CornerRadius = UDim.new(0, 9)
			local optionStroke = Instance.new("UIStroke", option)
			optionStroke.Name = "RefreshTargetOutline"
			optionStroke.Color = Theme.Stroke
			optionStroke.Thickness = 1
			optionStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			option:SetAttribute("RefreshTarget", target)
			CreateVeloxIcon(option, ManualRefreshIcons[target], 15, Theme.TextPrimary, UDim2.new(0, 10, 0.5, -7.5), nil, 1702, "RefreshTargetIcon")
			local optionLabel = Instance.new("TextLabel", option)
			optionLabel.Name = "RefreshTargetLabel"
			optionLabel.Size = UDim2.new(1, -42, 1, 0)
			optionLabel.Position = UDim2.new(0, 34, 0, 0)
			optionLabel.BackgroundTransparency = 1
			optionLabel.Text = L(target)
			optionLabel:SetAttribute("VeloxTranslationKey", target)
			optionLabel.TextColor3 = Theme.TextPrimary
			optionLabel.Font = Enum.Font.GothamMedium
			optionLabel.TextSize = IsMobile and 9 or 10
			optionLabel.TextXAlignment = Enum.TextXAlignment.Left
			optionLabel.TextYAlignment = Enum.TextYAlignment.Center
			optionLabel.ZIndex = 1702
			optionLabel.Active = false
			_VH_RegConn(option.Activated:Connect(function()
				if isDestroying then return end
				ManualRefreshSelection = target
				UpdateManualRefreshSelection()
				CloseManualRefreshDropdown()
				ShowNotification("Manual refresh target: " .. target, "Info")
			end))
		end
	end
	ManualRefreshDropdown.Visible = true
	UpdateManualRefreshSelection()
	PositionManualRefreshDropdown()
	if ManualRefreshDropdownConnection then _VH_UnregConn(ManualRefreshDropdownConnection); ManualRefreshDropdownConnection = nil end
	ManualRefreshDropdownConnection = _VH_RegConn(UserInputService.InputBegan:Connect(function(input)
		if isDestroying or not ManualRefreshDropdown or not ManualRefreshDropdown.Visible then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local pos = input.Position
			local p = ManualRefreshDropdown.AbsolutePosition
			local sz = ManualRefreshDropdown.AbsoluteSize
			local b = ManualRefreshTargetButton.AbsolutePosition
			local bs = ManualRefreshTargetButton.AbsoluteSize
			local inDrop = pos.X >= p.X and pos.X <= p.X + sz.X and pos.Y >= p.Y and pos.Y <= p.Y + sz.Y
			local inButton = pos.X >= b.X and pos.X <= b.X + bs.X and pos.Y >= b.Y and pos.Y <= b.Y + bs.Y
			if not inDrop and not inButton then CloseManualRefreshDropdown() end
		end
	end))
end
UpdateManualRefreshSelection()
_VH_RegConn(ManualRefreshTargetButton.Activated:Connect(_VH_CreateDebounce(0.1, function()
	if ManualRefreshDropdown and ManualRefreshDropdown.Visible then CloseManualRefreshDropdown() else OpenManualRefreshDropdown() end
end)))
_VH_RegConn(ManualRefreshButton.Activated:Connect(_VH_CreateDebounce(0.1, function()
	AttemptActionWithCooldown(function()
		if dbRefreshing or CatalogBatchRefreshing then return end
		AnimateRefreshButton(ManualRefreshButton, true)
		local selected = ManualRefreshSelection
		local started = false
		local ok = pcall(function()
			started = RefreshAllCatalogs(true, false, selected) == true
		end)
		if not ok or not started then
			if ManualRefreshButton and ManualRefreshButton.Parent and not isDestroying then
				AnimateRefreshButton(ManualRefreshButton, "error")
				ShowNotification("Could not start catalog refresh.", "Error")
			end
			return
		end
		_VH_TrackTask(function()
			while not isDestroying and CatalogBatchRefreshing do task.wait(0.1) end
			if ManualRefreshButton and ManualRefreshButton.Parent and not isDestroying then
				local selectedResult = true
				if selected == "Games" or selected == "Utilities" then
					local configured = type(selected == "Games" and GAMES_CATALOG_URL or UTILITIES_CATALOG_URL) == "string" and string.gsub(selected == "Games" and GAMES_CATALOG_URL or UTILITIES_CATALOG_URL, "^%s*(.-)%s*$", "%1") ~= ""
					selectedResult = (not configured) or CatalogRefreshResults[selected] == true
				else
					local gamesConfigured = type(GAMES_CATALOG_URL) == "string" and string.gsub(GAMES_CATALOG_URL, "^%s*(.-)%s*$", "%1") ~= ""
					local utilitiesConfigured = type(UTILITIES_CATALOG_URL) == "string" and string.gsub(UTILITIES_CATALOG_URL, "^%s*(.-)%s*$", "%1") ~= ""
					local gamesOk = (not gamesConfigured) or CatalogRefreshResults.Games == true
					local utilitiesOk = (not utilitiesConfigured) or CatalogRefreshResults.Utilities == true
					selectedResult = gamesOk and utilitiesOk
				end
				AnimateRefreshButton(ManualRefreshButton, selectedResult and "success" or "error")
			end
		end)
	end)
end)))
CreateButtonSettingInGroup(actionGroup, "Copy Diagnostics", "Copies catalog and UI status for bug reports.", VeloxIcons.Checklist, "Copy", 2, false, function()
	if isDestroying then return end
	local report = _VH_BuildDiagnosticsReport()
	local copy = type(setclipboard) == "function" and setclipboard or (type(toclipboard) == "function" and toclipboard or nil)
	if copy and pcall(copy, report) then
		ShowNotification("Diagnostics copied to the clipboard.", "Success")
	else
		print(report)
		ShowNotification("Clipboard unavailable. Diagnostics were printed to the F9 console.", "Warning")
	end
end)
CreateButtonSettingInGroup(actionGroup, "Unload Hub", "Removes Velox Hub completely.", VeloxIcons.UnloadHub, "Unload", 3, true, function()
	task.wait(0.3)
	CloseUI()
end)

if IsMobile then
	UserDataGroup = CreateSettingsGroup("User Data", SettingsView, 3)
	CreateButtonSettingInGroup(UserDataGroup, "Clear UI Cache", "Resets layout position.", VeloxIcons.ClearUICache, "Reset", 1, true, function()
		if isDestroying then return end
		table.clear(OriginalCache)
		MainPanel.Position = UDim2.new(0.5, 0, 0.5, 0)
		FloatingBtn.Position = UDim2.new(0.5, 0, 0, 42.5)
		_VH_CacheInstanceAndDescendants(MainPanel)
		_VH_CacheInstanceAndDescendants(FloatingBtn)
		ShowNotification("UI cache cleared.", "Success")
	end)
end
end
BuildSettings()
if ConfigurationNotice then
	local notice = ConfigurationNotice
	ConfigurationNotice = nil
	task.delay(1.5, function()
		if not isDestroying then ShowNotification(notice, "Warning") end
	end)
end
_VH_ApplyTranslations(ScreenGui)
UpdateScriptCategoryButtons()
_VH_LayoutTabs()
_VH_PolishSettingControls()
_VH_RefreshHome()
if ScreenGui and ScreenGui.Parent then
	for _, child in ipairs(ScreenGui:GetChildren()) do
		pcall(function()
			child.Name = _VH_GenerateUniqueGuiName(ScreenGui, 14)
		end)
	end
end
