from qa_new import *
exec("l.execute(b'''"+src[src.index('local q={}'):src.index("l.execute(b'''\ndrain()")])
l.execute(b'settings.rares=false;settings.named=false')
data=Path(__file__).with_name('qa_mini.py').read_text()
setup=data[data.index("drain()\nlocal function"):data.index('local orig=Q.Collect')]
l.execute(setup.encode()+b'''
-- Waypoint API mocks
local wp, tracked, arrow, printed = nil, 0, false, {}
function print(s) printed[#printed+1]=s end
UiMapPoint={CreateFromCoordinates=function(m,x,y) return {uiMapID=m,position={x=x,y=y}} end}
C_Map.SetUserWaypoint=function(p) wp=p end
C_Map.GetUserWaypoint=function() return wp end
C_Map.CanSetUserWaypointOnMap=function(m) return m~=999 end
C_SuperTrack={GetSuperTrackedQuestID=function() return tracked end,
 IsSuperTrackingUserWaypoint=function() return tracked==0 and wp~=nil end,
 SetSuperTrackedUserWaypoint=function(on) if on then tracked=0 end end}
C_QuestLog.GetLogIndexForQuestID=function(id) for i,e in ipairs(entries) do if e==id then return i end end end
function DaylightUI:Get(s,p) assert(s=="Quests" and (p=="nav.arrow" or p=="nav.marker")); return arrow end
ns.Route={quest=nil}

settings.available=false;settings.focusOnly=true
entries={7,33};objs[7]={{type="monster"}};objs[33]={{type="item"}}
map=1429
local function shown()
 local s={};Q.Collect(map,settings,false,function(k,x,y,id) s[id]=k end);return s
end
-- Focus 33, then click a rare (no quest): 33's objectives stay.
tracked=33;assert(shown()[33]=="item")
-- Our waypoint pin on: no hint about DaylightUI's arrow.
Q.module.db.waypointPin=true
Q.SetWaypoint({x=.4,y=.6,lines={{title="Hogger"}}},1429);assert(#printed==1);printed={}
Q.module.db.waypointPin=false
Q.SetWaypoint({x=.42,y=.6,lines={{title="Hogger"}}},1429)
assert(wp.uiMapID==1429 and wp.position.x==.42 and tracked==0)
assert(shown()[33]=="item" and not shown()[7])
assert(#printed==2 and printed[2]:find("Navigation"))
-- Hint only once
Q.SetWaypoint({x=.41,y=.6,lines={{title="Hogger"}}},1429);assert(#printed==3)
-- Click an objective of quest 7 (in log): focus moves to 7.
Q.SetWaypoint({x=.5,y=.5,lines={{id=7,title="Kobolds"}}},1429)
assert(shown()[7]=="monster" and not shown()[33])
-- Click an available quest not in log: keep current focus (7).
Q.SetWaypoint({x=.3,y=.3,lines={{id=783,title="A Threat Within"}}},1429)
assert(shown()[7]=="monster")
-- Someone else's waypoint: our remembered quest no longer applies.
wp={uiMapID=1429,position={x=.9,y=.9}};assert(not shown()[7])
-- Unplaceable map: nothing changes.
local before=wp;Q.SetWaypoint({x=.1,y=.1,lines={{title="x"}}},999);assert(wp==before)
-- The same marker again takes it off; a third click sets it again.
C_Map.ClearUserWaypoint=function() wp=nil end
Q.SetWaypoint({x=.6,y=.6,lines={{title="x"}}},1429);assert(wp.position.x==.6)
Q.SetWaypoint({x=.6,y=.6,lines={{title="x"}}},1429);assert(wp==nil and Q.waypoint==nil)
Q.SetWaypoint({x=.6,y=.6,lines={{title="x"}}},1429);assert(wp.position.x==.6)

-- World map pin clicks
local parent,setmap
WorldMapFrame.NavigateToParentMap=function() parent=true end
WorldMapFrame.SetMapID=function(_,m) setmap=m end
local P=DaylightQuestAssistantPinMixin
local pin=setmetatable({point={x=.2,y=.25,lines={{title="Rare"}}}},{__index=P})
pin.GetMap=function() return WorldMapFrame end
pin:OnClick("LeftButton");assert(wp.position.x==.2 and wp.uiMapID==1429)
pin:OnClick("RightButton");assert(parent)
pin.point={zone="Westfall",mapID=1436,lines={}};pin:OnClick("LeftButton");assert(setmap==1436)

-- Minimap pin click
Q.Collect=function(m,s,world,add) add("monster",.55,.5,7,"Kill") end
Q.RefreshMinimap();settings.minimap=true;layer:SetShown(true);layer:OnUpdate(.1)
local mp;for f in pairs(Q.visiblePins) do if f.visible and f.OnMouseUp then mp=f end end
assert(mp)
mp.IsMouseOver=function() return true end
mp:OnMouseUp("RightButton");assert(wp.position.x==.2)
mp:OnMouseUp("LeftButton");assert(wp.position.x==.55 and wp.uiMapID==map)
-- A picked quest clears only its own automatic waypoint on arrival.
local tick, stopped
C_Timer.NewTicker=function(_,fn) tick=fn;stopped=false end
local timer={Cancel=function() stopped=true end}
Q.MapPoints=function() return {{style=Q.art.area,x=.5,y=.5,lines={{id=tracked}}}} end
tracked=7;Q.PickWaypoint()
p.x=.53;tick(timer);assert(wp and not stopped)
p.x=.51;tick(timer);assert(not wp and stopped and not Q.waypoint and tracked==7)
Q.PickWaypoint();assert(not wp)
tracked=33;Q.PickWaypoint()
wp=UiMapPoint.CreateFromCoordinates(map,.51,.5)
tick(timer);assert(stopped and wp.position.x==.51)
ready[33]=true;event(nil,"QUEST_LOG_UPDATE");assert(wp and wp.position.x==.51)
tracked=7;Q.PickWaypoint();event(nil,"QUEST_LOG_UPDATE");assert(wp)
ready[7]=true;event(nil,"QUEST_LOG_UPDATE");assert(not wp and not Q.waypoint and tracked==7)
local target={x=.3,y=.4,style=Q.art.turnin,lines={{id=7,title="Kobolds"}}}
Q.SetWaypoint(target,map);event(nil,"QUEST_LOG_UPDATE");assert(wp)
event(nil,"QUEST_TURNED_IN",33);assert(wp)
event(nil,"QUEST_TURNED_IN",7);assert(not wp)
target.style=Q.art.monster;Q.SetWaypoint(target,map)
event(nil,"QUEST_LOG_UPDATE");assert(not wp)
tracked=7;Q.SetWaypoint({x=.2,y=.2,lines={{title="Rare"}}},map)
event(nil,"QUEST_LOG_UPDATE");event(nil,"QUEST_REMOVED",7);assert(wp)
io.write("PASS clear completed objectives and handed-in quests, keep unrelated pins\\n")
io.write("PASS automatic waypoint arrival, quest stays selected, replacement pin kept\\n")
io.write("PASS waypoint on click, focus kept or switched, foreign waypoint, hint once, right click, continent badge, minimap\\n")
''')
