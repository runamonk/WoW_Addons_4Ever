local _, Q = ...
local log = C_QuestLog
local db = Q.db

local function activeQuests()
    local active = {}
    for i = 1, log.GetNumQuestLogEntries() do
        local info = log.GetInfo(i)
        if info and not info.isHeader and not info.isHidden and info.questID and info.questID > 0 then
            active[info.questID] = info.title or ""
        end
    end
    -- A collapsed header can hide watched quests from the log walk.
    if log.GetNumQuestWatches and log.GetQuestIDForQuestWatchIndex then
        for i = 1, log.GetNumQuestWatches() do
            local id = log.GetQuestIDForQuestWatchIndex(i)
            if id and not active[id] then active[id] = "" end
        end
    end
    return active
end

local function focusedQuest()
    local st = C_SuperTrack
    local id = st and st.GetSuperTrackedQuestID and st.GetSuperTrackedQuestID()
    if id and id > 0 then return id end
    -- A waypoint replaces the selected quest: ours from a marker click, or DaylightUI's.
    if st and st.IsSuperTrackingUserWaypoint and st.IsSuperTrackingUserWaypoint() then
        local mine, now = Q.waypoint, C_Map.GetUserWaypoint and C_Map.GetUserWaypoint()
        if mine and now and now.uiMapID == mine.map and math.abs(now.position.x - mine.x) < 1e-4
            and math.abs(now.position.y - mine.y) < 1e-4 then
            return mine.quest
        end
        local mod = DaylightUI:GetModule("Quests")
        local route = mod and mod.enabled and mod.ns and mod.ns.Route
        return route and route.quest
    end
end

-- Is this spot the waypoint a marker click set, and still the one followed?
function Q.IsWaypoint(map, x, y)
    local mine, st = Q.waypoint, C_SuperTrack
    if not (mine and map == mine.map and x == mine.x and y == mine.y) then return false end
    if not (st and st.IsSuperTrackingUserWaypoint and st.IsSuperTrackingUserWaypoint()) then return false end
    local now = C_Map.GetUserWaypoint and C_Map.GetUserWaypoint()
    return now ~= nil and now.uiMapID == mine.map and math.abs(now.position.x - mine.x) < 1e-4
        and math.abs(now.position.y - mine.y) < 1e-4
end

-- Is this the quest area or turn-in marker of the quest picked in the tracker?
-- The game's own pins showed that, and they're hidden now.
function Q.IsPicked(point)
    local st = C_SuperTrack
    local id = st and st.GetSuperTrackedQuestID and st.GetSuperTrackedQuestID()
    if not (id and id > 0) or (point.style ~= Q.art.area and point.style ~= Q.art.turnin) then return false end
    for _, line in ipairs(point.lines) do
        if line.id == id then return true end
    end
    return false
end

-- Click a marker: the game's waypoint goes there and DaylightUI's arrow follows it.
-- pick: set for the picked quest (Q.PickWaypoint), which stays the pick, so the
-- game keeps following the quest and the tracker's icon stays on.
local hinted
function Q.SetWaypoint(point, map, pick)
    local st = C_SuperTrack
    if not (map and C_Map.SetUserWaypoint and UiMapPoint and st and st.SetSuperTrackedUserWaypoint) then return end
    if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(map) then return end
    -- The marker followed already: a second click takes the waypoint off. One
    -- from a picked quest unpicks it too, or the pick would put it back.
    local mine = Q.waypoint
    local same = mine and mine.map == map and mine.x == point.x and mine.y == point.y
    if not pick and same and (Q.IsWaypoint(map, point.x, point.y) or mine.picked and Q.WaypointFollowed()) then
        Q.waypoint = nil
        if C_Map.ClearUserWaypoint then C_Map.ClearUserWaypoint() end
        if mine.picked and st.SetSuperTrackedQuestID then st.SetSuperTrackedQuestID(0) end
        print("Quest Assistant: waypoint cleared.")
        return Q.Refresh()
    end
    -- Keep the focused quest's objectives, or switch to the clicked quest if it's in the log.
    local keep = focusedQuest()
    for _, line in ipairs(point.lines) do
        if line.id and log.GetLogIndexForQuestID and log.GetLogIndexForQuestID(line.id) then keep = line.id; break end
    end
    if pick then
        Q.waypoint = { map = map, x = point.x, y = point.y, quest = pick, picked = true }
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map, point.x, point.y))
        return Q.Refresh()
    end
    Q.waypoint = { map = map, x = point.x, y = point.y, quest = keep }
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map, point.x, point.y))
    st.SetSuperTrackedUserWaypoint(true)
    print(("Quest Assistant: waypoint set to %s (%.1f, %.1f)."):format(point.lines[1].title, point.x * 100, point.y * 100))
    -- Our own waypoint pin shows the way already; the hint is for without it.
    if not hinted and not Q.module.db.waypointPin and DaylightUI:Get("Quests", "nav.arrow") ~= true then
        hinted = true
        print("Quest Assistant: turn on Quest Tracker > Navigation > Arrow to the nearest objective in DaylightUI to see the arrow.")
    end
    Q.Refresh()
