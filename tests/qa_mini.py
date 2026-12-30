from pathlib import Path
s=Path(__file__).with_name("qa_test.py").read_text()
exec(s[:s.index("l.execute(b'''\ndrain()")])
l.execute(b'''
drain()
local function noop() end
local function object()
 local t={}
 t.SetScript=function(self,k,f)self[k]=f end
 t.SetShown=function(self,v) self.visible=v;if not v and self.OnHide then self:OnHide() end end
 t.Show=function(self) self.visible=true end
 t.Hide=function(self)self.visible=false end
 t.SetSize=function(self,w,h)self.w=w;self.h=h end
 t.SetPoint=function(self,_,_,_,x,y) self.x=x;self.y=y end
 t.SetAlpha=function(self,a)self.alpha=a end
 t.CreateTexture=object
 t.SetAllPoints=noop;t.SetTexture=noop;t.SetVertexColor=noop;t.SetDesaturated=noop;t.SetMouseClickEnabled=noop;t.SetMouseMotionEnabled=noop;t.SetHitRectInsets=noop
 t.RegisterEvent=noop;t.UnregisterEvent=noop
 t.GetFrameLevel=function() return 1 end;t.SetFrameLevel=noop;t.SetFrameStrata=noop;t.SetRotation=noop
 t.SetShown=function(self,v)self.visible=not not v end;t.ClearAllPoints=noop
 -- The waypoint pulse: an animation group that does nothing here.
 t.CreateAnimationGroup=function() local g={SetLooping=noop,Play=noop,Stop=noop}
  g.CreateAnimation=function() return {SetScaleFrom=noop,SetScaleTo=noop,SetDuration=noop,SetFromAlpha=noop,SetToAlpha=noop,SetSmoothing=noop,SetOffset=noop} end
  return g end
 return t
end
local layer
local created=0
function CreateFrame(kind,name,parent)
 local t=object()
 -- Pins only (parented to the layer); event frames have no parent.
 -- The first Minimap child is the marker layer (the player arrow comes later).
 if parent==Minimap then layer=layer or t elseif parent then created=created+1 end
 return t
end
Minimap={GetWidth=function()return 200 end,GetHeight=function()return 200 end}
local facing,turning,shape,range=0,false,"ROUND",100
function GetCVarBool()return turning end
function GetPlayerFacing()return facing end
function GetMinimapShape()return shape end
local p={x=.5,y=.5}
C_Map={GetMapInfo=C_Map.GetMapInfo,GetMapWorldSize=function()return 1000,1000 end,GetPlayerMapPosition=function()return p end,GetBestMapForUnit=function()return map end}
C_Minimap={GetViewRadius=function()return range end}
DaylightUI.IsSecret=function(x) return false end
DaylightUI.On=noop
local row={block={kind="quest",quest={id=7}},IsVisible=function()return true end,IsMouseOver=function()return false end}
local journalIDs
local ns={Rows={Hover=function(f,on)f.lit=on end}, Tracker={frames={row}},Clicks={},Journal={MapHover=function(ids)journalIDs=ids end}}
function DaylightUI:GetModule(name) return {ns=ns,enabled=true} end
DaylightUI.API={For=function()return {Hook=function(t,k,f)t[k]=f end} end}
Q.EnableHover()
Q.EnableMinimap()
local orig=Q.Collect
local collects=0
Q.Collect=function(m,settings,world,add)
 collects=collects+1
 add("monster",.55,.5,7,"Kill")
 add("incomplete",.55,.5,8,"Turn in")
 -- A ready turn-in: the game marks those on the minimap itself, so it's left out.
 add("turnin",.55,.5,10,"Ready")
 add("item",.58,.42,9,"Corner")
end
local function tick(n)
 layer:OnUpdate(.06)
 local count,found=0,nil
 for pin in pairs(Q.visiblePins) do
  if pin.visible then count=count+1;if #pin.point.lines==2 then found=pin end end
 end
 assert(count==n, "got "..count.." wanted "..n)
 return found
end
local function near(a,b) assert(math.abs(a-b)<.001) end
local pin=tick(1);near(pin.x,50);near(pin.y,0);assert(pin.point.style.label=="Incomplete")
pin:OnEnter();assert(row.lit and #journalIDs==2 and pin.icon.w>settings.miniSize)
pin:OnLeave();assert(not row.lit and not journalIDs and pin.icon.w==settings.miniSize)
shape="SQUARE";tick(2)
local other
for f in pairs(Q.visiblePins) do if f.visible and f~=pin then other=f end end
pin:OnEnter();assert(other.icon.alpha==1 and other.icon.w==settings.miniSize);pin:OnLeave()
other.point.lines[1].id=7
pin:OnEnter();assert(row.lit and pin.icon.w>settings.miniSize and other.icon.w==settings.miniSize and other.icon.alpha==1)
pin:OnLeave();assert(pin.icon.w==settings.miniSize)
local world={point=other.point,icon=object(),iconSize=20}
Q.HoverPin(world);assert(other.icon.w>settings.miniSize and pin.icon.w>settings.miniSize);Q.LeavePin(world)
ns.Clicks.OnEnter(row);assert(other.icon.w>settings.miniSize and pin.icon.w>settings.miniSize);ns.Clicks.OnLeave(row)
print("PASS isolated minimap hover, world map and tracker group highlights")
turning=true;facing=math.pi/2;pin=tick(1);near(pin.x,0);near(pin.y,-50)
p.x=.52;pin=tick(1);near(pin.y,-30);assert(collects==1)
range=50;pin=tick(1);near(pin.y,-60);pin:OnEnter();assert(row.lit)
p.x=.1;tick(0);assert(not row.lit and not journalIDs)
p.x=.52;tick(1);assert(created==2)
p=nil;tick(0);p={x=.5,y=.5};range=100;tick(1)
settings.minimap=false;Q.RefreshMinimap();assert(not layer.visible)
print("PASS zoom, rotation, round/square, movement, projection cache, pooled frames, grouped hover and release")
Q.Collect=orig
C_SuperTrack={GetSuperTrackedQuestID=function()return 33 end}
settings.available=false;entries={7,33};objs[7]={{type="monster"}};objs[33]={{type="item"}}
local function assertPins(id)
 drain()
 assert(#pins>0)
 for _,f in ipairs(pins)do for _,line in ipairs(f.point.lines) do assert(line.id==id)end end
end
Q.Refresh();assertPins(33)
ns.Clicks.OnEnter(row);assertPins(7)
ns.Clicks.OnLeave(row);assertPins(33)
ns.Journal.Spot(7);assertPins(7)
ns.Journal.Spot(nil);assertPins(33)
settings.hover=false;ns.Clicks.OnEnter(row);assertPins(33)
print("PASS tracker and journal preview, restore focus, disable hover")
''')
