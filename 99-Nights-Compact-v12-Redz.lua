local Library, Window

local function path(r, ...)
	for _, n in ipairs({ ... }) do if not r then return nil end r = r:FindFirstChild(n) end
	return r
end

if not game:IsLoaded() then game.Loaded:Wait() end

do
	local checks = {
		{ "workspace.Items", "Items" }, { "workspace.Characters", "Characters" },
		{ "MainFire", "Map", "Campground", "MainFire" }, { "CraftingBench", "Map", "Campground", "CraftingBench" },
		{ "MissingKids", "Map", "MissingKids" }, { "NoticeBoard", "Map", "Campground", "NoticeBoard" },
		{ "Stronghold", "Map", "Landmarks", "Stronghold" }, { "Biofuel Processor", "Structures", "Biofuel Processor" },
	}
	local remotes = { "RequestStartDraggingItem", "StopDraggingItem", "RequestOpenItemChest", "ToolDamageObject", "EquipItemHandle", "UnequipItemHandle", "RequestConsumeItem", "RequestBagStoreItem", "RequestBagDropItem", "RequestBurnItem", "RequestScrapItem" }
	local missing = {}
	for _, c in ipairs(checks) do
		if not path(workspace, unpack(c, 2)) then table.insert(missing, c[1]) end
	end
	local re = game:GetService("ReplicatedStorage"):FindFirstChild("RemoteEvents")
	for _, n in ipairs(remotes) do
		if not (re and re:FindFirstChild(n)) then table.insert(missing, "remote " .. n) end
	end
	local name = "Desconhecido"
	if identifyexecutor then
		local ok, a = pcall(identifyexecutor)
		if ok and a then name = tostring(a) end
	end
	print(("[99 Nights] executor: %s | loadstring %s | Drawing %s | isnetworkowner %s"):format(name, tostring(loadstring ~= nil), tostring(Drawing ~= nil), tostring(isnetworkowner ~= nil)))
	if #missing > 0 then warn("[99 Nights] não achei agora: " .. table.concat(missing, ", ")) end
end

local okUi, ui = pcall(function()
	return loadstring(game:HttpGet("https://raw.githubusercontent.com/tlredz/Library/main/redz-V5-remake/main.luau"))()
end)
if not (okUi and type(ui) == "table") then
	warn("[99 Nights] Falha ao baixar a Redz UI: " .. tostring(ui))
	error("Redz UI failed: " .. tostring(ui))
end
Library = ui

local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Rep = game:GetService("ReplicatedStorage")
local Tween = game:GetService("TweenService")
local Light = game:GetService("Lighting")
local VU = game:GetService("VirtualUser")
local UIS = game:GetService("UserInputService")
local TPS = game:GetService("TeleportService")
local HttpS = game:GetService("HttpService")
local WS = workspace
local lp = Players.LocalPlayer

local on, ids, conns, cleanups = {}, {}, {}, {}
local turbo = false
local tweenSpeed = 200 -- studs/s for every rescue tween, set by the Quantum slider
local debugOn = false
local function dbg(...) if debugOn then print(...) end end

local function root() local c = lp.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function hum() local c = lp.Character return c and c:FindFirstChildOfClass("Humanoid") end
local function remote(n) local f = Rep:FindFirstChild("RemoteEvents") return f and f:FindFirstChild(n) end
local function items() return WS:FindFirstChild("Items") end
local function chars() return WS:FindFirstChild("Characters") end
local function bpart(m) if m:IsA("BasePart") then return m end return m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true) end
local function note(t, c) pcall(function() Window:Notify({ Title = t, Content = c, Duration = 3 }) end) end

local warned = {}
local function warnOnce(k, msg)
	if os.clock() - (warned[k] or -999) < 30 then return end
	warned[k] = os.clock()
	warn("[" .. k .. "] " .. msg)
	note(k, msg)
end

local function toSet(l) local s = {} for _, v in ipairs(l) do s[v] = true end return s end
local function pickSet(v)
	local out = {}
	if type(v) == "string" then
		if v ~= "" then out[v] = true end
	elseif type(v) == "table" then
		for k, e in pairs(v) do
			if e == true and type(k) == "string" then out[k] = true
			elseif type(e) == "string" then out[e] = true end
		end
	end
	return out
end

local function mapFolders()
	local out = {}
	for _, fn in ipairs({ "Foliage", "Landmarks" }) do
		local f = path(WS, "Map", fn)
		if f then table.insert(out, f) end
	end
	return out
end
local function stripTag(inst, tag)
	for _, n in ipairs({ tag, tag .. "Tag" }) do
		local x = inst:FindFirstChild(n)
		if x then x:Destroy() end
	end
end

local function loop(flag, dt, fn)
	local id = (ids[flag] or 0) + 1
	ids[flag] = id
	task.spawn(function()
		while on[flag] and ids[flag] == id do
			local ok, err = pcall(fn)
			if not ok then warn("[" .. flag .. "] " .. tostring(err)) end
			task.wait(dt)
		end
	end)
end

local function bind(flag, dt, fn)
	return function(s) on[flag] = s if s then loop(flag, dt, fn) end end
end

local function listen(key, signal, fn)
	if conns[key] then conns[key]:Disconnect() end
	conns[key] = signal:Connect(fn)
end

local function drop(key) if conns[key] then conns[key]:Disconnect() conns[key] = nil end end

local function campfireCF()
	local f = path(WS, "Map", "Campground", "MainFire")
	return f and f:GetPivot() or CFrame.new(0, 11, 0)
end

local function pull(i, cf)
	local d, s = remote("RequestStartDraggingItem"), remote("StopDraggingItem")
	if not (d and s) then return false end
	local w = turbo and 0.02 or 0.06
	for attempt = 1, 3 do
		if not i.Parent then return attempt > 1 end
		local pp = i.PrimaryPart or bpart(i)
		if not pp then return false end
		d:FireServer(i)
		if isnetworkowner then
			local t0 = os.clock()
			while os.clock() - t0 < 0.6 do
				local ok, own = pcall(isnetworkowner, pp)
				if not ok or own then break end
				d:FireServer(i)
				task.wait(0.05)
			end
		else
			task.wait(w)
		end
		i:PivotTo(cf)
		task.wait(w)
		s:FireServer(i)
		task.wait(0.12)
		if not i.Parent then return true end
		local q = i.PrimaryPart or bpart(i)
		if q and (q.Position - cf.Position).Magnitude < 40 then return true end
	end
	return false
end

local weaponNames = { "Old Axe", "Good Axe", "Strong Axe", "Chainsaw", "Spear" }
local sessionSeq = 0
local function sessionId()
	sessionSeq += 1
	return sessionSeq .. "_" .. math.abs(lp.UserId)
end

local function weapon()
	local c = lp.Character
	local th = c and c:FindFirstChild("ToolHandle")
	local oi = th and th:FindFirstChild("OriginalItem")
	if oi and oi.Value and (th:GetAttribute("WeaponDamage") ~= nil or th:GetAttribute("WeaponResourceDamage") ~= nil) then return oi.Value end
	local inv = lp:FindFirstChild("Inventory")
	if not inv then return end
	for _, n in ipairs(weaponNames) do
		local t = inv:FindFirstChild(n)
		if t then return t end
	end
end

local busy = setmetatable({}, { __mode = "k" })

local function strike(targets, dist)
	local hrp, tool = root(), weapon()
	local dmg, equip = remote("ToolDamageObject"), remote("EquipItemHandle")
	if not (hrp and tool and dmg) then
		warnOnce("Aura", (hrp and "" or "sem HumanoidRootPart; ") .. (tool and "" or "nenhuma arma compatível no Inventory; ") .. (dmg and "" or "remote ToolDamageObject não encontrado"))
		return
	end
	if equip then
		local th = lp.Character and lp.Character:FindFirstChild("ToolHandle")
		local oi = th and th:FindFirstChild("OriginalItem")
		if not (oi and oi.Value == tool) then equip:FireServer("FireAllClients", tool) end
	end
	for _, m in ipairs(targets) do
		local p = m.Parent and bpart(m)
		if p and not busy[m] and (p.Position - hrp.Position).Magnitude <= dist then
			busy[m] = true
			local call = function()
				pcall(function() dmg:InvokeServer(m, tool, sessionId(), hrp.CFrame) end)
				busy[m] = nil
			end
			if turbo then task.spawn(call) else call() end
		end
	end
end

Window = Library:MakeWindow({ Title = "99 Nights | Compact", SubTitle = "Hacking Everything", ScriptFolder = "99NightsCompact" })
pcall(function() Window:NewMinimizer({ KeyCode = Enum.KeyCode.RightShift }):CreateMobileMinimizer({}) end)

-- Adaptador: a Redz usa AddToggle/AddSlider/... com outros campos; o resto do script segue chamando tab:Toggle(...) etc.
local wrapTab = (function()
local function nz(s) if s == nil or s == "" then return nil end return s end
local function anySelected(v)
	if type(v) ~= "table" then return v ~= nil and v ~= "" end
	for _, e in pairs(v) do if e == true or type(e) == "string" then return true end end
	return false
end
-- A Redz chama o callback com o valor padrão logo após criar o elemento; ignora essa primeira chamada.
local function skipInit(cb, isDefault)
	cb = cb or function() end
	local born, armed = os.clock(), true
	return function(v)
		if armed then
			armed = false
			if os.clock() - born < 2 and isDefault(v) then return end
		end
		return cb(v)
	end
end
local function wrapTab(tab)
	local P = {}
	function P:Toggle(c)
		local def = c.Default == true
		return tab:AddToggle({ Name = c.Title, Desc = nz(c.Desc), Default = def,
			Callback = skipInit(c.Callback, function(v) return v == def end) })
	end
	function P:Button(c)
		return tab:AddButton({ Name = c.Title, Desc = nz(c.Desc), Callback = c.Callback or function() end })
	end
	function P:Slider(c)
		local r = c.Value
		return tab:AddSlider({ Name = c.Title, Min = r.Min, Max = r.Max, Increment = c.Step or 1, Default = r.Default,
			Callback = skipInit(c.Callback, function(v) return v == r.Default end) })
	end
	function P:Dropdown(c)
		local multi, def = c.Multi == true, c.Value
		if type(def) == "table" then
			if multi then def = def[1] ~= nil and def or nil else def = def[1] end
		end
		return tab:AddDropdown({ Name = c.Title, Desc = nz(c.Desc), Options = c.Values, MultiSelect = multi, Default = def,
			Callback = skipInit(c.Callback, function(v)
				if multi then return not anySelected(v) end
				return v == def
			end) })
	end
	function P:Input(c)
		return tab:AddTextBox({ Name = c.Title, Desc = nz(c.Desc), Default = c.Value or "", PlaceholderText = c.Placeholder, Callback = c.Callback })
	end
	function P:Section(title)
		return tab:AddSection(title)
	end
	function P:Paragraph(c)
		return tab:AddParagraph(c.Title, nz(c.Desc))
	end
	return P
end
return wrapTab
end)()

