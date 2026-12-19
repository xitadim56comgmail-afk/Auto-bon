local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()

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

local function root() local c = lp.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function hum() local c = lp.Character return c and c:FindFirstChildOfClass("Humanoid") end
local function remote(n) local f = Rep:FindFirstChild("RemoteEvents") return f and f:FindFirstChild(n) end
local function items() return WS:FindFirstChild("Items") end
local function chars() return WS:FindFirstChild("Characters") end
local function bpart(m) if m:IsA("BasePart") then return m end return m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true) end
local function note(t, c) pcall(function() WindUI:Notify({ Title = t, Content = c, Duration = 3 }) end) end
local function tp(cf) local r = root() if r then r.CFrame = cf end end

local warned = {}
local function warnOnce(k, msg)
	if os.clock() - (warned[k] or -999) < 30 then return end
	warned[k] = os.clock()
	warn("[" .. k .. "] " .. msg)
	note(k, msg)
end

local function toSet(l) local s = {} for _, v in ipairs(l) do s[v] = true end return s end

local function extend(base, ...)
	local out = table.move(base, 1, #base, 1, {})
	for _, v in ipairs({ ... }) do table.insert(out, v) end
	return out
end

local function guiParent()
	local ok, r = pcall(function() return gethui and gethui() end)
	if ok and r then return r end
	return game:GetService("CoreGui")
end

local function path(r, ...)
	for _, n in ipairs({ ... }) do if not r then return nil end r = r:FindFirstChild(n) end
	return r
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

-- Tarefas registradas: um intervalo e uma função por flag.
-- dt pode ser número ou função (relida a cada vez que a tarefa é iniciada).
local jobs = {}
local function job(flag, dt, fn) jobs[flag] = { dt = dt, fn = fn } end
local function startJob(flag)
	local j = jobs[flag]
	loop(flag, type(j.dt) == "function" and j.dt() or j.dt, j.fn)
end
local function setJob(flag, s)
	on[flag] = s
	if s then startJob(flag) end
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

-- Sempre manda o StopDraggingItem, mesmo se o PivotTo falhar (item destruído no meio),
-- senão o item fica preso em estado de arraste no servidor.
local function pull(i, cf)
	local d, s = remote("RequestStartDraggingItem"), remote("StopDraggingItem")
	if not (d and s) then return false end
	local w = turbo and 0 or 0.05
	pcall(function() d:FireServer(i) end) task.wait(w)
	local ok = pcall(function() i:PivotTo(cf) end) task.wait(w)
	pcall(function() s:FireServer(i) end)
	return ok
end

---------------------------------------------------------------- Dados compartilhados
local GRINDER = CFrame.new(21, 16, -5)
local OFF = { top = CFrame.new(0, 8, 0), stash = CFrame.new(20, 3, 0) }
local function fireTop(fire) return (fire or campfireCF()) * OFF.top end
local function stashCF(fire) return (fire or campfireCF()) * OFF.stash end

local chestNames = toSet({ "Item Chest", "Item Chest2", "Item Chest3", "Item Chest4", "Item Chest5", "Item Chest6", "Alien Chest", "Stronghold Diamond Chest" })
local childNames = { "Lost Child", "Lost Child2", "Lost Child3", "Lost Child4" }

local groups = {
	{ "Combustível", { "Log", "Coal", "Oil Barrel", "Fuel Canister", "Cultist", "Bear Corpse", "Alpha Wolf Corpse", "Wolf Corpse", "Crossbow Cultist" }, Color3.fromRGB(255, 215, 0) },
	{ "Metal", { "Bolt", "Sheet Metal", "UFO Junk", "UFO Component", "Broken Fan", "Broken Radio", "Broken Microwave", "Tyre", "Metal Chair", "Old Car Engine", "Cultist Experiment", "Washing Machine", "Cultist Prototype", "UFO Scrap" }, Color3.fromRGB(255, 80, 80) },
	{ "Comida", { "Steak", "Morsel", "Carrot", "Berry", "Apple", "BBQ Ribs", "Candy Apple", "Cotton Candy", "Chili", "Lava Eel", "Candy Corn", "Stew", "Corn", "Pumpkin", "Casserole", "Berry Juice", "Ribs", "Cake", "Hearty Stew", "Shark", "Swordfish", "Eel", "Char", "Mackerel", "Salmon", "Clownfish" }, Color3.fromRGB(80, 255, 80) },
	{ "Munição", { "Revolver Ammo", "Rifle Ammo", "Shotgun Ammo" }, Color3.fromRGB(80, 180, 255) },
	{ "Ferramentas", { "Bandage", "Rifle", "Revolver", "Laser Cannon", "Ray Gun", "Laser Sword", "Katana", "Strong Flashlight", "Old Flashlight" }, Color3.fromRGB(200, 120, 255) },
}

-- Fonte única do ESP de itens e do dropdown "Ir ao item mais próximo".
local lootNames = { "Revolver", "Oil Barrel", "Chainsaw", "Giant Sack", "Bunny Foot", "MedKit", "Alien Chest", "Berry", "Bolt", "Broken Fan", "Carrot", "Coal", "Coin Stack", "Hologram Emitter", "Item Chest", "Laser Fence Blueprint", "Log", "Old Flashlight", "Old Radio", "Sheet Metal", "Bandage", "Rifle" }

-- Conjuntos de itens do Quantum (combustível da fogueira, cozinhar, moedor, biocombustível).
-- Os padrões seguem as listas fixas antigas, mais Biocombustível ("Biofuel") como combustível;
-- os seletores da aba Quantum substituem os conjuntos em tempo de execução.
-- Nomes fora das listas antigas (Biofuel, Old Microwave, Cultist Gem, Cultist Component,
-- Gem of the Forest Fragment) vieram do script do lohjc e não foram verificados no jogo.
local qDefaults = {
	fuel = extend(groups[1][2], "Biofuel"),
	raw = { "Morsel", "Steak" },
	metal = groups[2][2],
	bio = { "Carrot", "Cooked Morsel", "Morsel", "Steak", "Cooked Steak", "Log" },
}
local qValues = {
	fuel = qDefaults.fuel,
	raw = qDefaults.raw,
	metal = extend(groups[2][2], "Old Microwave", "Cultist Gem", "Cultist Component", "Gem of the Forest Fragment", "Log"),
	bio = qDefaults.bio,
}
local qSets = {}
for k, v in pairs(qDefaults) do qSets[k] = toSet(v) end

local dmgIds = {
	["Old Axe"] = "1_8982038982", ["Good Axe"] = "112_8982038982", ["Strong Axe"] = "116_8982038982",
	Chainsaw = "647_8992824875", Spear = "196_8999010016",
}

local function weapon()
	local inv = lp:FindFirstChild("Inventory")
	if not inv then return end
	-- Ordem fixa: o pairs() sobre dmgIds escolhia uma arma qualquer, agora a melhor disponível vem primeiro.
	for _, n in ipairs({ "Chainsaw", "Strong Axe", "Good Axe", "Old Axe", "Spear" }) do
		local t = inv:FindFirstChild(n)
		if t then return t, dmgIds[n] end
	end
end

local busy = setmetatable({}, { __mode = "k" })
local equipped, equippedAt = nil, 0
local hitsPerTick = 1

local function strike(targets, dist)
	local hrp, tool, id = root(), weapon()
	local dmg, equip = remote("ToolDamageObject"), remote("EquipItemHandle")
	if not (hrp and tool and dmg) then
		warnOnce("Aura", (hrp and "" or "sem HumanoidRootPart; ") .. (tool and "" or "nenhuma arma compatível no Inventory; ") .. (dmg and "" or "remote ToolDamageObject não encontrado"))
		return
	end
	-- Equipa só quando a arma muda ou a cada 10 s, em vez de a cada tick.
	if equip and (equipped ~= tool or os.clock() - equippedAt > 10) then
		equip:FireServer("FireAllClients", tool)
		equipped, equippedAt = tool, os.clock()
	end
	for _, m in ipairs(targets) do
		local p = m.Parent and bpart(m)
		if p and not busy[m] and (p.Position - hrp.Position).Magnitude <= dist then
			busy[m] = true
			local call = function()
				for _ = 1, hitsPerTick do
					pcall(function() dmg:InvokeServer(m, tool, id, CFrame.new(p.Position)) end)
				end
				busy[m] = nil
			end
			if turbo then task.spawn(call) else call() end
		end
	end
end

local function openChests()
	local f, r = items(), remote("RequestOpenItemChest")
	if not (f and r) then return false end
	for _, v in ipairs(f:GetChildren()) do if chestNames[v.Name] then r:FireServer(v) end end
	return true
end

-- Puxa todo item de `set` até cf. Só roda com o Quantum ligado, a não ser que force seja true.
local function feed(set, cf, force)
	local f = items()
	if not f then return end
	for _, i in ipairs(f:GetChildren()) do
		if not (force or on.q) then return end
		if i:IsA("Model") and set[i.Name] and (i:GetPivot().Position - cf.Position).Magnitude > 6 then pull(i, cf) task.wait(turbo and 0 or 0.2) end
	end
end

-- Modelos de Map.Foliage e Map.Landmarks cujo nome está em `set`.
local function treesIn(set)
	local list = {}
	for _, fn in ipairs({ "Foliage", "Landmarks" }) do
		local f = path(WS, "Map", fn)
		if f then
			for _, t in ipairs(f:GetChildren()) do
				if t:IsA("Model") and set[t.Name] then table.insert(list, t) end
			end
		end
	end
	return list
end

local function tagModel(m, tag, col)
	if m:FindFirstChild(tag) then return end
	local p = bpart(m)
	if not p then return end
	local h = Instance.new("Highlight")
	h.Name, h.Adornee, h.FillColor, h.FillTransparency = tag, m, col, 0.5
	h.Parent = m
	local b = Instance.new("BillboardGui")
	b.Name, b.Adornee, b.Size, b.StudsOffset, b.AlwaysOnTop = tag .. "Tag", p, UDim2.fromOffset(160, 30), Vector3.new(0, 3, 0), true
	local l = Instance.new("TextLabel")
	l.Size, l.BackgroundTransparency, l.Text, l.TextColor3, l.TextStrokeTransparency, l.TextSize = UDim2.fromScale(1, 1), 1, m.Name, col, 0, 14
	l.Parent = b
	b.Parent = m
end

local function untag(m, tag)
	for _, n in ipairs({ tag, tag .. "Tag" }) do
		local x = m:FindFirstChild(n)
		if x then x:Destroy() end
	end
end

-- Só existe backup enquanto o Full Bright está ligado; ao restaurar, o backup é descartado.
local lightBackup
local fogBackup -- declarado aqui porque Full Bright e Sem neblina consultam o backup um do outro
local function restoreLight()
	if lightBackup then
		Light.Ambient, Light.ColorShift_Bottom, Light.ColorShift_Top, Light.Brightness, Light.ClockTime, Light.FogEnd = table.unpack(lightBackup)
		lightBackup = nil
	end
end

---------------------------------------------------------------- Interface
local Window = WindUI:CreateWindow({
	Title = "99 Nights | Compacto", Icon = "tree-pine", Author = "Hacking Everything",
	Folder = "99NightsCompact", Size = UDim2.fromOffset(560, 420), Theme = "Dark",
})
local T = {}
for _, d in ipairs({ { "Quantum", "Quantum", "zap" }, { "Main", "Principal", "home" }, { "Bring", "Trazer", "package" },{ "Combat", "Combate", "swords" }, { "ESP", "ESP", "eye" }, { "Player", "Jogador", "user" }, { "Misc", "Diversos", "settings" } }) do
	T[d[1]] = Window:Tab({ Title = d[2], Icon = d[3] })
end

local function toggle(tab, title, desc, cb)
	return tab:Toggle({ Title = title, Desc = desc, Value = false, Default = false, Callback = cb })
end
local function button(tab, title, desc, cb)
	return tab:Button({ Title = title, Desc = desc, Callback = cb })
end
local function slider(tab, title, min, max, def, cb)
	return tab:Slider({ Title = title, Step = 1, Value = { Min = min, Max = max, Default = def }, Callback = cb })
end

---------------------------------------------------------------- Principal
-- Salva a posição, roda `makeStep()` no `signal` enquanto ligado e volta ao ponto salvo ao desligar.
local function roamToggle(title, desc, key, signal, makeStep)
	local saved
	toggle(T.Main, title, desc, function(s)
		drop(key)
		local hrp = root()
		if s and hrp then
			saved = hrp.CFrame
			listen(key, signal, makeStep())
		elseif saved and hrp then
			hrp.CFrame = saved
			saved = nil
		end
	end)
end

roamToggle("Auto Dias", "Gira pelo mapa na altura 100", "days", Run.RenderStepped, function()
	local a = 0
	return function(dt)
		local r = root()
		if not r then return end
		a += dt
		r.CFrame = CFrame.new(Vector3.new(math.cos(a) * 150, 100, math.sin(a) * 150), Vector3.new(0, 100, 0))
	end
end)

roamToggle("Auto matar coelho", "Segue e ataca o Bunny", "bunny", Run.Heartbeat, function()
	return function()
		local r, c = root(), chars()
		local b = c and c:FindFirstChild("Bunny")
		local p = b and bpart(b)
		if r and p then
			r.CFrame = r.CFrame:Lerp(p.CFrame * CFrame.new(0, 0, -2), 0.3)
			VU:Button1Down(Vector2.new(0, 0), WS.CurrentCamera.CFrame)
			VU:Button1Up(Vector2.new(0, 0), WS.CurrentCamera.CFrame)
		end
	end
end)

button(T.Main, "Abrir todos os baús", "Todos os baús em workspace.Items", function()
	if not openChests() then note("Baús", "Pasta Items ou remote não encontrados") end
end)
job("chests", 5, openChests)
toggle(T.Main, "Abrir baús automático", "Abre os baús a cada 5 segundos", function(s) setJob("chests", s) end)

local function rescue(name, dest)
	local r, c = root(), chars()
	local m = c and c:FindFirstChild(name)
	local p = m and bpart(m)
	if not (r and p) then return false end
	local back = dest or r.CFrame
	local dur = (r.Position - p.Position).Magnitude / (turbo and 1500 or 500)
	local t = Tween:Create(r, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = p.CFrame + Vector3.new(0, 3, 0) })
	local done = false
	local conn = t.Completed:Connect(function() done = true end)
	t:Play()
	local t0 = os.clock()
	while not done and os.clock() - t0 < dur + 3 do task.wait(0.1) end
	conn:Disconnect()
	task.wait(15)
	r = root()
	if r then Tween:Create(r, TweenInfo.new(1, Enum.EasingStyle.Linear), { CFrame = back }):Play() end
	return true
