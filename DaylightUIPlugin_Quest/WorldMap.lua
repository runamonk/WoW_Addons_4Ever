local addon, Q = ...
local template = "DaylightQuestAssistantPinTemplate"
local media = "Interface\\AddOns\\" .. addon .. "\\Media\\"
Q.media = media
local gold, blue, gray = { 1, 0.85, 0.19 }, { 0.28, 0.77, 1 }, { 0.76, 0.76, 0.76 }
local art = {
    tracked    = { icon = "zone", tint = { 0.48, 0.27, 0.12 } },
    handin     = { icon = "zone", tint = { 0.88, 0.74, 0.31 } }, -- Daylight's softer gold
    turnin     = { priority = 6, label = "Ready to turn in", icon = "turnin", tint = gold },
    start      = { priority = 5, label = "Available", icon = "offer", tint = gold },
    repeatable = { priority = 4, label = "Repeatable", icon = "offer", tint = blue },
    low        = { priority = 3, label = "Low level", icon = "offer", tint = gray },
    incomplete = { priority = 2, label = "Incomplete", icon = "turnin", tint = gray },
    monster    = { priority = 1, label = "Defeat", icon = "defeat" },
    item       = { priority = 1, label = "Collect", icon = "collect" },
    object     = { priority = 1, label = "Interact", icon = "interact" },
    event      = { priority = 1, label = "Explore", icon = "explore" },
    rare       = { priority = 0, label = "Rare", icon = "rare", tint = { 0.82, 0.86, 0.92 } },
    rareelite  = { priority = 0, label = "Rare elite", icon = "rare", tint = { 0.82, 0.86, 0.92 } },
    named      = { priority = 0, label = "Named elite", icon = "named", tint = { 0.76, 0.56, 1 } },
    -- service: grouped only with its own kind, so a quest marker can't hide it.
    mailbox      = { priority = 0, service = true, label = "Mailbox", icon = "mailbox" },
    auction      = { priority = 0, service = true, label = "Auctioneer", icon = "auction" },
    classtrainer = { priority = 0, service = true, label = "Class trainer", icon = "trainer" }, -- tinted by class (Services.lua)
    portaltrainer = { priority = 0, service = true, label = "Portal trainer", icon = "portal" },
    pettrainer   = { priority = 0, service = true, label = "Pet trainer", icon = "pet" },
}
for _, v in ipairs(Q.vendors) do
    art["vendor_" .. v.key] = { priority = 0, service = true, label = v.label, icon = v.icon }
end
-- One kind per profession, so each pin gets its profession's badge.
for _, p in ipairs(Q.professions) do
    art["prof_" .. p.key] = { priority = 0, service = true, label = "Profession trainer", icon = "profession", badge = "prof-" .. p.key }
end
Q.art = art

local Pin = {}
Q.Pin = Pin
-- Pins handle both buttons themselves (OnClick), so the canvas needn't change protected pass-through in combat.
function Pin:CheckMouseButtonPassthrough() end

function Pin:OnLoad()
    self:UseFrameLevelType("PIN_FRAME_LEVEL_AREA_POI")
    self:SetScalingLimits(1, 1, 1.2)
    self.icon = self:CreateTexture(nil, "ARTWORK")
    self.icon:SetPoint("CENTER")
end

function Q.PaintPin(self, point, size)
    local style = point.style
    self.point = point
    self.iconSize = size
    self:SetSize(size, size)
    self.icon:SetTexture(media .. style.icon .. ".png")
    if style.tint then self.icon:SetVertexColor(unpack(style.tint))
    else self.icon:SetVertexColor(1, 1, 1) end
    -- A small badge in the corner (which profession a trainer teaches).
    if style.badge and not self.badge then self.badge = self:CreateTexture(nil, "OVERLAY") end
    if self.badge then
        self.badge:SetShown(style.badge ~= nil)
        if style.badge then
            self.badge:SetTexture(media .. style.badge .. ".png")
            self.badge:SetSize(size * 0.6, size * 0.6)
            self.badge:ClearAllPoints()
            self.badge:SetPoint("CENTER", self.icon, "BOTTOMRIGHT", -size * 0.22, size * 0.22)
        end
    end
    Q.Highlight(self)
end

