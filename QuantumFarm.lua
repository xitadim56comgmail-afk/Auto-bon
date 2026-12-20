-- QuantumFarm v2 (Blox Fruits) - hub com HUD em abas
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

------------------------------------------------ HUD
local C = {
  bg = Color3.fromRGB(14, 20, 32), panel = Color3.fromRGB(22, 31, 48), row = Color3.fromRGB(28, 39, 60),
  accent = Color3.fromRGB(102, 214, 255), gold = Color3.fromRGB(255, 219, 102), on = Color3.fromRGB(72, 235, 168),
  off = Color3.fromRGB(255, 102, 128), text = Color3.fromRGB(240, 246, 255), dim = Color3.fromRGB(150, 170, 196),
  dark = Color3.fromRGB(10, 20, 20),
}

local parentGui = (type(gethui) == "function" and gethui()) or LP.PlayerGui
local old = parentGui:FindFirstChild("QFarm_HUD")
if old then old:Destroy() end
local gui = mk("ScreenGui", {Name = "QFarm_HUD", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 999}, parentGui)
local FULL_H, MINI_H = 392, 78
local frame = mk("Frame", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(410, FULL_H),
  BackgroundColor3 = C.bg, BackgroundTransparency = 0.06, BorderSizePixel = 0, Active = true, Draggable = true, ClipsDescendants = true}, gui)
mk("UICorner", {CornerRadius = UDim.new(0, 12)}, frame)
mk("UIStroke", {Color = C.accent, Thickness = 1.3, Transparency = 0.3}, frame)

mk("TextLabel", {Size = UDim2.new(1, -150, 0, 28), Position = UDim2.fromOffset(12, 2), BackgroundTransparency = 1, Font = Enum.Font.GothamBold,
  Text = "QUANTUM FARM  v" .. VERSION, TextColor3 = C.gold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left}, frame)
local masterBtn = mk("TextButton", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 5), Size = UDim2.fromOffset(60, 22),
  BackgroundColor3 = C.on, Font = Enum.Font.GothamBold, Text = "ON", TextColor3 = C.dark, TextSize = 12}, frame)
mk("UICorner", {CornerRadius = UDim.new(1, 0)}, masterBtn)
local miniBtn = mk("TextButton", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -76, 0, 5), Size = UDim2.fromOffset(28, 22),
  BackgroundColor3 = C.panel, Font = Enum.Font.GothamBold, Text = "-", TextColor3 = C.text, TextSize = 14}, frame)
mk("UICorner", {CornerRadius = UDim.new(1, 0)}, miniBtn)

local statusLbl = mk("TextLabel", {Position = UDim2.fromOffset(12, 30), Size = UDim2.new(1, -24, 0, 20), BackgroundTransparency = 1, Font = Enum.Font.GothamBold,
  Text = "-", TextColor3 = C.text, TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left}, frame)
local targetLbl = mk("TextLabel", {Position = UDim2.fromOffset(12, 50), Size = UDim2.new(1, -24, 0, 18), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium,
  Text = "-", TextColor3 = C.dim, TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left}, frame)

local tabBar = mk("Frame", {Position = UDim2.fromOffset(8, 74), Size = UDim2.new(1, -16, 0, 26), BackgroundTransparency = 1}, frame)
mk("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, tabBar)
local pageArea = mk("Frame", {Position = UDim2.fromOffset(8, 104), Size = UDim2.new(1, -16, 1, -112), BackgroundTransparency = 1}, frame)

local pages, tabBtns, info = {}, {}, {}
local function showTab(name)
  for n, p in pairs(pages) do p.Visible = (n == name) end
  for n, b in pairs(tabBtns) do b.BackgroundColor3 = (n == name) and C.accent or C.panel b.TextColor3 = (n == name) and C.dark or C.text end
end
local tabOrder = 0
local function newPage(name)
  tabOrder += 1
  local b = mk("TextButton", {Size = UDim2.fromOffset(76, 26), LayoutOrder = tabOrder, BackgroundColor3 = C.panel, Font = Enum.Font.GothamBold,
    Text = name, TextColor3 = C.text, TextSize = 11}, tabBar)
  mk("UICorner", {CornerRadius = UDim.new(0, 6)}, b)
  local p = mk("ScrollingFrame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
    CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false}, pageArea)
  mk("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, p)
  pages[name], tabBtns[name] = p, b
  track(b.MouseButton1Click:Connect(function() showTab(name) end))
  return p
end

local order = 0
local function row(page, h)
  order += 1
  local f = mk("Frame", {Size = UDim2.new(1, -6, 0, h or 26), BackgroundColor3 = C.row, BorderSizePixel = 0, LayoutOrder = order}, page)
  mk("UICorner", {CornerRadius = UDim.new(0, 6)}, f)
  return f
end
local function rowLabel(f, text, rightW)
  return mk("TextLabel", {Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -(rightW or 80) - 14, 1, 0), BackgroundTransparency = 1,
    Font = Enum.Font.GothamMedium, Text = text, TextColor3 = C.text, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd}, f)
