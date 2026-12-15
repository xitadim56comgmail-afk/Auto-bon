if not game:IsLoaded()then game.Loaded:Wait()end local Players=game:GetService("Players") local RunService=game:GetService("RunService") local VirtualUser=game:GetService("VirtualUser") local UserInputService=game:GetService("UserInputService") local LP=Players.LocalPlayer local WINDUI_URL="https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua" local CFG={ HOVER=7, SPEED=250, RANGE=5000, REACH=15, ATTACK_DELAY=0.15, FAST_DELAY=0.1, HIT_RADIUS=30, MAX_HITS=15, AREA_RADIUS=60, HIT_LIST=true, CAPTURED_TOKEN="4138a7ff", NO_DAMAGE_TIMEOUT=3, SKIP_AFTER=15, SKIP_TIME=60, BRING_RADIUS=100, BRING_STAYED=8, NPC_REACH=10, QUEST_RETRY=3, QUEST_TRIES=3, QUEST_MISSING_WAIT=10, QUEST_FAIL_WAIT=60, ENEMY_CACHE=0.1, USE_CAPTURED_TOKEN=false,
} local CATEGORIES={"Melee","Sword","Blox Fruit","Gun"} local MOBS={ ["Reborn Skeleton"]=true, ["Demonic Soul"]=true, ["Living Zombie"]=true, ["Posessed Mummy"]=true, } local KNOWN={} for name in pairs(MOBS)do KNOWN[name]=true end if _G.AutoBonesStop then pcall(_G.AutoBonesStop)end if _G.AutoRaidStop then pcall(_G.AutoRaidStop)end local state={alive=true,on=false,fast=true,category=1,target=nil,spot=nil,mission=false,travel=nil,lastAccept=-math.huge,bring=false,bringMax=6,bringInfo="",attackMode="Auto",chip="Flame",killAura=false,sea=false,clickMode="VirtualUser",extraClick=false} local connections,noclipped={},{} local held,window,openButton,statusParagraph local lastStatus local function mobName(m) return m.Name:match("^(.-)%s*%[")or m.Name end local enemyCache={at=-math.huge,list={}}
local function enemies() local now=os.clock() if now-enemyCache.at>CFG.ENEMY_CACHE then local folder=workspace:FindFirstChild("Enemies") enemyCache.list=folder and folder:GetChildren()or{} enemyCache.at=now end return enemyCache.list end local function mobOptions() for _,m in ipairs(enemies())do KNOWN[mobName(m)]=true end local list={} for name in pairs(KNOWN)do table.insert(list,name)end table.sort(list) return list end local function selectedMobs() local list,map={},{} for name in pairs(MOBS)do table.insert(list,name) map[name]=true end return list,map end local function applySelection(choices) table.clear(MOBS) for key,value in pairs(choices)do if type(key)=="string" and value then MOBS[key]=true
elseif type(value)=="string" then MOBS[value]=true end end end local function windowAlive() return window~=nil and not window.Destroyed end local function status(text) text=text..(state.note or "") if statusParagraph and windowAlive()and text~=lastStatus then lastStatus=text statusParagraph:SetDesc(text) end end local function body() local c=LP.Character local h=c and c:FindFirstChildOfClass("Humanoid") local r=c and c:FindFirstChild("HumanoidRootPart") if h and r and h.Health>0 then return c,h,r end end local env=getgenv() local learned=env.AutoBonesLearned or{cooldown=0.4,maxCombo=3,token=nil} env.AutoBonesLearned=learned local canHook=hookmetamethod and getnamecallmethod and checkcaller local
quest=env.AutoBonesQuest or{ name="HauntedQuest2",index=1,npc="Haunted Castle Quest Giver 2", mob="Demonic Soul", } env.AutoBonesQuest=quest if canHook and not(env.AutoBonesHooked or env.AutoBonesHooked2)then local old local function handler(self,...) local method=getnamecallmethod() if(method=="FireServer" or method=="InvokeServer")and not checkcaller()and typeof(self)=="Instance" then local name=self.Name if name=="RE/RegisterHit" then local token=select(4,...) if type(token)=="string" then learned.token=token end elseif name=="RE/RegisterAttack" then local cooldown,count=... if type(cooldown)=="number" then learned.cooldown=cooldown end if type(count)=="number" and count>learned.maxCombo then
learned.maxCombo=count end elseif name=="CommF_" then local action,qname,qindex=... if action=="StartQuest" and type(qname)=="string" and type(qindex)=="number" then if qname~=quest.name or qindex~=quest.index then quest.mob=nil end quest.name,quest.index=qname,qindex end elseif name=="OnTalkToNPC" then local npc=... if typeof(npc)=="Instance" and npc.Name:find("Quest Giver")then quest.npc=npc.Name end end if setnamecallmethod then setnamecallmethod(method)end end return old(self,...) end old=hookmetamethod(game,"__namecall",newcclosure and newcclosure(handler)or handler) env.AutoBonesHooked2=true end local remotes=game:GetService("ReplicatedStorage"):WaitForChild("Remotes",5) local commF=remotes
and remotes:WaitForChild("CommF_",5) local talkToNpc=remotes and remotes:WaitForChild("OnTalkToNPC",5) local modules=game:GetService("ReplicatedStorage"):WaitForChild("Modules",5) local net=modules and modules:WaitForChild("Net",5) local registerAttack=net and net:WaitForChild("RE/RegisterAttack",5) local registerHit=net and net:WaitForChild("RE/RegisterHit",5) local combo=0 local watch={mob=nil,hp=0,since=0} local function currentToken() return learned.token or(CFG.USE_CAPTURED_TOKEN and CFG.CAPTURED_TOKEN)or nil end local ECL={senderAt=-math.huge,MODES={"Auto","Token","Eclipse","Framework"},CHIPS={"Flame","Ice","Quake","Light","Dark","String","Rumble","Magma","Human: Buddha","Dough","Sand","Bird: Phoenix"}}
function ECL.chips() local list,seen={},{} pcall(function() local data=require(game:GetService("ReplicatedStorage"):FindFirstChild("Raids")) for _,group in pairs({data.raids,data.advancedRaids})do for _,name in pairs(type(group)=="table" and group or {})do if type(name)=="string" and not seen[name]then seen[name]=true table.insert(list,name)end end end end) return #list>0 and list or ECL.CHIPS end
ECL.CLICKS={"VirtualUser","Tool","Mouse"}
ECL.LIMBS={"RightLowerArm","RightUpperArm","LeftLowerArm","LeftUpperArm","RightHand","LeftHand"}
--[[ Modo "Framework": metodo antigo do bf.lua (CombatFramework + Validator). Pode nao existir na build atual. ]]
function ECL.framework()
    local ok,err=pcall(function()
        local rep=game:GetService("ReplicatedStorage")
        local ps=LP:FindFirstChild("PlayerScripts")
        local cfm=ps and ps:FindFirstChild("CombatFramework")
        local cf=rep:FindFirstChild("CombatFramework")
        local rig=cf and cf:FindFirstChild("RigLib")
        local rem=rep:FindFirstChild("Remotes")
        local validator=rem and rem:FindFirstChild("Validator")
        local rigEvent=rep:FindFirstChild("RigControllerEvent")
        if not(cfm and rig and validator and rigEvent)then error("CombatFramework/RigLib/Validator/RigControllerEvent nao existem nesta build")end
        local char=LP.Character
        local root=char and char:FindFirstChild("HumanoidRootPart")
        if not root then return end
        local e=debug.getupvalues(require(cfm))[2].activeController
        if not(e and e.blades and e.blades[1] and char:FindFirstChildOfClass("Tool"))then return end
        local seen,list={},{}
        for _,k in pairs(require(rig).getBladeHits(char,{root},60))do
            local hr=k.Parent and k.Parent:FindFirstChild("HumanoidRootPart")
            if hr and not seen[k.Parent]then seen[k.Parent]=true table.insert(list,hr)end
        end
        if #list>0 then
            local l,m,n,o=debug.getupvalue(e.attack,5),debug.getupvalue(e.attack,6),debug.getupvalue(e.attack,4),debug.getupvalue(e.attack,7)
            local p=(l*798405+n*727595)%m
            local q=n*798405
            p=(p*m+q)%1099511627776
            l=math.floor(p/m)
            n=p-l*m
            o=o+1
            debug.setupvalue(e.attack,5,l) debug.setupvalue(e.attack,6,m) debug.setupvalue(e.attack,4,n) debug.setupvalue(e.attack,7,o)
            local blade=e.blades[1]
            while blade and blade.Parent~=char do blade=blade.Parent end
            e.animator.anims.basic[1]:Play(0.01,0.01,0.01)
            rigEvent:FireServer("weaponChange",tostring(blade))
            validator:FireServer(math.floor(p/1099511627776*16777215),o)
            rigEvent:FireServer("hit",list,1,"")
        end
        e.timeToNextAttack=-math.huge e.attacking=false e.timeToNextBlock=0 e.increment=4 e.blocking=false e.hitboxMagnitude=200
    end)
    if not ok and ECL.fwErr~=tostring(err)then ECL.fwErr=tostring(err) warn("[AutoBones] Framework: "..ECL.fwErr) state.note=" | Framework: "..ECL.fwErr end
end

