local _, Q = ...
local npcs, objects, flags = Q.npcs, Q.objects, Q.npcFlags
local byMap = {}
local indexing, indexed

-- Profession by trainer title ("Expert Leatherworker", "Herbalist", "Physician").
Q.professions = {
    { key = "alchemy", label = "Alchemy", match = { "Alchem" } },
    { key = "blacksmithing", label = "Blacksmithing", match = { "Blacksmith", "Armorsmith", "Weaponsmith", "Armor Crafter", "Weapon Crafter" } },
    { key = "enchanting", label = "Enchanting", match = { "Enchant" } },
    { key = "engineering", label = "Engineering", match = { "Engineer" } },
    { key = "leatherworking", label = "Leatherworking", match = { "Leather" } },
    { key = "tailoring", label = "Tailoring", match = { "Tailor" } },
    { key = "herbalism", label = "Herbalism", match = { "Herbalis" } },
    { key = "mining", label = "Mining", match = { "Miner", "Mining" } },
    { key = "skinning", label = "Skinning", match = { "Skinn" } },
    { key = "cooking", label = "Cooking", match = { "Cook", "Butcher" } },
    { key = "fishing", label = "Fishing", match = { "Fisher", "Fishing" } },
    { key = "firstaid", label = "First Aid", match = { "First Aid", "Medic", "Physician", "Surgeon" } },
}

local function has(value, flag)
    return flag and value % (flag * 2) >= flag
end

local function profession(title)
    for _, p in ipairs(Q.professions) do
        for _, word in ipairs(p.match) do
            if title:find(word, 1, true) then return p.key end
        end
    end
end

local function place(id, source, entry)
    for area, points in pairs(source.spawns(id) or {}) do
        local map = Q.MapFor(area)
        for _, p in ipairs(points) do
            -- Negative coordinates are inside an instance.
            if map and p[1] >= 0 and p[1] <= 100 and p[2] >= 0 and p[2] <= 100 then
                local list = byMap[map] or {}
                byMap[map] = list
                list[#list + 1] = { entry, p[1] / 100, p[2] / 100 }
            end
        end
    end
end

local side, className, classFile
local function index(id)
    local f = npcs.npcFlags(id) or 0
    local auction, trainer = has(f, flags.AUCTIONEER), has(f, flags.TRAINER)
    if not (auction or trainer) then return end
    -- Only your side's (or neutral) services.
    local faction = npcs.friendlyToFaction(id)
    if not faction or (side and not faction:find(side, 1, true)) then return end
    local name, title = npcs.name(id) or "?", npcs.subName(id) or ""
    if auction then place(id, npcs, { kind = "auction", name = name }) end
    if not trainer then return end
    if (className and title:find(className, 1, true)) or (classFile == "HUNTER" and title == "Pet Trainer") then
        place(id, npcs, { kind = "classtrainer", name = name, title = title })
    else
        local key = profession(title)
        if key then place(id, npcs, { kind = "proftrainer", name = name, title = title, prof = key }) end
    end
end

function Q.IndexServices()
    if indexing or indexed then return end
    indexing = true
    local faction = UnitFactionGroup("player")
    side = faction == "Alliance" and "A" or faction == "Horde" and "H" or nil
    className, classFile = UnitClass("player")
    local color = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    if color then Q.art.classtrainer.tint = { color.r, color.g, color.b } end
    for _, id in ipairs(objects.IdsByName("Mailbox") or {}) do place(id, objects, { kind = "mailbox", name = "Mailbox" }) end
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

local keys = { mailbox = "trackMail", auction = "trackAuction", classtrainer = "trackClass" }
local function wanted(settings, e)
    if e.prof then return settings["track_" .. e.prof] end
    return settings[keys[e.kind]]
end

function Q.TracksServices(settings)
    if settings.trackMail or settings.trackAuction or settings.trackClass then return true end
    for _, p in ipairs(Q.professions) do
        if settings["track_" .. p.key] then return true end
    end
    return false
end

local function toggle(key)
    DaylightUI:Set("QuestAssistant", key, not Q.module.db[key])
end
local function checked(key) return Q.module.db[key] == true end

local function menu(_, root)
    root:CreateTitle("Track in this zone")
    root:CreateCheckbox("Mailboxes", checked, toggle, "trackMail")
    root:CreateCheckbox("Auction house", checked, toggle, "trackAuction")
    root:CreateCheckbox("Class trainers", checked, toggle, "trackClass")
    local sub = root:CreateButton("Profession trainers")
    for _, p in ipairs(Q.professions) do sub:CreateCheckbox(p.label, checked, toggle, "track_" .. p.key) end
end

-- A round button right of the map's waypoint button (the one that's always there).
local button
local function paint(over)
    local style = DaylightUI.Style
    local back = style.BackColor()
    button.disc:SetVertexColor(back[1], back[2], back[3], 0.92)
    if over or Q.TracksServices(Q.module.db) then
        button.ring:SetVertexColor(style.Accent())
    else
        button.ring:SetVertexColor(0.55, 0.55, 0.58)
    end
    local v = over and 1 or 0.85
    button.icon:SetVertexColor(v, v, v)
end

function Q.ServiceButton()
    if button or not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    local map = WorldMapFrame
    local anchor = map.WorldMapTrackingPinButton
    button = CreateFrame("Button", nil, map)
    local size = anchor and anchor:GetWidth() or 0
    if size < 16 then size = 32 end
    button:SetSize(size, size)
    if anchor then
        button:SetPoint("LEFT", anchor, "RIGHT", 4, 0)
        button:SetFrameLevel(anchor:GetFrameLevel() + 1)
    else
        button:SetPoint("TOPLEFT", map.ScrollContainer, "TOPLEFT", 8, -8)
        button:SetFrameLevel(10000)
    end
    local media = "Interface\\AddOns\\DaylightUI\\Media\\"
    button.disc = button:CreateTexture(nil, "BACKGROUND")
    button.disc:SetTexture(media .. "shape-circle.png")
    button.disc:SetAllPoints()
    button.ring = button:CreateTexture(nil, "BORDER")
    button.ring:SetTexture(media .. "map-ring.png")
    button.ring:SetAllPoints()
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetTexture(Q.media .. "services.png")
    button.icon:SetPoint("CENTER")
    button.icon:SetSize(size * 0.62, size * 0.62)
    paint(false)
    button:SetScript("OnEnter", function(self)
        paint(true)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Track in this zone")
        GameTooltip:AddLine("Mailboxes, auctioneers and trainers.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        paint(false)
        GameTooltip:Hide()
    end)
    button:SetScript("OnClick", function(self)
        GameTooltip:Hide()
        MenuUtil.CreateContextMenu(self, menu)
    end)
    -- Keep the ring lit while something is tracked.
    DaylightUI.On("SettingChanged", function(scope)
        if scope == "QuestAssistant" then paint(button:IsMouseOver()) end
    end)
end

function Q.Services(map, settings, add)
    if not Q.TracksServices(settings) then return end
    Q.IndexServices()
    for _, row in ipairs(byMap[map] or {}) do
        local e = row[1]
        if wanted(settings, e) then add(e.kind, row[2], row[3], nil, e.name, e.title) end
    end
end
