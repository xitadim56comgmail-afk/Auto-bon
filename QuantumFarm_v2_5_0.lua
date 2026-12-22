local env = (type(getgenv) == "function" and getgenv()) or _G
if type(env.__QFarmCleanup) == "function" then pcall(env.__QFarmCleanup) end

repeat task.wait() until game:IsLoaded() and game.Players.LocalPlayer
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local LP = Players.LocalPlayer
repeat task.wait() until LP:FindFirstChild("PlayerGui") and LP:FindFirstChild("Data")

local VERSION = "2.5.0"

local CFG = {
  Team = "Pirates",
  FarmHeight = 15,
  Speed = 300,
  AttackRange = 60,
  AttackDelay = 0.05,
  Weapon = "Melee",
  MaxLevel = 2800,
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
  AutoGodhuman = true,
  AutoCDK = true,
  AutoSoulGuitar = true,
  AutoTushita = true,
  AutoYama = true,
  AutoMastery = true,
  SwordMastery = 350,
  EscapeHP = 30,
  AntiAFK = true,
  FPSBoost = false,
  WhiteScreen = false,
}

local S = {
  Running = true, Enabled = true, Escaping = false,
  Status = "Iniciando...", Quest = "-", Target = "-",
  Kills = 0, Chests = 0, Fruits = 0, Elite = "-", Bones = "-",
  Start = os.time(),
}

local ModState = {
  LEVEL = {"OFF", ""}, GODHUMAN = {"OFF", ""}, CDK = {"OFF", ""},
  SGT = {"OFF", ""}, BOSS = {"OFF", ""}, ITENS = {"OFF", ""}, TY = {"OFF", ""},
}
local function setMod(key, state, text)
  ModState[key] = {state, text or ""}
end

local conns = {}
local function track(c) table.insert(conns, c) return c end

local logs = {}
local function log(msg)
  table.insert(logs, os.date("%H:%M:%S") .. "  " .. tostring(msg))
  if #logs > 14 then table.remove(logs, 1) end
end

local function char() return LP.Character end
local function hrp() local c = char(); return c and c:FindFirstChild("HumanoidRootPart") end
local function hum() local c = char(); return c and c:FindFirstChildOfClass("Humanoid") end
local function alive() local h = hum(); return h and h.Health > 0 and hrp() ~= nil end
local function running() return S.Running and S.Enabled and alive() end

local function dataVal(name)
  local d = LP:FindFirstChild("Data")
  local v = d and d:FindFirstChild(name)
  return (v and v:IsA("ValueBase") and tonumber(v.Value)) or 0
end
local function level() return dataVal("Level") end

local function mk(class, props, parent)
  local o = Instance.new(class)
  for k, v in pairs(props) do o[k] = v end
  o.Parent = parent
  return o
end

local CommF = RS:WaitForChild("Remotes"):WaitForChild("CommF_")
local function rcall(...)
  local ok, res = pcall(CommF.InvokeServer, CommF, ...)
  if ok then return res end
  return nil
end

local seaPlaces = {[2753915549] = 1, [85211729168715] = 1, [4442272183] = 2, [79091703265657] = 2, [7449423635] = 3, [100117331123089] = 3}
local sea = seaPlaces[game.PlaceId] or 1
local SeaIndexes = {"Main", "Dressrosa", "Zou"}

if not LP.Team then
  S.Status = "Escolhendo time"
  rcall("SetTeam", CFG.Team)
  local t0 = os.clock()
  while not LP.Team and os.clock() - t0 < 8 do task.wait(0.2) end
end

local Inv = {at = -999, ok = false, weapons = {}, items = {}, owned = {}}

local Repl = {watch = {"Tushita", "Yama", "Cursed Dual Katana"}}
do
  local okR, svc = pcall(function() return require(RS.ItemReplicationService) end)
  local okI, ids = pcall(function() return require(RS.Economy.ItemId) end)
  Repl.svc = okR and svc or nil
  Repl.ids = okI and ids or nil
end

function Repl.item(name)
  if not (Repl.svc and Repl.ids) then return 0, false end
  local ok, mas, owned = pcall(function()
    local id = Repl.ids.getId(name, "NonFruitItem"):unwrap()
    if not id then return 0, false end
    return tonumber(Repl.svc:ReadItem(Repl.svc.KEYS.MASTERY, id)) or 0,
      Repl.svc:ReadItem(Repl.svc.KEYS.IS_OWNED, id) == true
  end)
  if not ok then return 0, false end
  return mas or 0, owned == true
end

local function invRefresh(force)
  if not force and os.clock() - Inv.at < 8 then return end
  Inv.at = os.clock()
  local weapons, items, owned = {}, {}, {}

  local resW = rcall("getInventoryWeapons")
  if type(resW) == "table" then
    for _, w in ipairs(resW) do
      if type(w) == "table" and type(w.Name) == "string" then
        owned[w.Name] = true
        weapons[w.Name] = math.max(weapons[w.Name] or 0, tonumber(w.Mastery) or 0)
      end
    end
  end

  local resI = rcall("getInventory")
  if type(resI) == "table" then
    for _, it in ipairs(resI) do
      if type(it) == "table" and type(it.Name) == "string" then
        owned[it.Name] = true
        items[it.Name] = math.max(items[it.Name] or 0, tonumber(it.Count) or 1)
        local mas = tonumber(it.Mastery)
        if mas then weapons[it.Name] = math.max(weapons[it.Name] or 0, mas) end
      end
    end
  end

  local function scanTools(container)
    if not container then return end
    for _, t in ipairs(container:GetChildren()) do
      if t:IsA("Tool") then
        owned[t.Name] = true
        local lv = t:FindFirstChild("Level")
        if lv and lv:IsA("ValueBase") then
          weapons[t.Name] = math.max(weapons[t.Name] or 0, tonumber(lv.Value) or 0)
        end
      end
    end
  end
  scanTools(LP:FindFirstChild("Backpack"))
  scanTools(LP.Character)

  local replOk = false
  for _, name in ipairs(Repl.watch) do
    local mas, isOwned = Repl.item(name)
    if isOwned or mas > 0 then
      replOk = true
      owned[name] = true
      weapons[name] = math.max(weapons[name] or 0, mas)
    end
  end

  Inv.weapons, Inv.items, Inv.owned = weapons, items, owned
  Inv.ok = (type(resW) == "table") or (type(resI) == "table") or replOk
end

local function hasItem(name) return Inv.owned[name] == true end
local function mastery(name) return tonumber(Inv.weapons[name]) or 0 end
local function count(name) return tonumber(Inv.items[name]) or 0 end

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
      if not r then break end
      local delta = cf.Position - r.Position
      local dist = delta.Magnitude
      if dist < 4 then r.CFrame = cf return true end
      local dt = RunService.Heartbeat:Wait()
      local step = math.min(dist, CFG.Speed * math.min(dt, 0.07))
      local np = r.Position + delta.Unit * step
      if (np - cf.Position).Magnitude < 0.01 then r.CFrame = CFrame.new(np) else r.CFrame = CFrame.new(np, cf.Position) end
    end
  end
  return false
end

local function equipWeapon()
  local h, c = hum(), char()
  if not h or not c then return end
  local t = c:FindFirstChildOfClass("Tool")
  local forced = S.ForceSword
  if forced then
    if t and t.Name == forced then return end
    local bp = LP:FindFirstChild("Backpack")
    local sw = bp and bp:FindFirstChild(forced)
    if sw and sw:IsA("Tool") then h:EquipTool(sw) return end
    if os.clock() - (S.ForceLoadAt or -999) > 3 then
      S.ForceLoadAt = os.clock()
      rcall("LoadItem", forced)
      task.wait(0.15)
      sw = bp and bp:FindFirstChild(forced)
      if sw and sw:IsA("Tool") then h:EquipTool(sw) return end
    end
  end
  if t and t.ToolTip == CFG.Weapon then return end
  for _, tool in ipairs(LP.Backpack:GetChildren()) do
    if tool:IsA("Tool") and tool.ToolTip == CFG.Weapon then h:EquipTool(tool) return end
  end
end

local function click(cd)
  if cd and type(fireclickdetector) == "function" then pcall(fireclickdetector, cd) end
end

local function touch(part)
  local r = hrp()
  if r and part and type(firetouchinterest) == "function" then
    pcall(function() firetouchinterest(r, part, 0) task.wait() firetouchinterest(r, part, 1) end)
  end
end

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
      if not r then break end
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

local function nearestAny(names)
  local enemies, r = workspace:FindFirstChild("Enemies"), hrp()
  if not (enemies and r) then return nil end
  local best, bd
  for _, m in ipairs(enemies:GetChildren()) do
    local h, root = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
    if table.find(names, m.Name) and h and root and h.Health > 0 then
      local d = (root.Position - r.Position).Magnitude
      if not bd or d < bd then best, bd = m, d end
    end
  end
  return best
end

local function questActive()
  local main = LP.PlayerGui:FindFirstChild("Main")
  local q = main and main:FindFirstChild("Quest")
  return q and q.Visible
end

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
  for name, n in pairs(stage.Task or {}) do if n ~= 1 then mob = name break end end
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

local function findNPC(name)
  local folder = workspace:FindFirstChild("NPCs")
  local npc = folder and folder:FindFirstChild(name)
  if not npc then
    local rsf = RS:FindFirstChild("NPCs")
    npc = rsf and rsf:FindFirstChild(name)
  end
  return npc
end

local function cframeOf(obj)
  if obj:IsA("BasePart") then return obj.CFrame end
  if obj:IsA("Model") then return obj:GetPivot() end
end

local lastTravelAt = 0
local function travel(i)
  if i == sea then return end
  log("Viajando para o Mar " .. i)
  rcall("Travel" .. SeaIndexes[i])
end

local function travelThrottled(i)
  if os.clock() - lastTravelAt < 30 then task.wait(1) return false end
  lastTravelAt = os.clock()
  S.Status = "Viajando para o Mar " .. i
  travel(i)
  task.wait(5)
  return true
end

local function autoSeaTravel(lv)
  if not CFG.AutoSea then return false end
  local target
  if lv >= 1500 and sea == 2 then target = 3
  elseif lv >= 700 and sea == 1 then target = 2 end
  if not target then return false end
  return travelThrottled(target)
end

local dropSkip = {}
local function collectNamed(name)
  for _, v in ipairs(workspace:GetChildren()) do
    if v.Name == name and not dropSkip[v] then
      local handle = v:FindFirstChild("Handle") or v:FindFirstChildWhichIsA("BasePart", true)
      if handle then
        dropSkip[v] = true
        if goTo(handle.CFrame + Vector3.new(0, 2, 0), function() return not v.Parent end) then
          touch(handle)
          task.wait(0.3)
        end
        return true
      end
    end
  end
  return false
end

local function levelStep(farmOnly)
  if not farmOnly then
    if not CFG.AutoLevel then setMod("LEVEL", "OFF", "") return false end
    if level() >= CFG.MaxLevel then
      setMod("LEVEL", "OK", "Lv " .. level() .. " (max)")
      return false
    end
  end
  local lv = level()
  local id, idx, stage, mob = pickQuest(lv)
  if not id then
    setMod("LEVEL", "AGUARDA", "sem quest p/ level/mar")
    if autoSeaTravel(lv) then return true end
    S.Status = "Sem quest p/ level/mar" S.Quest = "-" S.Target = "-" task.wait(2) return true
  end
  S.Quest = tostring(stage.Name or id) .. " (Lv " .. tostring(stage.LevelReq) .. ")"
  if not farmOnly then setMod("LEVEL", "ATIVO", "Lv " .. lv .. " / " .. CFG.MaxLevel) end

  if not questActive() then
    local cf = npcCFrame(stage)
    if not cf then S.Status = "NPC da quest nao encontrado" task.wait(2) return true end
    S.Status = "Indo pegar quest"
    if not goTo(cf + Vector3.new(0, 5, 3)) then return true end
    S.Status = "Pegando quest"
    rcall("StartQuest", id, idx)
    task.wait(0.8)
    if not questActive() then S.Status = "Quest nao aceita, tentando de novo" task.wait(1) end
    return true
  end

  S.Target = mob
  local m = nearestAny({mob})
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
    setMod("BOSS", "ATIVO", "Elite " .. m.Name)
    S.Status = "Elite: " .. m.Name
    if killModel(m, m.Name, 150) then S.Kills += 1 log("Elite morto: " .. m.Name) end
    return true
  end
  if os.time() - lastElite >= 180 then
    lastElite = os.time()
    S.Status = "Pedindo Elite Hunter"
    local res = rcall("EliteHunter")
    log("EliteHunter -> " .. tostring(res or "erro"))
    local t0 = os.clock()
    while os.clock() - t0 < 8 and running() and not findEnemy(ELITES) do task.wait(0.5) end
    return true
  end
  setMod("BOSS", "AGUARDA", "proximo Elite em " .. tostring(math.max(0, 180 - (os.time() - lastElite))) .. "s")
  return false
end

local BOSS_LIST = {"Awakened Ice Admiral", "Tide Keeper", "Soul Reaper", "Don Swan"}
local function bossStep()
  if not CFG.AutoBoss then return false end
  local m = findEnemy(BOSS_LIST)
  if not m then return false end

  if m.Name == "Soul Reaper" and CFG.AutoCDK and not hasItem("Cursed Dual Katana") then return false end
  setMod("BOSS", "ATIVO", "Boss " .. m.Name)
  S.Status = "Boss: " .. m.Name
  if killModel(m, m.Name, 200) then S.Kills += 1 log("Boss morto: " .. m.Name) end
  return true
end

local lastCake = 0
local function cakeStep()
  if not CFG.AutoCake or sea ~= 3 then return false end
  local m = findEnemy({"Cake Prince"})
  if m then
    setMod("BOSS", "ATIVO", "Cake Prince")
    S.Status = "Cake Prince"
    if killModel(m, "Cake Prince", 200) then S.Kills += 1 log("Cake Prince morto") end
    return true
  end
  if os.time() - lastCake >= 20 then
    lastCake = os.time()
    local res = rcall("CakePrinceSpawner")
    log("CakePrinceSpawner -> " .. tostring(res or "erro"))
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

local function fruitStep()
  if not CFG.AutoFruit then return false end
  local v, handle = findDroppedFruit()
  if not v then return false end
  setMod("ITENS", "ATIVO", "Fruta " .. v.Name)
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
  setMod("ITENS", "ATIVO", "Bau " .. obj.Name)
  S.Status = "Coletando bau"
  S.Target = obj.Name
  chestSkip[obj] = true
  local t0 = os.clock()
  while running() and root.Parent and os.clock() - t0 < 12 do
    if not S.Escaping then
      local r = hrp()
      if not r then break end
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

local godhumanStep, toolOf
do

local GODHUMAN_REQ = {"Superhuman", "Death Step", "Sharkman Karate", "Electric Claw", "Dragon Talon"}

local GODHUMAN_MATS = {
  {"Fish Tail", 20, 3, {"Fishman Raider", "Fishman Captain"}, {"DeepForestIsland3", 1, 1775, "Turtle Adventure Quest Giver"}},
  {"Dragon Scale", 10, 3, {"Dragon Crew Warrior", "Dragon Crew Archer"}, {"DragonCrewQuest", 1, 1575, "Dragon Crew Quest Giver"}},
  {"Magma Ore", 20, 2, {"Magma Ninja"}, {"FireSideQuest", 1, 1175, "Fire Quest Giver"}},
  {"Mystic Droplet", 10, 2, {"Sea Soldier", "Water Fighter"}, {"ForgottenQuest", 2, 1450, "Forgotten Quest Giver"}},
}

local matQuestAt = {}

local function matsReady()
  for _, m in ipairs(GODHUMAN_MATS) do
    if count(m[1]) < m[2] then return false end
  end
  return true
