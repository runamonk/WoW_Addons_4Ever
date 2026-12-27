local _, Q = ...
local layer, zone, yardsX, yardsY, radius, width, height
local points, active, pool = {}, {}, {}
local lastX, lastY, lastFacing, lastRound
local outdoor = { [0] = 700/3, 200, 500/3, 400/3, 100, 200/3 }
local indoor = { [0] = 150, 120, 90, 60, 40, 25 }

local function viewRadius()
    if C_Minimap and C_Minimap.GetViewRadius then return C_Minimap.GetViewRadius() end
    local zoom = Minimap:GetZoom()
    return (tonumber(GetCVar("minimapZoom")) == zoom and outdoor or indoor)[zoom]
end

local function release(point, pin)
    Q.Pin.OnReleased(pin)
    pin:Hide()
    active[point] = nil
    pool[#pool + 1] = pin
end

local function clear()
    for point, pin in pairs(active) do release(point, pin) end
    lastX = nil
end

local function acquire(point, size)
    local pin = table.remove(pool)
    if not pin then
        pin = CreateFrame("Frame", nil, layer)
        pin.isMinimap = true
        pin:SetMouseClickEnabled(true)
        pin:SetMouseMotionEnabled(true)
        pin:SetScript("OnMouseUp", function(self, button)
            if button == "LeftButton" and self.point and self:IsMouseOver() then Q.SetWaypoint(self.point, zone) end
        end)
        pin:SetScript("OnEnter", Q.Pin.OnMouseEnter)
        pin:SetScript("OnLeave", Q.Pin.OnMouseLeave)
        pin.icon = pin:CreateTexture(nil, "ARTWORK")
        pin.icon:SetPoint("CENTER")
    end
    pin.mapID = zone
    Q.PaintPin(pin, point, size)
    active[point] = pin
    pin:Show()
    return pin
end

local function dimensions(map)
    if C_Map.GetMapWorldSize then return C_Map.GetMapWorldSize(map) end
    local _, a = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(0, 0))
    local _, b = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(0.5, 0.5))
    if a and b then return 2 * math.abs(a.y - b.y), 2 * math.abs(a.x - b.x) end
end

local function number(n)
    return type(n) == "number" and not DaylightUI.IsSecret(n)
end
-- For the gathering line in the minimap's tooltip (Gather.lua).
Q.ViewRadius, Q.MapYards = viewRadius, dimensions

local function update()
    local map = C_Map.GetBestMapForUnit("player")
    local r = viewRadius()
    if not number(map) or not number(r) or r <= 0 then return clear() end
    local pos = C_Map.GetPlayerMapPosition(map, "player")
    local turning = GetCVarBool and GetCVarBool("rotateMinimap")
    local facing = 0
    if turning then facing = GetPlayerFacing() end
    if not pos or not number(pos.x) or not number(pos.y) or not number(facing) then return clear() end
    local round = turning or not GetMinimapShape or GetMinimapShape() ~= "SQUARE"
    local w, h = Minimap:GetWidth(), Minimap:GetHeight()
    local size = Q.module.db.miniSize
    if w <= size or h <= size then return clear() end

    -- Rebuild the local grid on zoom or quest changes. Movement only projects cached points.
    if map ~= zone or r ~= radius or w ~= width or h ~= height then
        clear()
        yardsX, yardsY = dimensions(map)
        if not number(yardsX) or not number(yardsY) or yardsX <= 0 or yardsY <= 0 then return end
        zone, radius, width, height = map, r, w, h
        local span = 2 * r * size * 1.4
        points = Q.MapPoints(map, math.ceil(yardsX * w / span), math.ceil(yardsY * h / span))
    end
    if lastX == pos.x and lastY == pos.y and lastFacing == facing and lastRound == round then return end
    lastX, lastY, lastFacing, lastRound = pos.x, pos.y, facing, round
    local c, s = math.cos(facing), math.sin(facing)
    local edgeX, edgeY = 1 - size / w, 1 - size / h
    for _, pin in pairs(active) do pin.keep = false end
    for _, point in pairs(points) do
        local east, north = (point.x - pos.x) * yardsX / r, (pos.y - point.y) * yardsY / r
        if math.abs(east) <= 1 and math.abs(north) <= 1 then
            local x, y = east * c + north * s, north * c - east * s
            if math.abs(x) <= edgeX and math.abs(y) <= edgeY and
                (not round or (x / edgeX)^2 + (y / edgeY)^2 <= 1) then
                local pin = active[point] or acquire(point, size)
                pin.keep = true
                pin:SetPoint("CENTER", layer, "CENTER", x * w / 2, y * h / 2)
            end
        end
    end
    for point, pin in pairs(active) do if not pin.keep then release(point, pin) end end
