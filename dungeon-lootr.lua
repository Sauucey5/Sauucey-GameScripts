--[[
==============================================================
                    SAUUCEY.CC
                  DUNGEON LOOTR
                  WINDUI EDITION
==============================================================

FULL BUILD

AUTO FARM STRUCTURE
    Boss Rush
    Challenge
    Dungeon
    Combat

MISC
    Speed
    Fly
    Noclip
    Player
    Anti AFK
    Server Hop

SETTINGS
    Configs
    Theme
    Notifications

IMPORTANT:
Boss Rush ONLY scans:

    workspace.BossRush_NPCs

Boss names are NOT hardcoded.

Example:
    workspace.BossRush_NPCs["Knight Champion"]

or:
    workspace.BossRush_NPCs["Knight Lord"]

or any future boss spawned there.

==============================================================
]]

--==============================================================
-- SERVICES
--==============================================================

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

--==============================================================
-- WINDUI LOADER
--==============================================================

local WINDUI_VERSION = "1.6.66"

local WindUI = loadstring(game:HttpGet(
    "https://github.com/Footagesus/WindUI/releases/download/"
    .. WINDUI_VERSION
    .. "/main.lua"
))()

--==============================================================
-- CONFIG SYSTEM
--==============================================================

local CONFIG_FOLDER = "Sauucey.cc"
local CONFIG_FILE = CONFIG_FOLDER .. "/configs.json"
local AUTOLOAD_FILE = CONFIG_FOLDER .. "/autoload.txt"

local function canWriteFiles()
    return type(writefile) == "function"
        and type(readfile) == "function"
        and type(isfile) == "function"
end

local function canMakeFolder()
    return type(makefolder) == "function"
end

local function ensureConfigFolder()
    if not canWriteFiles() then
        return false
    end

    if canMakeFolder() then
        pcall(function()
            if type(isfolder) == "function" then
                if not isfolder(CONFIG_FOLDER) then
                    makefolder(CONFIG_FOLDER)
                end
            else
                makefolder(CONFIG_FOLDER)
            end
        end)
    end

    return true
end

ensureConfigFolder()

--==============================================================
-- STATE
--==============================================================

local State = {

    --==========================================================
    -- BOSS RUSH
    --==========================================================

    BossHover = false,
    BossLock = false,
    BossAbove = true,
    BossBehind = false,

    BossDistance = 8,
    BossHeight = 8,
    BossMoveMode = "Teleport",

    BossTarget = nil,

    --==========================================================
    -- SHARED COMBAT
    --==========================================================

    AutoM1 = false,

    SelectedSkills = {},

    AllSkills = false,

    --==========================================================
    -- CHALLENGE
    --==========================================================

    ChallengeHover = false,
    ChallengeLock = false,

    ChallengeHeight = 8,
    ChallengeMoveMode = "Teleport",

    ChallengeTarget = nil,

    --==========================================================
    -- DUNGEON
    --==========================================================

    DungeonFarm = false,
    DungeonLock = false,

    DungeonHeight = 8,
    DungeonMoveMode = "Teleport",

    DungeonTarget = nil,

    --==========================================================
    -- MISC
    --==========================================================

    SpeedEnabled = false,
    Speed = 60,

    Fly = false,
    FlySpeed = 60,

    Noclip = false,

    SelectedPlayer = nil,
    FollowPlayer = false,

    FollowDistance = 5,
    FollowHeight = 3,

    AntiAFK = false,

    Notifications = true,

    --==========================================================
    -- SETTINGS
    --==========================================================

    Theme = "Dark",
}

--==============================================================
-- CHARACTER CACHE
--==============================================================

local Character = nil
local Humanoid = nil
local Root = nil

local function refreshCharacter()
    Character = LocalPlayer.Character

    if not Character then
        Humanoid = nil
        Root = nil
        return
    end

    Humanoid = Character:FindFirstChildOfClass("Humanoid")

    Root =
        Character:FindFirstChild("HumanoidRootPart")
        or Character.PrimaryPart
end

refreshCharacter()

LocalPlayer.CharacterAdded:Connect(function(char)

    Character = char

    Humanoid = char:WaitForChild("Humanoid", 10)

    Root =
        char:WaitForChild("HumanoidRootPart", 10)
        or char.PrimaryPart

    task.wait(1)

    if State.SpeedEnabled then
        task.defer(function()
            if Humanoid then
                Humanoid.WalkSpeed = State.Speed
            end
        end)
    end
end)

--==============================================================
-- NOTIFICATIONS
--==============================================================

local function notify(title, message, duration)

    if not State.Notifications then
        return
    end

    pcall(function()

        WindUI:Notify({
            Title = title,
            Content = message,
            Duration = duration or 3
        })

    end)
end

--==============================================================
-- SAFE HELPERS
--==============================================================

local function isAlive()

    return LocalPlayer
        and LocalPlayer.Character
        and Humanoid
        and Humanoid.Parent
        and Humanoid.Health > 0
        and Root
        and Root.Parent
end

local function getRoot(model)

    if not model then
        return nil
    end

    local root =
        model:FindFirstChild("HumanoidRootPart")
        or model.PrimaryPart

    if root and root:IsA("BasePart") then
        return root
    end

    local torso =
        model:FindFirstChild("UpperTorso")
        or model:FindFirstChild("Torso")
        or model:FindFirstChild("Head")

    if torso and torso:IsA("BasePart") then
        return torso
    end

    return nil
end

--==============================================================
-- NPC VALIDATION
--==============================================================

local function hasEnemyIdentity(model)

    if not model or not model:IsA("Model") then
        return false
    end

    if model:GetAttribute("Enemy") == true then
        return true
    end

    if model:GetAttribute("NPC") == true then
        return true
    end

    if model:GetAttribute("IsBoss") == true then
        return true
    end

    if model:GetAttribute("BossRush") == true then
        return true
    end

    local ok, taggedEnemy = pcall(function()
        return model:HasTag("Enemy")
    end)

    if ok and taggedEnemy then
        return true
    end

    local ok2, taggedNPC = pcall(function()
        return model:HasTag("NPC")
    end)

    if ok2 and taggedNPC then
        return true
    end

    if model:FindFirstChildOfClass("Humanoid") then
        return true
    end

    return false
end

local function isModelDead(model)

    if not model or not model.Parent then
        return true
    end

    local humanoid = model:FindFirstChildOfClass("Humanoid")

    if humanoid then
        return humanoid.Health <= 0
    end

    local deadAttributes = {
        "Dead",
        "IsDead",
        "Died",
        "Defeated"
    }

    for _, attribute in ipairs(deadAttributes) do

        local value = model:GetAttribute(attribute)

        if value == true then
            return true
        end
    end

    local healthAttributes = {
        "Health",
        "CurrentHealth",
        "HP"
    }

    for _, attribute in ipairs(healthAttributes) do

        local value = model:GetAttribute(attribute)

        if type(value) == "number" then
            return value <= 0
        end
    end

    return false
end

local function isRealNPC(model)

    if not model or not model:IsA("Model") then
        return false
    end

    if not model.Parent then
        return false
    end

    if not getRoot(model) then
        return false
    end

    if not hasEnemyIdentity(model) then
        return false
    end

    if isModelDead(model) then
        return false
    end

    return true
