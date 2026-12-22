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
-- kind "prof_" counts every profession trainer (prof_alchemy, prof_mining...).
local function is(e,kind) return e.kind==kind or (kind=="prof_" and e.kind:find("^prof_")) end
local function count(r,kind) local n=0 for _,e in ipairs(r) do if is(e,kind) then n=n+1 end end return n end
local function show(r,kind) for _,e in ipairs(r) do if is(e,kind) then print(" ",e.kind,e.title,e.source) end end end
-- Class and Active profession tracking ship on; everything else off.
assert(shipped.trackClass==true and shipped.trackActive==true and shipped.trackMail==false and shipped.vendor_repair==false)
assert(#find(1454)==0)
settings.trackMail=true;settings.trackAuction=true;settings.trackClass=true
local org=find(1454)
print("Orgrimmar mail",count(org,"mailbox"),"auction",count(org,"auction"),"class",count(org,"classtrainer"))
show(org,"classtrainer")
for _,e in ipairs(org) do if e.kind=="classtrainer" then assert(e.source:find((UnitClass()))) end end
assert(count(org,"mailbox")>0 and count(org,"auction")>0 and count(org,"classtrainer")>0 and count(org,"prof_")==0)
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
show(org,"prof_")
assert(count(org,"prof_alchemy")>0 and count(org,"prof_mining")>0 and count(org,"prof_")==count(org,"prof_alchemy")+count(org,"prof_mining"))
-- Each profession is its own pin kind, with its badge.
assert(Q.art.prof_alchemy.badge=="prof-alchemy" and Q.art.prof_alchemy.icon=="profession")
-- Active: every trainer until two primaries are learned, then those two and all secondaries.
for _,p in ipairs(Q.professions) do settings["track_"..p.key]=false end
local profs={}
function GetProfessions() return unpack(profs,1,6) end
function GetProfessionInfo(i) return "x",nil,1,300,nil,0,i end
local function active()
 local kinds={}
 for _,e in ipairs(find(1454)) do if is(e,"prof_") then kinds[e.kind:sub(6)]=true end end
 return kinds
end
assert(next(active())==nil)
settings.trackActive=true
local a=active();print("  active, none learned:",a.alchemy,a.mining,a.tailoring,a.cooking,a.fishing)
assert(a.alchemy and a.mining and a.tailoring and a.cooking and a.fishing)
profs={186};a=active();assert(a.alchemy and a.tailoring and a.mining)
profs={186,171,nil,nil,185};a=active()
print("  active, mining+alchemy:",a.alchemy,a.mining,a.tailoring,a.blacksmithing,a.cooking,a.fishing,a.firstaid)
assert(a.alchemy and a.mining and not a.tailoring and not a.blacksmithing and a.cooking and a.fishing and a.firstaid)
-- What Forever returned in game: herbalism, skinning, then first aid, fishing, cooking.
profs={182,393,129,356,185};a=active()
assert(a.herbalism and a.skinning and a.cooking and a.fishing and a.firstaid and not a.mining and not a.alchemy)
settings.track_tailoring=true;a=active();assert(a.tailoring)
settings.track_tailoring=false
-- A quest marker on the trainer's spot (Eunice Burch, Undercity) must not swallow its pin.
local notable=Q.Notable
Q.Notable=function(map,s,add) notable(map,s,add) if map==1458 then add("repeatable",0.6214,0.4491,9999,"Some quest") end end
local own
for _,p in pairs(Q.MapPoints(1458)) do
 if p.style.label=="Profession trainer" then for _,line in ipairs(p.lines) do if line.title=="Eunice Burch" then own=true end end end
end
Q.Notable=notable
assert(own,"cooking trainer keeps its own pin beside a quest marker")
settings.trackActive=false;assert(next(active())==nil)
-- Vendors: off until picked, then every group turns up in the capitals.
assert(count(find(1454),"vendor_repair")==0)
local seen={}
for _,v in ipairs(Q.vendors) do settings["vendor_"..v.key]=true end
for _,m in ipairs({1454,1456,1458}) do
 for _,e in ipairs(find(m)) do if e.kind:find("^vendor_") then seen[e.kind]=(seen[e.kind] or 0)+1 end end
end
for _,v in ipairs(Q.vendors) do print("  vendor",v.key,seen["vendor_"..v.key]) end
for _,v in ipairs(Q.vendors) do if v.key~="quartermaster" then assert(seen["vendor_"..v.key],v.key) end end
settings.vendor_weapons=false
for _,e in ipairs(find(1454)) do assert(e.kind~="vendor_weapons") end
-- Stormwind's auctioneers stay hidden for the Horde.
assert(count(find(1453),"auction")==0)
print("Undercity mail",count(uc,"mailbox"),"auction",count(uc,"auction"))
map=1454;provider:RefreshAllData();print("Orgrimmar pins",#pins);assert(#pins>0)
print("PASS services ("..CLASS.."): mailboxes, auctioneers, class trainers and extras, professions, faction filter")
''')
