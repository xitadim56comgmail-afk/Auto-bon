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
local SEA_PLACE={[2753915549]=1,[4442272183]=2,[7449423635]=3,[100117331123089]=3}
do
local okg,genv=pcall(function()return getgenv()end)
local ov=okg and type(genv)=="table"and genv.AUTOBONES_SEA or nil
if SEA_PLACE[game.PlaceId]==nil and(ov==1 or ov==2 or ov==3)then SEA_PLACE[game.PlaceId]=ov end
end
local CFG={HOVER=7,SPEED=250,RANGE=5000,REACH=15,ATTACK_DELAY=0.15,FAST_DELAY=0.1,HIT_RADIUS=30,MAX_HITS=15,AREA_RADIUS=60,HIT_LIST=true,CAPTURED_TOKEN="4138a7ff",NO_DAMAGE_TIMEOUT=3,SKIP_AFTER=15,SKIP_TIME=60,BRING_RADIUS=100,BRING_STAYED=8,NPC_REACH=10,QUEST_RETRY=3,QUEST_TRIES=3,QUEST_MISSING_WAIT=10,QUEST_FAIL_WAIT=60,ENEMY_CACHE=0.1,USE_CAPTURED_TOKEN=false,KILLAURA_INTERVAL=0.5}
local CATEGORIES={"Melee","Sword","Blox Fruit","Gun"}
local MOBS={["Reborn Skeleton"]=true,["Demonic Soul"]=true,["Living Zombie"]=true,["Posessed Mummy"]=true}
local KNOWN={}for name in pairs(MOBS)do KNOWN[name]=true end
if _G.AutoBonesStop then pcall(_G.AutoBonesStop)end
if _G.AutoRaidStop then pcall(_G.AutoRaidStop)end
local state={alive=true,on=false,fast=true,category=1,target=nil,spot=nil,mission=false,travel=nil,lastAccept=-math.huge,bring=false,bringMax=6,bringInfo="",killAura=false,safeHp=30,antiAfk=true,fpsBoost=false,raid=false,raidRepeat=false,raidFruit=false,raidBuy=false,raidStart=false,island=1,bought=false,lastStart=-math.huge}
local connections,noclipped={},{}
local held,window,openButton,statusParagraph,lastStatus,rollParagraph,seaParagraph,raidParagraph,sessionParagraph
local enemyCache={at=-math.huge,list={}}
local env=getgenv()
do
local config,infoById,cache,cacheAt=nil,{},nil,-math.huge
-- nome e tipo de um ItemId, segundo ItemConfig.tryGet(id).Index
local function itemInfo(id)
local info=infoById[id]
if info then return info end
local ok,res=pcall(function()return config.tryGet(id)end)
local index=ok and type(res)=="table"and res.Index
if type(index)~="table"or type(index.StorageKey)~="string"then return nil end
info={name=index.StorageKey,kind=index.IdType}
infoById[id]=info
return info
end
-- lista {Name,Count,Type,Mastery,ItemId}; nil quando a leitura falha
env.AutoBonesItems=function()
if cache and os.clock()-cacheAt<3 then return cache end
local ok,list=pcall(function()
config=config or require(RS:WaitForChild("ItemConfig",5))
local entries=RS.Modules.Net["RF/GetAllItemValues"]:InvokeServer()
assert(type(entries)=="table","resposta sem tabela")
local owned,count,mastery={},{},{}
for _,e in pairs(entries)do
if type(e)=="table"and type(e.ItemId)=="number"then
if e.Key=="IsOwned"and e.Value==true then owned[e.ItemId]=true
elseif e.Key=="Quantity"and type(e.Value)=="number"then count[e.ItemId]=(count[e.ItemId]or 0)+e.Value
elseif e.Key=="Mastery"and type(e.Value)=="number"then mastery[e.ItemId]=math.max(mastery[e.ItemId]or 0,e.Value)
end
end
end
local out={}
for id in pairs(owned)do
local info=count[id]~=0 and itemInfo(id)
if info then table.insert(out,{Name=info.name,Type=info.kind,Count=count[id]or 1,Mastery=mastery[id],ItemId=id})end
end
assert(#out>0,"nenhum item reconhecido")
return out
end)
if not ok then warn("[AutoBones] itens: "..tostring(list))return nil end
cache,cacheAt=list,os.clock()
return list
end
end
local learned=env.AutoBonesLearned or{cooldown=0.4,maxCombo=3,token=nil}
env.AutoBonesLearned=learned
local quest=env.AutoBonesQuest or{name="HauntedQuest2",index=1,npc="Haunted Castle Quest Giver 2",mob="Demonic Soul"}
env.AutoBonesQuest=quest
local commF,talkToNpc,net,registerAttack,registerHit
local warnedToken=false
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
local list={}for name in pairs(KNOWN)do table.insert(list,name)end
table.sort(list)return list
end
local function selectedMobs()
local list,map={},{}
for name in pairs(MOBS)do table.insert(list,name)map[name]=true end
return list,map
end
local function applySelection(choices)
table.clear(MOBS)
for key,value in pairs(choices)do
if type(key)=="string"and value then MOBS[key]=true
elseif type(value)=="string"then MOBS[value]=true end
end
end
local function windowAlive()return window~=nil and not window.Destroyed end
local function status(text)
text=text..(state.note or"")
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
local MOON={full="http://www.roblox.com/asset/?id=9709149431",nextNight="http://www.roblox.com/asset/?id=9709149052"}
local function getPing()
local ok,v=pcall(function()return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()end)
return ok and type(v)=="number"and v or nil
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
if not id then return"indisponível"end
if id==MOON.full then return"Full Moon"end
if id==MOON.nextNight then return"Next Night"end
return"Bad Moon"
end
local function inventory()
if not commF then return nil end
local ok,inv=pcall(function()return env.AutoBonesItems()end)
return ok and type(inv)=="table"and inv or nil
end
local function checkItem(name)
for _,v in pairs(inventory()or{})do if type(v)=="table"and v.Name==name then return v end end
end
local function checkRace()
local data=LP:FindFirstChild("Data")
local race=data and data:FindFirstChild("Race")
if not race then return"?"end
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
local canHook=hookmetamethod and getnamecallmethod and checkcaller
if canHook and not env.AutoBonesHooked3 then
local old
local function handler(self,...)
local method=getnamecallmethod()
if(method=="FireServer"or method=="InvokeServer")and not checkcaller()and typeof(self)=="Instance"then
local name=self.Name
if name=="RE/RegisterHit"then
local token=select(4,...)
if type(token)=="string"then learned.token=token end
elseif name=="RE/RegisterAttack"then
local cooldown,count=...
if type(cooldown)=="number"then learned.cooldown=cooldown end
if type(count)=="number"and count>learned.maxCombo then learned.maxCombo=count end
elseif name=="CommF_"then
local action,qname,qindex=...
if action=="StartQuest"and type(qname)=="string"and type(qindex)=="number"then
if qname~=quest.name or qindex~=quest.index then quest.mob=nil end
quest.name,quest.index=qname,qindex
end
elseif name=="OnTalkToNPC"then
local npc=...
if typeof(npc)=="Instance"and npc.Name:find("Quest Giver")then quest.npc=npc.Name end
elseif name=="RemoteEvent"and method=="FireServer"then
local aim=env.AutoBonesAim
local first=...
if aim and aim.pos and typeof(first)~="boolean"then
if setnamecallmethod then setnamecallmethod(method)end
return old(self,aim.pos,select(2,...))
end
end
end
if setnamecallmethod then setnamecallmethod(method)end
return old(self,...)
end
old=hookmetamethod(game,"__namecall",newcclosure and newcclosure(handler)or handler)
env.AutoBonesHooked3=true
end
local remotes
for _=1,60 do remotes=RS:FindFirstChild("Remotes")if remotes then break end task.wait(1)end
if remotes then
commF=remotes:FindFirstChild("CommF_")or remotes:WaitForChild("CommF_",30)
talkToNpc=remotes:FindFirstChild("OnTalkToNPC")or remotes:WaitForChild("OnTalkToNPC",30)
end
local modules=RS:WaitForChild("Modules",5)
net=modules and modules:WaitForChild("Net",5)
registerAttack=net and net:WaitForChild("RE/RegisterAttack",5)
registerHit=net and net:WaitForChild("RE/RegisterHit",5)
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
local hr=(state.anyMob or MOBS[mobName(m)])and mobRoot(m)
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
local holders={char}
if backpack then table.insert(holders,backpack)end
for _,holder in ipairs(holders)do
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
if not hr or#parts>=CFG.MAX_HITS or(hr.Position-origin).Magnitude>CFG.AREA_RADIUS then return end
local head=m:FindFirstChild("Head")
if head then table.insert(parts,head)end
end
add(state.target)
for _,m in ipairs(enemies())do
if m~=state.target and(state.raid or state.anyMob or MOBS[mobName(m)])then add(m)end
end
return parts
end
local combo=0
local watch={mob=nil,hp=0,since=0}
local function currentToken()return learned.token or(CFG.USE_CAPTURED_TOKEN and CFG.CAPTURED_TOKEN)or nil end
local function fastReady()return state.fast and registerAttack and registerHit and currentToken()~=nil end
local function tokenMissing()
if state.fast and registerAttack and registerHit and currentToken()==nil then
if not warnedToken then warnedToken=true warn("[Catapimbas Hub] "..NO_TOKEN)end
return true
end
return false
end
local function fastAttack(origin)
local parts=hitParts(origin)
if#parts==0 then return end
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
local pulled,frozen,loose={},{},{}
local function unfreezeMobs()
for hu,old in pairs(frozen)do if hu.Parent then hu.WalkSpeed,hu.JumpPower=old[1],old[2]end end
for part in pairs(loose)do if part.Parent then part.CanCollide=true end end
table.clear(frozen)table.clear(loose)table.clear(pulled)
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
local hr=m~=state.target and(state.anyMob or MOBS[mobName(m)])and mobRoot(m)
if hr then
local dist=(hr.Position-anchor.Position).Magnitude
if dist<=CFG.BRING_RADIUS then
if pulled[m]and dist<=CFG.BRING_STAYED then stayed=stayed+1 end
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
local function questTitle()
local node=LP:FindFirstChild("PlayerGui")
for _,name in ipairs({"HUDRoot","Root","HUD","CoreSafeArea","QuestWindow","Title_1"})do node=node and node:FindFirstChild(name)end
local current=node
while current and not current:IsA("PlayerGui")do
if current:IsA("GuiObject")and not current.Visible then return nil end
if current:IsA("ScreenGui")and not current.Enabled then return nil end
current=current.Parent
end
if not node or not(node:IsA("TextLabel")or node:IsA("TextButton"))or node.Text==""then return nil end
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
state.note=" | missão: "..(npc and"CommF_ não encontrado"or"NPC não encontrado")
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
local GACHA={npc="Blox Fruit Gacha",box="ZiolesGacha",remote="RF/GachaNetworkRF"}
local gachaRF=net and net:WaitForChild(GACHA.remote,5)
local ROLL={auto=false,minutes=10,last=-math.huge,busy=false}
local function rollStatus(text)if rollParagraph and windowAlive()then rollParagraph:SetDesc(text)end end
local function describe(v)
if type(v)~="table"then return tostring(v)end
local parts={}
for k,item in pairs(v)do
if#parts>=8 then break end
table.insert(parts,tostring(k).."="..tostring(item))
end
return"{"..table.concat(parts,", ").."}"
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
seaStatus(string.format("resposta: %s | barco novo: %s | vendedor a %s studs",tostring(result),myBoat and"sim"or"não",dealer and math.floor(dist)or"?"))
end)
buying=false
if not ok then seaStatus("ERRO: "..tostring(err))end
end
local RAID={CHIP="Flame",
CHIPS={"Flame","Ice","Quake","Light","Dark","Spider","Rumble","Magma","Buddha","Sand","Phoenix","Dough"},
CHEAP_FRUITS={"Rocket-Rocket","Spin-Spin","Chop-Chop","Spring-Spring","Bomb-Bomb","Smoke-Smoke","Spike-Spike","Flame-Flame","Falcon-Falcon","Ice-Ice","Sand-Sand","Dark-Dark","Ghost-Ghost","Diamond-Diamond","Light-Light","Rubber-Rubber","Barrier-Barrier"},RADIUS=3000,ENEMY_RANGE=1500,HOVER=20,CLEAR_WAIT=4,START_RETRY=30,TIMER_TEXTS={"Tempo Restante"}}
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
if setclipboard and pcall(setclipboard,text)then return"copiado"end
if writefile and pcall(writefile,file,text)then return"sem setclipboard; salvo em "..file end
return"executor sem setclipboard/writefile"
end
local function diagnose()
local _,_,root=body()
if not root then return"sem personagem"end
local origin=root.Position
local out={"eu "..tostring(origin),"timer "..tostring(raidTimer())}
local function dump(title,folder)
table.insert(out,"== "..title..(folder and""or" (não existe)"))
for i,m in ipairs(folder and folder:GetChildren()or{})do
if i>60 then break end
local ok,pos=pcall(function()if m:IsA("Model")then return m:GetBoundingBox().Position end return m.Position end)
table.insert(out,m.Name.." ["..m.ClassName.."] "..(ok and pos and string.format("dist=%d",math.floor((pos-origin).Magnitude))or"-"))
end
end
local map=workspace:FindFirstChild("Map")
local world=workspace:FindFirstChild("_WorldOrigin")
dump("Map.RaidMap",map and map:FindFirstChild("RaidMap"))
dump("_WorldOrigin.Locations",world and world:FindFirstChild("Locations"))
dump("Enemies",workspace:FindFirstChild("Enemies"))
local report=string.sub(table.concat(out,"\n"),1,15000)
return"diagnóstico: "..clip(report,"AutoRaidDiag.txt")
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
RAID.tools=function()
local set={}
for _,holder in pairs({LP.Character,LP:FindFirstChildOfClass("Backpack")})do
for _,t in ipairs(holder:GetChildren())do if t:IsA("Tool")then set[t]=true end end
end
return set
end
RAID.hasChip=function()
for t in pairs(RAID.tools())do if t.Name=="Special Microchip"then return true end end
return false
end
RAID.loadCheapFruit=function()
local before=RAID.tools()
for _,name in ipairs(RAID.CHEAP_FRUITS)do
pcall(function()commF:InvokeServer("LoadFruit",name)end)
task.wait(0.4)
for t in pairs(RAID.tools())do if not before[t]then return t.Name end end
end
end
local function lobby(root)
state.island,state.clearSince,state.raidGoal,state.raidLook,state.raidRetreat,state.target=1,nil,nil,nil,nil,nil
release()
if not(state.raidBuy or state.raidStart)then return"fora da raid"end
if os.clock()-state.lastStart<RAID.START_RETRY then return nil end
state.lastStart=os.clock()
local message="fora da raid"
if state.raidBuy and not RAID.hasChip()and(state.raidRepeat or not state.bought)then
if not commF then return"CommF_ não encontrado"end
local fruit
if state.raidFruit then
fruit=RAID.loadCheapFruit()
if not fruit then return"nenhuma fruta barata saiu do inventário; chip não comprado"end
end
local result=commF:InvokeServer("RaidsNpc","Select",RAID.CHIP)
state.bought=true
message="chip pedido ("..RAID.CHIP.."): "..tostring(result)
task.wait(1)
end
if state.raidStart and state.raid then
local button=startButton(root.Position)
if not button then return message.."\nbotão da raid não achado; vá até o Castelo do Mar"end
if not fireclickdetector then return"AVISO: executor sem fireclickdetector (clique no botão da raid manualmente)"end
fireclickdetector(button)
message=message.."\ncliquei em "..button:GetFullName()
end
return message
end
local function raidTick()
local char,hum,root=body()
if not char then state.target,state.raidGoal=nil,nil release()return"esperando o personagem"end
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
if(state.raidGoal-root.Position).Magnitude>CFG.HIT_RADIUS then return"indo ao mob: "..first.Name end
local tool=weapon(char,hum)
if not tool then return"sem arma: "..CATEGORIES[state.category]end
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
return pos and"ilha "..state.island.." sem mobs, esperando"or"na raid, sem mobs; ilhas não localizadas (toque em Diagnóstico)"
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
-- apaga so a copia local de mobs mortos ou que nao perdem vida enquanto os vizinhos perdem
state.ghostTrack=setmetatable({},{__mode="k"})
function state.sweepGhosts(origin)
local folder=workspace:FindFirstChild("Enemies")
if not folder then return end
local now,lastHit=os.clock(),state.lastRealHit or -math.huge
for _,m in ipairs(folder:GetChildren())do
local hu,hr=m:FindFirstChildOfClass("Humanoid"),m:FindFirstChild("HumanoidRootPart")
if hu and hr and MOBS[mobName(m)]and(hr.Position-origin).Magnitude<=60 then
local t=state.ghostTrack[m]
if not t or now-t.seen>1 then t={hp=hu.Health,since=now}state.ghostTrack[m]=t end
t.seen=now
if hu.Health<t.hp then state.lastRealHit,lastHit=now,now end
if hu.Health~=t.hp then t.hp,t.since=hu.Health,now end
local still=now-t.since
if(hu.Health<=0 and still>2)or(still>6 and now-lastHit<2)then
if state.target==m then state.target=nil end
pcall(function()m:Destroy()end)
end
end
end
end
function state.nearestBoneSpawn(from)
local origin=workspace:FindFirstChild("_WorldOrigin")
if not origin then return nil end
local function nearest(folderName,matches)
local folder=origin:FindFirstChild(folderName)
local best,bestD
for _,v in ipairs(folder and folder:GetChildren()or{})do
if matches(v.Name)then
local ok,pos=pcall(function()return v:GetPivot().Position end)
if ok then
local d=(pos-from).Magnitude
if not bestD or d<bestD then best,bestD=pos,d end
end
end
end
return best
end
local spawn=nearest("EnemySpawns",function(n)
for name in pairs(MOBS)do if n:find(name,1,true)then return true end end
return false
end)
or nearest("Locations",function(n)return n=="Haunted Castle"end)
return spawn and spawn+Vector3.new(0,CFG.HOVER,0)or nil
end
local function goalPosition()
if state.raid then return state.raidGoal,state.raidLook end
if state.retreat then return state.retreat,nil end
if state.travel then return state.travel,nil end
local hr=mobRoot(state.target)
if hr then return hr.Position+Vector3.new(0,CFG.HOVER,0),hr end
return state.boneSpawn or state.spot or state.lastSpot,nil
end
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
task.spawn(function()
while state.alive do
if state.killAura then pcall(killAura)end
task.wait(CFG.KILLAURA_INTERVAL)
end
end)
local HOP={on=false,kind="enemy",target="",startFarm=true,settle=8,hops=0,visited={},seen={},looping=false,queued=false,FILE="AutoBones_v39.lua",STATE_FILE="AutoBones_hop.json",CHECK_WINDOW=10,PAGES=3,MIN_FREE=2,VISITED_MAX=150,RETRY_WAIT=15,boss=""}
HOP.tp,HOP.http=TeleportService,HttpService
HOP.SEA_PLACE=SEA_PLACE
HOP.BOSSES={
{sea=2,label="Legendary Sword Dealer (NPC)",scan=true,names={"Legendary Sword Dealer"}},
{sea=1,label="Gorilla King",names={"Gorilla King","The Gorilla King"}},{sea=1,label="Bobby",names={"Bobby"}},{sea=1,label="The Saw",names={"The Saw"}},
{sea=1,label="Yeti",names={"Yeti"}},{sea=1,label="Mob Leader",names={"Mob Leader"}},{sea=1,label="Vice Admiral",names={"Vice Admiral"}},
{sea=1,label="Saber Expert",names={"Saber Expert"}},{sea=1,label="Warden",names={"Warden"}},{sea=1,label="Chief Warden",names={"Chief Warden"}},
{sea=1,label="Swan",names={"Swan"}},{sea=1,label="Magma Admiral",names={"Magma Admiral"}},{sea=1,label="Fishman Lord",names={"Fishman Lord"}},
{sea=1,label="Wysper",names={"Wysper"}},{sea=1,label="Thunder God",names={"Thunder God"}},{sea=1,label="Cyborg",names={"Cyborg"}},
{sea=1,label="Ice Admiral",names={"Ice Admiral"}},
{sea=2,label="Diamond",names={"Diamond"}},{sea=2,label="Jeremy",names={"Jeremy","Jermy"}},{sea=2,label="Fajita",names={"Fajita"}},
{sea=2,label="Orbitus",names={"Orbitus"}},{sea=2,label="Don Swan",names={"Don Swan"}},{sea=2,label="Smoke Admiral",names={"Smoke Admiral"}},
{sea=2,label="Awakened Ice Admiral",names={"Awakened Ice Admiral"}},{sea=2,label="Tide Keeper",names={"Tide Keeper"}},
{sea=2,label="rip_indra",names={"rip_indra","rip indra"}},
{sea=3,label="rip_indra True Form",names={"rip_indra True Form"}},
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
return s and("mar detectado: "..s)or"mar NAO reconhecido (PlaceId "..tostring(game.PlaceId).."); mostrando todos"
end
function HOP.status(text)
if HOP.paragraph and windowAlive()then HOP.paragraph:SetDesc(string.format("%s\nhops: %d",text,HOP.hops))end
end
function HOP.mark(id)
if not id or HOP.seen[id]then return end
HOP.seen[id]=true
table.insert(HOP.visited,id)
while#HOP.visited>HOP.VISITED_MAX do HOP.seen[table.remove(HOP.visited,1)]=nil end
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
if ok and type(res)=="table"then data=res end
elseif env.AutoBonesHopState then data=env.AutoBonesHopState end
if data then
HOP.on=data.on==true
if data.kind=="enemy"or data.kind=="workspace"then HOP.kind=data.kind end
if type(data.target)=="string"then HOP.target=data.target end
if type(data.boss)=="string"and HOP.bossByLabel(data.boss)then HOP.boss=data.boss end
if type(data.startFarm)=="boolean"then HOP.startFarm=data.startFarm end
HOP.settle=math.clamp(tonumber(data.settle)or HOP.settle,3,30)
HOP.hops=tonumber(data.hops)or 0
for _,id in ipairs(type(data.visited)=="table"and data.visited or{})do
if type(id)=="string"and not HOP.seen[id]then HOP.seen[id]=true table.insert(HOP.visited,id)end
end
end
HOP.mark(game.JobId)
HOP.save()
end
function HOP.present()
local boss=HOP.bossByLabel(HOP.boss)
local name=string.match(HOP.target or"","^%s*(.-)%s*$")
if not boss and name==""then return nil,"alvo não definido (aba Hop > Boss ou Nome do alvo)"end
local needle=string.lower(name)
local scanMode=false
if boss and boss.scan then needle=string.lower(boss.names[1])scanMode=true boss=nil end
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
if count%3000==0 then task.wait()if not state.alive then return false,"parado"end end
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
if not ok or type(data)~="table"or type(data.data)~="table"then return out,"resposta inválida"end
for _,sv in ipairs(data.data)do
if type(sv.id)=="string"and sv.id~=game.JobId and not HOP.seen[sv.id]and type(sv.playing)=="number"and type(sv.maxPlayers)=="number"and sv.playing<=sv.maxPlayers-HOP.MIN_FREE then table.insert(out,sv)end
end
cursor=data.nextPageCursor
if not cursor then break end
end
return out,lastErr
end
function HOP.queue()
if HOP.queued or not queue_on_teleport then return end
if not(readfile and isfile and isfile(HOP.FILE))then
HOP.status("AVISO: "..HOP.FILE.." não está no workspace; hop não recarrega")
return
end
local code=string.format('local ok,e=pcall(function()loadstring(readfile(%q))()end) if not ok then warn("[Catapimbas Hub] reload: "..tostring(e))end',HOP.FILE)
HOP.queued=pcall(queue_on_teleport,code)
end
function HOP.go(pick)
HOP.mark(pick.id)
HOP.save()
if not queue_on_teleport then HOP.status("AVISO: executor sem queue_on_teleport; o script não volta sozinho")task.wait(2)end
HOP.queue()
HOP.status(string.format("indo para %s (%d/%d jogadores)",string.sub(pick.id,1,8),pick.playing,pick.maxPlayers))
local ok,e
if(HOP.fails or 0)>=3 then
HOP.fails=0
HOP.status("3 falhas seguidas: teleporte para servidor escolhido pelo Roblox (Teleport)")
ok,e=pcall(HOP.tp.Teleport,HOP.tp,game.PlaceId,LP)
else
ok,e=pcall(HOP.tp.TeleportToPlaceInstance,HOP.tp,game.PlaceId,pick.id,LP)
end
if not ok then HOP.status("teleporte falhou: "..tostring(e))end
end
function HOP.hopOnce()
HOP.status("buscando servidores...")
local list,err=HOP.candidates()
if not state.alive or not HOP.on then return end
if#list==0 then
if#HOP.visited>1 then HOP.visited,HOP.seen={},{}HOP.mark(game.JobId)HOP.save()end
HOP.status("sem candidatos ("..tostring(err or"lista vazia").."); tentando de novo")
return
end
HOP.hops=HOP.hops+1
HOP.go(list[math.random(1,#list)])
end
function HOP.hopLowest()
HOP.status("buscando servidor com menos jogadores...")
local list,err=HOP.candidates()
if#list==0 then HOP.status("sem candidatos ("..tostring(err or"lista vazia")..")")return end
table.sort(list,function(a,b)return a.playing<b.playing end)
HOP.go(list[1])
end
function HOP.found(info)
HOP.off()
HOP.status("ENCONTRADO: "..tostring(info)..(HOP.startFarm and" | ligando Auto Bones"or""))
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
if HOP.failFlag then HOP.failFlag=false break end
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
else HOP.status((present and"TEM: "or"não tem: ")..tostring(info))end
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
if player==LP then
HOP.fails=(HOP.fails or 0)+1
HOP.failFlag=true
HOP.status(string.format("teleporte recusado (%d seguidas): %s | %s",HOP.fails,tostring(result),tostring(message)))
end
end))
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
if type(v)=="number"then CFG[k]=math.clamp(v,limit[1],limit[2])end
end
for k,kind in pairs(SAVED_STATE)do
local v=data.state and data.state[k]
if type(v)==kind then state[k]=v end
end
if type(data.mobs)=="table"and#data.mobs>0 then
applySelection(data.mobs)
for name in pairs(MOBS)do KNOWN[name]=true end
end
local p=data.spot
if type(p)=="table"and type(p[1])=="number"and type(p[2])=="number"and type(p[3])=="number"then state.spot=Vector3.new(p[1],p[2],p[3])end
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
local EV={on={},hold={},sea=SEA_PLACE[game.PlaceId]or 0,paragraphs={}}
do
local VIM=game:GetService("VirtualInputManager")
local TweenService=game:GetService("TweenService")
local aim=env.AutoBonesAim or{}
env.AutoBonesAim=aim
local C={
BEAST_MIN_MAX_HP=70000,
BEAST_BOAT="MarineBrigade",
SAIL_BOAT="Guardian",
BEAST_DEALER={
[2]=Vector3.new(-13.488054275512695,10.311711311340332,2927.69287109375),
[3]=Vector3.new(-6044.32031,15.1150599,-2040.65674)},
BEAST_SPOT={
[2]=CFrame.new(28.4108,1.2327,3679.99),
[3]=CFrame.new(-6737.10742,6.33979416,-1870.81787,-0.393565148,5.29488897e-09,0.919296741,1.58969673e-08,1,1.04602116e-09,-0.919296741,1.50257087e-08,-0.393565148)},
SAIL_DEALER=Vector3.new(-16208.3945,9.06366062,404.428528),
SAIL_GOAL=Vector3.new(-43181.7969,0.105383828,14132.5957),
SAIL_SPEED=350,SAIL_ARRIVE=100,SAIL_CHUNK=4000,
BUY_DISTANCE=8,SEAT_DISTANCE=50,SKILL_RANGE_BEAST=500,SKILL_RANGE_BOAT=100,SKILL_RANGE_MOB=150,BEAST_HOVER=300,
AIM_AT_TARGET=false,AIM_BOAT_AT_TARGET=false,
BOATS={PirateBasic=true,PirateBrigade=true},
BOATS_GHOST={FishBoat=true,PirateGrandBrigade=true},
SEA_MOBS={Piranha=true,Terrorshark=true,Shark=true,["Fish Crew Member"]=true,["Haunted Crew Member"]=true,["Lava Golem"]=true},
MIRAGE_TOP_MESH="rbxassetid://6745037796",
MIRAGE_GEAR_MESH="rbxassetid://10153114969",
MIRAGE_TOP_OFFSET=Vector3.new(0,211.88,0),MIRAGE_GEAR_OFFSET=Vector3.new(0,5,0),
ELITES={Deandre=true,Urban=true,Diablo=true},
ORDER={"Devil Fruit","Melee","Sword","Gun"},
}
local fly={goal=nil,look=nil,held=nil,parts={},cache=nil}
env.AutoBonesFlyRef=fly
local sailTween,sailBoat,fogDone,nextBuy,nextBuso=nil,nil,false,0,0
local EV_FILE="AutoBones_events.json"
local function evSave()
local payload={elite=EV.on.elite==true,eliteHop=EV.on.eliteHop==true,cdk=EV.on.cdk==true,cdkHop=EV.on.cdkHop==true,dough=EV.on.dough==true,dkHop=EV.on.dkHop==true,mirageAuto=EV.on.mirageAuto==true,mirageHop=EV.on.mirageHop==true,godhuman=EV.on.godhuman==true,saber=EV.on.saber==true,skullGuitar=EV.on.skullGuitar==true}
env.AutoBonesEvState=payload
if writefile then pcall(function()writefile(EV_FILE,HttpService:JSONEncode(payload))end)end
end
do
local data
if readfile and isfile and isfile(EV_FILE)then
local ok,res=pcall(function()return HttpService:JSONDecode(readfile(EV_FILE))end)
if ok and type(res)=="table"then data=res end
elseif type(env.AutoBonesEvState)=="table"then data=env.AutoBonesEvState end
if data and data.eliteHop==true and EV.sea==3 then EV.on.elite,EV.on.eliteHop=true,true end
if data and data.cdkHop==true and EV.sea==3 then EV.on.cdk,EV.on.cdkHop=true,true end
if data and data.dkHop==true and EV.sea==3 then EV.on.dough,EV.on.dkHop=true,true end
if data and data.godhuman==true then EV.on.godhuman=true end
if data and data.saber==true and EV.sea==1 then EV.on.saber=true end
if data and data.skullGuitar==true and(EV.sea==2 or EV.sea==3)then EV.on.skullGuitar=true end
if data and data.mirageHop==true and EV.sea==3 then EV.on.mirageAuto,EV.on.mirageHop=true,true end
end
if EV.on.cdk and EV.on.godhuman then EV.on.godhuman=false end
EV.hopAfter=os.clock()+HOP.settle+HOP.CHECK_WINDOW
if EV.on.cdk then EV.prevCategory,state.category=state.category,table.find(CATEGORIES,"Sword")end
local function parseHp(text)
local cur,max=string.match(tostring(text or""),"([%d,]+)%s*/%s*([%d,]+)")
if not cur then return nil,nil end
return tonumber((cur:gsub(",",""))),tonumber((max:gsub(",","")))
end
local function fromChoice(choices)
local set={}
for key,value in pairs(choices or{})do
if type(key)=="string"and value==true then set[key]=true
elseif type(value)=="string"then set[value]=true end
end
return set
end
local function anyOn()for _,v in pairs(EV.on)do if v then return true end end return false end
local function say(text)
EV.text=text
if windowAlive()and text~=EV.last then EV.last=text for _,p in ipairs(EV.paragraphs)do p:SetDesc(text)end end
end
local function valueOf(inst)
if not inst then return nil end
local ok,v=pcall(function()return inst.Value end)
return ok and tonumber(v)or nil
end
local function seaBeast()
local folder=workspace:FindFirstChild("SeaBeasts")
for _,v in ipairs(folder and folder:GetChildren()or{})do
if string.find(v.Name,"SeaBeast")then
local ok,text=pcall(function()return v.HealthBBG.Frame.TextLabel.Text end)
local _,max=parseHp(ok and text or nil)
local hr=v:FindFirstChild("HumanoidRootPart")
local hp=valueOf(v:FindFirstChild("Health"))
if max and max>=C.BEAST_MIN_MAX_HP and hr and(hp==nil or hp>0)then return v,hr end
end
end
end
local function pirateBoat()
local folder=workspace:FindFirstChild("Enemies")
for _,v in ipairs(folder and folder:GetChildren()or{})do
if C.BOATS[v.Name]or((EV.on.ghost or EV.on.allSea)and C.BOATS_GHOST[v.Name])then
local hu=v:FindFirstChildOfClass("Humanoid")
local hp=valueOf(v:FindFirstChild("Health"))or(hu and hu.Health)or nil
if hp and hp>0 then return v end
end
end
end
local function seaMob()
for _,m in ipairs(enemies())do
local n=mobName(m)
if C.SEA_MOBS[n]and mobRoot(m)and(EV.on.shark or EV.on.allSea or EV.on["mob_"..n])then return m end
end
end
local function myBoat()
local folder=workspace:FindFirstChild("Boats")
for _,b in ipairs(folder and folder:GetChildren()or{})do
if b:IsA("Model")then
local owner,seat=b:FindFirstChild("Owner"),b:FindFirstChild("VehicleSeat")
local alive=valueOf(b:FindFirstChild("Humanoid"))
if owner and seat and tostring(owner.Value)==LP.Name and(alive==nil or alive>0)then return b,seat end
end
end
end
local function evRelease()
for part in pairs(fly.parts)do if part.Parent then part.CanCollide=true end end
table.clear(fly.parts)
if fly.held and fly.held.Parent then fly.held.PlatformStand=false end
fly.held=nil
end
table.insert(connections,RunService.Stepped:Connect(function()
if not(fly.goal and fly.held)then return end
local char=body()
if not char then return end
local nc=fly.cache
if not nc or nc.char~=char or os.clock()-nc.at>1 then
nc={char=char,at=os.clock(),parts={}}
fly.cache=nc
for _,part in ipairs(char:GetDescendants())do if part:IsA("BasePart")then table.insert(nc.parts,part)end end
end
for _,part in ipairs(nc.parts)do
if part.Parent and part.CanCollide then fly.parts[part]=true part.CanCollide=false end
end
end))
table.insert(connections,RunService.Heartbeat:Connect(function(dt)
local goal=fly.goal
if not goal or state.on or state.raid then if fly.held then evRelease()end fly.boatBase=nil return end
local _,hum,root=body()
if not(hum and root)then return end
if hum.SeatPart and fly.boatAt and os.clock()-fly.boatAt<0.5 then
local boat,bseat=myBoat()
if boat and bseat==hum.SeatPart then
if not fly.boatBase then
fly.boatBase=bseat.Position.Y
for _,d in ipairs(boat:GetDescendants())do if d:IsA("BasePart")then d.CanCollide=false end end
end
local target=Vector3.new(goal.X,math.max(goal.Y,fly.boatBase),goal.Z)
local delta=target-bseat.Position
local step=CFG.SPEED*dt
local pos=delta.Magnitude<=step and target or bseat.Position+delta.Unit*step
bseat.AssemblyLinearVelocity=Vector3.zero
bseat.CFrame=CFrame.new(pos)*bseat.CFrame.Rotation
return
end
end
fly.boatBase=nil
if hum.SeatPart then
hum.PlatformStand=false hum.Sit=false hum.Jump=true
hum:ChangeState(Enum.HumanoidStateType.Jumping)
return
end
fly.held=hum
hum.PlatformStand=true
local delta=goal-root.Position
local step=CFG.SPEED*dt
local pos=delta.Magnitude<=step and goal or root.Position+delta.Unit*step
root.AssemblyLinearVelocity=Vector3.zero
local look=fly.look
if look and look.Parent and(look.Position-pos).Magnitude>0.1 then root.CFrame=CFrame.lookAt(pos,look.Position)
else root.CFrame=CFrame.new(pos)*root.CFrame.Rotation end
end))
local function findTool(category)
local char,backpack=LP.Character,LP:FindFirstChildOfClass("Backpack")
local want
if category=="Devil Fruit"then
local data=LP:FindFirstChild("Data")
local fruit=data and data:FindFirstChild("DevilFruit")
want=fruit and fruit.Value
if type(want)~="string"or want==""or string.find(want,"Portal")then return nil end
end
local holders={}
if char then table.insert(holders,char)end
if backpack then table.insert(holders,backpack)end
for _,holder in ipairs(holders)do
for _,tool in ipairs(holder:GetChildren())do
if tool:IsA("Tool")and((want and tool.Name==want)or(not want and tool.ToolTip==category))then return tool end
end
end
end
local function readyKey(frames,category)
for _,f in ipairs(frames:GetChildren())do
if f:IsA("Frame")and f.Name~="Template"and EV.skills[f.Name]and not(category=="Devil Fruit"and f.Name=="F")then
local cd,title=f:FindFirstChild("Cooldown"),f:FindFirstChild("Title")
if cd and((title and title.TextColor3==Color3.new(1,1,1)and cd.Size==UDim2.new(0,0,1,-1))or cd.Size==UDim2.new(1,0,1,-1))then return f.Name end
end
end
end
local function equip(tool)
local _,hum=body()
if hum and tool.Parent~=LP.Character then hum:EquipTool(tool)task.wait(0.4)end
end
local function castSkill()
local char,hum=body()
if not char then return false end
local stun=char:FindFirstChild("Stun")
local sv=stun and stun.Value
if sv and sv~=0 and sv~=false then return false end
if commF and not char:FindFirstChild("HasBuso")and os.clock()>=nextBuso then
nextBuso=os.clock()+5
pcall(function()commF:InvokeServer("Buso")end)
end
local gui=LP:FindFirstChild("PlayerGui")
local main=gui and gui:FindFirstChild("Main")
local skills=main and main:FindFirstChild("Skills")
if not skills then return false end
for _,category in ipairs(C.ORDER)do
if EV.weapons[category]then
local tool=findTool(category)
if tool then
local frames=skills:FindFirstChild(tool.Name)
if not frames then equip(tool)
else
local key=readyKey(frames,category)
local code=key and Enum.KeyCode[key]
if code then
equip(tool)
VIM:SendKeyEvent(true,code,false,game)
task.wait(EV.hold[key]or 0.05)
VIM:SendKeyEvent(false,code,false,game)
return true
end
end
end
end
end
return false
end
local function aimAt(root,target,force)
if(force or C.AIM_AT_TARGET)and target then aim.pos=target.Position
else aim.pos=(root.CFrame*CFrame.new(0,-5,0)).Position end
end
local function fightMob(m,char,hum,root)
local hr=mobRoot(m)
if not hr then return end
fly.goal,fly.look=hr.Position+Vector3.new(0,CFG.HOVER,0),hr
local dist=(fly.goal-root.Position).Magnitude
if dist>CFG.REACH then say(string.format("mar: indo até %s (%d studs)",mobName(m),math.floor(dist)))return end
local tool=weapon(char,hum)
if not tool then say("mar: sem arma "..CATEGORIES[state.category])return end
local head=m:FindFirstChild("Head")or hr
if fastReady()then
combo=combo%learned.maxCombo+1
registerAttack:FireServer(learned.cooldown,combo)
registerHit:FireServer(head,{},nil,currentToken())
say("mar: fast em "..mobName(m))
else
tool:Activate()
VirtualUser:CaptureController()
VirtualUser:ClickButton1(Vector2.new(0,0))
say("mar: clique em "..mobName(m)..(tokenMissing()and" (sem token)"or""))
end
end
local function fightSeaMob(m,char,hum,root)
fly.boatAt=os.clock()
local hr=mobRoot(m)
if not hr then return end
fly.goal,fly.look=hr.Position+Vector3.new(0,CFG.HOVER,0),hr
local dist=(hr.Position-root.Position).Magnitude
aimAt(root,hr)
if dist<=C.SKILL_RANGE_MOB then
if castSkill()then
say(string.format("mar: skills em %s (%d studs)",mobName(m),math.floor(dist)))
else
say(string.format("mar: skills em recarga, M1 em %s (%d studs)",mobName(m),math.floor(dist)))
fightMob(m,char,hum,root)
end
else
say(string.format("mar: indo até %s (%d studs)",mobName(m),math.floor(dist)))
end
end
local function fightBoat(boat,char,hum,root)
fly.boatAt=os.clock()
local part=boat:FindFirstChild("Engine")or boat.PrimaryPart or boat:FindFirstChildWhichIsA("BasePart",true)
if not part then say("barco pirata sem parte para mirar")return end
fly.goal,fly.look=(part.CFrame*CFrame.new(0,-20,0)).Position,nil
local dist=(part.Position-root.Position).Magnitude
aimAt(root,part,C.AIM_BOAT_AT_TARGET)
if dist<C.SKILL_RANGE_BOAT then
say(string.format("barco pirata %s: skills (%d studs)",boat.Name,math.floor(dist)))
castSkill()
else
say(string.format("barco pirata %s: indo (%d studs)",boat.Name,math.floor(dist)))
end
end
local function fightBeast(beast,hr,char,hum,root)
fly.boatAt=os.clock()
local water=workspace:FindFirstChild("Map")and workspace.Map:FindFirstChild("WaterBase-Plane")
local hover=EV.beastHover or C.BEAST_HOVER
if water and math.abs(hr.Position.Y-water.Position.Y)>175 then
fly.goal=Vector3.new(hr.Position.X,water.Position.Y+math.min(200,hover),hr.Position.Z)
else
fly.goal=(hr.CFrame*CFrame.new(0,hover,50)).Position
end
fly.look=nil
local dist=(hr.Position-root.Position).Magnitude
aimAt(root,hr)
if dist<=C.SKILL_RANGE_BEAST then
say(string.format("Sea Beast: skills (%d studs)",math.floor(dist)))
castSkill()
else
say(string.format("Sea Beast: indo (%d studs)",math.floor(dist)))
end
end
function EV.eliteQuest()
local ok,title=pcall(function()
local q=LP.PlayerGui.Main.Quest
return q.Visible and q.Container.QuestTitle.Title.Text or nil
end)
if not(ok and title)then return nil,nil end
for name in pairs(C.ELITES)do
if string.find(title,name,1,true)then return name,title end
end
return nil,title
end
local function elite()
local want=EV.eliteQuest()
local function scan(folder)
for _,m in ipairs(folder and folder:GetChildren()or{})do
local n=mobName(m)
if C.ELITES[n]and(not want or n==want)then
local hu,hr=m:FindFirstChildOfClass("Humanoid"),m:FindFirstChild("HumanoidRootPart")
if hu and hr and hu.Health>0 then return m end
end
end
end
return scan(workspace:FindFirstChild("Enemies"))or scan(RS)
end
function EV.eliteAskQuest()
if not commF or os.clock()<(EV.nextQuest or 0)then return end
EV.nextQuest=os.clock()+3
say("Elite: pedindo a missão ao Elite Hunter")
pcall(function()commF:InvokeServer("EliteHunter")end)
end
local function fightElite(m,char,hum,root)
local base=mobName(m)
local want,title=EV.eliteQuest()
if not title then fly.goal,fly.look=nil,nil return EV.eliteAskQuest()end
if not want then say("Elite: título da missão não reconhecido: "..tostring(title))end
local hr=m:FindFirstChild("HumanoidRootPart")
if not hr then say("Elite: "..base.." sem HumanoidRootPart")return end
if m:IsDescendantOf(workspace)and mobRoot(m)then return fightMob(m,char,hum,root)end
fly.goal,fly.look=hr.Position+Vector3.new(0,50,0),nil
say("Elite: indo até "..base.." (ainda não carregou)")
end
local function buyOnce(name)
if os.clock()<nextBuy then return end
nextBuy=os.clock()+3
if not commF then say("remote CommF_ não encontrado")return end
local ok,result=pcall(function()return commF:InvokeServer("BuyBoat",name)end)
if not ok then say("ERRO BuyBoat: "..tostring(result))return end
for _=1,6 do
if myBoat()then say("BuyBoat "..name..": barco comprado")return end
task.wait(0.5)
end
say("BuyBoat "..name..": resposta "..tostring(result).." mas o barco não apareceu em Boats")
end
local function boardBoat(seat,root,hum)
if hum.Sit then fly.goal=nil return true end
if(seat.Position-root.Position).Magnitude>C.SEAT_DISTANCE then fly.goal,fly.look=seat.Position,nil
else fly.goal=nil root.CFrame=seat.CFrame end
return false
end
local function parkOnBoat(root,hum)
local dealer,spot=C.BEAST_DEALER[EV.sea],C.BEAST_SPOT[EV.sea]
if not(dealer and spot)then say("sem coordenadas do KAKAH para este mar")return end
local boat,seat=myBoat()
if not boat then
fly.goal,fly.look=dealer,nil
local dist=(dealer-root.Position).Magnitude
if dist<=C.BUY_DISTANCE then buyOnce(C.BEAST_BOAT)
else say(string.format("indo comprar %s (%d studs)",C.BEAST_BOAT,math.floor(dist)))end
return
end
if(seat.Position-spot.Position).Magnitude>C.SEAT_DISTANCE then
seat.CFrame=spot*CFrame.new(20,10,20)
say("levando o barco ao ponto de espera")
elseif boardBoat(seat,root,hum)then say("no barco, esperando Sea Beast ou barco pirata")
else say("indo sentar no barco")end
end
local function stopSailTween()
if sailTween then pcall(function()sailTween:Cancel()end)sailTween=nil end
end
local function removeFog()
Lighting.FogEnd=100000
for _,v in ipairs(Lighting:GetDescendants())do if v:IsA("Atmosphere")then v:Destroy()end end
end
EV.ZONE_FILE="AutoBones_zone.json"
EV.ZONES={["Padrão AutoBones"]=C.SAIL_GOAL,
["Lv 1"]=Vector3.new(-21998.375,30,-682.309143),["Lv 2"]=Vector3.new(-26779.5215,30,-822.858032),
["Lv 3"]=Vector3.new(-31171.957,30,-2256.93774),["Lv 4"]=Vector3.new(-34054.6875,30.22,-2560.12012),
["Lv 5"]=Vector3.new(-38887.5547,30,-2162.99023),["Lv 6"]=Vector3.new(-44541.7617,30,-1244.8584),
["Mar infinito"]=Vector3.new(-10000000,31,37016.25)}
EV.zone,EV.zoneLoop,EV.leg="Lv 6",false,false
pcall(function()
if readfile and isfile and isfile(EV.ZONE_FILE)then
local d=HttpService:JSONDecode(readfile(EV.ZONE_FILE))
EV.ZONES["Minha zona"]=Vector3.new(d.x,d.y,d.z)
EV.zone="Minha zona"
end
end)
function EV.zoneList()local l={"Lv 1","Lv 2","Lv 3","Lv 4","Lv 5","Lv 6","Mar infinito","Padrão AutoBones","Minha zona"}return l end
function EV.setZone(name)
if not EV.ZONES[name]then say("salve a sua zona primeiro")return end
EV.zone,EV.leg=name,false
stopSailTween()
end
function EV.saveZone()
local _,_,root=body()
if not root then return end
local p=root.Position
EV.ZONES["Minha zona"]=Vector3.new(p.X,C.SAIL_GOAL.Y,p.Z)
if writefile then pcall(function()writefile(EV.ZONE_FILE,HttpService:JSONEncode({x=p.X,y=C.SAIL_GOAL.Y,z=p.Z}))end)end
EV.setZone("Minha zona")
say(string.format("zona salva: %d, %d",math.floor(p.X),math.floor(p.Z)))
end
local function sail(root,hum)
if not fogDone then fogDone=true pcall(removeFog)end
local boat,seat=myBoat()
if not boat then
stopSailTween()
fly.goal,fly.look=C.SAIL_DEALER,nil
local dist=(C.SAIL_DEALER-root.Position).Magnitude
if dist<=C.BUY_DISTANCE then buyOnce(C.SAIL_BOAT)
else say(string.format("Auto Sail: indo comprar %s (%d studs)",C.SAIL_BOAT,math.floor(dist)))end
return
end
if not hum.Sit then
stopSailTween()
boardBoat(seat,root,hum)
say("Auto Sail: indo sentar no barco")
return
end
fly.goal=nil
local zone=EV.ZONES[EV.zone]or C.SAIL_GOAL
local point=zone
if EV.zoneLoop then point=zone+Vector3.new(EV.leg and 1500 or -1500,0,0)end
local dest=Vector3.new(point.X,seat.Position.Y,point.Z)
local offset=dest-seat.Position
local left=offset.Magnitude
if left<=C.SAIL_ARRIVE then
stopSailTween()
if EV.zoneLoop then EV.leg=not EV.leg return end
say("Auto Sail: parado na zona "..tostring(EV.zone))
return
end
if sailBoat~=boat then
sailBoat=boat
for _,d in ipairs(boat:GetDescendants())do if d:IsA("BasePart")then d.CanCollide=false end end
end
if not sailTween or sailTween.PlaybackState~=Enum.PlaybackState.Playing then
stopSailTween()
local hop=math.min(left,C.SAIL_CHUNK)
local target=seat.Position+offset.Unit*hop
sailTween=TweenService:Create(seat,TweenInfo.new(hop/C.SAIL_SPEED,Enum.EasingStyle.Linear),{CFrame=CFrame.new(target)*seat.CFrame.Rotation})
sailTween:Play()
end
say(string.format("Auto Sail: navegando, faltam %d studs",math.floor(left)))
end
local function mystic()
local map=workspace:FindFirstChild("Map")
return map and map:FindFirstChild("MysticIsland")
end
local function findNpc(name)
local npcs=workspace:FindFirstChild("NPCs")
local npc=npcs and npcs:FindFirstChild(name)
if npc then return npc end
if getnilinstances then for _,v in ipairs(getnilinstances())do if v.Name==name then return v end end end
end
local function mirageTop()
local island=mystic()
for _,d in ipairs(island and island:GetDescendants()or{})do
if d:IsA("MeshPart")and d.MeshId==C.MIRAGE_TOP_MESH then return d end
end
end
local function mirageGear()
local island=mystic()
for _,d in ipairs(island and island:GetDescendants()or{})do
if d:IsA("MeshPart")and d.MeshId==C.MIRAGE_GEAR_MESH then return d end
end
end
function EV.mirageStatus()
if EV.sea~=3 then return"só existe no Sea 3"end
if not mystic()then return"Mirage Island: não está neste servidor"end
local top,gear=mirageTop(),mirageGear()
local _,_,root=body()
local far=top and root and math.floor((top.Position-root.Position).Magnitude)
return string.format("Mirage Island: presente | topo: %s | Blue Gear: %s",far and(far.." studs")or"não achado",gear and"visível"or"não achada")
end
function EV.travelTo(kind)
if not mystic()then say("Mirage Island não está neste servidor")return end
local target,offset=nil,Vector3.zero
if kind=="top"then target,offset=mirageTop(),C.MIRAGE_TOP_OFFSET
elseif kind=="gear"then target,offset=mirageGear(),C.MIRAGE_GEAR_OFFSET
else
local npc=findNpc("Advanced Fruit Dealer")
target=npc and npc:FindFirstChild("HumanoidRootPart")
end
if not target then say("destino da Mirage Island não encontrado ("..kind..")")return end
local shift=(target.CFrame*CFrame.new(offset)).Position-target.Position
EV.manual={kind=kind,target=target,offset=shift,since=os.clock()}
end
function EV.cancelTravel()EV.manual=nil fly.goal=nil end
function EV.hopServer(label,flag)
fly.goal,fly.look=nil,nil
if EV.hopping then return end
local okCombat,inCombat=pcall(function()local c=LP.PlayerGui.Main.InCombat return c.Visible and c.Bottom.Visible end)
if okCombat and inCombat then say(label..": em combate, esperando sair para trocar de servidor")return end
EV.hopping=true
say(label..": alvo não está neste servidor, buscando outro...")
task.spawn(function()
local ok,err=pcall(function()
local list,listErr=HOP.candidates()
if not state.alive or not EV.on[flag]then return end
if#list==0 then
if#HOP.visited>1 then HOP.visited,HOP.seen={},{}HOP.mark(game.JobId)HOP.save()end
say(label..": sem candidatos ("..tostring(listErr or"lista vazia").."); tentando de novo")
return
end
HOP.hops=HOP.hops+1
HOP.go(list[math.random(1,#list)])
say(label..": teleporte enviado")
end)
if not ok then say("ERRO "..label..": "..tostring(err))end
for _=1,HOP.RETRY_WAIT do
if not state.alive then break end
if HOP.failFlag then HOP.failFlag=false break end
task.wait(1)
end
EV.hopping=false
end)
end
function EV.hopElite()EV.hopServer("Elite Hop","eliteHop")end
do
local function hasTool(name)
local char,backpack=LP.Character,LP:FindFirstChildOfClass("Backpack")
return(char and char:FindFirstChild(name))or(backpack and backpack:FindFirstChild(name))or nil
end
local function stripTitle(n)
local t=tostring(n)
t=t:gsub(" %pLv%. %d+%p","")
t=t:gsub(" %pRaid Boss%p","")
t=t:gsub(" %pBoss%p","")
return t
end
local function bossByName(name)
local folders={RS}
local enemiesFolder=workspace:FindFirstChild("Enemies")
if enemiesFolder then table.insert(folders,enemiesFolder)end
for _,folder in ipairs(folders)do
for _,v in ipairs(folder:GetChildren())do
if stripTitle(v.Name)==name then
local hu=v:FindFirstChildOfClass("Humanoid")
if hu and hu.Health>0 then return v end
end
end
end
end
local function dist(inst,root)
local ok,d=pcall(function()return(inst.Position-root.Position).Magnitude end)
return ok and d or math.huge
end
function EV.inDim(name,root)
local map=workspace:FindFirstChild("Map")
local dim=map and map:FindFirstChild(name)
local spawnPart=dim and dim:FindFirstChild("Spawn")
return spawnPart~=nil and(spawnPart.Position-root.Position).Magnitude<=1000
end
local function progressCDK()
if not commF then return nil end
local ok,res=pcall(function()return commF:InvokeServer("CDKQuest","Progress","Good")end)
if ok and type(res)=="table"then return res end
end
local function stageCDK(root,dry)
if EV.sea~=3 then return"none","só existe no Sea 3"end
if EV.owns("Cursed Dual Katana")then return"owned"end
if not EV.owns("Tushita")or not EV.owns("Yama")then return"none",EV.inv and"falta Tushita e/ou Yama no inventário"or"não consegui ler o inventário (GetAllItemValues)"end
local p=progressCDK()
if not p then return"unknown","resposta inválida de CDKQuest Progress"end
local good,evil=p.Good or 666,p.Evil or 666
if good==-2 or good==4 then EV.cdkYama=true end
if not dry and os.clock()>=(EV.cdkTrialAt or 0)then
EV.cdkTrialAt=os.clock()+3
local side=(good==4 and evil==4)and"Boss"or(EV.cdkYama and"Evil"or"Good")
task.spawn(function()pcall(function()
if tostring(commF:InvokeServer("CDKQuest","OpenDoor"))~="opened"then
commF:InvokeServer("CDKQuest","OpenDoor")
commF:InvokeServer("CDKQuest","OpenDoor",true)
end
if side=="Boss"then commF:InvokeServer("CDKQuest","StartTrial",side)return end
local progress=commF:InvokeServer("CDKQuest","Progress")
if type(progress)=="table"and progress.Finished==nil then commF:InvokeServer("CDKQuest","StartTrial",side)end
end)end)
end
if good==4 and evil==3 then return"pedestal","Pedestal2"end
if good==3 and evil==4 then return"pedestal","Pedestal1"end
if evil==4 and good==4 then return"final"end
if good~=-2 then
if EV.inDim("HeavenlyDimension",root)then return"tushitaDim"end
if good==-3 or good==-4 then return"tushitaEasy",good end
if good==-5 and(bossByName("Cake Queen")or EV.on.cdkHop)then return"cakeQueen"end
else
if EV.inDim("HellDimension",root)then return"yamaDim"end
if evil==-3 or evil==-4 then return"yamaEasy",evil end
if evil==-5 or bossByName("Soul Reaper")or hasTool("Hallow Essence")then return"soulReaper"end
end
return"none",string.format("sem etapa reconhecida (Good=%s Evil=%s)",tostring(good),tostring(evil))
end
function EV.owns(name)
if hasTool(name)then return true end
if commF and os.clock()>=(EV.invAt or 0)then
EV.invAt=os.clock()+5
local ok,inv=pcall(function()return env.AutoBonesItems()end)
if ok and type(inv)=="table"then
local set={}
for _,item in pairs(inv)do if type(item)=="table"and item.Name then set[item.Name]=true end end
EV.inv=set
end
end
return EV.inv~=nil and EV.inv[name]==true
end
EV.CDK_SWORD={tushitaDim="Tushita",tushitaEasy="Tushita",cakeQueen="Tushita",yamaDim="Yama",yamaEasy="Yama",soulReaper="Yama",pedestal="any",final="any"}
EV.LOAD_POINT=Vector3.new(-220.47975158691406,5.787993431091309,5324.3720703125)
function EV.cdkEquip(stage,char,hum,root)
local name=EV.CDK_SWORD[stage]
if not name then return true end
if name=="any"then name=hasTool("Tushita")and"Tushita"or"Yama"end
local tool=hasTool(name)
if tool then
EV.loadTries=0
if tool.Parent~=char then hum:EquipTool(tool)end
return true
end
if(EV.LOAD_POINT-root.Position).Magnitude>5 then
fly.goal,fly.look=EV.LOAD_POINT,nil
say("CDK: indo ao ponto de carregar a "..name)
return false
end
fly.goal=nil
if os.clock()>=(EV.loadAt or 0)then
EV.loadAt=os.clock()+4
EV.loadTries=(EV.loadTries or 0)+1
local ok,result=pcall(function()return commF:InvokeServer("LoadItem",name)end)
say("CDK: LoadItem "..name.." => "..tostring(result)..(ok and""or" (ERRO)"))
end
return false
end
function EV.cdkReport()
local _,_,root=body()
if not root then return"sem personagem"end
local stage,info=stageCDK(root,true)
return"etapa: "..stage..(info and(" | "..tostring(info))or"")
end
local function attackOrApproach(m,char,hum,root,label)
local hr=m:FindFirstChild("HumanoidRootPart")
if not hr then say(label..": alvo sem HumanoidRootPart")return end
if m:IsDescendantOf(workspace)then say(label..": "..mobName(m))return fightMob(m,char,hum,root)end
fly.goal,fly.look=hr.Position+Vector3.new(0,50,0),nil
say(label..": indo até "..mobName(m).." (ainda não carregou)")
end
local DK={
CAKE={"Cookie Crafter","Cake Guard","Baking Staff","Head Baker"},
COCOA={"Cocoa Warrior","Chocolate Bar Battler"},
COCOA_NEEDED=10,
}
local function cocoaCount()
if os.clock()>=(EV.dkCocoaAt or 0)then
EV.dkCocoaAt=os.clock()+3
local ok,inv=pcall(function()return env.AutoBonesItems()end)
if ok and type(inv)=="table"then
EV.dkCocoa=0
for _,item in pairs(inv)do
if type(item)=="table"and item.Name=="Conjured Cocoa"then EV.dkCocoa=tonumber(item.Count)or 0 break end
end
end
end
return EV.dkCocoa
end
local function farmMobs(names,char,hum,root,label)
local set={}
for _,n in ipairs(names)do set[n]=true end
local folder=workspace:FindFirstChild("Enemies")
for _,m in ipairs(folder and folder:GetChildren()or{})do
local hu,hr=m:FindFirstChildOfClass("Humanoid"),m:FindFirstChild("HumanoidRootPart")
if set[stripTitle(m.Name)]and hu and hu.Health>0 and hr then return fightMob(m,char,hum,root)end
end
local origin=workspace:FindFirstChild("_WorldOrigin")
local spawns=origin and origin:FindFirstChild("EnemySpawns")
local best,bestD
for _,v in ipairs(spawns and spawns:GetChildren()or{})do
if set[stripTitle(v.Name)]then
local ok,pos=pcall(function()return v:GetPivot().Position end)
if ok then
local d=(pos-root.Position).Magnitude
if not bestD or d<bestD then best,bestD=pos,d end
end
end
end
if best then
fly.goal,fly.look=best+Vector3.new(0,15,0),nil
say(string.format("%s: indo ao spawn (%d studs)",label,math.floor(bestD)))
else
fly.goal=nil
say(label..": nenhum spawn encontrado em _WorldOrigin.EnemySpawns")
end
end
function EV.doughStep(char,hum,root)
local boss=bossByName("Dough King")
if boss then return attackOrApproach(boss,char,hum,root,"Dough King")end
if hasTool("Sweet Chalice")then return farmMobs(DK.CAKE,char,hum,root,"Dough King (mobs do Cake Prince)")end
local cocoa=cocoaCount()
if cocoa==nil then fly.goal=nil say("Dough King: não consegui ler o inventário (GetAllItemValues)")return end
if cocoa>DK.COCOA_NEEDED then
if hasTool("God's Chalice")then
fly.goal=nil
if os.clock()>=(EV.dkNpcAt or 0)then
EV.dkNpcAt=os.clock()+3
local result
pcall(function()result=commF:InvokeServer("SweetChaliceNpc")end)
say("Dough King: SweetChaliceNpc => "..tostring(result))
end
return
end
local m=elite()
if m then return fightElite(m,char,hum,root)end
if EV.on.dkHop then
if os.clock()<EV.hopAfter then say("Dough King: esperando o servidor carregar para procurar elite")return end
return EV.hopServer("Dough King Hop","dkHop")
end
fly.goal=nil
say("Dough King: sem elite neste servidor; ligue o Dough King Hop para trocar de servidor")
return
end
farmMobs(DK.COCOA,char,hum,root,string.format("Dough King (Conjured Cocoa %d/%d)",cocoa,DK.COCOA_NEEDED+1))
end
local GH={
FINAL={"Superhuman","Death Step","Sharkman Karate","Electric Claw","Dragon Talon"},
BUY={["Black Leg"]={"BuyBlackLeg"},["Electro"]={"BuyElectro"},["Fishman Karate"]={"BuyFishmanKarate"},
["Dragon Claw"]={"BlackbeardReward","DragonClaw","2"},["Superhuman"]={"BuySuperhuman"},["Death Step"]={"BuyDeathStep"},
["Sharkman Karate"]={"BuySharkmanKarate"},["Electric Claw"]={"BuyElectricClaw"},["Dragon Talon"]={"BuyDragonTalon"},["Godhuman"]={"BuyGodhuman"}},
PRE={["Superhuman"]={{"Black Leg",300},{"Electro",300},{"Fishman Karate",300},{"Dragon Claw",300}},
["Death Step"]={{"Black Leg",400}},["Sharkman Karate"]={{"Fishman Karate",400}},
["Electric Claw"]={{"Electro",400}},["Dragon Talon"]={{"Dragon Claw",400}}},
MATS={{name="Fish Tail",need=20,sea=3,mobs={"Fishman Raider","Fishman Captain"},pos=Vector3.new(-10993,332,-8940)},
{name="Dragon Scale",need=10,sea=3,mobs={"Dragon Crew Warrior","Dragon Crew Archer"},pos=Vector3.new(6594,383,139)},
{name="Magma Ore",need=20,sea=2,mobs={"Magma Ninja","Lava Pirate"},pos=Vector3.new(-5428,78,-5959)},
{name="Mystic Droplet",need=10,sea=2,mobs={"Water Fighter"},pos=Vector3.new(-3385,239,-10542)}},
done={},
BUYER=Vector3.new(-13774,333,-9879),
}
local function equipStyle(name)
if hasTool(name)then return true end
local args=GH.BUY[name]
pcall(function()commF:InvokeServer(table.unpack(args))end)
task.wait(0.8)
return hasTool(name)~=nil
end
function EV.readMastery()
local ok,map=pcall(function()
local rs=game:GetService("ReplicatedStorage")
local keys=require(rs.ItemReplicationService.KEYS)
local service=require(rs.ItemReplicationService)
local match=require(rs.ItemConfig.Storage).match
local alias={["Water Kung Fu"]="Fishman Karate",["Electric"]="Electro",["Dark Step"]="Black Leg",["Dragon Breath"]="Dragon Claw"}
local out={}
for _,v in pairs(service:GetItems(keys.MASTERY))do
local found=match(v.ItemId)
local item=found and found._ok
if item and item.Display.Category=="Fighting Style"and item.Index.StorageKey then
local key=item.Index.StorageKey
out[string.lower((string.gsub(alias[key]or key," ","")))]=tonumber(v.Value)
end
end
return out
end)
return ok and map or{}
end
local function resolve(name,need)
if(GH.done[name]or 0)>=need then return nil end
local known=EV.mastery and EV.mastery[string.lower((string.gsub(name," ","")))]
if known and known>=need then GH.done[name]=known return nil end
local tool=equipStyle(name)and hasTool(name)
if not tool then
for _,p in ipairs(GH.PRE[name]or{})do
local kind,n,m,r=resolve(p[1],p[2])
if kind then return kind,n,m,r end
end
return"unlock",name
end
local level=tool:FindFirstChild("Level")
if not level then return"manual",name.." (maestria não legível)"end
if level.Value>=need then GH.done[name]=level.Value return nil end
return"train",name,level.Value,need
end
local function inventory()
local ok,inv=pcall(function()return env.AutoBonesItems()end)
if not ok or type(inv)~="table"then return nil end
local count={}
for _,item in pairs(inv)do
if type(item)=="table"and item.Name then count[item.Name]=tonumber(item.Count)or 1 end
end
return count
end
local function farmAt(mat,char,hum,root,label)
local folder=workspace:FindFirstChild("Enemies")
for _,m in ipairs(folder and folder:GetChildren()or{})do
local hu=m:FindFirstChildOfClass("Humanoid")
if table.find(mat.mobs,stripTitle(m.Name))and hu and hu.Health>0 and m:FindFirstChild("HumanoidRootPart")then return fightMob(m,char,hum,root)end
end
if(mat.pos-root.Position).Magnitude>800 then fly.goal,fly.look=mat.pos,nil say(label)return end
farmMobs(mat.mobs,char,hum,root,label)
end
GH.PRICE={["Black Leg"]={b=150000},["Electro"]={b=500000},["Fishman Karate"]={b=750000},["Dragon Claw"]={f=1500},
["Superhuman"]={b=3000000},["Death Step"]={b=2500000,f=5000},["Sharkman Karate"]={b=2500000,f=5000},
["Electric Claw"]={b=2500000,f=5000},["Dragon Talon"]={b=2500000,f=5000}}
GH.SELLERS={
["Black Leg"]={[2]=Vector3.new(-4754,35,-4849),[3]=Vector3.new(-5045,372,-3178)},
["Electro"]={[2]=Vector3.new(-4864,35,-4765),[3]=Vector3.new(-4994,315,-3201)},
["Fishman Karate"]={[2]=Vector3.new(-4957,35,-4668),[3]=Vector3.new(-5022,372,-3187)},
["Dragon Claw"]={[2]=Vector3.new(702,187,653),[3]=Vector3.new(-4980,372,-3205)},
["Superhuman"]={[2]=Vector3.new(1379,247,-5190),[3]=Vector3.new(-5004,372,-3194)},
["Death Step"]={[2]=Vector3.new(6356,296,-6763)},
["Sharkman Karate"]={[2]=Vector3.new(-2602,239,-10317)},
["Electric Claw"]={[3]=Vector3.new(-10371,331,-10131)},
["Dragon Talon"]={[3]=Vector3.new(5661,1210,863)},
}
GH.CLAW_POINT=Vector3.new(-12550,336,-7510)
GH.RAID_POINT=Vector3.new(-5018,315,-2828)
function EV.currency(name)
local data=LP:FindFirstChild("Data")
local value=data and data:FindFirstChild(name)
return value and value.Value or 0
end
function EV.godTravel(sea,text)
if os.clock()<(EV.godTravelAt or 0)then return end
EV.godTravelAt=os.clock()+20
say(text)
pcall(function()commF:InvokeServer(sea==2 and"TravelDressrosa"or"TravelZou")end)
end
function EV.boneNames()
local names={}
for name in pairs(MOBS)do table.insert(names,name)end
return names
end
function EV.godBeli(need,char,hum,root)
local label=string.format("Godhuman: farmando beli %d/%d",EV.currency("Beli"),need)
if EV.sea==3 then farmAt({mobs=EV.boneNames(),pos=Vector3.new(-9495.68,453.6,5977.35)},char,hum,root,label)
else farmAt(GH.MATS[4],char,hum,root,label)end
end
function EV.godRaidStop()
local saved=EV.godRaid
if not saved then return end
EV.godRaid=nil
setRaid(false)
state.raidBuy,state.raidStart,state.raidRepeat,state.raidFruit=saved.buy,saved.start,saved.again,saved.fruit
end
function EV.godFrags(need,root)
if EV.sea~=3 then fly.goal=nil EV.godTravel(3,"Godhuman: indo ao Sea 3 para as raids")return end
if(GH.RAID_POINT-root.Position).Magnitude>20 then
fly.goal,fly.look=GH.RAID_POINT,nil
say("Godhuman: indo à sala da raid")
return
end
fly.goal=nil
EV.godRaid={need=need,idle=os.clock(),buy=state.raidBuy,start=state.raidStart,again=state.raidRepeat,fruit=state.raidFruit}
state.raidBuy,state.raidStart,state.raidRepeat,state.raidFruit=true,true,true,false
state.bought=false
setRaid(true)
end
function EV.godRaidWatch(root)
local saved=EV.godRaid
if not saved then return false end
local _,nearest=islands(root.Position)
local inRaid=nearest<=RAID.RADIUS or raidTimer()
if inRaid then saved.idle=os.clock()end
local have=EV.currency("Fragments")
if not inRaid and have>=saved.need then EV.godRaidStop()EV.godAt=0 return true end
if not inRaid and not RAID.hasChip()and os.clock()-saved.idle>60 then state.raidFruit=true end
if not inRaid and(GH.RAID_POINT-root.Position).Magnitude>RAID.RADIUS then EV.godRaidStop()return true end
say(string.format("Godhuman: raid para fragmentos %d/%d",have,saved.need))
return true
end
function EV.godBoss(name,char,hum,root)
local boss=bossByName(name)
if boss then return attackOrApproach(boss,char,hum,root,"Godhuman: "..name)end
fly.goal=nil
if os.clock()<EV.hopAfter then say("Godhuman: esperando o servidor carregar para procurar "..name)
else EV.hopServer("Godhuman "..name,"godhuman")end
end
function EV.godAsk(...)
local args={...}
if os.clock()>=(EV.godAskAt or 0)then
EV.godAskAt=os.clock()+4
local ok,result=pcall(function()return commF:InvokeServer(table.unpack(args))end)
EV.godAnswer=ok and result or nil
end
return EV.godAnswer
end
function EV.godUnlock(name,char,hum,root)
if EV.godName~=name then EV.godName,EV.godAnswer,EV.godAskAt,EV.clawStep=name,nil,0,nil end
if hasTool(name)then EV.godAt=0 return end
local price=GH.PRICE[name]
if price.f and EV.currency("Fragments")<price.f then return EV.godFrags(price.f,root)end
if price.b and EV.currency("Beli")<price.b then return EV.godBeli(price.b,char,hum,root)end
local sellers=GH.SELLERS[name]
local pos=sellers[EV.sea]
if not pos then
fly.goal=nil
local sea=sellers[3]and 3 or 2
return EV.godTravel(sea,"Godhuman: indo ao Sea "..sea.." por "..name)
end
if name=="Death Step"then
if hasTool("Library Key")then EV.godAsk("OpenLibrary")
elseif not EV.godAsk("OpenLibrary")then return EV.godBoss("Awakened Ice Admiral",char,hum,root)end
elseif name=="Sharkman Karate"and not hasTool("Water Key")then
if type(EV.godAsk("BuySharkmanKarate",true))=="string"then return EV.godBoss("Tide Keeper",char,hum,root)end
elseif name=="Electric Claw"and EV.clawStep=="run"then
fly.goal,fly.look=GH.CLAW_POINT,nil
if(GH.CLAW_POINT-root.Position).Magnitude<=6 then EV.clawStep="back"end
say("Godhuman: Electric Claw, correndo até o ponto")
return
elseif name=="Dragon Talon"and EV.talonNeedsEssence and not hasTool("Fire Essence")then
if os.clock()>=(EV.godBoneAt or 0)then
EV.godBoneAt=os.clock()+3
pcall(function()commF:InvokeServer("Bones","Buy",1,1)end)
end
return farmAt({mobs=EV.boneNames(),pos=Vector3.new(-9495.68,453.6,5977.35)},char,hum,root,"Godhuman: farmando Fire Essence")
end
fly.goal,fly.look=pos,nil
if(pos-root.Position).Magnitude>8 then say("Godhuman: indo ao vendedor de "..name)return end
if os.clock()<(EV.godBuyAt or 0)then return end
EV.godBuyAt=os.clock()+4
if name=="Electric Claw"and not EV.clawStep then
pcall(function()commF:InvokeServer("BuyElectricClaw","Start")end)
EV.clawStep="run"
return
end
if name=="Sharkman Karate"or name=="Dragon Talon"then
pcall(function()commF:InvokeServer(GH.BUY[name][1],true)end)
end
if equipStyle(name)then EV.godAt=0 say("Godhuman: "..name.." liberado")return end
if name=="Dragon Talon"then EV.talonNeedsEssence=true end
EV.clawStep=nil
say("Godhuman: servidor recusou "..name..", tentando de novo")
end
function EV.godStep(char,hum,root)
if not commF then say("Godhuman: CommF_ não encontrado")return end
if EV.sea<2 then
fly.goal=nil
EV.godTravel(2,"Godhuman: indo ao Sea 2")
return
end
local melee=table.find(CATEGORIES,"Melee")
if not EV.on.cdk and state.category~=melee then EV.prevGod,state.category=state.category,melee end
if os.clock()>=(EV.godAt or 0)then
EV.godAt=os.clock()+5
local plan,manual=nil,{}
if hasTool("Godhuman")then plan={"owned"}
else
EV.mastery=EV.readMastery()
for _,name in ipairs(GH.FINAL)do
local kind,n,m,need=resolve(name,400)
if kind=="train"then plan={"train",n,m,need}break
elseif kind=="unlock"then plan={"unlock",n}break
elseif kind=="manual"then if not table.find(manual,n)then table.insert(manual,n)end end
end
if not plan then
if#manual>0 then plan={"manual",table.concat(manual,", ")}
else
local count=inventory()
if not count then plan={"wait"}
else
local other
for _,mat in ipairs(GH.MATS)do
local have=count[mat.name]or 0
if have<mat.need then
if mat.sea==EV.sea then plan={"mat",mat,have}break end
other=mat
end
end
if not plan then plan=other and{"travel",other}or{"buy"}end
end
end
end
end
EV.godPlan=plan
end
local plan=EV.godPlan or{"wait"}
local kind=plan[1]
if kind=="owned"then fly.goal=nil say("Godhuman: você já tem")
elseif kind=="train"then
if not equipStyle(plan[2])then EV.godAt=0 return end
local label=string.format("Godhuman: treinando %s (%d/%d)",plan[2],plan[3],plan[4])
if EV.sea==3 then
local names={}
for name in pairs(MOBS)do table.insert(names,name)end
farmAt({mobs=names,pos=Vector3.new(-9495.68,453.6,5977.35)},char,hum,root,label)
else farmAt(GH.MATS[4],char,hum,root,label)end
elseif kind=="manual"then fly.goal=nil say("Godhuman: não consegui ler a maestria: "..plan[2])
elseif kind=="unlock"then EV.godUnlock(plan[2],char,hum,root)
elseif kind=="mat"then
local mat=plan[2]
farmAt(mat,char,hum,root,string.format("Godhuman: %s %d/%d",mat.name,plan[3],mat.need))
elseif kind=="travel"then
fly.goal=nil
if os.clock()>=(EV.godTravelAt or 0)then
EV.godTravelAt=os.clock()+20
say("Godhuman: viajando ao Sea "..plan[2].sea.." por "..plan[2].name.." (execute o script de novo se ele não voltar)")
pcall(function()commF:InvokeServer(plan[2].sea==2 and"TravelDressrosa"or"TravelZou")end)
end
elseif kind=="buy"then
if EV.sea~=3 then
fly.goal=nil
if os.clock()>=(EV.godTravelAt or 0)then
EV.godTravelAt=os.clock()+20
say("Godhuman: materiais prontos, viajando ao Sea 3 para comprar")
pcall(function()commF:InvokeServer("TravelZou")end)
end
elseif EV.currency("Fragments")<5000 then EV.godFrags(5000,root)
elseif EV.currency("Beli")<5000000 then EV.godBeli(5000000,char,hum,root)
else
local buyer=GH.BUYER
fly.goal,fly.look=buyer,nil
local d=(buyer-root.Position).Magnitude
if d>CFG.REACH+10 then say(string.format("Godhuman: indo ao vendedor (%d studs)",math.floor(d)))
elseif pcall(function()commF:InvokeServer("BuyGodhuman",true)end)and equipStyle("Godhuman")then fly.goal=nil say("Godhuman comprado")
else say("Godhuman: no vendedor, mas o servidor recusou a compra")end
end
else fly.goal=nil say("Godhuman: lendo dados")end
end
EV.EXION={
RADIUS=1000,
DEALERS={Vector3.new(-4602.5107421875,16.446542739868164,-2880.998046875),
Vector3.new(4001.185302734375,10.089399337768555,-2654.86328125),
Vector3.new(-9530.763671875,7.245208740234375,-8375.5087890625)},
FOREST=Vector3.new(-13223.521484375,428.1938171386719,-7766.06787109375),
CASTLE=Vector3.new(-5539.3115234375,313.800537109375,-2972.372314453125),
ALTAR=Vector3.new(-8932.322265625,146.83154296875,6062.55078125),
FINAL=Vector3.new(-12318.193359375,601.9518432617188,-6538.662109375),
HAZE={
["Pirate Millionaire"]=Vector3.new(-712.8272705078125,98.5770492553711,5711.9541015625),
["Pistol Billionaire"]=Vector3.new(-723.4331665039062,147.42906188964844,5931.9931640625),
["Dragon Crew Warrior"]=Vector3.new(7021.50439453125,55.76270294189453,-730.1290893554688),
["Dragon Crew Archer"]=Vector3.new(6625,378,244),
["Female Islander"]=Vector3.new(4692.7939453125,797.9766845703125,858.8480224609375),
["Venomous Assailant"]=Vector3.new(4902,670,39),
["Marine Commodore"]=Vector3.new(2401,123,-7589),
["Marine Rear Admiral"]=Vector3.new(3588,229,-7085),
["Fishman Raider"]=Vector3.new(-10941,332,-8760),
["Fishman Captain"]=Vector3.new(-11035,332,-9087),
["Forest Pirate"]=Vector3.new(-13446,413,-7760),
["Mythological Pirate"]=Vector3.new(-13510,584,-6987),
["Jungle Pirate"]=Vector3.new(-11778,426,-10592),
["Musketeer Pirate"]=Vector3.new(-13282,496,-9565),
["Reborn Skeleton"]=Vector3.new(-8764,142,5963),
["Living Zombie"]=Vector3.new(-10227,421,6161),
["Demonic Soul"]=Vector3.new(-9579,6,6194),
["Posessed Mummy"]=Vector3.new(-9579,6,6194),
["Peanut Scout"]=Vector3.new(-1993,187,-10103),
["Peanut President"]=Vector3.new(-2215,159,-10474),
["Ice Cream Chef"]=Vector3.new(-877,118,-11032),
["Ice Cream Commander"]=Vector3.new(-877,118,-11032),
["Cookie Crafter"]=Vector3.new(-2021,38,-12028),
["Cake Guard"]=Vector3.new(-2024,38,-12026),
["Baking Staff"]=Vector3.new(-1932,38,-12848),
["Head Baker"]=Vector3.new(-1932,38,-12848),
["Cocoa Warrior"]=Vector3.new(95,73,-12309),
["Chocolate Bar Battler"]=Vector3.new(647,42,-12401),
["Sweet Thief"]=Vector3.new(116,36,-12478),
["Candy Rebel"]=Vector3.new(47,61,-12889),
["Ghost"]=Vector3.new(5251,5,1111)},
}
function EV.enemyNear(center,radius)
local folder=workspace:FindFirstChild("Enemies")
for _,m in ipairs(folder and folder:GetChildren()or{})do
local hu,hr=m:FindFirstChildOfClass("Humanoid"),m:FindFirstChild("HumanoidRootPart")
if hu and hr and hu.Health>0 and(hr.Position-center).Magnitude<=radius then return m end
end
end
function EV.exionDim(char,hum,root,dimName,label)
local map=workspace:FindFirstChild("Map")
local dim=map and map:FindFirstChild(dimName)
if not dim then fly.goal=nil say(label..": dimensão ainda não carregou")return end
local heaven=dimName=="HeavenlyDimension"
local exit=dim:FindFirstChild("Exit")
local count=exit and #exit:GetChildren()or 0
if exit and(heaven and count==2 or not heaven and count>=2)then
fly.goal=nil
root.CFrame=exit.CFrame
say(label..": saindo da dimensão")
return
end
local mob=EV.enemyNear(root.Position,300)
if mob then return fightMob(mob,char,hum,root)end
for index=1,3 do
local torch=dim:FindFirstChild("Torch"..index)
if not torch then fly.goal=nil say(label..": Torch"..index.." ainda não carregou")return end
local prompt=torch:FindFirstChildWhichIsA("ProximityPrompt",true)
if prompt and prompt.Enabled then
local pos=torch:GetPivot().Position
fly.goal,fly.look=pos,nil
if(pos-root.Position).Magnitude>8 then say(label..": indo à tocha "..index)return end
if not fireproximityprompt then say(label..": executor sem fireproximityprompt")return end
if os.clock()>=(EV.cdkTorchAt or 0)then
EV.cdkTorchAt=os.clock()+1
pcall(fireproximityprompt,prompt)
end
say(label..": acendendo tocha "..index)
return
end
end
fly.goal=nil
say(label..": sem tocha ativa, esperando mobs ou a saída")
end
function EV.exionBoats(root)
local index=EV.cdkDealer or 1
local pos=EV.EXION.DEALERS[index]
fly.goal,fly.look=pos,nil
if(pos-root.Position).Magnitude>3 and not EV.cdkBusy then say("CDK Tushita -3: indo ao barco "..index.."/3")return end
say("CDK Tushita -3: BoatQuest no barco "..index.."/3")
if EV.cdkBusy then return end
EV.cdkBusy=true
task.spawn(function()
local ok,err=pcall(function()
task.wait(0.7)
if not EV.on.cdk then return end
local npcs=workspace:FindFirstChild("NPCs")
local npc=npcs and npcs:FindFirstChild("Luxury Boat Dealer")
commF:InvokeServer("CDKQuest","BoatQuest",npc,"Check")
task.wait(0.5)
commF:InvokeServer("CDKQuest","BoatQuest",npc)
task.wait(1)
EV.cdkDealer=index%3+1
end)
if not ok then warn("CDK BoatQuest: "..tostring(err))end
EV.cdkBusy=false
end)
end
function EV.exionRaid(char,hum,root)
local castle=EV.EXION.CASTLE
if not EV.cdkAtCastle and(castle-root.Position).Magnitude>500 then
fly.goal,fly.look=castle,nil
say("CDK Tushita -4: indo ao Castle on the Sea")
return
end
EV.cdkAtCastle=true
local mob=EV.enemyNear(root.Position,2000)
if mob then return fightMob(mob,char,hum,root)end
EV.cdkAtCastle=false
fly.goal,fly.look=castle,nil
say("CDK Tushita -4: esperando a pirate raid")
end
function EV.exionForest(root)
local folder=workspace:FindFirstChild("Enemies")
local mob=folder and folder:FindFirstChild("Forest Pirate")
local hr=mob and mob:FindFirstChild("HumanoidRootPart")
fly.goal,fly.look=hr and hr.Position or EV.EXION.FOREST,nil
say("CDK Yama -3: encostando no Forest Pirate")
end
function EV.exionHaze(char,hum,root)
local haze=LP:FindFirstChild("QuestHaze")
if not haze then fly.goal=nil say("CDK Yama -4: QuestHaze não encontrado")return end
local folder=workspace:FindFirstChild("Enemies")
for _,m in ipairs(folder and folder:GetChildren()or{})do
local hu=m:FindFirstChildOfClass("Humanoid")
if m:FindFirstChild("HazeESP")and m:FindFirstChild("HumanoidRootPart")and hu and hu.Health>0 then return fightMob(m,char,hum,root)end
end
local spawns=game:GetService("ReplicatedStorage"):FindFirstChild("FortBuilderReplicatedSpawnPositionsFolder")
for _,entry in ipairs(haze:GetChildren())do
if entry.Value>0 then
local marker=spawns and spawns:FindFirstChild(entry.Name)
if marker then
fly.goal,fly.look=marker:GetPivot().Position+Vector3.new(0,15,0),nil
say("CDK Yama -4: indo até "..entry.Name)
return
end
for name,pos in pairs(EV.EXION.HAZE)do
if string.find(name,entry.Name,1,true)then
fly.goal,fly.look=pos,nil
say("CDK Yama -4: indo até "..name)
return
end
end
end
end
fly.goal=nil
say("CDK Yama -4: sem posição para os mobs restantes")
end
function EV.exionSoul(char,hum,root)
local boss=bossByName("Soul Reaper")
if boss then
local hr=boss:FindFirstChild("HumanoidRootPart")
if not hr then return end
local loaded=boss:IsDescendantOf(workspace)
fly.goal,fly.look=hr.Position+Vector3.new(0,loaded and 2 or 50,loaded and -0.5 or 0),nil
say("CDK Soul Reaper: indo até o boss")
return
end
local essence=hasTool("Hallow Essence")
if essence then
fly.goal,fly.look=EV.EXION.ALTAR,nil
if(EV.EXION.ALTAR-root.Position).Magnitude<=8 then
if essence.Parent~=char then hum:EquipTool(essence)
elseif firetouchinterest and os.clock()>=(EV.cdkSummonAt or 0)then
EV.cdkSummonAt=os.clock()+3
local map=workspace:FindFirstChild("Map")
local castle=map and map:FindFirstChild("Haunted Castle")
local summoner=castle and castle:FindFirstChild("Summoner")
local detection=summoner and summoner:FindFirstChild("Detection")
if detection then pcall(function()firetouchinterest(root,detection,0)firetouchinterest(root,detection,1)end)end
end
end
say("CDK: invocando o Soul Reaper com a Hallow Essence")
return
end
if os.clock()>=(EV.cdkBoneAt or 0)then
EV.cdkBoneAt=os.clock()+3
task.spawn(function()pcall(function()commF:InvokeServer("Bones","Buy",1,1)end)end)
end
local names={}
for name in pairs(MOBS)do table.insert(names,name)end
farmMobs(names,char,hum,root,"CDK: farm de Bones para Hallow Essence")
end
function EV.exionPrompt(root,part,label)
fly.goal,fly.look=part.Position,nil
local prompt=part:FindFirstChild("ProximityPrompt")
if(part.Position-root.Position).Magnitude<=10 and prompt and fireproximityprompt and os.clock()>=(EV.cdkPromptAt or 0)then
EV.cdkPromptAt=os.clock()+5
pcall(fireproximityprompt,prompt)
end
say(label)
end
function EV.exionFinal(char,hum,root)
local map=workspace:FindFirstChild("Map")
local turtle=map and map:FindFirstChild("Turtle")
local cursed=turtle and turtle:FindFirstChild("Cursed")
local p1=cursed and cursed:FindFirstChild("Pedestal1")
local pp=p1 and p1:FindFirstChild("ProximityPrompt")
if pp and pp.Enabled then return EV.exionPrompt(root,p1,"CDK final: ativando o Pedestal1")end
local p3,gem=cursed and cursed:FindFirstChild("Pedestal3"),cursed and cursed:FindFirstChild("PlacedGem")
if p3 and gem and gem.Transparency~=0 then return EV.exionPrompt(root,p3,"CDK final: ativando o Pedestal3")end
local boss=bossByName("Cursed Skeleton Boss")
if boss then return attackOrApproach(boss,char,hum,root,"CDK final")end
local door=cursed and cursed:FindFirstChild("BossDoor")
if(EV.EXION.FINAL-root.Position).Magnitude<=6 then EV.cdkFinalAt=EV.cdkFinalAt or os.clock()end
if door and EV.cdkFinalAt and os.clock()-EV.cdkFinalAt>=0.5 then
fly.goal,fly.look=door.Position,nil
if(door.Position-root.Position).Magnitude<=6 then EV.cdkFinalAt=nil end
say("CDK final: indo à porta do boss")
else
fly.goal,fly.look=EV.EXION.FINAL,nil
say("CDK final: indo ao ponto do boss")
end
end
function EV.cdkStep(char,hum,root)
if os.clock()>=(EV.cdkAt or 0)then
EV.cdkAt=os.clock()+1.5
EV.cdkStage,EV.cdkInfo=stageCDK(root)
end
local stage,info=EV.cdkStage,EV.cdkInfo
local key=tostring(stage)..":"..tostring(info)
if key~=EV.cdkKey then
EV.cdkKey=key
EV.cdkTorchAt,EV.cdkDealer,EV.cdkAtCastle,EV.cdkFinalAt=nil,nil,nil,nil
end
EV.cdkWait=not EV.cdkEquip(stage,char,hum,root)
if EV.cdkWait then return end
if stage=="owned"then fly.goal=nil say("CDK: você já tem a Cursed Dual Katana")
elseif stage=="none"or stage=="unknown"or not stage then fly.goal=nil say("CDK: "..tostring(info or"aguardando"))
elseif stage=="pedestal"then
local map=workspace:FindFirstChild("Map")
local turtle=map and map:FindFirstChild("Turtle")
local cursed=turtle and turtle:FindFirstChild("Cursed")
local ped=cursed and cursed:FindFirstChild(info)
if ped and ped:IsA("BasePart")then return EV.exionPrompt(root,ped,"CDK: ativando "..info)end
fly.goal=turtle and turtle:GetPivot().Position+Vector3.new(0,50,0)or nil
say("CDK: procurando "..tostring(info).." em Turtle/Cursed")
elseif stage=="final"then EV.exionFinal(char,hum,root)
elseif stage=="tushitaDim"then EV.exionDim(char,hum,root,"HeavenlyDimension","CDK Tushita")
elseif stage=="yamaDim"then EV.exionDim(char,hum,root,"HellDimension","CDK Yama")
elseif stage=="cakeQueen"then
local boss=bossByName("Cake Queen")
if boss then attackOrApproach(boss,char,hum,root,"CDK Cake Queen")
elseif os.clock()<EV.hopAfter then say("CDK: esperando o servidor carregar para procurar a Cake Queen")
else EV.hopServer("CDK Hop","cdkHop")end
elseif stage=="tushitaEasy"then
if info==-4 then EV.exionRaid(char,hum,root)else EV.exionBoats(root)end
elseif stage=="yamaEasy"then
if info==-3 then EV.exionForest(root)else EV.exionHaze(char,hum,root)end
elseif stage=="soulReaper"then EV.exionSoul(char,hum,root)
end
end
end
local FF={
RANDOM_BONE_ARGS={"Bones","Buy",1,1},
RANDOM_BONE_DELAY=0.5,
YAMA_ELITE_MIN=30,
TUSHITA_WAIT=Vector3.new(-10238.875976563,389.7912902832,-9549.7939453125),
HOLY_ROUTE={Vector3.new(-10752,417,-9366),Vector3.new(-11672,334,-9474),Vector3.new(-12132,521,-10655),Vector3.new(-13336,486,-6985),Vector3.new(-13489,332,-7925)},
HOLY_REACH=10,HOLY_PAUSE=1,
DOOR_ARG=Vector3.new(28286.35546875,14895.3017578125,102.62469482421875),
DOOR_POS={
Human=Vector3.new(29221.822265625,14890.9755859375,-205.99114990234375),
Skypiea=Vector3.new(28960.158203125,14919.6240234375,235.03948974609375),
Fishman=Vector3.new(28231.17578125,14890.9755859375,-211.64173889160156),
Cyborg=Vector3.new(28502.681640625,14895.9755859375,-423.7279357910156),
Ghoul=Vector3.new(28674.244140625,14890.6767578125,445.4310607910156),
Mink=Vector3.new(29012.341796875,14890.9755859375,-380.1492614746094)},
DOOR_TIMEOUT=180,
TRIAL_CYBORG=Vector3.new(28654,14898.7832,-30),
TRIAL_SKY_PART="snowisland_Cylinder.081",
TRIAL_FISH_HOVER=Vector3.new(0,20,0),
}
EV.aux={randomBone=false,kitsuneEsp=false}
local function raceName()
local data=LP:FindFirstChild("Data")
local r=data and data:FindFirstChild("Race")
local ok,v=pcall(function()return r and r.Value end)
return ok and v or nil
end
local function goNear(root,pos,reach)
fly.goal,fly.look=pos,nil
return(pos-root.Position).Magnitude<=(reach or CFG.REACH)
end
local function kitsuneLocation()
local origin=workspace:FindFirstChild("_WorldOrigin")
local locations=origin and origin:FindFirstChild("Locations")
return locations and locations:FindFirstChild("Kitsune Island")
end
function EV.kitsuneStatus()
return kitsuneLocation()and"Kitsune Island: sim"or"Kitsune Island: não"
end
local function nearestEnemy(root)
local folder=workspace:FindFirstChild("Enemies")
local best,bestD
for _,v in ipairs(folder and folder:GetDescendants()or{})do
if v:IsA("Humanoid")and v.Health>0 then
local m=v.Parent
local hr=m and m:FindFirstChild("HumanoidRootPart")
if hr then
local d=(hr.Position-root.Position).Magnitude
if not bestD or d<bestD then best,bestD=m,d end
end
end
end
return best
end
local function findDescendantPart(container,name)
for _,v in ipairs(container and container:GetDescendants()or{})do
if v:IsA("BasePart")and v.Name==name then return v end
end
end
function EV.faiStep(char,hum,root,on)
if on.holy then
local route=FF.HOLY_ROUTE
do
local okq,live=pcall(function()
local torches=workspace.Map.Turtle.QuestTorches
local list={}
for i=1,5 do list[i]=torches["Torch"..i]:GetPivot().Position+Vector3.new(0,5,0)end
return list
end)
if okq and live then route=live end
end
EV.holyIdx=EV.holyIdx or 1
if os.clock()<(EV.holyUntil or 0)then fly.goal=nil say("Holy Torch: pausa na tocha "..EV.holyIdx)return true end
if goNear(root,route[EV.holyIdx],FF.HOLY_REACH)then
EV.holyIdx=EV.holyIdx%#route+1
EV.holyUntil=os.clock()+FF.HOLY_PAUSE
else say(string.format("Holy Torch: indo ao ponto %d/%d",EV.holyIdx,#route))end
return true
end
if on.tushita and not hasTool("Tushita")then
local map=workspace:FindFirstChild("Map")
local turtle=map and map:FindFirstChild("Turtle")
if turtle and turtle:FindFirstChild("TushitaGate")then fly.goal=nil say("Tushita: Longma já foi derrotada; use o Auto Holy Torch")return false end
local m=bossByName("Longma")
if m then attackOrApproach(m,char,hum,root,"Tushita (Longma)")
else goNear(root,FF.TUSHITA_WAIT)say("Tushita: Longma não está no servidor, esperando no ponto do Fai Fao")end
return true
end
if on.yama and not hasTool("Yama")then
if type(fireclickdetector)~="function"or not commF then say("Yama: falta fireclickdetector ou CommF_")return false end
if os.clock()>=(EV.yamaAt or 0)then
EV.yamaAt=os.clock()+2
task.spawn(function()
local ok,res=pcall(function()return commF:InvokeServer("EliteHunter","Progress")end)
EV.yamaProgress=ok and tonumber(res)or nil
if EV.yamaProgress and EV.yamaProgress>=FF.YAMA_ELITE_MIN then
local okc,err=pcall(function()local katana=workspace.Map.Waterfall.SealedKatana local part=katana:FindFirstChild("Hitbox")or katana:FindFirstChild("Handle")fireclickdetector(part.ClickDetector)end)
if not okc then EV.yamaErr=tostring(err)else EV.yamaErr=nil end
end
end)
end
local p=EV.yamaProgress
if p and p>=FF.YAMA_ELITE_MIN then
say("Yama: clicando em Map.Waterfall.SealedKatana"..(EV.yamaErr and(" (ERRO: "..EV.yamaErr..")")or""))
return true
end
say(string.format("Yama: Elite Hunter %s/%d (ligue o Auto Elite Hunter)",tostring(p or"?"),FF.YAMA_ELITE_MIN))
return false
end
if on.raceDoor then
local pos=FF.DOOR_POS[raceName()]
if not pos then EV.on.raceDoor=false say("Race Door: raça não reconhecida ("..tostring(raceName())..")")return false end
if not EV.doorSince then
EV.doorSince=os.clock()
if commF then task.spawn(function()pcall(function()commF:InvokeServer("requestEntrance",FF.DOOR_ARG)end)end)end
end
if goNear(root,pos)or os.clock()-EV.doorSince>FF.DOOR_TIMEOUT then
EV.on.raceDoor=false EV.doorSince=nil fly.goal=nil
say("Race Door: chegou (ou tempo esgotado)")
return false
end
say(string.format("Race Door: voando %d studs",math.floor((pos-root.Position).Magnitude)))
return true
end
if on.trial then
local race=raceName()
if race=="Human"or race=="Ghoul"then
local m=nearestEnemy(root)
if m then fightMob(m,char,hum,root)else fly.goal=nil say("Trial "..race..": nenhum inimigo vivo")end
elseif race=="Skypiea"then
local map=workspace:FindFirstChild("Map")
local sky=map and map:FindFirstChild("SkyTrial")
local part=findDescendantPart(sky and sky:FindFirstChild("Model"),FF.TRIAL_SKY_PART)
if part then goNear(root,part.Position)say("Trial Skypiea: indo à ilha")else fly.goal=nil say("Trial Skypiea: Map.SkyTrial.Model não carregou")end
elseif race=="Fishman"then
local folder=workspace:FindFirstChild("SeaBeasts")
local beast=folder and folder:FindFirstChild("SeaBeast1")
local hr=beast and findDescendantPart(beast,"HumanoidRootPart")
if hr then goNear(root,hr.Position+FF.TRIAL_FISH_HOVER)pcall(castSkill)say("Trial Fishman: atacando SeaBeast1")
else fly.goal=nil say("Trial Fishman: SeaBeasts.SeaBeast1 não encontrado")end
elseif race=="Cyborg"then
goNear(root,FF.TRIAL_CYBORG)say("Trial Cyborg: indo ao ponto")
elseif race=="Mink"then
if not EV.minkStart or not EV.minkStart.Parent or os.clock()>=(EV.minkAt or 0)then
EV.minkAt=os.clock()+2
EV.minkStart=findDescendantPart(workspace,"StartPoint")
end
if EV.minkStart then goNear(root,EV.minkStart.Position+Vector3.new(0,10,0))say("Trial Mink: indo ao StartPoint")
else fly.goal=nil say("Trial Mink: StartPoint não encontrado")end
else fly.goal=nil say("Trial: raça não reconhecida ("..tostring(race)..")")end
return true
end
if on.azure then
local ember=workspace:FindFirstChild("EmberTemplate")
local part=ember and ember:FindFirstChild("Part")
if workspace:FindFirstChild("AttachedAzureEmber")and part then goNear(root,part.Position)say("Azure Ember: indo coletar")return true end
end
if on.kitsuneTween then
local map=workspace:FindFirstChild("Map")
local isl=map and map:FindFirstChild("KitsuneIsland")
local active=isl and isl:FindFirstChild("ShrineActive")
for _,v in ipairs(active and active:GetDescendants()or{})do
if v:IsA("BasePart")and string.find(v.Name,"NeonShrinePart")then goNear(root,v.Position+Vector3.new(0,10,0))say("Kitsune: indo ao santuário")return true end
end
end
return false
end
task.spawn(function()
while state.alive do
if EV.aux.randomBone and commF then
local ok,n=pcall(function()return commF:InvokeServer("Bones","Check")end)
n=ok and tonumber(n)or nil
if n and n>0 then pcall(function()commF:InvokeServer(table.unpack(FF.RANDOM_BONE_ARGS))end)end
end
task.wait(FF.RANDOM_BONE_DELAY)
end
end)
local function clearKitsuneEsp()
local loc=kitsuneLocation()
local bill=loc and loc:FindFirstChild("NameEsp")
if bill then bill:Destroy()end
end
function EV.cleanupExtras()
EV.aux.randomBone,EV.aux.kitsuneEsp=false,false
EV.holyIdx,EV.holyUntil,EV.doorSince,EV.yamaAt=nil,nil,nil,nil
EV.saberStarted,EV.saberData,EV.saberAt=nil,nil,nil
EV.sgData,EV.sgAt,EV.sgKill=nil,nil,nil
if EV.progReset then EV.progReset()end
pcall(clearKitsuneEsp)
end
task.spawn(function()
while state.alive do
pcall(function()
if EV.aux.kitsuneEsp then
local loc=kitsuneLocation()
if loc then
local bill=loc:FindFirstChild("NameEsp")
if not bill then
bill=Instance.new("BillboardGui")
bill.Name="NameEsp"
bill.ExtentsOffset=Vector3.new(0,1,0)
bill.Size=UDim2.new(1,200,1,30)
bill.Adornee=loc
bill.AlwaysOnTop=true
local label=Instance.new("TextLabel")
label.Font=Enum.Font.Code
label.TextSize=14
label.TextWrapped=true
label.Size=UDim2.new(1,0,1,0)
label.TextYAlignment=Enum.TextYAlignment.Top
label.BackgroundTransparency=1
label.TextStrokeTransparency=0.5
label.TextColor3=Color3.fromRGB(80,245,245)
label.Parent=bill
bill.Parent=loc
end
local head=LP.Character and LP.Character:FindFirstChild("Head")
local label=bill:FindFirstChildOfClass("TextLabel")
if head and label then
label.Text=loc.Name.."\n"..math.floor((head.Position-loc.Position).Magnitude/3+0.5).." M"
end
end
else clearKitsuneEsp()end
end)
task.wait(0.25)
end
end)
function EV.saberStep(char,hum,root)
if not commF then say("Saber: CommF_ não encontrado")return end
if EV.sea~=1 then fly.goal=nil say("Saber: só funciona no Sea 1")return end
if EV.owns("Saber")then fly.goal=nil say("Saber: você já tem")return end
if not EV.saberStarted then EV.saberStarted=true pcall(function()commF:InvokeServer("AbandonQuest")end)end
if os.clock()>=(EV.saberAt or 0)then
EV.saberAt=os.clock()+1
local ok,data=pcall(function()return commF:InvokeServer("ProQuestProgress")end)
EV.saberData=ok and type(data)=="table"and data or nil
EV.saberAct=true
end
local data=EV.saberData
if not data then fly.goal=nil say("Saber: lendo ProQuestProgress")return end
local act=EV.saberAct
EV.saberAct=false
local function quest(...)
local args={...}
local ok,res=pcall(function()return commF:InvokeServer("ProQuestProgress",table.unpack(args))end)
return ok and res or nil
end
local function equipTool(name)
local tool=hasTool(name)
if tool and tool.Parent~=char then pcall(function()hum:EquipTool(tool)end)end
return hasTool(name)
end
if data.UsedRelic==false then
local map=workspace:FindFirstChild("Map")
local jungle=map and map:FindFirstChild("Jungle")
local plates=jungle and jungle:FindFirstChild("QuestPlates")
local door=plates and plates:FindFirstChild("Door")
if not door then fly.goal,fly.look=EV.SABER_JUNGLE,nil say("Saber: indo à selva (puzzle das placas)")return end
if door.Transparency==0 then
fly.goal,fly.look=EV.SABER_JUNGLE,nil
if act then
for _,v in ipairs(plates:GetChildren())do
local button=v:IsA("Model")and string.find(v.Name,"Plate")and v:FindFirstChild("Button")
if button then pcall(function()firetouchinterest(button,root,1)firetouchinterest(button,root,0)end)end
end
end
say("Saber: ativando as placas da selva")
return
end
fly.goal=nil
if data.UsedTorch==false then
if act then if hasTool("Torch")then quest("DestroyTorch")else quest("GetTorch")end end
say("Saber: pegando a tocha")
elseif not data.UsedCup then
if act then
quest("GetCup")
local cup=equipTool("Cup")
if cup then quest("FillCup",cup)quest("SickMan")end
end
say("Saber: enchendo o copo")
elseif data.TalkedSon and data.KilledMob then
if act then
quest("RichSon")
if equipTool("Relic")then quest("PlaceRelic")end
end
say("Saber: colocando a relíquia")
elseif data.TalkedSon==false then
if act then quest("RichSon")end
say("Saber: falando com o Rich Son")
elseif data.KilledMob==false then
local boss=bossByName("Mob Leader")
if boss then return attackOrApproach(boss,char,hum,root,"Saber: Mob Leader")end
say("Saber: Mob Leader ainda não spawnou (aguardando)")
else
say("Saber: etapa não reconhecida em ProQuestProgress")
end
return
end
local boss=bossByName("Saber Expert")
if boss then return attackOrApproach(boss,char,hum,root,"Saber: Saber Expert")end
local folder=RS:FindFirstChild("FortBuilderReplicatedSpawnPositionsFolder")
local spawn=folder and folder:FindFirstChild("Saber Expert")
local ok,pos=pcall(function()return spawn.Position end)
if ok and typeof(pos)=="Vector3"then
fly.goal,fly.look=pos+Vector3.new(0,25,0),nil
say("Saber: indo ao spawn do Saber Expert")
else
fly.goal=nil
say("Saber: spawn do Saber Expert não encontrado (RS.FortBuilderReplicatedSpawnPositionsFolder)")
end
end
EV.SABER_JUNGLE=Vector3.new(-1254.25439453125,18.39460563659668,342.31976318359375)
-- Skull Guitar, portado de GetSG() do main.luau. Valores marcados "main" vieram de lá; "AutoBones" já existiam neste arquivo.
EV.SG={
LEVEL=2300,FRAGMENTS=5000,BONES=500,ECTOPLASM=250, -- main
RITUAL=Vector3.new(-8654,140,6167), -- main (gravestoneEvent)
ZOMBIE="Living Zombie",ZOMBIES_NEEDED=6, -- main (pântano: só ataca com exatamente 6 vivos)
STAGING=EV.EXION.HAZE["Living Zombie"], -- AutoBones: ponto de espera dos zumbis (não veio do GetSG, confirmar)
BONE_POS=Vector3.new(-9495.68,453.6,5977.35), -- AutoBones (mesmo ponto que o Godhuman usa)
ECTO_MOBS={"Ship Deckhand","Ship Engineer","Ship Steward","Ship Officer"}, -- main (GetMaterialMon, Sea 2)
ECTO_POS=Vector3.new(911.35827636719,125.95812988281,33159.5390625), -- main (GetMaterialMon, Sea 2)
}
function EV.skullStep(char,hum,root)
local SG=EV.SG
if not commF then say("Skull Guitar: CommF_ não encontrado")return end
if hasTool("Soul Guitar")then fly.goal=nil say("Skull Guitar: você já tem a Soul Guitar")return end
local level=EV.currency("Level")
if level<SG.LEVEL then fly.goal=nil say(string.format("Skull Guitar: precisa de level %d (você tem %d)",SG.LEVEL,level))return end
local count=inventory()
if not count then fly.goal=nil say("Skull Guitar: não consegui ler o inventário (GetAllItemValues)")return end
local bones,ecto,frags=count["Bones"]or 0,count["Ectoplasm"]or 0,EV.currency("Fragments")
if EV.sea==2 then
if ecto>=SG.ECTOPLASM then fly.goal=nil EV.godTravel(3,"Skull Guitar: ectoplasma pronto, voltando ao Sea 3")return end
return farmAt({mobs=SG.ECTO_MOBS,pos=SG.ECTO_POS},char,hum,root,string.format("Skull Guitar: ectoplasma %d/%d (Sea 2)",ecto,SG.ECTOPLASM))
end
if EV.sea~=3 then fly.goal=nil say("Skull Guitar: só funciona no Sea 3 (o ectoplasma é farmado no Sea 2)")return end
if os.clock()>=(EV.sgAt or 0)then
EV.sgAt=os.clock()+1
local ok,res=pcall(function()return commF:InvokeServer("GuitarPuzzleProgress","Check")end)
EV.sgOk,EV.sgData=ok,ok and res or nil
EV.sgAct=true
end
if not EV.sgOk then fly.goal=nil say("Skull Guitar: lendo GuitarPuzzleProgress")return end
local data=EV.sgData
local act=EV.sgAct
EV.sgAct=false
local function puzzle(stage,text)
fly.goal=nil
say("Skull Guitar: "..text)
if act then task.spawn(function()pcall(function()commF:InvokeServer("GuitarPuzzleProgress",stage)end)end)end
end
if not data then
local moon=checkMoon()
if moon=="Full Moon"and(Lighting.ClockTime>16 or Lighting.ClockTime<5)then
if(SG.RITUAL-root.Position).Magnitude>50 then fly.goal,fly.look=SG.RITUAL,nil say("Skull Guitar: indo ao ritual dos túmulos")return end
fly.goal=nil
say("Skull Guitar: fazendo o ritual dos túmulos")
if act then task.spawn(function()pcall(function()commF:InvokeServer("gravestoneEvent",2)commF:InvokeServer("gravestoneEvent",2,true)end)end)end
return
end
fly.goal=nil
say("Skull Guitar: esperando a lua cheia à noite (lua atual: "..tostring(moon)..")")
return
end
if data.Swamp==false then
local folder=workspace:FindFirstChild("Enemies")
local alive={}
for _,m in ipairs(folder and folder:GetChildren()or{})do
local hu=m:FindFirstChildOfClass("Humanoid")
if stripTitle(m.Name)==SG.ZOMBIE and hu and hu.Health>0 and m.PrimaryPart then table.insert(alive,m)end
end
if#alive==SG.ZOMBIES_NEEDED then EV.sgKill=true end
if EV.sgKill and#alive>0 then
fightMob(alive[1],char,hum,root)
say(string.format("Skull Guitar: limpando o pântano (%d %s vivos)",#alive,SG.ZOMBIE))
return
end
EV.sgKill=false
fly.goal,fly.look=SG.STAGING,nil
say(string.format("Skull Guitar: pântano, esperando %d %s (há %d)",SG.ZOMBIES_NEEDED,SG.ZOMBIE,#alive))
return
end
if data.Gravestones==false then return puzzle("Gravestones","resolvendo os túmulos")end
if data.Ghost==false then return puzzle("Ghost","desafio do fantasma")end
if data.Trophies==false then return puzzle("Trophies","desafio dos troféus")end
if data.Pipes==false then return puzzle("Pipes","resolvendo os canos")end
if data.CraftedOnce==false then
if frags>=SG.FRAGMENTS and bones>=SG.BONES and ecto>=SG.ECTOPLASM then
fly.goal=nil
say("Skull Guitar: craftando a Soul Guitar")
if act then task.spawn(function()pcall(function()commF:InvokeServer("soulGuitarBuy")end)end)end
elseif bones<SG.BONES then
farmAt({mobs=EV.boneNames(),pos=SG.BONE_POS},char,hum,root,string.format("Skull Guitar: bones %d/%d",bones,SG.BONES))
elseif frags<SG.FRAGMENTS then EV.godFrags(SG.FRAGMENTS,root)
else
fly.goal=nil
EV.godTravel(2,string.format("Skull Guitar: indo ao Sea 2 buscar ectoplasma (%d/%d)",ecto,SG.ECTOPLASM))
end
return
end
fly.goal=nil
say(data.CraftedOnce==true and"Skull Guitar: já foi craftada"or"Skull Guitar: etapa não reconhecida em GuitarPuzzleProgress")
end
-- Progressão portada do main.luau: Unlock Sea 2/3, Bartilo, Race V2/V3, Darkbeard e códigos.
EV.PROG={
ICE_ADMIRAL=Vector3.new(1328,43,-1346), -- main (UnlockSecondSea)
DON_SWAN=Vector3.new(2288,15,863), -- main (UnlockThirdSea)
BARTILO_BANDITS=Vector3.new(932.624451,156.106079,1180.27466), -- main (DoBartiloQuest)
BARTILO_JEREMY=Vector3.new(2129,469,779), -- main (DoBartiloQuest)
RACE_ZOMBIE=Vector3.new(-5685,48,-853), -- main (DoRaceV2, Flower 3)
RACE_V3_HUMAN={{"Jeremy",Vector3.new(2333.209228515625,449.2427062988281,699.5128784179688)},
{"Diamond",Vector3.new(-1713.5589599609375,198.99554443359375,-104.31584167480469)},
{"Orbitus",Vector3.new(-2148.7568359375,73.27831268310547,-4304.4130859375)}}, -- main (DoRaceV3)
CODES={"EASTEREXP","BANEXPLOIT","NOMOREHACKS","WildDares","BossBuild","GetPranked","EARN_FRUITS","Sub2UncleKizaru","FIGHT4FRUIT","kittgaming","TRIPLEABUSE","Sub2CaptainMaui","Sub2Fer999","Enyu_is_Pro","Magicbus","JCWK","Starcodeheo","Bluxxy","SUB2GAMERROBOT_EXP1","Sub2NoobMaster123","Sub2Daigrock","Axiore","TantaiGaming","StrawHatMaine","Sub2OfficialNoobie","TheGreatAce","SEATROLLIN","24NOADMIN","ADMIN_TROLL","NEWTROLL","SECRET_ADMIN","staffbattle","NOEXPLOIT","NOOB2ADMIN","CODESLIDE","fruitconcepts"}, -- main
}
function EV.progReset()
EV.pq,EV.fireAt,EV.bossSeen,EV.minkSeen,EV.minkCount,EV.humanStage,EV.swanSeen={},{},{},{},0,0,nil
end
EV.progReset()
function EV.ask(key,secs,...)
local slot=EV.pq[key]
if not slot or os.clock()>=slot.at then
local args={...}
slot={at=os.clock()+secs}
slot.ok,slot.res=pcall(function()return commF:InvokeServer(table.unpack(args))end)
EV.pq[key]=slot
end
local slot=EV.pq[key]
if slot.ok then return slot.res end
end
function EV.fire(key,secs,...)
if os.clock()<(EV.fireAt[key]or 0)then return end
EV.fireAt[key]=os.clock()+secs
local args={...}
task.spawn(function()pcall(function()commF:InvokeServer(table.unpack(args))end)end)
end
function EV.bossDone(name,pos,label,char,hum,root)
local b=bossByName(name)
if b then EV.bossSeen[name]=true attackOrApproach(b,char,hum,root,label)return false end
if EV.bossSeen[name]then return true end
fly.goal,fly.look=pos+Vector3.new(0,25,0),nil
say(label..": indo ao spawn e esperando aparecer")
return false
end
function EV.fruitOver(price)
local ok,res=pcall(function()
local keys=require(RS.ItemReplicationService.KEYS)
local service=require(RS.ItemReplicationService)
local match=require(RS.ItemConfig.Storage).match
for _,v in pairs(service:GetItems(keys.QUANTITY))do
local found=match(v.ItemId)
local item=found and found._ok
if item and item.Display.Category=="Blox Fruit"and item.Quality.MoneyPrice>=price then return item.Index.StorageKey end
end
end)
return ok and res or nil
end
function EV.progUnlock2(char,hum,root)
if EV.sea~=1 then return false end
if EV.currency("Level")<700 then say("Sea 2: precisa de level 700")return false end
local travel=EV.ask("t2",3,"TravelDressrosa")
if type(travel)~="string"or not travel:find("Cannot")then fly.goal=nil say("Sea 2: viajando")return true end
local data=EV.ask("d2",1,"DressrosaQuestProgress")
if type(data)~="table"then fly.goal=nil say("Sea 2: lendo DressrosaQuestProgress")return true end
if not data.UsedKey then
fly.goal=nil
if not data.TalkedDetective then EV.fire("det",1,"DressrosaQuestProgress","Detective")
else local key=LP.Backpack:FindFirstChild("Key")if key then pcall(function()hum:EquipTool(key)end)end end
EV.fire("usekey",1,"DressrosaQuestProgress","UseKey")
say("Sea 2: detetive e chave")
elseif not data.KilledIceBoss then
local b=bossByName("Ice Admiral")
if b then attackOrApproach(b,char,hum,root,"Sea 2: Ice Admiral")
else fly.goal,fly.look=EV.PROG.ICE_ADMIRAL,nil say("Sea 2: indo ao Ice Admiral")end
else fly.goal=nil EV.fire("t2go",3,"TravelDressrosa")say("Sea 2: viajando")end
return true
end
function EV.progUnlock3(char,hum,root)
if EV.sea~=2 then return false end
if EV.currency("Level")<1500 then say("Sea 3: precisa de level 1500")return false end
local unl=EV.ask("unl",3,"GetUnlockables")
if type(unl)~="table"then fly.goal=nil say("Sea 3: lendo GetUnlockables")return true end
if unl.FlamingoAccess then
local check=EV.ask("zq",1,"ZQuestProgress","Check")
if check==0 then
EV.fire("tz",3,"TravelZou")
if root.Position.Magnitude<20000 then EV.fire("zb",3,"ZQuestProgress","Begin")end
local b=bossByName("rip_indra")
if b then attackOrApproach(b,char,hum,root,"Sea 3: rip_indra")
else fly.goal=nil say("Sea 3: rip_indra não apareceu (o main dá Kick para reentrar; reentre no servidor)")end
elseif check==1 then fly.goal=nil EV.fire("tz",3,"TravelZou")say("Sea 3: continuando a quest (viajando)")
else
local b=bossByName("Don Swan")
if b then EV.swanSeen=true attackOrApproach(b,char,hum,root,"Sea 3: Don Swan")
elseif EV.swanSeen then EV.swanSeen=nil fly.goal=nil EV.fire("zb",1,"ZQuestProgress","Begin")say("Sea 3: Don Swan morto, avançando")
else fly.goal,fly.look=EV.PROG.DON_SWAN,nil say("Sea 3: indo esperar o Don Swan")end
end
return true
end
fly.goal=nil
local talk=EV.ask("trev",3,"TalkTrevor","1")
if not talk then say("Sea 3: sem resposta do Trevor")return true end
if talk==1 or talk~=2 then
local df=EV.fruitOver(1000000)
if not df then say("Sea 3: precisa de uma fruta de 1M+ no inventário (o main troca de servidor para achar uma)")return true end
say("Sea 3: entregando a fruta "..tostring(df).." ao Trevor")
if not EV.trevBusy then
EV.trevBusy=true
task.spawn(function()
pcall(function()
if talk==1 then commF:InvokeServer("TalkTrevor","2")task.wait(0.75)end
commF:InvokeServer("LoadFruit",df)
local id=(string.match(df,"((%u)[^%-]+)$")or df).."Fruit"
local tool=hasTool(id)
if tool then hum:EquipTool(tool)end
commF:InvokeServer("TalkTrevor","1")
commF:InvokeServer("TalkTrevor","2")
commF:InvokeServer("TalkTrevor","3")
end)
EV.trevBusy=false
end)
end
else say("Sea 3: aguardando o Trevor")end
return true
end
function EV.progBartilo(char,hum,root)
if EV.sea~=2 then return false end
if EV.currency("Level")<850 then say("Bartilo: precisa de level 850")return false end
if EV.owns("Warrior Helmet")then say("Bartilo: você já tem o Warrior Helmet")return false end
local prog=EV.ask("bk",1,"BartiloQuestProgress")
if type(prog)=="table"and prog.KilledBandits==false then
local title=questTitle()
if not(title and title:lower():find("swan"))then EV.fire("sq",5,"StartQuest","BartiloQuest",1)end
farmAt({mobs={"Swan Pirate"},pos=EV.PROG.BARTILO_BANDITS},char,hum,root,"Bartilo: Swan Pirates")
return true
end
local data=EV.ask("bt",1,"BartiloQuestProgress","Bartilo")
if data==1 then
local b=bossByName("Jeremy")
if b then attackOrApproach(b,char,hum,root,"Bartilo: Jeremy")
else fly.goal,fly.look=EV.PROG.BARTILO_JEREMY,nil say("Bartilo: indo ao Jeremy")end
elseif data==2 then
fly.goal=nil
say("Bartilo: ativando as placas")
if os.clock()>=(EV.fireAt.plates or 0)then
EV.fireAt.plates=os.clock()+3
task.spawn(function()pcall(function()
local plates=workspace.Map.Dressrosa.BartiloPlates
for i=1,8 do
local p=plates["Plate"..i]
firetouchinterest(p,root,0)task.wait(0.1)firetouchinterest(p,root,1)
end
end)end)
end
else fly.goal=nil say("Bartilo: etapa "..tostring(data))end
return true
end
function EV.progRaceV2(char,hum,root)
if EV.sea~=2 then return false end
if EV.currency("Level")<850 then say("Race V2: precisa de level 850")return false end
local race=LP:FindFirstChild("Data")and LP.Data:FindFirstChild("Race")
if not race then return false end
if race:FindFirstChild("Evolved")then say("Race V2: já evoluída")return false end
local check=EV.ask("alch",1,"Alchemist","1")
if check==0 then
fly.goal=nil
if EV.currency("Beli")<500000 then say("Race V2: precisa de 500000 beli")return true end
EV.fire("al2",2,"Alchemist","2")say("Race V2: falando com o Alquimista")
elseif check==1 then
local function flower(n)
local part=workspace:FindFirstChild("Flower"..n)
if not part then fly.goal=nil say("Race V2: Flower"..n.." não encontrada")return end
fly.goal,fly.look=part.Position,nil
say("Race V2: pegando a flor "..n)
if(part.Position-root.Position).Magnitude<12 then pcall(function()firetouchinterest(part,root,1)firetouchinterest(part,root,0)end)end
end
if not hasTool("Flower 1")then flower(1)
elseif not hasTool("Flower 2")then flower(2)
elseif not hasTool("Flower 3")then farmAt({mobs={"Zombie"},pos=EV.PROG.RACE_ZOMBIE},char,hum,root,"Race V2: Zombie (Flower 3)")
else fly.goal=nil say("Race V2: flores prontas")end
elseif check==2 then fly.goal=nil EV.fire("al3",2,"Alchemist","3")say("Race V2: entregando as flores")
else fly.goal=nil say("Race V2: Alchemist respondeu "..tostring(check))end
return true
end
function EV.progRaceV3(char,hum,root)
if EV.sea~=2 then return false end
if EV.currency("Level")<1000 then say("Race V3: precisa de level 1000")return false end
local raceV=LP:FindFirstChild("Data")and LP.Data:FindFirstChild("Race")
if not raceV or not raceV:FindFirstChild("Evolved")then say("Race V3: precisa da Race V2 primeiro")return false end
local race=tostring(raceV.Value)
local check=EV.ask("wen",1,"Wenlocktoad","1")
if check==0 then fly.goal=nil EV.fire("wen2",2,"Wenlocktoad","2")say("Race V3: iniciando a quest")
elseif check==1 then
if race=="Human"then
local s=EV.PROG.RACE_V3_HUMAN[EV.humanStage+1]
if s then
if EV.bossDone(s[1],s[2],"Race V3: "..s[1],char,hum,root)then EV.humanStage=EV.humanStage+1 end
else fly.goal=nil EV.fire("wen3",2,"Wenlocktoad","3")say("Race V3: completando a trial Human")end
elseif race=="Rabbit"then
if EV.minkCount>=30 then fly.goal=nil EV.fire("wen3",2,"Wenlocktoad","3")say("Race V3: completando a trial Rabbit")return true end
local chests=workspace:FindFirstChild("ChestModels")
local target
for _,c in ipairs(chests and chests:GetChildren()or{})do if not EV.minkSeen[c]then target=c break end end
if not target then fly.goal=nil say(string.format("Race V3: sem baús restantes (%d/30)",EV.minkCount))return true end
local pos=target:GetPivot().Position
fly.goal,fly.look=pos,nil
say(string.format("Race V3: baú %d/30",EV.minkCount+1))
if(pos-root.Position).Magnitude<15 then EV.minkSeen[target]=true EV.minkCount=EV.minkCount+1 end
elseif race:find("Fish")then
EV.fire("wen3",3,"Wenlocktoad","3")
say("Race V3 (Fishman): ligue a caça Sea Beast na aba Eventos; o script tenta concluir a trial a cada 3 s")
return false
else fly.goal=nil say("Race V3: a raça "..race.." não tem rota no main")end
elseif check==2 then fly.goal=nil EV.fire("wen3",2,"Wenlocktoad","3")say("Race V3: completando a trial")
else fly.goal=nil say("Race V3: esperando a trial")end
return true
end
function EV.progDarkbeard(char,hum,root)
if EV.sea~=2 then return false end
local b=bossByName("Darkbeard")
if b then attackOrApproach(b,char,hum,root,"Darkbeard")return true end
fly.goal=nil say("Darkbeard: não está no servidor")
return false
end
function EV.progStep(char,hum,root)
if not commF then return false end
local on=EV.on
if on.unlock2 and EV.progUnlock2(char,hum,root)then return true end
if on.unlock3 and EV.progUnlock3(char,hum,root)then return true end
if on.bartilo and EV.progBartilo(char,hum,root)then return true end
if on.raceV2 and EV.progRaceV2(char,hum,root)then return true end
if on.raceV3 and EV.progRaceV3(char,hum,root)then return true end
if on.darkbeard and EV.progDarkbeard(char,hum,root)then return true end
return false
end
function EV.redeemCodes()
task.spawn(function()
local ok,remote=pcall(function()return RS.Remotes.Redeem end)
if not ok or not remote then say("Códigos: RS.Remotes.Redeem não encontrado")return end
local n=0
for _,code in ipairs(EV.PROG.CODES)do
if pcall(function()remote:InvokeServer(code)end)then n=n+1 end
end
say(string.format("Códigos: %d/%d enviados",n,#EV.PROG.CODES))
end)
end
local function step()
local char,hum,root=body()
if not char then fly.goal,aim.pos=nil,nil say("esperando o personagem")return end
if EV.godRaidWatch(root)then return end
if state.on or state.raid then fly.goal,aim.pos=nil,nil say("pausado: desligue o Auto Bones/Raid para usar os eventos")return end
local percent=hum.Health/math.max(hum.MaxHealth,1)*100
local retreat=lowHp("evRetreat",percent,root,200)
if retreat then fly.goal,fly.look,aim.pos=retreat,nil,nil say(string.format("vida baixa (%d%%), esperando no alto",math.floor(percent)))return end
local manual=EV.manual
if manual then
if not manual.target.Parent or os.clock()-manual.since>180 then EV.manual=nil fly.goal=nil say("viagem cancelada")return end
local goal=manual.target.Position+manual.offset
if(goal-root.Position).Magnitude<=CFG.REACH then EV.manual=nil fly.goal=nil say(manual.kind=="chest"and"chegou no baú"or manual.kind=="fruit"and"chegou na fruta"or"chegou na Mirage Island")return end
fly.goal,fly.look=goal,nil
say(string.format("viagem: voando %d studs",math.floor((goal-root.Position).Magnitude)))
return
end
local on=EV.on
if on.speedBoat or on.noRock then
local boat,seat=myBoat()
if boat and on.speedBoat then seat.MaxSpeed=EV.boatSpeed or 300 end
if boat and on.noRock then for _,d in ipairs(boat:GetDescendants())do if d:IsA("BasePart")then d.CanCollide=false end end end
end
if on.saber then
aim.pos=nil stopSailTween()
return EV.saberStep(char,hum,root)
end
if on.skullGuitar then
aim.pos=nil stopSailTween()
return EV.skullStep(char,hum,root)
end
if EV.progStep(char,hum,root)then
aim.pos=nil stopSailTween()
return
end
if on.godhuman then
aim.pos=nil stopSailTween()
return EV.godStep(char,hum,root)
end
if on.cdk then
aim.pos=nil stopSailTween()
return EV.cdkStep(char,hum,root)
end
if on.dough and EV.sea==3 then
aim.pos=nil stopSailTween()
return EV.doughStep(char,hum,root)
end
if EV.sea==3 and EV.faiStep(char,hum,root,on)then
aim.pos=nil stopSailTween()
return
end
if on.elite then
local m=elite()
if m then aim.pos=nil stopSailTween()return fightElite(m,char,hum,root)end
local want,title=EV.eliteQuest()
if not title then fly.goal=nil EV.eliteAskQuest()
elseif want then say("Elite: missão de "..want..", esperando ele aparecer")end
end
if on.mirageAuto and EV.sea==3 and mystic()then
stopSailTween()aim.pos=nil
local target,offset=mirageGear(),C.MIRAGE_GEAR_OFFSET
if not(on.mirageGear and target)then target,offset=mirageTop(),C.MIRAGE_TOP_OFFSET end
if not target then say("Mirage encontrada, ainda carregando")return end
local goal=target.Position+offset
if(goal-root.Position).Magnitude<=CFG.REACH then fly.goal=nil say("Mirage encontrada: no destino")
else fly.goal,fly.look=goal,nil say("Mirage encontrada: indo")end
return
end
do
local m=seaMob()
if m then stopSailTween()return fightSeaMob(m,char,hum,root)end
end
if on.ghost or on.beast or on.allSea then
local boat=pirateBoat()
if boat then stopSailTween()return fightBoat(boat,char,hum,root)end
end
if on.leviathan then
local folder=workspace:FindFirstChild("SeaBeasts")
for _,v in ipairs(folder and folder:GetChildren()or{})do
if EV.LEVIATHAN_NAMES[v.Name]then
local hp=v:FindFirstChild("Health")
if not hp or hp.Value>0 then
local part=v:FindFirstChild("Leviathan Segment")
if not(part and part:IsA("BasePart"))then part=v:FindFirstChild("HumanoidRootPart")end
if part then
stopSailTween()
fightBeast(v,part,char,hum,root)
aim.pos=part.Position
return
end
end
end
end
local origin=workspace:FindFirstChild("_WorldOrigin")
local locations=origin and origin:FindFirstChild("Locations")
local frozen=locations and locations:FindFirstChild("Frozen Dimension")
if frozen then
stopSailTween()
local gate=workspace:FindFirstChild("Map")and workspace.Map:FindFirstChild("LeviathanGate")
if gate and commF then
local okp,gpos=pcall(function()return gate:GetPivot().Position end)
if okp then
fly.goal,fly.look=gpos,nil
if(gpos-root.Position).Magnitude<=40 and os.clock()>=(EV.gateAt or 0)then
EV.gateAt=os.clock()+3
task.spawn(function()pcall(function()commF:InvokeServer("OpenLeviathanGate")end)end)
end
say("Frozen Dimension: abrindo o LeviathanGate")
return
end
end
fly.goal,fly.look=frozen.Position+Vector3.new(0,60,0),nil
say("Frozen Dimension encontrada: fale com o Frozen Watcher (precisa de 5 jogadores)")
return
end
end
if on.beast or on.allSea then
local beast,hr=seaBeast()
if beast then stopSailTween()return fightBeast(beast,hr,char,hum,root)end
end
aim.pos=nil
if on.elite and on.eliteHop and EV.sea==3 then
if os.clock()<EV.hopAfter then say(string.format("Elite Hop: esperando o servidor carregar (%ds)",math.ceil(EV.hopAfter-os.clock())))return end
return EV.hopElite()
end
local hunt=EV.huntOn()
if hunt and EV.sea~=3 then return parkOnBoat(root,hum)end
if on.mirageAuto and on.mirageHop and EV.sea==3 then
if os.clock()<EV.hopAfter then say("Mirage: esperando o servidor carregar")return end
return EV.hopServer("Mirage Hop","mirageHop")
end
if on.sail or on.mirageAuto or hunt then return sail(root,hum)end
fly.goal,fly.look=nil,nil
say("aguardando evento")
end
task.spawn(function()
while state.alive do
if anyOn()or EV.manual then
local ok,err=pcall(step)
if not ok then say("ERRO: "..tostring(err))end
if EV.on.spam and not(state.on or state.raid)then pcall(castSkill)end
elseif fly.goal or aim.pos then
fly.goal,fly.look,aim.pos=nil,nil,nil
state.evRetreat=nil
stopSailTween()
say("parado")
end
task.wait(0.05)
end
end)
local function defaultWeapons()
local set={}
local stats=LP:FindFirstChild("Data")and LP.Data:FindFirstChild("Stats")
for category,statName in pairs({["Melee"]="Melee",["Devil Fruit"]="Demon Fruit",["Sword"]="Sword",["Gun"]="Gun"})do
local stat=stats and stats:FindFirstChild(statName)
local level=stat and stat:FindFirstChild("Level")
if(valueOf(level)or 0)>1 then set[category]=true end
end
if next(set)==nil then set={["Devil Fruit"]=true,Melee=true,Sword=true,Gun=true}end
return set
end
EV.weapons=defaultWeapons()
EV.skills={Z=true,X=true,C=true,V=true,F=true}
EV.LEVIATHAN_NAMES={Leviathan=true}
function EV.seaDump()
local out={}
local map=workspace:FindFirstChild("Map")
local origin=workspace:FindFirstChild("_WorldOrigin")
for _,f in pairs({workspace:FindFirstChild("SeaBeasts"),workspace:FindFirstChild("Enemies"),workspace:FindFirstChild("NPCs"),map,origin and origin:FindFirstChild("Locations")})do
table.insert(out,"== "..f:GetFullName())
for _,v in ipairs(f:GetChildren())do table.insert(out,v.Name.." ["..v.ClassName.."]")end
end
local text=string.sub(table.concat(out,"\n"),1,15000)
if setclipboard and pcall(setclipboard,text)then say("nomes do mar copiados")
elseif writefile and pcall(writefile,"AutoBonesSea.txt",text)then say("salvo em AutoBonesSea.txt")
else say("executor sem setclipboard/writefile")end
end
EV.HUNT_KEYS={"beast","ghost","allSea","shark","leviathan","mob_Terrorshark","mob_Shark","mob_Piranha","mob_Fish Crew Member","mob_Lava Golem"}
function EV.huntOn()
for _,k in ipairs(EV.HUNT_KEYS)do if EV.on[k]then return true end end
return false
end
function EV.weaponList()local l={}for k in pairs(EV.weapons)do table.insert(l,k)end table.sort(l)return l end
function EV.skillList()local l={}for k in pairs(EV.skills)do table.insert(l,k)end table.sort(l)return l end
function EV.setWeapons(choices)EV.weapons=fromChoice(choices)end
function EV.setSkills(choices)EV.skills=fromChoice(choices)end
function EV.set(key,value)
if key=="randomBone"or key=="kitsuneEsp"then EV.aux[key]=value and true or false return end
if value and key=="godhuman"and EV.on.cdk then EV.set("cdk",false)end
if value and key=="cdk"and EV.on.godhuman then EV.set("godhuman",false)end
EV.on[key]=value and true or false
if not EV.on.godhuman and not EV.on.skullGuitar then EV.godRaidStop()end
if key=="elite"or key=="eliteHop"or key=="cdk"or key=="cdkHop"or key=="dough"or key=="dkHop"or key=="mirageAuto"or key=="mirageHop"or key=="godhuman"or key=="saber"or key=="skullGuitar"then evSave()end
if key=="saber"and not value then EV.saberStarted,EV.saberData,EV.saberAt=nil,nil,nil end
if key=="skullGuitar"and not value then EV.sgData,EV.sgAt,EV.sgKill=nil,nil,nil end
if(key=="unlock2"or key=="unlock3"or key=="bartilo"or key=="raceV2"or key=="raceV3"or key=="darkbeard")and not value and EV.progReset then EV.progReset()end
if key=="godhuman"and not value and EV.prevGod then
if not EV.on.cdk then state.category,EV.prevGod=EV.prevGod,nil else EV.prevGod=nil end
end
if key=="cdk"then
local sword=table.find(CATEGORIES,"Sword")
if value and sword then
if state.category~=sword then EV.prevCategory,state.category,EV.prevGod=EV.prevGod or state.category,sword,nil end
elseif not value and EV.prevCategory then
local melee=table.find(CATEGORIES,"Melee")
if EV.on.godhuman and melee then EV.prevGod,state.category,EV.prevCategory=EV.prevCategory,melee,nil
else state.category,EV.prevCategory=EV.prevCategory,nil end
end
end
if not anyOn()then fly.goal,fly.look,aim.pos=nil,nil,nil state.evRetreat=nil stopSailTween()end
end
function EV.stop(keepSaved)
EV.godRaidStop()
for k in pairs(EV.on)do EV.on[k]=false end
if not keepSaved then evSave()end
if EV.prevCategory then state.category,EV.prevCategory=EV.prevCategory,nil end
if EV.prevGod then state.category,EV.prevGod=EV.prevGod,nil end
EV.manual=nil
fly.goal,fly.look,aim.pos=nil,nil,nil
state.evRetreat=nil
stopSailTween()
evRelease()
EV.cleanupExtras()
EV.paragraphs={}
end
end
do
local function short(v,n)
v=tostring(v)
n=n or 300
if#v>n then return string.sub(v,1,n).."..."end
return v
end
local function strip(n)
local t=tostring(n)
t=t:gsub(" %pLv%. %d+%p","")
t=t:gsub(" %pRaid Boss%p","")
t=t:gsub(" %pBoss%p","")
return t
end
local function childNamed(parent,...)
local cur=parent
for _,name in ipairs({...})do
cur=cur and cur:FindFirstChild(name)
if not cur then return nil end
end
return cur
end
local function present(...)
local list={}
for i=1,select("#",...)do
local v=select(i,...)
if v then table.insert(list,v)end
end
return list
end
local function aliveNamed(names)
local found={}
for _,folder in ipairs(present(workspace:FindFirstChild("Enemies"),RS))do
for _,v in ipairs(folder:GetChildren())do
if names[strip(v.Name)]then
local hu=v:FindFirstChildOfClass("Humanoid")
if hu and hu.Health>0 then table.insert(found,v.Name.." em "..(v.Parent==RS and"ReplicatedStorage"or"Enemies"))end
end
end
end
return found
end
function EV.diagnose()
local lines,count={},{ok=0,fail=0,unk=0,err=0}
local labels={ok="OK",fail="FALHA",unk="?",err="ERRO"}
local function add(tag,name,detail)
count[tag]=count[tag]+1
local tail=(detail~=nil and detail~="")and(": "..short(detail))or""
table.insert(lines,string.format("[%s] %s%s",labels[tag],name,tail))
end
local function check(name,fn)
local ok,res,detail=pcall(fn)
if not ok then add("err",name,res)
elseif res==true then add("ok",name,detail)
elseif res==false then add("fail",name,detail)
else add("unk",name,detail)end
end
local function info(name,detail)table.insert(lines,"  - "..name..": "..short(detail))end
local function head(title)table.insert(lines,"")table.insert(lines,"== "..title)end
local function tools()
local list={}
for _,holder in ipairs(present(LP.Character,LP:FindFirstChildOfClass("Backpack")))do
for _,t in ipairs(holder:GetChildren())do
if t:IsA("Tool")then table.insert(list,t.Name.."("..tostring(t.ToolTip)..")")end
end
end
return list
end
local function hasTool(name)
for _,holder in ipairs(present(LP.Character,LP:FindFirstChildOfClass("Backpack")))do
if holder:FindFirstChild(name)then return true end
end
return false
end
local function ask(...)
local args={...}
local ok,a,b,c,d=pcall(function()return commF:InvokeServer(unpack(args))end)
return ok,a,b,c,d
end
head("Executor")
for _,fname in ipairs({"writefile","readfile","isfile","setclipboard","queue_on_teleport","getnilinstances","fireproximityprompt"})do
check("função "..fname,function()return env[fname]~=nil,env[fname]~=nil and""or"ausente"end)
end
check("função de request HTTP",function()
local r=env.request or env.http_request or(env.syn and env.syn.request)or(env.http and env.http.request)
return r~=nil
end)
info("hookmetamethod / getrawmetatable / checkcaller",tostring(env.hookmetamethod~=nil).." / "..tostring(env.getrawmetatable~=nil).." / "..tostring(env.checkcaller~=nil))
head("Jogo e personagem")
info("PlaceId / mar detectado",tostring(game.PlaceId).." / "..tostring(EV.sea).." (0 = PlaceId não reconhecido)")
info("JobId / jogadores",game.JobId.." / "..#Players:GetPlayers())
check("personagem",function()
local char,hum,root=body()
if not root then return false,"sem personagem/HumanoidRootPart"end
return true,string.format("pos %s | vida %d/%d",tostring(root.Position),math.floor(hum.Health),math.floor(hum.MaxHealth))
end)
check("LP.Data.Level",function()
local v=childNamed(LP,"Data","Level")
return v~=nil,v and tostring(v.Value)or"não existe"
end)
info("ferramentas",table.concat(tools(),", "))
head("Script")
info("versão","v36 + eventos (Elite Hop, CDK, Dough King) + extras do Fai Fao (Random Bone, Kitsune, Yama, Tushita, Holy Torch, Race Door, Trial)")
check("state.alive",function()return state.alive==true end)
check("remote CommF_",function()return commF~=nil end)
check("RegisterAttack / RegisterHit",function()return registerAttack~=nil and registerHit~=nil,"attack="..tostring(registerAttack~=nil).." hit="..tostring(registerHit~=nil)end)
check("token de ataque capturado",function()
if learned.token then return true,"sim (cooldown aprendido "..tostring(learned.cooldown)..")"end
return nil,"ainda não (bata 1 vez com o Fast desligado)"
end)
check("hook de RemoteEvent (AutoBonesHooked3)",function()return env.AutoBonesHooked3==true end)
check("janela WindUI",function()return windowAlive()end)
check("arquivo "..HOP.FILE.." no workspace (o hop recarrega por ele)",function()
if not(isfile and readfile)then return false,"executor sem isfile/readfile"end
return isfile(HOP.FILE)
end)
check("AutoBones_events.json",function()
if not(isfile and readfile)then return nil,"sem isfile/readfile"end
if not isfile("AutoBones_events.json")then return nil,"ainda não existe (criado ao ligar Elite/CDK/Dough King)"end
return true,readfile("AutoBones_events.json")
end)
local flags={}
for k,v in pairs(EV.on)do if v then table.insert(flags,k)end end
table.sort(flags)
info("toggles de evento ligados",#flags>0 and table.concat(flags,", ")or"nenhum")
info("último status dos eventos",EV.text or"-")
info("Hop: ligado / hops / visitados",tostring(HOP.on).." / "..tostring(HOP.hops).." / "..tostring(#HOP.visited))
head("Mar e skills (Sea 2/3)")
check("workspace.Boats",function()
local f=workspace:FindFirstChild("Boats")
if not f then return nil,"não existe (aparece quando há barco)"end
local mine
for _,b in ipairs(f:GetChildren())do
local owner=b:FindFirstChild("Owner")
if owner and tostring(owner.Value)==LP.Name then mine=b.Name end
end
return true,#f:GetChildren().." barco(s); meu barco: "..tostring(mine or"nenhum")
end)
check("workspace.SeaBeasts",function()
local f=workspace:FindFirstChild("SeaBeasts")
return f~=nil and true or nil,f and(#f:GetChildren().." filho(s)")or"não existe (normal sem Sea Beast ativo)"
end)
check("workspace.Enemies",function()
local f=workspace:FindFirstChild("Enemies")
return f~=nil,f and(#f:GetChildren().." mob(s)")or"não existe"
end)
check("Map.WaterBase-Plane",function()return childNamed(workspace,"Map","WaterBase-Plane")~=nil end)
check("PlayerGui.Main.Skills",function()
local f=childNamed(LP,"PlayerGui","Main","Skills")
if not f then return false,"não existe"end
local names={}
for _,c in ipairs(f:GetChildren())do table.insert(names,c.Name)end
return true,table.concat(names,", ")
end)
check("PlayerGui.Main.InCombat (usado pelos hops)",function()return childNamed(LP,"PlayerGui","Main","InCombat")~=nil end)
check("Data.DevilFruit",function()
local v=childNamed(LP,"Data","DevilFruit")
return v~=nil,v and tostring(v.Value)or"não existe"
end)
check("vendedor Advanced Fruit Dealer (Mirage)",function()
local npc=childNamed(workspace,"NPCs","Advanced Fruit Dealer")
return npc~=nil and true or nil,npc and"em NPCs"or"não está em workspace.NPCs"
end)
head("Sea 3: Elite, CDK, Dough King")
if EV.sea~=3 then
table.insert(lines,"  (pulado: não está no Sea 3)")
else
check("Elites no servidor",function()
local f=aliveNamed({Deandre=true,Urban=true,Diablo=true})
return#f>0 and true or nil,#f>0 and table.concat(f,", ")or"nenhum agora"
end)
check("_WorldOrigin.Locations Heavenly/Hell Dimension",function()
local loc=childNamed(workspace,"_WorldOrigin","Locations")
if not loc then return false,"Locations não existe"end
local a,b=loc:FindFirstChild("Heavenly Dimension"),loc:FindFirstChild("Hell Dimension")
return a~=nil and b~=nil,"Heavenly="..tostring(a~=nil).." Hell="..tostring(b~=nil)
end)
check("_WorldOrigin.EnemySpawns",function()
local f=childNamed(workspace,"_WorldOrigin","EnemySpawns")
if not f then return false,"não existe"end
local want,got={["Cookie Crafter"]=0,["Cake Guard"]=0,["Baking Staff"]=0,["Head Baker"]=0,["Cocoa Warrior"]=0,["Chocolate Bar Battler"]=0},{}
for _,v in ipairs(f:GetChildren())do
local n=strip(v.Name)
if want[n]~=nil then want[n]=want[n]+1 end
end
for n,c in pairs(want)do table.insert(got,n.."="..c)end
table.sort(got)
local first=f:GetChildren()[1]
return true,#f:GetChildren().." spawns | 1º nome: "..tostring(first and first.Name).." | "..table.concat(got,", ")
end)
check("Map.Turtle.Cursed.Pedestal3 / PlacedGem",function()
local c=childNamed(workspace,"Map","Turtle","Cursed")
if not c then return nil,"não existe agora"end
return c:FindFirstChild("Pedestal3")~=nil and c:FindFirstChild("PlacedGem")~=nil,"Pedestal3="..tostring(c:FindFirstChild("Pedestal3")~=nil).." PlacedGem="..tostring(c:FindFirstChild("PlacedGem")~=nil)
end)
check("Map.MysticIsland (Mirage)",function()
local m=childNamed(workspace,"Map","MysticIsland")
return m~=nil and true or nil,m and"presente"or"não está neste servidor"
end)
check("Luxury Boat Dealer",function()
local inNpcs=childNamed(workspace,"NPCs","Luxury Boat Dealer")~=nil
local inNil=false
if getnilinstances then for _,v in ipairs(getnilinstances())do if string.match(v.Name,"Luxury Boat Dealer")then inNil=true break end end end
return(inNpcs or inNil)and true or nil,"em NPCs="..tostring(inNpcs).." em nil="..tostring(inNil)
end)
check("ferramentas Tushita / Yama / Cursed Dual Katana",function()
return nil,"Tushita="..tostring(hasTool("Tushita")).." Yama="..tostring(hasTool("Yama")).." CDK="..tostring(hasTool("Cursed Dual Katana"))
end)
check("CDKQuest Progress (só leitura)",function()
local ok,res=ask("CDKQuest","Progress","Good")
if not ok then return false,res end
if type(res)~="table"then return false,"resposta não é tabela: "..tostring(res)end
local parts={}
for k,v in pairs(res)do table.insert(parts,tostring(k).."="..tostring(v))end
table.sort(parts)
return true,table.concat(parts,", ")
end)
check("etapa do CDK (simulada)",function()return nil,EV.cdkReport()end)
check("Bones Check (só leitura)",function()
local ok,a,b,c,d=ask("Bones","Check")
if not ok then return false,a end
return true,"retorno: "..tostring(a)..", "..tostring(b)..", "..tostring(c)..", "..tostring(d)
end)
check("Itens / Conjured Cocoa (só leitura)",function()
local ok,inv=pcall(env.AutoBonesItems)
if not ok then return false,inv end
if type(inv)~="table"then return false,"resposta não é tabela: "..tostring(inv)end
local cocoa
for _,item in pairs(inv)do if type(item)=="table"and item.Name=="Conjured Cocoa"then cocoa=item.Count end end
return true,"itens: "..#inv.." | Conjured Cocoa: "..tostring(cocoa or 0)
end)
check("Sweet Chalice / God's Chalice",function()
return nil,"Sweet="..tostring(hasTool("Sweet Chalice")).." God's="..tostring(hasTool("God's Chalice"))
end)
check("bosses carregados",function()
local f=aliveNamed({["Cake Queen"]=true,["Dough King"]=true,["Cake Prince"]=true,["Soul Reaper"]=true,["Cursed Skeleton Boss"]=true})
return nil,#f>0 and table.concat(f,", ")or"nenhum agora"
end)
end
head("Rede (hop)")
check("lista pública de servidores (1 página)",function()
local url="https://games.roblox.com/v1/games/"..tostring(game.PlaceId).."/servers/Public?sortOrder=Asc&excludeFullGames=true&limit=10"
local body,err=HOP.get(url)
if not body then return false,err end
local ok,data=pcall(function()return HttpService:JSONDecode(body)end)
if not ok or type(data)~="table"or type(data.data)~="table"then return false,"resposta inválida"end
return true,#data.data.." servidor(es) listados"
end)
head("Não testado (têm efeito no jogo)")
table.insert(lines,"  BuyBoat (MarineBrigade / Guardian), EliteHunter, AbandonQuest, CDKQuest StartTrial/BoatQuest, SweetChaliceNpc, teleporte do hop")
local summary=string.format("OK %d | FALHA %d | ? %d | ERRO %d",count.ok,count.fail,count.unk,count.err)
local text="Catapimbas Hub diagnóstico "..os.date("%Y-%m-%d %H:%M:%S").."\n"..summary.."\n"..table.concat(lines,"\n")
EV.lastDiag=text
local copied=clip(text,"AutoBones_diag.txt")
if writefile then pcall(writefile,"AutoBones_diag.txt",text)end
return summary.." | "..copied.." | também em AutoBones_diag.txt"
end
end
local function tick()
state.pulling=false
local char,hum,root=body()
if not char then state.target,state.retreat=nil,nil release()status("esperando o personagem")return end
local percent=hum.Health/math.max(hum.MaxHealth,1)*100
if lowHp("retreat",percent,root,200)then
watch.mob=nil
status(string.format("vida baixa (%d%%), esperando no alto",math.floor(percent)))
return
end
state.sweepGhosts(root.Position)
if takeQuest(root)then return end
if not mobRoot(state.target)then state.target=findTarget(root.Position)end
if mobRoot(state.target)then state.boneSpawn=nil
else state.boneSpawn=state.nearestBoneSpawn(root.Position)end
local goal,mob=goalPosition()
if mob then state.lastSpot=goal end
if not mob then
watch.mob=nil
if state.boneSpawn then status(string.format("indo/esperando no spawn dos mobs (%d studs)",math.floor((state.boneSpawn-root.Position).Magnitude)))
else status(goal and"spawn não encontrado; esperando no ponto salvo"or"spawn não encontrado; salve um ponto")end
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
local source=learned.token and"token do jogo"or"token da captura"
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
local function stop()
if not state.alive then return end
state.alive,state.on,state.raid=false,false,false
pcall(EV.stop,true)
for _,c in ipairs(connections)do c:Disconnect()end
release()
statusParagraph,sessionParagraph,raidParagraph=nil,nil,nil
HOP.paragraph=nil
setFpsBoost(false)
if openButton then openButton:Destroy()end
if windowAlive()then pcall(function()window:Destroy()end)end
end
_G.AutoBonesStop=stop
local openWindow
local function buildWindow()
local okRead,bananaSource=pcall(readfile,"BananaUI.lua")
assert(okRead and type(bananaSource)=="string","BananaUI.lua não está na pasta workspace do executor")
local chunkUI,errUI=loadstring(bananaSource)
assert(chunkUI,"BananaUI: "..tostring(errUI))
local BananaUI=chunkUI()
assert(type(BananaUI)=="table"and BananaUI.CreateWindow,"BananaUI inválida")
local mainPage=BananaUI:CreateWindow({Title="Catapimbas Hub",Desc="v45 +relz"})
assert(mainPage,"BananaUI não criou a janela")
window={Destroyed=false}
function window:Toggle()BananaUI.ToggleUI()end
function window:Destroy()self.Destroyed=true pcall(BananaUI.DestroyUI)end
function window:SetUIScale()end
lastStatus=nil
local function listOf(values)
local out={}
for _,v in ipairs(values or{})do table.insert(out,tostring(v))end
return out
end
local function multiDropdown(group,s)
local selected,known,building={},{},false
local cb=s.Callback
local function emit()
local out={}
for name,on in pairs(selected)do if on then table.insert(out,name)end end
table.sort(out)
if cb and not building then pcall(cb,out)end
end
local function addOption(name)
if known[name]then return end
known[name]=true
building=true
group:AddToggle(nil,{Text=name,Default=selected[name]or false,Callback=function(on)
if building then return end
selected[name]=on and true or nil
emit()
end})
building=false
end
for key,value in pairs(s.Value or{})do
if type(key)=="string"and value then selected[key]=true
elseif type(value)=="string"then selected[value]=true end
end
for _,name in ipairs(listOf(s.Values))do addOption(name)end
return {Refresh=function(_,list)for _,name in ipairs(listOf(list))do addOption(name)end end,SetValue=function()end}
end
function window:Tab(setting)
local page=mainPage:AddTab(tostring(setting.Title or"Tab"))
local group=page:AddLeftGroupbox(tostring(setting.Title or"Opções"))
local tab={}
function tab:Select()end
function tab:Paragraph(s)
local label=group:AddLabel("")
local title=s.Title and tostring(s.Title)or""
local function set(text)
local shown=tostring(text or"")
label:SetText(title~=""and(title..": "..shown)or shown)
end
set(s.Desc)
return {SetDesc=function(_,text)set(text)end}
end
function tab:Button(s)
group:AddButton({Title=tostring(s.Title or""),Callback=s.Callback or function()end})
end
function tab:Toggle(s)
local t=group:AddToggle(nil,{Text=tostring(s.Title or""),Default=s.Value and true or false,Callback=s.Callback})
return {Set=function(_,v)t.SetStage(v and true or false)end}
end
function tab:Slider(s)
local v=s.Value or{}
group:AddSlider({Text=tostring(s.Title or""),Min=v.Min or 0,Max=v.Max or 100,Default=v.Default or v.Min or 0,Precise=(tonumber(s.Step)or 1)<1,Callback=s.Callback})
end
function tab:Dropdown(s)
if s.Multi then return multiDropdown(group,s)end
local d=group:AddDropdown(nil,{Text=tostring(s.Title or""),Values=listOf(s.Values),Default=type(s.Value)=="string"and s.Value or nil,Callback=s.Callback})
return {Refresh=function(_,list)d:GetNewList(listOf(list))end,SetValue=function(_,v)d:SetValue(v)end}
end
function tab:Input(s)
group:AddInput(nil,{Text=tostring(s.Title or""),Default=tostring(s.Value or""),Placeholder=tostring(s.Placeholder or""),Callback=s.Callback})
end
return tab
end
local function newTab(title,icon)return window:Tab({Title=title,Icon=icon})end
local function paragraph(tab,title,desc)return tab:Paragraph({Title=title,Desc=desc})end
local function button(tab,title,cb)return tab:Button({Title=title,Callback=cb})end
local function toggle(tab,title,value,cb)return tab:Toggle({Title=title,Value=value and true or false,Callback=cb})end
local function slider(tab,title,value,min,max,cb)return tab:Slider({Title=title,Step=1,Value={Min=min,Max=max,Default=value},Callback=function(v)cb(tonumber(v))end})end
local farm=newTab("Farm","swords")
statusParagraph=paragraph(farm,"Banana Farm","Interface do Banana Hub. Os itens abaixo ainda NÃO foram portados: ligar um só avisa, nada roda.")
sessionParagraph=paragraph(farm,"Sessão","-")
local farmItems={
"Auto Farm Level",
"Auto Farm Nearest",
"Auto Factory Raid",
"Auto Pirate Raid",
"Auto Farm Ectoplasm",
"Auto Farm Chest",
"Auto Chest Bypass",
"Stop Items",
"Auto Farm Berry",
"Auto Farm Berry + Hop",
"Auto Kill Mob",
"Auto Farm All Island",
"Auto Farm Elite",
"Auto Farm Elite + Hop",
"Auto Attack Rip Indra",
"Auto Unlocked Haki",
"Auto Farm Cake Prince",
"Accept Quests",
"Auto Summon Cake Prince",
"Auto Dough King [Fully]",
"Auto Farm Dough King",
"Auto Farm Dough King + Hop",
"Auto Farm Bone",
"Auto Soul Reaper",
"Auto Random Bones",
"Auto Try Luck Gravestone",
"Auto Pray Gravestone",
"Auto Farm Boss TOTS",
"Auto Summon Boss",
"Auto Farm Materials",
"Auto Farm Boss",
"Auto Farm All Boss",
"Auto Mastery Fruits",
"Auto Mastery Gun",
"Auto Mastery All Sword",
"Auto Farm Magnet Token"
}
for _,name in ipairs(farmItems)do
toggle(farm,"[não portado] "..name,false,function(on)
if on then statusParagraph:SetDesc(name..": ainda não portado. Nada foi ligado.")end
end)
end
local extra=newTab("Extras","package")
rollParagraph=paragraph(extra,"Rolagem","-")
button(extra,"Rolar agora",doRoll)
toggle(extra,"Auto Roll",ROLL.auto,function(v)ROLL.auto=v end)
slider(extra,"Intervalo (min)",ROLL.minutes,1,120,function(v)ROLL.minutes=v end)
local raidTab=newTab("Raid","flame")
raidParagraph=paragraph(raidTab,"Raid","parado")
toggle(raidTab,"Auto Raid (pausa o Auto Bones)",state.raid,setRaid)
raidTab:Dropdown({Title="Chip da raid",Values=RAID.CHIPS,Value=RAID.CHIP,Callback=function(v)RAID.CHIP=v state.bought,state.lastStart=false,-math.huge end})
toggle(raidTab,"Pagar o chip com fruta barata (tira do seu inventário)",state.raidFruit,function(v)state.raidFruit=v end)
toggle(raidTab,"Recomprar chip a cada raid",state.raidRepeat,function(v)state.raidRepeat=v end)
button(raidTab,"Comprar chip Law (Order)",function()task.spawn(function()
local ok,res=pcall(function()commF:InvokeServer("BlackbeardReward","Microchip","1")return commF:InvokeServer("BlackbeardReward","Microchip","2")end)
raidStatus("chip Law: "..(ok and tostring(res)or"ERRO "..tostring(res)))
end)end)
toggle(raidTab,"Comprar chip selecionado",state.raidBuy,function(v)state.raidBuy,state.bought,state.lastStart=v,false,-math.huge end)
toggle(raidTab,"Iniciar raid",state.raidStart,function(v)state.raidStart,state.lastStart=v,-math.huge end)
button(raidTab,"Diagnóstico da raid",function()
local ok,message=pcall(diagnose)
raidStatus(ok and message or"ERRO: "..tostring(message))
end)
local eventsTab=newTab("Eventos","ship")
EV.paragraphs={}
local function evStatus(tab,title)
local p=paragraph(tab,title,EV.text or"parado")
table.insert(EV.paragraphs,p)
return p
end
evStatus(eventsTab,"Eventos do mar")
seaParagraph=paragraph(eventsTab,"Barco","-")
button(eventsTab,"Comprar Lantern",buyBoat)
if EV.sea<2 then
paragraph(eventsTab,"Indisponível","Os eventos do mar do KAKAH só existem no Sea 2 e no Sea 3.")
else
local function ev(title,key)toggle(eventsTab,title,EV.on[key],function(v)EV.set(key,v)end)end
paragraph(eventsTab,"Como usar","Ligue UM toggle da seção 1. O script voa até o vendedor de barcos, compra o barco, senta, navega pela zona escolhida e ataca o evento assim que aparecer, sem esperar parado. Pausa se Auto Bones ou Auto Raid estiverem ligados. As skills vêm da aba Skills.")
paragraph(eventsTab,"1. CAÇA AUTOMÁTICA","Um clique: compra o barco, navega e caça.")
ev("TODOS os Sea Events","allSea")
ev("Auto Sea Beast","beast")
if EV.sea==2 then
ev("Auto Shark & Piranha (mar)","shark")
ev("Auto Shark","mob_Shark")
ev("Auto Piranha","mob_Piranha")
slider(eventsTab,"Altura sobre a Sea Beast (padrão 300, valor do KAKAH)",300,80,400,function(v)EV.beastHover=v end)
end
if EV.sea==3 then
ev("Auto Ghost Ship (barcos pirata)","ghost")
ev("Auto Shark & Mobs (mar)","shark")
ev("Auto Terrorshark","mob_Terrorshark")
ev("Auto Shark","mob_Shark")
ev("Auto Piranha","mob_Piranha")
ev("Auto Fish Crew","mob_Fish Crew Member")
ev("Auto Haunted Crew (nome do Exion, não testado)","mob_Haunted Crew Member")
ev("Auto Lava Golem (Prehistoric Island, nome não verificado)","mob_Lava Golem")
ev("Auto Leviathan (Frozen Dimension + luta; use a zona Lv 6)","leviathan")
slider(eventsTab,"Altura sobre Sea Beast e Leviathan (padrão 300, valor do KAKAH)",300,80,400,function(v)EV.beastHover=v end)
paragraph(eventsTab,"2. MIRAGE ISLAND","Navega até a ilha aparecer e leva você ao topo ou à Blue Gear.")
ev("Auto Mirage (navega até aparecer e vai ao topo)","mirageAuto")
ev("Mirage: ir na Blue Gear quando visível","mirageGear")
ev("Mirage Hop (trocar de servidor em vez de navegar)","mirageHop")
local mirageP=paragraph(eventsTab,"Status da Mirage",EV.mirageStatus())
button(eventsTab,"Atualizar status da Mirage Island",function()mirageP:SetDesc(EV.mirageStatus())end)
button(eventsTab,"Ir ao vendedor de frutas da Mirage",function()EV.travelTo("dealer")end)
button(eventsTab,"Ir ao ponto mais alto da Mirage",function()EV.travelTo("top")end)
button(eventsTab,"Ir à Blue Gear (se visível)",function()EV.travelTo("gear")end)
button(eventsTab,"Cancelar viagem",EV.cancelTravel)
paragraph(eventsTab,"3. NAVEGAÇÃO E BARCO","Só navegar (sem caçar), zona de patrulha e ajustes do barco.")
ev("Auto Sail (Rough Sea, só navegar)","sail")
eventsTab:Dropdown({Title="Zona do mar",Values=EV.zoneList(),Value=EV.zone,Callback=EV.setZone})
button(eventsTab,"Salvar posição atual como Minha zona",EV.saveZone)
toggle(eventsTab,"Patrulhar ao redor da zona (vai e volta 1500 studs; desligado = fica parado na zona)",EV.zoneLoop,function(v)EV.zoneLoop=v EV.leg=false end)
ev("Speed Boat","speedBoat")
slider(eventsTab,"Velocidade do barco",300,50,1000,function(v)EV.boatSpeed=v end)
ev("Barco atravessa rochas","noRock")
paragraph(eventsTab,"4. DIAGNÓSTICO","Copia os nomes de SeaBeasts, Enemies, NPCs e Map para achar nomes novos.")
button(eventsTab,"Diagnóstico: copiar nomes do mar",function()local ok,e=pcall(EV.seaDump)if not ok then say("ERRO: "..tostring(e))end end)
else
paragraph(eventsTab,"Sea 2","Sem rota de patrulha verificada: o script compra o MarineBrigade, leva ao ponto de espera do KAKAH e ataca a Sea Beast quando aparecer.")
end
end
local itemTab=newTab("Itens","gift")
evStatus(itemTab,"Status do item ativo")
paragraph(itemTab,"Como usar","Cada seção abaixo é um item/evento com tudo dele junto. Todos pausam com Auto Bones ou Auto Raid ligados e usam a arma escolhida na aba Farm. Prioridade quando vários estão ligados: Saber, Skull Guitar, depois Sea 2/Sea 3, Bartilo, Race V2/V3 e Darkbeard, depois Godhuman, CDK e Dough King.")
if EV.sea==1 then
paragraph(itemTab,"━━ SABER (Sea 1) ━━","Portado do main.luau: puzzle da selva, tocha, copo, Rich Son, Mob Leader, relíquia e Saber Expert. Abandona a missão atual ao ligar.")
toggle(itemTab,"Auto Saber",EV.on.saber,function(v)EV.set("saber",v)end)
end
if EV.sea>=2 then
paragraph(itemTab,"━━ GODHUMAN (Sea 2 e 3) ━━","Compra os estilos na ordem certa (gasta beli e fragmentos), farma materiais e pode trocar de Sea.")
toggle(itemTab,"Auto Godhuman",EV.on.godhuman,function(v)EV.set("godhuman",v)end)
paragraph(itemTab,"━━ SKULL GUITAR (Sea 2 e 3) ━━","Portado do main.luau (GetSG): ritual dos túmulos (lua cheia à noite), pântano com 6 Living Zombie, túmulos, fantasma, troféus, canos e craft. Materiais: 500 Bones e 5000 fragmentos (raid) no Sea 3, 250 Ectoplasm nos navios do Sea 2 (viaja sozinho). Level 2300+.")
toggle(itemTab,"Auto Skull Guitar",EV.on.skullGuitar,function(v)EV.set("skullGuitar",v)end)
end
if EV.sea==1 then
paragraph(itemTab,"━━ DESBLOQUEAR SEA 2 (Sea 1) ━━","Portado do main.luau: detetive, chave, Ice Admiral e viagem. Precisa de level 700.")
toggle(itemTab,"Auto Desbloquear Sea 2",EV.on.unlock2,function(v)EV.set("unlock2",v)end)
end
if EV.sea==2 then
paragraph(itemTab,"━━ DESBLOQUEAR SEA 3 (Sea 2) ━━","Portado do main.luau: Trevor (fruta de 1M+ no inventário), quest do rip_indra, Don Swan e viagem. Precisa de level 1500.")
toggle(itemTab,"Auto Desbloquear Sea 3",EV.on.unlock3,function(v)EV.set("unlock3",v)end)
paragraph(itemTab,"━━ BARTILO (Sea 2) ━━","Portado do main.luau: Swan Pirates, Jeremy e as 8 placas até o Warrior Helmet. Precisa de level 850.")
toggle(itemTab,"Auto Bartilo",EV.on.bartilo,function(v)EV.set("bartilo",v)end)
paragraph(itemTab,"━━ RAÇA (Sea 2) ━━","Portado do main.luau. V2: Alquimista, flores 1, 2 e 3 (precisa de 500000 beli e level 850). V3: Wenlocktoad com Human (Jeremy, Diamond, Orbitus) e Rabbit (30 baús); Fishman precisa da caça Sea Beast da aba Eventos. Level 1000.")
toggle(itemTab,"Auto Race V2",EV.on.raceV2,function(v)EV.set("raceV2",v)end)
toggle(itemTab,"Auto Race V3",EV.on.raceV3,function(v)EV.set("raceV3",v)end)
end
if EV.sea==3 then
paragraph(itemTab,"━━ CDK (Sea 3) ━━","Tushita + Yama + provas. Usa a arma Sword e tem prioridade sobre os outros eventos.")
toggle(itemTab,"Auto CDK (Tushita + Yama)",EV.on.cdk,function(v)EV.set("cdk",v)end)
toggle(itemTab,"CDK Hop (trocar de servidor se a Cake Queen não estiver)",EV.on.cdkHop,function(v)EV.set("cdkHop",v)end)
toggle(itemTab,"Auto Yama (Elite Hunter >= 30, clica em SealedKatana)",EV.on.yama,function(v)EV.set("yama",v)end)
toggle(itemTab,"Auto Tushita (mata a Longma)",EV.on.tushita,function(v)EV.set("tushita",v)end)
toggle(itemTab,"Auto Holy Torch (rota de 5 pontos)",EV.on.holy,function(v)EV.set("holy",v)end)
button(itemTab,"Abrir porta do CDK (perto da porta)",function()task.spawn(function()
pcall(function()commF:InvokeServer("CDKQuest","DoorNpc")commF:InvokeServer("CDKQuest","OpenDoor",true)end)
end)end)
local cdkP=paragraph(itemTab,"Etapa do CDK","(use o botão abaixo)")
button(itemTab,"Ver etapa do CDK",function()task.spawn(function()cdkP:SetDesc(EV.cdkReport())end)end)
paragraph(itemTab,"━━ KITSUNE (Sea 3) ━━","Portado do Fai Fao Hub; coordenadas e nomes não verificados nesta versão do jogo.")
local kitsuneP=paragraph(itemTab,"Kitsune Island",EV.kitsuneStatus())
button(itemTab,"Atualizar status da Kitsune Island",function()kitsuneP:SetDesc(EV.kitsuneStatus())end)
toggle(itemTab,"ESP da Kitsune Island",EV.aux.kitsuneEsp,function(v)EV.set("kitsuneEsp",v)end)
toggle(itemTab,"Voar ao santuário da Kitsune",EV.on.kitsuneTween,function(v)EV.set("kitsuneTween",v)end)
toggle(itemTab,"Coletar Azure Ambers",EV.on.azure,function(v)EV.set("azure",v)end)
paragraph(itemTab,"━━ RAÇA (Sea 3) ━━","Portado do Fai Fao Hub; não verificado nesta versão do jogo.")
button(itemTab,"Race Door (requestEntrance + voar até a porta da sua raça)",function()EV.set("raceDoor",true)end)
toggle(itemTab,"Auto Trial (por raça)",EV.on.trial,function(v)EV.set("trial",v)end)
end
paragraph(itemTab,"━━ OUTROS ━━","Itens avulsos.")
button(itemTab,"Resgatar todos os códigos (lista do main.luau)",EV.redeemCodes)
if EV.sea==3 then
toggle(itemTab,"Random Bone (Bones/Buy; só compra com ossos > 0)",EV.aux.randomBone,function(v)EV.set("randomBone",v)end)
end
local bossTab=newTab("Bosses","skull")
evStatus(bossTab,"Bosses")
if EV.sea==3 then
paragraph(bossTab,"━━ ELITE HUNTER ━━","Deandre, Urban e Diablo.")
toggle(bossTab,"Auto Elite Hunter (Deandre, Urban, Diablo)",EV.on.elite,function(v)EV.set("elite",v)end)
toggle(bossTab,"Auto Elite Hop (sem elite no servidor, troca; precisa do Auto Elite Hunter ligado)",EV.on.eliteHop,function(v)EV.set("eliteHop",v)end)
paragraph(bossTab,"━━ DOUGH KING ━━","Cocoa, Elite, Sweet Chalice e boss. Tem prioridade sobre o Elite.")
toggle(bossTab,"Auto Dough King",EV.on.dough,function(v)EV.set("dough",v)end)
toggle(bossTab,"Dough King Hop (trocar de servidor se não houver elite)",EV.on.dkHop,function(v)EV.set("dkHop",v)end)
elseif EV.sea==2 then
paragraph(bossTab,"━━ DARKBEARD (Sea 2) ━━","Portado do main.luau: ataca o Darkbeard quando ele aparece no servidor.")
toggle(bossTab,"Auto Darkbeard",EV.on.darkbeard,function(v)EV.set("darkbeard",v)end)
else
paragraph(bossTab,"Indisponível","Elite Hunter e Dough King só existem no Sea 3; Darkbeard no Sea 2.")
end
if EV.sea>=2 then
local skillTab=newTab("Skills","zap")
paragraph(skillTab,"Skills","Usadas pelo Sea Beast, barcos pirata e Auto Spam Skill.")
local okSkills,errSkills=pcall(function()
skillTab:Dropdown({Title="Armas que usam skill",Values={"Devil Fruit","Melee","Sword","Gun"},Value=EV.weaponList(),Multi=true,AllowNone=true,Callback=function(v)EV.setWeapons(v)end})
skillTab:Dropdown({Title="Skills para spam",Values={"Z","X","C","V","F"},Value=EV.skillList(),Multi=true,AllowNone=true,Callback=function(v)EV.setSkills(v)end})
end)
if not okSkills then warn("[Catapimbas Hub] menu de skills dos eventos falhou: "..tostring(errSkills))end
toggle(skillTab,"Auto Spam Skill (sempre, mesmo sem evento)",EV.on.spam,function(v)EV.set("spam",v)end)
for _,key in ipairs({"Z","X","C","V","F"})do
local okHold,errHold=pcall(function()
skillTab:Slider({Title="Tempo segurando "..key.." (s, 0 = padrão 0.05)",Step=0.1,Value={Min=0,Max=15,Default=0},Callback=function(v)
v=tonumber(v)or 0
EV.hold[key]=v>0 and v or nil
end})
end)
if not okHold then warn("[Catapimbas Hub] slider de "..key.." falhou: "..tostring(errHold))break end
end
end
local hopTab=newTab("Hop","globe")
HOP.paragraph=paragraph(hopTab,"Hop",HOP.on and"retomando..."or"parado")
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
HOP.boss=b and b.label or""
HOP.save()
HOP.status(b and("alvo: "..b.label)or"boss removido; usando nome manual")
end})
end)
if not okBoss then warn("[Catapimbas Hub] menu de boss falhou: "..tostring(errBoss))end
end
hopTab:Dropdown({Title="Tipo de alvo",Values={"Mob em Enemies","Qualquer objeto"},Value=HOP.kind=="enemy"and"Mob em Enemies"or"Qualquer objeto",Callback=function(v)HOP.kind=(v=="Mob em Enemies")and"enemy"or"workspace"HOP.save()end})
local okInput,errInput=pcall(function()
hopTab:Input({Title="Nome do alvo",Value=HOP.target or"",Placeholder="nome ou parte do nome",Callback=function(v)HOP.target=tostring(v or"")HOP.save()end})
end)
if not okInput then warn("[Catapimbas Hub] campo de texto indisponível nesta versão do WindUI: "..tostring(errInput))end
button(hopTab,"Checar este servidor agora",function()task.spawn(HOP.checkNow)end)
button(hopTab,"Esquecer servidores visitados",HOP.clearVisited)
slider(hopTab,"Espera ao entrar (s)",HOP.settle,3,30,function(v)HOP.settle=v HOP.save()end)
button(hopTab,"Hop para servidor mais vazio",function()task.spawn(HOP.hopLowest)end)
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
playerP:SetDesc(string.format("ping: %s ms\nlua: %s\nraça: %s\narma: %s (categoria %s)",ping and tostring(math.floor(ping))or"?",checkMoon(),checkRace(),t and t.Name or"nenhuma equipada",CATEGORIES[state.category]))
end)
if not ok then playerP:SetDesc("ERRO: "..tostring(err))end
end)
end)
button(utilTab,"Copiar Job Id",function()jobP:SetDesc(clip(game.JobId,"AutoBones_jobid.txt")..": "..game.JobId)end)
local joinId=""
pcall(function()utilTab:Input({Title="Job Id para entrar",Value="",Placeholder="cole o Job Id",Callback=function(v)joinId=tostring(v or"")end})end)
button(utilTab,"Entrar no Job Id",function()
local id=string.match(joinId,"^%s*(.-)%s*$")
if id==""then jobP:SetDesc("cole um Job Id primeiro")return end
local ok,e=pcall(function()HOP.tp:TeleportToPlaceInstance(game.PlaceId,id,LP)end)
if not ok then jobP:SetDesc("ERRO: "..tostring(e))end
end)
button(utilTab,"Reentrar neste servidor",function()
local ok,e=pcall(function()HOP.tp:TeleportToPlaceInstance(game.PlaceId,game.JobId,LP)end)
if not ok then jobP:SetDesc("ERRO: "..tostring(e))end
end)
button(utilTab,"Reentrar no jogo",function()
local ok,err=pcall(function()TeleportService:Teleport(game.PlaceId,LP)end)
if not ok then jobP:SetDesc("ERRO: "..tostring(err))end
end)
local diagP=paragraph(utilTab,"Diagnóstico completo","(não rodado)")
button(utilTab,"Rodar diagnóstico completo (copia sozinho)",function()
diagP:SetDesc("rodando...")
task.spawn(function()
local ok,summary=pcall(EV.diagnose)
diagP:SetDesc(ok and summary or("ERRO: "..tostring(summary)))
end)
end)
button(utilTab,"Copiar último diagnóstico",function()
diagP:SetDesc(EV.lastDiag and clip(EV.lastDiag,"AutoBones_diag.txt")or"rode o diagnóstico primeiro")
end)
do
local more=newTab("Mais","plus")
local info=paragraph(more,"Mais opções","-")
local flags,stat={},"Melee"
local function show(text)if windowAlive()then info:SetDesc(tostring(text))end end
local function call(...)
if not commF then show("CommF_ não encontrado")return nil end
local args={...}
local ok,res=pcall(function()return commF:InvokeServer(table.unpack(args))end)
if not ok then show("ERRO: "..tostring(res))return nil end
return res
end
local function opt(title,key)toggle(more,title,false,function(v)flags[key]=v end)end
more:Dropdown({Title="Status para distribuir",Values={"Melee","Defense","Sword","Gun","Demon Fruit"},Value=stat,Callback=function(v)stat=v end})
opt("Auto Stats","stats")
opt("Auto Guardar Fruta","store")
opt("Auto Haki (Buso)","buso")
opt("Auto Baú (desligue os farms antes)","chest")
opt("Auto Find Fruit (voa até a fruta solta no mapa; desligue os farms antes)","findFruit")
opt("ESP de jogadores","espPlayer")
opt("ESP de frutas soltas","espFruit")
opt("ESP de baús","espChest")
button(more,"Spy: ver pista do Leviathan",function()task.spawn(function()
local r=call("InfoLeviathan","1")
if r==5 then show("Spy: o Leviathan está lá fora")elseif r~=nil then show("Spy respondeu: "..tostring(r))end
end)end)
button(more,"Spy: subornar (gasta fragmentos)",function()task.spawn(function()
local r=call("InfoLeviathan","2")
if r~=nil then show("suborno: "..tostring(r))end
end)end)
button(more,"Ver progresso do Cake Prince",function()task.spawn(function()show(call("CakePrinceSpawner"))end)end)
button(more,"Comprar cor de Haki",function()task.spawn(function()show(call("ColorsDealer","2"))end)end)
local function storeFruits()
for _,holder in pairs({LP:FindFirstChildOfClass("Backpack"),LP.Character})do
for _,tool in ipairs(holder:GetChildren())do
local name=tool:IsA("Tool")and tool:FindFirstChild("EatRemote",true)and tool:GetAttribute("OriginalName")
if name then call("StoreFruit",name,tool)end
end
end
end
local visited=setmetatable({},{__mode="k"})
local function nextChest()
local char=LP.Character
local root=char and char:FindFirstChild("HumanoidRootPart")
if not root or EV.manual or state.on or state.raid then return end
local best,bestD,bestPos
for _,chest in ipairs(game:GetService("CollectionService"):GetTagged("_ChestTagged"))do
if chest:IsDescendantOf(workspace)and not chest:GetAttribute("IsDisabled")and os.clock()-(visited[chest]or-math.huge)>60 then
local pos=chest:GetPivot().Position
local d=(pos-root.Position).Magnitude
if not bestD or d<bestD then best,bestD,bestPos=chest,d,pos end
end
end
if best then
visited[best]=os.clock()
EV.manual={kind="chest",target={Parent=true,Position=bestPos},offset=Vector3.zero,since=os.clock()}
else show("nenhum baú carregado por perto")end
end
local esp=setmetatable({},{__mode="k"})
local function espPass(kind,items,color)
local seen={}
for _,it in ipairs(items)do
local a=it[1]
local rec=esp[a]
if not rec or not rec.bill.Parent then
local bill=Instance.new("BillboardGui")
bill.Name,bill.Size,bill.StudsOffset,bill.AlwaysOnTop,bill.Adornee="AutoBonesEsp",UDim2.fromOffset(200,40),Vector3.new(0,2,0),true,a
local l=Instance.new("TextLabel")
l.BackgroundTransparency,l.Size,l.Font,l.TextSize,l.TextStrokeTransparency,l.TextColor3=1,UDim2.fromScale(1,1),Enum.Font.Code,14,0.5,color
l.Parent=bill
bill.Parent=a
rec={bill=bill,label=l,kind=kind}
esp[a]=rec
end
rec.label.Text=it[2]
seen[a]=true
end
for a,rec in pairs(esp)do if rec.kind==kind and not seen[a]then rec.bill:Destroy()esp[a]=nil end end
end
local function clearEsp(kind)
if kind then espPass(kind,{})else for _,k in ipairs({"player","fruit","chest"})do espPass(k,{})end end
end
local function meters(root,pos)return math.floor((root.Position-pos).Magnitude/3+0.5)end
local function droppedFruits()
local list={}
for _,v in ipairs(workspace:GetChildren())do
if #list>=50 then break end
local handle=string.find(v.Name,"Fruit")and v:FindFirstChild("Handle")
if handle and handle:IsA("BasePart")then table.insert(list,{handle,v.Name})end
end
return list
end
local function espUpdate(root)
if flags.espPlayer then
local items={}
for _,pl in ipairs(game:GetService("Players"):GetPlayers())do
local c=pl~=LP and pl.Character
local head=c and c:FindFirstChild("Head")
if head then
local h=c:FindFirstChildOfClass("Humanoid")
table.insert(items,{head,pl.Name.." | "..meters(root,head.Position).." M"..(h and(" | "..math.floor(h.Health).." HP")or"")})
end
end
espPass("player",items,Color3.fromRGB(255,80,80))
else clearEsp("player")end
if flags.espFruit then
local items={}
for _,f in ipairs(droppedFruits())do table.insert(items,{f[1],f[2].." | "..meters(root,f[1].Position).." M"})end
espPass("fruit",items,Color3.fromRGB(255,170,40))
else clearEsp("fruit")end
if flags.espChest then
local items={}
for _,chest in ipairs(game:GetService("CollectionService"):GetTagged("_ChestTagged"))do
if #items>=150 then break end
local part=chest:IsA("BasePart")and chest or chest:FindFirstChildWhichIsA("BasePart",true)
if part and chest:IsDescendantOf(workspace)and not chest:GetAttribute("IsDisabled")then
table.insert(items,{part,"Baú | "..meters(root,part.Position).." M"})
end
end
espPass("chest",items,Color3.fromRGB(80,245,245))
else clearEsp("chest")end
end
local function nextFruit()
local char=LP.Character
local root=char and char:FindFirstChild("HumanoidRootPart")
if not root or EV.manual or state.on or state.raid then return end
local best,bestD
for _,f in ipairs(droppedFruits())do
local d=(f[1].Position-root.Position).Magnitude
if not bestD or d<bestD then best,bestD=f[1],d end
end
if best then EV.manual={kind="fruit",target=best,offset=Vector3.zero,since=os.clock()}
else show("nenhuma fruta solta no mapa")end
end
task.spawn(function()
while state.alive and windowAlive()do
local ok,err=pcall(function()
if flags.stats then
local data=LP:FindFirstChild("Data")
local points=data and data:FindFirstChild("Points")
if points and points.Value>0 then call("AddPoint",stat,math.min(points.Value,3))end
end
if flags.store then storeFruits()end
if flags.buso and LP.Character and not LP.Character:FindFirstChild("HasBuso")then call("Buso")end
if flags.findFruit then nextFruit()end
if flags.chest then nextChest()end
local r=LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
if r then espUpdate(r)end
end)
if not ok then show("ERRO: "..tostring(err))end
task.wait(1)
end
pcall(clearEsp)
end)
end
do
-- ===== portado do RELZ HUB (OPEN_SOURCE_RELZ_HUB.txt): abas Teleporte, Loja e Jogador =====
-- dados (ilhas, NPCs, teleporters, compras) copiados por script do arquivo do RELZ; nada digitado a mão
local RZ_SEA=SEA_PLACE[game.PlaceId]
local myWin=window
local RZ_ISLANDS={
[1]={
{"WindMill","cf",CFrame.new(979.79895019531, 16.516613006592, 1429.0466308594)},
{"Marine","cf",CFrame.new(-2566.4296875, 6.8556680679321, 2045.2561035156)},
{"Middle Town","cf",CFrame.new(-690.33081054688, 15.09425163269, 1582.2380371094)},
{"Jungle","cf",CFrame.new(-1612.7957763672, 36.852081298828, 149.12843322754)},
{"Pirate Village","cf",CFrame.new(-1181.3093261719, 4.7514905929565, 3803.5456542969)},
{"Desert","cf",CFrame.new(944.15789794922, 20.919729232788, 4373.3002929688)},
{"Snow Island","cf",CFrame.new(1347.8067626953, 104.66806030273, -1319.7370605469)},
{"MarineFord","cf",CFrame.new(-4914.8212890625, 50.963626861572, 4281.0278320313)},
{"Colosseum","cf",CFrame.new(-1427.6203613281, 7.2881078720093, -2792.7722167969)},
{"Sky Island 1","cf",CFrame.new(-4869.1025390625, 733.46051025391, -2667.0180664063)},
{"Sky Island 2","enter",Vector3.new(-4607.82275, 872.54248, -1667.55688)},
{"Sky Island 3","enter",Vector3.new(-7894.6176757813, 5547.1416015625, -380.29119873047)},
{"Prison","cf",CFrame.new(4875.330078125, 5.6519818305969, 734.85021972656)},
{"Magma Village","cf",CFrame.new(-5247.7163085938, 12.883934020996, 8504.96875)},
{"Under Water Island","enter",Vector3.new(61163.8515625, 11.6796875, 1819.7841796875)},
{"Fountain City","cf",CFrame.new(5127.1284179688, 59.501365661621, 4105.4458007813)},
{"Shank Room","cf",CFrame.new(-1442.16553, 29.8788261, -28.3547478)},
{"Mob Island","cf",CFrame.new(-2850.20068, 7.39224768, 5354.99268)},
},
[2]={
{"The Cafe","cf",CFrame.new(-380.47927856445, 77.220390319824, 255.82550048828)},
{"Frist Spot","cf",CFrame.new(-11.311455726624, 29.276733398438, 2771.5224609375)},
{"Dark Area","cf",CFrame.new(3780.0302734375, 22.652164459229, -3498.5859375)},
{"Flamingo Mansion","cf",CFrame.new(-483.73370361328, 332.0383605957, 595.32708740234)},
{"Flamingo Room","cf",CFrame.new(2284.4140625, 15.152037620544, 875.72534179688)},
{"Green Zone","cf",CFrame.new(-2448.5300292969, 73.016105651855, -3210.6306152344)},
{"Factory","cf",CFrame.new(424.12698364258, 211.16171264648, -427.54049682617)},
{"Colossuim","cf",CFrame.new(-1503.6224365234, 219.7956237793, 1369.3101806641)},
{"Zombie Island","cf",CFrame.new(-5622.033203125, 492.19604492188, -781.78552246094)},
{"Two Snow Mountain","cf",CFrame.new(753.14288330078, 408.23559570313, -5274.6147460938)},
{"Punk Hazard","cf",CFrame.new(-6127.654296875, 15.951762199402, -5040.2861328125)},
{"Cursed Ship","cf",CFrame.new(923.40197753906, 125.05712890625, 32885.875)},
{"Ice Castle","cf",CFrame.new(6148.4116210938, 294.38687133789, -6741.1166992188)},
{"Forgotten Island","cf",CFrame.new(-3032.7641601563, 317.89672851563, -10075.373046875)},
{"Ussop Island","cf",CFrame.new(4816.8618164063, 8.4599885940552, 2863.8195800781)},
{"Mini Sky Island","cf",CFrame.new(-288.74060058594, 49326.31640625, -35248.59375)},
},
[3]={
{"Mansion","enter",Vector3.new(-12471.169921875, 374.94024658203, -7551.677734375)},
{"Port Town","cf",CFrame.new(-290.7376708984375, 6.729952812194824, 5343.5537109375)},
{"Great Tree","cf",CFrame.new(2681.2736816406, 1682.8092041016, -7190.9853515625)},
{"Castle On The Sea","enter",Vector3.new(-5083.26025390625, 314.6056823730469, -3175.673095703125)},
{"MiniSky","cf",CFrame.new(-260.65557861328, 49325.8046875, -35253.5703125)},
{"Hydra Island","cf",CFrame.new(5291.24951, 1005.4433, 393.762421, 0.994222522, 0.00000000945717726, -0.10733854, -0.00000000708227299, 1, 0.0000000225065655, 0.10733854, -0.0000000216163336, 0.994222522)},
{"Floating Turtle","cf",CFrame.new(-13274.528320313, 531.82073974609, -7579.22265625)},
{"Haunted Castle","cf",CFrame.new(-9515.3720703125, 164.00624084473, 5786.0610351562)},
{"Ice Cream Island","cf",CFrame.new(-902.56817626953, 79.93204498291, -10988.84765625)},
{"Peanut Island","cf",CFrame.new(-2062.7475585938, 50.473892211914, -10232.568359375)},
{"Cake Island","cf",CFrame.new(-1884.7747802734375, 19.327526092529297, -11666.8974609375)},
{"Cocoa Island","cf",CFrame.new(87.94276428222656, 73.55451202392578, -12319.46484375)},
{"Candy Island","cf",CFrame.new(-1014.4241943359375, 149.11068725585938, -14555.962890625)},
{"Tiki Outpost","cf",CFrame.new(-16218.6826, 9.08636189, 445.618408, -0.0610186495, 0.00000000110512588, -0.99813664, -0.0000000183458475, 1, 0.00000000222871765, 0.99813664, 0.0000000184476558, -0.0610186495)},
{"Dragon Dojo","cf",CFrame.new(5743.31934, 1206.90991, 936.011047, 0.475779682, -0.00000000366404773, -0.879564524, 0.0000000254969592, 1, 0.00000000962622693, 0.879564524, -0.000000027006184, 0.475779682)},
},
}
local RZ_NPCS={
[1]={
{"Random Devil Fruit",CFrame.new(-1436.19727, 61.8777695, 4.75247526, -0.557794094, 0.0000000274216543, 0.829979479, 0.0000000583273234, 1, 0.00000000616037932, -0.829979479, 0.0000000518467118, -0.557794094)},
{"Blox Fruits Dealer",CFrame.new(-923.255066, 7.67800522, 1608.61011, 1, 0, 0, 0, 1, 0, 0, 0, 1)},
{"Remove Devil Fruit",CFrame.new(5664.80469, 64.677681, 867.85907, 1, 0, 0, 0, 1, 0, 0, 0, 1)},
{"Ability Teacher",CFrame.new(-1057.67822, 9.65220833, 1799.49146, -0.865874112, -0.0000000926330159, 0.500262439, -0.0000000733759435, 1, 0.00000005816689, -0.500262439, 0.0000000136579752, -0.865874112)},
{"Dark Step",CFrame.new(-987.873047, 13.7778397, 3989.4978, 1, 0, 0, 0, 1, 0, 0, 0, 1)},
{"Electro",CFrame.new(-5389.49561, 13.283, -2149.80151, 1, 0, 0, 0, 1, 0, 0, 0, 1)},
{"Fishman Karate",CFrame.new(61581.8047, 18.8965912, 987.832703, 1, 0, 0, 0, 1, 0, 0, 0, 1)},
},
[2]={
{"Dargon Berath",CFrame.new(703.372986, 186.985519, 654.522034, 1, 0, 0, 0, 1, 0, 0, 0, 1)},
{"Mtsterious Man",CFrame.new(-2574.43335, 1627.92371, -3739.35767, 0.378697902, -0.00000000906400288, 0.92552036, -0.00000000895582009, 1, 0.0000000134578926, -0.92552036, -0.0000000133852689, 0.378697902)},
{"Mysterious Scientist",CFrame.new(-6437.87793, 250.645355, -4498.92773, 0.502376854, -0.0000000101223634, -0.864648759, 0.0000000234106086, 1, 0.00000000189508653, 0.864648759, -0.0000000211940012, 0.502376854)},
{"Awakening Expert",CFrame.new(-408.098846, 16.0459061, 247.432846, 0.028394036, 0.000000000617599138, 0.999596894, -0.00000000557905944, 1, -0.000000000459372484, -0.999596894, -0.00000000556376767, 0.028394036)},
{"Nerd",CFrame.new(-401.783722, 73.0859299, 262.306702, 1, 0, 0, 0, 1, 0, 0, 0, 1)},
{"Bar Manager",CFrame.new(-385.84726, 73.0458984, 316.088806, 1, 0, 0, 0, 1, 0, 0, 0, 1)},
{"Blox Fruits Dealer",CFrame.new(-450.725464, 73.0458984, 355.636902, -0.780352175, -0.000000027266168, 0.625340283, 0.00000000978516468, 1, 0.0000000558128797, -0.625340283, 0.0000000496727601, -0.780352175)},
{"Trevor",CFrame.new(-341.498322, 331.886444, 643.024963, 1, 0, 0, 0, 1, 0, 0, 0, 1)},
{"Enhancement Editor",CFrame.new(-346.820221, 72.9856339, 1194.36218, 1, 0, 0, 0, 1, 0, 0, 0, 1)},
{"Pirate Recruiter",CFrame.new(-428.072998, 72.9495239, 1445.32422, 1, 0, 0, 0, 1, 0, 0, 0, 1)},
{"Marines Recruiter",CFrame.new(-1349.77295, 72.9853363, -1045.12964, 0.866493046, 0, -0.499189168, 0, 1, 0, 0.499189168, 0, 0.866493046)},
{"Chemist",CFrame.new(-2777.45288, 72.9919434, -3572.25732, 1, 0, 0, 0, 1, 0, 0, 0, 1)},
{"Cyborg",CFrame.new(629.146851, 312.307373, -531.624146, 1, 0, 0, 0, 1, 0, 0, 0, 1)},
{"Ghoul Mark",CFrame.new(635.172546, 125.976357, 33219.832, 1, 0, 0, 0, 1, 0, 0, 0, 1)},
{"Guashiem",CFrame.new(937.953003, 181.083359, 33277.9297, 1, -0.0000000860126406, 0.0000000000000000381773896, 0.0000000860126406, 1, -0.000000000000000189969598, -0.000000000000000038177373, 0.000000000000000189969598, 1)},
{"El Admin",CFrame.new(1322.80835, 126.345039, 33135.8789, 0.988783717, -0.0000000869797603, -0.149354503, 0.0000000862223786, 1, -0.0000000115461916, 0.149354503, -0.00000000146101409, 0.988783717)},
{"El Rodolfo",CFrame.new(941.228699, 40.4686775, 32778.9922, -0.818029106, -0.0000000119524382, 0.575176775, -0.0000000128741648, 1, 0.00000000247053866, -0.575176775, -0.00000000538394795, -0.818029106)},
{"Arowe",CFrame.new(-1994.51038, 125.519142, -72.2622986, -0.16715166, -0.0000000655417338, -0.985931218, -0.0000000713315558, 1, -0.0000000543836585, 0.985931218, 0.0000000612376851, -0.16715166)},
},
[3]={
{"Blox Fruits Dealer",CFrame.new(-12511, 337, -7448)},
{"Remove Devil Fruit",CFrame.new(-5571, 1089, -2661)},
{"Horned Man",CFrame.new(-11890, 931, -8760)},
{"Hungey Man",CFrame.new(-10919, 624, -10268)},
{"Previous Hero",CFrame.new(-10368, 332, -10128)},
{"Butler",CFrame.new(-5125, 316, -3130)},
{"Lunoven",CFrame.new(-5117, 316, -3093)},
{"Elite Hunter",CFrame.new(-5420, 314, -2828)},
{"Player Hunter",CFrame.new(-5559, 314, -2840)},
{"Uzoth",CFrame.new(-9785, 852, 6667)},
},
}
local RZ_GATES={
[1]={Vector3.new(-7894, 5547, -380),Vector3.new(-4607, 874, -1667),Vector3.new(61163, 11, 1819),Vector3.new(61165.19140625, 0.18704631924629211, 1897.379150390625),Vector3.new(-1242.4625244140625, 4.787059783935547, 3901.282958984375),Vector3.new(4050, -1, -1814)},
[2]={Vector3.new(-390, 332, 673),Vector3.new(2285, 15, 905),Vector3.new(923, 126, 32852),Vector3.new(-6509, 83, -133)},
[3]={Vector3.new(-12462, 375, -7552),Vector3.new(5657.88623046875, 1013.0790405273438, -335.4996337890625),Vector3.new(-5036, 315, -3179),Vector3.new(-2097.3447265625, 4776.24462890625, -15013.4990234375),Vector3.new(5319, 23, -93),Vector3.new(5314.58203, 22.5364361, -125.942276),Vector3.new(28286, 14897, 103)},
}
local RZ_SHOP={
{group="Habilidades",items={
{title="Comprar Geppo",calls={{"BuyHaki", "Geppo"}}},
{title="Comprar Buso Haki",calls={{"BuyHaki", "Buso"}}},
{title="Comprar Soru",calls={{"BuyHaki", "Soru"}}},
{title="Comprar Observation Haki",calls={{"KenTalk", "Buy"}}},
}},
{group="Estilos de luta (voa até o NPC, Sea 3)",items={
{title="Comprar Black Leg",calls={{"BuyBlackLeg"}},pos=CFrame.new(-5043.64013671875, 371.3428955078125, -3183.39990234375)},
{title="Comprar Electro",calls={{"BuyElectro"}},pos=CFrame.new(-4993.2001953125, 314.5458679199219, -3198.06005859375)},
{title="Comprar Fishman Karate",calls={{"BuyFishmanKarate"}},pos=CFrame.new(-5017.39013671875, 371.3429260253906, -3187.530029296875)},
{title="Comprar Dragon Claw",calls={{"BlackbeardReward", "DragonClaw", "1"},{"BlackbeardReward", "DragonClaw", "2"}},pos=CFrame.new(-5043.64013671875, 371.3428955078125, -3183.39990234375)},
{title="Comprar Superhuman",calls={{"BuySuperhuman"}},pos=CFrame.new(-4997.52978515625, 371.3428955078125, -3197.4599609375)},
{title="Comprar Death Step",calls={{"BuyDeathStep"}},pos=CFrame.new(-4997.64013671875, 314.5458679199219, -3220.3701171875)},
{title="Comprar Sharkman Karate",calls={{"BuySharkmanKarate", true},{"BuySharkmanKarate"}},pos=CFrame.new(-4970.47998046875, 314.5458679199219, -3225.0400390625)},
{title="Comprar Electric Claw",calls={{"BuyElectricClaw"}},pos=CFrame.new(-10369.830078125, 331.6841125488281, -10126.490234375)},
{title="Comprar Dragon Talon",calls={{"BuyDragonTalon"}},pos=CFrame.new(-4993.2001953125, 314.5458679199219, -3198.06005859375)},
{title="Comprar God Human",calls={{"BuyGodhuman"}},pos=CFrame.new(-13775.5595703125, 334.65240478515625, -9877.669921875)},
{title="Comprar Sanguine Art",calls={{"BuySanguineArt", true},{"BuySanguineArt"}},pos=CFrame.new(-16514.859375, 23.1700382232666, -190.8429412841797)},
}},
{group="Espadas",items={
{title="Comprar Cutlass",calls={{"BuyItem", "Cutlass"}}},
{title="Comprar Katana",calls={{"BuyItem", "Katana"}}},
{title="Comprar Iron Mace",calls={{"BuyItem", "Iron Mace"}}},
{title="Comprar Dual Katana",calls={{"BuyItem", "Dual Katana"}}},
{title="Comprar Triple Katana",calls={{"BuyItem", "Triple Katana"}}},
{title="Comprar Pipe",calls={{"BuyItem", "Pipe"}}},
{title="Comprar Dual Headed Blade",calls={{"BuyItem", "Dual-Headed Blade"}}},
{title="Comprar Bisento",calls={{"BuyItem", "Bisento"}}},
{title="Comprar Soul Cane",calls={{"BuyItem", "Soul Cane"}}},
}},
{group="Armas de fogo",items={
{title="Comprar Slingshot",calls={{"BuyItem", "Slingshot"}}},
{title="Comprar Musket",calls={{"BuyItem", "Musket"}}},
{title="Comprar Flintlock",calls={{"BuyItem", "Flintlock"}}},
{title="Comprar Refined Fintlock",calls={{"BuyItem", "Refined Fintlock"}}},
{title="Comprar Cannon",calls={{"BuyItem", "Cannon"}}},
{title="Comprar Kabucha",calls={{"BlackbeardReward", "Slingshot", "1"},{"BlackbeardReward", "Slingshot", "2"}}},
}},
{group="Acessórios",items={
{title="Comprar Black Cape",calls={{"BuyItem", "Black Cape"}}},
{title="Comprar Swordsman Hat",calls={{"BuyItem", "Swordsman Hat"}}},
{title="Comprar Tomoe Ring",calls={{"BuyItem", "Tomoe Ring"}}},
}},
{group="Gasta fragmentos (pede confirmação)",items={
{title="Reset Stats",calls={{"BlackbeardReward", "Refund", "1"},{"BlackbeardReward", "Refund", "2"}}},
{title="Random Race",calls={{"BlackbeardReward", "Reroll", "1"},{"BlackbeardReward", "Reroll", "2"}}},
}},
}
local rz={id=0,speed=300,spec=false}
local function alive()return state.alive and window==myWin and windowAlive()end
local partCache={char=nil,at=-math.huge,list={}}
local function partsOf(char)
if partCache.char~=char or os.clock()-partCache.at>1 then
partCache.char,partCache.at,partCache.list=char,os.clock(),{}
for _,p in ipairs(char:GetDescendants())do if p:IsA("BasePart")then partCache.list[#partCache.list+1]=p end end
end
return partCache.list
end
-- ---------- Teleporte ----------
local tpTab=newTab("Teleporte","map-pin")
local tpInfo=paragraph(tpTab,"Status","parado")
local function tpSay(t)if alive()then pcall(function()tpInfo:SetDesc(tostring(t))end)end end
local function nearestGate(target,from)
local gates=RZ_GATES[RZ_SEA]
if not gates or target.Y<-60 then return nil end
local best,bestDist=nil,math.huge
for _,g in pairs(gates)do
local d=(g-target).Magnitude
if d<bestDist then best,bestDist=g,d end
end
if best and bestDist<=(target-from).Magnitude then return best end
return nil
end
local function flyTo(goal,id)
local touched,done,arrived={},false,false
local conn
conn=RunService.Heartbeat:Connect(function(dt)
if rz.id~=id or not state.alive then done=true return end
local char,hum,root=body()
if not(char and hum and root)or hum.Health<=0 then done=true return end
local delta=goal-root.Position
if delta.Magnitude<=3 then arrived,done=true,true return end
hum.PlatformStand=true
for _,p in ipairs(partsOf(char))do
if p.Parent and p.CanCollide then touched[p]=true p.CanCollide=false end
end
local step=rz.speed*dt
local pos=delta.Magnitude<=step and goal or root.Position+delta.Unit*step
root.AssemblyLinearVelocity=Vector3.zero
root.CFrame=CFrame.new(pos)*root.CFrame.Rotation
end)
while not done and state.alive do task.wait()end
conn:Disconnect()
local _,hum,root=body()
if hum then hum.PlatformStand=false end
if root then root.AssemblyLinearVelocity=Vector3.zero end
for p in pairs(touched)do if p.Parent then p.CanCollide=true end end
return arrived
end
local function travel(cf,label)
if state.on or state.raid then tpSay("desligue o Auto Bones/Raid antes de teleportar")return false end
local _,hum,root=body()
if not(hum and root)or hum.Health<=0 then tpSay("personagem indisponível")return false end
rz.id=rz.id+1
local id=rz.id
local target=cf.Position
local gate=nearestGate(target,root.Position)
if gate and commF then
tpSay("entrando pelo teleporte mais próximo")
pcall(function()commF:InvokeServer("requestEntrance",gate)end)
local _,_,r2=body()
if r2 then r2.CFrame=r2.CFrame+Vector3.new(0,50,0)end
task.wait(0.5)
if rz.id~=id then return false end
end
tpSay("voando para "..label)
local arrived=flyTo(target,id)
if rz.id==id then tpSay(arrived and("chegou: "..label)or"interrompido")end
return arrived
end
local function listNames(list)
local out={}
for _,e in ipairs(list or{})do out[#out+1]=e[1]end
if #out==0 then out[1]="(mar não reconhecido)"end
return out
end
local function entryByName(list,name)
for _,e in ipairs(list or{})do if e[1]==name then return e end end
end
slider(tpTab,"Velocidade do teleporte",rz.speed,50,1000,function(v)rz.speed=v end)
button(tpTab,"Cancelar teleporte",function()rz.id=rz.id+1 tpSay("cancelado")end)
local islandNames=listNames(RZ_ISLANDS[RZ_SEA])
local islandSel=islandNames[1]
tpTab:Dropdown({Title="Ilha",Values=islandNames,Value=islandSel,Callback=function(v)islandSel=v end})
button(tpTab,"Ir para a ilha",function()task.spawn(function()
local e=entryByName(RZ_ISLANDS[RZ_SEA],islandSel)
if not e then tpSay("ilha inválida")return end
if e[2]=="enter"then
if state.on or state.raid then tpSay("desligue o Auto Bones/Raid antes de teleportar")return end
if not commF then tpSay("CommF_ não encontrado")return end
local ok,res=pcall(function()return commF:InvokeServer("requestEntrance",e[3])end)
tpSay(ok and("requestEntrance "..e[1]..": "..tostring(res))or("ERRO: "..tostring(res)))
else travel(e[3],e[1])end
end)end)
local npcNames=listNames(RZ_NPCS[RZ_SEA])
local npcSel=npcNames[1]
tpTab:Dropdown({Title="NPC",Values=npcNames,Value=npcSel,Callback=function(v)npcSel=v end})
button(tpTab,"Ir até o NPC",function()task.spawn(function()
local e=entryByName(RZ_NPCS[RZ_SEA],npcSel)
if not e then tpSay("NPC inválido")return end
travel(e[2],e[1])
end)end)
local function playerNames()
local out={}
for _,p in ipairs(Players:GetPlayers())do if p~=LP then out[#out+1]=p.Name end end
if #out==0 then out[1]="(ninguém)"end
return out
end
local pNames=playerNames()
local playerSel=pNames[1]
local playerDrop=tpTab:Dropdown({Title="Jogador",Values=pNames,Value=playerSel,Callback=function(v)playerSel=v end})
button(tpTab,"Atualizar lista de jogadores",function()playerDrop:Refresh(playerNames())end)
button(tpTab,"Ir até o jogador",function()task.spawn(function()
local p=Players:FindFirstChild(playerSel)
local hr=p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
if not hr then tpSay("jogador não encontrado")return end
travel(hr.CFrame,p.Name)
end)end)
toggle(tpTab,"Espectar jogador",false,function(v)
rz.spec=v
if v then
task.spawn(function()
while rz.spec and alive()do
local p=Players:FindFirstChild(playerSel)
local h=p and p.Character and p.Character:FindFirstChildOfClass("Humanoid")
local cam=workspace.CurrentCamera
if h and cam then cam.CameraSubject=h end
task.wait(0.2)
end
end)
else
local _,hum=body()
local cam=workspace.CurrentCamera
if hum and cam then cam.CameraSubject=hum end
end
end)
-- ---------- Loja ----------
local shop=newTab("Loja","shopping-cart")
local shopInfo=paragraph(shop,"Loja","-")
local function shopSay(t)if alive()then pcall(function()shopInfo:SetDesc(tostring(t))end)end end
local function callAll(calls)
if not commF then shopSay("CommF_ não encontrado")return end
local out={}
for _,c in ipairs(calls)do
local ok,res=pcall(function()return commF:InvokeServer(table.unpack(c))end)
out[#out+1]=ok and tostring(res)or("ERRO "..tostring(res))
end
shopSay(table.concat(out," | "))
end
local armed={}
for _,group in ipairs(RZ_SHOP)do
paragraph(shop,"━━ "..group.group.." ━━","")
for _,item in ipairs(group.items)do
if item.title=="Reset Stats"or item.title=="Random Race"then
button(shop,item.title.." (clique 2x em até 5s)",function()
local now=os.clock()
if armed[item.title]and now-armed[item.title]<=5 then
armed[item.title]=nil
task.spawn(callAll,item.calls)
else
armed[item.title]=now
shopSay("clique de novo em até 5s para confirmar: "..item.title)
end
end)
else
button(shop,item.title,function()task.spawn(function()
if item.pos then
if RZ_SEA~=3 then shopSay(item.title..": as coordenadas do RELZ são do Sea 3; vá ao Sea 3")return end
if not travel(item.pos,item.title)then return end
end
callAll(item.calls)
end)end)
end
end
end
local legendary=false
toggle(shop,"Auto comprar espada lendária (dealer, a cada 2s)",false,function(v)
legendary=v
if v then task.spawn(function()
while legendary and alive()do
callAll({{"LegendarySwordDealer","1"},{"LegendarySwordDealer","2"},{"LegendarySwordDealer","3"}})
task.wait(2)
end
end)end
end)
-- ---------- Jogador ----------
local ply=newTab("Jogador","user")
local lp={walk=false,speed=100,jump=false,power=200,v3=false,v4=false,water=false,noclip=false,origSpeed=nil,origJump=nil}
local clipped={}
local function restoreClip()
for p in pairs(clipped)do if p.Parent then p.CanCollide=true end end
table.clear(clipped)
end
local function setWater(on)
pcall(function()workspace.Map["WaterBase-Plane"].Size=Vector3.new(1000,on and 112 or 80,1000)end)
end
slider(ply,"Velocidade de andar",lp.speed,16,500,function(v)lp.speed=v end)
toggle(ply,"Ativar velocidade de andar",false,function(v)
lp.walk=v
local _,hum=body()
if v then lp.origSpeed=hum and hum.WalkSpeed or lp.origSpeed
elseif hum and lp.origSpeed then hum.WalkSpeed=lp.origSpeed end
end)
slider(ply,"Força do pulo",lp.power,50,500,function(v)lp.power=v end)
toggle(ply,"Ativar força do pulo",false,function(v)
lp.jump=v
local _,hum=body()
if v then lp.origJump=hum and hum.JumpPower or lp.origJump
elseif hum and lp.origJump then hum.JumpPower=lp.origJump end
end)
toggle(ply,"No Clip",false,function(v)lp.noclip=v if not v then restoreClip()end end)
toggle(ply,"Andar na água",false,function(v)lp.water=v setWater(v)end)
toggle(ply,"Ativar Race V3 (spam ActivateAbility)",false,function(v)lp.v3=v end)
toggle(ply,"Ativar Race V4 (Y com a barra cheia; lógica do RELZ, não verificada)",false,function(v)lp.v4=v end)
button(ply,"Entrar no time Pirates",function()task.spawn(function()if commF then pcall(function()commF:InvokeServer("SetTeam","Pirates")end)end end)end)
button(ply,"Entrar no time Marines",function()task.spawn(function()if commF then pcall(function()commF:InvokeServer("SetTeam","Marines")end)end end)end)
table.insert(connections,RunService.Stepped:Connect(function()
if not alive()then return end
local char,hum=body()
if not(char and hum)then return end
if lp.walk then hum.WalkSpeed=lp.speed end
if lp.jump then hum.UseJumpPower=true hum.JumpPower=lp.power end
if lp.noclip then
for _,p in ipairs(partsOf(char))do
if p.Parent and p.CanCollide then clipped[p]=true p.CanCollide=false end
end
end
end))
task.spawn(function()
while alive()do
if lp.water then setWater(true)end
if lp.v3 then pcall(function()RS.Remotes.CommE:FireServer("ActivateAbility")end)end
if lp.v4 then
pcall(function()
local char=LP.Character
local energy=char and char:FindFirstChild("RaceEnergy")
if energy and tonumber(energy.Value)==1 and char.RaceTransformed.Default==false then
local VIM=game:GetService("VirtualInputManager")
VIM:SendKeyEvent(true,"Y",false,game)
task.wait(0.1)
VIM:SendKeyEvent(false,"Y",false,game)
end
end)
end
task.wait(0.2)
end
end)
table.insert(connections,{Disconnect=function()
restoreClip()
if lp.water then setWater(false)end
end})
end
-- ===== v45: mais funções portadas do RELZ HUB (abas Visual e Auto+) =====
;(function()
local myWin=window
local function alive()return state.alive and window==myWin and windowAlive()end
local flags={}
local GuiService=game:GetService("GuiService")

local visual=newTab("Visual","eye")
local info=paragraph(visual,"Status","-")
local function say(t)if alive()then pcall(function()info:SetDesc(tostring(t))end)end end

local gui=Instance.new("ScreenGui")
gui.Name,gui.ResetOnSpawn="AutoBonesEspPlus",false
gui.Parent=gethui and gethui()or LP:WaitForChild("PlayerGui")
local marks={}

local function partOf(inst)
if inst:IsA("BasePart")then return inst end
if inst:IsA("Model")then return inst:FindFirstChild("HumanoidRootPart")or inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart",true)end
return nil
end
local function children(name)
local f=workspace:FindFirstChild(name)
return f and f:GetChildren()or{}
end
local ESP={
{key="island",title="ESP de ilhas",color=Color3.fromRGB(255,255,255),list=function()
local origin=workspace:FindFirstChild("_WorldOrigin")
local f=origin and origin:FindFirstChild("Locations")
local out={}
for _,v in ipairs(f and f:GetChildren()or{})do if v.Name~="Sea"then table.insert(out,v)end end
return out
end},
{key="flower",title="ESP de flores (Race V2)",color=Color3.fromRGB(255,100,100),list=function()
local out={}
for _,v in ipairs(workspace:GetChildren())do
if v.Name=="Flower1"or v.Name=="Flower2"then table.insert(out,v)end
end
return out
end},
{key="npc",title="ESP de NPCs",color=Color3.fromRGB(120,220,120),list=function()return children("NPCs")end},
{key="mob",title="ESP de mobs",color=Color3.fromRGB(255,140,0),list=function()return enemies()end},
{key="beast",title="ESP de Sea Beast",color=Color3.fromRGB(80,160,255),list=function()return children("SeaBeasts")end},
}
local function drop(part)
local m=marks[part]
if m then m.bill:Destroy()marks[part]=nil end
end
local function espStep()
local _,_,root=body()
local seen={}
if root then
for _,kind in ipairs(ESP)do
if flags[kind.key]then
local count=0
for _,inst in ipairs(kind.list())do
local part=partOf(inst)
if part and count<120 then
count+=1
local m=marks[part]
if not m then
local bill=Instance.new("BillboardGui")
bill.Size,bill.AlwaysOnTop,bill.Adornee=UDim2.fromOffset(200,32),true,part
local label=Instance.new("TextLabel")
label.Size,label.BackgroundTransparency,label.TextStrokeTransparency=UDim2.fromScale(1,1),1,0.5
label.Font,label.TextSize,label.TextColor3=Enum.Font.Code,13,kind.color
label.Parent=bill
bill.Parent=gui
m={bill=bill,label=label}
marks[part]=m
end
local name=inst.Name=="Flower1"and"Flor azul"or inst.Name=="Flower2"and"Flor vermelha"or inst.Name
m.label.Text=string.format("%s | %d M",name,math.floor((part.Position-root.Position).Magnitude/3+0.5))
seen[part]=true
end
end
end
end
end
for part in pairs(marks)do if not seen[part]then drop(part)end end
end
for _,kind in ipairs(ESP)do toggle(visual,kind.title,false,function(v)flags[kind.key]=v end)end

local function damageCounter()
local a=RS:FindFirstChild("Assets")
local g=a and a:FindFirstChild("GUI")
return g and g:FindFirstChild("DamageCounter")
end
local function notifications()
local pg=LP:FindFirstChild("PlayerGui")
return pg and pg:FindFirstChild("Notifications")
end
local function setEnabled(find,on,label)
local o=find()
if o then o.Enabled=on else say(label.." não encontrado")end
end
local hidDamage,hidNotif,white=false,false,false
toggle(visual,"Esconder texto de dano",false,function(v)hidDamage=v setEnabled(damageCounter,not v,"DamageCounter")end)
toggle(visual,"Esconder notificações",false,function(v)hidNotif=v setEnabled(notifications,not v,"Notifications")end)
toggle(visual,"Tela branca (desliga o render 3D)",false,function(v)
white=v
local ok,e=pcall(function()RunService:Set3dRenderingEnabled(not v)end)
if not ok then say("ERRO: "..tostring(e))end
end)
button(visual,"Remover lava (só volta reentrando)",function()
local n=0
for _,place in ipairs({workspace,RS})do
for _,v in ipairs(place:GetDescendants())do
if v.Name=="Lava"then v:Destroy()n+=1 end
end
end
say(n.." objetos de lava removidos")
end)

local auto=newTab("Auto+","zap")
local autoInfo=paragraph(auto,"Status","-")
local function tell(t)if alive()then pcall(function()autoInfo:SetDesc(tostring(t))end)end end
local function call(...)
if not commF then tell("CommF_ não encontrado")return end
local args=table.pack(...)
local ok,r=pcall(function()return commF:InvokeServer(table.unpack(args,1,args.n))end)
tell(ok and(args[1]..": "..tostring(r))or("ERRO: "..tostring(r)))
end
toggle(auto,"Farmar QUALQUER mob (ligue o Auto Bones; desligue a Missão)",state.anyMob==true,function(v)
state.anyMob=v
state.target=nil
end)
toggle(auto,"Auto Awaken (gasta fragmentos)",false,function(v)flags.awaken=v end)
toggle(auto,"Auto Observação (Ken)",false,function(v)flags.ken=v end)
button(auto,"Salvar spawn aqui",function()task.spawn(call,"SetSpawnPoint")end)
toggle(auto,"Auto Rejoin ao desconectar",false,function(v)flags.rejoin=v end)
table.insert(connections,GuiService.ErrorMessageChanged:Connect(function(message)
if not(alive()and flags.rejoin)or message==""then return end
task.wait(5)
pcall(function()TeleportService:Teleport(game.PlaceId,LP)end)
end))

local function others()
local out={}
for _,p in ipairs(Players:GetPlayers())do if p~=LP then table.insert(out,p.Name)end end
return out
end
local watched,watching=nil,false
local function ownCamera()
local _,hum=body()
if hum then workspace.CurrentCamera.CameraSubject=hum end
end
local drop2=auto:Dropdown({Title="Jogador para assistir",Values=others(),Callback=function(v)watched=v end})
button(auto,"Atualizar jogadores",function()drop2:Refresh(others())end)
toggle(auto,"Assistir jogador",false,function(v)watching=v if not v then ownCamera()end end)

local cleaned=false
local function cleanup()
if cleaned then return end
cleaned=true
state.anyMob=false
if watching then ownCamera()end
if hidDamage then local o=damageCounter()if o then o.Enabled=true end end
if hidNotif then local o=notifications()if o then o.Enabled=true end end
if white then pcall(function()RunService:Set3dRenderingEnabled(true)end)end
table.clear(marks)
gui:Destroy()
end
table.insert(connections,{Disconnect=cleanup})

task.spawn(function()
local lastKen,lastAwaken=0,0
while alive()do
local ok,e=pcall(espStep)
if not ok then say("ERRO ESP: "..tostring(e))end
if flags.awaken and os.clock()-lastAwaken>=2 then lastAwaken=os.clock()call("Awakener","Awaken")end
if flags.ken and os.clock()-lastKen>=5 then
lastKen=os.clock()
pcall(function()RS.Remotes.CommE:FireServer("Ken",true)end)
end
if watching and watched then
local p=Players:FindFirstChild(watched)
local hum=p and p.Character and p.Character:FindFirstChildOfClass("Humanoid")
if hum then workspace.CurrentCamera.CameraSubject=hum end
end
task.wait(1)
end
cleanup()
end)
end)()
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
configParagraph:SetDesc(ok and"salva"or"ERRO: "..tostring(err))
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
window,statusParagraph,rollParagraph,seaParagraph,sessionParagraph,raidParagraph=nil,nil,nil,nil,nil,nil EV.paragraphs={}
elseif not state.alive then pcall(function()window:Destroy()end)end
return ok,err
end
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
b.Text=ok and"Menu"or"ERRO"
if not ok then warn(err)end
end
end)
openButton=gui
end
local ok,err=openWindow()
if not ok then
openButton:FindFirstChildOfClass("TextButton").Text="ERRO"
warn("[Catapimbas Hub] menu: "..tostring(err))
end
task.spawn(function()
while state.alive do
local good,e=pcall(updateSession)
if not good then warn("[Catapimbas Hub] sessão: "..tostring(e))end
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
local GREETING={ENABLED=true,SOUND_FILE="arrogante-neymar.mp3",VOLUME=1,CHAT=false,TEXT="arrogante posso mandar"}
local function playGreetingSound()
if type(isfile)~="function"or type(getcustomasset)~="function"then return false,"o executor não tem isfile/getcustomasset"end
if not isfile(GREETING.SOUND_FILE)then return false,"o arquivo "..GREETING.SOUND_FILE.." não está na pasta workspace do executor"end
local ok,err=pcall(function()
local sound=Instance.new("Sound")
sound.Name="CatapimbasGreeting"
sound.SoundId=getcustomasset(GREETING.SOUND_FILE)
sound.Volume=GREETING.VOLUME or 1
sound.Parent=game:GetService("SoundService")
sound.Ended:Connect(function()sound:Destroy()end)
game:GetService("Debris"):AddItem(sound,30)
sound:Play()
end)
if not ok then return false,tostring(err)end
return true
end
local function sendChat(text)
local TextChatService=game:GetService("TextChatService")
if TextChatService.ChatVersion==Enum.ChatVersion.TextChatService then
local channels=TextChatService:FindFirstChild("TextChannels")
local general=channels and channels:FindFirstChild("RBXGeneral")
if general then general:SendAsync(text)return true end
return false
end
local events=RS:FindFirstChild("DefaultChatSystemChatEvents")
local request=events and events:FindFirstChild("SayMessageRequest")
if request then request:FireServer(text,"All")return true end
return false
end
if GREETING.ENABLED and not HOP.on then
task.spawn(function()
if not game:IsLoaded()then game.Loaded:Wait()end
local ok,played,why=pcall(playGreetingSound)
if not ok or played~=true then warn("[Catapimbas Hub] saudação em áudio falhou: "..tostring(ok and why or played))end
if GREETING.CHAT then
local okc,sent=pcall(sendChat,GREETING.TEXT)
if not okc or sent~=true then warn("[Catapimbas Hub] não consegui enviar a saudação no chat")end
end
end)
end
env.AutoBonesDebug={EV=EV,state=state,HOP=HOP}
HOP.resume()
