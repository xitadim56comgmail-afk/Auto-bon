-- AutoBones v28_fixed_v5 (base v27 + 6 correções + funções do KAKAH). Salve como AutoBones_v28_fixed_v5.lua no workspace do executor (o Hop usa esse nome para recarregar).
-- === 00 Serviços e constantes
local Players=game:GetService("Players")
local RunService=game:GetService("RunService")
local VirtualUser=game:GetService("VirtualUser")
local UserInputService=game:GetService("UserInputService")
local Lighting=game:GetService("Lighting")
local Stats=game:GetService("Stats")
local TeleportService=game:GetService("TeleportService")
local HttpService=game:GetService("HttpService")
local RS=game:GetService("ReplicatedStorage")
local LP=Players.LocalPlayer
local WINDUI_URL="https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua"
local SEA_PLACE={[2753915549]=1,[4442272183]=2,[7449423635]=3}
local CFG={HOVER=7,SPEED=250,RANGE=5000,REACH=15,ATTACK_DELAY=0.15,FAST_DELAY=0.1,HIT_RADIUS=30,MAX_HITS=15,AREA_RADIUS=60,HIT_LIST=true,CAPTURED_TOKEN="4138a7ff",NO_DAMAGE_TIMEOUT=3,SKIP_AFTER=15,SKIP_TIME=60,BRING_RADIUS=100,BRING_STAYED=8,NPC_REACH=10,QUEST_RETRY=3,QUEST_TRIES=3,QUEST_MISSING_WAIT=10,QUEST_FAIL_WAIT=60,ENEMY_CACHE=0.1,USE_CAPTURED_TOKEN=false,KILLAURA_INTERVAL=0.5}
local CATEGORIES={"Melee","Sword","Blox Fruit","Gun"}
local MOBS={["Reborn Skeleton"]=true,["Demonic Soul"]=true,["Living Zombie"]=true,["Posessed Mummy"]=true}
local KNOWN={} for name in pairs(MOBS)do KNOWN[name]=true end
if _G.AutoBonesStop then pcall(_G.AutoBonesStop)end
if _G.AutoRaidStop then pcall(_G.AutoRaidStop)end

-- === 01 Estado e cache
local state={alive=true,on=false,fast=true,category=1,target=nil,spot=nil,mission=false,travel=nil,lastAccept=-math.huge,bring=false,bringMax=6,bringInfo="",killAura=false,safeHp=30,antiAfk=true,fpsBoost=false,raid=false,raidBuy=false,raidStart=false,island=1,bought=false,lastStart=-math.huge}
local connections,noclipped={},{}
local held,window,openButton,statusParagraph,lastStatus,rollParagraph,seaParagraph,raidParagraph,sessionParagraph
local enemyCache={at=-math.huge,list={}}
local env=getgenv()
local learned=env.AutoBonesLearned or{cooldown=0.4,maxCombo=3,token=nil}
env.AutoBonesLearned=learned
local quest=env.AutoBonesQuest or{name="HauntedQuest2",index=1,npc="Haunted Castle Quest Giver 2",mob="Demonic Soul"}
env.AutoBonesQuest=quest
local commF,talkToNpc,net,registerAttack,registerHit
local warnedToken=false

-- === 02 Helpers
local function mobName(m)return m.Name:match("^(.-)%s*%[")or m.Name end
local function enemies()
	local now=os.clock()
	if now-enemyCache.at>CFG.ENEMY_CACHE then
		local folder=workspace:FindFirstChild("Enemies")
		enemyCache.list=folder and folder:GetChildren()or{}
		enemyCache.at=now
	end
	return enemyCache.list
end
local function mobOptions()
	for _,m in ipairs(enemies())do KNOWN[mobName(m)]=true end
	local list={} for name in pairs(KNOWN)do table.insert(list,name)end
	table.sort(list) return list
end
local function selectedMobs()
	local list,map={},{}
	for name in pairs(MOBS)do table.insert(list,name) map[name]=true end
	return list,map
end
local function applySelection(choices)
	table.clear(MOBS)
	for key,value in pairs(choices)do
		if type(key)=="string" and value then MOBS[key]=true
		elseif type(value)=="string" then MOBS[value]=true end
	end
end
local function windowAlive()return window~=nil and not window.Destroyed end
local function status(text)
	text=text..(state.note or "")
	if statusParagraph and windowAlive()and text~=lastStatus then lastStatus=text statusParagraph:SetDesc(text)end
end
local function body()
	local c=LP.Character
	local h=c and c:FindFirstChildOfClass("Humanoid")
	local r=c and c:FindFirstChild("HumanoidRootPart")
	if h and r and h.Health>0 then return c,h,r end
end

local NO_TOKEN="fast SEM TOKEN — clique 1x manual para o hook aprender"
local function lowHp(key,percent,root,height)
	if state[key]and(state.safeHp==0 or percent>=math.min(state.safeHp+30,95))then state[key]=nil
	elseif not state[key]and percent<state.safeHp then state[key]=root.Position+Vector3.new(0,height,0)end
	return state[key]
end

-- === 03 Funções do KAKAH (autocontidas; fonte: KAKAH_MENU CheckRace/CheckMoon/CheckItem/CheckTool/CheckMaterialCount/GetPing/KillAura)
local MOON={full="http://www.roblox.com/asset/?id=9709149431",nextNight="http://www.roblox.com/asset/?id=9709149052"}
local function getPing()
	local ok,v=pcall(function()return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()end)
	return ok and type(v)=="number" and v or nil
end
local function moonTextureId()
	local sky
	if SEA_PLACE[game.PlaceId]==3 then sky=Lighting:FindFirstChild("Sky")or Lighting:FindFirstChild("FantasySky")
	else sky=Lighting:FindFirstChild("FantasySky")or Lighting:FindFirstChild("Sky")end
	local ok,id=pcall(function()return sky and sky.MoonTextureId end)
	return ok and id or nil
end
local function checkMoon()
	local id=moonTextureId()
	if not id then return "indisponível"end
	if id==MOON.full then return "Full Moon"end
	if id==MOON.nextNight then return "Next Night"end
	return "Bad Moon"
end
local function checkTool(name)
	local c,b=LP.Character,LP:FindFirstChildOfClass("Backpack")
	return(c and c:FindFirstChild(name))or(b and b:FindFirstChild(name))or nil
end
local function inventory()
	if not commF then return nil end
	local ok,inv=pcall(function()return commF:InvokeServer("getInventory")end)
	return ok and type(inv)=="table" and inv or nil
end
local function checkItem(name)
	for _,v in pairs(inventory()or{})do if type(v)=="table" and v.Name==name then return v end end
end
local function checkMaterialCount(name)
	local v=checkItem(name)
	return v and tonumber(v.Count)or 0
end
local function checkRace()
	local data=LP:FindFirstChild("Data")
	local race=data and data:FindFirstChild("Race")
	if not race then return "?"end
	local char=LP.Character
	if char and char:FindFirstChild("RaceTransformed")then return race.Value.." V4"end
	if not commF then return race.Value.." (CommF_ indisponível)"end
	local function ask(npc)local ok,r=pcall(function()return commF:InvokeServer(npc,"1")end)return ok and r or nil end
	if ask("Wenlocktoad")==-2 then return race.Value.." V3"end
	if ask("Alchemist")==-2 then return race.Value.." V2"end
	return race.Value.." V1"
end
local function killAura()
	pcall(sethiddenproperty,LP,"SimulationRadius",math.huge)
	for _,m in ipairs(enemies())do
		local hu=m:FindFirstChildOfClass("Humanoid")
		if hu and hu.Health>0 then pcall(function()hu.Health=0 end)end
	end
end

