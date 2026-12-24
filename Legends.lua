-- 基础服务定义
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

local function GetCamera()
    return Workspace.CurrentCamera
end

-- 安全加载 UI 库
local UI_Library_URL = "https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"
local Library
do
    local ok, src = pcall(function()
        return game:HttpGet(UI_Library_URL)
    end)
    if not ok or type(src) ~= "string" or src == "" then
        warn("[速度传奇] WindUI 下载失败，请检查网络或链接")
        return
    end
    local ok2, res = pcall(function()
        return loadstring(src)()
    end)
    if not ok2 or not res then
        warn("[速度传奇] WindUI 加载失败: " .. tostring(res))
        return
    end
    Library = res
end

-- ============================================================
-- 创建窗口
-- ============================================================
local Window = Library:CreateWindow({
    ["Folder"] = "MyTestHub",
    ["Title"] = "速度传奇",
    ["Author"] = "作者：无解",
    ["Icon"] = "rbxassetid://7734068321",
    HideSearchBar = false,
    User = {
        Enabled = true,
        Anonymous = false,
        Callback = function()
            local player = game.Players.LocalPlayer
            print("用户名: " .. player.Name)
            print("显示名: " .. player.DisplayName)
            print("用户ID: " .. player.UserId)
        end
    }
})

local function FindMainContainer()
    local container = nil
    if Window and Window.UIElements then
        container = Window.UIElements.Main or Window.UIElements.MainContainer
    end
    if not container then
        local root = game:GetService("CoreGui")
        local folder = root:FindFirstChild("MyTestHub") or root
        for _, v in ipairs(folder:GetDescendants()) do
            if v:IsA("Frame") and (v.Name == "Main" or v.Name == "MainFrame" or v.Name == "Window") then
                container = v
                break
            end
        end
    end
    return container
end

-------------------------------------------------------------------------
-- Tab 定义
-------------------------------------------------------------------------
local Tab_General = Window:Tab({
    ["Locked"] = false,
    ["Title"] = " 功能",
})

