local WindUI

local Loader = (function()
	local RS = game:GetService("RunService")
	local M = {}
	M.__index = M

	local THEMES = {
		boot = {
			bg = Color3.fromRGB(9, 11, 22), ground = Color3.fromRGB(16, 22, 18), ground2 = Color3.fromRGB(26, 36, 28),
			bar = Color3.fromRGB(110, 225, 120), title = Color3.fromRGB(255, 214, 90), glow = Color3.fromRGB(255, 150, 50),
			fire = { Y = Color3.fromRGB(255, 232, 110), O = Color3.fromRGB(255, 150, 40), R = Color3.fromRGB(215, 62, 40) },
		},
		quantum = {
			bg = Color3.fromRGB(8, 6, 24), ground = Color3.fromRGB(14, 12, 32), ground2 = Color3.fromRGB(24, 20, 52),
			bar = Color3.fromRGB(90, 220, 255), title = Color3.fromRGB(150, 235, 255), glow = Color3.fromRGB(90, 150, 255),
			fire = { Y = Color3.fromRGB(190, 255, 255), O = Color3.fromRGB(80, 200, 255), R = Color3.fromRGB(150, 90, 255) },
		},
	}

	local FLAMES = {
		{
			"....R....", "...RR....", "...ROR...", "..RROOR..", "..ROOOR..",
			".RROYOOR.", ".ROYYYOR.", ".ROYYYOR.", "..ROYOR..", "...RRR...",
		},
		{
			".....R...", "....RR...", "...RORR..", "..RROOR..", ".RROOOR..",
			".ROOYOOR.", ".ROYYYOR.", ".ROYYYOR.", "..ROYOR..", "...RRR...",
		},
		{
			"...R.....", "...RR....", "..RROR...", "..ROORR..", "..ROOORR.",
			".ROOYOORR", ".ROYYYOR.", ".ROYYYOR.", "..ROYOR..", "...RRR...",
		},
	}
	local LOGS = { "bBBBBBBBBBBb", "DDBBBBBBBBDD", ".DDDDDDDDDD." }
	local LOGPAL = { B = Color3.fromRGB(124, 78, 42), b = Color3.fromRGB(92, 58, 32), D = Color3.fromRGB(66, 42, 24) }
	local TREE = {
		"....G....", "...GGG...", "..GGgGG..", "...GGG...", "..GGgGG..", ".GGGgGGG.",
		"..GGGGG..", ".GGGgGGG.", "GGGGgGGGG", "....T....", "....T....",
	}
	local MOON = { "..WWW..", ".WWWW..", "WWWW...", "WWWW...", "WWWW...", ".WWWW..", "..WWW.." }
	local RUN = {
		{
			"....rrrrrr......", "...rWWWrWWWr....", "..rWWWWrWWWWr...", "RRRRRRRRRRRRRRRY",
			"RRRRRRRRRRRRRRRR", "RRKKKKRRRRKKKKRR", ".KKSSKK..KKSSKK.", "..KKKK....KKKK..",
		},
		{
			"....rrrrrr......", "...rWWWrWWWr....", "..rWWWWrWWWWr...", "RRRRRRRRRRRRRRRY",
			"RRRRRRRRRRRRRRRR", "RRKKKKRRRRKKKKRR", ".KSKKSK..KSKKSK.", "..KKKK....KKKK..",
		},
	}
	local RUNPAL = {
		R = Color3.fromRGB(230, 70, 70), r = Color3.fromRGB(170, 40, 40), W = Color3.fromRGB(170, 220, 255),
		Y = Color3.fromRGB(255, 230, 120), K = Color3.fromRGB(25, 25, 30), S = Color3.fromRGB(190, 190, 200),
	}

	local function sprite(parent, rows, pal, px, pos, anchor)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency, holder.BorderSizePixel = 1, 0
		holder.Size = UDim2.fromOffset(#rows[1] * px, #rows * px)
		holder.Position, holder.AnchorPoint, holder.Parent = pos, anchor or Vector2.zero, parent
		for r, row in ipairs(rows) do
			local c = 1
			while c <= #row do
				local ch = row:sub(c, c)
				if ch ~= "." and pal[ch] then
					local e = c
					while e < #row and row:sub(e + 1, e + 1) == ch do e += 1 end
					local f = Instance.new("Frame")
					f.BorderSizePixel, f.BackgroundColor3 = 0, pal[ch]
					f.Position, f.Size, f.Parent = UDim2.fromOffset((c - 1) * px, (r - 1) * px), UDim2.fromOffset((e - c + 1) * px, px), holder
					c = e + 1
				else
					c += 1
				end
			end
		end
		return holder
	end

	local function ptext(parent, text, size, color, pos, anchor, font)
		local sh = Instance.new("TextLabel")
		sh.BackgroundTransparency, sh.Font, sh.Text, sh.TextSize, sh.TextColor3 = 1, font or Enum.Font.Arcade, text, size, Color3.new(0, 0, 0)
		sh.AnchorPoint, sh.Position, sh.Size, sh.ZIndex, sh.Parent = anchor, pos + UDim2.fromOffset(3, 3), UDim2.new(1, 0, 0, size + 6), 2, parent
		local l = sh:Clone()
		l.TextColor3, l.Position, l.ZIndex, l.Parent = color, pos, 3, parent
		l:GetPropertyChangedSignal("Text"):Connect(function() sh.Text = l.Text end)
		return l, sh
	end

	function M.new(title)
		local self = setmetatable({ target = 0, shown = 0, lines = {} }, M)
		local th = title:upper():find("QUANTUM", 1, true) and THEMES.quantum or THEMES.boot
		local gui = Instance.new("ScreenGui")
		gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = "NightsLoader", true, false, 2147483647
		pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
		local okp = pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
		if not okp or not gui.Parent then gui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") end
		self.gui = gui

		local root = Instance.new("Frame")
		root.Size, root.BackgroundColor3, root.BorderSizePixel, root.Active, root.Parent = UDim2.fromScale(1, 1), th.bg, 0, true, gui
		self.root = root

		local cam = workspace.CurrentCamera
		local vh = cam and cam.ViewportSize.Y or 720
		local u = math.clamp(math.floor(vh / 90), 3, 8)
		local k = u / 8
		local gh = math.floor(70 * k)
		local rng = Random.new(7)
		local stars = {}
		for i = 1, 70 do
			local s = Instance.new("Frame")
			local big = rng:NextInteger(1, 6) == 1
			s.BorderSizePixel, s.BackgroundColor3 = 0, Color3.new(1, 1, 1)
			s.Size = UDim2.fromOffset(big and 4 or 2, big and 4 or 2)
			s.Position = UDim2.fromScale(rng:NextNumber(), rng:NextNumber() * 0.62)
			s.BackgroundTransparency = rng:NextNumber(0.2, 0.8)
			s.Parent = root
			stars[i] = s
		end
		sprite(root, MOON, { W = Color3.fromRGB(235, 235, 210) }, 6, UDim2.new(0.92, 0, 0.03, 0))

		local ground = Instance.new("Frame")
		ground.AnchorPoint, ground.Position, ground.Size, ground.BackgroundColor3, ground.BorderSizePixel, ground.Parent = Vector2.new(0, 1), UDim2.fromScale(0, 1), UDim2.new(1, 0, 0, gh), th.ground, 0, root
		local ridge = Instance.new("Frame")
		ridge.AnchorPoint, ridge.Position, ridge.Size, ridge.BackgroundColor3, ridge.BorderSizePixel, ridge.Parent = Vector2.new(0, 1), UDim2.new(0, 0, 1, -gh), UDim2.new(1, 0, 0, math.max(3, math.floor(6 * k))), th.ground2, 0, root
		local treePal = { G = th.ground2:Lerp(Color3.fromRGB(30, 110, 60), 0.5), g = th.ground2:Lerp(Color3.fromRGB(50, 150, 80), 0.5), T = Color3.fromRGB(70, 46, 28) }
		for i, x in ipairs({ 0.04, 0.12, 0.2, 0.3, 0.7, 0.79, 0.88, 0.95 }) do
			sprite(root, TREE, treePal, i % 2 == 0 and u or u + 2, UDim2.new(x, 0, 1, -math.floor(gh * 0.9)), Vector2.new(0.5, 1))
		end

		local FX = 0.5
		local glowA = Instance.new("Frame")
		glowA.AnchorPoint, glowA.Position, glowA.Size, glowA.BackgroundColor3, glowA.BorderSizePixel, glowA.Parent = Vector2.new(0.5, 1), UDim2.new(FX, 0, 1, -math.floor(gh * 0.8)), UDim2.fromOffset(220 * k, 110 * k), th.glow, 0, root
		Instance.new("UICorner", glowA).CornerRadius = UDim.new(1, 0)
		local glowB = glowA:Clone()
		glowB.Size, glowB.Parent = UDim2.fromOffset(130 * k, 66 * k), root
		sprite(root, LOGS, LOGPAL, u, UDim2.new(FX, 0, 1, -math.floor(gh * 0.77)), Vector2.new(0.5, 1))
		local fl = {}
		for i, rows in ipairs(FLAMES) do
			local f = sprite(root, rows, th.fire, u, UDim2.new(FX, 0, 1, -math.floor(gh * 1.09)), Vector2.new(0.5, 1))
			f.Visible = i == 1
			fl[i] = f
		end
		local embers = {}
		for i = 1, 14 do
			local e = Instance.new("Frame")
			e.BorderSizePixel, e.BackgroundColor3, e.Size, e.Parent = 0, i % 2 == 0 and th.fire.Y or th.fire.O, UDim2.fromOffset(math.max(2, math.floor(4 * k)), math.max(2, math.floor(4 * k))), root
			embers[i] = { f = e, ph = rng:NextNumber(), dx = rng:NextNumber(-1, 1) }
		end

		local tl, ts = ptext(root, title, math.clamp(math.floor(vh / 21), 18, 34), th.title, UDim2.fromScale(0.5, 0.13), Vector2.new(0.5, 0.5))
		self.status = ptext(root, "Iniciando", math.clamp(math.floor(vh / 40), 12, 18), Color3.fromRGB(205, 212, 225), UDim2.fromScale(0.5, 0.21), Vector2.new(0.5, 0.5))
		local pct = ptext(root, "0%", math.clamp(math.floor(vh / 33), 14, 22), Color3.new(1, 1, 1), UDim2.fromScale(0.5, 0.43), Vector2.new(0.5, 0.5))

		local holder = Instance.new("Frame")
		holder.AnchorPoint, holder.Position, holder.Size, holder.BackgroundColor3, holder.BorderSizePixel, holder.Parent = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.36), UDim2.new(0.6, 0, 0, math.clamp(math.floor(vh / 30), 16, 24)), Color3.fromRGB(225, 228, 240), 0, root
		local inner = Instance.new("Frame")
		inner.Position, inner.Size, inner.BackgroundColor3, inner.BorderSizePixel, inner.Parent = UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -6), Color3.fromRGB(14, 16, 26), 0, holder
		local N, segs = 30, {}
		for i = 1, N do
			local sgm = Instance.new("Frame")
			sgm.BorderSizePixel, sgm.BackgroundColor3 = 0, Color3.fromRGB(32, 38, 54)
			sgm.Position, sgm.Size, sgm.Parent = UDim2.new((i - 1) / N, 1, 0, 2), UDim2.new(1 / N, -2, 1, -4), inner
			segs[i] = sgm
		end
		local runner = {}
		for i, rows in ipairs(RUN) do
			local r = sprite(holder, rows, RUNPAL, 3, UDim2.new(0, 0, 0, -3), Vector2.new(0.5, 1))
			r.Visible = i == 1
			runner[i] = r
		end

		local streaks = {}
		for i = 1, 3 do
			local l = Instance.new("Frame")
			l.BorderSizePixel, l.BackgroundColor3, l.BackgroundTransparency = 0, Color3.new(1, 1, 1), 1
			l.Size, l.Parent = UDim2.fromOffset(18 - i * 3, 3), holder
			streaks[i] = l
		end

		local logL = Instance.new("TextLabel")
		logL.BackgroundTransparency, logL.Font, logL.TextSize, logL.TextColor3 = 1, Enum.Font.Code, math.clamp(math.floor(vh / 50), 10, 14), Color3.fromRGB(150, 160, 178)
		logL.AnchorPoint, logL.Position, logL.Size, logL.Text, logL.Parent = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0.49), UDim2.new(0.7, 0, 0, 120), "", root
		logL.TextYAlignment, logL.TextWrapped, logL.ZIndex, logL.TextXAlignment = Enum.TextYAlignment.Top, true, 3, Enum.TextXAlignment.Center
		self.logL = logL

		local lit, fi, ft, st = 0, 1, 0, 0
		self.conn = RS.RenderStepped:Connect(function(dt)
			local prev = self.shown
			self.shown += (self.target - self.shown) * math.min(1, dt * (1.5 + 10 * (self.shown / 100) ^ 2))
			if self.target - self.shown < 0.05 then self.shown = self.target end
			local n = math.floor(self.shown / 100 * N + 0.5)
			if n ~= lit then
				for i = 1, N do segs[i].BackgroundColor3 = i <= n and th.bar:Lerp(Color3.new(1, 1, 1), i == n and 0.35 or 0) or Color3.fromRGB(32, 38, 54) end
				lit = n
			end
			local v = (self.shown - prev) / math.max(dt, 1e-3)
			local moving = v > 0.3
			local x = math.clamp(self.shown / 100, 0.01, 0.99)
			for i, r in ipairs(runner) do r.Position = UDim2.new(x, 0, 0, -3 - (moving and math.abs(math.sin(os.clock() * 18)) * 3 or 0)) end
			for i, l in ipairs(streaks) do
				l.Position = UDim2.new(x, -34 - i * 12, 0, -7 - i * 5)
				l.BackgroundTransparency = 1 - math.clamp(v / 40, 0, 1) * (1 - (i - 1) * 0.25)
			end
			pct.Text = ("%d%%"):format(math.floor(self.shown + 0.5))
			local t = os.clock()
			ft += dt
			if ft > 0.11 then
				ft = 0
				fi = fi % 3 + 1
				for i, f in ipairs(fl) do f.Visible = i == fi end
				local k = math.floor(t * (moving and 10 or 4)) % 2 + 1
				for i, r in ipairs(runner) do r.Visible = i == k end
				local g = 0.9 + math.random() * 0.05
				glowA.BackgroundTransparency, glowB.BackgroundTransparency = g + 0.03, g - 0.03
			end
			st += dt
			if st > 0.2 then
				st = 0
				for _ = 1, 5 do stars[math.random(#stars)].BackgroundTransparency = math.random() * 0.8 end
			end
			for _, e in ipairs(embers) do
				local p = (t * 0.35 + e.ph) % 1
				e.f.Position = UDim2.new(FX, e.dx * (18 + p * 40) * k - 2, 1, -(100 + p * 170) * k)
				e.f.BackgroundTransparency = p
			end
			tl.TextColor3 = th.title:Lerp(Color3.new(1, 1, 1), (math.sin(t * 3) + 1) / 4)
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
		while #self.lines > 5 do table.remove(self.lines, 1) end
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
	local WSv, RSv = workspace, game:GetService("ReplicatedStorage")
	local function chain(r, ...)
		for _, n in ipairs({ ... }) do if not r then return nil end r = r:FindFirstChild(n) end
		return r
	end
	boot:set(8, "Lendo status do servidor")
	boot:log(("Servidor: PlaceId %d | JobId %s"):format(game.PlaceId, game.JobId ~= "" and game.JobId:sub(1, 8) or "local"))
	boot:log(("Jogadores no servidor: %d/%d"):format(#P:GetPlayers(), P.MaxPlayers))
	boot:set(14, "Detectando executor")
	local name, ver = "Desconhecido", ""
	if identifyexecutor then
		local ok, a, b = pcall(identifyexecutor)
		if ok and a then name, ver = tostring(a), b and tostring(b) or "" end
	end
	boot:log("Executor: " .. name .. (ver ~= "" and (" " .. ver) or ""))
	boot:log(("Recursos: loadstring %s | Drawing %s | gethui %s | isnetworkowner %s"):format(
		tostring(loadstring ~= nil), tostring(Drawing ~= nil), tostring(gethui ~= nil), tostring(isnetworkowner ~= nil)))

	boot:set(20, "Escaneando o servidor")
	local all = WSv:GetDescendants()
	local parts, models = 0, 0
	for i, d in ipairs(all) do
		if d:IsA("BasePart") then parts += 1 elseif d:IsA("Model") then models += 1 end
		if i % 2500 == 0 then
			boot:set(20 + 30 * i / #all, ("Escaneando o servidor (%d/%d)"):format(i, #all), true)
			task.wait()
		end
	end
	boot:set(50, "Workspace lido")
	boot:log(("Workspace: %d objetos, %d modelos, %d partes"):format(#all, models, parts))

	local checks = {
		{ "workspace.Items", WSv, "Items" }, { "workspace.Characters", WSv, "Characters" },
		{ "MainFire", WSv, "Map", "Campground", "MainFire" }, { "CraftingBench", WSv, "Map", "Campground", "CraftingBench" },
		{ "MissingKids", WSv, "Map", "MissingKids" }, { "NoticeBoard", WSv, "Map", "Campground", "NoticeBoard" },
		{ "Stronghold", WSv, "Map", "Landmarks", "Stronghold" }, { "Biofuel Processor", WSv, "Structures", "Biofuel Processor" },
	}
	local badPaths = {}
	for i, c in ipairs(checks) do
		boot:set(50 + 8 * i / #checks, "Conferindo " .. c[1], true)
		local found = chain(unpack(c, 2))
		if not found then table.insert(badPaths, c[1]) end
		task.wait()
	end
	boot:log(#badPaths == 0 and ("Estruturas: %d de %d encontradas"):format(#checks, #checks) or ("Não achei agora: " .. table.concat(badPaths, ", ")))

	local rems = { "RequestStartDraggingItem", "StopDraggingItem", "RequestOpenItemChest", "ToolDamageObject", "EquipItemHandle", "UnequipItemHandle", "RequestConsumeItem", "RequestBagStoreItem", "RequestBagDropItem", "RequestBurnItem", "RequestScrapItem" }
	local re, badRem = RSv:FindFirstChild("RemoteEvents"), {}
	for i, n in ipairs(rems) do
		boot:set(58 + 10 * i / #rems, "Conferindo remote " .. n, true)
		if not (re and re:FindFirstChild(n)) then table.insert(badRem, n) end
		task.wait()
	end
	boot:log(#badRem == 0 and ("Remotes: %d de %d encontrados"):format(#rems, #rems) or ("Remotes faltando: " .. table.concat(badRem, ", ")))
	if #badPaths + #badRem > 0 then warn("[Boot] estruturas faltando: " .. table.concat(badPaths, ", ") .. " | remotes faltando: " .. table.concat(badRem, ", ")) end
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
local function pickSet(v)
	local out = {}
	if type(v) ~= "table" then
		if v ~= nil then out[tostring(v)] = true end
		return out
	end
	for k, e in pairs(v) do
		if type(e) == "table" then e = e.Title or e.Name or e.Value end
		if type(e) == "string" then out[e] = true
		elseif e == true and type(k) == "string" then out[k] = true end
	end
	return out
end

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
				strike({ b }, 60)
			end
		end)
	elseif savedBunny and hrp then
		hrp.CFrame = savedBunny
	end
end)

local chestNames = toSet({ "Item Chest", "Item Chest2", "Item Chest3", "Item Chest4", "Item Chest5", "Item Chest6", "Alien Chest", "Stronghold Diamond Chest" })
local openChests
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
			print("[Baús]", v.Name, chestOpened(v) and "abriu" or "disparado, sem atributo Opened ainda")
		end
	end
	if moved then tweenTo(home) end
	print("[Baús] fechados encontrados:", total, "disparados:", n)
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
	if d == "Eu" then local r = root() return r and r.CFrame * CFrame.new(0, 3, 0) end
	if d == "Ponto fixo" then return bring.fixed end
	local fire = campfireCF()
	if d == "Fogueira" then return fire * CFrame.new(0, 8, 0) end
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

T.Bring:Dropdown({ Title = "Categorias de itens", Values = catNames, Value = {}, Multi = true, AllowNone = true,
	Callback = function(v) bring.cats = pickSet(v) end })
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
	Callback = function(v) bring.mobs = pickSet(v) end })
T.Bring:Dropdown({ Title = "Destino", Values = { "Eu", "Ponto fixo", "Fogueira", "Moedor", "Estoque" }, Value = "Eu",
	Callback = function(v) bring.dest = next(pickSet(v)) or "Eu" end })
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

local function scanWorld(rep)
	rep = rep or function() end
	local d = {
		itemTotal = 0, names = {}, fuel = 0, metal = 0, food = 0, raw = 0, locked = 0,
		chestsTotal = 0, chestsClosed = 0, mobs = {}, mobTotal = 0, nearestHostile = nil,
		kids = {}, pending = {},
	}
	local hrp = root()
	rep(10, "Lendo workspace.Items")
	local f = items()
	if f then
		local list = f:GetChildren()
		for i, it in ipairs(list) do
			d.itemTotal += 1
			d.names[it.Name] = (d.names[it.Name] or 0) + 1
			if lockedItem(it) then d.locked += 1 end
			if qSets.fuel[it.Name] then d.fuel += 1 end
			if qSets.metal[it.Name] then d.metal += 1 end
			if qSets.raw[it.Name] then d.raw += 1 end
			if foods[it.Name] or qSets.raw[it.Name] then d.food += 1 end
			if i % 150 == 0 then rep(10 + 20 * i / #list) end
		end
	end
	rep(30, "Procurando baús")
	for _, ch in ipairs(chestList()) do
		d.chestsTotal += 1
		if not chestOpened(ch) then d.chestsClosed += 1 end
	end
	rep(42, "Lendo workspace.Characters")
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
	rep(58, "Procurando as crianças")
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
	rep(75, "Lendo fogueira e estruturas")
	d.fire = fireLevel()
	d.bench = path(WS, "Map", "Campground", "CraftingBench") ~= nil
	d.biofuel = path(WS, "Structures", "Biofuel Processor") ~= nil
	local bar = path(lp, "PlayerGui", "Interface", "StatBars", "HungerBar", "Bar")
	d.hunger = bar and bar.Size.X.Scale
	local w, sk = weapon(), sack()
	d.weapon, d.sack = w and w.Name, sk and sk.Name
	rep(90, "Montando o resumo")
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
	if d.fuel > 0 then step("Alimentando a fogueira", function() feedFire(top) end) end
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
	local function L(t) ui:log(t) task.wait(0.4) end
	local d = scanWorld(function(p, text) ui:set(p, text, text == nil) end)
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
	ui:finish(("%d crianças pendentes | %d itens | %d baús fechados | %d mobs"):format(#d.pending, d.itemTotal, d.chestsClosed, d.mobTotal))
	scanning = false
	return d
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
conns.voidguard = Run.Heartbeat:Connect(function()
	local r = root()
	if r and r.Position.Y < -150 then
		r.AssemblyLinearVelocity = Vector3.zero
		r.CFrame = campfireCF() + Vector3.new(0, 10, 0)
		warnOnce("Vazio", "Você caiu para fora do mapa, voltei você para a fogueira")
	end
end)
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
