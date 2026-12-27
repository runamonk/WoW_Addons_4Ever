local addon, Q = ...
local db = GetLibQuestieDB and GetLibQuestieDB(6, addon)
if not db then
    print("Quest Assistant requires QuestieDB for Forever (API 6).")
    return
end
Q.db = db.Quest
Q.npcs = db.Npc
Q.objects = db.Object
Q.npcFlags = db.Enum.npcFlags
Q.ranks = db.Enum.npcRanks
Q.sortKeys = db.Enum.sortKeys

-- QuestieDB ships these support tables as Lua source.
local function unpackTable(data)
    if type(data) == "table" then return data end
    return assert(loadstring(data))()
end

local zones = db.Support.Get("ZoneDB").private
local maps = unpackTable(zones.areaIdToUiMapId)
local overrides = unpackTable(zones.areaIdToUiMapIdOverride)
function Q.MapFor(area)
    local map = overrides[area] or maps[area]
    if map and map > 0 then return map end
end

local function locations(spawns, add)
    for area, points in pairs(spawns or {}) do
        local map = Q.MapFor(area)
        for _, p in ipairs(points) do
            if p[1] < 0 then
                local dungeon = zones.dungeons[area]
                for _, door in ipairs(dungeon and dungeon[4] or {}) do
                    local zone = Q.MapFor(door[1])
                    if zone then add(zone, door[2] / 100, door[3] / 100, "Dungeon entrance") end
                end
            elseif map and p[1] <= 100 and p[2] >= 0 and p[2] <= 100 then
                add(map, p[1] / 100, p[2] / 100)
            end
        end
    end
end

local function entity(source, id, add, side, rate)
    if side and source == db.Npc then
        local faction = source.friendlyToFaction(id)
        if faction and not faction:find(side, 1, true) then return end
    end
    local name = source.name(id) or (source == db.Npc and "NPC" or "Object")
    if rate then name = name .. (" • %.3g%% drop"):format(rate) end
    locations(source.spawns(id), function(map, x, y, note)
        add(map, x, y, note and (name .. " • " .. note) or name)
    end)
end

-- Every spawn of an object: add(map, x, y), x and y 0-1.
function Q.ObjectSpots(id, add) locations(db.Object.spawns(id), add) end

function Q.Givers(group, add, side)
    for _, id in ipairs(group[1] or {}) do entity(db.Npc, id, add, side) end
    for _, id in ipairs(group[2] or {}) do entity(db.Object, id, add) end
end

local rates
local corrections = db.Support.Get("QuestieItemDropCorrections").Era
local function itemDrops(id, add)
    local npcs = db.Item.npcDrops(id) or {}
    local objects = db.Item.objectDrops(id) or {}
    if #npcs > 0 and not rates then
        rates = unpackTable(db.Support.Get("QuestieClassicItemDrops").wowheadData)
    end
    local widespread = #npcs + #objects > 20 and db.Item.class(id) ~= db.Enum.itemClasses.QUEST
    for _, npc in ipairs(npcs) do
        local rate = corrections[id] and corrections[id][npc]
        if not rate or rate < 0 then rate = rates[id] and rates[id][npc] end
        -- Skip incidental drops of common crafting materials.
        if not widespread or (rate and rate >= 5) then
            entity(db.Npc, npc, add, nil, rate)
        end
    end
    for _, object in ipairs(objects) do entity(db.Object, object, add) end
end

function Q.Objective(id, groups, kind, index, add)
    if kind == "monster" then
        local mobs, credits = groups[1] or {}, groups[5] or {}
        local first = db.ObjectiveFirst.killCreditObjectiveFirst[id]
        local mob = mobs[first and index - #credits or index]
        local credit = credits[first and index or index - #mobs]
        if mob then entity(db.Npc, mob[1], add)
        elseif credit then
            for _, npc in ipairs(credit[1]) do entity(db.Npc, npc, add) end
        end
    elseif kind == "object" then
        local entry = groups[2] and groups[2][index]
        if entry then entity(db.Object, entry[1], add) end
    elseif kind == "item" then
        local entry = groups[3] and groups[3][index]
        if entry then itemDrops(entry[1], add) end
    elseif kind == "event" then
        local trigger = db.Quest.triggerEnd(id)
        if trigger then locations(trigger[2], add) end
    end
end

function Q.ExtraObjective(extra, add)
    locations(extra[1], add)
    for _, ref in ipairs(extra[5] or {}) do
        if ref[1] == "object" then entity(db.Object, ref[2], add)
        elseif ref[1] == "monster" then entity(db.Npc, ref[2], add)
        elseif ref[1] == "item" then itemDrops(ref[2], add) end
    end
end
