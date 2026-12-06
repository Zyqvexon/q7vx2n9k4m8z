local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AutoTapX2 = {
    TabName = "Snipe For Animal",
    PlaceId = 134649509355224,
    Method = "handler",
    RemoteFallback = true,
    ScanInterval = 0.1,
    Enabled = false,
    Connection = nil,
    Taps = 0,
    Confirmed = 0,
    Unconfirmed = 0,
    Failed = 0,
    RemoteTaps = 0,
    LastTap = nil,
    LastTapName = nil,
    LastBoostBefore = nil,
    LastBoostAfter = nil,
    LastError = nil,
    LastSeen = nil,
    CurrentTap = nil,
    LastHandled = nil,
    AutoUpgradeFence = false,
    FenceUpgrades = 0,
    LastFenceUpgrade = nil,
    LastFenceError = nil,
    AutoUpgradeMannequin = false,
    MannequinUpgrades = 0,
    LastMannequinUpgrade = nil,
    LastMannequinError = nil,
    AutoBountyQuests = false,
    BountyClaims = 0,
    _lastBountyCheckAt = 0,
    LastBountyAction = nil,
    LastBountyError = nil,
    AntiAfk = false,
    LastAntiAfk = nil,
    _antiAfkConn = nil,
    AutoTrain = false,
    LastTrainAction = nil,
    LastTrainError = nil,
    AutoSell = false,
    SellRarities = {},
    SellSizes = {},
    SellMutations = {},
    SellRarityAll = false,
    LastSellAction = nil,
    LastSellError = nil,
    SellCount = 0,
    _lastSellAt = 0,
    _lastTrainAt = 0,
    _lastAction = 0,
    Window = nil,
    Tab = nil,
    StatusLabels = {},
}

local function getPlayerGui()
    local player = Players.LocalPlayer
    return player and player:FindFirstChild("PlayerGui")
end

local function getAfkGui()
    local playerGui = getPlayerGui()
    return playerGui and playerGui:FindFirstChild("AfkStation")
end

local function findTap()
    local afkGui = getAfkGui()
    return afkGui and afkGui:FindFirstChild("Tap")
end

local function getRemote(name)
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    return remotes and remotes:FindFirstChild(name)
end

local function attribute(name)
    local player = Players.LocalPlayer
    if not player then return nil end
    local ok, value = pcall(function()
        return player:GetAttribute(name)
    end)
    if ok then return value end
    return nil
end

local function money()
    local value = attribute("Money")
    return type(value) == "number" and value or 0
end

local function safeRequire(pathParts)
    local ok, result = pcall(function()
        local current = ReplicatedStorage
        for _, name in ipairs(pathParts) do
            current = current:WaitForChild(name)
        end
        return require(current)
    end)
    if ok then return result end
    return nil
end

function AutoTapX2.Tap(tap)
    local button = tap and tap:FindFirstChild("Button")
    if not button then
        return false, "Tap has no Button"
    end

    local ran = false
    local failures = {}

    if AutoTapX2.Method == "handler" and type(getconnections) == "function" then
        local ok, connections = pcall(getconnections, button.Activated)
        if ok and type(connections) == "table" then
            for index, connection in ipairs(connections) do
                local handler = connection and connection.Function
                if type(handler) == "function" then
                    local source, name = nil, nil
                    pcall(function()
                        local info = debug.getinfo(handler)
                        source = info and info.source
                        name = info and info.name
                    end)

                    local isGameTap = type(source) == "string"
                        and string.find(source, "Client.AfkStation", 1, true) ~= nil
                        and name == "tapped"

                    if isGameTap then
                        local called, err = pcall(handler, button)
                        if called then
                            ran = true
                        else
                            table.insert(failures, "handler #" .. tostring(index) .. ": " .. tostring(err))
                        end
                    end
                end
            end
        else
            table.insert(failures, "getconnections failed: " .. tostring(connections))
        end
    end

    if not ran and AutoTapX2.RemoteFallback then
        local remote = getRemote("AfkBoost")
        if remote then
            local fired, err = pcall(function() remote:FireServer() end)
            if fired then
                ran = true
                AutoTapX2.RemoteTaps += 1
                AutoTapX2.LastTapName = "AfkBoost:FireServer"
            else
                table.insert(failures, "AfkBoost:FireServer: " .. tostring(err))
            end
        else
            table.insert(failures, "Remotes.AfkBoost not found")
        end
    end

    if not ran then
        AutoTapX2.LastError = #failures > 0 and table.concat(failures, " | ") or "no handler matched"
        return false, AutoTapX2.LastError
    end

    if AutoTapX2.LastTapName ~= "AfkBoost:FireServer" then
        AutoTapX2.LastTapName = "Client.AfkStation.tapped"
    end

    return true