local T = {}
for _, d in ipairs({ { "Quantum", "Quantum" }, { "Main", "Principal" }, { "Bring", "Trazer" }, { "Combat", "Combate" }, { "ESP", "ESP" }, { "Player", "Jogador" }, { "Collect", "Coleta" }, { "Build", "Construir" }, { "Misc", "Diversos" } }) do
	T[d[1]] = wrapTab(Window:MakeTab({ Title = d[2] }))
end

local function toggle(tab, title, desc, cb)
	return tab:Toggle({ Title = title, Desc = desc, Default = false, Callback = cb })
end
local function button(tab, title, desc, cb)
	return tab:Button({ Title = title, Desc = desc, Callback = cb })
end
local function slider(tab, title, min, max, def, cb)
	return tab:Slider({ Title = title, Step = 1, Value = { Min = min, Max = max, Default = def }, Callback = cb })
end

---------------------------------------------------------------- Main
local savedDays
T.Main:Section("Painel")
local hudPara = T.Main:Paragraph({ Title = "Status do jogo", Desc = "Carregando" })
T.Main:Section("Automação")
toggle(T.Main, "Auto Dias", "Gira pelo mapa na altura 100", function(s)
	drop("days")
	local hrp = root()
	if s and hrp then
		savedDays = hrp.CFrame
		local a = 0
		listen("days", Run.RenderStepped, function(dt)
			local r = root()
			if not r then return end
			a += dt
			r.CFrame = CFrame.new(Vector3.new(math.cos(a) * 150, 100, math.sin(a) * 150), Vector3.new(0, 100, 0))
		end)
	elseif savedDays and hrp then
		hrp.CFrame = savedDays
	end
end)

local savedBunny
toggle(T.Main, "Matar Coelho Automático", "Segue e ataca o Coelho", function(s)
	drop("bunny")
	local hrp = root()
	if s and hrp then
		savedBunny = hrp.CFrame
		listen("bunny", Run.Heartbeat, function()
			local r, c = root(), chars()
			local b = c and c:FindFirstChild("Bunny")
			local p = b and bpart(b)
			if r and p then
				r.CFrame = r.CFrame:Lerp(p.CFrame * CFrame.new(0, 0, -2), 0.3)
				strike({ b }, 60)
			end
		end)
	elseif savedBunny and hrp then
		hrp.CFrame = savedBunny
	end
end)

local chestNames = toSet({ "Item Chest", "Item Chest2", "Item Chest3", "Item Chest4", "Item Chest5", "Item Chest6", "Alien Chest", "Stronghold Diamond Chest" })
local openChests
T.Main:Section("Baús")
button(T.Main, "Abrir todos os baús", "Vai até cada baú de workspace.Items e abre", function() task.spawn(function() openChests() end) end)
toggle(T.Main, "Auto Baú", "Abre os baús automaticamente (confere a cada 10 s, repete o mesmo baú só após 30 s)", bind("chest", 10, function() openChests("chest") end))

local function persist(x) pcall(function() x.ModelStreamingMode = Enum.ModelStreamingMode.Persistent end) end
task.spawn(function()
	local fire = path(WS, "Map", "Campground", "MainFire")
	if fire then persist(fire) end
	for _, f in ipairs({ items(), path(WS, "Map", "Landmarks") }) do
		if f then
			for _, x in ipairs(f:GetChildren()) do persist(x) end
			listen("persist" .. f.Name, f.ChildAdded, persist)
		end
	end
end)

local childNames = { "Lost Child", "Lost Child2", "Lost Child3", "Lost Child4" }
local kidKeys = { ["Lost Child"] = "DinoKid", ["Lost Child2"] = "KrakenKid", ["Lost Child3"] = "SquidKid", ["Lost Child4"] = "KoalaKid" }
local function sack()
	local inv = lp:FindFirstChild("Inventory")
	if not inv then return end
	for _, t in ipairs(inv:GetChildren()) do if t.Name:find("Sack") then return t end end
end

local holdAnchor = false
local function releaseRoot()
	local r = root()
	if r then r.Anchored = false r.AssemblyLinearVelocity = Vector3.zero end
end
local function tweenTo(cf)
	local r = root()
	if not r then return false end
	local dur = math.max(0.1, (r.Position - cf.Position).Magnitude / tweenSpeed)
	r.Anchored = true
	local t = Tween:Create(r, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = cf })
	t:Play()
	local t0 = os.clock()
	while t.PlaybackState == Enum.PlaybackState.Playing and os.clock() - t0 < dur + 3 do task.wait(0.1) end
	if not holdAnchor then releaseRoot() end
	return root() ~= nil
end

local function grinderCF()
	local bench = path(WS, "Map", "Campground", "CraftingBench")
	if bench then return bench:GetPivot() end
	warnOnce("Moedor", "Map.Campground.CraftingBench não encontrado")
end

local CS = game:GetService("CollectionService")
local function chestOpened(m)
	for k in pairs(m:GetAttributes()) do if tostring(k):find("Opened") then return true end end
	return false
end
local function chestList()
	local out, seen = {}, {}
	local function add(m)
		if m:IsA("Model") and not seen[m] and m:IsDescendantOf(WS) then seen[m] = true table.insert(out, m) end
	end
	for _, m in ipairs(CS:GetTagged("Chest")) do add(m) end
	local f = items()
	if f then for _, m in ipairs(f:GetChildren()) do if chestNames[m.Name] then add(m) end end end
	return out
end
local lastTry = setmetatable({}, { __mode = "k" })
local function openChestsInner(flag)
	local rem = remote("RequestOpenItemChest")
	if not rem then warnOnce("Baús", "remote RequestOpenItemChest não encontrado") return 0 end
	local r0 = root()
	if not r0 then return 0 end
	local home, n, moved, total = r0.CFrame, 0, false, 0
	for _, v in ipairs(chestList()) do
		if flag and not on[flag] then break end
		if not chestOpened(v) and not (lastTry[v] and os.clock() - lastTry[v] < 30) then
			total += 1
			local r = root()
			if not r then break end
			local pos = v:GetPivot().Position
			if (r.Position - pos).Magnitude > 20 then
				moved = true
				tweenTo(CFrame.new(pos + Vector3.new(0, 5, 0)))
				task.wait(0.2)
			end
			lastTry[v] = os.clock()
			local ok, err = pcall(function()
				if rem:IsA("RemoteFunction") then rem:InvokeServer(v) else rem:FireServer(v) end
			end)
			if ok then n += 1 else warn("[Baús] " .. tostring(err)) end
			task.wait(0.5)
			dbg("[Baús]", v.Name, chestOpened(v) and "abriu" or "disparado, sem atributo Opened ainda")
		end
	end
	if moved then tweenTo(home) end
	dbg("[Baús] fechados encontrados:", total, "disparados:", n)
	return n
end
openChests = function(flag)
	holdAnchor = true
	local ok, res = pcall(openChestsInner, flag)
	holdAnchor = false
	releaseRoot()
	if not ok then warn("[Baús] " .. tostring(res)) return 0 end
	return res
end