-- ============================================================
-- 速度传奇：极速收集球（Toggle 独立开关）
-- ============================================================
do
    local ZONE = "City"
    local TELEPORT_OFFSET = Vector3.new(0, 2, 0)

    local rEvents = ReplicatedStorage:WaitForChild("rEvents", 10)
    local orbEvent = rEvents and rEvents:WaitForChild("orbEvent", 10)
    if not orbEvent then
        warn("[速度传奇] 未找到 ReplicatedStorage.rEvents.orbEvent")
        return
    end

    local state = {
        ["Red Orb"] = false,
        ["Yellow Orb"] = false,
        ["Blue Orb"] = false,
        ["Orange Orb"] = false,
        ["Gem"] = false,
    }
    local threads = {}
    local tokens = {}

    local function getCharacter()
        local char = LocalPlayer.Character
        return char, char and char:FindFirstChild("HumanoidRootPart")
    end

    local function isPlayerObj(obj)
        local char = LocalPlayer.Character
        if char and (obj == char or obj:IsDescendantOf(char)) then return true end
        if Players:GetPlayerFromCharacter(obj) ~= nil then return true end
        return false
    end

    local function getTargetPart(obj)
        if not obj or not obj.Parent then return nil end
        if obj:IsA("BasePart") then return obj end
        if obj:IsA("Model") then
            return obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
        end
        return nil
    end

    local function matchOrb(obj, orbType)
        if not obj or not obj.Parent then return false end
        if isPlayerObj(obj) then return false end
        if not (obj:IsA("BasePart") or obj:IsA("Model")) then return false end

        local n = string.lower(obj.Name)

        if orbType == "Red Orb" then
            return n == "red orb" or n == "redorb" or n == "red_orb"
                or (n:find("red", 1, true) and n:find("orb", 1, true))
        elseif orbType == "Yellow Orb" then
            return n == "yellow orb" or n == "yelloworb" or n == "yellow_orb"
                or (n:find("yellow", 1, true) and n:find("orb", 1, true))
        elseif orbType == "Blue Orb" then
            return n == "blue orb" or n == "blueorb" or n == "blue_orb"
                or (n:find("blue", 1, true) and n:find("orb", 1, true))
        elseif orbType == "Orange Orb" then
            return n == "orange orb" or n == "orangeorb" or n == "orange_orb"
                or (n:find("orange", 1, true) and n:find("orb", 1, true))
        elseif orbType == "Gem" then
            return n == "gem" or n:find("gem", 1, true)
        end
        return false
    end

    local function findOrbsByType(orbType, originPos)
        local list = {}
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if matchOrb(obj, orbType) then
                local part = getTargetPart(obj)
                if part and part.Transparency < 1 then
                    local d = originPos and (part.Position - originPos).Magnitude or 0
                    table.insert(list, { obj = obj, part = part, dist = d })
                end
            end
        end
        table.sort(list, function(a, b) return a.dist < b.dist end)
        return list
    end

    local function collectOnce(orbType, item, root)
        if not item or not item.part or not item.part.Parent or item.part.Transparency >= 1 then
            return false
        end

        pcall(function()
            root.Anchored = false
            root.AssemblyLinearVelocity = Vector3.zero
            root.Velocity = Vector3.zero
            root.RotVelocity = Vector3.zero
            root.CFrame = CFrame.new(item.part.Position + TELEPORT_OFFSET)
        end)

        pcall(function()
            orbEvent:FireServer("collectOrb", orbType, ZONE)
        end)

        if type(firetouchinterest) == "function" and item.part and item.part.Parent then
            pcall(function() firetouchinterest(root, item.part, true) end)
            pcall(function() firetouchinterest(root, item.part, false) end)
        end

        return true
    end

    local function startLoop(orbType)
        if state[orbType] then return end
        state[orbType] = true
        tokens[orbType] = (tokens[orbType] or 0) + 1
        local myToken = tokens[orbType]

        threads[orbType] = task.spawn(function()
            while state[orbType] and tokens[orbType] == myToken do
                local char, root = getCharacter()
                if not root then
                    RunService.Heartbeat:Wait()
                else
                    local list = findOrbsByType(orbType, root.Position)
                    if #list > 0 then
                        for _, item in ipairs(list) do
                            if not state[orbType] or tokens[orbType] ~= myToken then break end
                            local _, r = getCharacter()
                            if not r then break end
                            collectOnce(orbType, item, r)
                            RunService.Heartbeat:Wait()
                        end
                    else
                        RunService.Heartbeat:Wait()
                    end
                end
            end
        end)
    end

    local function stopLoop(orbType)
        if not state[orbType] then return end
        state[orbType] = false
        tokens[orbType] = (tokens[orbType] or 0) + 1
        if threads[orbType] then
            task.cancel(threads[orbType])
            threads[orbType] = nil
        end
    end

    -- 5 个独立 Toggle
    Tab_General:Toggle({
        ["Title"] = "收集红球",
        ["Callback"] = function(Enabled)
            if Enabled then startLoop("Red Orb") else stopLoop("Red Orb") end
        end
    })

    Tab_General:Toggle({
        ["Title"] = "收集黄球",
        ["Callback"] = function(Enabled)
            if Enabled then startLoop("Yellow Orb") else stopLoop("Yellow Orb") end
        end
    })

    Tab_General:Toggle({
        ["Title"] = "收集GEM",
        ["Callback"] = function(Enabled)
            if Enabled then startLoop("Gem") else stopLoop("Gem") end
        end
    })

    Tab_General:Toggle({
        ["Title"] = "收集篮球",
        ["Callback"] = function(Enabled)
            if Enabled then startLoop("Blue Orb") else stopLoop("Blue Orb") end
        end
    })

    Tab_General:Toggle({
        ["Title"] = "收集橙球",
        ["Callback"] = function(Enabled)
            if Enabled then startLoop("Orange Orb") else stopLoop("Orange Orb") end
        end
    })
end
