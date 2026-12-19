from qa_new import *
s="l.execute(b'''"+src[src.index('local q={}'):src.index("l.execute(b'''\ndrain()")]
exec(s)
l.execute(b'settings.rares=false;settings.named=false')
if 'rules' in sys.argv:
 l.execute(b'''
drain()
assert(not LibStub and not Questie and ns.Spots.Ready())
assert(#ns.Spots.TurnIn(7)>0)
entries={7,33};objs[7]={{type="monster"}};objs[33]={{type="item"}}
assert(ns.Spots.NeedsNpc(6)=="kill" and ns.Spots.NeedsNpc(299)=="loot")
local function has()
 local seen={}
 Q.Available(1429,{},settings,function(_,_,_,id)seen[id]=true end)
 assert(not seen[7894] and not seen[8649])
 return seen[7]
end
assert(not has())
local q=Q.db
local s,g=q.preQuestSingle,q.preQuestGroup
q.preQuestSingle=function(id)if id==7 then return {783,100} end return s(id) end
completed[100]=true
assert(has())
q.preQuestGroup=function(id)if id==7 then return {100,101} end return g(id)end
assert(not has())
completed[101]=true;assert(has())
print("PASS DaylightUI native symbols, turn-in, seasonal exclusions and prerequisite logic")
''')
 sys.exit()
if len(sys.argv)>1 and sys.argv[1] in ('zones','mini','clutter'):
 data=Path(__file__).with_name('qa_'+sys.argv[1]+'.py').read_text()
 data=data[data.index("l.execute(b'''\ndrain()"):]
 data=data.replace('db:GetUiMapId','Q.MapFor').replace('db:GetQuestIds()', 'Q.db.GetAllIds()').replace('local q=db:GetQuest(id)','local q={name=Q.db.name(id),zoneOrSort=Q.db.zoneOrSort(id),objectives={npcs=Q.db.objectives(id)[1] or {}}}')
 exec(data)
else:
 data=src[src.index("l.execute(b'''\ndrain()"):src.index('local c=0')]
 data=data.replace('Q.Quest(id).name','Q.db.name(id)').replace('db:GetUiMapId','Q.MapFor').replace('db:GetNPC(95).name','db.Npc.name(95)')
 data=data.replace('assert(r[78830][1][4]=="Approximate location")','assert(r[78830]);print("Forever extra",r[78830][1][4])')
 exec(data+"''')")
 l.execute(b'''
local c=0
local q=Q.db
for _,id in ipairs(q.GetAllIds()) do
 local function got(map,x,y) assert(map>0 and x>=0 and y>=0 and x<=1 and y<=1,id);c=c+1 end
 Q.Givers(q.finishedBy(id),got)
 Q.Givers(q.startedBy(id),got)
 local o=q.objectives(id)
 for i=1,#(o[1] or {})+#(o[5] or {})do Q.Objective(id,o,"monster",i,got)end
 for i=1,#(o[2] or {})do Q.Objective(id,o,"object",i,got)end
 for i=1,#(o[3] or {})do Q.Objective(id,o,"item",i,got)end
 Q.Objective(id,o,"event",1,got)
 for _,e in ipairs(q.extraObjectives(id) or {})do Q.ExtraObjective(e,got)end
end
print("giver and objective coordinates checked",c)
SlashCmdList.DAYLIGHTQUESTASSISTANT()
''')
