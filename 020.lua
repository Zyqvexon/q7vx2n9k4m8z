local URL = "https://raw.githubusercontent.com/Zyqvexon/q7vx2n9k4m8z/refs/heads/main/020.lua"

local function log(message)
    print("[SFA DEBUG] " .. tostring(message))
end

local function fail(message)
    warn("[SFA DEBUG] " .. tostring(message))
end

local function replaceOnce(source, oldText, newText, label)
    local first, last = string.find(source, oldText, 1, true)
    if not first then
        return nil, "Could not find patch target: " .. label
    end

    return string.sub(source, 1, first - 1)
        .. newText
        .. string.sub(source, last + 1)
end

log("Starting loader")
log("Current PlaceId: " .. tostring(game.PlaceId))

if type(loadstring) ~= "function" then
    fail("loadstring is unavailable in this executor")
    return
end

log("Downloading full script")
local downloadOk, source = pcall(function()
    return game:HttpGet(URL)
end)

if not downloadOk then
    fail("Download failed: " .. tostring(source))
    return
end

if type(source) ~= "string" or source == "" then
    fail("Downloaded source is empty or invalid")
    return
end

source = source:gsub("\r\n", "\n")
log("Download complete: " .. tostring(#source) .. " characters")

local patches = {
    {
        "PlaceId field",
        "    PlaceId = 134649509355224,\n",
        ""
    },
    {
        "IsCorrectPlace function",
        [[function AutoTapX2.IsCorrectPlace(placeId)
    return (tonumber(placeId) or game.PlaceId) == AutoTapX2.PlaceId
end
]],
        ""
    },
    {
        "PlaceId check inside Attach",
        [[    if not AutoTapX2.IsCorrectPlace(ctx.placeId) then
        return nil, "Wrong game place. Expected PlaceId " .. tostring(AutoTapX2.PlaceId)
    end
]],
        ""
    },
    {
        "Attach start diagnostic",
        [[function AutoTapX2.Attach(ctx)
    ctx = type(ctx) == "table" and ctx or {}
]],
        [[function AutoTapX2.Attach(ctx)
    ctx = type(ctx) == "table" and ctx or {}
    __SFA_DEBUG("Attach started")
]]
    },
    {
        "Rayfield load diagnostic",
        [[        local ok, library = pcall(function()
            return loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
        end)
]],
        [[        __SFA_DEBUG("Loading Rayfield library")
        local ok, library = pcall(function()
            return loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
        end)
]]
    },
    {
        "Rayfield loaded diagnostic",
        [[        Rayfield = library
    end

    local window = Rayfield:CreateWindow({]],
        [[        Rayfield = library
        __SFA_DEBUG("Rayfield library loaded")
    end

    __SFA_DEBUG("Creating Rayfield window")
    local window = Rayfield:CreateWindow({]]
    },
    {
        "Window created diagnostic",
        [[    })

    local mainTab = window:CreateTab("Main")]],
        [[    })
    __SFA_DEBUG("Rayfield window created")

    local mainTab = window:CreateTab("Main")]]
    },
    {
        "Protected final Attach call",
        [[local attached, attachError = AutoTapX2.Attach()
if not attached then
    warn("Snipe For Animal: " .. tostring(attachError))
end

return AutoTapX2]],
        [[local attachOk, attached, attachError = pcall(AutoTapX2.Attach)

if not attachOk then
    warn("[SFA DEBUG] Attach crashed: " .. tostring(attached))
elseif not attached then
    warn("[SFA DEBUG] Attach failed: " .. tostring(attachError))
else
    __SFA_DEBUG("UI attached successfully")
end

return AutoTapX2]]
    }
}

for _, patch in ipairs(patches) do
    local updated, err = replaceOnce(source, patch[2], patch[3], patch[1])
    if not updated then
        fail(err)
        fail("No code was executed because the downloaded file did not match the expected version")
        return
    end
    source = updated
    log("Patched: " .. patch[1])
end

local debugHeader = [[
local function __SFA_DEBUG(message)
    print("[SFA DEBUG] " .. tostring(message))
end
__SFA_DEBUG("Script body entered")
__SFA_DEBUG("PlaceId guard removed; current PlaceId=" .. tostring(game.PlaceId))
]]

source = debugHeader .. source
log("All patches applied")
log("Compiling script")

local compileOk, chunk, compileError = pcall(loadstring, source)
if not compileOk then
    fail("Compiler call failed: " .. tostring(chunk))
    return
end

if type(chunk) ~= "function" then
    fail("Compilation failed: " .. tostring(compileError or chunk))
    return
end

log("Compilation successful")
log("Executing full script")

local executeOk, result = pcall(chunk)
if not executeOk then
    fail("Runtime error: " .. tostring(result))
    return
end

log("Script execution returned successfully")
