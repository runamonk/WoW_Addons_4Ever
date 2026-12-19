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

function Q.RefreshMinimap()
    if not layer then return end
    zone = nil
    layer:SetShown(Q.module.db.minimap)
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
    Q.RefreshMinimap()
end
