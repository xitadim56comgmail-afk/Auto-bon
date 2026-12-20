-- QuantumFarm v2.1 (Blox Fruits) - automatico, HUD estilo Duck Hub (sem controles)
-- Remotes/modulos/caminhos vieram do script enviado pelo usuario (CommF_, Quests, GuideModule, Net).
-- NAO testado em executor. Valores marcados "nao verificado" dependem do jogo.
local env = (type(getgenv) == "function" and getgenv()) or _G
if type(env.__QFarmCleanup) == "function" then pcall(env.__QFarmCleanup) end

repeat task.wait() until game:IsLoaded() and game.Players.LocalPlayer
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local Lighting = game:GetService("Lighting")
local LP = Players.LocalPlayer
repeat task.wait() until LP:FindFirstChild("PlayerGui") and LP:FindFirstChild("Data")

local VERSION = "2.1"

------------------------------------------------ Config fixa (sem controles: tudo automatico)
local CFG = {
  Team = "Pirates",
  FarmHeight = 15,
  Speed = 300,
  AttackRange = 60,
  AttackDelay = 0.05,
  Weapon = "Melee",
  AutoLevel = true,
  AutoElite = true,
  AutoBoss = true,
  AutoCake = true,
  AutoFruit = true,
  AutoChest = true,
  AutoStats = true,
  StatName = "Melee",
  AutoBuso = true,
  AutoStore = true,
  AutoBones = true,
  AutoSea = true,
  EscapeHP = 30,
  AntiAFK = true,
  FPSBoost = false,
  WhiteScreen = false,
}

------------------------------------------------ Estado / log
local S = {
  Running = true, Enabled = true, Escaping = false,
  Status = "Iniciando...", Quest = "-", Target = "-",
  Kills = 0, Chests = 0, Fruits = 0, Elite = "-", Bones = "-",
  Start = os.time(),
}
local conns = {}
local function track(c) table.insert(conns, c) return c end

local logs = {}
local function log(msg)
  table.insert(logs, os.date("%H:%M:%S") .. "  " .. tostring(msg))
  if #logs > 14 then table.remove(logs, 1) end
end
local onceAt = {}
local function logOnce(key, secs, msg)
  if (onceAt[key] or 0) + secs <= os.time() then onceAt[key] = os.time() log(msg) end
end

local CommF = RS:WaitForChild("Remotes"):WaitForChild("CommF_")

------------------------------------------------ Mar atual
local seaPlaces = {[2753915549] = 1, [85211729168715] = 1, [4442272183] = 2, [79091703265657] = 2, [7449423635] = 3, [100117331123089] = 3}
local sea = seaPlaces[game.PlaceId] or 1
local SeaIndexes = {"Main", "Dressrosa", "Zou"}

------------------------------------------------ Helpers de personagem
local function char() return LP.Character end
local function hrp() local c = char(); return c and c:FindFirstChild("HumanoidRootPart") end
local function hum() local c = char(); return c and c:FindFirstChildOfClass("Humanoid") end
local function alive() local h = hum(); return h and h.Health > 0 and hrp() ~= nil end
local function running() return S.Running and S.Enabled and alive() end
local function level() local d = LP:FindFirstChild("Data"); local l = d and d:FindFirstChild("Level"); return l and l.Value or 0 end

local function mk(class, props, parent)
  local o = Instance.new(class)
  for k, v in pairs(props) do o[k] = v end
  o.Parent = parent
  return o
end

------------------------------------------------ Time
if not LP.Team then
  S.Status = "Escolhendo time"
  pcall(function() CommF:InvokeServer("SetTeam", CFG.Team) end)
  local t0 = os.clock()
  while not LP.Team and os.clock() - t0 < 8 do task.wait(0.2) end
end

------------------------------------------------ Movimento
local function ensureBV()
  local r = hrp()
  if not r then return end
  return r:FindFirstChild("QFarmBV") or mk("BodyVelocity", {Name = "QFarmBV", MaxForce = Vector3.new(0, math.huge, 0), Velocity = Vector3.zero}, r)
end
local function clearBV()
  local r = hrp()
  local bv = r and r:FindFirstChild("QFarmBV")
  if bv then bv:Destroy() end
end

track(RunService.Stepped:Connect(function()
  if not S.Running then return end
  local c = char()
  if c and S.Enabled then
    for _, p in ipairs(c:GetDescendants()) do
      if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
    end
    local r = hrp()
    if r then r.AssemblyLinearVelocity = Vector3.zero end
  end
end))

local function goTo(cf, stopFn)
  if not ensureBV() then return false end
  while running() do
    if stopFn and stopFn() then break end
    if S.Escaping then
      task.wait(0.2)
    else
      local r = hrp()
      local delta = cf.Position - r.Position
      local dist = delta.Magnitude
      if dist < 4 then r.CFrame = cf return true end
      local dt = RunService.Heartbeat:Wait()
      local step = math.min(dist, CFG.Speed * math.min(dt, 0.07))
      r.CFrame = CFrame.new(r.Position + delta.Unit * step, cf.Position)
    end
  end
  return false
end