-- === 04 Hooks (RE/RegisterHit, RE/RegisterAttack, CommF_, OnTalkToNPC)
local canHook=hookmetamethod and getnamecallmethod and checkcaller
if canHook and not(env.AutoBonesHooked or env.AutoBonesHooked2)then
	local old
	local function handler(self,...)
		local method=getnamecallmethod()
		if(method=="FireServer" or method=="InvokeServer")and not checkcaller()and typeof(self)=="Instance" then
			local name=self.Name
			if name=="RE/RegisterHit" then
				local token=select(4,...)
				if type(token)=="string" then learned.token=token end
			elseif name=="RE/RegisterAttack" then
				local cooldown,count=...
				if type(cooldown)=="number" then learned.cooldown=cooldown end
				if type(count)=="number" and count>learned.maxCombo then learned.maxCombo=count end
			elseif name=="CommF_" then
				local action,qname,qindex=...
				if action=="StartQuest" and type(qname)=="string" and type(qindex)=="number" then
					if qname~=quest.name or qindex~=quest.index then quest.mob=nil end
					quest.name,quest.index=qname,qindex
				end
			elseif name=="OnTalkToNPC" then
				local npc=...
				if typeof(npc)=="Instance" and npc.Name:find("Quest Giver")then quest.npc=npc.Name end
			end
		end
		if setnamecallmethod then setnamecallmethod(method)end
		return old(self,...)
	end
	old=hookmetamethod(game,"__namecall",newcclosure and newcclosure(handler)or handler)
	env.AutoBonesHooked2=true
end

-- === 05 Remotes (CommF_ e OnTalkToNPC com retry de 60s; Net/RE/RegisterAttack e RegisterHit)
local remotes
for _=1,60 do remotes=RS:FindFirstChild("Remotes") if remotes then break end task.wait(1)end
if remotes then
	commF=remotes:FindFirstChild("CommF_")or remotes:WaitForChild("CommF_",30)
	talkToNpc=remotes:FindFirstChild("OnTalkToNPC")or remotes:WaitForChild("OnTalkToNPC",30)
end
local modules=RS:WaitForChild("Modules",5)
net=modules and modules:WaitForChild("Net",5)
registerAttack=net and net:WaitForChild("RE/RegisterAttack",5)
registerHit=net and net:WaitForChild("RE/RegisterHit",5)

-- === 06 Target / Arma / HitParts
local function mobRoot(m)
	if not(m and m:IsDescendantOf(workspace))then return nil end
	local hr=m:FindFirstChild("HumanoidRootPart")
	local hu=m:FindFirstChildOfClass("Humanoid")
	if hr and hu and hu.Health>0 then return hr end
end
local skipped=setmetatable({},{__mode="k"})
local function findTarget(origin)
	local best,bestD=nil,CFG.RANGE
	local spare,spareD=nil,CFG.RANGE
	for _,m in ipairs(enemies())do
		local hr=MOBS[mobName(m)] and mobRoot(m)
		if hr then
			local d=(hr.Position-origin).Magnitude
			if os.clock()<(skipped[m]or 0)then
				if d<spareD then spare,spareD=m,d end
			elseif d<bestD then best,bestD=m,d end
		end
	end
	return best or spare
end
local function weapon(char,hum)
	local wanted=CATEGORIES[state.category]
	local backpack=LP:FindFirstChildOfClass("Backpack")
	for _,holder in ipairs({char,backpack or char})do
		for _,tool in ipairs(holder:GetChildren())do
			if tool:IsA("Tool")and tool.ToolTip==wanted then
				if tool.Parent~=char then hum:EquipTool(tool)end
				return tool
			end
		end
	end
	return char:FindFirstChildOfClass("Tool")
end
local function hitParts(origin)
	local parts={}
	local function add(m)
		local hr=mobRoot(m)
		if not hr or #parts>=CFG.MAX_HITS or(hr.Position-origin).Magnitude>CFG.AREA_RADIUS then return end
		local head=m:FindFirstChild("Head")
		if head then table.insert(parts,head)end
	end
	add(state.target)
	for _,m in ipairs(enemies())do
		if m~=state.target and(state.raid or MOBS[mobName(m)])then add(m)end
	end
	return parts
end

-- === 07 Fast attack (sem gate de route(); aviso de token)
local combo=0
local watch={mob=nil,hp=0,since=0}
local function currentToken()return learned.token or(CFG.USE_CAPTURED_TOKEN and CFG.CAPTURED_TOKEN)or nil end
local function fastReady()return state.fast and registerAttack and registerHit and currentToken()~=nil end
local function tokenMissing()
	if state.fast and registerAttack and registerHit and currentToken()==nil then
		if not warnedToken then warnedToken=true warn("[AutoBones] "..NO_TOKEN)end
		return true
	end
	return false
end
local function fastAttack(origin)
	local parts=hitParts(origin)
	if #parts==0 then return end
	combo=combo%learned.maxCombo+1
	registerAttack:FireServer(learned.cooldown,combo)
	local token=currentToken()
	if not token then tokenMissing()return end
	local others={}
	for i,part in ipairs(parts)do
		if state.attacked then state.attacked[part.Parent]=true end
		if not CFG.HIT_LIST then registerHit:FireServer(part,{},nil,token)
		elseif i>1 then table.insert(others,{part.Parent,part})end
	end
	if CFG.HIT_LIST then registerHit:FireServer(parts[1],others,nil,token)end
	state.hits=#parts
end

-- === 08 Bring
local pulled,frozen,loose={},{},{}
local function unfreezeMobs()
	for hu,old in pairs(frozen)do if hu.Parent then hu.WalkSpeed,hu.JumpPower=old[1],old[2]end end
	for part in pairs(loose)do if part.Parent then part.CanCollide=true end end
	table.clear(frozen) table.clear(loose) table.clear(pulled)
end
local scanAt=setmetatable({},{__mode="k"})
local function holdMob(m)
	local hu=m:FindFirstChildOfClass("Humanoid")
	if not frozen[hu]then frozen[hu]={hu.WalkSpeed,hu.JumpPower}end
	hu.WalkSpeed,hu.JumpPower=0,0
	if os.clock()-(scanAt[m]or 0)<0.5 then return end
	scanAt[m]=os.clock()
	for _,part in ipairs(m:GetDescendants())do
		if part:IsA("BasePart")and part.CanCollide then loose[part]=true part.CanCollide=false end
	end
end
local function bringMobs()
	local anchor=mobRoot(state.target)
	if not anchor then return 0,0,0 end
	local moved,stayed,unowned=0,0,0
	for _,m in ipairs(enemies())do
		if moved>=state.bringMax then break end
		local hr=m~=state.target and MOBS[mobName(m)] and mobRoot(m)
		if hr then
			local dist=(hr.Position-anchor.Position).Magnitude
			if dist<=CFG.BRING_RADIUS then
				if pulled[m] and dist<=CFG.BRING_STAYED then stayed=stayed+1 end
				if isnetworkowner and not isnetworkowner(hr)then unowned=unowned+1 end
				holdMob(m)
				hr.CFrame=anchor.CFrame
				hr.AssemblyLinearVelocity=Vector3.zero
				pulled[m]=true
				moved=moved+1
			end
		end
	end
	return moved,stayed,unowned
end
local function stepBring()
	local ok,moved,stayed,unowned=pcall(bringMobs)
	if ok then state.bringInfo=string.format(" | bring %d, ficaram %d, sem posse %d",moved,stayed,unowned)
	else state.bringInfo=" | bring ERRO: "..tostring(moved)end
end
local function updateBring()
	state.pulling=state.bring
	if not state.bring then state.bringInfo=""end
end
local function release()
	for part in pairs(noclipped)do if part.Parent then part.CanCollide=true end end
	table.clear(noclipped)
	unfreezeMobs()
	state.pulling=false
	if held and held.Parent then held.PlatformStand=false end
	held=nil
end

-- === 09 Quest
local function questTitle()
	local node=LP:FindFirstChild("PlayerGui")
	for _,name in ipairs({"HUDRoot","Root","HUD","CoreSafeArea","QuestWindow","Title_1"})do node=node and node:FindFirstChild(name)end
	local current=node
	while current and not current:IsA("PlayerGui")do
		if current:IsA("GuiObject")and not current.Visible then return nil end
		if current:IsA("ScreenGui")and not current.Enabled then return nil end
		current=current.Parent
	end
	if not node or not(node:IsA("TextLabel")or node:IsA("TextButton"))or node.Text=="" then return nil end
	local done,total=node.Text:match("%((%d+)/(%d+)%)")
	if done and tonumber(done)>=tonumber(total)then return nil end
	return node.Text
end
local function npcModel()
	for _,root in ipairs({workspace,RS})do
		local folder=root:FindFirstChild("NPCs")
		local npc=folder and folder:FindFirstChild(quest.npc)
		if npc then return npc end
	end