function Pin:OnAcquired(point, size)
    if point.zone then
        size = math.max(16, math.floor(size * 0.9))
        point.style = point.ready and art.handin or art.tracked
        if not self.count then
            self.count = self:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            self.count:SetPoint("CENTER")
        end
        -- Daylight's font and soft drop shadow, white on both colors. 12px at the default size.
        local style = DaylightUI.Style
        local shadow = style and style.TEXT_SHADOW or { 1, -1, 0.6 }
        self.count:SetTextColor(1, 1, 1)
        self.count:SetShadowOffset(shadow[1], shadow[2])
        self.count:SetShadowColor(0, 0, 0, shadow[3])
        self.count:SetFont(style and style.FONT or "Interface\\AddOns\\DaylightUI\\Media\\fonts\\ExpresswayFree.ttf", math.floor(size * 0.67), "")
        self.count:SetText(#point.lines)
        self.count:Show()
    elseif self.count then
        self.count:Hide()
    end
    Q.PaintPin(self, point, size)
    self:SetPosition(point.x, point.y)
end

local list, hookedCard, previousStrata
local function openQuest(button)
    local id = button.questID
    local mod = DaylightUI:GetModule("Quests")
    local ns = mod and mod.enabled and mod.ns
    local journal = ns and ns.Journal
    if ns and ns.Details and ns.Details.Show and ns.Tracker and ns.Tracker.view and ns.Data and ns.Data.Quest then
        local quest = ns.Data.Quest(id, nil, button.zone)
        if quest then
            ns.Details.Show(quest)
            -- Keep the tracker card above the map until it's dismissed.
            local card = ns.Details.card
            if card and card ~= hookedCard then
                hookedCard = card
                card:HookScript("OnHide", function(self)
                    if previousStrata then self:SetFrameStrata(previousStrata) end
                    previousStrata = nil
                end)
            end
            if card and not previousStrata then
                previousStrata = card:GetFrameStrata()
                card:SetFrameStrata("FULLSCREEN_DIALOG")
            end
            -- Daylight resets the anchor each time it opens the card.
            if card and TaxiFrame and list:GetParent() == TaxiFrame then
                local gap = 10
                local scale = TaxiFrame:GetEffectiveScale()
                local left = TaxiFrame:GetLeft() * scale
                local right = UIParent:GetWidth() * UIParent:GetEffectiveScale() - TaxiFrame:GetRight() * scale
                card:ClearAllPoints()
                if right < (card:GetWidth() + gap) * card:GetEffectiveScale() and left > right then
                    card:SetPoint("TOPRIGHT", TaxiFrame, "TOPLEFT", -gap, 0)
                else
                    card:SetPoint("TOPLEFT", TaxiFrame, "TOPRIGHT", gap, 0)
                end
            end
            return
        end
    end
    if journal and journal.ShowQuest and journal.frame and journal.frame:IsVisible() then
        return journal.ShowQuest(id)
    end
    if QuestLogPopupDetailFrame and QuestLogPopupDetailFrame.ShowQuest then
        QuestLogPopupDetailFrame:ShowQuest(id)
    end
end

local rowHeight = 18
local function fillList(offset)
    local point = list.point
    local n = #point.lines
    list.offset = math.max(0, math.min(offset, n - #list.rows))
    local visible = math.min(n, #list.rows)
    list.range:SetText(n > visible and ("%d–%d / %d"):format(list.offset + 1, list.offset + visible, n) or "")
    list:SetHeight(28 + visible * rowHeight)
    for i, row in ipairs(list.rows) do
        local line = point.lines[list.offset + i]
        row:SetShown(line ~= nil)
        if line then
            row.questID, row.zone = line.id, point.zone
            row.title:SetPoint("RIGHT", line.ready and -22 or -5, 0)
            row.title:SetText(line.title)
            row.ready:SetShown(line.ready == true)
        end
    end
end

local function showList(pin, point, parent)
    if not list then
        list = CreateFrame("Frame", nil, parent)
        list:SetFrameStrata("TOOLTIP")
        list:SetClampedToScreen(true)
        list:EnableMouse(true)
        DaylightUI.Style.Shell(list, { window = true, noBackground = true })
        -- Keep the fill on the popup's own layer when switching maps.
        list.fill = list:CreateTexture(nil, "BACKGROUND")
        list.fill:SetPoint("TOPLEFT", 1, -1)
        list.fill:SetPoint("BOTTOMRIGHT", -1, 1)
        list.title = list:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        list.title:SetPoint("TOPLEFT", 9, -6)
        list.range = list:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        list.range:SetPoint("TOPRIGHT", -9, -7)
        list.measure = list:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        list.measure:Hide()
        list.rows = {}
        for i = 1, 12 do
            local row = CreateFrame("Button", nil, list)
            row:SetPoint("TOPLEFT", 4, -23 - (i - 1) * rowHeight)
            row:SetPoint("TOPRIGHT", -4, -23 - (i - 1) * rowHeight)
            row:SetHeight(rowHeight)
            local highlight = row:CreateTexture(nil, "HIGHLIGHT")
            highlight:SetAllPoints()
            local r, g, b = DaylightUI.Style.Accent()
            highlight:SetColorTexture(r, g, b, 0.28)
            row.title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            row.title:SetPoint("LEFT", 5, 0)
            row.title:SetJustifyH("LEFT")
            row.title:SetWordWrap(false)
            row.ready = row:CreateTexture(nil, "ARTWORK")
            row.ready:SetPoint("RIGHT", -4, 0)
            row.ready:SetSize(15, 15)
            row.ready:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
            row:SetScript("OnClick", openQuest)
            list.rows[i] = row
        end
        list:EnableMouseWheel(true)
        list:SetScript("OnMouseWheel", function(self, delta) fillList(self.offset - delta) end)
        -- Leave a moment to cross from the marker into the list.
        list:SetScript("OnUpdate", function(self, dt)
            if self:IsMouseOver() or self.owner:IsMouseOver() then self.away = 0
            else self.away = self.away + dt end
            if self.away > 0.18 then self:Hide() end
        end)
        list:SetScript("OnHide", function(self)
            if self.point and self.point.glow then self.point.glow:Hide() end
            Q.LeavePin(self.owner)
            self.owner, self.point = nil, nil
            self:Hide()
        end)
    else
        if list.point and list.point.glow and list.point.glow ~= point.glow then list.point.glow:Hide() end
        if list:GetParent() ~= parent then
            list:SetParent(parent)
            DaylightUI.Style.LevelShell(list)
        end
    end
    list.owner, list.point, list.away = pin, point, 0
    local color = DaylightUI.Style.BackColor()
    list.fill:SetColorTexture(color[1], color[2], color[3], 0.96)
    list.title:SetText(point.heading or point.zone)
    local width = list.title:GetStringWidth() + (#point.lines > #list.rows and 92 or 20)
    for _, line in ipairs(point.lines) do
        list.measure:SetText(line.title)
        width = math.max(width, list.measure:GetStringWidth() + (line.ready and 37 or 20))
    end
    list:SetWidth(math.min(302, math.max(136, math.ceil(width))))
    list:ClearAllPoints()
    -- Open away from the flight button, including badges moved to its right.
    local right = parent == TaxiFrame and pin.onRight
    local room
    if right then
        room = UIParent:GetWidth() * UIParent:GetEffectiveScale() - pin:GetRight() * pin:GetEffectiveScale()
    elseif parent == TaxiFrame then
        room = pin:GetLeft() * pin:GetEffectiveScale()
    end
    if room and room < list:GetWidth() * list:GetEffectiveScale() then
        if pin:GetBottom() * pin:GetEffectiveScale() >= (list:GetHeight() + 5) * list:GetEffectiveScale() then
            list:SetPoint("TOP", pin, "BOTTOM", 0, -5)
        else
            list:SetPoint("BOTTOM", pin, "TOP", 0, 5)
        end
    elseif right then list:SetPoint("LEFT", pin, "RIGHT")
    elseif parent == TaxiFrame or point.x > 0.5 then list:SetPoint("RIGHT", pin, "LEFT")
    else list:SetPoint("LEFT", pin, "RIGHT") end
    fillList(0)
    list:Show()
end

function Q.ShowFlightList(pin, ids, heading, glow)
    local lines = {}
    for _, id in ipairs(ids) do lines[#lines + 1] = Q.BadgeLine(id) end
    showList(pin, { heading = heading, lines = lines, glow = glow }, TaxiFrame)
end

function Pin:OnMouseEnter()
    local point = self.point
    if not point then return end
    Q.HoverPin(self)
    if point.zone then return showList(self, point, WorldMapFrame) end
    if list and list.owner then list:Hide() end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    for i, line in ipairs(point.lines) do
        if i > 8 then
            GameTooltip:AddLine(("and %d more…"):format(#point.lines - 8))
            break
        end
        GameTooltip:AddLine(line.title, 1, 0.82, 0)
        GameTooltip:AddLine(line.label, 1, 1, 1, true)
        if line.text then GameTooltip:AddLine(line.text, 0.55, 0.86, 1, true) end
    end
    GameTooltip:AddLine("Click to set a waypoint", 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

-- Left click sets a waypoint (or opens the zone for a continent badge).
-- Right click still backs out of the map, since the pin now catches it.
function Pin:OnClick(button)
    local point, map = self.point, self:GetMap()
    if not point then return end
    if button == "RightButton" then
        if map.NavigateToParentMap then map:NavigateToParentMap() end
    elseif point.zone then
        if point.mapID then map:SetMapID(point.mapID) end
    else
        Q.SetWaypoint(point, map:GetMapID())
    end
end

function Pin:OnMouseLeave()
    if list and list.owner == self then return end
    Q.LeavePin(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

function Pin:OnReleased()
    if list and list.owner == self then list:Hide() end
    Pin.OnMouseLeave(self)
    Q.visiblePins[self] = nil
    self.point = nil
end

local provider
local function clear(self)
    self:GetMap():RemoveAllPinsByTemplate(template)
end

-- Count spawns in roughly square areas and keep an actual spawn near each center.
local function hotspots(map, settings, add)
    local objectives = {}
    Q.Collect(map, settings, function(kind, x, y, id, title, source, text, index)
        if not index then return add(kind, x, y, id, title, source, text) end
        local key = id .. ":" .. index
        local areas = objectives[key] or {}
        objectives[key] = areas
        local u, v = x * 15, y * 10
        local cell = math.floor(u) + 16 * math.floor(v)
        local distance = (u % 1 - 0.5)^2 + (v % 1 - 0.5)^2
        local area = areas[cell]
        if not area then
            area = { count = 0, distance = math.huge }
            areas[cell] = area
        end
        area.count = area.count + 1
        if distance < area.distance then
            area.distance, area.u, area.v = distance, u, v
            area.pin = { kind, x, y, id, title, source, text }
        end
    end)
    for _, areas in pairs(objectives) do
        for i = 1, settings.hotspots do
            local best
            for _, area in pairs(areas) do
                if not best or area.count > best.count then best = area end
            end
            if not best then break end
            add(unpack(best.pin, 1, 7))
            -- Adjacent cells often cover the same camp.
            for cell, area in pairs(areas) do
                if (area.u - best.u)^2 + (area.v - best.v)^2 < 2.25 then areas[cell] = nil end
            end
        end
    end
end

function Q.MapPoints(map, miniX, miniY)
    local settings = Q.module.db
    local points = {}
    local cells = miniX or math.floor(1000 / settings.size)
    local rows = miniY or cells * 0.67
    local function add(kind, x, y, id, title, source, text)
        if x < 0 or x > 1 or y < 0 or y > 1 then return end
        local style = art[kind] or art.event
        -- Group close spawns, keeping the most useful marker at its real position.
        local key = math.floor(x * cells) + math.floor(y * rows) * (cells + 1)
        if style.service then key = kind .. key end
        local point = points[key]
        if not point then
            point = { lines = {}, seen = {}, style = style, x = x, y = y }
            points[key] = point
        end
        local label = source and (style.label .. " • " .. source) or style.label
        local entry = (id or title) .. ":" .. label .. ":" .. (text or "")
        if point.seen[entry] then return end
        point.seen[entry] = true
        local line = { id = id, title = title or ("Quest " .. id), label = label, text = text }
        if style.priority > point.style.priority then
            point.x, point.y, point.style = x, y, style
            table.insert(point.lines, 1, line)
        else
            point.lines[#point.lines + 1] = line
        end
    end
    if miniX then Q.Collect(map, settings, add) else hotspots(map, settings, add) end
    Q.Notable(map, settings, add)
    Q.Services(map, settings, add)
    return points
end

local function draw(self)
    clear(self)
    local map = self:GetMap():GetMapID()
    if not map or not Q.module.db.on then return end
    local info = C_Map.GetMapInfo(map)
    local points
    if info and info.mapType == Enum.UIMapType.Continent then
        if not Q.module.db.continents then return end
        points = Q.ContinentPoints(map)
    else
        points = Q.MapPoints(map)
    end
    for _, point in pairs(points) do self:GetMap():AcquirePin(template, point, Q.module.db.size) end
end

local queued = false
function Q.Refresh()
    if queued then return end
    queued = true
    C_Timer.After(0.1, function()
        queued = false
        if provider and WorldMapFrame:IsShown() then provider:RefreshAllData() end
        Q.RefreshMinimap()
    end)
end

function Q.Attach()
    if provider then return end
    DaylightQuestAssistantPinMixin = CreateFromMixins(MapCanvasPinMixin, Pin)
    provider = CreateFromMixins(MapCanvasDataProviderMixin)
    provider.RemoveAllData = clear
    provider.RefreshAllData = draw
    WorldMapFrame:AddDataProvider(provider)
    Q.ServiceButton()
    Q.Refresh()
end
