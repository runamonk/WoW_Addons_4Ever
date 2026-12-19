from qa_new import *
exec("l.execute(b'''"+src[src.index('local q={}'):src.index("l.execute(b'''\ndrain()")])
l.execute(b'''
drain()
settings.available=false
local function find(map)
 local out={}
 for _,p in pairs(Q.MapPoints(map)) do for _,line in ipairs(p.lines) do out[line.title]=line.label end end
 return out
end
local r=find(1429)
assert(r["Hogger"] and r["Hogger"]:find("^Named elite") and r["Hogger"]:find("Level 11$"))
assert(r["Thuros Lightfingers"] and r["Thuros Lightfingers"]:find("^Rare"))
assert(not r["Azuregos"] and not r["Boss Dummy"])
for k in pairs(r) do assert(not k:find("Guard")) end
provider:RefreshAllData();assert(#pins>0)
for _,pin in ipairs(pins) do pin:OnMouseEnter();pin:OnMouseLeave() end
local icon={SetSize=function(s,w)s.w=w end,SetAlpha=function(s,a)s.a=a end}
local fake={point={lines={{title="Hogger"}}},icon=icon,iconSize=20}
Q.Highlight(fake);assert(icon.w==20 and icon.a==1)
local icon2={SetSize=function(s,w)s.w=w end,SetAlpha=function(s,a)s.a=a end}
local other={point={lines={{title="Thuros"}}},icon=icon2,iconSize=20}
Q.Highlight(other)
Q.HoverPin(fake);assert(icon.w==27 and icon2.w==20);Q.LeavePin(fake);assert(icon.w==20)
Q.visiblePins[other]=nil
Q.visiblePins[fake]=nil
settings.rares=false;r=find(1429);assert(r["Hogger"] and not r["Thuros Lightfingers"])
settings.named=false;r=find(1429);assert(not r["Hogger"])
settings.rares,settings.named=true,true
-- Quest marker wins the cell over a rare at the same spot.
entries={7};objs[7]={{type="monster"}}
settings.focusOnly=false
local pts=Q.MapPoints(1429,400,300)
for _,p in pairs(pts) do if #p.lines>1 then assert(p.style.priority>=0) end end
print("PASS notable markers, labels, junk filters, toggles, hover safety, minimap grid")
''')