end

-- The game's own minimap icons for what these markers already show, found by
-- what they are (the list's order changes with class and what's learned).
-- Names the client doesn't know are skipped.
local STOCK = { "TaxiNode", "Mailbox", "Auctioneer", "Banker", "Innkeeper", "Repair", "Stablemaster",
    "TrainerClass", "TrainerProfession", "VenderFood", "VendorFood", "VendorReagent", "VendorPoison", "Battlemaster" }

-- Off while our markers and the option are on. What was turned off here is
-- remembered and turned back on when either goes off.
local function stock()
    local M, E = C_Minimap, Enum and Enum.MinimapTrackingFilter
    if type(M) ~= "table" or type(E) ~= "table" or type(M.GetTrackingFilter) ~= "function"
        or type(M.SetTracking) ~= "function" then return end
    if InCombatLockdown() then return Q.minimapWait:RegisterEvent("PLAYER_REGEN_ENABLED") end
    local db = Q.module.db
    local hide = db.minimap and db.hideStock
    db.stockOff = db.stockOff or {}
    local ours = {}
    for _, name in ipairs(STOCK) do if E[name] then ours[E[name]] = true end end
    for i = 1, M.GetNumTrackingTypes() or 0 do
        local f, info = M.GetTrackingFilter(i), M.GetTrackingInfo(i)
        local id = type(f) == "table" and f.filterID
        if id and ours[id] and type(info) == "table" then
            if hide and info.active then
                M.SetTracking(i, false)
                db.stockOff[id] = true
            elseif not hide and db.stockOff[id] then
                if not info.active then M.SetTracking(i, true) end
                db.stockOff[id] = nil
            end
        end
    end
end

-- The player arrow: a solid Daylight chevron in the chosen color over the
-- middle of the minimap, turning with you (or pointing up on a turning
-- minimap). Forever gives addons no way to hide or replace the game's own
-- arrow, so this one is drawn over it, big enough to cover it. Hidden while
-- the facing isn't known, which leaves the game's arrow showing.
local arrow

local function turnArrow()
    local facing = GetPlayerFacing and GetPlayerFacing()
    if not number(facing) then return arrow.tex:Hide() end
    arrow.tex:SetRotation((GetCVarBool and GetCVarBool("rotateMinimap")) and 0 or facing)
    arrow.tex:Show()
end

local function paintArrow()
    local db = Q.module.db
    if not db.arrow then
        if arrow then arrow:Hide(); arrow:SetScript("OnUpdate", nil) end
        return
    end
    if not arrow then
        arrow = CreateFrame("Frame", nil, Minimap)
        arrow:SetPoint("CENTER")
        arrow.tex = arrow:CreateTexture(nil, "OVERLAY", nil, 7)
        arrow.tex:SetAllPoints()
    end
    -- Over the game's arrow and everything else on the map; on Forever only
    -- the top strata stays above it. How big it must be to cover it depends
    -- on the style; the player picks.
    arrow:SetFrameStrata("TOOLTIP")
    arrow:SetFrameLevel(1000)
    arrow:SetSize(db.arrowSize, db.arrowSize)
    local file, r, g, b, a, gray = Q.ArrowLook()
    arrow.tex:SetTexture(file)
    arrow.tex:SetDesaturated(gray)
    arrow.tex:SetVertexColor(r, g, b)
    arrow:SetAlpha(a)
    arrow:SetScript("OnUpdate", turnArrow)
    arrow:Show()
    turnArrow()
end

-- The map waypoint on the minimap, in the waypoint pin's look and pulse. Off
-- the minimap's edge it waits on the rim, pointing the way, a little dimmer.
-- With no waypoint it goes see-through rather than hidden, since a hidden
-- frame's OnUpdate stops and it would never come back.
local wp, wpMap, wpYardsX, wpYardsY