local function equipWeapon()
  local h, c = hum(), char()
  if not h or not c then return end
  local t = c:FindFirstChildOfClass("Tool")
  if t and t.ToolTip == CFG.Weapon then return end
  for _, tool in ipairs(LP.Backpack:GetChildren()) do
    if tool:IsA("Tool") and tool.ToolTip == CFG.Weapon then h:EquipTool(tool) return end
  end
end

------------------------------------------------ Combate (mesmo caminho do script original)
local Net = require(RS.Modules.Net)
local RegisterAttack = Net:RemoteEvent("RegisterAttack", true)
local RegisterHit = Net:RemoteEvent("RegisterHit", true)
local Flags = require(RS.Modules.Flags)
local Global = require(RS.Global)
local getId = getthreadidentity or getidentity
local setId = setthreadidentity or setidentity

local function attackOnce()
  local hits, primary = {}, nil
  local r = hrp()
  local enemies = workspace:FindFirstChild("Enemies")
  if not (r and enemies) then return end
  for _, m in ipairs(enemies:GetChildren()) do
    local h, root = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
    if h and root and h.Health > 0 and (root.Position - r.Position).Magnitude <= CFG.AttackRange then
      if not primary then primary = root else table.insert(hits, {m, root}) end
    end
  end
  if not primary then return end
  if Flags.COMBAT_REMOTE_THREAD then
    local send = Global.SendHitsToServer
    if type(send) ~= "function" then return end
    local id
    if getId and setId then id = getId(); setId(2) end
    pcall(function() RegisterAttack:FireServer(0); send(primary, hits) end)
    if id then setId(id) end
  else
    RegisterAttack:FireServer(0)
    RegisterHit:FireServer(primary, hits)
  end
end

-- mata um modelo (mob/boss) ficando acima dele; cond opcional precisa continuar verdadeira
local function killModel(m, label, timeout, cond)
  local h = m:FindFirstChildOfClass("Humanoid")
  local root = m:FindFirstChild("HumanoidRootPart")
  if not (h and root) then return false end
  S.Target = label
  local t0 = os.clock()
  while running() and h.Health > 0 and root.Parent and m.Parent and os.clock() - t0 < timeout and (not cond or cond()) do
    if S.Escaping then
      task.wait(0.2)
    else
      local r = hrp()
      local target = root.CFrame * CFrame.new(0, CFG.FarmHeight, 0)
      if (r.Position - target.Position).Magnitude > 120 then
        goTo(target, function() return h.Health <= 0 end)
      else
        ensureBV()
        r.CFrame = target
      end
      equipWeapon()
      attackOnce()
      task.wait(CFG.AttackDelay)
    end
  end
  return h.Health <= 0
end

local function findEnemy(names)
  local e = workspace:FindFirstChild("Enemies")
  if not e then return end
  for _, m in ipairs(e:GetChildren()) do
    if table.find(names, m.Name) then
      local h = m:FindFirstChildOfClass("Humanoid")
      if h and h.Health > 0 and m:FindFirstChild("HumanoidRootPart") then return m end
    end
  end
end

------------------------------------------------ Quests (Quests + GuideModule)
local Quests = require(RS.Quests)
local NPCList = require(RS.GuideModule).Data.NPCList
local BLACK = {BartiloQuest = true, CitizenQuest = true, ImpelQuest = true}
local function inSea(req) if sea == 1 then return req < 700 elseif sea == 2 then return req >= 700 and req < 1500 end return req >= 1500 end

local function pickQuest(lv)
  local bestId, bestChain, bestReq = nil, nil, -1
  local startKey = (lv < 10) and ((LP.Team and LP.Team.Name == "Marines") and "trainee" or "bandit") or nil
  for id, chain in pairs(Quests) do
    local first = chain[1]
    if not BLACK[id] and first and first.LevelReq and first.LevelReq <= lv and inSea(first.LevelReq) and first.LevelReq > bestReq then
      local ok = true
      if startKey then
        ok = false
        for k in pairs(first.Task or {}) do if tostring(k):lower():find(startKey, 1, true) then ok = true end end
      end
      if ok then bestId, bestChain, bestReq = id, chain, first.LevelReq end
    end
  end
  if not bestId then return end
  local idx = 1
  for i, st in ipairs(bestChain) do if st.LevelReq and st.LevelReq <= lv then idx = i end end
  local stage = bestChain[idx]
  local mob
  for name, n in pairs(stage.Task or {}) do if n ~= 1 then mob = name break end end -- n==1 = boss
  if not mob then return end
  return bestId, idx, stage, mob
end

local function npcCFrame(stage)
  for inst, info in pairs(NPCList) do
    if typeof(inst) == "Instance" and type(info) == "table" and info.Levels and table.find(info.Levels, stage.LevelReq) then
      if inst:IsA("BasePart") then return inst.CFrame end
      if inst:IsA("Model") then return inst:GetPivot() end
    end
  end
end

local function questActive()
  local main = LP.PlayerGui:FindFirstChild("Main")
  local q = main and main:FindFirstChild("Quest")
  return q and q.Visible
end

local function nearestMob(name)
  local enemies, r = workspace:FindFirstChild("Enemies"), hrp()
  if not (enemies and r) then return end
  local best, bd
  for _, m in ipairs(enemies:GetChildren()) do
    local h, root = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
    if m.Name == name and h and root and h.Health > 0 and root.Position.Magnitude > 5 then
      local d = (root.Position - r.Position).Magnitude
      if not bd or d < bd then best, bd = m, d end
    end
  end
  return best
