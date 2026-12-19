local addon, Q = ...
local ns, hovered, owner
local lit = {}
Q.visiblePins = {}

-- Grow the artwork without changing the mouse hit area.
function Q.Highlight(pin)
    Q.visiblePins[pin] = true
    local single = owner and owner.isMinimap
    local match = pin == owner
    if not single then
        for _, line in ipairs(pin.point.lines) do
            if line.id and (line.id == Q.preview or (hovered and hovered[line.id])) then match = true; break end
        end
    end
    local size = pin.iconSize * (match and 1.35 or 1)
    pin.icon:SetSize(size, size)
    local alpha = (single or match or not (Q.preview or hovered)) and 1 or 0.35
    pin.icon:SetAlpha(alpha)
    if pin.count then pin.count:SetAlpha(alpha) end
end

local function repaint()
    for pin in pairs(Q.visiblePins) do Q.Highlight(pin) end
end

local function preview(id)
    if not Q.module.db.hover then id = nil end
    if id == Q.preview then return end
    Q.preview = id
    repaint()
    if Q.module.db.focusOnly then Q.Refresh() end
end

local function questID(row)
    local block = row.block
    return block and block.kind == "quest" and block.quest and block.quest.id
end

function Q.LeavePin(pin)
    if not owner or owner ~= pin then return end
    owner, hovered = nil, nil
    for row, id in pairs(lit) do
        if questID(row) == id and not row:IsMouseOver() then ns.Rows.Hover(row, false) end
        lit[row] = nil
    end
    if ns and ns.Journal and ns.Journal.MapHover then ns.Journal.MapHover(nil) end
    repaint()
end

function Q.HoverPin(pin)
    if not Q.module.db.hover then return end
    Q.LeavePin(owner)
    owner, hovered = pin, {}
    local ids = {}
    for _, line in ipairs(pin.point.lines) do
        if line.id and not hovered[line.id] then
            ids[#ids + 1] = line.id
            hovered[line.id] = true
        end
    end
    repaint()
    if not ns then return end
    if ns.Tracker and ns.Rows and ns.Rows.Hover then
        for _, row in pairs(ns.Tracker.frames or {}) do
            local id = questID(row)
            if id and hovered[id] and row:IsVisible() then
                lit[row] = id
                ns.Rows.Hover(row, true)
            end
        end
    end
    if ns.Journal and ns.Journal.MapHover then ns.Journal.MapHover(ids) end
end

function Q.ClearHover()
    Q.LeavePin(owner)
    preview(nil)
end

function Q.EnableHover()
    local quests = DaylightUI:GetModule("Quests")
    ns = quests and quests.ns
    if not ns then return end
    local api = DaylightUI.API.For(addon)
    if ns.Clicks then
        api.Hook(ns.Clicks, "OnEnter", function(row) preview(questID(row)) end)
        api.Hook(ns.Clicks, "OnLeave", function() preview(nil) end)
    end
    if ns.Journal then api.Hook(ns.Journal, "Spot", preview) end
end
