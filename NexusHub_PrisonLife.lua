--[[
    Nexus Hub — Prison Life (Rayfield)
    ----------------------------------
    Features:
      • Silent Aim: bullets fly to the nearest killable enemy; camera/crosshair
        stay still. Default range is 5000 studs (whole map), walls are ignored.
        Targets only enemies without a ForceField. As a Guard, targets
        Criminals and Inmates marked Hostile, Trespassing, EnteredArmory,
        EquippedHostileTool or PunchedSomeone; innocent inmates are skipped.
      • Realism: miss chance 0–100% (0 = always hit, 100 = always miss; a
        miss still flies toward the target and passes just beside/past him),
        miss type, max distance, visibility check and hit part.
      • Player ESP: Highlight + name, team, distance and health.
      • Safety: the script does NOT call RequestTeamChange, ArrestPlayer,
        meleeEvent or other honeypot remotes. It only intercepts the normal
        ShootEvent that the game already fires on every shot.

    Usage: paste into an executor (Infinite Yield / Delta / Xeno / Real / Solara)
    in Prison Life. RightShift hides/shows the menu.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local IS_MOBILE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local TARGET_INTERVAL = IS_MOBILE and 0.08 or 0.05
local STATUS_INTERVAL = IS_MOBILE and 0.5 or 0.25
local ESP_INTERVAL = IS_MOBILE and 0.25 or 0.12

if game.PlaceId ~= 155615604 then
    warn("[Nexus Hub] This script is only for Prison Life (PlaceId 155615604).")
    return
end

local G = (type(getgenv) == "function" and getgenv()) or _G

if G.__PLSafeCleanup then
    pcall(G.__PLSafeCleanup)
end

-- Disable the old hook (first version): let it pass through, and install
-- the new hook on top as a separate global.
if G.__PLSafeAimHook and G.__PLSafeAimHook.State then
    G.__PLSafeAimHook.State.Aimbot = false
end

local function resetStuckGunState()
    local containers = { LocalPlayer.Character, LocalPlayer:FindFirstChildOfClass("Backpack") }
    for _, container in ipairs(containers) do
        if container then
            for _, tool in ipairs(container:GetChildren()) do
                if tool:IsA("Tool") and tool:GetAttribute("ToolType") == "Gun" then
                    if tool:GetAttribute("Local_IsShooting") == true then
                        tool:SetAttribute("Local_IsShooting", false)
                    end
                end
            end
        end
    end
end

resetStuckGunState()

local State = {
    Aimbot = true,
    MissChance = 0, -- 0 = always hit, 100 = always miss
    MissMode = "near", -- "near" = next to target, "aimed" = where you aimed
    MaxDistance = 5000,
    VisibleOnly = false,
    HitPart = "Body",
    Target = nil,
    PendingShot = nil,
    VisualRedirects = 0,

    ESP = true,
    ESPTags = true,
    ESPHealth = true,
    ESPWalls = true,
    ESPAllies = true,
    ESPDistance = 1000,
}

local GunRemotes = ReplicatedStorage:WaitForChild("GunRemotes", 15)
local ShootEvent = GunRemotes and GunRemotes:WaitForChild("ShootEvent", 15)
if not ShootEvent then
    warn("[Nexus Hub] ShootEvent not found — the game may have updated.")
    return
end

local GunTracersModule = nil
do
    local shared = ReplicatedStorage:FindFirstChild("SharedModules")
    local moduleScript = shared and shared:FindFirstChild("GunTracers")
    if moduleScript then
        local ok, result = pcall(require, moduleScript)
        if ok and type(result) == "table" then
            GunTracersModule = result
        end
    end
end

-- ============================================================
-- Team / target selection
-- ============================================================

local function getMyCharacter()
    local char = LocalPlayer.Character
    if not char then
        return nil
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hum or hum.Health <= 0 or not hrp then
        return nil
    end
    return char, hum, hrp
end

local function isEnemy(player)
    if player == LocalPlayer then
        return false
    end

    local myTeam = LocalPlayer.Team
    local team = player.Team
    if not team or (myTeam and team == myTeam) then
        return false
    end

    local char = player.Character
    if not char then
        return false
    end

    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then
        return false
    end

    if char:FindFirstChildOfClass("ForceField") then
        return false
    end

    -- Prison Life crime flags: a Guard may target an Inmate who is Hostile,
    -- Trespassing (outside allowed areas / police office), EnteredArmory,
    -- EquippedHostileTool or PunchedSomeone. Innocent inmates are skipped.
    if myTeam and myTeam.Name == "Guards" and team.Name == "Inmates" then
        local hostile = char:GetAttribute("Hostile") == true
            or char:GetAttribute("Trespassing") == true
            or char:GetAttribute("EnteredArmory") == true
            or char:GetAttribute("EquippedHostileTool") == true
            or char:GetAttribute("PunchedSomeone") == true
        if not hostile then
            return false
        end
    end

    return true
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function hasLineOfSight(myChar, targetChar, fromPos, toPos)
    rayParams.FilterDescendantsInstances = { myChar, targetChar }
    local result = Workspace:Raycast(fromPos, toPos - fromPos, rayParams)
    return result == nil
end

local function getTargetPart(char, mode)
    local function basePart(name)
        local part = char:FindFirstChild(name)
        if part and part:IsA("BasePart") then
            return part
        end
        return nil
    end

    if mode == "Head" then
        return basePart("Head") or basePart("HumanoidRootPart")
    end

    if mode == "Body" then
        return basePart("HumanoidRootPart") or basePart("Torso") or basePart("UpperTorso") or basePart("Head")
    end

    local parts = {}
    for _, name in ipairs({ "Head", "HumanoidRootPart", "Torso", "UpperTorso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }) do
        local part = basePart(name)
        if part then
            table.insert(parts, part)
        end
    end
    if #parts == 0 then
        return basePart("HumanoidRootPart")
    end
    return parts[math.random(1, #parts)]
end

local function findNearestEnemy()
    local myChar, _, myHRP = getMyCharacter()
    if not myChar then
        return nil
    end

    local myPos = myHRP.Position
    local myHead = myChar:FindFirstChild("Head") or myHRP
    local best = nil
    local bestDist = math.huge

    for _, player in ipairs(Players:GetPlayers()) do
        if isEnemy(player) then
            local char = player.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if hrp then
                local dist = (hrp.Position - myPos).Magnitude
                if dist <= State.MaxDistance and dist < bestDist then
                    local part = getTargetPart(char, State.HitPart)
                    if part then
                        local visible = true
                        if State.VisibleOnly then
                            visible = hasLineOfSight(myChar, char, myHead.Position, part.Position)
                        end
                        if visible then
                            best = {
                                player = player,
                                char = char,
                                humanoid = char:FindFirstChildOfClass("Humanoid"),
                                part = part,
                                distance = dist,
                            }
                            bestDist = dist
                        end
                    end
                end
            end
        end
    end

    return best
end

-- ============================================================
-- Silent Aim: intercept the normal ShootEvent:FireServer
-- ============================================================

-- Important: inside a __namecall hook, do not call Vector3:Cross / :Unit or
-- other namecall methods — some executors (including Real) fail on such nested
-- calls, which aborts shoot() in GunController and leaves Local_IsShooting
-- stuck at true forever. So only pure math and properties are used here.
local function makeMissShot(origin, targetPart, missMode, originalShot)
    if missMode == "aimed" then
        return originalShot
    end

    local targetPos = targetPart.Position
    local tx, ty, tz = targetPos.X, targetPos.Y, targetPos.Z
    local ox, oy, oz = origin.X, origin.Y, origin.Z
    local dx, dy, dz = tx - ox, ty - oy, tz - oz
    local dist = math.sqrt(dx * dx + dy * dy + dz * dz)

    if dist < 0.001 then
        return { origin, Vector3.new(tx + 2.5, ty + 0.5, tz), nil }
    end

    local ux, uy, uz = dx / dist, dy / dist, dz / dist

    -- right = dir × (0, 1, 0) = (-uz, 0, ux)
    local rx, ry, rz = -uz, 0, ux
    local rmag = math.sqrt(rx * rx + ry * ry + rz * rz)
    if rmag < 0.001 then
        rx, ry, rz, rmag = 1, 0, 0, 1
    end
    rx, ry, rz = rx / rmag, ry / rmag, rz / rmag

    -- up = right × dir
    local upx, upy, upz = ry * uz - rz * uy, rz * ux - rx * uz, rx * uy - ry * ux

    local lateral = math.clamp(dist * 0.02, 2.0, 3.5)
    local overshoot = math.clamp(dist * 0.10, 5, 14)
    local side = (math.random() < 0.5) and -1 or 1
    local vertical = (math.random() * 2 - 1) * lateral * 0.25
    local along = dist + overshoot
    local missPos = Vector3.new(
        ox + ux * along + rx * (lateral * side) + upx * vertical,
        oy + uy * along + ry * (lateral * side) + upy * vertical,
        oz + uz * along + rz * (lateral * side) + upz * vertical
    )

    -- hitPart = nil is the normal "miss" format for ShootEvent.
    return { origin, missPos, nil }
end

local PENDING_TTL = 0.5

local function getPendingShot(state)
    local pending = state.PendingShot
    if pending and (os.clock() - (pending.created or 0)) <= PENDING_TTL then
        return pending
    end
    return nil
end

-- Called from the GunTracers wrapper BEFORE FireServer: picks the target and
-- the hit/miss decision once per shot (for shotguns, for all pellets), so the
-- visual tracer and the server bullet travel identically.
local function buildPendingShot(state, muzzlePos, originalLookAt)
    local target = state.Target
    if not target then
        return nil
    end

    local part = target.part
    if not part or not part.Parent then
        return nil
    end

    local hum = target.humanoid
    if hum and hum.Health <= 0 then
        return nil
    end

    local targetPos = part.Position
    local isHit = (math.random() * 100) >= state.MissChance
    local pending

    if isHit then
        pending = {
            created = os.clock(),
            hit = true,
            target = target,
            targetPos = targetPos,
            shotPos = targetPos,
        }
    elseif state.MissMode == "aimed" then
        pending = {
            created = os.clock(),
            hit = false,
            original = true,
            target = target,
            targetPos = targetPos,
            shotPos = originalLookAt,
        }
    else
        local missShot = makeMissShot(muzzlePos, part, state.MissMode, nil)
        local missPos = (type(missShot) == "table" and missShot[2]) or targetPos
        pending = {
            created = os.clock(),
            hit = false,
            target = target,
            targetPos = targetPos,
            shotPos = missPos,
        }
    end

    state.PendingShot = pending
    state.VisualRedirects = (state.VisualRedirects or 0) + 1
    return pending
end

local function computeVisualAim(state, muzzlePos, originalLookAt)
    local pending = getPendingShot(state)
    if not pending then
        pending = buildPendingShot(state, muzzlePos, originalLookAt)
    end
    if not pending then
        return nil
    end
    if pending.original then
        return originalLookAt
    end
    return pending.shotPos or originalLookAt
end

local function buildItemsFromPending(items, pending)
    if not pending or pending.original then
        return nil
    end

    local target = pending.target
    local part = target and target.part
    if not part or not part.Parent then
        return nil
    end

    local hum = target.humanoid
    if hum and hum.Health <= 0 then
        return nil
    end

    local newItems = {}
    for i = 1, #items do
        local shot = items[i]
        if type(shot) == "table" and shot[1] then
            if pending.hit then
                newItems[i] = { shot[1], pending.targetPos or part.Position, part }
            else
                newItems[i] = { shot[1], pending.shotPos, nil }
            end
        else
            newItems[i] = shot
        end
    end

    return newItems
end

local function redirectItems(items, state)
    -- Fallback path in case the tracer wrapper did not run.
    local target = state.Target
    if not target then
        return nil
    end

    local part = target.part
    if not part or not part.Parent then
        return nil
    end

    local hum = target.humanoid
    if hum and hum.Health <= 0 then
        return nil
    end

    local targetPos = part.Position
    local isHit = (math.random() * 100) >= state.MissChance
    local newItems = {}

    for i = 1, #items do
        local shot = items[i]
        if type(shot) == "table" and shot[1] then
            if isHit then
                newItems[i] = { shot[1], targetPos, part }
            else
                newItems[i] = makeMissShot(shot[1], part, state.MissMode, shot)
            end
        else
            newItems[i] = shot
        end
    end

    return newItems
end

local function installAimHook()
    -- Reuse only the fixed hook (__PLSafeAimHook2).
    -- The old __PLSafeAimHook stays in the chain with Aimbot=false and simply
    -- passes the call through.
    if G.__PLSafeAimHook2 then
        G.__PLSafeAimHook2.State = State
        return true
    end

    if type(hookmetamethod) ~= "function" or type(newcclosure) ~= "function" or type(getnamecallmethod) ~= "function" then
        return false, "executor does not support hookmetamethod/newcclosure"
    end

    local oldNamecall
    local ok, err = pcall(function()
        oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
            local hookState = G.__PLSafeAimHook2 and G.__PLSafeAimHook2.State

            if hookState and hookState.Aimbot and self == ShootEvent and getnamecallmethod() == "FireServer" then
                local fromExecutor = (type(checkcaller) == "function") and checkcaller()
                if not fromExecutor then
                    local args = table.pack(...)
                    local items = args[1]
                    if type(items) == "table" and #items > 0 then
                        -- pcall is required: even an unexpected error must not
                        -- abort the normal shot and hang Local_IsShooting.
                        local pending = getPendingShot(hookState)
                        hookState.PendingShot = nil

                        local redirectOk, newItems
                        if pending then
                            redirectOk, newItems = pcall(buildItemsFromPending, items, pending)
                        else
                            redirectOk, newItems = pcall(redirectItems, items, hookState)
                        end

                        if redirectOk and type(newItems) == "table" then
                            args[1] = newItems
                            return oldNamecall(self, table.unpack(args, 1, args.n))
                        end
                    end
                end
            end

            return oldNamecall(self, ...)
        end))
    end)

    if not ok then
        return false, tostring(err)
    end

    G.__PLSafeAimHook2 = {
        State = State,
        Old = oldNamecall,
    }
    return true
end

local function isLocalShotOrigin(muzzlePos)
    -- GunTracers is also called for other players' shots (ClientReplicator),
    -- so redirect only tracers that start at our own character
    -- (local GunController).
    local _, _, myHRP = getMyCharacter()
    if not myHRP or not muzzlePos then
        return false
    end
    local dx = muzzlePos.X - myHRP.Position.X
    local dy = muzzlePos.Y - myHRP.Position.Y
    local dz = muzzlePos.Z - myHRP.Position.Z
    return (dx * dx + dy * dy + dz * dz) <= 400 -- 20 studs
end

local function installTracerHook()
    -- Remove old wrappers if the script was restarted.
    if G.__PLSafeTracersHooked then
        local previous = G.__PLSafeTracersHooked
        if previous.Module then
            for name, original in pairs(previous.Originals or {}) do
                previous.Module[name] = original
            end
        end
        G.__PLSafeTracersHooked = nil
    end

    if type(GunTracersModule) ~= "table" then
        return false, "GunTracers module not found"
    end

    local originals = {}
    for _, name in ipairs({ "createBullet", "createSniper", "createTaser" }) do
        local original = GunTracersModule[name]
        if type(original) == "function" then
            originals[name] = original
            GunTracersModule[name] = function(a, lookAt, ...)
                local hookState = G.__PLSafeAimHook2 and G.__PLSafeAimHook2.State
                if hookState and hookState.Aimbot and isLocalShotOrigin(a) then
                    local ok, newLookAt = pcall(computeVisualAim, hookState, a, lookAt)
                    if ok and typeof(newLookAt) == "Vector3" then
                        return original(a, newLookAt, ...)
                    end
                end
                return original(a, lookAt, ...)
            end
        end
    end

    G.__PLSafeTracersHooked = {
        Module = GunTracersModule,
        Originals = originals,
    }
    return true
end

-- ============================================================
-- ESP / player highlighting (client-side only, no remotes)
-- ============================================================

local espEntries = {}
local espConn = nil

local function destroyEntry(player)
    local entry = espEntries[player]
    if not entry then
        return
    end
    espEntries[player] = nil
    if entry.highlight then
        entry.highlight:Destroy()
    end
    if entry.gui then
        entry.gui:Destroy()
    end
end

local function clearESP()
    local players = {}
    for player in pairs(espEntries) do
        table.insert(players, player)
    end
    for _, player in ipairs(players) do
        destroyEntry(player)
    end
end

local function getPlayerVisual(player, enemy)
    local myTeam = LocalPlayer.Team
    local team = player.Team

    if enemy then
        return Color3.fromRGB(255, 70, 70), "enemy"
    end

    if myTeam and team == myTeam then
        return Color3.fromRGB(0, 180, 255), "ally"
    end

    if myTeam and myTeam.Name == "Guards" and team and team.Name == "Inmates" then
        return Color3.fromRGB(255, 175, 60), "inmate"
    end

    return Color3.fromRGB(180, 180, 180), "neutral"
end

local function createESPEntry(player, char, hrp, color)
    local highlight = Instance.new("Highlight")
    highlight.Name = "PL_SafeHighlight"
    highlight.Adornee = char
    highlight.Parent = char
    highlight.FillTransparency = 0.6
    highlight.OutlineTransparency = 0
    highlight.DepthMode = State.ESPWalls and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded

    local head = char:FindFirstChild("Head") or hrp

    local gui = Instance.new("BillboardGui")
    gui.Name = "PL_SafeTag"
    gui.Adornee = head
    gui.Parent = head
    gui.Size = UDim2.fromOffset(220, 48)
    gui.StudsOffset = Vector3.new(0, 2.4, 0)
    gui.AlwaysOnTop = State.ESPWalls
    gui.MaxDistance = State.ESPDistance
    gui.Enabled = State.ESPTags
    gui.ResetOnSpawn = false

    local nameLabel = Instance.new("TextLabel")
    nameLabel.Name = "Name"
    nameLabel.BackgroundTransparency = 1
    nameLabel.BorderSizePixel = 0
    nameLabel.Position = UDim2.new(0, 0, 0, 0)
    nameLabel.Size = UDim2.new(1, 0, 0, 20)
    nameLabel.Font = Enum.Font.GothamBold
    nameLabel.TextSize = 13
    nameLabel.TextStrokeTransparency = 0.25
    nameLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
    nameLabel.TextColor3 = color
    nameLabel.Text = player.DisplayName or player.Name
    nameLabel.Parent = gui

    local infoLabel = Instance.new("TextLabel")
    infoLabel.Name = "Info"
    infoLabel.BackgroundTransparency = 1
    infoLabel.BorderSizePixel = 0
    infoLabel.Position = UDim2.new(0, 0, 0, 19)
    infoLabel.Size = UDim2.new(1, 0, 0, 16)
    infoLabel.Font = Enum.Font.GothamMedium
    infoLabel.TextSize = 11
    infoLabel.TextStrokeTransparency = 0.35
    infoLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
    infoLabel.TextColor3 = color
    infoLabel.Text = ""
    infoLabel.Parent = gui

    local barBg = Instance.new("Frame")
    barBg.Name = "HealthBg"
    barBg.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
    barBg.BackgroundTransparency = 0.25
    barBg.BorderSizePixel = 0
    barBg.Position = UDim2.new(0.12, 0, 1, -10)
    barBg.Size = UDim2.new(0.76, 0, 0, 5)
    barBg.Parent = gui

    local barCorner = Instance.new("UICorner")
    barCorner.CornerRadius = UDim.new(1, 0)
    barCorner.Parent = barBg

    local barFill = Instance.new("Frame")
    barFill.Name = "HealthFill"
    barFill.BackgroundColor3 = Color3.fromRGB(70, 220, 100)
    barFill.BorderSizePixel = 0
    barFill.Size = UDim2.new(1, 0, 1, 0)
    barFill.Parent = barBg

    local fillCorner = Instance.new("UICorner")
    fillCorner.CornerRadius = UDim.new(1, 0)
    fillCorner.Parent = barFill

    return {
        char = char,
        head = head,
        hrp = hrp,
        highlight = highlight,
        gui = gui,
        nameLabel = nameLabel,
        infoLabel = infoLabel,
        barBg = barBg,
        barFill = barFill,
    }
end

local function setIfChanged(inst, prop, value)
    if inst[prop] ~= value then
        inst[prop] = value
    end
end

local function updatePlayerESP(player, myPos)
    if player == LocalPlayer then
        destroyEntry(player)
        return
    end

    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local enemy = isEnemy(player)
    local show = State.ESPAllies or enemy
    local dist = (myPos and hrp) and (hrp.Position - myPos).Magnitude or math.huge

    if char and hum and hum.Health > 0 and hrp and show and dist <= State.ESPDistance then
        local color, role = getPlayerVisual(player, enemy)
        local entry = espEntries[player]

        if entry and entry.char ~= char then
            destroyEntry(player)
            entry = nil
        end

        if not entry then
            entry = createESPEntry(player, char, hrp, color)
            espEntries[player] = entry
        end

        setIfChanged(entry.highlight, "FillColor", color)
        setIfChanged(entry.highlight, "OutlineColor", color:Lerp(Color3.new(1, 1, 1), 0.35))
        setIfChanged(entry.highlight, "FillTransparency", 0.6)
        setIfChanged(entry.highlight, "OutlineTransparency", 0)
        setIfChanged(entry.highlight, "DepthMode", State.ESPWalls and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded)

        if entry.head.Parent ~= char then
            local newHead = char:FindFirstChild("Head") or hrp
            if newHead ~= entry.head then
                entry.head = newHead
                entry.gui.Parent = newHead
                entry.gui.Adornee = newHead
            end
        end

        setIfChanged(entry.gui, "AlwaysOnTop", State.ESPWalls)
        setIfChanged(entry.gui, "MaxDistance", State.ESPDistance)
        setIfChanged(entry.gui, "Enabled", State.ESPTags)
        setIfChanged(entry.nameLabel, "Text", player.DisplayName or player.Name)
        setIfChanged(entry.nameLabel, "TextColor3", color)
        local infoText = string.format("%s • %s • %d studs", player.Team and player.Team.Name or "?", tostring(role or "?"), math.floor(dist + 0.5))
        setIfChanged(entry.infoLabel, "Text", infoText)
        setIfChanged(entry.infoLabel, "TextColor3", color)

        setIfChanged(entry.barBg, "Visible", State.ESPHealth)
        local ratio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
        setIfChanged(entry.barFill, "Size", UDim2.new(ratio, 0, 1, 0))
        local barColor
        if ratio > 0.5 then
            barColor = Color3.fromRGB(70, 220, 100)
        elseif ratio > 0.25 then
            barColor = Color3.fromRGB(255, 190, 60)
        else
            barColor = Color3.fromRGB(255, 70, 70)
        end
        setIfChanged(entry.barFill, "BackgroundColor3", barColor)
    else
        destroyEntry(player)
    end
end

local function updateESP()
    if not State.ESP then
        clearESP()
        return
    end

    local _, _, myHRP = getMyCharacter()
    local myPos = myHRP and myHRP.Position or nil

    for _, player in ipairs(Players:GetPlayers()) do
        local ok, err = pcall(updatePlayerESP, player, myPos)
        if not ok then
            G.__PLSafeLastError = "ESP " .. player.Name .. ": " .. tostring(err)
            destroyEntry(player)
        end
    end
end

-- ============================================================
-- Rayfield loading
-- ============================================================

local function fetchSource(url)
    local ok, body = pcall(function()
        return game:HttpGet(url)
    end)
    if ok and type(body) == "string" and #body > 1000 then
        return body
    end

    local req = (syn and syn.request) or (http and http.request) or http_request or request
    if type(req) == "function" then
        local ok2, res = pcall(req, { Url = url, Method = "GET" })
        if ok2 and type(res) == "table" then
            local body2 = res.Body or res.body
            if type(body2) == "string" and #body2 > 1000 then
                return body2
            end
        end
    end

    return nil
end

local rayfieldSource = nil
for _, url in ipairs({
    "https://sirius.menu/rayfield",
    "https://raw.githubusercontent.com/jensonhirst/Rayfield/main/source",
    "https://raw.githubusercontent.com/SiriusSoftwareLtd/Rayfield/main/source",
}) do
    rayfieldSource = fetchSource(url)
    if rayfieldSource then
        break
    end
end

if not rayfieldSource then
    warn("[Nexus Hub] Failed to download Rayfield. Check your internet/executor.")
    return
end

local rayfieldChunk, compileErr = loadstring(rayfieldSource)
if not rayfieldChunk then
    warn("[Nexus Hub] Rayfield compile error: " .. tostring(compileErr))
    return
end

local okRayfield, Rayfield = pcall(rayfieldChunk)
if not okRayfield or type(Rayfield) ~= "table" then
    warn("[Nexus Hub] Rayfield start error: " .. tostring(Rayfield))
    return
end

-- ============================================================
-- Rayfield menu
-- ============================================================

local Window = Rayfield:CreateWindow({
    Name = "Nexus Hub",
    LoadingTitle = "Nexus Hub",
    LoadingSubtitle = "Prison Life • Rayfield",
    Theme = "Default",
    Icon = 0,
    ToggleUIKeybind = "RightShift",
    ShowText = "Menu",
    DisableRayfieldPrompts = true,
    ConfigurationSaving = {
        Enabled = false,
        FolderName = "NexusHub",
        FileName = "NexusHub",
    },
    Discord = {
        Enabled = false,
        Invite = "",
        RememberJoins = false,
    },
    KeySystem = false,
})

local aimTab = Window:CreateTab("Aimbot")
local espTab = Window:CreateTab("ESP")
local infoTab = Window:CreateTab("Safety")

local aimStatusLabel = nil

aimTab:CreateSection("Silent Aim")
aimTab:CreateParagraph({
    Title = "How it works",
    Content = "Bullets are redirected to the nearest killable enemy through the normal ShootEvent. Camera and crosshair do not move. Visual tracers also fly to the target instead of the crosshair. Default range is 5000 studs (whole map); walls are ignored. Enemies with a ForceField are skipped. As a Guard, targets Criminals and Inmates marked Hostile, Trespassing, EnteredArmory, EquippedHostileTool or PunchedSomeone; innocent inmates are skipped.",
})

aimTab:CreateParagraph({
    Title = "Prison Life target rules",
    Content = "Guards target Criminals and Inmates marked Hostile, Trespassing (illegal area or police office), EnteredArmory, EquippedHostileTool or PunchedSomeone. Dead players and players with a ForceField are always ignored.",
})

local aimToggle
aimToggle = aimTab:CreateToggle({
    Name = "Enable aimbot",
    CurrentValue = true,
    Flag = "AimEnabled",
    Callback = function(value)
        State.Aimbot = value
    end,
})

aimTab:CreateSlider({
    Name = "Miss chance",
    Range = { 0, 100 },
    Increment = 5,
    Suffix = "%",
    CurrentValue = 0,
    Flag = "AimMissChance",
    Callback = function(value)
        State.MissChance = value
    end,
})

aimTab:CreateParagraph({
    Title = "Miss chance",
    Content = "0% — the bullet always goes to the target. 100% — always miss: the bullet still flies toward the target and passes just beside/past him. At 100% the aimbot intentionally misses.",
})

aimTab:CreateDropdown({
    Name = "Miss type",
    Options = { "Near miss (past target)", "At crosshair" },
    CurrentOption = { "Near miss (past target)" },
    Flag = "AimMissMode",
    Callback = function(option)
        local value = type(option) == "table" and option[1] or option
        State.MissMode = (value == "At crosshair") and "aimed" or "near"
    end,
})

aimTab:CreateSlider({
    Name = "Max distance",
    Range = { 50, 5000 },
    Increment = 50,
    Suffix = "studs",
    CurrentValue = 5000,
    Flag = "AimMaxDistance",
    Callback = function(value)
        State.MaxDistance = value
    end,
})

aimTab:CreateToggle({
    Name = "Visible targets only",
    CurrentValue = false,
    Flag = "AimVisibleOnly",
    Callback = function(value)
        State.VisibleOnly = value
    end,
})

aimTab:CreateDropdown({
    Name = "Hit part",
    Options = { "Body", "Head", "Random" },
    CurrentOption = { "Body" },
    Flag = "AimHitPart",
    Callback = function(option)
        local value = type(option) == "table" and option[1] or option
        State.HitPart = value or "Body"
    end,
})

aimStatusLabel = aimTab:CreateLabel("Target: —")

aimTab:CreateButton({
    Name = "Check nearest target",
    Callback = function()
        local target = findNearestEnemy()
        if target then
            Rayfield:Notify({
                Title = "Target found",
                Content = string.format("%s | %d studs | %s", target.player.Name, math.floor(target.distance + 0.5), State.HitPart),
                Duration = 5,
                Image = 4483362458,
            })
        else
            Rayfield:Notify({
                Title = "No target",
                Content = "No suitable enemy in range and line of sight.",
                Duration = 5,
                Image = 4483362458,
            })
        end
    end,
})

espTab:CreateSection("Player ESP")
espTab:CreateParagraph({
    Title = "ESP / Highlight",
    Content = "Fully client-side highlighting: Highlight + name, team, distance and health. Sends no remote events.",
})

espTab:CreateToggle({
    Name = "Player ESP",
    CurrentValue = true,
    Flag = "EspEnabled",
    Callback = function(value)
        State.ESP = value
    end,
})

espTab:CreateToggle({
    Name = "Names and distance",
    CurrentValue = true,
    Flag = "EspTags",
    Callback = function(value)
        State.ESPTags = value
    end,
})

espTab:CreateToggle({
    Name = "Health bar",
    CurrentValue = true,
    Flag = "EspHealth",
    Callback = function(value)
        State.ESPHealth = value
    end,
})

espTab:CreateToggle({
    Name = "Visible through walls",
    CurrentValue = true,
    Flag = "EspWalls",
    Callback = function(value)
        State.ESPWalls = value
    end,
})

espTab:CreateToggle({
    Name = "Show allies",
    CurrentValue = true,
    Flag = "EspAllies",
    Callback = function(value)
        State.ESPAllies = value
    end,
})

espTab:CreateSlider({
    Name = "ESP distance",
    Range = { 50, 1500 },
    Increment = 50,
    Suffix = "studs",
    CurrentValue = 1000,
    Flag = "EspDistance",
    Callback = function(value)
        State.ESPDistance = value
    end,
})

infoTab:CreateParagraph({
    Title = "Performance",
    Content = IS_MOBILE
        and "Mobile mode: Rayfield supports touch, and the Show Menu button at the top opens the menu. ESP updates 4 times/sec, target selection ~12 times/sec, and properties change only when values change to reduce load on the phone."
        or "PC mode: open the menu with RightShift; ESP updates ~8 times/sec. On mobile, intervals automatically become slower and a Show Menu button appears at the top.",
})

infoTab:CreateSection("Safety rules")
infoTab:CreateParagraph({
    Title = "What the script does NOT do",
    Content = "Does not call RequestTeamChange, ArrestPlayer, meleeEvent or other honeypot remotes. Does not change your team, teleport, spam shots or touch other players' items.",
})

infoTab:CreateParagraph({
    Title = "How to reduce ban risk",
    Content = "Keep miss chance at 20–40%, don't use aimbot on streamers/admins and don't leave it on all the time. The script only uses the normal ShootEvent, but there is no 100% guarantee against bans.",
})

infoTab:CreateButton({
    Name = "Panic: disable aimbot",
    Callback = function()
        State.Aimbot = false
        if aimToggle and aimToggle.Set then
            pcall(function()
                aimToggle:Set(false)
            end)
        end
        Rayfield:Notify({
            Title = "Aimbot disabled",
            Content = "ESP remains enabled.",
            Duration = 4,
            Image = 4483362458,
        })
    end,
})

infoTab:CreateButton({
    Name = "Reset stuck gun",
    Callback = function()
        resetStuckGunState()
        Rayfield:Notify({
            Title = "Gun state reset",
            Content = "Shooting flag cleared. Re-equip your weapon (slot 1/2).",
            Duration = 4,
            Image = 4483362458,
        })
    end,
})

local cleanup

infoTab:CreateButton({
    Name = "Disable everything and close menu",
    Callback = function()
        if cleanup then
            task.defer(cleanup)
        end
    end,
})

-- ============================================================
-- Startup
-- ============================================================

local hookOk, hookErr = installAimHook()
if not hookOk then
    warn("[Nexus Hub] Aimbot unavailable: " .. tostring(hookErr))
end

local tracerOk, tracerErr = installTracerHook()
if not tracerOk then
    warn("[Nexus Hub] Visual tracers were not intercepted: " .. tostring(tracerErr))
end

local statusAccum = 0
local espAccum = 0
local targetAccum = 0
local lastStatus = ""

local function updateTargetCache(dt)
    if not State.Aimbot then
        State.Target = nil
        targetAccum = 0
        return
    end

    targetAccum = targetAccum + dt
    if targetAccum < TARGET_INTERVAL then
        return
    end
    targetAccum = 0

    local ok, target = pcall(findNearestEnemy)
    if ok then
        State.Target = target
    else
        State.Target = nil
    end
end

local function updateStatus(dt)
    statusAccum = statusAccum + dt
    if statusAccum < STATUS_INTERVAL then
        return
    end
    statusAccum = 0

    if not aimStatusLabel then
        return
    end

    local text
    if not State.Aimbot then
        text = "Target: — (aimbot disabled)"
    else
        local target = State.Target
        if target then
            text = string.format("Target: %s | %d studs | %s", target.player.Name, math.floor(target.distance + 0.5), State.HitPart)
        else
            text = "Target: none in range/line of sight"
        end
    end

    if text ~= lastStatus then
        lastStatus = text
        pcall(function()
            aimStatusLabel:Set(text)
        end)
    end
end

espConn = RunService.Heartbeat:Connect(function(dt)
    local ok, err = pcall(function()
        updateTargetCache(dt)
        updateStatus(dt)
        espAccum = espAccum + dt
        if espAccum >= ESP_INTERVAL then
            espAccum = 0
            updateESP()
        end
    end)
    if not ok then
        G.__PLSafeLastError = "loop: " .. tostring(err)
        warn("[Nexus Hub] loop: " .. tostring(err))
    end
end)

cleanup = function()
    State.Aimbot = false
    State.Target = nil
    State.PendingShot = nil
    State.ESP = false
    clearESP()
    if espConn then
        espConn:Disconnect()
        espConn = nil
    end
    if G.__PLSafeTracersHooked then
        local hooked = G.__PLSafeTracersHooked
        if hooked.Module then
            for name, original in pairs(hooked.Originals or {}) do
                hooked.Module[name] = original
            end
        end
        G.__PLSafeTracersHooked = nil
    end
    if G.__PLSafeAimHook2 then
        G.__PLSafeAimHook2.State = State
    end
    if G.__PLSafeCleanup == cleanup then
        G.__PLSafeCleanup = nil
    end
    if G.__PLSafeRayfield == Rayfield then
        G.__PLSafeRayfield = nil
    end
    pcall(function()
        Rayfield:Destroy()
    end)
end

G.__PLSafeRayfield = Rayfield
G.__PLSafeCleanup = cleanup

if hookOk then
    Rayfield:Notify({
        Title = "Nexus Hub",
        Content = tracerOk
            and "Menu loaded. RightShift hides/shows it. Aimbot enabled, 0% miss chance; visual tracers also fly to the target."
            or "Menu loaded. RightShift hides/shows it. Aimbot enabled, 0% miss chance (visual tracers were not intercepted).",
        Duration = 8,
        Image = 4483362458,
    })
else
    Rayfield:Notify({
        Title = "Aimbot unavailable",
        Content = "Executor does not support hookmetamethod/newcclosure. ESP still works.",
        Duration = 8,
        Image = 4483362458,
    })
end
