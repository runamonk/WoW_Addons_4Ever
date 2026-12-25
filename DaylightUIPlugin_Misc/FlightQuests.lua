-- Flight map quests: when the flight master's map opens, badges sit beside
-- the flight points. Gold counts quests ready to hand in nearest that flight point;
-- brown counts unfinished quests whose objectives are nearest it. Each quest shows at one flight point only.
-- Hover one for the quests. Turn-in spots come from the game's own quest map data,
-- so only quests the game puts on the world map count.

DaylightUI:RegisterModule("FlightQuests", {
    plugin = "DaylightUIPlugin_Misc",
    label = "Flight map",
    defaults = { on = true, zones = true },
    options = { pages = {
        { id = "main", label = "Flight map", desc = "Extras on the flight master's map.",
          groups = {
              { label = "Flight map", items = {
                  { type = "toggle", key = "on", label = "Show quest turn-ins",
                    desc = "Gold badges count ready turn-ins near each flight point. Hover for the quest list." },
                  { type = "toggle", key = "zones", label = "Mark zones with quests",
                    desc = "Brown badges count unfinished quests at the flight point nearest their objectives. Hover for the quest list." },
              } },
          } },
    } },
})

local PIN = 18          -- pin size
local ZPIN = 18         -- zone pin size
local BADGE = "Interface\\AddOns\\DaylightUIPlugin_Misc\\FlightBadge.png"
local COUNT_FONT = "Interface\\AddOns\\DaylightUI\\Media\\fonts\\ExpresswayFree.ttf"

-- Daylight's font and soft drop shadow, white on both badge colors.
local function dressCount(fs)
    local style = DaylightUI.Style
    local shadow = style and style.TEXT_SHADOW or { 1, -1, 0.6 }
    fs:SetTextColor(1, 1, 1)
    fs:SetFont(style and style.FONT or COUNT_FONT, 12, "")
    fs:SetShadowOffset(shadow[1], shadow[2])
    fs:SetShadowColor(0, 0, 0, shadow[3])
end
local ZONE = (Enum and Enum.UIMapType and Enum.UIMapType.Zone) or 3
local CONTINENT = (Enum and Enum.UIMapType and Enum.UIMapType.Continent) or 2

-- The continent you're standing on. The flight map has its own map ID (1464 for
-- Kalimdor) with no zones under it, so the quests are read from this one.
local function continent()
    local m = C_Map.GetBestMapForUnit("player")
    while m do
        local info = C_Map.GetMapInfo(m)
        if not info then return nil end
        if info.mapType == CONTINENT then return m end
        m = info.parentMapID
    end
end

local function on()
    local m = DaylightUI:GetModule("FlightQuests")
    return m and m.enabled and m.db and m.db.on
end

local overlay
local pins = {}

-- Quests in the log ready to hand in: questID -> true.
local function readyQuests()
    local out = {}
    local QL = C_QuestLog
    for i = 1, QL.GetNumQuestLogEntries() or 0 do
        local info = QL.GetInfo(i)
        if info and not info.isHeader and info.questID then
            local id = info.questID
            local done = QL.ReadyForTurnIn and QL.ReadyForTurnIn(id)
            if done == nil then done = QL.IsComplete(id) end
            if done then out[id] = true end
        end
    end
    return out
end

-- Quests in the log not ready yet: questID -> its log header (the zone name).
local function activeQuests(ready)
    local out, header = {}, nil
    local QL = C_QuestLog
    for i = 1, QL.GetNumQuestLogEntries() or 0 do
        local info = QL.GetInfo(i)
        if info and info.isHeader then
            header = info.title
        elseif info and info.questID and not ready[info.questID] then
            out[info.questID] = header or ""
        end
    end
    return out
end