end

------------------------------------------------ Mundo (viagem de mar)
local function travel(i)
  if i == sea then return end
  log("Viajando para o Mar " .. i)
  pcall(function() CommF:InvokeServer("Travel" .. SeaIndexes[i]) end)
end

-- Mar 1 -> 2 em nivel 700; Mar 2 -> 3 em nivel 1500 (Zou so a partir do Mar 2).
-- A teleportacao reinicia o script: precisa de autoexec para continuar sozinho.
local lastSeaTry = 0
local function autoSeaTravel(lv)
  if not CFG.AutoSea or os.clock() - lastSeaTry < 30 then return false end
  local target
  if lv >= 1500 and sea == 2 then target = 3
  elseif lv >= 700 and sea == 1 then target = 2 end
  if not target then return false end
  lastSeaTry = os.clock()
  S.Status = "Viajando para o Mar " .. target
  travel(target)
  task.wait(5)
  return true
end

------------------------------------------------ Tarefas (cada uma retorna true se fez algo)
local function levelStep()
  local lv = level()
  local id, idx, stage, mob = pickQuest(lv)
  if not id then
    if autoSeaTravel(lv) then return true end
    S.Status = "Sem quest p/ level/mar" S.Quest = "-" S.Target = "-" task.wait(2) return true
  end
  S.Quest = tostring(stage.Name or id) .. " (Lv " .. tostring(stage.LevelReq) .. ")"

  if not questActive() then
    local cf = npcCFrame(stage)
    if not cf then S.Status = "NPC da quest nao encontrado" task.wait(2) return true end
    S.Status = "Indo pegar quest"
    if not goTo(cf + Vector3.new(0, 5, 3)) then return true end
    S.Status = "Pegando quest"
    pcall(function() CommF:InvokeServer("StartQuest", id, idx) end)
    task.wait(0.8)
    if not questActive() then S.Status = "Quest nao aceita, tentando de novo" task.wait(1) end
    return true
  end

  S.Target = mob
  local m = nearestMob(mob)
  if not m then S.Status = "Aguardando spawn de " .. mob task.wait(0.5) return true end
  S.Status = "Farmando " .. mob
  if killModel(m, mob, 30, questActive) then S.Kills += 1 end
  return true
end

local ELITES = {"Deandre", "Urban", "Diablo"}
local lastElite = 0
local function eliteStep()
  if not CFG.AutoElite then return false end
  local m = findEnemy(ELITES)
  if m then
    S.Status = "Elite: " .. m.Name
    if killModel(m, m.Name, 150) then S.Kills += 1 log("Elite morto: " .. m.Name) end
    return true
  end
  if os.time() - lastElite >= 180 then
    lastElite = os.time()
    S.Status = "Pedindo Elite Hunter"
    local ok, res = pcall(function() return CommF:InvokeServer("EliteHunter") end)
    log("EliteHunter -> " .. tostring(ok and res or "erro"))
    local t0 = os.clock()
    while os.clock() - t0 < 8 and running() and not findEnemy(ELITES) do task.wait(0.5) end
    return true
  end
  return false
end

local BOSS_LIST = {"Awakened Ice Admiral", "Tide Keeper", "Soul Reaper", "Don Swan"}
local function bossStep()
  if not CFG.AutoBoss then return false end
  local m = findEnemy(BOSS_LIST)
  if not m then return false end
  S.Status = "Boss: " .. m.Name
  if killModel(m, m.Name, 200) then S.Kills += 1 log("Boss morto: " .. m.Name) end
  return true
end

local lastCake = 0
local function cakeStep()
  if not CFG.AutoCake or sea ~= 3 then return false end
  local m = findEnemy({"Cake Prince"})
  if m then
    S.Status = "Cake Prince"
    if killModel(m, "Cake Prince", 200) then S.Kills += 1 log("Cake Prince morto") end
    return true
  end
  if os.time() - lastCake >= 20 then
    lastCake = os.time()
    local ok, res = pcall(function() return CommF:InvokeServer("CakePrinceSpawner") end)
    log("CakePrinceSpawner -> " .. tostring(ok and res or "erro"))
  end
  return false
end

local fruitSkip = {}
local function findDroppedFruit()
  for _, v in ipairs(workspace:GetChildren()) do
    if v ~= char() and not fruitSkip[v] and string.find(v.Name, "Fruit") and not Players:FindFirstChild(v.Name) then
      local handle = v:FindFirstChild("Handle") or v:FindFirstChildWhichIsA("BasePart", true)
      if handle then return v, handle end
    end
  end
end
local function touch(part)
  local r = hrp()
  if r and type(firetouchinterest) == "function" then
    pcall(function() firetouchinterest(r, part, 0) task.wait() firetouchinterest(r, part, 1) end)
  end
end
local function fruitStep()
  if not CFG.AutoFruit then return false end
  local v, handle = findDroppedFruit()
  if not v then return false end
  S.Status = "Pegando " .. v.Name
  S.Target = v.Name
  fruitSkip[v] = true
  if goTo(handle.CFrame + Vector3.new(0, 2, 0)) then
    touch(handle)
    task.wait(0.6)
    S.Fruits += 1
    log("Fruta coletada: " .. v.Name)
  end
  return true