end

--==============================================================
-- BOSS RUSH TARGET SYSTEM
--==============================================================

local function getBossRushFolder()

    return Workspace:FindFirstChild("BossRush_NPCs")
end

local function isBossRushTarget(model)

    local folder = getBossRushFolder()

    if not folder then
        return false
    end

    if not model then
        return false
    end

    if not model:IsDescendantOf(folder) then
        return false
    end

    return isRealNPC(model)
end

local function findBossTarget()

    if not isAlive() then
        return nil
    end

    local folder = getBossRushFolder()

    if not folder then
        return nil
    end

    local closestTarget = nil
    local closestDistance = math.huge

    for _, object in ipairs(folder:GetDescendants()) do

        if object:IsA("Model") then

            if isBossRushTarget(object) then

                local targetRoot = getRoot(object)

                if targetRoot then

                    local distance =
                        (Root.Position - targetRoot.Position).Magnitude

                    if distance < closestDistance then

                        closestDistance = distance
                        closestTarget = object

                    end
                end
            end
        end
    end

    return closestTarget
end

local function bossTargetValid(target)

    if not target then
        return false
    end

    if not isBossRushTarget(target) then
        return false
    end

    return true
end

local function acquireBossTarget(force)

    if not force and bossTargetValid(State.BossTarget) then
        return State.BossTarget
    end

    State.BossTarget = findBossTarget()

    if State.BossTarget then

        notify(
            "Boss Rush",
            "Target: " .. State.BossTarget.Name,
            2
        )

    end

    return State.BossTarget
end

local function clearBossTarget()

    State.BossTarget = nil
end

--==============================================================
-- CHALLENGE TARGET SYSTEM
--==============================================================

local function isChallengeTarget(model)

    if not isRealNPC(model) then
        return false
    end

    local bossFolder =
        Workspace:FindFirstChild("BossRush_NPCs")

    if bossFolder
        and model:IsDescendantOf(bossFolder) then

        return false
    end

    return true
end

local function findChallengeTarget()

    if not isAlive() then
        return nil
    end

    local best = nil
    local bestDistance = math.huge

    for _, object in ipairs(Workspace:GetDescendants()) do

        if object:IsA("Model") and isChallengeTarget(object) then

            local targetRoot = getRoot(object)

            if targetRoot then

                local distance =
                    (Root.Position - targetRoot.Position).Magnitude

                if distance < bestDistance then

                    bestDistance = distance
                    best = object

                end
            end
        end
    end

    return best
end

local function challengeTargetValid(target)

    if not target then
        return false
    end

    return isChallengeTarget(target)
end

local function acquireChallengeTarget(force)

    if not force and challengeTargetValid(State.ChallengeTarget) then
        return State.ChallengeTarget
    end

    State.ChallengeTarget = findChallengeTarget()

    return State.ChallengeTarget
end

--==============================================================
-- DUNGEON TARGET SYSTEM
--==============================================================

local function isDungeonTarget(model)

    if not isRealNPC(model) then
        return false
    end

    if string.sub(model.Name, 1, 13) == "DungeonChest_" then
        return false
    end

    if model.Name:lower():find("chest") then
        return false
    end

    local bossFolder =
        Workspace:FindFirstChild("BossRush_NPCs")

    if bossFolder and model:IsDescendantOf(bossFolder) then
        return false
    end

    return true
end

local function findDungeonTarget()

    if not isAlive() then
        return nil
    end

    local best = nil
    local bestDistance = math.huge

    for _, object in ipairs(Workspace:GetDescendants()) do

        if object:IsA("Model") and isDungeonTarget(object) then

            local parent = object.Parent

            local generated =
                parent
                and string.sub(parent.Name, 1, 9) == "Generated_"

            local modelGenerated =
                string.sub(object.Name, 1, 9) == "Generated_"

            if generated or modelGenerated then

                local targetRoot = getRoot(object)

                if targetRoot then

                    local distance =
                        (Root.Position - targetRoot.Position).Magnitude

                    if distance < bestDistance then

                        bestDistance = distance
                        best = object

                    end
                end
            end
        end
    end

    if not best then

        for _, object in ipairs(Workspace:GetDescendants()) do

            if object:IsA("Model") and isDungeonTarget(object) then

                local targetRoot = getRoot(object)

                if targetRoot then

                    local distance =
                        (Root.Position - targetRoot.Position).Magnitude

                    if distance < bestDistance then

                        bestDistance = distance
                        best = object

                    end
                end
            end
        end
    end

    return best
end

local function dungeonTargetValid(target)

    if not target then
        return false
    end

    return isDungeonTarget(target)
end

local function acquireDungeonTarget(force)

    if not force and dungeonTargetValid(State.DungeonTarget) then
        return State.DungeonTarget
    end

    State.DungeonTarget = findDungeonTarget()

    return State.DungeonTarget
end

--==============================================================
-- MOVEMENT HELPERS
--==============================================================

local function teleportTo(position)

    if not isAlive() then
        return
    end

    Root.CFrame = CFrame.new(position)
end

local function tweenTo(position, duration)

    if not isAlive() then
        return
    end

    duration = duration or 0.15

    local start = Root.Position
    local elapsed = 0

    while elapsed < duration do

        if not isAlive() then
            break
        end

        elapsed += RunService.Heartbeat:Wait()

        local alpha =
            math.clamp(elapsed / duration, 0, 1)

        local current =
            start:Lerp(position, alpha)

        Root.CFrame = CFrame.new(current)

    end

    if isAlive() then
        Root.CFrame = CFrame.new(position)
    end
end

local function moveTo(position, mode)

    if mode == "Tween" then
        tweenTo(position, 0.12)
    else
        teleportTo(position)
    end
end

--==============================================================
-- TARGET POSITIONING
--==============================================================

local function getBossPosition(target)

    local targetRoot = getRoot(target)

    if not targetRoot then
        return nil
    end

    local targetPosition = targetRoot.Position

    if State.BossBehind then

        return targetPosition
            - targetRoot.CFrame.LookVector * State.BossDistance
            + Vector3.new(
                0,
                State.BossHeight,
                0
            )

    end

    if State.BossAbove then

        return targetPosition
            + Vector3.new(
                0,
                State.BossHeight,
                0
            )

    end

    return targetPosition
        + Vector3.new(
            0,
            State.BossHeight,
            0
        )
end

local function maintainBossAbove(target)

    if not State.BossHover then
        return
    end

    if not State.BossAbove then
        return
    end

    if State.BossBehind then
        return
    end

    if not isAlive() then
        return
    end

    if not bossTargetValid(target) then
        return
    end

    local targetRoot = getRoot(target)

    if not targetRoot then
        return
    end

    local position =
        targetRoot.Position
        + Vector3.new(
            0,
            State.BossHeight,
            0
        )

    local direction =
        targetRoot.Position - position

    if direction.Magnitude <= 0.001 then
        return
    end

    pcall(function()

        Root.AssemblyLinearVelocity =
            Vector3.zero

        Root.AssemblyAngularVelocity =
            Vector3.zero

        Root.CFrame =
            CFrame.lookAt(
                position,
                targetRoot.Position
            )

    end)
end

