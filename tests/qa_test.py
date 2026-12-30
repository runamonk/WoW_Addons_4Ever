import sys, pathlib, xml.etree.ElementTree as ET
sys.path.insert(0,str(pathlib.Path(__file__).parent/'quest-lua'))
from lupa.lua51 import LuaRuntime
p=pathlib.Path(r'C:\Games\World of Warcraft\_forever_\Interface\AddOns\QuestDB')
a=pathlib.Path(__file__).resolve().parent.parent/'DaylightUIPlugin_Quest'
l=LuaRuntime(encoding=None)
l.execute(b'function GetLocale() return "enUS" end')
for row in (p/'QuestDB_Camelot.toc').read_text().splitlines():
 if row.endswith('.lua') and not row.startswith('#') and row not in ['QuestieSource.lua','WalkDetail.lua']:l.execute((p/row).read_bytes())
l.execute(b'''
db=LibStub('LibQuestDB-1.0')
bit={band=function(a,b) return a%(b*2)>=b and b or 0 end,lshift=function(a,b) return a*2^b end}
function UnitRace() return "Human","Human",1 end
function UnitClass() return "Warrior","Warrior",1 end
function UnitFactionGroup() return "Alliance" end
level=1
function UnitLevel() return level end
local q={}
C_Timer={After=function(s,f) table.insert(q,f) end}
function drain() local n=0;local worst=0;while #q>0 do local t=os.clock();table.remove(q,1)();worst=math.max(worst,os.clock()-t);n=n+1;assert(n<500) end; if n>20 then print("batches",n,"worst ms",worst*1000) end end
entries={}; objs={}; completed={}; ready={}; native={}
C_QuestLog={
 GetNumQuestLogEntries=function() return #entries end,
 GetInfo=function(i) return {questID=entries[i]} end,
 GetQuestsOnMap=function(m) return native end,
 IsQuestFlaggedCompleted=function(i) return completed[i] end,
 IsComplete=function(i) return ready[i] end,
 GetQuestObjectives=function(i) return objs[i] end
}
local function noop() end
function CreateFrame() return {RegisterEvent=noop,SetScript=function(_,_,f) event=f end} end
function InCombatLockdown() return false end
-- The game's post-hook: the original runs, then the hook with the same arguments.
function hooksecurefunc(t,k,f)
 if type(t)=="string" then t,k,f=_G,t,k end
 local old=t[k]
 t[k]=function(...) local r={old(...)};f(...);return unpack(r) end
end
function CreateFromMixins(...)
 local t={};for _,m in ipairs({...}) do for k,v in pairs(m) do t[k]=v end end;return t end
SlashCmdList={}
Enum={UIMapType={Zone=3,Continent=2}}
C_Map={GetMapInfo=function(id)return {mapID=id,mapType=3} end}
-- Quest checks run without the map services (on by default); shipped keeps the real defaults.
DaylightUI={RegisterPlugin=noop,RegisterModule=function(self,name,mod)
 shipped={};for k,v in pairs(mod.defaults) do shipped[k]=v end
 settings=mod.defaults;settings.trackClass=false;settings.trackActive=false;mod.db=settings;mod:OnEnable() end}
DaylightUI.GetModule=noop
DaylightUI.Get=noop
MapCanvasDataProviderMixin={GetMap=function() return WorldMapFrame end}
local dummy=setmetatable({},{__index=function() return noop end})
GameTooltip=dummy
C_Texture={GetAtlasInfo=function() return true end}
MapCanvasPinMixin={UseFrameLevelType=noop,SetScalingLimits=noop,CreateTexture=function() return dummy end,CreateFontString=function() return dummy end, SetPosition=noop,SetSize=noop,SetHitRectInsets=noop,GetMap=function() return WorldMapFrame end}
pins={}; map=1429
WorldMapFrame={IsShown=function() return true end,GetMapID=function()return map end,AddDataProvider=function(_,p)provider=p end,RemoveAllPinsByTemplate=function(_,t) if t~="DaylightQuestAssistantPinTemplate" then return end for _,pin in ipairs(pins) do pin:OnReleased() end pins={} end,
 -- The game's own pins (quest POIs) aren't modelled: none to walk.
 EnumeratePinsByTemplate=function() return function() end end,
 -- Only the quest pins are modelled; the player arrow pin is left out.
 AcquirePin=function(_,t,p,s) if t~="DaylightQuestAssistantPinTemplate" then return end local pin=CreateFromMixins(DaylightQuestAssistantPinMixin);pin:OnLoad();pin:OnAcquired(p,s);pin:OnMouseEnter();pin:OnMouseLeave();table.insert(pins,pin) end}
Q={}
''')
for row in (a/(a.name+'.toc')).read_text().splitlines():
 if row.endswith('.lua'): l.execute((a/row).read_bytes(),a.name.encode(),l.globals().Q,name=row)
 if row.endswith('.xml'): ET.parse(a/row)