local function placeWaypoint()
    local map = C_Map.GetBestMapForUnit("player")
    local spot = number(map) and C_Map.HasUserWaypoint and C_Map.HasUserWaypoint()
        and C_Map.GetUserWaypointPositionForMap and C_Map.GetUserWaypointPositionForMap(map)
    local pos = spot and C_Map.GetPlayerMapPosition(map, "player")
    local r = viewRadius()
    if not (pos and number(spot.x) and number(spot.y) and number(pos.x) and number(pos.y) and number(r) and r > 0) then
        return wp:SetAlpha(0)
    end
    if map ~= wpMap then wpMap, wpYardsX, wpYardsY = map, dimensions(map) end
    if not number(wpYardsX) or not number(wpYardsY) then return wp:SetAlpha(0) end
    local turning = GetCVarBool and GetCVarBool("rotateMinimap")
    local facing = turning and GetPlayerFacing() or 0
    if not number(facing) then return wp:SetAlpha(0) end
    local east, north = (spot.x - pos.x) * wpYardsX / r, (pos.y - spot.y) * wpYardsY / r
    local c, s = math.cos(facing), math.sin(facing)
    local x, y = east * c + north * s, north * c - east * s
    local w, h = Minimap:GetWidth(), Minimap:GetHeight()
    local size = Q.module.db.waypointMiniSize
    if w <= size or h <= size then return wp:SetAlpha(0) end
    local edgeX, edgeY = 1 - size / w, 1 - size / h
    local round = turning or not GetMinimapShape or GetMinimapShape() ~= "SQUARE"
    local k = round and math.sqrt((x / edgeX) ^ 2 + (y / edgeY) ^ 2) or math.max(math.abs(x) / edgeX, math.abs(y) / edgeY)
    if k > 1 then x, y = x / k, y / k end
    wp:ClearAllPoints()
    wp:SetPoint("CENTER", Minimap, "CENTER", x * w / 2, y * h / 2)
    wp:SetAlpha((k > 1 and 0.75 or 1) * wp.followAlpha)
end

local function paintWaypoint()
    local db = Q.module.db
    if not db.waypointPin then
        if wp then wp:Hide(); wp:SetScript("OnUpdate", nil); wp.anim:Stop() end
        return
    end
    if not wp then
        wp = CreateFrame("Frame", nil, Minimap)
        wp.tex = wp:CreateTexture(nil, "OVERLAY", nil, 7)
        wp.ring, wp.anim = Q.AddPulse(wp)
    end
    -- Over our markers, under the player arrow.
    wp:SetFrameLevel(layer:GetFrameLevel() + 20)
    local size = db.waypointMiniSize
    local file, r, g, b, foot, bobs = Q.WaypointLook()
    Q.Bob(wp.tex, bobs, size)
    local followed = Q.WaypointFollowed()
    wp:SetSize(size, size)
    wp.tex:SetTexture(file)
    wp.tex:SetVertexColor(r, g, b)
    wp.tex:SetSize(size, size)
    wp.tex:ClearAllPoints()
    wp.tex:SetPoint("CENTER", wp, "CENTER", foot[1] * size, foot[2] * size)
    wp.ring:SetSize(size * 1.4, size * 1.4)
    wp.ring:SetVertexColor(r, g, b)
    -- A waypoint not followed (clicked off on the world map) stays there, dimmed;
    -- on the minimap it goes, as the game's own does.
    wp.followAlpha = followed and 1 or 0
    local pulse = followed and db.waypointPulse
    wp.ring:SetShown(pulse)
    if pulse then wp.anim:Play() else wp.anim:Stop() end
    local elapsed = 0
    wp:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.05 then return end
        elapsed = 0
        placeWaypoint()
    end)
    wp:Show()
    placeWaypoint()
end

function Q.RefreshMinimap()
    if not layer then return end
    zone = nil
    layer:SetShown(Q.module.db.minimap)
    paintArrow()
    paintWaypoint()
    stock()
end

function Q.EnableMinimap()
    if not Minimap then return end
    layer = CreateFrame("Frame", nil, Minimap)
    layer:SetAllPoints()
    layer:SetScript("OnHide", clear)
    local elapsed = 0
    layer:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.05 then return end
        elapsed = 0
        update()
    end)
    -- The client fills its tracking list late after a loading screen, so the
    -- game's icons are turned off twice; and after a fight if one was on.
    Q.minimapWait = CreateFrame("Frame")
    Q.minimapWait:RegisterEvent("PLAYER_ENTERING_WORLD")
    Q.minimapWait:SetScript("OnEvent", function(self, event)
        if event == "PLAYER_REGEN_ENABLED" then
            self:UnregisterEvent(event)
            return stock()
        end
        C_Timer.After(1, stock)
        C_Timer.After(3, stock)
    end)
    -- Daylight's flight master settings change which flight masters show.
    DaylightUI.On("SettingChanged", function(scope)
        if scope == "Skins" then Q.RefreshMinimap() end
    end)
    -- A new theme changes the accent the arrows may follow.
    DaylightUI.On("StyleChanged", function() Q.Refresh() end)
    Q.RefreshMinimap()
end