end

local chestSkip = {}
local function findChest()
  local r = hrp()
  if not r then return end
  local best, bestRoot, bd
  local function consider(obj, root)
    if root and not chestSkip[obj] and obj.Parent then
      local d = (root.Position - r.Position).Magnitude
      if not bd or d < bd then best, bestRoot, bd = obj, root, d end
    end
  end
  local folder = workspace:FindFirstChild("ChestModels")
  if folder then
    for _, m in ipairs(folder:GetChildren()) do
      local root = (m:IsA("BasePart") and m) or (m:IsA("Model") and (m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)))
      consider(m, root)
    end
  end
  if not best then
    for _, o in ipairs(workspace:GetChildren()) do
      if o:IsA("BasePart") and string.find(o.Name, "Chest") then consider(o, o) end
    end
  end
  return best, bestRoot
end
local function chestStep()
  if not CFG.AutoChest then return false end
  local obj, root = findChest()
  if not obj then
    if next(chestSkip) then chestSkip = {} end
    return false
  end
  S.Status = "Coletando bau"
  S.Target = obj.Name
  chestSkip[obj] = true
  local t0 = os.clock()
  while running() and root.Parent and os.clock() - t0 < 12 do
    if not S.Escaping then
      local r = hrp()
      if (r.Position - root.Position).Magnitude <= 8 then
        touch(root)
        task.wait(0.25)
        S.Chests += 1
        break
      end
      goTo(root.CFrame + Vector3.new(0, 2, 0), function() return not root.Parent end)
    else
      task.wait(0.2)
    end
  end
  return true
end

------------------------------------------------ Passivos
local function statNames()
  local out = {}
  local stats = LP.Data:FindFirstChild("Stats")
  if stats then for _, c in ipairs(stats:GetChildren()) do table.insert(out, c.Name) end table.sort(out) end
  if #out == 0 then out = {"Melee", "Defense", "Sword"} end
  return out
end

local function passiveTick(n)
  if CFG.AutoBuso and n % 3 == 0 and not LP:HasTag("Buso") and alive() then
    pcall(function() CommF:InvokeServer("Buso") end)
  end
  if CFG.AutoStats and n % 5 == 0 then
    pcall(function()
      local pts = LP.Data:FindFirstChild("Points")
      local num = pts and tonumber(pts.Value)
      if num and num > 0 and LP.Data.Stats:FindFirstChild(CFG.StatName) then
        CommF:InvokeServer("AddPoint", CFG.StatName, num)
        log("+" .. num .. " pontos em " .. CFG.StatName)
      end
    end)
  end
  if CFG.AutoStore and n % 4 == 0 then
    for _, tool in ipairs(LP.Backpack:GetChildren()) do
      if tool:IsA("Tool") and string.find(tool.Name, "Fruit") then
        local orig = tool:GetAttribute("OriginalName")
        if orig then
          local ok = pcall(function() CommF:InvokeServer("StoreFruit", orig, tool) end)
          if ok then log("Fruta guardada: " .. tostring(orig)) end
        end
      end
    end
  end
  if CFG.AutoBones and n % 10 == 0 then
    local ok, bones, _, can = pcall(function() return CommF:InvokeServer("Bones", "Check") end)
    if ok then
      local b = tonumber(bones)
      if b then S.Bones = tostring(b) end
      if b and b >= 50 and can ~= nil and tonumber(can) ~= 0 then
        local ok2, res = pcall(function() return CommF:InvokeServer("Bones", "Buy", 1, 1) end)
        log("Bones Buy -> " .. tostring(ok2 and res or "erro"))
      end
    end
  end
  if CFG.AutoElite and n % 30 == 0 then
    local ok, res = pcall(function() return CommF:InvokeServer("EliteHunter", "Progress") end)
    if ok then S.Elite = tostring(res) end
  end
end

-- fuga quando a vida cai
task.spawn(function()
  while S.Running do
    local h = hum()
    if S.Enabled and h and h.Health > 0 and h.MaxHealth > 0 and (h.Health / h.MaxHealth * 100) < CFG.EscapeHP and not S.Escaping then
      S.Escaping = true
      S.Status = "Vida baixa, fugindo"
      log("Vida baixa, subindo pra se curar")
      local r = hrp()
      if r then ensureBV() r.CFrame = r.CFrame + Vector3.new(0, 250, 0) end
      local t0 = os.clock()
      while S.Running and os.clock() - t0 < 20 do
        local hh = hum()
        if not hh or hh.Health <= 0 or hh.Health / hh.MaxHealth >= 0.8 then break end
        task.wait(0.3)
      end
      S.Escaping = false
    end
    task.wait(0.25)
  end
end)

task.spawn(function()
  local n = 0
  while S.Running do
    n += 1
    if S.Enabled then pcall(passiveTick, n) end
    task.wait(1)
  end
end)

-- anti afk
track(LP.Idled:Connect(function()
  if not CFG.AntiAFK then return end
  pcall(function()
    local vu = game:GetService("VirtualUser")
    vu:CaptureController()
    vu:ClickButton2(Vector2.new())
  end)
end))

