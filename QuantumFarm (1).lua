-- QuantumFarm v2 (Blox Fruits) - HUD estilo Duck Hub (ilha + painel de vidro)
-- Remotes/modulos/caminhos vieram do script enviado pelo usuario (CommF_, Quests, GuideModule, Net, __ServerBrowser).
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

local VERSION = "2.0"

------------------------------------------------ Config (persistente via writefile, se existir)
local FILE = "QuantumFarm_cfg.json"
local DEFAULT = {
  Team = "Pirates",
  FarmHeight = 15,
  Speed = 300,
  AttackRange = 60,
  AttackDelay = 0.05,
  Weapon = "Melee",
  AutoLevel = true,
  AutoElite = false,
  AutoBoss = false,
  BossName = "-",
  AutoCake = false,
  AutoFruit = false,
  AutoChest = false,
  AutoStats = false,
  StatName = "Melee",
  AutoBuso = true,
  AutoStore = false,
  AutoBones = false,
  EscapeHP = 30,
  AntiAFK = true,
  FPSBoost = false,
  WhiteScreen = false,
  HopMaxPlayers = 8,
}
local CFG = {}
for k, v in pairs(DEFAULT) do CFG[k] = v end
pcall(function()
  if type(isfile) == "function" and type(readfile) == "function" and isfile(FILE) then
    local d = HttpService:JSONDecode(readfile(FILE))
    for k, v in pairs(d) do
      if DEFAULT[k] ~= nil and type(v) == type(DEFAULT[k]) then CFG[k] = v end
    end
  end
end)
local function saveCfg()
  pcall(function()
    if type(writefile) == "function" then writefile(FILE, HttpService:JSONEncode(CFG)) end
  end)
end

------------------------------------------------ Estado / log
local S = {
  Running = true, Enabled = true, Escaping = false, Hopping = false,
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

------------------------------------------------ Tarefas (cada uma retorna true se fez algo)
local function levelStep()
  local lv = level()
  local id, idx, stage, mob = pickQuest(lv)
  if not id then S.Status = "Sem quest p/ level/mar" S.Quest = "-" S.Target = "-" task.wait(2) return true end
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

local function bossStep()
  if CFG.BossName == "-" then return false end
  local m = findEnemy({CFG.BossName})
  if not m then
    logOnce("boss", 90, "Boss " .. CFG.BossName .. " nao esta spawnado neste servidor")
    return false
  end
  S.Status = "Boss: " .. m.Name
  if killModel(m, m.Name, 200) then S.Kills += 1 log("Boss morto: " .. m.Name) end
  return true
end

local lastCake = 0
local function cakeStep()
  if sea ~= 3 then logOnce("cake3", 120, "Cake Prince so existe no Mar 3") return false end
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

------------------------------------------------ Mundo
local function listServers()
  local sb = RS:FindFirstChild("__ServerBrowser")
  if not sb then return end
  for i = 1, 100 do
    local ok, res = pcall(function() return sb:InvokeServer(i) end)
    if ok and type(res) == "table" and next(res) ~= nil then return res end
  end
end

local function serverHop()
  if S.Hopping then return end
  S.Hopping = true
  task.spawn(function()
    log("Procurando servidor (max " .. CFG.HopMaxPlayers .. " jogadores)")
    local list = listServers()
    local pool = {}
    if list then
      for jobId, v in pairs(list) do
        if type(v) == "table" and tostring(jobId) ~= tostring(game.JobId) and (tonumber(v.Count) or 99) < CFG.HopMaxPlayers then
          table.insert(pool, tostring(jobId))
        end
      end
    end
    if #pool == 0 then log("Nenhum servidor elegivel") S.Hopping = false return end
    local pick = pool[math.random(1, #pool)]
    log("Teleportando para " .. string.sub(pick, 1, 8))
    local ok = pcall(function() RS:WaitForChild("__ServerBrowser"):InvokeServer("teleport", pick) end)
    if not ok then
      pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, pick, LP) end)
    end
    task.wait(10)
    S.Hopping = false
  end)
end

local function travel(i)
  if i == sea then log("Voce ja esta no Mar " .. i) return end
  log("Viajando para o Mar " .. i)
  pcall(function() CommF:InvokeServer("Travel" .. SeaIndexes[i]) end)
end

------------------------------------------------ HUD (estilo Duck Hub: ilha no topo + painel de vidro)
local C = {
  island = Color3.fromRGB(16, 23, 36), panel = Color3.fromRGB(22, 31, 48), row = Color3.fromRGB(28, 39, 60),
  cyan = Color3.fromRGB(102, 214, 255), gold = Color3.fromRGB(255, 219, 102), mint = Color3.fromRGB(72, 235, 168),
  amber = Color3.fromRGB(255, 204, 77), purple = Color3.fromRGB(192, 148, 255), pure = Color3.fromRGB(248, 251, 255),
  sub = Color3.fromRGB(220, 230, 244), dim = Color3.fromRGB(156, 174, 198), red = Color3.fromRGB(255, 102, 128),
  dark = Color3.fromRGB(10, 20, 20), edge = Color3.fromRGB(165, 195, 235),
}
local FONT_T, FONT_B = Enum.Font.GothamBold, Enum.Font.GothamMedium
local ISLAND_W, ISLAND_H = 350, 33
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

local function cardTitle(parent, text, tint)
  return lbl(parent, {Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 16), Text = text,
    Font = FONT_T, TextColor3 = tint, TextSize = 11})
