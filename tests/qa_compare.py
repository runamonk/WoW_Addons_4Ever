from pathlib import Path
import time,base64,zlib
s=Path(__file__).with_name('qa_test.py').read_text()
exec(s[:s.index('local q={}')]+"''')")
import cbor2
r=p.parent/'QuestieDB'
toc=(r/'QuestieDB_Forever.toc').read_bytes().splitlines()
meta=dict(x[3:].split(b': ',1) for x in toc if x.startswith(b'## ') and b': ' in x)
def decode(x):
 v=cbor2.loads(x)
 return l.table_from(v,recursive=True) if isinstance(v,(list,dict)) else v
def inflate(x,n):
 for mode in [-15,15,31]:
  try:return zlib.decompress(x,mode)
  except zlib.error:pass
 raise ValueError(x[:16])
g=l.globals()
if 'horde' in sys.argv:l.execute(b'function UnitFactionGroup()return "Horde" end;function UnitRace()return "Orc","Orc",2 end')
g.C_EncodingUtil=l.table_from({b'DecodeBase64':base64.b64decode,b'DecompressString':inflate,b'DeserializeCBOR':decode})
g.GetAddOnMetadata=lambda a,k:meta.get(k)
l.execute(b'''function mem() collectgarbage();return math.floor(collectgarbage("count")) end
print("QuestDB KB",mem());base=mem()
function GetBuildInfo()return "1.60.1","70938","",16001 end
function UnitClassBase()return "WARRIOR",1 end
function UnitSex()return 2 end
function IsPlayerSpell()return false end
function GetTime()return 1 end
function wipe(t)for k in pairs(t)do t[k]=nil end return t end
function CreateFrame()return {RegisterEvent=function()end,SetScript=function()end}end
C_AddOns={GetAddOnMetadata=function(a,k)return GetAddOnMetadata(a,k)end}
DaylightUI={IsSecret=function()return false end,RegisterEvent=function()end}
ns={};C_QuestLog={GetQuestObjectives=function()return {}end};lib={}
''')
for x in toc:
 if x.endswith(b'.lua') and not x.startswith(b'#'):
  f=r/x.decode()
  l.execute(f.read_bytes().removeprefix(b'\xef\xbb\xbf'),b'QuestieDB',g.lib,name=f.name)
