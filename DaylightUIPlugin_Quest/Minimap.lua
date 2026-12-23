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

-- The player arrow: Daylight's chevron in the chosen color, in the middle of
-- the minimap, turning with you (or pointing up on a turning minimap). The
-- game's arrow can't be tinted, so it gets a blank picture while this shows;
-- back to its own whenever the facing isn't known (or the option is off).
local STOCK_ARROW = "Interface\\Minimap\\MinimapArrow"
local arrow, blanked
local function blank(on)
    if on == blanked or type(Minimap.SetPlayerTexture) ~= "function" then return end
    blanked = on
    Minimap:SetPlayerTexture(on and (Q.media .. "blank.png") or STOCK_ARROW)
end

local function turnArrow()
    local facing = GetPlayerFacing and GetPlayerFacing()
    if not number(facing) then
        arrow:Hide()
        return blank(false)
    end
    blank(true)
    arrow.tex:SetRotation((GetCVarBool and GetCVarBool("rotateMinimap")) and 0 or facing)
    arrow:Show()
end

local function paintArrow()
    local db = Q.module.db
    local on = db.arrow and type(Minimap.SetPlayerTexture) == "function"
    if not on then
        if arrow then arrow:Hide(); arrow:SetScript("OnUpdate", nil) end
        return blank(false)
    end
    if not arrow then
        arrow = CreateFrame("Frame", nil, Minimap)
        arrow:SetSize(18, 18)
        arrow:SetPoint("CENTER")
        arrow.tex = arrow:CreateTexture(nil, "OVERLAY")
        arrow.tex:SetAllPoints()
        arrow.tex:SetTexture(Q.media .. "player.png")
    end
    -- Over our markers and the game's own.
    arrow:SetFrameLevel(layer:GetFrameLevel() + 20)
    local c = db.arrowColor or {}
    arrow.tex:SetVertexColor(c[1] or c.r or 1, c[2] or c.g or 0.84, c[3] or c.b or 0.2)
    arrow:SetScript("OnUpdate", turnArrow)
    turnArrow()
end

function Q.RefreshMinimap()
    if not layer then return end
    zone = nil
    layer:SetShown(Q.module.db.minimap)
    paintArrow()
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
    Q.RefreshMinimap()
end
