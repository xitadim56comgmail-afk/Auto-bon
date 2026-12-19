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
	d:FireServer(i) task.wait(w)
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
		warnOnce("Aura", (hrp and "" or "no HumanoidRootPart; ") .. (tool and "" or "no supported weapon in Inventory; ") .. (dmg and "" or "ToolDamageObject remote missing"))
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
for _, d in ipairs({ { "Quantum", "zap" }, { "Main", "home" }, { "Bring", "package" }, { "Combat", "swords" }, { "ESP", "eye" }, { "Player", "user" }, { "Misc", "settings" } }) do
	T[d[1]] = Window:Tab({ Title = d[1], Icon = d[2] })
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
toggle(T.Main, "Auto Days", "Circles the map at height 100", function(s)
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
toggle(T.Main, "Auto Kill Bunny", "Follows and attacks Bunny", function(s)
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
button(T.Main, "Open All Chests", "Every chest in workspace.Items", function()
	local f, r = items(), remote("RequestOpenItemChest")
	if not (f and r) then return note("Chests", "Items folder or remote not found") end
	for _, v in ipairs(f:GetChildren()) do if chestNames[v.Name] then r:FireServer(v) end end
end)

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
	local dur = math.max(0.1, (r.Position - cf.Position).Magnitude / (turbo and 1500 or 500))
	local t = Tween:Create(r, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = cf })
	t:Play()
	local t0 = os.clock()
	while t.PlaybackState == Enum.PlaybackState.Playing and os.clock() - t0 < dur + 3 do task.wait(0.1) end
	return root() ~= nil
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
			pp.HoldDuration = 0
			pcall(function() pp:InputHoldBegin() end)
		else
			equip:FireServer("FireAllClients", sk)
			pcall(function() store:InvokeServer(sk, kid) end)
		end
		task.wait(0.7)
	end
	return inBag()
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
	tweenTo(p.CFrame + Vector3.new(0, 3, 0))
	task.wait(0.8)
	local sk = sack()
	local bagged = sk and bagKid(kid, name)
	rlog(name, "bagged:", bagged and true or false)
	if bagged then
		tweenTo(back)
		task.wait(1)
		dropKids(sk)
		return true
	end
	task.wait(15)
	tweenTo(back)
	return true
end
local function fetchChild(name)
	task.spawn(function() if not rescue(name) then note("Lost Child", name .. " not found") end end)
end
for _, n in ipairs({ "Lost Child", "Lost Child2", "Lost Child3", "Lost Child4" }) do
	button(T.Main, "Tween to " .. n, "Finds, bags and delivers to the campfire", function() fetchChild(n) end)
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
toggle(T.Main, "Auto Eat", "Eats when the hunger bar is below the slider value", bind("eat", 2, eatTick))
slider(T.Main, "Eat below (%)", 10, 100, 90, function(v) eatBelow = v / 100 end)

button(T.Main, "Cook Food", "Raw Morsel and Steak onto the campfire", function()
	local f = items()
	if not f then return end
	local cf = campfireCF() * CFrame.new(0, 8, 0)
	for _, i in ipairs(f:GetChildren()) do
		if i:IsA("Model") and (i.Name == "Morsel" or i.Name == "Steak") then pull(i, cf) end
	end
end)

---------------------------------------------------------------- Bring / ESP
local groups = {
	{ "Fuel", { "Log", "Coal", "Oil Barrel", "Fuel Canister", "Cultist", "Bear Corpse", "Alpha Wolf Corpse", "Wolf Corpse", "Crossbow Cultist" }, Color3.fromRGB(255, 215, 0) },
	{ "Metal", { "Bolt", "Sheet Metal", "UFO Junk", "UFO Component", "Broken Fan", "Broken Radio", "Broken Microwave", "Tyre", "Metal Chair", "Old Car Engine", "Cultist Experiment", "Washing Machine", "Cultist Prototype", "UFO Scrap" }, Color3.fromRGB(255, 80, 80) },
	{ "Food", { "Steak", "Morsel", "Carrot", "Berry", "Apple", "BBQ Ribs", "Candy Apple", "Cotton Candy", "Chili", "Lava Eel", "Candy Corn", "Stew", "Corn", "Pumpkin", "Casserole", "Berry Juice", "Ribs", "Cake", "Hearty Stew", "Shark", "Swordfish", "Eel", "Char", "Mackerel", "Salmon", "Clownfish" }, Color3.fromRGB(80, 255, 80) },
	{ "Ammo", { "Revolver Ammo", "Rifle Ammo", "Shotgun Ammo" }, Color3.fromRGB(80, 180, 255) },
	{ "Tools", { "Bandage", "Rifle", "Revolver", "Laser Cannon", "Ray Gun", "Laser Sword", "Katana", "Strong Flashlight", "Old Flashlight" }, Color3.fromRGB(200, 120, 255) },
}

local bring = {
	cats = {}, all = false, custom = {}, mobs = {}, dest = "Me", fixed = nil,
	range = 5000, batch = 20, interval = 0.25, nearest = true, temp = false, spread = true,
}

local cats = {}
for _, g in ipairs(groups) do cats[g[1]] = toSet(g[2]) end
for _, n in ipairs({ "Sapling", "Log", "Coal", "Steak", "Broken Microwave" }) do cats[n] = toSet({ n }) end
local extraCats = {
	Weapons = { "Laser Sword", "Raygun", "Ray Gun", "Laser Cannon", "Kunai", "Katana", "Spear" },
	Axes = { "Old Axe", "Good Axe", "Strong Axe" },
	Armor = { "Leather Body", "Iron Body", "Thorn Body" },
	Pelts = { "Alpha Wolf Pelt", "Bear Pelt", "Wolf Pelt", "Bunny Foot" },
	Meat = { "Steak", "Cooked Steak", "Cooked Morsel", "Morsel" },
	["Mini foods"] = { "Apple", "Berry", "Carrot" },
	Materials = { "Log", "Coal", "Fuel Canister", "UFO Junk", "UFO Component", "Bandage", "MedKit", "Old Car Engine", "Broken Fan", "Old Microwave", "Old Radio", "Sheet Metal" },
	["Misc tools"] = { "Good Sack", "Old Flashlight", "Old Radio", "Giant Sack", "Strong Flashlight", "Chainsaw" },
	Biofuel = { "Biofuel" },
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
	if d == "Grinder" then return CFrame.new(21, 16, -5) end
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

local bStatus = T.Bring:Paragraph({ Title = "Bring status", Desc = "Idle" })
local function bset(t) pcall(function() bStatus:SetDesc(t) end) end

local function bringTick()
	local hrp, dcf = root(), destCF()
	if not hrp then return end
	if not dcf then bset("No destination (set a fixed point first)") return end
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
	bset(("Moved %d of %d matching, destination: %s"):format(n, #list, bring.dest))
end

T.Bring:Dropdown({ Title = "Item categories", Values = catNames, Value = {}, Multi = true, AllowNone = true,
	Callback = function(v) bring.cats = toSet(type(v) == "table" and v or { v }) end })
T.Bring:Toggle({ Title = "Bring EVERYTHING", Desc = "Ignores categories: every loose item except chests", Value = false, Default = false,
	Callback = function(s) bring.all = s end })
pcall(function()
	T.Bring:Input({ Title = "Custom names", Desc = "Comma separated, partial match (example: diamond, gem)", Placeholder = "diamond, gem",
		Callback = function(t)
			bring.custom = {}
			for term in tostring(t):gmatch("[^,]+") do
				term = term:match("^%s*(.-)%s*$"):lower()
				if term ~= "" then table.insert(bring.custom, term) end
			end
		end })
end)
T.Bring:Dropdown({ Title = "Mobs to bring", Values = mobNames, Value = {}, Multi = true, AllowNone = true,
	Callback = function(v) bring.mobs = toSet(type(v) == "table" and v or { v }) end })
T.Bring:Dropdown({ Title = "Destination", Values = { "Me", "Fixed point", "Campfire", "Grinder", "Stash" }, Value = "Me",
	Callback = function(v) bring.dest = type(v) == "table" and v[1] or v end })
button(T.Bring, "Set fixed point here", "Saves your current position as the Fixed point destination", function()
	local r = root()
	if r then bring.fixed = r.CFrame * CFrame.new(0, 3, 0) note("Bring", "Fixed point saved") end
end)
slider(T.Bring, "Range from you (studs)", 50, 5000, 5000, function(v) bring.range = v end)
slider(T.Bring, "Items per tick", 1, 100, 20, function(v) bring.batch = v end)
slider(T.Bring, "Tick interval (ms)", 50, 1000, 250, function(v) bring.interval = v / 1000 end)
T.Bring:Toggle({ Title = "Nearest first", Value = true, Default = true, Callback = function(s) bring.nearest = s end })
T.Bring:Toggle({ Title = "Spread as pile", Desc = "Spaces items in a grid at the destination instead of stacking them", Value = true, Default = true, Callback = function(s) bring.spread = s end })
toggle(T.Bring, "Include TempStorage", "Also pulls from ReplicatedStorage.TempStorage", function(s) bring.temp = s end)
button(T.Bring, "Bring once", "One batch right now", function() task.spawn(bringTick) end)
toggle(T.Bring, "Bring (continuous)", "Keeps pulling every tick; with destination Me, items follow you", function(s)
	on.bring = s
	if s then loop("bring", 0, function() bringTick() task.wait(bring.interval) end) else bset("Idle") end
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
	toggle(T.ESP, name .. " ESP", "Highlight and name tag", function(s)
		clear()
		local f = items()
		if not (s and f) then return end
		for _, i in ipairs(f:GetChildren()) do add(i) end
		listen(tag, f.ChildAdded, function(i) task.wait(0.3) add(i) end)
	end)
end

for _, g in ipairs(groups) do espToggle(g[1], g[2], g[3]) end
espToggle("Loot", { "Revolver", "Oil Barrel", "Chainsaw", "Giant Sack", "Bunny Foot", "MedKit", "Alien Chest", "Berry", "Bolt", "Broken Fan", "Carrot", "Coal", "Coin Stack", "Hologram Emitter", "Item Chest", "Laser Fence Blueprint", "Log", "Old Flashlight", "Old Radio", "Sheet Metal", "Bandage", "Rifle" }, Color3.fromRGB(255, 255, 255))

---------------------------------------------------------------- Combat
local auraDist, treeDist = 70, 100
local treeNames = toSet({ "Small Tree", "TreeBig1", "TreeBig2" })

slider(T.Combat, "Kill Aura Distance", 20, 500, 70, function(v) auraDist = v end)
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
toggle(T.Combat, "Kill Aura", "Hits every mob in range, unequips the weapon when turned off", function(s)
	auraBind(s)
	if not s then
		local t, u = weapon(), remote("UnequipItemHandle")
		if t and u then u:FireServer("FireAllClients", t) end
	end
end)

slider(T.Combat, "Tree Aura Distance", 20, 100, 100, function(v) treeDist = v end)
local function treeTick()
	local list = {}
	for _, f in ipairs(mapFolders()) do
		for _, t in ipairs(f:GetChildren()) do if t:IsA("Model") and treeNames[t.Name] then table.insert(list, t) end end
	end
	strike(list, treeDist)
end
toggle(T.Combat, "Tree Aura", "Chops trees in range", bind("trees", 0.1, treeTick))

local hostile, held = toSet({ "Wolf", "Alpha Wolf", "Bear" }), {}
local function releaseHeld()
	for p, a in pairs(held) do if p.Parent then p.Anchored = a end end
	held = {}
end
table.insert(cleanups, function() drop("anti") releaseHeld() end)
toggle(T.Combat, "Anti-Wolf", "Locks wolves and bears 10 studs above you", function(s)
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
slider(T.Player, "WalkSpeed", 20, 1200, 70, function(v) speed = v end)
toggle(T.Player, "Speed", "Applies the slider value", function(s)
	speedOn = s
	if not s then local h = hum() if h then h.WalkSpeed = 16 end end
end)
conns.speed = Run.Heartbeat:Connect(function()
	local h = hum()
	if speedOn and h and h.WalkSpeed ~= speed then h.WalkSpeed = speed end
end)

button(T.Player, "God Mode", "Third-party script from the Nexon hub, untested", function()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/ProBaconHub/DATABASE/refs/heads/main/99%20Nights%20in%20the%20Forest/Infinite%20Health.lua"))()
end)

local lightBackup
local function restoreLight()
	if lightBackup then
		Light.Ambient, Light.ColorShift_Bottom, Light.ColorShift_Top, Light.Brightness, Light.ClockTime, Light.FogEnd = table.unpack(lightBackup)
	end
end
toggle(T.Player, "Full Bright", "", function(s)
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
slider(T.Player, "JumpPower", 50, 700, 100, function(v) jumpPower = v end)
toggle(T.Player, "Jump", "Applies the JumpPower slider", function(s)
	jumpOn = s
	if not s then local h = hum() if h then h.JumpPower = 50 end end
end)
conns.jump = Run.Heartbeat:Connect(function()
	local h = hum()
	if jumpOn and h then h.UseJumpPower = true h.JumpPower = jumpPower end
end)

toggle(T.Player, "Infinite Jump", "", function(s)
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
slider(T.Player, "Fly speed", 20, 500, 80, function(v) flySpeed = v end)
toggle(T.Player, "Fly", "PC only: WASD, Space up, LeftShift down", function(s)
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

toggle(T.Player, "Instant interact", "Sets every ProximityPrompt hold time to 0", function(s)
	drop("prompt")
	if not s then return end
	for _, d in ipairs(WS:GetDescendants()) do if d:IsA("ProximityPrompt") then d.HoldDuration = 0 end end
	listen("prompt", WS.DescendantAdded, function(d) if d:IsA("ProximityPrompt") then d.HoldDuration = 0 end end)
end)

toggle(T.Player, "No Fog", "", function(s)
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
	toggle(T.ESP, title, "Highlight and name", function(s)
		on[flag] = s
		if s then loop(flag, 1.5, function() for _, m in ipairs(listFn()) do tagModel(m, tag, col) end end) else clear() end
	end)
end

liveEsp("Mob ESP", "mobs", Color3.fromRGB(255, 120, 0), function()
	local out, c = {}, chars()
	if c then
		for _, m in ipairs(c:GetChildren()) do
			if m:IsA("Model") and m ~= lp.Character and not Players:GetPlayerFromCharacter(m) then table.insert(out, m) end
		end
	end
	return out
end)

liveEsp("Player ESP", "players", Color3.fromRGB(255, 255, 255), function()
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
	toggle(T.ESP, "FOV circle", "", function(s) fov.Visible = s end)
	slider(T.ESP, "FOV radius", 20, 500, 100, function(v) fovR = v end)
end

---------------------------------------------------------------- Extras: Main
local swPara = T.Main:Paragraph({ Title = "Stronghold timer", Desc = "N/A" })
on.sw = true
loop("sw", 1, function()
	local l = path(WS, "Map", "Landmarks", "Stronghold", "Functional", "Sign", "SurfaceGui", "Frame", "Body")
	pcall(function() swPara:SetDesc(tostring(l and l.ContentText or "N/A")) end)
end)

button(T.Main, "Teleport to Stronghold", "Uses DoorRight.Model child #5, fragile", function()
	local m = path(WS, "Map", "Landmarks", "Stronghold", "Functional", "EntryDoors", "DoorRight", "Model")
	local d, r = m and m:GetChildren()[5], root()
	if d and d:IsA("BasePart") and r then r.CFrame = d.CFrame + Vector3.new(0, 5, 0) else note("Stronghold", "Door part not found") end
end)

button(T.Main, "Teleport to Diamond Chest", "", function()
	local f = items()
	local mesh = f and path(f, "Stronghold Diamond Chest", "ChestLid", "Meshes/diamondchest_Cube.002")
	local r = root()
	if mesh and mesh:IsA("BasePart") and r then r.CFrame = mesh.CFrame + Vector3.new(0, 5, 0) else note("Diamond Chest", "Chest mesh not found") end
end)

local safe = {}
local function clearSafe() for _, p in ipairs(safe) do p:Destroy() end safe = {} end
table.insert(cleanups, clearSafe)
toggle(T.Main, "Safe Zone platform", "3x3 floor of 2048-stud tiles at height 100", function(s)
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
button(T.Main, "Teleport to Safe Zone", "", function() local r = root() if r then r.CFrame = CFrame.new(0, 110, 0) end end)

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
toggle(T.Main, "Bring small trees", "Moves every Small Tree in front of you, restores them when turned off", function(s)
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
local status = T.Quantum:Paragraph({ Title = "Status", Desc = "Off" })
local function setStatus(t) pcall(function() status:SetDesc(t) end) end

local function feed(set, cf)
	local f = items()
	if not f then return end
	for _, i in ipairs(f:GetChildren()) do
		if not on.q then return end
		if i:IsA("Model") and set[i.Name] and (i:GetPivot().Position - cf.Position).Magnitude > 6 then pull(i, cf) task.wait(turbo and 0 or 0.2) end
	end
end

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
		if i:IsA("Model") and qSets.fuel[i.Name] then
			pull(i, cf) task.wait(0.2)
			left -= 1
			lvl = fireLevel()
			if not qAlways and lvl and lvl >= 1 then return end
		end
	end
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

local function step(name, fn)
	setStatus(name)
	local ok, err = pcall(fn)
	if not ok then
		setStatus("Error in " .. name .. ": " .. tostring(err))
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
	if not weapon() then table.insert(miss, "weapon in Inventory (Old Axe, Good Axe, Strong Axe, Chainsaw or Spear)") end
	if not path(WS, "Map", "Campground", "MainFire") then table.insert(miss, "Map.Campground.MainFire") end
	if #miss > 0 then
		local msg = "Missing: " .. table.concat(miss, ", ")
		setStatus(msg)
		warn("[Quantum] " .. msg)
		note("Quantum", msg)
	end
end

local function quantumCycle()
	local fire = campfireCF()
	local top = fire * CFrame.new(0, 8, 0)
	if os.clock() - lastChest > 30 then
		step("Opening chests", function()
			local f, r = items(), remote("RequestOpenItemChest")
			if f and r then for _, v in ipairs(f:GetChildren()) do if chestNames[v.Name] then r:FireServer(v) end end end
			lastChest = os.clock()
		end)
	end
	step("Rescuing children", function()
		for _, n in ipairs(childNames) do
			if not on.q then return end
			if os.clock() - (lastRescue[n] or -999) > 120 and rescue(n, fire * CFrame.new(0, 5, 0)) then lastRescue[n] = os.clock() end
		end
	end)
	step("Feeding campfire", function() feedFire(top) end)
	step("Cooking", function() feed(qSets.raw, top) end)
	if qGrind then step("Grinding scrap", function() feed(qSets.metal, CFrame.new(21, 16, -5)) end) end
	if qBio then
		step("Biofuel processor", function()
			local part = path(WS, "Structures", "Biofuel Processor", "Part")
			if part then feed(qSets.bio, CFrame.new(part.Position + Vector3.new(0, 5, 0))) end
		end)
	end
	if qCollect then step("Collecting items", function() collectAll(fire) end) end
	setStatus("Idle, aura and auto eat running")
end

local function startLoops()
	local dt = turbo and 0.03 or 0.1
	loop("aura", dt, auraTick)
	loop("trees", dt, treeTick)
	loop("eat", 2, eatTick)
	loop("q", turbo and 0.5 or 3, quantumCycle)
end

T.Quantum:Toggle({ Title = "Overdrive", Desc = "Map-wide aura range, parallel hits, instant pulls, 200 items per cycle, faster tweens", Value = false, Default = false, Callback = function(s)
	turbo = s
	auraDist, treeDist = s and 5000 or 70, s and 5000 or 100
	if on.q then startLoops() end
end })

T.Quantum:Toggle({ Title = "Collect everything", Desc = "Gathers every loose item (wood, metal, diamonds, food, tools) into a stash 20 studs from the campfire", Value = true, Default = true, Callback = function(s) qCollect = s end })
T.Quantum:Toggle({ Title = "Always feed campfire", Desc = "Feeds fuel every cycle, ignoring the fire level (burns your wood)", Value = false, Default = false, Callback = function(s) qAlways = s end })
T.Quantum:Toggle({ Title = "Biofuel processor", Desc = "Feeds carrots, meat and logs to Structures.Biofuel Processor", Value = false, Default = false, Callback = function(s) qBio = s end })
T.Quantum:Toggle({ Title = "Grind metal", Desc = "Sends scrap to the grinder instead of keeping it", Value = false, Default = false, Callback = function(s) qGrind = s end })

toggle(T.Quantum, "Quantum Mode", "Chests, child rescue, campfire, cooking, collecting, eat, kill aura and tree aura", function(s)
	on.q = s
	for _, k in ipairs({ "aura", "trees", "eat" }) do on[k] = s end
	if s then
		preflight()
		startLoops()
	else
		setStatus("Off")
	end
end)

---------------------------------------------------------------- Misc
local function tp(cf) local r = root() if r then r.CFrame = cf end end
button(T.Misc, "Teleport to Campfire", "", function() tp(campfireCF() + Vector3.new(0, 5, 0)) end)
button(T.Misc, "Teleport to Camp Site", "", function() tp(CFrame.new(0, 8, 0)) end)

toggle(T.Misc, "Anti AFK", "", function(s)
	drop("afk")
	if s then listen("afk", lp.Idled, function() VU:CaptureController() VU:ClickButton2(Vector2.new()) end) end
end)

local itemTpNames = { "Revolver", "MedKit", "Alien Chest", "Berry", "Bolt", "Broken Fan", "Carrot", "Coal", "Coin Stack", "Hologram Emitter", "Item Chest", "Laser Fence Blueprint", "Log", "Old Flashlight", "Old Radio", "Sheet Metal", "Bandage", "Rifle" }
T.Misc:Dropdown({ Title = "Teleport to nearest item", Values = itemTpNames, Value = itemTpNames[1], Callback = function(v)
	local name, f, r = type(v) == "table" and v[1] or v, items(), root()
	if not (f and r) then return end
	local best, bd
	for _, i in ipairs(f:GetChildren()) do
		if i.Name == name and i:IsA("Model") then
			local d = (i:GetPivot().Position - r.Position).Magnitude
			if not bd or d < bd then best, bd = i, d end
		end
	end
	if best then r.CFrame = best:GetPivot() + Vector3.new(0, 5, 0) else note("Teleport", name .. " not found") end
end })

button(T.Misc, "FPS Boost", "Shadows off, lowest quality, particles off", function()
	Light.GlobalShadows = false
	pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
	for _, d in ipairs(WS:GetDescendants()) do
		if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Smoke") or d:IsA("Sparkles") then d.Enabled = false end
	end
end)

button(T.Misc, "Rejoin", "", function() TPS:Teleport(game.PlaceId, lp) end)

button(T.Misc, "Server Hop", "Public servers of this PlaceId, may fail inside a private match", function()
	local ok, data = pcall(function()
		return HttpS:JSONDecode(game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"))
	end)
	if ok and data and data.data then
		for _, sv in ipairs(data.data) do
			if sv.id ~= game.JobId and sv.playing < sv.maxPlayers then TPS:TeleportToPlaceInstance(game.PlaceId, sv.id, lp) return end
		end
	end
	note("Server Hop", "No server found")
end)

button(T.Misc, "Infinite Yield", "Third-party", function()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source"))()
end)
button(T.Misc, "Emote GUI", "Third-party", function()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/dimension-sources/random-scripts-i-found/refs/heads/main/r6%20animations"))()
end)
button(T.Misc, "Turtle Spy", "Third-party, logs remotes", function()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/Turtle-Brand/Turtle-Spy/main/source.lua", true))()
end)

button(T.Misc, "Unload", "Stops everything and closes the window", function()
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
note("99 Nights", "Loaded")