------------------------------------------------ Desempenho
local function applyFps(on)
  pcall(function()
    if on then
      Lighting.GlobalShadows = false
      settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
      for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ParticleEmitter") or d:IsA("Trail") then d.Enabled = false end
      end
      log("FPS boost aplicado (shadows/particulas)")
    else
      Lighting.GlobalShadows = true
      log("Shadows reativadas (particulas so voltam ao reentrar)")
    end
  end)
end
local function applyWhite(on)
  pcall(function() RunService:Set3dRenderingEnabled(not on) end)
end

------------------------------------------------ HUD (automatico, so visual)
local TweenService = game:GetService("TweenService")
local C = {
  island = Color3.fromRGB(14, 20, 32), card = Color3.fromRGB(22, 31, 48),
  cyan = Color3.fromRGB(102, 214, 255), gold = Color3.fromRGB(255, 219, 102), mint = Color3.fromRGB(72, 235, 168),
  amber = Color3.fromRGB(255, 204, 77), purple = Color3.fromRGB(192, 148, 255), red = Color3.fromRGB(255, 102, 128),
  pure = Color3.fromRGB(248, 251, 255), sub = Color3.fromRGB(205, 218, 236), dim = Color3.fromRGB(128, 146, 172),
  chipOff = Color3.fromRGB(34, 44, 64), dark = Color3.fromRGB(10, 20, 20), edge = Color3.fromRGB(165, 195, 235),
}
local FONT_T, FONT_B = Enum.Font.GothamBold, Enum.Font.GothamMedium
local TOUCH = UIS.TouchEnabled and not UIS.KeyboardEnabled
local ISLAND_W, ISLAND_H = TOUCH and 306 or 350, 33
local DASH_W, DASH_H, DASH_TOP = 620, 448, 42

local function round(o, r)
  return mk("UICorner", {CornerRadius = r and UDim.new(0, r) or UDim.new(1, 0)}, o)
end

local function glass(target, thickness, tint, t1, t2, t3)
  local st = mk("UIStroke", {Color = Color3.new(1, 1, 1), Thickness = thickness or 1.2, Transparency = 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, target)
  mk("UIGradient", {
    Rotation = 45,
    Color = ColorSequence.new({
      ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
      ColorSequenceKeypoint.new(0.3, tint or C.edge),
      ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 145, 185)),
    }),
    Transparency = NumberSequence.new({
      NumberSequenceKeypoint.new(0, t1 or 0.2),
      NumberSequenceKeypoint.new(0.5, t2 or 0.55),
      NumberSequenceKeypoint.new(1, t3 or 0.35),
    }),
  }, st)
  return st
end

local function lbl(parent, props)
  local base = {BackgroundTransparency = 1, Font = FONT_B, TextColor3 = C.pure, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
    TextTruncate = Enum.TextTruncate.AtEnd}
  for k, v in pairs(props) do base[k] = v end
  return mk("TextLabel", base, parent)
end

local function card(parent, pos, size, tint)
  local f = mk("Frame", {Position = pos, Size = size, BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.91,
    BorderSizePixel = 0, ClipsDescendants = true}, parent)
  round(f, 14)
  mk("UIGradient", {
    Rotation = 90,
    Color = ColorSequence.new({
      ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
      ColorSequenceKeypoint.new(0.45, Color3.fromRGB(220, 236, 255)),
      ColorSequenceKeypoint.new(1, Color3.fromRGB(160, 185, 225)),
    }),
    Transparency = NumberSequence.new({
      NumberSequenceKeypoint.new(0, 0.08),
      NumberSequenceKeypoint.new(0.45, 0.46),
      NumberSequenceKeypoint.new(1, 0.72),
    }),
  }, f)
  glass(f, 1.1, tint, 0.24, 0.66, 0.44)
  return f
end

-- faixa de destaque no topo do card (some nas pontas)
local function accent(parent, tint)
  local bar = mk("Frame", {Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 0, 2),
    BackgroundColor3 = tint, BorderSizePixel = 0}, parent)
  mk("UIGradient", {Transparency = NumberSequence.new({
    NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.05), NumberSequenceKeypoint.new(1, 1),
  })}, bar)
  return bar
end

local function cardTitle(parent, text, tint)
  return lbl(parent, {Position = UDim2.fromOffset(12, 11), Size = UDim2.new(1, -24, 0, 14), Text = text,
    Font = FONT_T, TextColor3 = tint, TextSize = 10})
end

-- Janela / ilha
local parentGui = (type(gethui) == "function" and gethui()) or LP.PlayerGui
local oldGui = parentGui:FindFirstChild("QFarm_HUD")
if oldGui then oldGui:Destroy() end
local gui = mk("ScreenGui", {Name = "QFarm_HUD", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 999}, parentGui)

local root = mk("Frame", {Name = "Root", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, TOUCH and 8 or 10),
  Size = UDim2.fromOffset(ISLAND_W, ISLAND_H), BackgroundTransparency = 1}, gui)

local island = mk("TextButton", {Name = "Island", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0),
  Size = UDim2.fromOffset(ISLAND_W, ISLAND_H), BackgroundColor3 = C.island, BackgroundTransparency = 0.12,
  AutoButtonColor = false, Text = ""}, root)
round(island)
glass(island, 1.3, C.cyan, 0.14, 0.52, 0.3)

