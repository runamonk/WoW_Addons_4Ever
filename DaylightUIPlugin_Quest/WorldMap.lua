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
    area       = { priority = 1.5, label = "Quest area", icon = "progress", tint = gold, level = true },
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
    self.icon:SetTexture(style.file or (media .. style.icon .. ".png"))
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
    -- Quest areas: the level (or range) above, in the game's difficulty color.
    local low, high
    if style.level then
        for _, line in ipairs(point.lines) do
            local level = line.id and Q.QuestLevel(line.id)
            if level then
                low, high = math.min(low or level, level), math.max(high or level, level)
            end
        end
    end
    if low and not self.level then
        self.level = self:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        self.level:SetPoint("BOTTOM", self.icon, "TOP", 0, -2)
        local ds = DaylightUI.Style
        local shadow = ds and ds.TEXT_SHADOW or { 1, -1, 0.6 }
        self.level:SetShadowOffset(shadow[1], shadow[2])
        self.level:SetShadowColor(0, 0, 0, shadow[3])
    end
    if self.level then
        self.level:SetShown(low ~= nil)
        if low then
            local ds = DaylightUI.Style
            self.level:SetFont(ds and ds.FONT or "Interface\\AddOns\\DaylightUI\\Media\\fonts\\ExpresswayFree.ttf",
                math.max(10, math.floor(size * 0.55)), "OUTLINE")
            self.level:SetText(low == high and low or (low .. "-" .. high))
            local c = GetQuestDifficultyColor and GetQuestDifficultyColor(low)
            self.level:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
        end
    end
    -- The level above the dots belongs to the same marker: hovering or clicking
    -- it works like the dots themselves, without moving the icon or the hit area
    -- other pins are kept apart by.
    self:SetHitRectInsets(0, 0, low and -(math.max(10, math.floor(size * 0.55)) + 4) or 0, 0)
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
    -- A reused pin starts at its spot; Q.Spread moves it if it must.
    if self.leader then self.leader:Hide(); self.dot:Hide() end
    self.mapID = self:GetMap():GetMapID()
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
            -- A new parent takes its strata, under the flight badges; back on top.
            list:SetFrameStrata("TOOLTIP")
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

-- A quest area under the mouse shades its quests' areas, as the game's pins do,
-- through Daylight's journal (its own blob, so the map isn't tainted). nil puts
-- back what the journal shows: its open quest's area, or none.
-- Our own area for those quests: a soft red patch (apart from the game's
-- blue) at each of their mob and item spots (QuestLog.lua), merging where they
-- overlap. On the map's
-- canvas, at the game's quest area level, so it zooms with the map. Made with
-- no parent and moved onto the canvas, which works in a fight too.
local spotFrame, spotTex, drawn = nil, {}, {}
local SPOT_MAX = 300