end
local function takeQuest(root)
	local active=state.mission and questTitle()
	if not state.mission or active then state.note=nil end
	if not state.mission or os.clock()<(state.skipUntil or 0)or active then state.tries=0 state.travel=nil return false end
	local npc=npcModel()
	if not(npc and commF)then
		state.travel=nil
		state.skipUntil=os.clock()+CFG.QUEST_MISSING_WAIT
		state.note=" | missão: "..(npc and "CommF_ não encontrado" or "NPC não encontrado")
		return false
	end
	state.target=nil
	state.travel=npc:GetPivot().Position
	local dist=(state.travel-root.Position).Magnitude
	if dist>CFG.NPC_REACH then
		status(string.format("indo ao NPC: %d studs",math.floor(dist)))
	elseif os.clock()-state.lastAccept>=CFG.QUEST_RETRY then
		state.lastAccept=os.clock()
		state.tries=(state.tries or 0)+1
		if state.tries>CFG.QUEST_TRIES then
			state.skipUntil,state.tries,state.travel=os.clock()+CFG.QUEST_FAIL_WAIT,0,nil
			state.note=" | missão não aceita, tento de novo em "..CFG.QUEST_FAIL_WAIT.."s"
			return false
		end
		if talkToNpc then talkToNpc:FireServer(npc)end
		local result=commF:InvokeServer("StartQuest",quest.name,quest.index)
		if not state.on then return true end
		status("pediu "..quest.name.." "..quest.index..", resposta: "..tostring(result))
	end
	return true
end

-- === 10 Gacha / Boat / Raid
local GACHA={npc="Blox Fruit Gacha",box="ZiolesGacha",remote="RF/GachaNetworkRF"}
local gachaRF=net and net:WaitForChild(GACHA.remote,5)
local ROLL={auto=false,minutes=10,last=-math.huge,busy=false}
local function rollStatus(text)if rollParagraph and windowAlive()then rollParagraph:SetDesc(text)end end
local function describe(v)
	if type(v)~="table" then return tostring(v)end
	local parts={}
	for k,item in pairs(v)do
		if #parts>=8 then break end
		table.insert(parts,tostring(k).."="..tostring(item))
	end
	return "{"..table.concat(parts,", ").."}"
end
local function beli()
	local data=LP:FindFirstChild("Data")
	local value=data and data:FindFirstChild("Beli")
	return value and value.Value
end
local function doRoll()
	if ROLL.busy then return end
	ROLL.last=os.clock()
	if not gachaRF then rollStatus("remote da rolagem não encontrado")return end
	ROLL.busy=true
	local ok,err=pcall(function()
		local before=beli()
		for _,root in ipairs({workspace,RS})do
			local folder=root:FindFirstChild("NPCs")
			local npc=folder and folder:FindFirstChild(GACHA.npc)
			if npc and talkToNpc then talkToNpc:FireServer(npc)break end
		end
		local check=gachaRF:InvokeServer({SpokeNPC=GACHA.npc,Context="Check",BoxName=GACHA.box})
		local bought=gachaRF:InvokeServer({Context="Purchase",BoxName=GACHA.box})
		rollStatus(string.format("check: %s\ncompra: %s\nBeli: %s -> %s",describe(check),describe(bought),tostring(before),tostring(beli())))
	end)
	ROLL.busy=false
	if not ok then rollStatus("ERRO: "..tostring(err))end
end
local BOAT={name="Lantern",dealer="Boat Dealer"}
local myBoat
local function seaStatus(text)if seaParagraph and windowAlive()then seaParagraph:SetDesc(text)end end
local function boatsNamed()
	local list={}
	local folder=workspace:FindFirstChild("Boats")
	for _,b in ipairs(folder and folder:GetChildren()or{})do if b.Name==BOAT.name then list[b]=true end end
	return list
end
local function findDealer(origin)
	local best,bestD=nil,math.huge
	for _,root in ipairs({workspace,RS})do
		local folder=root:FindFirstChild("NPCs")
		for _,npc in ipairs(folder and folder:GetChildren()or{})do
			if npc.Name==BOAT.dealer then
				local d=(npc:GetPivot().Position-origin).Magnitude
				if d<bestD then best,bestD=npc,d end
			end
		end
	end
	return best,bestD
end
local buying=false
local function buyBoat()
	local _,_,root=body()
	if buying or not root then return end
	if not commF then seaStatus("remote CommF_ não encontrado")return end
	buying=true
	local ok,err=pcall(function()
		local before=boatsNamed()
		local dealer,dist=findDealer(root.Position)
		commF:InvokeServer("GetUnlockables","BoatDealer")
		if dealer and talkToNpc then talkToNpc:FireServer(dealer)end
		local result=commF:InvokeServer("BuyBoat",BOAT.name)
		task.wait(1)
		myBoat=nil
		for boat in pairs(boatsNamed())do if not before[boat]then myBoat=boat end end
		seaStatus(string.format("resposta: %s | barco novo: %s | vendedor a %s studs",tostring(result),myBoat and "sim" or "não",dealer and math.floor(dist)or "?"))
	end)
	buying=false
	if not ok then seaStatus("ERRO: "..tostring(err))end
end
local RAID={CHIP="Flame",RADIUS=3000,ENEMY_RANGE=1500,HOVER=20,CLEAR_WAIT=4,START_RETRY=30,TIMER_TEXTS={"Tempo Restante"}}
RAID.timerMatch=function(text)
	for _,t in ipairs(RAID.TIMER_TEXTS)do if string.find(text,t,1,true)then return true end end
	return false
end
local function raidStatus(text)if raidParagraph and windowAlive()then raidParagraph:SetDesc(text)end end
local function islands(origin)
	local list,nearest={},math.huge
	local map=workspace:FindFirstChild("Map")
	local raid=map and map:FindFirstChild("RaidMap")
	for _,m in ipairs(raid and raid:GetChildren()or{})do
		local n=tonumber(string.match(m.Name,"^RaidIsland(%d+)$"))
		local pos=n and(m:IsA("Model")and m:GetBoundingBox().Position or m:IsA("BasePart")and m.Position)or nil
		if pos then
			local d=(pos-origin).Magnitude
			if d<RAID.RADIUS*2 then list[n]=pos nearest=math.min(nearest,d)end
		end
	end
	return list,nearest
end
local timerLabel,lastScan=nil,-math.huge
local function showsTimer(o)
	if not(o and o.Parent and RAID.timerMatch(o.Text))then return false end
	while o and not o:IsA("PlayerGui")do
		if o:IsA("GuiObject")and not o.Visible then return false end
		if o:IsA("ScreenGui")and not o.Enabled then return false end
		o=o.Parent
	end
	return true
end
local function raidTimer()
	if showsTimer(timerLabel)then return true end
	if os.clock()-lastScan<2 then return false end
	lastScan=os.clock()
	local pg=LP:FindFirstChild("PlayerGui")
	for _,d in ipairs(pg and pg:GetDescendants()or{})do
		if d:IsA("TextLabel")and showsTimer(d)then timerLabel=d return true end
	end
	return false
end
local function clip(text,file)
	if setclipboard and pcall(setclipboard,text)then return "copiado"end
	if writefile and pcall(writefile,file,text)then return "sem setclipboard; salvo em "..file end
	return "executor sem setclipboard/writefile"
end
local function diagnose()
	local _,_,root=body()
	if not root then return "sem personagem"end
	local origin=root.Position
	local out={"eu "..tostring(origin),"timer "..tostring(raidTimer())}
	local function dump(title,folder)
		table.insert(out,"== "..title..(folder and "" or " (não existe)"))
		for i,m in ipairs(folder and folder:GetChildren()or{})do
			if i>60 then break end
			local ok,pos=pcall(function()if m:IsA("Model")then return m:GetBoundingBox().Position end return m.Position end)
			table.insert(out,m.Name.." ["..m.ClassName.."] "..(ok and pos and string.format("dist=%d",math.floor((pos-origin).Magnitude))or "-"))
		end
	end
	local map=workspace:FindFirstChild("Map")
	local world=workspace:FindFirstChild("_WorldOrigin")
	dump("Map.RaidMap",map and map:FindFirstChild("RaidMap"))
	dump("_WorldOrigin.Locations",world and world:FindFirstChild("Locations"))
	dump("Enemies",workspace:FindFirstChild("Enemies"))
	local report=string.sub(table.concat(out,"\n"),1,15000)
	return "diagnóstico: "..clip(report,"AutoRaidDiag.txt")
