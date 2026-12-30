local _, Q = ...

-- The skill a herb or vein takes, as a line under the minimap's tooltip, in its
-- difficulty color: red when your skill is too low, then orange, yellow, green
-- and gray as it outgrows the node (Classic's bands: +25, +50, +100).
-- The game hands addons that tooltip's text as a secret, so the node can't be
-- read from it. It's found by where the cursor is instead: the nearest spawn
-- of a herb or vein (QuestieDB's) within a blip's reach.

-- The skill each node takes, by its English name. Classic's values; Demonsage and
-- Heavy Thorium Vein are Forever's own. Skill lines: Herbalism and Mining.
local HERB, MINE = 182, 186
local NODES = {
    ["Peacebloom"] = { HERB, 1 }, ["Wilted Peacebloom"] = { HERB, 1 }, ["Silverleaf"] = { HERB, 1 },
    ["Stunted Silverleaf"] = { HERB, 1 }, ["Earthroot"] = { HERB, 15 }, ["Mageroyal"] = { HERB, 50 },
    ["Briarthorn"] = { HERB, 70 }, ["Stranglekelp"] = { HERB, 85 }, ["Bruiseweed"] = { HERB, 100 },
    ["Wild Steelbloom"] = { HERB, 115 }, ["Grave Moss"] = { HERB, 120 }, ["Kingsblood"] = { HERB, 125 },
    ["Liferoot"] = { HERB, 150 }, ["Fadeleaf"] = { HERB, 160 }, ["Goldthorn"] = { HERB, 170 },
    ["Khadgar's Whisker"] = { HERB, 185 }, ["Wintersbite"] = { HERB, 195 }, ["Firebloom"] = { HERB, 205 },
    ["Purple Lotus"] = { HERB, 210 }, ["Arthas' Tears"] = { HERB, 220 }, ["Sungrass"] = { HERB, 230 },
    ["Blindweed"] = { HERB, 235 }, ["Ghost Mushroom"] = { HERB, 245 }, ["Gromsblood"] = { HERB, 250 },
    ["Golden Sansam"] = { HERB, 260 }, ["Dreamfoil"] = { HERB, 270 }, ["Mountain Silversage"] = { HERB, 280 },
    ["Plaguebloom"] = { HERB, 285 }, ["Icecap"] = { HERB, 290 }, ["Black Lotus"] = { HERB, 300 },
    ["Demonsage"] = { HERB, 300 },

    ["Copper Vein"] = { MINE, 1 }, ["Poor Copper Vein"] = { MINE, 1 }, ["Tin Vein"] = { MINE, 65 },
    ["Incendicite Mineral Vein"] = { MINE, 65 }, ["Silver Vein"] = { MINE, 75 },
    ["Ooze Covered Silver Vein"] = { MINE, 75 }, ["Lesser Bloodstone Deposit"] = { MINE, 75 },
    ["Iron Deposit"] = { MINE, 125 }, ["Ooze Covered Iron Deposit"] = { MINE, 125 },
    ["Indurium Mineral Vein"] = { MINE, 150 }, ["Gold Vein"] = { MINE, 155 }, ["Ooze Covered Gold Vein"] = { MINE, 155 },
    ["Mithril Deposit"] = { MINE, 175 }, ["Ooze Covered Mithril Deposit"] = { MINE, 175 },
    ["Truesilver Deposit"] = { MINE, 230 }, ["Ooze Covered Truesilver Deposit"] = { MINE, 230 },
    ["Dark Iron Deposit"] = { MINE, 230 }, ["Small Thorium Vein"] = { MINE, 245 },
    ["Ooze Covered Thorium Vein"] = { MINE, 245 }, ["Rich Thorium Vein"] = { MINE, 275 },
    ["Ooze Covered Rich Thorium Vein"] = { MINE, 275 }, ["Hakkari Thorium Vein"] = { MINE, 275 },
    ["Heavy Thorium Vein"] = { MINE, 300 }, ["Small Obsidian Chunk"] = { MINE, 305 },
    ["Large Obsidian Chunk"] = { MINE, 305 },
}
local SKILL_NAME = { [HERB] = "Herbalism", [MINE] = "Mining" }
Q.GatherNodes = NODES

-- How near the cursor a spawn counts, in minimap pixels: about a blip's size.
local REACH = 7

local function number(n)
    return type(n) == "number" and not DaylightUI.IsSecret(n)
end

-- Your rank in a skill line, 0 without it. C_SkillInfo, as Daylight UI's skills
-- page reads it; Forever has no GetNumSkillLines.
local function rank(skill)
    local C = C_SkillInfo
    if type(C) ~= "table" or type(C.GetNumSkillLines) ~= "function" then return 0 end
    for i = 1, C.GetNumSkillLines() do
        local s = C.GetSkillLineInfo(i)
        if s and s.skillID == skill and not s.isHeader then return s.rank or 0 end
    end
    return 0
end

-- The game's difficulty colors, its own values if the table is missing.
local BANDS = {
    { 0, "impossible", { 1, 0.13, 0.13 } }, { 25, "verydifficult", { 1, 0.5, 0.25 } },
    { 50, "difficult", { 1, 1, 0 } }, { 100, "standard", { 0.25, 0.75, 0.25 } },
    { math.huge, "trivial", { 0.5, 0.5, 0.5 } },
}
function Q.GatherColor(node, skillRank)
    local over = skillRank - node[2]
    for _, band in ipairs(BANDS) do
        if over < band[1] then
            local c = QuestDifficultyColors and QuestDifficultyColors[band[2]]
            if c then return c.r, c.g, c.b end
            return unpack(band[3])
        end
    end
end

-- Every herb and vein spawn on a map, { x, y, name }, built once per map. Waits
-- for QuestieDB's name index, built a little each frame from login.
local ready, byMap = false, {}
local function spawnsOn(map)
    if not ready then return nil end
    local list = byMap[map]
    if list then return list end
    list = {}
    for name in pairs(NODES) do
        for _, id in ipairs(Q.objects.IdsByName(name) or {}) do
            Q.ObjectSpots(id, function(m, x, y, note)
                if m == map and not note then list[#list + 1] = { x, y, name } end
            end)
        end
    end
    byMap[map] = list
    return list
end

local function buildIndex()
    local O = Q.objects
    if type(O.BuildNameIndexAsync) ~= "function" then
        ready = type(O.IdsByName) == "function"
        return
    end
    local co = coroutine.create(function() O.BuildNameIndexAsync(250) end)
    local ticker
    ticker = C_Timer.NewTicker(0, function()
        local ok, err = coroutine.resume(co)
        if not ok then ticker:Cancel(); geterrorhandler()(err) return end
        if coroutine.status(co) == "dead" then ticker:Cancel(); ready = true end
    end)
end

-- The map spot under the cursor, from the minimap's middle (you), its zoom and
-- turn, as Minimap.lua places its markers. Returns map, x, y and yards per pixel.
local function cursorSpot()
    local map = C_Map.GetBestMapForUnit("player")
    local r = Q.ViewRadius()
    if not number(map) or not number(r) or r <= 0 then return end
    local pos = C_Map.GetPlayerMapPosition(map, "player")
    local facing = GetCVarBool and GetCVarBool("rotateMinimap") and GetPlayerFacing() or 0
    if not pos or not number(pos.x) or not number(pos.y) or not number(facing) then return end
    local yardsX, yardsY = Q.MapYards(map)
    if not number(yardsX) or not number(yardsY) or yardsX <= 0 or yardsY <= 0 then return end
    local cx, cy = Minimap:GetCenter()
    local w, h = Minimap:GetWidth(), Minimap:GetHeight()
    local mx, my = GetCursorPosition()
    local s = Minimap:GetEffectiveScale()
    if not (number(cx) and number(mx) and w > 0 and h > 0) then return end
    local x, y = (mx / s - cx) / (w / 2), (my / s - cy) / (h / 2)
    -- Back from the minimap's turn to east and north (Minimap.lua turns them by facing).
    local c, sn = math.cos(facing), math.sin(facing)
    local east, north = x * c - y * sn, x * sn + y * c
    return map, pos.x + east * r / yardsX, pos.y - north * r / yardsY, yardsX, yardsY, 2 * r / w
end

-- The nodes under the cursor, nearest first, each name once.
function Q.GatherUnderCursor()
    local map, x, y, yardsX, yardsY, perPx = cursorSpot()
    local list = map and spawnsOn(map)
    if not list then return {} end
    local reach = REACH * perPx
    -- A map pin can sit on a potential spawn and trigger the same tooltip.
    local pin = C_Map.HasUserWaypoint and C_Map.HasUserWaypoint()
        and C_Map.GetUserWaypointPositionForMap and C_Map.GetUserWaypointPositionForMap(map)
    if pin and number(pin.x) and number(pin.y) and
        ((pin.x - x) * yardsX) ^ 2 + ((pin.y - y) * yardsY) ^ 2 <= reach ^ 2 then return {} end
    local near, seen = {}, {}
    for _, p in ipairs(list) do
        local d = math.sqrt(((p[1] - x) * yardsX) ^ 2 + ((p[2] - y) * yardsY) ^ 2)
        if d <= reach then near[#near + 1] = { d, p[3] } end
    end
    table.sort(near, function(a, b) return a[1] < b[1] end)
    local out, ranks = {}, {}
    for _, n in ipairs(near) do
        local name = n[2]
        local skill = NODES[name][1]
        ranks[skill] = ranks[skill] or rank(skill)
        if ranks[skill] > 0 and not seen[name] then
            seen[name] = true
            out[#out + 1] = name
        end
    end
    return out, ranks
end

-- Our line under the game's: "Herbalism 150", with the node's name in front
-- when more than one is under the cursor.
local function addLines(tip)
    if not (Q.module and Q.module.db.gatherTips) then return end
    local names, ranks = Q.GatherUnderCursor()
    for _, name in ipairs(names) do
        local node = NODES[name]
        local text = SKILL_NAME[node[1]] .. " " .. node[2]
        if #names > 1 then text = name .. ": " .. text end
        tip:AddLine(text, Q.GatherColor(node, ranks[node[1]]))
    end
    if #names > 0 then tip:Show() end
end

function Q.EnableGather()
    local T = Enum and Enum.TooltipDataType
    if not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and T and T.MinimapMouseover) then return end
    if not (Q.objects and type(Q.objects.IdsByName) == "function") then return end
    TooltipDataProcessor.AddTooltipPostCall(T.MinimapMouseover, addLines)
    buildIndex()
end