end
local function fetchChild(name)
	task.spawn(function() if not rescue(name) then note("Filho perdido", name .. " não encontrado") end end)
end
for _, n in ipairs(childNames) do
	button(T.Main, "Ir até " .. n, "Vai até lá, espera 15s e volta", function() fetchChild(n) end)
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
job("eat", 2, eatTick)
toggle(T.Main, "Comer automático", "Come quando a barra de fome está abaixo do valor do slider", function(s) setJob("eat", s) end)
slider(T.Main, "Comer abaixo de (%)", 10, 100, 90, function(v) eatBelow = v / 100 end)

button(T.Main, "Cozinhar comida", "Morsel e Steak crus na fogueira", function()
	task.spawn(feed, qSets.raw, fireTop(), true)
end)

---------------------------------------------------------------- Trazer / ESP
local bring = {
	cats = {}, all = false, custom = {}, mobs = {}, dest = "Eu", fixed = nil,
	range = 5000, batch = 20, interval = 0.25, nearest = true, temp = false, spread = true,
}

-- As categorias se sobrepõem de propósito: cada uma é um filtro selecionável separado.
local cats = {}
for _, g in ipairs(groups) do cats[g[1]] = toSet(g[2]) end
for label, item in pairs({ Muda = "Sapling", Tronco = "Log", ["Carvão"] = "Coal", Bife = "Steak", ["Micro-ondas quebrado"] = "Broken Microwave", Flor = "Flower" }) do
	cats[label] = toSet({ item })