end
local function startButton(origin)
	local cached=state.startBtn
	if cached and cached:IsDescendantOf(workspace)and cached.Parent and cached.Parent:IsA("BasePart")and(cached.Parent.Position-origin).Magnitude<=RAID.RADIUS then return cached end
	local best,bestD=nil,RAID.RADIUS
	for _,d in ipairs(workspace:GetDescendants())do
		if d:IsA("ClickDetector")and string.find(string.lower(d:GetFullName()),"raid",1,true)and d.Parent and d.Parent:IsA("BasePart")then
			local dist=(d.Parent.Position-origin).Magnitude
			if dist<bestD then best,bestD=d,dist end
		end
	end
	state.startBtn=best
	return best
end
local function lobby(root)
	state.island,state.clearSince,state.raidGoal,state.raidLook,state.raidRetreat,state.target=1,nil,nil,nil,nil,nil
	release()
	if not(state.raidBuy or state.raidStart)then return "fora da raid"end
	if os.clock()-state.lastStart<RAID.START_RETRY then return nil end
	state.lastStart=os.clock()
	local message="fora da raid"
	if state.raidBuy and not state.bought then
		if not commF then return "CommF_ não encontrado"end
		local result=commF:InvokeServer("RaidsNpc","Select",RAID.CHIP)
		state.bought=true
		message="chip pedido ("..RAID.CHIP.."): "..tostring(result)
		task.wait(1)
	end
	if state.raidStart and state.raid then
		local button=startButton(root.Position)
		if not button then return message.."\nbotão da raid não achado; vá até o Castelo do Mar"end
		if not fireclickdetector then return "AVISO: executor sem fireclickdetector (clique no botão da raid manualmente)"end
		fireclickdetector(button)
		message=message.."\ncliquei em "..button:GetFullName()
	end
	return message
end
local function raidTick()
	local char,hum,root=body()
	if not char then state.target,state.raidGoal=nil,nil release() return "esperando o personagem"end
	local list,nearest=islands(root.Position)
	if nearest>RAID.RADIUS and not raidTimer()then return lobby(root)end
	state.bought,state.lastStart=false,os.clock()
	local percent=hum.Health/math.max(hum.MaxHealth,1)*100
	if lowHp("raidRetreat",percent,root,150)then
		state.raidGoal,state.raidLook=state.raidRetreat,nil
		return string.format("vida %d%%, esperando no alto",math.floor(percent))
	end
	local first,best,count=nil,RAID.ENEMY_RANGE,0
	for _,m in ipairs(enemies())do
		local hr=mobRoot(m)
		if hr then
			local d=(hr.Position-root.Position).Magnitude
			if d<=RAID.ENEMY_RANGE then count=count+1 if d<=best then first,best=m,d end end
		end
	end
	state.target=first
	if first then
		local hr=mobRoot(first)
		state.clearSince=nil
		for n,pos in pairs(list)do if(pos-hr.Position).Magnitude<500 then state.island=n end end
		state.raidGoal,state.raidLook=hr.Position+Vector3.new(0,RAID.HOVER,0),hr
		if(state.raidGoal-root.Position).Magnitude>CFG.HIT_RADIUS then return "indo ao mob: "..first.Name end
		local tool=weapon(char,hum)
		if not tool then return "sem arma: "..CATEGORIES[state.category]end
		if fastReady()then fastAttack(root.Position)
		else
			tokenMissing()
			tool:Activate()
			VirtualUser:CaptureController()
			VirtualUser:ClickButton1(Vector2.new(0,0))
		end
		return string.format("ilha %d | %d mobs | %s HP %d",state.island,count,first.Name,math.floor(first:FindFirstChildOfClass("Humanoid").Health))
	end
	state.raidLook=nil
	state.clearSince=state.clearSince or os.clock()
	if os.clock()-state.clearSince>RAID.CLEAR_WAIT and list[state.island+1]then state.island,state.clearSince=state.island+1,nil end
	local pos=list[state.island]
	state.raidGoal=pos and pos+Vector3.new(0,60,0)or root.Position
	return pos and "ilha "..state.island.." sem mobs, esperando" or "na raid, sem mobs; ilhas não localizadas (toque em Diagnóstico)"
end
local function setRaid(on)
	state.raid=on
	state.target,state.travel,state.retreat,state.raidGoal,state.raidLook,state.raidRetreat=nil,nil,nil,nil,nil,nil
	state.lastStart=-math.huge
	if not on then
		if not state.on then release()end
		raidStatus("parado")
	end
end
local function goalPosition()
	if state.raid then return state.raidGoal,state.raidLook end
	if state.retreat then return state.retreat,nil end
	if state.travel then return state.travel,nil end
	local hr=mobRoot(state.target)
	if hr then return hr.Position+Vector3.new(0,CFG.HOVER,0),hr end
	return state.spot or state.lastSpot,nil
end

-- === 11 Heartbeat / Stepped (noclip, movimento, bring)
table.insert(connections,RunService.Stepped:Connect(function()
	local char=body()
	if not((state.on or state.raid)and held and char)then return end
	local nc=state.ncCache
	if not nc or nc.char~=char or os.clock()-nc.at>1 then
		nc={char=char,at=os.clock(),parts={}}
		state.ncCache=nc
		for _,part in ipairs(char:GetDescendants())do if part:IsA("BasePart")then table.insert(nc.parts,part)end end
	end
	for _,part in ipairs(nc.parts)do
		if part.Parent and part.CanCollide then noclipped[part]=true part.CanCollide=false end
	end
end))
table.insert(connections,RunService.Heartbeat:Connect(function(dt)
	if not(state.on or state.raid)then return end
	if not state.pulling and next(frozen)then unfreezeMobs()end
	local _,hum,root=body()
	if hum and hum.SeatPart then
		hum.PlatformStand=false hum.Sit=false hum.Jump=true
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
		return
	end
	if root and not state.raid and not state.travel and not mobRoot(state.target)then state.target=findTarget(root.Position)end
	local goal,mob=goalPosition()
	if not(hum and goal)then release()return end
	held=hum
	hum.PlatformStand=true
	if state.pulling and state.bring and state.on and not(state.raid or state.retreat or state.travel)then stepBring()end
	local delta=goal-root.Position
	local step=CFG.SPEED*dt
	local pos=delta.Magnitude<=step and goal or root.Position+delta.Unit*step
	root.AssemblyLinearVelocity=Vector3.zero
	if mob and(mob.Position-pos).Magnitude>0.1 then root.CFrame=CFrame.lookAt(pos,mob.Position)
	else root.CFrame=CFrame.new(pos)*root.CFrame.Rotation end
end))

-- === 12 KillAura loop
task.spawn(function()
	while state.alive do
		if state.killAura then pcall(killAura)end
		task.wait(CFG.KILLAURA_INTERVAL)
	end
end)