-- The zone a continent spot is in, or nil.
local function zoneAt(cont, x, y)
    if not C_Map.GetMapInfoAtPosition then return nil end
    local info = C_Map.GetMapInfoAtPosition(cont, x, y)
    -- A dungeon or sub-map: step up to its zone.
    while info and info.mapType and info.mapType > ZONE and info.parentMapID do
        info = C_Map.GetMapInfo(info.parentMapID)
    end
    if info and info.mapType == ZONE then return info end
end

-- Where the game puts each wanted quest on the continent's map: { id, x, y, zone }.
-- The turn-in for a ready quest, the objective area for one still in progress.
local function spotsOn(cont, want)
    local out, seen = {}, {}
    if not next(want) then return out end
    local zones = C_Map.GetMapChildrenInfo(cont, ZONE, true) or {}
    for _, z in ipairs(zones) do
        for _, q in ipairs(C_QuestLog.GetQuestsOnMap(z.mapID) or {}) do
            if want[q.questID] and not seen[q.questID] and q.x and q.y then
                -- Where the zone sits on the continent's map, then the spot within it.
                local minX, maxX, minY, maxY = C_Map.GetMapRectOnMap(z.mapID, cont)
                if minX and maxX > minX and maxY > minY then
                    local x, y = minX + q.x * (maxX - minX), minY + q.y * (maxY - minY)
                    if x >= 0 and x <= 1 and y >= 0 and y <= 1 then
                        seen[q.questID] = true
                        out[#out + 1] = { id = q.questID, x = x, y = y }
                    end
                end
            end
        end
    end
    return out
end

-- The flight point nearest a spot, one in the spot's zone first.
local function nearest(points, zone, x, y)
    local best, bestD, bestSame
    for _, pt in ipairs(points) do
        local same = pt.zone ~= nil and pt.zone.mapID == zone
        local d = (pt.x - x) ^ 2 + (pt.y - y) ^ 2
        if not best or (same and not bestSame) or (same == bestSame and d < bestD) then
            best, bestD, bestSame = pt, d, same
        end
    end
    return best
end

-- Where each flight point sits on the continent's map: nodeID -> position.
local function contNodes(cont)
    local out = {}
    if C_TaxiMap.GetTaxiNodesForMap then
        for _, n in ipairs(C_TaxiMap.GetTaxiNodesForMap(cont) or {}) do
            if n.nodeID and n.position then out[n.nodeID] = n.position end
        end
    end
    return out
end

local glow
local function showTip(pin)
    if not glow then
        glow = overlay:CreateTexture(nil, "OVERLAY")
        glow:SetAtlas("UI-QuestPoi-InnerGlow")
        glow:SetSize(36, 36)
        glow:SetBlendMode("ADD")
    end
    glow:ClearAllPoints()
    glow:SetPoint("CENTER", pin.flightPoint, "CENTER")
    glow:Show()
    local assistant = DaylightUI:GetModule("QuestAssistant")
    if assistant and assistant.enabled and assistant.ShowFlightList then
        return assistant.ShowFlightList(pin, pin.quests, pin.title or "Turn in", glow)
    end
    GameTooltip:SetOwner(pin, pin.onRight and "ANCHOR_RIGHT" or "ANCHOR_LEFT")
    GameTooltip:AddLine(pin.title or "Turn in")
    for _, id in ipairs(pin.quests) do
        GameTooltip:AddLine(C_QuestLog.GetTitleForQuestID(id) or ("Quest " .. id), 1, 1, 1)
    end
    GameTooltip:Show()
end

local function leaveTip(pin)
    if GameTooltip:IsOwned(pin) then
        GameTooltip:Hide()
        glow:Hide()
    end
end

local function getPin(i)
    local p = pins[i]
    if p then return p end
    p = CreateFrame("Frame", nil, overlay)
    p:SetSize(PIN, PIN)
    p.tex = p:CreateTexture(nil, "OVERLAY")
    p.tex:SetAllPoints()
    p.tex:SetTexture(BADGE)
    p.tex:SetVertexColor(0.88, 0.74, 0.31, 1)   -- Daylight's softer gold
    p.count = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    p.count:SetDrawLayer("OVERLAY", 7)
    -- Set only the width. A fixed height can clip the text.
    p.count:SetPoint("CENTER", 0, 0)
    p.count:SetWidth(PIN)
    p.count:SetJustifyH("CENTER")
    dressCount(p.count)
    p:EnableMouse(true)
    p:SetScript("OnEnter", showTip)
    p:SetScript("OnLeave", leaveTip)
    pins[i] = p
    return p
end

local zonePins = {}

local function getZonePin(i)
    local p = zonePins[i]
    if p then return p end
    p = CreateFrame("Frame", nil, overlay)
    p:SetSize(ZPIN, ZPIN)
    p.tex = p:CreateTexture(nil, "OVERLAY")
    p.tex:SetAllPoints()
    p.tex:SetTexture(BADGE)
    p.tex:SetVertexColor(0.48, 0.27, 0.12, 1)
    p.count = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    p.count:SetDrawLayer("OVERLAY", 7)
    p.count:SetPoint("CENTER", 0, 0)
    p.count:SetWidth(ZPIN)
    p.count:SetJustifyH("CENTER")
    dressCount(p.count)
    p.title = "Quests here"
    p:EnableMouse(true)
    p:SetScript("OnEnter", showTip)
    p:SetScript("OnLeave", leaveTip)
    zonePins[i] = p
    return p
end

-- Keep each pair together. Try the usual left side first, then nearby gaps.
local gap = 4
local directions = { {-1,0}, {1,0}, {0,1}, {0,-1}, {-1,1}, {-1,-1}, {1,1}, {1,-1} }
local function place(node, occupied, pair)
    local w = pair and PIN + gap + ZPIN or PIN
    local function fits(x, y)
        if x - w/2 < overlay:GetLeft() or x + w/2 > overlay:GetRight()
            or y - PIN/2 < overlay:GetBottom() or y + PIN/2 > overlay:GetTop() then return false end
        for _, r in ipairs(occupied) do
            if r ~= node and math.abs(x - r.x) < (w + r.w)/2 + gap and math.abs(y - r.y) < (PIN + r.h)/2 + gap then
                return false
            end
        end
        return true
    end
    for extra = 0, 2 * (PIN + gap), PIN + gap do
        for _, dir in ipairs(directions) do
            local dx = dir[1] * ((node.w + w)/2 + gap + extra)
            local dy = dir[2] * ((node.h + PIN)/2 + gap + extra)
            local x, y = node.x + dx, node.y + dy
            if fits(x, y) then
                occupied[#occupied + 1] = { x = x, y = y, w = w, h = PIN }
                return dx, dy
            end
        end
    end
end

local function draw()
    if glow then glow:Hide() end
    for _, p in ipairs(pins) do p:Hide() end
    for _, p in ipairs(zonePins) do p:Hide() end
    if not (on() and TaxiFrame and TaxiFrame:IsShown()) then return end
    local taxiMap = GetTaxiMapID and GetTaxiMapID()
    local cont = continent()
    if not (taxiMap and cont) then return end
    if not overlay then
        overlay = CreateFrame("Frame", nil, TaxiFrame)
        overlay:SetAllPoints(TaxiFrame)
    end
    -- Under the flight point buttons, so those still take the click.
    local b1 = _G.TaxiButton1
    overlay:SetFrameLevel(math.max(1, (b1 and b1:GetFrameLevel() or TaxiFrame:GetFrameLevel() + 2) - 1))
    -- The flight points on the map, where they are on the continent and their zone.
    local where, points, occupied = contNodes(cont), {}, {}
    for _, node in ipairs(C_TaxiMap.GetAllTaxiNodes(taxiMap) or {}) do
        local b = node.slotIndex and _G["TaxiButton" .. node.slotIndex]
        local pos = node.nodeID and where[node.nodeID]
        if b and b:IsShown() then
            -- Reserve even buttons without continent coordinates.
            local scale = b:GetEffectiveScale() / overlay:GetEffectiveScale()
            local cx, cy = b:GetCenter()
            local rect = { x = cx * scale, y = cy * scale, w = b:GetWidth() * scale, h = b:GetHeight() * scale }
            occupied[#occupied + 1] = rect
            if pos then
                local x, y = pos:GetXY()
                points[#points + 1] = { b = b, rect = rect, x = x, y = y, zone = zoneAt(cont, x, y), done = {}, active = {} }
            end
        end
    end
    if #points == 0 then return end
    -- Each quest shows at one flight point only: the nearest to where the game
    -- puts it, whatever zone that point is in (no zone passed).
    local ready = readyQuests()
    for _, q in ipairs(spotsOn(cont, ready)) do
        local pt = nearest(points, nil, q.x, q.y)
        pt.done[#pt.done + 1] = q.id
    end
    local m = DaylightUI:GetModule("FlightQuests")
    local active = m.db.zones and activeQuests(ready) or {}
    for _, q in ipairs(spotsOn(cont, active)) do
        local pt = nearest(points, nil, q.x, q.y)
        pt.active[#pt.active + 1] = q.id
        active[q.id] = nil
    end
    -- No spot from the game: the flight point in its log zone nearest that zone's middle.
    if next(active) then
        local byName = {}
        for _, z in ipairs(C_Map.GetMapChildrenInfo(cont, ZONE, true) or {}) do byName[z.name] = z.mapID end
        for id, header in pairs(active) do
            local zone = byName[header]
            if zone then
                local minX, maxX, minY, maxY = C_Map.GetMapRectOnMap(zone, cont)
                local pt = minX and nearest(points, zone, (minX + maxX) / 2, (minY + maxY) / 2)
                if pt and pt.zone and pt.zone.mapID == zone then pt.active[#pt.active + 1] = id end
            end
        end
    end
    local ng, nz = 0, 0
    for _, pt in ipairs(points) do
        local dx, dy
        if #pt.done > 0 or #pt.active > 0 then
            dx, dy = place(pt.rect, occupied, #pt.done > 0 and #pt.active > 0)
        end
        if dx and #pt.done > 0 then
            ng = ng + 1
            local p = getPin(ng)
            p.onRight = dx > 0
            p.flightPoint = pt.b
            p.quests = pt.done
            p.count:SetText(#pt.done)
            p:ClearAllPoints()
            p:SetPoint("CENTER", pt.b, "CENTER", dx + (#pt.active > 0 and (ZPIN + gap)/2 or 0), dy)
            p:Show()
        end
        local list = pt.active
        if dx and #list > 0 then
            nz = nz + 1
            local p = getZonePin(nz)
            p.onRight = dx > 0
            p.flightPoint = pt.b
            p.quests = list
            p.count:SetText(#list)
            p:ClearAllPoints()
            p:SetPoint("CENTER", pt.b, "CENTER", dx - (#pt.done > 0 and (PIN + gap)/2 or 0), dy)
            p:Show()
        end
    end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("TAXIMAP_OPENED")
-- The quest log changing while the map is open (a quest abandoned, accepted,
-- finished or handed in) redraws it too, so nothing is left behind.
for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_REMOVED", "QUEST_ACCEPTED", "QUEST_TURNED_IN" }) do
    ev:RegisterEvent(e)
end
local pending = false
ev:SetScript("OnEvent", function(_, event)
    if event ~= "TAXIMAP_OPENED" and not (TaxiFrame and TaxiFrame:IsShown()) then return end
    -- Once a frame at most: one change fires several of these.
    if pending then return end
    pending = true
    -- Next frame: the game (and Daylight's skin) place the buttons first.
    C_Timer.After(0, function()
        pending = false
        local ok, err = pcall(draw)
        if not ok then geterrorhandler()(err) end
    end)
end)
