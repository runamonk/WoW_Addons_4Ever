from qa_new import *
# python qa_services.py [warrior|mage|warlock|hunter]
cls=(sys.argv[1] if len(sys.argv)>1 else 'warrior').upper()
exec("l.execute(b'''"+src[src.index('local q={}'):src.index("l.execute(b'''\ndrain()")])
l.execute(('''
CLASS="%s"
local nice=CLASS:sub(1,1)..CLASS:sub(2):lower()
function UnitClass() return nice,CLASS,1 end
''' % cls).encode())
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
local function show(r,kind) for _,e in ipairs(r) do if e.kind==kind then print(" ",kind,e.title,e.source) end end end
assert(#find(1454)==0)
settings.trackMail=true;settings.trackAuction=true;settings.trackClass=true
local org=find(1454)
print("Orgrimmar mail",count(org,"mailbox"),"auction",count(org,"auction"),"class",count(org,"classtrainer"))
show(org,"classtrainer")
for _,e in ipairs(org) do if e.kind=="classtrainer" then assert(e.source:find((UnitClass()))) end end
assert(count(org,"mailbox")>0 and count(org,"auction")>0 and count(org,"classtrainer")>0 and count(org,"proftrainer")==0)
-- Class extras, Horde side.
local uc=find(1458)
local extras={}
for _,m in ipairs({1454,1456,1458,1411,1412,1420,1413}) do
 local r=find(m)
 for _,e in ipairs(r) do if e.kind=="portaltrainer" or e.kind=="pettrainer" then extras[e.kind]=(extras[e.kind] or 0)+1;print(" ",m,e.kind,e.title,e.source) end end
end
if CLASS=="MAGE" then assert(extras.portaltrainer and not extras.pettrainer)
elseif CLASS=="WARLOCK" or CLASS=="HUNTER" then assert(extras.pettrainer and not extras.portaltrainer)
else assert(not extras.portaltrainer and not extras.pettrainer) end
settings.trackClass=false
for _,m in ipairs({1454,1458}) do local r=find(m);assert(count(r,"portaltrainer")+count(r,"pettrainer")==0) end
settings.trackClass=true
settings.track_mining=true;settings.track_alchemy=true
org=find(1454)
show(org,"proftrainer")
assert(count(org,"proftrainer")>=2)
-- Stormwind's auctioneers stay hidden for the Horde.
assert(count(find(1453),"auction")==0)
print("Undercity mail",count(uc,"mailbox"),"auction",count(uc,"auction"))
map=1454;provider:RefreshAllData();print("Orgrimmar pins",#pins);assert(#pins>0)
print("PASS services ("..CLASS.."): mailboxes, auctioneers, class trainers and extras, professions, faction filter")
''')