-- The area doesn't take the mouse (the map's clicks pass through), so the
-- cursor is checked against its spots: over one, the quests there in a tooltip.
-- Not while something else (a pin) has the tooltip.
local tipKey
local function spotTip(self)
    local over, key = {}, ""
    local cx, cy
    if WorldMapFrame.GetNormalizedCursorPosition then cx, cy = WorldMapFrame:GetNormalizedCursorPosition() end
    if cx and cy and #drawn > 0 then
        local w, h, r = self:GetWidth(), self:GetHeight(), self.reach
        for _, p in ipairs(drawn) do
            if not over[p.id] and ((p.x - cx) * w) ^ 2 + ((p.y - cy) * h) ^ 2 <= r * r then
                over[p.id] = true
                over[#over + 1] = p.id
                key = key .. p.id .. ","
            end
        end
    end
    local mine = GameTooltip:IsOwned(self)
    if #over == 0 then
        if mine then GameTooltip:Hide() end
        tipKey = nil
        return
    end
    if GameTooltip:IsShown() and not mine then return end
    if mine and key == tipKey then return end
    tipKey = key
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    for _, id in ipairs(over) do
        GameTooltip:AddLine(Q.BadgeLine(id).title, 1, 0.82, 0)
    end
    GameTooltip:AddLine("Quest area", 1, 1, 1)
    GameTooltip:Show()
end

-- Whether the game has its own area for a quest: drawn on a frame of ours with
-- nothing shown (no fill or outline, cleared at once), then asked which quest
-- is at the quest's own spot (checked in game: its id, or nil with no area).
-- Asked once per map and quest.
local probe, hasArea = nil, {}
local function gameArea(child, map, id, pin)
    local key = map .. ":" .. id
    if hasArea[key] ~= nil then return hasArea[key] end
    if not probe then
        local ok, f = pcall(CreateFrame, "QuestPOIFrame")
        if not ok or not f then return false end
        probe = f
        probe:SetParent(child)
        probe:SetAllPoints(child)
        probe:EnableMouse(false)
        pcall(probe.SetFillAlpha, probe, 0)
        pcall(probe.SetBorderAlpha, probe, 0)
    end
    pcall(probe.SetMapID, probe, map)
    pcall(probe.DrawBlob, probe, id, true)
    local ok, found = pcall(probe.UpdateMouseOverTooltip, probe, pin.x, pin.y)
    pcall(probe.DrawNone, probe)
    hasArea[key] = ok and found == id
    return hasArea[key]
end

local function drawSpots(point)
    for _, t in ipairs(spotTex) do t:Hide() end
    drawn = {}
    local child = point and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
    if not child then return end
    if not spotFrame then
        spotFrame = CreateFrame("Frame")
        spotFrame:SetParent(child)
        spotFrame:SetAllPoints(child)
        spotFrame:EnableMouse(false)
        spotFrame:SetScript("OnUpdate", spotTip)
        spotFrame:SetScript("OnHide", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    end
    local levels = WorldMapFrame.pinFrameLevelsManager
    local def = levels and levels.definitions and levels.definitions.PIN_FRAME_LEVEL_QUEST_BLOB
    spotFrame:SetFrameLevel(def and def.startLevel or 2007)
    local w, h = child:GetWidth(), child:GetHeight()
    local size = w * 0.05
    spotFrame.reach = size * 0.4
    local n = 0
    local map = WorldMapFrame:GetMapID()
    for _, line in ipairs(point.lines) do
        local spots = line.id and Q.areaSpots and Q.areaSpots[line.id]
        -- The game's blue area is enough where it has one, and it draws it (its
        -- quest POIs on); with them off ours stand in for every quest.
        local gameOn = not (GetCVarBool and GetCVarBool("questPOI") == false)
        if spots and spots.pin and map and gameOn and gameArea(child, map, line.id, spots.pin) then spots = nil end
        for _, p in ipairs(spots or {}) do
            if n >= SPOT_MAX then break end
            n = n + 1
            local t = spotTex[n]
            if not t then
                t = spotFrame:CreateTexture(nil, "ARTWORK")
                t:SetTexture(media .. "areaglow.png")
                spotTex[n] = t
            end
            t:SetSize(size, size)
            t:ClearAllPoints()
            t:SetPoint("CENTER", spotFrame, "TOPLEFT", p[1] * w, -p[2] * h)
            t:Show()
            drawn[n] = { x = p[1], y = p[2], id = line.id, weight = 1 }
        end
    end
    -- Share the tint between overlapping glows so dense camps stay transparent.
    for i, p in ipairs(drawn) do
        for j = i + 1, n do
            local q = drawn[j]
            local d2 = ((p.x - q.x) * w)^2 + ((p.y - q.y) * h)^2
            if d2 < size * size / 4 then
                local overlap = 1 - 4 * d2 / (size * size)
                p.weight, q.weight = p.weight + overlap, q.weight + overlap
            end
        end
        spotTex[i]:SetVertexColor(1, 0.25, 0.2, 0.4 / p.weight)
    end
end

local function lightAreas(point)
    drawSpots(point or Q.selectedArea)
    local mod = DaylightUI:GetModule("Quests")
    local journal = mod and mod.enabled and mod.ns and mod.ns.Journal
    if not (journal and journal.Light) then return end
    if not point then
        local S = journal.S
        return journal.Light(S and S.page == "quest" and S.quest or nil)
    end
    local first
    for _, line in ipairs(point.lines) do
        if line.id and not first then
            first = line.id
            journal.Light(first)
        elseif line.id and journal.blob then
            pcall(journal.blob.DrawBlob, journal.blob, line.id, true)
        end
    end
end

function Pin:OnMouseEnter()
    local point = self.point
    if not point then return end
    if point.style == art.area and not self.isMinimap then
        self.lit = true
        lightAreas(point)
    end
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
    if self.lit then self.lit = nil; lightAreas(nil) end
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
    Q.Collect(map, settings, true, function(kind, x, y, id, title, source, text, index)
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

-- Daylight's flight masters, for the minimap (the world map has Daylight's own
-- pins): its list, its settings (yours only, or both sides) and its symbol in
-- its faction colors.
function Q.Flights(map, add)
    local skins = DaylightUI:GetModule("Skins")
    local pins = skins and skins.enabled and type(skins.ns) == "table" and skins.ns.MapPins
    if not (pins and pins.For and pins.Shows) then return end
    for _, p in ipairs(pins.For(map) or {}) do
        if p.family == "flight" and pins.Shows(p) then
            local kind = "flight" .. (p.side or 3)
            art[kind] = art[kind] or { priority = 0, service = true, label = "Flight master",
                file = "Interface\\AddOns\\DaylightUI\\Media\\mappin-flight.png" }
            art[kind].tint = pins.Color and pins.Color(p) or nil
            add(kind, p.x, p.y, nil, p.lines and p.lines[1] and p.lines[1][1] or "Flight master")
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
        -- The game marks a ready turn-in on the minimap itself, whatever its
        -- quest POI setting, so ours there would be a second "?".
        if miniX and kind == "turnin" then return end
        local style = art[kind] or art.event
        -- Group close spawns, keeping the most useful marker at its real position.
        local key = math.floor(x * cells) + math.floor(y * rows) * (cells + 1)
        -- A quest area at the same spot mustn't swallow its kill pin.
        if style.service or (not miniX and kind == "monster") then key = kind .. key end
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
    if miniX then Q.Collect(map, settings, false, add) else hotspots(map, settings, add) end
    Q.Notable(map, settings, add)
    Q.Services(map, settings, add)
    if miniX then Q.Flights(map, add) end
    return points
end

-- Whether a pin's tooltip mentions the map search (lower case, nil = no search):
-- any text of its lines (quest, objective, NPC, what it is) or its zone's name.
function Q.Matches(point, q)
    if not q then return true end
    local function has(s) return type(s) == "string" and s:lower():find(q, 1, true) ~= nil end
    if has(point.zone) then return true end
    for _, line in ipairs(point.lines) do
        for _, v in pairs(line) do
            if has(v) then return true end
        end
    end
    return false
end

-- The player arrow on the world map, the same chevron and color as on the
-- minimap. The game's own player dot is shrunk to nothing through its group
-- members provider (party and raid dots stay), and put back at its old size
-- when the option is off.
local PLAYER = "DaylightQuestAssistantPlayerTemplate"
local Player = {}
-- It takes no clicks, so the canvas needn't change protected pass-through in
-- combat (the game blocked that, as for our quest pins).
function Player:CheckMouseButtonPassthrough() end

-- The player arrow's picture, color and opacity, for both maps: the chosen
-- style, and the accent or the picked color.
Q.ARROW_STYLES = { faceted = true, arrowhead = true, chevron = true, dart = true, teardrop = true, pointer = true, game = true }
function Q.ArrowLook()
    local db = Q.module.db
    local style = Q.ARROW_STYLES[db.arrowStyle] and db.arrowStyle or "faceted"
    local r, g, b
    if db.arrowAccent then
        r, g, b = DaylightUI.Style.Accent()
    else
        local c = db.arrowColor or {}
        r, g, b = c[1] or c.r or 1, c[2] or c.g or 0.84, c[3] or c.b or 0.2
    end
    -- The game's own arrow, from the client (checked in game): grayed so the
    -- tint shows, its shading kept.
    if style == "game" then
        return "Interface\\Minimap\\MinimapArrow", r, g, b, db.arrowAlpha or 1, true
    end
    return media .. "player-" .. style .. ".png", r, g, b, db.arrowAlpha or 1, false
end

function Player:OnLoad()
    -- Over the other pins; the group members level when the map has one.
    local levels = WorldMapFrame.GetPinFrameLevelsManager and WorldMapFrame:GetPinFrameLevelsManager()
    local defs = levels and levels.definitions
    self:UseFrameLevelType(defs and defs.PIN_FRAME_LEVEL_GROUP_MEMBER and "PIN_FRAME_LEVEL_GROUP_MEMBER"
        or "PIN_FRAME_LEVEL_AREA_POI")
    self:SetScalingLimits(1, 1, 1.2)
    self.tex = self:CreateTexture(nil, "OVERLAY", nil, 7)
    self.tex:SetAllPoints()
    self:SetScript("OnUpdate", self.OnUpdate)
end

function Player:OnAcquired()
    local db = Q.module.db
    self:SetSize(db.mapArrowSize, db.mapArrowSize)
    local file, r, g, b, a, gray = Q.ArrowLook()
    self.tex:SetTexture(file)
    self.tex:SetDesaturated(gray)
    self.tex:SetVertexColor(r, g, b)
    self:SetAlpha(a)
end

function Player:OnUpdate()
    local map = self:GetMap():GetMapID()
    local pos = map and C_Map.GetPlayerMapPosition(map, "player")
    local facing = GetPlayerFacing and GetPlayerFacing()
    local x, y = pos and pos.x, pos and pos.y
    if type(x) ~= "number" or type(facing) ~= "number" or DaylightUI.IsSecret(x) then return self.tex:Hide() end
    self:SetPosition(x, y)
    self.tex:SetRotation(facing)
    self.tex:Show()
end

local stockPlayerSize
local function stockPlayer(show)
    for p in pairs(WorldMapFrame.dataProviders or {}) do
        if type(p) == "table" and type(p.SetUnitPinSize) == "function" and type(p.ShouldShowUnit) == "function" then
            local sizes = p.GetUnitPinSizesTable and p:GetUnitPinSizesTable()
            if sizes and sizes.player ~= nil then
                if show then
                    if stockPlayerSize then p:SetUnitPinSize("player", stockPlayerSize) end
                    stockPlayerSize = nil
                else
                    stockPlayerSize = stockPlayerSize or sizes.player
                    p:SetUnitPinSize("player", 0)
                end
                if p.pin and p.pin.SynchronizePinSizes then p.pin:SynchronizePinSizes() end
            end
            return
        end
    end
end

local function placePlayer(self)
    local map = self:GetMap()
    map:RemoveAllPinsByTemplate(PLAYER)
    local on = Q.module.db.arrow == true
    -- Only when it changes, so the game's sizes aren't touched for nothing.
    if on ~= (stockPlayerSize ~= nil) then stockPlayer(not on) end
    if on then map:AcquirePin(PLAYER) end
end

local function draw(self)
    clear(self)
    Q.selectedArea = nil
    drawSpots(nil)
    placePlayer(self)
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
    -- Names the search box suggests: from every pin of this map, before the filter.
    local words = {}
    local function word(s)
        s = type(s) == "string" and s:match("^%s*(.-)%s*$")
        if s and s ~= "" then words[s] = true end
    end
    for _, point in pairs(points) do
        word(point.zone)
        for _, line in ipairs(point.lines) do
            word(line.title)
            -- "Repair • Armorsmith": what it is, and its own title.
            local label, at = line.label, 1
            while type(label) == "string" do
                local s, e = label:find(" • ", at, true)
                word(label:sub(at, s and s - 1 or nil))
                if not s then break end
                at = e + 1
            end
        end
    end
    Q.searchWords = words
    for _, point in pairs(points) do
        if Q.Matches(point, Q.search) then self:GetMap():AcquirePin(template, point, Q.module.db.size) end
        -- The selected quest area (its waypoint set, or its quest picked) keeps its area drawn.
        if point.style == art.area and (Q.IsWaypoint(map, point.x, point.y) or Q.IsPicked(point)) then Q.selectedArea = point end
    end
    drawSpots(Q.selectedArea)
    Q.SpreadSoon()
end

-- Keeping pins apart. A pin that would cover another (ours, the game's, Daylight
-- UI's or another addon's) moves to the nearest free spot around it, with a line
-- back to a dot on its real spot. Higher priority pins are placed first and keep
-- their spot. Worked out on screen, so it's redone when the zoom settles.
local GAP = 1       -- px kept free around each pin
local ART = 0.8     -- share of a pin's frame its art fills; only that must stay clear
local RINGS = 8     -- how far out a pin may move, in half pin widths

-- A frame's art on screen: its box shrunk to ART around the middle.
local function box(f)
    local l, b, w, h = f:GetRect()
    if not l or not w or w <= 0 or h <= 0 then return end
    local s = f:GetEffectiveScale()
    local cx, cy = (l + w / 2) * s, (b + h / 2) * s
    local hw, hh = w * s * ART / 2, h * s * ART / 2
    return cx - hw, cy - hh, cx + hw, cy + hh
end

-- Small shown frames on the canvas, and inside its full-size layers (Daylight
-- UI's map pins sit in one). Errors are skipped: some frames are the game's own.
local function obstacles(child, skip)
    local out = {}
    local limit = child:GetWidth() * child:GetEffectiveScale() * 0.12
    local function visit(f, depth)
        if skip[f] or not f:IsVisible() then return end
        local x1, y1, x2, y2 = box(f)
        if not x1 then return end
        if x2 - x1 < limit and y2 - y1 < limit then
            if x2 - x1 >= 4 then out[#out + 1] = { x1, y1, x2, y2 } end
        elseif depth < 2 then
            for _, c in ipairs({ f:GetChildren() }) do pcall(visit, c, depth + 1) end
        end
    end
    for _, c in ipairs({ child:GetChildren() }) do pcall(visit, c, 1) end
    return out
end

local function free(list, x1, y1, x2, y2)
    for _, r in ipairs(list) do
        if x1 < r[3] and x2 > r[1] and y1 < r[4] and y2 > r[2] then return false end
    end
    return true
end

-- The line and dot from a moved pin back to its spot (dx, dy: the spot from the
-- pin, in screen px), or hidden when it hasn't moved.
local function leader(pin, dx, dy)
    if dx == 0 and dy == 0 then
        if pin.leader then pin.leader:Hide(); pin.dot:Hide() end
        return
    end
    if not pin.leader then
        pin.leader = pin:CreateLine(nil, "BACKGROUND")
        pin.dot = pin:CreateTexture(nil, "BACKGROUND", nil, 1)
        pin.dot:SetTexture(media .. "dot.png")
    end
    local e = pin:GetEffectiveScale()
    local ox, oy = dx / e, dy / e
    local len = math.sqrt(ox * ox + oy * oy)
    local from = pin.iconSize * 0.4   -- start at the icon's edge, not under it
    local c = pin.point.style.tint or { 1, 1, 1 }
    pin.leader:SetStartPoint("CENTER", pin, ox / len * from, oy / len * from)
    pin.leader:SetEndPoint("CENTER", pin, ox, oy)
    pin.leader:SetThickness(1.5 / e)
    pin.leader:SetColorTexture(c[1], c[2], c[3], 0.85)
    pin.dot:SetSize(8 / e, 8 / e)
    pin.dot:ClearAllPoints()
    pin.dot:SetPoint("CENTER", pin, "CENTER", ox, oy)
    pin.dot:SetVertexColor(c[1], c[2], c[3])
    pin.leader:Show()
    pin.dot:Show()
    Q.Highlight(pin)
end

function Q.Spread()
    local child = WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
    if not (child and WorldMapFrame:IsVisible()) then return end
    local ours, skip = {}, {}
    for pin in WorldMapFrame:EnumeratePinsByTemplate(template) do
        if pin.point then ours[#ours + 1] = pin; skip[pin] = true end
    end
    if #ours == 0 then return end
    local others = obstacles(child, skip)
    local s = child:GetEffectiveScale()
    local left, top = child:GetLeft() * s, child:GetTop() * s
    local cw, ch = child:GetWidth() * s, child:GetHeight() * s
    -- Zone badges and turn-ins first, then by spot so it's the same every time.
    local function rank(p) return p.point.style.priority or 9 end
    table.sort(ours, function(a, b)
        if rank(a) ~= rank(b) then return rank(a) > rank(b) end
        if a.point.y ~= b.point.y then return a.point.y < b.point.y end
        return a.point.x < b.point.x
    end)
    local placed = {}
    for _, pin in ipairs(ours) do
        local p = pin.point
        local x, y = left + p.x * cw, top - p.y * ch
        local half = pin:GetWidth() * pin:GetEffectiveScale() * ART / 2 + GAP
        local function fits(cx, cy)
            local x1, y1, x2, y2 = cx - half, cy - half, cx + half, cy + half
            return x1 >= left and x2 <= left + cw and y1 >= top - ch and y2 <= top
                and free(others, x1, y1, x2, y2) and free(placed, x1, y1, x2, y2)
        end
        local bx, by = x, y
        if not fits(x, y) then
            for ring = 1, RINGS do
                -- Half a pin further out each ring, so it stops at the first clear spot.
                local r, n, found = ring * half, 6 + 4 * ring, false
                for k = 0, n - 1 do
                    -- Start straight up and go round, so pins fan out evenly.
                    local a = math.pi / 2 + k * 2 * math.pi / n
                    local cx, cy = x + r * math.cos(a), y + r * math.sin(a)
                    if fits(cx, cy) then bx, by, found = cx, cy, true; break end
                end
                if found then break end
            end
        end
        placed[#placed + 1] = { bx - half, by - half, bx + half, by + half }
        pin:SetPosition(p.x + (bx - x) / cw, p.y - (by - y) / ch)
        leader(pin, x - bx, y - by)
    end
end

-- Once now and once shortly after, for pins other providers add a little later.
local spreadToken = 0
function Q.SpreadSoon()
    spreadToken = spreadToken + 1
    local mine = spreadToken
    C_Timer.After(0, function() if mine == spreadToken then Q.Spread() end end)
    C_Timer.After(0.3, function() if mine == spreadToken then Q.Spread() end end)
end

-- The canvas has no zoom callback, so its size is watched while the map is
-- shown, and pins are spread again once it stops changing.
local function watchZoom()
    local child = WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
    if not child then return end
    local w, sc, still = 0, 0, 0
    local watch = CreateFrame("Frame", nil, WorldMapFrame)
    watch:SetScript("OnUpdate", function(_, elapsed)
        local nw, ns = child:GetWidth(), child:GetScale()
        if nw ~= w or ns ~= sc then
            w, sc, still = nw, ns, 0.15
        elseif still > 0 then
            still = still - elapsed
            if still <= 0 then Q.Spread() end
        end
    end)
end

-- The game's own quest pins (QuestPinTemplate), when its quest POIs are on:
-- hidden where ours stand in, a quest under way (our quest area marker) and a
-- turn-in while ours show. Read from its icon, so a recycled pin is looked at
-- again when the game sets a new one. Shown again only if it was us that hid it,
-- in the game's own look; icons we don't know (numbered ones) are left alone.
local QUEST_PIN = "QuestPinTemplate"

local function restyle(pin)
    local icon = pin.Display and pin.Display.Icon
    if not icon then return end
    if not pin.daylightHooked then
        pin.daylightHooked = true
        hooksecurefunc(icon, "SetAtlas", function() restyle(pin) end)
    end
    local atlas, db = icon:GetAtlas(), Q.module.db
    local done = type(atlas) == "string" and (atlas:find("Complete") or atlas:find("[Tt]urn[Ii]n"))
    local going = type(atlas) == "string" and atlas:find("In%-Progress")
    local hide = db.on and (going or done and db.turnins)
    if hide then pin.daylightHidden = true; pin:Hide()
    elseif pin.daylightHidden then pin.daylightHidden = nil; pin:Show() end
end

-- The game's map pin (WaypointLocationPinTemplate: an Icon, Tracked or
-- Untracked, and a hover Highlight, checked in game) in our look. Its icon and
-- highlight go see-through and our shape sits on top; the pin stays the game's,
-- tooltip, Shift-click share and removing it (any click) included. Full strength while
-- followed, a pulse ring then if wanted, a little bigger under the mouse.
local WAYPOINT_PIN = "WaypointLocationPinTemplate"
-- Flag and pin stand on the spot with their foot: shift up (and right) by this
-- much of the size.
local FOOT = { flag = { 0.19, 0.42 }, pin = { 0, 0.44 }, arrow = { 0, 0.45 } }
local WAYPOINT_STYLES = { diamond = true, dot = true, bullseye = true, star = true, flag = true, pin = true, crosshair = true, arrow = true }

-- The arrow style bobs a little above its spot. Restarted only when its
-- height changes, so a refresh doesn't make it stutter.
function Q.Bob(tex, on, size)
    if not tex.bob then
        tex.bob = tex:CreateAnimationGroup()
        tex.bob:SetLooping("BOUNCE")
        tex.bob.move = tex.bob:CreateAnimation("Translation")
        tex.bob.move:SetDuration(0.6)
        tex.bob.move:SetSmoothing("IN_OUT")
    end
    local dy = on and math.floor(size * 0.15 + 0.5) or nil
    if dy == tex.bob.dy then return end
    tex.bob.dy = dy
    tex.bob:Stop()
    if dy then
        tex.bob.move:SetOffset(0, dy)
        tex.bob:Play()
    end
end

-- The waypoint pin's picture, color and foot offset, for both maps.
function Q.WaypointLook()
    local db = Q.module.db
    local style = WAYPOINT_STYLES[db.waypointStyle] and db.waypointStyle or "diamond"
    local r, g, b
    if db.waypointAccent then
        r, g, b = DaylightUI.Style.Accent()
    else
        local c = db.waypointColor or {}
        r, g, b = c[1] or c.r or 1, c[2] or c.g or 0.84, c[3] or c.b or 0.2
    end
    return media .. "waypoint-" .. style .. ".png", r, g, b, FOOT[style] or { 0, 0 }, style == "arrow"
end

-- The pulse: a ring that grows from the pin and fades, over and over.
function Q.AddPulse(parent)
    local ring = parent:CreateTexture(nil, "OVERLAY", nil, 6)
    ring:SetTexture(media .. "selected.png")
    ring:SetPoint("CENTER")
    local anim = ring:CreateAnimationGroup()
    anim:SetLooping("REPEAT")
    local grow = anim:CreateAnimation("Scale")
    grow:SetScaleFrom(0.6, 0.6)
    grow:SetScaleTo(1.8, 1.8)
    grow:SetDuration(1.4)
    local fade = anim:CreateAnimation("Alpha")
    fade:SetFromAlpha(0.9)
    fade:SetToAlpha(0)
    fade:SetDuration(1.4)
    return ring, anim
end

local function restyleWaypoint(pin)
    local icon = pin.Icon
    if not icon then return end
    local db = Q.module.db
    if not pin.daylight then
        pin.daylight = pin:CreateTexture(nil, "OVERLAY", nil, 7)
        pin.daylightPulse, pin.daylightAnim = Q.AddPulse(pin)
        hooksecurefunc(icon, "SetAtlas", function() restyleWaypoint(pin) end)
        pin:HookScript("OnEnter", function(self) self.daylightOver = true; restyleWaypoint(self) end)
        pin:HookScript("OnLeave", function(self) self.daylightOver = nil; restyleWaypoint(self) end)
        -- A plain click takes it off; the game's only toggles following (Ctrl-click
        -- removes). After the game's own handler, so Shift-click still shares.
        pin:HookScript("OnMouseUp", function(self, button)
            if button ~= "LeftButton" or not Q.module.db.waypointPin or not self:IsMouseOver() then return end
            if IsModifiedClick("CHATLINK") or IsControlKeyDown() then return end
            if not (C_Map.HasUserWaypoint and C_Map.HasUserWaypoint()) then return end
            Q.waypoint = nil
            C_Map.ClearUserWaypoint()
            C_SuperTrack.SetSuperTrackedUserWaypoint(false)
        end)
    end
    local on = db.waypointPin
    icon:SetAlpha(on and 0 or 1)
    if pin.Highlight then pin.Highlight:SetAlpha(on and 0 or 1) end
    pin.daylight:SetShown(on)
    local atlas = icon:GetAtlas()
    local followed = type(atlas) == "string" and not atlas:find("Untracked") or Q.WaypointFollowed()
    local pulse = on and followed and db.waypointPulse
    pin.daylightPulse:SetShown(pulse)
    if pulse then pin.daylightAnim:Play() else pin.daylightAnim:Stop() end
    if not on then return end
    local size = db.waypointSize * (pin.daylightOver and 1.2 or 1)
    local file, r, g, b, foot, bobs = Q.WaypointLook()
    Q.Bob(pin.daylight, bobs, db.waypointSize)
    pin.daylight:SetTexture(file)
    pin.daylight:SetVertexColor(r, g, b)
    pin.daylight:SetAlpha(followed and 1 or 0.6)
    pin.daylight:SetSize(size, size)
    pin.daylight:ClearAllPoints()
    pin.daylight:SetPoint("CENTER", pin, "CENTER", foot[1] * size, foot[2] * size)
    pin.daylightPulse:SetSize(size * 1.4, size * 1.4)
    pin.daylightPulse:SetVertexColor(r, g, b)
end

local function restyleQuestPins()
    if not WorldMapFrame:IsShown() then return end
    for pin in WorldMapFrame:EnumeratePinsByTemplate(QUEST_PIN) do restyle(pin) end
    for pin in WorldMapFrame:EnumeratePinsByTemplate(WAYPOINT_PIN) do restyleWaypoint(pin) end
end

-- The game's quest POIs (its pins, areas and the minimap waypoint arrow) off
-- while ours show and the option is on. What was turned off here is remembered
-- and turned back on when either goes off. Not changed in a fight.
local function gamePOI()
    local db = Q.module.db
    if InCombatLockdown() or not (GetCVar and SetCVar) then return end
    local hide = db.on and db.hideGamePOI
    if hide and GetCVar("questPOI") ~= "0" then
        SetCVar("questPOI", "0")
        db.poiOff = true
    elseif not hide and db.poiOff then
        SetCVar("questPOI", "1")
        db.poiOff = nil
    end
end

local queued = false
function Q.Refresh()
    if queued then return end
    queued = true
    C_Timer.After(0.1, function()
        queued = false
        gamePOI()
        if provider and WorldMapFrame:IsShown() then provider:RefreshAllData() end
        restyleQuestPins()
        Q.RefreshMinimap()
    end)
end

function Q.Attach()
    if provider then return end
    DaylightQuestAssistantPinMixin = CreateFromMixins(MapCanvasPinMixin, Pin)
    DaylightQuestAssistantPlayerMixin = CreateFromMixins(MapCanvasPinMixin, Player)
    provider = CreateFromMixins(MapCanvasDataProviderMixin)
    provider.RemoveAllData = clear
    provider.RefreshAllData = draw
    WorldMapFrame:AddDataProvider(provider)
    -- The game's quest and waypoint pins, each time it lays some out (once a
    -- frame at most).
    local pending = false
    hooksecurefunc(WorldMapFrame, "AcquirePin", function(_, kind)
        if (kind ~= QUEST_PIN and kind ~= WAYPOINT_PIN) or pending then return end
        pending = true
        C_Timer.After(0, function() pending = false; restyleQuestPins() end)
    end)
    watchZoom()
    Q.ServiceButton()
    Q.Refresh()
end
