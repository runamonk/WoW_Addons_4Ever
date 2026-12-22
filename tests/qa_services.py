from qa_new import *
exec("l.execute(b'''"+src[src.index('local q={}'):src.index("l.execute(b'''\ndrain()")])
l.execute(b'''
function UnitFactionGroup() return "Horde" end
drain()
settings.available=false;settings.rares=false;settings.named=false
local function find(map)
 local out={}
 Q.Services(map,settings,function(kind,x,y,id,title,source) out[#out+1]={kind=kind,title=title,source=source} end)
 drain()
 out={}
 Q.Services(map,settings,function(kind,x,y,id,title,source) out[#out+1]={kind=kind,title=title,source=source} end)
 return out
end
local function count(r,kind) local n=0 for _,e in ipairs(r) do if e.kind==kind then n=n+1 end end return n end
assert(#find(1454)==0)
settings.trackMail=true;settings.trackAuction=true;settings.trackClass=true
local org=find(1454)
print("Orgrimmar mail",count(org,"mailbox"),"auction",count(org,"auction"),"class",count(org,"classtrainer"))
for _,e in ipairs(org) do if e.kind=="classtrainer" then print(" ",e.title,e.source) assert(e.source:find("Warrior")) end end
assert(count(org,"mailbox")>0 and count(org,"auction")>0 and count(org,"classtrainer")>0 and count(org,"proftrainer")==0)
settings.track_mining=true;settings.track_alchemy=true
org=find(1454)
for _,e in ipairs(org) do if e.kind=="proftrainer" then print(" ",e.title,e.source) end end
assert(count(org,"proftrainer")>=2)
-- Stormwind's auctioneers stay hidden for the Horde.
assert(count(find(1453),"auction")==0)
local uc=find(1458);print("Undercity mail",count(uc,"mailbox"),"auction",count(uc,"auction"))
provider:RefreshAllData();assert(#pins>=0)
map=1454;provider:RefreshAllData();print("Orgrimmar pins",#pins);assert(#pins>0)
print("PASS services: mailboxes, auctioneers, class and profession trainers, faction filter")
''')