local function moveAboveBoss(target, mode)

    if not isAlive() then
        return
    end

    if not bossTargetValid(target) then
        return
    end

    if mode == "Tween" then

        local targetRoot = getRoot(target)

        if not targetRoot then
            return
        end

        local start =
            Root.Position

        local duration =
            0.12

        local elapsed = 0

        while elapsed < duration do

            if not isAlive()
                or not State.BossHover
                or not State.BossAbove
                or State.BossBehind
                or not bossTargetValid(target) then

                break

            end

            targetRoot =
                getRoot(target)

            if not targetRoot then
                break
            end

            elapsed +=
                RunService.Heartbeat:Wait()

            local alpha =
                math.clamp(
                    elapsed / duration,
                    0,
                    1
                )

            local destination =
                targetRoot.Position
                + Vector3.new(
                    0,
                    State.BossHeight,
                    0
                )

            local current =
                start:Lerp(
                    destination,
                    alpha
                )

            Root.CFrame =
                CFrame.lookAt(
                    current,
                    targetRoot.Position
                )
        end
    end

    maintainBossAbove(target)
end

local function getChallengePosition(target)

    local targetRoot = getRoot(target)

    if not targetRoot then
        return nil
    end

    return targetRoot.Position
        + Vector3.new(
            0,
            State.ChallengeHeight,
            0
        )
end

local function getDungeonPosition(target)

    local targetRoot = getRoot(target)

    if not targetRoot then
        return nil
    end

    return targetRoot.Position
        + Vector3.new(
            0,
            State.DungeonHeight,
            0
        )
end

--==============================================================
-- REMOTES
--==============================================================

local AttackRemote = nil
local SkillRemote = nil

pcall(function()

    local PlayerFolder =
        ReplicatedStorage:FindFirstChild("Player")

    if PlayerFolder then

        local Remotes =
            PlayerFolder:FindFirstChild("Remotes")

        if Remotes then

            local Inputs =
                Remotes:FindFirstChild("Inputs")

            if Inputs then

                AttackRemote =
                    Inputs:FindFirstChild("Attack")

                SkillRemote =
                    Inputs:FindFirstChild("Skill")

            end
        end
    end
end)

--==============================================================
-- SHARED COMBAT
--==============================================================

local function doM1()

    if not AttackRemote then
        return
    end

    pcall(function()
        AttackRemote:FireServer(Vector3.zero)
    end)
end

local function useSkill(skill)

    if not SkillRemote then
        return
    end

    pcall(function()
        SkillRemote:FireServer(
            skill,
            "tap",
            Vector3.zero
        )
    end)
end

local function useSelectedSkills()

    for _, skill in ipairs(State.SelectedSkills) do

        local skillNumber =
            tonumber(skill)

        if skillNumber then

            useSkill(skillNumber)

            task.wait(0.03)

        end
    end
end

local function useAllSkills()

    for i = 1, 4 do

        useSkill(i)

        task.wait(0.03)

    end
end

local function combatTick()

    if State.AutoM1 then
        doM1()
    end

    if State.AllSkills then

        useAllSkills()

    elseif #State.SelectedSkills > 0 then

        useSelectedSkills()

    end
end

--==============================================================
-- SPEED SYSTEM
--==============================================================

local OriginalWalkSpeed = nil

local function enableSpeed()

    if not Humanoid then
        return
    end

    if OriginalWalkSpeed == nil then
        OriginalWalkSpeed =
            Humanoid.WalkSpeed
    end

    Humanoid.WalkSpeed =
        State.Speed
end

local function disableSpeed()

    if Humanoid
        and OriginalWalkSpeed ~= nil then

        Humanoid.WalkSpeed =
            OriginalWalkSpeed

    end

    OriginalWalkSpeed = nil
end

local function applySpeed()

    if not Humanoid then
        return
    end

    if not State.SpeedEnabled then
        return
    end

    if Humanoid.Health <= 0 then
        return
    end

    if Humanoid.WalkSpeed ~= State.Speed then

        Humanoid.WalkSpeed =
            State.Speed

    end
end

--==============================================================
-- FLY SYSTEM
--==============================================================

local FlyVelocity = nil
local FlyGyro = nil

local FlyKeys = {
    W = false,
    A = false,
    S = false,
    D = false,
    Space = false,
    Q = false
}

local function destroyFlyObjects()

    if FlyVelocity then
        pcall(function()
            FlyVelocity:Destroy()
        end)
    end

    if FlyGyro then
        pcall(function()
            FlyGyro:Destroy()
        end)
    end

    FlyVelocity = nil
    FlyGyro = nil

    if Humanoid then
        Humanoid.PlatformStand = false
    end
end

local function createFlyObjects()

    if not isAlive() then
        return
    end

    destroyFlyObjects()

    FlyVelocity =
        Instance.new("BodyVelocity")

    FlyVelocity.MaxForce =
        Vector3.new(
            math.huge,
            math.huge,
            math.huge
        )

    FlyVelocity.P =
        50000

    FlyVelocity.Velocity =
        Vector3.zero

    FlyVelocity.Parent =
        Root

    FlyGyro =
        Instance.new("BodyGyro")

    FlyGyro.MaxTorque =
        Vector3.new(
            math.huge,
            math.huge,
            math.huge
        )

    FlyGyro.P =
        50000

    FlyGyro.CFrame =
        Root.CFrame

    FlyGyro.Parent =
        Root
end

local function setFly(enabled)

    State.Fly = enabled

    if enabled then
        createFlyObjects()
    else
        destroyFlyObjects()
    end
end

local function getFlyDirection()

    if not isAlive() then
        return Vector3.zero
    end

    local camera =
        Workspace.CurrentCamera

    if not camera then
        return Vector3.zero
    end

    local look =
        camera.CFrame.LookVector

    local right =
        camera.CFrame.RightVector

    local direction =
        Vector3.zero

    if FlyKeys.W then
        direction += look
    end

    if FlyKeys.S then
        direction -= look
    end

    if FlyKeys.A then
        direction -= right
    end

    if FlyKeys.D then
        direction += right
    end

    if FlyKeys.Space then
        direction += Vector3.yAxis
    end

    if FlyKeys.Q then
        direction -= Vector3.yAxis
    end

    if not (
        FlyKeys.W
        or FlyKeys.S
        or FlyKeys.A
        or FlyKeys.D
    ) then

        local move =
            Humanoid.MoveDirection

        if move.Magnitude > 0 then

            local horizontalLook =
                Vector3.new(
                    look.X,
                    0,
                    look.Z
                )

            if horizontalLook.Magnitude > 0 then

                horizontalLook =
                    horizontalLook.Unit

            end

            local horizontalRight =
                Vector3.new(
                    right.X,
                    0,
                    right.Z
                )

            if horizontalRight.Magnitude > 0 then

                horizontalRight =
                    horizontalRight.Unit

            end

            local forwardAmount =
                move:Dot(horizontalLook)

            local rightAmount =
                move:Dot(horizontalRight)

            direction =
                horizontalLook * forwardAmount
                + horizontalRight * rightAmount

            local pitch =
                math.clamp(
                    look.Y,
                    -0.85,
                    0.85
                )

            if math.abs(forwardAmount) > 0.05 then

                direction +=
                    Vector3.yAxis
                    * pitch
                    * forwardAmount

            end
        end
    end

    if direction.Magnitude > 0 then
        return direction.Unit
    end

    return Vector3.zero
