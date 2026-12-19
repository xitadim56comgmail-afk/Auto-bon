-- Reexecutar o script sem descarregar duplicava janela, loops e conexões: agora a versão anterior é descarregada primeiro.
local genv = (getgenv and getgenv()) or _G
if genv.NineNinesUnload then pcall(genv.NineNinesUnload) end

-- Imagem da tela de carregamento. // FILL: coloque "rbxassetid://SEU_ID" com o id de uma imagem sua; vazio usa o ícone 🌲.
local LOADING_IMAGE = ""

local Loader = (function()
	local TS, RS = game:GetService("TweenService"), game:GetService("RunService")
	local L = { report = {}, counts = { ok = 0, warn = 0, fail = 0 }, lines = {}, target = 0, shown = 0, total = 10 }
	local U = { statics = {}, soft = {}, flies = {}, stars = {}, blobs = {} }
	local conns, gone, order = {}, false, 0
	local S = { vis = 0, visTarget = 1, status = "Iniciando ambiente..." } -- vis: fade dos efeitos animados
	local CENTER, isImg = Vector2.new(0.5, 0.5), LOADING_IMAGE ~= ""
	local CW, CH_MIN, CH_MAX, PAD, LOG_Y = 440, 500, 640, 24, 324 -- medidas do card (design)

	local C = {
		green = Color3.fromRGB(117, 240, 165), deep = Color3.fromRGB(34, 139, 92), mint = Color3.fromRGB(192, 255, 208),
		text = Color3.fromRGB(244, 255, 246), muted = Color3.fromRGB(140, 174, 153), soft = Color3.fromRGB(196, 235, 206),
		yellow = Color3.fromRGB(235, 199, 110), red = Color3.fromRGB(255, 119, 119),
	}

	local function new(class, props, parent)
		local o = Instance.new(class)
		for k, v in pairs(props) do o[k] = v end
		o.Parent = parent
		return o
	end
	local function tw(o, t, props, style, dir)
		local tr = TS:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
		tr:Play()
		return tr
	end
	local function circle(props, parent)
		local f = new("Frame", props, parent)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, f)
		return f
	end
	-- static: aparece/some com tween (base = transparência final). soft: brilho animado que segue S.vis.
	local function static(inst, base) table.insert(U.statics, { f = inst, base = base }) inst.BackgroundTransparency = 1 return inst end
	local function soft(inst, a, b) table.insert(U.soft, { f = inst, a = a, b = b or 0 }) inst.BackgroundTransparency = 1 return inst end
	local function label(props, parent)
		local base = { BackgroundTransparency = 1, BorderSizePixel = 0, Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left }
		for k, v in pairs(props) do base[k] = v end
		return new("TextLabel", base, parent or U.card)
	end

	-- ScreenGui: gethui() -> CoreGui -> PlayerGui
	U.gui = new("ScreenGui", { Name = "NN_Loader", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 100000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	for _, get in ipairs({
		function() return gethui and gethui() end,
		function() return game:GetService("CoreGui") end,
		function() return game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") end,
	}) do
		local okP, p = pcall(get)
		if okP and p and pcall(function() U.gui.Parent = p end) then break end
	end

	-- ===== CENA (fundo) =====
	U.scene = static(new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ClipsDescendants = true }, U.gui), 0)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(9, 26, 17)), ColorSequenceKeypoint.new(0.55, Color3.fromRGB(4, 11, 8)), ColorSequenceKeypoint.new(1, Color3.fromRGB(3, 8, 6)) }) }, U.scene)

	-- brilho verde no topo (discos empilhados imitam o gradiente radial)
	for i = 1, 6 do
		local k = 1 - (i - 1) * 0.15
		soft(circle({ AnchorPoint = CENTER, Position = UDim2.fromScale(0.5, 0.08), Size = UDim2.fromScale(1.5 * k, 1.1 * k), BackgroundColor3 = Color3.fromRGB(40, 125, 80), BorderSizePixel = 0 }, U.scene), 0.1, 0)
	end
	-- aurora: duas manchas suaves que derivam devagar
	for i, d in ipairs({ { 0.3, 0.2, 0.11, 0 }, { 0.72, 0.26, 0.09, 2 } }) do
		local blob = new("Frame", { AnchorPoint = CENTER, Position = UDim2.fromScale(d[1], d[2]), Size = UDim2.fromScale(0.9, 0.5), BackgroundTransparency = 1 }, U.scene)
		for _, k in ipairs({ 1, 0.75, 0.5 }) do
			soft(circle({ AnchorPoint = CENTER, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(k, k), BackgroundColor3 = Color3.fromRGB(39, 166, 101), BorderSizePixel = 0 }, blob), 0.04, 0.5)
		end
		U.blobs[i] = { f = blob, bx = d[1], by = d[2], sp = d[3], ph = d[4] }
	end
	-- lua
	local moon = static(circle({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.08), Size = UDim2.fromScale(0.34, 0.34), BackgroundColor3 = Color3.fromRGB(190, 240, 190), BorderSizePixel = 0 }, U.scene), 0.91)
	new("UIAspectRatioConstraint", { AspectRatio = 1 }, moon)
	new("UISizeConstraint", { MaxSize = Vector2.new(215, 215) }, moon)
	for _, k in ipairs({ 1.5, 2.1 }) do
		soft(circle({ AnchorPoint = CENTER, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(k, k), BackgroundColor3 = Color3.fromRGB(123, 237, 152), BorderSizePixel = 0 }, moon), 0.025, 0)
	end
	-- estrelas
	for i = 1, 40 do
		local sz = math.random(1, 2)
		U.stars[i] = { f = circle({ AnchorPoint = CENTER, Position = UDim2.fromScale(math.random(), math.random() * 0.7), Size = UDim2.fromOffset(sz, sz), BackgroundColor3 = Color3.fromRGB(203, 255, 219), BackgroundTransparency = 1, BorderSizePixel = 0 }, U.scene), a = 0.3 + math.random() * 0.5, ph = math.random() * 6.28 }
	end
	-- chão: silhueta de picos (losangos girados, cortados pela borda inferior)
	for i = 1, 14 do
		local sz = 70 + (i * 37 % 60) * 1.4
		static(new("Frame", { AnchorPoint = CENTER, Position = UDim2.new((i - 0.5) / 14, (i * 53 % 40) - 20, 1, 24 - (i * 29 % 22)), Size = UDim2.fromOffset(sz, sz), Rotation = 45, BackgroundColor3 = Color3.fromRGB(2, 6, 4), BorderSizePixel = 0 }, U.scene), 0.2)
	end
	local ground = static(new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.23), BackgroundColor3 = Color3.fromRGB(2, 5, 4), BorderSizePixel = 0 }, U.scene), 0.2)
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0) }, ground)

	-- vagalumes
	local palette = { Color3.fromRGB(163, 255, 192), Color3.fromRGB(130, 245, 180), Color3.fromRGB(255, 232, 150) }
	local function respawn(f, first)
		f.life = first and math.random() or 0
		f.x, f.speed, f.alpha = math.random(), 1 / (9 + math.random() * 9), 0.45 + math.random() * 0.5
		f.amp, f.freq, f.phase = 8 + math.random() * 30, 0.6 + math.random() * 1.2, math.random() * 6.28
		local s = math.floor(3 + math.random() * 3)
		f.frame.Size = UDim2.fromOffset(s, s)
		local col = palette[math.random(#palette)]
		f.frame.BackgroundColor3, f.glow.BackgroundColor3 = col, col
	end
	for i = 1, 18 do
		local fr = circle({ AnchorPoint = CENTER, BackgroundTransparency = 1, BorderSizePixel = 0 }, U.scene)
		local gl = circle({ AnchorPoint = CENTER, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(3.4, 3.4), BackgroundTransparency = 1, BorderSizePixel = 0 }, fr)
		U.flies[i] = { frame = fr, glow = gl }
		respawn(U.flies[i], true)
	end

	-- ===== CARD =====
	U.holder = new("Frame", { AnchorPoint = CENTER, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(CW, CH_MAX), BackgroundTransparency = 1, ZIndex = 2 }, U.gui)
	U.fit = new("UIScale", {}, U.holder)
	new("UISizeConstraint", { MinSize = Vector2.new(CW, CH_MIN), MaxSize = Vector2.new(CW, CH_MAX) }, U.holder)
	for _, sz in ipairs({ 700, 560, 440, 340 }) do -- aura atrás do card
		soft(circle({ AnchorPoint = CENTER, Position = UDim2.fromScale(0.5, 0.35), Size = UDim2.fromOffset(sz, sz), BackgroundColor3 = C.green, BorderSizePixel = 0, ZIndex = 1 }, U.holder), 0.03, 1)
	end

	U.card = new("CanvasGroup", { AnchorPoint = CENTER, Position = UDim2.new(0.5, 0, 0.5, 30), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, GroupTransparency = 1, ZIndex = 2 }, U.holder)
	new("UICorner", { CornerRadius = UDim.new(0, 26) }, U.card)
	new("UIGradient", { Rotation = 55, Color = ColorSequence.new(Color3.fromRGB(25, 48, 35), Color3.fromRGB(5, 13, 9)) }, U.card)
	new("UIStroke", { Thickness = 1, Color = Color3.fromRGB(154, 255, 187), Transparency = 0.8 }, U.card)
	U.cardScale = new("UIScale", { Scale = 0.96 }, U.card)
	for _, sz in ipairs({ 340, 250, 170 }) do -- brilho no canto superior direito
		soft(circle({ AnchorPoint = CENTER, Position = UDim2.new(1, -20, 0, 10), Size = UDim2.fromOffset(sz, sz), BackgroundColor3 = C.green, BorderSizePixel = 0 }, U.card), 0.035, 0)
	end

	-- linha do topo
	label({ Text = "COMPACT LOADER", Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = Color3.fromRGB(113, 152, 128), Position = UDim2.fromOffset(PAD, 20), Size = UDim2.new(0.5, -PAD, 0, 14) })
	local live = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -PAD, 0, 20), Size = UDim2.fromOffset(0, 14), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1 }, U.card)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, live)
	U.dot = circle({ Size = UDim2.fromOffset(6, 6), BackgroundColor3 = C.green, BorderSizePixel = 0, LayoutOrder = 1 }, live)
	new("UIStroke", { Thickness = 3, Color = C.green, Transparency = 0.88 }, U.dot)
	label({ Text = "SISTEMA ONLINE", Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = Color3.fromRGB(153, 238, 178), Size = UDim2.fromOffset(0, 14), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2 }, live)

	-- ícone: flutua; brilho, órbitas girando e quadrado arredondado
	U.anchor = new("Frame", { AnchorPoint = CENTER, Position = UDim2.new(0.5, 0, 0, 112), Size = UDim2.fromOffset(90, 90), BackgroundTransparency = 1 }, U.card)
	U.glows = {}
	for i, sz in ipairs({ 150, 128, 108 }) do
		U.glows[i] = { f = circle({ AnchorPoint = CENTER, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(sz, sz), BackgroundColor3 = C.green, BackgroundTransparency = 1, BorderSizePixel = 0 }, U.anchor), size = sz, a = 0.1 }
	end
	local function orbit(extra, tr)
		local o = new("Frame", { AnchorPoint = CENTER, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, extra, 1, extra), BackgroundTransparency = 1, BorderSizePixel = 0 }, U.anchor)
		new("UICorner", { CornerRadius = UDim.new(0.36, 0) }, o)
		new("UIStroke", { Thickness = 1, Color = Color3.fromRGB(117, 240, 165), Transparency = tr }, o)
		return o
	end
	U.orb1, U.orb2 = orbit(22, 0.66), orbit(38, 0.85)
	local body = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, U.anchor)
	new("UICorner", { CornerRadius = UDim.new(0, 28) }, body)
	new("UIGradient", { Rotation = 45, Color = ColorSequence.new(Color3.fromRGB(60, 140, 92), Color3.fromRGB(8, 32, 20)) }, body)
	new("UIStroke", { Thickness = 1, Color = Color3.fromRGB(147, 255, 181), Transparency = 0.65 }, body)
	U.iconBase = isImg and 56 or 46
	if isImg then
		U.icon = new("ImageLabel", { Image = LOADING_IMAGE, ScaleType = Enum.ScaleType.Fit, BackgroundTransparency = 1 }, body)
	else
		U.icon = new("TextLabel", { Text = "🌲", TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, BackgroundTransparency = 1 }, body)
	end
	U.icon.AnchorPoint, U.icon.Position, U.icon.Size = CENTER, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(U.iconBase, U.iconBase)

	-- título, versão, divisória
	local title = label({ Text = "99 Nights | Compacto", Font = Enum.Font.GothamBold, TextSize = 26, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(PAD, 184), Size = UDim2.new(1, -2 * PAD, 0, 30) })
	new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(176, 245, 205)) }, title)
	label({ Text = "INTERFACE V17 · CARREGAMENTO", Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(PAD, 217), Size = UDim2.new(1, -2 * PAD, 0, 14) })
	local div = new("Frame", { Position = UDim2.fromOffset(PAD, 246), Size = UDim2.new(1, -2 * PAD, 0, 1), BackgroundColor3 = Color3.fromRGB(135, 245, 167), BorderSizePixel = 0 }, U.card)
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.78), NumberSequenceKeypoint.new(1, 1) }) }, div)

	-- status (esquerda) e porcentagem (direita)
	U.status = label({ Text = S.status, Font = Enum.Font.GothamMedium, TextColor3 = C.soft, TextTruncate = Enum.TextTruncate.AtEnd, TextYAlignment = Enum.TextYAlignment.Bottom, Position = UDim2.fromOffset(PAD, 260), Size = UDim2.new(1, -(2 * PAD + 70), 0, 24) })
	U.pct = label({ Text = "0%", Font = Enum.Font.GothamBold, TextSize = 19, TextColor3 = Color3.fromRGB(234, 255, 238), TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Bottom, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -PAD, 0, 260), Size = UDim2.fromOffset(70, 24) })

	-- barra: gradiente animado + brilho que corre por dentro
	local wrap = new("Frame", { Position = UDim2.fromOffset(PAD, 292), Size = UDim2.new(1, -2 * PAD, 0, 13), BackgroundTransparency = 1 }, U.card)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, wrap)
	new("UIStroke", { Thickness = 1, Color = Color3.fromRGB(174, 255, 195), Transparency = 0.87 }, wrap)
	local track = new("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.64, BorderSizePixel = 0 }, wrap)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, track)
	U.fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ClipsDescendants = true }, track)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, U.fill)
	U.fillGrad = new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 127, 80)), ColorSequenceKeypoint.new(0.6, Color3.fromRGB(75, 213, 131)), ColorSequenceKeypoint.new(1, C.mint) }) }, U.fill)
	U.shine = new("Frame", { Size = UDim2.new(0.38, 0, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, U.fill)
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 1) }) }, U.shine)

	-- caixa de verificações (altura flexível conforme a tela)
	local box = new("Frame", { Position = UDim2.fromOffset(PAD, LOG_Y), Size = UDim2.new(1, -2 * PAD, 1, -(LOG_Y + 52)), BackgroundColor3 = Color3.fromRGB(6, 18, 11), BackgroundTransparency = 0.45, BorderSizePixel = 0 }, U.card)
	new("UICorner", { CornerRadius = UDim.new(0, 16) }, box)
	new("UIStroke", { Thickness = 1, Color = Color3.fromRGB(131, 238, 166), Transparency = 0.85 }, box)
	label({ Text = "VERIFICAÇÕES DO SISTEMA", Font = Enum.Font.GothamBold, TextSize = 9, TextColor3 = Color3.fromRGB(116, 153, 133), Position = UDim2.fromOffset(14, 10), Size = UDim2.new(0.7, 0, 0, 12) }, box)
	U.counter = label({ Text = "0/" .. L.total, Font = Enum.Font.GothamBold, TextSize = 9, TextColor3 = Color3.fromRGB(116, 153, 133), TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 10), Size = UDim2.fromOffset(60, 12) }, box)
	U.list = new("Frame", { Position = UDim2.fromOffset(10, 32), Size = UDim2.new(1, -20, 1, -42), BackgroundTransparency = 1, ClipsDescendants = true }, box)
	local layout = new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, U.list)
	-- sem espaço: descarta a linha mais antiga (L.report guarda tudo)
	conns[#conns + 1] = layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		if #L.lines > 1 and U.list.AbsoluteSize.Y > 0 and layout.AbsoluteContentSize.Y > U.list.AbsoluteSize.Y then
			local old = table.remove(L.lines, 1)
			pcall(function() old:Destroy() end)
		end
	end)

	-- rodapé
	U.footL = label({ Text = "Conectando aos serviços...", TextSize = 9, TextColor3 = Color3.fromRGB(101, 130, 113), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, PAD, 1, -18), Size = UDim2.new(0.6, -PAD, 0, 12) })
	label({ Text = "não feche esta janela", TextSize = 9, TextColor3 = Color3.fromRGB(101, 130, 113), TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -PAD, 1, -18), Size = UDim2.new(0.4, -PAD, 0, 12) })

	-- reflexo que cruza o card de tempos em tempos
	U.sheen = new("Frame", { Position = UDim2.fromScale(-0.6, 0), Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 5 }, U.card)
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.93), NumberSequenceKeypoint.new(1, 1) }) }, U.sheen)

	-- status com fade: some descendo 5px, troca o texto e sobe de volta
	local function setStatus(txt)
		if gone or S.status == txt then return end
		S.status = txt
		tw(U.status, 0.16, { TextTransparency = 1, Position = UDim2.fromOffset(PAD, 265) })
		task.delay(0.17, function()
			if gone or S.status ~= txt then return end
			U.status.Text = txt
			tw(U.status, 0.22, { TextTransparency = 0, Position = UDim2.fromOffset(PAD, 260) })
		end)
	end

	-- linha do log: selo colorido + título em negrito + texto, entra com fade e deslize
	local function addRow(kind, text, ttl)
		order += 1
		local hex = kind == "ok" and "#75f0a5" or kind == "warn" and "#ebc76e" or "#ff7777"
		local col = kind == "ok" and C.green or kind == "warn" and C.yellow or C.red
		local ink = kind == "ok" and Color3.fromRGB(7, 21, 11) or kind == "warn" and Color3.fromRGB(38, 27, 5) or Color3.fromRGB(41, 7, 7)
		local mark = kind == "ok" and "✓" or kind == "warn" and "!" or "×"
		local safe = tostring(text):gsub("&", "&amp;"):gsub("<", "&lt;")
		local rich = safe
		if ttl then
			local st = tostring(ttl):gsub("&", "&amp;"):gsub("<", "&lt;")
			rich = ('<font color="%s" size="10"><b>%s</b></font>\n%s'):format(hex, st, safe)
		end
		local row = new("Frame", { Size = UDim2.new(1, 0, 0, 34), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, BorderSizePixel = 0, LayoutOrder = order }, U.list)
		local mk = new("TextLabel", { Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(-14, 8), BackgroundColor3 = col, BackgroundTransparency = 1, BorderSizePixel = 0, Text = mark, TextColor3 = ink, TextTransparency = 1, Font = Enum.Font.GothamBlack, TextSize = 11 }, row)
		new("UICorner", { CornerRadius = UDim.new(0, 6) }, mk)
		local msg = new("TextLabel", { Position = UDim2.fromOffset(14, 4), Size = UDim2.new(1, -30, 0, 26), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, BorderSizePixel = 0, Text = rich, RichText = true, TextColor3 = Color3.fromRGB(191, 215, 198), TextTransparency = 1, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Font = Enum.Font.Gotham, TextSize = 11 }, row)
		table.insert(L.lines, row)
		tw(mk, 0.42, { Position = UDim2.fromOffset(0, 8), BackgroundTransparency = 0, TextTransparency = 0 })
		tw(msg, 0.42, { Position = UDim2.fromOffset(28, 4), TextTransparency = 0 })
	end

	-- ===== LOOP DE ANIMAÇÃO (única conexão de RenderStepped) =====
	local t0 = os.clock()
	conns[#conns + 1] = RS.RenderStepped:Connect(function(dt)
		local t = os.clock() - t0
		S.vis += (S.visTarget - S.vis) * math.min(1, dt * 3)
		local v = S.vis

		-- escala proporcional: cabe na tela em celular e PC; a altura do card se ajusta
		local sz = U.scene.AbsoluteSize
		if sz.X > 0 and sz.Y > 0 then
			local s = math.clamp(math.min(sz.X * 0.94 / CW, sz.Y * 0.94 / CH_MIN), 0.35, 1.25)
			local hd = math.clamp(sz.Y * 0.94 / s, CH_MIN, CH_MAX)
			if math.abs(U.fit.Scale - s) > 0.002 then U.fit.Scale = s end
			if math.abs(U.holder.Size.Y.Offset - hd) > 0.5 then U.holder.Size = UDim2.fromOffset(CW, hd) end
		end

		-- progresso suave
		L.shown += (L.target - L.shown) * math.min(1, dt * 6)
		local p = math.clamp(L.shown, 0, 100)
		U.fill.Size = UDim2.fromScale(p / 100, 1)
		U.pct.Text = math.floor(p + 0.5) .. "%"
		U.fillGrad.Offset = Vector2.new(math.sin(t * 1.6) * 0.18, 0)
		U.shine.Position = UDim2.fromScale(-0.5 + ((t / 1.65) % 1) * 2.2, 0)

		-- ícone: flutua, órbitas giram, pulso com leve balanço
		U.anchor.Position = UDim2.new(0.5, 0, 0, 112 + math.sin(t * 1.57) * 5)
		U.orb1.Rotation, U.orb2.Rotation = (t * 40) % 360, -((t * 26) % 360)
		local s2 = U.iconBase * (1 + 0.08 * (0.5 + 0.5 * math.sin(t * 2.24)))
		U.icon.Size = UDim2.fromOffset(s2, s2)
		U.icon.Rotation = 3 * math.sin(t * 2.24)
		for i, g in ipairs(U.glows) do
			local ph = math.sin(t * 1.9 - i * 0.6)
			local k = 1 + 0.06 * ph
			g.f.Size = UDim2.fromOffset(g.size * k, g.size * k)
			g.f.BackgroundTransparency = 1 - g.a * v * (0.8 + 0.2 * ph)
		end
		U.dot.BackgroundTransparency = 0.5 * (0.5 + 0.5 * math.sin(t * 3.5))

		-- reflexo do card (ciclo de 7s)
		local ph7 = (t % 7) / 7
		U.sheen.Position = UDim2.fromScale(ph7 < 0.55 and -0.6 or ph7 > 0.76 and 1.2 or (-0.6 + (ph7 - 0.55) / 0.21 * 1.8), 0)

		-- brilhos suaves, aurora e estrelas
		for i, e in ipairs(U.soft) do
			e.f.BackgroundTransparency = 1 - e.a * v * (1 - e.b + e.b * (0.5 + 0.5 * math.sin(t * 1.1 + i)))
		end
		for _, b in ipairs(U.blobs) do
			b.f.Position = UDim2.fromScale(b.bx + math.sin(t * b.sp + b.ph) * 0.08, b.by + math.cos(t * b.sp * 0.8 + b.ph) * 0.03)
		end
		for _, st in ipairs(U.stars) do
			st.f.BackgroundTransparency = 1 - st.a * v * (0.6 + 0.4 * math.sin(t * 0.8 + st.ph))
		end

		-- vagalumes subindo
		for _, f in ipairs(U.flies) do
			f.life += dt * f.speed
			if f.life >= 1 then respawn(f, false) end
			local fade = math.max(0, math.sin(math.pi * f.life)) * f.alpha * v
			f.frame.Position = UDim2.new(f.x, math.sin(t * f.freq + f.phase) * f.amp, 1.05 - f.life * 1.1, 0)
			f.frame.BackgroundTransparency = 1 - fade
			f.glow.BackgroundTransparency = 1 - fade * 0.3
		end
	end)

	-- ===== API (mesma de antes; log ganhou o 3º parâmetro opcional "título"; waitFull é novo) =====
	function L.progress(p, text)
		L.target = p
		if text then setStatus(text) end
	end

	function L.log(kind, text, ttl)
		L.counts[kind] += 1
		local mark = kind == "ok" and "✔" or kind == "warn" and "!" or "✖"
		table.insert(L.report, mark .. " " .. (ttl and (ttl .. ": ") or "") .. text)
		if not gone then
			U.counter.Text = (L.counts.ok + L.counts.warn + L.counts.fail) .. "/" .. L.total
			pcall(addRow, kind, text, ttl)
		end
		if kind ~= "ok" then warn("[99 Nights] " .. text) end
	end

	-- Leva a barra a 100% e espera ela chegar lá (com limite de tempo) antes de o script seguir.
	function L.waitFull(timeout)
		L.target = 100
		local t1 = os.clock()
		while not gone and L.shown < 99.5 and os.clock() - t1 < (timeout or 4) do task.wait(0.05) end
	end

	function L.destroy()
		if gone then return end
		gone = true
		for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
		table.clear(conns)
		pcall(function() U.gui:Destroy() end)
	end

	function L.finish()
		L.finished = true
		L.target = 100
		setStatus(("Pronto! %d ok, %d aviso(s), %d falha(s)"):format(L.counts.ok, L.counts.warn, L.counts.fail))
		pcall(function() U.footL.Text = "Todos os módulos iniciados" end)
		task.spawn(function()
			task.wait(1.6)
			if gone then return end
			pcall(function()
				S.visTarget = 0
				tw(U.card, 0.7, { GroupTransparency = 1, Position = UDim2.new(0.5, 0, 0.5, 22) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				tw(U.cardScale, 0.7, { Scale = 0.91 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end)
			task.wait(0.45)
			pcall(function()
				for _, s in ipairs(U.statics) do tw(s.f, 0.5, { BackgroundTransparency = 1 }) end
			end)
			task.wait(0.6)
			L.destroy()
		end)
	end

	-- Entrada: cenário aparece, card sobe e aparece
	for _, s in ipairs(U.statics) do tw(s.f, 0.7, { BackgroundTransparency = s.base }) end
	tw(U.card, 0.6, { GroupTransparency = 0 })
	tw(U.card, 0.9, { Position = UDim2.fromScale(0.5, 0.5) }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	tw(U.cardScale, 0.9, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

	return L
end)()

-- Leitura do executor, do jogo e do servidor enquanto a barra anda.
-- Rede de segurança: se o script travar ou der erro antes de Loader.finish(), o fundo escuro do loader
-- sai da tela em 60 s, em vez de ficar cobrindo o jogo.
task.delay(60, function()
	if not Loader.finished then
		warn("[99 Nights] o script não terminou em 60 s; fechando o loader")
		pcall(Loader.destroy)
	end
end)

do
	local Players, RepS, WS_ = game:GetService("Players"), game:GetService("ReplicatedStorage"), workspace
	local me = Players.LocalPlayer
	local function P(r, ...)
		for _, n in ipairs({ ... }) do
			if not r then return nil end
			r = r:FindFirstChild(n)
		end
		return r
	end
	local function fmtTime(sec)
		sec = math.floor(sec)
		local h, m = math.floor(sec / 3600), math.floor(sec % 3600 / 60)
		return h > 0 and ("%dh%02dmin"):format(h, m) or ("%dmin"):format(m)
	end
	local needRemotes = { "RequestStartDraggingItem", "StopDraggingItem", "RequestOpenItemChest", "ToolDamageObject", "RequestConsumeItem", "EquipItemHandle", "UnequipItemHandle" }
	local weapons = { "Chainsaw", "Strong Axe", "Good Axe", "Old Axe", "Spear" }
	local needServices = { "VirtualUser", "UserInputService", "TeleportService", "HttpService", "Lighting", "Stats" }

	-- cada passo: { título do log, texto do status, função -> kind, texto }
	local steps = {
		{ "Executor", "Verificando o executor", function()
			local miss, opt = {}, {}
			local okL, v = pcall(function() return loadstring("return 7")() end)
			if not (okL and v == 7) then table.insert(miss, "loadstring") end
			local okH, h = pcall(function() return game.HttpGet end)
			if not (okH and h) then table.insert(miss, "HttpGet") end
			if not gethui then table.insert(opt, "gethui") end
			if not getgenv then table.insert(opt, "getgenv") end
			if not pcall(function() local d = Drawing.new("Circle") d:Remove() end) then table.insert(opt, "Drawing") end
			if not pcall(function() return game:GetService("VirtualUser") end) then table.insert(opt, "VirtualUser") end
			local name, ver = "executor", nil
			pcall(function() name, ver = identifyexecutor() end)
			local who = name .. (ver and (" " .. tostring(ver)) or "")
			if #miss > 0 then return "fail", who .. " sem " .. table.concat(miss, ", ") end
			if #opt > 0 then return "warn", who .. ": faltam (opcionais) " .. table.concat(opt, ", ") end
			return "ok", who .. " compatível (loadstring, HttpGet, gethui, getgenv, Drawing)"
		end },
		{ "Jogo", "Verificando o jogo", function()
			if not game:IsLoaded() then game.Loaded:Wait() end
			local txt = ("PlaceId %d · GameId %d"):format(game.PlaceId, game.GameId)
			if WS_.StreamingEnabled then return "warn", txt .. " · StreamingEnabled ligado (partes do mapa podem faltar)" end
			return "ok", txt .. " · mapa sem streaming"
		end },
		{ "Servidor", "Lendo o servidor completo", function()
			local ping
			pcall(function() ping = math.floor(game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()) end)
			local parts = {
				"servidor " .. (game.JobId ~= "" and game.JobId:sub(1, 8) or "local"),
				("%d/%d jogadores"):format(#Players:GetPlayers(), Players.MaxPlayers),
				"no ar há " .. fmtTime(WS_.DistributedGameTime),
			}
			if ping then table.insert(parts, "ping " .. ping .. " ms") end
			if game.PrivateServerId ~= "" then table.insert(parts, "servidor privado") end
			local txt = table.concat(parts, " · ")
			if ping and ping > 400 then return "warn", txt .. " (ping alto)" end
			return "ok", txt
		end },
		{ "Personagem", "Verificando o personagem", function()
			local t0 = os.clock()
			while not me.Character and os.clock() - t0 < 10 do task.wait(0.2) end
			local c = me.Character
			if not c then return "warn", "personagem ainda não apareceu" end
			local hrp, hum = c:WaitForChild("HumanoidRootPart", 5), c:WaitForChild("Humanoid", 5)
			if not (hrp and hum) then return "warn", "personagem incompleto" end
			return "ok", ("personagem ok, vida %d/%d"):format(math.floor(hum.Health), math.floor(hum.MaxHealth))
		end },
		{ "Mundo", "Lendo o mundo", function()
			local items, chars = WS_:WaitForChild("Items", 8), WS_:WaitForChild("Characters", 8)
			local miss = {}
			if not items then table.insert(miss, "Items") end
			if not chars then table.insert(miss, "Characters") end
			if not P(WS_, "Map", "Campground", "MainFire") then table.insert(miss, "fogueira") end
			local okC, total = pcall(function() return #WS_:GetDescendants() end)
			local byName, order = {}, {}
			if chars then
				for _, m in ipairs(chars:GetChildren()) do
					if not byName[m.Name] then byName[m.Name] = 0 table.insert(order, m.Name) end
					byName[m.Name] += 1
				end
			end
			table.sort(order)
			local top = {}
			for k, n in ipairs(order) do
				if k > 8 then break end
				table.insert(top, n .. " x" .. byName[n])
			end
			local txt = ("%d itens, %d mobs/personagens%s"):format(items and #items:GetChildren() or 0, chars and #chars:GetChildren() or 0, okC and (", " .. total .. " objetos no mapa") or "")
			if #top > 0 then txt = txt .. " · " .. table.concat(top, ", ") end
			if #miss > 0 then return "warn", txt .. "; não achei: " .. table.concat(miss, ", ") end
			return "ok", txt
		end },
		{ "Remotes", "Verificando os remotes", function()
			local folder = RepS:WaitForChild("RemoteEvents", 8)
			if not folder then return "warn", "ReplicatedStorage.RemoteEvents não encontrado" end
			local miss = {}
			for _, n in ipairs(needRemotes) do if not folder:FindFirstChild(n) then table.insert(miss, n) end end
			if #miss > 0 then return "warn", "remotes ausentes: " .. table.concat(miss, ", ") end
			return "ok", ("%d remotes necessários encontrados (de %d na pasta)"):format(#needRemotes, #folder:GetChildren())
		end },
		{ "Inventário", "Verificando o inventário", function()
			local inv = me:FindFirstChild("Inventory")
			if not inv then return "warn", "Inventory não encontrado" end
			local found = {}
			for _, n in ipairs(weapons) do if inv:FindFirstChild(n) then table.insert(found, n) end end
			if #found > 0 then return "ok", "armas compatíveis: " .. table.concat(found, ", ") end
			return "warn", "nenhuma arma compatível no Inventory (Kill/Tree Aura não vão funcionar)"
		end },
		{ "Barras de status", "Verificando as barras de status", function()
			local hunger = tonumber(me:GetAttribute("Hunger"))
			local fireObj = P(WS_, "Map", "Campground", "MainFire")
			local rem, tgt = fireObj and fireObj:GetAttribute("FuelRemaining"), fireObj and fireObj:GetAttribute("FuelTarget")
			local parts, miss = {}, {}
			if hunger then table.insert(parts, ("fome %d"):format(math.floor(hunger))) else table.insert(miss, "atributo Hunger do jogador") end
			if type(rem) == "number" and type(tgt) == "number" and tgt > 0 then table.insert(parts, ("fogo %d%%"):format(math.floor(rem / tgt * 100))) else table.insert(miss, "FuelRemaining/FuelTarget do MainFire") end
			if #miss > 0 then return "warn", "não achei: " .. table.concat(miss, ", ") end
			return "ok", table.concat(parts, ", ")
		end },
		{ "Noite", "Verificando o ciclo dia/noite", function()
			local st = workspace:GetAttribute("State")
			local secs = workspace:GetAttribute("SecondsLeft")
			local day = workspace:GetAttribute("StoryDayCounter")
			local atk = workspace:GetAttribute("CultistAttackDay") == true
			local txt = ("dia %s · ciclo %s%s · ataque de cultistas hoje: %s"):format(
				tostring(day or "?"), tostring(st or "?"), type(secs) == "number" and (" (faltam " .. math.floor(secs) .. "s)") or "", atk and "sim" or "não")
			if st == nil then return "warn", "atributo State não encontrado no workspace; " .. txt end
			return "ok", txt
		end },
		{ "Serviços", "Verificando os serviços", function()
			local miss = {}
			for _, n in ipairs(needServices) do
				if not pcall(function() return game:GetService(n) end) then table.insert(miss, n) end
			end
			if #miss > 0 then return "warn", "serviços indisponíveis: " .. table.concat(miss, ", ") end
			return "ok", #needServices .. " serviços necessários disponíveis"
		end },
	}

	-- espera a animação de entrada do card terminar (tweens de 0,7 s e 0,9 s) antes de começar as verificações
	task.wait(1)
	Loader.total = #steps + 1
	for i, st in ipairs(steps) do
		Loader.progress((i - 1) / (#steps + 1) * 90, st[2] .. "...")
		task.wait(0.2)
		local ok, kind, text = pcall(st[3])
		if not ok then kind, text = "warn", "erro ao verificar: " .. tostring(kind) end
		Loader.log(kind, text, st[1])
		Loader.progress(i / (#steps + 1) * 90)
	end
end

Loader.progress(85, "Carregando a interface (WindUI)...")
local WINDUI_URL = "https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"
local WindUI, windErr, windDone = nil, nil, false
task.spawn(function()
	local ok, res = pcall(function()
		return loadstring(game:HttpGet(WINDUI_URL))()
	end)
	if ok then WindUI = res else windErr = tostring(res) end
	windDone = true
end)
local tWind = os.clock()
while not windDone and os.clock() - tWind < 20 do task.wait(0.1) end
if not WindUI then
	local why = windDone and ("WindUI não carregou: " .. tostring(windErr)) or "tempo esgotado (20 s) baixando o WindUI"
	Loader.log("fail", why, "Interface")
	Loader.progress(Loader.target, "Falha ao carregar")
	task.wait(5)
	Loader.destroy()
	return
end
Loader.log("ok", "WindUI carregado", "Interface")

-- Todas as verificações terminaram: leva a barra a 100% e só então o resto do script executa.
Loader.progress(100, "Montando as opções...")
Loader.waitFull()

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
local partCache = setmetatable({}, { __mode = "k" })
local function bpart(m)
	if m:IsA("BasePart") then return m end
	local c = partCache[m]
	if c and c.Parent then return c end
	c = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	partCache[m] = c
	return c
end
local function note(t, c) pcall(function() WindUI:Notify({ Title = t, Content = c, Duration = 3 }) end) end
local lastPos
local function tp(cf) local r = root() if r then lastPos = r.CFrame r.CFrame = cf end end

local warned = {}
local function warnOnce(k, msg)
	if os.clock() - (warned[k] or -999) < 30 then return end
	warned[k] = os.clock()
	warn("[" .. k .. "] " .. msg)
	note(k, msg)
end

local function toSet(l) local s = {} for _, v in ipairs(l) do s[v] = true end return s end

-- O valor de um Dropdown do WindUI pode vir como texto, lista de textos, lista de tabelas {Title=...} ou mapa nome=true,
-- conforme a versão. Aqui tudo vira um conjunto de nomes (antes, um formato diferente deixava o filtro vazio e nada era trazido).
local function selSet(v)
	local out = {}
	local function add(x)
		if type(x) == "string" then out[x] = true
		elseif type(x) == "table" then
			local n = x.Title or x.Name or x.Value or x.Text
			if type(n) == "string" then out[n] = true end
		end
	end
	if type(v) == "table" then
		for k, x in pairs(v) do
			if type(k) == "string" and x == true then out[k] = true else add(x) end
		end
	else
		add(v)
	end
	return out
end

-- Dropdowns podem disparar o callback ao serem criados (às vezes vazio); nos seletores do Quantum isso apagava os padrões.
local uiArmed = false
task.delay(1.5, function() uiArmed = true end)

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
	-- Com espera 0 o servidor não chegava a registrar o arraste (Overdrive "puxava" só no seu cliente).
	local w = turbo and 0.03 or 0.05
	pcall(function() d:FireServer(i) end) task.wait(w)
	local ok = pcall(function() i:PivotTo(cf) end)
	if not ok then
		local p = bpart(i)
		ok = p ~= nil and pcall(function() p.CFrame = cf end)
	end
	task.wait(w)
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

-- Dano como o Voidware: ToolDamageObject:InvokeServer(alvo, instância da arma, id de sessão, CFrame do jogador).
-- A arma vem do personagem (Character.ToolHandle.OriginalItem.Value), não de um nome fixo no Inventory.
local function isMelee(t)
	return t:GetAttribute("WeaponDamage") ~= nil or t:GetAttribute("WeaponResourceDamage") ~= nil
end

local function heldMelee()
	local c = lp.Character
	local h = c and c:FindFirstChild("ToolHandle")
	local o = h and h:FindFirstChild("OriginalItem")
	local t = o and o.Value
	if typeof(t) == "Instance" and isMelee(t) then return t end
end

-- Melee com maior WeaponDamage no Inventory (é a que o Voidware força a equipar).
local function bestMeleeInInventory()
	local inv = lp:FindFirstChild("Inventory")
	if not inv then return end
	local best, bestDmg = nil, -math.huge
	for _, t in ipairs(inv:GetChildren()) do
		local n = tonumber(t:GetAttribute("WeaponDamage"))
		if n and isMelee(t) and n > bestDmg then best, bestDmg = t, n end
	end
	return best
end

local sessionN = 0
local function sessionId()
	local id = sessionN .. "_" .. math.abs(lp.UserId)
	sessionN += 1
	return id
end

local busy = setmetatable({}, { __mode = "k" })
local hitsPerTick = 1
local requireHand = false -- "Exigir arma na mão" (padrão do Voidware: desligado)
local lastEquip = 0

-- Arma usada no dano. Com "Exigir arma na mão" desligado, equipa a melhor do Inventory (no máximo a cada 3 s).
local function meleeTool()
	local held = heldMelee()
	if held then return held end
	if requireHand then return nil end
	local best = bestMeleeInInventory()
	if best and os.clock() - lastEquip > 3 then
		local e = remote("EquipItemHandle")
		if e then e:FireServer("FireAllClients", best) end
		lastEquip = os.clock()
	end
	return best
end

local function strike(targets, dist)
	local hrp, tool, dmg = root(), meleeTool(), remote("ToolDamageObject")
	if not (hrp and tool and dmg) then
		warnOnce("Aura", (hrp and "" or "sem HumanoidRootPart; ") .. (tool and "" or "sem arma corpo a corpo (equipe uma ou desligue 'Exigir arma na mão'); ") .. (dmg and "" or "remote ToolDamageObject não encontrado"))
		return
	end
	for _, m in ipairs(targets) do
		local p = m.Parent and bpart(m)
		if p and not busy[m] and (p.Position - hrp.Position).Magnitude <= dist then
			busy[m] = true
			local call = function()
				for _ = 1, hitsPerTick do
					pcall(function() dmg:InvokeServer(m, tool, sessionId(), hrp.CFrame) end)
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
-- `force` pode ser true (roda uma vez), o nome de uma flag (roda enquanto ela estiver ligada) ou nil (só com o Quantum).
local function running(force)
	return on.q or force == true or (type(force) == "string" and on[force]) or false
end

local function feed(set, cf, force)
	local f, n = items(), 0
	if not f then return 0 end
	for _, i in ipairs(f:GetChildren()) do
		if not running(force) then break end
		if i:IsA("Model") and set[i.Name] and (i:GetPivot().Position - cf.Position).Magnitude > 6 then
			pull(i, cf) task.wait(turbo and 0 or 0.2)
			n += 1
		end
	end
	return n
end

-- Modelos de Map.Foliage e Map.Landmarks cujo nome está em `set`.
-- Varrer Map.Foliage e Map.Landmarks a cada 0,1 s (Tree Aura) travava o jogo: a lista agora é guardada por 4 s.
local treeCache = setmetatable({}, { __mode = "k" })
local function scanTrees(set)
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
local function treesIn(set, fresh)
	local c = treeCache[set]
	if c and not fresh and os.clock() - c.t < 4 then return c.list end
	local list = scanTrees(set)
	treeCache[set] = { t = os.clock(), list = list }
	return list
end

-- Rótulos do ESP com distância. O Roblox só desenha uns 31 Highlights ao mesmo tempo, então os
-- destaques ficam limitados a 25 e o resto ganha só o nome (o rótulo continua aparecendo).
local espLabels = setmetatable({}, { __mode = "k" })
local esp, hl = { dist = true }, { n = 0, max = 25 }
local function updateEspLabels()
	local r = root()
	if not r then return end
	for label, info in pairs(espLabels) do
		if not label.Parent then
			espLabels[label] = nil
		elseif esp.dist and info.part.Parent then
			label.Text = ("%s [%d]"):format(info.name, math.floor((info.part.Position - r.Position).Magnitude))
		else
			label.Text = info.name
		end
	end
end
on.espdist = true
loop("espdist", 0.4, updateEspLabels)

local function tagModel(m, tag, col, noDist)
	if m:FindFirstChild(tag .. "Tag") then return end
	local p = bpart(m)
	if not p then return end
	if hl.n < hl.max and not m:FindFirstChild(tag) then
		local h = Instance.new("Highlight")
		h.Name, h.Adornee, h.FillColor, h.FillTransparency = tag, m, col, 0.5
		h.Parent = m
		hl.n += 1
		h.Destroying:Connect(function() hl.n = math.max(0, hl.n - 1) end)
	end
	local b = Instance.new("BillboardGui")
	b.Name, b.Adornee, b.Size, b.StudsOffset, b.AlwaysOnTop = tag .. "Tag", p, UDim2.fromOffset(160, 30), Vector3.new(0, 3, 0), true
	local l = Instance.new("TextLabel")
	l.Size, l.BackgroundTransparency, l.Text, l.TextColor3, l.TextStrokeTransparency, l.TextSize = UDim2.fromScale(1, 1), 1, m.Name, col, 0, 14
	l.Parent = b
	b.Parent = m
	if not noDist then espLabels[l] = { part = p, name = m.Name } end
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
	Title = "99 Nights | Compacto v17", Icon = "tree-pine", Author = "Hacking Everything",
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

local daysR, daysH, daysS = 150, 100, 1
slider(T.Main, "Auto Dias: raio do círculo", 50, 600, 150, function(v) daysR = v end)
slider(T.Main, "Auto Dias: altura", 20, 400, 100, function(v) daysH = v end)
slider(T.Main, "Auto Dias: velocidade (décimos)", 1, 30, 10, function(v) daysS = v / 10 end)
roamToggle("Auto Dias", "Gira pelo mapa; com altura 100 você fica sobre a Safe Zone", "days", Run.RenderStepped, function()
	local a = 0
	return function(dt)
		local r = root()
		if not r then return end
		a += dt * daysS
		r.CFrame = CFrame.new(Vector3.new(math.cos(a) * daysR, daysH, math.sin(a) * daysR), Vector3.new(0, daysH, 0))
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

local function rescue(name, dest)
	local r, c = root(), chars()
	local m = c and c:FindFirstChild(name)
	local p = m and bpart(m)
	if not (r and p) then return false end
	local back = dest or r.CFrame
	local dur = (r.Position - p.Position).Magnitude / (turbo and 900 or 500)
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
local eatBelow = 80 -- escala do Voidware: atributo Hunger, padrão 80 (slider 1..200)
local function eatTick(force)
	local c, f = remote("RequestConsumeItem"), items()
	if not (c and f) then return false end
	if not force then
		local h = tonumber(lp:GetAttribute("Hunger"))
		if not h then warnOnce("Comer", "atributo Hunger do jogador não encontrado") return false end
		if h >= eatBelow then return false end
	end
	local pick
	for _, i in ipairs(f:GetChildren()) do
		if foods[i.Name] then
			if i.Name == "Cooked Morsel" then pick = i break end
			pick = pick or i
		end
	end
	if not pick then return false end
	pcall(function() c:InvokeServer(pick) end)
	return true
end

job("eat", 2, function() eatTick() end)
toggle(T.Main, "Comer automático", "Come quando a barra de fome está abaixo do valor do slider", function(s) setJob("eat", s) end)
slider(T.Main, "Comer quando fome abaixo de", 1, 200, 80, function(v) eatBelow = v end)
T.Main:Dropdown({ Title = "Comidas permitidas", Values = { "Cooked Morsel", "Cooked Steak", "Berry", "Carrot", "Apple", "Steak", "Morsel" },
	Value = { "Cooked Morsel", "Cooked Steak", "Berry", "Carrot", "Apple" }, Multi = true, AllowNone = true,
	Callback = function(v) foods = selSet(v) end })
button(T.Main, "Comer agora", "Come um item permitido ignorando a barra de fome", function()
	if not eatTick(true) then note("Comer", "Nenhuma comida permitida encontrada") end
end)

button(T.Main, "Cozinhar comida", "Morsel e Steak crus na fogueira", function()
	task.spawn(feed, qSets.raw, fireTop(), true)
end)

---------------------------------------------------------------- Trazer / ESP
local bring = {
	cats = {}, all = false, custom = {}, names = {}, mobs = {}, dest = "Eu", fixed = nil,
	range = 5000, batch = 10, interval = 0.5, nearest = true, temp = false, spread = true,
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
	if bring.names[name] then return true end
	local l = name:lower()
	for _, term in ipairs(bring.custom) do if l:find(term, 1, true) then return true end end
	return false
end

local function candidates(hrp, dcf)
	local list, st = {}, { seen = 0, match = 0, far = 0, done = 0 }
	-- Varredura limitada: com milhares de itens na pasta, parar cedo evita travar o cliente e o servidor.
	local cap = math.max(60, bring.batch * 4)
	local function scan(folder, isMob)
		if not folder then return end
		for _, i in ipairs(folder:GetChildren()) do
			if #list >= cap then return end
			if (i:IsA("Model") or (not isMob and i:IsA("BasePart"))) and not busy[i] then
				st.seen += 1
				if (isMob and bring.mobs[i.Name]) or (not isMob and wanted(i.Name)) then
					st.match += 1
					local pos = i:GetPivot().Position
					local d = (pos - hrp.Position).Magnitude
					if d > bring.range then st.far += 1
					elseif (pos - dcf.Position).Magnitude <= 14 then st.done += 1
					else table.insert(list, { i, d, isMob }) end
				end
			end
		end
	end
	scan(items(), false)
	if bring.temp then scan(Rep:FindFirstChild("TempStorage"), false) end
	if next(bring.mobs) then scan(chars(), true) end
	if bring.nearest then table.sort(list, function(a, b) return a[2] < b[2] end) end
	return list, st
end

local bStatus = T.Bring:Paragraph({ Title = "Status do Trazer", Desc = "Parado" })
local function bset(t) pcall(function() bStatus:SetDesc(t) end) end

-- Um item por vez, com pausa entre eles: disparar tudo junto inundava o servidor com
-- RequestStartDraggingItem/StopDraggingItem e fazia o lote travar.
local BRING_STEP = 0.1
local bringBusy = false
local function bringTick(manual)
	if bringBusy then return end
	local hrp = root()
	if not hrp then bset("Sem personagem") return end
	if not items() then bset("workspace.Items não encontrado") return end
	if not (bring.all or next(bring.cats) or next(bring.names) or #bring.custom > 0 or next(bring.mobs)) then
		bset("Nada selecionado: escolha categorias, itens individuais, nomes ou ligue 'Trazer TUDO'")
		return
	end
	if not (remote("RequestStartDraggingItem") and remote("StopDraggingItem")) and not next(bring.mobs) then
		bset("Remotes RequestStartDraggingItem/StopDraggingItem não encontrados em ReplicatedStorage.RemoteEvents")
		return
	end
	local dcf = destCF()
	if not dcf then bset("Sem destino (defina um ponto fixo primeiro ou ache a fogueira)") return end

	bringBusy = true
	local okC, list, st = pcall(candidates, hrp, dcf)
	if not okC then
		bringBusy = false
		bset("Erro ao escanear itens: " .. tostring(list))
		return
	end
	local n = math.min(#list, bring.batch)
	local moved = 0
	for k = 1, n do
		if not manual and not on.bring then break end
		local e = list[k]
		local i, isMob = e[1], e[3]
		if i.Parent then
			local off = bring.spread and CFrame.new(((k - 1) % 6 - 2.5) * 3, math.floor((k - 1) / 36) * 2, (math.floor((k - 1) / 6) % 6 - 2.5) * 3) or CFrame.new()
			local cf = dcf * off
			local ok
			if isMob then ok = pcall(function() i:PivotTo(cf) end)
			else ok = pcall(pull, i, cf) end
			if ok then moved += 1 end
			task.wait(BRING_STEP)
		end
	end
	bringBusy = false
	bset(("Movidos %d de %d · casaram %d, já no destino %d, fora do alcance %d (de %d vistos) · destino: %s")
		:format(moved, n, st.match, st.done, st.far, st.seen, bring.dest))
end

T.Bring:Dropdown({ Title = "Categorias de itens", Values = catNames, Value = {}, Multi = true, AllowNone = true,
	Callback = function(v) bring.cats = selSet(v) end })
T.Bring:Dropdown({ Title = "Itens individuais", Values = {
	"Alien Chest", "Alpha Wolf Pelt", "Anvil Back", "Anvil Front", "Apple", "Bandage", "Bear Corpse", "Bear Pelt", "Berry", "Biofuel", "Bolt",
	"Broken Fan", "Broken Microwave", "Bunny Foot", "Carrot", "Chainsaw", "Coal", "Coin Stack", "Cooked Morsel", "Cooked Steak", "Cultist Gem",
	"Flower", "Fuel Canister", "Gem of the Forest Fragment", "Giant Sack", "Good Axe", "Good Sack", "Hologram Emitter", "Iron Body",
	"Laser Fence Blueprint", "Leather Body", "Log", "MedKit", "Morsel", "Oil Barrel", "Old Car Engine", "Old Flashlight", "Old Radio",
	"Raygun", "Revolver", "Revolver Ammo", "Rifle", "Rifle Ammo", "Sapling", "Sheet Metal", "Steak", "Strong Axe", "Thorn Body", "Tyre",
	"Washing Machine", "Wolf Pelt" },
	Value = {}, Multi = true, AllowNone = true,
	Callback = function(v) bring.names = selSet(v) end })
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
	Callback = function(v) bring.mobs = selSet(v) end })
T.Bring:Dropdown({ Title = "Destino", Values = destNames, Value = "Eu",
	Callback = function(v) bring.dest = next(selSet(v)) or "Eu" end })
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
button(T.Bring, "Trazer uma vez", "Um lote agora", function() task.spawn(bringTick, true) end)
toggle(T.Bring, "Trazer (contínuo)", "Puxa um lote a cada intervalo; com destino Eu, os itens te seguem", function(s)
	on.bring = s
	if s then loop("bring", bring.interval, function() bringTick() end) else bset("Parado") end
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
T.ESP:Toggle({ Title = "Mostrar distância no ESP", Desc = "Nome [studs] nos rótulos de itens e mobs", Value = true, Default = true,
	Callback = function(s) esp.dist = s end })

---------------------------------------------------------------- Combate
local auraDist, treeDist = 70, 100
local function auraRange() return turbo and 5000 or auraDist end
local function treeRange() return turbo and 5000 or treeDist end
local treeNames = toSet({ "Small Tree", "TreeBig1", "TreeBig2" })
local smallTree = toSet({ "Small Tree" })
local fastDt = function() return turbo and 0.03 or 0.1 end

slider(T.Combat, "Distância do Kill Aura", 20, 1200, 70, function(v) auraDist = v end)
slider(T.Combat, "Golpes por alvo (Kill Aura)", 1, 5, 1, function(v) hitsPerTick = v end)
-- Lista de alvos do Voidware (padrão: todos). "Lost Child" fica de fora de propósito:
-- o Voidware inclui "Child" no alcance, mas bater no filho perdido o mata e quebra o resgate do Quantum.
local t19 = { "Frog", "Scorpion", "Hellephant", "Ram", "Naill", "FrogBlue", "FrogPurple", "Wolf", "Bear", "Bunny",
	"Arctic Fox", "Mammoth", "Cultist", "Crossbow Cultist", "Juggernaut Cultist", "Polar Bear", "Alpha Wolf", "Alien", "Alien Elite" }
local auraMobs = toSet(t19)
T.Combat:Dropdown({ Title = "Alvos do Kill Aura", Values = t19, Value = t19, Multi = true, AllowNone = true,
	Callback = function(v) if uiArmed then auraMobs = selSet(v) end end })

local function auraTick()
	local c = chars()
	if not c then return end
	local list = {}
	for _, m in ipairs(c:GetChildren()) do
		if m ~= lp.Character and auraMobs[m.Name] and not m:GetAttribute("NotAttackable") then
			table.insert(list, m)
		end
	end
	strike(list, auraRange())
end
job("aura", fastDt, auraTick)
toggle(T.Combat, "Kill Aura", "Ataca os alvos selecionados no alcance. Precisa de arma corpo a corpo", function(s)
	setJob("aura", s)
	if not s then
		local t, u = heldMelee() or bestMeleeInInventory(), remote("UnequipItemHandle")
		if t and u then u:FireServer("FireAllClients", t) end
	end
end)
toggle(T.Combat, "Exigir arma na mão", "Desligado (padrão): equipa a melhor arma corpo a corpo do Inventory sozinho. Ligado: só ataca com arma na mão", function(s)
	requireHand = s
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

button(T.Player, "Modo Deus", "ATENÇÃO: baixa e executa código remoto de terceiros (ProBaconHub) sem revisão; só use se confiar", function()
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

-- ESP de vida das árvores pequenas (atributo Health, como no TREE-AURA).
do
	local tag = "TreeHP"
	local function trunk(t) return t:FindFirstChild("Trunk") or bpart(t) end
	local function clear()
		for _, t in ipairs(treesIn(smallTree, true)) do
			local p = trunk(t)
			local g = p and p:FindFirstChild(tag)
			if g then g:Destroy() end
		end
	end
	local function tick()
		local r = root()
		for _, t in ipairs(treesIn(smallTree)) do
			local p, hp = trunk(t), t:GetAttribute("Health")
			local g = p and p:FindFirstChild(tag)
			if p and hp and r and (p.Position - r.Position).Magnitude <= 400 then
				if not g then
					g = Instance.new("BillboardGui")
					g.Name, g.Size, g.StudsOffset, g.AlwaysOnTop = tag, UDim2.fromOffset(80, 24), Vector3.new(0, 3, 0), true
					local l = Instance.new("TextLabel")
					l.Name, l.Size, l.BackgroundTransparency, l.TextStrokeTransparency, l.TextSize = "L", UDim2.fromScale(1, 1), 1, 0, 14
					l.Parent = g
					g.Parent = p
				end
				local l = g:FindFirstChild("L")
				if l then
					l.Text = ("HP: %d"):format(hp)
					l.TextColor3 = hp > 5 and Color3.fromRGB(0, 255, 0) or hp > 2 and Color3.fromRGB(255, 170, 0) or Color3.fromRGB(255, 0, 0)
				end
			elseif g then
				g:Destroy()
			end
		end
	end
	table.insert(cleanups, function() on.treehp = false clear() end)
	toggle(T.ESP, "Vida das árvores pequenas", "Mostra o HP de cada Small Tree perto de você", function(s)
		on.treehp = s
		if s then loop("treehp", 0.5, tick) else clear() end
	end)
end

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
				tagModel(c, tag, col, true)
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
	for _, t in ipairs(treesIn(smallTree, true)) do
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
local lastRescue = {}
-- Só um resgate do Quantum por vez, porque cada um move o seu personagem.
local rescueBusy = false
local status = T.Quantum:Paragraph({ Title = "Status", Desc = "Desligado" })
local function setStatus(t) pcall(function() status:SetDesc(t) end) end

local qCollect, qGrind, qBio, qAlways = true, false, false, false

-- Nível do fogo: atributos FuelRemaining / FuelTarget do MainFire (é como o Voidware lê, em GetFireStatus).
-- Retorna fração 0..1, ou nil se o fogo ou os atributos não existirem.
local function fireLevel()
	local f = path(WS, "Map", "Campground", "MainFire")
	local rem, tgt = f and f:GetAttribute("FuelRemaining"), f and f:GetAttribute("FuelTarget")
	if type(rem) ~= "number" or type(tgt) ~= "number" or tgt <= 0 then return nil end
	return rem / tgt
end

local function feedFire(cf, force)
	local f, lvl = items(), fireLevel()
	if not f then return 0, "pasta Items não encontrada" end
	if not qAlways and lvl and lvl >= 0.7 then
		return 0, ("fogo em %d%% (acima de 70%%)"):format(math.floor(lvl * 100))
	end
	local n, left = 0, lvl and math.huge or 3
	for _, i in ipairs(f:GetChildren()) do
		if not running(force) or left <= 0 then break end
		if i:IsA("Model") and qSets.fuel[i.Name] and (i:GetPivot().Position - cf.Position).Magnitude > 6 then
			pull(i, cf) task.wait(0.2)
			n += 1
			left -= 1
			lvl = fireLevel()
			if not qAlways and lvl and lvl >= 1 then break end
		end
	end
	return n, lvl and ("fogo em %d%%"):format(math.floor(lvl * 100)) or "nível do fogo não lido"
end

-- Itens já entregues ao moedor (com Moer metal ligado) ou ao processador (com Biocombustível ligado)
-- não podem ser puxados de volta para o estoque pelo coletor.
local function nearWorkSpot(pos)
	if (qGrind or on.autogrind) and (pos - GRINDER.Position).Magnitude <= 10 then return true end
	if qBio or on.autobio then
		local bp = path(WS, "Structures", "Biofuel Processor", "Part")
		if bp and (pos - bp.Position).Magnitude <= 10 then return true end
	end
	return false
end

local collectCap = 25
local function collectAll(fire, force)
	local f = items()
	if not f then return 0 end
	local stash = stashCF(fire)
	local firePos, stashPos, n = fire.Position, stash.Position, 0
	local cap = turbo and math.max(200, collectCap) or collectCap
	for _, i in ipairs(f:GetChildren()) do
		if not (force or on.q) or n >= cap then break end
		if i:IsA("Model") and not chestNames[i.Name] then
			local pos = i:GetPivot().Position
			if (pos - firePos).Magnitude > 12 and (pos - stashPos).Magnitude > 10 and not nearWorkSpot(pos) then
				pull(i, stash * CFrame.new(math.random(-6, 6), 0, math.random(-6, 6))) task.wait(turbo and 0 or 0.2)
				n += 1
			end
		end
	end
	return n
end

-- Executa uma etapa com proteção de erro. Devolve os dois primeiros valores de fn (ou 0 em caso de erro).
local function step(name, fn)
	setStatus(name .. "...")
	local ok, a, b = pcall(fn)
	if not ok then
		setStatus("Erro em " .. name .. ": " .. tostring(a))
		warn("[Quantum] " .. name .. ": " .. tostring(a))
		task.wait(2)
		return 0, nil
	end
	return a or 0, b
end

-- ===== Crianças e saco (mesma sequência do Voidware: equipar o saco, teleportar, RequestBagStoreItem;
-- na fogueira, RequestBagDropItem por item). Missões não estão aqui.
local function sackItem()
	local inv = lp:FindFirstChild("Inventory")
	if not inv then return nil end
	for _, t in ipairs(inv:GetChildren()) do
		if string.find(t.Name, "Sack", 1, true) then return t end
	end
end

local function bagFolder() return lp:FindFirstChild("ItemBag") end
local function bagCount()
	local b = bagFolder()
	return b and #b:GetChildren() or 0
end

local function kidsInBag()
	local out, b = {}, bagFolder()
	if b then
		for _, it in ipairs(b:GetChildren()) do
			if string.find(it.Name, "Lost Child", 1, true) then table.insert(out, it) end
		end
	end
	return out
end

local function kidsOnMap()
	local out, c = {}, chars()
	if c then
		for _, n in ipairs(childNames) do
			local m = c:FindFirstChild(n)
			if m then table.insert(out, m) end
		end
	end
	return out
end

-- Saco cheio quando o atributo Capacity do saco é alcançado (como IsSackFull no Voidware).
local function sackFull(sack)
	local cap = sack and tonumber(sack:GetAttribute("Capacity"))
	return cap ~= nil and bagCount() >= cap
end

-- Equipa o saco, vai até a criança e a guarda. Confirma que ela entrou no ItemBag.
local function rescueKid(kid, sack)
	local r, p = root(), bpart(kid)
	if not (r and p and sack) then return false, "sem personagem, peça da criança ou saco" end
	local e = remote("EquipItemHandle")
	if e then e:FireServer("FireAllClients", sack) end
	task.wait(0.3)
	r.CFrame = p.CFrame + Vector3.new(0, 5, 0)
	task.wait(0.5)
	local st = remote("RequestBagStoreItem")
	if not st then return false, "remote RequestBagStoreItem não encontrado" end
	local ok, res = pcall(function() return st:InvokeServer(sack, kid) end)
	task.wait(0.6)
	if not ok then return false, tostring(res) end
	local b = bagFolder()
	local inside = (kid.Parent == b) or (b ~= nil and b:FindFirstChild(kid.Name) ~= nil)
	return inside, (not inside) and "a criança não entrou no saco" or nil
end

-- Vai até a fogueira (+15) e solta cada criança do saco. Devolve quantas foram soltas.
local function dropKids(fire, sack)
	local d, b = remote("RequestBagDropItem"), bagFolder()
	if not (d and b and sack and root()) then return 0 end
	root().CFrame = fire * CFrame.new(0, 15, 0)
	task.wait(0.4)
	local n = 0
	for _, it in ipairs(kidsInBag()) do
		local ok = pcall(function()
			local r = root()
			it:SetAttribute("LastOwner", lp.UserId)
			it:SetAttribute("LastDropTime", time())
			it:PivotTo(r.CFrame * CFrame.new(1, 0, -3))
			it.Parent = WS:FindFirstChild("Items") or WS
			d:FireServer(sack, it, bagCount() <= 1)
		end)
		if ok then n += 1 end
		task.wait(0.8)
	end
	return n
end

-- ===== Defesa noturna: lê do workspace os atributos que o jogo usa (State == "Night", CultistAttackDay, SecondsLeft).
-- Quando é noite e há ataque de cultistas no dia, garante o Kill Aura ligado.
local nightAuraOn = false
local function nightInfo()
	local st = workspace:GetAttribute("State")
	local secs = workspace:GetAttribute("SecondsLeft")
	return st, (type(secs) == "number" and secs or nil), workspace:GetAttribute("CultistAttackDay") == true
end
job("nightdef", 1, function()
	local st, _, attack = nightInfo()
	local defend = st == "Night" and attack
	if defend and not on.aura then
		on.aura = true
		nightAuraOn = true
		startJob("aura")
		note("Defesa noturna", "Ataque de cultistas esta noite: Kill Aura ligado")
	elseif not defend and nightAuraOn then
		nightAuraOn = false
		on.aura = false
	end
end)
T.Quantum:Toggle({ Title = "Defesa noturna (auto)", Desc = "Liga o Kill Aura sozinho quando é noite e há ataque de cultistas no dia", Value = true, Default = true, Callback = function(s) setJob("nightdef", s) end })

-- ===== Plantio de mudas: RequestPlantItem(muda, posição) em espiral ao redor de Map.Campground.alecCircle.
-- Raio inicial 130, passo de 2 graus, +10 de raio a cada volta, máximo raio inicial + 100 (valores do Voidware).
local qPlant = true
local plantIdx, plantRad = 0, 0
local function plantSome(maxN)
	if not qPlant then return 0, "plantio desligado" end
	local circle = path(WS, "Map", "Campground", "alecCircle")
	local rpi, f = remote("RequestPlantItem"), items()
	if not circle then return 0, "Map.Campground.alecCircle não encontrado" end
	if not (rpi and f) then return 0, "RequestPlantItem ou pasta Items não encontrados" end
	local center = circle:GetPivot().Position
	local r0 = 130
	local n = 0
	for _, s in ipairs(f:GetChildren()) do
		if n >= maxN or not on.q then break end
		if s.Name == "Sapling" and s:IsA("Model") and s.PrimaryPart then
			local rad = plantRad > 0 and plantRad or r0
			if rad > r0 + 100 then return n, "raio máximo de plantio atingido" end
			local a = plantIdx * math.rad(2)
			local pos = Vector3.new(center.X + rad * math.cos(a), center.Y, center.Z + rad * math.sin(a))
			plantIdx += 1
			if plantIdx * math.rad(2) >= 2 * math.pi then
				plantIdx = 0
				plantRad = rad + 10
			end
			pcall(function() rpi:InvokeServer(s, pos) end)
			n += 1
			task.wait(0.2)
		end
	end
	return n
end

local function quantumBody()
	-- Sem a fogueira, campfireCF() cairia no ponto (0, 11, 0) e o ciclo arrastaria tudo para lá. Então o ciclo para.
	if not path(WS, "Map", "Campground", "MainFire") then
		setStatus("Fogueira não encontrada (Map.Campground.MainFire): ciclo pulado")
		return
	end
	local fire = campfireCF()
	local top = fireTop(fire)
	local sack = sackItem()

	-- Crianças: uma por ciclo. Guarda no saco; leva à fogueira quando o saco enche ou não resta criança no mapa.
	local kidInfo = "sem saco no Inventory (criança não será resgatada)"
	if sack then
		local onMap, inBag = kidsOnMap(), #kidsInBag()
		kidInfo = ("crianças no mapa %d · no saco %d"):format(#onMap, inBag)
		if inBag > 0 and (sackFull(sack) or #onMap == 0) and not rescueBusy then
			local got = step("Levando crianças à fogueira", function() return dropKids(fire, sack) end)
			kidInfo = kidInfo .. " · soltou " .. got
		elseif #onMap > 0 and not rescueBusy and not sackFull(sack) then
			local kid = onMap[1]
			rescueBusy = true
			task.spawn(function()
				local ok, found, err = pcall(rescueKid, kid, sack)
				if not ok then warn("[Quantum] erro no resgate: " .. tostring(found))
				elseif not found then warn("[Quantum] resgate de " .. kid.Name .. " falhou: " .. tostring(err)) end
				rescueBusy = false
			end)
			kidInfo = kidInfo .. " · resgatando " .. kid.Name
		end
	end

	local nch = step("Abrindo baús", function()
		local f, r, n = items(), remote("RequestOpenItemChest"), 0
		if not (f and r) then return 0 end
		for _, v in ipairs(f:GetChildren()) do
			if not on.q then break end
			if chestNames[v.Name] then
				pcall(function() r:FireServer(v) end)
				n += 1
				task.wait(0.2)
			end
		end
		return n
	end)

	local nf, fInfo = step("Alimentando a fogueira", function() return feedFire(top) end)
	local nc = step("Cozinhando", function() return feed(qSets.raw, top) end)
	local ng, nb, nco = 0, 0, 0
	if qGrind then
		ng = step("Moendo sucata", function() return feed(qSets.metal, GRINDER) end)
	end
	if qBio then
		nb = step("Processador de biocombustível", function()
			local part = path(WS, "Structures", "Biofuel Processor", "Part")
			if not part then return 0 end
			return feed(qSets.bio, CFrame.new(part.Position + Vector3.new(0, 5, 0)))
		end)
	end
	local np, pInfo = step("Plantando mudas", function() return plantSome(10) end)
	if qCollect then
		nco = step("Coletando itens", function() return collectAll(fire) end)
	end

	local nSt, _, nAtk = nightInfo()
	setStatus(("%s · noite %s · ataque %s · baús %d · %s · alimentou %d · cozinhou %d · moeu %d · bio %d · plantou %d · coletou %d%s"):format(
		kidInfo, nSt == "Night" and "sim" or "não", nAtk and "sim" or "não", nch, fInfo or "fogo", nf, nc, ng, nb, np, nco, pInfo and (" · " .. pInfo) or ""))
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
		Callback = function(v) if uiArmed then qSets[key] = selSet(v) end end })
end
itemPicker("Itens de combustível da fogueira", "fuel")
itemPicker("Itens para cozinhar", "raw")
itemPicker("Itens do moedor (usado em Moer metal)", "metal")
itemPicker("Itens do biocombustível", "bio")

-- Automações avulsas: funcionam sem o Modo Quantum e usam os mesmos seletores de itens acima.
do
	local function hasFire() return path(WS, "Map", "Campground", "MainFire") ~= nil end
	job("autofire", 3, function() if hasFire() then feedFire(fireTop(), "autofire") end end)
	job("autocook", 3, function() if hasFire() then feed(qSets.raw, fireTop(), "autocook") end end)
	job("autogrind", 3, function() feed(qSets.metal, GRINDER, "autogrind") end)
	job("autobio", 3, function()
		local part = path(WS, "Structures", "Biofuel Processor", "Part")
		if part then feed(qSets.bio, CFrame.new(part.Position + Vector3.new(0, 5, 0)), "autobio") end
	end)
	toggle(T.Quantum, "Alimentar fogueira (auto)", "Combustível quando o fogo estiver abaixo de 70% (ou sempre, com 'Sempre alimentar')", function(s) setJob("autofire", s) end)
	toggle(T.Quantum, "Cozinhar (auto)", "Leva os itens crus escolhidos para a fogueira", function(s) setJob("autocook", s) end)
	toggle(T.Quantum, "Moedor (auto)", "Leva a sucata escolhida ao moedor", function(s) setJob("autogrind", s) end)
	toggle(T.Quantum, "Biocombustível (auto)", "Alimenta o processador de biocombustível", function(s) setJob("autobio", s) end)
end

-- Só as tarefas que o Quantum ligou sozinho são desligadas depois, então
-- Kill Aura / Tree Aura / Comer automático ligados à mão continuam ligados.
local qStarted = {}
local qAuto = { "aura", "trees", "eat" }
local function setQuantum(s)
	on.q = s
	if s then
		for _, k in ipairs(qAuto) do
			if not on[k] then on[k] = true qStarted[k] = true end
		end
		for _, k in ipairs({ "aura", "trees", "eat", "q" }) do startJob(k) end
	else
		for k in pairs(qStarted) do on[k] = false end
		qStarted = {}
		setStatus("Desligado")
	end
end
T.Quantum:Toggle({ Title = "Modo Quantum", Desc = "Resgate de crianças pelo saco, baús, fogueira, cozinhar, moer, plantar mudas, coletar, comer, kill aura e tree aura. Liga sozinho ao carregar", Value = true, Default = true, Callback = setQuantum })
T.Quantum:Toggle({ Title = "Plantar mudas", Desc = "Planta as mudas (Sapling) em espiral ao redor do alecCircle", Value = true, Default = true, Callback = function(s) qPlant = s end })

---------------------------------------------------------------- Diversos
button(T.Misc, "Voltar à posição anterior", "Volta para onde você estava antes do último teleporte", function()
	local r = root()
	if r and lastPos then r.CFrame = lastPos else note("Voltar", "Nenhum teleporte anterior") end
end)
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

local function unloadAll()
	for k in pairs(on) do on[k] = false end
	speedOn, jumpOn, turbo = false, false, false
	for _, f in ipairs(cleanups) do pcall(f) end
	for k in pairs(conns) do drop(k) end
	local h = hum()
	if h then h.WalkSpeed, h.JumpPower = 16, 50 end
	restoreLight()
	pcall(function() Window:Destroy() end)
	pcall(Loader.destroy)
	if genv.NineNinesUnload == unloadAll then genv.NineNinesUnload = nil end
end
genv.NineNinesUnload = unloadAll
button(T.Misc, "Descarregar", "Para tudo e fecha a janela", unloadAll)

pcall(function() Window:SelectTab(1) end)
pcall(function() T.Misc:Paragraph({ Title = "Verificação ao carregar", Desc = table.concat(Loader.report, "\n") }) end)
-- Modo Quantum liga sozinho depois das verificações.
setQuantum(true)
setJob("nightdef", true)
Loader.finish()
note("99 Nights", ("v17 carregado: %d ok, %d aviso(s), %d falha(s)"):format(Loader.counts.ok, Loader.counts.warn, Loader.counts.fail))