end

-- Janela / ilha
local parentGui = (type(gethui) == "function" and gethui()) or LP.PlayerGui
local oldGui = parentGui:FindFirstChild("QFarm_HUD")
if oldGui then oldGui:Destroy() end
local gui = mk("ScreenGui", {Name = "QFarm_HUD", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 999}, parentGui)

local root = mk("Frame", {Name = "Root", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10),
  Size = UDim2.fromOffset(ISLAND_W, ISLAND_H), BackgroundTransparency = 1}, gui)

local island = mk("TextButton", {Name = "Island", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0),
  Size = UDim2.fromOffset(ISLAND_W, ISLAND_H), BackgroundColor3 = C.island, BackgroundTransparency = 0.2,
  AutoButtonColor = false, Text = ""}, root)
round(island)
glass(island, 1.3, C.cyan, 0.14, 0.52, 0.3)

local islandDot = mk("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 16, 0.5, 0),
  Size = UDim2.fromOffset(8, 8), BackgroundColor3 = C.mint, BorderSizePixel = 0}, island)
round(islandDot)
lbl(island, {Position = UDim2.fromOffset(27, 0), Size = UDim2.fromOffset(84, ISLAND_H), Text = "QUANTUM",
  Font = FONT_T, TextColor3 = C.gold, TextSize = 12})
mk("Frame", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 110, 0.5, 0), Size = UDim2.new(0, 1, 0, 14),
  BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.78, BorderSizePixel = 0}, island)
local islandTask = lbl(island, {Position = UDim2.fromOffset(118, 0), Size = UDim2.new(1, -150, 1, 0),
  Text = "Iniciando...", TextSize = 12})
local chevron = lbl(island, {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
  Size = UDim2.fromOffset(16, 16), Text = "+", Font = FONT_T, TextColor3 = C.sub, TextSize = 14,
  TextXAlignment = Enum.TextXAlignment.Center})

-- Painel (dashboard)
local dash = mk("Frame", {Name = "Dashboard", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, DASH_TOP),
  Size = UDim2.fromOffset(DASH_W, DASH_H), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.1,
  BorderSizePixel = 0, Visible = false, ClipsDescendants = true}, root)
round(dash, 24)
mk("UIGradient", {Rotation = 100, Color = ColorSequence.new({
  ColorSequenceKeypoint.new(0, Color3.fromRGB(44, 62, 94)),
  ColorSequenceKeypoint.new(0.4, Color3.fromRGB(19, 28, 45)),
  ColorSequenceKeypoint.new(1, Color3.fromRGB(11, 17, 30)),
})}, dash)
glass(dash, 1.45, C.cyan, 0.1, 0.55, 0.28)