end

local function matFarmStep()
  for _, m in ipairs(GODHUMAN_MATS) do
    local name, need, seaReq, mobs, q = m[1], m[2], m[3], m[4], m[5]
    if count(name) < need then
      if level() < q[3] then
        setMod("GODHUMAN", "FALTA", name .. ": precisa Lv " .. q[3])
        return false
      end
      if sea ~= seaReq then
        setMod("GODHUMAN", "ATIVO", "Indo ao Mar " .. seaReq .. " (" .. name .. ")")
        return travelThrottled(seaReq)
      end
      local npc = findNPC(q[4])
      if not npc then
        setMod("GODHUMAN", "FALTA", "NPC " .. q[4] .. " nao encontrado")
        return false
      end
      local cf = cframeOf(npc)
      if not cf then return false end
      local r = hrp()
      if r and (r.Position - cf.Position).Magnitude > 60 then
        setMod("GODHUMAN", "ATIVO", "Indo pegar quest de " .. name)
        goTo(cf + Vector3.new(0, 5, 3))
        return true
      end
      if not questActive() and os.clock() - (matQuestAt[name] or 0) > 8 then
        matQuestAt[name] = os.clock()
        rcall("StartQuest", q[1], q[2])
        task.wait(0.8)
        return true
      end
      local target = nearestAny(mobs)
      if not target then
        setMod("GODHUMAN", "ATIVO", "Aguardando " .. table.concat(mobs, " / ") .. " spawnar")
        task.wait(0.5)
        return true
      end
      setMod("GODHUMAN", "ATIVO", "Farm " .. name .. " " .. count(name) .. "/" .. need)
      S.Target = target.Name
      killModel(target, target.Name, 30, function()
        invRefresh(false)
        return count(name) < need
      end)
      collectNamed(name)
      return true
    end
  end
  return false
end

function godhumanStep()
  if not CFG.AutoGodhuman then setMod("GODHUMAN", "OFF", "") return false end
  invRefresh(false)
  if hasItem("Godhuman") then
    setMod("GODHUMAN", "OK", "Godhuman obtida")
    return false
  end

  local missing = {}
  for _, n in ipairs(GODHUMAN_REQ) do
    if mastery(n) < 400 then table.insert(missing, n .. " " .. mastery(n) .. "/400") end
  end
  if #missing > 0 then
    setMod("GODHUMAN", "FALTA", "Maestria: " .. table.concat(missing, ", "))
    return false
  end

  if not matsReady() then return matFarmStep() end

  if sea ~= 3 then
    setMod("GODHUMAN", "ATIVO", "Indo ao Mar 3 (compra)")
    return travelThrottled(3)
  end

  local beli, frags = dataVal("Beli"), dataVal("Fragments")
  if frags < 5000 or beli < 5000000 then
    setMod("GODHUMAN", "FALTA", "Fragmentos " .. frags .. "/5000 Beli " .. beli .. "/5000000")
    return false
  end

  setMod("GODHUMAN", "ATIVO", "Comprando Godhuman")
  local res = rcall("BuyGodhuman")
  if res == 2 or res == "2" then res = rcall("BuyGodhuman", true) end
  log("BuyGodhuman -> " .. tostring(res))
  invRefresh(true)
  return true
end

function toolOf(name)
  local bp = LP:FindFirstChild("Backpack")
  local c = char()
  return (bp and bp:FindFirstChild(name)) or (c and c:FindFirstChild(name)) or nil
end

end

local sgtSwamp, sgtGravestones, sgtGhost, sgtTrophies, sgtPipes
do

local SWAMP_CENTER = CFrame.new(-10139.5380859375, 139.62667846679688, 5954.1865234375)
local GHOST_CF = CFrame.new(-9755, 271, 6291)
local TROPHY_READ_CF = CFrame.new(-9730, 200, 6190)
local TABLET_CF = CFrame.new(-9530.0126953125, 6.104853630065918, 6054.83349609375)
local PIPE_CF = CFrame.new(-9553, 6, 6190)
local GRAVE_CF = CFrame.new(-8762, 142, 6035)
local CASTLE_ENTRY_CF = CFrame.new(-9515, 142, 5535)
local Trophy = {Segment1 = "Trophy1", Segment3 = "Trophy2", Segment4 = "Trophy3", Segment7 = "Trophy4", Segment10 = "Trophy5"}
local BlankTablets = {"Segment6", "Segment2", "Segment8", "Segment9", "Segment5"}
local PipeColors = {Part1 = "Really black", Part2 = "Really black", Part3 = "Dusty Rose", Part4 = "Storm blue", Part5 = "Really black", Part6 = "Parsley green", Part7 = "Really black", Part8 = "Dusty Rose", Part9 = "Really black", Part10 = "Storm blue"}
local PlacardSide = {Placard1 = "Right", Placard2 = "Right", Placard3 = "Left", Placard4 = "Right", Placard5 = "Left", Placard6 = "Left", Placard7 = "Left"}
local sgtTrophyDeg = nil
local lastSgtTravel = 0

local function getCastle()
  local map = workspace:FindFirstChild("Map")
  return map and map:FindFirstChild("Haunted Castle")
end