end

function AutoTapX2.Step()
    if not AutoTapX2.Enabled then return nil end

    local tap = findTap()
    AutoTapX2.CurrentTap = tap
    if not tap then return nil end
    if tap == AutoTapX2.LastHandled then return nil end

    AutoTapX2.LastHandled = tap
    AutoTapX2.LastSeen = os.clock()

    local before = attribute("AfkBoostUntil")
    AutoTapX2.LastBoostBefore = before

    local ok, reason = AutoTapX2.Tap(tap)
    if not ok then
        AutoTapX2.Failed += 1
        AutoTapX2.LastError = reason
        return false, reason
    end

    AutoTapX2.Taps += 1
    AutoTapX2.LastTap = os.clock()

    task.spawn(function()
        local deadline = os.clock() + 1
        while os.clock() < deadline do
            local now = attribute("AfkBoostUntil")
            if now ~= before and type(now) == "number" then
                AutoTapX2.LastBoostAfter = now
                AutoTapX2.Confirmed += 1
                return
            end
            task.wait(0.05)
        end
        AutoTapX2.Unconfirmed += 1
    end)

    return true
end

function AutoTapX2.Report()
    local boost = attribute("AfkBoostUntil")
    local active = false
    if type(boost) == "number" then
        active = boost > os.time()
    end
    return string.format(
        "taps=%d ok=%d unconfirmed=%d failed=%d remote=%d boost=%s",
        AutoTapX2.Taps,
        AutoTapX2.Confirmed,
        AutoTapX2.Unconfirmed,
        AutoTapX2.Failed,
        AutoTapX2.RemoteTaps,
        active and "ACTIVE" or "idle"
    )
end

function AutoTapX2.GetMyFarm()
    local farms = workspace:FindFirstChild("Farms")
    local lp = Players.LocalPlayer
    if not farms or not lp then return nil end
    for _, farm in ipairs(farms:GetChildren()) do
        if farm:GetAttribute("Owner") == lp.UserId then
            return farm
        end
    end
    return nil
end

function AutoTapX2.FenceStatusText()
    local farm = AutoTapX2.GetMyFarm()
    if not farm then return "fence: no farm" end
    local level = tonumber(farm:GetAttribute("Level")) or 1
    local maxLevel = tonumber(farm:GetAttribute("MaxLevel")) or 1
    local Farm = safeRequire({"Shared", "Farm"})
    local nextPrice = Farm and Farm.Prices and Farm.Prices[level + 1] or nil
    local priceText = nextPrice and tostring(nextPrice) or "MAX"
    return string.format("fence: lvl %d/%d next=%s upgrades=%d", level, maxLevel, priceText, AutoTapX2.FenceUpgrades)
end

function AutoTapX2.TryUpgradeFence()
    if not AutoTapX2.AutoUpgradeFence then return end
    local farm = AutoTapX2.GetMyFarm()
    if not farm then return end

    local level = tonumber(farm:GetAttribute("Level")) or 1
    local maxLevel = tonumber(farm:GetAttribute("MaxLevel")) or 1
    if level >= maxLevel then return end

    local Farm = safeRequire({"Shared", "Farm"})
    local nextPrice = Farm and Farm.Prices and Farm.Prices[level + 1]
    if type(nextPrice) ~= "number" then return end
    if money() < nextPrice then return end

    local remote = getRemote("FarmUpgrade")
    if not remote then
        AutoTapX2.LastFenceError = "FarmUpgrade remote missing"
        return
    end

    local ok, err = pcall(function()
        remote:FireServer()
    end)
    if ok then
        AutoTapX2.FenceUpgrades += 1
        AutoTapX2.LastFenceUpgrade = os.clock()
        AutoTapX2.LastFenceError = nil
    else
        AutoTapX2.LastFenceError = tostring(err)
    end
end

function AutoTapX2.MannequinStatusText()
    local AfkStation = safeRequire({"Shared", "AfkStation"})
    local lp = Players.LocalPlayer
    local level = AfkStation and AfkStation.level and lp and AfkStation.level(lp) or tonumber(attribute("AfkTargetLevel")) or 0
    local nextInfo = AfkStation and AfkStation.after and AfkStation.after(level) or nil
    local nextPrice = nextInfo and nextInfo.Price or nil
    local priceText = nextPrice and tostring(nextPrice) or "MAX"
    local training = attribute("AfkTraining") and "training" or "idle"
    return string.format("mannequin: lvl %s next=%s %s upgrades=%d", tostring(level), priceText, training, AutoTapX2.MannequinUpgrades)