end

-- Is the map's waypoint the one we set? (map, x, y as stored, the client may round.)
local function stillMine(mine)
    local now = C_Map.GetUserWaypoint and C_Map.GetUserWaypoint()
    return mine ~= nil and now ~= nil and now.uiMapID == mine.map and math.abs(now.position.x - mine.x) < 1e-4
        and math.abs(now.position.y - mine.y) < 1e-4
end

-- Followed: the game follows the waypoint, or it's ours on the quest still picked.
function Q.WaypointFollowed()
    local st = C_SuperTrack
    if st and st.IsSuperTrackingUserWaypoint and st.IsSuperTrackingUserWaypoint() then return true end
    local mine = Q.waypoint
    local id = st and st.GetSuperTrackedQuestID and st.GetSuperTrackedQuestID()
    return mine ~= nil and mine.picked == true and id == mine.quest and stillMine(mine)
end

-- A quest picked (its icon in the tracker): a waypoint on its quest area or
-- turn-in marker on this map, as a marker click puts it. Unpicked, handed in or
-- abandoned, ours comes down. Not with DaylightUI's own quest marker on, which
-- pins the picked quest itself.
local lastPick
function Q.PickWaypoint()
    local st = C_SuperTrack
    local id = st and st.GetSuperTrackedQuestID and st.GetSuperTrackedQuestID() or 0
    if id == lastPick then return end
    lastPick = id
    if not Q.module.db.pickWaypoint or DaylightUI:Get("Quests", "nav.marker") == true then return end
    if id <= 0 then
        -- Not when the waypoint itself took over the follow: it's wanted then.
        if st.IsSuperTrackingUserWaypoint and st.IsSuperTrackingUserWaypoint() then return end
        local mine = Q.waypoint
        if mine and mine.picked and stillMine(mine) and C_Map.ClearUserWaypoint then
            Q.waypoint = nil
            C_Map.ClearUserWaypoint()
        end
        return
    end
    local map = C_Map.GetBestMapForUnit("player")
    if not map then return end
    local best
    for _, point in pairs(Q.MapPoints(map)) do
        if Q.IsPicked(point) and (not best or point.style.priority > best.style.priority) then best = point end
    end
    if not best then return end
    Q.SetWaypoint(best, map, id)
    local mine = Q.waypoint
    if not (mine and mine.picked and mine.quest == id and C_Map.ClearUserWaypoint) then return end

    -- Match Daylight's 20-yard arrival distance, even with minimap pins off.
    C_Timer.NewTicker(0.5, function(timer)
        if Q.waypoint ~= mine or st.GetSuperTrackedQuestID() ~= id or not stillMine(mine) then return timer:Cancel() end
        if C_Map.GetBestMapForUnit("player") ~= mine.map then return end
        local pos = C_Map.GetPlayerMapPosition(mine.map, "player")
        if not pos or DaylightUI.IsSecret(pos.x) or DaylightUI.IsSecret(pos.y) then return end
        local w, h = Q.MapYards(mine.map)
        if not w or not h or w <= 0 or h <= 0 then return end
        if ((pos.x - mine.x) * w)^2 + ((pos.y - mine.y) * h)^2 <= 20^2 then
            timer:Cancel()
            Q.waypoint = nil
            C_Map.ClearUserWaypoint()
            Q.Refresh()
        end
    end)