end
local function pill(f, text, w)
  local b = mk("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(w or 70, 20),
    BackgroundColor3 = C.panel, Font = Enum.Font.GothamBold, Text = text, TextColor3 = C.text, TextSize = 11}, f)
  mk("UICorner", {CornerRadius = UDim.new(1, 0)}, b)
  return b
end

local function addInfo(page, name)
  local f = row(page)
  rowLabel(f, name, 230)
  info[name] = mk("TextLabel", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0), Size = UDim2.fromOffset(230, 26), BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold, Text = "-", TextColor3 = C.accent, TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd,
    TextXAlignment = Enum.TextXAlignment.Right}, f)
end
local function addToggle(page, text, key, cb)
  local f = row(page)
  rowLabel(f, text, 56)
  local b = pill(f, "", 56)
  local function paint()
    b.Text = CFG[key] and "ON" or "OFF"
    b.BackgroundColor3 = CFG[key] and C.on or C.off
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
local function addCycle(page, text, key, getOpts)
  local f = row(page)
  rowLabel(f, text, 150)
  local b = pill(f, tostring(CFG[key]), 150)
  track(b.MouseButton1Click:Connect(function()
    local opts = getOpts()
    local idx = table.find(opts, CFG[key]) or 0
    CFG[key] = opts[(idx % #opts) + 1]
    b.Text = tostring(CFG[key])
    saveCfg()
  end))
end
local function addStepper(page, text, key, lo, hi, step)
  local f = row(page)
  rowLabel(f, text, 120)
  local plus = mk("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(22, 20),
    BackgroundColor3 = C.panel, Font = Enum.Font.GothamBold, Text = "+", TextColor3 = C.text, TextSize = 13}, f)
  local val = mk("TextLabel", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -30, 0.5, 0), Size = UDim2.fromOffset(52, 20),
    BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = tostring(CFG[key]), TextColor3 = C.accent, TextSize = 12}, f)
  local minus = mk("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -84, 0.5, 0), Size = UDim2.fromOffset(22, 20),
    BackgroundColor3 = C.panel, Font = Enum.Font.GothamBold, Text = "-", TextColor3 = C.text, TextSize = 13}, f)
  mk("UICorner", {CornerRadius = UDim.new(0, 5)}, plus)
  mk("UICorner", {CornerRadius = UDim.new(0, 5)}, minus)
  local function bump(d)
    local v = math.clamp(math.floor((CFG[key] + d) / step + 0.5) * step, lo, hi)
    CFG[key] = tonumber(string.format("%.3f", v))
    val.Text = tostring(CFG[key])
    saveCfg()
  end
  track(plus.MouseButton1Click:Connect(function() bump(step) end))
  track(minus.MouseButton1Click:Connect(function() bump(-step) end))
end
local function addButton(page, text, cb)
  local f = row(page)
  local b = mk("TextButton", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, Text = text,
    TextColor3 = C.accent, TextSize = 12}, f)
  track(b.MouseButton1Click:Connect(function() task.spawn(cb) end))
end

-- Paginas
local pFarm = newPage("Farm")
for _, n in ipairs({"Status", "Quest", "Alvo", "Level", "Kills", "Tempo"}) do addInfo(pFarm, n) end
addToggle(pFarm, "Auto Level", "AutoLevel")
addCycle(pFarm, "Arma", "Weapon", function() return {"Melee", "Sword"} end)
addStepper(pFarm, "Altura sobre o mob", "FarmHeight", 5, 40, 1)
addStepper(pFarm, "Velocidade de voo", "Speed", 100, 400, 25)
addStepper(pFarm, "Alcance do ataque", "AttackRange", 20, 120, 5)
addStepper(pFarm, "Delay do ataque (s)", "AttackDelay", 0.02, 0.3, 0.01)

