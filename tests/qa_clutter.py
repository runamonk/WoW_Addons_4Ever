from pathlib import Path
s=Path(__file__).with_name('qa_test.py').read_text()
exec(s[:s.index("l.execute(b'''\ndrain()")])
l.execute(b'''
drain()
map=db:GetUiMapId(17)
settings.available=false
entries={1648}
local focus,waypoint=1648,false
C_SuperTrack={GetSuperTrackedQuestID=function()return focus end,IsSuperTrackingUserWaypoint=function()return waypoint end}
function DaylightUI:GetModule(name) return {enabled=true,ns={Route={quest=1648}}} end
objs[1648]={{type="item",text="Linen Cloth"}}
local actual={}
Q.Collect(map,settings,false,function(_,x,y)actual[x..":"..y]=true end)
function check(n)
 provider:RefreshAllData()
 print("markers", #pins)
 if n then assert(#pins==n) end
 for _,pin in ipairs(pins) do
  local p=pin.point
  assert(actual[p.x..":"..p.y])
 end
end
check(settings.hotspots)
if settings.hotspots then
 for i=1,5 do settings.hotspots=i;check(math.max(2,i)) end
 settings.hotspots=2;focus=0;event(nil,"SUPER_TRACKING_CHANGED");drain();assert(#pins==0)
 waypoint=true;check(2);waypoint=false;focus=1648;objs[1648][1].finished=true;check(0)
 settings.available=true;level=20;provider:RefreshAllData();print("quest starts",#pins);assert(#pins>2)
 map=1429;focus=0;entries={7,33,62};ready[7]=true;objs[33]={{type="item",text="Tough Wolf Meat"}};objs[62]={{type="event"}}
 native={{questID=62,x=0.5,y=0.5}}
 local function collect()
  local shown={};Q.Collect(map,settings,false,function(kind,x,y,id)shown[id]=kind end);return shown
 end
 local r=collect();assert(r[7]=="turnin" and not r[33] and not r[62])
 focus=33;r=collect();assert(r[7]=="turnin" and r[33]=="item" and not r[62])
 focus=62;r=collect();assert(r[7]=="turnin" and not r[33] and r[62]=="event")
 settings.focusOnly=false;r=collect();assert(r[33] and r[62]);map=1413;native={}
 settings.available=false;entries={};for _,id in ipairs(db:GetQuestIds()) do
  local q=db:GetQuest(id)
  if #q.objectives.npcs>1 and q.zoneOrSort==17 then
   entries={id};objs[id]={};for i in ipairs(q.objectives.npcs) do objs[id][i]={type="monster",text="Mob "..i} end
    provider:RefreshAllData();assert(#pins<=5*#objs[id]);print("multi",q.name,#objs[id],#pins)
  end
 end
end
-- Elemental War: three sources for one item, with the slider at two.
entries={6393};objs[6393]={{type="item",text="Incendrites"}}
local seen={}
for _,p in pairs(Q.MapPoints(1442)) do
 for _,line in ipairs(p.lines) do seen[line.label]=true end
end
local n=0;for _ in pairs(seen) do n=n+1 end
assert(n==3)
''')