end
local extraCats = {
	Armas = { "Laser Sword", "Raygun", "Ray Gun", "Laser Cannon", "Kunai", "Katana", "Spear" },
	Machados = { "Old Axe", "Good Axe", "Strong Axe" },
	Armaduras = { "Leather Body", "Iron Body", "Thorn Body" },
	Peles = { "Alpha Wolf Pelt", "Bear Pelt", "Wolf Pelt", "Bunny Foot" },
	Carnes = { "Steak", "Cooked Steak", "Cooked Morsel", "Morsel" },
	["Mini comidas"] = { "Apple", "Berry", "Carrot" },
	Materiais = { "Log", "Coal", "Fuel Canister", "UFO Junk", "UFO Component", "Bandage", "MedKit", "Old Car Engine", "Broken Fan", "Old Microwave", "Old Radio", "Sheet Metal" },
	["Ferramentas diversas"] = { "Good Sack", "Old Flashlight", "Old Radio", "Giant Sack", "Strong Flashlight", "Chainsaw" },
	["Biocombustível"] = { "Biofuel" },
	-- Nomes abaixo vieram do script do lohjc, não verificados no jogo.
	Gemas = { "Cultist Gem", "Gem of the Forest Fragment", "Cultist Component" },
	Bigorna = { "Anvil Front", "Anvil Back" },
	["Armas de fogo/Munição"] = { "Rifle", "Revolver", "Raygun", "Ray Gun", "Tactical Shotgun", "Revolver Ammo", "Rifle Ammo" },
}
for k, v in pairs(extraCats) do cats[k] = toSet(v) end
local catNames = {}
for k in pairs(cats) do table.insert(catNames, k) end
table.sort(catNames)

local mobNames = extend({ "Alpha Wolf", "Bear", "Wolf", "Bunny", "Cultist", "Crossbow Cultist", "Alien" }, table.unpack(childNames))

local destNames = { "Eu", "Ponto fixo", "Fogueira", "Moedor", "Estoque" }
local function destCF()
	local d = bring.dest
	if d == "Eu" then local r = root() return r and r.CFrame * CFrame.new(0, 3, 0) end
	if d == "Ponto fixo" then return bring.fixed end
	-- Sem a fogueira, campfireCF() cairia em (0, 11, 0): melhor reportar "sem destino".
	local hasFire = path(WS, "Map", "Campground", "MainFire") ~= nil
	if d == "Fogueira" then return hasFire and fireTop() or nil end
	if d == "Estoque" then return hasFire and stashCF() or nil end
	if d == "Moedor" then return GRINDER end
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
			if i:IsA("Model") and not busy[i] and ((isMob and bring.mobs[i.Name]) or (not isMob and wanted(i.Name))) then
				local pos = i:GetPivot().Position
				local d = (pos - hrp.Position).Magnitude
				if d <= bring.range and (pos - dcf.Position).Magnitude > 14 then table.insert(list, { i, d, isMob }) end
			end
		end
	end
	scan(items(), false)
	if bring.temp then scan(Rep:FindFirstChild("TempStorage"), false) end
	if next(bring.mobs) then scan(chars(), true) end
	if bring.nearest then table.sort(list, function(a, b) return a[2] < b[2] end) end
	return list
end

local bStatus = T.Bring:Paragraph({ Title = "Status do Trazer", Desc = "Parado" })
local function bset(t) pcall(function() bStatus:SetDesc(t) end) end

