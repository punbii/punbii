-- punbii.lua
-- punbii — Blox Fruits hub. One file. Lua 5.1, executor.
-- LUXXID bench build. re-derive per game build: every game-specific key lives in CONFIG at the top.
-- re-derive per build, block is at the top.

-- ============================================================
-- CONFIG  (re-derive per Blox Fruits update; block is at the top)
-- ============================================================
local CONFIG = {
    NAME     = "punbii",
    PLACE_ID = 2753915549,  -- FILL: confirm game.PlaceId on your join

    -- remote/invoke keys measured from the mail
    REMOTES = {
        comm_f         = "CommF_",
        server_browser = "__ServerBrowser",
        register_hit   = "RE/RegisterHit",
        register_atk   = "RE/RegisterAttack",
        shoot_gun      = "RE/ShootGunEvent",
        validator2     = "Validator2",
        submarine      = "RF/SubmarineTransportation",
    },

    -- services and top-level paths
    PATHS = {
        enemies      = "Enemies",
        sea_beasts   = "SeaBeasts",
        boats        = "Boats",
        map          = "Map",
        world_origin = "_WorldOrigin",
        characters   = "Characters",
        remotes      = "ReplicatedStorage.Remotes",
        modules      = "ReplicatedStorage.Modules",
        quests       = "ReplicatedStorage.Quests",
        guide_module = "ReplicatedStorage.GuideModule",
        item_config  = "ReplicatedStorage.ItemConfig",
        danger_dist  = "ReplicatedStorage.DangerDistance",
        player_gui   = "PlayerGui.Main",
    },

    -- loop tuning, bounded
    FARM = {
        TICK           = 0.1,
        MAX_TARGETS    = 64,
        ATTACK_RANGE   = 30,
        INTERACT_RANGE = 8,
        MAX_LOOP_ITERS = 100000,
    },

    HOP = {
        MAX_PLAYERS  = 12,
        MAX_ATTEMPTS = 5,
        DELAY        = 2.0,
        PAGE_SCAN    = 100,
        PAGE_WAIT    = 0.2,
    },

    -- combat defaults (tunable at runtime via the menu)
    COMBAT = {
        FAST_ATTACK       = true,
        FAST_ATTACK_DELAY = 0.3,
        DOUBLE_ATTACK     = false,
        ATTACK_MOBS       = true,
        ATTACK_PLAYERS    = false,
        ATTACK_SEABEASTS  = true,
        ATTACK_BOATS      = false,
        BRING_MONSTER     = true,
        BRING_RADIUS      = 250,
        MASTERY_FARM      = false,
        HEALTH_MOB_PCT    = 50,
        AUTO_HAKI         = true,
        AUTO_WEAPON       = "Melee",  -- "Melee" | "Sword" | "Gun" | "Blox Fruit"
    },

    TRAVEL = {
        TWEEN_SPEED      = 250,
        POS_Y            = 15,
        BOAT_SPEED       = 250,
        BOAT_POS_Y       = 31,
        BYPASS_TP        = true,
        FORCE_ANCHORED_Y = true,
    },

    QUEST = {
        FARM_MODE  = "Double Quest", -- "Single Quest" | "Double Quest" | "Triple Quest"
        AUTO_QUEST = true,
    },

    FRUIT = {
        TELEPORT_OFFSET = Vector3.new(0, 3, 0),
    },

    ESP = {
        FRUIT_COLOR = Color3.fromRGB(255, 200, 0),
        ENEMY_COLOR = Color3.fromRGB(255, 80, 80),
        CHEST_COLOR = Color3.fromRGB(80, 200, 255),
        ENABLED     = true,
    },

    ENABLED = {
        auto_farm      = true,
        auto_quest     = true,
        auto_chest     = true,
        fruit_finder   = true,
        fruit_teleport = true,
        fast_attack    = true,
        bring_monster  = true,
        auto_haki      = true,
        server_hop     = false,
        auto_sell      = false,
        esp            = true,
        aimbot_assist  = false,
    },
}

-- ============================================================
-- SERVICES
-- ============================================================
local cloneref_ = cloneref or function(x) return x end
local Players     = cloneref_(game:GetService("Players"))
local Replicated  = cloneref_(game:GetService("ReplicatedStorage"))
local Workspace   = cloneref_(game:GetService("Workspace"))
local RunService  = cloneref_(game:GetService("RunService"))
local Collection  = cloneref_(game:GetService("CollectionService"))
local Lighting    = cloneref_(game:GetService("Lighting"))
local Http        = cloneref_(game:GetService("HttpService"))
local Teleport    = cloneref_(game:GetService("TeleportService"))
local GuiService  = cloneref_(game:GetService("GuiService"))
local LocalPlayer = Players.LocalPlayer

local function now() return tick() end
local function wait_s(s)
    local t0 = now()
    while now() - t0 < s do RunService.Heartbeat:Wait() end
end
local function wait_child(parent, name, timeout)
    timeout = timeout or 10
    local t0 = now()
    while now() - t0 < timeout do
        local c = parent:FindFirstChild(name, true)
        if c then return c end
        RunService.Heartbeat:Wait()
    end
    return nil
end
local function dist(a, b) return (a - b).Magnitude end

-- ============================================================
-- CORE HANDLES
-- ============================================================
local Data      = LocalPlayer:WaitForChild("Data", 10)
local Level     = Data and Data:WaitForChild("Level", 10)
local Beli      = Data and Data:WaitForChild("Beli", 10)
local Fragments = Data and Data:WaitForChild("Fragments", 10)
local Character, Humanoid, HRP
local function bind_char(c)
    if not c then return end
    Character = c
    Humanoid  = c:WaitForChild("Humanoid", 10)
    HRP       = c:WaitForChild("HumanoidRootPart", 10)
end
bind_char(LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait())
LocalPlayer.CharacterAdded:Connect(bind_char)