end

local function updateFly()

    if not State.Fly then
        return
    end

    if not isAlive() then
        return
    end

    if not FlyVelocity
        or not FlyGyro then

        createFlyObjects()

        if not FlyVelocity
            or not FlyGyro then

            return

        end
    end

    local camera =
        Workspace.CurrentCamera

    if not camera then
        return
    end

    Humanoid.PlatformStand =
        true

    local direction =
        getFlyDirection()

    FlyVelocity.Velocity =
        direction
        * State.FlySpeed

    FlyGyro.CFrame =
        CFrame.lookAt(
            Root.Position,
            Root.Position
            + camera.CFrame.LookVector
        )
end

--==============================================================
-- FLY KEY INPUT
--==============================================================

UserInputService.InputBegan:Connect(function(input, processed)

    if processed then
        return
    end

    if input.KeyCode == Enum.KeyCode.W then
        FlyKeys.W = true

    elseif input.KeyCode == Enum.KeyCode.A then
        FlyKeys.A = true

    elseif input.KeyCode == Enum.KeyCode.S then
        FlyKeys.S = true

    elseif input.KeyCode == Enum.KeyCode.D then
        FlyKeys.D = true

    elseif input.KeyCode == Enum.KeyCode.Space then
        FlyKeys.Space = true

    elseif input.KeyCode == Enum.KeyCode.Q then
        FlyKeys.Q = true
    end
end)

UserInputService.InputEnded:Connect(function(input)

    if input.KeyCode == Enum.KeyCode.W then
        FlyKeys.W = false

    elseif input.KeyCode == Enum.KeyCode.A then
        FlyKeys.A = false

    elseif input.KeyCode == Enum.KeyCode.S then
        FlyKeys.S = false

    elseif input.KeyCode == Enum.KeyCode.D then
        FlyKeys.D = false

    elseif input.KeyCode == Enum.KeyCode.Space then
        FlyKeys.Space = false

    elseif input.KeyCode == Enum.KeyCode.Q then
        FlyKeys.Q = false
    end
end)

--==============================================================
-- NOCLIP
--==============================================================

local function applyNoclip()

    if not State.Noclip then
        return
    end

    if not Character then
        return
    end

    for _, object in ipairs(Character:GetDescendants()) do

        if object:IsA("BasePart") then
            object.CanCollide = false
        end
    end
end

--==============================================================
-- PLAYER FOLLOW
--==============================================================

local function getSelectedPlayer()

    if not State.SelectedPlayer then
        return nil
    end

    for _, player in ipairs(Players:GetPlayers()) do

        if player.Name == State.SelectedPlayer then
            return player
        end
    end

    return nil
end

local function updatePlayerFollow()

    if not State.FollowPlayer then
        return
    end

    if not isAlive() then
        return
    end

    local player =
        getSelectedPlayer()

    if not player
        or not player.Character then

        return
    end

    local targetRoot =
        player.Character:FindFirstChild(
            "HumanoidRootPart"
        )

    if not targetRoot then
        return
    end

    local position =
        targetRoot.Position
        - targetRoot.CFrame.LookVector
        * State.FollowDistance
        + Vector3.new(
            0,
            State.FollowHeight,
            0
        )

    Root.CFrame =
        CFrame.new(
            position,
            targetRoot.Position
        )
end

--==============================================================
-- ANTI AFK
--==============================================================

local AntiAFKConnection = nil

local function enableAntiAFK()

    if AntiAFKConnection then
        AntiAFKConnection:Disconnect()
        AntiAFKConnection = nil
    end

    AntiAFKConnection =
        LocalPlayer.Idled:Connect(function()

            if not State.AntiAFK then
                return
            end

            pcall(function()

                VirtualUser:Button2Down(
                    Vector2.new(0, 0),
                    Workspace.CurrentCamera.CFrame
                )

                task.wait(0.1)

                VirtualUser:Button2Up(
                    Vector2.new(0, 0),
                    Workspace.CurrentCamera.CFrame
                )

            end)

        end)
end

enableAntiAFK()

--==============================================================
-- SERVER HOP
--==============================================================

local function serverHop()

    local success, result =
        pcall(function()

            return game:HttpGet(
                "https://games.roblox.com/v1/games/"
                .. game.PlaceId
                .. "/servers/Public?sortOrder=Asc&limit=100"
            )

        end)

    if not success then

        notify(
            "Server Hop",
            "Unable to retrieve servers.",
            3
        )

        return
    end

    local decoded

    local decodeSuccess =
        pcall(function()

            decoded =
                HttpService:JSONDecode(result)

        end)

    if not decodeSuccess
        or not decoded
        or not decoded.data then

        notify(
            "Server Hop",
            "Invalid server response.",
            3
        )

        return
    end

    for _, server in ipairs(decoded.data) do

        if server.id ~= game.JobId
            and server.playing < server.maxPlayers then

            notify(
                "Server Hop",
                "Joining new server...",
                2
            )

            task.wait(0.5)

            pcall(function()

                TeleportService:TeleportToPlaceInstance(
                    game.PlaceId,
                    server.id,
                    LocalPlayer
                )

            end)

            return
        end
    end

    notify(
        "Server Hop",
        "No suitable server found.",
        3
    )
end

--==============================================================
-- CONFIG SERIALIZATION
--==============================================================

local function serializeState()

    return {

        BossHover = State.BossHover,
        BossLock = State.BossLock,
        BossAbove = State.BossAbove,
        BossBehind = State.BossBehind,
        BossDistance = State.BossDistance,
        BossHeight = State.BossHeight,
        BossMoveMode = State.BossMoveMode,

        AutoM1 = State.AutoM1,
        SelectedSkills = State.SelectedSkills,
        AllSkills = State.AllSkills,

        ChallengeHover = State.ChallengeHover,
        ChallengeLock = State.ChallengeLock,
        ChallengeHeight = State.ChallengeHeight,
        ChallengeMoveMode = State.ChallengeMoveMode,

        DungeonFarm = State.DungeonFarm,
        DungeonLock = State.DungeonLock,
        DungeonHeight = State.DungeonHeight,
        DungeonMoveMode = State.DungeonMoveMode,

        SpeedEnabled = State.SpeedEnabled,
        Speed = State.Speed,

        Fly = State.Fly,
        FlySpeed = State.FlySpeed,

        Noclip = State.Noclip,

        SelectedPlayer = State.SelectedPlayer,
        FollowPlayer = State.FollowPlayer,
        FollowDistance = State.FollowDistance,
        FollowHeight = State.FollowHeight,

        AntiAFK = State.AntiAFK,

        Notifications = State.Notifications,

        Theme = State.Theme
    }
end

local function applyConfig(data)

    if type(data) ~= "table" then
        return false
    end

    for key, value in pairs(data) do

        if State[key] ~= nil
            and key ~= "BossTarget"
            and key ~= "ChallengeTarget"
            and key ~= "DungeonTarget" then

            State[key] = value
        end
    end

    return true
end

