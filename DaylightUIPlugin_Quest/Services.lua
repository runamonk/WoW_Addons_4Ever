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

-- Vendors, in menu order. Services by NPC flag; the rest by the first title
-- that matches ("Leather Armor Merchant", "Bartender"), vendors only.
Q.vendors = {
    { key = "repair", label = "Repair", icon = "repair", flag = "REPAIR" },
    { key = "inn", label = "Innkeeper", icon = "inn", flag = "INNKEEPER" },
    { key = "bank", label = "Banker", icon = "bank", flag = "BANKER" },
    { key = "stable", label = "Stable master", icon = "stable", flag = "STABLEMASTER" },
    { key = "goods", label = "General goods", icon = "goods", match = { "General", "Tradesman", "Bag", "Provisioner" } },
    { key = "food", label = "Food & drink", icon = "food", match = { "Food", "Drink", "Baker", "Bartender", "Barmaid", "Waitress",
        "Butcher", "Meat", "Fruit", "Bread", "Chef", "Mushroom", "Fish Vendor", "Fish Merchant", "Sweet", "Cheese", "Wine",
        "Beverage", "Vintner", "Brew", "Pie Vendor", "Ice Cream" } },
    { key = "supplies", label = "Trade supplies", icon = "supplies", match = { "Trade", "Supplies", "Supplier", "Recipe",
        "Tackle", "Engineering Goods" } },
    { key = "reagents", label = "Reagents & poisons", icon = "reagents", match = { "Reagent", "Poison", "Potion" } },
    { key = "weapons", label = "Weapons", icon = "weapons", match = { "Weapon", "Blade", "Axe", "Staff", "Mace", "Sword",
        "Dagger", "Bow", "Gun", "Fletcher", "Wand", "Thrown", "Ammunition" } },
    { key = "armor", label = "Armor", icon = "armor", match = { "Armor", "Clothier", "Robe", "Shield", "Cobbler" } },
    { key = "quartermaster", label = "Quartermasters", icon = "quartermaster", match = { "Quartermaster", "Supply Officer",
        "Argent Dawn", "Thorium Brotherhood", "Cenarion", "Timbermaw", "Zandalar", "Hydraxian" } },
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

-- Shown with your class trainers. Matched by title alone: demon trainers sell
-- grimoires and have no trainer flag, nor do some of Forever's pet trainers.
local extras = {
    MAGE = { ["Portal Trainer"] = "portaltrainer" },
    WARLOCK = { ["Demon Trainer"] = "pettrainer" },
    HUNTER = { ["Pet Trainer"] = "pettrainer" },
}

local side, className, classFile
local function index(id)
    local f = npcs.npcFlags(id) or 0
    local title = npcs.subName(id) or ""
    local extra = extras[classFile] and extras[classFile][title]
    local auction, trainer, vendor = has(f, flags.AUCTIONEER), has(f, flags.TRAINER), has(f, flags.VENDOR)
    local services = false
    for _, v in ipairs(Q.vendors) do
        if v.flag and has(f, flags[v.flag]) then services = true end
    end
    if not (auction or trainer or extra or vendor or services) then return end
    -- Only your side's (or neutral) services.
    local faction = npcs.friendlyToFaction(id)
    if not faction or (side and not faction:find(side, 1, true)) then return end
    local name = npcs.name(id) or "?"
    if auction then place(id, npcs, { kind = "auction", name = name }) end
    -- Every service it offers, plus the first group its title fits.
    local matched = false
    for _, v in ipairs(Q.vendors) do
        local hit = v.flag and has(f, flags[v.flag])
        if not hit and v.match and vendor and not matched then
            for _, word in ipairs(v.match) do
                if title:find(word, 1, true) then hit, matched = true, true; break end
            end
        end
        if hit then place(id, npcs, { kind = "vendor_" .. v.key, name = name, title = title ~= "" and title or nil, vendor = v.key }) end
    end
    if extra then return place(id, npcs, { kind = extra, name = name, title = title }) end
    if not trainer then return end
    if className and title:find(className, 1, true) then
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

local keys = { mailbox = "trackMail", auction = "trackAuction", classtrainer = "trackClass",
    portaltrainer = "trackClass", pettrainer = "trackClass" }
local function wanted(settings, e)
    if e.prof then return settings["track_" .. e.prof] end
    if e.vendor then return settings["vendor_" .. e.vendor] end
    return settings[keys[e.kind]]
end

function Q.TracksServices(settings)
    if settings.trackMail or settings.trackAuction or settings.trackClass then return true end
    for _, p in ipairs(Q.professions) do
        if settings["track_" .. p.key] then return true end
    end
    for _, v in ipairs(Q.vendors) do
        if settings["vendor_" .. v.key] then return true end
    end
    return false
end

local function toggle(key)
    DaylightUI:Set("QuestAssistant", key, not Q.module.db[key])
end
local function checked(key) return Q.module.db[key] == true end

-- Daylight's own menu of switches. Blizzard's menu rebuilds its rows on every
-- tick, and the skin redressing them made the whole list flash.
local menuKeys = { "head", "trackMail", "trackAuction", "trackClass", "profs" }
local menuText = { head = "Track in this zone", trackMail = "Mailboxes", trackAuction = "Auction house",
    trackClass = "Class trainers", profs = "Profession trainers" }
for _, p in ipairs(Q.professions) do
    menuKeys[#menuKeys + 1] = "track_" .. p.key
    menuText["track_" .. p.key] = p.label
end
menuKeys[#menuKeys + 1] = "vendors"
menuText.vendors = "Vendors"
for _, v in ipairs(Q.vendors) do
    menuKeys[#menuKeys + 1] = "vendor_" .. v.key
    menuText["vendor_" .. v.key] = v.label
end
local menuOpts = { keepOpen = true, rows = #menuKeys, checked = checked, titles = { head = true, profs = true, vendors = true } }
local function openMenu(owner)
    DaylightUI.Widgets.OpenMenu(owner, menuKeys, menuText, nil, function(key)
        if not menuOpts.titles[key] then toggle(key) end
    end, 180, menuOpts)
end

-- A round button right of the top one in the map's top-left stack (Forever's
-- own buttons, which come and go by map). Found when the map opens.
local button
local function corner()
    local map = WorldMapFrame
    local left, top = map.ScrollContainer:GetLeft(), map.ScrollContainer:GetTop()
    if not left then return end
    local best
    for _, o in ipairs(map.overlayFrames or {}) do
        local l, t = o:IsShown() and o:GetLeft(), o:GetTop()
        if l and t and l - left > -4 and l - left < 80 and top - t > -4 and top - t < 80
            and (not best or t > best:GetTop()) then best = o end
    end
    return best
end

local function seat()
    local anchor = corner()
    if not anchor or anchor == button.anchor then return end
    button.anchor = anchor
    local size = math.max(20, math.min(40, anchor:GetHeight()))
    button:SetSize(size, size)
    button.icon:SetSize(size * 0.62, size * 0.62)
    button:ClearAllPoints()
    button:SetPoint("LEFT", anchor, "RIGHT", 4, 0)
    button:SetFrameLevel(anchor:GetFrameLevel() + 1)
end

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
    if button or not (DaylightUI.Widgets and DaylightUI.Widgets.OpenMenu) then return end
    local map = WorldMapFrame
    local size = 32
    button = CreateFrame("Button", nil, map)
    button:SetSize(size, size)
    -- Until the map has shown: clear of the top-left button's spot.
    button:SetPoint("TOPLEFT", map.ScrollContainer, "TOPLEFT", 52, -8)
    button:SetFrameLevel(10000)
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
        openMenu(self)
    end)
    map:HookScript("OnShow", function() C_Timer.After(0, seat) end)
    if map:IsShown() then C_Timer.After(0, seat) end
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