end

function AutoTapX2.TryUpgradeMannequin()
    if not AutoTapX2.AutoUpgradeMannequin then return end
    local lp = Players.LocalPlayer
    if not lp then return end

    local AfkStation = safeRequire({"Shared", "AfkStation"})
    local level = AfkStation and AfkStation.level and AfkStation.level(lp) or tonumber(attribute("AfkTargetLevel")) or 0
    local nextInfo = AfkStation and AfkStation.after and AfkStation.after(level) or nil
    local nextPrice = nextInfo and nextInfo.Price
    if type(nextPrice) ~= "number" then return end
    if money() < nextPrice then return end

    local remote = getRemote("AfkUpgrade")
    if not remote then
        AutoTapX2.LastMannequinError = "AfkUpgrade remote missing"
        return
    end

    local ok, err = pcall(function()
        remote:FireServer()
    end)
    if ok then
        AutoTapX2.MannequinUpgrades += 1
        AutoTapX2.LastMannequinUpgrade = os.clock()
        AutoTapX2.LastMannequinError = nil
    else
        AutoTapX2.LastMannequinError = tostring(err)
    end
end

function AutoTapX2.GetQuestState()
    local lp = Players.LocalPlayer
    if not lp then return nil end
    local raw = lp:GetAttribute("DailyQuests")
    if type(raw) ~= "string" or raw == "" then return nil end
    local ok, decoded = pcall(function()
        return game:GetService("HttpService"):JSONDecode(raw)
    end)
    if ok and type(decoded) == "table" then return decoded end
    return nil
end


