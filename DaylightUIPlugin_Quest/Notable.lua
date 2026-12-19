local _, Q = ...
local npcs, ranks = Q.npcs, Q.ranks
local byMap = {}
local byNpc = {} -- rare npcID -> its spawn rows
local indexing, indexed


local function level(id)
    local low, high = npcs.minLevel(id) or 0, npcs.maxLevel(id) or 0
    if low <= 0 then return nil end
    if high > low then return ("Level %d-%d"):format(low, high) end
    return "Level " .. low
end

-- Rares by rank. Named elites: hostile, no services, and only one or two world spawns.
local function index(id)
    local rank = npcs.rank(id)
    if rank ~= ranks.RARE and rank ~= ranks.RARE_ELITE and rank ~= ranks.ELITE then return end
    local spots = {}
    for area, points in pairs(npcs.spawns(id) or {}) do
        local map = Q.MapFor(area)
        for _, p in ipairs(points) do
            -- Negative coordinates are inside an instance.
            if map and p[1] >= 0 and p[1] <= 100 and p[2] >= 0 and p[2] <= 100 then
                spots[#spots + 1] = { map, p[1] / 100, p[2] / 100 }
            end
        end
    end
    if #spots == 0 then return end
    local kind = rank == ranks.RARE_ELITE and "rareelite" or "rare"
    local name = npcs.name(id) or "?"
    if name:find("Dummy") then return end
    if rank == ranks.ELITE then
        if #spots > 2 or (npcs.npcFlags(id) or 0) ~= 0 or npcs.friendlyToFaction(id) then return end
        -- Levelless elites are event placeholders (Azuregos in Elwynn).
        if (npcs.minLevel(id) or 0) <= 0 then return end
        kind = "named"
    end
    local entry = { kind = kind, name = name, level = level(id), npc = id }
    local rows = {}
    for _, s in ipairs(spots) do
        local list = byMap[s[1]] or {}
        byMap[s[1]] = list
        local row = { entry, s[2], s[3], s[1] }
        list[#list + 1] = row
        rows[#rows + 1] = row
    end
    if kind ~= "named" then byNpc[id] = rows end
end

function Q.IndexNotable()
    if indexing or indexed then return end
    indexing = true
    local ids = npcs.GetAllIds()
    local cursor = 1
    local function batch()
        for i = cursor, math.min(cursor + 299, #ids) do index(ids[i]) end
        cursor = cursor + 300
        if cursor <= #ids then
            C_Timer.After(0, batch)
        else
            indexed, indexing = true, false
            Q.Refresh()
        end
    end
    C_Timer.After(0, batch)
end

-- Rares seen up close: npcID -> { time, row }. The row is the spawn point it's at.
-- Only what's near us can be seen: nameplates, target, mouseover, the combat log,
-- and vignettes where the server sends them.
Q.RARE_MEMORY = 300
local up = {}

local function npcOf(guid)
    if type(guid) ~= "string" then return nil end
    local id = guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)")
    return id and tonumber(id)
end

-- The spawn point nearest the rare: the vignette's spot when we have one, else ours.
local function nearestRow(rows, vignette)
    local best, bestD
    for _, row in ipairs(rows) do
        local pos
        if vignette and C_VignetteInfo and C_VignetteInfo.GetVignettePosition then
            pos = C_VignetteInfo.GetVignettePosition(vignette, row[4])
        end
        pos = pos or C_Map.GetPlayerMapPosition(row[4], "player")
        if pos then
            local x, y = pos:GetXY()
            local d = (x - row[2]) ^ 2 + (y - row[3]) ^ 2
            if not bestD or d < bestD then best, bestD = row, d end
        end
    end
    return best
end

-- Back to silver once it's gone unseen long enough. Each sighting pushes that back.
local function expire(id)
    local now = up[id]
    if not now then return end
    local left = Q.RARE_MEMORY - (GetTime() - now.time)
    if left > 0 then
        C_Timer.After(left + 1, function() expire(id) end)
    else
        up[id] = nil
        Q.Refresh()
    end
end

local function seen(guid, vignette)
    local id = npcOf(guid)
    local rows = id and byNpc[id]
    if not rows then return end
    local row = nearestRow(rows, vignette)
    if not row then return end
    local was = up[id]
    up[id] = { time = GetTime(), row = row }
    if was and was.row == row then return end
    Q.Refresh()
    if not was then expire(id) end
end

local function died(guid)
    local id = npcOf(guid)
    if id and up[id] then up[id] = nil; Q.Refresh() end
end

local function unit(u)
    local guid = UnitGUID(u)
    if not guid then return end
    if UnitIsDead(u) then died(guid) else seen(guid) end
end

local watch = CreateFrame("Frame")
for _, event in ipairs({ "NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT",
    "COMBAT_LOG_EVENT_UNFILTERED", "VIGNETTES_UPDATED", "VIGNETTE_MINIMAP_UPDATED" }) do
    pcall(watch.RegisterEvent, watch, event)
end
watch:SetScript("OnEvent", function(_, event, arg)
    if not (indexed and Q.module and Q.module.enabled and Q.module.db.rares) then return end
    if event == "COMBAT_LOG_EVENT_UNFILTERED" then
        local _, sub, _, source, _, _, _, dest = CombatLogGetCurrentEventInfo()
        if sub == "UNIT_DIED" or sub == "PARTY_KILL" then died(dest)
        else seen(source); seen(dest) end
    elseif event == "NAME_PLATE_UNIT_ADDED" then unit(arg)
    elseif event == "PLAYER_TARGET_CHANGED" then unit("target")
    elseif event == "UPDATE_MOUSEOVER_UNIT" then unit("mouseover")
    elseif C_VignetteInfo and C_VignetteInfo.GetVignettes then
        for _, v in ipairs(C_VignetteInfo.GetVignettes() or {}) do
            local info = C_VignetteInfo.GetVignetteInfo(v)
            if info and info.objectGUID then
                if info.isDead then died(info.objectGUID) else seen(info.objectGUID, v) end
            end
        end
    end
end)

function Q.Notable(map, settings, add)
    if not (settings.rares or settings.named) then return end
    Q.IndexNotable()
    for _, row in ipairs(byMap[map] or {}) do
        local e = row[1]
        if settings[e.kind == "named" and "named" or "rares"] then
            local now = up[e.npc]
            if now and now.row == row and GetTime() - now.time < Q.RARE_MEMORY then
                local mins = math.floor((GetTime() - now.time) / 60)
                add(e.kind .. "up", row[2], row[3], nil, e.name, e.level,
                    mins < 1 and "Seen just now" or ("Seen %d min ago"):format(mins))
            else
                add(e.kind, row[2], row[3], nil, e.name, e.level)
            end
        end
    end
end