local panel = mk("Frame", {Name = "Painel", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1}, dash)

-- Cabecalho (arrastavel, com avatar, sessao e botoes)
local header = mk("Frame", {Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 40),
  BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.91, BorderSizePixel = 0}, dash)
round(header, 14)
glass(header, 1.1, C.edge, 0.24, 0.66, 0.44)
local avatar = mk("ImageLabel", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0),
  Size = UDim2.fromOffset(28, 28), BackgroundTransparency = 1,
  Image = "rbxthumb://type=AvatarHeadShot&id=" .. LP.UserId .. "&w=150&h=150"}, header)
round(avatar)
mk("UIStroke", {Color = C.gold, Thickness = 1.2, Transparency = 0.35}, avatar)
lbl(header, {Position = UDim2.fromOffset(44, 0), Size = UDim2.new(0, 180, 1, 0),
  Text = LP.DisplayName .. " (@" .. LP.Name .. ")", Font = FONT_T, TextSize = 12})
local sessLbl = lbl(header, {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -132, 0.5, 0),
  Size = UDim2.fromOffset(230, 30), Text = "", TextColor3 = C.gold, TextSize = 11,
  TextXAlignment = Enum.TextXAlignment.Right})

local function navBtn(text, xOff, w)
  local b = mk("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, xOff, 0.5, 0),
    Size = UDim2.fromOffset(w, 24), BackgroundColor3 = C.panel, AutoButtonColor = false,
    Font = FONT_T, Text = text, TextColor3 = C.sub, TextSize = 11}, header)
  round(b, 6)
  return b
end
local btnCfg = navBtn("CONFIG", -6, 62)
local btnLog = navBtn("LOG", -74, 46)

-- Cards do painel
local mission = card(panel, UDim2.fromOffset(14, 60), UDim2.fromOffset(368, 140), C.gold)
local missionPill = mk("Frame", {Position = UDim2.fromOffset(12, 10), Size = UDim2.fromOffset(180, 22),
  BackgroundColor3 = C.gold, BackgroundTransparency = 0.86, BorderSizePixel = 0}, mission)
round(missionPill)
mk("UIStroke", {Color = C.gold, Thickness = 1, Transparency = 0.52}, missionPill)
lbl(missionPill, {Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -12, 1, 0), Text = "CONTROLE DE MISSÃO",
  Font = FONT_T, TextColor3 = C.gold, TextSize = 10})
local masterBtn = mk("TextButton", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 10),
  Size = UDim2.fromOffset(64, 22), BackgroundColor3 = C.mint, AutoButtonColor = false, Font = FONT_T,
  Text = "ON", TextColor3 = C.dark, TextSize = 11}, mission)
round(masterBtn)
local missionBody = lbl(mission, {Position = UDim2.fromOffset(12, 38), Size = UDim2.new(1, -24, 1, -46),
  Text = "-", TextSize = 13, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
  TextTruncate = Enum.TextTruncate.None})

local aux = card(panel, UDim2.fromOffset(394, 60), UDim2.fromOffset(212, 66), C.cyan)
cardTitle(aux, "TAREFAS EXTRAS", C.cyan)
local auxBody = lbl(aux, {Position = UDim2.fromOffset(12, 26), Size = UDim2.new(1, -24, 1, -30), Text = "-",
  TextSize = 11, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextTruncate = Enum.TextTruncate.None})

local engine = card(panel, UDim2.fromOffset(394, 134), UDim2.fromOffset(212, 66), C.mint)
cardTitle(engine, "MOTOR", C.mint)
local engineBody = lbl(engine, {Position = UDim2.fromOffset(12, 26), Size = UDim2.new(1, -24, 1, -30), Text = "-",
  TextSize = 11, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextTruncate = Enum.TextTruncate.None})

