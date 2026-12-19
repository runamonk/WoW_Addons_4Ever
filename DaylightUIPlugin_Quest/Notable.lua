local _, Q = ...
local npcs, ranks = Q.npcs, Q.ranks
local byMap = {}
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
    local entry = { kind = kind, name = name, level = level(id) }
    for _, s in ipairs(spots) do
        local list = byMap[s[1]] or {}
        byMap[s[1]] = list
        list[#list + 1] = { entry, s[2], s[3] }
    end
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

function Q.Notable(map, settings, add)
    if not (settings.rares or settings.named) then return end
    Q.IndexNotable()
    for _, row in ipairs(byMap[map] or {}) do
        local e = row[1]
        if settings[e.kind == "named" and "named" or "rares"] then
            add(e.kind, row[2], row[3], nil, e.name, e.level)
        end
    end
end