local islandDot = mk("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 16, 0.5, 0),
  Size = UDim2.fromOffset(8, 8), BackgroundColor3 = C.mint, BorderSizePixel = 0}, island)
round(islandDot)
local islandTitle = lbl(island, {Position = UDim2.fromOffset(27, 0), Size = UDim2.fromOffset(84, ISLAND_H),
  Text = "QUANTUM", Font = FONT_T, TextColor3 = C.pure, TextSize = 12})
mk("UIGradient", {Color = ColorSequence.new({
  ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 180)),
  ColorSequenceKeypoint.new(1, C.amber),
})}, islandTitle)
mk("Frame", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 110, 0.5, 0), Size = UDim2.new(0, 1, 0, 14),
  BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.78, BorderSizePixel = 0}, island)
local islandTask = lbl(island, {Position = UDim2.fromOffset(118, 0), Size = UDim2.new(1, -150, 1, 0),
  Text = "Iniciando...", TextSize = 12})
local chevron = lbl(island, {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
  Size = UDim2.fromOffset(16, 16), Text = "+", Font = FONT_T, TextColor3 = C.sub, TextSize = 14,
  TextXAlignment = Enum.TextXAlignment.Center})

-- Painel: fica filho da raiz, mas com UIScale proprio (a ilha nao escala)
local dash = mk("Frame", {Name = "Dashboard", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, DASH_TOP),
  Size = UDim2.fromOffset(DASH_W, DASH_H), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.06,
  BorderSizePixel = 0, Visible = false, ClipsDescendants = true}, root)
round(dash, 24)
mk("UIGradient", {Rotation = 100, Color = ColorSequence.new({
  ColorSequenceKeypoint.new(0, Color3.fromRGB(44, 62, 94)),
  ColorSequenceKeypoint.new(0.4, Color3.fromRGB(19, 28, 45)),
  ColorSequenceKeypoint.new(1, Color3.fromRGB(11, 17, 30)),
})}, dash)
glass(dash, 1.45, C.cyan, 0.1, 0.55, 0.28)

-- escala automatica igual a regra do Duck Hub (celular: 0.58 a 0.84)
local function fitScale()
  local cam = workspace.CurrentCamera
  local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
  if TOUCH or vp.X < 750 or vp.Y < 500 then
    return math.clamp(math.min(vp.X / 700, vp.Y / 500), 0.58, 0.84)
  end
  return 1
end
local scaleFactor = fitScale()
local dashScale = mk("UIScale", {Scale = scaleFactor}, dash)
if workspace.CurrentCamera then
  track(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
    scaleFactor = fitScale()
    dashScale.Scale = scaleFactor
  end))
end

-- brilhos de fundo (ficam atras de tudo)
local glowA = mk("Frame", {Position = UDim2.fromOffset(-90, -80), Size = UDim2.fromOffset(320, 200),
  BackgroundColor3 = Color3.fromRGB(120, 212, 255), BackgroundTransparency = 0.92, BorderSizePixel = 0}, dash)
round(glowA)
local glowB = mk("Frame", {AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 90, 1, 80), Size = UDim2.fromOffset(300, 190),
  BackgroundColor3 = Color3.fromRGB(184, 152, 255), BackgroundTransparency = 0.93, BorderSizePixel = 0}, dash)
round(glowB)

-- Cabecalho: avatar, nome e sessao
local header = mk("Frame", {Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 40),
  BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.91, BorderSizePixel = 0}, dash)
round(header, 14)
glass(header, 1.1, C.edge, 0.24, 0.66, 0.44)
local avatar = mk("ImageLabel", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0),
  Size = UDim2.fromOffset(28, 28), BackgroundTransparency = 1,
  Image = "rbxthumb://type=AvatarHeadShot&id=" .. LP.UserId .. "&w=150&h=150"}, header)
round(avatar)
mk("UIStroke", {Color = C.gold, Thickness = 1.2, Transparency = 0.35}, avatar)
lbl(header, {Position = UDim2.fromOffset(44, 0), Size = UDim2.new(0, 200, 1, 0),
  Text = LP.DisplayName .. " (@" .. LP.Name .. ")", Font = FONT_T, TextSize = 12})
local sessLbl = lbl(header, {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
  Size = UDim2.fromOffset(300, 30), Text = "", TextColor3 = C.gold, TextSize = 11,
  TextXAlignment = Enum.TextXAlignment.Right})

-- Card: controle de missao (status + alvo + ultima acao)
local mission = card(dash, UDim2.fromOffset(14, 60), UDim2.fromOffset(368, 132), C.gold)
accent(mission, C.gold)
local missionPill = mk("Frame", {Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(180, 22),
  BackgroundColor3 = C.gold, BackgroundTransparency = 0.86, BorderSizePixel = 0}, mission)
round(missionPill)
mk("UIStroke", {Color = C.gold, Thickness = 1, Transparency = 0.52}, missionPill)
lbl(missionPill, {Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -12, 1, 0), Text = "CONTROLE DE MISSÃO",
  Font = FONT_T, TextColor3 = C.gold, TextSize = 10})