local function statCard(x, tint, title)
  local f = card(panel, UDim2.fromOffset(x, 212), UDim2.fromOffset(192, 72), tint)
  lbl(f, {Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 16), Text = title,
    Font = FONT_T, TextColor3 = tint, TextSize = 11})
  return lbl(f, {Position = UDim2.fromOffset(12, 28), Size = UDim2.new(1, -24, 0, 32), Text = "0",
    Font = FONT_T, TextSize = 20})
end
local valLevel = statCard(14, C.mint, "NÍVEL")
local valBeli = statCard(214, C.amber, "BELI")
local valFrag = statCard(414, C.purple, "FRAGMENTOS")

local arsenal = card(panel, UDim2.fromOffset(14, 296), UDim2.fromOffset(592, 140), C.purple)
cardTitle(arsenal, "MAESTRIA / ARSENAL", C.purple)
local armsBody = lbl(arsenal, {Position = UDim2.fromOffset(14, 30), Size = UDim2.new(1, -28, 1, -38), Text = "-",
  TextSize = 12, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextTruncate = Enum.TextTruncate.None})

-- Pagina CONFIG
local cfgPage = mk("Frame", {Position = UDim2.fromOffset(14, 56), Size = UDim2.new(1, -28, 1, -68),
  BackgroundTransparency = 1, Visible = false}, dash)
local cfgScroll = mk("ScrollingFrame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
  ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y}, cfgPage)
mk("UIListLayout", {Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder}, cfgScroll)

-- Pagina LOG
local logPage = mk("Frame", {Position = UDim2.fromOffset(14, 56), Size = UDim2.new(1, -28, 1, -68),
  BackgroundColor3 = C.row, BackgroundTransparency = 0.1, BorderSizePixel = 0, Visible = false}, dash)
round(logPage, 8)
local logLbl = lbl(logPage, {Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 1, -16),
  Font = Enum.Font.Code, TextSize = 11, TextColor3 = C.sub, TextWrapped = true,
  TextYAlignment = Enum.TextYAlignment.Top, TextTruncate = Enum.TextTruncate.None})

-- Helpers da pagina CONFIG
local cfgOrder = 0
local function cfgRow(h)
  cfgOrder += 1
  local f = mk("Frame", {Size = UDim2.new(1, -6, 0, h or 30), BackgroundColor3 = C.row, BackgroundTransparency = 0.1,
    BorderSizePixel = 0, LayoutOrder = cfgOrder}, cfgScroll)
  round(f, 6)
  return f
end
local function cfgSection(text)
  local f = cfgRow(22)
  lbl(f, {Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 1, 0), Text = text,
    Font = FONT_T, TextColor3 = C.gold, TextSize = 11})
end
local function cfgLabel(f, text, rightW)
  return lbl(f, {Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -(rightW or 80) - 16, 1, 0), Text = text, TextSize = 12})
end
local function cfgPill(f, text, w, xOff)
  local b = mk("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, xOff or -6, 0.5, 0),
    Size = UDim2.fromOffset(w or 70, 22), BackgroundColor3 = C.panel, AutoButtonColor = false,
    Font = FONT_T, Text = text, TextColor3 = C.pure, TextSize = 11}, f)
  round(b)
  return b
end
local function cfgToggle(text, key, cb)
  local f = cfgRow(30)
  cfgLabel(f, text, 60)
  local b = cfgPill(f, "", 56)
  local function paint()
    b.Text = CFG[key] and "ON" or "OFF"
    b.BackgroundColor3 = CFG[key] and C.mint or C.red
    b.TextColor3 = C.dark
  end
  paint()
  track(b.MouseButton1Click:Connect(function()
    CFG[key] = not CFG[key]
    paint()
    saveCfg()
    if cb then task.spawn(cb, CFG[key]) end
  end))