local function readConfigs()

    if not canWriteFiles() then
        return {}
    end

    ensureConfigFolder()

    if not isfile(CONFIG_FILE) then
        return {}
    end

    local success, contents =
        pcall(readfile, CONFIG_FILE)

    if not success then
        return {}
    end

    local success2, decoded =
        pcall(function()

            return HttpService:JSONDecode(contents)

        end)

    if not success2
        or type(decoded) ~= "table" then

        return {}
    end

    return decoded
end

local function writeConfigs(configs)

    if not canWriteFiles() then
        return false
    end

    ensureConfigFolder()

    local success, encoded =
        pcall(function()

            return HttpService:JSONEncode(configs)

        end)

    if not success then
        return false
    end

    local success2 =
        pcall(function()

            writefile(
                CONFIG_FILE,
                encoded
            )

        end)

    return success2
end

local function saveConfig(name)

    if not canWriteFiles() then

        notify(
            "Configs",
            "Your executor does not support file saving.",
            4
        )

        return false
    end

    name = tostring(name or "Default")

    if name == "" then
        name = "Default"
    end

    local configs =
        readConfigs()

    configs[name] =
        serializeState()

    local success =
        writeConfigs(configs)

    if success then

        notify(
            "Config Saved",
            name,
            2
        )

    else

        notify(
            "Config Error",
            "Could not save config.",
            3
        )

    end

    return success
end

local function loadConfig(name)

    local configs =
        readConfigs()

    local config =
        configs[name]

    if not config then

        notify(
            "Config",
            "Config not found: " .. tostring(name),
            3
        )

        return false
    end

    local success =
        applyConfig(config)

    if not success then
        return false
    end

    if State.SpeedEnabled then
        enableSpeed()
    else
        disableSpeed()
    end

    if State.Fly then
        setFly(true)
    else
        setFly(false)
    end

    if State.AntiAFK then
        enableAntiAFK()
    end

    notify(
        "Config Loaded",
        name,
        2
    )

    return true
end

local function deleteConfig(name)

    local configs =
        readConfigs()

    if not configs[name] then
        return false
    end

    configs[name] = nil

    local success =
        writeConfigs(configs)

    if success then

        notify(
            "Config Deleted",
            name,
            2
        )

    end

    return success
end

local function getConfigNames()

    local configs =
        readConfigs()

    local names = {}

    for name in pairs(configs) do

        table.insert(
            names,
            name
        )

    end

    table.sort(names)

    return names
end

local function setAutoLoad(name)

    if not canWriteFiles() then
        return false
    end

    ensureConfigFolder()

    local success =
        pcall(function()

            writefile(
                AUTOLOAD_FILE,
                tostring(name)
            )

        end)

    if success then

        notify(
            "Auto Load",
            "Set to: " .. tostring(name),
            2
        )

    end

    return success
end

local function getAutoLoad()

    if not canWriteFiles() then
        return nil
    end

    if not isfile(AUTOLOAD_FILE) then
        return nil
    end

    local success, value =
        pcall(readfile, AUTOLOAD_FILE)

    if success
        and value
        and value ~= "" then

        return value

    end

    return nil
end

local function unloadConfig()

    State.BossHover = false
    State.BossLock = false

    State.ChallengeHover = false
    State.ChallengeLock = false

    State.DungeonFarm = false
    State.DungeonLock = false

    State.AutoM1 = false
    State.SelectedSkills = {}
    State.AllSkills = false

    State.SpeedEnabled = false
    State.Fly = false
    State.Noclip = false

    State.FollowPlayer = false

    State.BossTarget = nil
    State.ChallengeTarget = nil
    State.DungeonTarget = nil

    disableSpeed()
    destroyFlyObjects()

    notify(
        "Config",
        "Active configuration unloaded.",
        3
    )
end

--==============================================================
-- SAUUCEY.CC LICENSE SYSTEM
--==============================================================

local LICENSE_API = "https://keys.wisp.uno/validate"

local LicenseHWID = nil

local function getLicenseHWID()
    if type(gethwid) == "function" then
        local ok, value = pcall(gethwid)
        if ok and value and tostring(value) ~= "" then
            return tostring(value)
        end
    end

    local ok, value = pcall(function()
        return game:GetService("RbxAnalyticsService"):GetClientId()
    end)

    if ok and value and tostring(value) ~= "" then
        return tostring(value)
    end

    return "RBX-" .. tostring(LocalPlayer.UserId) .. "-" .. tostring(game.GameId)
end

local function encodeURL(value)
    return HttpService:UrlEncode(tostring(value or ""))
end

local function validateLicense(key)
    key = tostring(key or "")
        :gsub("^%s+", "")
        :gsub("%s+$", "")
        :upper()

    if key == "" then
        return false
    end

    if not key:match("^SAU%-%x%x%x%x%-%x%x%x%x$") then
        return false
    end

    LicenseHWID = LicenseHWID or getLicenseHWID()

    local url =
        LICENSE_API
        .. "?key=" .. encodeURL(key)
        .. "&hwid=" .. encodeURL(LicenseHWID)

    local ok, response = pcall(function()
        return game:HttpGet(url)
    end)

    if not ok or type(response) ~= "string" or response == "" then
        pcall(function()
            WindUI:Notify({
                Title = "License Error",
                Content = "Could not reach the license server.",
                Duration = 5,
                Icon = "triangle-alert"
            })
        end)
        return false
    end

    local decodeOk, data = pcall(function()
        return HttpService:JSONDecode(response)
    end)

    if not decodeOk or type(data) ~= "table" then
        pcall(function()
            WindUI:Notify({
                Title = "License Error",
                Content = "The license server returned an invalid response.",
                Duration = 5,
                Icon = "triangle-alert"
            })
        end)
        return false
    end

    if data.valid == true then
        return true
    end

    local reason = tostring(data.reason or "unknown")

    local messages = {
        not_found = "Key was not found.",
        revoked = "This key has been revoked.",
        expired = "This key has expired.",
        hwid_mismatch = "HWID mismatch."
    }

    pcall(function()
        WindUI:Notify({
            Title = "License Rejected",
            Content = messages[reason] or ("License rejected: " .. reason),
            Duration = 5,
            Icon = "x"
        })
    end)

    return false
end

--==============================================================
-- WINDOW
--==============================================================

local Window = WindUI:CreateWindow({

    Title = "Dungeon Lootr",

    Icon = "swords",

    Size = UDim2.fromOffset(560, 500),

    MinSize = Vector2.new(420, 400),

    MaxSize = Vector2.new(850, 700),

    Resizable = true,

    SideBarWidth = 160,

    ScrollBarEnabled = true,

    Theme = "Dark",

    KeySystem = {
        Title = "Sauucey.cc License",
        Note = "Enter your SAU license key to continue.",
        SaveKey = true,

        KeyValidator = function(key)
            return validateLicense(key)
        end
    },

    OpenButton = {
        Title = "Dungeon Lootr",
        CornerRadius = UDim.new(0, 10),
        StrokeThickness = 1
    }
})

--==============================================================
-- HOME / INFO
--==============================================================

local HomeTab =
    Window:Tab({
        Title = "Home",
        Icon = "house"
    })

HomeTab:Section({
    Title = "Dungeon Lootr",
    Box = true
})