local Enemies      = Workspace:WaitForChild(CONFIG.PATHS.enemies, 10)
local SeaBeasts    = Workspace:WaitForChild(CONFIG.PATHS.sea_beasts, 10)
local Boats        = Workspace:WaitForChild(CONFIG.PATHS.boats, 10)
local WorldOrigin  = Workspace:WaitForChild(CONFIG.PATHS.world_origin, 10)
local Characters   = Workspace:WaitForChild(CONFIG.PATHS.characters, 10)
local Remotes      = Replicated:WaitForChild("Remotes", 10)
local CommF        = Remotes and Remotes:WaitForChild(CONFIG.REMOTES.comm_f, 10)
local Modules      = Replicated:WaitForChild("Modules", 10)
local Net          = Modules and Modules:WaitForChild("Net", 10)
local ServerBrowser= Replicated:WaitForChild(CONFIG.REMOTES.server_browser, 10)
local RegisterAtk  = Net and Net:WaitForChild(CONFIG.REMOTES.register_atk, 10)
local ShootGunEvt  = Net and Net:FindFirstChild(CONFIG.REMOTES.shoot_gun)
local Validator2   = Remotes and Remotes:WaitForChild(CONFIG.REMOTES.validator2, 10)
local RegisterHit  = Net and pcall(function() return Net:RemoteEvent("RegisterHit", true) end)
if type(RegisterHit) ~= "userdata" and type(RegisterHit) ~= "table" then RegisterHit = nil end

local GuideModule = pcall(function() return require(Replicated:WaitForChild("GuideModule", 5)) end)
if type(GuideModule) ~= "table" then GuideModule = nil end
local ItemConfig  = pcall(function() return require(Replicated:WaitForChild("ItemConfig", 5)) end)
if type(ItemConfig) ~= "table" then ItemConfig = nil end
local CombatUtil  = pcall(function() return require(Modules:WaitForChild("CombatUtil", 5)) end)
if type(CombatUtil) ~= "table" then CombatUtil = nil end
local CombatController = pcall(function() return require(Replicated.Controllers:WaitForChild("CombatController", 5)) end)
if type(CombatController) ~= "table" then CombatController = nil end

local function fire_comm(...)
    if not CommF then return nil end
    local ok, res = pcall(function() return CommF:InvokeServer(...) end)
    if not ok then return nil end
    return res
end
local function inv_net(name, ...)
    if not Net then return nil end
    local rf = Net:FindFirstChild(name)
    if not rf or not rf.InvokeServer then return nil end
    local ok, res = pcall(function() return rf:InvokeServer(...) end)
    if not ok then return nil end
    return res
end

-- ============================================================
-- COMBAT: CanAttack hook + validator token
-- ============================================================
if CombatUtil and CombatUtil.CanAttack and hookfunction then
    pcall(function()
        hookfunction(CombatUtil.CanAttack, function() return true end)
    end)
end

local ValidatorToken
do
    local upv
    pcall(function() upv = getupvalue(CombatController.Attack, 9) end)
    ValidatorToken = function()
        if not upv then pcall(function() upv = getupvalue(CombatController.Attack, 9) end) end
        if not upv then return 0, 0 end
        local a = getupvalue(upv, 15)
        local b = getupvalue(upv, 13)
        local c = getupvalue(upv, 16)
        local d = getupvalue(upv, 17)
        local e = getupvalue(upv, 14)
        local f = getupvalue(upv, 18)
        local g = getupvalue(upv, 19)
        if not (a and b and c and d and e and f and g) then return 0, 0 end
        local n = ((a * e + b * c) % d * d + b * e) % f
        local n2 = math.floor(n / d)
        local n3 = n - n2 * d
        local n4 = g + 1
        pcall(function()
            setupvalue(upv, 15, n2)
            setupvalue(upv, 13, n3)
            setupvalue(upv, 19, n4)
        end)
        return math.floor(n / f * 16777215), n4
    end
end