local pHunt = newPage("Cacar")
addInfo(pHunt, "Elite (progresso)")
addInfo(pHunt, "Frutas pegas")
addInfo(pHunt, "Baus")
addToggle(pHunt, "Elite Hunter (Deandre/Urban/Diablo)", "AutoElite")
addToggle(pHunt, "Boss selecionado", "AutoBoss")
addCycle(pHunt, "Boss", "BossName", function()
  return {"-", "Awakened Ice Admiral", "Tide Keeper", "Deandre", "Urban", "Diablo", "Soul Reaper", "Cake Prince", "Don Swan"}
end)
addToggle(pHunt, "Cake Prince (Mar 3)", "AutoCake")
addToggle(pHunt, "Pegar frutas no chao", "AutoFruit")
addToggle(pHunt, "Coletar baus", "AutoChest")

local pExtra = newPage("Extras")
addInfo(pExtra, "Bones")
addToggle(pExtra, "Auto Buso Haki", "AutoBuso")
addToggle(pExtra, "Auto pontos de status", "AutoStats")
addCycle(pExtra, "Status alvo", "StatName", statNames)
addToggle(pExtra, "Guardar frutas no inventario", "AutoStore")
addToggle(pExtra, "Rolar Bones (>=50)", "AutoBones")
addStepper(pExtra, "Fugir se vida < (%)", "EscapeHP", 0, 80, 5)
addToggle(pExtra, "Anti AFK", "AntiAFK")
addToggle(pExtra, "FPS boost", "FPSBoost", applyFps)
addToggle(pExtra, "Tela branca (render off)", "WhiteScreen", applyWhite)

local pWorld = newPage("Mundo")
addInfo(pWorld, "Mar atual")
addInfo(pWorld, "Jogadores")
addButton(pWorld, "Viajar: Mar 1 (Main)", function() travel(1) end)
addButton(pWorld, "Viajar: Mar 2 (Dressrosa)", function() travel(2) end)
addButton(pWorld, "Viajar: Mar 3 (Zou)", function() travel(3) end)
addStepper(pWorld, "Hop: max jogadores", "HopMaxPlayers", 1, 12, 1)
addButton(pWorld, "Trocar de servidor (hop)", serverHop)
addButton(pWorld, "Reentrar no servidor", function() pcall(function() TeleportService:Teleport(game.PlaceId, LP) end) end)

local pLog = newPage("Log")
local logRow = row(pLog, 250)
local logLbl = mk("TextLabel", {Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -16, 1, -8), BackgroundTransparency = 1, Font = Enum.Font.Code,
  Text = "", TextColor3 = C.text, TextSize = 11, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top}, logRow)

showTab("Farm")

local minimized = false
track(miniBtn.MouseButton1Click:Connect(function()
  minimized = not minimized
  miniBtn.Text = minimized and "+" or "-"
  frame.Size = UDim2.fromOffset(410, minimized and MINI_H or FULL_H)
  tabBar.Visible, pageArea.Visible = not minimized, not minimized
end))
local function fmtTime(s) return string.format("%02d:%02d:%02d", s // 3600, (s % 3600) // 60, s % 60) end
local function setMaster(v)
  S.Enabled = v
  masterBtn.Text = v and "ON" or "OFF"
  masterBtn.BackgroundColor3 = v and C.on or C.off
  if not v then clearBV() end
end
track(masterBtn.MouseButton1Click:Connect(function() setMaster(not S.Enabled) end))
track(UIS.InputBegan:Connect(function(i, gp)
  if not gp and i.KeyCode == Enum.KeyCode.RightControl then frame.Visible = not frame.Visible end
end))

local function refreshHud()
  statusLbl.Text = S.Enabled and S.Status or "Pausado"
  statusLbl.TextColor3 = S.Enabled and C.text or C.off
  targetLbl.Text = "Alvo: " .. S.Target .. "   |   Kills: " .. S.Kills .. "   |   Lv " .. level()
  local set = function(k, v) if info[k] then info[k].Text = tostring(v) end end
  set("Status", S.Enabled and S.Status or "Pausado")
  set("Quest", S.Quest)
  set("Alvo", S.Target)
  set("Level", level())
  set("Kills", S.Kills)
  set("Tempo", fmtTime(os.time() - S.Start))
  set("Elite (progresso)", S.Elite)
  set("Frutas pegas", S.Fruits)
  set("Baus", S.Chests)
  set("Bones", S.Bones)
  set("Mar atual", sea)
  set("Jogadores", #Players:GetPlayers())
  logLbl.Text = table.concat(logs, "\n")
end
task.spawn(function() while S.Running do pcall(refreshHud) task.wait(0.5) end end)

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