HomeTab:Paragraph({

    Title = "Welcome",

    Desc =
        "Sauucey.cc Dungeon Lootr\n\n"
        .. "Automated combat and farming hub with "
        .. "Boss Rush, Challenge and Dungeon support.\n\n"
        .. "Boss Rush dynamically detects whatever NPC "
        .. "is currently spawned inside BossRush_NPCs.",

    Image = "swords",

    ImageSize = 28
})

HomeTab:Paragraph({

    Title = "Boss Rush Targeting",

    Desc =
        "Boss Rush is intentionally restricted to:\n\n"
        .. "Workspace.BossRush_NPCs\n\n"
        .. "Boss names are never hardcoded. "
        .. "When one boss disappears, the next living "
        .. "NPC is automatically detected.",

    Image = "target",

    ImageSize = 28
})

--==============================================================
-- LATEST UPDATES
--==============================================================

HomeTab:Section({
    Title = "Latest Updates",
    Box = true
})

HomeTab:Paragraph({

    Title = "Current Build",

    Desc =
        "• Above Boss keeps your character above the boss.\n"
        .. "• Above Boss makes your character face directly down "
        .. "toward the boss.\n"
        .. "• Above Boss continuously corrects position during "
        .. "M1 and Skill attacks.\n"
        .. "• Speed continuously reapplies the selected speed.\n"
        .. "• Boss Rush dynamically detects newly spawned bosses.\n"
        .. "• DungeonChest objects remain ignored.\n"
        .. "• Shared Auto M1 / Skills remain unchanged.",

    Image = "sparkles",

    ImageSize = 24
})

--==============================================================
-- SYSTEM
--==============================================================

HomeTab:Section({
    Title = "System",
    Box = true
})

local StatusParagraph =
    HomeTab:Paragraph({

        Title = "Status",

        Desc =
            "Boss: Searching\n"
            .. "Challenge: Searching\n"
            .. "Dungeon: Searching",

        Image = "activity",

        ImageSize = 24
    })

--==============================================================
-- AUTO FARM TAB
--==============================================================

local FarmTab =
    Window:Tab({
        Title = "Auto Farm",
        Icon = "swords"
    })

--==============================================================
-- BOSS RUSH SECTION
--==============================================================

FarmTab:Section({
    Title = "Boss Rush",
    Box = true
})

FarmTab:Toggle({

    Title = "Boss Rush Farm",

    Desc =
        "Automatically target bosses inside BossRush_NPCs.",

    Value = false,

    Callback = function(value)

        State.BossHover = value

        if value then

            State.BossTarget =
                findBossTarget()

            if State.BossTarget then

                notify(
                    "Boss Rush",
                    "Targeting "
                        .. State.BossTarget.Name,
                    2
                )

            else

                notify(
                    "Boss Rush",
                    "Waiting for boss...",
                    2
                )

            end

        else

            State.BossTarget = nil

        end
    end
})

FarmTab:Toggle({

    Title = "Lock Boss",

    Desc =
        "Keeps the current Boss Rush target until it disappears.",

    Value = false,

    Callback = function(value)

        State.BossLock = value

    end
})

FarmTab:Toggle({

    Title = "Above Boss",

    Desc =
        "Position above the boss and face directly downward toward it.",

    Value = true,

    Callback = function(value)

        State.BossAbove = value

        if value then
            State.BossBehind = false
        end
    end
})

FarmTab:Toggle({

    Title = "Behind Boss",

    Desc =
        "Position behind the boss.",

    Value = false,

    Callback = function(value)

        State.BossBehind = value

        if value then
            State.BossAbove = false
        end
    end
})

FarmTab:Slider({

    Title = "Boss Height",

    Step = 1,

    Value = {
        Min = 2,
        Max = 30,
        Default = State.BossHeight
    },

    Callback = function(value)

        State.BossHeight =
            tonumber(value)
            or State.BossHeight

    end
})

FarmTab:Slider({

    Title = "Boss Distance",

    Step = 1,

    Value = {
        Min = 2,
        Max = 30,
        Default = State.BossDistance
    },

    Callback = function(value)

        State.BossDistance =
            tonumber(value)
            or State.BossDistance

    end
})

FarmTab:Dropdown({

    Title = "Boss Movement",

    Values = {
        "Teleport",
        "Tween"
    },

    Value = State.BossMoveMode,

    Callback = function(value)

        State.BossMoveMode =
            value

    end
})

FarmTab:Button({

    Title = "Rescan Boss",

    Desc = "Immediately search BossRush_NPCs again.",

    Callback = function()

        State.BossTarget =
            findBossTarget()

        if State.BossTarget then

            notify(
                "Boss Rush",
                "Found: "
                    .. State.BossTarget.Name,
                2
            )

        else

            notify(
                "Boss Rush",
                "No living Boss Rush NPC found.",
                3
            )

        end
    end
})

--==============================================================
-- CHALLENGE SECTION
--==============================================================

FarmTab:Section({
    Title = "Challenge",
    Box = true
})

FarmTab:Toggle({

    Title = "Challenge Farm",

    Desc =
        "Automatically target Challenge NPCs.",

    Value = false,

    Callback = function(value)

        State.ChallengeHover =
            value

        if value then
            acquireChallengeTarget(true)
        else
            State.ChallengeTarget = nil
        end
    end
})

FarmTab:Toggle({

    Title = "Lock Challenge",

    Desc =
        "Keep the current Challenge target.",

    Value = false,

    Callback = function(value)

        State.ChallengeLock =
            value

    end
})

FarmTab:Slider({

    Title = "Challenge Height",

    Step = 1,

    Value = {
        Min = 2,
        Max = 30,
        Default = State.ChallengeHeight
    },

    Callback = function(value)

        State.ChallengeHeight =
            tonumber(value)
            or State.ChallengeHeight

    end
})

FarmTab:Dropdown({

    Title = "Challenge Movement",

    Values = {
        "Teleport",
        "Tween"
    },

    Value = State.ChallengeMoveMode,

    Callback = function(value)

        State.ChallengeMoveMode =
            value

    end
})

--==============================================================
-- DUNGEON SECTION
--==============================================================

FarmTab:Section({
    Title = "Dungeon",
    Box = true
})

FarmTab:Toggle({

    Title = "Dungeon Farm",

    Desc =
        "Farm dungeon NPCs while ignoring DungeonChest objects.",

    Value = false,

    Callback = function(value)

        State.DungeonFarm = value

        if value then
            acquireDungeonTarget(true)
        else
            State.DungeonTarget = nil
        end
    end
})

FarmTab:Toggle({

    Title = "Lock Dungeon",

    Desc =
        "Keep the current Dungeon target.",

    Value = false,

    Callback = function(value)

        State.DungeonLock =
            value

    end
})

FarmTab:Slider({

    Title = "Dungeon Height",

    Step = 1,

    Value = {
        Min = 2,
        Max = 30,
        Default = State.DungeonHeight
    },

    Callback = function(value)

        State.DungeonHeight =
            tonumber(value)
            or State.DungeonHeight

    end
})

FarmTab:Dropdown({

    Title = "Dungeon Movement",

    Values = {
        "Teleport",
        "Tween"
    },

    Value = State.DungeonMoveMode,

    Callback = function(value)

        State.DungeonMoveMode =
            value

    end
})