l.execute(b'print("QuestieDB KB",mem()-base);print("IDs",#QuestDB.GetAllIds(),QuestDB.Get(7,"name"))')
l.execute((p.parent/'DaylightUI_Quests/Spots.lua').read_bytes(),b'DaylightUI_Quests',g.ns,name='Spots')
g.Q=l.table()
l.execute((a/'Database.lua').read_bytes(),b'QA',g.Q)
l.execute(b'''
local ids={}
for _,id in ipairs(db:GetQuestIds())do if QuestDB.Exists(id)then ids[#ids+1]=id end end
for _,name in ipairs({"QuestDB","QuestieDB"})do
 local kb=mem()
 for pass=1,2 do
 local start=os.clock()
 for _,id in ipairs(ids)do
 if name=="QuestDB" then local q=db:GetQuest(id);local a,b,c=q.name,q.startedBy,q.finishedBy
 else for _,k in ipairs({"name","startedBy","finishedBy"})do QuestDB.Get(id,k)end end
 end
 print(name,pass,math.floor((os.clock()-start)*1000),mem()-kb)
 end
end
''')
l.execute(b'''
local S=ns.Spots
local log={7,33,1648}
C_QuestLog.GetNumQuestLogEntries=function()return #log end
C_QuestLog.GetInfo=function(i)return {questID=log[i]} end
C_QuestLog.GetQuestObjectives=function(id)return {{type=id==7 and "monster" or "item"}} end
print("Daylight",S.Ready(),#S.TurnIn(7),#S.Objectives(7),#S.Objectives(33),#S.Objectives(1648),S.NeedsNpc(6))
print("plate",S.NeedsNpc(299))
local stats={}
local function check(k,a,b,id)
 local s=stats[k] or {0,0,0,0,""};stats[k]=s
 if a then s[1]=s[1]+1 end;if b then s[2]=s[2]+1 end
 if a and not b then s[3]=s[3]+1;if s[3]<4 then s[5]=s[5].." "..id end end
 if b and not a then s[4]=s[4]+1 end
end
local zone=lib.Support.Get("ZoneDB").private.areaIdToUiMapId
local function tbl(x) if type(x)=="string" then return (loadstring(x) or loadstring("return "..x))()end return x end
zone=tbl(zone)
local rates=tbl(lib.Support.Get("QuestieClassicItemDrops").wowheadData)
local doors=lib.Support.Get("ZoneDB").private.dungeons
for k,v in pairs(lib.Support.Get("QuestieItemDropCorrections"))do print("correction",k,type(v)) end
local function located(d,id)
 for area,ps in pairs(d.Get(id,"spawns") or {})do
 if doors[area] then for _,p in ipairs(ps)do if p[1]<0 then for _,door in ipairs(doors[area][4] or {})do if zone[door[1]]then return true end end end end end
 if zone[area] then for _,p in ipairs(ps)do if p[1]>=0 and p[2]>=0 then return true end end end end
end
local function giver(t)
 for i,d in ipairs({NpcDB,ObjectDB})do for _,id in ipairs(t and t[i] or {})do if located(d,id)then return true end end end
end
local ids,items={},{}
for _,id in ipairs(db:GetQuestIds())do ids[id]=true end
for _,id in ipairs(QuestDB.GetAllIds())do ids[id]=true end
local t=os.clock()
for id in pairs(ids)do
 local a=db:GetQuest(id);local b=QuestDB.Exists(id)
 check("ids",a,b,id)
 if id>=65309 then check("high IDs",a,b,id) end
 if a and b then
 local function get(k)return QuestDB.Get(id,k)end
 local has=false
 local function mark()has=true end
 for _,k in ipairs({"startedBy","finishedBy"})do
 has=false;Q.Givers(a[k],mark)
 check(k,has,giver(get(k)),id)
 end
 for _,k in ipairs({"preQuestSingle","preQuestGroup","exclusiveTo","requiredSkill","requiredMinRep","requiredMaxRep"})do
 local function present(x)return type(x)=="table" and next(x)~=nil end
 check(k,present(a[k]),present(get(k)),id)
 end
 check("prereq either",#a.preQuestSingle+#a.preQuestGroup>0,next(get("preQuestSingle") or {}) or next(get("preQuestGroup") or {}),id)
 has=false
 for i,k in ipairs({"npcs","objects","items","explore"})do
 for j,e in ipairs(a.objectives[k]) do
 Q.Objective(a,({"monster","object","item","event"})[i],j,mark)
 if i==3 then items[e.id]=true end
 end end
 local recorded=false;Q.RecordedPlaces(id,function()recorded=true end)
 local obj=get("objectives") or {}
 local spots=false
 for i,d in ipairs({NpcDB,ObjectDB})do for _,e in ipairs(obj[i] or {})do if located(d,e[1])then spots=true end end end
 for _,e in ipairs(obj[3] or {})do
 local item=e[1]
 if item then spots=spots or giver({ItemDB.Get(item,"npcDrops"),ItemDB.Get(item,"objectDrops")}) end
 end
 for _,e in ipairs(obj[5] or {})do spots=spots or giver({e[1]}) end
 local trig=get("triggerEnd")
 for _,ex in ipairs(get("extraObjectives") or {})do
 if type(ex[1])=="table" then for area,ps in pairs(ex[1])do if zone[area] and type(ps)=="table" and #ps>0 then spots=true end end end end
 for area,pts in pairs(trig and trig[2] or {})do if zone[area] and #pts>0 then spots=true end end
 check("objectives",has or recorded,spots,id)
 if id<65309 then check("low objectives",has or recorded,spots,id) end
 if id==9012 or id==93606 or id==95184 or id==89228 or id==16 then print(id,a.name,get("name"),has,recorded,spots,get("extraObjectives"))end
 if id>=65309 then check("high objectives",has or recorded,spots,id) end
 if recorded then check("recorded",true,spots,id) end
 end
end
for item in pairs(items)do
 local d=db:GetItemDrops(item)
 local r=rates[item]
 local f=false
 local corrections=lib.Support.Get("QuestieItemDropCorrections").Era[item] or {}
 for _,npc in ipairs(ItemDB.Get(item,"npcDrops") or {})do if r and r[npc] or type(corrections[npc])=="number" and corrections[npc]>0 then f=true end end
 check("item NPC rates",d and #d.npcs>0,f,item)
 check("item sources",d and #d.npcs+#d.objects>0,next(ItemDB.Get(item,"npcDrops") or {}) or next(ItemDB.Get(item,"objectDrops") or {}),item)
end
print("metric old new lost gained example losses")
for k,s in pairs(stats)do print(k,unpack(s))end
print("seconds",os.clock()-t,"combined KB",mem())
''')
