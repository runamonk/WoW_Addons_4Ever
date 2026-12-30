from qa_new import *
exec("l.execute(b'''"+src[src.index('local q={}'):src.index("l.execute(b'''\ndrain()")])
l.execute(b'''
settings.rares=false;settings.named=false;settings.available=false;settings.focusOnly=false
settings.hideCovered=true
entries={7,33};objs[7]={{type="monster"}};objs[33]={{type="item"}}
local cvar=true
function GetCVarBool(k) assert(k=="questPOI"); return cvar end
local function kinds()
 local s={[7]={},[33]={}};Q.Collect(1429,settings,false,function(k,x,y,id) if s[id] then s[id][k]=(s[id][k] or 0)+1 end end);return s
end
native={}
local s=kinds();assert(s[7].monster and s[33].item,"no area: markers stay")
native={{questID=7,x=.5,y=.5}}
s=kinds();assert(not s[7].monster and not s[7].event,"covered kill hidden, no fallback");assert(s[33].item,"uncovered loot stays")
cvar=false;s=kinds();assert(s[7].monster,"game areas off: back")
cvar=true;settings.hideCovered=false;s=kinds();assert(s[7].monster,"toggle off: back")
settings.hideCovered=true
settings.focusOnly=true
native={{questID=7,x=.5,y=.5},{questID=33,x=.4,y=.4}}
for id,kind in pairs({[7]="monster",[33]="item"}) do
 Q.preview=id
 local count=0
 for _,p in pairs(Q.MapPoints(1429)) do
  if p.style~=Q.art.area then
   assert(p.style==Q.art[kind] and p.lines[1].id==id)
   count=count+1
  end
 end
 assert(count>0 and count<=settings.hotspots,"focused world map hotspots")
end
Q.preview=nil;settings.focusOnly=false
entries={567};objs[567]={{type="monster"},{type="monster"},{type="monster"},{type="monster"}}
native={{questID=567,x=.2951,y=.4241}}
local function check(expected)
 local kills,areas=0,0
 for _,p in pairs(Q.MapPoints(1424)) do
  if p.style==Q.art.monster then kills=kills+1 end
  if p.style==Q.art.area then areas=areas+1 end
 end
 assert(kills==expected and areas==1,"Dangerous! keeps its area and unfinished kill pins")
end
check(4)
objs[567][1].finished=true
check(3)
io.write("PASS covered kill/loot hidden, uncovered kept, questPOI off and toggle restore\\n")
''')
