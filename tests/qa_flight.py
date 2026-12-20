import sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).parent / 'quest-lua'))
from lupa.lua51 import LuaRuntime
l = LuaRuntime(encoding=None)
src = (pathlib.Path(__file__).resolve().parent.parent / 'DaylightUIPlugin_Misc' / 'FlightQuests.lua').read_bytes()
l.execute(b'''
frames = {}
local function obj()
  local o = { shown = false }
  return setmetatable(o, { __index = function(t, k)
    if k == "title" then return nil end
    if k == "Show" then return function(s) s.shown = true end end
    if k == "Hide" then return function(s) s.shown = false end end
    if k == "IsShown" then return function(s) return true end end
    if k == "GetFrameLevel" then return function() return 5 end end
    if k == "SetText" then return function(s, v) s.text = v end end
    if k == "SetPoint" then return function(s, _, a, _, x, y) s.anchor = a;s.dx=x;s.dy=y end end
    if k == "GetEffectiveScale" then return function()return 1 end end
    if k == "GetCenter" then return function(s)return s.x,s.y end end
    if k == "GetWidth" or k == "GetHeight" then return function()return 20 end end
    if k == "GetLeft" or k == "GetBottom" then return function()return 0 end end
    if k == "GetRight" or k == "GetTop" then return function()return 400 end end
    if k == "SetScript" then return function(s, n, f) s[n] = f end end
    if k == "CreateTexture" or k == "CreateFontString" then return function() return obj() end end
    return function() end
  end })
end
function CreateFrame() local f = obj(); frames[#frames + 1] = f; return f end
DaylightUI = { RegisterModule = function() end,
  GetModule = function() return { enabled = true, db = { on = true, zones = true } } end }
C_Timer = { After = function(_, f) f() end }
function geterrorhandler() return error end
function GetTaxiMapID() return 1464 end
TaxiFrame = obj()
-- Barrens (10) fills the continent; Durotar (20) is a corner with no flight point.
local zones = { [10] = { mapID = 10, name = "Barrens", mapType = 3, parentMapID = 1 },
                [20] = { mapID = 20, name = "Durotar", mapType = 3, parentMapID = 1 } }
C_Map = {
  GetBestMapForUnit = function() return 10 end,
  GetMapInfo = function(m) return zones[m] or (m == 1 and { mapType = 2 }) end,
  GetMapInfoAtPosition = function() return zones[10] end,
  GetMapChildrenInfo = function() return { zones[10], zones[20] } end,
  GetMapRectOnMap = function(m) if m == 10 then return 0, 1, 0, 1 end return 0, 0.1, 0, 0.1 end,
}
local function pos(x, y) return { GetXY = function() return x, y end } end
C_TaxiMap = {
  GetAllTaxiNodes = function() return { { slotIndex = 1, nodeID = 1 }, { slotIndex = 2, nodeID = 2 }, { slotIndex = 3, nodeID = 3 } } end,
  GetTaxiNodesForMap = function() return { { nodeID = 1, position = pos(.1, .1) }, { nodeID = 2, position = pos(.5, .55) }, { nodeID = 3, position = pos(.9, .85) } } end,
}
for i = 1, 3 do _G["TaxiButton" .. i] = obj() end
TaxiButton1.x,TaxiButton1.y=50,50
TaxiButton2.x,TaxiButton2.y=150,200
TaxiButton3.x,TaxiButton3.y=184,188
-- Log: 1 active with a spot near FP2, 2 active with no spot (Barrens), 3 ready near FP3,
-- 4 active filed under Durotar with no spot (no flight point there).
local log = { { isHeader = true, title = "Barrens" }, { questID = 1 }, { questID = 2 }, { questID = 3 },
              { isHeader = true, title = "Durotar" }, { questID = 4 } }
C_QuestLog = {
  GetNumQuestLogEntries = function() return #log end,
  GetInfo = function(i) return log[i] end,
  ReadyForTurnIn = function(id) return id == 3 end,
  GetQuestsOnMap = function(m) if m == 10 then return { { questID = 1, x = .52, y = .5 }, { questID = 3, x = .88, y = .9 } } end return {} end,
}
''')
l.execute(src)
l.execute(b'''
local ev = frames[1]; ev.OnEvent()
local by = {}
for _, f in ipairs(frames) do
  if f.shown and rawget(f, "quests") then
    local fp = rawget(f, "anchor")
    while fp and rawget(fp, "quests") do fp = rawget(fp, "anchor") end
    for i = 1, 3 do if _G["TaxiButton" .. i] == fp then by[#by + 1] = { fp = i, ids = table.concat(f.quests, ",") } end end
  end
end
table.sort(by, function(a, b) return a.fp < b.fp or (a.fp == b.fp and a.ids < b.ids) end)
local got = {}
for _, b in ipairs(by) do got[#got + 1] = b.fp .. ":" .. b.ids end
got = table.concat(got, " ")
io.write("badges ", got, "\\n")
-- FP2 gets quest 1 (spot) and quest 2 (zone middle .5,.5 is nearest FP2); FP3 gets turn-in 3; quest 4 nowhere; FP1 nothing.
assert(got == "2:1,2 3:3", got)
local function checkPositions()
 local occupied={TaxiButton1,TaxiButton2,TaxiButton3}
 for _,f in ipairs(frames) do
  if f.shown and rawget(f,"quests") then
   local x,y=f.anchor.x+f.dx,f.anchor.y+f.dy
   assert(x>=9 and x<=391 and y>=9 and y<=391)
   for _,r in ipairs(occupied) do assert(math.abs(x-r.x)>=22 or math.abs(y-r.y)>=22,"overlap") end
   occupied[#occupied+1]={x=x,y=y}
  end
 end
 assert(#occupied==5)
end
checkPositions()
local shown={}
local flightModule=DaylightUI.GetModule()
local turnIn=TaxiButton3
DaylightUI.GetModule=function(_,name)
 if name=="FlightQuests" then return flightModule end
 assert(name=="QuestAssistant")
 return {enabled=true,ShowFlightList=function(pin,ids,title,glow)
  assert(glow.shown and glow.anchor==(title=="Turn in" and turnIn or TaxiButton2))
  assert(pin.quests==ids);shown[title]=table.concat(ids,",")
 end}
end
for _,f in ipairs(frames) do if f.shown and rawget(f,"quests") then f:OnEnter() end end
assert(shown["Turn in"]=="3" and shown["Quests here"]=="1,2")
turnIn=TaxiButton2
C_QuestLog.GetQuestsOnMap=function()return {{questID=3,x=.5,y=.5}} end
ev.OnEvent()
local count=0
for _,f in ipairs(frames) do
 if f.shown and rawget(f,"quests") then f:OnEnter();count=count+1 end
end
assert(count==2)
checkPositions()
TaxiButton2.x,TaxiButton2.y=10,10
ev.OnEvent();checkPositions()
io.write("PASS crowded flight points, paired badges and map edges stay clear\\n")
io.write("PASS adjacent and stacked badges highlight their assigned flight point\\n")
io.write("PASS one flight point per quest, zone-middle fallback, turn-in kept, no-flight-point zone skipped\\n")
''')