local statusPill = mk("TextLabel", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12),
  Size = UDim2.fromOffset(170, 22), BackgroundColor3 = C.mint, BackgroundTransparency = 0.8, BorderSizePixel = 0,
  Font = FONT_T, Text = "ATIVO", TextColor3 = C.mint, TextSize = 10, TextTruncate = Enum.TextTruncate.AtEnd}, mission)
round(statusPill)
local missionBody = lbl(mission, {Position = UDim2.fromOffset(12, 44), Size = UDim2.new(1, -24, 0, 50),
  Text = "-", TextSize = 13, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
  TextTruncate = Enum.TextTruncate.None})
local lastLine = lbl(mission, {Position = UDim2.fromOffset(12, 104), Size = UDim2.new(1, -24, 0, 16),
  Text = "", Font = FONT_B, TextColor3 = C.dim, TextSize = 10})

-- Card: automacoes ativas (chips)
local chipCard = card(dash, UDim2.fromOffset(394, 60), UDim2.fromOffset(212, 132), C.cyan)
accent(chipCard, C.cyan)
cardTitle(chipCard, "AUTOMÁTICO", C.cyan)
local CHIPS = {
  {"LEVEL", "AutoLevel"}, {"ELITE", "AutoElite"}, {"BOSS", "AutoBoss"}, {"CAKE", "AutoCake"},
  {"FRUTAS", "AutoFruit"}, {"BAÚS", "AutoChest"}, {"BUSO", "AutoBuso"}, {"PONTOS", "AutoStats"},
  {"GUARDAR", "AutoStore"}, {"BONES", "AutoBones"}, {"ANTI-AFK", "AntiAFK"}, {"MAR", "AutoSea"},
}
local chips = {}
for i, def in ipairs(CHIPS) do
  local col, rowI = (i - 1) % 3, (i - 1) // 3
  local chip = mk("TextLabel", {Position = UDim2.fromOffset(8 + col * 66, 32 + rowI * 24), Size = UDim2.fromOffset(60, 19),
    BackgroundColor3 = C.chipOff, BorderSizePixel = 0, Font = FONT_T, Text = def[1], TextColor3 = C.dim, TextSize = 9,
    TextTruncate = Enum.TextTruncate.AtEnd}, chipCard)
  round(chip, 6)
  table.insert(chips, {label = chip, key = def[2]})
end

-- Cards de status
local function statCard(x, tint, title)
  local f = card(dash, UDim2.fromOffset(x, 204), UDim2.fromOffset(192, 74), tint)
  accent(f, tint)
  lbl(f, {Position = UDim2.fromOffset(12, 11), Size = UDim2.new(1, -24, 0, 14), Text = title,
    Font = FONT_T, TextColor3 = tint, TextSize = 10})
  return lbl(f, {Position = UDim2.fromOffset(12, 30), Size = UDim2.new(1, -24, 0, 32), Text = "0",
    Font = FONT_T, TextSize = 20})
end
local valLevel = statCard(14, C.mint, "NÍVEL")
local valBeli = statCard(214, C.amber, "BELI")
local valFrag = statCard(414, C.purple, "FRAGMENTOS")

-- Card: arsenal e motor
local arsenal = card(dash, UDim2.fromOffset(14, 290), UDim2.fromOffset(592, 146), C.purple)
accent(arsenal, C.purple)
cardTitle(arsenal, "MAESTRIA / ARSENAL", C.purple)
local armsBody = lbl(arsenal, {Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -28, 1, -44), Text = "-",
  TextSize = 12, RichText = true, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
  TextTruncate = Enum.TextTruncate.None})

-- Abrir/fechar painel (so o painel anima; a ilha fica fixa)
local isOpen = false
local function setOpen(v)
  isOpen = v
  dash.Visible = v
  chevron.Text = v and "-" or "+"
  if v then
    dashScale.Scale = scaleFactor * 0.92
    TweenService:Create(dashScale, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
      {Scale = scaleFactor}):Play()
  end
end

-- Arrastar (ilha e cabecalho) pelo proprio script; a ilha continua sendo o botao de abrir
local function makeDraggable(handle, flag)
  local active, startMouse, startPos = false, nil, nil
  track(handle.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
      active, startMouse, startPos, flag.v = true, input.Position, root.Position, false
    end
  end))
  track(UIS.InputChanged:Connect(function(input)
    if active and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
      local d = input.Position - startMouse
      if math.abs(d.X) + math.abs(d.Y) > 6 then flag.v = true end
      root.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
  end))
  track(UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
      active = false
    end
  end))
end
local dragIsland, dragHeader = {v = false}, {v = false}
makeDraggable(island, dragIsland)
makeDraggable(header, dragHeader)

track(island.MouseButton1Click:Connect(function()
  if dragIsland.v then dragIsland.v = false return end
  setOpen(not isOpen)
end))
setOpen(false)