function sgtSwamp()
  local zombies = {}
  local enemies = workspace:FindFirstChild("Enemies")
  if enemies then
    for _, z in ipairs(enemies:GetChildren()) do
      local h, root = z:FindFirstChildOfClass("Humanoid"), z:FindFirstChild("HumanoidRootPart")
      if z.Name == "Living Zombie" and h and root and h.Health > 0 then table.insert(zombies, z) end
    end
  end
  if #zombies < 6 then
    setMod("SGT", "ATIVO", "Swamp: esperando 6 zumbis (" .. #zombies .. "/6)")
    pcall(function() hum():UnequipTools() end)
    goTo(SWAMP_CENTER + Vector3.new(0, 70, 0))
    return true
  end
  setMod("SGT", "ATIVO", "Swamp: limpando 6 zumbis juntos")
  local t0 = os.clock()
  while running() and os.clock() - t0 < 60 do
    local left = {}
    local e2 = workspace:FindFirstChild("Enemies")
    for _, z in ipairs(e2 and e2:GetChildren() or {}) do
      local h, root = z:FindFirstChildOfClass("Humanoid"), z:FindFirstChild("HumanoidRootPart")
      if z.Name == "Living Zombie" and h and root and h.Health > 0 then table.insert(left, root) end
    end
    if #left == 0 then break end
    local r = hrp()
    if r and (r.Position - SWAMP_CENTER.Position).Magnitude > 30 then
      goTo(SWAMP_CENTER + Vector3.new(0, CFG.FarmHeight, 0))
    end
    ensureBV()
    for _, root in ipairs(left) do pcall(function() root.CFrame = SWAMP_CENTER end) end
    equipWeapon()
    attackOnce()
    task.wait(CFG.AttackDelay)
    local chk = rcall("GuitarPuzzleProgress", "Check")
    if type(chk) == "table" and chk.Swamp then break end
  end
  return true
end

function sgtGravestones()
  local castle = getCastle()
  if not castle then
    setMod("SGT", "AGUARDA", "Haunted Castle nao carregado")
    goTo(CASTLE_ENTRY_CF)
    return true
  end
  setMod("SGT", "ATIVO", "Gravestones: clicando placas")
  goTo(GRAVE_CF)
  for name, side in pairs(PlacardSide) do
    local pl = castle:FindFirstChild(name)
    local part = pl and pl:FindFirstChild(side)
    local cd = part and part:FindFirstChildOfClass("ClickDetector")
    if part and cd then
      local r = hrp()
      if r and (r.Position - part.Position).Magnitude > 15 then
        goTo(part.CFrame + Vector3.new(0, 4, 0))
      end
      click(cd)
      task.wait(0.15)
    end
  end
  rcall("GuitarPuzzleProgress", "Gravestones")
  return true
end

function sgtGhost()
  setMod("SGT", "ATIVO", "Ghost: falando com o fantasma")
  local t0 = os.clock()
  goTo(GHOST_CF, function() return os.clock() - t0 > 15 end)
  rcall("GuitarPuzzleProgress", "Ghost")
  return true
end

function sgtTrophies()
  local castle = getCastle()
  if not castle then goTo(CASTLE_ENTRY_CF) return true end
  local tablet = castle:FindFirstChild("Tablet")
  local trophyFolder = castle:FindFirstChild("Trophies")
  local quest = trophyFolder and trophyFolder:FindFirstChild("Quest")

  if type(sgtTrophyDeg) ~= "table" then
    local collected, found = {}, 0
    if quest then
      for seg, trName in pairs(Trophy) do
        local obj = quest:FindFirstChild(trName)
        local handle = obj and obj:FindFirstChild("Handle")
        if handle then
          collected[seg] = (math.abs(handle.CFrame.RightVector.X) > 0.7) and 90 or 180
          found += 1
        end
      end
    end
    if found < 5 then
      setMod("SGT", "ATIVO", "Trophies: lendo de cima")
      goTo(TROPHY_READ_CF)
      return true
    end
    sgtTrophyDeg = collected
  end

  local r = hrp()
  if r and (r.Position - TABLET_CF.Position).Magnitude > 25 then
    setMod("SGT", "ATIVO", "Trophies: indo ao tablet")
    goTo(TABLET_CF)
    return true
  end
  if not tablet then return false end

  setMod("SGT", "ATIVO", "Trophies: alinhando tablet")
  for _, segName in ipairs(BlankTablets) do
    local seg = tablet:FindFirstChild(segName)
    if seg and seg:FindFirstChild("Line") and seg:FindFirstChild("ClickDetector") then
      local tries = 0
      while math.abs(seg.Line.Rotation.Z) >= 5 and tries < 12 do
        tries += 1
        click(seg.ClickDetector)
        task.wait(0.15)
      end
    end
  end
  for segName, targetDeg in pairs(sgtTrophyDeg) do
    local seg = tablet:FindFirstChild(segName)
    if seg and seg:FindFirstChild("Line") and seg:FindFirstChild("ClickDetector") then
      local tries = 0
      while math.abs(math.abs(seg.Line.Rotation.Z) - targetDeg) >= 5 and tries < 12 do
        tries += 1
        click(seg.ClickDetector)
        task.wait(0.15)
      end
    end
  end
  rcall("GuitarPuzzleProgress", "Trophies")
  sgtTrophyDeg = nil
  return true
end

function sgtPipes()
  local castle = getCastle()
  if not castle then goTo(CASTLE_ENTRY_CF) return true end
  local r = hrp()
  if r and (r.Position - PIPE_CF.Position).Magnitude > 45 then
    setMod("SGT", "ATIVO", "Pipes: indo ao laboratorio")
    goTo(PIPE_CF)
    return true
  end
  setMod("SGT", "ATIVO", "Pipes: alinhando cores")
  local lab = castle:FindFirstChild("Lab Puzzle")
  local floor = lab and lab:FindFirstChild("ColorFloor")
  local model = floor and floor:FindFirstChild("Model")
  for k, want in pairs(PipeColors) do
    local part = model and model:FindFirstChild(k)
    local tries = 0
    while part and part.BrickColor.Name ~= want and tries < 15 do
      tries += 1
      click(part:FindFirstChildOfClass("ClickDetector"))
      task.wait(0.15)
    end
  end
  rcall("GuitarPuzzleProgress", "Pipes")
  rcall("soulGuitarBuy")
  invRefresh(true)
  return true
end

end

local applyFps, applyWhite
do
local function passiveTick(n)
  if CFG.AutoBuso and n % 3 == 0 and not LP:HasTag("Buso") and alive() then
    rcall("Buso")
  end
  if CFG.AutoStats and n % 5 == 0 then
    local pts = LP.Data:FindFirstChild("Points")
    local num = pts and tonumber(pts.Value)
    if num and num > 0 and LP.Data.Stats:FindFirstChild(CFG.StatName) then
      rcall("AddPoint", CFG.StatName, num)
      log("+" .. num .. " pontos em " .. CFG.StatName)
    end
  end
  if CFG.AutoStore and n % 4 == 0 then
    for _, tool in ipairs(LP.Backpack:GetChildren()) do
      if tool:IsA("Tool") and string.find(tool.Name, "Fruit") then
        local orig = tool:GetAttribute("OriginalName")
        if orig then
          local res = rcall("StoreFruit", orig, tool)
          if res ~= nil then log("Fruta guardada: " .. tostring(orig)) end
        end
      end
    end
  end
  if CFG.AutoBones and n % 10 == 0 then
    local bones = rcall("Bones", "Check")
    local b = tonumber(bones)
    if b then S.Bones = tostring(b) end
  end
  if CFG.AutoBoss and n % 30 == 0 then
    local res = rcall("EliteHunter", "Progress")
    if res ~= nil then S.Elite = tostring(res) end
  end
end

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

task.spawn(function()
  while S.Running do
    pcall(invRefresh, true)
    task.wait(10)
  end
end)

track(LP.Idled:Connect(function()
  if not CFG.AntiAFK then return end
  pcall(function()
    local vu = game:GetService("VirtualUser")
    vu:CaptureController()
    vu:ClickButton2(Vector2.new())
  end)
end))

function applyFps(on)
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
function applyWhite(on)
  pcall(function() RunService:Set3dRenderingEnabled(not on) end)
end

end

local gui
do
local function buildHud()
  local ICON = {
    Target = "rbxassetid://10734977012", Shield = "rbxassetid://10734951847", Cpu = "rbxassetid://10709813383",
    Crown = "rbxassetid://10709818626", Coins = "rbxassetid://10709811110", Gem = "rbxassetid://10723396000",
    Swords = "rbxassetid://10734975692", ChevronDown = "rbxassetid://10709790948", Minus = "rbxassetid://10734896206",
  }
  local T = {
    Bg = Color3.fromRGB(16, 23, 36), BorderGlass = Color3.fromRGB(165, 195, 235),
    Gold = Color3.fromRGB(255, 219, 102), Mint = Color3.fromRGB(72, 235, 168),
    Amber = Color3.fromRGB(255, 204, 77), Purple = Color3.fromRGB(192, 148, 255),
    Cyan = Color3.fromRGB(102, 214, 255), Pure = Color3.fromRGB(248, 251, 255),
    Sub = Color3.fromRGB(220, 230, 244), Dim = Color3.fromRGB(156, 174, 198), Red = Color3.fromRGB(255, 102, 128),
    Title = Enum.Font.GothamBold, Body = Enum.Font.GothamMedium,
    Expand = TweenInfo.new(0.46, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
    Collapse = TweenInfo.new(0.36, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut),
    Bouncy = TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
    Quick = TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
  }
  local STATE_COLOR = {ATIVO = T.Mint, AGUARDA = T.Amber, OK = T.Cyan, OFF = T.Dim, FALTA = T.Red}

  local function new(class, props, kids)
    local o = Instance.new(class)
    for k, v in pairs(props) do
      if k ~= "Parent" then o[k] = v end
    end
    for _, kid in ipairs(kids or {}) do kid.Parent = o end
    o.Parent = props.Parent
    return o
  end

  local function corner(scale, offset)
    return new("UICorner", {CornerRadius = UDim.new(scale, offset)})
  end

  local playing = setmetatable({}, {__mode = "k"})
  local function tween(obj, goal, info)
    if playing[obj] then playing[obj]:Cancel() end
    local t = TweenService:Create(obj, info or T.Quick, goal)
    playing[obj] = t
    t:Play()
    return t
  end

  local function onComplete(tw, fn)
    task.spawn(function()
      if tw.Completed:Wait() == Enum.PlaybackState.Completed then fn() end
    end)
  end

  local function text(parent, props)
    local base = {Parent = parent, BackgroundTransparency = 1, Font = T.Body, TextColor3 = T.Pure, TextSize = 12,
      TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "", ZIndex = 53}
    for k, v in pairs(props) do base[k] = v end
    return new("TextLabel", base)
  end

  local function icon(parent, image, tint, pos, size)
    return new("ImageLabel", {Parent = parent, Position = pos, Size = UDim2.fromOffset(size, size),
      BackgroundTransparency = 1, Image = image, ImageColor3 = tint, ZIndex = 54})
  end

  local function esc(s)
    return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
  end

  local function containsAny(s, words)
    for _, w in ipairs(words) do
      if s:find(w, 1, true) then return true end
    end
    return false
  end

  local function statusColor(value)
    local s = tostring(value):lower()
    if containsAny(s, {"error", "erro", "loi", "fail", "danger"}) then return T.Red end
    if containsAny(s, {"raid", "boss", "mirage", "kitsune", "v4", "elite", "cake", "soul reaper"}) then return T.Purple end
    if containsAny(s, {"hop", "wait", "aguard", "server", "loading", "fugindo", "ocioso"}) then return T.Amber end
    return T.Mint
  end

  local function missionStrokeColor(value)
    local s = tostring(value):lower()
    if containsAny(s, {"error", "erro", "loi", "fail"}) then return T.Red end
    if containsAny(s, {"waiting", "aguard", "loading", "fugindo"}) then return T.Amber end
    return Color3.new(1, 1, 1)
  end

  local function fmtNum(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
  end

  local function dispTime(n)
    n = math.max(0, math.floor(tonumber(n) or 0))
    return string.format("%dday, %dhrs, %dmin, %dsec.", n // 86400, (n % 86400) // 3600, (n % 3600) // 60, n % 60)
  end

  local function glassStroke(target, thick, accent, topA, midA, botA, rot)
    local stroke = new("UIStroke", {Name = "Stroke", Parent = target, Color = Color3.new(1, 1, 1),
      Thickness = thick, Transparency = 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border})
    new("UIGradient", {Parent = stroke, Rotation = rot,
      Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
        ColorSequenceKeypoint.new(0.28, accent),
        ColorSequenceKeypoint.new(0.65, Color3.fromRGB(115, 140, 180)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(228, 240, 255)),
      }),
      Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, topA), NumberSequenceKeypoint.new(0.35, midA),
        NumberSequenceKeypoint.new(0.7, midA + 0.12), NumberSequenceKeypoint.new(1, botA),
      })})
    return stroke
  end

  local function specularRim(parent, z, p, padX)
    local rim = new("Frame", {Parent = parent, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0),
      Size = UDim2.new(1, -padX, 0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = z})
    new("UIGradient", {Parent = rim, Transparency = NumberSequence.new({
      NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, p), NumberSequenceKeypoint.new(0.5, p * 0.72),
      NumberSequenceKeypoint.new(0.75, p), NumberSequenceKeypoint.new(1, 1),
    })})
  end

  local function glassCard(parent, x, y, w, h, accent)
    local card = new("Frame", {Parent = parent, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
      BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.91, ClipsDescendants = true, ZIndex = 52},
      {corner(0, 14)})
    new("UIGradient", {Parent = card, Rotation = 90,
      Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
        ColorSequenceKeypoint.new(0.45, Color3.fromRGB(220, 236, 255)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(160, 185, 225)),
      }),
      Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(0.45, 0.46), NumberSequenceKeypoint.new(1, 0.72),
      })})
    glassStroke(card, 1.1, accent, 0.24, 0.66, 0.44, 45)
    specularRim(card, 54, 0.56, 20)
    return card
  end

  local function statCard(parent, x, tint, image, title)
    local card = glassCard(parent, x, 250, 190, 72, tint)
    new("Frame", {Parent = card, Position = UDim2.fromOffset(10, 8), Size = UDim2.fromOffset(20, 20),
      BackgroundColor3 = tint, BackgroundTransparency = 0.83, BorderSizePixel = 0, ZIndex = 53}, {corner(0, 6)})
    icon(card, image, tint, UDim2.fromOffset(14, 12), 12)
    text(card, {Position = UDim2.fromOffset(35, 10), Size = UDim2.new(1, -44, 0, 15), Font = T.Title,
      Text = title, TextColor3 = tint, TextSize = 10})
    return text(card, {Position = UDim2.fromOffset(12, 32), Size = UDim2.new(1, -24, 0, 32), Font = T.Title,
      Text = "0", TextSize = 20})
  end

  local touchOnly = UIS.TouchEnabled and not UIS.KeyboardEnabled
  local islandW, islandH = touchOnly and 306 or 350, touchOnly and 33 or 35
  local islandTop = touchOnly and 8 or 10
  local islandSize = UDim2.fromOffset(islandW, islandH)
  local textSize = touchOnly and 11 or 12
  local DASH_W, DASH_H = 828, 448
  local DASH_SIZE = UDim2.fromOffset(DASH_W, DASH_H)

  local parentGui = (type(gethui) == "function" and gethui()) or LP.PlayerGui
  local oldGui = parentGui:FindFirstChild("QFarm_HUD")
  if oldGui then oldGui:Destroy() end
  local oldBlur = Lighting:FindFirstChild("QFarmBlur")
  if oldBlur then oldBlur:Destroy() end

  gui = new("ScreenGui", {Name = "QFarm_HUD", Parent = parentGui, DisplayOrder = 999999, IgnoreGuiInset = true,
    ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling})
  local blur = new("BlurEffect", {Name = "QFarmBlur", Parent = Lighting, Size = 0})
  gui.Destroying:Connect(function() blur:Destroy() end)

  local island = new("TextButton", {Name = "DynamicIsland", Parent = gui, AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, islandTop), Size = islandSize, BackgroundColor3 = T.Bg,
    BackgroundTransparency = 0.28, Text = "", AutoButtonColor = false, ZIndex = 80}, {corner(1, 0)})
  new("UIGradient", {Parent = island, Rotation = 90, Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(44, 62, 92)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(20, 29, 46)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(13, 19, 32)),
  })})
  new("Frame", {Parent = island, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 2),
    Size = UDim2.new(1, 10, 1, 10), BackgroundColor3 = Color3.fromRGB(2, 5, 12), BackgroundTransparency = 0.72,
    BorderSizePixel = 0, ZIndex = 78}, {corner(1, 0)})
  local islandClip = new("Frame", {Parent = island, Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
    ClipsDescendants = true, ZIndex = 80}, {corner(1, 0)})
  local sheen = new("Frame", {Parent = islandClip, Size = UDim2.new(1, 0, 0.52, 0),
    BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 80}, {corner(1, 0)})
  new("UIGradient", {Parent = sheen, Rotation = 90, Transparency = NumberSequence.new(0.84, 1)})
  specularRim(islandClip, 81, 0.35, 36)
  glassStroke(island, 1.35, T.Cyan, 0.14, 0.52, 0.30, 45)

  local dotRing = new("Frame", {Parent = island, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 16, 0.5, 0),
    Size = UDim2.fromOffset(9, 9), BackgroundColor3 = T.Mint, BackgroundTransparency = 1, BorderSizePixel = 0,
    ZIndex = 79}, {corner(1, 0)})
  local dot = new("Frame", {Parent = island, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 16, 0.5, 0),
    Size = UDim2.fromOffset(8, 8), BackgroundColor3 = T.Mint, BorderSizePixel = 0, ZIndex = 81}, {corner(1, 0)})
  text(island, {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 27, 0.5, 0), Size = UDim2.fromOffset(80, 22),
    Font = T.Title, Text = "QUANTUM", TextColor3 = T.Gold, TextSize = textSize, ZIndex = 81})
  new("Frame", {Parent = island, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 110, 0.5, 0),
    Size = UDim2.fromOffset(1, 14), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.78,
    BorderSizePixel = 0, ZIndex = 81})
  local taskClip = new("Frame", {Parent = island, Position = UDim2.fromOffset(118, 0), Size = UDim2.new(1, -144, 1, 0),
    BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 81})
  local islandLabel = text(taskClip, {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
    Size = UDim2.new(1, 0, 1, 0), Text = "Iniciando...", TextSize = textSize, ZIndex = 82})
  local chevron = new("ImageLabel", {Parent = island, AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -11, 0.5, 0), Size = UDim2.fromOffset(13, 13), BackgroundTransparency = 1,
    Image = ICON.ChevronDown, ImageColor3 = T.Sub, ZIndex = 82})

  local islandText, transId, lastChange = "", 0, 0
  local function setDot(color, pulse)
    dot.BackgroundColor3 = color
    if pulse then
      dotRing.BackgroundColor3 = color
      dotRing.Size = UDim2.fromOffset(9, 9)
      dotRing.BackgroundTransparency = 0.35
      tween(dotRing, {Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1},
        TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out))
    end
  end

  local function setIslandText(value, color)
    if islandText == value then
      dot.BackgroundColor3 = color
      return
    end
    islandText = value
    transId += 1
    local myId = transId
    local now = os.clock()
    local rapid = lastChange > 0 and (now - lastChange) < 0.65
    lastChange = now
    if rapid then
      islandLabel.Text = value
      islandLabel.Position = UDim2.new(0, 0, 0.5, 0)
      islandLabel.TextTransparency = 0
      island.Size = islandSize
      setDot(color, false)
      return
    end
    onComplete(tween(islandLabel, {Position = UDim2.new(0, 0, 0.5, -18), TextTransparency = 1}), function()
      if myId ~= transId then return end
      islandLabel.Text = value
      islandLabel.Position = UDim2.new(0, 0, 0.5, 18)
      tween(islandLabel, {Position = UDim2.new(0, 0, 0.5, 0), TextTransparency = 0}, T.Bouncy)
    end)
    local grow = tween(island, {Size = UDim2.fromOffset(islandW + 24, islandH - 4)}, TweenInfo.new(0.12))
    onComplete(grow, function()
      if myId ~= transId then return end
      onComplete(tween(island, {Size = UDim2.fromOffset(islandW - 6, islandH + 3)}, TweenInfo.new(0.18)), function()
        if myId ~= transId then return end
        tween(island, {Size = islandSize}, T.Bouncy)
      end)
    end)
    setDot(color, true)
  end

  local dash = new("Frame", {Name = "Dashboard", Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0.5, 0, 0.5, 0), Size = DASH_SIZE, BackgroundTransparency = 1, Visible = false, ZIndex = 48})
  local uiScale = new("UIScale", {Parent = dash, Scale = 1})
  new("Frame", {Parent = dash, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 6),
    Size = UDim2.new(1, 22, 1, 24), BackgroundColor3 = Color3.fromRGB(2, 6, 16), BackgroundTransparency = 0.8,
    BorderSizePixel = 0, ZIndex = 48}, {corner(0, 32)})
  new("Frame", {Parent = dash, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 2),
    Size = UDim2.new(1, 10, 1, 12), BackgroundColor3 = Color3.fromRGB(4, 10, 22), BackgroundTransparency = 0.66,
    BorderSizePixel = 0, ZIndex = 49}, {corner(0, 28)})

  local glassCorner = corner(0, 24)
  local glassBody = new("Frame", {Name = "GlassBody", Parent = dash, Size = UDim2.new(1, 0, 1, 0),
    BackgroundColor3 = T.Bg, BackgroundTransparency = 0.34, ClipsDescendants = true, ZIndex = 50}, {glassCorner})
  new("UIGradient", {Parent = glassBody, Rotation = 100, Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(44, 62, 94)),
    ColorSequenceKeypoint.new(0.4, Color3.fromRGB(19, 28, 45)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(11, 17, 30)),
  })})
  glassStroke(glassBody, 1.45, T.Cyan, 0.10, 0.55, 0.28, 42)

  local function caustic(anchor, pos, size, color, alpha, rot, t0)
    new("Frame", {Parent = glassBody, AnchorPoint = anchor, Position = pos, Size = size, BackgroundColor3 = color,
      BackgroundTransparency = alpha, BorderSizePixel = 0, ZIndex = 50},
      {corner(1, 0), new("UIGradient", {Rotation = rot, Transparency = NumberSequence.new(t0, 1)})})
  end
  caustic(Vector2.new(0, 0), UDim2.fromOffset(-70, -60), UDim2.fromOffset(300, 180),
    Color3.fromRGB(120, 212, 255), 0.91, 35, 0.15)
  caustic(Vector2.new(1, 1), UDim2.new(1, 70, 1, 60), UDim2.fromOffset(280, 170),
    Color3.fromRGB(184, 152, 255), 0.93, 215, 0.2)

  local veil = new("Frame", {Parent = glassBody, Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1),
    BorderSizePixel = 0, ZIndex = 51}, {corner(0, 24)})
  new("UIGradient", {Parent = veil, Rotation = 52,
    Color = ColorSequence.new({
      ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
      ColorSequenceKeypoint.new(0.32, Color3.fromRGB(190, 232, 255)),
      ColorSequenceKeypoint.new(0.7, Color3.fromRGB(150, 180, 240)),
      ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)),
    }),
    Transparency = NumberSequence.new({
      NumberSequenceKeypoint.new(0, 0.82), NumberSequenceKeypoint.new(0.18, 0.91),
      NumberSequenceKeypoint.new(0.5, 0.98), NumberSequenceKeypoint.new(0.84, 0.95),
      NumberSequenceKeypoint.new(1, 0.87),
    })})
  new("Frame", {Parent = glassBody, Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2),
    BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 51},
    {corner(0, 23), new("UIStroke", {Color = Color3.new(1, 1, 1), Thickness = 1}, {
      new("UIGradient", {Rotation = 90, Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.58), NumberSequenceKeypoint.new(0.35, 0.88),
        NumberSequenceKeypoint.new(1, 0.93)})})})})
  specularRim(glassBody, 55, 0.38, 48)

  local header = new("Frame", {Parent = glassBody, Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = Color3.new(1, 1, 1),
    BackgroundTransparency = 0.93, BorderSizePixel = 0, Active = true, ZIndex = 52},
    {corner(0, 24), new("UIGradient", {Rotation = 90, Transparency = NumberSequence.new(0.1, 0.85)})})
  new("Frame", {Parent = header, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0),
    Size = UDim2.new(1, -28, 0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.87,
    BorderSizePixel = 0, ZIndex = 53})
  text(header, {Position = UDim2.fromOffset(18, 0), Size = UDim2.new(0, 110, 1, 0), Font = T.Title,
    Text = "QUANTUM", TextColor3 = T.Gold, TextSize = 17})

  local pillStroke = new("UIStroke", {Color = T.Mint, Thickness = 1, Transparency = 0.48})
  local pillDot = new("Frame", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 9, 0.5, 0),
    Size = UDim2.fromOffset(6, 6), BackgroundColor3 = T.Mint, BorderSizePixel = 0, ZIndex = 54}, {corner(1, 0)})
  local pill = new("Frame", {Parent = header, Position = UDim2.new(0, 126, 0.5, -11), Size = UDim2.fromOffset(82, 22),
    BackgroundColor3 = T.Mint, BackgroundTransparency = 0.84, ZIndex = 53}, {corner(1, 0), pillStroke, pillDot})
  local pillText = text(pill, {Position = UDim2.fromOffset(20, 0), Size = UDim2.new(1, -24, 1, 0), Font = T.Title,
    Text = "ACTIVE", TextColor3 = T.Mint, TextSize = 10, ZIndex = 54})

  local function headerButton(x, image, glyph)
    local b = new("TextButton", {Parent = header, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, x, 0.5, 0),
      Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.88,
      Text = glyph, Font = T.Title, TextSize = 16, TextColor3 = T.Pure, AutoButtonColor = false, ZIndex = 54},
      {corner(1, 0), new("UIStroke", {Color = Color3.new(1, 1, 1), Thickness = 1, Transparency = 0.65,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border})})
    if image then
      new("ImageLabel", {Parent = b, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.fromOffset(12, 12), BackgroundTransparency = 1, Image = image, ImageColor3 = T.Pure, ZIndex = 55})
    end
    track(b.MouseEnter:Connect(function() tween(b, {BackgroundTransparency = 0.74}) end))
    track(b.MouseLeave:Connect(function() tween(b, {BackgroundTransparency = 0.88}) end))
    return b
  end
  local minimizeBtn = headerButton(-12, ICON.Minus, "")
  local zoomIn = headerButton(-52, nil, "A+")
  local zoomOut = headerButton(-86, nil, "A-")

  local profile = glassCard(glassBody, 14, 54, 592, 40, T.BorderGlass)
  new("ImageLabel", {Parent = profile, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0),
    Size = UDim2.fromOffset(28, 28), BackgroundTransparency = 1, ZIndex = 53,
    Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(LP.UserId) .. "&w=150&h=150"},
    {corner(1, 0), new("UIStroke", {Color = T.Gold, Thickness = 1.2, Transparency = 0.35})})
  text(profile, {Position = UDim2.fromOffset(44, 0), Size = UDim2.new(0.4, -46, 1, 0), Font = T.Title,
    Text = LP.DisplayName .. " (@" .. LP.Name .. ")", TextSize = 12.5})
  local liveLbl = text(profile, {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
    Size = UDim2.new(0.58, -12, 0, 16), TextColor3 = T.Gold, TextScaled = true,
    TextXAlignment = Enum.TextXAlignment.Right})
  new("UITextSizeConstraint", {Parent = liveLbl, MaxTextSize = 11})

  local mission = glassCard(glassBody, 14, 102, 368, 140, T.Gold)
  local badge = new("Frame", {Parent = mission, Position = UDim2.fromOffset(12, 10), Size = UDim2.fromOffset(142, 22),
    BackgroundColor3 = T.Gold, BackgroundTransparency = 0.86, ZIndex = 53},
    {corner(1, 0), new("UIStroke", {Color = T.Gold, Thickness = 1, Transparency = 0.52})})
  icon(badge, ICON.Target, T.Gold, UDim2.fromOffset(8, 5), 12)
  text(badge, {Position = UDim2.fromOffset(25, 0), Size = UDim2.new(1, -28, 1, 0), Font = T.Title,
    Text = "MISSION CONTROL", TextColor3 = T.Gold, TextSize = 10, ZIndex = 54})
  local missionLbl = text(mission, {Position = UDim2.fromOffset(12, 38), Size = UDim2.new(1, -24, 0, 96),
    TextSize = 12.5, LineHeight = 1.18, RichText = true, TextYAlignment = Enum.TextYAlignment.Top})
  local missionStroke = mission:FindFirstChild("Stroke")

  local function smallCard(y, tint, image, title)
    local card = glassCard(glassBody, 390, y, 216, 66, tint)
    icon(card, image, tint, UDim2.fromOffset(10, 8), 13)
    text(card, {Position = UDim2.fromOffset(28, 7), Size = UDim2.new(1, -38, 0, 14), Font = T.Title,
      Text = title, TextColor3 = tint, TextSize = 10})
    local value = text(card, {Position = UDim2.fromOffset(10, 24), Size = UDim2.new(1, -20, 0, 38),
      TextColor3 = T.Sub, TextSize = 11.5, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top})
    return card, value
  end
  local aux, auxLbl = smallCard(102, T.Cyan, ICON.Shield, "AUXILIARY TASK")
  local engine, engineLbl = smallCard(176, T.Mint, ICON.Cpu, "ENGINE CONTROLLER")

  local levelVal = statCard(glassBody, 14, T.Mint, ICON.Crown, "PLAYER LEVEL")
  local beliVal = statCard(glassBody, 215, T.Amber, ICON.Coins, "BELI WEALTH")
  local fragVal = statCard(glassBody, 416, T.Purple, ICON.Gem, "FRAGMENTS")

  local combat = glassCard(glassBody, 14, 330, 592, 104, T.Purple)
  icon(combat, ICON.Swords, T.Purple, UDim2.fromOffset(12, 9), 14)
  text(combat, {Position = UDim2.fromOffset(32, 9), Size = UDim2.new(1, -44, 0, 14), Font = T.Title,
    Text = "COMBAT MASTERY / ARSENAL", TextColor3 = T.Purple, TextSize = 10.5})
  local armsLbl = text(combat, {Position = UDim2.fromOffset(14, 28), Size = UDim2.new(1, -28, 0, 68),
    Text = "Scanning melee data...", TextSize = 13, LineHeight = 1.28, TextWrapped = true,
    TextYAlignment = Enum.TextYAlignment.Top})

  local modules = glassCard(glassBody, 614, 54, 200, 380, T.Cyan)
  text(modules, {Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 14), Font = T.Title,
    Text = "MODULES", TextColor3 = T.Cyan, TextSize = 10})
  local MODULE_ROWS = {
    {"LEVEL", "LEVEL MAX"}, {"GODHUMAN", "GODHUMAN"}, {"CDK", "CDK"}, {"SGT", "SKULL GUITAR"},
    {"BOSS", "BOSS / ELITE"}, {"ITENS", "FRUTAS / BAUS"}, {"TY", "TUSHITA / YAMA"},
  }
  local modRows = {}
  for i, def in ipairs(MODULE_ROWS) do
    local y = 28 + (i - 1) * 50
    local d = new("Frame", {Parent = modules, Position = UDim2.fromOffset(10, y + 4), Size = UDim2.fromOffset(7, 7),
      BackgroundColor3 = T.Dim, BorderSizePixel = 0, ZIndex = 53}, {corner(1, 0)})
    text(modules, {Position = UDim2.fromOffset(22, y), Size = UDim2.fromOffset(112, 15), Font = T.Title,
      Text = def[2], TextColor3 = T.Sub, TextSize = 10})
    local state = text(modules, {Position = UDim2.fromOffset(136, y), Size = UDim2.fromOffset(54, 15), Font = T.Title,
      Text = "OFF", TextColor3 = T.Dim, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right})
    local detail = text(modules, {Position = UDim2.fromOffset(10, y + 17), Size = UDim2.fromOffset(180, 30),
      TextColor3 = T.Dim, TextSize = 10, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top})
    modRows[def[1]] = {dot = d, state = state, detail = detail}
  end

  for _, card in ipairs({aux, engine, mission, profile, combat, modules}) do
    track(card.MouseEnter:Connect(function() tween(card, {BackgroundTransparency = 0.83}) end))
    track(card.MouseLeave:Connect(function() tween(card, {BackgroundTransparency = 0.91}) end))
  end

  local isOpen, userZoom, dragOffset = false, 1, Vector2.new(0, 0)

  local function viewport()
    local sz = gui.AbsoluteSize
    if sz.X < 50 or sz.Y < 50 then
      local cam = workspace.CurrentCamera
      sz = cam and cam.ViewportSize or Vector2.new(1280, 720)
    end
    return sz
  end

  local function openLayout()
    local vp = viewport()
    local top = islandTop + islandH + 8
    local availW, availH = vp.X - 16, vp.Y - top - 8
    local scale = math.clamp(math.min(availW / DASH_W, availH / DASH_H, 1) * userZoom, 0.35, 1.3)
    scale = math.min(scale, availW / DASH_W)
    local centerY = math.max(vp.Y / 2, top + DASH_H * scale / 2)
    return scale, UDim2.new(0.5, dragOffset.X, 0, centerY + dragOffset.Y)
  end

  local function applyLayout()
    if not isOpen then return end
    local scale, pos = openLayout()
    uiScale.Scale = scale
    dash.Position = pos
    dash.Size = DASH_SIZE
  end

  local function collapsedPos()
    local p = island.Position
    return UDim2.new(p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset + islandH / 2)
  end

  local function setOpen(open)
    isOpen = open
    if open then
      local scale, pos = openLayout()
      uiScale.Scale = scale
      dash.Visible = true
      dash.Position = collapsedPos()
      dash.Size = islandSize
      glassBody.BackgroundTransparency = 0.86
      glassCorner.CornerRadius = UDim.new(1, 0)
      tween(chevron, {Rotation = 180}, T.Bouncy)
      tween(dash, {Position = pos, Size = DASH_SIZE}, T.Expand)
      tween(glassBody, {BackgroundTransparency = 0.34}, T.Expand)
      tween(glassCorner, {CornerRadius = UDim.new(0, 24)}, T.Expand)
      tween(blur, {Size = 16})
      setDot(T.Gold, true)
    else
      tween(chevron, {Rotation = 0}, T.Bouncy)
      local shrink = tween(dash, {Position = collapsedPos(), Size = islandSize}, T.Collapse)
      tween(glassBody, {BackgroundTransparency = 0.9}, T.Collapse)
      tween(glassCorner, {CornerRadius = UDim.new(1, 0)}, T.Collapse)
      tween(blur, {Size = 0})
      onComplete(shrink, function()
        if not isOpen then dash.Visible = false end
      end)
      setDot(T.Mint, true)
    end
  end

  local function isPointer(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
  end

  local function makeDraggable(handle, onStart, onMove)
    local state = {moved = false}
    local active, startMouse = nil, nil
    track(handle.InputBegan:Connect(function(input)
      if not isPointer(input) then return end
      active, startMouse, state.moved = input, input.Position, false
      onStart()
    end))
    track(UIS.InputChanged:Connect(function(input)
      if not active then return end
      local mouse = active.UserInputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseMovement
      if not (mouse or input == active) then return end
      local d = input.Position - startMouse
      if math.abs(d.X) + math.abs(d.Y) > 6 then state.moved = true end
      if state.moved then onMove(d) end
    end))
    track(UIS.InputEnded:Connect(function(input)
      if not active then return end
      local mouseUp = active.UserInputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseButton1
      if input == active or mouseUp then active = nil end
    end))
    return state
  end

  local islandOrigin, dashOrigin
  local islandDrag = makeDraggable(island, function() islandOrigin = island.Position end, function(d)
    island.Position = UDim2.new(islandOrigin.X.Scale, islandOrigin.X.Offset + d.X,
      islandOrigin.Y.Scale, islandOrigin.Y.Offset + d.Y)
  end)
  makeDraggable(header, function() dashOrigin = dragOffset end, function(d)
    if not isOpen then return end
    dragOffset = dashOrigin + Vector2.new(d.X, d.Y)
    applyLayout()
  end)

  track(island.MouseButton1Click:Connect(function()
    if islandDrag.moved then return end
    tween(island, {Size = islandSize}, T.Bouncy)
    setOpen(not isOpen)
  end))
  track(island.MouseButton1Down:Connect(function()
    tween(island, {Size = UDim2.fromOffset(islandW - 14, islandH - 4)})
  end))
  track(island.MouseEnter:Connect(function()
    tween(island, {Size = UDim2.fromOffset(islandW + 14, islandH + 2), BackgroundTransparency = 0.2}, T.Bouncy)
  end))
  track(island.MouseLeave:Connect(function()
    tween(island, {Size = islandSize, BackgroundTransparency = 0.28}, T.Bouncy)
  end))
  track(minimizeBtn.MouseButton1Click:Connect(function() setOpen(false) end))
  track(zoomOut.MouseButton1Click:Connect(function() userZoom = math.max(0.6, userZoom - 0.1) applyLayout() end))
  track(zoomIn.MouseButton1Click:Connect(function() userZoom = math.min(1.4, userZoom + 0.1) applyLayout() end))
  track(UIS.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.KeyCode == Enum.KeyCode.RightControl or input.KeyCode == Enum.KeyCode.Insert then
      setOpen(not isOpen)
    end
  end))
  track(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyLayout))

  local TOTAL_FILE = "QuantumFarm_total_" .. LP.Name .. ".txt"
  local baseTotal = 0
  pcall(function()
    if type(isfile) == "function" and type(readfile) == "function" and isfile(TOTAL_FILE) then
      baseTotal = tonumber(readfile(TOTAL_FILE)) or 0
    end
  end)
  local lastTotalSave = 0

  local function armsText()
    if not Inv.ok then return "Inventario ainda nao carregado (aguardando getInventoryWeapons)" end
    local list = {}
    for name, mas in pairs(Inv.weapons) do
      if mas > 0 then table.insert(list, {name = name, mas = mas}) end
    end
    table.sort(list, function(a, b)
      if a.mas == b.mas then return a.name < b.name end
      return a.mas > b.mas
    end)
    local parts = {}
    for i = 1, math.min(12, #list) do
      table.insert(parts, list[i].name .. ": " .. tostring(math.floor(list[i].mas)))
    end
    if #parts == 0 then return "[0]" end
    return table.concat(parts, "   |   ")
  end

  local function lastLogText()
    local last = logs[#logs]
    if not last then return "" end
    return last:match("^%d%d:%d%d:%d%d%s+(.*)$") or last
  end

  local function refresh()
    local now = os.time()
    local session = now - S.Start
    local total = baseTotal + session
    if now - lastTotalSave >= 10 then
      lastTotalSave = now
      pcall(function()
        if type(writefile) == "function" then writefile(TOTAL_FILE, tostring(total)) end
      end)
    end

    local lv = level()
    local status = S.Escaping and "Vida baixa, fugindo" or tostring(S.Status)

    liveLbl.Text = "Session: " .. dispTime(session) .. " | Total: " .. dispTime(total)
    levelVal.Text = fmtNum(lv) .. " / " .. fmtNum(CFG.MaxLevel)
    beliVal.Text = "$ " .. fmtNum(dataVal("Beli"))
    fragVal.Text = fmtNum(dataVal("Fragments"))

    missionLbl.Text = esc(status)
      .. "\n<font color=\"#7DD3FC\">Quest: " .. esc(S.Quest) .. "</font>"
      .. "\nAlvo: " .. esc(S.Target)
      .. "\nKills " .. tostring(S.Kills) .. "  |  Mar " .. tostring(sea) .. "  |  Baus " .. tostring(S.Chests)
      .. "\n<font color=\"#9CAEC6\">" .. esc(lastLogText()) .. "</font>"
    if missionStroke then missionStroke.Color = missionStrokeColor(status) end

    auxLbl.Text = "Elite: " .. tostring(S.Elite) .. "\nBones: " .. tostring(S.Bones)
    engineLbl.Text = "Voo " .. tostring(CFG.Speed) .. " | Altura " .. tostring(CFG.FarmHeight)
      .. " | Alcance " .. tostring(CFG.AttackRange) .. "\nDelay " .. tostring(CFG.AttackDelay)
      .. "s | " .. tostring(CFG.Weapon)
    armsLbl.Text = armsText()

    for key, row in pairs(modRows) do
      local st = ModState[key] or {"OFF", ""}
      local color = STATE_COLOR[st[1]] or T.Dim
      row.dot.BackgroundColor3 = color
      row.state.Text = st[1]
      row.state.TextColor3 = color
      row.detail.Text = st[2]
    end

    local pillColor, pillName = T.Mint, "ACTIVE"
    if S.Escaping then pillColor, pillName = T.Amber, "FUGINDO"
    elseif not S.Enabled then pillColor, pillName = T.Red, "PAUSADO" end
    pill.BackgroundColor3, pillStroke.Color, pillDot.BackgroundColor3 = pillColor, pillColor, pillColor
    pillText.Text, pillText.TextColor3 = pillName, pillColor

    setIslandText(status .. "  •  Lv " .. tostring(lv), statusColor(status))
  end

  local warned = false
  task.spawn(function()
    while S.Running and gui.Parent do
      local ok, err = pcall(refresh)
      if not ok and not warned then
        warned = true
        warn("[QuantumFarm] HUD: " .. tostring(err))
      end
      task.wait(0.5)
    end
  end)
end

buildHud()

if CFG.FPSBoost then applyFps(true) end
if CFG.WhiteScreen then applyWhite(true) end
log("QuantumFarm v" .. VERSION .. " iniciado (Mar " .. sea .. ")")
end

local function distTo(cf)
  local r = hrp()
  return r and (r.Position - cf.Position).Magnitude or math.huge
end

local hopBusyUntil = 0
local hopCache, hopCacheAt = nil, 0

local function getServers()
  if hopCache and os.clock() - hopCacheAt < 60 then return hopCache end
  local sb = RS:WaitForChild("__ServerBrowser", 5)
  if not sb then return nil end
  for i = 1, 100 do
    local ok, response = pcall(sb.InvokeServer, sb, i)
    if ok and type(response) == "table" and next(response) ~= nil then
      hopCache, hopCacheAt = response, os.clock()
      return response
    end
  end
  return nil
end

local function serverHop(reason, maxPlayers)
  if os.clock() < hopBusyUntil then return false end
  hopBusyUntil = os.clock() + 20
  local servers = getServers()
  if type(servers) ~= "table" then return false end
  local cur = tostring(game.JobId or "")
  local list = {}
  for jobId, info in pairs(servers) do
    if type(info) == "table" and tostring(jobId) ~= cur then
      table.insert(list, {JobId = jobId, Players = tonumber(info.Count) or 0})
    end
  end
  if #list == 0 then return false end
  local pick
  for _ = 1, math.min(120, #list * 2) do
    local c = list[math.random(1, #list)]
    if not maxPlayers or c.Players < maxPlayers then
      pick = c
      break
    end
  end
  pick = pick or list[math.random(1, #list)]
  S.Status = "Hop: " .. reason
  log("Hop (" .. reason .. ") -> " .. string.sub(tostring(pick.JobId), 1, 8) .. " (" .. pick.Players .. " players)")
  local ok = pcall(function()
    RS:WaitForChild("__ServerBrowser"):InvokeServer("teleport", pick.JobId)
  end)
  if not ok then
    pcall(function()
      game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, pick.JobId, LP)
    end)
  end
  return true
end

local tushitaStep
do

local LONGMA_ROOM_CF = CFrame.new(-10238, 389, -9549)
local WATERFALL_PORTAL_CF = CFrame.new(5712.98681640625, 18.041336059570312, 253.65997314453125)
local TURTLE_TORCH_CF = CFrame.new(-10752, 412, -9366)
local tushitaProg, tushitaCheckAt, longmaNearSince = nil, 0, 0

local function raidActive() return false end

local function tushitaFetch()
  if (not tushitaProg) or (os.clock() - tushitaCheckAt) > 5 then
    tushitaCheckAt = os.clock()
    local p = rcall("TushitaProgress")
    if type(p) == "table" then tushitaProg = p end
  end
  return tushitaProg
end

local function lightTorches()
  local tool = toolOf("Holy Torch")
  local h = hum()
  if tool and h and tool.Parent ~= char() then h:EquipTool(tool) end
  local turtle = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Turtle")
  local torches = turtle and turtle:FindFirstChild("QuestTorches")
  if not torches then
    setMod("TY", "ATIVO", "Tushita: indo as tochas")
    goTo(TURTLE_TORCH_CF)
    return true
  end
  for i = 1, 5 do
    if not toolOf("Holy Torch") then break end
    local t = torches:FindFirstChild("Torch" .. i)
    local tcf = t and cframeOf(t)
    if t and tcf then
      local lit = (t:FindFirstChild("Particles") and t.Particles:FindFirstChild("Main") and t.Particles.Main.Enabled) == true
      if not lit then
        setMod("TY", "ATIVO", "Tushita: acendendo tocha " .. i .. "/5")
        local t0 = os.clock()
        goTo(tcf, function() return (not t.Parent) or os.clock() - t0 > 15 end)
        while t.Parent and os.clock() - t0 < 15 do
          local hh = toolOf("Holy Torch")
          if hh and hh.Parent ~= char() and hum() then hum():EquipTool(hh) end
          if distTo(cframeOf(t) or tcf) <= 20 then
            rcall("TushitaProgress", "Torch", i)
            local pp = t:FindFirstChildWhichIsA("ProximityPrompt", true)
            if pp and type(fireproximityprompt) == "function" then pcall(fireproximityprompt, pp) end
            if t:IsA("BasePart") then touch(t) end
          end
          local prt = t:FindFirstChild("Particles")
          local mainP = prt and prt:FindFirstChild("Main")
          if mainP and mainP.Enabled then break end
          task.wait(0.15)
        end
      end
    end
  end
  tushitaProg = nil
  return true
end

local function enterWaterfallForTorch()
  setMod("TY", "ATIVO", "Tushita: entrando na cachoeira (torch)")
  if distTo(WATERFALL_PORTAL_CF) > 3500 then
    rcall("requestEntrance", Vector3.new(5710, 1015, -255))
    task.wait(0.25)
  end
  goTo(WATERFALL_PORTAL_CF)
  if distTo(WATERFALL_PORTAL_CF) <= 35 then
    for _ = 1, 8 do
      if toolOf("Holy Torch") then break end
      local r = hrp()
      if r then r.CFrame = WATERFALL_PORTAL_CF end
      task.wait(0.1)
    end
  end
  return true
end

function tushitaStep()
  if not CFG.AutoTushita then setMod("TY", "OFF", "") return false end
  invRefresh(false)
  if hasItem("Tushita") then return false end
  if level() < 2000 then
    setMod("TY", "AGUARDA", "Tushita: Lv " .. level() .. "/2000")
    return false
  end
  if sea ~= 3 then
    setMod("TY", "ATIVO", "Indo ao Mar 3 (Tushita)")
    return travelThrottled(3)
  end

  local prog = tushitaFetch()
  local longma = findEnemy({"Longma"})
  if prog and prog.OpenedDoor then
    if longma then
      longmaNearSince = 0
      setMod("TY", "ATIVO", "Tushita: matando Longma")
      killModel(longma, "Longma", 120)
      return true
    end
    if not raidActive() then
      if distTo(LONGMA_ROOM_CF) > 60 then
        setMod("TY", "ATIVO", "Tushita: indo a sala do Longma")
        goTo(LONGMA_ROOM_CF)
        return true
      end
      if longmaNearSince == 0 then
        longmaNearSince = os.clock()
      elseif os.clock() - longmaNearSince >= 4 then
        longmaNearSince = 0
        setMod("TY", "AGUARDA", "Tushita: Longma nao spawnou, hop")
        serverHop("Longma Find")
      end
      return true
    end
    return false
  end

  local hasTorch = toolOf("Holy Torch") ~= nil
  if hasTorch then
    setMod("TY", "ATIVO", "Tushita: acendendo tochas")
    return lightTorches()
  end
  setMod("TY", "ATIVO", "Tushita: pegando Holy Torch")
  return enterWaterfallForTorch()
end

end

local yamaStep
do

local YAMA_KATANA_CF = CFrame.new(5252.9560546875, 16.707324981689453, 462.70941162109375)
local ELITE_NAMES = {"Deandre", "Urban", "Diablo"}
local yamaElite, yamaEliteAt = 0, 0
local yamaJoinTick, yamaPullTries, yamaPullCooldownUntil = 0, 0, 0

local function yamaFetchElite()
  if os.clock() - yamaEliteAt >= 15 then
    yamaEliteAt = os.clock()
    local n = tonumber(rcall("EliteHunter", "Progress"))
    if n then yamaElite = n end
  end
  return yamaElite
end

local function pullSealedKatana()
  setMod("TY", "ATIVO", "Yama: puxando Sealed Katana")
  local katanaPos = YAMA_KATANA_CF
  local t0 = os.clock()
  while os.clock() - t0 < 25 and running() do
    local mapF = workspace:FindFirstChild("Map")
    local wf = mapF and mapF:FindFirstChild("Waterfall")
    local sk = wf and wf:FindFirstChild("SealedKatana")
    local hb = sk and sk:FindFirstChild("Hitbox")
    if hb then katanaPos = hb.CFrame end
    goTo(katanaPos, function() return os.clock() - t0 > 25 end)
    if distTo(katanaPos) <= 20 then break end
    task.wait(0.2)
  end

  local enemies = workspace:FindFirstChild("Enemies")
  if enemies then
    for _, mob in ipairs(enemies:GetChildren()) do
      local h, mhrp = mob:FindFirstChildOfClass("Humanoid"), mob:FindFirstChild("HumanoidRootPart")
      if mob.Name == "Ghost" and h and h.Health > 0 and mhrp and (mhrp.Position - katanaPos.Position).Magnitude < 350 then
        setMod("TY", "ATIVO", "Yama: matando fantasmas")
        killModel(mob, "Ghost", 30)
        break
      end
    end
  end

  local mapF2 = workspace:FindFirstChild("Map")
  local wf2 = mapF2 and mapF2:FindFirstChild("Waterfall")
  local sk = wf2 and wf2:FindFirstChild("SealedKatana")
  local hb = sk and sk:FindFirstChild("Hitbox")
  local cd = hb and hb:FindFirstChildOfClass("ClickDetector")
  if cd then
    pcall(function() cd.MaxActivationDistance = 100 end)
    goTo(hb.CFrame)
    for _ = 1, 6 do
      click(cd)
      task.wait(0.4)
    end
    invRefresh(true)
  end

  if not hasItem("Yama") then
    yamaPullTries += 1
    if yamaPullTries >= 3 then
      yamaPullTries = 0
      yamaPullCooldownUntil = os.clock() + 60
    end
  else
    yamaPullTries = 0
  end
  return true
end

function yamaStep()
  if not CFG.AutoYama then setMod("TY", "OFF", "") return false end
  invRefresh(false)
  if hasItem("Yama") then return false end

  if level() < 1500 then
    setMod("TY", "AGUARDA", "Yama: Lv " .. level() .. "/1500")
    return false
  end
  if sea ~= 3 then
    setMod("TY", "ATIVO", "Indo ao Mar 3 (Yama)")
    return travelThrottled(3)
  end

  local cnt = yamaFetchElite()
  if cnt >= 30 then
    if os.clock() >= yamaPullCooldownUntil then return pullSealedKatana() end
    setMod("TY", "AGUARDA", "Yama: pausa apos 3 tentativas")
    return false
  end

  local hasGodhuman = hasItem("Godhuman")
  if level() >= CFG.MaxLevel and hasGodhuman then
    local elite = findEnemy(ELITE_NAMES)
    if not elite and os.clock() - yamaJoinTick > 90 then
      setMod("TY", "AGUARDA", "Yama: hop p/ Elite Hunter (" .. cnt .. "/30)")
      rcall("EliteHunter")
      task.wait(0.5)
      if findEnemy(ELITE_NAMES) then
        yamaJoinTick = os.clock()
        return true
      end
      yamaJoinTick = os.clock()
      serverHop("Elite Hunter for Yama")
      return true
    end
  end
  setMod("TY", "AGUARDA", "Yama: elites " .. cnt .. "/30 (eliteStep farma)")
  return false
end

end

local apiHop, hopFor
do

local QUANTUM_API_BASE = "https://api.quantumonyx.cc/api/logs/"
local QUANTUM_ENDPOINTS = {
  ripindra = "ripindra", doughking = "doughking", fullmoon = "fullmoon", darkbeard = "darkbeard",
  soulreaper = "soulreaper", cakeprince = "cakeprince", pirate = "pirate",
}
local QUANTUM_MAX_AGE = {darkbeard = 90, pirate = 150, fullmoon = 480}
local QUANTUM_MAX_BOSS_AGE = 85
local QUANTUM_MAX_ITEMS = 200
local QUANTUM_SEA2_PLACES = {[4442272183] = true, [79091703265657] = true}
local QUANTUM_SEA3_PLACES = {[7449423635] = true, [100117331123089] = true, [6516141723] = true}
local QUANTUM_ALPHABET = "4vB1jY6tF3hD8pL5cG0sAkQ9mZ2xW7nR"
local QUANTUM_BASE8 = {{7, 9}, {5, 9}, {12, 21}, {6, 21}, {9, 15}, {9, 13}, {21, 20}, {21, 14}}
local QUANTUM_UUID_PAT = "^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$"
local QUANTUM_TRIED_TTL = 900
local QUANTUM_FETCH_COOLDOWN = 15

local ridx = {}
for idx = 1, #QUANTUM_ALPHABET do
  ridx[string.sub(QUANTUM_ALPHABET, idx, idx)] = idx - 1
end

local apiLastFetch = {}
local apiTried = {}

local function apiParseAge(ts)
  if type(ts) ~= "string" or #ts < 19 then return nil end
  local y, m, d, hh, mm, ss = ts:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)[T ](%d%d):(%d%d):(%d%d)")
  if not y then return nil end
  local ok, age = pcall(function()
    local nowEpoch = os.time(os.date("!*t", os.time()))
    local entry = os.time({year = tonumber(y), month = tonumber(m), day = tonumber(d),
      hour = tonumber(hh), min = tonumber(mm), sec = tonumber(ss)})
    return nowEpoch - entry
  end)
  if ok and type(age) == "number" then return age end
  return nil
end

local function apiDecodeJobId(raw)
  if type(raw) ~= "string" then return nil end
  local trimmed = raw:gsub("^%s+", ""):gsub("%s+$", "")
  if trimmed:match(QUANTUM_UUID_PAT) then return string.lower(trimmed) end
  local inner = trimmed:gsub("^%.+", ""):gsub("%.+$", "")
  if #inner ~= 89 then return nil end
  local chars = {}
  for i = 0, 35 do
    local pos = math.floor(i / 2) * 5 + (i % 2) * 2 + 1
    local c1 = ridx[string.sub(inner, pos, pos)]
    local c2 = ridx[string.sub(inner, pos + 1, pos + 1)]
    if c1 == nil or c2 == nil then return nil end
    local b = QUANTUM_BASE8[(i % 8) + 1]
    local sh = math.floor(i / 8) * 8
    local lo = (c1 - (b[1] + sh)) % 32
    local hi = (c2 - (b[2] + sh)) % 32
    local code = hi * 32 + lo
    if code < 32 or code > 126 then return nil end
    chars[i + 1] = string.char(code)
  end
  local uuid = string.lower(table.concat(chars))
  if not uuid:match(QUANTUM_UUID_PAT) then return nil end
  return uuid
end

local function httpGetBody(url)
  local reqFn = http_request or request or (syn and syn.request) or (fluxus and fluxus.request)
  if type(reqFn) == "function" then
    local ok, res = pcall(reqFn, {Url = url, Method = "GET",
      Headers = {["User-Agent"] = "Roblox/WinInet", Accept = "application/json"}})
    if ok and type(res) == "table" and type(res.Body) == "string" and #res.Body > 0 then
      local code = tonumber(res.StatusCode or res.Status) or 200
      if code >= 200 and code < 300 then return res.Body end
    end
  end
  local ok2, body = pcall(function() return game:HttpGet(url) end)
  if ok2 and type(body) == "string" and #body > 0 then return body end
  return nil
end

local function apiCandidates(endpoint)
  local url = QUANTUM_API_BASE .. (QUANTUM_ENDPOINTS[endpoint] or "")
  if not QUANTUM_ENDPOINTS[endpoint] then return {} end
  if endpoint == "darkbeard" and sea ~= 2 then return {} end
  if endpoint ~= "darkbeard" and sea ~= 3 then return {} end
  local body = httpGetBody(url)
  if not body then return {} end
  local ok, decoded = pcall(function() return game:GetService("HttpService"):JSONDecode(body) end)
  if not ok or type(decoded) ~= "table" then return {} end
  local list = decoded[endpoint]
  if type(list) ~= "table" then list = decoded end
  if type(list) ~= "table" then return {} end

  local nowSec = os.time()
  for k, t in pairs(apiTried) do
    if nowSec - t >= QUANTUM_TRIED_TTL then apiTried[k] = nil end
  end
  local curJob = string.lower(tostring(game.JobId or ""))
  local curPlace = tonumber(game.PlaceId) or 0
  local maxAge = QUANTUM_MAX_AGE[endpoint] or QUANTUM_MAX_BOSS_AGE
  local byJob = {}
  for i = 1, math.min(#list, QUANTUM_MAX_ITEMS) do
    local entry = list[i]
    if type(entry) == "table" then
      local pid = tonumber(entry.placeId)
      local jobId = apiDecodeJobId(entry.jobId)
      local curP, maxP = tostring(entry.players or ""):match("^%s*(%d+)%s*/%s*(%d+)%s*$")
      curP, maxP = tonumber(curP), tonumber(maxP)
      local validPlace
      if endpoint == "darkbeard" then validPlace = QUANTUM_SEA2_PLACES[pid] else validPlace = QUANTUM_SEA3_PLACES[pid] end
      if jobId and pid and (validPlace or pid == curPlace) then
        local ts = tostring(entry.timestamp or "")
        local prev = byJob[jobId]
        if not prev or ts >= prev.ts then
          byJob[jobId] = {jobId = jobId, placeId = pid, players = tostring(entry.players),
            curPlayers = curP, maxPlayers = maxP, ts = ts, ageSec = apiParseAge(ts)}
        end
      end
    end
  end
  local out = {}
  for jobId, item in pairs(byJob) do
    if jobId ~= curJob and not apiTried[jobId] and item.curPlayers and item.maxPlayers
      and item.maxPlayers > 0 and item.curPlayers < item.maxPlayers then
      local age = item.ageSec
      if age and age >= -120 and age <= maxAge then table.insert(out, item) end
    end
  end
  table.sort(out, function(a, b)
    local aRoom = a.curPlayers <= (a.maxPlayers - 2)
    local bRoom = b.curPlayers <= (b.maxPlayers - 2)
    if aRoom ~= bRoom then return aRoom end
    if a.ts ~= b.ts then return a.ts > b.ts end
    if a.curPlayers ~= b.curPlayers then return a.curPlayers < b.curPlayers end
    return a.placeId == curPlace and b.placeId ~= curPlace
  end)
  return out
end

function apiHop(endpoint, label)
  if (os.clock() - (apiLastFetch[endpoint] or -999)) < QUANTUM_FETCH_COOLDOWN then return false end
  apiLastFetch[endpoint] = os.clock()
  local cands = apiCandidates(endpoint)
  if #cands == 0 then return false end
  local pick = cands[1]
  apiTried[pick.jobId] = os.time()
  S.Status = "API hop: " .. label
  log("API hop (" .. endpoint .. ") -> " .. string.sub(pick.jobId, 1, 8) .. " (" .. pick.players .. ")")
  local ok = pcall(function()
    RS:WaitForChild("__ServerBrowser"):InvokeServer("teleport", pick.jobId)
  end)
  if not ok then
    pcall(function() game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, pick.jobId, LP) end)
  end
  return true
end

function hopFor(endpoint, label)
  if apiHop(endpoint, label) then return true end
  return serverHop(label)
end

end

local sgtStep
do

local function farmNamed(names, label, timeout, cond)
  local m = nearestAny(names)
  if not m then
    setMod("SGT", "ATIVO", label .. ": aguardando mob")
    task.wait(0.5)
    return true
  end
  S.Target = m.Name
  killModel(m, m.Name, timeout or 30, cond)
  return true
end

local function farmEctoplasm()
  if sea ~= 2 then
    setMod("SGT", "ATIVO", "Indo ao Mar 2 (Ectoplasm)")
    return travelThrottled(2)
  end
  local n = count("Ectoplasm")
  setMod("SGT", "ATIVO", "Ectoplasm " .. n .. "/250")
  return farmNamed({"Ship Deckhand", "Ship Engineer", "Ship Steward", "Ship Officer"}, "Ectoplasm", 30,
    function() invRefresh(false) return count("Ectoplasm") < 250 end)
end

local function farmBones()
  local n = count("Bones")
  setMod("SGT", "ATIVO", "Bones " .. n .. "/500")
  return farmNamed({"Reborn Skeleton", "Living Zombie", "Demonic Soul", "Posessed Mummy"}, "Bones", 30,
    function() invRefresh(false) return count("Bones") < 500 end)
end

local function farmFragments()
  local f = dataVal("Fragments")
  setMod("SGT", "ATIVO", "Fragmentos " .. f .. "/5000")
  for _, bossName in ipairs({"Dough King", "Cake Prince"}) do
    local b = findEnemy({bossName})
    if b then
      killModel(b, bossName, 200)
      return true
    end
  end
  if sea == 3 then
    if hopFor("doughking", "Dough King | Fragmentos") then return true end
    if hopFor("cakeprince", "Cake Prince | Fragmentos") then return true end
  end
  setMod("SGT", "ATIVO", "Fragmentos: Cake Land")
  rcall("CakePrinceSpawner")
  return farmNamed({"Cookie Crafter", "Cake Guard", "Baking Staff", "Head Baker"}, "Cake Land", 30,
    function() return dataVal("Fragments") < 5000 end)
end

local DARK_ARENA_CF = CFrame.new(3777.22266, 15.0, -3496.96118)
local function sgtDarkFragment()
  if sea ~= 2 then
    setMod("SGT", "ATIVO", "Indo ao Mar 2 (Darkbeard)")
    return travelThrottled(2)
  end
  local db = findEnemy({"Darkbeard"})
  if db then
    setMod("SGT", "ATIVO", "Matando Darkbeard")
    killModel(db, "Darkbeard", 200)
    invRefresh(true)
    return true
  end
  if toolOf("Fist of Darkness") or hasItem("Fist of Darkness") then
    setMod("SGT", "ATIVO", "Invocando Darkbeard (Fist of Darkness)")
    local detection
    local da = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("DarkbeardArena")
    local sum = da and da:FindFirstChild("Summoner")
    detection = sum and sum:FindFirstChild("Detection")
    local target = (detection and detection:IsA("BasePart") and detection.CFrame) or DARK_ARENA_CF
    if distTo(target) > 20 then
      goTo(target)
      return true
    end
    local tool = toolOf("Fist of Darkness")
    local h = hum()
    if tool and h and tool.Parent ~= char() then h:EquipTool(tool) end
    task.wait(0.4)
    local r = hrp()
    local fod = char() and char():FindFirstChild("Fist of Darkness")
    local handle = fod and fod:FindFirstChild("Handle")
    if detection and r and type(firetouchinterest) == "function" then
      pcall(function()
        firetouchinterest(r, detection, 0)
        task.wait(0.1)
        firetouchinterest(r, detection, 1)
        if handle then
          firetouchinterest(handle, detection, 0)
          task.wait(0.1)
          firetouchinterest(handle, detection, 1)
        end
      end)
    end
    task.wait(1)
    return true
  end
  setMod("SGT", "AGUARDA", "Darkbeard: hop pela API")
  return hopFor("darkbeard", "Darkbeard | Dark Fragment")
end

local GRAVE_PRAY_CF = CFrame.new(-8654, 140, 6167)
local lastPrayAt = 0
local function sgtPray()
  if os.clock() - lastPrayAt < 60 then return false end
  if distTo(GRAVE_PRAY_CF) > 6 then
    setMod("SGT", "ATIVO", "Indo ao cemiterio (oracao)")
    goTo(GRAVE_PRAY_CF)
    return true
  end
  setMod("SGT", "ATIVO", "Orando no gravestone")
  rcall("gravestoneEvent", 2)
  rcall("gravestoneEvent", 2, true)
  lastPrayAt = os.clock()
  return true
end

function sgtStep()
  if not CFG.AutoSoulGuitar then setMod("SGT", "OFF", "") return false end
  invRefresh(false)
  if hasItem("Skull Guitar") or hasItem("Soul Guitar") then
    setMod("SGT", "OK", "Skull Guitar obtida")
    return false
  end
  if not hasItem("Godhuman") then
    setMod("SGT", "FALTA", "Falta Godhuman")
    return false
  end
  if CFG.AutoCDK and not hasItem("Cursed Dual Katana") then
    setMod("SGT", "AGUARDA", "Espera CDK")
    return false
  end
  if level() < 2300 then
    setMod("SGT", "AGUARDA", "Lv " .. level() .. " / 2300")
    return false
  end
  if not hasItem("Dark Fragment") then return sgtDarkFragment() end
  if count("Ectoplasm") < 250 then return farmEctoplasm() end
  if sea ~= 3 then
    setMod("SGT", "ATIVO", "Indo ao Mar 3 (Skull Guitar)")
    return travelThrottled(3)
  end
  if dataVal("Fragments") < 5000 then return farmFragments() end
  if count("Bones") < 500 then return farmBones() end

  local prog = rcall("GuitarPuzzleProgress", "Check")
  if type(prog) ~= "table" then
    setMod("SGT", "AGUARDA", "GuitarPuzzleProgress sem resposta")
    return false
  end
  if not prog.Swamp then
    if sgtPray() then return true end
    return sgtSwamp()
  end
  if not prog.Gravestones then return sgtGravestones() end
  if not prog.Ghost then return sgtGhost() end
  if not prog.Trophies then return sgtTrophies() end
  if not prog.Pipes then return sgtPipes() end

  setMod("SGT", "ATIVO", "Comprando Skull Guitar")
  rcall("soulGuitarBuy")
  invRefresh(true)
  return true
end

end

local CDK = {
  torchAt = 0,
  doneAt = 0,
  pirateSeenAt = 0,
  progCache = nil, progAt = -999,
  claimAt = -999, pirateWaitAt = nil, bossAttempts = 0, bonesCooldown = 0,
  loadAt = {}, patrol = nil, regions = nil, hook = nil,
  POS = {
    Good = CFrame.new(-12391.0673828125, 600.2418212890625, -6599.234375),
    Evil = CFrame.new(-12391.5673828125, 600.2418212890625, -6500.53466796875),
    Stream = CFrame.new(-12341.87, 603.32, -6550.25),
    CryptDoor = CFrame.new(-12131.6, 578.4, -6707.1),
    Ped3 = CFrame.new(-12356.8, 600.2, -6551.0),
    Entrance = CFrame.new(-12340.6, 617.4, -6550.8),
    BossSpawn = CFrame.new(-12266.2, 607.9, -6551.1),
    CakeQueen = CFrame.new(-710, 382, -11150),
    ForestPirate = CFrame.new(-13345, 332, -7645),
    Summoner = CFrame.new(-8932.32, 146.83, 6062.55),
    CastleCenter = Vector3.new(-5543.53271484375, 313.8006286621094, -2964.258544921875),
  },
  DEALER_FALLBACK = {
    Vector3.new(-6045, 16, -2039), Vector3.new(-9534, 7, -8327), Vector3.new(-1846, 8, -11485),
    Vector3.new(-968, 8, -10773), Vector3.new(-9480, 21, 4613), Vector3.new(3298, 10, 2296),
    Vector3.new(-16205, 10, 473),
  },
  BONE_MOBS = {"Reborn Skeleton", "Living Zombie", "Demonic Soul", "Posessed Mummy"},
}

function CDK.tool(name)
  local c, bp = char(), LP:FindFirstChild("Backpack")
  return (c and c:FindFirstChild(name)) or (bp and bp:FindFirstChild(name)) or nil
end

function CDK.load(name)
  if CDK.tool(name) then return true end
  if os.clock() - (CDK.loadAt[name] or -999) > 5 then
    CDK.loadAt[name] = os.clock()
    rcall("LoadItem", name)
  end
  return CDK.tool(name) ~= nil
end

function CDK.equip(name)
  local ok = CDK.load(name)
  local tool, h = CDK.tool(name), hum()
  if tool and h and tool.Parent ~= char() then h:EquipTool(tool) end
  return ok
end

function CDK.cf(x)
  local t = typeof(x)
  if t == "CFrame" then return x end
  if t == "Vector3" then return CFrame.new(x) end
  if t == "Instance" then
    if x:IsA("BasePart") then return x.CFrame end
    if x:IsA("Model") then return x:GetPivot() end
  end
  return nil
end

function CDK.dist(x)
  local r, c = hrp(), CDK.cf(x)
  if not (r and c) then return math.huge end
  return (r.Position - c.Position).Magnitude
end

function CDK.go(cf, maxSecs, stopFn)
  local t0 = os.clock()
  return goTo(cf, function()
    return (os.clock() - t0 > maxSecs) or (stopFn ~= nil and stopFn())
  end)
end

function CDK.prompt(pp)
  if pp and type(fireproximityprompt) == "function" then pcall(fireproximityprompt, pp) end
end

function CDK.cursed()
  local map = workspace:FindFirstChild("Map")
  local turtle = map and map:FindFirstChild("Turtle")
  return turtle and turtle:FindFirstChild("Cursed")
end

function CDK.progress(force)
  if not force and CDK.progCache and os.clock() - CDK.progAt < 1.5 then return CDK.progCache end
  local r = rcall("CDKQuest", "Progress")
  CDK.progAt = os.clock()
  CDK.progCache = (type(r) == "table") and r or nil
  return CDK.progCache
end

function CDK.invalidate() CDK.progCache = nil end

function CDK.activeStage(v)
  v = tonumber(v)
  if v and v <= -3 and v >= -5 then return (-v) - 2 end
  return nil
end

function CDK.nearestAlive(maxDist)
  local e, r = workspace:FindFirstChild("Enemies"), hrp()
  if not (e and r) then return nil end
  local best, bd
  for _, m in ipairs(e:GetChildren()) do
    local h, root = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
    if h and root and h.Health > 0 then
      local d = (root.Position - r.Position).Magnitude
      if d < maxDist and (not bd or d < bd) then best, bd = m, d end
    end
  end
  return best
end

function CDK.kill(m, label, timeout, sword, cond)
  if not sword then return killModel(m, label, timeout, cond) end
  local h, root = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
  if not (h and root) then return false end
  S.Target = label
  local t0 = os.clock()
  while running() and h.Health > 0 and root.Parent and m.Parent and os.clock() - t0 < timeout and (not cond or cond()) do
    if S.Escaping then
      task.wait(0.2)
    else
      local r = hrp()
      if not r then break end
      local target = root.CFrame * CFrame.new(0, CFG.FarmHeight, 0)
      if (r.Position - target.Position).Magnitude > 120 then
        goTo(target, function() return h.Health <= 0 end)
      else
        ensureBV()
        r.CFrame = target
      end
      CDK.equip(sword)
      attackOnce()
      task.wait(CFG.AttackDelay)
    end
  end
  return h.Health <= 0
end

function CDK.getRegions(name)
  if not CDK.regions then
    local map = {}
    local function add(folder)
      if not folder then return end
      for _, child in ipairs(folder:GetChildren()) do
        local cf = CDK.cf(child)
        if cf then
          local n = tostring(child.Name)
          map[n] = map[n] or {}
          table.insert(map[n], cf)
          local stripped = n:gsub("%s*%[.-%]", ""):gsub("%s+$", "")
          if stripped ~= n and stripped ~= "" then
            map[stripped] = map[stripped] or {}
            table.insert(map[stripped], cf)
          end
        end
      end
    end
    add(RS:FindFirstChild("FortBuilderReplicatedSpawnPositionsFolder"))
    local wo = workspace:FindFirstChild("_WorldOrigin")
    add(wo and wo:FindFirstChild("EnemySpawns"))
    if next(map) ~= nil then CDK.regions = map end
  end
  return CDK.regions and CDK.regions[name] or nil
end

function CDK.patrolFor(names)
  local regs = {}
  for _, n in ipairs(names) do
    local list = CDK.getRegions(n)
    if list then for _, cf in ipairs(list) do table.insert(regs, cf) end end
  end
  if #regs == 0 then return false end
  local key = table.concat(names, "|")
  local p = CDK.patrol
  if type(p) ~= "table" or p.key ~= key then
    local bi, bd = 1, math.huge
    for i, cf in ipairs(regs) do
      local d = CDK.dist(cf)
      if d < bd then bi, bd = i, d end
    end
    p = {key = key, idx = bi}
    CDK.patrol = p
  end
  local cf = regs[p.idx] or regs[1]
  CDK.go(cf + Vector3.new(0, 25, 0), 30, function() return nearestAny(names) ~= nil end)
  if CDK.dist(cf) <= 60 then
    task.wait(2)
    p.idx = (p.idx % #regs) + 1
  end
  return true
end

function CDK.farmNames(names, timeout, cond)
  local m = nearestAny(names)
  if m then
    CDK.kill(m, m.Name, timeout or 30, nil, cond)
    return true
  end
  if not CDK.patrolFor(names) then task.wait(0.5) end
  return true
end

function CDK.onNote(text)
  local low = string.lower(tostring(text))
  if string.find(low, "torch", 1, true) then CDK.torchAt = os.time() end
  if string.find(low, "scroll reacts", 1, true) then CDK.doneAt = os.time() end
  if string.find(low, "been spotted approaching", 1, true) then CDK.pirateSeenAt = os.time() end
  if string.find(low, "job", 1, true) then CDK.pirateSeenAt = 0 end
end

function CDK.installNoteHook()
  env.__QFCdkNote = function(text) CDK.onNote(text) end
  if env.__QFCdkNoteHooked then return true end
  if type(hookfunction) ~= "function" then return false end
  local ok, Notif = pcall(function() return require(RS:WaitForChild("Notification", 5)) end)
  if not ok or type(Notif) ~= "table" or type(Notif.new) ~= "function" then return false end
  local orig
  local okHook = pcall(function()
    orig = hookfunction(Notif.new, function(a, b)
      local cb = env.__QFCdkNote
      if cb then pcall(cb, tostring(a or "") .. tostring(b or "")) end
      return orig(a, b)
    end)
  end)
  if not okHook or not orig then return false end
  env.__QFCdkNoteHooked = true
  return true
end

function CDK.isMyDimension(dimName)
  local raw = string.gsub(tostring(dimName or ""), " ", "")
  local map = workspace:FindFirstChild("Map")
  local dim = map and map:FindFirstChild(raw)
  if not dim then return nil end
  local ap = dim:FindFirstChild("ActivePlayers")
  local apVal = ap and ap:FindFirstChild("Value")
  if apVal and tostring(apVal.Value) == LP.Name then return dim end
  local exitPart = dim:FindFirstChild("Exit")
  if (not apVal) and exitPart and CDK.dist(exitPart) < 2500 then return dim end
  return nil
end

function CDK.lightTorch(dim, name)
  for _, part in ipairs(dim:GetChildren()) do
    local prompt = string.find(part.Name, "Torch") and part:FindFirstChild("ProximityPrompt")
    local particles = part:FindFirstChild("Particles")
    local mainP = particles and particles:FindFirstChild("Main")
    local lit = mainP and mainP.Enabled == true
    if prompt and prompt.Enabled and not lit then
      local cf = CDK.cf(part)
      if cf then
        setMod("CDK", "ATIVO", name .. ": acendendo tocha")
        CDK.go(cf, 25)
        if CDK.dist(cf) <= 20 then
          local r = hrp()
          if r then r.CFrame = cf end
          prompt.HoldDuration = 0
          task.wait(0.4)
          pcall(function()
            local vim = game:GetService("VirtualInputManager")
            vim:SendKeyEvent(true, Enum.KeyCode.E, false, game)
            vim:SendKeyEvent(false, Enum.KeyCode.E, false, game)
          end)
          CDK.prompt(prompt)
          task.wait(0.4)
        end
      end
      break
    end
  end
end

function CDK.doDimension(name)
  local raw = string.gsub(name, " ", "")
  local startedAt = os.time()
  local portalBrick, exitDoor = nil, nil

  while running() do
    if (os.time() - CDK.torchAt) >= 10 and not CDK.isMyDimension(name) and (os.time() - startedAt) <= 60 then
      setMod("CDK", "AGUARDA", name .. ": aguardando entrada")
      task.wait(0.2)
    else
      break
    end
  end

  local dimStart = os.clock()
  while running() and (os.clock() - dimStart) < 180 do
    task.wait(0.1)
    local map = workspace:FindFirstChild("Map")
    local dim = CDK.isMyDimension(name) or (map and map:FindFirstChild(raw))
    if dim then
      local mob = CDK.nearestAlive(1000)
      if mob then
        setMod("CDK", "ATIVO", name .. ": limpando inimigos")
        CDK.kill(mob, mob.Name, 20)
      else
        CDK.lightTorch(dim, name)
      end
      exitDoor = dim:FindFirstChild("Exit")
      if exitDoor then
        local okB, bc = pcall(function() return tostring(exitDoor.BrickColor) end)
        if okB then portalBrick = bc end
      end
    end
    local exitReady = (portalBrick == "Olive") or (portalBrick == "Olivine") or (portalBrick == "Cloudy grey")
      or (exitDoor ~= nil and #exitDoor:GetChildren() >= 2)
    if exitReady then break end
  end

  local exitWait = os.clock()
  while running() and (os.time() - CDK.doneAt) > 20 and (os.clock() - exitWait) < 25 do
    if (not exitDoor) or (not exitDoor.Parent) or CDK.dist(exitDoor) > 1500 then break end
    setMod("CDK", "ATIVO", name .. ": saindo")
    local cf = CDK.cf(exitDoor)
    if cf then CDK.go(cf + Vector3.new(0, 3, 0), 4) end
    task.wait(0.2)
  end

  CDK.invalidate()
  if exitDoor and exitDoor.Parent and CDK.dist(exitDoor) <= 1500 and (os.time() - CDK.doneAt) > 20 then
    serverHop("Rejoin")
  end
end

function CDK.ensureTrial(side)
  local sword = (side == "Good") and "Tushita" or "Yama"
  local pedName = (side == "Good") and "Pedestal1" or "Pedestal2"
  local function isActive()
    local p = CDK.progress(true)
    return p ~= nil and CDK.activeStage(p[side]) ~= nil
  end
  if isActive() then return true end

  CDK.load(sword)
  rcall("CDKQuest", "OpenDoor")
  rcall("CDKQuest", "Progress", side)
  task.wait(0.45)
  rcall("CDKQuest", "StartTrial", side)
  task.wait(0.25)
  if isActive() then return true end

  local cursed = CDK.cursed()
  local ped = cursed and cursed:FindFirstChild(pedName)
  local cf = (ped and CDK.cf(ped)) or CDK.POS[side]
  setMod("CDK", "ATIVO", "Claim " .. sword .. " no pedestal")
  if CDK.dist(cf) > 15 then
    CDK.go(cf, 40)
    return false
  end
  CDK.equip(sword)
  local pp = ped and (ped:FindFirstChild("ProximityPrompt") or ped:FindFirstChildWhichIsA("ProximityPrompt", true))
  if pp and pp.Enabled then
    CDK.prompt(pp)
    task.wait(0.35)
  end
  rcall("CDKQuest", "OpenDoor")
  rcall("CDKQuest", "Progress", side)
  task.wait(0.5)
  rcall("CDKQuest", "StartTrial", side)
  task.wait(0.3)
  return isActive()
end

function CDK.streamCursed()
  setMod("CDK", "ATIVO", "Indo a Cursed Crypt (streaming do mapa)")
  CDK.go(CDK.POS.Stream, 45)
  return true
end

function CDK.breakCrypt()
  local cursed = CDK.cursed()
  local brk = cursed and cursed:FindFirstChild("Breakable")
  local doorCf = (brk and CDK.cf(brk)) or CDK.POS.CryptDoor
  setMod("CDK", "ATIVO", "Abrindo a Cursed Crypt")
  if CDK.dist(doorCf) > 20 then
    CDK.go(doorCf, 45)
    return true
  end
  rcall("CDKQuest", "OpenDoor")
  rcall("CDKQuest", "OpenDoor", true)
  rcall("CDKQuest", "Progress", "Good")
  rcall("CDKQuest", "StartTrial", "Good")
  if brk then
    pcall(function() brk:Destroy() end)
  else
    local ped1 = cursed and cursed:FindFirstChild("Pedestal1")
    local pp = ped1 and ped1:FindFirstChild("ProximityPrompt")
    if pp and pp.Enabled then
      if CDK.dist(ped1) > 10 then
        CDK.go(CDK.cf(ped1), 30)
        return true
      end
      CDK.prompt(pp)
    end
  end
  CDK.invalidate()
  task.wait(0.5)
  return true
end

function CDK.burn(idx)
  local cursed = CDK.cursed()
  if not cursed then return CDK.streamCursed() end
  local ped = cursed:FindFirstChild("Pedestal" .. idx)
  local pp = ped and ped:FindFirstChild("ProximityPrompt")
  if ped and pp and pp.Enabled then
    setMod("CDK", "ATIVO", "Alucard Fragment no Pedestal " .. idx)
    local cf = CDK.cf(ped)
    CDK.go(cf, 55, function() return CDK.dist(cf) < 6 end)
    if CDK.dist(cf) <= 20 then
      CDK.prompt(pp)
      task.wait(2.5)
    end
  else
    setMod("CDK", "AGUARDA", "Pedestal " .. idx .. " sem prompt ativo")
    task.wait(0.5)
  end
  CDK.invalidate()
  return true
end

function CDK.burnBoss()
  local we = workspace:FindFirstChild("Enemies")
  local boss = we and we:FindFirstChild("Cursed Skeleton Boss")
  local bh = boss and boss:FindFirstChildOfClass("Humanoid")
  local sword = (CDK.tool("Tushita") and "Tushita") or (CDK.tool("Yama") and "Yama") or "Tushita"
  if boss and bh and bh.Health > 0 then
    setMod("CDK", "ATIVO", "Cursed Skeleton Boss (" .. sword .. ")")
    CDK.load(sword)
    CDK.kill(boss, "Cursed Skeleton Boss", 120, sword)
    invRefresh(true)
    CDK.invalidate()
    return true
  end

  setMod("CDK", "ATIVO", "Invocando Cursed Skeleton Boss")
  local cursed = CDK.cursed()
  if not cursed then return CDK.streamCursed() end
  local bossDoor = cursed:FindFirstChild("BossDoor")
  local ped3 = cursed:FindFirstChild("Pedestal3")
  local entrance = cursed:FindFirstChild("EntranceTouch")
  local bossSpawn = cursed:FindFirstChild("BossSpawn")

  local doorOpened = bossDoor and (bossDoor.Transparency >= 0.9)
  if not doorOpened then
    local ped3Cf = (ped3 and CDK.cf(ped3)) or CDK.POS.Ped3
    if CDK.dist(ped3Cf) > 12 then
      CDK.go(ped3Cf, 45)
      return true
    end
    local pp3 = ped3 and ped3:FindFirstChild("ProximityPrompt")
    if pp3 and pp3.Enabled then
      CDK.prompt(pp3)
      task.wait(0.5)
    end
    local started = rcall("CDKQuest", "StartTrial", "Boss")
    if started or (bossDoor and bossDoor.Transparency >= 0.9) then
      if pp3 then pcall(function() pp3.Enabled = false end) end
    end
    task.wait(0.5)
  end

  doorOpened = (not bossDoor) or (bossDoor.Transparency >= 0.9)
  if doorOpened then
    local pp3 = ped3 and ped3:FindFirstChild("ProximityPrompt")
    if pp3 and pp3.Enabled then pcall(function() pp3.Enabled = false end) end

    local entranceCf = (entrance and CDK.cf(entrance)) or CDK.POS.Entrance
    local t0 = os.clock()
    while running() and CDK.dist(entranceCf) > 15 and (os.clock() - t0) < 8 do
      CDK.go(entranceCf, 4)
      task.wait(0.1)
    end
    local r = hrp()
    if entrance and r and type(firetouchinterest) == "function" then
      pcall(function()
        firetouchinterest(r, entrance, 0)
        task.wait(0.1)
        firetouchinterest(r, entrance, 1)
      end)
    end

    local spawnCf = (bossSpawn and CDK.cf(bossSpawn)) or CDK.POS.BossSpawn
    local w0 = os.clock()
    while running() and (os.clock() - w0) < 12 do
      local e2 = workspace:FindFirstChild("Enemies")
      if e2 and e2:FindFirstChild("Cursed Skeleton Boss") then break end
      CDK.go(spawnCf, 3)
      task.wait(0.2)
    end
  end

  local e3 = workspace:FindFirstChild("Enemies")
  if not (e3 and e3:FindFirstChild("Cursed Skeleton Boss")) then
    CDK.bossAttempts = CDK.bossAttempts + 1
    if CDK.bossAttempts > 12 then
      CDK.bossAttempts = 0
      serverHop("CDK Stuck")
    end
  else
    CDK.bossAttempts = 0
  end
  CDK.invalidate()
  return true
end

function CDK.boatDealers()
  local dealers = {}
  local npcs = RS:FindFirstChild("NPCs")
  if npcs then
    for _, n in ipairs(npcs:GetChildren()) do
      if n.Name == "Boat Dealer" or n.Name == "Luxury Boat Dealer" then
        local ok, cf = pcall(function() return n:GetModelCFrame() end)
        if ok and cf then
          local dup = false
          for _, e in ipairs(dealers) do
            if (e.Cf.Position - cf.Position).Magnitude < 300 then dup = true break end
          end
          if not dup then table.insert(dealers, {Cf = cf}) end
        end
      end
    end
  end
  if #dealers == 0 then
    for _, pos in ipairs(CDK.DEALER_FALLBACK) do table.insert(dealers, {Cf = CFrame.new(pos)}) end
  end
  table.sort(dealers, function(a, b) return CDK.dist(a.Cf) < CDK.dist(b.Cf) end)

  for idx, entry in ipairs(dealers) do
    if not running() or (os.time() - CDK.doneAt) < 15 then break end
    local p = CDK.progress(true)
    if p and tonumber(p.Good) ~= -3 then break end
    setMod("CDK", "ATIVO", "Boat Dealer " .. idx .. "/" .. #dealers .. " (Tushita trial 1)")
    local target, real = entry.Cf, nil
    local t0 = os.clock()
    while running() and (os.clock() - t0) < 65 do
      if (os.time() - CDK.doneAt) < 15 then CDK.invalidate() return true end
      CDK.go(target, 6)
      real = nil
      local wsN = workspace:FindFirstChild("NPCs")
      if wsN then
        for _, v in ipairs(wsN:GetChildren()) do
          if (v.Name == "Boat Dealer" or v.Name == "Luxury Boat Dealer")
            and (v:GetPivot().Position - target.Position).Magnitude < 50 then
            real, target = v, v:GetPivot()
            break
          end
        end
      end
      if real and CDK.dist(target) < 12 then break end
      task.wait(0.1)
    end
    if real then
      rcall("CDKQuest", "BoatQuest", real, "Check")
      rcall("GetUnlockables")
      rcall("CDKQuest", "BoatQuest", real)
      task.wait(0.4)
    end
  end
  CDK.invalidate()
  return true
end

function CDK.pirateRaid()
  local center = CDK.POS.CastleCenter
  local target
  local we = workspace:FindFirstChild("Enemies")
  if we then
    for _, m in ipairs(we:GetChildren()) do
      local root, h = m:FindFirstChild("HumanoidRootPart"), m:FindFirstChildOfClass("Humanoid")
      if root and h and h.Health > 0 and (root.Position - center).Magnitude <= 650 then
        target = m
        break
      end
    end
  end
  if target then
    CDK.pirateWaitAt = nil
    setMod("CDK", "ATIVO", "Pirate Raid: " .. target.Name .. " (Tushita trial 2)")
    CDK.kill(target, target.Name, 30)
    CDK.invalidate()
    return true
  end

  local seen = CDK.pirateSeenAt
  local announced = (seen > 0) and ((os.time() - seen) < 300)
  if CDK.dist(center) <= 400 then CDK.pirateWaitAt = CDK.pirateWaitAt or os.clock() end
  local waited = CDK.pirateWaitAt and ((os.clock() - CDK.pirateWaitAt) >= 10)
  if waited and not announced then
    setMod("CDK", "AGUARDA", "Hop p/ Pirate Raid (Tushita trial 2)")
    if apiHop("pirate", "Pirate Raid | CDK Tushita trial 2") then
      CDK.pirateWaitAt = nil
      CDK.invalidate()
      return true
    end
  end
  setMod("CDK", "AGUARDA", "Esperando Pirate Raid no Castle on the Sea (Tushita trial 2)")
  if CDK.dist(center) > 30 then
    CDK.go(CFrame.new(center), 45)
  else
    task.wait(1)
  end
  return true
end

function CDK.cakeQueen()
  if CDK.isMyDimension("Heavenly Dimension") then
    CDK.doDimension("Heavenly Dimension")
    return true
  end
  local boss = findEnemy({"Cake Queen"})
  if not boss then
    if CDK.dist(CDK.POS.CakeQueen) > 350 then
      setMod("CDK", "ATIVO", "Procurando Cake Queen (Ice Cream Island)")
      CDK.go(CDK.POS.CakeQueen, 60)
      return true
    end
    setMod("CDK", "AGUARDA", "Hop p/ Cake Queen (Tushita trial 3)")
    serverHop("Cake Queen Find")
    task.wait(2)
    return true
  end

  if not CDK.ensureTrial("Good") then
    CDK.invalidate()
    return true
  end
  setMod("CDK", "ATIVO", "Cake Queen (Tushita trial 3)")
  CDK.kill(boss, "Cake Queen", 300, nil, function()
    return (os.time() - CDK.torchAt) >= 10 and not CDK.isMyDimension("Heavenly Dimension")
  end)

  local w0 = os.clock()
  while running() and not CDK.isMyDimension("Heavenly Dimension") and (os.time() - CDK.torchAt) >= 10 and (os.clock() - w0) < 8 do
    task.wait(0.25)
  end
  if (not CDK.isMyDimension("Heavenly Dimension")) and (os.time() - CDK.torchAt) >= 10 then
    CDK.invalidate()
    return true
  end
  CDK.doDimension("Heavenly Dimension")
  return true
end

function CDK.forestPirate()
  CDK.equip("Yama")
  local pirate = nearestAny({"Forest Pirate"})
  local cf = CDK.POS.ForestPirate
  local regs = CDK.getRegions("Forest Pirate")
  if regs and regs[1] then cf = regs[1] end
  if pirate then
    local root = pirate:FindFirstChild("HumanoidRootPart")
    if root then cf = root.CFrame * CFrame.new(0, 0, 2) end
  end
  setMod("CDK", "ATIVO", "Forest Pirate (Yama trial 1)")
  CDK.go(cf, 30, function() return CDK.dist(cf) < 6 end)
  task.wait(0.2)
  CDK.invalidate()
  return true
end

function CDK.hazeMon()
  local qh = LP:FindFirstChild("QuestHaze")
  if not qh then return nil end
  local list = {}
  for _, v in ipairs(qh:GetChildren()) do
    if v:IsA("ValueBase") and (tonumber(v.Value) or 0) > 0 then table.insert(list, v) end
  end
  table.sort(list, function(a, b)
    local pa, pb = a:GetAttribute("Position"), b:GetAttribute("Position")
    local da = (typeof(pa) == "Vector3") and CDK.dist(pa) or 999999
    local db = (typeof(pb) == "Vector3") and CDK.dist(pb) or 999999
    return da < db
  end)
  return list[1] and list[1].Name or nil
end

function CDK.haze()
  local mon = CDK.hazeMon()
  if not mon then
    setMod("CDK", "AGUARDA", "Esperando alvos do Haze of Misery (Yama trial 2)")
    task.wait(0.5)
    return true
  end
  setMod("CDK", "ATIVO", "Haze of Misery: " .. mon .. " (Yama trial 2)")
  local m = nearestAny({mon})
  if m then
    CDK.patrol = nil
    CDK.kill(m, mon, 30)
  elseif not CDK.patrolFor({mon}) then
    local qh = LP:FindFirstChild("QuestHaze")
    local entry = qh and qh:FindFirstChild(mon)
    local pos = entry and entry:GetAttribute("Position")
    if typeof(pos) == "Vector3" then
      CDK.go(CFrame.new(pos + Vector3.new(0, 30, 0)), 30, function() return nearestAny({mon}) ~= nil end)
    else
      task.wait(0.5)
    end
  end
  CDK.invalidate()
  return true
end

function CDK.rollBones()
  invRefresh(false)
  local cur = count("Bones")
  if cur < 50 or os.time() < CDK.bonesCooldown then return false end
  local ok, live, _, rollsLeft = pcall(CommF.InvokeServer, CommF, "Bones", "Check")
  if not ok then
    CDK.bonesCooldown = os.time() + 20
    return false
  end
  live = tonumber(live)
  if (live or cur) >= 50 and rollsLeft ~= nil and tonumber(rollsLeft) ~= 0 then
    setMod("CDK", "ATIVO", "Rolando Bones p/ Hallow Essence (Yama trial 3)")
    rcall("Bones", "Buy", 1, 1)
    task.wait(0.3)
    invRefresh(true)
    return true
  end
  CDK.bonesCooldown = os.time() + 120
  return false
end

function CDK.summonSoulReaper()
  setMod("CDK", "ATIVO", "Invocando Soul Reaper (Hallow Essence)")
  CDK.equip("Hallow Essence")
  local map = workspace:FindFirstChild("Map")
  local hc = map and map:FindFirstChild("Haunted Castle")
  local sum = hc and hc:FindFirstChild("Summoner")
  local det = sum and sum:FindFirstChild("Detection")
  local cf = (det and det:IsA("BasePart") and det.CFrame) or CDK.POS.Summoner
  if CDK.dist(cf) >= 20 then
    CDK.go(cf, 60, function() return CDK.dist(cf) < 20 end)
    return true
  end
  local r, c = hrp(), char()
  if det and r and type(firetouchinterest) == "function" then
    pcall(function()
      firetouchinterest(r, det, 0)
      task.wait(0.1)
      firetouchinterest(r, det, 1)
      local he = c and c:FindFirstChild("Hallow Essence")
      local handle = he and he:FindFirstChild("Handle")
      if handle then
        firetouchinterest(handle, det, 0)
        task.wait(0.1)
        firetouchinterest(handle, det, 1)
      end
    end)
  end
  task.wait(0.5)
  invRefresh(true)
  return true
end

function CDK.soulReaper()
  if CDK.isMyDimension("Hell Dimension") then
    CDK.doDimension("Hell Dimension")
    return true
  end
  local boss = findEnemy({"Soul Reaper"})
  if not boss then
    if CDK.tool("Hallow Essence") then return CDK.summonSoulReaper() end
    setMod("CDK", "AGUARDA", "Hop p/ Soul Reaper (Yama trial 3)")
    if apiHop("soulreaper", "Soul Reaper | CDK Yama trial 3") then
      CDK.invalidate()
      return true
    end
    if CDK.rollBones() then return true end
    setMod("CDK", "ATIVO", "Farm de Bones p/ Hallow Essence (Yama trial 3)")
    return CDK.farmNames(CDK.BONE_MOBS, 30, function()
      return (not findEnemy({"Soul Reaper"})) and (not CDK.tool("Hallow Essence"))
    end)
  end

  if not CDK.ensureTrial("Evil") then
    CDK.invalidate()
    return true
  end
  local t0 = os.clock()
  while running() and not CDK.isMyDimension("Hell Dimension") and (os.time() - CDK.torchAt) >= 100 and (os.clock() - t0) < 95 do
    local sr = findEnemy({"Soul Reaper"})
    if not sr then break end
    setMod("CDK", "ATIVO", "Deixando o Soul Reaper levar a Hell Dimension")
    local root = sr:FindFirstChild("HumanoidRootPart")
    local cf = (root and (root.CFrame * CFrame.new(0, 0, 3))) or sr:GetPivot()
    CDK.go(cf, 2)
    task.wait(0.1)
  end
  if (not CDK.isMyDimension("Hell Dimension")) and (os.time() - CDK.torchAt) >= 10 then
    CDK.invalidate()
    task.wait(1)
    return true
  end
  CDK.doDimension("Hell Dimension")
  return true
end

CDK.MASTERY_SWORDS = {"Yama", "Tushita"}
CDK.masteryLogAt = 0

function CDK.swordMastery(name)
  local best = mastery(name)
  local tool = CDK.tool(name)
  local lv = tool and tool:FindFirstChild("Level")
  if lv and lv:IsA("ValueBase") then best = math.max(best, tonumber(lv.Value) or 0) end
  return best
end

function CDK.masteryStep()
  if not (CFG.AutoCDK and CFG.AutoMastery) then return false end
  invRefresh(false)
  if not Inv.ok then return false end
  local goal = CFG.SwordMastery
  if hasItem("Cursed Dual Katana") then
    setMod("TY", "OK", "CDK obtida")
    return false
  end
  if (hasItem("Tushita") or CDK.tool("Tushita")) and (hasItem("Yama") or CDK.tool("Yama")) then
    local tu, ya = math.floor(CDK.swordMastery("Tushita")), math.floor(CDK.swordMastery("Yama"))
    local okBoth = tu >= goal and ya >= goal
    setMod("TY", okBoth and "OK" or "ATIVO", "Tushita " .. tu .. " / Yama " .. ya .. " (meta " .. goal .. ")")
  end
  local pick, pickMas
  for _, name in ipairs(CDK.MASTERY_SWORDS) do
    if hasItem(name) or CDK.tool(name) then
      local m = CDK.swordMastery(name)
      if m < goal then pick, pickMas = name, m break end
    end
  end
  if not pick then return false end

  S.ForceSword = pick
  local lv = level()
  local txt = "Maestria " .. pick .. " " .. math.floor(pickMas) .. "/" .. goal
  if os.clock() - CDK.masteryLogAt > 60 then
    CDK.masteryLogAt = os.clock()
    log(txt .. " (farm com a espada equipada)")
  end

  if CFG.AutoLevel and lv < CFG.MaxLevel then
    setMod("CDK", "ATIVO", txt .. " (junto do level)")
    return false
  end
  if sea ~= 3 and lv >= 1500 then
    setMod("CDK", "ATIVO", "Indo ao Mar 3 (treino de maestria)")
    return travelThrottled(3)
  end
  setMod("CDK", "ATIVO", txt)
  return levelStep(true)
end

function CDK.step()
  if not CFG.AutoCDK then setMod("CDK", "OFF", "") return false end
  invRefresh(false)
  if hasItem("Cursed Dual Katana") then
    setMod("CDK", "OK", "CDK obtida")
    return false
  end
  local need = math.max(CFG.MaxLevel, 2200)
  if level() < need then
    setMod("CDK", "AGUARDA", "Lv " .. level() .. " / " .. need)
    return false
  end
  if not hasItem("Godhuman") then
    setMod("CDK", "FALTA", "Falta Godhuman")
    return false
  end
  local tu, ya = CDK.swordMastery("Tushita"), CDK.swordMastery("Yama")
  local ownsBoth = (hasItem("Tushita") or CDK.tool("Tushita") ~= nil) and (hasItem("Yama") or CDK.tool("Yama") ~= nil)
  local goal = CFG.SwordMastery
  if not ownsBoth then
    setMod("CDK", "FALTA", "Falta espada: Tushita " .. (hasItem("Tushita") and "ok" or "nao") .. ", Yama " .. (hasItem("Yama") and "ok" or "nao"))
    return false
  end
  if tu < goal or ya < goal then
    setMod("CDK", "AGUARDA", "Maestria Tushita " .. math.floor(tu) .. "/" .. goal .. ", Yama " .. math.floor(ya) .. "/" .. goal)
    return false
  end
  if sea ~= 3 then
    setMod("CDK", "ATIVO", "Indo ao Mar 3 (CDK)")
    return travelThrottled(3)
  end
  if CDK.hook == nil then
    CDK.hook = CDK.installNoteHook()
    if not CDK.hook then log("CDK: sem hook de notificacao (hookfunction/Notification); tempos de tocha/scroll ficam inativos") end
  end

  local prog = CDK.progress()
  if not prog then
    setMod("CDK", "AGUARDA", "CDKQuest Progress sem resposta")
    return false
  end
  if prog.Finished == true then
    setMod("CDK", "OK", "Quest finalizada (aguarde inventario)")
    return false
  end
  local good, evil = tonumber(prog.Good), tonumber(prog.Evil)
  local function neg12(v) return v == -2 or v == -1 end

  local cursed = CDK.cursed()
  if not cursed then
    local needsMap = (neg12(good) and neg12(evil)) or good == 3 or evil == 3 or (good == 4 and evil == 4)
    if needsMap then return CDK.streamCursed() end
  end

  if (cursed and cursed:FindFirstChild("Breakable")) or (neg12(good) and neg12(evil)) then
    return CDK.breakCrypt()
  end
  if good == 4 and evil == 4 then return CDK.burnBoss() end

  local side, stage
  for _, k in ipairs({"Good", "Evil"}) do
    local st = CDK.activeStage(prog[k])
    if st then
      side, stage = k, st
      CDK.load((k == "Good") and "Tushita" or "Yama")
      break
    end
  end

  if not side and (good == 3 or evil == 3) then
    return CDK.burn((good == 3) and 1 or 2)
  end

  if not side then
    local order = ((good == 1) and evil and (evil < 4)) and {"Evil", "Good"} or {"Good", "Evil"}
    for _, k in ipairs(order) do
      local v = tonumber(prog[k])
      if v and (((v >= 0) and (v < 3)) or v == -2 or v == -1) then
        side = k
        stage = (v < 0) and 1 or (v + 1)
        if stage ~= 3 then

          if os.clock() - CDK.claimAt < 3 then task.wait(1) return true end
          CDK.claimAt = os.clock()
          setMod("CDK", "ATIVO", "Claim trial " .. k .. " (estagio " .. stage .. ")")
          CDK.ensureTrial(k)
          CDK.invalidate()
          return true
        end
        break
      end
    end
  end

  if not side then
    setMod("CDK", "AGUARDA", "Sem passo pendente (Good " .. tostring(good) .. ", Evil " .. tostring(evil) .. ")")
    task.wait(1)
    return false
  end

  S.Status = "CDK: " .. side .. " estagio " .. stage
  if side == "Good" then
    if stage == 1 then return CDK.boatDealers() end
    if stage == 2 then return CDK.pirateRaid() end
    return CDK.cakeQueen()
  end
  if stage == 1 then return CDK.forestPirate() end
  if stage == 2 then return CDK.haze() end
  return CDK.soulReaper()
end

local tasks = {
  function() return eliteStep() end,
  function() return bossStep() end,
  function() return cakeStep() end,
  function() return fruitStep() end,
  function() return chestStep() end,
  function() return godhumanStep() end,
  function() return tushitaStep() end,
  function() return yamaStep() end,
  function() return CDK.masteryStep() end,
  function() return CDK.step() end,
  function() return sgtStep() end,
  function() return CFG.AutoLevel and levelStep() end,
}

local function cycle()
  S.ForceSword = nil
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
  env.__QFCdkNote = nil
  for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
  pcall(clearBV)
  pcall(function() RunService:Set3dRenderingEnabled(true) end)
  pcall(function() Lighting.GlobalShadows = true end)
  pcall(function()
    local c = char()
    if c then
      for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then p.CanCollide = true end
      end
    end
  end)
  pcall(function() gui:Destroy() end)
end