end
local function cfgCycle(text, key, getOpts)
  local f = cfgRow(30)
  cfgLabel(f, text, 150)
  local b = cfgPill(f, tostring(CFG[key]), 146)
  track(b.MouseButton1Click:Connect(function()
    local opts = getOpts()
    local idx = table.find(opts, CFG[key]) or 0
    CFG[key] = opts[(idx % #opts) + 1]
    b.Text = tostring(CFG[key])
    saveCfg()
  end))
end
local function cfgStepper(text, key, lo, hi, step)
  local f = cfgRow(30)
  cfgLabel(f, text, 118)
  local plus = cfgPill(f, "+", 24, -6)
  local val = lbl(f, {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -36, 0.5, 0),
    Size = UDim2.fromOffset(52, 22), Font = FONT_T, Text = tostring(CFG[key]), TextColor3 = C.cyan, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Center})
  local minus = cfgPill(f, "-", 24, -94)
  local function bump(d)
    local v = math.clamp(math.floor((CFG[key] + d) / step + 0.5) * step, lo, hi)
    CFG[key] = tonumber(string.format("%.3f", v))
    val.Text = tostring(CFG[key])
    saveCfg()
  end
  track(plus.MouseButton1Click:Connect(function() bump(step) end))
  track(minus.MouseButton1Click:Connect(function() bump(-step) end))
end
local function cfgButton(text, cb)
  local f = cfgRow(30)
  local b = mk("TextButton", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, AutoButtonColor = false,
    Font = FONT_T, Text = text, TextColor3 = C.cyan, TextSize = 12}, f)
  track(b.MouseButton1Click:Connect(function() task.spawn(cb) end))
end

cfgSection("FARM")
cfgToggle("Auto Level", "AutoLevel")
cfgCycle("Arma", "Weapon", function() return {"Melee", "Sword"} end)
cfgStepper("Altura sobre o mob", "FarmHeight", 5, 40, 1)
cfgStepper("Velocidade de voo", "Speed", 100, 400, 25)
cfgStepper("Alcance do ataque", "AttackRange", 20, 120, 5)
cfgStepper("Delay do ataque (s)", "AttackDelay", 0.02, 0.3, 0.01)

cfgSection("CACA")
cfgToggle("Elite Hunter (Deandre/Urban/Diablo)", "AutoElite")
cfgToggle("Boss selecionado", "AutoBoss")
cfgCycle("Boss", "BossName", function()
  return {"-", "Awakened Ice Admiral", "Tide Keeper", "Deandre", "Urban", "Diablo", "Soul Reaper", "Cake Prince", "Don Swan"}
end)
cfgToggle("Cake Prince (Mar 3)", "AutoCake")
cfgToggle("Pegar frutas no chao", "AutoFruit")
cfgToggle("Coletar baus", "AutoChest")

cfgSection("EXTRAS")
cfgToggle("Auto Buso Haki", "AutoBuso")
cfgToggle("Auto pontos de status", "AutoStats")
cfgCycle("Status alvo", "StatName", statNames)
cfgToggle("Guardar frutas no inventario", "AutoStore")
cfgToggle("Rolar Bones (>=50)", "AutoBones")
cfgStepper("Fugir se vida < (%)", "EscapeHP", 0, 80, 5)
cfgToggle("Anti AFK", "AntiAFK")
cfgToggle("FPS boost", "FPSBoost", applyFps)
cfgToggle("Tela branca (render off)", "WhiteScreen", applyWhite)

cfgSection("MUNDO")
cfgButton("Viajar: Mar 1 (Main)", function() travel(1) end)
cfgButton("Viajar: Mar 2 (Dressrosa)", function() travel(2) end)
cfgButton("Viajar: Mar 3 (Zou)", function() travel(3) end)
cfgStepper("Hop: max. jogadores", "HopMaxPlayers", 1, 12, 1)
cfgButton("Trocar de servidor (hop)", serverHop)
cfgButton("Reentrar no servidor", function()
  pcall(function() TeleportService:Teleport(game.PlaceId, LP) end)
end)

-- Troca de paginas
local currentPageName = "Painel"
local function showPage(name)
  if currentPageName == name then name = "Painel" end
  currentPageName = name
  panel.Visible = name == "Painel"
  cfgPage.Visible = name == "Config"
  logPage.Visible = name == "Log"
  btnCfg.BackgroundColor3 = (name == "Config") and C.gold or C.panel
  btnCfg.TextColor3 = (name == "Config") and C.dark or C.sub
  btnLog.BackgroundColor3 = (name == "Log") and C.gold or C.panel
  btnLog.TextColor3 = (name == "Log") and C.dark or C.sub