-- Dados do painel
local function fmtHMS(s)
  s = math.max(0, math.floor(tonumber(s) or 0))
  return string.format("%02d:%02d:%02d", s // 3600, (s % 3600) // 60, s % 60)
end
local function fmtNum(n)
  local s = tostring(math.floor(tonumber(n) or 0))
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (out:gsub("^,", ""))
end
local function dataVal(name)
  local d = LP:FindFirstChild("Data")
  local v = d and d:FindFirstChild(name)
  return (v and v:IsA("ValueBase") and v.Value) or 0
end

local TOTAL_FILE = "QuantumFarm_total_" .. LP.Name .. ".txt"
local baseTotal = 0
pcall(function()
  if type(isfile) == "function" and type(readfile) == "function" and isfile(TOTAL_FILE) then
    baseTotal = tonumber(readfile(TOTAL_FILE)) or 0
  end
end)
local lastTotalSave = 0

local function engineText()
  return "Voo " .. tostring(CFG.Speed) .. "  |  Altura " .. tostring(CFG.FarmHeight)
    .. "  |  Alcance " .. tostring(CFG.AttackRange) .. "  |  Delay " .. tostring(CFG.AttackDelay)
    .. "s  |  Arma " .. tostring(CFG.Weapon)
end

local function armsText()
  local parts, seen = {}, {}
  local function scan(container)
    if not container then return end
    for _, t in ipairs(container:GetChildren()) do
      if t:IsA("Tool") and not seen[t.Name]
        and (t.ToolTip == "Melee" or t.ToolTip == "Sword" or t.ToolTip == "Gun" or t.ToolTip == "Blox Fruit") then
        seen[t.Name] = true
        local txt = t.Name
        local lv = t:FindFirstChild("Level")
        if lv and lv:IsA("ValueBase") then txt = txt .. " " .. tostring(lv.Value) end
        table.insert(parts, txt)
      end
    end
  end
  scan(LP:FindFirstChild("Backpack"))
  scan(LP.Character)
  if #parts == 0 then return "Nenhuma arma encontrada no inventario" end
  return table.concat(parts, "   |   ")
end

local function shortStatus()
  local s = tostring(S.Status or "")
  if #s > 24 then s = s:sub(1, 23) .. ".." end
  return s
end

local function lastLogText()
  local last = logs[#logs]
  if not last then return "" end
  return "Ultimo: " .. (last:match("^%d%d:%d%d:%d%d%s+(.*)$") or last)
end

local function refreshHud()
  local now = os.time()
  local session = now - S.Start
  local total = baseTotal + session
  if now - lastTotalSave >= 10 then
    lastTotalSave = now
    pcall(function()
      if type(writefile) == "function" then writefile(TOTAL_FILE, tostring(total)) end
    end)
  end

  sessLbl.Text = "Sessão " .. fmtHMS(session) .. "  |  Total " .. fmtHMS(total)
  islandTask.Text = shortStatus() .. "   •   Lv " .. tostring(level())
  islandDot.BackgroundColor3 = S.Escaping and C.amber or C.mint

  statusPill.Text = S.Escaping and "FUGINDO" or shortStatus()
  statusPill.TextColor3 = S.Escaping and C.amber or C.mint
  statusPill.BackgroundColor3 = S.Escaping and C.amber or C.mint
  missionBody.Text = "Quest: " .. tostring(S.Quest) .. "\nAlvo: " .. tostring(S.Target)
    .. "\nKills: " .. tostring(S.Kills) .. "   |   Mar " .. tostring(sea)
  lastLine.Text = lastLogText()

  for _, ch in ipairs(chips) do
    local on = CFG[ch.key] == true
    ch.label.BackgroundColor3 = on and C.mint or C.chipOff
    ch.label.BackgroundTransparency = on and 0.8 or 0
    ch.label.TextColor3 = on and C.mint or C.dim
  end

  valLevel.Text = fmtNum(dataVal("Level"))
  valBeli.Text = "$ " .. fmtNum(dataVal("Beli"))
  valFrag.Text = fmtNum(dataVal("Fragments"))
  armsBody.Text = armsText() .. "\n<font color=\"#8C9AB8\">" .. engineText() .. "</font>"
end

task.spawn(function()
  while S.Running do
    pcall(refreshHud)
    task.wait(0.5)
  end
end)

if CFG.FPSBoost then applyFps(true) end
if CFG.WhiteScreen then applyWhite(true) end
log("QuantumFarm v" .. VERSION .. " iniciado (Mar " .. sea .. ")")

------------------------------------------------ Loop principal (prioridade: elite > boss > cake > fruta > bau > level)
local tasks = {
  function() return eliteStep() end,
  function() return bossStep() end,
  function() return cakeStep() end,
  function() return fruitStep() end,
  function() return chestStep() end,
  function() return CFG.AutoLevel and levelStep() end,
}
local function cycle()
  for _, t in ipairs(tasks) do
    if t() then return end
  end
  S.Status = "Ocioso (nada para fazer)"
  S.Target = "-"
  task.wait(0.5)
end

task.spawn(function()
  while S.Running do
    if not S.Enabled then
      task.wait(0.3)
    elseif not alive() then
      S.Status = "Aguardando respawn"
      task.wait(0.5)
    else
      local ok, err = xpcall(cycle, debug.traceback)
      if not ok then
        S.Status = "Erro (veja F9)"
        log("Erro: " .. string.sub(tostring(err), 1, 90))
        warn("[QuantumFarm] " .. tostring(err))
        task.wait(1)
      end
    end
    task.wait()
  end
end)

env.__QFarmCleanup = function()
  S.Running = false
  for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
  pcall(clearBV)
  pcall(function() RunService:Set3dRenderingEnabled(true) end)
  pcall(function() gui:Destroy() end)
end