end

local function objectives(id, put)
    local list = log.GetQuestObjectives(id) or {}
    local groups = db.objectives(id)
    local unfinished = #list == 0
    local seen = {}
    for index, obj in ipairs(list) do
        -- Count finished lines too: the second kill remains the second kill.
        local kind = obj.type or "event"
        seen[kind] = (seen[kind] or 0) + 1
        if not obj.finished then
            unfinished = true
            Q.Objective(id, groups, kind, seen[kind], function(map, x, y, source)
                put(kind, map, x, y, source, obj.text, index)
            end)
        end
    end
    for _, extra in ipairs(db.extraObjectives(id) or {}) do
        local index = extra[4] or 0
        local obj = list[index]
        if (index == 0 and unfinished) or (obj and not obj.finished) then
            Q.ExtraObjective(extra, function(map, x, y, source)
                put(obj and obj.type or "event", map, x, y, source, extra[3] or obj and obj.text, index)
            end)
        end
    end
end

local function readyForTurnIn(id)
    local ready = log.ReadyForTurnIn and log.ReadyForTurnIn(id)
    if ready == nil then ready = log.IsComplete(id) end
    return ready
end

-- A quest's level: the log's, else the database's. nil when neither knows.
function Q.QuestLevel(id, info)
    if not info then
        local index = log.GetLogIndexForQuestID and log.GetLogIndexForQuestID(id)
        info = index and log.GetInfo(index)
    end
    local level = info and info.level
    if not level or level <= 0 then level = db.questLevel(id) end
    if level and level > 0 then return level end
end

function Q.BadgeLine(id, ready)
    if ready == nil then ready = readyForTurnIn(id) end
    local index = log.GetLogIndexForQuestID and log.GetLogIndexForQuestID(id)
    local info = index and log.GetInfo(index)
    local title = info and info.title or log.GetTitleForQuestID and log.GetTitleForQuestID(id)
    title = title or db.name(id) or ("Quest " .. id)
    local level = Q.QuestLevel(id, info)
    if level and level > 0 then title = ("[%d] %s"):format(level, title) end
    return { id = id, title = title, ready = ready }
end