end
track(btnCfg.MouseButton1Click:Connect(function() showPage("Config") end))
track(btnLog.MouseButton1Click:Connect(function() showPage("Log") end))
showPage("Painel")

-- Arrastar (ilha e cabecalho) sem o Draggable nativo, para o scroll da CONFIG nao mover a janela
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

-- Abrir/fechar painel
local isOpen = false
local function setOpen(v)
  isOpen = v
  dash.Visible = v
  root.Size = v and UDim2.fromOffset(DASH_W, DASH_TOP + DASH_H) or UDim2.fromOffset(ISLAND_W, ISLAND_H)
  chevron.Text = v and "-" or "+"
end
track(island.MouseButton1Click:Connect(function()
  if dragIsland.v then dragIsland.v = false return end
  setOpen(not isOpen)
end))
track(UIS.InputBegan:Connect(function(input, gp)
  if not gp and input.KeyCode == Enum.KeyCode.RightControl then root.Visible = not root.Visible end
end))
setOpen(false)

-- Controle mestre
local function setMaster(v)
  S.Enabled = v
  masterBtn.Text = v and "ON" or "OFF"
  masterBtn.BackgroundColor3 = v and C.mint or C.red
  if not v then clearBV() end
end
track(masterBtn.MouseButton1Click:Connect(function() setMaster(not S.Enabled) end))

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

local function auxText()
  local on = {}
  if CFG.AutoElite then table.insert(on, "Elite " .. tostring(S.Elite)) end
  if CFG.AutoBoss then table.insert(on, "Boss " .. tostring(CFG.BossName)) end
  if CFG.AutoCake then table.insert(on, "Cake Prince") end
  if CFG.AutoFruit then table.insert(on, "Frutas " .. tostring(S.Fruits)) end
  if CFG.AutoChest then table.insert(on, "Baus " .. tostring(S.Chests)) end
  if CFG.AutoBuso then table.insert(on, "Buso") end
  if CFG.AutoStats then table.insert(on, "Pontos > " .. tostring(CFG.StatName)) end
  if CFG.AutoStore then table.insert(on, "Guardar frutas") end
  if CFG.AutoBones then table.insert(on, "Bones " .. tostring(S.Bones)) end
  if #on == 0 then return "Nenhuma tarefa extra ligada" end
  return table.concat(on, "  •  ")
end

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

  sessLbl.Text = "Sessao " .. fmtHMS(session) .. "  |  Total " .. fmtHMS(total)
  islandTask.Text = (S.Enabled and S.Status or "Pausado") .. "   •   Lv " .. tostring(level())
  islandDot.BackgroundColor3 = (not S.Enabled) and C.red or (S.Escaping and C.amber or C.mint)

  missionBody.Text = "Quest: " .. tostring(S.Quest) .. "\nAlvo: " .. tostring(S.Target)
    .. "\nKills: " .. tostring(S.Kills) .. "   |   Mar: " .. tostring(sea)
  auxBody.Text = auxText()
  engineBody.Text = engineText()
  valLevel.Text = fmtNum(dataVal("Level"))
  valBeli.Text = "$ " .. fmtNum(dataVal("Beli"))
  valFrag.Text = fmtNum(dataVal("Fragments"))
  armsBody.Text = armsText()
  logLbl.Text = table.concat(logs, "\n")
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
  function() return CFG.AutoElite and eliteStep() end,
  function() return CFG.AutoBoss and bossStep() end,
  function() return CFG.AutoCake and cakeStep() end,
  function() return CFG.AutoFruit and fruitStep() end,
  function() return CFG.AutoChest and chestStep() end,
  function() return CFG.AutoLevel and levelStep() end,
}
local function cycle()
  for _, t in ipairs(tasks) do
    if t() then return end
  end
  S.Status = "Ocioso (nada ligado ou nada para fazer)"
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
