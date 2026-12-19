local WindUI

local Loader = (function()
	local RS = game:GetService("RunService")
	local M = {}
	M.__index = M

	function M.new(title)
		local self = setmetatable({ target = 0, shown = 0, lines = {} }, M)
		local gui = Instance.new("ScreenGui")
		gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = "NightsLoader", true, false, 2147483647
		pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
		local okp = pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
		if not okp or not gui.Parent then gui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") end
		self.gui = gui

		local root = Instance.new("Frame")
		root.Size, root.BackgroundColor3, root.BorderSizePixel, root.Active, root.Parent = UDim2.fromScale(1, 1), Color3.fromRGB(8, 10, 14), 0, true, gui
		self.root = root

		local function label(text, size, y, color, font)
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency, l.Text, l.TextSize, l.TextColor3, l.Font = 1, text, size, color, font
			l.AnchorPoint, l.Position, l.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, y), UDim2.new(0.8, 0, 0, size + 8)
			l.Parent = root
			return l
		end

		local titleL = label(title, 34, 0.32, Color3.new(1, 1, 1), Enum.Font.GothamBold)
		self.status = label("Iniciando", 18, 0.42, Color3.fromRGB(190, 200, 210), Enum.Font.GothamMedium)

		local bar = Instance.new("Frame")
		bar.AnchorPoint, bar.Position, bar.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.new(0.5, 0, 0, 10)
		bar.BackgroundColor3, bar.BorderSizePixel, bar.Parent = Color3.fromRGB(30, 34, 42), 0, root
		Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)
		local fill = Instance.new("Frame")
		fill.Size, fill.BackgroundColor3, fill.BorderSizePixel, fill.Parent = UDim2.fromScale(0, 1), Color3.fromRGB(90, 200, 120), 0, bar
		Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

		local pct = label("0%", 22, 0.56, Color3.new(1, 1, 1), Enum.Font.GothamBold)
		local logL = label("", 15, 0.7, Color3.fromRGB(140, 150, 165), Enum.Font.Code)
		logL.Size, logL.TextYAlignment, logL.TextWrapped = UDim2.new(0.7, 0, 0, 140), Enum.TextYAlignment.Top, true
		self.logL = logL

		local car = Instance.new("Frame")
		car.AnchorPoint, car.Position, car.Size, car.BackgroundTransparency, car.ZIndex, car.Parent = Vector2.new(0.5, 1), UDim2.new(0, 0, 0, -2), UDim2.fromOffset(56, 26), 1, 3, bar
		local function box(x, y, w, h, color, radius, parent)
			local f = Instance.new("Frame")
			f.Position, f.Size, f.BackgroundColor3, f.BorderSizePixel, f.ZIndex, f.Parent = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), color, 0, 3, parent or car
			if radius then Instance.new("UICorner", f).CornerRadius = radius end
			return f
		end
		box(0, 10, 56, 10, Color3.fromRGB(230, 70, 70), UDim.new(0, 4))
		box(14, 2, 28, 9, Color3.fromRGB(200, 55, 55), UDim.new(0, 4))
		box(17, 4, 22, 5, Color3.fromRGB(170, 220, 255), UDim.new(0, 2))
		box(52, 12, 4, 3, Color3.fromRGB(255, 230, 120), UDim.new(0, 1))
		local wheels = {}
		for _, x in ipairs({ 8, 38 }) do
			local w = box(x, 16, 10, 10, Color3.fromRGB(25, 25, 30), UDim.new(1, 0))
			w.ZIndex = 4
			local spoke = box(1, 4, 8, 2, Color3.fromRGB(190, 190, 200), nil, w)
			spoke.ZIndex = 5
			table.insert(wheels, w)
		end
		local streaks = {}
		for i, x in ipairs({ -18, -32, -46 }) do
			local l = box(x, 6 + i * 4, 14, 2, Color3.new(1, 1, 1), UDim.new(1, 0))
			l.BackgroundTransparency = 1
			table.insert(streaks, l)
		end

		self.conn = RS.RenderStepped:Connect(function(dt)
			local prev = self.shown
			self.shown += (self.target - self.shown) * math.min(1, dt * (1.5 + 10 * (self.shown / 100) ^ 2))
			if self.target - self.shown < 0.05 then self.shown = self.target end
			fill.Size = UDim2.fromScale(self.shown / 100, 1)
			local v = (self.shown - prev) / math.max(dt, 1e-3)
			local moving = v > 0.3
			car.Position = UDim2.new(self.shown / 100, 0, 0, moving and (-2 - math.abs(math.sin(os.clock() * 25)) * 1.5) or -2)
			for _, w in ipairs(wheels) do w.Rotation += (self.shown - prev) * 50 end
			for i, l in ipairs(streaks) do l.BackgroundTransparency = 1 - math.clamp(v / 40, 0, 1) * (1 - (i - 1) * 0.25) end
			pct.Text = ("%d%%"):format(math.floor(self.shown + 0.5))
			local k = (math.sin(os.clock() * 3) + 1) / 2
			titleL.TextColor3 = Color3.fromRGB(110, 210, 130):Lerp(Color3.new(1, 1, 1), k)
		end)
		return self
	end

	function M:set(p, text, nowait)
		self.target = math.clamp(p, 0, 100)
		if text then self.status.Text = text end
		if nowait then return end
		local t0 = os.clock()
		while self.shown < self.target - 0.5 and os.clock() - t0 < 1.5 do task.wait() end
	end

	function M:log(line)
		table.insert(self.lines, line)
		while #self.lines > 7 do table.remove(self.lines, 1) end
		self.logL.Text = table.concat(self.lines, "\n")
	end

	function M:close()
		if self.closing then return end
		self.closing = true
		local tw = game:GetService("TweenService"):Create(self.root, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromScale(0, -1) })
		tw:Play()
		task.wait(0.65)
		self.conn:Disconnect()
		self.gui:Destroy()
	end

	function M:finish(text)
		self.target = 100
		if text then self.status.Text = text end
		local t0 = os.clock()
		while self.shown < 99.9 and os.clock() - t0 < 8 do task.wait() end
		task.wait(0.7)
		self:close()
	end

	function M:fail(msg)
		self.status.TextColor3 = Color3.fromRGB(255, 90, 90)
		self.status.Text = msg
		task.wait(3)
		self:close()
	end

	return M