-- Use the watch list even when the tracker only shows the player's current zone.
function Q.ContinentPoints(continent)
    local points, names, zones = {}, {}, {}
    local zoneType = Enum.UIMapType.Zone
    for _, zone in ipairs(C_Map.GetMapChildrenInfo(continent, zoneType, true) or {}) do
        names[zone.name] = zone.mapID
        zones[zone.mapID] = zone.name
    end
    for i = 1, log.GetNumQuestWatches() do
        local id = log.GetQuestIDForQuestWatchIndex(i)
        if id then
            local ready = readyForTurnIn(id)
            local map = GetQuestUiMapID and GetQuestUiMapID(id, true)
            local zone = map and map > 0 and C_Map.GetMapInfo(map)
            while zone and zone.mapType > zoneType and (zone.parentMapID or 0) > 0 do
                zone = C_Map.GetMapInfo(zone.parentMapID)
            end
            map = zone and zone.mapType == zoneType and zone.mapID or nil
            if not map and ready and db.Exists(id) then
                Q.Givers(db.finishedBy(id), function(dest) map = map or dest end)
            end
            if not map then map = Q.MapFor(db.zoneOrSort(id)) end
            if not map and log.GetHeaderIndexForQuest then
                local header = log.GetHeaderIndexForQuest(id)
                local info = header and log.GetInfo(header)
                map = info and names[info.title]
            end
            if zones[map] then
                if not points[map] then
                    local left, right, top, bottom = C_Map.GetMapRectOnMap(map, continent)
                    if left and right > left and bottom > top then
                        points[map] = { zone = zones[map], mapID = map, lines = {}, x = (left + right) / 2, y = (top + bottom) / 2 }
                    end
                end
                local point = points[map]
                if point then
                    point.lines[#point.lines + 1] = Q.BadgeLine(id, ready)
                    if ready then point.ready = true end
                end
            end
        end
    end
    return points
end

-- world: drawing the world map, where our quest areas stand in for the game's pins.
function Q.Collect(map, settings, world, add)
    local active = activeQuests()
    local focus = settings.focusOnly and (Q.preview or focusedQuest())
    if focus and not active[focus] and log.IsOnQuest and log.IsOnQuest(focus) then active[focus] = "" end
    local native = {}
    for _, pin in ipairs(log.GetQuestsOnMap(map) or {}) do
        if pin.questID and pin.x and pin.y then native[pin.questID] = pin end
    end
    -- The game shades kill and loot areas itself while "Quest objectives on the map" is on.
    local poi = not (GetCVarBool and GetCVarBool("questPOI") == false)
    -- Our marker at the game's spot for each quest under way, like its own pins
    -- (hidden, WorldMap.lua) but grouped when they overlap and with the level.
    -- Also with the game's quest POIs off (they take its waypoint arrow on the
    -- minimap with them), so ours do the whole job then.
    local areas = world
    -- Kill and loot markers are covered by the game's areas, or on the world
    -- map by ours.
    local covered = settings.hideCovered and (poi or areas)
    if world then Q.areaSpots = {} end
    local count, missing = 0, 0
    for id, title in pairs(active) do
        count = count + 1
        local quest = db.Exists(id)
        if not quest then missing = missing + 1 end
        if title == "" then title = db.name(id) or ("Quest " .. id) end
        local ready = readyForTurnIn(id)
        local selected = not settings.focusOnly or id == focus
        local showObjectives = not ready and selected and settings.objectives
        local placed = false
        local kills
        local function put(kind, zone, x, y, source, text, index)
            if zone ~= map then return end
            if kind ~= "incomplete" then placed = true end
            if covered and native[id] then
                if kind == "item" then return end
                if kind == "monster" then
                    -- Keep a pin only if this objective has one spot on the map.
                    kills = kills or {}
                    if kills[index] == nil then kills[index] = { x, y, source, text }
                    else kills[index] = false end
                    return
                end
            end
            add(kind, x, y, id, title, source, text, index)
        end
        if quest and (ready and settings.turnins or not ready and selected and settings.incomplete) then
            Q.Givers(db.finishedBy(id), function(zone, x, y, name)
                put(ready and "turnin" or "incomplete", zone, x, y, name)
            end)
        end
        if showObjectives and quest then objectives(id, put) end
        for index, spot in pairs(kills or {}) do
            if spot then add("monster", spot[1], spot[2], id, title, spot[3], spot[4], index) end
        end
        local pin = native[id]
        if areas and pin and not ready then
            add("area", pin.x, pin.y, id, title, nil, nil)
            -- Where its mobs and items are, for the area drawn on hover (WorldMap.lua).
            if quest then
                -- The game's spot too: whether it has its own area there is asked at it.
                local spots, seen = { pin = pin }, {}
                objectives(id, function(_, zone, x, y)
                    local key = zone == map and math.floor(x * 100) + math.floor(y * 100) * 101
                    if key and not seen[key] then
                        seen[key] = true
                        spots[#spots + 1] = { x, y }
                    end
                end)
                Q.areaSpots[id] = spots
            end
        end
        if not placed and pin and (ready and settings.turnins or showObjectives and not areas) then
            put(ready and "turnin" or "event", map, pin.x, pin.y, "Quest map location")
        end
    end
    if settings.available then Q.Available(map, active, settings, add) end
    return count, missing
end
