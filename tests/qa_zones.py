from pathlib import Path
s=Path(__file__).with_name("qa_test.py").read_text()
exec(s[:s.index("l.execute(b'''\ndrain()")])
l.execute(b'''
drain()
local function noop() end
local zones={
 [1415]={mapID=1415,mapType=2,name="Eastern Kingdoms"},
 [1429]={mapID=1429,mapType=3,name="Elwynn Forest"},
 [1436]={mapID=1436,mapType=3,name="Westfall"},
 [1413]={mapID=1413,mapType=3,name="The Barrens"},
 [100]={mapID=100,mapType=4,name="Mine",parentMapID=1429},
}
C_Map.GetMapInfo=function(id) return zones[id] end
C_Map.GetMapChildrenInfo=function()return {zones[1429],zones[1436]} end
C_Map.GetMapRectOnMap=function(m)if m==1429 then return .2,.4,.5,.7 else return .7,.8,.2,.4 end end
local watch={7,33,12,62,88888,98765}
ready[33]=true
C_QuestLog.GetNumQuestWatches=function()return #watch end
C_QuestLog.GetQuestIDForQuestWatchIndex=function(i)return watch[i] end
C_QuestLog.GetHeaderIndexForQuest=function(id)if id==98765 then return 1 end end
C_QuestLog.GetInfo=function()return {title="Westfall",isHeader=true}end
GetQuestUiMapID=function(id)
 if id==62 then return 100 elseif id==88888 then return 1413 elseif id>=90000 and id~=98765 then return 1429 end
end
local q=Q.ContinentPoints(1415)
assert(q[1429].lines[1].title:find("^%[%d+%] Kobold Camp Cleanup"))
assert(#q[1429].lines==3 and q[1429].ready and #q[1436].lines==2 and not q[1413])
assert(math.abs(q[1429].x-.3)<.001 and math.abs(q[1429].y-.6)<.001)
print("PASS watch list grouped, subzone, QuestDB and header fallback, ready turn-ins and other continent excluded")
local list,clicked,card
local ns={Journal={frame={IsVisible=function()return true end},ShowQuest=function(id) clicked=id end},Tracker={view={}},Data={Quest=function(id)return {id=id}end},Details={Show=function(q)card=q.id end}}
local detail={strata="MEDIUM",GetFrameStrata=function(s)return s.strata end,
 SetFrameStrata=function(s,v)s.strata=v end,HookScript=function(s,k,f)assert(not s[k]);s[k]=f end}
ns.Details.card=detail
DaylightUI.GetModule=function()return {enabled=true,ns=ns} end
local switches=0
DaylightUI.Style={Shell=noop,Accent=function()return 1,1,1 end,BackColor=function()return {.1,.1,.1}end,
 LevelShell=function()switches=switches+1 end}
local function make()
 local t={visible=true}
 t.SetScript=function(self,k,f)self[k]=f end
 t.SetParent=function(self,p)self.parent=p end
 t.GetParent=function(self)return self.parent end
 t.Hide=function(self)if self.visible then self.visible=false;if self.OnHide then self:OnHide()end end end
 t.Show=function(self)self.visible=true end
 t.SetShown=function(self,v) self.visible=v end
 t.SetText=function(self,v)self.text=v end
 t.IsMouseOver=function(self)return self.over end
 t.CreateFontString=make;t.CreateTexture=make
 for _,k in ipairs({"SetColorTexture","SetAllPoints","SetFont","SetVertexColor","SetPoint","SetSize","SetTexture","SetShadowOffset","SetShadowColor","SetTextColor","SetAlpha","ClearAllPoints","SetFrameStrata","SetWidth","SetHeight","SetClampedToScreen","EnableMouse","SetJustifyH","SetWordWrap","EnableMouseWheel"}) do t[k]=noop end
 t.GetStringWidth=function(self)return #self.text*6 end
 t.SetColorTexture=function(self,r,g,b,a)self.opacity=a end
 t.SetWidth=function(self,w)self.width=w end
 t.SetHeight=function(self,h)self.height=h end
 t.GetWidth=function(self)return self.width end
 t.GetHeight=function(self)return self.height end
 t.GetEffectiveScale=function()return 1 end
 return t
end
CreateFrame=function(kind,name,parent) local f=make();f.parent=parent;if parent==WorldMapFrame then list=f end;return f end
function WorldMapFrame:AcquirePin(template,p,s)
 local f=CreateFromMixins(DaylightQuestAssistantPinMixin,make());f:OnLoad();f:OnAcquired(p,s);table.insert(pins,f)
end
map=1415;provider:RefreshAllData();assert(#pins==2)
local marker=pins[1].point.ready and pins[1] or pins[2]
assert(marker.count.text==3 and marker.iconSize==18)
marker:OnMouseEnter();marker:OnMouseLeave();list:OnUpdate(.1);list.over=true;list:OnUpdate(.5)
assert(list.width<302 and list.height==82 and list.fill.opacity==.96)
assert(list.visible and not list.rows[1].ready.visible and list.rows[2].ready.visible);list.rows[2]:OnClick()
assert(card==33 and not clicked and list.visible and detail.strata=="FULLSCREEN_DIALOG")
detail:OnHide();assert(detail.strata=="MEDIUM")
ns.Tracker.view=nil;marker:OnMouseEnter();list.rows[2]:OnClick();assert(clicked==33)
ns.Tracker.view={}
ns.Journal.frame.IsVisible=function()return false end
marker:OnMouseEnter();list.rows[1]:OnClick();assert(card==7)
for i=1,15 do watch[#watch+1]=90000+i end
event(nil,"QUEST_WATCH_LIST_CHANGED");drain();for _,f in ipairs(pins) do if f.point.ready then marker=f end end
assert(marker.count.text==18)
marker.point.lines[18].title=string.rep("X",40)
marker:OnMouseEnter();assert(list.width==260 and list.height==244);list:OnMouseWheel(-20);assert(list.rows[12].questID==90015 and list.width==260)
list.rows[12]:OnClick();assert(card==90015 and list.visible and list.offset==6)
list.rows[11]:OnClick();assert(card==90014 and list.visible and list.offset==6)
local other=pins[1]==marker and pins[2] or pins[1]
other:OnMouseEnter()
assert(list.owner==other and list.offset==0 and list.title.text=="Westfall" and not list.rows[3].visible)
local function scale()return 1 end
local left=50
TaxiFrame={GetEffectiveScale=scale,GetLeft=function()return left end,GetRight=function()return left+500 end}
UIParent={GetWidth=function()return 1000 end,GetEffectiveScale=scale}
detail.GetEffectiveScale=scale
detail.GetWidth=function()return 280 end
detail.ClearAllPoints=function(self)self.anchor=nil end
detail.SetPoint=function(self,side,parent,edge,x,y)
 assert(parent==TaxiFrame and y==0);self.anchor=side;self.edge=edge;self.x=x
end
local flight=make();flight.GetLeft=function()return 700 end
local glow=make()
list.SetPoint=function(self,side)self.side=side end
C_QuestLog.GetLogIndexForQuestID=function(id)if id==33 then return 2 end end
C_QuestLog.GetInfo=function()return {title="Flight quest",level=42}end
Q.module.ShowFlightList(flight,{33,90015},"Turn in",glow)
assert(list.side=="RIGHT" and list.fill.opacity==.96 and switches==1)
assert(list.parent==TaxiFrame and list.title.text=="Turn in" and list.rows[1].title.text=="[42] Flight quest")
assert(list.rows[2].title.text=="Quest 90015" and list.rows[1].ready.visible and not list.rows[2].ready.visible)
list.rows[1]:OnClick();assert(card==33 and list.visible)
list:OnUpdate(.5);list.rows[2]:OnClick();assert(card==90015 and list.visible)
assert(detail.anchor=="TOPLEFT" and detail.edge=="TOPRIGHT" and detail.x==10)
left=450
local nextFlight=make();nextFlight.GetLeft=function()return 40 end
nextFlight.GetBottom=function()return 400 end
Q.module.ShowFlightList(nextFlight,{7},"Quests here",glow)
assert(list.side=="TOP" and glow.visible and not list.rows[1].ready.visible)
assert(list.owner==nextFlight and list.title.text=="Quests here" and not list.rows[2].visible)
list.rows[1]:OnClick()
assert(detail.anchor=="TOPRIGHT" and detail.edge=="TOPLEFT" and detail.x==-10)
nextFlight.GetBottom=function()return 20 end
Q.module.ShowFlightList(nextFlight,{33},"Quests here",glow)
assert(list.side=="BOTTOM")
nextFlight.onRight=true;nextFlight.GetRight=function()return 58 end
Q.module.ShowFlightList(nextFlight,{33},"Quests here",glow)
assert(list.side=="LEFT" and glow.visible)
list.over=false;list:OnUpdate(.2);assert(not glow.visible)
detail.anchor="tracker";marker:OnMouseEnter();list.rows[1]:OnClick();assert(detail.anchor=="tracker")
assert(switches==2 and list.fill.opacity==.96)
marker:OnMouseEnter();list.over=false;list:OnUpdate(.2);assert(not list.visible)
marker:OnMouseEnter();settings.continents=false;provider:RefreshAllData();assert(not list.visible and #pins==0)
settings.continents=true;watch={};provider:RefreshAllData();assert(#pins==0)
print("PASS one badge per zone, hover handoff, journal and detail card, scroll through 18, hide, toggle, no watches")
local back, hooks, url = make(), {}
local stack={pools={back={back}}}
function stack:Piece(key,create,height,gap)
 assert(height==20 and gap==6)
 self[key]=self[key] or create(self)
 return self[key]
end
function stack:End()self.updated=true end
ns.Journal.frame.quest={stack=stack}
ns.Journal.S={quest=789}
ns.Details.PAD=12
detail.GetHeight=function(self)return self.height end
detail.SetHeight=function(self,h)self.height=h end
ns.Details.Close=function()detail:OnHide()end
DaylightUI.API={For=function()return {Hook=function(_,name,fn)hooks[name]=fn end}end}
DaylightUI.Style.SIZE={small=12}
DaylightUI.Style.InkText=noop
DaylightUI.Style.Text=function()local t=make();t.GetStringHeight=function()return 12 end;return t end
DaylightUI.Widgets={Prompt=function(_,link)url=link end}
CreateFrame=function()
 local b=make()
 b.SetSize=function(self,w,h)self.height=h end
 b.GetHeight=detail.GetHeight
 return b
end
Q.EnableHover()
hooks.FillQuest()
local journalLink=back.questAssistantWowhead
local bottom=stack.questAssistantWowhead.questAssistantWowhead
assert(stack.updated and bottom~=journalLink)
bottom:OnClick();assert(url=="https://www.wowhead.com/forever/quest=789")
url=nil
journalLink:OnClick();assert(url=="https://www.wowhead.com/forever/quest=789")
local picked
ns.Clicks={WOWHEAD="https://www.wowhead.com/forever/quest=",Do=function(k,q)assert(k=="wowhead");picked=q.id end}
ns.Journal.S.quest=33;hooks.FillQuest();journalLink:OnClick();assert(picked==33)
picked=nil;bottom:OnClick();assert(picked==33)
for _,id in ipairs({7,90015}) do
 detail.height=200;hooks.Show({id=id})
 detail.questAssistantWowhead:OnClick()
 assert(picked==id and detail.height==220)
end
print("PASS Wowhead links follow both quest views and fall back to the Forever URL")
''')