-- === 13 Hop
local HOP={on=false,kind="enemy",target="",startFarm=true,settle=8,hops=0,visited={},seen={},looping=false,queued=false,FILE="AutoBones_v28_fixed_v5.lua",STATE_FILE="AutoBones_hop.json",CHECK_WINDOW=10,PAGES=3,MIN_FREE=2,VISITED_MAX=150,RETRY_WAIT=15,boss=""}
HOP.tp,HOP.http=TeleportService,HttpService
HOP.SEA_PLACE=SEA_PLACE
HOP.BOSSES={
{sea=2,label="Legendary Sword Dealer (NPC)",scan=true,names={"Legendary Sword Dealer"}},
{sea=1,label="Gorilla King",names={"Gorilla King"}},{sea=1,label="Bobby",names={"Bobby"}},{sea=1,label="The Saw",names={"The Saw"}},
{sea=1,label="Yeti",names={"Yeti"}},{sea=1,label="Mob Leader",names={"Mob Leader"}},{sea=1,label="Vice Admiral",names={"Vice Admiral"}},
{sea=1,label="Saber Expert",names={"Saber Expert"}},{sea=1,label="Warden",names={"Warden"}},{sea=1,label="Chief Warden",names={"Chief Warden"}},
{sea=1,label="Swan",names={"Swan"}},{sea=1,label="Magma Admiral",names={"Magma Admiral"}},{sea=1,label="Fishman Lord",names={"Fishman Lord"}},
{sea=1,label="Wysper",names={"Wysper"}},{sea=1,label="Thunder God",names={"Thunder God"}},{sea=1,label="Cyborg",names={"Cyborg"}},
{sea=1,label="Ice Admiral",names={"Ice Admiral"}},
{sea=2,label="Diamond",names={"Diamond"}},{sea=2,label="Jeremy",names={"Jeremy","Jermy"}},{sea=2,label="Fajita",names={"Fajita"}},
{sea=2,label="Orbitus",names={"Orbitus"}},{sea=2,label="Don Swan",names={"Don Swan"}},{sea=2,label="Smoke Admiral",names={"Smoke Admiral"}},
{sea=2,label="Awakened Ice Admiral",names={"Awakened Ice Admiral"}},{sea=2,label="Tide Keeper",names={"Tide Keeper"}},
{sea=2,label="rip_indra",names={"rip_indra","rip indra"}},
{sea=3,label="Stone",names={"Stone"}},{sea=3,label="Island Empress",names={"Island Empress"}},{sea=3,label="Hydra Leader",names={"Hydra Leader"}},
{sea=3,label="Kilo Admiral",names={"Kilo Admiral"}},{sea=3,label="Captain Elephant",names={"Captain Elephant"}},
{sea=3,label="Beautiful Pirate",names={"Beautiful Pirate"}},{sea=3,label="Longma",names={"Longma"}},
{sea=3,label="Cursed Skeleton Boss",names={"Cursed Skeleton Boss","Cursed Skeleton"}},{sea=3,label="Cake Queen",names={"Cake Queen","Caked Queen"}},
}
function HOP.sea()return HOP.SEA_PLACE[game.PlaceId]end
function HOP.bossLabels()
	local sea,out=HOP.sea(),{}
	for _,b in ipairs(HOP.BOSSES)do
		if b.sea==0 or sea==b.sea then table.insert(out,b.label)
		elseif not sea then table.insert(out,b.label.." ("..b.sea.."o mar)")end
	end
	return out
end
function HOP.bossByLabel(label)
	for _,b in ipairs(HOP.BOSSES)do
		if label==b.label or(b.sea~=0 and label==b.label.." ("..b.sea.."o mar)")then return b end
	end
end
function HOP.bossOption()
	local b=HOP.bossByLabel(HOP.boss)
	if not b then return nil end
	if b.sea==0 or HOP.sea()then return b.label end
	return b.label.." ("..b.sea.."o mar)"
end
function HOP.seaText()
	local s=HOP.sea()
	return s and("mar detectado: "..s)or "mar NAO reconhecido (PlaceId "..tostring(game.PlaceId).."); mostrando todos"
end
function HOP.status(text)
	if HOP.paragraph and windowAlive()then HOP.paragraph:SetDesc(string.format("%s\nhops: %d",text,HOP.hops))end
end
function HOP.mark(id)
	if not id or HOP.seen[id]then return end
	HOP.seen[id]=true
	table.insert(HOP.visited,id)
	while #HOP.visited>HOP.VISITED_MAX do HOP.seen[table.remove(HOP.visited,1)]=nil end
end
function HOP.save()
	local payload={on=HOP.on,kind=HOP.kind,target=HOP.target,boss=HOP.boss,startFarm=HOP.startFarm,settle=HOP.settle,hops=HOP.hops,visited=HOP.visited}
	env.AutoBonesHopState=payload
	if writefile then pcall(function()writefile(HOP.STATE_FILE,HOP.http:JSONEncode(payload))end)end
end
function HOP.off()
	HOP.on=false
	HOP.save()
	if HOP.toggle then pcall(function()HOP.toggle:Set(false)end)end
end
function HOP.init()
	local data
	if readfile and isfile and isfile(HOP.STATE_FILE)then
		local ok,res=pcall(function()return HOP.http:JSONDecode(readfile(HOP.STATE_FILE))end)
		if ok and type(res)=="table" then data=res end
	elseif env.AutoBonesHopState then data=env.AutoBonesHopState end
	if data then
		HOP.on=data.on==true
		if data.kind=="enemy" or data.kind=="workspace" then HOP.kind=data.kind end
		if type(data.target)=="string" then HOP.target=data.target end
		if type(data.boss)=="string" and HOP.bossByLabel(data.boss)then HOP.boss=data.boss end
		if type(data.startFarm)=="boolean" then HOP.startFarm=data.startFarm end
		HOP.settle=math.clamp(tonumber(data.settle)or HOP.settle,3,30)
		HOP.hops=tonumber(data.hops)or 0
		for _,id in ipairs(type(data.visited)=="table" and data.visited or{})do
			if type(id)=="string" and not HOP.seen[id]then HOP.seen[id]=true table.insert(HOP.visited,id)end
		end
	end
	HOP.mark(game.JobId)
	HOP.save()
end
function HOP.present()
	local boss=HOP.bossByLabel(HOP.boss)
	local name=string.match(HOP.target or "","^%s*(.-)%s*$")
	if not boss and name=="" then return nil,"alvo não definido (aba Hop > Boss ou Nome do alvo)"end
	local needle=string.lower(name)
	local scanMode=false
	if boss and boss.scan then needle=string.lower(boss.names[1]) scanMode=true boss=nil end
	local exact={}
	if boss then for _,n in ipairs(boss.names)do exact[string.lower(n)]=true end end
	if not scanMode and(boss or HOP.kind=="enemy")then
		for _,m in ipairs(enemies())do
			local hit
			if boss then hit=exact[string.lower(mobName(m))]
			else hit=string.find(string.lower(m.Name),needle,1,true)end
			if hit and m:IsDescendantOf(workspace)then
				local hu=m:FindFirstChildOfClass("Humanoid")
				if hu and hu.Health>0 then return true,m:GetFullName()end
			end
		end
		return false,"não está em workspace.Enemies"
	end
	local count=0
	for _,d in ipairs(workspace:GetDescendants())do
		count=count+1
		if count%3000==0 then task.wait() if not state.alive then return false,"parado"end end
		if string.find(string.lower(d.Name),needle,1,true)then return true,d:GetFullName()end
	end
	return false,"não encontrado em workspace"
end
function HOP.checkWindow()
	local deadline=os.clock()+HOP.CHECK_WINDOW
	local present,info
	repeat
		present,info=HOP.present()
		if present~=false then return present,info end
		task.wait(1)
	until os.clock()>=deadline or not state.alive
	return present,info
end
function HOP.get(url)
	local req=(syn and syn.request)or http_request or request or(http and http.request)
	if req then
		local ok,res=pcall(req,{Url=url,Method="GET"})
		if not ok then return nil,tostring(res)end
		if res and res.StatusCode==200 then return res.Body end
		return nil,"HTTP "..tostring(res and res.StatusCode)
	end
	local ok,b=pcall(game.HttpGet,game,url)
	if ok then return b end
	return nil,tostring(b)
end
function HOP.candidates()
	local out,cursor,lastErr={},nil,nil
	for _=1,HOP.PAGES do
		local url="https://games.roblox.com/v1/games/"..tostring(game.PlaceId).."/servers/Public?sortOrder=Asc&excludeFullGames=true&limit=100"
		if cursor then url=url.."&cursor="..cursor end
		local b,err
		for attempt=1,3 do
			b,err=HOP.get(url)
			if b then break end
			HOP.status("lista de servidores: "..tostring(err).." (tentativa "..attempt..")")
			task.wait(4*attempt)
			if not state.alive then return out end
		end
		if not b then return out,err end
		local ok,data=pcall(function()return HOP.http:JSONDecode(b)end)
		if not ok or type(data)~="table" or type(data.data)~="table" then return out,"resposta inválida"end
		for _,sv in ipairs(data.data)do
			if type(sv.id)=="string" and sv.id~=game.JobId and not HOP.seen[sv.id]and type(sv.playing)=="number" and type(sv.maxPlayers)=="number" and sv.playing<=sv.maxPlayers-HOP.MIN_FREE then table.insert(out,sv)end
		end
		cursor=data.nextPageCursor
		if not cursor then break end
	end
	return out,lastErr
