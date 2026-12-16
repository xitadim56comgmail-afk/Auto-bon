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
local function checkTool(name)
local c,b=LP.Character,LP:FindFirstChildOfClass("Backpack")
return(c and c:FindFirstChild(name))or(b and b:FindFirstChild(name))or nil
end
local function inventory()
if not commF then return nil end
local ok,inv=pcall(function()return env.AutoBonesItems()end)
return ok and type(inv)=="table"and inv or nil
end
local function checkItem(name)
for _,v in pairs(inventory()or{})do if type(v)=="table"and v.Name==name then return v end end
end
local function checkMaterialCount(name)
local v=checkItem(name)
return v and tonumber(v.Count)or 0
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
local hr=MOBS[mobName(m)]and mobRoot(m)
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
if m~=state.target and(state.raid or MOBS[mobName(m)])then add(m)end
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
local hr=m~=state.target and MOBS[mobName(m)]and mobRoot(m)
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
SAIL_SPEED=350,SAIL_ARRIVE=100,
BUY_DISTANCE=8,SEAT_DISTANCE=50,SKILL_RANGE_BEAST=500,SKILL_RANGE_BOAT=100,SKILL_RANGE_MOB=150,
AIM_AT_TARGET=false,
BOATS={PirateBasic=true,PirateBrigade=true},
BOATS_GHOST={FishBoat=true,PirateGrandBrigade=true},
SEA_MOBS={Piranha=true,Terrorshark=true,Shark=true,["Fish Crew Member"]=true,["Lava Golem"]=true},
MIRAGE_TOP_MESH="rbxassetid://6745037796",
MIRAGE_GEAR_MESH="rbxassetid://10153114969",
MIRAGE_TOP_OFFSET=Vector3.new(0,211.88,0),MIRAGE_GEAR_OFFSET=Vector3.new(0,5,0),
ELITES={Deandre=true,Urban=true,Diablo=true},
ORDER={"Devil Fruit","Melee","Sword","Gun"},
CDK_DIM_RADIUS=2000,
CDK_FINAL_POS=Vector3.new(-12341.66796875,603.3455810546875,-6550.6064453125),
CDK_CASTLE=Vector3.new(-5543.5327148438,313.80062866211,-2964.2585449219),
CDK_CASTLE_RADIUS=1500,
}
local fly={goal=nil,look=nil,held=nil,parts={},cache=nil}
env.AutoBonesFlyRef=fly
local sailTween,sailBoat,fogDone,nextBuy,nextBuso=nil,nil,false,0,0
local EV_FILE="AutoBones_events.json"
local function evSave()
local payload={elite=EV.on.elite==true,eliteHop=EV.on.eliteHop==true,cdk=EV.on.cdk==true,cdkHop=EV.on.cdkHop==true,dough=EV.on.dough==true,dkHop=EV.on.dkHop==true,mirageAuto=EV.on.mirageAuto==true,mirageHop=EV.on.mirageHop==true,godhuman=EV.on.godhuman==true}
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
if owner and seat and tostring(owner.Value)==LP.Name then return b,seat end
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
if not goal or state.on or state.raid then if fly.held then evRelease()end return end
local _,hum,root=body()
if not(hum and root)then return end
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
local function aimAt(root,target)
if C.AIM_AT_TARGET and target then aim.pos=target.Position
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
local hr=mobRoot(m)
if not hr then return end
fly.goal,fly.look=hr.Position+Vector3.new(0,CFG.HOVER,0),hr
local dist=(hr.Position-root.Position).Magnitude
aimAt(root,hr)
if dist<=C.SKILL_RANGE_MOB then
say(string.format("mar: skills em %s (%d studs)",mobName(m),math.floor(dist)))
castSkill()
else
say(string.format("mar: indo até %s (%d studs)",mobName(m),math.floor(dist)))
end
end
local function fightBoat(boat,char,hum,root)
local part=boat:FindFirstChild("Engine")or boat.PrimaryPart or boat:FindFirstChildWhichIsA("BasePart",true)
if not part then say("barco pirata sem parte para mirar")return end
fly.goal,fly.look=(part.CFrame*CFrame.new(0,-20,0)).Position,nil
local dist=(part.Position-root.Position).Magnitude
aimAt(root,part)
if dist<C.SKILL_RANGE_BOAT then
say(string.format("barco pirata %s: skills (%d studs)",boat.Name,math.floor(dist)))
castSkill()
else
say(string.format("barco pirata %s: indo (%d studs)",boat.Name,math.floor(dist)))
end
end
local function fightBeast(beast,hr,char,hum,root)
local water=workspace:FindFirstChild("Map")and workspace.Map:FindFirstChild("WaterBase-Plane")
if water and math.abs(hr.Position.Y-water.Position.Y)>175 then
fly.goal=Vector3.new(hr.Position.X,water.Position.Y+200,hr.Position.Z)
else
fly.goal=(hr.CFrame*CFrame.new(0,300,50)).Position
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
say(ok and("BuyBoat "..name..": "..tostring(result))or("ERRO BuyBoat: "..tostring(result)))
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
EV.zone,EV.zoneLoop,EV.leg="Lv 6",true,false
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
local point=EV.leg and zone+Vector3.new(0,0,3000)or zone
local dest=Vector3.new(point.X,seat.Position.Y,point.Z)
local left=(dest-seat.Position).Magnitude
if left<=C.SAIL_ARRIVE then
stopSailTween()
if EV.zoneLoop then EV.leg=not EV.leg return end
say("Auto Sail: chegou ao destino do Rough Sea")
return
end
if sailBoat~=boat then
sailBoat=boat
for _,d in ipairs(boat:GetDescendants())do if d:IsA("BasePart")then d.CanCollide=false end end
end
if not sailTween or sailTween.PlaybackState~=Enum.PlaybackState.Playing then
stopSailTween()
sailTween=TweenService:Create(seat,TweenInfo.new(left/C.SAIL_SPEED,Enum.EasingStyle.Linear),{CFrame=CFrame.new(dest)*seat.CFrame.Rotation})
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
local function nearLocation(name,root)
local origin=workspace:FindFirstChild("_WorldOrigin")
local locations=origin and origin:FindFirstChild("Locations")
local loc=locations and locations:FindFirstChild(name)
return loc~=nil and dist(loc,root)<C.CDK_DIM_RADIUS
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
task.spawn(function()pcall(function()commF:InvokeServer("CDKQuest","StartTrial",side)end)end)
end
if good==4 and evil==3 then return"pedestal","Pedestal2"end
if good==3 and evil==4 then return"pedestal","Pedestal1"end
if evil==4 and good==4 then return"final"end
if good~=-2 then
if nearLocation("Heavenly Dimension",root)then return"tushitaDim"end
if good==-3 or good==-4 then return"tushitaEasy",good end
if good==-5 and(bossByName("Cake Queen")or EV.on.cdkHop)then return"cakeQueen"end
else
if nearLocation("Hell Dimension",root)then return"yamaDim"end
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
local pirateConn
local function watchPirates()
if pirateConn then return end
local folder=workspace:FindFirstChild("Enemies")
if not folder then return end
pirateConn=folder.ChildAdded:Connect(function(v)
task.spawn(function()
local hr=v:WaitForChild("HumanoidRootPart",10)
if not hr then return end
task.wait(2)
local hu=v:FindFirstChildOfClass("Humanoid")
local isBoss=hu and hu.DisplayName~=nil and string.find(hu.DisplayName,"Boss")~=nil
if v.Parent and(hr.Position-C.CDK_CASTLE).Magnitude<C.CDK_CASTLE_RADIUS and not isBoss then
local tag=Instance.new("IntValue")
tag.Name,tag.Value,tag.Parent="Pirate Spawned Tick",os.time(),v
end
end)
end)
table.insert(connections,pirateConn)
end
local function pirateRaidMob()
local folder=workspace:FindFirstChild("Enemies")
for _,v in ipairs(folder and folder:GetChildren()or{})do
local hu,hr=v:FindFirstChildOfClass("Humanoid"),v:FindFirstChild("HumanoidRootPart")
if v:FindFirstChild("Pirate Spawned Tick")and hu and hu.Health>0 and hr then return v end
end
end
local function hakiMob()
local folders={RS}
local enemiesFolder=workspace:FindFirstChild("Enemies")
if enemiesFolder then table.insert(folders,1,enemiesFolder)end
for _,folder in ipairs(folders)do
for _,m in ipairs(folder:GetChildren())do
local hu=m:FindFirstChildOfClass("Humanoid")
for _,c in ipairs(hu and hu:GetChildren()or{})do
if string.find(c.Name,"Buso")then return m end
end
end
end
end
local function attackOrApproach(m,char,hum,root,label)
local hr=m:FindFirstChild("HumanoidRootPart")
if not hr then say(label..": alvo sem HumanoidRootPart")return end
if m:IsDescendantOf(workspace)then say(label..": "..mobName(m))return fightMob(m,char,hum,root)end
fly.goal,fly.look=hr.Position+Vector3.new(0,50,0),nil
say(label..": indo até "..mobName(m).." (ainda não carregou)")
end
local function dimension(root,dimName,exitColor,label)
local map=workspace:FindFirstChild("Map")
local dim=map and map:FindFirstChild(dimName)
if not dim then fly.goal=nil say(label..": dimensão ainda não carregou")return end
local exit=dim:FindFirstChild("Exit")
if exit and exit.BrickColor==BrickColor.new(exitColor)then
fly.goal,fly.look=exit.Position,nil
say(label..": saindo da dimensão")
return
end
local torch,prompt
for _,v in ipairs(dim:GetChildren())do
if string.find(v.Name,"Torch")then
local pp=v:FindFirstChild("ProximityPrompt")
if pp and pp.Enabled then torch,prompt=v,pp break end
end
end
if not torch then fly.goal=nil say(label..": nenhuma tocha ativa")return end
local pos=torch:GetPivot().Position
fly.goal,fly.look=pos,nil
local d=(pos-root.Position).Magnitude
if d<=8 then
if fireproximityprompt then pcall(fireproximityprompt,prompt)say(label..": acendendo "..torch.Name)
else say(label..": executor sem fireproximityprompt")end
else say(string.format("%s: indo à %s (%d studs)",label,torch.Name,math.floor(d)))end
end
local function finalBoss(char,hum,root)
local cursed=workspace:FindFirstChild("Map")and workspace.Map:FindFirstChild("Turtle")and workspace.Map.Turtle:FindFirstChild("Cursed")
local pedestal=cursed and cursed:FindFirstChild("Pedestal3")
local gem=cursed and cursed:FindFirstChild("PlacedGem")
if not(pedestal and gem)then
local turtle=workspace:FindFirstChild("Map")and workspace.Map:FindFirstChild("Turtle")
local ok,pos=pcall(function()return turtle and turtle:GetPivot().Position end)
fly.goal,fly.look=(ok and pos)and(pos+Vector3.new(0,50,0))or C.CDK_FINAL_POS,nil
say("CDK final: voando até Turtle/Cursed (Pedestal3 não carregou ainda)")
return
end
if gem.Transparency==0 then
local boss=bossByName("Cursed Skeleton Boss")
if boss then return attackOrApproach(boss,char,hum,root,"CDK final")end
fly.goal,fly.look=C.CDK_FINAL_POS,nil
say("CDK final: indo ao ponto do Cursed Skeleton Boss")
return
end
if dist(pedestal,root)>10 then
fly.goal,fly.look=(pedestal.CFrame*CFrame.new(0,0,-2)).Position,nil
say("CDK final: indo ao Pedestal3")
else
fly.goal=nil
local prompt=pedestal:FindFirstChild("ProximityPrompt")
if prompt and fireproximityprompt and os.clock()>=(EV.cdkPromptAt or 0)then
EV.cdkPromptAt=os.clock()+5
pcall(fireproximityprompt,prompt)
end
say("CDK final: ativando o Pedestal3")
end
end
function EV.cdkStep(char,hum,root)
watchPirates()
if os.clock()>=(EV.cdkAt or 0)then
EV.cdkAt=os.clock()+1.5
EV.cdkStage,EV.cdkInfo=stageCDK(root)
end
local stage,info=EV.cdkStage,EV.cdkInfo
EV.cdkWait=not EV.cdkEquip(stage,char,hum,root)
if EV.cdkWait then return end
if stage=="owned"then fly.goal=nil say("CDK: você já tem a Cursed Dual Katana")
elseif stage=="none"or stage=="unknown"or not stage then fly.goal=nil say("CDK: "..tostring(info or"aguardando"))
elseif stage=="final"then
local m=workspace:FindFirstChild("Map")
local t=m and m:FindFirstChild("Turtle")
local c=t and t:FindFirstChild("Cursed")
local p1=c and c:FindFirstChild("Pedestal1")
local pp=p1 and p1:FindFirstChild("ProximityPrompt")
if pp and pp.Enabled then
fly.goal,fly.look=p1.Position,nil
if(p1.Position-root.Position).Magnitude<=10 and fireproximityprompt and os.clock()>=(EV.cdkPromptAt or 0)then
EV.cdkPromptAt=os.clock()+5
pcall(fireproximityprompt,pp)
end
say("CDK final: ativando o Pedestal1")
else finalBoss(char,hum,root)end
elseif stage=="tushitaDim"then dimension(root,"HeavenlyDimension","Cloudy grey","CDK Tushita")
elseif stage=="yamaDim"then dimension(root,"HellDimension","Olivine","CDK Yama")
elseif stage=="cakeQueen"then
local boss=bossByName("Cake Queen")
if boss then attackOrApproach(boss,char,hum,root,"CDK Cake Queen")
elseif os.clock()<EV.hopAfter then say("CDK: esperando o servidor carregar para procurar a Cake Queen")
else EV.hopServer("CDK Hop","cdkHop")end
elseif stage=="tushitaEasy"then
if info==-4 then
local m=pirateRaidMob()
if m then attackOrApproach(m,char,hum,root,"CDK Tushita -4 (pirate raid)")
else fly.goal=nil say("CDK Tushita -4: nenhum pirata da raid marcado perto do Castle on the Sea")end
else
local dealer
for _,v in ipairs(getnilinstances and getnilinstances()or{})do if string.match(v.Name,"Luxury Boat Dealer")then dealer=v break end end
local npc=workspace:FindFirstChild("NPCs")and workspace.NPCs:FindFirstChild("Luxury Boat Dealer")
local hr=dealer and dealer:FindFirstChild("HumanoidRootPart")
if not hr then fly.goal=nil say("CDK Tushita -3: Luxury Boat Dealer não encontrado (getnilinstances)")return end
fly.goal=nil
root.CFrame=hr.CFrame
if os.clock()>=(EV.cdkBoatAt or 0)then
EV.cdkBoatAt=os.clock()+3
local result
pcall(function()result=commF:InvokeServer("CDKQuest","BoatQuest",npc)end)
say("CDK Tushita -3: BoatQuest => "..tostring(result))
end
end
elseif stage=="yamaEasy"then
if info==-3 then
local m=hakiMob()
if m then attackOrApproach(m,char,hum,root,"CDK Yama -3 (mob com Buso)")
else fly.goal=nil say("CDK Yama -3: nenhum mob com Buso encontrado")end
else
EV.hazeStep(char,hum,root)
end
elseif stage=="soulReaper"then
local boss=bossByName("Soul Reaper")
if boss then
local hr=boss:FindFirstChild("HumanoidRootPart")
if hr and boss:IsDescendantOf(workspace)then fly.goal,fly.look=hr.Position+Vector3.new(0,2,-0.5),nil say("CDK Soul Reaper: aproximando do boss")
elseif hr then fly.goal,fly.look=hr.Position+Vector3.new(0,50,0),nil say("CDK Soul Reaper: indo até o boss (ainda não carregou)")end
end
end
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
function EV.hazeStep(char,hum,root)
local haze=LP:FindFirstChild("QuestHaze")
if not haze then fly.goal=nil say("CDK Yama -4: QuestHaze não encontrado")return end
local names,left={},0
for _,v in ipairs(haze:GetChildren())do
local ok,n=pcall(function()return v.Value end)
if ok and type(n)=="number"and n>0 then left=left+n table.insert(names,stripTitle(v.Name))end
end
local folder=workspace:FindFirstChild("Enemies")
for _,m in ipairs(folder and folder:GetChildren()or{})do
local hu=m:FindFirstChildOfClass("Humanoid")
if m:FindFirstChild("HazeESP")and m:FindFirstChild("HumanoidRootPart")and hu and hu.Health>0 then return fightMob(m,char,hum,root)end
end
if left<=0 then fly.goal=nil say("CDK Yama -4: nenhum mob de névoa restante; entre no servidor de novo se não avançar")return end
farmMobs(names,char,hum,root,"CDK Yama -4 ("..left.." restantes)")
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
}
local function equipStyle(name)
if hasTool(name)then return true end
local args=GH.BUY[name]
pcall(function()commF:InvokeServer(table.unpack(args))end)
task.wait(0.8)
return hasTool(name)~=nil
end
local function resolve(name,need)
if(GH.done[name]or 0)>=need then return nil end
local tool=equipStyle(name)and hasTool(name)
if not tool then
for _,p in ipairs(GH.PRE[name]or{})do
local kind,n,m,r=resolve(p[1],p[2])
if kind then return kind,n,m,r end
end
return"manual",name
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
function EV.godStep(char,hum,root)
if not commF then say("Godhuman: CommF_ não encontrado")return end
if EV.sea<2 then fly.goal=nil say("Godhuman: vá para o Sea 2 ou Sea 3")return end
local melee=table.find(CATEGORIES,"Melee")
if not EV.on.cdk and state.category~=melee then EV.prevGod,state.category=state.category,melee end
if os.clock()>=(EV.godAt or 0)then
EV.godAt=os.clock()+5
local plan,manual=nil,{}
if hasTool("Godhuman")then plan={"owned"}
else
for _,name in ipairs(GH.FINAL)do
local kind,n,m,need=resolve(name,400)
if kind=="train"then plan={"train",n,m,need}break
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
elseif kind=="manual"then fly.goal=nil say("Godhuman: libere manualmente (chave, quest, item, beli ou fragmentos): "..plan[2])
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
fly.goal=nil
if equipStyle("Godhuman")then say("Godhuman comprado")
else say("Godhuman: materiais prontos, mas a compra falhou (confira 5M de beli, 5000 fragmentos; fale com o Ancient Monk)")end
else fly.goal=nil say("Godhuman: lendo dados")end
end
local baseCdk=EV.cdkStep
function EV.cdkStep(char,hum,root)
baseCdk(char,hum,root)
if EV.cdkWait then return end
if EV.cdkStage=="pedestal"then
local map=workspace:FindFirstChild("Map")
local turtle=map and map:FindFirstChild("Turtle")
local cursed=turtle and turtle:FindFirstChild("Cursed")
local ped=cursed and cursed:FindFirstChild(EV.cdkInfo)
if not(ped and ped:IsA("BasePart"))then
fly.goal=turtle and turtle:GetPivot().Position+Vector3.new(0,50,0)or nil
say("CDK: procurando "..tostring(EV.cdkInfo).." em Turtle/Cursed")
return
end
fly.goal,fly.look=ped.Position,nil
local prompt=ped:FindFirstChild("ProximityPrompt")
if(ped.Position-root.Position).Magnitude<=10 and prompt and fireproximityprompt and os.clock()>=(EV.cdkPromptAt or 0)then
EV.cdkPromptAt=os.clock()+5
pcall(fireproximityprompt,prompt)
end
say("CDK: ativando "..EV.cdkInfo)
elseif EV.cdkStage=="soulReaper"and not bossByName("Soul Reaper")then
local essence=hasTool("Hallow Essence")
if essence then
local altar=Vector3.new(-8932.322265625,146.83154296875,6062.55078125)
fly.goal,fly.look=altar,nil
if(altar-root.Position).Magnitude<=8 and essence.Parent~=char then hum:EquipTool(essence)end
say("CDK: invocando o Soul Reaper com a Hallow Essence")
return
end
if commF and os.clock()>=(EV.cdkBoneAt or 0)then
EV.cdkBoneAt=os.clock()+3
task.spawn(function()pcall(function()commF:InvokeServer("Bones","Buy",1,1)end)end)
end
local names={}
for name in pairs(MOBS)do table.insert(names,name)end
farmMobs(names,char,hum,root,"CDK: farm de Bones para Hallow Essence")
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
EV.holyIdx=EV.holyIdx or 1
if os.clock()<(EV.holyUntil or 0)then fly.goal=nil say("Holy Torch: pausa na tocha "..EV.holyIdx)return true end
if goNear(root,route[EV.holyIdx],FF.HOLY_REACH)then
EV.holyIdx=EV.holyIdx%#route+1
EV.holyUntil=os.clock()+FF.HOLY_PAUSE
else say(string.format("Holy Torch: indo ao ponto %d/%d",EV.holyIdx,#route))end
return true
end
if on.tushita and not hasTool("Tushita")then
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
local okc,err=pcall(function()fireclickdetector(workspace.Map.Waterfall.SealedKatana.Handle.ClickDetector)end)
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
local function step()
local char,hum,root=body()
if not char then fly.goal,aim.pos=nil,nil say("esperando o personagem")return end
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
if hunt and EV.sea==2 then
if on.beast or on.allSea then return parkOnBoat(root,hum)end
return sail(root,hum)
end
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
if key=="elite"or key=="eliteHop"or key=="cdk"or key=="cdkHop"or key=="dough"or key=="dkHop"or key=="mirageAuto"or key=="mirageHop"or key=="godhuman"then evSave()end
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
local chunk,perr=loadstring(game:HttpGet(WINDUI_URL))
assert(chunk,"WindUI: "..tostring(perr))
local WindUI=chunk()
assert(type(WindUI)=="table","WindUI invalido")
window=WindUI:CreateWindow({Title="Catapimbas Hub",Author="v39 limpa",Folder="AutoBones",Theme="Dark",Size=UDim2.fromOffset(480,300),MinSize=Vector2.new(420,260),SideBarWidth=120,ToggleKey=Enum.KeyCode.RightControl,OpenButton={Enabled=false}})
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
state.boneSpawn=nil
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
end
if EV.sea==3 then
ev("Auto Ghost Ship (barcos pirata)","ghost")
ev("Auto Shark & Mobs (mar)","shark")
ev("Auto Terrorshark","mob_Terrorshark")
ev("Auto Shark","mob_Shark")
ev("Auto Piranha","mob_Piranha")
ev("Auto Fish Crew","mob_Fish Crew Member")
ev("Auto Lava Golem (Prehistoric Island, nome não verificado)","mob_Lava Golem")
ev("Auto Leviathan (Frozen Dimension + luta; use a zona Lv 6)","leviathan")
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
toggle(eventsTab,"Mar infinito (patrulha a zona sem parar)",EV.zoneLoop,function(v)EV.zoneLoop=v end)
ev("Speed Boat","speedBoat")
slider(eventsTab,"Velocidade do barco",300,50,1000,function(v)EV.boatSpeed=v end)
ev("Barco atravessa rochas","noRock")
paragraph(eventsTab,"4. DIAGNÓSTICO","Copia os nomes de SeaBeasts, Enemies, NPCs e Map para achar nomes novos.")
button(eventsTab,"Diagnóstico: copiar nomes do mar",function()local ok,e=pcall(EV.seaDump)if not ok then say("ERRO: "..tostring(e))end end)
else
paragraph(eventsTab,"Sea 2","Sem rota de patrulha verificada: o script compra o MarineBrigade, leva ao ponto de espera do KAKAH e ataca a Sea Beast quando aparecer.")
end
end
if EV.sea>=2 then
local godTab=newTab("Godhuman","swords")
evStatus(godTab,"Godhuman")
paragraph(godTab,"Aviso","Desligue Auto Bones e Auto Raid. Compra estilos automaticamente (gasta beli e fragmentos) e pode trocar de Sea.")
toggle(godTab,"Auto Godhuman",EV.on.godhuman,function(v)EV.set("godhuman",v)end)
end
local bossTab=newTab("Bosses","skull")
evStatus(bossTab,"Bosses")
if EV.sea==3 then
toggle(bossTab,"Auto Elite Hunter (Deandre, Urban, Diablo)",EV.on.elite,function(v)EV.set("elite",v)end)
toggle(bossTab,"Auto Elite Hop (sem elite no servidor, troca; precisa do Auto Elite Hunter ligado)",EV.on.eliteHop,function(v)EV.set("eliteHop",v)end)
toggle(bossTab,"Auto CDK (Tushita + Yama, usa a arma Sword; tem prioridade sobre os outros eventos)",EV.on.cdk,function(v)EV.set("cdk",v)end)
toggle(bossTab,"CDK Hop (trocar de servidor se a Cake Queen não estiver)",EV.on.cdkHop,function(v)EV.set("cdkHop",v)end)
toggle(bossTab,"Auto Dough King (cocoa, Elite, Sweet Chalice, boss; tem prioridade sobre o Elite)",EV.on.dough,function(v)EV.set("dough",v)end)
toggle(bossTab,"Dough King Hop (trocar de servidor se não houver elite)",EV.on.dkHop,function(v)EV.set("dkHop",v)end)
button(bossTab,"Abrir porta do CDK (perto da porta)",function()task.spawn(function()
pcall(function()commF:InvokeServer("CDKQuest","DoorNpc")commF:InvokeServer("CDKQuest","OpenDoor",true)end)
end)end)
local cdkP=paragraph(bossTab,"Etapa do CDK","(use o botão abaixo)")
button(bossTab,"Ver etapa do CDK",function()task.spawn(function()cdkP:SetDesc(EV.cdkReport())end)end)
else
paragraph(bossTab,"Indisponível","O Elite Hunter só existe no Sea 3.")
end
if EV.sea==3 then
local extraTab=newTab("Itens e Raça","gift")
evStatus(extraTab,"Itens e Raça (portados do Fai Fao Hub)")
paragraph(extraTab,"Aviso","Pausa com Auto Bones/Raid ligados. Coordenadas e nomes vêm do Fai Fao e não foram verificados nesta versão do jogo.")
toggle(extraTab,"Random Bone (Bones/Buy; só compra com ossos > 0)",EV.aux.randomBone,function(v)EV.set("randomBone",v)end)
local kitsuneP=paragraph(extraTab,"Kitsune Island",EV.kitsuneStatus())
button(extraTab,"Atualizar status da Kitsune Island",function()kitsuneP:SetDesc(EV.kitsuneStatus())end)
toggle(extraTab,"ESP da Kitsune Island",EV.aux.kitsuneEsp,function(v)EV.set("kitsuneEsp",v)end)
toggle(extraTab,"Voar ao santuário da Kitsune",EV.on.kitsuneTween,function(v)EV.set("kitsuneTween",v)end)
toggle(extraTab,"Coletar Azure Ambers",EV.on.azure,function(v)EV.set("azure",v)end)
toggle(extraTab,"Auto Yama (Elite Hunter >= 30, clica em SealedKatana)",EV.on.yama,function(v)EV.set("yama",v)end)
toggle(extraTab,"Auto Tushita (mata a Longma)",EV.on.tushita,function(v)EV.set("tushita",v)end)
toggle(extraTab,"Auto Holy Torch (rota de 5 pontos)",EV.on.holy,function(v)EV.set("holy",v)end)
button(extraTab,"Race Door (requestEntrance + voar até a porta da sua raça)",function()EV.set("raceDoor",true)end)
toggle(extraTab,"Auto Trial (por raça)",EV.on.trial,function(v)EV.set("trial",v)end)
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