function ECL.click(tool) if state.attackMode=="Framework" then ECL.framework() end local cam=workspace.CurrentCamera local c=cam and cam.ViewportSize/2 or Vector2.new(400,300) local char=LP.Character if tool and char and tool.Parent~=char then return end for _=1,math.clamp(state.clicks or 3,1,8) do if state.clickMode=="Mouse" then local ok,vim=pcall(game.GetService,game,"VirtualInputManager") if ok then vim:SendMouseButtonEvent(c.X,c.Y,0,true,game,1) vim:SendMouseButtonEvent(c.X,c.Y,0,false,game,1) end else if tool then tool:Activate() end if state.clickMode=="VirtualUser" then VirtualUser:CaptureController() VirtualUser:ClickButton1(c,cam and cam.CFrame or CFrame.new()) end end task.wait() end end
function ECL.combatThread() local ok,v=pcall(function()return require(modules.Flags).COMBAT_REMOTE_THREAD or false end) if ok then return v and true or false end return nil end
function ECL.sender() if os.clock()-ECL.senderAt<2 then return ECL.send end ECL.senderAt,ECL.send=os.clock(),nil if not getsenv then return nil end local ps=LP:FindFirstChild("PlayerScripts") if not ps then return nil end for _,ls in ipairs(ps:GetDescendants())do if ls:IsA("LocalScript")then local ok,senv=pcall(getsenv,ls) if ok and type(senv)=="table" then local g=senv._G if type(g)=="table" and type(g.SendHitsToServer)=="function" then ECL.send=g.SendHitsToServer break end end end end return ECL.send end
function ECL.route() if state.attackMode=="Framework" then return nil end if state.attackMode~="Eclipse" and currentToken()then return "token" end if state.attackMode=="Token" then return nil end local threaded=ECL.combatThread() if threaded==false then return "direto" end if threaded and ECL.sender()then return "jogo" end return nil end
function ECL.fruit(tool) if not(state.fast and tool and tool.ToolTip=="Blox Fruit")then return end local remote=tool:FindFirstChild("LeftClickRemote") if remote then remote:FireServer(Vector3.new(0.01,-500,0.01),1,true) remote:FireServer(false) end end
function ECL.owned(part) return not isnetworkowner or isnetworkowner(part) end
function ECL.simRadius() if sethiddenproperty then pcall(sethiddenproperty,LP,"SimulationRadius",math.huge)end end
function ECL.hasChip() local bp=LP:FindFirstChildOfClass("Backpack") local c=LP.Character return (bp and bp:FindFirstChild("Special Microchip")or c and c:FindFirstChild("Special Microchip"))~=nil end
local function fastReady() return state.fast and registerAttack and registerHit and ECL.route()~=nil end local function mobRoot(m) if not(m and m:IsDescendantOf(workspace))then
return nil end local hr=m:FindFirstChild("HumanoidRootPart") local hu=m:FindFirstChildOfClass("Humanoid") if hr and hu and hu.Health>0 then return hr end end local skipped=setmetatable({},{__mode="k"}) local function findTarget(origin) local folder=workspace:FindFirstChild("Enemies") if not folder then return nil end local best,bestD=nil,CFG.RANGE local spare,spareD=nil,CFG.RANGE for _,m in ipairs(enemies())do local hr=MOBS[mobName(m)] and mobRoot(m) if hr then local d=(hr.Position - origin).Magnitude if os.clock()<(skipped[m]or 0)then if d<spareD then spare,spareD=m,d end elseif d<bestD then best,bestD=m,d end end end return best or spare end local function weapon(char,hum) local wanted=CATEGORIES[state.category]
local backpack=LP:FindFirstChildOfClass("Backpack") for _,holder in ipairs({char,backpack})do for _,tool in ipairs(holder:GetChildren())do if tool:IsA("Tool")and tool.ToolTip==wanted and(not state.weaponName or tool.Name==state.weaponName)then if tool.Parent~=char then hum:EquipTool(tool)end return tool end end end if state.weaponName then return nil end return char:FindFirstChildOfClass("Tool") end local function hitParts(origin) local parts={} local function add(m) local hr=mobRoot(m) if not hr or #parts>=CFG.MAX_HITS or(hr.Position - origin).Magnitude>CFG.AREA_RADIUS then return end local head for _=1,6 do head=m:FindFirstChild(ECL.LIMBS[math.random(#ECL.LIMBS)]) if head then break end end head=head or m:FindFirstChild("Head")or hr if head then table.insert(parts,head)end end add(state.target) for _,m in ipairs(enemies())do if m~=state.target
and(state.raid or state.sea or MOBS[mobName(m)])then add(m)end end return parts end local function fastAttack(origin) local parts=hitParts(origin) if #parts==0 then return end local route=ECL.route() if not route then return end
if route~="token" then local targets={} for _,part in ipairs(parts)do table.insert(targets,{part.Parent,part}) if state.attacked then state.attacked[part.Parent]=true end end registerAttack:FireServer(0) if route=="jogo" then local send=ECL.sender() if not send then return end send(parts[1],targets) else registerHit:FireServer(parts[1],targets) end state.hits=#parts return end
combo=combo % learned.maxCombo+1 registerAttack:FireServer(learned.cooldown,combo) local token=currentToken() if not token then return end local others={} for i,part in ipairs(parts)do if state.attacked then state.attacked[part.Parent]=true end if not CFG.HIT_LIST then registerHit:FireServer(part,{},nil,token) elseif i>1 then table.insert(others,{part.Parent,part}) end end if CFG.HIT_LIST then registerHit:FireServer(parts[1],others,nil,token)end state.hits=#parts end local pulled,frozen,loose=setmetatable({},{__mode="k"}),setmetatable({},{__mode="k"}),setmetatable({},{__mode="k"}) local function unfreezeMobs() for
hu,old in pairs(frozen)do if hu.Parent then hu.WalkSpeed,hu.JumpPower=old[1],old[2]end end for part in pairs(loose)do if part.Parent then part.CanCollide=true end end table.clear(frozen) table.clear(loose) table.clear(pulled) state.lockTarget,state.lockCF=nil,nil end local function holdMob(m) local hu=m:FindFirstChildOfClass("Humanoid") if not frozen[hu]then frozen[hu]={hu.WalkSpeed,hu.JumpPower}end hu.WalkSpeed,hu.JumpPower=0,0 for _,part in ipairs(m:GetDescendants())do if part:IsA("BasePart")and part.CanCollide then loose[part]=true part.CanCollide=false end end end local function bringMobs() local anchor=mobRoot(state.target) if not anchor then return 0,0,0 end local moved,stayed,unowned=0,0,0 ECL.simRadius() if state.lockTarget~=state.target then state.lockTarget,state.lockCF=state.target,anchor.CFrame end local lock=state.lockCF if ECL.owned(anchor)then holdMob(state.target) anchor.CFrame=lock anchor.AssemblyLinearVelocity=Vector3.zero end for _,m in ipairs(enemies())do if
moved>=state.bringMax then break end local hr=m~=state.target and(state.raid or MOBS[mobName(m)]) and mobRoot(m) if hr then local dist=(hr.Position - lock.Position).Magnitude if dist<=CFG.BRING_RADIUS then if pulled[m] and dist<=CFG.BRING_STAYED then stayed=stayed+1 end if not ECL.owned(hr)then unowned=unowned+1 else holdMob(m) hr.CFrame=lock hr.AssemblyLinearVelocity=Vector3.zero pulled[m]=true moved=moved+1 end end end end return moved,stayed,unowned end local function stepBring() local ok,moved,stayed,unowned=pcall(bringMobs) if ok then state.bringInfo=string.format(" | bring %d, ficaram %d, sem posse %d",moved,stayed,unowned) else state.bringInfo=" | bring ERRO: " .. tostring(moved)
end end local function updateBring() state.pulling=state.bring if not state.bring then state.bringInfo="" end end local function release() for part in pairs(noclipped)do if part.Parent then part.CanCollide=true end end table.clear(noclipped) unfreezeMobs() state.pulling=false if held and held.Parent then held.PlatformStand=false end held=nil end local function questTitle() local node=LP:FindFirstChild("PlayerGui") for _,name in ipairs({"HUDRoot","Root","HUD","CoreSafeArea","QuestWindow","Title_1"})do node=node and node:FindFirstChild(name) end local current=node while current and not current:IsA("PlayerGui")do if current:IsA("GuiObject")and not current.Visible then return nil end if current:IsA("ScreenGui")and
not current.Enabled then return nil end current=current.Parent end if not node or not(node:IsA("TextLabel")or node:IsA("TextButton"))or node.Text=="" then return nil end local done,total=node.Text:match("%((%d+)/(%d+)%)") if done and tonumber(done)>=tonumber(total)then return nil end return node.Text end local function npcModel() for _,root in ipairs({workspace,game:GetService("ReplicatedStorage")})do local folder=root:FindFirstChild("NPCs") local npc=folder and folder:FindFirstChild(quest.npc) if npc then return npc end end end local function takeQuest(root) local active=state.mission and questTitle() if not state.mission or active then state.note=nil end if not state.mission or os.clock()<(state.skipUntil
or 0)or active then state.tries=0 state.travel=nil return false end local npc=npcModel() if not(npc and commF)then state.travel=nil state.skipUntil=os.clock()+CFG.QUEST_MISSING_WAIT state.note=" | missão: "..(npc and "CommF_ não encontrado" or "NPC não encontrado") return false end state.target=nil state.travel=npc:GetPivot().Position local dist=(state.travel - root.Position).Magnitude if dist>CFG.NPC_REACH then status(string.format("indo ao NPC: %d studs",math.floor(dist))) elseif os.clock()- state.lastAccept>=CFG.QUEST_RETRY then state.lastAccept=os.clock() state.tries=(state.tries or 0)+1 if state.tries>CFG.QUEST_TRIES then state.skipUntil,state.tries,state.travel=os.clock()+CFG.QUEST_FAIL_WAIT,0,nil
state.note=" | missão não aceita, tento de novo em "..CFG.QUEST_FAIL_WAIT.."s" return false end if talkToNpc then talkToNpc:FireServer(npc)end local result=commF:InvokeServer("StartQuest",quest.name,quest.index) if not state.on then return true end status("pediu " .. quest.name .. " " .. quest.index .. ", resposta: " .. tostring(result)) end return true end local GACHA={npc="Blox Fruit Gacha",box="ZiolesGacha",remote="RF/GachaNetworkRF"} local gachaRF=net and net:WaitForChild(GACHA.remote,5) local rollAuto,rollMinutes,lastRoll,rollBusy=false,10,-math.huge,false local rollParagraph local function rollStatus(text) if rollParagraph and windowAlive()then rollParagraph:SetDesc(text)end end local function
describe(v) if type(v)~="table" then return tostring(v)end local parts={} for k,item in pairs(v)do if #parts>=8 then break end table.insert(parts,tostring(k).. "=" .. tostring(item)) end return "{" .. table.concat(parts,", ").. "}" end local function beli() local data=LP:FindFirstChild("Data") local value=data and data:FindFirstChild("Beli") return value and value.Value end local function doRoll() if rollBusy then return end lastRoll=os.clock() if not gachaRF then rollStatus("remote da rolagem não encontrado")return end rollBusy=true local ok,err=pcall(function() local before=beli() for _,root in ipairs({workspace,game:GetService("ReplicatedStorage")})do local folder=root:FindFirstChild("NPCs")
local npc=folder and folder:FindFirstChild(GACHA.npc) if npc and talkToNpc then talkToNpc:FireServer(npc)break end end local check=gachaRF:InvokeServer({SpokeNPC=GACHA.npc,Context="Check",BoxName=GACHA.box}) local bought=gachaRF:InvokeServer({Context="Purchase",BoxName=GACHA.box}) rollStatus(string.format("check: %s\ncompra: %s\nBeli: %s -> %s", describe(check),describe(bought),tostring(before),tostring(beli()))) end) rollBusy=false if not ok then rollStatus("ERRO: " .. tostring(err))end end local BOAT={name="Lantern",dealer="Boat Dealer"} local myBoat,seaParagraph local function seaStatus(text) if seaParagraph and windowAlive()then seaParagraph:SetDesc(text)end end local function boatsNamed()
local list={} local folder=workspace:FindFirstChild("Boats") for _,b in ipairs(folder and folder:GetChildren()or{})do if b.Name==BOAT.name then list[b]=true end end return list end local function findDealer(origin) local best,bestD=nil,math.huge for _,root in ipairs({workspace,game:GetService("ReplicatedStorage")})do local folder=root:FindFirstChild("NPCs") for _,npc in ipairs(folder and folder:GetChildren()or{})do if npc.Name==BOAT.dealer then local d=(npc:GetPivot().Position - origin).Magnitude if d<bestD then best,bestD=npc,d end end end end return best,bestD end local buying=false local function buyBoat() local _,_,root=body() if buying or not root then return end if not commF then seaStatus("remote CommF_ não encontrado")return
end buying=true local ok,err=pcall(function() local before=boatsNamed() local dealer,dist=findDealer(root.Position) commF:InvokeServer("GetUnlockables","BoatDealer") if dealer and talkToNpc then talkToNpc:FireServer(dealer)end local result=commF:InvokeServer("BuyBoat",BOAT.name) task.wait(1) myBoat=nil for boat in pairs(boatsNamed())do if not before[boat] then myBoat=boat end end seaStatus(string.format("resposta: %s | barco novo: %s | vendedor a %s studs", tostring(result),myBoat and "sim" or "não",dealer and math.floor(dist)or "?")) end) buying=false if not ok then seaStatus("ERRO: " .. tostring(err))end end local RAID={CHIP="Flame",RADIUS=3000,ENEMY_RANGE=1500,HOVER=20,CLEAR_WAIT=4,START_RETRY=30,TIMER_TEXTS={"Tempo Restante"}}
RAID.timerMatch=function(text) for _,t in ipairs(RAID.TIMER_TEXTS)do if string.find(text,t,1,true)then return true end end return false end state.raid,state.raidBuy,state.raidStart,state.island,state.bought,state.lastStart=false,false,false,1,false,-math.huge local raidParagraph local function raidStatus(text) if raidParagraph and windowAlive()then raidParagraph:SetDesc(text)end end local function islands(origin) local list,nearest={},math.huge local map=workspace:FindFirstChild("Map") local raid=map and map:FindFirstChild("RaidMap") for _,m in ipairs(raid and raid:GetChildren()or{})do local n=tonumber(string.match(m.Name,"^RaidIsland(%d+)$")) local pos=n and(m:IsA("Model")and m:GetBoundingBox().Position
or m:IsA("BasePart")and m.Position)or nil if pos then local d=(pos-origin).Magnitude if d<RAID.RADIUS*2 then list[n]=pos nearest=math.min(nearest,d) end end end
local world=workspace:FindFirstChild("_WorldOrigin") local locations=world and world:FindFirstChild("Locations") for n=1,5 do local loc=locations and locations:FindFirstChild("Island "..n) if loc and loc:IsA("BasePart")then local d=(loc.Position-origin).Magnitude if d<RAID.RADIUS*2 then list[n]=loc.Position nearest=math.min(nearest,d) end end end
return list,nearest end local timerLabel,lastScan=nil,-math.huge local function showsTimer(o) if not(o and o.Parent and RAID.timerMatch(o.Text))then return false end while o and not o:IsA("PlayerGui")do if o:IsA("GuiObject")and not o.Visible then return false end if o:IsA("ScreenGui")and not o.Enabled then return false end o=o.Parent end return true end function ECL.hudTimer() local node=LP:FindFirstChild("PlayerGui") for _,name in ipairs({"Main","TopHUDList","RaidTimer"})do node=node and node:FindFirstChild(name) end return node~=nil and node:IsA("GuiObject")and node.Visible end
local function raidTimer() if ECL.hudTimer()or showsTimer(timerLabel)then return true end if os.clock()-lastScan<2 then return false end lastScan=os.clock() local pg=LP:FindFirstChild("PlayerGui") for
_,d in ipairs(pg and pg:GetDescendants()or{})do if d:IsA("TextLabel")and showsTimer(d)then timerLabel=d return true end end return false end local function diagnose() local _,_,root=body() if not root then return "sem personagem" end local origin=root.Position local out={"eu "..tostring(origin),"timer "..tostring(raidTimer())} local function dump(title,folder) table.insert(out,"== "..title..(folder and""or" (não existe)")) for i,m in ipairs(folder and folder:GetChildren()or{})do if i>60 then break end local ok,pos=pcall(function() if m:IsA("Model")then return m:GetBoundingBox().Position end return m.Position end) table.insert(out,m.Name.." ["..m.ClassName.."] "..(ok and pos and string.format("dist=%d",math.floor((pos-origin).Magnitude))or"-"))
end end local map=workspace:FindFirstChild("Map") local world=workspace:FindFirstChild("_WorldOrigin") dump("Map.RaidMap",map and map:FindFirstChild("RaidMap")) dump("_WorldOrigin.Locations",world and world:FindFirstChild("Locations")) dump("Enemies",workspace:FindFirstChild("Enemies")) local report=string.sub(table.concat(out,"\n"),1,15000) if writefile then pcall(writefile,"AutoRaidDiag.txt",report)end if setclipboard then setclipboard(report) return "diagnóstico copiado" end return "salvo em AutoRaidDiag.txt" end local function startButton(origin) local map=workspace:FindFirstChild("Map") for _,island in ipairs({"CircleIsland","Boat Castle"})do local node=map and map:FindFirstChild(island) for _,name in ipairs({"RaidSummon2","Button","Main","ClickDetector"})do node=node and node:FindFirstChild(name) end if node and node:IsA("ClickDetector")and node.Parent:IsA("BasePart")and(node.Parent.Position-origin).Magnitude<=RAID.RADIUS then return node end end local cached=state.startBtn if cached and cached:IsDescendantOf(workspace)and cached.Parent and cached.Parent:IsA("BasePart")and(cached.Parent.Position-origin).Magnitude<=RAID.RADIUS
then return cached end local best,bestD=nil,RAID.RADIUS for _,d in ipairs(workspace:GetDescendants())do if d:IsA("ClickDetector")and string.find(string.lower(d:GetFullName()),"raid",1,true) and d.Parent and d.Parent:IsA("BasePart")then local dist=(d.Parent.Position-origin).Magnitude if dist<bestD then best,bestD=d,dist end end end state.startBtn=best return best end local function lobby(root) state.island,state.clearSince,state.raidGoal,state.raidLook,state.raidRetreat,state.target=1,nil,nil,nil,nil,nil release() if not(state.raidBuy or state.raidStart)then return "fora da raid" end if os.clock()-state.lastStart<RAID.START_RETRY then return nil end state.lastStart=os.clock() local message="fora da raid"
if state.raidBuy and not ECL.hasChip()then if not commF then return "CommF_ não encontrado" end local result=commF:InvokeServer("RaidsNpc","Select",state.chip) message="chip pedido ("..state.chip.."): "..tostring(result) task.wait(1) end if state.raidStart and state.raid then if not ECL.hasChip()then return message.."\nsem Special Microchip" end local button=startButton(root.Position) if not button then return message.."\nbotão da raid não achado; vá até o Castelo do Mar" end if not fireclickdetector then return "executor sem fireclickdetector" end fireclickdetector(button) message=message.."\ncliquei em "..button:GetFullName() end return message end local function raidTick() state.pulling=false local char,hum,root=body() if not char then state.target,state.raidGoal=nil,nil
release() return "esperando o personagem" end local list,nearest=islands(root.Position) if nearest>RAID.RADIUS and not raidTimer()then return lobby(root)end state.bought,state.lastStart=false,os.clock() local percent=hum.Health/math.max(hum.MaxHealth,1)*100 if state.raidRetreat and(state.safeHp==0 or percent>=math.min(state.safeHp+30,95))then state.raidRetreat=nil elseif not state.raidRetreat and percent<state.safeHp then state.raidRetreat=root.Position+Vector3.new(0,150,0) end if state.raidRetreat then state.raidGoal,state.raidLook=state.raidRetreat,nil return string.format("vida %d%%, esperando no alto",math.floor(percent)) end if state.killAura then ECL.simRadius() for _,m in ipairs(enemies())do local hr=mobRoot(m) if hr and(hr.Position-root.Position).Magnitude<=RAID.ENEMY_RANGE and ECL.owned(hr)then m:FindFirstChildOfClass("Humanoid").Health=0 end end end
local first,best,count=nil,RAID.ENEMY_RANGE,0 for _,m in ipairs(enemies())do
local hr=mobRoot(m) if hr then local d=(hr.Position-root.Position).Magnitude if d<=RAID.ENEMY_RANGE then count=count+1 if d<=best then first,best=m,d end end end end state.target=first if first then local hr=mobRoot(first) state.clearSince=nil for n,pos in pairs(list)do if(pos-hr.Position).Magnitude<500 then state.island=n end end state.raidGoal,state.raidLook=hr.Position+Vector3.new(0,RAID.HOVER,0),hr if(state.raidGoal-root.Position).Magnitude>CFG.HIT_RADIUS then return "indo ao mob: "..first.Name end local tool=weapon(char,hum) if not tool then return "sem arma: "..CATEGORIES[state.category]end updateBring() if fastReady()then fastAttack(root.Position) if state.extraClick then ECL.click(tool)end ECL.fruit(tool) else ECL.fruit(tool) ECL.click(tool) end return string.format("ilha %d | %d mobs | %s HP %d",state.island,count,first.Name, math.floor(first:FindFirstChildOfClass("Humanoid").Health)) end state.raidLook=nil state.clearSince=state.clearSince or os.clock() local top=0 for n in pairs(list)do top=math.max(top,n)end if os.clock()-state.clearSince>RAID.CLEAR_WAIT and top>state.island then state.island,state.clearSince=top,nil end local pos=list[state.island] state.raidGoal=pos and pos+Vector3.new(0,60,0)or root.Position return pos and "ilha "..state.island.." sem mobs, esperando" or "na raid, sem mobs; ilhas não localizadas (toque em Diagnóstico)" end local function setRaid(on) state.raid=on if on then release() if ECL.sea then ECL.sea.suspend()end end state.target,state.travel,state.retreat,state.raidGoal,state.raidLook,state.raidRetreat=nil,nil,nil,nil,nil,nil
state.lastStart=-math.huge if not on then if not state.on then release()end raidStatus("parado") end end local function goalPosition() if state.raid then return state.raidGoal,state.raidLook end if state.sea then return state.seaGoal,state.seaLook end if state.retreat then return state.retreat,nil end if state.travel then return state.travel,nil end local hr=mobRoot(state.target) if hr then return hr.Position+Vector3.new(0,CFG.HOVER,0),hr end return state.spot or state.lastSpot,nil end table.insert(connections,RunService.Stepped:Connect(function() local char=body() if not((state.on or state.raid or state.sea)and held and char)then return end local nc=state.ncCache if not nc or nc.char~=char or os.clock()-nc.at>1 then nc={char=char,at=os.clock(),parts={}} state.ncCache=nc
for _,part in ipairs(char:GetDescendants())do if part:IsA("BasePart")then table.insert(nc.parts,part)end end end for _,part in ipairs(nc.parts)do if part.Parent and part.CanCollide then noclipped[part]=true part.CanCollide=false end end end)) table.insert(connections,RunService.Heartbeat:Connect(function(dt) if not(state.on or state.raid or state.sea)then return end if not state.pulling and next(frozen)then unfreezeMobs()end local _,hum,root=body() if hum and hum.SeatPart and state.sea and not state.raid and ECL.sea.sail(dt,hum,root)then return end if hum and hum.SeatPart then if state.sea and not state.raid and not state.seaGoal then release() return end hum.PlatformStand=false hum.Sit=false hum.Jump=true hum:ChangeState(Enum.HumanoidStateType.Jumping) return end if root and not state.raid and not state.sea and not state.travel and not mobRoot(state.target)then state.target=findTarget(root.Position)
end local goal,mob=goalPosition() if not(hum and goal)then release()return end held=hum hum.PlatformStand=true local canBring if state.raid then canBring=not state.raidRetreat else canBring=state.on and not(state.sea or state.retreat or state.travel) end if state.pulling and state.bring and canBring then stepBring()end local delta=goal - root.Position local step=CFG.SPEED*dt local pos=delta.Magnitude<=step and goal or root.Position+delta.Unit*step root.AssemblyLinearVelocity=Vector3.zero if mob and(mob.Position - pos).Magnitude>0.1 then root.CFrame=CFrame.lookAt(pos,mob.Position) else root.CFrame=CFrame.new(pos)*root.CFrame.Rotation end end)) local HOP={on=false,kind="enemy",target="",startFarm=true,settle=8,hops=0,visited={},seen={},looping=false,queued=false, FILE="AutoBones_v28.lua",SCRIPT_URL="",STATE_FILE="AutoBones_hop.json",CHECK_WINDOW=10,PAGES=3,MIN_FREE=2,VISITED_MAX=150,RETRY_WAIT=15,boss=""}
HOP.tp=game:GetService("TeleportService") HOP.http=game:GetService("HttpService") --[[ PlaceIds dos 3 mares: valores publicos conhecidos, NAO confirmados por relatorio seu. ]] --[[ Se game.PlaceId nao bater, a lista mostra os bosses de todos os mares (nao bloqueia). ]] HOP.SEA_PLACE={[2753915549]=1,[4442272183]=2,[7449423635]=3} --[[ Bosses: label no menu + nomes possiveis do modelo em workspace.Enemies (busca por trecho, sem ]] --[[ diferenciar maiusculas). Nomes vem de wiki/guias e DIVERGEM entre fontes: o nome real e o do seu ]] --[[ jogo (BF_Diag). Se um boss nunca for detectado, use o campo "Nome do alvo" com o nome do diag. ]] HOP.BOSSES={ --[[ NPC (nao boss): procurado por trecho do nome em todo o workspace. Nome vem da wiki, NAO confirmado: ]]
--[[ se o NPC existir com outro nome, use o campo "Nome do alvo" com o nome que o BF_Diag listar. ]] {sea=2,label="Legendary Sword Dealer (NPC)",scan=true,names={"Legendary Sword Dealer"}}, {sea=1,label="Gorilla King",names={"Gorilla King"}}, {sea=1,label="Bobby",names={"Bobby"}}, {sea=1,label="The Saw",names={"The Saw"}}, {sea=1,label="Yeti",names={"Yeti"}}, {sea=1,label="Mob Leader",names={"Mob Leader"}}, {sea=1,label="Vice Admiral",names={"Vice Admiral"}}, {sea=1,label="Saber Expert",names={"Saber Expert"}}, {sea=1,label="Warden",names={"Warden"}}, {sea=1,label="Chief Warden",names={"Chief Warden"}}, {sea=1,label="Swan",names={"Swan"}}, {sea=1,label="Magma Admiral",names={"Magma Admiral"}},
{sea=1,label="Fishman Lord",names={"Fishman Lord"}}, {sea=1,label="Wysper",names={"Wysper"}}, {sea=1,label="Thunder God",names={"Thunder God"}}, {sea=1,label="Cyborg",names={"Cyborg"}}, {sea=1,label="Ice Admiral",names={"Ice Admiral"}}, {sea=2,label="Diamond",names={"Diamond"}}, {sea=2,label="Jeremy",names={"Jeremy","Jermy"}}, {sea=2,label="Fajita",names={"Fajita"}}, {sea=2,label="Orbitus",names={"Orbitus"}}, {sea=2,label="Don Swan",names={"Don Swan"}}, {sea=2,label="Smoke Admiral",names={"Smoke Admiral"}}, {sea=2,label="Awakened Ice Admiral",names={"Awakened Ice Admiral"}}, {sea=2,label="Tide Keeper",names={"Tide Keeper"}}, {sea=2,label="rip_indra",names={"rip_indra","rip indra"}}, {sea=3,label="Stone",names={"Stone"}}, {sea=3,label="Elite Hunter (Deandre/Urban/Diablo)",names={"Deandre","Urban","Diablo"},rs=true},
{sea=3,label="Island Empress",names={"Island Empress"}}, {sea=3,label="Hydra Leader",names={"Hydra Leader"}}, {sea=3,label="Kilo Admiral",names={"Kilo Admiral"}}, {sea=3,label="Captain Elephant",names={"Captain Elephant"}}, {sea=3,label="Beautiful Pirate",names={"Beautiful Pirate"}}, {sea=3,label="Longma",names={"Longma"}}, {sea=3,label="Cursed Skeleton Boss",names={"Cursed Skeleton Boss","Cursed Skeleton"}}, {sea=3,label="Cake Queen",names={"Cake Queen","Caked Queen"}}, } function HOP.sea()return HOP.SEA_PLACE[game.PlaceId]end --[[ labels do menu: so o mar atual (ou todos, com prefixo, se o mar nao for reconhecido) ]] function HOP.bossLabels() local sea,out=HOP.sea(),{} for _,b in ipairs(HOP.BOSSES)do
if b.sea==0 or sea==b.sea then table.insert(out,b.label) elseif not sea then table.insert(out,b.label.." ("..b.sea.."o mar)")end end return out end function HOP.bossByLabel(label) for _,b in ipairs(HOP.BOSSES)do if label==b.label or(b.sea~=0 and label==b.label.." ("..b.sea.."o mar)")then return b end end end function HOP.bossOption() local b=HOP.bossByLabel(HOP.boss) if not b then return nil end if b.sea==0 or HOP.sea() then return b.label end return b.label.." ("..b.sea.."o mar)" end function HOP.seaText() local s=HOP.sea() return s and ("mar detectado: "..s) or "mar NAO reconhecido (PlaceId "..tostring(game.PlaceId).."); mostrando todos" end function HOP.status(text) if HOP.paragraph and windowAlive()then
HOP.paragraph:SetDesc(string.format("%s\nhops: %d",text,HOP.hops))end end function HOP.mark(id) if not id or HOP.seen[id]then return end HOP.seen[id]=true table.insert(HOP.visited,id) while #HOP.visited>HOP.VISITED_MAX do HOP.seen[table.remove(HOP.visited,1)]=nil end end function HOP.save() local payload={on=HOP.on,kind=HOP.kind,target=HOP.target,boss=HOP.boss,startFarm=HOP.startFarm,settle=HOP.settle,hops=HOP.hops,visited=HOP.visited} env.AutoBonesHopState=payload if writefile then pcall(function()writefile(HOP.STATE_FILE,HOP.http:JSONEncode(payload))end)end end function HOP.init() local data if readfile and isfile and isfile(HOP.STATE_FILE)then local ok,res=pcall(function()return HOP.http:JSONDecode(readfile(HOP.STATE_FILE))end)
if ok and type(res)=="table" then data=res end elseif env.AutoBonesHopState then data=env.AutoBonesHopState end if data then HOP.on=data.on==true if data.kind=="enemy" or data.kind=="workspace" then HOP.kind=data.kind end if type(data.target)=="string" then HOP.target=data.target end if type(data.boss)=="string" and HOP.bossByLabel(data.boss)then HOP.boss=data.boss end if type(data.startFarm)=="boolean" then HOP.startFarm=data.startFarm end HOP.settle=math.clamp(tonumber(data.settle)or HOP.settle,3,30) HOP.hops=tonumber(data.hops)or 0 for _,id in ipairs(type(data.visited)=="table" and data.visited or{})do if type(id)=="string" and not HOP.seen[id]then HOP.seen[id]=true table.insert(HOP.visited,id)end
end end HOP.mark(game.JobId) HOP.save() end --[[ true/false, ou nil quando o alvo nao esta definido ]] function HOP.present() local boss=HOP.bossByLabel(HOP.boss) local name=string.match(HOP.target or "","^%s*(.-)%s*$") if not boss and name=="" then return nil,"alvo não definido (aba Hop > Boss ou Nome do alvo)" end local needle=string.lower(name) local scanMode=false if boss and boss.scan then needle=string.lower(boss.names[1]) scanMode=true boss=nil end local exact={} if boss then for _,n in ipairs(boss.names)do exact[string.lower(n)]=true end end if not scanMode and(boss or HOP.kind=="enemy")then for _,m in ipairs(enemies())do --[[ boss: nome do modelo (sem o sufixo "[...]") igual a um dos nomes; manual: trecho do nome ]]
local hit if boss then hit=exact[string.lower(mobName(m))] else hit=string.find(string.lower(m.Name),needle,1,true)end if hit and m:IsDescendantOf(workspace)then local hu=m:FindFirstChildOfClass("Humanoid") if hu and hu.Health>0 then return true,m:GetFullName()end end end if boss and boss.rs then for _,m in ipairs(game:GetService("ReplicatedStorage"):GetChildren())do if exact[string.lower(mobName(m))] then local hu=m:FindFirstChildOfClass("Humanoid") if hu and hu.Health>0 then return true,m:GetFullName()end end end end return false,"não está em workspace.Enemies" end local count=0 for _,d in ipairs(workspace:GetDescendants())do count=count+1 if count%3000==0 then task.wait()if not state.alive then return false,"parado"end end if string.find(string.lower(d.Name),needle,1,true)then return true,d:GetFullName()end end return false,"não encontrado em workspace" end function HOP.checkWindow() local deadline=os.clock()+HOP.CHECK_WINDOW local present,info
repeat present,info=HOP.present() if present~=false then return present,info end task.wait(1) until os.clock()>=deadline or not state.alive return present,info end function HOP.get(url) local req=(syn and syn.request)or http_request or request or(http and http.request) if req then local ok,res=pcall(req,{Url=url,Method="GET"}) if not ok then return nil,tostring(res)end if res and res.StatusCode==200 then return res.Body end return nil,"HTTP "..tostring(res and res.StatusCode) end local ok,body=pcall(game.HttpGet,game,url) if ok then return body end return nil,tostring(body) end function HOP.candidates() local out,cursor,lastErr={},nil,nil for _=1,HOP.PAGES do local url="https://games.roblox.com/v1/games/"..tostring(game.PlaceId).."/servers/Public?sortOrder=Asc&excludeFullGames=true&limit=100"
if cursor then url=url.."&cursor="..cursor end local body,err for attempt=1,3 do body,err=HOP.get(url) if body then break end HOP.status("lista de servidores: "..tostring(err).." (tentativa "..attempt..")") task.wait(4*attempt) if not state.alive then return out end end if not body then return out,err end local ok,data=pcall(function()return HOP.http:JSONDecode(body)end) if not ok or type(data)~="table" or type(data.data)~="table" then return out,"resposta inválida"end for _,sv in ipairs(data.data)do if type(sv.id)=="string" and sv.id~=game.JobId and not HOP.seen[sv.id] and type(sv.playing)=="number" and type(sv.maxPlayers)=="number" and sv.playing<=sv.maxPlayers-HOP.MIN_FREE then table.insert(out,sv)end
end cursor=data.nextPageCursor if not cursor then break end end return out,lastErr end HOP.queueFn=queue_on_teleport or queueonteleport or(syn and syn.queue_on_teleport) function HOP.queue() if HOP.queued or not HOP.queueFn then return end local hasFile=readfile and isfile and isfile(HOP.FILE) local code if hasFile then code=string.format('local ok,e=pcall(function()loadstring(readfile(%q))()end) if not ok then warn("[AutoBones] reload: "..tostring(e))end',HOP.FILE) elseif type(HOP.SCRIPT_URL)=="string" and HOP.SCRIPT_URL~="" then code=string.format('local ok,e=pcall(function()loadstring(game:HttpGet(%q))()end) if not ok then warn("[AutoBones] reload: "..tostring(e))end',HOP.SCRIPT_URL) else warn("[AutoBones] Hop: "..HOP.FILE.." nao existe no workspace e HOP.SCRIPT_URL esta vazio; o script nao volta sozinho apos o hop") return end HOP.queued=pcall(HOP.queueFn,code) end function HOP.hopOnce() HOP.status("buscando servidores...") local list,err=HOP.candidates() if not state.alive or not HOP.on then return end if #list==0 then if not err and #HOP.visited>1 then HOP.visited,HOP.seen={},{} HOP.mark(game.JobId) HOP.save()end HOP.status("sem candidatos ("..tostring(err or "lista vazia").."); tentando de novo") return end
local pick=list[math.random(1,#list)] HOP.mark(pick.id) HOP.hops=HOP.hops+1 HOP.save() if not HOP.queueFn then HOP.status("aviso: executor sem queue_on_teleport; o script não volta sozinho")task.wait(2)end HOP.queue() HOP.status(string.format("indo para %s (%d/%d jogadores)",string.sub(pick.id,1,8),pick.playing,pick.maxPlayers)) local ok,e=pcall(HOP.tp.TeleportToPlaceInstance,HOP.tp,game.PlaceId,pick.id,LP) if not ok then HOP.status("teleporte falhou: "..tostring(e))end end function HOP.hopLowest() HOP.status("buscando servidor com menos jogadores...") local list,err=HOP.candidates() if #list==0 then HOP.status("sem candidatos ("..tostring(err or "lista vazia")..")")return end table.sort(list,function(a,b)return
a.playing<b.playing end) local pick=list[1] HOP.mark(pick.id) HOP.save() HOP.queue() HOP.status(string.format("indo para %s (%d/%d jogadores)",string.sub(pick.id,1,8),pick.playing,pick.maxPlayers)) local ok,e=pcall(HOP.tp.TeleportToPlaceInstance,HOP.tp,game.PlaceId,pick.id,LP) if not ok then HOP.status("teleporte falhou: "..tostring(e))end end function HOP.found(info) HOP.on=false HOP.save() if HOP.toggle then pcall(function()HOP.toggle:Set(false)end)end HOP.status("ENCONTRADO: "..tostring(info)..(HOP.startFarm and " | ligando Auto Bones" or "")) if HOP.startFarm then state.on=true if HOP.farmToggle then pcall(function()HOP.farmToggle:Set(true)end)end end end function HOP.loop() if HOP.looping
then return end HOP.looping=true local okLoop,errLoop=pcall(function() while state.alive and HOP.on do HOP.status("checando este servidor...") local present,info=HOP.checkWindow() if not state.alive or not HOP.on then break end if present==nil then HOP.on=false HOP.save() if HOP.toggle then pcall(function()HOP.toggle:Set(false)end)end HOP.status("BLOQUEADO: "..tostring(info)) break end if present then HOP.found(info)break end HOP.hopOnce() for _=1,HOP.RETRY_WAIT do if not state.alive or not HOP.on then break end task.wait(1) end end end) HOP.looping=false if not okLoop then HOP.status("ERRO no Hop: "..tostring(errLoop))end end function HOP.setOn(v) v=v and true or false if v==HOP.on then return end HOP.on=v HOP.save() if v then task.spawn(HOP.loop)else HOP.status("parado")end end function HOP.checkNow()
local present,info=HOP.present() if present==nil then HOP.status("BLOQUEADO: "..tostring(info)) else HOP.status((present and "TEM: " or "não tem: ")..tostring(info))end end function HOP.clearVisited() HOP.visited,HOP.seen={},{} HOP.mark(game.JobId) HOP.save() HOP.status("visitados esquecidos") end function HOP.resume() if not HOP.on then HOP.status("parado")return end task.spawn(function() if not game:IsLoaded()then game.Loaded:Wait()end local waited=0 while state.alive and not LP.Character and waited<20 do task.wait(1)waited=waited+1 end for i=HOP.settle,1,-1 do if not state.alive or not HOP.on then return end HOP.status("aguardando carregar: "..i.."s") task.wait(1) end HOP.loop() end) end table.insert(connections,HOP.tp.TeleportInitFailed:Connect(function(player,result,message)
if player==LP then HOP.status("teleporte recusado: "..tostring(result).." "..tostring(message))end end)) --[[ Auto TTK: maestria vem do proprio farm (equipar a espada); a compra no Mysterious Man (Sea 2) ]] --[[ ainda NAO tem remote/NPC/argumentos capturados, entao fica BLOQUEADA ate um relatorio do BF_Diag. ]] local TTK={on=false,lastDraw=-math.huge,steps={ {id="mastery",label="Masterizar as 3 espadas (300 cada): escolha a espada no Farm e deixe o Auto Bones rodar",manual=true}, {id="buy",label="Comprar a True Triple Katana com o Mysterious Man (Sea 2, $2.000.000)"}, }} TTK.MISSING="BLOQUEADO: remote/NPC/argumentos da compra nao capturados (rode o BF_Diag conversando com o Mysterious Man)" function TTK.holders() local list={} local c,bp=LP.Character,LP:FindFirstChildOfClass("Backpack") if c then table.insert(list,c)end if bp then table.insert(list,bp)end return list end function TTK.has(lname) for _,holder in ipairs(TTK.holders())do for _,t in ipairs(holder and holder:GetChildren()or{})do if t:IsA("Tool")and string.lower(t.Name)==lname then return true end end end return false end function TTK.report() local out={"True Triple Katana: "..(TTK.has("true triple katana")and"tem"or"nao detectada").." (nome do Tool nao confirmado)", "espada em uso no farm: "..tostring(state.weaponName or"(qualquer da categoria)")} for i,s in ipairs(TTK.steps)do table.insert(out,string.format("%d. %s -> %s",i,s.label,s.manual and"feito pelo farm (maestria nao lida pelo script)"or(s.run and"pronto"or TTK.MISSING))) end return table.concat(out,"\n")
end function TTK.set(text) if TTK.paragraph and windowAlive()then TTK.paragraph:SetDesc(text)end end function TTK.tick() if os.clock()-TTK.lastDraw>=2 then TTK.lastDraw=os.clock() TTK.set(TTK.report())end for _,s in ipairs(TTK.steps)do if s.run and not s.done then local ok,res=pcall(s.run) if not ok then TTK.set("ERRO em "..s.id..": "..tostring(res))elseif res==true then s.done=true end return end end end function TTK.swordNames() local wanted,out,seen=CATEGORIES[state.category],{"(qualquer)"},{} for _,holder in ipairs(TTK.holders())do for _,t in ipairs(holder and holder:GetChildren()or{})do if t:IsA("Tool")and t.ToolTip==wanted and not seen[t.Name]then
seen[t.Name]=true table.insert(out,t.Name)end end end return out end --[[ Itens e maestrias: le o que EXISTE no cliente (Tools do inventario/personagem, atributos e valores dentro ]] --[[ de cada Tool, e valores de LocalPlayer.Data com "mastery" no nome). Onde o jogo guarda a maestria nao esta ]] --[[ confirmado: o que nao for encontrado aparece como "nao encontrada", nada e inventado. ]] function TTK.inventory() local lines,names,seen={},{},{} for _,holder in ipairs(TTK.holders())do for _,t in ipairs(holder and holder:GetChildren()or{})do if t:IsA("Tool")and not seen[t]then seen[t]=true local extra={} for k,v in pairs(t:GetAttributes())do if
#extra<8 then table.insert(extra,tostring(k).."="..tostring(v))end end for _,d in ipairs(t:GetDescendants())do if d:IsA("ValueBase")and #extra<8 then table.insert(extra,d.Name.."="..tostring(d.Value))end end table.insert(names,t.Name) table.insert(lines,t.Name.." ["..t.ToolTip.."]"..(#extra>0 and(" | "..table.concat(extra,", "))or " | maestria nao encontrada no Tool")) end end end local data=LP:FindFirstChild("Data") local meta={} for _,v in ipairs(data and data:GetChildren()or{})do local lname=string.lower(v.Name) if v:IsA("ValueBase")and(string.find(lname,"mastery",1,true)or lname=="level"or lname=="beli")then table.insert(meta,v.Name.."="..tostring(v.Value)) end end table.sort(lines) local
text=string.format("%d itens\n%s\n%s",#lines,#lines>0 and table.concat(lines,"\n")or"(nenhum Tool encontrado)", #meta>0 and("Data: "..table.concat(meta,", "))or"Data: nenhum valor de maestria/level/beli encontrado") table.sort(names) local summary=string.format("%d itens: %s",#names,#names>0 and table.concat(names,", ")or"nenhum") return text,summary end function TTK.notify(summary,title) title=title or "Itens e maestrias" local ok=false if TTK.ui and TTK.ui.Notify then ok=pcall(function()TTK.ui:Notify({Title=title,Content=summary,Duration=10})end)end if not ok then pcall(function()game:GetService("StarterGui"):SetCore("SendNotification",{Title=title,Text=string.sub(summary,1,200),Duration=10})end) end end
--[[ Inventario do servidor: CommF_:InvokeServer("getInventory") (so leitura; o proprio jogo usa para a tela de ]] --[[ inventario). Cada item e uma tabela com .Name e, nas armas, .Mastery (visto em script de terceiros, nao ]] --[[ confirmado no seu jogo). Se a resposta nao for uma lista, mostra o que veio. ]] function TTK.serverInventory() if not commF then return nil,"CommF_ nao encontrado" end local ok,inv=pcall(function()return commF:InvokeServer("getInventory")end) if not ok then return nil,"ERRO: "..tostring(inv)end if type(inv)~="table" then return nil,"resposta inesperada: "..tostring(inv)end local withM,others,total={},0,0 for _,v in pairs(inv)do if type(v)=="table" then total=total+1
if v.Mastery~=nil and v.Name then table.insert(withM,tostring(v.Name).." "..tostring(v.Mastery))else others=others+1 end end end table.sort(withM) local lines={string.format("inventario do servidor: %d itens, %d com maestria",total,#withM)} for i=1,math.min(#withM,60)do table.insert(lines,withM[i])end if #withM>60 then table.insert(lines,"... +"..(#withM-60).." com maestria")end return table.concat(lines,"\n"),string.format("%d itens (%d com maestria)",total,#withM),withM end function TTK.show() local text,summary=TTK.inventory() local invText,invSummary,withM=TTK.serverInventory() if invText then text=text.."\n\n"..invText local top={} for i=1,math.min(#withM,12)do table.insert(top,withM[i])end
summary=summary.." | servidor: "..invSummary..(#top>0 and(" | "..table.concat(top,", "))or "") else text=text.."\n\n(inventario do servidor indisponivel: "..tostring(invSummary).." )" end if TTK.invParagraph and windowAlive()then TTK.invParagraph:SetDesc(text)end TTK.notify(summary) end --[[ Utilidades com APIs padrao do Roblox (sem remotes do jogo). Unico palpite do jogo: frutas soltas no mapa ]] --[[ seriam filhos diretos de workspace com "Fruit" no nome (visto em script de terceiros, nao confirmado). ]] local UTIL={fog=false,day=false,fruit=false,rejoin=false,pickup=false,grabbing=false,failed=setmetatable({},{__mode="k"}),seen=setmetatable({},{__mode="k"})} function UTIL.off() UTIL.fog,UTIL.day,UTIL.fruit,UTIL.rejoin,UTIL.pickup=false,false,false,false,false if UTIL.fogSaved
then pcall(function()game:GetService("Lighting").FogEnd=UTIL.fogSaved end) UTIL.fogSaved=nil end if UTIL.rejoinConn then UTIL.rejoinConn:Disconnect() UTIL.rejoinConn=nil end end function UTIL.tick() local L=game:GetService("Lighting") if UTIL.fog then if not UTIL.fogSaved then UTIL.fogSaved=L.FogEnd end L.FogEnd=9e9 elseif UTIL.fogSaved then L.FogEnd=UTIL.fogSaved UTIL.fogSaved=nil end if UTIL.day then L.ClockTime=12 end if UTIL.fruit then local _,_,root=body() for _,v in ipairs(workspace:GetChildren())do if not UTIL.seen[v] and not v:IsA("Folder") and string.find(v.Name,"Fruit",1,true)then UTIL.seen[v]=true local ok,pos=pcall(function()return v:GetPivot().Position end) local dist=(ok and root)and
math.floor((pos-root.Position).Magnitude)or nil TTK.notify(v.Name..(dist and(" a "..dist.." studs")or ""),"Fruta no mapa") end end end end function UTIL.grab()
    if not UTIL.pickup or UTIL.grabbing or state.on or state.raid or state.sea then return end
    local _,_,root=body()
    if not root then return end
    local best,part,bestD
    for _,v in ipairs(workspace:GetChildren())do
        if not v:IsA("Folder") and string.find(v.Name,"Fruit",1,true) and not UTIL.failed[v] then
            local p=v:IsA("BasePart") and v or v:FindFirstChild("Handle") or v:FindFirstChildWhichIsA("BasePart",true)
            if p then
                local d=(p.Position-root.Position).Magnitude
                if not bestD or d<bestD then best,part,bestD=v,p,d end
            end
        end
    end
    if not best then return end
    UTIL.grabbing=true
    local ok,err=pcall(function()
        for _=1,3 do
            if not(state.alive and UTIL.pickup and best.Parent==workspace and part.Parent)then return end
            local _,_,r=body()
            if not r then return end
            local dist=(part.Position-r.Position).Magnitude
            if dist>4 then
                local info=TweenInfo.new(math.max(0.2,dist/CFG.SPEED),Enum.EasingStyle.Linear)
                local tween=game:GetService("TweenService"):Create(r,info,{CFrame=CFrame.new(part.Position+Vector3.new(0,3,0))})
                tween:Play() tween.Completed:Wait()
            end
            r.AssemblyLinearVelocity=Vector3.zero
            if firetouchinterest then firetouchinterest(r,part,0) task.wait(0.1) firetouchinterest(r,part,1) end
            task.wait(0.6)
            if best.Parent~=workspace then TTK.notify(best.Name,"Fruta pega") return end
        end
        UTIL.failed[best]=true
        TTK.notify(best.Name.." (nao consegui pegar)","Fruta no mapa")
    end)
    if not ok then UTIL.failed[best]=true warn("[AutoBones] pegar fruta: "..tostring(err)) end
    UTIL.grabbing=false
end
function UTIL.setRejoin(on) UTIL.rejoin=on if UTIL.rejoinConn then UTIL.rejoinConn:Disconnect() UTIL.rejoinConn=nil end if not on then return end pcall(function() local overlay=game:GetService("CoreGui").RobloxPromptGui.promptOverlay UTIL.rejoinConn=overlay.ChildAdded:Connect(function(child) if child.Name=="ErrorPrompt" then pcall(function()HOP.tp:Teleport(game.PlaceId,LP)end)end end) end) end state.safeHp,state.antiAfk,state.fpsBoost=30,true,false local CONFIG_FILE="AutoBones_config.json" local SAVED_CFG={SPEED={50,350},HOVER={3,20},RANGE={500,10000},BRING_RADIUS={20,300},AREA_RADIUS={20,150},MAX_HITS={1,30},FAST_DELAY={0.05,0.3},REACH={5,30}}
local SAVED_STATE={weaponName="string",fast="boolean",mission="boolean",bring="boolean",bringMax="number",category="number",safeHp="number",antiAfk="boolean",fpsBoost="boolean",attackMode="string",chip="string",clickMode="string",extraClick="boolean",autoBones="boolean",haki="boolean",storeFruit="boolean",water="boolean",statTarget="string",resumeFarm="boolean",clicks="number",hopNear="boolean",hopPing="boolean",hopNearDist="number",hopPingMax="number",elite="boolean",eliteHop="boolean",autoRace="boolean",modsChar="boolean",espPlayer="boolean",espFruit="boolean",autoGear="boolean",randomFruit="boolean"} local SAVED_FLAGS={"HIT_LIST","USE_CAPTURED_TOKEN"} local HttpService=game:GetService("HttpService") local function saveConfig() if not writefile then return false,"executor sem writefile" end local data={cfg={},state={}} for k in pairs(SAVED_CFG)do data.cfg[k]=CFG[k]end for _,k in ipairs(SAVED_FLAGS)do data.cfg[k]=CFG[k]end for k in pairs(SAVED_STATE)do data.state[k]=state[k]end data.mobs=(selectedMobs()) if state.spot then data.spot={state.spot.X,state.spot.Y,state.spot.Z}end return pcall(function()writefile(CONFIG_FILE,HttpService:JSONEncode(data))end) end local function loadConfig() if not(readfile and isfile)then return end pcall(function()
if not isfile(CONFIG_FILE)then return end local data=HttpService:JSONDecode(readfile(CONFIG_FILE)) for k,limit in pairs(SAVED_CFG)do local v=data.cfg and data.cfg[k] if type(v)=="number" then CFG[k]=math.clamp(v,limit[1],limit[2])end end for _,k in ipairs(SAVED_FLAGS)do local v=data.cfg and data.cfg[k] if type(v)=="boolean" then CFG[k]=v end end for k,kind in pairs(SAVED_STATE)do local v=data.state and data.state[k] if type(v)==kind then state[k]=v end end if type(data.mobs)=="table" and #data.mobs>0 then applySelection(data.mobs) for name in pairs(MOBS)do KNOWN[name]=true end end local p=data.spot if type(p)=="table" and type(p[1])=="number" and type(p[2])=="number" and type(p[3])=="number" then state.spot=Vector3.new(p[1],p[2],p[3]) end state.category=math.clamp(math.floor(state.category),1,#CATEGORIES)
state.bringMax=math.clamp(state.bringMax,1,10) state.safeHp=math.clamp(state.safeHp,0,80) end) end loadConfig() HOP.init() local session={kills=0,seconds=0,last=os.clock(),attacked={}} state.attacked=session.attacked local sessionParagraph local function updateSession() local now=os.clock() if state.on or state.raid then session.seconds=session.seconds+(now-session.last)end session.last=now for m in pairs(session.attacked)do local hu=m:FindFirstChildOfClass("Humanoid") if hu and hu.Health<=0 then session.kills=session.kills+1 end if not hu or hu.Health<=0 or not m.Parent then session.attacked[m]=nil end end if sessionParagraph and windowAlive()then local minutes=session.seconds/60 sessionParagraph:SetDesc(string.format("abatidos (aprox.): %d\ntempo: %d min | %d por hora",
session.kills,math.floor(minutes),minutes>=1 and math.floor(session.kills*60/minutes)or 0)) end end local fpsSaved local function dimEffect(d) if fpsSaved and(d:IsA("ParticleEmitter")or d:IsA("Trail")or d:IsA("Smoke")or d:IsA("Fire")or d:IsA("Sparkles"))and d.Enabled then d.Enabled=false fpsSaved.effects[d]=true d.Destroying:Once(function() if fpsSaved then fpsSaved.effects[d]=nil end end) end end local function setFpsBoost(on) state.fpsBoost=on local lighting=game:GetService("Lighting") if on and not fpsSaved then fpsSaved={shadows=lighting.GlobalShadows,effects={}} lighting.GlobalShadows=false for _,d in ipairs(workspace:GetDescendants())do dimEffect(d)end fpsSaved.added=workspace.DescendantAdded:Connect(dimEffect)
elseif not on and fpsSaved then lighting.GlobalShadows=fpsSaved.shadows fpsSaved.added:Disconnect() for d in pairs(fpsSaved.effects)do if d.Parent then d.Enabled=true end end fpsSaved=nil end end if state.fpsBoost then setFpsBoost(true)end table.insert(connections,LP.Idled:Connect(function() if not state.antiAfk then return end VirtualUser:CaptureController() VirtualUser:ClickButton2(Vector2.new(0,0)) end)) local function tick() state.pulling=false local char,hum,root=body() if not char then state.target,state.retreat=nil,nil release() status("esperando o personagem") return end local percent=hum.Health/math.max(hum.MaxHealth,1)*100 if state.retreat and(state.safeHp==0 or percent>=math.min(state.safeHp+30,95))then state.retreat=nil elseif
not state.retreat and percent<state.safeHp then state.retreat=root.Position+Vector3.new(0,200,0) end if state.retreat then watch.mob=nil status(string.format("vida baixa (%d%%), esperando no alto",math.floor(percent))) return end if not(ECL.kk and ECL.kk.elite(char,hum,root))and takeQuest(root)then return end if not mobRoot(state.target)then state.target=findTarget(root.Position)end local goal,mob=goalPosition() if mob then state.lastSpot=goal end if not mob then watch.mob=nil status(goal and "esperando respawn no ponto salvo" or "nenhum mob carregado; salve um ponto") return end local dist=(goal - root.Position).Magnitude if dist>CFG.REACH then watch.mob=nil status(string.format("voando: %d studs",math.floor(dist))) return end local tool=weapon(char,hum)
if not tool then status("sem arma: " .. CATEGORIES[state.category])return end updateBring() if fastReady()then fastAttack(root.Position) if state.extraClick then ECL.click(tool)end ECL.fruit(tool) session.attacked[state.target]=true local thu=state.target:FindFirstChildOfClass("Humanoid") if not thu then return end local hp=thu.Health if watch.mob~=state.target or hp<watch.hp then watch.mob,watch.hp,watch.since=state.target,hp,os.clock() end local source=ECL.route()or "?" if os.clock()- watch.since>CFG.SKIP_AFTER then skipped[state.target]=os.clock()+CFG.SKIP_TIME state.target,watch.mob=nil,nil status("mob sem dano, trocando") elseif os.clock()- watch.since>CFG.NO_DAMAGE_TIMEOUT then status("SEM DANO (" .. source
.. "). Troque o Modo de ataque" .. state.bringInfo) else status(string.format("fast (%s) HP %d | golpe em %d",source,math.floor(hp),state.hits or 0).. state.bringInfo) end return end watch.mob=nil session.attacked[state.target]=true ECL.fruit(tool) ECL.click(tool) if state.fast then status((registerAttack and registerHit and "aguardando token do jogo (clique normal captura); usando clique" or "remotes não encontrados; usando clique") .. state.bringInfo) else status("clique: " .. state.target.Name .. state.bringInfo) end end local function stop() if not state.alive then return end state.alive,state.on,state.raid=false,false,false if ECL.sea and ECL.sea.stop then pcall(ECL.sea.stop)end for _,c in ipairs(connections)do
c:Disconnect()end release() statusParagraph,sessionParagraph,raidParagraph=nil,nil,nil HOP.paragraph=nil TTK.on,TTK.paragraph,TTK.invParagraph=false,nil,nil UTIL.off() setFpsBoost(false) if openButton then openButton:Destroy()end if windowAlive()then pcall(function()window:Destroy()end)end end _G.AutoBonesStop=stop 
--[[ Eventos (portado do Eclipse Hub). Nomes, coordenadas e remotes vem daquele script e NAO foram confirmados no jogo. ]]
;(function()
local SEA={opt={},zone="Lv 1",boat="Guardian",sailSpeed=250,skills=true,lastBuy=-math.huge,lastSkill=-math.huge,skillIndex=0,parts={}}
SEA.BOATS={"Guardian","PirateGrandBrigade","MarineGrandBrigade","PirateBrigade","MarineBrigade","PirateSloop","MarineSloop","Beast Hunter"}
SEA.ZONES={"Lv 1","Lv 2","Lv 3","Lv 4","Lv 5","Lv 6","Lv Infinite"}
SEA.ZONE_POS={["Lv 1"]=Vector3.new(-21998,30,-682),["Lv 2"]=Vector3.new(-26780,30,-823),["Lv 3"]=Vector3.new(-31172,30,-2257),["Lv 4"]=Vector3.new(-34055,30,-2560),["Lv 5"]=Vector3.new(-38888,30,-2163),["Lv 6"]=Vector3.new(-44542,30,-1245),["Lv Infinite"]=Vector3.new(-10000000,31,37016)}
SEA.DEALER=Vector3.new(-16927.451,9.086,433.864)
SEA.MOBS={{key="terror",label="Terrorshark",names={"Terrorshark"}},{key="shark",label="Shark",names={"Shark"}},{key="piranha",label="Piranha",names={"Piranha"}},{key="crew",label="Fish Crew Member",names={"Fish Crew Member"}},{key="haunted",label="Haunted Crew Member",names={"Haunted Crew Member"}},{key="factory",label="Factory (2o mar)",names={"Core"}}}
SEA.SHIPS={FishBoat={key="fishboat",off=Vector3.new(0,-50,-25)},PirateBrigade={key="brigade",off=Vector3.new(0,-30,-10)},PirateGrandBrigade={key="brigade",off=Vector3.new(0,-50,-50)}}
SEA.KEYS={{"Melee","Z"},{"Melee","X"},{"Melee","C"},{"Sword","Z"},{"Sword","X"},{"Blox Fruit","Z"},{"Blox Fruit","X"},{"Blox Fruit","C"},{"Gun","Z"},{"Gun","X"}}
local vim pcall(function()vim=game:GetService("VirtualInputManager")end)

local function say(text) if SEA.paragraph and windowAlive()then SEA.paragraph:SetDesc(text)end end
local function location(name) local world=workspace:FindFirstChild("_WorldOrigin") local folder=world and world:FindFirstChild("Locations") return folder and folder:FindFirstChild(name) end
local function mapChild(name) local map=workspace:FindFirstChild("Map") return map and map:FindFirstChild(name) end
local function alive(model) local h=model and model:FindFirstChild("Health") return h~=nil and h:IsA("ValueBase")and h.Value>0 end
local function myBoat() local folder=workspace:FindFirstChild("Boats") for _,b in ipairs(folder and folder:GetChildren()or{})do local owner=b:FindFirstChild("Owner") if owner and tostring(owner.Value)==LP.Name then return b end end end
local function restoreBoat() for part in pairs(SEA.parts)do if part.Parent then part.CanCollide=true end end table.clear(SEA.parts) end
function SEA.active() for _,v in pairs(SEA.opt)do if v then return true end end return false end
SEA.say=say
SEA.CASTLE=Vector3.new(-5539,314,-2972)
SEA.buyTries=0
local function clear()
    state.seaGoal,state.seaLook,state.seaSail,state.target=nil,nil,false,nil
    env.AutoBonesAim=nil
    SEA.retreat,SEA.hold,SEA.fought,SEA.sitUntil=nil,nil,false,nil
end
local function resetBuy() SEA.buyTries,SEA.buyReply,SEA.lastBuy=0,nil,-math.huge end
local function running() return state.alive and state.sea and not state.raid end
local function otherSea(n) local s=HOP.sea() return s~=nil and s~=n end
function SEA.set(key,on)
    on=on and true or false
    if (SEA.opt[key]==true)==on then return end
    SEA.opt[key]=on state.sea=SEA.active() clear() resetBuy()
    if not state.sea then restoreBoat() if not(state.on or state.raid)then release()end say("parado") end
end
--[[ Raid tem prioridade: solta mira e colisao do barco sem desligar os toggles. ]]
function SEA.suspend() clear() restoreBoat() end
function SEA.stop() table.clear(SEA.opt) state.sea=false clear() restoreBoat() end

--[[ Mira: troca o Vector3 enviado pelas skills ao RemoteEvent da ferramenta enquanto houver alvo de evento. ]]
if canHook and not env.AutoBonesAimHook2 then
    local old
    --[[ So percorre .Parent: nenhuma chamada de metodo aqui dentro, para nao trocar o namecall method. ]]
    local function inCharacter(obj)
        local char=LP.Character
        if not char then return false end
        while obj do if obj==char then return true end obj=obj.Parent end
        return false
    end
    local function handler(self,...)
        local aim=env.AutoBonesAim
        if aim and getnamecallmethod()=="FireServer" and not checkcaller()and typeof(self)=="Instance" and self.Name=="RemoteEvent" and typeof((...))=="Vector3" and inCharacter(self) then
            return old(self,aim,select(2,...))
        end
        return old(self,...)
    end
    old=hookmetamethod(game,"__namecall",newcclosure and newcclosure(handler)or handler)
    env.AutoBonesAimHook2=true
end

local function useSkill(hum)
    if not vim or os.clock()-SEA.lastSkill<0.4 then return end
    if UserInputService:GetFocusedTextBox() then return end
    for _=1,#SEA.KEYS do
        SEA.skillIndex=SEA.skillIndex%#SEA.KEYS+1
        local kind,key=SEA.KEYS[SEA.skillIndex][1],SEA.KEYS[SEA.skillIndex][2]
        local preferred=kind==CATEGORIES[state.category] and state.weaponName or nil
        local tool
        for _,holder in ipairs(TTK.holders())do
            for _,t in ipairs(holder:GetChildren())do
                if not tool and t:IsA("Tool")and t.ToolTip==kind and(not preferred or t.Name==preferred)then tool=t end
            end
        end
        if tool then
            SEA.lastSkill=os.clock()
            if tool.Parent~=LP.Character then hum:EquipTool(tool) task.wait(0.25)end
            if not running()or tool.Parent~=LP.Character then return end
            local code=Enum.KeyCode[key]
            vim:SendKeyEvent(true,code,false,game) task.wait(0.05) vim:SendKeyEvent(false,code,false,game)
            return
        end
    end
end

local function nearestMob(origin,accept)
    local best,bestD=nil,3000
    for _,m in ipairs(enemies())do
        local hr=mobRoot(m)
        if hr and accept(mobName(m),hr)then
            local d=(hr.Position-origin).Magnitude
            if d<bestD then best,bestD=m,d end
        end
    end
    return best
end

local function fightMob(m,char,hum,root,label)
    local hr=mobRoot(m)
    if not hr then return end
    state.target,state.seaLook=m,hr
    --[[ a altura nunca passa do alcance do golpe em area, senao o fast attack nao acha o alvo ]]
    local height=label=="Terrorshark" and 40 or CFG.HOVER+8
    height=math.min(height,math.max(CFG.AREA_RADIUS-10,CFG.HOVER))
    state.seaGoal=hr.Position+Vector3.new(0,height,0)
    if(state.seaGoal-root.Position).Magnitude>CFG.HIT_RADIUS then say("indo: "..label) return end
    local tool=weapon(char,hum)
    if not tool then say("sem arma: "..CATEGORIES[state.category]) return end
    if fastReady()then fastAttack(root.Position) if state.extraClick then ECL.click(tool)end else ECL.click(tool)end
    ECL.fruit(tool)
    say("atacando: "..label)
end

local function fightBig(part,goal,char,hum,root,label)
    state.target,state.seaLook,state.seaGoal=nil,part,goal
    if(goal-root.Position).Magnitude>150 then say("indo: "..label) return end
    if SEA.skills and vim then
        env.AutoBonesAim=part.Position
        useSkill(hum)
        if running()then say("skills em: "..label..(canHook and "" or " (executor sem hook: a mira nao e corrigida)")) end
    else
        local tool=weapon(char,hum)
        if not tool then say("sem arma: "..CATEGORIES[state.category]) return end
        ECL.click(tool) ECL.fruit(tool)
        say((vim and "skills desligadas" or "executor sem VirtualInputManager")..", so clique: "..label)
    end
end

local function findFight(char,hum,root)
    local origin=root.Position
    for _,entry in ipairs(SEA.MOBS)do
        if SEA.opt[entry.key]then
            local m=nearestMob(origin,function(n)return table.find(entry.names,n)~=nil end)
            if m then fightMob(m,char,hum,root,entry.label) return true end
        end
    end
    if SEA.opt.castle and not otherSea(3) and(SEA.CASTLE-origin).Magnitude<=700 then
        --[[ so mobs perto do castelo, senao o personagem sai da area e fica indo e voltando ]]
        local m=nearestMob(origin,function(_,hr)return(hr.Position-SEA.CASTLE).Magnitude<=700 end)
        if m then fightMob(m,char,hum,root,"Pirate Raid: "..mobName(m)) return true end
    end

    local beasts=workspace:FindFirstChild("SeaBeasts")
    local beast,beastPart,beastD=nil,nil,3000
    for _,b in ipairs(beasts and beasts:GetChildren()or{})do
        local levi=b.Name=="Leviathan"
        local wanted
        if levi then wanted=SEA.opt.leviathan else wanted=SEA.opt.seabeast end
        if wanted and alive(b)then
            local part=(levi and b:FindFirstChild("Leviathan Segment"))or b:FindFirstChild("HumanoidRootPart")
            if part and part:IsA("BasePart")then
                local d=(part.Position-origin).Magnitude
                if d<beastD then beast,beastPart,beastD=b,part,d end
            end
        end
    end
    if beast then
        local water=mapChild("WaterBase-Plane")
        local base=water and water:IsA("BasePart")and water.Position.Y or beastPart.Position.Y
        fightBig(beastPart,Vector3.new(beastPart.Position.X,base+200,beastPart.Position.Z),char,hum,root,beast.Name)
        return true
    end

    local folder=workspace:FindFirstChild("Enemies")
    local found,engine,offset,shipD=nil,nil,nil,3000
    for _,m in ipairs(folder and folder:GetChildren()or{})do
        local ship=SEA.SHIPS[mobName(m)]
        if ship and SEA.opt[ship.key]and alive(m)then
            local e=m:FindFirstChild("Engine")
            if e and e:IsA("BasePart")then
                local d=(e.Position-origin).Magnitude
                if d<shipD then found,engine,offset,shipD=m,e,ship.off,d end
            end
        end
    end
    if found then
        fightBig(engine,(engine.CFrame*CFrame.new(offset)).Position,char,hum,root,found.Name)
        return true
    end
    return false
end

local function travel(goal,text) state.seaGoal,state.seaLook=goal,nil say(text) end

--[[ Sem alvo: depois de uma luta o personagem fica no alto em vez de cair no mar. ]]
local function idle(hum,root,text)
    if hum.SeatPart then SEA.fought,SEA.hold=false,nil
    elseif SEA.fought then SEA.hold=SEA.hold or root.Position+Vector3.new(0,60,0) end
    travel(SEA.hold,text)
end

local function positionOf(inst)
    if inst:IsA("PVInstance")then return inst:GetPivot().Position end
    local part=inst:FindFirstChildWhichIsA("BasePart",true)
    return part and part.Position or nil
end

local function every(key,seconds)
    if os.clock()-(SEA[key]or -math.huge)<seconds then return false end
    SEA[key]=os.clock()
    return true
end

--[[ Ilhas e eventos de mapa: se ja existe, vai ate la; devolve true ]]
local function findIsland(root)
    if SEA.opt.kitsune then
        local ember=workspace:FindFirstChild("EmberTemplate")
        local part=ember and ember:FindFirstChild("Part")
        if part and part:IsA("BasePart")then travel(part.Position,"coletando Azure Ember") return true end
        local loc=location("Kitsune Island")
        if loc then
            travel(loc.Position+Vector3.new(0,500,0),"Kitsune Island encontrada")
            if(state.seaGoal-root.Position).Magnitude<50 and every("lastPray",10)then
                local touch=net and net:FindFirstChild("RE/TouchKitsuneStatue") if touch then touch:FireServer()end
            end
            return true
        end
    end
    if SEA.opt.mirage then
        local island=mapChild("MysticIsland")
        local pos=island and positionOf(island)
        if pos then travel(pos+Vector3.new(0,400,0),"Mirage Island encontrada") return true end
    end
    if SEA.opt.prehistoric then
        local island=mapChild("PrehistoricIsland")
        local core=island and island:FindFirstChild("Core")
        local prompt=core and core:FindFirstChild("ActivationPrompt")
        if prompt and prompt:IsA("BasePart")then
            travel(prompt.Position,"Prehistoric Island encontrada")
            local p=prompt:FindFirstChild("ProximityPrompt",true)
            if p and fireproximityprompt and(prompt.Position-root.Position).Magnitude<=20 and every("lastPrompt",2)then fireproximityprompt(p)end
            return true
        end
        local loc=location("Prehistoric Island")
        if loc then travel(loc.Position+Vector3.new(0,200,0),"Prehistoric Island encontrada") return true end
    end
    if SEA.opt.frozen then
        local gate=mapChild("LeviathanGate")
        local pos=gate and positionOf(gate)
        if pos then
            travel(pos,"Frozen Dimension: indo ao portao")
            if commF and(pos-root.Position).Magnitude<20 and every("lastGate",5)then commF:InvokeServer("OpenLeviathanGate")end
            return true
        end
    end
    return false
end

--[[ barco proprio mais proximo ]]
local function ownBoat(origin)
    local folder=workspace:FindFirstChild("Boats")
    local best,bestD=nil,math.huge
    for _,b in ipairs(folder and folder:GetChildren()or{})do
        local owner=b:FindFirstChild("Owner")
        if owner and tostring(owner.Value)==LP.Name then
            local d=(b:GetPivot().Position-origin).Magnitude
            if d<bestD then best,bestD=b,d end
        end
    end
    return best
end

function SEA.tick()
    env.AutoBonesAim=nil
    state.pulling=false
    local char,hum,root=body()
    if not char then clear() restoreBoat() release() say("esperando o personagem") return end

    local percent=hum.Health/math.max(hum.MaxHealth,1)*100
    if SEA.retreat and(state.safeHp==0 or percent>=math.min(state.safeHp+30,95))then
        SEA.retreat=nil
    elseif not SEA.retreat and percent<state.safeHp then
        SEA.retreat=Vector3.new(root.Position.X,math.max(root.Position.Y+150,200),root.Position.Z)
    end
    state.seaSail=false
    if SEA.retreat then
        state.target=nil restoreBoat()
        travel(SEA.retreat,string.format("vida %d%%, esperando no alto",math.floor(percent)))
        return
    end

    if findFight(char,hum,root)then SEA.fought,SEA.hold=true,nil restoreBoat() return end
    state.target=nil
    if findIsland(root)then SEA.hold=nil restoreBoat() return end
    if SEA.opt.castle and not otherSea(3)then travel(SEA.CASTLE+Vector3.new(43,0,130),"esperando Pirate Raid no castelo") return end
    if SEA.opt.factory and not otherSea(2)then travel(Vector3.new(448,199,-441),"esperando o Core da Factory") return end

    if not(SEA.opt.sail or SEA.opt.kitsune or SEA.opt.mirage or SEA.opt.prehistoric or SEA.opt.frozen)then
        local text="esperando o alvo aparecer"
        if SEA.opt.castle and otherSea(3)then text="Pirate Raid do castelo so no 3o mar"
        elseif SEA.opt.factory and otherSea(2)then text="Factory so no 2o mar" end
        idle(hum,root,text)
        return
    end
    if otherSea(3)then idle(hum,root,"navegacao so no 3o mar") return end

    local boat=ownBoat(root.Position)
    if not boat then
        if SEA.buyTries>=3 then
            idle(hum,root,"barco nao apareceu apos 3 compras (resposta: "..tostring(SEA.buyReply).."). Troque o barco ou religue o toggle")
            return
        end
        travel(SEA.DEALER,"indo comprar o barco"..(SEA.buyReply~=nil and(" | resposta: "..tostring(SEA.buyReply))or""))
        if commF and(SEA.DEALER-root.Position).Magnitude<=10 and os.clock()-SEA.lastBuy>10 then
            SEA.lastBuy=os.clock() SEA.buyTries=SEA.buyTries+1
            SEA.buyReply=commF:InvokeServer("BuyBoat",SEA.boat)
        end
        return
    end
    SEA.buyTries=0

    local seat=boat:FindFirstChildWhichIsA("VehicleSeat",true)
    if not seat then idle(hum,root,"barco sem assento") return end
    if hum.SeatPart==seat then
        state.seaSail,state.seaBoat=true,boat
        state.seaGoal,state.seaLook=nil,nil
        SEA.fought,SEA.hold=false,nil
        local arrived=(SEA.ZONE_POS[SEA.zone]-root.Position).Magnitude<=5
        say((arrived and "parado na zona: " or "navegando: ")..SEA.zone)
        return
    end
    if seat.Occupant then travel(seat.Position+Vector3.new(0,20,0),"assento do barco ocupado") return end
    if(seat.Position-root.Position).Magnitude>=8 then travel(seat.Position+Vector3.new(0,2,0),"indo ate o barco") return end
    --[[ sem destino enquanto senta, senao o Heartbeat puxa o personagem de volta ]]
    travel(nil,"sentando no barco")
    if os.clock()>=(SEA.sitUntil or 0)then
        SEA.sitUntil=os.clock()+0.6
        restoreBoat() release()
        hum.PlatformStand=false hum.Sit=false
        seat:Sit(hum)
    end
end

--[[ Chamado no Heartbeat com o personagem sentado no proprio barco ]]
function SEA.sail(dt,hum,root)
    if not(state.seaSail and state.seaBoat and hum.SeatPart:IsDescendantOf(state.seaBoat))then return false end
    for _,p in ipairs(state.seaBoat:GetDescendants())do if p:IsA("BasePart")and p.CanCollide then SEA.parts[p]=true p.CanCollide=false end end
    local delta=SEA.ZONE_POS[SEA.zone]-root.Position
    local step=math.min(SEA.sailSpeed*dt,delta.Magnitude)
    if delta.Magnitude>5 then root.CFrame=root.CFrame+delta.Unit*step end
    root.AssemblyLinearVelocity=Vector3.zero
    root.AssemblyAngularVelocity=Vector3.zero
    return true
end

function SEA.ui(tab)
    SEA.paragraph=tab:Paragraph({Title="Status",Desc="parado"})
    local function toggle(title,key) tab:Toggle({Title=title,Value=SEA.opt[key]==true,Callback=function(v)SEA.set(key,v)end}) end
    toggle("Navegar (compra o barco se precisar)","sail")
    tab:Dropdown({Title="Zona",Values=SEA.ZONES,Value=SEA.zone,Callback=function(v)SEA.zone=v end})
    tab:Dropdown({Title="Barco",Values=SEA.BOATS,Value=SEA.boat,Callback=function(v)SEA.boat=v resetBuy() end})
    tab:Slider({Title="Velocidade do barco",Step=1,Value={Min=50,Max=350,Default=SEA.sailSpeed},Callback=function(v)SEA.sailSpeed=tonumber(v)end})
    for _,entry in ipairs(SEA.MOBS)do toggle("Matar "..entry.label,entry.key)end
    toggle("Atacar Fish Boat","fishboat") toggle("Atacar Pirate Brigade","brigade")
    toggle("Atacar Sea Beast","seabeast") toggle("Atacar Leviathan","leviathan")
    tab:Toggle({Title="Usar skills em barcos e feras",Value=SEA.skills,Callback=function(v)SEA.skills=v end})
    toggle("Pirate Raid do castelo (3o mar)","castle")
    toggle("Procurar Kitsune Island","kitsune") toggle("Procurar Mirage Island","mirage")
    toggle("Procurar Prehistoric Island","prehistoric") toggle("Frozen Dimension","frozen")
end
ECL.sea=SEA
end)()

--[[ Automacoes tiradas do Eclipse Hub e do bf.lua. Os remotes aparecem iguais nos dois scripts, mas NAO foram confirmados no jogo. ]]
;(function()
local X={STATS={"(nenhum)","Melee","Defense","Sword","Gun","Demon Fruit"},next={},failed=setmetatable({},{__mode="k"}),hakiTries=0}
X.BONE_COST=50 -- inferido do Eclipse Hub (ele testa "Check < 50")
X.STAT_CHUNK=100
X.WATER_HEIGHT=112 -- Eclipse Hub e bf.lua
X.GRAVE=Vector3.new(-8761,165,6161) -- posicao usada pelo Eclipse Hub (3o mar)
for key,default in pairs({autoBones=false,haki=false,storeFruit=false,water=false,statTarget="(nenhum)"})do
    if state[key]==nil then state[key]=default end
end
if not table.find(X.STATS,state.statTarget)then state.statTarget="(nenhum)" end

local ORDER,lines={"bones","haki","stats","fruit","water","grave"},{}
local function say(key,text)
    lines[key]=text
    if not(X.paragraph and windowAlive())then return end
    local out={}
    for _,k in ipairs(ORDER)do if lines[k]then table.insert(out,lines[k])end end
    local joined=table.concat(out,"\n")
    if joined~=X.shown then X.shown=joined X.paragraph:SetDesc(joined)end
end
local function ready(key,seconds)
    if os.clock()<(X.next[key]or 0)then return false end
    X.next[key]=os.clock()+seconds
    return true
end

local function bones()
    if not ready("bones",2)then return end
    local count=commF:InvokeServer("Bones","Check")
    if type(count)~="number" then X.next.bones=os.clock()+60 say("bones","Ossos: resposta inesperada: "..describe(count)) return end
    if count<X.BONE_COST then X.next.bones=os.clock()+10 say("bones",string.format("Ossos: %d (troca a partir de %d)",count,X.BONE_COST)) return end
    if not state.autoBones then return end
    local reply=commF:InvokeServer("Bones","Buy",1,1)
    local after=commF:InvokeServer("Bones","Check")
    if type(after)=="number" and after<count then
        say("bones",string.format("Ossos: %d | troca feita: %s",after,describe(reply)))
    else
        X.next.bones=os.clock()+60
        say("bones",string.format("Ossos: %d | o servidor nao trocou (%s), tento em 60s",count,describe(reply)))
    end
end

local function haki()
    local char=body()
    if not char then return end
    if char:FindFirstChild("HasBuso")then X.hakiTries=0 say("haki","Haki: ligado") return end
    if not ready("haki",3)then return end
    if X.hakiTries>=3 then
        X.hakiTries=0 X.next.haki=os.clock()+60
        say("haki","Haki: nao ativou (voce ja comprou o Buso?), tento em 60s")
        return
    end
    X.hakiTries=X.hakiTries+1
    commF:InvokeServer("Buso")
end

local function stats()
    if not ready("stats",2)then return end
    local data=LP:FindFirstChild("Data")
    local points=data and data:FindFirstChild("Points")
    if not points then say("stats","Pontos: Data.Points nao encontrado") return end
    local before=points.Value
    if before<=0 then say("stats","Pontos: nada para distribuir") return end
    local stat=state.statTarget
    if stat=="(nenhum)" then return end
    commF:InvokeServer("AddPoint",stat,math.min(before,X.STAT_CHUNK))
    task.wait(0.5)
    if points.Value>=before then
        X.next.stats=os.clock()+30
        say("stats","Pontos: "..stat.." nao gastou (status no maximo?), tento em 30s")
    else
        say("stats",string.format("Pontos: +%d em %s",before-points.Value,stat))
    end
end

local function storeFruit()
    if not ready("fruit",2)then return end
    for _,holder in ipairs(TTK.holders())do
        for _,tool in ipairs(holder:GetChildren())do
            if not state.storeFruit then return end
            if tool:IsA("Tool")and not X.failed[tool]and tool:FindFirstChild("EatRemote",true)then
                local name=tool:GetAttribute("OriginalName")
                if name then
                    local reply=commF:InvokeServer("StoreFruit",name,tool)
                    task.wait(0.5)
                    local char=LP.Character
                    if tool:IsDescendantOf(LP)or(char and tool:IsDescendantOf(char))then
                        X.failed[tool]=true
                        say("fruit","Fruta: nao guardou "..tool.Name.." ("..describe(reply)..")")
                    else
                        say("fruit","Fruta guardada: "..tool.Name)
                    end
                end
            end
        end
    end
end

local function restoreWater()
    if X.waterPart and X.waterPart.Parent then X.waterPart.Size=X.waterSize end
    X.waterPart,X.waterSize=nil,nil
end
local function water()
    if not state.water then restoreWater() return end
    local map=workspace:FindFirstChild("Map")
    local part=map and map:FindFirstChild("WaterBase-Plane")
    if not(part and part:IsA("BasePart"))then say("water","Agua: Map.WaterBase-Plane nao encontrado") return end
    if X.waterPart~=part then X.waterPart,X.waterSize=part,part.Size end
    if part.Size.Y~=X.WATER_HEIGHT then part.Size=Vector3.new(part.Size.X,X.WATER_HEIGHT,part.Size.Z)end
    say("water","Agua: solida")
end

local function gravestone(option,label)
    task.spawn(function()
        if not commF then say("grave","Lapide: CommF_ nao encontrado") return end
        local _,_,root=body()
        local dist=root and math.floor((root.Position-X.GRAVE).Magnitude)or "?"
        local ok,res=pcall(function()return commF:InvokeServer("gravestoneEvent",option)end)
        say("grave",string.format("%s: %s | voce esta a %s studs da lapide",label,ok and describe(res)or("ERRO: "..tostring(res)),tostring(dist)))
    end)
end

local function run(key,fn)
    local ok,err=pcall(fn)
    if not ok then X.next[key]=os.clock()+10 say(key,key..": ERRO: "..tostring(err))end
end
function X.step()
    run("water",water)
    if not commF then say("bones","CommF_ nao encontrado") return end
    if state.haki then run("haki",haki)end
    if state.autoBones then run("bones",bones)end
    if state.statTarget~="(nenhum)" then run("stats",stats)end
    if state.storeFruit then run("fruit",storeFruit)end
end

function X.ui(tab)
    X.shown=nil
    X.paragraph=tab:Paragraph({Title="Status",Desc="-"})
    local function toggle(title,key)
        tab:Toggle({Title=title,Value=state[key]==true,Callback=function(v)state[key]=v and true or false X.next={} end})
    end
    toggle("Trocar ossos (Random Surprise, gasta ossos)","autoBones")
    toggle("Ligar Haki (Buso) sozinho","haki")
    toggle("Guardar frutas no estoque","storeFruit")
    toggle("Andar sobre a agua","water")
    tab:Dropdown({Title="Distribuir pontos (gasta pontos)",Values=X.STATS,Value=state.statTarget,Callback=function(v)state.statTarget=v X.next={} end})
    tab:Button({Title="Rezar na lapide",Callback=function()gravestone(2,"Rezar")end})
    tab:Button({Title="Tentar a sorte na lapide",Callback=function()gravestone(1,"Sorte")end})
end

--[[ stop() chama Disconnect em todas as entradas de connections: devolve a agua na hora ]]
table.insert(connections,{Disconnect=restoreWater})
task.spawn(function()
    while state.alive do
        X.step()
        task.wait(1)
    end
end)
ECL.extra=X
end)()

--[[ KAKAH: recursos avancados extras. Remotes e argumentos NAO testados na sua build. ]]
;(function()
local KK={lines={},next={},tags={player="KKPlayerEsp",fruit="KKFruitEsp"},pingHigh=0,lastHop=-math.huge,hopping=false,armed={},lastText=nil}
ECL.kk=KK
state.hopNearDist=state.hopNearDist or 500
state.hopPingMax=state.hopPingMax or 1500
local vim pcall(function()vim=game:GetService("VirtualInputManager")end)
local Stats=game:GetService("Stats")
local ReplicatedStorage=game:GetService("ReplicatedStorage")

local function due(key,seconds)
    local now=os.clock()
    if now<(KK.next[key] or 0)then return false end
    KK.next[key]=now+seconds
    return true
end

local function say(key,text)
    KK.lines[key]=text
    if not(KK.paragraph and windowAlive())then return end
    local keys,out={},{}
    for k in pairs(KK.lines)do table.insert(keys,k)end
    table.sort(keys)
    for _,k in ipairs(keys)do table.insert(out,KK.lines[k])end
    local full=table.concat(out,"\n")
    if full~=KK.lastText then KK.lastText=full KK.paragraph:SetDesc(full)end
end

--[[ botao perigoso: precisa de dois cliques em ate 5s ]]
local function confirm(key,label,fn)
    local now=os.clock()
    if KK.armed[key] and now-KK.armed[key]<=5 then
        KK.armed[key]=nil
        fn()
    else
        KK.armed[key]=now
        say("shop",label..": clique de novo em 5s para confirmar")
    end
end

local function invoke(label,...)
    if not commF then say("shop",label..": CommF_ nao encontrado") return nil end
    local args=table.pack(...)
    local ok,res=pcall(function()return commF:InvokeServer(table.unpack(args,1,args.n))end)
    say("shop",label..": "..(ok and describe(res)or("ERRO: "..tostring(res))))
    return ok and res or nil
end

function KK.ping()
    local ok,v=pcall(function()return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()end)
    if ok and type(v)=="number" then return v end
end

--[[ Hop: usa a lista de servidores do HOP existente; lembra de religar o farm depois do teleporte ]]
function KK.hop(reason)
    if HOP.on or KK.hopping or os.clock()-KK.lastHop<20 then return end
    KK.hopping,KK.lastHop=true,os.clock()
    task.spawn(function()
        local ok,err=pcall(function()
            say("hop","Hop ("..reason.."): buscando servidor...")
            local list,e=HOP.candidates()
            if #list==0 then say("hop","Hop ("..reason.."): sem candidatos ("..tostring(e or "lista vazia")..")") return end
            local pick=list[math.random(1,#list)]
            HOP.mark(pick.id)
            HOP.hops=HOP.hops+1
            HOP.save()
            state.resumeFarm=state.on
            pcall(saveConfig)
            HOP.queue()
            say("hop","Hop ("..reason.."): indo para "..string.sub(pick.id,1,8))
            HOP.tp:TeleportToPlaceInstance(game.PlaceId,pick.id,LP)
        end)
        if not ok then say("hop","Hop ERRO: "..tostring(err))end
        KK.hopping=false
    end)
end

function KK.checkHop()
    local _,_,me=body()
    if state.hopNear and me then
        for _,p in ipairs(Players:GetPlayers())do
            if p~=LP then
                local hr=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
                if hr then
                    local d=(hr.Position-me.Position).Magnitude
                    if d<state.hopNearDist then KK.hop(string.format("%s a %d studs",p.Name,math.floor(d))) break end
                end
            end
        end
    end
    if state.hopPing then
        local ping=KK.ping()
        KK.pingHigh=(ping and ping>=state.hopPingMax)and KK.pingHigh+1 or 0
        if KK.pingHigh>=3 then KK.pingHigh=0 KK.hop("ping "..math.floor(ping))end
    else
        KK.pingHigh=0
    end
end

--[[ ESP ]]
local function makeTag(parent,name)
    local gui=Instance.new("BillboardGui")
    gui.Name,gui.AlwaysOnTop,gui.Size,gui.StudsOffset,gui.LightInfluence=name,true,UDim2.fromOffset(200,50),Vector3.new(0,2.5,0),1
    local label=Instance.new("TextLabel")
    label.BackgroundTransparency,label.Size,label.Font,label.TextColor3,label.TextSize,label.TextStrokeTransparency=1,UDim2.fromScale(1,1),Enum.Font.Nunito,Color3.new(1,1,1),15,0
    label.Parent=gui
    gui.Parent=parent
    return label
end
local function tagLabel(parent,name)
    local gui=parent:FindFirstChild(name)
    if gui then return gui:FindFirstChildOfClass("TextLabel")end
    return makeTag(parent,name)
end

function KK.espPlayers()
    local _,_,me=body()
    for _,p in ipairs(Players:GetPlayers())do
        if p~=LP then
            local c=p.Character
            local hr=c and c:FindFirstChild("HumanoidRootPart")
            local hu=c and c:FindFirstChildOfClass("Humanoid")
            if hr and hu then
                local label=tagLabel(hr,KK.tags.player)
                if label then
                    local dist=me and math.floor((me.Position-hr.Position).Magnitude)or 0
                    label.Text=string.format("%s\n[%d studs] [%d/%d] [%s]",p.Name,dist,math.floor(hu.Health),math.floor(hu.MaxHealth),tostring(p.Team))
                    label.TextStrokeColor3=(p.Team==LP.Team)and Color3.fromRGB(0,181,30)or Color3.fromRGB(117,8,0)
                end
            end
        end
    end
end
function KK.espFruits()
    local _,_,me=body()
    for _,v in ipairs(workspace:GetChildren())do
        if not v:IsA("Folder")and(string.find(v.Name,"Fruit",1,true)or string.find(v.Name,"Spawner",1,true))then
            local handle=v:FindFirstChild("Handle")
            if handle and handle:IsA("BasePart")then
                local label=tagLabel(handle,KK.tags.fruit)
                if label then
                    local dist=me and math.floor((me.Position-handle.Position).Magnitude)or 0
                    label.Text=string.format("%s\n[%d studs]",v.Name,dist)
                end
            end
        end
    end
end
function KK.espClear(kind)
    local name=KK.tags[kind]
    if kind=="player" then
        for _,p in ipairs(Players:GetPlayers())do
            local hr=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
            local tag=hr and hr:FindFirstChild(name)
            if tag then tag:Destroy()end
        end
    else
        for _,v in ipairs(workspace:GetChildren())do
            local handle=not v:IsA("Folder")and v:FindFirstChild("Handle")
            local tag=handle and handle:FindFirstChild(name)
            if tag then tag:Destroy()end
        end
    end
end
table.insert(connections,{Disconnect=function()KK.espClear("player")KK.espClear("fruit")end})

--[[ Auto Active Race (tecla Y quando a barra enche) ]]
function KK.activeRace()
    local c=LP.Character
    local energy=c and c:FindFirstChild("RaceEnergy")
    local transformed=c and c:FindFirstChild("RaceTransformed")
    if not(energy and transformed and vim)then return end
    if energy.Value>=1 and not transformed.Value and not UserInputService:GetFocusedTextBox()then
        vim:SendKeyEvent(true,Enum.KeyCode.Y,false,game)
        task.wait()
        vim:SendKeyEvent(false,Enum.KeyCode.Y,false,game)
    end
end

--[[ Mods Character: VisionRadius, cooldown do Soru, Skyjump e Dodge. Indices de upvalue (9 e 0.4) vem do KAKAH. ]]
function KK.mods()
    local c=LP.Character
    local mark=c and c:FindFirstChild("KKMod")
    if not state.modsChar then
        if mark then mark:Destroy()end
        return
    end
    if not c then return end
    pcall(function()LP.VisionRadius.Value=math.huge end)
    if mark or KK.modsBusy then return end
    local gu,su=getupvalues or debug.getupvalues,setupvalue or debug.setupvalue
    if not(getgc and getfenv and gu and su)then say("mods","Mods: executor sem getgc/getfenv/getupvalues/setupvalue") return end
    KK.modsBusy=true
    local flag=Instance.new("IntValue")
    flag.Name,flag.Parent="KKMod",c
    local soru,sky,dodge=c:FindFirstChild("Soru"),c:FindFirstChild("Skyjump"),c:FindFirstChild("Dodge")
    local count={soru=0,sky=0,dodge=0}
    local function live()return state.alive and state.modsChar and flag.Parent==c end
    local function loop(fn,idx,value,wait)
        task.spawn(function()
            while live()do
                local v=type(value)=="function" and value() or value
                pcall(su,fn,idx,v)
                task.wait(wait)
            end
        end)
    end
    local ok,err=pcall(function()
        for n,fn in ipairs(getgc())do
            if n%2000==0 then task.wait()end
            if type(fn)=="function" then
                local okS,scr=pcall(function()return getfenv(fn).script end)
                if okS and scr then
                    local okU,ups=pcall(gu,fn)
                    if okU and type(ups)=="table" then
                        if soru and scr==soru then
                            for idx,val in pairs(ups)do
                                if type(val)=="table" then
                                    for key in pairs(val)do
                                        if type(key)=="string" and string.find(key,"LastUse",1,true)then
                                            count.soru+=1
                                            loop(fn,idx,function()return{LastAfter=0,LastUse=tick()-15}end,0)
                                            break
                                        end
                                    end
                                end
                            end
                        elseif sky and scr==sky then
                            for idx in pairs(ups)do
                                if tostring(idx)=="9" then count.sky+=1 loop(fn,idx,0,0.1)end
                            end
                        elseif dodge and scr==dodge and tostring(ups[1])==LP.Name then
                            for idx,val in pairs(ups)do
                                if tostring(val)=="0.4" then count.dodge+=1 loop(fn,idx,0,0)end
                            end
                        end
                    end
                end
            end
        end
    end)
    KK.modsBusy=false
    local total=count.soru+count.sky+count.dodge
    local text=ok and string.format("Mods: soru %d, skyjump %d, dodge %d patches%s",count.soru,count.sky,count.dodge,total==0 and " (nenhum upvalue bateu; indices podem diferir nesta build)" or "")or("Mods ERRO: "..tostring(err))
    say("mods",text)
    TTK.notify(text,"Mods Character")
end

--[[ Elite Hunter (Sea 3): quest pelo remote EliteHunter; mira o Elite no mundo, ou voa ate o modelo pendente ]]
KK.ELITES={"Deandre","Urban","Diablo"}
function KK.questText()
    local node=LP:FindFirstChild("PlayerGui")
    for _,name in ipairs({"Main","Quest"})do node=node and node:FindFirstChild(name)end
    if not(node and node.Visible)then return nil end
    for _,name in ipairs({"Container","QuestTitle","Title"})do node=node and node:FindFirstChild(name)end
    return node and node:IsA("TextLabel")and node.Text or nil
end
function KK.findElite()
    local folder=workspace:FindFirstChild("Enemies")
    for _,m in ipairs(folder and folder:GetChildren()or{})do
        if table.find(KK.ELITES,mobName(m))and mobRoot(m)then return m,"mundo"end
    end
    for _,m in ipairs(ReplicatedStorage:GetChildren())do
        if table.find(KK.ELITES,mobName(m))then
            local hu,hr=m:FindFirstChildOfClass("Humanoid"),m:FindFirstChild("HumanoidRootPart")
            if hu and hr and hu.Health>0 then return m,"pendente"end
        end
    end
end
--[[ chamado por tick() antes da missao do farm; true = pular a missao de bones neste ciclo ]]
function KK.elite(char,hum,root)
    if not state.elite then return false end
    local m,where=KK.findElite()
    if not m then
        say("elite","Elite: nenhum no servidor")
        if state.eliteHop and due("elitehop",1)then KK.hop("sem Elite")end
        return false
    end
    local base=mobName(m)
    local title=KK.questText()
    if not(title and string.find(title,base,1,true))then
        if commF and due("elitequest",5)then
            pcall(function()commF:InvokeServer("AbandonQuest")end)
            local ok,res=pcall(function()return commF:InvokeServer("EliteHunter")end)
            say("elite","Elite "..base..": pediu quest -> "..(ok and describe(res)or tostring(res)))
        end
    end
    if where=="mundo" then
        state.target,state.travel=m,nil
        say("elite","Elite: atacando "..base)
    else
        state.target=nil
        state.travel=m.HumanoidRootPart.Position+Vector3.new(0,50,0)
        say("elite","Elite: "..base.." ainda nao nasceu, indo ao ponto")
    end
    return true
end

--[[ Auto Buy Gear / Auto Random Fruit ]]
function KK.shopTick()
    local sea=HOP.sea()
    if state.autoGear and(sea==nil or sea==3)and due("gear",5)then
        local ok,res=pcall(function()return commF and commF:InvokeServer("UpgradeRace","Buy")end)
        say("gear","Gear: "..(ok and describe(res)or tostring(res)))
    end
    if state.randomFruit and due("fruit",3)then
        local ok,res=pcall(function()return commF and commF:InvokeServer("Cousin","Buy")end)
        say("rfruit","Fruta aleatoria: "..(ok and describe(res)or tostring(res)))
    end
end

function KK.info()
    local elite,where=KK.findElite()
    local ping=KK.ping()
    local text=string.format("Jogadores: %d/%d | Ping: %s | Elite: %s | %s",#Players:GetPlayers(),Players.MaxPlayers,ping and(math.floor(ping).." ms")or"?",elite and(mobName(elite).." ("..where..")")or"nenhum",HOP.seaText())
    if KK.infoParagraph and windowAlive()then KK.infoParagraph:SetDesc(text)end
end

function KK.step()
    KK.checkHop()
    if state.espPlayer then KK.espPlayers()KK.drewPlayer=true elseif KK.drewPlayer then KK.espClear("player")KK.drewPlayer=false end
    if state.espFruit then KK.espFruits()KK.drewFruit=true elseif KK.drewFruit then KK.espClear("fruit")KK.drewFruit=false end
    if state.autoRace then KK.activeRace()end
    if state.modsChar or LP.Character and LP.Character:FindFirstChild("KKMod")then KK.mods()end
    KK.shopTick()
    if due("info",2)then KK.info()end
end

function KK.ui(tab)
    KK.paragraph=tab:Paragraph({Title="Status",Desc="-"})
    KK.lastText=nil
    KK.infoParagraph=tab:Paragraph({Title="Servidor",Desc="-"})
    local function toggle(title,key)
        tab:Toggle({Title=title,Value=state[key]==true,Callback=function(v)state[key]=v and true or false end})
    end
    local function slider(title,key,min,max)
        tab:Slider({Title=title,Step=1,Value={Min=min,Max=max,Default=state[key]},Callback=function(v)state[key]=tonumber(v)or state[key]end})
    end
    state.clicks=state.clicks or 3
    slider("Cliques por ciclo (aumente se falhar)","clicks",1,8)
    slider("Fugir com vida abaixo de % (0 = nunca)","safeHp",0,80)
    tab:Toggle({Title="Trocar ossos (Random Surprise, gasta ossos)",Value=state.autoBones==true,Callback=function(v)state.autoBones=v and true or false if ECL.extra then ECL.extra.next={}end end})
    tab:Toggle({Title="Guardar frutas no estoque",Value=state.storeFruit==true,Callback=function(v)state.storeFruit=v and true or false if ECL.extra then ECL.extra.next={}end end})
    toggle("Hop se jogador chegar perto","hopNear")
    slider("Distancia do Hop (studs)","hopNearDist",1,1500)
    toggle("Hop se o ping passar do limite","hopPing")
    slider("Ping limite (ms)","hopPingMax",200,15000)
    toggle("Elite Hunter (quest + Elite quando aparecer)","elite")
    toggle("Hop quando nao houver Elite","eliteHop")
    toggle("Auto ativar Raca V4 (tecla Y)","autoRace")
    toggle("Mods Character (Soru, Skyjump, Dodge, visao)","modsChar")
    toggle("ESP Jogadores","espPlayer")
    toggle("ESP Frutas","espFruit")
    toggle("Auto Buy Gear (UpgradeRace; gasta recursos)","autoGear")
    toggle("Auto Random Fruit (Cousin; gasta Beli)","randomFruit")
    tab:Button({Title="Ir para o Mar 1 (2 cliques)",Callback=function()confirm("sea1","Mar 1",function()invoke("Mar 1","TravelMain")end)end})
    tab:Button({Title="Ir para o Mar 2 (2 cliques)",Callback=function()confirm("sea2","Mar 2",function()invoke("Mar 2","TravelDressrosa")end)end})
    tab:Button({Title="Ir para o Mar 3 (2 cliques)",Callback=function()confirm("sea3","Mar 3",function()invoke("Mar 3","TravelZou")end)end})
    tab:Button({Title="Comprar raca Ghoul (2 cliques)",Callback=function()confirm("ghoul","Ghoul",function()
        invoke("Ghoul BuyCheck","Ectoplasm","BuyCheck",4)
        invoke("Ghoul Change","Ectoplasm","Change",4)
    end)end})
    tab:Button({Title="Comprar raca Cyborg (2500 frag, 2 cliques)",Callback=function()confirm("cyborg","Cyborg",function()invoke("Cyborg","CyborgTrainer","Buy")end)end})
    tab:Button({Title="Reroll de raca (1500 frag, 2 cliques)",Callback=function()confirm("reroll","Reroll",function()invoke("Reroll","BlackbeardReward","Reroll","2")end)end})
    tab:Button({Title="Resetar stats (2500 frag, 2 cliques)",Callback=function()confirm("refund","Reset stats",function()invoke("Reset stats","BlackbeardReward","Refund","2")end)end})
end

task.spawn(function()
    while state.alive do
        local ok,err=pcall(KK.step)
        if not ok then say("err","Avancado ERRO: "..tostring(err))else KK.lines.err=nil end
        task.wait(0.5)
    end
end)

--[[ religa o farm depois de um Hop disparado por Hop Near / Hop Ping / Elite ]]
task.spawn(function()
    if not state.resumeFarm then return end
    local waited=0
    while state.alive and(not HOP.farmToggle or not LP.Character)and waited<60 do task.wait(1)waited+=1 end
    if not state.alive then return end
    task.wait(HOP.settle)
    state.resumeFarm=false
    pcall(saveConfig)
    state.on=true
    if HOP.farmToggle then pcall(function()HOP.farmToggle:Set(true)end)end
end)
end)()

local SPY={skip={["RE/RegisterAttack"]=true,["RE/RegisterHit"]=true}}
env.AutoBonesLog=env.AutoBonesLog or {}
function SPY.arg(v)
    if typeof(v)=="Instance" then local ok,n=pcall(v.GetFullName,v) return ok and n or tostring(v) end
    if type(v)=="table" then return describe(v) end
    return tostring(v)
end
if canHook and not env.AutoBonesSpyHook then
    local old
    local function handler(self,...)
        local method=getnamecallmethod()
        if env.AutoBonesSpyOn and(method=="FireServer" or method=="InvokeServer")and not checkcaller()and typeof(self)=="Instance" and not SPY.skip[self.Name] then
            local pack=table.pack(...)
            local parts={}
            for i=1,math.min(pack.n,6)do parts[i]=SPY.arg(pack[i])end
            local log=env.AutoBonesLog
            table.insert(log,string.format("%s %s %s(%s)",os.date("%X"),method,self.Name,table.concat(parts,", ")))
            while #log>300 do table.remove(log,1)end
            if setnamecallmethod then setnamecallmethod(method)end
        end
        return old(self,...)
    end
    old=hookmetamethod(game,"__namecall",newcclosure and newcclosure(handler)or handler)
    env.AutoBonesSpyHook=true
end
local openWindow local function buildWindow() local chunk,perr=loadstring(game:HttpGet(WINDUI_URL)) assert(chunk,"WindUI: "..tostring(perr)) local WindUI=chunk() assert(type(WindUI)=="table","WindUI invalido") TTK.ui=WindUI window=WindUI:CreateWindow({ Title="Auto Bones",Author="v32",Folder="AutoBones",Theme="Dark", Size=UDim2.fromOffset(540,340),MinSize=Vector2.new(440,280),SideBarWidth=135,
ToggleKey=Enum.KeyCode.RightControl, OpenButton={Enabled=false}, }) assert(window,"WindUI não criou a janela") window:SetUIScale(0.75) lastStatus=nil local function newTab(title,icon) return window:Tab({Title=title,Icon=icon}) end local function paragraph(tab,title,desc) return tab:Paragraph({Title=title,Desc=desc}) end local function button(tab,title,callback) return tab:Button({Title=title,Callback=callback}) end local function toggle(tab,title,value,callback) return tab:Toggle({Title=title,Value=value and true or false,Callback=callback}) end local function slider(tab,title,value,min,max,callback) return tab:Slider({Title=title,Step=1,Value={Min=min,Max=max,Default=value}, Callback=function(v)callback(tonumber(v))end})
end local farm=newTab("Farm","swords") statusParagraph=paragraph(farm,"Status","parado") HOP.farmToggle=toggle(farm,"Auto Bones",state.on,function(v) state.on=v if not v then state.target,state.travel,state.lastSpot,state.note,state.retreat=nil,nil,nil,nil,nil release() status("parado") end end) toggle(farm,"Fast Attack",state.fast,function(v)state.fast=v end) farm:Dropdown({Title="Modo de ataque",Values=ECL.MODES,Value=state.attackMode,Callback=function(v)state.attackMode=v watch.mob=nil end}) toggle(farm,"Auto Missão",state.mission,function(v)state.mission=v end) toggle(farm,"Auto Bring",state.bring,function(v) state.bring=v if not v then unfreezeMobs()end end) slider(farm,"Máx. mobs puxados",state.bringMax,1,10,function(v)state.bringMax=v end) farm:Dropdown({Title="Arma",Values=CATEGORIES,Value=CATEGORIES[state.category], Callback=function(v)local nova=table.find(CATEGORIES,v) if nova and nova~=state.category then state.category=nova state.weaponName=nil end end}) local swordDrop=farm:Dropdown({Title="Arma específica (maestria)",Values=TTK.swordNames(),Value=state.weaponName or "(qualquer)", Callback=function(v)state.weaponName=(v~="(qualquer)")and v or nil end}) button(farm,"Atualizar lista de armas",function()swordDrop:Refresh(TTK.swordNames())end) local options=mobOptions() local mobDrop=farm:Dropdown({Title="Mobs",Values=options,Value=(selectedMobs()),Multi=true,AllowNone=true, Callback=function(v) applySelection(v) state.target=nil end}) button(farm,"Atualizar lista de mobs",function()mobDrop:Refresh(mobOptions())end) TTK.paragraph=paragraph(farm,"Auto TTK",TTK.report()) toggle(farm,"Auto TTK (compra bloqueada ate haver dados)",TTK.on,function(v)TTK.on=v
TTK.lastDraw=-math.huge end) button(farm,"Atualizar checklist TTK",function()TTK.set(TTK.report())end) TTK.invParagraph=paragraph(farm,"Itens e maestrias","-") button(farm,"Ver itens e maestrias (notificação)",function()TTK.show()end) task.delay(5,function()if state.alive and windowAlive()then pcall(TTK.show)end end) sessionParagraph=paragraph(farm,"Sessão","-") button(farm,"Zerar contador",function()session.kills,session.seconds=0,0 end) button(farm,"Salvar ponto de espera",function() local _,_,root=body() if root then state.spot=root.Position status("ponto salvo") end end) local extra=newTab("Extras","package") rollParagraph=paragraph(extra,"Rolagem","-") button(extra,"Rolar agora",doRoll)
toggle(extra,"Auto Roll",rollAuto,function(v)rollAuto=v end) slider(extra,"Intervalo (min)",rollMinutes,1,120,function(v)rollMinutes=v end) seaParagraph=paragraph(extra,"Barco","-") button(extra,"Comprar Lantern",buyBoat) local dealerParagraph=paragraph(extra,"Legendary Sword Dealer","Fique perto do NPC. A chamada vem de script de terceiros (nao confirmada no seu jogo) e pode COMPRAR de verdade (wiki: $2.000.000). Numeracao 1/2/3 = Shisui/Wando/Saddi e suposicao.") local function dealer(n) task.spawn(function() if not commF then dealerParagraph:SetDesc("CommF_ nao encontrado") return end local before=beli() local ok,res=pcall(function()return commF:InvokeServer("LegendarySwordDealer",tostring(n))end)
dealerParagraph:SetDesc(string.format("espada %d | %s | resposta: %s | Beli: %s -> %s",n,ok and "ok" or "ERRO",describe(ok and res or tostring(res)),tostring(before),tostring(beli()))) end) end button(extra,"Tentar espada 1 (Shisui?)",function()dealer(1)end) button(extra,"Tentar espada 2 (Wando?)",function()dealer(2)end) button(extra,"Tentar espada 3 (Saddi?)",function()dealer(3)end) local raidTab=newTab("Raid","flame") raidParagraph=paragraph(raidTab,"Raid","parado") toggle(raidTab,"Auto Raid (pausa o Auto Bones)",state.raid,setRaid) raidTab:Dropdown({Title="Chip",Values=ECL.chips(),Value=state.chip,Callback=function(v)state.chip,state.lastStart=v,-math.huge end}) toggle(raidTab,"Comprar chip selecionado",state.raidBuy,function(v)state.raidBuy,state.bought,state.lastStart=v,false,-math.huge end) toggle(raidTab,"Iniciar raid",state.raidStart,function(v)state.raidStart,state.lastStart=v,-math.huge
end) toggle(raidTab,"Kill Aura (so na raid; experimental)",state.killAura,function(v)state.killAura=v end) button(raidTab,"Despertar fruta (gasta fragmentos)",function() task.spawn(function() if not commF then raidStatus("CommF_ nao encontrado")return end local ok,res=pcall(function() commF:InvokeServer("Awakener","Check") return commF:InvokeServer("Awakener","Awaken") end) raidStatus("despertar: "..(ok and describe(res)or "ERRO: "..tostring(res))) end) end) button(raidTab,"Diagnóstico da raid",function() local ok,message=pcall(diagnose) raidStatus(ok and message or "ERRO: "..tostring(message)) end) local hopTab=newTab("Hop","globe") HOP.paragraph=paragraph(hopTab,"Hop",HOP.on and "retomando..." or "parado") HOP.toggle=toggle(hopTab,"Auto Hop (trocar de servidor até achar)",HOP.on,function(v)HOP.setOn(v)end) toggle(hopTab,"Ligar Auto Bones ao achar",HOP.startFarm,function(v)HOP.startFarm=v HOP.save()end) do local NONE="(nenhum - usar nome manual)" local values={NONE} for _,l in ipairs(HOP.bossLabels())do table.insert(values,l)end paragraph(hopTab,"Mar",HOP.seaText()) local okBoss,errBoss=pcall(function() hopTab:Dropdown({Title="Boss alvo",Values=values,Value=HOP.bossOption()or
NONE, Callback=function(v) local b=HOP.bossByLabel(v) HOP.boss=b and b.label or "" HOP.save() HOP.status(b and ("alvo: "..b.label) or "boss removido; usando nome manual") end}) end) if not okBoss then warn("[AutoBones] menu de boss falhou: "..tostring(errBoss))end end hopTab:Dropdown({Title="Tipo de alvo",Values={"Mob em Enemies","Qualquer objeto"},Value=HOP.kind=="enemy" and "Mob em Enemies" or "Qualquer objeto", Callback=function(v)HOP.kind=(v=="Mob em Enemies")and "enemy" or "workspace" HOP.save()end}) local okInput,errInput=pcall(function() hopTab:Input({Title="Nome do alvo",Value=HOP.target or "",Placeholder="nome ou parte do nome", Callback=function(v)HOP.target=tostring(v or "")HOP.save()end})
end) if not okInput then warn("[AutoBones] campo de texto indisponível nesta versão do WindUI: "..tostring(errInput))end button(hopTab,"Checar este servidor agora",function()task.spawn(HOP.checkNow)end) button(hopTab,"Esquecer servidores visitados",HOP.clearVisited) slider(hopTab,"Espera ao entrar (s)",HOP.settle,3,30,function(v)HOP.settle=v HOP.save()end) local utilTab=newTab("Utils","wrench") local jobP=paragraph(utilTab,"Servidor","Job Id: "..game.JobId.."\nJogadores: "..#Players:GetPlayers()) button(utilTab,"Copiar Job Id",function() if setclipboard and pcall(setclipboard,game.JobId)then jobP:SetDesc("copiado: "..game.JobId)else jobP:SetDesc("executor sem setclipboard: "..game.JobId)end end)
local joinId="" pcall(function()utilTab:Input({Title="Job Id para entrar",Value="",Placeholder="cole o Job Id",Callback=function(v)joinId=tostring(v or "")end})end) button(utilTab,"Entrar no Job Id",function() local id=string.match(joinId,"^%s*(.-)%s*$") if id=="" then jobP:SetDesc("cole um Job Id primeiro")return end local ok,e=pcall(function()HOP.tp:TeleportToPlaceInstance(game.PlaceId,id,LP)end) if not ok then jobP:SetDesc("ERRO: "..tostring(e))end end) button(utilTab,"Reentrar neste servidor",function() local ok,e=pcall(function()HOP.tp:TeleportToPlaceInstance(game.PlaceId,game.JobId,LP)end) if not ok then jobP:SetDesc("ERRO: "..tostring(e))end end) button(utilTab,"Hop para servidor mais vazio",function()task.spawn(HOP.hopLowest)end)
toggle(utilTab,"Aviso de fruta no mapa (nome suposto)",UTIL.fruit,function(v)UTIL.fruit=v end) toggle(utilTab,"Pegar fruta sozinho (so com o farm parado; nome suposto)",UTIL.pickup,function(v)UTIL.pickup=v end) toggle(utilTab,"Capturar remotes do jogo (diagnostico)",env.AutoBonesSpyOn==true,function(v)env.AutoBonesSpyOn=v end) button(utilTab,"Copiar log de remotes",function() local text=table.concat(env.AutoBonesLog,"\n") if setclipboard and #text>0 and pcall(setclipboard,text)then jobP:SetDesc("log copiado: "..#env.AutoBonesLog.." chamadas")else jobP:SetDesc(#env.AutoBonesLog.." chamadas no log (vazio ou executor sem setclipboard)")end end) button(utilTab,"Limpar log de remotes",function() table.clear(env.AutoBonesLog) jobP:SetDesc("log limpo")end) toggle(utilTab,"Remover neblina",UTIL.fog,function(v)UTIL.fog=v end) toggle(utilTab,"Sempre dia",UTIL.day,function(v)UTIL.day=v end) toggle(utilTab,"Auto Rejoin ao cair (erro de conexao)",UTIL.rejoin,function(v)UTIL.setRejoin(v)end) button(utilTab,"Desbloquear FPS (1000)",function() if setfpscap then pcall(setfpscap,1000)jobP:SetDesc("FPS liberado para 1000")else jobP:SetDesc("executor sem setfpscap")end end) local config=newTab("Config","settings") slider(config,"Velocidade do voo",CFG.SPEED,50,350,function(v)CFG.SPEED=v end) slider(config,"Altura sobre o mob",CFG.HOVER,3,20,function(v)CFG.HOVER=v
end) slider(config,"Alcance de busca",CFG.RANGE,500,10000,function(v)CFG.RANGE=v end) slider(config,"Raio do Bring",CFG.BRING_RADIUS,20,300,function(v)CFG.BRING_RADIUS=v end) slider(config,"Alcance do golpe em área",CFG.AREA_RADIUS,20,150,function(v)CFG.AREA_RADIUS=v end) slider(config,"Máx. mobs por golpe",CFG.MAX_HITS,1,30,function(v)CFG.MAX_HITS=v end) slider(config,"Intervalo do ataque rápido (ms)",math.floor(CFG.FAST_DELAY*1000+0.5),50,300,function(v)CFG.FAST_DELAY=v/1000 end) slider(config,"Distância para atacar",CFG.REACH,5,30,function(v)CFG.REACH=v end) toggle(config,"Golpe em lista (desligue se não der dano)",CFG.HIT_LIST,function(v)CFG.HIT_LIST=v end) toggle(config,"Usar token fixo da captura (só se o hook não capturar)",CFG.USE_CAPTURED_TOKEN,function(v)CFG.USE_CAPTURED_TOKEN=v
end) slider(config,"Fugir com vida abaixo de % (0 = nunca)",state.safeHp,0,80,function(v)state.safeHp=v end) toggle(config,"Anti-AFK",state.antiAfk,function(v)state.antiAfk=v end) toggle(config,"Modo FPS (sem efeitos)",state.fpsBoost,setFpsBoost) local configParagraph=paragraph(config,"Configuração","-") button(config,"Salvar configuração",function() local ok,err=saveConfig() configParagraph:SetDesc(ok and "salva" or "ERRO: "..tostring(err)) end) button(config,"Reentrar no jogo",function() local ok,err=pcall(function()game:GetService("TeleportService"):Teleport(game.PlaceId,LP)end) if not ok then configParagraph:SetDesc("ERRO: "..tostring(err))end end) ECL.sea.ui(newTab("Eventos","anchor")) ECL.extra.ui(newTab("Auto","zap")) if ECL.kk then ECL.kk.ui(newTab("Avançado","star"))end toggle(config,"Clique extra junto do Fast Attack",state.extraClick,function(v)state.extraClick=v end) config:Dropdown({Title="Modo de clique",Values=ECL.CLICKS,Value=state.clickMode,Callback=function(v)state.clickMode=v end}) farm:Select() end local building=false openWindow=function()
if building then return true end building=true local ok,err=pcall(buildWindow) building=false if not ok then if window then pcall(function()window:Destroy()end)end window,statusParagraph,rollParagraph,seaParagraph,sessionParagraph,raidParagraph=nil,nil,nil,nil,nil,nil elseif not state.alive then pcall(function()window:Destroy()end) end return ok,err end do local gui=Instance.new("ScreenGui") gui.Name,gui.ResetOnSpawn,gui.DisplayOrder="AutoBonesButton",false,999 gui.Parent=gethui and gethui()or LP:WaitForChild("PlayerGui") local b=Instance.new("TextButton") b.Size,b.Position=UDim2.fromOffset(60,36),UDim2.new(0,10,0.35,0) b.Text="Menu" b.Parent=gui b.Activated:Connect(function() if windowAlive()then
window:Toggle() else local ok,err=openWindow() b.Text=ok and "Menu" or "ERRO" if not ok then warn(err)end end end) openButton=gui end local ok,err=openWindow() if not ok then openButton:FindFirstChildOfClass("TextButton").Text="ERRO" warn("[AutoBones] menu: " .. tostring(err)) end task.spawn(function() while state.alive do local good,e=pcall(updateSession) if not good then warn("[AutoBones] sessão: "..tostring(e))end task.wait(0.5) end end) task.spawn(function() while state.alive do if state.raid then local good,message=pcall(raidTick) if not good then raidStatus("ERRO: "..tostring(message)) elseif message and state.raid then raidStatus(message)end elseif state.sea then if state.on then status("pausado: um evento esta ligado")end local good,e=pcall(ECL.sea.tick) if not good then warn("[AutoBones] eventos: "..tostring(e)) ECL.sea.say("ERRO: "..tostring(e))end elseif state.on then local good,e=pcall(tick)
if not good then status("ERRO: " .. tostring(e))end end if TTK.on then local g,e=pcall(TTK.tick) if not g then TTK.set("ERRO: "..tostring(e))end end if rollAuto and os.clock()- lastRoll>=rollMinutes*60 then task.spawn(doRoll) end task.wait(state.fast and CFG.FAST_DELAY or CFG.ATTACK_DELAY) end end) task.spawn(function()while state.alive do pcall(UTIL.tick) pcall(UTIL.grab) task.wait(1)end end) HOP.resume() --[[ FIM ]]
