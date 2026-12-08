
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))()

local Window = Rayfield:CreateWindow({
    name = "Catch a Sandworm",
    subtitle = "by Ovei",
    sidebarLayout = true,
})

local MainTab = Window:CreateTab({
    name = "Main",
    icon = "house",
})

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

local LOOP_DELAY = 0.25
local Enabled = {}
local Running = {}

local function getActionRemote()
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local action = remotes and remotes:FindFirstChild("Action")

    if action and action:IsA("RemoteEvent") then
        return action
    end

    return nil
end

local function getBonusTapButton()
    local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    local hud = playerGui and playerGui:FindFirstChild("Hud")
    local bonus = hud and hud:FindFirstChild("Bonus")

    return bonus and bonus:FindFirstChild("Tap")
end

local function fireGuiButton(button)
    if not button then
        return false
    end

    return pcall(function()
        if type(firesignal) == "function" then
            if button:IsA("GuiButton") then
                for _, signalName in ipairs({
                    "Activated",
                    "MouseButton1Click",
                    "MouseButton1Down"
                }) do
                    local signal = button[signalName]

                    if signal then
                        pcall(firesignal, signal)
                    end
                end
            end
        elseif button:IsA("GuiButton") then
            button:Activate()
        end
    end)
end

local function runLoop(name, state, callback)
    Enabled[name] = state

    if not state or Running[name] then
        return
    end

    Running[name] = true

    task.spawn(function()
        while Enabled[name] do
            pcall(callback)
            task.wait(LOOP_DELAY)
        end

        Running[name] = false
    end)
end

local function instantWorm()
    local remote = getActionRemote()

    if remote then
        remote:FireServer("Land", math.huge, false, 1)
    end
end

local function equipBest()
    local remote = getActionRemote()

    if remote then
        remote:FireServer("EquipBest")
    end
end

local function upgradeAll()
    local remote = getActionRemote()

    if remote then
        remote:FireServer("UpgradeRack")
        remote:FireServer("UpgradePen")
    end
end

local function trainBonus()
    fireGuiButton(getBonusTapButton())
end

MainTab:CreateSection({
    name = "Sandworm",
})

MainTab:CreateToggle({
    name = "Instant Worm",
    flag = "InstantWormToggle",
    value = false,
    callback = function(value)
        runLoop("InstantWorm", value, instantWorm)
    end,
})

MainTab:CreateSection({
    name = "Equipment & Upgrades",
})

MainTab:CreateToggle({
    name = "Equip Best",
    flag = "EquipBestToggle",
    value = false,
    callback = function(value)
        runLoop("EquipBest", value, equipBest)
    end,
})

MainTab:CreateToggle({
    name = "Upgrade All",
    flag = "UpgradeAllToggle",
    value = false,
    callback = function(value)
        runLoop("UpgradeAll", value, upgradeAll)
    end,
})

MainTab:CreateSection({
    name = "Bonus",
})

MainTab:CreateToggle({
    name = "Train Bonus",
    flag = "TrainBonusToggle",
    value = false,
    callback = function(value)
        runLoop("TrainBonus", value, trainBonus)
    end,
})