--==============================================================
-- SHARED COMBAT SECTION
--==============================================================

FarmTab:Section({
    Title = "Combat",
    Box = true
})

FarmTab:Toggle({

    Title = "Auto M1",

    Desc =
        "Shared basic attack for all farms.",

    Value = false,

    Callback = function(value)

        State.AutoM1 =
            value

    end
})

FarmTab:Dropdown({

    Title = "Skills",

    Values = {
        "1",
        "2",
        "3",
        "4"
    },

    Value = {},

    Multi = true,

    AllowNone = true,

    Callback = function(value)

        State.SelectedSkills =
            value or {}

    end
})

FarmTab:Toggle({

    Title = "Use All Skills",

    Desc =
        "Use Skills 1-4 automatically.",

    Value = false,

    Callback = function(value)

        State.AllSkills =
            value

    end
})

--==============================================================
-- MISC TAB
--==============================================================

local MiscTab =
    Window:Tab({
        Title = "Miscs",
        Icon = "settings-2"
    })

--==============================================================
-- SPEED
--==============================================================

MiscTab:Section({
    Title = "Movement",
    Box = true
})

MiscTab:Toggle({

    Title = "Speed",

    Value = false,

    Callback = function(value)

        State.SpeedEnabled =
            value

        if value then
            enableSpeed()
        else
            disableSpeed()
        end

    end
})

MiscTab:Slider({

    Title = "Speed Amount",

    Step = 1,

    Value = {
        Min = 16,
        Max = 150,
        Default = State.Speed
    },

    Callback = function(value)

        State.Speed =
            tonumber(value)
            or State.Speed

        if State.SpeedEnabled then
            applySpeed()
        end

    end
})

--==============================================================
-- FLY
--==============================================================

MiscTab:Toggle({

    Title = "Fly",

    Desc = "Camera-relative PC and mobile flight.",

    Value = false,

    Callback = function(value)

        setFly(value)

    end
})

MiscTab:Slider({

    Title = "Fly Speed",

    Step = 1,

    Value = {
        Min = 10,
        Max = 150,
        Default = State.FlySpeed
    },

    Callback = function(value)

        State.FlySpeed =
            tonumber(value)
            or State.FlySpeed

    end
})

--==============================================================
-- NOCLIP
--==============================================================

MiscTab:Toggle({

    Title = "Noclip",

    Value = false,

    Callback = function(value)

        State.Noclip =
            value

    end
})

--==============================================================
-- PLAYER
--==============================================================

MiscTab:Section({
    Title = "Player",
    Box = true
})

local function getPlayerNames()

    local names = {}

    for _, player in ipairs(
        Players:GetPlayers()
    ) do

        if player ~= LocalPlayer then

            table.insert(
                names,
                player.Name
            )

        end
    end

    table.sort(names)

    return names
end

MiscTab:Dropdown({

    Title = "Player",

    Values =
        getPlayerNames(),

    AllowNone = true,

    Callback = function(value)

        State.SelectedPlayer =
            value

    end
})

MiscTab:Toggle({

    Title = "Follow Player",

    Value = false,

    Callback = function(value)

        State.FollowPlayer =
            value

    end
})

MiscTab:Slider({

    Title = "Follow Distance",

    Step = 1,

    Value = {
        Min = 1,
        Max = 30,
        Default = State.FollowDistance
    },

    Callback = function(value)

        State.FollowDistance =
            tonumber(value)
            or State.FollowDistance

    end
})

MiscTab:Slider({

    Title = "Follow Height",

    Step = 1,

    Value = {
        Min = 0,
        Max = 30,
        Default = State.FollowHeight
    },

    Callback = function(value)

        State.FollowHeight =
            tonumber(value)
            or State.FollowHeight

    end
})

--==============================================================
-- ANTI AFK
--==============================================================

MiscTab:Section({
    Title = "Utility",
    Box = true
})

MiscTab:Toggle({

    Title = "Anti AFK",

    Value = false,

    Callback = function(value)

        State.AntiAFK =
            value

        if value then
            enableAntiAFK()
        end
    end
})

MiscTab:Button({

    Title = "Server Hop",

    Callback = function()
        serverHop()
    end
})

--==============================================================
-- SETTINGS TAB
--==============================================================

local SettingsTab =
    Window:Tab({
        Title = "Settings",
        Icon = "settings"
    })

--==============================================================
-- CONFIG SECTION
--==============================================================

SettingsTab:Section({
    Title = "Configs",
    Box = true
})

SettingsTab:Paragraph({

    Title = "Config Storage",

    Desc =
        "Configs are stored locally through your executor's "
        .. "file API. They save your farming, combat, movement "
        .. "and utility settings.",

    Image = "save",

    ImageSize = 24
})

local ConfigName =
    "Default"

SettingsTab:Input({

    Title = "Config Name",

    Placeholder = "Enter config name",

    Default = "Default",

    Callback = function(value)

        if value
            and tostring(value) ~= "" then

            ConfigName =
                tostring(value)

        end
    end
})

SettingsTab:Button({

    Title = "Save Config",

    Callback = function()

        saveConfig(ConfigName)

    end
})

SettingsTab:Dropdown({

    Title = "Load Config",

    Values = getConfigNames(),

    AllowNone = true,

    Callback = function(value)

        if value then

            ConfigName =
                value

            loadConfig(value)

        end

    end
})