-- ============================================================
-- FAST ATTACK ENGINE
-- ============================================================
local FastAttack
do
    local state = {
        LastCombo = 0, ComboTime = 0, MaxHits = 2, IgnoredTools = {},
        OverheatData = { Dragonstorm = { MaxOverheat = 3, Cooldown = 0, TotalOverheat = 0, Distance = 500, Shooting = false } },
        ShootsPerTarget = { ["Dual Flintlock"] = 2 },
        ShootStyles = { ["Skull Guitar"] = "TAP", Bazooka = "Position", Cannon = "Position", Dragonstorm = "Overheat" },
        RemoteFruits = { ["Blade-Blade"] = true, ["Gas-Gas"] = true },
        NormalFruits = { ["Light-Light"] = true, ["Ice-Ice"] = true },
    }

    local function is_enemy_player(p)
        if not p then return false end
        if p.Team == LocalPlayer.Team and tostring(p.Team) == "Marines" then return false end
        local ally = p:HasTag("Ally" .. LocalPlayer.Name) or LocalPlayer:HasTag("Ally" .. p.Name)
        return not ally
    end

    local function is_ready(model)
        if not model or not model.Parent or not model:IsDescendantOf(Workspace) then return false end
        if model:IsA("Model") and (model:GetAttribute("Dead") == true or model:GetAttribute("Sunk") == true) then return false end
        local hum = model:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health > 0 then return true end
        if model:FindFirstChild("Health") and model.Health.Value > 0 then return true end
        return false
    end

    local function hit_list(range)
        range = range or 50
        local root = HRP or (Character and Character:FindFirstChild("HumanoidRootPart"))
        if not root then return {} end
        local out, seen, cap = {}, 0, CONFIG.FARM.MAX_TARGETS
        local function consider(model, pos)
            if seen >= cap then return end
            local d = dist(root.Position, pos)
            if d <= range then seen = seen + 1; out[#out+1] = { model = model, pos = pos, dist = d } end
        end
        if Enemies then
            for _, e in ipairs(Enemies:GetChildren()) do
                if is_ready(e) and not e:GetAttribute("IsBoat") then
                    local p = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
                    if p then consider(e, p.Position) end
                end
            end
        end
        if CONFIG.COMBAT.ATTACK_PLAYERS and Characters then
            for _, c in ipairs(Characters:GetChildren()) do
                if c ~= Character and is_enemy_player(Players:GetPlayerFromCharacter(c)) then
                    local p = c:FindFirstChild("HumanoidRootPart") or c.PrimaryPart
                    if p then consider(c, p.Position) end
                end
            end
        end
        if CONFIG.COMBAT.ATTACK_SEABEASTS and SeaBeasts then
            for _, s in ipairs(SeaBeasts:GetChildren()) do
                if is_ready(s) then
                    local p = s:FindFirstChildOfClass("MeshPart") or s.PrimaryPart
                    if p then consider(s, p.Position) end
                end
            end
        end
        if CONFIG.COMBAT.ATTACK_BOATS and Boats then
            for _, b in ipairs(Boats:GetChildren()) do
                if is_ready(b) then
                    local p = b:FindFirstChildOfClass("MeshPart") or b.PrimaryPart
                    if p then consider(b, p.Position) end
                end
            end
        end
        table.sort(out, function(a, b) return a.dist < b.dist end)
        local maxhits = (HRP and HRP:FindFirstChild("Buddha")) and 10 or state.MaxHits
        local picked = {}
        for i = 1, math.min(#out, maxhits) do picked[i] = out[i] end
        return picked
    end

    local function equip_gun()
        local tool = Character and Character:FindFirstChildOfClass("Tool")
        if tool and tool.ToolTip == "Gun" then return tool end
        if LocalPlayer.Backpack then
            for _, t in ipairs(LocalPlayer.Backpack:GetChildren()) do
                if t:IsA("Tool") and t.ToolTip == "Gun" then
                    if Humanoid then Humanoid:EquipTool(t) end
                    wait_s(0.05)
                    return t
                end
            end
        end
        return nil
    end

    local function shoot(target_pos)
        local tool = equip_gun()
        if not tool or not tool.Enabled then return end
        tool.Enabled = true
        tool:SetAttribute("IsReloading_Client", false)
        tool:SetAttribute("LocalShotsLeft", 100)
        tool:SetAttribute("LocalTotalShots", (tool:GetAttribute("LocalTotalShots") or 0) + 1)
        local style = state.ShootStyles[tool.Name] or (tool:FindFirstChild("RemoteEvent") and "TAP" or "Normal")
        local per = state.ShootsPerTarget[tool.Name] or 1
        pcall(function()
            local tok, seq = ValidatorToken and ValidatorToken() or 0, 0
            if Validator2 then Validator2:FireServer(tok, seq) end
            if tool:FindFirstChild("RemoteEvent") and style == "TAP" then
                tool.RemoteEvent:FireServer("TAP", target_pos)
            elseif ShootGunEvt then
                for _ = 1, per do ShootGunEvt:FireServer(target_pos, { HRP }) end
            end
        end)
    end

    local function one_click_attack(range)
        local hits = hit_list(range or 50)
        if #hits == 0 then return false end
        local tool = Character and Character:FindFirstChildOfClass("Tool")
        if not tool and LocalPlayer.Backpack then
            for _, t in ipairs(LocalPlayer.Backpack:GetChildren()) do
                if t:IsA("Tool") and (t.ToolTip == "Melee" or t.ToolTip == "Blox Fruit" or t.ToolTip == "Sword") then
                    if Humanoid then Humanoid:EquipTool(t) end
                    tool = t; break
                end
            end
        end
        if not tool then return false end
        local tip = tool.ToolTip
        if tip == "Gun" then shoot(hits[1].pos); return true end
        if tip == "Blox Fruit" then
            if not (state.NormalFruits[tool.Name] or state.RemoteFruits[tool.Name]) then
                if tool:FindFirstChild("LeftClickRemote") then
                    pcall(function() tool.LeftClickRemote:FireServer(Vector3.new(0.01,-500,0.01), 1, true) end)
                end
            else
                local now_t = tick()
                if now_t - state.ComboTime > 0.65 then state.LastCombo = 0 end
                state.LastCombo = (state.LastCombo >= 5) and 1 or (state.LastCombo + 1)
                state.ComboTime = now_t
                if tool:FindFirstChild("LeftClickRemote") then
                    for _, h in ipairs(hits) do
                        pcall(function()
                            tool.LeftClickRemote:FireServer((h.pos - HRP.Position).Unit, state.LastCombo)
                        end)
                    end
                end
            end
            return true
        end
        if RegisterAtk then RegisterAtk:FireServer(CONFIG.COMBAT.FAST_ATTACK_DELAY) end
        if RegisterHit and HRP then
            local payload = {}
            for _, h in ipairs(hits) do payload[#payload+1] = h.model end
            pcall(function()
                RegisterHit:FireServer(HRP, payload, nil, nil,
                    tostring(LocalPlayer.UserId):sub(2,4) .. tostring(coroutine.running()):sub(11,15))
            end)
        end
        return true
    end

    FastAttack = { State = state, HitList = hit_list, Shoot = shoot, Attack = one_click_attack }
end

-- ============================================================
-- BRING MONSTER
-- ============================================================
local BringMonster
do
    local BringCache, last_scan, last_rad = {}, 0, 0
    local TAG = "punbii_bring"

    local function is_ready(model)
        if not model or not model.Parent then return false end
        local hum = model:FindFirstChildOfClass("Humanoid")
        return hum and hum.Health > 0
    end

    local function scan(anchor)
        if not CONFIG.COMBAT.BRING_MONSTER or not Enemies then return end
        local root = HRP or (Character and Character:FindFirstChild("HumanoidRootPart"))
        local anchor_pos = anchor and (anchor:FindFirstChild("HumanoidRootPart") or anchor.PrimaryPart)
        if not root or not anchor_pos then return end
        local t = now()
        if t - last_scan < 0.25 then return end
        last_scan = t
        local r = CONFIG.COMBAT.BRING_RADIUS
        if t - last_rad > 3 then
            last_rad = t
            pcall(function()
                sethiddenproperty(LocalPlayer, "SimulationRadius", r + 50)
                sethiddenproperty(LocalPlayer, "MaxSimulationRadius", r + 50)
            end)
        end
        BringCache[anchor.Name] = anchor_pos.CFrame
        for _, tagged in ipairs(Collection:GetTagged(TAG)) do
            local hum = tagged:FindFirstChildOfClass("Humanoid")
            if not tagged.Parent or not hum or hum.Health <= 0 then
                pcall(function() tagged:RemoveTag(TAG) end)
            end
        end
        if #Collection:GetTagged(TAG) >= 8 then return end
        local count = 0
        for _, e in ipairs(Enemies:GetChildren()) do
            if count >= 4 then break end
            if e ~= anchor and e.Name == anchor.Name and is_ready(e) and not e:HasTag(TAG)
               and not Players:GetPlayerFromCharacter(e) then
                local p = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
                local hum = e:FindFirstChildOfClass("Humanoid")
                if p and hum and hum.Health > 0 and dist(p.Position, anchor_pos.Position) <= r
                   and dist(p.Position, root.Position) <= r then
                    local near = false
                    for _, ch in ipairs(Characters:GetChildren()) do
                        local chp = ch:FindFirstChild("HumanoidRootPart")
                        if chp and dist(p.Position, chp.Position) <= 55 then near = true; break end
                    end
                    if not near then e:AddTag(TAG); count = count + 1 end
                end
            end
        end
    end

    Collection:GetInstanceAddedSignal(TAG):Connect(function(model)
        task.spawn(function()
            local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
            local hum = model:FindFirstChildOfClass("Humanoid")
            if not root or not hum then pcall(function() model:RemoveTag(TAG) end); return end
            local bp = root:FindFirstChild("punbii_bp")
            if not bp then
                bp = Instance.new("BodyPosition")
                bp.Name = "punbii_bp"
                bp.MaxForce = Vector3.new(1e6, 1e6, 1e6)
                bp.P = 8000; bp.D = 600
                bp.Position = root.Position
                bp.Parent = root
            end
            local deadline = tick() + 25
            local miss = 0
            while CONFIG.COMBAT.BRING_MONSTER and model.Parent and root.Parent and hum.Health > 0
                  and model:HasTag(TAG) and tick() < deadline do
                local myroot = HRP or (Character and Character:FindFirstChild("HumanoidRootPart"))
                local cached = BringCache[model.Name]
                if myroot and cached then
                    if dist(myroot.Position, root.Position) <= CONFIG.COMBAT.BRING_RADIUS + 50 then
                        for _, part in ipairs(model:GetChildren()) do
                            if part:IsA("BasePart") then part.CanCollide = false end
                        end
                        root.AssemblyLinearVelocity = Vector3.zero
                        root.AssemblyAngularVelocity = Vector3.zero
                        bp.Position = cached.Position
                        miss = 0
                    else
                        miss = miss + 1
                    end
                else
                    miss = miss + 1
                end
                if miss > 15 then break end
                wait_s(0.04)
            end
            pcall(function()
                if bp and bp.Parent then bp:Destroy() end
                if model:HasTag(TAG) then model:RemoveTag(TAG) end
                for _, part in ipairs(model:GetChildren()) do
                    if part:IsA("BasePart") then part.CanCollide = true end
                end
            end)
        end)
    end)

    BringMonster = { Scan = scan }
end

-- ============================================================
-- TWEEN / TRAVEL
-- ============================================================
local Travel
do
    local SEA_SPAWNS = {
        Sea1 = { Vector3.new(-7894.62,5545.49,-380.25), Vector3.new(-4607.82,872.54,-1667.56),
                 Vector3.new(61163.85,11.76,1819.78), Vector3.new(3876.28,35.11,-1939.32) },
        Sea2 = { Vector3.new(-288.46,306.13,598), Vector3.new(2284.91,15.15,905.48),
                 Vector3.new(923.21,126.98,32852.83), Vector3.new(-6508.56,89.03,-132.84) },
        Sea3 = { Vector3.new(-5058,314,-3170), Vector3.new(-12463,374,-7550),
                 Vector3.new(5670,1020,-340), Vector3.new(28286,14897,103) },
    }
    local MAPATTR = Workspace:GetAttribute("MAP")
    local SeaFlag = MAPATTR == "Sea1" and "Sea1" or MAPATTR == "Sea2" and "Sea2" or MAPATTR == "Sea3" and "Sea3" or nil

    local active, cancel = false, false
    local BodyVel

    local function stop_tween()
        cancel = true; active = false
        if BodyVel then pcall(function() BodyVel:Destroy() end); BodyVel = nil end
        if HRP then
            local v = HRP:FindFirstChild("punbii_vel")
            if v then v:Destroy() end
        end
    end

    local function ensure_velocity()
        if not HRP then return end
        if not HRP:FindFirstChild("punbii_vel") then
            if BodyVel then BodyVel:Destroy() end
            BodyVel = Instance.new("BodyVelocity", HRP)
            BodyVel.Name = "punbii_vel"
            BodyVel.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
            BodyVel.Velocity = Vector3.zero
            BodyVel.P = 1000
        end
    end

    local function tween_to(target_cframe)
        if active or cancel then return end
        if not HRP or not Humanoid or Humanoid.Health <= 0 then return end
        target_cframe = typeof(target_cframe) == "Vector3" and CFrame.new(target_cframe) or target_cframe
        if not target_cframe then return end
        local start = HRP.CFrame
        local total = dist(target_cframe.Position, start.Position)
        if total <= 5 then return end
        active = true
        local speed = tonumber(CONFIG.TRAVEL.TWEEN_SPEED) or 250
        task.spawn(function()
            local t0 = now()
            local acc = 0
            while active and not cancel do
                if not HRP or not Humanoid or Humanoid.Health <= 0 then break end
                local t = now(); local dt = t - t0; t0 = t
                acc = acc + math.max(speed * dt, 0.1)
                local alpha = math.clamp(acc / total, 0, 1)
                HRP.CFrame = start:Lerp(target_cframe, alpha)
                if alpha >= 1 or dist(target_cframe.Position, HRP.Position) <= 10 then
                    HRP.CFrame = target_cframe; break
                end
                RunService.Heartbeat:Wait()
            end
            active = false
        end)
    end

    local function nearest_sea_spawn(pos)
        if not SeaFlag then return nil end
        local list = SEA_SPAWNS[SeaFlag] or {}
        local best, bd = nil, math.huge
        for _, v in ipairs(list) do
            local d = dist(v, pos)
            if d < bd then bd = d; best = v end
        end
        return best
    end

    local function request_entrance(pos)
        if not HRP then return end
        if dist(HRP.Position, pos) > 300 then
            pcall(function() fire_comm("requestEntrance", pos) end)
            wait_s(0.1); ensure_velocity()
            if HRP then HRP.CFrame = HRP.CFrame + Vector3.new(0, 20, 0) end
            wait_s(0.5)
        end
    end

    local function to_pos(pos, opts)
        opts = opts or {}
        if not HRP or not Humanoid then return end
        cancel = false
        local cframe = typeof(pos) == "CFrame" and pos or CFrame.new(pos)
        local near = nearest_sea_spawn(cframe.Position)
        if near then request_entrance(near) end
        if CONFIG.TRAVEL.FORCE_ANCHORED_Y and HRP then
            HRP.CFrame = CFrame.new(HRP.CFrame.X, cframe.Y, HRP.CFrame.Z)
        end
        tween_to(cframe)
        if opts.use_velocity then ensure_velocity() end
    end

    local function to_boat(pos)
        local selected
        for _, b in ipairs(Boats:GetChildren()) do
            local owner = b:FindFirstChild("Owner")
            if owner and tostring(owner.Value) == LocalPlayer.Name then selected = b; break end
        end
        local seat = selected and selected:FindFirstChild("VehicleSeat")
        if not seat or not Humanoid or not Humanoid.Sit then return end
        local cframe = typeof(pos) == "Vector3" and CFrame.new(pos) or pos
        local y = CONFIG.TRAVEL.BOAT_POS_Y
        local target = CFrame.new(cframe.X, y, cframe.Z)
        local start = CFrame.new(seat.CFrame.X, y, seat.CFrame.Z)
        local total = dist(target.Position, start.Position)
        if total <= 25 then return end
        local bv = Instance.new("BodyVelocity")
        bv.MaxForce = Vector3.new(1e9, 1e9, 1e9); bv.Velocity = Vector3.zero; bv.P = 1e9; bv.Parent = seat
        task.spawn(function()
            local t0 = now(); local acc = 0
            local speed = CONFIG.TRAVEL.BOAT_SPEED
            while Humanoid.Health > 0 and Humanoid.Sit do
                local t = now(); local dt = t - t0; t0 = t
                acc = acc + speed * dt
                local alpha = math.clamp(acc / total, 0, 1)
                local cur = start:Lerp(target, alpha)
                bv.Velocity = dist(cur.Position, seat.CFrame.Position) > 0.1
                    and (cur.Position - seat.CFrame.Position).Unit * speed or Vector3.zero
                seat.CFrame = cur
                if alpha >= 1 or dist(target.Position, seat.CFrame.Position) <= 25 then
                    seat.CFrame = target; break
                end
                RunService.Heartbeat:Wait()
            end
            bv.Velocity = Vector3.zero; bv:Destroy()
        end)
    end

    Travel = { ToPos = to_pos, ToBoat = to_boat, Stop = stop_tween, SeaSpawns = SEA_SPAWNS,
               Sea = SeaFlag, RequestEntrance = request_entrance }
end

-- ============================================================
-- QUEST SYSTEM (TopiQuest shape)
-- ============================================================
local Quest
do
    local QuestsModule
    local BLOCKED = { BartiloQuest = true, Trainees = true, MarineQuest = true, CitizenQuest = true }
    local seen_until, last_taken = 0, nil

    local function get_quests_module()
        if QuestsModule then return QuestsModule end
        local ok, m = pcall(function() return require(Replicated:WaitForChild("Quests", 5)) end)
        if ok and type(m) == "table" then QuestsModule = m end
        return QuestsModule
    end

    local function read_text(inst)
        if not inst then return nil end
        if (inst:IsA("TextLabel") or inst:IsA("TextButton")) and inst.Text ~= "" then return inst.Text end
        for _, d in ipairs(inst:GetDescendants()) do
            if d:IsA("TextLabel") and d.Text ~= "" then return d.Text end
        end
        return nil
    end

    local function collect_text(root)
        local out = {}
        if not root then return out end
        local function add(i)
            if (i:IsA("TextLabel") or i:IsA("TextButton") or i:IsA("TextBox")) and i.Text ~= "" then
                out[#out+1] = i.Text
            end
        end
        add(root)
        for _, d in ipairs(root:GetDescendants()) do add(d) end
        return out
    end

    local function hud_window(pg)
        local ok, w = pcall(function() return pg.HUDRoot.Root.HUD.CoreSafeArea.QuestWindow end)
        if not ok or not w then return nil end
        local on = w:IsA("ScreenGui") and w.Enabled or w:IsA("GuiObject") and w.Visible or true
        return on and w or nil
    end

    local function quest_title()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        if not pg then return nil end
        local main = pg:FindFirstChild("Main") or pg:FindFirstChild("Main (minimal)")
        local q = main and main:FindFirstChild("Quest")
        if q and q.Visible then
            local c = q:FindFirstChild("Container")
            local qt = c and c:FindFirstChild("QuestTitle")
            local txt = read_text(qt and qt:FindFirstChild("Title"))
            if txt then return txt end
        end
        local tr = pg:FindFirstChild("TrackedQuestFrame")
        if tr then
            local on = tr:IsA("ScreenGui") and tr.Enabled or tr:IsA("GuiObject") and tr.Visible
            local fr = tr:FindFirstChild("Frame")
            if on and fr and fr.Visible then
                local txt = read_text(fr:FindFirstChild("header"))
                if txt then return txt end
            end
        end
        local hq = hud_window(pg)
        if hq then return read_text(hq) end
        return nil
    end

    local function quest_text()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        if not pg then return "" end
        local parts = {}
        local main = pg:FindFirstChild("Main") or pg:FindFirstChild("Main (minimal)")
        local q = main and main:FindFirstChild("Quest")
        if q and q.Visible then for _, t in ipairs(collect_text(q)) do parts[#parts+1] = t end end
        local tr = pg:FindFirstChild("TrackedQuestFrame")
        if tr and (tr:IsA("ScreenGui") and tr.Enabled or tr:IsA("GuiObject") and tr.Visible) then
            for _, t in ipairs(collect_text(tr)) do parts[#parts+1] = t end
        end
        local hq = hud_window(pg)
        if hq then for _, t in ipairs(collect_text(hq)) do parts[#parts+1] = t end end
        return table.concat(parts, " | ")
    end

    local function has_active()
        local seen = quest_title() ~= nil
        if not seen then
            local qd = GuideModule and GuideModule.Data and GuideModule.Data.QuestData
            seen = qd ~= nil
        end
        if seen then seen_until = tick() + 1; return true end
        return tick() < seen_until
    end

    local function active_mob()
        local qd = GuideModule and GuideModule.Data and GuideModule.Data.QuestData
        if qd and type(qd.Task) == "table" then
            for mob in next, qd.Task do return tostring(mob) end
        end
        local text = (quest_text() .. " " .. tostring(quest_title() or "")):lower()
        if text:gsub("%s", "") ~= "" then
            local Q = get_quests_module()
            local best
            if Q then
                for _, quest in pairs(Q) do
                    if type(quest) == "table" then
                        for _, data in pairs(quest) do
                            if type(data) == "table" and type(data.Task) == "table" then
                                for mobName in pairs(data.Task) do
                                    if type(mobName) == "string" and text:find(mobName:lower(), 1, true)
                                       and (not best or #mobName > #best) then best = mobName end
                                end
                            end
                        end
                    end
                end
            end
            if best then return best end
            local title = quest_title()
            if title then
                return title:match("Defeat%s+%d+%s+(.-)%s+%(") or title:match("Defeat%s+(.-)%s+%(")
            end
        end
        return nil
    end

    local function verify(arg)
        if not arg or not has_active() then return false end
        local list = type(arg) == "table" and arg or { arg }
        local mob = active_mob()
        local text = (quest_text() .. " " .. tostring(quest_title() or "")):lower():gsub("%-", "")
        for _, v in ipairs(list) do
            if type(v) == "string" and v ~= "" then
                local s = v:lower()
                if mob then
                    local m = mob:lower()
                    if m == s or m:find(s, 1, true) or s:find(m, 1, true) then return true end
                end
                local s2 = s:gsub("%-", "")
                if text:find(s2, 1, true) then return true end
                local s3 = s2:gsub("man$", "m"):gsub("ies$", "y"):gsub("s$", "")
                if #s3 >= 4 and text:find(s3, 1, true) then return true end
            end
        end
        return false
    end

    local function live_best(lvl)
        local Q = get_quests_module()
        local npcList = GuideModule and GuideModule.Data and GuideModule.Data.NPCList
        if not Q or type(npcList) ~= "table" then return nil end
        local bestNpc, bestLv, best = nil, -1, nil
        for _, r in pairs(npcList) do
            if type(r) == "table" and r.InternalQuestName and not BLOCKED[r.InternalQuestName]
               and type(r.Levels) == "table" then
                local qd = Q[r.InternalQuestName]
                if qd then
                    for id, reqLv in pairs(r.Levels) do
                        local D = qd[id]
                        if D and type(D.Task) == "table" then
                            local mob, cnt = next(D.Task)
                            if cnt and cnt > 1 and reqLv <= lvl and reqLv >= bestLv then
                                bestNpc, bestLv = r, reqLv
                                best = { Level = reqLv, QuestName = r.InternalQuestName, Pos = r.Position,
                                         Id = id, Mob = mob }
                            end
                        end
                    end
                end
            end
        end
        if not best then return nil end
        local mode = CONFIG.QUEST.FARM_MODE or "Double Quest"
        local single = mode == "Single Quest" or mode == "1 Quest (Normal Only)" or mode == "1 Quest"
        if not single and last_taken and last_taken.QuestName == best.QuestName then
            local qdata = Q[bestNpc.InternalQuestName]
            local ids = {}
            for id, reqLv in pairs(bestNpc.Levels) do
                local D = qdata and qdata[id]
                if D and reqLv <= lvl then
                    local _, cnt = next(D.Task)
                    if cnt and cnt > 1 then ids[#ids+1] = id end
                end
            end
            table.sort(ids)
            if #ids > 1 then
                for i, id in ipairs(ids) do
                    if id == last_taken.Id then
                        local nextId = ids[(i % #ids) + 1]
                        best.Id = nextId
                        best.Level = bestNpc.Levels[nextId]
                        best.Mob = next(qdata[nextId].Task)
                        break
                    end
                end
            end
        end
        return best
    end

    local function check_quest()
        local lvl = Level and Level.Value or 1
        if has_active() then
            local mob = active_mob()
            if mob and mob ~= "" then
                local qName, qId = "", 0
                local Q = get_quests_module()
                if Q then
                    for name, quest in pairs(Q) do
                        if type(quest) == "table" and not BLOCKED[name] then
                            for id, data in pairs(quest) do
                                if type(data) == "table" and type(data.Task) == "table" and data.Task[mob] then
                                    qName, qId = name, id
                                end
                            end
                        end
                    end
                end
                return { mob, qName, qId, lvl }
            end
        end
        local ok, best = pcall(live_best, lvl)
        if ok and best and best.Mob then
            return { best.Mob, best.QuestName, best.Id, lvl, best.Pos }
        end
        return nil
    end

    local function npc_pos(quest_name)
        if not GuideModule or not GuideModule.Data or not GuideModule.Data.NPCList then return nil end
        for k, v in pairs(GuideModule.Data.NPCList) do
            if v and v.InternalQuestName and string.lower(v.InternalQuestName) == string.lower(quest_name or "") then
                if typeof(k) == "Instance" then
                    return k:IsA("BasePart") and k.CFrame or k:IsA("Model") and k:GetPivot()
                end
                if type(v) == "table" then
                    if v.CFrame and typeof(v.CFrame) == "CFrame" then return v.CFrame end
                    if v.Position and typeof(v.Position) == "Vector3" then return CFrame.new(v.Position) end
                end
            end
        end
        return nil
    end

    local function start_quest(qname, qid, npc_cframe)
        if CONFIG.__bypass then
            pcall(function() fire_comm("StartQuest", qname, qid) end)
            wait_s(0.3); return
        end
        if npc_cframe and HRP and dist(HRP.Position, npc_cframe.Position) <= 25 then
            pcall(function() fire_comm("StartQuest", qname, qid) end)
            wait_s(0.5)
        elseif npc_cframe then
            Travel.ToPos(npc_cframe)
        end
    end

    Quest = {
        HasActive = has_active, ActiveMob = active_mob, Verify = verify,
        Check = check_quest, Start = start_quest, NPCPos = npc_pos, LiveBest = live_best,
        MarkTaken = function(qName, qId) last_taken = { QuestName = qName, Id = qId } end,
    }
end

-- ============================================================
-- FRUIT STOCK + INVENTORY
-- ============================================================
local Stocks
do
    local function fmt_time(sec)
        local h = math.floor(sec / 3600)
        local m = math.floor((sec % 3600) / 60)
        local s = math.floor(sec % 60)
        if h > 0 then return ("%dh %dm %ds"):format(h, m, s) end
        if m > 0 then return ("%dm %ds"):format(m, s) end
        return ("%ds"):format(s)
    end

    local function get_fruits()
        local normal, mirage = {}, {}
        local ok, res = pcall(function() return fire_comm("GetFruits") end)
        if ok and type(res) == "table" then
            for _, f in next, res, nil do
                if type(f) == "table" and (f.OnSale == true or f.InStock == true) then
                    normal[#normal+1] = { name = f.Name or "?", price = math.floor(tonumber(f.Price) or 0) }
                end
            end
        end
        local ok2, res2 = pcall(function() return fire_comm("GetFruits", true) end)
        if ok2 and type(res2) == "table" then
            for _, f in next, res2, nil do
                if type(f) == "table" and (f.OnSale == true or f.InStock == true) then
                    mirage[#mirage+1] = { name = f.Name or "?", price = math.floor(tonumber(f.Price) or 0) }
                end
            end
        end
        local restock  = type(res) == "table" and res.RestockIn or (14400 - os.time() % 14400)
        local restock2 = type(res2) == "table" and res2.RestockIn or (7200 - os.time() % 7200)
        return { normal = normal, mirage = mirage, restock = restock, restock2 = restock2 }
    end

    local function fruit_stock_text()
        local s = get_fruits()
        local function line(l) return ("  %s — $%d"):format(l.name, l.price) end
        local out = { "Normal Dealer (" .. fmt_time(s.restock) .. ")" }
        if #s.normal == 0 then out[#out+1] = "  No fruits in stock"
        else for _, l in ipairs(s.normal) do out[#out+1] = line(l) end end
        out[#out+1] = "Mirage Dealer (" .. fmt_time(s.restock2) .. ")"
        if #s.mirage == 0 then out[#out+1] = "  No fruits in stock"
        else for _, l in ipairs(s.mirage) do out[#out+1] = line(l) end end
        return table.concat(out, "\n")
    end

    local function item_name_of(item_id)
        local ok, m = pcall(function() return ItemConfig and ItemConfig.match(item_id) end)
        if ok and m and m.isOk and m:isOk() then
            local u = m:unwrap()
            if u and u.Index and u.Index.DebugLabel then
                local raw = tostring(u.Index.DebugLabel)
                return raw:match("^(.-)%s*%[") or raw
            end
        end
        return nil
    end

    local function get_inventory()
        local res = inv_net("GetAllItemValues")
        if type(res) ~= "table" then return {} end
        local items = {}
        for _, v in next, res, nil do
            local key = tostring(v.ItemId) .. "_" .. tostring(v.NetworkedUID)
            items[key] = items[key] or { ItemId = v.ItemId, UID = v.NetworkedUID, Attr = {} }
            if v.Value ~= nil then items[key].Attr[v.Key] = v.Value end
        end
        local out = {}
        for _, it in pairs(items) do
            local name = item_name_of(it.ItemId)
            if name and it.Attr.IsOwned == true then
                out[#out+1] = {
                    Name = name, ItemId = it.ItemId, UID = it.UID,
                    Quantity = it.Attr.Quantity, Mastery = it.Attr.Mastery,
                    IsEquipped = it.Attr.IsEquipped, Attributes = it.Attr,
                }
            end
        end
        return out
    end

    local function lookup(label)
        local inv = get_inventory()
        for _, it in ipairs(inv) do
            if string.lower(it.Name) == string.lower(label or "") then return it end
        end
        return nil
    end

    local FRUIT_RANK = {
        ["Rocket-Rocket"] = 1, ["Spin-Spin"] = 2, ["Blade-Blade"] = 3, ["Chop-Chop"] = 3,
        ["Spring-Spring"] = 4, ["Bomb-Bomb"] = 5, ["Smoke-Smoke"] = 6, ["Spike-Spike"] = 7,
        ["Flame-Flame"] = 8, ["Falcon-Falcon"] = 9, ["Ice-Ice"] = 10, ["Sand-Sand"] = 11,
        ["Dark-Dark"] = 12, ["Diamond-Diamond"] = 13, ["Light-Light"] = 14, ["Ghost-Ghost"] = 15,
        ["Rubber-Rubber"] = 16, ["Barrier-Barrier"] = 17, ["Magma-Magma"] = 18,
    }
    local function lowest_fruit()
        local inv = get_inventory()
        local best
        for _, it in ipairs(inv) do
            local r = FRUIT_RANK[it.Name]
            if r and (not best or r < best.Rank) then
                best = { Name = it.Name, ItemId = it.ItemId, Rank = r }
            end
        end
        return best
    end

    Stocks = { Get = get_fruits, Text = fruit_stock_text, Inventory = get_inventory,
               Lookup = lookup, LowestFruit = lowest_fruit }
end

-- ============================================================
-- SERVER HOP
-- ============================================================
local Hop
do
    local attempts, hopping, cancel = 0, false, false

    local function stop() cancel = true; hopping = false end

    local function try_hop(delay)
        if hopping then return false end
        if attempts >= CONFIG.HOP.MAX_ATTEMPTS then return false, "hop ceiling reached" end
        attempts = attempts + 1
        hopping = true; cancel = false
        task.spawn(function()
            local n = tonumber(delay) or 0
            if n > 0 then
                local t0 = now()
                while now() - t0 < n and not cancel do RunService.Heartbeat:Wait() end
            end
            if cancel then hopping = false; return end

            local chosen = nil
            for page = 1, CONFIG.HOP.PAGE_SCAN do
                if cancel then break end
                local ok, res = pcall(function() return ServerBrowser:InvokeServer(page) end)
                if ok and type(res) == "table" then
                    for jobId, info in pairs(res) do
                        if type(info) == "table" and info.Count and info.Count < CONFIG.HOP.MAX_PLAYERS
                           and jobId ~= game.JobId then chosen = jobId; break end
                    end
                end
                if chosen then break end
                wait_s(CONFIG.HOP.PAGE_WAIT)
            end

            if chosen and not cancel then
                pcall(function() ServerBrowser:InvokeServer("teleport", chosen) end)
            else
                wait_s(CONFIG.HOP.DELAY)
                pcall(function() Teleport:Teleport(CONFIG.PLACE_ID, LocalPlayer) end)
            end
            hopping = false
        end)
        return true
    end

    local function rejoin()
        pcall(function() ServerBrowser:InvokeServer("teleport", game.JobId) end)
    end

    Teleport.TeleportInitFailed:Connect(function()
        pcall(function() GuiService:ClearError() end)
    end)

    Hop = { Hop = try_hop, Rejoin = rejoin, Stop = stop }
end

-- ============================================================
-- FRUIT FINDER + ESP
-- ============================================================
local FruitFinder
do
    local results, lines = {}, {}

    local function clear_lines()
        for _, l in ipairs(lines) do pcall(function() l:Remove() end) end
        lines = {}
    end

    local function scan()
        results = {}
        local n = 0
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if n >= CONFIG.FARM.MAX_TARGETS then break end
            if obj:IsA("Model") or obj:IsA("Tool") or obj:IsA("Part") then
                local name = obj.Name
                if name:find("Fruit", 1, true) then
                    local pos
                    if obj:IsA("Model") then pos = obj:GetPivot().Position
                    elseif obj:IsA("BasePart") then pos = obj.Position end
                    if pos then
                        n = n + 1
                        results[#results+1] = { object = obj, name = name, position = pos }
                    end
                end
            end
        end
        return results
    end

    local function nearest()
        scan()
        if not HRP then return nil end
        local best, bd = nil, math.huge
        for _, f in ipairs(results) do
            local d = dist(HRP.Position, f.position)
            if d < bd then bd = d; best = f end
        end
        return best
    end

    local function teleport_nearest()
        local f = nearest()
        if not f then return false end
        Travel.ToPos(f.position + CONFIG.FRUIT.TELEPORT_OFFSET)
        return true, f.name
    end

    local function refresh_esp()
        clear_lines()
        if not (CONFIG.ESP.ENABLED and Drawing and Drawing.new) then return end
        local Cam = Workspace.CurrentCamera
        if not Cam then return end
        local function project(wp)
            local s, on = Cam:WorldToViewportPoint(wp)
            if not on then return nil end
            return Vector2.new(s.X, s.Y)
        end
        local function add(pos, color)
            local p = project(pos)
            if p then
                local l = Drawing.new("Line")
                l.Thickness = 1; l.Color = color
                l.From = p; l.To = Vector2.new(p.X, p.Y + 40)
                lines[#lines+1] = l
            end
        end
        for _, f in ipairs(results) do add(f.position, CONFIG.ESP.FRUIT_COLOR) end
        if Enemies then
            for _, e in ipairs(Enemies:GetChildren()) do
                local hum = e:FindFirstChildOfClass("Humanoid")
                local p = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
                if hum and hum.Health > 0 and p then add(p.Position, CONFIG.ESP.ENEMY_COLOR) end
            end
        end
    end

    FruitFinder = { Scan = scan, Nearest = nearest, TeleportNearest = teleport_nearest,
                    RefreshESP = refresh_esp, ClearESP = clear_lines,
                    Results = function() return results end }
end

-- ============================================================
-- AIMBOT ASSIST (namecall rewrite)
-- ============================================================
local Aimbot
do
    local target
    local function target_pos()
        if not CONFIG.ENABLED.aimbot_assist or not target then return nil end
        local c = target.Character
        if not c then return nil end
        local hum = c:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health <= 0 then return nil end
        local p = c:FindFirstChild("HumanoidRootPart") or c:FindFirstChild("Head") or c.PrimaryPart
        return p and p.Position or nil
    end

    local function install()
        if not getrawmetatable or not setreadonly then return end
        local mt = getrawmetatable(game)
        if not mt or not mt.__namecall then return end
        local old = mt.__namecall
        setreadonly(mt, false)
        mt.__namecall = newcclosure(function(self, ...)
            local method = getnamecallmethod()
            local args = { ... }
            if not checkcaller() and (method == "FireServer" or method == "InvokeServer") then
                local pos = target_pos()
                if pos then
                    for i = 1, math.min(6, #args) do
                        local a = args[i]
                        if typeof(a) == "Vector3" then
                            args[i] = pos; return old(self, unpack(args))
                        elseif typeof(a) == "CFrame" then
                            args[i] = CFrame.new(a.Position, pos); return old(self, unpack(args))
                        end
                    end
                end
            end
            return old(self, ...)
        end)
        setreadonly(mt, true)
    end

    Aimbot = { SetTarget = function(p) target = p end, Install = install }
end
if CONFIG.ENABLED.aimbot_assist then pcall(Aimbot.Install) end

-- ============================================================
-- MASTER LOOP
-- ============================================================
local MASTER = { running = true, iters = 0 }

local function master_tick()
    if not MASTER.running then return end
    MASTER.iters = MASTER.iters + 1
    if MASTER.iters > CONFIG.FARM.MAX_LOOP_ITERS then MASTER.running = false; return end

    if CONFIG.COMBAT.AUTO_HAKI and Character and Beli then
        if not Character:HasTag("Buso") and Beli.Value >= 25000 then
            pcall(function() fire_comm("BuyHaki", "Buso") end)
        elseif Character:HasTag("Buso") and not Character:FindFirstChild("HasBuso") then
            pcall(function() fire_comm("Buso") end)
        end
    end

    if CONFIG.ENABLED.auto_quest and CONFIG.QUEST.AUTO_QUEST then
        local q = Quest.Check()
        if q and q[2] and q[2] ~= "" then
            local npc = Quest.NPCPos(q[2])
            if npc then
                Quest.Start(q[2], q[3], npc)
                Quest.MarkTaken(q[2], q[3])
            end
        end
    end

    if CONFIG.ENABLED.fast_attack and CONFIG.COMBAT.FAST_ATTACK then
        if CONFIG.COMBAT.AUTO_WEAPON and Character and not Character:FindFirstChildOfClass("Tool") and LocalPlayer.Backpack then
            for _, t in ipairs(LocalPlayer.Backpack:GetChildren()) do
                if t:IsA("Tool") and t.ToolTip == CONFIG.COMBAT.AUTO_WEAPON then
                    if Humanoid then Humanoid:EquipTool(t) end
                    break
                end
            end
        end
        FastAttack.Attack(CONFIG.FARM.ATTACK_RANGE)
    end

    if CONFIG.ENABLED.bring_monster and CONFIG.COMBAT.BRING_MONSTER and Enemies then
        local anchor = Enemies:FindFirstChildOfClass("Model")
        if anchor then BringMonster.Scan(anchor) end
    end

    if CONFIG.ENABLED.fruit_finder then FruitFinder.Scan() end
    if CONFIG.ENABLED.fruit_teleport then FruitFinder.TeleportNearest() end
    if CONFIG.ENABLED.esp then FruitFinder.RefreshESP() end

    if CONFIG.ENABLED.server_hop then
        if #Players:GetPlayers() <= CONFIG.HOP.MAX_PLAYERS then Hop.Hop(CONFIG.HOP.DELAY) end
    end
end

local function loop()
    task.spawn(function()
        while MASTER.running do
            pcall(master_tick)
            wait_s(CONFIG.FARM.TICK)
        end
    end)
end

-- ============================================================
-- MINIMAL MENU (executor-agnostic console; wire to your UI lib)
-- ============================================================
local Menu
do
    local function toggle(key)
        if CONFIG.ENABLED[key] ~= nil then
            CONFIG.ENABLED[key] = not CONFIG.ENABLED[key]
            return CONFIG.ENABLED[key]
        end
        return nil
    end
    local function list()
        local out = {}
        for k, v in pairs(CONFIG.ENABLED) do out[#out+1] = ("%s=%s"):format(k, tostring(v)) end
        table.sort(out)
        return table.concat(out, "\n")
    end
    Menu = { Toggle = toggle, List = list }
end

-- ============================================================
-- SHUTDOWN & PUBLIC TABLE
-- ============================================================
local function shutdown()
    MASTER.running = false
    Travel.Stop()
    Hop.Stop()
    FruitFinder.ClearESP()
end

_G.punbii = {
    CONFIG       = CONFIG,
    FastAttack   = FastAttack,
    BringMonster = BringMonster,
    Travel       = Travel,
    Quest        = Quest,
    Stocks       = Stocks,
    Hop          = Hop,
    FruitFinder  = FruitFinder,
    Aimbot       = Aimbot,
    Menu         = Menu,
    Shutdown     = shutdown,
}

loop()