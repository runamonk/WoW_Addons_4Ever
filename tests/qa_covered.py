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
io.write("PASS covered kill/loot hidden, uncovered kept, questPOI off and toggle restore\\n")
''')