SettingsTab:Button({

    Title = "Refresh Config List",

    Callback = function()

        notify(
            "Configs",
            "Saved configs: "
            .. tostring(#getConfigNames()),
            3
        )

    end
})

SettingsTab:Button({

    Title = "Delete Config",

    Callback = function()

        deleteConfig(ConfigName)

    end
})

SettingsTab:Button({

    Title = "Unload Config",

    Desc = "Disable the active saved configuration.",

    Callback = function()

        unloadConfig()

    end
})

local autoLoadEnabled = false

SettingsTab:Toggle({

    Title = "Auto Load Config",

    Desc =
        "Automatically load the selected config when the script starts.",

    Value = false,

    Callback = function(value)

        autoLoadEnabled =
            value

        if value then

            setAutoLoad(ConfigName)

        else

            if canWriteFiles()
                and isfile(AUTOLOAD_FILE) then

                pcall(function()

                    delfile(
                        AUTOLOAD_FILE
                    )

                end)

            end
        end
    end
})

--==============================================================
-- THEME SECTION
--==============================================================

SettingsTab:Section({
    Title = "Appearance",
    Box = true
})

local availableThemes = {
    "Dark",
    "Light",
    "Aqua",
    "Amethyst",
    "Rose",
    "Emerald"
}

SettingsTab:Dropdown({

    Title = "Theme",

    Values =
        availableThemes,

    Value = "Dark",

    Callback = function(value)

        State.Theme =
            value

        pcall(function()
            WindUI:SetTheme(value)
        end)

    end
})

SettingsTab:Toggle({

    Title = "Notifications",

    Value = true,

    Callback = function(value)

        State.Notifications =
            value

    end
})

--==============================================================
-- UNLOAD HUB
--==============================================================

SettingsTab:Section({
    Title = "Hub",
    Box = true
})

local Connections = {}

SettingsTab:Button({

    Title = "Unload Hub",

    Desc = "Completely disable Sauucey.cc.",

    Callback = function()

        State.BossHover = false
        State.ChallengeHover = false
        State.DungeonFarm = false

        State.AutoM1 = false
        State.AllSkills = false

        State.FollowPlayer = false
        State.Noclip = false
        State.SpeedEnabled = false

        setFly(false)
        disableSpeed()

        if AntiAFKConnection then

            AntiAFKConnection:Disconnect()

            AntiAFKConnection = nil

        end

        for _, connection in ipairs(Connections) do

            pcall(function()
                connection:Disconnect()
            end)

        end

        pcall(function()

            if Window.Destroy then
                Window:Destroy()
            end

        end)

        notify(
            "Sauucey.cc",
            "Hub unloaded.",
            2
        )
    end
})

--==============================================================
-- FARM MOVEMENT LOOP
--==============================================================

table.insert(
    Connections,

    RunService.Heartbeat:Connect(function()

        if not isAlive() then
            return
        end

        --======================================================
        -- BOSS RUSH
        --======================================================

        if State.BossHover then

            local target

            if State.BossLock
                and bossTargetValid(State.BossTarget) then

                target =
                    State.BossTarget

            else

                target =
                    acquireBossTarget(false)

            end

            if not target then

                State.BossTarget =
                    findBossTarget()

            else

                local position =
                    getBossPosition(target)

                if position then

                    if State.BossAbove
                        and not State.BossBehind then

                        moveAboveBoss(
                            target,
                            State.BossMoveMode
                        )

                    else

                        moveTo(
                            position,
                            State.BossMoveMode
                        )

                    end
                end
            end
        end

        --======================================================
        -- CHALLENGE
        --======================================================

        if State.ChallengeHover then

            local target

            if State.ChallengeLock
                and challengeTargetValid(
                    State.ChallengeTarget
                ) then

                target =
                    State.ChallengeTarget

            else

                target =
                    acquireChallengeTarget(false)

            end

            if target then

                local position =
                    getChallengePosition(target)

                if position then

                    moveTo(
                        position,
                        State.ChallengeMoveMode
                    )

                end
            end
        end

        --======================================================
        -- DUNGEON
        --======================================================

        if State.DungeonFarm then

            local target

            if State.DungeonLock
                and dungeonTargetValid(
                    State.DungeonTarget
                ) then

                target =
                    State.DungeonTarget

            else

                target =
                    acquireDungeonTarget(false)

            end

            if target then

                local position =
                    getDungeonPosition(target)

                if position then

                    moveTo(
                        position,
                        State.DungeonMoveMode
                    )

                end
            end
        end

        --======================================================
        -- PLAYER FOLLOW
        --======================================================

        if State.FollowPlayer then

            updatePlayerFollow()

        end
    end)
)

--==============================================================
-- ABOVE BOSS CONTINUOUS LOCK
--==============================================================

table.insert(
    Connections,

    RunService.RenderStepped:Connect(function()

        if not State.BossHover then
            return
        end

        if not State.BossAbove then
            return
        end

        if State.BossBehind then
            return
        end

        if not isAlive() then
            return
        end

        if bossTargetValid(State.BossTarget) then

            maintainBossAbove(
                State.BossTarget
            )

        end
    end)
)

--==============================================================
-- COMBAT LOOP
--==============================================================

table.insert(
    Connections,

    task.spawn(function()

        while true do

            task.wait(0.08)

            if not LocalPlayer.Parent then
                break
            end

            local farming =
                State.BossHover
                or State.ChallengeHover
                or State.DungeonFarm

            if farming then

                combatTick()

            end
        end
    end)
)

--==============================================================
-- TARGET MONITOR
--==============================================================

table.insert(
    Connections,

    task.spawn(function()

        while true do

            task.wait(0.15)

            --==================================================
            -- BOSS RUSH
            --==================================================

            if State.BossHover then

                if not bossTargetValid(
                    State.BossTarget
                ) then

                    State.BossTarget =
                        findBossTarget()

                end
            end

            --==================================================
            -- CHALLENGE
            --==================================================

            if State.ChallengeHover then

                if not challengeTargetValid(
                    State.ChallengeTarget
                ) then

                    State.ChallengeTarget =
                        findChallengeTarget()

                end
            end

            --==================================================
            -- DUNGEON
            --==================================================

            if State.DungeonFarm then

                if not dungeonTargetValid(
                    State.DungeonTarget
                ) then

                    State.DungeonTarget =
                        findDungeonTarget()

                end
            end
        end
    end)
)

--==============================================================
-- SPEED LOOP
--==============================================================

table.insert(
    Connections,

    RunService.Heartbeat:Connect(function()

        if State.SpeedEnabled then

            applySpeed()

        end
    end)
)

--==============================================================
-- NOCLIP LOOP
--==============================================================

table.insert(
    Connections,

    RunService.Stepped:Connect(function()

        if State.Noclip then

            applyNoclip()

        end
    end)
)

--==============================================================
-- FLY LOOP
--==============================================================

table.insert(
    Connections,

    RunService.RenderStepped:Connect(function()

        if State.Fly then

            updateFly()

        end
    end)
)

--==============================================================
-- HOME STATUS LOOP
--==============================================================

table.insert(
    Connections,

    task.spawn(function()

        while true do

            task.wait(0.5)

            if not StatusParagraph then
                continue
            end

            local bossName = "None"
            local challengeName = "None"
            local dungeonName = "None"

            if State.BossTarget then

                bossName =
                    State.BossTarget.Name

            end

            if State.ChallengeTarget then

                challengeName =
                    State.ChallengeTarget.Name

            end

            if State.DungeonTarget then

                dungeonName =
                    State.DungeonTarget.Name

            end

            pcall(function()

                StatusParagraph:SetDesc(

                    "Boss: "
                    .. bossName
                    .. "\nChallenge: "
                    .. challengeName
                    .. "\nDungeon: "
                    .. dungeonName

                )

            end)
        end
    end)
)

--==============================================================
-- PLAYER LIST REFRESH
--==============================================================

Players.PlayerAdded:Connect(function()
    -- Player dropdown naturally refreshes when reopened.
end)

Players.PlayerRemoving:Connect(function(player)

    if State.SelectedPlayer
        == player.Name then

        State.SelectedPlayer = nil
        State.FollowPlayer = false

    end
end)

--==============================================================
-- AUTO LOAD
--==============================================================

task.spawn(function()

    task.wait(1.5)

    local autoLoad =
        getAutoLoad()

    if autoLoad then

        local configs =
            readConfigs()

        if configs[autoLoad] then

            ConfigName =
                autoLoad

            loadConfig(
                autoLoad
            )

        end
    end
end)

--==============================================================
-- INITIALIZATION
--==============================================================

notify(
    "Dungeon Lootr",
    "Sauucey.cc loaded successfully.",
    3
)

if not AttackRemote then

    notify(
        "Combat",
        "Attack remote was not found.",
        4
    )

end

if not canWriteFiles() then

    notify(
        "Configs",
        "File API unavailable; configs cannot persist.",
        4
    )

end

--==============================================================
-- END
--==============================================================