end)()

local boot = Loader.new("99 NIGHTS  |  COMPACT")
boot:set(5, "Aguardando o jogo carregar")
if not game:IsLoaded() then game.Loaded:Wait() end

do
	local P = game:GetService("Players")
	boot:set(15, "Lendo status do servidor")
	boot:log(("Servidor: PlaceId %d | JobId %s"):format(game.PlaceId, game.JobId ~= "" and game.JobId:sub(1, 8) or "local"))
	boot:log(("Jogadores no servidor: %d/%d"):format(#P:GetPlayers(), P.MaxPlayers))
	boot:set(25, "Detectando executor")
	local name, ver = "Desconhecido", ""
	if identifyexecutor then
		local ok, a, b = pcall(identifyexecutor)
		if ok and a then name, ver = tostring(a), b and tostring(b) or "" end
	end
	boot:log("Executor: " .. name .. (ver ~= "" and (" " .. ver) or ""))
	boot:log(("Recursos: loadstring %s | Drawing %s | gethui %s"):format(tostring(loadstring ~= nil), tostring(Drawing ~= nil), tostring(gethui ~= nil)))
	boot:set(32, "Escaneando o servidor")

	local all = workspace:GetDescendants()
	local parts, models = 0, 0
	for i, d in ipairs(all) do
		if d:IsA("BasePart") then parts += 1 elseif d:IsA("Model") then models += 1 end
		if i % 3000 == 0 then
			boot:set(32 + 30 * i / #all, "Escaneando o servidor (" .. i .. "/" .. #all .. ")", true)
			task.wait()
		end
	end
	boot:set(62, "Escaneando o servidor")
	boot:log(("Workspace: %d objetos, %d modelos, %d partes"):format(#all, models, parts))
	local itemsF, charsF = workspace:FindFirstChild("Items"), workspace:FindFirstChild("Characters")
	local remF = game:GetService("ReplicatedStorage"):FindFirstChild("RemoteEvents")
	boot:log(("Items: %s | Characters: %s | RemoteEvents: %s"):format(
		itemsF and #itemsF:GetChildren() or "não existe", charsF and #charsF:GetChildren() or "não existe", remF and #remF:GetChildren() or "não existe"))
end

boot:set(70, "Baixando a interface (WindUI)")
local okUi, ui = pcall(function() return loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))() end)
if not (okUi and ui) then
	boot:fail("Falha ao baixar o WindUI: " .. tostring(ui))
	error("WindUI failed: " .. tostring(ui))
end
WindUI = ui
boot:log("Interface carregada")
boot:set(90, "Montando o script")
boot:finish("Pronto")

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

local function root() local c = lp.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function hum() local c = lp.Character return c and c:FindFirstChildOfClass("Humanoid") end
local function remote(n) local f = Rep:FindFirstChild("RemoteEvents") return f and f:FindFirstChild(n) end
local function items() return WS:FindFirstChild("Items") end
local function chars() return WS:FindFirstChild("Characters") end
local function bpart(m) if m:IsA("BasePart") then return m end return m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true) end
local function note(t, c) pcall(function() WindUI:Notify({ Title = t, Content = c, Duration = 3 }) end) end

local warned = {}
local function warnOnce(k, msg)
	if os.clock() - (warned[k] or -999) < 30 then return end
	warned[k] = os.clock()
	warn("[" .. k .. "] " .. msg)
	note(k, msg)
end

local function toSet(l) local s = {} for _, v in ipairs(l) do s[v] = true end return s end

local function path(r, ...)
	for _, n in ipairs({ ... }) do if not r then return nil end r = r:FindFirstChild(n) end
	return r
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
	if not (d and s) then return end
	local w = turbo and 0 or 0.05
	d:FireServer(i)
	local pp = i.PrimaryPart or bpart(i)
	if isnetworkowner and pp then
		local t0 = os.clock()
		while os.clock() - t0 < 1 do
			local ok, own = pcall(isnetworkowner, pp)
			if not ok or own then break end
			d:FireServer(i)
			task.wait(0.05)
		end
	else
		task.wait(w)
	end
	i:PivotTo(cf) task.wait(w)
	s:FireServer(i)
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
	if equip then equip:FireServer("FireAllClients", tool) end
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

local Window = WindUI:CreateWindow({
	Title = "99 Nights | Compact", Icon = "tree-pine", Author = "Hacking Everything",
	Folder = "99NightsCompact", Size = UDim2.fromOffset(560, 420), Theme = "Dark",
})
local T = {}
for _, d in ipairs({ { "Quantum", "zap", "Quantum" }, { "Main", "home", "Principal" }, { "Bring", "package", "Trazer" }, { "Combat", "swords", "Combate" }, { "ESP", "eye", "ESP" }, { "Player", "user", "Jogador" }, { "Misc", "settings", "Diversos" } }) do
	T[d[1]] = Window:Tab({ Title = d[3], Icon = d[2] })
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

---------------------------------------------------------------- Main
local savedDays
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
				VU:Button1Down(Vector2.new(0, 0), WS.CurrentCamera.CFrame)
				VU:Button1Up(Vector2.new(0, 0), WS.CurrentCamera.CFrame)
			end
		end)
	elseif savedBunny and hrp then
		hrp.CFrame = savedBunny
	end
end)

local chestNames = toSet({ "Item Chest", "Item Chest2", "Item Chest3", "Item Chest4", "Item Chest5", "Item Chest6", "Alien Chest", "Stronghold Diamond Chest" })
local openChests
button(T.Main, "Abrir todos os baús", "Vai até cada baú de workspace.Items e abre", function() task.spawn(function() openChests() end) end)
toggle(T.Main, "Auto Baú", "Abre os baús automaticamente (tenta de novo a cada 2 min)", bind("chest", 10, function() openChests("chest") end))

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

local kidKeys = { ["Lost Child"] = "DinoKid", ["Lost Child2"] = "KrakenKid", ["Lost Child3"] = "SquidKid", ["Lost Child4"] = "KoalaKid" }
local function sack()
	local inv = lp:FindFirstChild("Inventory")
	if not inv then return end
	for _, t in ipairs(inv:GetChildren()) do if t.Name:find("Sack") then return t end end
end

local function tweenTo(cf)
	local r = root()
	if not r then return false end
	local dur = math.max(0.1, (r.Position - cf.Position).Magnitude / tweenSpeed)
	local t = Tween:Create(r, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = cf })
	t:Play()
	local t0 = os.clock()
	while t.PlaybackState == Enum.PlaybackState.Playing and os.clock() - t0 < dur + 3 do task.wait(0.1) end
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
openChests = function(flag)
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
			print("[Baús]", v.Name, chestOpened(v) and "abriu" or "disparado, sem atributo Opened ainda")
		end
	end
	if moved then tweenTo(home) end
	print("[Baús] fechados encontrados:", total, "disparados:", n)
	return n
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
			print("[Rescue]", name, "prompt range", pp.MaxActivationDistance, "enabled", pp.Enabled)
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
	print("[Rescue]", name, "not in ItemBag after 3 tries; bag contents:", #names > 0 and table.concat(names, ", ") or "empty")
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

local function rlog(...) print("[Rescue]", ...) end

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

local function rescue(name, dest)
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
		tweenTo(CFrame.new(loc + Vector3.new(0, 40, 0)))
		pcall(function() lp:RequestStreamAroundAsync(loc, 3) end)
		local t0 = os.clock()
		while not kid and os.clock() - t0 < 8 do
			task.wait(0.3)
			kid = chars() and chars():FindFirstChild(name)
		end
	end
	local p = kid and bpart(kid)
	if not p then rlog(name, "kid never appeared") return false end
	rlog(name, "kid at", p.Position)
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
local function fetchChild(name)
	task.spawn(function() if not rescue(name) then note("Criança perdida", name .. " não foi encontrada ou não deu para pegar") end end)
end
for _, n in ipairs({ "Lost Child", "Lost Child2", "Lost Child3", "Lost Child4" }) do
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
toggle(T.Main, "Comer Automático", "Come quando a barra de fome está abaixo do valor do controle", bind("eat", 2, eatTick))
slider(T.Main, "Comer abaixo de (%)", 10, 100, 90, function(v) eatBelow = v / 100 end)

button(T.Main, "Cozinhar comida", "Joga Morsel e Steak crus na fogueira", function()
	local f = items()
	if not f then return end
	local cf = campfireCF() * CFrame.new(0, 8, 0)
	for _, i in ipairs(f:GetChildren()) do
		if i:IsA("Model") and (i.Name == "Morsel" or i.Name == "Steak") then pull(i, cf) end
	end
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
	cats = {}, all = false, custom = {}, mobs = {}, dest = "Me", fixed = nil,
	range = 5000, batch = 20, interval = 0.25, nearest = true, temp = false, spread = true,
}

local cats = {}
for _, g in ipairs(groups) do cats[g[1]] = toSet(g[2]) end
for _, n in ipairs({ "Sapling", "Log", "Coal", "Steak", "Broken Microwave" }) do cats[n] = toSet({ n }) end
local extraCats = {
	["Armas"] = { "Laser Sword", "Raygun", "Ray Gun", "Laser Cannon", "Kunai", "Katana", "Spear" },
	["Machados"] = { "Old Axe", "Good Axe", "Strong Axe" },
	["Armaduras"] = { "Leather Body", "Iron Body", "Thorn Body" },
	["Peles"] = { "Alpha Wolf Pelt", "Bear Pelt", "Wolf Pelt", "Bunny Foot" },
	["Carne"] = { "Steak", "Cooked Steak", "Cooked Morsel", "Morsel" },
	["Mini comidas"] = { "Apple", "Berry", "Carrot" },
	["Materiais"] = { "Log", "Coal", "Fuel Canister", "UFO Junk", "UFO Component", "Bandage", "MedKit", "Old Car Engine", "Broken Fan", "Old Microwave", "Old Radio", "Sheet Metal" },
	["Ferramentas diversas"] = { "Good Sack", "Old Flashlight", "Old Radio", "Giant Sack", "Strong Flashlight", "Chainsaw" },
	["Biocombustível"] = { "Biofuel" },
}
for k, v in pairs(extraCats) do cats[k] = toSet(v) end
local catNames = {}
for k in pairs(cats) do table.insert(catNames, k) end
table.sort(catNames)

local mobNames = { "Alpha Wolf", "Bear", "Wolf", "Bunny", "Cultist", "Crossbow Cultist", "Alien" }

local function destCF()
	local d = bring.dest
	if d == "Me" then local r = root() return r and r.CFrame * CFrame.new(0, 3, 0) end
	if d == "Fixed point" then return bring.fixed end
	local fire = campfireCF()
	if d == "Campfire" then return fire * CFrame.new(0, 8, 0) end
	if d == "Stash" then return fire * CFrame.new(20, 3, 0) end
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
	bset(("Movidos %d de %d encontrados, destino: %s"):format(n, #list, bring.dest))
end

T.Bring:Dropdown({ Title = "Categorias de itens", Values = catNames, Value = {}, Multi = true, AllowNone = true,
	Callback = function(v) bring.cats = toSet(type(v) == "table" and v or { v }) end })
T.Bring:Toggle({ Title = "Trazer TUDO", Desc = "Ignora as categorias: todo item solto, menos baús", Value = false, Default = false,
	Callback = function(s) bring.all = s end })
pcall(function()
	T.Bring:Input({ Title = "Nomes personalizados", Desc = "Separados por vírgula, aceita parte do nome (exemplo: diamond, gem)", Placeholder = "diamond, gem",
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
T.Bring:Dropdown({ Title = "Destino", Values = { "Eu", "Ponto fixo", "Fogueira", "Moedor", "Estoque" }, Value = "Eu",
	Callback = function(v) bring.dest = type(v) == "table" and v[1] or v end })
button(T.Bring, "Definir ponto fixo aqui", "Salva sua posição atual como destino Ponto fixo", function()
	local r = root()
	if r then bring.fixed = r.CFrame * CFrame.new(0, 3, 0) note("Trazer", "Ponto fixo salvo") end
end)
slider(T.Bring, "Alcance a partir de você (studs)", 50, 5000, 5000, function(v) bring.range = v end)
slider(T.Bring, "Itens por ciclo", 1, 100, 20, function(v) bring.batch = v end)
slider(T.Bring, "Intervalo do ciclo (ms)", 50, 1000, 250, function(v) bring.interval = v / 1000 end)
T.Bring:Toggle({ Title = "Mais perto primeiro", Value = true, Default = true, Callback = function(s) bring.nearest = s end })
T.Bring:Toggle({ Title = "Espalhar em pilha", Desc = "Distribui os itens em grade no destino em vez de empilhar", Value = true, Default = true, Callback = function(s) bring.spread = s end })
toggle(T.Bring, "Incluir TempStorage", "Também puxa de ReplicatedStorage.TempStorage", function(s) bring.temp = s end)
button(T.Bring, "Trazer uma vez", "Um lote agora", function() task.spawn(bringTick) end)
toggle(T.Bring, "Trazer (contínuo)", "Continua puxando a cada ciclo; com destino Eu, os itens te seguem", function(s)
	on.bring = s
	if s then loop("bring", 0, function() bringTick() task.wait(bring.interval) end) else bset("Parado") end
end)

local function espToggle(name, list, col)
	local set, tag = toSet(list), "ESP_" .. name
	local function add(i)
		if not (i:IsA("Model") and set[i.Name]) or i:FindFirstChild(tag) then return end
		local p = bpart(i)
		if not p then return end
		local h = Instance.new("Highlight")
		h.Name, h.Adornee, h.FillColor, h.FillTransparency, h.Parent = tag, i, col, 0.5, i
		local b = Instance.new("BillboardGui")
		b.Name, b.Adornee, b.Size, b.StudsOffset, b.AlwaysOnTop = tag .. "Tag", p, UDim2.fromOffset(160, 30), Vector3.new(0, 3, 0), true
		local l = Instance.new("TextLabel")
		l.Size, l.BackgroundTransparency, l.Text, l.TextColor3, l.TextStrokeTransparency, l.TextSize = UDim2.fromScale(1, 1), 1, i.Name, col, 0, 14
		l.Parent, b.Parent = b, i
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

for _, g in ipairs(groups) do espToggle(g[1], g[2], g[3]) end
espToggle("Itens", { "Revolver", "Oil Barrel", "Chainsaw", "Giant Sack", "Bunny Foot", "MedKit", "Alien Chest", "Berry", "Bolt", "Broken Fan", "Carrot", "Coal", "Coin Stack", "Hologram Emitter", "Item Chest", "Laser Fence Blueprint", "Log", "Old Flashlight", "Old Radio", "Sheet Metal", "Bandage", "Rifle" }, Color3.fromRGB(255, 255, 255))

---------------------------------------------------------------- Combat
local auraDist, treeDist = 70, 100
local treeNames = toSet({ "Small Tree", "TreeBig1", "TreeBig2" })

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

button(T.Player, "Modo Deus", "Script de terceiros do hub Nexon, não testado", function()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/ProBaconHub/DATABASE/refs/heads/main/99%20Nights%20in%20the%20Forest/Infinite%20Health.lua"))()
end)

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

---------------------------------------------------------------- Extras: Player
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

toggle(T.Player, "Interação instantânea", "Zera o tempo de segurar de todo ProximityPrompt", function(s)
	drop("prompt")
	if not s then return end
	for _, d in ipairs(WS:GetDescendants()) do if d:IsA("ProximityPrompt") then d.HoldDuration = 0 end end
	listen("prompt", WS.DescendantAdded, function(d) if d:IsA("ProximityPrompt") then d.HoldDuration = 0 end end)
end)

toggle(T.Player, "Sem neblina", "", function(s)
	drop("fog")
	if s then
		listen("fog", Run.RenderStepped, function()
			Light.FogStart, Light.FogEnd = 1e6, 1e6
			local a = Light:FindFirstChildOfClass("Atmosphere")
			if a then a.Density = 0 end
		end)
	end
end)

---------------------------------------------------------------- Extras: ESP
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
	toggle(T.ESP, "Círculo de FOV", "", function(s) fov.Visible = s end)
	slider(T.ESP, "Raio do FOV", 20, 500, 100, function(v) fovR = v end)
end

---------------------------------------------------------------- Extras: Main
local swPara = T.Main:Paragraph({ Title = "Cronômetro da Fortaleza", Desc = "N/D" })
on.sw = true
loop("sw", 1, function()
	local l = path(WS, "Map", "Landmarks", "Stronghold", "Functional", "Sign", "SurfaceGui", "Frame", "Body")
	pcall(function() swPara:SetDesc(tostring(l and l.ContentText or "N/D")) end)
end)

button(T.Main, "Ir para a Fortaleza", "Usa o filho #5 de DoorRight.Model, frágil", function()
	local m = path(WS, "Map", "Landmarks", "Stronghold", "Functional", "EntryDoors", "DoorRight", "Model")
	local d, r = m and m:GetChildren()[5], root()
	if d and d:IsA("BasePart") and r then r.CFrame = d.CFrame + Vector3.new(0, 5, 0) else note("Fortaleza", "Parte da porta não encontrada") end
end)

button(T.Main, "Ir para o Baú de Diamante", "", function()
	local f = items()
	local mesh = f and path(f, "Stronghold Diamond Chest", "ChestLid", "Meshes/diamondchest_Cube.002")
	local r = root()
	if mesh and mesh:IsA("BasePart") and r then r.CFrame = mesh.CFrame + Vector3.new(0, 5, 0) else note("Baú de Diamante", "Malha do baú não encontrada") end
end)

local safe = {}
local function clearSafe() for _, p in ipairs(safe) do p:Destroy() end safe = {} end
table.insert(cleanups, clearSafe)
toggle(T.Main, "Plataforma da Zona Segura", "Piso 3x3 de blocos de 2048 studs na altura 100", function(s)
	clearSafe()
	if not s then return end
	for dx = -1, 1 do
		for dz = -1, 1 do
			local p = Instance.new("Part")
			p.Name, p.Size, p.Position, p.Anchored, p.Transparency, p.Parent = "SafeZoneBaseplate", Vector3.new(2048, 1, 2048), Vector3.new(dx * 2048, 100, dz * 2048), true, 0.8, WS
			table.insert(safe, p)
		end
	end
end)
button(T.Main, "Ir para a Zona Segura", "", function() local r = root() if r then r.CFrame = CFrame.new(0, 110, 0) end end)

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
local childNames = { "Lost Child", "Lost Child2", "Lost Child3", "Lost Child4" }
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
local function feedFire(_, flag)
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

slider(T.Main, "Fogueira: alimentar abaixo de (%)", 5, 100, 50, function(v) fireBelow = v / 100 end)
toggle(T.Main, "Auto Moedor", "Leva sucata e metal para a bancada (CraftingBench) e desmonta a cada 2 s", bind("grind", 2, function() grind("grind") end))
toggle(T.Main, "Auto Fogueira", "Joga combustível na fogueira a cada 2 s quando o fogo está baixo", bind("fire", 2, function() feedFire(campfireCF() * CFrame.new(0, 8, 0), "fire") end))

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

local function quantumCycle()
	local fire = campfireCF()
	local top = fire * CFrame.new(0, 8, 0)
	if os.clock() - lastChest > 30 then
		step("Abrindo baús", function() openChests("q") lastChest = os.clock() end)
	end
	step("Resgatando crianças", function()
		for _, n in ipairs(childNames) do
			if not on.q then return end
			if os.clock() - (lastRescue[n] or -999) > 120 then
				local ok = rescue(n, fire * CFrame.new(0, 5, 0))
				lastRescue[n] = ok and os.clock() or os.clock() - 90 -- failed: retry in 30 s
			end
		end
	end)
	step("Alimentando a fogueira", function() feedFire(top) end)
	step("Cozinhando", function() feed(qSets.raw, top) end)
	if qGrind then step("Moendo sucata", function() grind("q") end) end
	if qBio then
		step("Processador de biocombustível", function()
			local part = path(WS, "Structures", "Biofuel Processor", "Part")
			if part then feed(qSets.bio, CFrame.new(part.Position + Vector3.new(0, 5, 0))) end
		end)
	end
	if qCollect then step("Coletando itens", function() collectAll(fire) end) end
	setStatus("Parado, aura e comer automático ativos")
end

local function startLoops()
	local dt = turbo and 0.03 or 0.1
	loop("aura", dt, auraTick)
	loop("trees", dt, treeTick)
	loop("eat", 2, eatTick)
	loop("q", turbo and 0.5 or 3, quantumCycle)
end

T.Quantum:Toggle({ Title = "Overdrive", Desc = "Aura com alcance no mapa todo, golpes em paralelo, puxadas instantâneas, 200 itens por ciclo", Value = false, Default = false, Callback = function(s)
	turbo = s
	auraDist, treeDist = s and 5000 or 70, s and 5000 or 100
	if on.q then startLoops() end
end })
slider(T.Quantum, "Velocidade do resgate (studs/s)", 50, 1500, 200, function(v) tweenSpeed = v end)

T.Quantum:Toggle({ Title = "Coletar tudo", Desc = "Junta todo item solto (madeira, metal, diamantes, comida, ferramentas) num estoque a 20 studs da fogueira", Value = true, Default = true, Callback = function(s) qCollect = s end })
T.Quantum:Toggle({ Title = "Alimentar fogueira sempre", Desc = "Joga combustível todo ciclo, ignorando o nível do fogo (gasta sua madeira)", Value = false, Default = false, Callback = function(s) qAlways = s end })
T.Quantum:Toggle({ Title = "Processador de biocombustível", Desc = "Alimenta Structures.Biofuel Processor com cenouras, carne e madeira", Value = false, Default = false, Callback = function(s) qBio = s end })
T.Quantum:Toggle({ Title = "Moer metal", Desc = "Manda a sucata para o moedor em vez de guardar", Value = false, Default = false, Callback = function(s) qGrind = s end })

local scanning = false
local function quantumScan()
	if scanning then return end
	scanning = true
	local ui = Loader.new("QUANTUM  |  SCAN")
	ui:set(10, "Lendo workspace.Items")
	local f = items()
	local counts, total = {}, 0
	if f then
		for _, i in ipairs(f:GetChildren()) do counts[i.Name] = (counts[i.Name] or 0) + 1 total += 1 end
		ui:log("Items espalhados no mapa: " .. total)
	else
		ui:log("workspace.Items não existe")
	end
	ui:set(35, "Lendo workspace.Characters")
	local c, mobs, mobCount = chars(), {}, 0
	if c then
		for _, m in ipairs(c:GetChildren()) do
			if m:IsA("Model") and not m.Name:find("Lost Child", 1, true) and not Players:GetPlayerFromCharacter(m) then
				mobs[m.Name] = (mobs[m.Name] or 0) + 1 mobCount += 1
			end
		end
		ui:log("Mobs vivos: " .. mobCount)
	else
		ui:log("workspace.Characters não existe")
	end
	ui:set(60, "Procurando as crianças")
	local pending, rescued, streamed = 0, 0, 0
	local mk = path(WS, "Map", "MissingKids")
	for _, n in ipairs(childNames) do
		local key = kidKeys[n]
		local tr = key and path(WS, "Map", "Campground", "NoticeBoard", "MissingKidTracker", key)
		local found = tr and tr:GetAttribute("Found")
		local here = c and c:FindFirstChild(n)
		local loc = mk and key and mk:GetAttribute(key)
		if found then
			rescued += 1
			ui:log(n .. ": já resgatada")
		else
			pending += 1
			if here then streamed += 1 end
			ui:log(n .. (here and ": carregada no mundo" or (typeof(loc) == "Vector3" and ": fora do alcance, posição conhecida" or ": posição desconhecida")))
		end
	end
	ui:log(("Crianças: %d para resgatar, %d já resgatadas (total %d)"):format(pending, rescued, #childNames))
	ui:set(85, "Montando o resumo")
	local names = {}
	for n, k in pairs(counts) do table.insert(names, { n, k }) end
	table.sort(names, function(a, b) return a[2] > b[2] end)
	local top = {}
	for i = 1, math.min(5, #names) do top[i] = names[i][1] .. " x" .. names[i][2] end
	if #top > 0 then ui:log("Mais comuns: " .. table.concat(top, ", ")) end
	ui:finish(("%d crianças pendentes | %d items | %d mobs"):format(pending, total, mobCount))
	scanning = false
end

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

---------------------------------------------------------------- Misc
local function tp(cf) local r = root() if r then r.CFrame = cf end end
button(T.Misc, "Ir para a Fogueira", "", function() tp(campfireCF() + Vector3.new(0, 5, 0)) end)
button(T.Misc, "Ir para o Acampamento", "", function() tp(CFrame.new(0, 8, 0)) end)

toggle(T.Misc, "Anti AFK", "", function(s)
	drop("afk")
	if s then listen("afk", lp.Idled, function() VU:CaptureController() VU:ClickButton2(Vector2.new()) end) end
end)

local itemTpNames = { "Revolver", "MedKit", "Alien Chest", "Berry", "Bolt", "Broken Fan", "Carrot", "Coal", "Coin Stack", "Hologram Emitter", "Item Chest", "Laser Fence Blueprint", "Log", "Old Flashlight", "Old Radio", "Sheet Metal", "Bandage", "Rifle" }
T.Misc:Dropdown({ Title = "Ir até o item mais próximo", Values = itemTpNames, Value = itemTpNames[1], Callback = function(v)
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

button(T.Misc, "Aumentar FPS", "Sem sombras, qualidade mínima, sem partículas", function()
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

button(T.Misc, "Infinite Yield", "Script de terceiros", function()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source"))()
end)
button(T.Misc, "Emote GUI", "Script de terceiros", function()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/dimension-sources/random-scripts-i-found/refs/heads/main/r6%20animations"))()
end)
button(T.Misc, "Turtle Spy", "Script de terceiros, registra os remotes", function()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/Turtle-Brand/Turtle-Spy/main/source.lua", true))()
end)

button(T.Misc, "Descarregar", "Para tudo e fecha a janela", function()
	for k in pairs(on) do on[k] = false end
	speedOn = false
	for _, f in ipairs(cleanups) do pcall(f) end
	for k in pairs(conns) do drop(k) end
	local h = hum()
	if h then h.WalkSpeed = 16 end
	restoreLight()
	pcall(function() Window:Destroy() end)
end)

pcall(function() Window:SelectTab(1) end)
note("99 Nights", "Carregado")