end
function HOP.queue()
	if HOP.queued or not queue_on_teleport then return end
	local code=string.format('local ok,e=pcall(function()loadstring(readfile(%q))()end) if not ok then warn("[AutoBones] reload: "..tostring(e))end',HOP.FILE)
	HOP.queued=pcall(queue_on_teleport,code)
end
function HOP.go(pick)
	HOP.mark(pick.id)
	HOP.save()
	if not queue_on_teleport then HOP.status("AVISO: executor sem queue_on_teleport; o script não volta sozinho")task.wait(2)end
	HOP.queue()
	HOP.status(string.format("indo para %s (%d/%d jogadores)",string.sub(pick.id,1,8),pick.playing,pick.maxPlayers))
	local ok,e=pcall(HOP.tp.TeleportToPlaceInstance,HOP.tp,game.PlaceId,pick.id,LP)
	if not ok then HOP.status("teleporte falhou: "..tostring(e))end
end
function HOP.hopOnce()
	HOP.status("buscando servidores...")
	local list,err=HOP.candidates()
	if not state.alive or not HOP.on then return end
	if #list==0 then
		if #HOP.visited>1 then HOP.visited,HOP.seen={},{} HOP.mark(game.JobId) HOP.save()end
		HOP.status("sem candidatos ("..tostring(err or "lista vazia").."); tentando de novo")
		return
	end
	HOP.hops=HOP.hops+1
	HOP.go(list[math.random(1,#list)])
end
function HOP.hopLowest()
	HOP.status("buscando servidor com menos jogadores...")
	local list,err=HOP.candidates()
	if #list==0 then HOP.status("sem candidatos ("..tostring(err or "lista vazia")..")")return end
	table.sort(list,function(a,b)return a.playing<b.playing end)
	HOP.go(list[1])
end
function HOP.found(info)
	HOP.off()
	HOP.status("ENCONTRADO: "..tostring(info)..(HOP.startFarm and " | ligando Auto Bones" or ""))
	if HOP.startFarm then
		state.on=true
		if HOP.farmToggle then pcall(function()HOP.farmToggle:Set(true)end)end
	end
end
function HOP.loop()
	if HOP.looping then return end
	HOP.looping=true
	while state.alive and HOP.on do
		HOP.status("checando este servidor...")
		local present,info=HOP.checkWindow()
		if not state.alive or not HOP.on then break end
		if present==nil then
			HOP.off()
			HOP.status("BLOQUEADO: "..tostring(info))
			break
		end
		if present then HOP.found(info)break end
		HOP.hopOnce()
		for _=1,HOP.RETRY_WAIT do
			if not state.alive or not HOP.on then break end
			task.wait(1)
		end
	end
	HOP.looping=false
end
function HOP.setOn(v)
	v=v and true or false
	if v==HOP.on then return end
	HOP.on=v
	HOP.save()
	if v then task.spawn(HOP.loop)else HOP.status("parado")end
end
function HOP.checkNow()
	local present,info=HOP.present()
	if present==nil then HOP.status("BLOQUEADO: "..tostring(info))
	else HOP.status((present and "TEM: " or "não tem: ")..tostring(info))end
end
function HOP.clearVisited()
	HOP.visited,HOP.seen={},{}
	HOP.mark(game.JobId)
	HOP.save()
	HOP.status("visitados esquecidos")
end
function HOP.resume()
	if not HOP.on then HOP.status("parado")return end
	task.spawn(function()
		if not game:IsLoaded()then game.Loaded:Wait()end
		local waited=0
		while state.alive and not LP.Character and waited<20 do task.wait(1)waited=waited+1 end
		for i=HOP.settle,1,-1 do
			if not state.alive or not HOP.on then return end
			HOP.status("aguardando carregar: "..i.."s")
			task.wait(1)
		end
		HOP.loop()
	end)
end
table.insert(connections,HOP.tp.TeleportInitFailed:Connect(function(player,result,message)
	if player==LP then HOP.status("teleporte recusado: "..tostring(result).." "..tostring(message))end
end))

-- === 14 Config / Sessão / FPS / Anti-AFK
local CONFIG_FILE="AutoBones_config.json"
local SAVED_CFG={SPEED={50,350},HOVER={3,20},RANGE={500,10000},BRING_RADIUS={20,300},AREA_RADIUS={20,150},MAX_HITS={1,30},FAST_DELAY={0.05,0.3},REACH={5,30}}
local SAVED_STATE={fast="boolean",mission="boolean",bring="boolean",bringMax="number",category="number",safeHp="number",antiAfk="boolean"}
local function saveConfig()
	if not writefile then return false,"executor sem writefile"end
	local data={cfg={},state={}}
	for k in pairs(SAVED_CFG)do data.cfg[k]=CFG[k]end
	for k in pairs(SAVED_STATE)do data.state[k]=state[k]end
	data.mobs=(selectedMobs())
	if state.spot then data.spot={state.spot.X,state.spot.Y,state.spot.Z}end
	return pcall(function()writefile(CONFIG_FILE,HttpService:JSONEncode(data))end)
end
local function loadConfig()
	if not(readfile and isfile)then return end
	pcall(function()
		if not isfile(CONFIG_FILE)then return end
		local data=HttpService:JSONDecode(readfile(CONFIG_FILE))
		for k,limit in pairs(SAVED_CFG)do
			local v=data.cfg and data.cfg[k]
			if type(v)=="number" then CFG[k]=math.clamp(v,limit[1],limit[2])end
		end
		for k,kind in pairs(SAVED_STATE)do
			local v=data.state and data.state[k]
			if type(v)==kind then state[k]=v end
		end
		if type(data.mobs)=="table" and #data.mobs>0 then
			applySelection(data.mobs)
			for name in pairs(MOBS)do KNOWN[name]=true end
		end
		local p=data.spot
		if type(p)=="table" and type(p[1])=="number" and type(p[2])=="number" and type(p[3])=="number" then state.spot=Vector3.new(p[1],p[2],p[3])end
		state.category=math.clamp(math.floor(state.category),1,#CATEGORIES)
		state.bringMax=math.clamp(state.bringMax,1,10)
		state.safeHp=math.clamp(state.safeHp,0,80)
	end)
end
loadConfig()
HOP.init()
local session={kills=0,seconds=0,last=os.clock(),attacked={}}
state.attacked=session.attacked
local function updateSession()
	local now=os.clock()
	if state.on or state.raid then session.seconds=session.seconds+(now-session.last)end
	session.last=now
	for m in pairs(session.attacked)do
		local hu=m:FindFirstChildOfClass("Humanoid")
		if hu and hu.Health<=0 then session.kills=session.kills+1 end
		if not hu or hu.Health<=0 or not m.Parent then session.attacked[m]=nil end
	end
	if sessionParagraph and windowAlive()then
		local minutes=session.seconds/60
		sessionParagraph:SetDesc(string.format("abatidos (aprox.): %d\ntempo: %d min | %d por hora",session.kills,math.floor(minutes),minutes>=1 and math.floor(session.kills*60/minutes)or 0))
	end
end
local fpsSaved
local function dimEffect(d)
	if fpsSaved and(d:IsA("ParticleEmitter")or d:IsA("Trail")or d:IsA("Smoke")or d:IsA("Fire")or d:IsA("Sparkles"))and d.Enabled then
		d.Enabled=false
		fpsSaved.effects[d]=true
		d.Destroying:Once(function()if fpsSaved then fpsSaved.effects[d]=nil end end)
	end
end
local function setFpsBoost(on)
	state.fpsBoost=on
	if on and not fpsSaved then
		fpsSaved={shadows=Lighting.GlobalShadows,effects={}}
		Lighting.GlobalShadows=false
		for _,d in ipairs(workspace:GetDescendants())do dimEffect(d)end
		fpsSaved.added=workspace.DescendantAdded:Connect(dimEffect)
	elseif not on and fpsSaved then
		Lighting.GlobalShadows=fpsSaved.shadows
		fpsSaved.added:Disconnect()
		for d in pairs(fpsSaved.effects)do if d.Parent then d.Enabled=true end end
		fpsSaved=nil
	end
end
table.insert(connections,LP.Idled:Connect(function()
	if not state.antiAfk then return end
	VirtualUser:CaptureController()
	VirtualUser:ClickButton2(Vector2.new(0,0))
end))

-- === 15 Tick (farm principal)
local function tick()
	state.pulling=false
	local char,hum,root=body()
	if not char then state.target,state.retreat=nil,nil release() status("esperando o personagem") return end
	local percent=hum.Health/math.max(hum.MaxHealth,1)*100
	if lowHp("retreat",percent,root,200)then
		watch.mob=nil
		status(string.format("vida baixa (%d%%), esperando no alto",math.floor(percent)))
		return
	end
	if takeQuest(root)then return end
	if not mobRoot(state.target)then state.target=findTarget(root.Position)end
	local goal,mob=goalPosition()
	if mob then state.lastSpot=goal end
	if not mob then
		watch.mob=nil
		status(goal and "esperando respawn no ponto salvo" or "nenhum mob carregado; salve um ponto")
		return
	end
	local dist=(goal-root.Position).Magnitude
	if dist>CFG.REACH then
		watch.mob=nil
		status(string.format("voando: %d studs",math.floor(dist)))
		return
	end
	local tool=weapon(char,hum)
	if not tool then status("sem arma: "..CATEGORIES[state.category])return end
	updateBring()
	if fastReady()then
		fastAttack(root.Position)
		session.attacked[state.target]=true
		local thu=state.target:FindFirstChildOfClass("Humanoid")
		if not thu then return end
		local hp=thu.Health
		if watch.mob~=state.target or hp<watch.hp then watch.mob,watch.hp,watch.since=state.target,hp,os.clock()end
		local source=learned.token and "token do jogo" or "token da captura"
		if os.clock()-watch.since>CFG.SKIP_AFTER then
			skipped[state.target]=os.clock()+CFG.SKIP_TIME
			state.target,watch.mob=nil,nil
			status("mob sem dano, trocando")
		elseif os.clock()-watch.since>CFG.NO_DAMAGE_TIMEOUT then
			status("SEM DANO ("..source.."). Desligue o Fast e bata 1 vez"..state.bringInfo)
		else
			status(string.format("fast (%s) HP %d | golpe em %d",source,hp,state.hits or 0)..state.bringInfo)
		end
		return
	end
	watch.mob=nil
	session.attacked[state.target]=true
	tool:Activate()
	VirtualUser:CaptureController()
	VirtualUser:ClickButton1(Vector2.new(0,0))
	if tokenMissing()then status(NO_TOKEN..state.bringInfo)
	elseif state.fast then status("remotes não encontrados; usando clique"..state.bringInfo)
	else status("clique: "..state.target.Name..state.bringInfo)end
end

-- === 16 Stop (_G.AutoBonesStop)
local function stop()
	if not state.alive then return end
	state.alive,state.on,state.raid=false,false,false
	for _,c in ipairs(connections)do c:Disconnect()end
	release()
	statusParagraph,sessionParagraph,raidParagraph=nil,nil,nil
	HOP.paragraph=nil
	setFpsBoost(false)
	if openButton then openButton:Destroy()end
	if windowAlive()then pcall(function()window:Destroy()end)end
end
_G.AutoBonesStop=stop

-- === 17 UI (WindUI: Farm, Extras, Raid, Hop, Utils, Config)
local openWindow
local function buildWindow()
	local chunk,perr=loadstring(game:HttpGet(WINDUI_URL))
	assert(chunk,"WindUI: "..tostring(perr))
	local WindUI=chunk()
	assert(type(WindUI)=="table","WindUI invalido")
	window=WindUI:CreateWindow({Title="Auto Bones",Author="v28_fixed_v5",Folder="AutoBones",Theme="Dark",Size=UDim2.fromOffset(480,300),MinSize=Vector2.new(420,260),SideBarWidth=120,ToggleKey=Enum.KeyCode.RightControl,OpenButton={Enabled=false}})
	assert(window,"WindUI não criou a janela")
	window:SetUIScale(0.7)
	lastStatus=nil
	local function newTab(title,icon)return window:Tab({Title=title,Icon=icon})end
	local function paragraph(tab,title,desc)return tab:Paragraph({Title=title,Desc=desc})end
	local function button(tab,title,cb)return tab:Button({Title=title,Callback=cb})end
	local function toggle(tab,title,value,cb)return tab:Toggle({Title=title,Value=value and true or false,Callback=cb})end
	local function slider(tab,title,value,min,max,cb)return tab:Slider({Title=title,Step=1,Value={Min=min,Max=max,Default=value},Callback=function(v)cb(tonumber(v))end})end

	local farm=newTab("Farm","swords")
	statusParagraph=paragraph(farm,"Status","parado")
	HOP.farmToggle=toggle(farm,"Auto Bones",state.on,function(v)
		state.on=v
		if not v then
			state.target,state.travel,state.lastSpot,state.note,state.retreat=nil,nil,nil,nil,nil
			release()
			status("parado")
		end
	end)
	toggle(farm,"Fast Attack",state.fast,function(v)state.fast=v end)
	toggle(farm,"Auto Missão",state.mission,function(v)state.mission=v end)
	toggle(farm,"Auto Bring",state.bring,function(v)state.bring=v if not v then unfreezeMobs()end end)
	slider(farm,"Máx. mobs puxados",state.bringMax,1,10,function(v)state.bringMax=v end)
	farm:Dropdown({Title="Arma",Values=CATEGORIES,Value=CATEGORIES[state.category],Callback=function(v)state.category=table.find(CATEGORIES,v)or state.category end})
	local mobDrop=farm:Dropdown({Title="Mobs",Values=mobOptions(),Value=(selectedMobs()),Multi=true,AllowNone=true,Callback=function(v)applySelection(v)state.target=nil end})
	button(farm,"Atualizar lista de mobs",function()mobDrop:Refresh(mobOptions())end)
	toggle(farm,"KillAura (mata todos os inimigos)",state.killAura,function(v)state.killAura=v end)
	sessionParagraph=paragraph(farm,"Sessão","-")
	button(farm,"Zerar contador",function()session.kills,session.seconds=0,0 end)
	button(farm,"Salvar ponto de espera",function()
		local _,_,root=body()
		if root then state.spot=root.Position status("ponto salvo")end
	end)

	local extra=newTab("Extras","package")
	rollParagraph=paragraph(extra,"Rolagem","-")
	button(extra,"Rolar agora",doRoll)
	toggle(extra,"Auto Roll",ROLL.auto,function(v)ROLL.auto=v end)
	slider(extra,"Intervalo (min)",ROLL.minutes,1,120,function(v)ROLL.minutes=v end)
	seaParagraph=paragraph(extra,"Barco","-")
	button(extra,"Comprar Lantern",buyBoat)

	local raidTab=newTab("Raid","flame")
	raidParagraph=paragraph(raidTab,"Raid","parado")
	toggle(raidTab,"Auto Raid (pausa o Auto Bones)",state.raid,setRaid)
	toggle(raidTab,"Comprar chip "..RAID.CHIP,state.raidBuy,function(v)state.raidBuy,state.bought,state.lastStart=v,false,-math.huge end)
	toggle(raidTab,"Iniciar raid",state.raidStart,function(v)state.raidStart,state.lastStart=v,-math.huge end)
	button(raidTab,"Diagnóstico da raid",function()
		local ok,message=pcall(diagnose)
		raidStatus(ok and message or "ERRO: "..tostring(message))
	end)

	local hopTab=newTab("Hop","globe")
	HOP.paragraph=paragraph(hopTab,"Hop",HOP.on and "retomando..." or "parado")
	HOP.toggle=toggle(hopTab,"Auto Hop (trocar de servidor até achar)",HOP.on,function(v)HOP.setOn(v)end)
	toggle(hopTab,"Ligar Auto Bones ao achar",HOP.startFarm,function(v)HOP.startFarm=v HOP.save()end)
	paragraph(hopTab,"Mar",HOP.seaText())
	do
		local NONE="(nenhum - usar nome manual)"
		local values={NONE}
		for _,l in ipairs(HOP.bossLabels())do table.insert(values,l)end
		local okBoss,errBoss=pcall(function()
			hopTab:Dropdown({Title="Boss alvo",Values=values,Value=HOP.bossOption()or NONE,Callback=function(v)
				local b=HOP.bossByLabel(v)
				HOP.boss=b and b.label or ""
				HOP.save()
				HOP.status(b and("alvo: "..b.label)or "boss removido; usando nome manual")
			end})
		end)
		if not okBoss then warn("[AutoBones] menu de boss falhou: "..tostring(errBoss))end
	end
	hopTab:Dropdown({Title="Tipo de alvo",Values={"Mob em Enemies","Qualquer objeto"},Value=HOP.kind=="enemy" and "Mob em Enemies" or "Qualquer objeto",Callback=function(v)HOP.kind=(v=="Mob em Enemies")and "enemy" or "workspace" HOP.save()end})
	local okInput,errInput=pcall(function()
		hopTab:Input({Title="Nome do alvo",Value=HOP.target or "",Placeholder="nome ou parte do nome",Callback=function(v)HOP.target=tostring(v or "")HOP.save()end})
	end)
	if not okInput then warn("[AutoBones] campo de texto indisponível nesta versão do WindUI: "..tostring(errInput))end
	button(hopTab,"Checar este servidor agora",function()task.spawn(HOP.checkNow)end)
	button(hopTab,"Esquecer servidores visitados",HOP.clearVisited)
	slider(hopTab,"Espera ao entrar (s)",HOP.settle,3,30,function(v)HOP.settle=v HOP.save()end)

	local utilTab=newTab("Utils","wrench")
	local jobP=paragraph(utilTab,"Servidor","Job Id: "..game.JobId.."\nJogadores: "..#Players:GetPlayers())
	local playerP=paragraph(utilTab,"Status do jogador","-")
	button(utilTab,"Atualizar status do jogador",function()
		task.spawn(function()
			local ok,err=pcall(function()
				local c=LP.Character
				local t=c and c:FindFirstChildOfClass("Tool")
				local ping=getPing()
				jobP:SetDesc("Job Id: "..game.JobId.."\nJogadores: "..#Players:GetPlayers())
				playerP:SetDesc(string.format("ping: %s ms\nlua: %s\nraça: %s\narma: %s (categoria %s)",ping and tostring(math.floor(ping))or "?",checkMoon(),checkRace(),t and t.Name or "nenhuma equipada",CATEGORIES[state.category]))
			end)
			if not ok then playerP:SetDesc("ERRO: "..tostring(err))end
		end)
	end)
	button(utilTab,"Copiar Job Id",function()jobP:SetDesc(clip(game.JobId,"AutoBones_jobid.txt")..": "..game.JobId)end)
	local joinId=""
	pcall(function()utilTab:Input({Title="Job Id para entrar",Value="",Placeholder="cole o Job Id",Callback=function(v)joinId=tostring(v or "")end})end)
	button(utilTab,"Entrar no Job Id",function()
		local id=string.match(joinId,"^%s*(.-)%s*$")
		if id=="" then jobP:SetDesc("cole um Job Id primeiro")return end
		local ok,e=pcall(function()HOP.tp:TeleportToPlaceInstance(game.PlaceId,id,LP)end)
		if not ok then jobP:SetDesc("ERRO: "..tostring(e))end
	end)
	button(utilTab,"Reentrar neste servidor",function()
		local ok,e=pcall(function()HOP.tp:TeleportToPlaceInstance(game.PlaceId,game.JobId,LP)end)
		if not ok then jobP:SetDesc("ERRO: "..tostring(e))end
	end)
	button(utilTab,"Hop para servidor mais vazio",function()task.spawn(HOP.hopLowest)end)

	local config=newTab("Config","settings")
	slider(config,"Velocidade do voo",CFG.SPEED,50,350,function(v)CFG.SPEED=v end)
	slider(config,"Altura sobre o mob",CFG.HOVER,3,20,function(v)CFG.HOVER=v end)
	slider(config,"Alcance de busca",CFG.RANGE,500,10000,function(v)CFG.RANGE=v end)
	slider(config,"Raio do Bring",CFG.BRING_RADIUS,20,300,function(v)CFG.BRING_RADIUS=v end)
	slider(config,"Alcance do golpe em área",CFG.AREA_RADIUS,20,150,function(v)CFG.AREA_RADIUS=v end)
	slider(config,"Máx. mobs por golpe",CFG.MAX_HITS,1,30,function(v)CFG.MAX_HITS=v end)
	slider(config,"Intervalo do ataque rápido (ms)",math.floor(CFG.FAST_DELAY*1000+0.5),50,300,function(v)CFG.FAST_DELAY=v/1000 end)
	slider(config,"Distância para atacar",CFG.REACH,5,30,function(v)CFG.REACH=v end)
	toggle(config,"Golpe em lista (desligue se não der dano)",CFG.HIT_LIST,function(v)CFG.HIT_LIST=v end)
	toggle(config,"Usar token fixo da captura (só se o hook não capturar)",CFG.USE_CAPTURED_TOKEN,function(v)CFG.USE_CAPTURED_TOKEN=v end)
	slider(config,"Fugir com vida abaixo de % (0 = nunca)",state.safeHp,0,80,function(v)state.safeHp=v end)
	toggle(config,"Anti-AFK",state.antiAfk,function(v)state.antiAfk=v end)
	toggle(config,"Modo FPS (sem efeitos)",state.fpsBoost,setFpsBoost)
	local configParagraph=paragraph(config,"Configuração","-")
	button(config,"Salvar configuração",function()
		local ok,err=saveConfig()
		configParagraph:SetDesc(ok and "salva" or "ERRO: "..tostring(err))
	end)
	button(config,"Reentrar no jogo",function()
		local ok,err=pcall(function()TeleportService:Teleport(game.PlaceId,LP)end)
		if not ok then configParagraph:SetDesc("ERRO: "..tostring(err))end
	end)
	farm:Select()
end
local building=false
openWindow=function()
	if building then return true end
	building=true
	local ok,err=pcall(buildWindow)
	building=false
	if not ok then
		if window then pcall(function()window:Destroy()end)end
		window,statusParagraph,rollParagraph,seaParagraph,sessionParagraph,raidParagraph=nil,nil,nil,nil,nil,nil
	elseif not state.alive then pcall(function()window:Destroy()end)end
	return ok,err
end

-- === 18 Boot (botão Menu, loop principal, HOP.resume)
do
	local gui=Instance.new("ScreenGui")
	gui.Name,gui.ResetOnSpawn,gui.DisplayOrder="AutoBonesButton",false,999
	gui.Parent=gethui and gethui()or LP:WaitForChild("PlayerGui")
	local b=Instance.new("TextButton")
	b.Size,b.Position=UDim2.fromOffset(60,36),UDim2.new(0,10,0.35,0)
	b.Text="Menu"
	b.Parent=gui
	b.Activated:Connect(function()
		if windowAlive()then window:Toggle()
		else
			local ok,err=openWindow()
			b.Text=ok and "Menu" or "ERRO"
			if not ok then warn(err)end
		end
	end)
	openButton=gui
end
local ok,err=openWindow()
if not ok then
	openButton:FindFirstChildOfClass("TextButton").Text="ERRO"
	warn("[AutoBones] menu: "..tostring(err))
end
task.spawn(function()
	while state.alive do
		local good,e=pcall(updateSession)
		if not good then warn("[AutoBones] sessão: "..tostring(e))end
		task.wait(0.5)
	end
end)
task.spawn(function()
	while state.alive do
		if state.raid then
			local good,message=pcall(raidTick)
			if not good then raidStatus("ERRO: "..tostring(message))
			elseif message and state.raid then raidStatus(message)end
		elseif state.on then
			local good,e=pcall(tick)
			if not good then status("ERRO: "..tostring(e))end
		end
		if ROLL.auto and os.clock()-ROLL.last>=ROLL.minutes*60 then task.spawn(doRoll)end
		task.wait(state.fast and CFG.FAST_DELAY or CFG.ATTACK_DELAY)
	end
end)
HOP.resume()