local function bagKid(kid, name)
	local sk, store, equip = sack(), remote("RequestBagStoreItem"), remote("EquipItemHandle")
	if not (sk and store and equip) then return false end
	local function inBag()
		local b = lp:FindFirstChild("ItemBag")
		return b and b:FindFirstChild(name) ~= nil
	end
	for _ = 1, 3 do
		if inBag() then return true end
		local head = kid:FindFirstChild("Head")
		local pp = head and head:FindFirstChild("ProximityAttachment") and head.ProximityAttachment:FindFirstChild("ProximityInteraction")
		if pp then
			dbg("[Rescue]", name, "prompt range", pp.MaxActivationDistance, "enabled", pp.Enabled)
			pp.HoldDuration = 0
			pcall(function() pp:InputHoldBegin() end)
		else
			equip:FireServer("FireAllClients", sk)
			pcall(function() store:InvokeServer(sk, kid) end)
		end
		task.wait(0.7)
	end
	if inBag() then return true end
	local names, b = {}, lp:FindFirstChild("ItemBag")
	if b then for _, c in ipairs(b:GetChildren()) do table.insert(names, c.Name) end end
	dbg("[Rescue]", name, "not in ItemBag after 3 tries; bag contents:", #names > 0 and table.concat(names, ", ") or "empty")
	return false
end

local function dropKids(sk)
	local drop, bag = remote("RequestBagDropItem"), lp:FindFirstChild("ItemBag")
	if not (drop and bag and sk) then return end
	for _, k in ipairs(bag:GetChildren()) do
		if k.Name:find("Lost Child") then
			local r = root()
			k:SetAttribute("LastOwner", lp.UserId)
			k:SetAttribute("LastDropTime", time())
			if r then k:PivotTo(r.CFrame * CFrame.new(1, 0, -3)) end
			k.Parent = items() or WS
			drop:FireServer(sk, k, #bag:GetChildren() <= 1)
			task.wait(0.8)
		end
	end
end

local function rlog(...) dbg("[Rescue]", ...) end

local function approach(name, kid)
	for try = 1, 3 do
		local p = kid.Parent and bpart(kid)
		if not p then return false end
		tweenTo(p.CFrame + Vector3.new(0, 3, 0))
		task.wait(0.5)
		local r = root()
		local d = r and (r.Position - p.Position).Magnitude
		rlog(name, ("approach %d: distance to kid %.1f"):format(try, d or -1))
		if d and d <= 8 then return true end
	end
	return false
end

local rescueMode = "Mochila"
local function rescueInner(name, dest)
	local key = kidKeys[name]
	local tracker = key and path(WS, "Map", "Campground", "NoticeBoard", "MissingKidTracker", key)
	if tracker and tracker:GetAttribute("Found") then rlog(name, "already found") return true end
	rlog(name, "start; sack:", sack() and sack().Name or "none")
	local r = root()
	if not r then return false end
	local back = dest or (campfireCF() + Vector3.new(0, 8, 0))
	local kid = chars() and chars():FindFirstChild(name)
	if not kid then
		local mk = path(WS, "Map", "MissingKids")
		local loc = mk and key and mk:GetAttribute(key)
		if typeof(loc) ~= "Vector3" then rlog(name, "no MissingKids location") return false end
		rlog(name, "not streamed, going to", loc)
		pcall(function() lp:RequestStreamAroundAsync(loc, 5) end)
		tweenTo(CFrame.new(loc + Vector3.new(0, 40, 0)))
		pcall(function() lp:RequestStreamAroundAsync(loc, 5) end)
		local t0 = os.clock()
		while not kid and os.clock() - t0 < 12 do
			task.wait(0.3)
			kid = chars() and chars():FindFirstChild(name)
		end
	end
	local p = kid and bpart(kid)
	if not p then rlog(name, "kid never appeared") tweenTo(back) return false end
	rlog(name, "kid at", p.Position, "modo:", rescueMode)
	if rescueMode ~= "Mochila" then
		tweenTo(p.CFrame + Vector3.new(0, 3, 0))
		task.wait(15)
		tweenTo(back)
		return true
	end
	if not approach(name, kid) then
		rlog(name, "could not get next to the kid, aborting this try")
		tweenTo(back)
		return false
	end
	task.wait(0.8)
	local sk = sack()
	local bagged = sk and bagKid(kid, name)
	rlog(name, "bagged:", bagged and true or false)
	tweenTo(back)
	if not bagged then return false end
	task.wait(1)
	dropKids(sk)
	return true
end
local function rescue(name, dest)
	holdAnchor = true
	local ok, res = pcall(rescueInner, name, dest)
	holdAnchor = false
	releaseRoot()
	if not ok then warn("[Rescue] " .. tostring(res)) return false end
	return res
end
local function fetchChild(name)
	task.spawn(function() if not rescue(name) then note("Criança perdida", name .. " não foi encontrada ou não deu para pegar") end end)
end
T.Main:Section("Crianças perdidas")
for _, n in ipairs(childNames) do
	button(T.Main, "Resgatar " .. n, "Encontra, coloca na mochila e leva até a fogueira", function() fetchChild(n) end)
end

local foods = toSet({ "Cooked Morsel", "Cooked Steak", "Berry", "Carrot", "Apple" })
local eatBelow = 0.9
local function eatTick()
	local bar = path(lp, "PlayerGui", "Interface", "StatBars", "HungerBar", "Bar")
	local c, f = remote("RequestConsumeItem"), items()
	if not (bar and c and f and bar.Size.X.Scale < eatBelow) then return end
	local pick
	for _, i in ipairs(f:GetChildren()) do
		if i.Name == "Cooked Morsel" then pick = i break end
		if foods[i.Name] then pick = pick or i end
	end
	if pick then c:InvokeServer(pick) end
end
T.Main:Section("Comida")
toggle(T.Main, "Comer Automático", "Come quando a barra de fome está abaixo do valor do controle", bind("eat", 2, eatTick))
slider(T.Main, "Comer abaixo de (%)", 10, 100, 90, function(v) eatBelow = v / 100 end)

button(T.Main, "Cozinhar comida", "Joga Morsel e Steak crus na fogueira", function()
	task.spawn(function()
		local f = items()
		if not f then return end
		local cf = campfireCF() * CFrame.new(0, 8, 0)
		local n = 0
		for _, i in ipairs(f:GetChildren()) do
			if i:IsA("Model") and (i.Name == "Morsel" or i.Name == "Steak") then pull(i, cf) n += 1 end
		end
		note("Cozinhar", n > 0 and (n .. " itens enviados à fogueira") or "Nenhum Morsel ou Steak encontrado")
	end)
end)

---------------------------------------------------------------- Bring / ESP
local groups = {
	{ "Combustível", { "Log", "Coal", "Oil Barrel", "Fuel Canister", "Cultist", "Bear Corpse", "Alpha Wolf Corpse", "Wolf Corpse", "Crossbow Cultist" }, Color3.fromRGB(255, 215, 0) },
	{ "Metal", { "Bolt", "Sheet Metal", "UFO Junk", "UFO Component", "Broken Fan", "Broken Radio", "Broken Microwave", "Tyre", "Metal Chair", "Old Car Engine", "Cultist Experiment", "Washing Machine", "Cultist Prototype", "UFO Scrap" }, Color3.fromRGB(255, 80, 80) },
	{ "Comida", { "Steak", "Morsel", "Carrot", "Berry", "Apple", "BBQ Ribs", "Candy Apple", "Cotton Candy", "Chili", "Lava Eel", "Candy Corn", "Stew", "Corn", "Pumpkin", "Casserole", "Berry Juice", "Ribs", "Cake", "Hearty Stew", "Shark", "Swordfish", "Eel", "Char", "Mackerel", "Salmon", "Clownfish" }, Color3.fromRGB(80, 255, 80) },
	{ "Munição", { "Revolver Ammo", "Rifle Ammo", "Shotgun Ammo" }, Color3.fromRGB(80, 180, 255) },
	{ "Ferramentas", { "Bandage", "Rifle", "Revolver", "Laser Cannon", "Ray Gun", "Laser Sword", "Katana", "Strong Flashlight", "Old Flashlight" }, Color3.fromRGB(200, 120, 255) },
}

local bring = {
	cats = {}, all = false, custom = {}, mobs = {}, dest = "Eu", fixed = nil,
	ok = 0, fail = 0, range = 5000, batch = 20, interval = 0.25, nearest = true, temp = false, spread = true,
	method = "Ultra", perItem = 100, noLimit = false, height = 20, keepDrag = false, freezeCam = true, landmarks = false,
}

local cats = {}
for k, v in pairs({
	["Combustível"] = { "Sapling", "Feather", "Log", "Chair", "Coal", "Fuel Canister", "Oil Barrel", "Biofuel" },
	["Sucata e peças"] = { "Bolt", "Tyre", "Sheet Metal", "Old Radio", "Broken Fan", "Broken Microwave", "Washing Machine", "Old Car Engine", "UFO Scrap", "UFO Component", "UFO Junk", "Cultist Gem", "Gem of the Forest" },
	["Comida"] = { "Carrot", "Mackerel", "Salmon", "Berry", "Ribs", "Stew", "Steak Dinner", "Morsel", "Steak", "Corn", "Cooked Morsel", "Cooked Steak", "Chilli", "Apple", "Cake" },
	["Cura"] = { "MedKit", "Bandage" },
	["Armas e armaduras"] = { "Infernal Sword", "Morningstar", "Crossbow", "Laser Sword", "Raygun", "Ice Axe", "Ice Sword", "Chainsaw", "Strong Axe", "Spear", "Good Axe", "Revolver", "Rifle", "Tactical Shotgun", "Revolver Ammo", "Rifle Ammo", "Alien Armour", "Frog Boots", "Leather Body", "Iron Body", "Thorn Body", "Riot Shield" },
	["Outros"] = { "Purple Fur Tuft", "Feather", "Wildfire", "Sacrifice Totem", "Old Rod", "Flower", "Coin Stack", "Giant Sack", "Good Sack", "Seed Box", "Chainsaw", "Old Flashlight", "Strong Flashlight", "Bunny Foot", "Wolf Pelt", "Bear Pelt", "Arctic Fox Pelt", "Alpha Wolf Pelt", "Polar Bear Pelt", "Bear Corpse", "Gem of the Forest Fragment", "Diamond", "Defense Blueprint" },
	["Meteoro"] = { "Raw Obsidiron Ore", "Gold Shard", "Meteor Shard", "Scalding Obsidiron Ingot" },
}) do cats[k] = toSet(v) end
local catNames = {}
for k in pairs(cats) do table.insert(catNames, k) end
table.sort(catNames)

local mobNames = { "Alpha Wolf", "Bear", "Wolf", "Bunny", "Cultist", "Crossbow Cultist", "Alien", "Jungle Cultist", "Darkstring Cultist", "Shadow Cultist", "Brutal Cultist", "Juggernaut Cultist" }

local function destCF()
	local d = bring.dest
	if d == "Eu" then local r = root() return r and r.CFrame * CFrame.new(0, 3, 0) end
	if d == "Ponto fixo" then return bring.fixed end
	local fire = campfireCF()
	if d == "Fogueira" then return fire * CFrame.new(0, bring.height, 0) end
	if d == "Estoque" then return fire * CFrame.new(20, 3, 0) end
	if d == "Moedor" then return grinderCF() end
end

local function wanted(name)
	if chestNames[name] then return false end
	if bring.all then return true end
	for c in pairs(bring.cats) do if cats[c] and cats[c][name] then return true end end
	local l = name:lower()
	for _, term in ipairs(bring.custom) do if l:find(term, 1, true) then return true end end
	return false
end

local function candidates(hrp, dcf)
	local list = {}
	local function scan(folder, isMob)
		if not folder then return end
		for _, i in ipairs(folder:GetChildren()) do
			if i:IsA("Model") and not busy[i] and (isMob or i:GetAttribute("LockedMessage") == nil) and ((isMob and bring.mobs[i.Name]) or (not isMob and wanted(i.Name))) then
				local pos = i:GetPivot().Position
				local d = (pos - hrp.Position).Magnitude
				if d <= bring.range and (pos - dcf.Position).Magnitude > 14 then table.insert(list, { i, d, isMob }) end
			end
		end
	end
	scan(items(), false)
	if bring.temp then scan(Rep:FindFirstChild("TempStorage"), false) end
	if bring.landmarks then scan(path(WS, "Map", "Landmarks"), false) end
	if next(bring.mobs) then scan(chars(), true) end
	if bring.nearest then table.sort(list, function(a, b) return a[2] < b[2] end) end
	if not bring.noLimit then
		local per, out = {}, {}
		for _, e in ipairs(list) do
			local nm = e[1].Name
			per[nm] = (per[nm] or 0) + 1
			if per[nm] <= bring.perItem then table.insert(out, e) end
		end
		list = out
	end
	return list
end

local bStatus = T.Bring:Paragraph({ Title = "Status do Trazer", Desc = "Parado" })
local function bset(t) pcall(function() bStatus:SetDesc(t) end) end

-- Trazer do dump (Voidware): Lento = 8 ângulos, Rápido = 4 ângulos, Ultra = lotes de 10 sem teleportar o personagem.
local stopGui
local function closeStop()
	if stopGui then stopGui:Destroy() stopGui = nil end
end
table.insert(cleanups, function() drop("bringstop") closeStop() end)
local function openStop(onStop)
	closeStop()
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn = "BringStopGUI", false
	local b = Instance.new("TextButton")
	b.Size, b.Position, b.AnchorPoint = UDim2.fromOffset(120, 40), UDim2.new(0.5, 0, 1, -60), Vector2.new(0.5, 1)
	b.Text, b.TextSize, b.Font = "Parar (P)", 20, Enum.Font.GothamBold
	b.TextColor3, b.BackgroundColor3, b.BorderSizePixel = Color3.new(1, 1, 1), Color3.fromRGB(200, 50, 50), 0
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = b
	b.Parent = gui
	b.Activated:Connect(onStop)
	gui.Parent = lp:WaitForChild("PlayerGui")
	stopGui = gui
end

local function runDumpBring(list, n, dcf, method)
	local ultra = method == "Ultra"
	local hrp, humanoid = root(), hum()
	if not ultra and not (hrp and humanoid) then return end
	local models = {}
	for k = 1, n do models[k] = list[k][1] end
	local loc = bring.dest == "Moedor" and dcf + Vector3.new(0, bring.height, 0) or dcf
	local home = hrp and hrp.CFrame + Vector3.new(0, 10, 0)
	local angles = method == "Rápido" and { 0, 90, 180, 270 } or { 0, 45, 90, 135, 180, 225, 270, 315 }
	local active = true
	local function stop() active = false end
	openStop(stop)
	listen("bringstop", UIS.InputBegan, function(i, gp) if not gp and i.KeyCode == Enum.KeyCode.P then stop() end end)
	local cam = WS.CurrentCamera
	local camType = cam and cam.CameraType
	if not ultra and bring.freezeCam and cam then
		local keep = cam.CFrame
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = keep
	end

	local function placeCF(idx, total)
		if ultra and bring.dest == "Eu" then
			local a = idx / total * math.pi * 2
			return CFrame.new(loc.Position + Vector3.new(math.cos(a) * 7, 0, math.sin(a) * 7))
		end
		if bring.spread then
			return loc * CFrame.new(((idx - 1) % 6 - 2.5) * 3, math.floor((idx - 1) / 36) * 2, (math.floor((idx - 1) / 6) % 6 - 2.5) * 3)
		end
		return loc
	end
	local function process(batch)
		for idx, m in ipairs(batch) do
			if not active then break end
			local part = m.Parent and m:IsDescendantOf(WS) and bpart(m)
			if part then
				local ok, err = pcall(function()
					if not ultra then
						humanoid.PlatformStand = true
						local ip = part.Position
						hrp.CFrame = CFrame.new(ip + Vector3.new(0, 10, 0))
						Run.Heartbeat:Wait()
						for _, deg in ipairs(angles) do
							if not active then return end
							local r = math.rad(deg)
							hrp.CFrame = CFrame.new(ip + Vector3.new(math.cos(r) * 5, 10, math.sin(r) * 5))
							Run.Heartbeat:Wait()
						end
					end
					if not active then return end
					local drag = remote("RequestStartDraggingItem")
					if not drag then error("RequestStartDraggingItem não encontrado") end
					drag:FireServer(m)
					if not ultra then hrp.CFrame = CFrame.new(loc.Position + Vector3.new(0, 10, 0)) end
					Run.Heartbeat:Wait()
					m:PivotTo(placeCF(idx, #batch))
					Run.Heartbeat:Wait()
					if not ultra then humanoid.PlatformStand = false end
					if not bring.keepDrag then
						local release = remote("StopDraggingItem")
						if release then release:FireServer(m) end
					end
				end)
				if ok then bring.ok += 1 else bring.fail += 1 dbg("[Trazer]", m.Name, err) end
			end
		end
	end

	local size = ultra and 10 or #models
	local pending = 0
	for i = 1, #models, size do
		local batch = table.move(models, i, math.min(i + size - 1, #models), 1, {})
		pending += 1
		task.spawn(function()
			pcall(process, batch)
			pending -= 1
		end)
	end
	while pending > 0 do task.wait() end

	drop("bringstop")
	closeStop()
	if not ultra then
		pcall(function() humanoid.PlatformStand = false end)
		local r = root()
		if r and home then r.CFrame = home end
		if cam and camType then cam.CameraType = camType end
	end
end

local function bringTick()
	local hrp, dcf = root(), destCF()
	if not hrp then return end
	if not dcf then bset("Sem destino (defina um ponto fixo primeiro)") return end
	if not bring.all and next(bring.cats) == nil and #bring.custom == 0 and next(bring.mobs) == nil then
		bset("Nada selecionado: escolha uma categoria, digite nomes ou ligue Trazer TUDO")
		return
	end
	local list = candidates(hrp, dcf)
	local n = math.min(#list, bring.batch)
	if #list == 0 then
		local f = items()
		bset(("Nenhum item encontrado para trazer (workspace.Items tem %d objetos). Já trazidos: %d, falhas: %d"):format(f and #f:GetChildren() or 0, bring.ok, bring.fail))
		return
	end
	if bring.method ~= "Padrão" then
		for k = 1, n do busy[list[k][1]] = true end
		local ok, err = pcall(runDumpBring, list, n, dcf, bring.method)
		for k = 1, n do busy[list[k][1]] = nil end
		if not ok then warn("[Trazer] " .. tostring(err)) end
		bset(("Método %s: enviados %d de %d | destino: %s | trazidos: %d, falhas: %d"):format(bring.method, n, #list, bring.dest, bring.ok, bring.fail))
		return
	end
	for k = 1, n do
		local e = list[k]
		local i, isMob = e[1], e[3]
		local off = bring.spread and CFrame.new(((k - 1) % 6 - 2.5) * 3, math.floor((k - 1) / 36) * 2, (math.floor((k - 1) / 6) % 6 - 2.5) * 3) or CFrame.new()
		local cf = dcf * off
		busy[i] = true
		task.spawn(function()
			local ok, res
			if isMob then ok, res = pcall(function() i:PivotTo(cf) return true end) else ok, res = pcall(pull, i, cf) end
			if ok and res then bring.ok += 1 else bring.fail += 1 if not ok then warn("[Trazer] " .. tostring(res)) end end
			busy[i] = nil
		end)
	end
	bset(("Enviados %d de %d encontrados | destino: %s | trazidos: %d, falhas: %d"):format(n, #list, bring.dest, bring.ok, bring.fail))
end

T.Bring:Section("O que trazer")
T.Bring:Dropdown({ Title = "Categorias de itens", Values = catNames, Value = {}, Multi = true, AllowNone = true,
	Callback = function(v) bring.cats = pickSet(v) end })
T.Bring:Toggle({ Title = "Trazer TUDO", Desc = "Ignora as categorias: todo item solto, menos baús", Default = false,
	Callback = function(s) bring.all = s end })
T.Bring:Input({ Title = "Nomes personalizados", Desc = "Separados por vírgula, aceita parte do nome (exemplo: diamond, gem)", Placeholder = "diamond, gem",
	Callback = function(t)
		bring.custom = {}
		for term in tostring(t):gmatch("[^,]+") do
			term = term:match("^%s*(.-)%s*$"):lower()
			if term ~= "" then table.insert(bring.custom, term) end
		end
	end })
T.Bring:Dropdown({ Title = "Mobs para trazer", Values = mobNames, Value = {}, Multi = true, AllowNone = true,
	Callback = function(v) bring.mobs = pickSet(v) end })
T.Bring:Section("Destino")
T.Bring:Dropdown({ Title = "Destino", Values = { "Eu", "Ponto fixo", "Fogueira", "Moedor", "Estoque" }, Value = "Eu",
	Callback = function(v) bring.dest = next(pickSet(v)) or "Eu" end })
button(T.Bring, "Definir ponto fixo aqui", "Salva sua posição atual como destino Ponto fixo", function()
	local r = root()
	if r then bring.fixed = r.CFrame * CFrame.new(0, 3, 0) note("Trazer", "Ponto fixo salvo") end
end)
T.Bring:Section("Método")
T.Bring:Dropdown({ Title = "Método de trazer", Values = { "Padrão", "Lento", "Rápido", "Ultra" }, Value = "Ultra",
	Desc = "Ultra: lotes de 10 sem mover você. Rápido e Lento: você anda até cada item. Padrão: o método antigo deste script.",
	Callback = function(v) bring.method = v end })
T.Bring:Section("Ajustes")
slider(T.Bring, "Alcance a partir de você (studs)", 50, 5000, 5000, function(v) bring.range = v end)
slider(T.Bring, "Itens por ciclo", 1, 100, 20, function(v) bring.batch = v end)
slider(T.Bring, "Intervalo do ciclo (ms)", 50, 1000, 250, function(v) bring.interval = v / 1000 end)
T.Bring:Toggle({ Title = "Mais perto primeiro", Default = true, Callback = function(s) bring.nearest = s end })
T.Bring:Toggle({ Title = "Espalhar em pilha", Desc = "Distribui os itens em grade no destino em vez de empilhar", Default = true, Callback = function(s) bring.spread = s end })
slider(T.Bring, "Máximo por item", 1, 500, 100, function(v) bring.perItem = v end)
toggle(T.Bring, "Sem limite por item", "Pode causar queda de FPS", function(s) bring.noLimit = s end)
slider(T.Bring, "Altura do destino (Fogueira e Moedor)", 0, 100, 20, function(v) bring.height = v end)
toggle(T.Bring, "Intocável por outros", "Não solta o item depois de trazer (não envia StopDraggingItem)", function(s) bring.keepDrag = s end)
T.Bring:Toggle({ Title = "Câmera parada (Lento e Rápido)", Desc = "Congela a câmera enquanto você é teleportado", Default = true, Callback = function(s) bring.freezeCam = s end })
toggle(T.Bring, "Incluir Map.Landmarks", "O dump também procura itens nos Landmarks do mapa", function(s) bring.landmarks = s end)
toggle(T.Bring, "Incluir TempStorage", "Também puxa de ReplicatedStorage.TempStorage", function(s) bring.temp = s end)
T.Bring:Section("Executar")
button(T.Bring, "Trazer uma vez", "Um lote agora", function() task.spawn(bringTick) end)
toggle(T.Bring, "Trazer (contínuo)", "Continua puxando a cada ciclo; com destino Eu, os itens te seguem", function(s)
	on.bring = s
	if s then loop("bring", 0, function() bringTick() task.wait(bring.interval) end) else bset("Parado") end
end)

local function tagModel(m, tag, col)
	if m:FindFirstChild(tag) then return end
	local p = bpart(m)
	if not p then return end
	local h = Instance.new("Highlight")
	h.Name, h.Adornee, h.FillColor, h.FillTransparency, h.Parent = tag, m, col, 0.5, m
	local b = Instance.new("BillboardGui")
	b.Name, b.Adornee, b.Size, b.StudsOffset, b.AlwaysOnTop = tag .. "Tag", p, UDim2.fromOffset(160, 30), Vector3.new(0, 3, 0), true
	local l = Instance.new("TextLabel")
	l.Size, l.BackgroundTransparency, l.Text, l.TextColor3, l.TextStrokeTransparency, l.TextSize = UDim2.fromScale(1, 1), 1, m.Name, col, 0, 14
	l.Parent, b.Parent = b, m
end

local function espToggle(name, list, col)
	local set, tag = toSet(list), "ESP_" .. name
	local function add(i)
		if i:IsA("Model") and set[i.Name] then tagModel(i, tag, col) end
	end
	local function clear()
		drop(tag)
		local f = items()
		if not f then return end
		for _, i in ipairs(f:GetChildren()) do stripTag(i, tag) end
	end
	table.insert(cleanups, clear)
	toggle(T.ESP, name .. " ESP", "Destaque e nome", function(s)
		clear()
		local f = items()
		if not (s and f) then return end
		for _, i in ipairs(f:GetChildren()) do add(i) end
		listen(tag, f.ChildAdded, function(i) task.wait(0.3) add(i) end)
	end)
end

T.ESP:Section("Itens do mapa")
for _, g in ipairs(groups) do espToggle(g[1], g[2], g[3]) end
do
	local grouped, rest = {}, {}
	for _, g in ipairs(groups) do for _, n in ipairs(g[2]) do grouped[n] = true end end
	for _, n in ipairs({ "Revolver", "Oil Barrel", "Chainsaw", "Giant Sack", "Bunny Foot", "MedKit", "Alien Chest", "Berry", "Bolt", "Broken Fan", "Carrot", "Coal", "Coin Stack", "Hologram Emitter", "Item Chest", "Laser Fence Blueprint", "Log", "Old Flashlight", "Old Radio", "Sheet Metal", "Bandage", "Rifle" }) do if not grouped[n] then table.insert(rest, n) end end
	espToggle("Outros itens", rest, Color3.fromRGB(255, 255, 255))
end

---------------------------------------------------------------- Combat
local auraDist, treeDist = 70, 100
local treeNames = toSet({ "Small Tree", "TreeBig1", "TreeBig2" })

T.Combat:Section("Auras")
slider(T.Combat, "Distância do Kill Aura", 20, 500, 70, function(v) auraDist = v end)
local function auraTick()
	local c = chars()
	if not c then return end
	local list = {}
	for _, m in ipairs(c:GetChildren()) do
		if m ~= lp.Character and not m.Name:find("Lost Child", 1, true) and not Players:GetPlayerFromCharacter(m) then
			table.insert(list, m)
		end
	end
	strike(list, auraDist)
end
local auraBind = bind("aura", 0.1, auraTick)
toggle(T.Combat, "Kill Aura", "Bate em todo mob no alcance e desequipa a arma ao desligar", function(s)
	auraBind(s)
	if not s then
		local t, u = weapon(), remote("UnequipItemHandle")
		if t and u then u:FireServer("FireAllClients", t) end
	end
end)

slider(T.Combat, "Distância do Tree Aura", 20, 100, 100, function(v) treeDist = v end)
local function treeTick()
	local list = {}
	for _, f in ipairs(mapFolders()) do
		for _, t in ipairs(f:GetChildren()) do if t:IsA("Model") and treeNames[t.Name] then table.insert(list, t) end end
	end
	strike(list, treeDist)
end
toggle(T.Combat, "Tree Aura", "Corta as árvores no alcance", bind("trees", 0.1, treeTick))

local hostile, held = toSet({ "Wolf", "Alpha Wolf", "Bear" }), {}
local function releaseHeld()
	for p, a in pairs(held) do if p.Parent then p.Anchored = a end end
	held = {}
end
table.insert(cleanups, function() drop("anti") releaseHeld() end)
T.Combat:Section("Defesa")
toggle(T.Combat, "Anti-Lobo", "Prende lobos e ursos 10 studs acima de você", function(s)
	drop("anti") releaseHeld()
	if not s then return end
	listen("anti", Run.Heartbeat, function()
		local r, c = root(), chars()
		if not (r and c) then return end
		local cf = r.CFrame * CFrame.new(0, 10, 0)
		for _, m in ipairs(c:GetChildren()) do
			if m:IsA("Model") and hostile[m.Name] then
				for _, p in ipairs(m:GetDescendants()) do
					if p:IsA("BasePart") and held[p] == nil then held[p] = p.Anchored p.Anchored = true end
				end
				m:PivotTo(cf)
			end
		end
	end)
end)

---------------------------------------------------------------- Player
T.Player:Section("Movimento")
local speed, speedOn = 70, false
slider(T.Player, "Velocidade de andar", 20, 1200, 70, function(v) speed = v end)
toggle(T.Player, "Velocidade", "Aplica o valor do controle", function(s)
	speedOn = s
	if not s then local h = hum() if h then h.WalkSpeed = 16 end end
end)
conns.speed = Run.Heartbeat:Connect(function()
	local h = hum()
	if speedOn and h and h.WalkSpeed ~= speed then h.WalkSpeed = speed end
end)

local jumpPower, jumpOn = 100, false
slider(T.Player, "Força do pulo", 50, 700, 100, function(v) jumpPower = v end)
toggle(T.Player, "Pulo", "Aplica o controle de força do pulo", function(s)
	jumpOn = s
	if not s then local h = hum() if h then h.JumpPower = 50 end end
end)
conns.jump = Run.Heartbeat:Connect(function()
	local h = hum()
	if jumpOn and h then h.UseJumpPower = true h.JumpPower = jumpPower end
end)

toggle(T.Player, "Pulo infinito", "", function(s)
	drop("ijump")
	if s then listen("ijump", UIS.JumpRequest, function() local h = hum() if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end end) end
end)

toggle(T.Player, "Atravessar paredes (Noclip)", "", function(s)
	drop("noclip")
	if s then
		listen("noclip", Run.Stepped, function()
			local c = lp.Character
			if c then for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide = false end end end
		end)
	end
end)

local flySpeed = 80
slider(T.Player, "Velocidade de voo", 20, 500, 80, function(v) flySpeed = v end)
toggle(T.Player, "Voar", "Só PC: WASD, Espaço sobe, LeftShift desce", function(s)
	drop("fly")
	if s then
		listen("fly", Run.Heartbeat, function()
			local r, cam = root(), WS.CurrentCamera
			if not (r and cam) then return end
			local cf, d = cam.CFrame, Vector3.zero
			if UIS:IsKeyDown(Enum.KeyCode.W) then d += cf.LookVector end
			if UIS:IsKeyDown(Enum.KeyCode.S) then d -= cf.LookVector end
			if UIS:IsKeyDown(Enum.KeyCode.D) then d += cf.RightVector end
			if UIS:IsKeyDown(Enum.KeyCode.A) then d -= cf.RightVector end
			if UIS:IsKeyDown(Enum.KeyCode.Space) then d += Vector3.yAxis end
			if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then d -= Vector3.yAxis end
			r.AssemblyLinearVelocity = d.Magnitude > 0 and d.Unit * flySpeed or Vector3.zero
		end)
	else
		local r = root()
		if r then r.AssemblyLinearVelocity = Vector3.zero end
	end
end)

T.Player:Section("Visão")
local lightBackup
local function restoreLight()
	if lightBackup then
		Light.Ambient, Light.ColorShift_Bottom, Light.ColorShift_Top, Light.Brightness, Light.ClockTime, Light.FogEnd = table.unpack(lightBackup)
	end
end
toggle(T.Player, "Brilho total", "", function(s)
	drop("bright")
	if s then
		lightBackup = lightBackup or { Light.Ambient, Light.ColorShift_Bottom, Light.ColorShift_Top, Light.Brightness, Light.ClockTime, Light.FogEnd }
		listen("bright", Run.RenderStepped, function()
			Light.Ambient, Light.ColorShift_Bottom, Light.ColorShift_Top = Color3.new(1, 1, 1), Color3.new(1, 1, 1), Color3.new(1, 1, 1)
			Light.Brightness, Light.ClockTime, Light.FogEnd = 2, 14, 1e6
		end)
	else
		restoreLight()
	end
end)

local fogBackup
local function restoreFog()
	drop("fog")
	if not fogBackup then return end
	Light.FogStart, Light.FogEnd = fogBackup[1], fogBackup[2]
	local a = Light:FindFirstChildOfClass("Atmosphere")
	if a and fogBackup[3] then a.Density = fogBackup[3] end
	fogBackup = nil
end
table.insert(cleanups, restoreFog)
toggle(T.Player, "Sem neblina", "Remove a neblina e devolve o valor original ao desligar", function(s)
	restoreFog()
	if not s then return end
	local a = Light:FindFirstChildOfClass("Atmosphere")
	fogBackup = { Light.FogStart, Light.FogEnd, a and a.Density }
	listen("fog", Run.RenderStepped, function()
		Light.FogStart, Light.FogEnd = 1e6, 1e6
		local at = Light:FindFirstChildOfClass("Atmosphere")
		if at then at.Density = 0 end
	end)
end)

T.Player:Section("Interação e extras")
toggle(T.Player, "Interação instantânea", "Zera o tempo de segurar de todo ProximityPrompt", function(s)
	drop("prompt")
	if not s then return end
	for _, d in ipairs(WS:GetDescendants()) do if d:IsA("ProximityPrompt") then d.HoldDuration = 0 end end
	listen("prompt", WS.DescendantAdded, function(d) if d:IsA("ProximityPrompt") then d.HoldDuration = 0 end end)
end)

button(T.Player, "Modo Deus", "Script de terceiros do hub Nexon, não testado", function()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/ProBaconHub/DATABASE/refs/heads/main/99%20Nights%20in%20the%20Forest/Infinite%20Health.lua"))()
end)

---------------------------------------------------------------- Extras: ESP
local function liveEsp(title, flag, col, listFn)
	local tag = "LE_" .. flag
	local function clear()
		for _, m in ipairs(listFn()) do stripTag(m, tag) end
	end
	table.insert(cleanups, function() on[flag] = false clear() end)
	toggle(T.ESP, title, "Destaque e nome", function(s)
		on[flag] = s
		if s then loop(flag, 1.5, function() for _, m in ipairs(listFn()) do tagModel(m, tag, col) end end) else clear() end
	end)
end

T.ESP:Section("Seres vivos")
liveEsp("ESP de Mobs", "mobs", Color3.fromRGB(255, 120, 0), function()
	local out, c = {}, chars()
	if c then
		for _, m in ipairs(c:GetChildren()) do
			if m:IsA("Model") and m ~= lp.Character and not Players:GetPlayerFromCharacter(m) then table.insert(out, m) end
		end
	end
	return out
end)

liveEsp("ESP de Jogadores", "players", Color3.fromRGB(255, 255, 255), function()
	local out = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= lp and p.Character then table.insert(out, p.Character) end
	end
	return out
end)

local fov, fovR = nil, 100
if pcall(function() fov = Drawing.new("Circle") end) and fov then
	fov.Visible, fov.Color, fov.Thickness, fov.Filled = false, Color3.new(1, 1, 1), 1, false
	conns.fov = Run.RenderStepped:Connect(function()
		if fov.Visible then fov.Radius, fov.Position = fovR, UIS:GetMouseLocation() end
	end)
	table.insert(cleanups, function() pcall(function() fov:Remove() end) end)
	T.ESP:Section("Desenho na tela")
	toggle(T.ESP, "Círculo de FOV", "", function(s) fov.Visible = s end)
	slider(T.ESP, "Raio do FOV", 20, 500, 100, function(v) fovR = v end)
end

---------------------------------------------------------------- Extras: Main
T.Main:Section("Fortaleza")
local swPara = T.Main:Paragraph({ Title = "Cronômetro da Fortaleza", Desc = "N/D" })
on.sw = true
loop("sw", 1, function()
	local l = path(WS, "Map", "Landmarks", "Stronghold", "Functional", "Sign", "SurfaceGui", "Frame", "Body")
	pcall(function() swPara:SetDesc(tostring(l and l.ContentText or "N/D")) end)
end)

button(T.Main, "Ir para a Fortaleza", "Vai até a porta; se não achar, vai ao centro da Fortaleza", function()
	local sh, r = path(WS, "Map", "Landmarks", "Stronghold"), root()
	if not (sh and r) then note("Fortaleza", "Fortaleza não encontrada") return end
	local m = path(sh, "Functional", "EntryDoors", "DoorRight", "Model")
	local d = m and m:GetChildren()[5]
	if d and d:IsA("BasePart") then r.CFrame = d.CFrame + Vector3.new(0, 5, 0) else r.CFrame = sh:GetPivot() + Vector3.new(0, 15, 0) end
end)

button(T.Main, "Ir para o Baú de Diamante", "", function()
	local f = items()
	local chest = f and f:FindFirstChild("Stronghold Diamond Chest")
	local r = root()
	if chest and r then r.CFrame = chest:GetPivot() + Vector3.new(0, 5, 0) else note("Baú de Diamante", "Baú não encontrado (abre depois do cronômetro da Fortaleza)") end
end)

local safe = {}
local function clearSafe() for _, p in ipairs(safe) do p:Destroy() end safe = {} end
table.insert(cleanups, clearSafe)
local function buildSafe()
	if #safe > 0 then return end
	for dx = -1, 1 do
		for dz = -1, 1 do
			local p = Instance.new("Part")
			p.Name, p.Size, p.Position, p.Anchored, p.Transparency, p.Parent = "SafeZoneBaseplate", Vector3.new(2048, 1, 2048), Vector3.new(dx * 2048, 100, dz * 2048), true, 0.8, WS
			table.insert(safe, p)
		end
	end
end
T.Main:Section("Zona segura e árvores")
toggle(T.Main, "Plataforma da Zona Segura", "Piso 3x3 de blocos de 2048 studs na altura 100", function(s)
	clearSafe()
	if s then buildSafe() end
end)
button(T.Main, "Ir para a Zona Segura", "Cria a plataforma se ela não existir", function()
	buildSafe()
	local r = root()
	if r then r.CFrame = CFrame.new(0, 110, 0) end
end)

local treeOrig = {}
local function trunkOf(t)
	for _, p in ipairs(t:GetDescendants()) do if p:IsA("BasePart") and p.Name == "Trunk" then return p end end
end
local function restoreTrees()
	for t, cf in pairs(treeOrig) do
		local tr = t.Parent and trunkOf(t)
		if tr then t.PrimaryPart = tr t:PivotTo(cf) tr.Anchored, tr.CanCollide = true, true end
	end
	treeOrig = {}
end
table.insert(cleanups, restoreTrees)
toggle(T.Main, "Trazer árvores pequenas", "Move todas as Small Tree para sua frente e devolve ao desligar", function(s)
	if not s then return restoreTrees() end
	local r = root()
	if not r then return end
	local target = r.CFrame * CFrame.new(0, 0, -10)
	for _, f in ipairs(mapFolders()) do
		for _, t in ipairs(f:GetChildren()) do
			local tr = t:IsA("Model") and t.Name == "Small Tree" and trunkOf(t)
			if tr then
				treeOrig[t] = treeOrig[t] or tr.CFrame
				t.PrimaryPart = tr
				tr.Anchored, tr.CanCollide = false, false
				t:PivotTo(target * CFrame.new(math.random(-5, 5), 0, math.random(-5, 5)))
				tr.Anchored = true
			end
		end
	end
end)

---------------------------------------------------------------- Quantum
local qSets = { fuel = toSet(groups[1][2]), metal = toSet(groups[2][2]), raw = toSet({ "Morsel", "Steak" }), bio = toSet({ "Carrot", "Cooked Morsel", "Morsel", "Steak", "Cooked Steak", "Log" }) }
local lastRescue, lastChest = {}, -999
local status = T.Quantum:Paragraph({ Title = "Status", Desc = "Desligado" })
local function setStatus(t) pcall(function() status:SetDesc(t) end) end

local function lockedItem(i) return i:GetAttribute("LockedMessage") ~= nil end
local function isFuelItem(i) return qSets.fuel[i.Name] or tonumber(i:GetAttribute("BurnFuel")) ~= nil end
local function isScrapItem(i)
	local n = i.Name:lower()
	if n:find("log", 1, true) or n:find("sapling", 1, true) then return false end
	return qSets.metal[i.Name] == true
end

local function feed(set, cf, flag)
	flag = flag or "q"
	local f = items()
	if not f then return 0 end
	local n = 0
	for _, i in ipairs(f:GetChildren()) do
		if not on[flag] then return n end
		if i:IsA("Model") and set[i.Name] and not lockedItem(i) and (i:GetPivot().Position - cf.Position).Magnitude > 6 then pull(i, cf) n += 1 task.wait(turbo and 0 or 0.2) end
	end
	return n
end

local qCollect, qGrind, qBio, qAlways = true, false, false, false

local function fireLevel()
	local fire = path(WS, "Map", "Campground", "MainFire")
	if fire then
		local rem, tgt = tonumber(fire:GetAttribute("FuelRemaining")), tonumber(fire:GetAttribute("FuelTarget"))
		if rem and tgt and tgt > 0 then return rem / tgt end
	end
	local f = path(WS, "Map", "Campground", "MainFire", "Center", "BillboardGui", "Frame", "Background", "Fill")
	return f and f.Size.X.Scale
end

local fireBelow = 0.5
local function feedFire(flag)
	flag = flag or "q"
	local fire, f, lvl = path(WS, "Map", "Campground", "MainFire"), items(), fireLevel()
	if not (fire and f) then return end
	if not qAlways and lvl and lvl >= fireBelow then return end
	local burn, list = remote("RequestBurnItem"), {}
	for _, i in ipairs(f:GetChildren()) do
		if i:IsA("Model") and i.PrimaryPart and not lockedItem(i) and isFuelItem(i) then table.insert(list, i) end
	end
	if #list == 0 then warnOnce("Fogueira", "Nenhum combustível disponível em workspace.Items") return end
	table.sort(list, function(a, b) return (tonumber(a:GetAttribute("BurnFuel")) or 0) > (tonumber(b:GetAttribute("BurnFuel")) or 0) end)
	local cf, left = fire:GetPivot(), lvl and math.huge or 3
	for _, i in ipairs(list) do
		if not on[flag] or left <= 0 then break end
		pull(i, cf)
		if burn then pcall(function() burn:FireServer(fire, i) end) end
		task.wait(0.2)
		left -= 1
		lvl = fireLevel()
		if not qAlways and lvl and lvl >= 0.95 then break end
	end
end

local function grind(flag)
	local bench, scrapR, f = path(WS, "Map", "Campground", "CraftingBench"), remote("RequestScrapItem"), items()
	if not (bench and scrapR and f) then warnOnce("Moedor", "CraftingBench, RequestScrapItem ou workspace.Items não encontrado") return 0 end
	local cf, n = bench:GetPivot(), 0
	for _, i in ipairs(f:GetChildren()) do
		if not on[flag] then break end
		if i:IsA("Model") and i.PrimaryPart and not lockedItem(i) and isScrapItem(i) then
			pull(i, cf)
			pcall(function() scrapR:InvokeServer(bench, i) end)
			n += 1
			task.wait(turbo and 0 or 0.2)
		end
	end
	return n
end

local function collectAll(fire)
	local f = items()
	if not f then return end
	local stash = fire * CFrame.new(20, 3, 0)
	local firePos, stashPos, n = fire.Position, stash.Position, 0
	for _, i in ipairs(f:GetChildren()) do
		if not on.q or n >= (turbo and 200 or 25) then return end
		if i:IsA("Model") and not chestNames[i.Name] then
			local pos = i:GetPivot().Position
			if (pos - firePos).Magnitude > 12 and (pos - stashPos).Magnitude > 10 then
				pull(i, stash * CFrame.new(math.random(-6, 6), 0, math.random(-6, 6))) task.wait(turbo and 0 or 0.2)
				n += 1
			end
		end
	end
end

T.Main:Section("Fogueira e moedor")
slider(T.Main, "Fogueira: alimentar abaixo de (%)", 5, 100, 50, function(v) fireBelow = v / 100 end)
toggle(T.Main, "Auto Moedor", "Leva sucata e metal para a bancada (CraftingBench) e desmonta a cada 2 s", bind("grind", 2, function() grind("grind") end))
toggle(T.Main, "Auto Fogueira", "Joga combustível na fogueira a cada 2 s quando o fogo está baixo", bind("fire", 2, function() feedFire("fire") end))

local function step(name, fn)
	setStatus(name)
	local ok, err = pcall(fn)
	if not ok then
		setStatus("Erro em " .. name .. ": " .. tostring(err))
		warn("[Quantum] " .. name .. ": " .. tostring(err))
		task.wait(2)
	end
end

local function preflight()
	local miss = {}
	if not items() then table.insert(miss, "workspace.Items") end
	if not chars() then table.insert(miss, "workspace.Characters") end
	for _, n in ipairs({ "RequestStartDraggingItem", "StopDraggingItem", "RequestOpenItemChest", "ToolDamageObject", "RequestConsumeItem", "RequestBagStoreItem", "RequestBagDropItem" }) do
		if not remote(n) then table.insert(miss, "remote " .. n) end
	end
	if not weapon() then table.insert(miss, "arma no Inventory (Old Axe, Good Axe, Strong Axe, Chainsaw ou Spear)") end
	if not path(WS, "Map", "Campground", "MainFire") then table.insert(miss, "Map.Campground.MainFire") end
	if #miss > 0 then
		local msg = "Faltando: " .. table.concat(miss, ", ")
		setStatus(msg)
		warn("[Quantum] " .. msg)
		note("Quantum", msg)
	end
end

local function scanWorld()
	local d = {
		itemTotal = 0, names = {}, fuel = 0, metal = 0, food = 0, raw = 0, locked = 0,
		chestsTotal = 0, chestsClosed = 0, mobs = {}, mobTotal = 0, nearestHostile = nil,
		kids = {}, pending = {},
	}
	local hrp = root()
	local f = items()
	if f then
		local list = f:GetChildren()
		for _, it in ipairs(list) do
			d.itemTotal += 1
			d.names[it.Name] = (d.names[it.Name] or 0) + 1
			if lockedItem(it) then d.locked += 1 end
			if qSets.fuel[it.Name] then d.fuel += 1 end
			if qSets.metal[it.Name] then d.metal += 1 end
			if qSets.raw[it.Name] then d.raw += 1 end
			if foods[it.Name] or qSets.raw[it.Name] then d.food += 1 end
		end
	end
	for _, ch in ipairs(chestList()) do
		d.chestsTotal += 1
		if not chestOpened(ch) then d.chestsClosed += 1 end
	end
	local c = chars()
	if c then
		for _, m in ipairs(c:GetChildren()) do
			if m:IsA("Model") and not m.Name:find("Lost Child", 1, true) and not Players:GetPlayerFromCharacter(m) then
				d.mobs[m.Name] = (d.mobs[m.Name] or 0) + 1
				d.mobTotal += 1
				local p = hrp and hostile[m.Name] and bpart(m)
				if p then
					local dist = (p.Position - hrp.Position).Magnitude
					if not d.nearestHostile or dist < d.nearestHostile then d.nearestHostile = dist end
				end
			end
		end
	end
	local mk = path(WS, "Map", "MissingKids")
	for _, n in ipairs(childNames) do
		local key = kidKeys[n]
		local tr = key and path(WS, "Map", "Campground", "NoticeBoard", "MissingKidTracker", key)
		local here = c and c:FindFirstChild(n)
		local loc = mk and key and mk:GetAttribute(key)
		local k = { name = n, found = tr and tr:GetAttribute("Found") and true or false, streamed = here ~= nil, loc = typeof(loc) == "Vector3" and loc or nil }
		local hp = here and bpart(here)
		local pos = hp and hp.Position or k.loc
		if hrp and pos then k.dist = (pos - hrp.Position).Magnitude end
		table.insert(d.kids, k)
		if not k.found then table.insert(d.pending, n) end
	end
	d.fire = fireLevel()
	d.bench = path(WS, "Map", "Campground", "CraftingBench") ~= nil
	d.biofuel = path(WS, "Structures", "Biofuel Processor") ~= nil
	local bar = path(lp, "PlayerGui", "Interface", "StatBars", "HungerBar", "Bar")
	d.hunger = bar and bar.Size.X.Scale
	local w, sk = weapon(), sack()
	d.weapon, d.sack = w and w.Name, sk and sk.Name
	return d
end

local function quantumCycle()
	local d = scanWorld()
	setStatus(("Escaneado: %d itens, %d baús fechados, %d crianças pendentes, fogo %s"):format(
		d.itemTotal, d.chestsClosed, #d.pending, d.fire and (math.floor(d.fire * 100) .. "%") or "?"))
	local fire = campfireCF()
	local top = fire * CFrame.new(0, 8, 0)
	if d.chestsClosed > 0 and os.clock() - lastChest > 30 then
		step("Abrindo baús", function() openChests("q") lastChest = os.clock() end)
	end
	step("Resgatando crianças", function()
		for _, n in ipairs(d.pending) do
			if not on.q then return end
			if os.clock() - (lastRescue[n] or -999) > 120 then
				local ok = rescue(n, fire * CFrame.new(0, 5, 0))
				lastRescue[n] = ok and os.clock() or os.clock() - 90 -- failed: retry in 30 s
			end
		end
	end)
	if d.fuel > 0 then step("Alimentando a fogueira", function() feedFire() end) end
	if d.raw > 0 then step("Cozinhando", function() feed(qSets.raw, top) end) end
	if qGrind and d.metal > 0 then step("Moendo sucata", function() grind("q") end) end
	if qBio then
		step("Processador de biocombustível", function()
			local part = path(WS, "Structures", "Biofuel Processor", "Part")
			if part then feed(qSets.bio, CFrame.new(part.Position + Vector3.new(0, 5, 0))) end
		end)
	end
	if qCollect and d.itemTotal > 0 then step("Coletando itens", function() collectAll(fire) end) end
	setStatus(("Ciclo pronto: %d itens, %d baús fechados, %d crianças pendentes. Aura e comer ativos"):format(d.itemTotal, d.chestsClosed, #d.pending))
end

on.hud = true
loop("hud", 2, function()
	local bar = path(lp, "PlayerGui", "Interface", "StatBars", "HungerBar", "Bar")
	local f, fire, w, sk = items(), fireLevel(), weapon(), sack()
	local closed = 0
	for _, ch in ipairs(chestList()) do if not chestOpened(ch) then closed += 1 end end
	local function pct(x) return x and (math.floor(x * 100) .. "%") or "?" end
	local text = ("Fome %s | Fogo %s | Itens %d | Baús fechados %d | Arma %s | Mochila %s"):format(
		pct(bar and bar.Size.X.Scale), pct(fire), f and #f:GetChildren() or 0, closed, w and w.Name or "nenhuma", sk and sk.Name or "nenhuma")
	pcall(function() hudPara:SetDesc(text) end)
end)

local function startLoops()
	local dt = turbo and 0.03 or 0.1
	loop("aura", dt, auraTick)
	loop("trees", dt, treeTick)
	loop("eat", 2, eatTick)
	loop("q", turbo and 0.5 or 3, quantumCycle)
end

local scanning = false
local function quantumScan()
	if scanning then return end
	scanning = true
	local function L(t) dbg("[Quantum scan] " .. t) end
	local d = scanWorld()
	L(("Itens no mapa: %d (combustível %d, metal %d, comida %d, trancados %d)"):format(d.itemTotal, d.fuel, d.metal, d.food, d.locked))
	L(("Baús: %d no total, %d fechados"):format(d.chestsTotal, d.chestsClosed))
	L(("Mobs: %d | hostil mais perto: %s"):format(d.mobTotal, d.nearestHostile and (math.floor(d.nearestHostile) .. " studs") or "nenhum"))
	for _, k in ipairs(d.kids) do
		local st = k.found and "já resgatada" or (k.streamed and "carregada no mundo" or (k.loc and "fora do alcance, posição conhecida" or "posição desconhecida"))
		L(("%s: %s%s"):format(k.name, st, (not k.found and k.dist) and (" a " .. math.floor(k.dist) .. " studs") or ""))
	end
	L(("Fogueira: %s | Fome: %s"):format(d.fire and (math.floor(d.fire * 100) .. "%") or "?", d.hunger and (math.floor(d.hunger * 100) .. "%") or "?"))
	L(("Arma: %s | Mochila: %s | Moedor: %s | Biocombustível: %s"):format(d.weapon or "nenhuma", d.sack or "nenhuma", d.bench and "ok" or "não", d.biofuel and "ok" or "não"))
	local names = {}
	for n, k in pairs(d.names) do table.insert(names, { n, k }) end
	table.sort(names, function(a, b) return a[2] > b[2] end)
	local top = {}
	for i = 1, math.min(5, #names) do top[i] = names[i][1] .. " x" .. names[i][2] end
	if #top > 0 then L("Mais comuns: " .. table.concat(top, ", ")) end
	local summary = ("Scan: %d crianças pendentes, %d itens, %d baús fechados, %d mobs"):format(#d.pending, d.itemTotal, d.chestsClosed, d.mobTotal)
	L(summary)
	setStatus(summary)
	scanning = false
	return d
end

T.Quantum:Section("Controle")
toggle(T.Quantum, "Quantum Mode", "Baús, resgate de crianças, fogueira, cozinhar, coletar, comer, kill aura e tree aura", function(s)
	on.q = s
	for _, k in ipairs({ "aura", "trees", "eat" }) do on[k] = s end
	if s then
		task.spawn(function()
			local ok, err = pcall(quantumScan)
			if not ok then scanning = false warn("[Quantum scan] " .. tostring(err)) end
			if not on.q then return end
			preflight()
			startLoops()
		end)
	else
		setStatus("Desligado")
	end
end)

T.Quantum:Section("Opções")
T.Quantum:Dropdown({ Title = "Método de resgate", Values = { "Mochila", "Tween + esperar 15s" }, Value = "Mochila",
	Callback = function(v) rescueMode = v end })

T.Quantum:Toggle({ Title = "Overdrive", Desc = "Aura com alcance no mapa todo, golpes em paralelo, puxadas instantâneas, 200 itens por ciclo", Default = false, Callback = function(s)
	turbo = s
	auraDist, treeDist = s and 5000 or 70, s and 5000 or 100
	if on.q then startLoops() end
end })
slider(T.Quantum, "Velocidade do resgate (studs/s)", 50, 1500, 200, function(v) tweenSpeed = v end)

T.Quantum:Toggle({ Title = "Coletar tudo", Desc = "Junta todo item solto (madeira, metal, diamantes, comida, ferramentas) num estoque a 20 studs da fogueira", Default = true, Callback = function(s) qCollect = s end })
T.Quantum:Toggle({ Title = "Alimentar fogueira sempre", Desc = "Joga combustível todo ciclo, ignorando o nível do fogo (gasta sua madeira)", Default = false, Callback = function(s) qAlways = s end })
T.Quantum:Toggle({ Title = "Processador de biocombustível", Desc = "Alimenta Structures.Biofuel Processor com cenouras, carne e madeira", Default = false, Callback = function(s) qBio = s end })
T.Quantum:Toggle({ Title = "Moer metal", Desc = "Manda a sucata para o moedor em vez de guardar", Default = false, Callback = function(s) qGrind = s end })

---------------------------------------------------------------- Coleta e construção (nomes e argumentos conferidos no dump)
do
	local function posOf(o) return o:IsA("BasePart") and o.Position or o:GetPivot().Position end
	local function call(rem, ...)
		local args = { ... }
		return pcall(function()
			if rem:IsA("RemoteFunction") then return rem:InvokeServer(unpack(args)) end
			rem:FireServer(unpack(args))
		end)
	end
	local function groundAt(pos)
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = { lp.Character }
		local hit = WS:Raycast(pos + Vector3.new(0, 30, 0), Vector3.new(0, -80, 0), rp)
		return hit and hit.Position
	end

	-- Moedas, flores e diamantes
	local kinds = {
		coins = { remote = "RequestCollectCoints", list = function() return CS:GetTagged("Coins") end },
		flowers = { remote = "RequestPickFlower", list = function() return CS:GetTagged("Flower") end },
		diamonds = { remote = "RequestTakeDiamonds", list = function()
			local out, f = {}, items()
			if f then for _, i in ipairs(f:GetChildren()) do if i:GetAttribute("Diamonds") then table.insert(out, i) end end end
			return out
		end },
	}
	local collectMove = false
	local function collectKind(kind)
		local k = kinds[kind]
		local rem = remote(k.remote)
		if not rem then warnOnce("Coleta", "remote " .. k.remote .. " não encontrado") return 0 end
		local move = collectMove and not holdAnchor
		local home = move and root() and root().CFrame
		if move then holdAnchor = true end
		local n = 0
		for _, o in ipairs(k.list()) do
			if n >= 40 then break end
			if o.Parent and not busy[o] then
				if move then tweenTo(CFrame.new(posOf(o) + Vector3.new(0, 3, 0))) task.wait(0.1) end
				local ok, res = call(rem, o)
				dbg("[Coleta]", kind, o.Name, ok, res)
				n += 1
			end
		end
		if move then
			if home then tweenTo(home) end
			holdAnchor = false
			releaseRoot()
		end
		return n
	end

	T.Collect:Section("Coleta automática")
	toggle(T.Collect, "Auto moedas", "Tudo com a tag Coins (RequestCollectCoints)", bind("coll_coins", 1.5, function() collectKind("coins") end))
	toggle(T.Collect, "Auto flores", "Tudo com a tag Flower (RequestPickFlower)", bind("coll_flowers", 1.5, function() collectKind("flowers") end))
	toggle(T.Collect, "Auto diamantes", "Itens de workspace.Items com o atributo Diamonds (RequestTakeDiamonds)", bind("coll_diamonds", 1.5, function() collectKind("diamonds") end))
	toggle(T.Collect, "Aproximar antes de coletar", "Anda até cada item; ligue se o servidor recusar de longe", function(s) collectMove = s end)
	button(T.Collect, "Coletar tudo agora", "Moedas, flores e diamantes de uma vez", function()
		task.spawn(function()
			local n = 0
			for kind in pairs(kinds) do n += collectKind(kind) end
			note("Coleta", n .. " itens enviados")
		end)
	end)

	-- Plantar mudas
	local plantCount, plantRadius = 10, 12
	local function plantSaplings()
		local rem, r, f = remote("RequestPlantItem"), root(), items()
		if not (rem and r and f) then note("Plantar", "RequestPlantItem, personagem ou workspace.Items não encontrado") return end
		local saplings = {}
		for _, i in ipairs(f:GetChildren()) do
			if i.Name == "Sapling" and i:IsA("Model") then table.insert(saplings, i) end
		end
		if #saplings == 0 then note("Plantar", "Nenhuma Sapling solta em workspace.Items") return end
		local n = math.min(#saplings, plantCount)
		for k = 1, n do
			local a = k / n * math.pi * 2
			local flat = r.Position + Vector3.new(math.cos(a) * plantRadius, 0, math.sin(a) * plantRadius)
			local pos = groundAt(flat) or (flat - Vector3.new(0, 3, 0))
			local ok, res = call(rem, saplings[k], pos)
			dbg("[Plantar]", saplings[k].Name, ok, res)
			task.wait(0.2)
		end
		note("Plantar", n .. " mudas enviadas")
	end
	T.Collect:Section("Plantar")
	slider(T.Collect, "Quantidade de mudas", 1, 50, 10, function(v) plantCount = v end)
	slider(T.Collect, "Raio ao redor de você (studs)", 4, 40, 12, function(v) plantRadius = v end)
	button(T.Collect, "Plantar mudas ao redor", "Usa as Sapling soltas em workspace.Items (RequestPlantItem)", function() task.spawn(plantSaplings) end)

	-- Craftar e construir
	local craftable = { "Crafting Bench 2", "Crafting Bench 3", "Crafting Bench 4", "Old Bed", "Regular Bed", "Good Bed", "Giant Bed", "Crock Pot", "Lightning Rod" }
	local craftPick = craftable[1]
	T.Build:Section("Craftar")
	T.Build:Paragraph({ Title = "Custos vistos no dump", Desc = "Bancada 2: 5 madeira | Bancada 3: 15 madeira | Bancada 4: 30 madeira, 20 sucata, 2 gemas | Cama velha: 20 madeira | Cama normal: 5 sucata | Cama boa: 10 madeira, 10 sucata | Cama gigante: 30 madeira, 20 sucata, 1 gema | Panela: 15 madeira, 10 sucata | Para-raios: 8 sucata. Camas e bancadas maiores exigem a bancada anterior." })
	T.Build:Dropdown({ Title = "Item para craftar", Values = craftable, Value = craftable[1], Callback = function(v) craftPick = v end })
	button(T.Build, "Craftar item selecionado", "Envia o nome ao CraftItem; o resultado aparece no modo Debug", function()
		local rem = remote("CraftItem")
		if not rem then note("Craftar", "remote CraftItem não encontrado") return end
		local ok, res = call(rem, craftPick)
		dbg("[Craftar]", craftPick, ok, res)
		note("Craftar", craftPick .. (ok and " enviado" or " falhou, veja o console"))
	end)

	local blueprints = { "Old Bed Blueprint", "Regular Bed Blueprint", "Good Bed Blueprint", "Giant Bed Blueprint", "Lightning Rod Blueprint", "Crock Pot Blueprint" }
	local bpPick, placeLift = blueprints[1], 3
	T.Build:Section("Construir")
	T.Build:Dropdown({ Title = "Blueprint para colocar", Values = blueprints, Value = blueprints[1], Callback = function(v) bpPick = v end })
	slider(T.Build, "Altura acima do chão (studs, sem calibrar)", 0, 15, 3, function(v) placeLift = v end)
	button(T.Build, "Colocar 10 studs à frente", "Equipa o blueprint do Inventory e envia RequestPlaceStructure", function()
		local rem, equip, r, inv = remote("RequestPlaceStructure"), remote("EquipItemHandle"), root(), lp:FindFirstChild("Inventory")
		local item = inv and inv:FindFirstChild(bpPick)
		if not (rem and r) then note("Construir", "RequestPlaceStructure ou personagem não encontrado") return end
		if not item then note("Construir", bpPick .. " não está no Inventory; craftar antes") return end
		if equip then equip:FireServer("FireAllClients", item) task.wait(0.3) end
		local ahead = (r.CFrame * CFrame.new(0, 0, -10)).Position
		local pos = (groundAt(ahead) or ahead) + Vector3.new(0, placeLift, 0)
		local cf = CFrame.new(pos) * CFrame.Angles(0, select(2, r.CFrame:ToEulerAnglesYXZ()), 0)
		local ok, res = call(rem, item, { Valid = true, CFrame = cf, Position = cf.Position }, CFrame.new())
		dbg("[Construir]", bpPick, ok, res)
		note("Construir", bpPick .. (ok and " enviado" or " falhou, veja o console"))
	end)

	-- Fortaleza
	local function toggleDoor(open)
		local sh, rem = path(WS, "Map", "Landmarks", "Stronghold"), remote("ToggleDoor")
		local doors = sh and path(sh, "Functional", "EntryDoors")
		if not (rem and doors) then note("Fortaleza", "ToggleDoor ou Functional.EntryDoors não encontrado") return end
		local ok, res = call(rem, "FireAllClients", doors, open)
		dbg("[Porta]", open, ok, res)
	end
	T.Build:Section("Fortaleza")
	button(T.Build, "Abrir portas da Fortaleza", "ToggleDoor com true, o valor que o dump usa quando o cronômetro termina", function() toggleDoor(true) end)
	button(T.Build, "Enviar ToggleDoor com false", "O dump não mostra esse valor; teste antes de confiar", function() toggleDoor(false) end)

	-- Loja
	T.Build:Section("Loja")
	button(T.Build, "Pegar ferramentas da loja", "Envia ao RequestHotbarItem todo modelo com Interaction = Tool; pode ter custo, confira", function()
		task.spawn(function()
			local rem = remote("RequestHotbarItem")
			if not rem then note("Loja", "remote RequestHotbarItem não encontrado") return end
			local n = 0
			for _, i in ipairs(WS:GetDescendants()) do
				if i:IsA("Model") and tostring(i:GetAttribute("Interaction")) == "Tool" and not (lp.Character and i:IsDescendantOf(lp.Character)) then
					local ok, res = call(rem, i)
					dbg("[Loja]", i.Name, ok, res)
					n += 1
					task.wait(0.3)
				end
			end
			note("Loja", n > 0 and (n .. " itens enviados") or "Nenhum modelo com Interaction = Tool")
		end)
	end)
end

---------------------------------------------------------------- Misc
local function tp(cf) local r = root() if r then r.CFrame = cf end end
conns.voidguard = Run.Heartbeat:Connect(function()
	local r = root()
	if r and r.Position.Y < -150 then
		r.AssemblyLinearVelocity = Vector3.zero
		r.CFrame = campfireCF() + Vector3.new(0, 10, 0)
		warnOnce("Vazio", "Você caiu para fora do mapa, voltei você para a fogueira")
	end
end)
T.Misc:Section("Teleporte")
button(T.Misc, "Ir para a Fogueira", "", function() tp(campfireCF() + Vector3.new(0, 5, 0)) end)
button(T.Misc, "Ir para o Acampamento", "", function() tp(CFrame.new(0, 8, 0)) end)

local itemTpNames = { "Revolver", "MedKit", "Alien Chest", "Berry", "Bolt", "Broken Fan", "Carrot", "Coal", "Coin Stack", "Hologram Emitter", "Item Chest", "Laser Fence Blueprint", "Log", "Old Flashlight", "Old Radio", "Sheet Metal", "Bandage", "Rifle" }
T.Misc:Dropdown({ Title = "Ir até o item mais próximo", Values = itemTpNames, Value = itemTpNames[1], Callback = function(v)
	local name, f, r = v, items(), root()
	if not (f and r) then return end
	local best, bd
	for _, i in ipairs(f:GetChildren()) do
		if i.Name == name and i:IsA("Model") then
			local d = (i:GetPivot().Position - r.Position).Magnitude
			if not bd or d < bd then best, bd = i, d end
		end
	end
	if best then r.CFrame = best:GetPivot() + Vector3.new(0, 5, 0) else note("Teleporte", name .. " não encontrado") end
end })

T.Misc:Section("Utilidades")
toggle(T.Misc, "Anti AFK", "", function(s)
	drop("afk")
	if s then listen("afk", lp.Idled, function() VU:CaptureController() VU:ClickButton2(Vector2.new()) end) end
end)

button(T.Misc, "Aumentar FPS", "Sem sombras, qualidade mínima, sem partículas", function()
	Light.GlobalShadows = false
	pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
	for _, d in ipairs(WS:GetDescendants()) do
		if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Smoke") or d:IsA("Sparkles") then d.Enabled = false end
	end
end)

T.Misc:Section("Servidor")
button(T.Misc, "Reentrar", "", function() TPS:Teleport(game.PlaceId, lp) end)

button(T.Misc, "Trocar de servidor", "Servidores públicos deste PlaceId, pode falhar em partida privada", function()
	local ok, data = pcall(function()
		return HttpS:JSONDecode(game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"))
	end)
	if ok and data and data.data then
		for _, sv in ipairs(data.data) do
			if sv.id ~= game.JobId and sv.playing < sv.maxPlayers then TPS:TeleportToPlaceInstance(game.PlaceId, sv.id, lp) return end
		end
	end
	note("Trocar de servidor", "Nenhum servidor encontrado")
end)

T.Misc:Section("Scripts de terceiros")
button(T.Misc, "Infinite Yield", "Script de terceiros", function()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source"))()
end)
button(T.Misc, "Emote GUI", "Script de terceiros", function()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/dimension-sources/random-scripts-i-found/refs/heads/main/r6%20animations"))()
end)
button(T.Misc, "Turtle Spy", "Script de terceiros, registra os remotes", function()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/Turtle-Brand/Turtle-Spy/main/source.lua", true))()
end)

T.Misc:Section("Sistema")
toggle(T.Misc, "Debug no console", "Mostra no console os passos de baús, resgate e scan", function(s) debugOn = s end)
button(T.Misc, "Descarregar", "Para tudo e fecha a janela", function()
	for k in pairs(on) do on[k] = false end
	speedOn, jumpOn = false, false
	for _, f in ipairs(cleanups) do pcall(f) end
	for k in pairs(conns) do drop(k) end
	local h = hum()
	if h then h.WalkSpeed, h.JumpPower = 16, 50 end
	restoreLight()
	pcall(function() Library:Destroy() end)
end)

pcall(function() Window:SelectTab(1) end)
note("99 Nights", "Carregado")