local function bringTick()
	local hrp, dcf = root(), destCF()
	if not hrp then return end
	if not dcf then bset("Sem destino (defina um ponto fixo primeiro)") return end
	local list = candidates(hrp, dcf)
	local n = math.min(#list, bring.batch)
	for k = 1, n do
		local e = list[k]
		local i, isMob = e[1], e[3]
		local off = bring.spread and CFrame.new(((k - 1) % 6 - 2.5) * 3, math.floor((k - 1) / 36) * 2, (math.floor((k - 1) / 6) % 6 - 2.5) * 3) or CFrame.new()
		local cf = dcf * off
		busy[i] = true
		task.spawn(function()
			if isMob then pcall(function() i:PivotTo(cf) end) else pcall(pull, i, cf) end
			busy[i] = nil
		end)
	end
	bset(("Movidos %d de %d correspondentes, destino: %s"):format(n, #list, bring.dest))
end

T.Bring:Dropdown({ Title = "Categorias de itens", Values = catNames, Value = {}, Multi = true, AllowNone = true,
	Callback = function(v) bring.cats = toSet(type(v) == "table" and v or { v }) end })
T.Bring:Toggle({ Title = "Trazer TUDO", Desc = "Ignora as categorias: todo item solto, exceto baús", Value = false, Default = false,
	Callback = function(s) bring.all = s end })
pcall(function()
	T.Bring:Input({ Title = "Nomes personalizados", Desc = "Separados por vírgula, busca parcial (exemplo: diamond, gem)", Placeholder = "diamond, gem",
		Callback = function(t)
			bring.custom = {}
			for term in tostring(t):gmatch("[^,]+") do
				term = term:match("^%s*(.-)%s*$"):lower()
				if term ~= "" then table.insert(bring.custom, term) end
			end
		end })
end)
T.Bring:Dropdown({ Title = "Mobs para trazer", Values = mobNames, Value = {}, Multi = true, AllowNone = true,
	Callback = function(v) bring.mobs = toSet(type(v) == "table" and v or { v }) end })
T.Bring:Dropdown({ Title = "Destino", Values = destNames, Value = "Eu",
	Callback = function(v) bring.dest = type(v) == "table" and v[1] or v end })
button(T.Bring, "Definir ponto fixo aqui", "Salva sua posição atual como o destino Ponto fixo", function()
	local r = root()
	if r then bring.fixed = r.CFrame * CFrame.new(0, 3, 0) note("Trazer", "Ponto fixo salvo") end
end)
button(T.Bring, "Trazer filhos perdidos", "Move todos os Lost Child para perto de você uma vez (movimento só do seu lado)", function()
	local c, r = chars(), root()
	if not (c and r) then return end
	local n = 0
	for _, name in ipairs(childNames) do
		local m = c:FindFirstChild(name)
		if m then m:PivotTo(r.CFrame * CFrame.new(n * 3, 3, 0)) n += 1 end
	end
	note("Trazer", n .. " filho(s) movido(s)")
end)
slider(T.Bring, "Alcance a partir de você (studs)", 50, 5000, 5000, function(v) bring.range = v end)
slider(T.Bring, "Itens por tick", 1, 100, 20, function(v) bring.batch = v end)
slider(T.Bring, "Intervalo do tick (ms)", 50, 1000, 250, function(v) bring.interval = v / 1000 end)
T.Bring:Toggle({ Title = "Mais próximos primeiro", Value = true, Default = true, Callback = function(s) bring.nearest = s end })
T.Bring:Toggle({ Title = "Espalhar em pilha", Desc = "Espaça os itens em grade no destino em vez de empilhar", Value = true, Default = true, Callback = function(s) bring.spread = s end })
toggle(T.Bring, "Incluir TempStorage", "Também puxa de ReplicatedStorage.TempStorage", function(s) bring.temp = s end)
button(T.Bring, "Trazer uma vez", "Um lote agora", function() task.spawn(bringTick) end)
toggle(T.Bring, "Trazer (contínuo)", "Puxa a cada tick; com destino Eu, os itens te seguem", function(s)
	on.bring = s
	if s then loop("bring", 0, function() bringTick() task.wait(bring.interval) end) else bset("Parado") end
end)

local function espToggle(name, list, col)
	local set, tag = toSet(list), "ESP_" .. (name:gsub("%W", ""))
	local function add(i)
		if i:IsA("Model") and set[i.Name] then tagModel(i, tag, col) end
	end
	local function clear()
		drop(tag)
		local f = items()
		if not f then return end
		for _, i in ipairs(f:GetChildren()) do untag(i, tag) end
	end
	table.insert(cleanups, clear)
	toggle(T.ESP, "ESP de " .. name, "Destaque e nome", function(s)
		clear()
		local f = items()
		if not (s and f) then return end
		for _, i in ipairs(f:GetChildren()) do add(i) end
		listen(tag, f.ChildAdded, function(i) task.wait(0.3) add(i) end)
	end)
end

for _, g in ipairs(groups) do espToggle(g[1], g[2], g[3]) end
espToggle("Itens", lootNames, Color3.fromRGB(255, 255, 255))

---------------------------------------------------------------- Combate
local auraDist, treeDist = 70, 100
local function auraRange() return turbo and 5000 or auraDist end
local function treeRange() return turbo and 5000 or treeDist end
local treeNames = toSet({ "Small Tree", "TreeBig1", "TreeBig2" })
local smallTree = toSet({ "Small Tree" })
local fastDt = function() return turbo and 0.03 or 0.1 end

slider(T.Combat, "Distância do Kill Aura", 20, 1200, 70, function(v) auraDist = v end)
slider(T.Combat, "Golpes por alvo (Kill Aura)", 1, 5, 1, function(v) hitsPerTick = v end)
local function auraTick()
	local c = chars()
	if not c then return end
	local list = {}
	for _, m in ipairs(c:GetChildren()) do
		if m ~= lp.Character and not m.Name:find("Lost Child", 1, true) and not Players:GetPlayerFromCharacter(m) then
			table.insert(list, m)
		end
	end
	strike(list, auraRange())
end
job("aura", fastDt, auraTick)
toggle(T.Combat, "Kill Aura", "Ataca todo mob no alcance, desequipa a arma ao desligar", function(s)
	setJob("aura", s)
	if not s then
		equipped = nil
		local t, u = weapon(), remote("UnequipItemHandle")
		if t and u then u:FireServer("FireAllClients", t) end
	end
end)

slider(T.Combat, "Distância do Tree Aura", 20, 100, 100, function(v) treeDist = v end)
local function treeTick() strike(treesIn(treeNames), treeRange()) end
job("trees", fastDt, treeTick)
toggle(T.Combat, "Tree Aura", "Corta árvores no alcance", function(s) setJob("trees", s) end)

-- Anti-Wolf: ancora lobos e ursos sem colisão, segura todos espalhados em grade 10 studs acima
-- de você e, ao soltar, restaura Anchored, CanCollide e a posição de onde foram pegos.
local hostile, tracked, antiSlot = toSet({ "Wolf", "Alpha Wolf", "Bear" }), {}, 0
local antiFixed = false -- false: segura acima de você; true: segura no ponto fixo (0, 10, 0), como o Nexon
local function track(m)
	local known = tracked[m]
	if known then return known end
	antiSlot += 1
	local info = { parts = {}, slot = antiSlot, home = m:GetPivot() }
	local function grab(p)
		if p:IsA("BasePart") and info.parts[p] == nil then
			info.parts[p] = { p.Anchored, p.CanCollide }
			p.Anchored, p.CanCollide = true, false
		end
	end
	for _, p in ipairs(m:GetDescendants()) do grab(p) end
	info.conn = m.DescendantAdded:Connect(grab)
	tracked[m] = info
	return info
end
local function releaseHeld()
	for m, info in pairs(tracked) do
		info.conn:Disconnect()
		for p, s in pairs(info.parts) do
			if p.Parent then p.Anchored, p.CanCollide = s[1], s[2] end
		end
		if m.Parent then pcall(function() m:PivotTo(info.home) end) end
	end
	tracked, antiSlot = {}, 0
end
table.insert(cleanups, function() drop("anti") releaseHeld() end)
toggle(T.Combat, "Anti-Wolf: ponto fixo", "Segura lobos e ursos em (0, 10, 0) do mapa em vez de acima de você (ligue antes de ativar o Anti-Wolf)", function(s)
	antiFixed = s
end)
toggle(T.Combat, "Anti-Wolf", "Segura lobos e ursos espalhados 10 studs acima de você e os solta ao desligar", function(s)
	drop("anti") releaseHeld()
	if not s then return end
	listen("anti", Run.Heartbeat, function()
		local r, c = root(), chars()
		if not (r and c) then return end
		for m, info in pairs(tracked) do
			if not m.Parent then info.conn:Disconnect() tracked[m] = nil end
		end
		for _, m in ipairs(c:GetChildren()) do
			if m:IsA("Model") and hostile[m.Name] then
				local slot = track(m).slot - 1
				m:PivotTo(antiFixed and CFrame.new((slot % 6 - 2.5) * 3, 10, (math.floor(slot / 6) % 6 - 2.5) * 3) or (r.CFrame * CFrame.new((slot % 6 - 2.5) * 3, 10, (math.floor(slot / 6) % 6 - 2.5) * 3)))
			end
		end
	end)
end)

---------------------------------------------------------------- Jogador
local speed, speedOn = 70, false
slider(T.Player, "Velocidade (WalkSpeed)", 20, 1200, 70, function(v) speed = v end)
toggle(T.Player, "Velocidade", "Aplica o valor do slider", function(s)
	speedOn = s
	if not s then local h = hum() if h then h.WalkSpeed = 16 end end
end)
conns.speed = Run.Heartbeat:Connect(function()
	local h = hum()
	if speedOn and h and h.WalkSpeed ~= speed then h.WalkSpeed = speed end
end)

button(T.Player, "Modo Deus", "Script de terceiros do hub Nexon, não testado", function()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/ProBaconHub/DATABASE/refs/heads/main/99%20Nights%20in%20the%20Forest/Infinite%20Health.lua"))()
end)

toggle(T.Player, "Luz total (Full Bright)", "", function(s)
	drop("bright")
	if s then
		lightBackup = lightBackup or { Light.Ambient, Light.ColorShift_Bottom, Light.ColorShift_Top, Light.Brightness, Light.ClockTime, fogBackup and fogBackup.stop or Light.FogEnd }
		listen("bright", Run.RenderStepped, function()
			Light.Ambient, Light.ColorShift_Bottom, Light.ColorShift_Top = Color3.new(1, 1, 1), Color3.new(1, 1, 1), Color3.new(1, 1, 1)
			Light.Brightness, Light.ClockTime, Light.FogEnd = 2, 14, 1e6
		end)
	else
		restoreLight()
	end
end)

local jumpPower, jumpOn = 100, false
slider(T.Player, "Força do pulo (JumpPower)", 50, 700, 100, function(v) jumpPower = v end)
toggle(T.Player, "Pulo", "Aplica o slider de JumpPower", function(s)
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

toggle(T.Player, "Noclip", "", function(s)
	drop("noclip")
	if s then
		listen("noclip", Run.Stepped, function()
			local c = lp.Character
			if c then for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide = false end end end
		end)
	end
end)

local flySpeed = 80
slider(T.Player, "Velocidade do voo", 20, 500, 80, function(v) flySpeed = v end)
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

local holdOrig = setmetatable({}, { __mode = "k" })
local function instant(d)
	if d:IsA("ProximityPrompt") then
		if holdOrig[d] == nil then holdOrig[d] = d.HoldDuration end
		d.HoldDuration = 0
	end
end
local function restoreHold()
	drop("prompt")
	for d, v in pairs(holdOrig) do
		if d.Parent then d.HoldDuration = v end
		holdOrig[d] = nil
	end
end
table.insert(cleanups, restoreHold)
toggle(T.Player, "Interação instantânea", "Zera o tempo de segurar de todo ProximityPrompt e restaura ao desligar", function(s)
	restoreHold()
	if not s then return end
	for _, d in ipairs(WS:GetDescendants()) do instant(d) end
	listen("prompt", WS.DescendantAdded, instant)
end)

local function restoreFog()
	drop("fog")
	if not fogBackup then return end
	Light.FogStart, Light.FogEnd = fogBackup.start, fogBackup.stop
	local a = Light:FindFirstChildOfClass("Atmosphere")
	if a and fogBackup.density then a.Density = fogBackup.density end
	fogBackup = nil
end
table.insert(cleanups, restoreFog)
toggle(T.Player, "Sem neblina", "Restaura a neblina original ao desligar", function(s)
	restoreFog()
	if not s then return end
	local a = Light:FindFirstChildOfClass("Atmosphere")
	fogBackup = { start = Light.FogStart, stop = lightBackup and lightBackup[6] or Light.FogEnd, density = a and a.Density }
	listen("fog", Run.RenderStepped, function()
		Light.FogStart, Light.FogEnd = 1e6, 1e6
		local at = Light:FindFirstChildOfClass("Atmosphere")
		if at then at.Density = 0 end
	end)
end)

---------------------------------------------------------------- ESP (ao vivo)
local function liveEsp(title, flag, col, listFn)
	local tag = "LE_" .. flag
	local function clear()
		for _, m in ipairs(listFn()) do untag(m, tag) end
	end
	table.insert(cleanups, function() on[flag] = false clear() end)
	toggle(T.ESP, title, "Destaque e nome", function(s)
		on[flag] = s
		if s then loop(flag, 1.5, function() for _, m in ipairs(listFn()) do tagModel(m, tag, col) end end) else clear() end
	end)
end

liveEsp("ESP de mobs", "mobs", Color3.fromRGB(255, 120, 0), function()
	local out, c = {}, chars()
	if c then
		for _, m in ipairs(c:GetChildren()) do
			if m:IsA("Model") and m ~= lp.Character and not Players:GetPlayerFromCharacter(m) then table.insert(out, m) end
		end
	end
	return out
end)

-- ESP de jogadores: destaque mais "Nome | vida%" acima do personagem (recriado após o respawn).
do
	local tag, col = "PE_players", Color3.fromRGB(255, 255, 255)
	local function clear()
		for _, p in ipairs(Players:GetPlayers()) do
			if p.Character then untag(p.Character, tag) end
		end
	end
	local function update()
		for _, p in ipairs(Players:GetPlayers()) do
			local c = p ~= lp and p.Character
			if c then
				tagModel(c, tag, col)
				local bb = c:FindFirstChild(tag .. "Tag")
				local label = bb and bb:FindFirstChildOfClass("TextLabel")
				local h = c:FindFirstChildOfClass("Humanoid")
				if label and h and h.MaxHealth > 0 then
					label.Text = ("%s | %d%%"):format(p.Name, math.floor(h.Health / h.MaxHealth * 100))
				end
			end
		end
	end
	table.insert(cleanups, function() on.players = false clear() end)
	toggle(T.ESP, "ESP de jogadores", "Destaque, nome e porcentagem de vida", function(s)
		on.players = s
		if s then loop("players", 0.5, update) else clear() end
	end)
end

-- Chams de jogadores: uma BoxHandleAdornment por parte do corpo, verde para o seu time, vermelho para os outros.
do
	local chams = {}
	local function clear()
		for p, e in pairs(chams) do e.folder:Destroy() chams[p] = nil end
	end
	local function tick()
		for p, e in pairs(chams) do
			if p.Parent ~= Players or p.Character ~= e.char then e.folder:Destroy() chams[p] = nil end
		end
		for _, p in ipairs(Players:GetPlayers()) do
			local c = p ~= lp and p.Character
			if c and not chams[p] and c:FindFirstChild("HumanoidRootPart") then
				local folder = Instance.new("Folder")
				folder.Name = "Chams_" .. p.Name
				folder.Parent = guiParent()
				local col = (p.Team == lp.Team) and Color3.fromRGB(80, 255, 80) or Color3.fromRGB(255, 80, 80)
				for _, part in ipairs(c:GetChildren()) do
					if part:IsA("BasePart") then
						local b = Instance.new("BoxHandleAdornment")
						b.Adornee, b.Size, b.Color3, b.Transparency, b.AlwaysOnTop, b.ZIndex = part, part.Size, col, 0.4, true, 10
						b.Parent = folder
					end
				end
				chams[p] = { folder = folder, char = c }
			end
		end
	end
	table.insert(cleanups, function() on.chams = false clear() end)
	toggle(T.ESP, "Chams de jogadores", "Caixas através da parede: verde seu time, vermelho os outros", function(s)
		on.chams = s
		if s then loop("chams", 1, tick) else clear() end
	end)
end

local fov, fovR = nil, 100
if pcall(function() fov = Drawing.new("Circle") end) and fov then
	fov.Visible, fov.Color, fov.Thickness, fov.Filled = false, Color3.new(1, 1, 1), 1, false
	conns.fov = Run.RenderStepped:Connect(function()
		if fov.Visible then fov.Radius, fov.Position = fovR, UIS:GetMouseLocation() end
	end)
	table.insert(cleanups, function() pcall(function() fov:Remove() end) end)
	toggle(T.ESP, "Círculo de FOV", "", function(s) fov.Visible = s end)
	slider(T.ESP, "Raio do FOV", 20, 500, 100, function(v) fovR = v end)
end

---------------------------------------------------------------- Principal (extras)
local swPara = T.Main:Paragraph({ Title = "Timer do Stronghold", Desc = "N/A" })
on.sw = true
loop("sw", 1, function()
	local l = path(WS, "Map", "Landmarks", "Stronghold", "Functional", "Sign", "SurfaceGui", "Frame", "Body")
	pcall(function() swPara:SetDesc(tostring(l and l.ContentText or "N/A")) end)
end)

button(T.Main, "Ir ao Stronghold", "Usa o filho nº 5 de DoorRight.Model, frágil", function()
	local m = path(WS, "Map", "Landmarks", "Stronghold", "Functional", "EntryDoors", "DoorRight", "Model")
	local d = m and m:GetChildren()[5]
	if d and d:IsA("BasePart") then tp(d.CFrame + Vector3.new(0, 5, 0)) else note("Stronghold", "Parte da porta não encontrada") end
end)

button(T.Main, "Ir ao baú de diamante", "", function()
	local f = items()
	local mesh = f and path(f, "Stronghold Diamond Chest", "ChestLid", "Meshes/diamondchest_Cube.002")
	if mesh and mesh:IsA("BasePart") then tp(mesh.CFrame + Vector3.new(0, 5, 0)) else note("Baú de diamante", "Malha do baú não encontrada") end
end)

local safe = {}
local function clearSafe() for _, p in ipairs(safe) do p:Destroy() end safe = {} end
table.insert(cleanups, clearSafe)
toggle(T.Main, "Plataforma Safe Zone", "Chão 3x3 de peças de 2048 studs na altura 100", function(s)
	clearSafe()
	if not s then return end
	for dx = -1, 1 do
		for dz = -1, 1 do
			local p = Instance.new("Part")
			p.Name, p.Size, p.Position, p.Anchored, p.Transparency = "SafeZoneBaseplate", Vector3.new(2048, 1, 2048), Vector3.new(dx * 2048, 100, dz * 2048), true, 0.8
			p.Parent = WS
			table.insert(safe, p)
		end
	end
end)
button(T.Main, "Ir à Safe Zone", "", function() tp(CFrame.new(0, 110, 0)) end)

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
toggle(T.Main, "Trazer árvores pequenas", "Move toda Small Tree para a sua frente e as devolve ao desligar", function(s)
	if not s then return restoreTrees() end
	local r = root()
	if not r then return end
	local target = r.CFrame * CFrame.new(0, 0, -10)
	for _, t in ipairs(treesIn(smallTree)) do
		local tr = trunkOf(t)
		if tr then
			treeOrig[t] = treeOrig[t] or tr.CFrame
			t.PrimaryPart = tr
			tr.Anchored, tr.CanCollide = false, false
			t:PivotTo(target * CFrame.new(math.random(-5, 5), 0, math.random(-5, 5)))
			tr.Anchored = true
		end
	end
end)

---------------------------------------------------------------- Auto plantar
-- O nome do remote de plantio e os argumentos NÃO são conhecidos (nenhuma fonte pública que achei mostra o código).
-- Por isso nada é inventado: o script grava a chamada real que o jogo faz quando você planta UMA muda à mão
-- e depois repete essa mesma chamada, trocando só a posição (Vector3/CFrame) e a muda (Instance chamada "Sapling").
local plant = { remote = nil, method = nil, args = nil, capturing = false, alive = true, hooked = false, radius = 8 }
local plantPara = T.Main:Paragraph({ Title = "Auto plantar", Desc = "Sem captura ainda" })
local function plantSay(t) pcall(function() plantPara:SetDesc(t) end) end
local skipRemotes = toSet({ "RequestStartDraggingItem", "StopDraggingItem" })
local coin = { remote = nil, method = nil, args = nil, capturing = false, range = 300, walk = false }
local coinSay -- definido na seção Auto moedas, usado pelo hook de captura

local function describeCapture()
	local t = {}
	for i = 1, plant.args.n do
		local a = plant.args[i]
		t[i] = typeof(a) == "Instance" and ("Instance:" .. a.Name) or typeof(a)
	end
	return ("Capturado: %s (%s), argumentos: %s"):format(plant.remote.Name, plant.method, table.concat(t, ", "))
end

local function looksLikePlant(remoteInst, ...)
	local n = remoteInst.Name:lower()
	if n:find("plant", 1, true) or n:find("sapling", 1, true) then return true end
	for i = 1, select("#", ...) do
		local a = select(i, ...)
		if typeof(a) == "Instance" and a.Name == "Sapling" then return true end
	end
	return false
end

local function installPlantHook()
	if plant.hooked then return true end
	if not (hookmetamethod and getnamecallmethod) then return false end
	local remoteFolder = Rep:FindFirstChild("RemoteEvents")
	if not remoteFolder then return false end
	local old
	local function handler(self, ...)
		-- getnamecallmethod() primeiro: chamar outro método de Instance antes mudaria o estado.
		local m = getnamecallmethod()
		if plant.capturing and plant.alive and (m == "FireServer" or m == "InvokeServer")
			and typeof(self) == "Instance" and self.Parent == remoteFolder and not skipRemotes[self.Name]
			and not (checkcaller and checkcaller()) then
			local ok, hit = pcall(looksLikePlant, self, ...)
			if ok and hit then
				plant.remote, plant.method, plant.args = self, m, table.pack(...)
				plant.capturing = false
				task.defer(function() plantSay(describeCapture()) end)
			end
		end
		-- Captura de coleta de moeda: qualquer remote de RemoteEvents cujo argumento seja uma Instance "Coin Stack" (ou filha dela).
		if coin.capturing and plant.alive and (m == "FireServer" or m == "InvokeServer")
			and typeof(self) == "Instance" and self.Parent == remoteFolder and not skipRemotes[self.Name]
			and not (checkcaller and checkcaller()) then
			for i = 1, select("#", ...) do
				local a = select(i, ...)
				if typeof(a) == "Instance" and (a.Name == "Coin Stack" or (a.Parent and a.Parent.Name == "Coin Stack")) then
					coin.remote, coin.method, coin.args = self, m, table.pack(...)
					coin.capturing = false
					task.defer(function() if coinSay then coinSay("Capturado: " .. coin.remote.Name .. " (" .. coin.method .. ")") end end)
					break
				end
			end
		end
		return old(self, ...)
	end
	old = hookmetamethod(game, "__namecall", newcclosure and newcclosure(handler) or handler)
	plant.hooked = true
	return true
end

local function nextSapling()
	local inv = lp:FindFirstChild("Inventory")
	local held = inv and inv:FindFirstChild("Sapling")
	if held then return held end
	local f, r = items(), root()
	if not (f and r) then return end
	local best, bd
	for _, i in ipairs(f:GetChildren()) do
		if i.Name == "Sapling" and i:IsA("Model") and not busy[i] then
			local d = (i:GetPivot().Position - r.Position).Magnitude
			if not bd or d < bd then best, bd = i, d end
		end
	end
	return best
end

local function groundAt(x, z, fromY)
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { lp.Character }
	local f = items()
	if f then table.insert(ignore, f) end
	p.FilterDescendantsInstances = ignore
	local res = WS:Raycast(Vector3.new(x, fromY + 60, z), Vector3.new(0, -200, 0), p)
	return res and res.Position
end

local function buildPlantArgs(pos, sap)
	local out = { n = plant.args.n }
	for i = 1, plant.args.n do
		local a = plant.args[i]
		local t = typeof(a)
		if t == "Vector3" then out[i] = pos
		elseif t == "CFrame" then out[i] = CFrame.new(pos) * (a - a.Position)
		elseif t == "Instance" and a.Name == "Sapling" then out[i] = sap
		else out[i] = a end
	end
	return out
end

local function plantTick()
	local r = root()
	if not (plant.remote and plant.args and r) then return end
	if not plant.remote.Parent then warnOnce("Auto plantar", "o remote capturado não existe mais; capture de novo") return end
	local sap = nextSapling()
	if not sap then warnOnce("Auto plantar", "nenhuma Sapling no Inventory nem em workspace.Items") return end
	local ang, dist = math.random() * math.pi * 2, math.random() * plant.radius
	local pos = groundAt(r.Position.X + math.cos(ang) * dist, r.Position.Z + math.sin(ang) * dist, r.Position.Y)
	if not pos then return end
	busy[sap] = true
	task.delay(2, function() busy[sap] = nil end)
	local a = buildPlantArgs(pos, sap)
	if plant.method == "InvokeServer" then plant.remote:InvokeServer(table.unpack(a, 1, a.n)) else plant.remote:FireServer(table.unpack(a, 1, a.n)) end
end

table.insert(cleanups, function() plant.alive = false plant.capturing = false end)
toggle(T.Main, "Capturar plantio", "Ligue e plante UMA muda à mão: o script grava a chamada do jogo (precisa de hookmetamethod no executor)", function(s)
	if not s then plant.capturing = false return end
	if not installPlantHook() then
		plantSay("Seu executor não tem hookmetamethod/getnamecallmethod. Capture com o SimpleSpy e me mande o log do plantio.")
		note("Auto plantar", "Executor sem hookmetamethod")
		return
	end
	plant.capturing = true
	plantSay("Aguardando: plante uma muda à mão agora")
end)
button(T.Main, "Limpar captura", "Esquece a chamada gravada", function()
	plant.remote, plant.method, plant.args, plant.capturing = nil, nil, nil, false
	plantSay("Sem captura ainda")
end)
slider(T.Main, "Raio de plantio (studs)", 2, 30, 8, function(v) plant.radius = v end)
job("plant", 0.5, plantTick)
toggle(T.Main, "Auto plantar", "Repete a chamada capturada em volta de você, uma muda a cada 0,5 s", function(s)
	if s and not plant.args then note("Auto plantar", "Capture um plantio primeiro") return end
	setJob("plant", s)
end)

---------------------------------------------------------------- Auto moedas
-- Ordem de tentativa por moeda ("Coin Stack" em workspace.Items): 1) chamada de remote capturada,
-- 2) ProximityPrompt (fireproximityprompt), 3) TouchInterest (firetouchinterest).
-- Não sei qual desses o jogo usa; se nenhum existir na moeda, o script avisa em vez de fingir que coletou.
local coinPara = T.Main:Paragraph({ Title = "Auto moedas", Desc = "Tenta prompt e toque sozinho; se não pegar, use 'Capturar coleta de moeda'" })
coinSay = function(t) pcall(function() coinPara:SetDesc(t) end) end

local function coinTargets()
	local f, r = items(), root()
	local list = {}
	if not (f and r) then return list end
	for _, i in ipairs(f:GetChildren()) do
		if i.Name == "Coin Stack" and i:IsA("Model") and not busy[i] then
			local d = (i:GetPivot().Position - r.Position).Magnitude
			if d <= coin.range then table.insert(list, { i, d }) end
		end
	end
	table.sort(list, function(a, b) return a[2] < b[2] end)
	return list
end

local function collectCoin(c, r)
	if coin.args and coin.remote and coin.remote.Parent then
		local out = { n = coin.args.n }
		for k = 1, coin.args.n do
			local a = coin.args[k]
			if typeof(a) == "Instance" and a.Name == "Coin Stack" then out[k] = c
			elseif typeof(a) == "Instance" and a.Parent and a.Parent.Name == "Coin Stack" then out[k] = c:FindFirstChild(a.Name, true) or c
			else out[k] = a end
		end
		if coin.method == "InvokeServer" then coin.remote:InvokeServer(table.unpack(out, 1, out.n)) else coin.remote:FireServer(table.unpack(out, 1, out.n)) end
		return "remote"
	end
	if fireproximityprompt then
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("ProximityPrompt") then
				d.HoldDuration, d.RequiresLineOfSight, d.MaxActivationDistance = 0, false, math.max(d.MaxActivationDistance, 1000)
				fireproximityprompt(d)
				return "prompt"
			end
		end
	end
	if firetouchinterest then
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("TouchTransmitter") and d.Parent and d.Parent:IsA("BasePart") then
				firetouchinterest(r, d.Parent, 0)
				firetouchinterest(r, d.Parent, 1)
				return "touch"
			end
		end
	end
	return nil
end

local function coinTick()
	local r = root()
	if not r then return end
	local home, used, hit, failed = r.CFrame, 0, 0, false
	for _, e in ipairs(coinTargets()) do
		if used >= 8 then break end
		local c = e[1]
		busy[c] = true
		task.delay(1.5, function() busy[c] = nil end)
		if coin.walk then r.CFrame = c:GetPivot() + Vector3.new(0, 3, 0) task.wait(0.1) end
		if collectCoin(c, r) then hit += 1 else failed = true end
		used += 1
	end
	if coin.walk and used > 0 then r.CFrame = home end
	if failed and hit == 0 then
		warnOnce("Auto moedas", "Coin Stack sem remote capturado, ProximityPrompt ou TouchInterest (ou executor sem fireproximityprompt/firetouchinterest). Use 'Capturar coleta de moeda'.")
	end
end

table.insert(cleanups, function() coin.capturing = false end)
toggle(T.Main, "Capturar coleta de moeda", "Ligue e pegue UMA moeda à mão: grava o remote da coleta (precisa de hookmetamethod)", function(s)
	if not s then coin.capturing = false return end
	if not installPlantHook() then
		coinSay("Executor sem hookmetamethod: só prompt e toque estão disponíveis")
		return
	end
	coin.capturing = true
	coinSay("Aguardando: pegue uma moeda à mão agora")
end)
button(T.Main, "Limpar captura de moeda", "Esquece a chamada gravada", function()
	coin.remote, coin.method, coin.args, coin.capturing = nil, nil, nil, false
	coinSay("Captura de moeda apagada")
end)
slider(T.Main, "Alcance das moedas (studs)", 20, 2000, 300, function(v) coin.range = v end)
toggle(T.Main, "Ir até a moeda ao coletar", "Teletransporta até cada moeda e volta ao ponto de origem (ajuda se o prompt exigir distância)", function(s) coin.walk = s end)
job("coins", 0.4, coinTick)
toggle(T.Main, "Auto coletar moedas", "Até 8 Coin Stack por ciclo de 0,4 s, das mais próximas para as mais longe", function(s) setJob("coins", s) end)

---------------------------------------------------------------- Extras (câmera, teleporte, pontos)
local camFov, fovBackup, zoomBackup = 70, nil, nil
slider(T.Player, "FOV da câmera", 30, 120, 70, function(v) camFov = v end)
toggle(T.Player, "Aplicar FOV", "Restaura o FOV original ao desligar", function(s)
	drop("camfov")
	local cam = WS.CurrentCamera
	if s and cam then
		fovBackup = fovBackup or cam.FieldOfView
		listen("camfov", Run.RenderStepped, function()
			local c = WS.CurrentCamera
			if c then c.FieldOfView = camFov end
		end)
	elseif fovBackup then
		if cam then cam.FieldOfView = fovBackup end
		fovBackup = nil
	end
end)
toggle(T.Player, "Zoom da câmera sem limite", "Libera o CameraMaxZoomDistance e restaura ao desligar", function(s)
	if s then
		zoomBackup = zoomBackup or lp.CameraMaxZoomDistance
		lp.CameraMaxZoomDistance = 1e5
	elseif zoomBackup then
		lp.CameraMaxZoomDistance = zoomBackup
		zoomBackup = nil
	end
end)
table.insert(cleanups, function()
	local c = WS.CurrentCamera
	if fovBackup and c then c.FieldOfView = fovBackup end
	fovBackup = nil
	if zoomBackup then lp.CameraMaxZoomDistance = zoomBackup end
	zoomBackup = nil
end)

toggle(T.Player, "Ctrl + clique para teleportar", "Só PC: segure LeftControl e clique no chão", function(s)
	drop("clicktp")
	if not s then return end
	listen("clicktp", UIS.InputBegan, function(input, processed)
		if processed or input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		if not UIS:IsKeyDown(Enum.KeyCode.LeftControl) then return end
		local hit = lp:GetMouse().Hit
		if hit then tp(CFrame.new(hit.Position + Vector3.new(0, 4, 0))) end
	end)
end)

local waypoints = {}
for n = 1, 3 do
	button(T.Misc, "Salvar ponto " .. n, "Guarda a posição atual", function()
		local r = root()
		if r then waypoints[n] = r.CFrame note("Ponto " .. n, "Salvo") end
	end)
	button(T.Misc, "Ir ao ponto " .. n, "", function()
		if waypoints[n] then tp(waypoints[n]) else note("Ponto " .. n, "Nenhuma posição salva") end
	end)
end

---------------------------------------------------------------- Quantum
local lastRescue, lastChest = {}, -999
-- Só um resgate do Quantum por vez, porque cada um move o seu personagem.
local rescueBusy = false
local status = T.Quantum:Paragraph({ Title = "Status", Desc = "Desligado" })
local function setStatus(t) pcall(function() status:SetDesc(t) end) end

local qCollect, qGrind, qBio, qAlways = true, false, false, false

local function fireLevel()
	local f = path(WS, "Map", "Campground", "MainFire", "Center", "BillboardGui", "Frame", "Background", "Fill")
	return f and f.Size.X.Scale
end

local function feedFire(cf)
	local f, lvl = items(), fireLevel()
	if not f or (not qAlways and lvl and lvl >= 0.7) then return end
	local left = lvl and math.huge or 3
	for _, i in ipairs(f:GetChildren()) do
		if not on.q or left <= 0 then return end
		if i:IsA("Model") and qSets.fuel[i.Name] and (i:GetPivot().Position - cf.Position).Magnitude > 6 then
			pull(i, cf) task.wait(0.2)
			left -= 1
			lvl = fireLevel()
			if not qAlways and lvl and lvl >= 1 then return end
		end
	end
end

-- Itens já entregues ao moedor (com Moer metal ligado) ou ao processador (com Biocombustível ligado)
-- não podem ser puxados de volta para o estoque pelo coletor.
local function nearWorkSpot(pos)
	if qGrind and (pos - GRINDER.Position).Magnitude <= 10 then return true end
	if qBio then
		local bp = path(WS, "Structures", "Biofuel Processor", "Part")
		if bp and (pos - bp.Position).Magnitude <= 10 then return true end
	end
	return false
end

local collectCap = 25
local function collectAll(fire, force)
	local f = items()
	if not f then return end
	local stash = stashCF(fire)
	local firePos, stashPos, n = fire.Position, stash.Position, 0
	local cap = turbo and math.max(200, collectCap) or collectCap
	for _, i in ipairs(f:GetChildren()) do
		if not (force or on.q) or n >= cap then return end
		if i:IsA("Model") and not chestNames[i.Name] then
			local pos = i:GetPivot().Position
			if (pos - firePos).Magnitude > 12 and (pos - stashPos).Magnitude > 10 and not nearWorkSpot(pos) then
				pull(i, stash * CFrame.new(math.random(-6, 6), 0, math.random(-6, 6))) task.wait(turbo and 0 or 0.2)
				n += 1
			end
		end
	end
end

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
	for _, n in ipairs({ "RequestStartDraggingItem", "StopDraggingItem", "RequestOpenItemChest", "ToolDamageObject", "RequestConsumeItem" }) do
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

local function quantumBody()
	-- Sem a fogueira, campfireCF() cairia no ponto (0, 11, 0) e o ciclo arrastaria tudo para lá. Então o ciclo para.
	if not path(WS, "Map", "Campground", "MainFire") then
		setStatus("Fogueira não encontrada (Map.Campground.MainFire): ciclo pulado")
		return
	end
	local fire = campfireCF()
	local top = fireTop(fire)
	if os.clock() - lastChest > 30 then
		step("Abrindo baús", function()
			openChests()
			lastChest = os.clock()
		end)
	end
	step("Resgatando filhos", function()
		if rescueBusy then return end
		local c = chars()
		for _, n in ipairs(childNames) do
			if not on.q then return end
			-- Dispara o resgate em task separada: o ciclo segue enquanto o personagem está indo buscar o filho.
			if c and c:FindFirstChild(n) and os.clock() - (lastRescue[n] or -999) > 120 then
				rescueBusy = true
				local dest = fire * CFrame.new(0, 5, 0)
				task.spawn(function()
					local ok, found = pcall(rescue, n, dest)
					if ok and found then lastRescue[n] = os.clock() end
					rescueBusy = false
				end)
				return
			end
		end
	end)
	step("Alimentando a fogueira", function() feedFire(top) end)
	step("Cozinhando", function() feed(qSets.raw, top) end)
	if qGrind then step("Moendo sucata", function() feed(qSets.metal, GRINDER) end) end
	if qBio then
		step("Processador de biocombustível", function()
			local part = path(WS, "Structures", "Biofuel Processor", "Part")
			if part then feed(qSets.bio, CFrame.new(part.Position + Vector3.new(0, 5, 0))) end
		end)
	end
	if qCollect then step("Coletando itens", function() collectAll(fire) end) end
	setStatus("Ciclo concluído, aguardando o próximo")
end

-- Trava contra ciclos simultâneos (ex.: ao alternar o Overdrive no meio de um ciclo longo).
local qBusy = false
local function quantumCycle()
	if qBusy then return end
	qBusy = true
	local ok, err = pcall(quantumBody)
	qBusy = false
	if not ok then warn("[Quantum] " .. tostring(err)) end
end
job("q", function() return turbo and 0.5 or 3 end, quantumCycle)

T.Quantum:Toggle({ Title = "Overdrive", Desc = "Alcance da aura no mapa todo, golpes em paralelo, puxadas instantâneas, 200 itens por ciclo, tweens mais rápidos", Value = false, Default = false, Callback = function(s)
	turbo = s
	for k in pairs(jobs) do if on[k] then startJob(k) end end
end })

T.Quantum:Toggle({ Title = "Coletar tudo", Desc = "Junta todo item solto (madeira, metal, diamantes, comida, ferramentas) num estoque a 20 studs da fogueira", Value = true, Default = true, Callback = function(s) qCollect = s end })
slider(T.Quantum, "Itens por ciclo de coleta", 25, 500, 25, function(v) collectCap = v end)
-- Quando o Modo Quantum já faz a coleta, esta tarefa fica quieta para não puxar o mesmo item duas vezes ao mesmo tempo.
job("collect", 3, function()
	if (on.q and qCollect) or not path(WS, "Map", "Campground", "MainFire") then return end
	collectAll(campfireCF(), true)
end)
toggle(T.Quantum, "Coleta automática", "Junta itens soltos no estoque a cada 3s, sem precisar do Modo Quantum", function(s) setJob("collect", s) end)
T.Quantum:Toggle({ Title = "Sempre alimentar a fogueira", Desc = "Alimenta com combustível a cada ciclo, ignorando o nível do fogo (gasta sua madeira)", Value = false, Default = false, Callback = function(s) qAlways = s end })
T.Quantum:Toggle({ Title = "Processador de biocombustível", Desc = "Alimenta cenouras, carne e toras no Structures.Biofuel Processor", Value = false, Default = false, Callback = function(s) qBio = s end })
T.Quantum:Toggle({ Title = "Moer metal", Desc = "Manda sucata para o moedor em vez de guardar", Value = false, Default = false, Callback = function(s) qGrind = s end })

local function itemPicker(label, key)
	T.Quantum:Dropdown({ Title = label, Values = qValues[key], Value = extend(qDefaults[key]), Multi = true, AllowNone = true,
		Callback = function(v) qSets[key] = toSet(type(v) == "table" and v or { v }) end })
end
itemPicker("Itens de combustível da fogueira", "fuel")
itemPicker("Itens para cozinhar", "raw")
itemPicker("Itens do moedor (usado em Moer metal)", "metal")
itemPicker("Itens do biocombustível", "bio")

-- Só as tarefas que o Quantum ligou sozinho são desligadas depois, então
-- Kill Aura / Tree Aura / Comer automático ligados à mão continuam ligados.
local qStarted = {}
local qAuto = { "aura", "trees", "eat" }
toggle(T.Quantum, "Modo Quantum", "Baús, resgate de filhos, fogueira, cozinhar, coletar, comer, kill aura e tree aura", function(s)
	on.q = s
	if s then
		for _, k in ipairs(qAuto) do
			if not on[k] then on[k] = true qStarted[k] = true end
		end
		preflight()
		for _, k in ipairs({ "aura", "trees", "eat", "q" }) do startJob(k) end
	else
		for k in pairs(qStarted) do on[k] = false end
		qStarted = {}
		setStatus("Desligado")
	end
end)

---------------------------------------------------------------- Diversos
button(T.Misc, "Ir à fogueira", "", function() tp(campfireCF() + Vector3.new(0, 5, 0)) end)
button(T.Misc, "Ir ao acampamento", "", function() tp(CFrame.new(0, 8, 0)) end)

toggle(T.Misc, "Esconder notificações", "Remove o NotificationFrame do Roblox e apaga de novo se ele voltar (não restaura ao desligar)", function(s)
	drop("notif")
	if not s then return end
	local rg = game:GetService("CoreGui"):FindFirstChild("RobloxGui")
	if not rg then note("Notificações", "RobloxGui não encontrado") return end
	local function clearNotif(c)
		if c.Name == "NotificationFrame" or c.Name == "SendNotificationInfo" then c:Destroy() end
	end
	for _, c in ipairs(rg:GetChildren()) do clearNotif(c) end
	listen("notif", rg.ChildAdded, clearNotif)
end)

toggle(T.Misc, "Anti AFK", "", function(s)
	drop("afk")
	if s then listen("afk", lp.Idled, function() VU:CaptureController() VU:ClickButton2(Vector2.new()) end) end
end)

-- O dropdown pode disparar o callback ao ser criado; ignora o primeiro instante para não teleportar sozinho.
local tpArmed = false
task.delay(1.5, function() tpArmed = true end)
T.Misc:Dropdown({ Title = "Ir ao item mais próximo", Values = lootNames, Value = lootNames[1], Callback = function(v)
	if not tpArmed then return end
	local name, f, r = type(v) == "table" and v[1] or v, items(), root()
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

button(T.Misc, "Boost de FPS", "Sombras off, qualidade mínima, partículas off", function()
	Light.GlobalShadows = false
	pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
	for _, d in ipairs(WS:GetDescendants()) do
		if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Smoke") or d:IsA("Sparkles") then d.Enabled = false end
	end
end)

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

button(T.Misc, "Infinite Yield", "Terceiros", function()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source"))()
end)
button(T.Misc, "Emote GUI", "Terceiros", function()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/dimension-sources/random-scripts-i-found/refs/heads/main/r6%20animations"))()
end)
button(T.Misc, "Turtle Spy", "Terceiros, registra remotes", function()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/Turtle-Brand/Turtle-Spy/main/source.lua", true))()
end)

button(T.Misc, "Descarregar", "Para tudo e fecha a janela", function()
	for k in pairs(on) do on[k] = false end
	speedOn, jumpOn = false, false
	for _, f in ipairs(cleanups) do pcall(f) end
	for k in pairs(conns) do drop(k) end
	local h = hum()
	if h then h.WalkSpeed, h.JumpPower = 16, 50 end
	restoreLight()
	pcall(function() Window:Destroy() end)
end)

pcall(function() Window:SelectTab(1) end)
note("99 Nights", "Carregado")