function AutoTapX2.GetQuestSummary()
    local state = AutoTapX2.GetQuestState()
    if not state then return "quests: no state" end
    local slots = type(state.Slots) == "table" and state.Slots or {}
    local done = 0
    for _, slot in ipairs(slots) do
        local got = tonumber(slot.Got) or 0
        local goal = tonumber(slot.Goal) or 1
        if got >= goal then done += 1 end
    end
    local claimed = tonumber(state.Claimed) or 0
    local rewards = 3
    local Quests = safeRequire({"Shared", "Quests"})
    if Quests and type(Quests.Rewards) == "table" then rewards = #Quests.Rewards end
    return string.format("quests: %d/%d done claimed=%d/%d intro=%s", done, #slots, claimed, rewards, tostring(state.Intro))
end

function AutoTapX2.BountyStatusText()
    local summary = AutoTapX2.GetQuestSummary()
    local act = AutoTapX2.LastBountyAction or "-"
    local err = AutoTapX2.LastBountyError
    if err and err ~= "" then
        return summary .. " | err=" .. tostring(err)
    end
    return summary .. " | last=" .. tostring(act) .. " claims=" .. tostring(AutoTapX2.BountyClaims or 0)
end

function AutoTapX2.GetHRP()
    local lp = Players.LocalPlayer
    local char = lp and lp.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

function AutoTapX2.GetInventoryModule()
    local lp = Players.LocalPlayer
    local ps = lp and lp:FindFirstChild("PlayerScripts")
    local client = ps and ps:FindFirstChild("Client")
    local inv = client and client:FindFirstChild("Inventory")
    if not inv then return nil end
    local ok, mod = pcall(require, inv)
    if ok then return mod end
    return nil
end

function AutoTapX2.GetPetSellCandidates()
    local lp = Players.LocalPlayer
    if not lp then return {} end
    local inv = AutoTapX2.GetInventoryModule()
    local list = {}
    if inv and type(inv.state) == "table" then
        local pets = inv.state.pets or inv.state.Pets or inv.state.inventory
        if type(pets) == "table" then
            for _, p in pairs(pets) do
                if type(p) == "table" then table.insert(list, p) end
            end
        end
    end
    if #list == 0 then
        local raw = lp:GetAttribute("EquippedPets")
        if type(raw) == "string" and raw ~= "" then
            for entry in string.gmatch(raw, "([^,]+)") do
                local id,name,mut,sz,price = string.match(entry, "^([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)")
                if id then
                    table.insert(list, {Id=id, Animal=name, Mutation=mut, Scale=tonumber(sz), Sell=tonumber(price), Equipped=true})
                end
            end
        end
    end
    return list
end

function AutoTapX2._petTier(name)
    local Eggs = safeRequire({"Shared", "Eggs"})
    if Eggs and Eggs.tierOf and type(name) == "string" and name ~= "" then
        local ok,t = pcall(function() return Eggs.tierOf(name) end)
        if ok then return t end
    end
    return nil
end

function AutoTapX2._sizeLabel(v)
    local n = tonumber(v)
    local map = {[1]="Tiny",[2]="Small",[3]="Normal",[4]="Big",[5]="Huge",[6]="Giant"}
    if n and map[n] then return map[n] end
    if type(v)=="string" and v~="" then return v end
    return tostring(v)
end

function AutoTapX2.TryAutoBountyQuests()
    if not AutoTapX2.AutoBountyQuests then return end
    local now = os.clock()
    if (now - (AutoTapX2._lastBountyCheckAt or 0)) < 2.0 then return end
    AutoTapX2._lastBountyCheckAt = now

    local lp = Players.LocalPlayer
    if not lp then return end
    local raw = lp:GetAttribute("DailyQuests")
    if type(raw) ~= "string" or raw == "" then
        AutoTapX2.LastBountyAction = "No quest data"
        return
    end
    local HttpService = game:GetService("HttpService")
    local okJ, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if not okJ or type(data) ~= "table" then
        AutoTapX2.LastBountyError = "quest decode failed"
        return
    end

    local slots = data.Slots
    local claimed = tonumber(data.Claimed) or 0
    if type(slots) ~= "table" then
        AutoTapX2.LastBountyAction = "No slots"
        return
    end

    local rem = ReplicatedStorage:FindFirstChild("Remotes")
    local bounty = rem and rem:FindFirstChild("Bounty")
    if not bounty then
        AutoTapX2.LastBountyError = "Bounty remote missing"
        return
    end

    local did = false
    for i, slot in ipairs(slots) do
        if type(slot) == "table" then
            local got = tonumber(slot.Got) or 0
            local goal = tonumber(slot.Goal) or 0
            local done = goal > 0 and got >= goal
            local isClaimed = i <= claimed
            if done and not isClaimed then
                local okF, errF = pcall(function() bounty:FireServer("Reward", i) end)
                if okF then
                    AutoTapX2.BountyClaims = (tonumber(AutoTapX2.BountyClaims) or 0) + 1
                    AutoTapX2.LastBountyAction = "Claimed quest " .. tostring(i)
                    AutoTapX2.LastBountyError = nil
                    did = true
                else
                    AutoTapX2.LastBountyError = tostring(errF)
                end
                task.wait(0.15)
            end
        end
    end

    if not did then
        local allDone = true
        for _, slot in ipairs(slots) do
            if type(slot) == "table" then
                local got = tonumber(slot.Got) or 0
                local goal = tonumber(slot.Goal) or 0
                if not (goal > 0 and got >= goal) then allDone = false break end
            end
        end
        if claimed >= #slots and #slots > 0 then
            AutoTapX2.LastBountyAction = "All claimed"
        elseif allDone then
            AutoTapX2.LastBountyAction = "Waiting for claim state"
        else
            AutoTapX2.LastBountyAction = "In progress (" .. tostring(claimed) .. "/" .. tostring(#slots) .. " claimed)"
        end
        AutoTapX2.LastBountyError = nil
    end
end

function AutoTapX2._normalizeSelection(list)
    local out = {}
    if type(list) ~= "table" then return out end
    local hasAll = false
    for _, v in ipairs(list) do
        if v == "All" then hasAll = true end
        if type(v) == "string" and v ~= "" and v ~= "All" then
            table.insert(out, v)
        end
    end
    if hasAll then return {} end
    return out
end

function AutoTapX2._matchesSelection(value, selectedList)
    if type(selectedList) ~= "table" or #selectedList == 0 then return true end
    for _, v in ipairs(selectedList) do
        if v == "All" or v == value then return true end
        if type(v)=="string" and type(value)=="string" and string.lower(v)==string.lower(value) then return true end
    end
    return false
end

function AutoTapX2.TryAutoSell()
    if not AutoTapX2.AutoSell then return end
    local now = os.clock()
    if (now - (AutoTapX2._lastSellAt or 0)) < 0.2 then return end
    local inv = AutoTapX2.GetInventoryModule()
    if not (inv and type(inv.send) == "function") then
        AutoTapX2.LastSellError = "Inventory module unavailable"
        return
    end
    local rawR = AutoTapX2.SellRarities or {}
    local rawS = AutoTapX2.SellSizes or {}
    local rawM = AutoTapX2.SellMutations or {}
    local rar = AutoTapX2._normalizeSelection(rawR)
    local sizes = AutoTapX2._normalizeSelection(rawS)
    local muts = AutoTapX2._normalizeSelection(rawM)
    local function hasAnySelection(t)
      if type(t)~="table" then return false end
      for _,v in ipairs(t) do if v~=nil and v~="" then return true end end
      return false
    end
    local rarityAll = AutoTapX2.SellRarityAll == true
    if not rarityAll then
      for _,v in ipairs(rawR) do if v=="All" then rarityAll=true break end end
    end
    if not (rarityAll or hasAnySelection(rawR) or hasAnySelection(rawS) or hasAnySelection(rawM)) then
        AutoTapX2.LastSellError = "select at least one filter"
        return
    end
    if rarityAll then rar = {} sizes = {} muts = {} end
    if #sizes == 0 then sizes = {} end
    if #muts == 0 then muts = {} end

    local pets = AutoTapX2.GetPetSellCandidates()
    local sold = 0
    local tried = 0
    for _, p in ipairs(pets) do
        local name = p.Animal or p.animal or p.name or p.Name or p.pet or p.Pet
        local tier = AutoTapX2._petTier(name)
        local mut = p.Mutation or p.mutation or p.mut
        if mut == "" or mut == nil then mut = "Normal" end
        local sizeRaw = p.Scale or p.scale or p.Size or p.size
        local sizeLabel = AutoTapX2._sizeLabel(sizeRaw)
        local id = p.Id or p.id or p.uid
        local equipped = (p.Equipped == true) or (p.equipped == true)

        local okR = (#rar == 0) or AutoTapX2._matchesSelection(tier, rar) or AutoTapX2._matchesSelection(name, rar)
        local okS = (#sizes == 0) or AutoTapX2._matchesSelection(sizeLabel, sizes) or AutoTapX2._matchesSelection(tostring(sizeRaw), sizes)
        local okM = (#muts == 0) or AutoTapX2._matchesSelection(mut, muts) or ((mut=="Normal" or mut=="None") and (AutoTapX2._matchesSelection("Normal", muts) or AutoTapX2._matchesSelection("None", muts)))

        if okR and okS and okM and id ~= nil and not equipped then
            tried += 1
            local okSell, errSell = pcall(function() return inv.send("Sell", id) end)
            if okSell then
                sold += 1
            else
                AutoTapX2.LastSellError = tostring(errSell)
            end
        end
    end
    AutoTapX2._lastSellAt = os.clock()
    AutoTapX2.LastSellAction = "sold " .. tostring(sold) .. "/" .. tostring(tried) .. " pets"
    if sold > 0 then AutoTapX2.LastSellError = nil end
    AutoTapX2.SellCount = (AutoTapX2.SellCount or 0) + sold
end

function AutoTapX2.GetMyAfkStation()
    local lp = Players.LocalPlayer
    if not lp then return nil end
    local stations = workspace:FindFirstChild("AfkStations")
    if not stations then return nil end
    local mine = stations:FindFirstChild(tostring(lp.UserId))
    if mine then return mine end
    for _, s in ipairs(stations:GetChildren()) do
        if s.Name == tostring(lp.UserId) then return s end
    end
    return nil
end

function AutoTapX2.TryAutoTrain()
    if not AutoTapX2.AutoTrain then return end
    local lp = Players.LocalPlayer
    if not lp then return end
    local now = os.clock()
    if (now - (AutoTapX2._lastTrainAt or 0)) < 1.0 then return end
    if lp:GetAttribute("AfkTraining") == true then
        AutoTapX2.LastTrainAction = "already training"
        AutoTapX2._lastTrainAt = now
        return
    end
    local station = AutoTapX2.GetMyAfkStation()
    local hrp = AutoTapX2.GetHRP()
    if not station or not hrp then
        AutoTapX2.LastTrainError = "no station/hrp"
        return
    end
    local target = nil
    local zone = station:FindFirstChild("Zone")
    if zone then
        local part = zone:FindFirstChildWhichIsA("BasePart", true)
        if part then target = part.CFrame + Vector3.new(0, 3, 0) end
    end
    if not target then
        local man = station:FindFirstChild("Mannequin")
        if man then
            local okP, pivot = pcall(function() return man:GetPivot() end)
            if okP then target = pivot + Vector3.new(0, 0, 4) end
        end
    end
    if target then
        pcall(function() hrp.CFrame = target end)
        AutoTapX2.LastTrainAction = "teleported to AfkStation"
        AutoTapX2.LastTrainError = nil
    else
        AutoTapX2.LastTrainError = "no station target"
    end
    AutoTapX2._lastTrainAt = os.clock()
end

function AutoTapX2.IsCorrectPlace(placeId)
    return (tonumber(placeId) or game.PlaceId) == AutoTapX2.PlaceId
end

function AutoTapX2.SetAntiAfk(enabled)
    AutoTapX2.AntiAfk = enabled and true or false
    if AutoTapX2._antiAfkConn then
        pcall(function() AutoTapX2._antiAfkConn:Disconnect() end)
        AutoTapX2._antiAfkConn = nil
    end
    if not AutoTapX2.AntiAfk then
        AutoTapX2.LastAntiAfk = "off"
        return
    end
    local lp = Players.LocalPlayer
    if not lp then
        AutoTapX2.LastAntiAfk = "no player"
        return
    end
    local vu = nil
    pcall(function() vu = game:GetService("VirtualUser") end)
    AutoTapX2._antiAfkConn = lp.Idled:Connect(function()
        pcall(function()
            if vu then
                vu:CaptureController()
                vu:ClickButton2(Vector2.new())
            end
        end)
        AutoTapX2.LastAntiAfk = os.date("%H:%M:%S")
    end)
    AutoTapX2.LastAntiAfk = "on"
end

function AutoTapX2._stopIfIdle()
    if AutoTapX2.Enabled
        or AutoTapX2.AutoUpgradeFence
        or AutoTapX2.AutoUpgradeMannequin
        or AutoTapX2.AutoBountyQuests
        or AutoTapX2.AutoTrain
        or AutoTapX2.AutoSell then
        return
    end

    if AutoTapX2.Connection then
        pcall(function()
            AutoTapX2.Connection:Disconnect()
        end)
        AutoTapX2.Connection = nil
    end

    AutoTapX2.CurrentTap = nil
end

function AutoTapX2.StepAll()
    if AutoTapX2.Enabled then
        local ok, err = pcall(AutoTapX2.Step)
        if not ok then
            AutoTapX2.LastError = tostring(err)
        end
    end

    local now = os.clock()
    if now - (AutoTapX2._lastAction or 0) < 0.5 then
        return
    end
    AutoTapX2._lastAction = now

    if AutoTapX2.AutoUpgradeFence then
        local ok, err = pcall(AutoTapX2.TryUpgradeFence)
        if not ok then AutoTapX2.LastFenceError = tostring(err) end
    end

    if AutoTapX2.AutoUpgradeMannequin then
        local ok, err = pcall(AutoTapX2.TryUpgradeMannequin)
        if not ok then AutoTapX2.LastMannequinError = tostring(err) end
    end

    if AutoTapX2.AutoBountyQuests then
        local ok, err = pcall(AutoTapX2.TryAutoBountyQuests)
        if not ok then AutoTapX2.LastBountyError = tostring(err) end
    end

    if AutoTapX2.AutoTrain then
        local ok, err = pcall(AutoTapX2.TryAutoTrain)
        if not ok then AutoTapX2.LastTrainError = tostring(err) end
    end

    if AutoTapX2.AutoSell then
        local ok, err = pcall(AutoTapX2.TryAutoSell)
        if not ok then AutoTapX2.LastSellError = tostring(err) end
    end

    if AutoTapX2._updateStatus then
        pcall(AutoTapX2._updateStatus)
    end
end

function AutoTapX2.Start(opts)
    opts = type(opts) == "table" and opts or {}
    if opts.method then AutoTapX2.Method = tostring(opts.method) end
    if opts.remoteFallback ~= nil then AutoTapX2.RemoteFallback = opts.remoteFallback and true or false end
    if opts.scanInterval then
        AutoTapX2.ScanInterval = math.max(0.03, tonumber(opts.scanInterval) or 0.1)
    end

    AutoTapX2.Enabled = true
    AutoTapX2.LastHandled = nil
    AutoTapX2.CurrentTap = nil
    return AutoTapX2.EnsureLoop()
end

function AutoTapX2.Stop()
    AutoTapX2.Enabled = false
    AutoTapX2._stopIfIdle()
    if AutoTapX2._updateStatus then pcall(AutoTapX2._updateStatus) end
    return true
end

function AutoTapX2.EnsureLoop()
    if AutoTapX2.Connection then return true end

    local accumulator = 0
    AutoTapX2.Connection = RunService.Heartbeat:Connect(function(dt)
        accumulator += dt
        if accumulator < AutoTapX2.ScanInterval then return end
        accumulator = 0

        local ok, err = pcall(AutoTapX2.StepAll)
        if not ok then AutoTapX2.LastError = tostring(err) end
    end)

    return true
end


function AutoTapX2.Attach(ctx)
    ctx = type(ctx) == "table" and ctx or {}

    if not AutoTapX2.IsCorrectPlace(ctx.placeId) then
        return nil, "Wrong game place. Expected PlaceId " .. tostring(AutoTapX2.PlaceId)
    end

    local Rayfield = ctx.Rayfield
    if type(Rayfield) ~= "table" then
        local ok, library = pcall(function()
            return loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
        end)
        if not ok or type(library) ~= "table" then
            return nil, "Rayfield failed to load: " .. tostring(library)
        end
        Rayfield = library
    end

    local window = Rayfield:CreateWindow({
        Name = "Snipe For Animal",
        Icon = 0,
        LoadingTitle = "Snipe For Animal",
        LoadingSubtitle = "Rayfield Interface",
        Theme = "Default",
        ConfigurationSaving = {
            Enabled = false,
        },
        Discord = {
            Enabled = false,
        },
        KeySystem = false,
    })

    local mainTab = window:CreateTab("Main")
    local utilityTab = window:CreateTab("Utility")

    mainTab:CreateSection("AFK & Progress")
    local tapStatus = mainTab:CreateLabel(AutoTapX2.Report())
    local fenceStatus = mainTab:CreateLabel(AutoTapX2.FenceStatusText())
    local mannequinStatus = mainTab:CreateLabel(AutoTapX2.MannequinStatusText())
    local bountyStatus = mainTab:CreateLabel(AutoTapX2.BountyStatusText())
    local trainStatus = mainTab:CreateLabel("Train: idle")
    local antiAfkStatus
    local sellStatus

    local function updateStatus()
        pcall(function() tapStatus:Set(AutoTapX2.Report()) end)
        pcall(function() fenceStatus:Set(AutoTapX2.FenceStatusText()) end)
        pcall(function() mannequinStatus:Set(AutoTapX2.MannequinStatusText()) end)
        pcall(function() bountyStatus:Set(AutoTapX2.BountyStatusText()) end)
        pcall(function()
            local player = Players.LocalPlayer
            local training = player and player:GetAttribute("AfkTraining")
            local message = "Train: " .. tostring(AutoTapX2.LastTrainAction or "idle")
            if AutoTapX2.LastTrainError then
                message ..= " | error: " .. tostring(AutoTapX2.LastTrainError)
            end
            message ..= " | active: " .. tostring(training == true)
            trainStatus:Set(message)
        end)
        pcall(function()
            local message = "Anti AFK: " .. tostring(AutoTapX2.LastAntiAfk or "off")
            antiAfkStatus:Set(message)
        end)
        pcall(function()
            local message = "Auto Sell: " .. tostring(AutoTapX2.LastSellAction or "idle")
            if AutoTapX2.LastSellError then
                message ..= " | error: " .. tostring(AutoTapX2.LastSellError)
            end
            message ..= " | total: " .. tostring(AutoTapX2.SellCount or 0)
            sellStatus:Set(message)
        end)
    end

    AutoTapX2._updateStatus = updateStatus

    local function setLoopFeature(property, enabled)
        AutoTapX2[property] = enabled == true
        if enabled then
            AutoTapX2.EnsureLoop()
        else
            AutoTapX2._stopIfIdle()
        end
        updateStatus()
    end

    mainTab:CreateToggle({
        Name = "Auto AFK Tap",
        CurrentValue = AutoTapX2.Enabled,
        Flag = "SFA_AutoTap",
        Callback = function(value)
            AutoTapX2.Enabled = value == true
            if value then
                AutoTapX2.LastHandled = nil
                AutoTapX2.EnsureLoop()
            else
                AutoTapX2._stopIfIdle()
            end
            updateStatus()
        end,
    })

    mainTab:CreateToggle({
        Name = "Auto Train",
        CurrentValue = AutoTapX2.AutoTrain,
        Flag = "SFA_AutoTrain",
        Callback = function(value)
            setLoopFeature("AutoTrain", value)
        end,
    })

    mainTab:CreateToggle({
        Name = "Auto Upgrade Fence",
        CurrentValue = AutoTapX2.AutoUpgradeFence,
        Flag = "SFA_Fence",
        Callback = function(value)
            setLoopFeature("AutoUpgradeFence", value)
        end,
    })

    mainTab:CreateToggle({
        Name = "Auto Upgrade Mannequin",
        CurrentValue = AutoTapX2.AutoUpgradeMannequin,
        Flag = "SFA_Mannequin",
        Callback = function(value)
            setLoopFeature("AutoUpgradeMannequin", value)
        end,
    })

    mainTab:CreateToggle({
        Name = "Auto Quests",
        CurrentValue = AutoTapX2.AutoBountyQuests,
        Flag = "SFA_AutoQuests",
        Callback = function(value)
            setLoopFeature("AutoBountyQuests", value)
        end,
    })

    utilityTab:CreateSection("Utility")
    antiAfkStatus = utilityTab:CreateLabel("Anti AFK: off")
    sellStatus = utilityTab:CreateLabel("Auto Sell: idle")

    utilityTab:CreateToggle({
        Name = "Anti AFK",
        CurrentValue = AutoTapX2.AntiAfk,
        Flag = "SFA_AntiAfk",
        Callback = function(value)
            AutoTapX2.SetAntiAfk(value)
            updateStatus()
        end,
    })

    utilityTab:CreateToggle({
        Name = "Auto Sell Pets",
        CurrentValue = AutoTapX2.AutoSell,
        Flag = "SFA_AutoSell",
        Callback = function(value)
            setLoopFeature("AutoSell", value)
        end,
    })

    utilityTab:CreateDropdown({
        Name = "Sell Rarity",
        Options = {"All", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret"},
        CurrentOption = AutoTapX2.SellRarities,
        MultipleOptions = true,
        Flag = "SFA_SellRarity",
        Callback = function(values)
            local selected = type(values) == "table" and values or {values}
            AutoTapX2.SellRarityAll = table.find(selected, "All") ~= nil
            AutoTapX2.SellRarities = AutoTapX2._normalizeSelection(selected)
            updateStatus()
        end,
    })

    utilityTab:CreateDropdown({
        Name = "Sell Size",
        Options = {"Tiny", "Small", "Normal", "Big", "Huge", "Giant"},
        CurrentOption = AutoTapX2.SellSizes,
        MultipleOptions = true,
        Flag = "SFA_SellSize",
        Callback = function(values)
            local selected = type(values) == "table" and values or {values}
            AutoTapX2.SellSizes = AutoTapX2._normalizeSelection(selected)
            updateStatus()
        end,
    })

    utilityTab:CreateDropdown({
        Name = "Sell Mutation",
        Options = {"Normal", "Silver", "Gold", "Diamond", "Rainbow", "Frost"},
        CurrentOption = AutoTapX2.SellMutations,
        MultipleOptions = true,
        Flag = "SFA_SellMutation",
        Callback = function(values)
            local selected = type(values) == "table" and values or {values}
            local normalized = AutoTapX2._normalizeSelection(selected)
            local output = {}
            for _, value in ipairs(normalized) do
                if value == "Normal" then
                    table.insert(output, "None")
                    table.insert(output, "Normal")
                else
                    table.insert(output, value)
                end
            end
            AutoTapX2.SellMutations = output
            updateStatus()
        end,
    })

    AutoTapX2.Window = window
    AutoTapX2.Tab = mainTab
    AutoTapX2.StatusLabels = {
        Tap = tapStatus,
        Fence = fenceStatus,
        Mannequin = mannequinStatus,
        Bounty = bountyStatus,
        Train = trainStatus,
        AntiAfk = antiAfkStatus,
        Sell = sellStatus,
    }

    local genv = type(getgenv) == "function" and getgenv() or _G
    genv.AutoTapX2 = AutoTapX2

    updateStatus()
    if ctx.autoStart == true then
        AutoTapX2.EnsureLoop()
    end

    return {
        Rayfield = Rayfield,
        Window = window,
        MainTab = mainTab,
        UtilityTab = utilityTab,
    }
end

setmetatable(AutoTapX2, {
    __call = function(_, opts)
        return AutoTapX2.Start(opts)
    end,
})

local attached, attachError = AutoTapX2.Attach()
if not attached then
    warn("Snipe For Animal: " .. tostring(attachError))
end

return AutoTapX2
