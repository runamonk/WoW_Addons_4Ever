from qa_new import *
exec("l.execute(b'''"+src[src.index('local q={}'):src.index("l.execute(b'''\ndrain()")])
# Load Notable.lua again with a CreateFrame that keeps its event handler.
l.execute(b'''
local real = CreateFrame
function CreateFrame() local f = { RegisterEvent = function() end, SetScript = function(s, n, fn) s[n] = fn end }
  rareFrame = f; return f end
''')
l.execute((a/'Notable.lua').read_bytes(), a.name.encode(), l.globals().Q, name='Notable.lua')
l.execute(b'''
drain()
settings.available=false; Q.module.enabled=true
now=1000; function GetTime() return now end
-- Timers that respect their delay, run by tick().
local timers={}
C_Timer.After=function(d,f) timers[#timers+1]={at=now+d,f=f} end
local function tick()
 local ran repeat ran=false
  for i,t in ipairs(timers) do if t.at<=now then table.remove(timers,i); t.f(); ran=true; break end end
 until not ran
end
local px, py = 0, 0
C_Map.GetPlayerMapPosition=function(m) if m==1429 then return {GetXY=function() return px,py end} end end
local guid, dead
function UnitGUID() return guid end
function UnitIsDead() return dead end
local fire=rareFrame.OnEvent
-- Thuros Lightfingers (61): his spawn points in Elwynn.
local spots={}
for _,p in pairs(Q.MapPoints(1429,4000,4000)) do
 for _,line in ipairs(p.lines) do if line.title=="Thuros Lightfingers" then spots[#spots+1]={p.x,p.y} end end
end
assert(#spots>=2, "Thuros has several spawns")
local function state()
 local green, silver, text = 0, 0
 for _,p in pairs(Q.MapPoints(1429,4000,4000)) do
  for _,line in ipairs(p.lines) do if line.title=="Thuros Lightfingers" then
   if line.label:find("up") then green=green+1; text=line.text; gx,gy=p.x,p.y else silver=silver+1 end
  end end
 end
 return green, silver, text
end
assert(state()==0)
-- Nameplate shows up while we stand next to his second spawn.
px,py=spots[2][1]+0.002,spots[2][2]; guid="Creature-0-1-2-3-61-0000ABCD"; dead=false
fire(rareFrame,"NAME_PLATE_UNIT_ADDED","nameplate1")
local g,s,t=state(); assert(g==1 and s==#spots-1, "only the nearest spawn turns green")
assert(math.abs(gx-spots[2][1])<1e-6 and t=="Seen just now")
local lbl; for _,p in pairs(Q.MapPoints(1429,4000,4000)) do for _,line in ipairs(p.lines) do if line.title=="Thuros Lightfingers" and line.label:find("up") then lbl=line.label end end end
assert(lbl:find("^Rare, up") or lbl:find("^Rare elite, up"), lbl)
now=now+130; g,s,t=state(); assert(t=="Seen 2 min ago", t)
-- Seen again at another spawn: the green star moves.
px,py=spots[1][1],spots[1][2]; fire(rareFrame,"PLAYER_TARGET_CHANGED")
g,s=state(); assert(g==1 and math.abs(gx-spots[1][1])<1e-6)
-- Its corpse on mouseover: back to silver.
dead=true; fire(rareFrame,"UPDATE_MOUSEOVER_UNIT"); assert(state()==0); dead=false
-- A secret GUID is skipped, not read.
issecretvalue=function(v) return v=="SECRET" end
guid="SECRET"; fire(rareFrame,"PLAYER_TARGET_CHANGED"); assert(state()==0)
guid="Creature-0-1-2-3-61-0000ABCD"
-- A vignette: placed by its own position, and dead when it says so.
local vdead=false
C_VignetteInfo={GetVignettes=function() return {"v1"} end,
 GetVignetteInfo=function() return {objectGUID=guid,isDead=vdead} end,
 GetVignettePosition=function(v,m) return {GetXY=function() return spots[3] and spots[3][1] or spots[1][1], spots[3] and spots[3][2] or spots[1][2] end} end}
px,py=0,0; fire(rareFrame,"VIGNETTES_UPDATED")
local want=spots[3] or spots[1]; g=state(); assert(g==1 and math.abs(gx-want[1])<1e-6, "vignette position wins")
vdead=true; fire(rareFrame,"VIGNETTES_UPDATED"); assert(state()==0)
C_VignetteInfo=nil
-- Expiry: kept alive by sightings, gone 5 min after the last.
px,py=spots[1][1],spots[1][2]
fire(rareFrame,"NAME_PLATE_UNIT_ADDED","nameplate1"); assert(state()==1)
now=now+200; fire(rareFrame,"NAME_PLATE_UNIT_ADDED","nameplate1")
now=now+150; tick(); assert(state()==1, "still fresh from the second sighting")
now=now+200; tick(); assert(state()==0, "expired 5 min after the last sighting")
-- Named elites and other mobs are ignored; rares off means no tracking.
guid="Creature-0-1-2-3-448-0000ABCD"; fire(rareFrame,"PLAYER_TARGET_CHANGED")
for _,p in pairs(Q.MapPoints(1429,4000,4000)) do for _,line in ipairs(p.lines) do assert(not line.label:find("up")) end end
settings.rares=false; guid="Creature-0-1-2-3-61-0000ABCD"; fire(rareFrame,"PLAYER_TARGET_CHANGED"); settings.rares=true
assert(state()==0)
io.write("PASS rare seen: nearest spawn green, moves, death and corpse reset, 5 min expiry, named and toggle ignored\\n")
''')
