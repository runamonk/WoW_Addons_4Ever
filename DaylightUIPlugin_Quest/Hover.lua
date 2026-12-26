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
    if pin.badge then pin.badge:SetAlpha(alpha) end
    if pin.level then pin.level:SetAlpha(alpha) end
    if pin.leader then pin.leader:SetAlpha(alpha); pin.dot:SetAlpha(alpha) end
    -- The marker whose waypoint is set, or the picked quest's: an accent ring behind it.
    local selected = not pin.point.zone and (Q.IsWaypoint(pin.mapID, pin.point.x, pin.point.y) or Q.IsPicked(pin.point))
    if selected and not pin.ring then
        pin.ring = pin:CreateTexture(nil, "BACKGROUND")
        pin.ring:SetPoint("CENTER", pin.icon)
        pin.ring:SetTexture(Q.media .. "selected.png")
    end
    if pin.ring then
        pin.ring:SetShown(selected)
        pin.ring:SetSize(size * 1.5, size * 1.5)
        pin.ring:SetVertexColor(DaylightUI.Style.Accent())
        pin.ring:SetAlpha(alpha)
    end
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

local function wowhead(parent, id)
    local button = parent.questAssistantWowhead
    if not button then
        button = CreateFrame("Button", nil, parent)
        parent.questAssistantWowhead = button
        local style = DaylightUI.Style
        local text = style.Text(button, style.SIZE.small, "CENTER")
        text:SetPoint("CENTER")
        text:SetText("Wowhead")
        style.InkText(text, "pop")
        button:SetSize(text:GetStringWidth() + 8, math.max(20, text:GetStringHeight() + 4))
        button:SetScript("OnEnter", function() style.InkText(text, "VALUE") end)
        button:SetScript("OnLeave", function() style.InkText(text, "pop") end)
        button:SetScript("OnClick", function(self)
            -- Cards opened from a map sit above Daylight's copy dialog.
            local details = ns.Details
            if details and parent == details.card and parent:GetFrameStrata() == "FULLSCREEN_DIALOG" then
                details.Close()
            end
            if ns.Clicks and ns.Clicks.Do and ns.Clicks.WOWHEAD then
                return ns.Clicks.Do("wowhead", { id = self.questID })
            end
            DaylightUI.Widgets.Prompt("Wowhead link (Ctrl+C copies it):", "https://www.wowhead.com/forever/quest=" .. self.questID)
        end)
    end
    button.questID = id
    return button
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
    if ns.Details then
        api.Hook(ns.Details, "Show", function(q)
            local card = ns.Details.card
            if not card then return end
            local link = wowhead(card, q.id)
            -- Details.Show rebuilds the height on every quest.
            card:SetHeight(card:GetHeight() + link:GetHeight())
            link:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", ns.Details.PAD - 4, 5)
        end)
    end
    if ns.Journal then
        api.Hook(ns.Journal, "Spot", preview)
        api.Hook(ns.Journal, "FillQuest", function()
            local page = ns.Journal.frame and ns.Journal.frame.quest
            local back = page and page.stack.pools.back
            local id = ns.Journal.S.quest
            if id and back and back[1] then
                wowhead(back[1], id):SetPoint("RIGHT", back[1], "RIGHT", 0, 0)
            end
        end)
    end
end