l.execute(b'''
drain()
assert(settings.focusOnly)
settings.focusOnly=false
function collect(m)
 local out={}
 Q.Collect(m,settings,false,function(k,x,y,id,title,source,text)
 assert(x>=0 and y>=0 and x<=1 and y<=1);out[id]=out[id] or {};table.insert(out[id],{k,x,y,source,text}) end)
 return out end
local r=collect(1429);for id,p in pairs(r) do print("starter",id,Q.Quest(id).name,p[1][4]) end
assert(r[783] and not r[7] and not r[6])
completed[783]=true; r=collect(1429);assert(r[7] and not r[783])
entries={7,33,62};objs[7]={{type="monster",text="Kobold Vermin 2/10"}};objs[33]={{type="item",text="Tough Wolf Meat 1/8"}};objs[62]={{type="event"}}
r=collect(1429);for id,p in pairs(r) do print("active",id,#p,p[1][1],p[1][4]) end
assert(r[7][1][1]=="monster" and r[33][1][1]=="item" and r[62][1][1]=="event")
event(nil,"QUEST_LOG_UPDATE");drain();print("pin count",#pins)
objs[7][1].finished=true;assert(not collect(1429)[7]);ready[7]=true;assert(collect(1429)[7][1][1]=="turnin")
settings.turnins=false;assert(not collect(1429)[7]);settings.turnins=true
entries={12};objs[12]={{type="monster",finished=true},{type="monster",text="Defias Trapper 0/15"}}
r=collect(db:GetUiMapId(40));assert(r[12][1][4]==db:GetNPC(95).name);print("second mob",r[12][1][4])
entries={78830};objs[78830]={{type="monster"}};r=collect(db:GetUiMapId(3));assert(r[78830][1][4]=="Approximate location")
entries={999999};native={{questID=999999,x=0.6,y=0.2}};assert(collect(1429)[999999][1][2]==0.6)
entries={};native={};completed={};assert(collect(1429)[783]);settings.on=false;provider:RefreshAllData();assert(#pins==0)
settings.on=true;settings.available=false;provider:RefreshAllData();assert(#pins==0)
settings.available=true;level=60;assert(not collect(1429)[783]);settings.low=true;assert(collect(1429)[783][1][1]=="low");local n=0
for m=1,3000 do local rows=collect(m);for id in pairs(rows) do n=n+1 end end
print("available map/quest pairs",n);assert(n>200)
local c=0
for _,id in ipairs(db:GetQuestIds()) do
 local q=db:GetQuest(id)
 local function got(map,x,y) assert(map and x>=0 and y>=0 and x<=1 and y<=1);c=c+1 end
 Q.Givers(q.finishedBy,got)
 for kind,group in pairs({monster="npcs",object="objects",item="items",event="explore"}) do
 for i=1,#q.objectives[group] do Q.Objective(q,kind,i,got) end end
end
print("giver and objective coordinates checked",c)
SlashCmdList.DAYLIGHTQUESTASSISTANT()
''')
