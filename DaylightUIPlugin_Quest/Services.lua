local _, Q = ...
local npcs, objects, flags = Q.npcs, Q.objects, Q.npcFlags
local byMap = {}
local indexing, indexed

-- Profession by trainer title ("Expert Leatherworker", "Herbalist", "Physician").
-- skill: the game's skill line id, to know which ones you have.
Q.professions = {
    { key = "alchemy", label = "Alchemy", skill = 171, match = { "Alchem" } },
    { key = "blacksmithing", label = "Blacksmithing", skill = 164, match = { "Blacksmith", "Armorsmith", "Weaponsmith", "Armor Crafter", "Weapon Crafter" } },
    { key = "enchanting", label = "Enchanting", skill = 333, match = { "Enchant" } },
    { key = "engineering", label = "Engineering", skill = 202, match = { "Engineer" } },
    { key = "leatherworking", label = "Leatherworking", skill = 165, match = { "Leather" } },
    { key = "tailoring", label = "Tailoring", skill = 197, match = { "Tailor" } },
    { key = "herbalism", label = "Herbalism", skill = 182, match = { "Herbalis" } },
    { key = "mining", label = "Mining", skill = 186, match = { "Miner", "Mining" } },
    { key = "skinning", label = "Skinning", skill = 393, match = { "Skinn" } },
    { key = "cooking", label = "Cooking", skill = 185, secondary = true, match = { "Cook", "Butcher" } },
    { key = "fishing", label = "Fishing", skill = 356, secondary = true, match = { "Fisher", "Fishing" } },
    { key = "firstaid", label = "First Aid", skill = 129, secondary = true, match = { "First Aid", "Medic", "Physician", "Surgeon" } },
}

-- "Active": the trainers you'd visit. Secondaries always; primaries all of
-- them until you've picked two, then just those two.
local function activeProfessions()
    local known, primaries = {}, 0
    if GetProfessions and GetProfessionInfo then
        local list = { GetProfessions() }
        for i = 1, table.maxn(list) do
            if list[i] then
                local skill = select(7, GetProfessionInfo(list[i]))
                if skill then known[skill] = true end
                if i <= 2 then primaries = primaries + 1 end
            end
        end
    end
    local show = {}
    for _, p in ipairs(Q.professions) do
        show[p.key] = p.secondary or primaries < 2 or known[p.skill] or false
    end
    return show
end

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
    -- Not vendors: listed with the mailboxes in the menu (head).
    { key = "spirit", label = "Spirit healer", icon = "spirit", flag = "SPIRIT_HEALER", head = true },
    { key = "battle", label = "Battlemaster", icon = "battlemaster", flag = "BATTLEMASTER", head = true },
    { key = "guild", label = "Guild master", icon = "guild", flag = "PETITIONER", head = true },
    -- No flag of their own: a trainer with exactly this title.
    { key = "weaponmaster", label = "Weapon master", icon = "weaponmaster", trainerTitle = "Weapon Master", head = true },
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
        local hit = (v.flag and has(f, flags[v.flag])) or (trainer and v.trainerTitle == title)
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
        if key then place(id, npcs, { kind = "prof_" .. key, name = name, title = title, prof = key }) end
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
local function wanted(settings, e, active)
    if e.prof then return settings["track_" .. e.prof] or (active and active[e.prof]) end
    if e.vendor then return settings["vendor_" .. e.vendor] end
    return settings[keys[e.kind]]
end

function Q.TracksServices(settings)
    if settings.trackMail or settings.trackAuction or settings.trackClass or settings.trackActive then return true end
    for _, p in ipairs(Q.professions) do
        if settings["track_" .. p.key] then return true end
    end
    for _, v in ipairs(Q.vendors) do
        if settings["vendor_" .. v.key] then return true end
    end
    return false
end

-- Rows that are Daylight's own map settings (window skins), not ours; the menu
-- only flips them. Daylight draws these, so they keep its symbols.
local duiKeys = { fog = "mapReveal", dungeons = "mapDungeons", flights = "mapFlights",
    flightsAll = "mapFlightsAll", travel = "mapTravel" }

-- Off when the skins are, or on a stitched map (it draws its own); the other
-- faction's flight masters also need flight masters on.
local function duiOff(key)
    local skins = DaylightUI:GetModule("Skins")
    local open = DaylightUI.OpenMap
    if not (skins and skins.enabled) or (open and open.Stitched and open.Stitched()) then return true end
    return key == "flightsAll" and DaylightUI:Get("Skins", "mapFlights") == false
end

-- Read the way Daylight does: these three count as on unless set to false.
local duiOnUnlessFalse = { dungeons = true, flights = true, travel = true }

local function checked(key)
    local dui = duiKeys[key]
    if dui then
        local v = DaylightUI:Get("Skins", dui)
        if duiOnUnlessFalse[key] then return v ~= false end
        return v == true
    end
    return Q.module.db[key] == true
end

local function toggle(key)
    local dui = duiKeys[key]
    if dui then
        if not duiOff(key) then DaylightUI:Set("Skins", dui, not checked(key)) end
        return
    end
    if (key == "low" or key == "repeatable") and not Q.module.db.available then return end
    DaylightUI:Set("QuestAssistant", key, not Q.module.db[key])
end

-- Two lists of switches side by side, in Daylight's menu look (W.OpenMenu
-- holds one list). Services and vendors on the left, professions on the right.
local titles = { head = "Services", notable = "Notable mobs", vendors = "Vendors",
    profs = "Profession trainers", starts = "Quest starts", map = "Map" }
local menuText = { trackMail = "Mailboxes", trackAuction = "Auction house", trackClass = "Class trainers",
    trackActive = "Active", rares = "Rares", named = "Named elites", fog = "Hide fog of war",
    dungeons = "Dungeons and raids", flights = "Flight masters", flightsAll = "Other faction's flights",
    travel = "Boats and zeppelins", available = "Available", low = "Low level", repeatable = "Repeatable" }
local columns = { { "head", "trackMail", "trackAuction", "trackClass" }, { "profs", "trackActive" } }
-- Services that aren't vendors (head = true) sit with the mailboxes.
for _, v in ipairs(Q.vendors) do
    if v.head then table.insert(columns[1], "vendor_" .. v.key) end
end
for _, key in ipairs({ "flights", "flightsAll", "travel" }) do table.insert(columns[1], key) end
for _, key in ipairs({ "notable", "rares", "named", "vendors" }) do table.insert(columns[1], key) end
for _, v in ipairs(Q.vendors) do
    if not v.head then table.insert(columns[1], "vendor_" .. v.key) end
    menuText["vendor_" .. v.key] = v.label
end
for _, p in ipairs(Q.professions) do
    table.insert(columns[2], "track_" .. p.key)
    menuText["track_" .. p.key] = p.label
end
for _, key in ipairs({ "starts", "available", "low", "repeatable", "map", "fog", "dungeons" }) do
    table.insert(columns[2], key)
end
-- Each section A to Z by its label; the other faction's flights stay under
-- flight masters, since they hang off them.
for c, list in ipairs(columns) do
    local out, run = {}, {}
    local function flush()
        table.sort(run, function(a, b) return menuText[a]:lower() < menuText[b]:lower() end)
        for _, key in ipairs(run) do
            out[#out + 1] = key
            if key == "flights" then out[#out + 1] = "flightsAll" end
        end
        run = {}
    end
    for _, key in ipairs(list) do
        if titles[key] then
            flush()
            out[#out + 1] = key
        elseif key ~= "flightsAll" then
            run[#run + 1] = key
        end
    end
    flush()
    columns[c] = out
end

local ROW, WIDTH, ICON = 26, 214, 18
local popup, button

-- The map pin's art for a row, so the list reads like the map. A profession
-- shows its badge.
local function rowArt(key)
    if key == "trackMail" then return Q.art.mailbox end
    if key == "trackAuction" then return Q.art.auction end
    if key == "trackClass" then return Q.art.classtrainer end
    if key == "trackActive" then return { icon = "profession" } end
    if key == "fog" then return { icon = "fog" } end
    if key == "rares" then return Q.art.rare end
    if key == "available" then return Q.art.start end
    -- Daylight's own symbols for its own pins; flight masters in its faction colors.
    local dui = { dungeons = "dungeon", flights = "flight", flightsAll = "flight", travel = "boat" }
    if dui[key] then
        local skins = DaylightUI:GetModule("Skins")
        local pins = skins and type(skins.ns) == "table" and skins.ns.MapPins
        local tint
        if key ~= "dungeons" and key ~= "travel" and pins and pins.COLORS then
            local mine = UnitFactionGroup("player") == "Alliance" and "alliance" or "horde"
            if key == "flightsAll" then mine = mine == "alliance" and "horde" or "alliance" end
            tint = pins.COLORS[mine]
        end
        return { file = "Interface\\AddOns\\DaylightUI\\Media\\mappin-" .. dui[key] .. ".png", tint = tint }
    end
    if Q.art[key] then return Q.art[key] end   -- vendor_<key>
    local p = key:match("^track_(.+)")
    if p then return { icon = "prof-" .. p } end
end

local function paintPopup()
    local style = DaylightUI.Style
    for _, r in ipairs(popup.rows) do
        if r.heading then
            style.InkText(r.text, "pop")
        else
            -- Painted each time: the class trainer's color is known only once indexed.
            local a = rowArt(r.key)
            r.icon:SetShown(a ~= nil)
            if a then
                r.icon:SetTexture(a.file or (Q.media .. a.icon .. ".png"))
                r.icon:SetVertexColor(unpack(a.tint or { 1, 1, 1 }))
            end
            local on = checked(r.key)
            r.check:SetShown(on)
            if on then r.check:SetVertexColor(style.Accent()) end
            -- Low level and repeatable only add to available quests.
            local off = (duiKeys[r.key] and duiOff(r.key))
                or ((r.key == "low" or r.key == "repeatable") and not Q.module.db.available)
            r:SetAlpha(off and 0.4 or 1)
        end
    end
end

local function buildPopup()
    local style = DaylightUI.Style
    -- Covers the screen under the popup: a click anywhere else closes it.
    local catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:RegisterForClicks("AnyUp")
    catcher:SetScript("OnClick", catcher.Hide)
    catcher:SetScript("OnUpdate", function(self)
        if not button:IsVisible() then self:Hide() end
    end)
    catcher:Hide()
    popup = CreateFrame("Frame", "DaylightQuestAssistantTrackMenu", catcher)
    popup:SetFrameLevel(catcher:GetFrameLevel() + 5)
    popup:EnableMouse(true)
    popup:SetClampedToScreen(true)
    style.Shell(popup)
    popup.catcher = catcher
    -- Escape closes it too.
    table.insert(UISpecialFrames, "DaylightQuestAssistantTrackMenu")
    popup:SetScript("OnHide", function() catcher:Hide() end)
    popup.rows = {}
    local tallest = 0
    for c, keys in ipairs(columns) do
        tallest = math.max(tallest, #keys)
        for i, key in ipairs(keys) do
            local r = CreateFrame("Button", nil, popup)
            r:SetSize(WIDTH, ROW)
            r:SetPoint("TOPLEFT", popup, "TOPLEFT", (c - 1) * WIDTH, -4 - (i - 1) * ROW)
            r.key, r.heading = key, titles[key] ~= nil
            r.text = style.Text(r, r.heading and style.SIZE.small or style.SIZE.body)
            if r.heading then
                r.text:SetPoint("LEFT", r, "LEFT", 12, 0)
                r.text:SetText(style.Upper(titles[key]))
            else
                r.icon = r:CreateTexture(nil, "ARTWORK")
                r.icon:SetSize(ICON, ICON)
                r.icon:SetPoint("LEFT", r, "LEFT", 10, 0)
                r.text:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
                r.text:SetText(menuText[key])
                style.InkText(r.text, "TEXT")
                r.hl = r:CreateTexture(nil, "BACKGROUND")
                r.hl:SetPoint("TOPLEFT", r, "TOPLEFT", 4, 0)
                r.hl:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -4, 0)
                r.hl:SetColorTexture(1, 1, 1, 0.06)
                r.hl:Hide()
                r.check = r:CreateTexture(nil, "ARTWORK")
                r.check:SetTexture("Interface\\AddOns\\DaylightUI\\Media\\ui-check.png")
                r.check:SetSize(14, 14)
                r.check:SetPoint("RIGHT", r, "RIGHT", -10, 0)
                r:SetScript("OnEnter", function(self) self.hl:Show() end)
                r:SetScript("OnLeave", function(self) self.hl:Hide() end)
                r:SetScript("OnClick", function(self)
                    if DaylightUI.Sound then DaylightUI.Sound.Play("click") end
                    toggle(self.key)
                    paintPopup()
                end)
            end
            popup.rows[#popup.rows + 1] = r
        end
    end
    -- A faint line between the lists.
    local line = popup:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 1, 1, 0.06)
    line:SetWidth(1)
    line:SetPoint("TOP", popup, "TOPLEFT", WIDTH, -8)
    line:SetPoint("BOTTOM", popup, "BOTTOMLEFT", WIDTH, 8)
    popup:SetSize(WIDTH * #columns, tallest * ROW + 8)
end

local function openMenu(owner)
    if not popup then buildPopup() end
    paintPopup()
    popup:ClearAllPoints()
    popup:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -4)
    popup.catcher:Show()
    popup:Show()
end

-- A round button right of the top one in the map's top-left stack (Forever's
-- own buttons, which come and go by map). Found when the map opens.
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

-- One of the neighbour's textures onto ours, same file, crop, size and spot.
local function copyArt(from, to, anchor)
    local atlas = from.GetAtlas and from:GetAtlas()
    if atlas then to:SetAtlas(atlas) else
        to:SetTexture(from:GetTexture())
        to:SetTexCoord(from:GetTexCoord())
    end
    to:SetBlendMode(from:GetBlendMode())
    to:SetVertexColor(from:GetVertexColor())
    to:SetSize(from:GetSize())
    to:ClearAllPoints()
    for i = 1, from:GetNumPoints() do
        local p, rel, rp, x, y = from:GetPoint(i)
        to:SetPoint(p, rel == anchor and button or rel, rp, x, y)
    end
    to:Show()
end

-- Wear the neighbour's own art (its gold ring and dark disc), with our icon
-- where its icon sits. False when it has none to copy.
local function dress(anchor)
    for _, t in ipairs(button.copies or {}) do t:Hide() end
    button.copies = {}
    local icon = anchor.Icon or anchor.icon
    for _, r in ipairs({ anchor:GetRegions() }) do
        local layer, sub = r:GetDrawLayer()
        if r:GetObjectType() == "Texture" and r ~= icon and r:IsShown()
            and layer ~= "ARTWORK" and layer ~= "HIGHLIGHT" and r:GetTexture() then
            local t = button:CreateTexture(nil, layer, nil, sub)
            copyArt(r, t, anchor)
            button.copies[#button.copies + 1] = t
        end
    end
    if #button.copies == 0 then return false end
    local hl = anchor.GetHighlightTexture and anchor:GetHighlightTexture()
    if hl and hl:GetTexture() then
        if not button.hl then button.hl = button:CreateTexture(nil, "HIGHLIGHT") end
        copyArt(hl, button.hl, anchor)
    end
    if icon and icon.GetPoint and icon:GetNumPoints() > 0 then
        local w, h = icon:GetSize()
        button.icon:ClearAllPoints()
        for i = 1, icon:GetNumPoints() do
            local p, rel, rp, x, y = icon:GetPoint(i)
            button.icon:SetPoint(p, rel == anchor and button or rel, rp, x, y)
        end
        button.icon:SetSize(w, h)
    end
    return true
end

local function seat()
    local anchor = corner()
    if not anchor or anchor == button.anchor then return end
    button.anchor = anchor
    button:ClearAllPoints()
    button:SetFrameLevel(anchor:GetFrameLevel() + 1)
    -- Its twin when it has art to copy: same frame, same ring.
    button.dressed = dress(anchor)
    button.disc:SetShown(not button.dressed)
    button.ring:SetShown(not button.dressed)
    if button.dressed then
        button:SetSize(anchor:GetSize())
        button:SetPoint("LEFT", anchor, "RIGHT", 0, 0)
        return
    end
    -- Our own ring otherwise. The game draws its ring at about 70% of its
    -- button (36 px on a 51 px frame), so ours matches that, not the frame.
    local size = math.max(18, math.min(32, math.floor(anchor:GetHeight() * 0.7 + 0.5)))
    button:SetSize(size, size)
    button.icon:ClearAllPoints()
    button.icon:SetPoint("CENTER")
    button.icon:SetSize(size * 0.62, size * 0.62)
    button:SetPoint("LEFT", anchor, "RIGHT", 0, 0)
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

-- Suggestions under the map search: names from this map's pins (Q.searchWords)
-- holding what's typed, those starting with it first. Click one, or Up/Down
-- then Tab or Enter.
local SUGGEST, SUGGEST_ROW = 8, 22
local suggest, picked = nil, 0

local function hideSuggest()
    if suggest then suggest:Hide() end
end

-- The typed part of a name in the accent.
local function lit(name, q)
    local s, e = name:lower():find(q, 1, true)
    if not s then return name end
    local r, g, b = DaylightUI.Style.Accent()
    return name:sub(1, s - 1) .. ("|cff%02x%02x%02x"):format(r * 255, g * 255, b * 255)
        .. name:sub(s, e) .. "|r" .. name:sub(e + 1)
end

local function markPicked()
    for i, r in ipairs(suggest.rows) do r.hl:SetShown(i == picked or r:IsMouseOver()) end
end

local function choose(box, name)
    hideSuggest()
    if not name then return end
    box:SetText(name)   -- its onChange filters the map
    box:SetCursorPosition(#name)
end

local function buildSuggest(box)
    local style = DaylightUI.Style
    suggest = CreateFrame("Frame", nil, box)
    suggest:SetFrameStrata("FULLSCREEN_DIALOG")
    suggest:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -6)
    suggest:EnableMouse(true)
    style.Shell(suggest)
    suggest.rows = {}
    for i = 1, SUGGEST do
        local r = CreateFrame("Button", nil, suggest)
        r:SetHeight(SUGGEST_ROW)
        r:SetPoint("TOPLEFT", suggest, "TOPLEFT", 4, -4 - (i - 1) * SUGGEST_ROW)
        r:SetPoint("RIGHT", suggest, "RIGHT", -4, 0)
        r.hl = r:CreateTexture(nil, "BACKGROUND")
        r.hl:SetAllPoints()
        r.hl:SetColorTexture(1, 1, 1, 0.06)
        r.hl:Hide()
        r.text = style.Text(r, style.SIZE.body)
        r.text:SetPoint("LEFT", r, "LEFT", 8, 0)
        r.text:SetPoint("RIGHT", r, "RIGHT", -8, 0)
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        style.InkText(r.text, "TEXT")
        r:SetScript("OnEnter", markPicked)
        r:SetScript("OnLeave", markPicked)
        -- On the press, before the box loses focus and closes the list.
        r:SetScript("OnMouseDown", function(self) choose(box, self.name) end)
        suggest.rows[i] = r
    end
    suggest:Hide()
end

local function showSuggest(box)
    local q = ((box:GetText() or ""):match("^%s*(.-)%s*$")):lower()
    if q == "" or not Q.searchWords then return hideSuggest() end
    local list, rest = {}, {}
    for w in pairs(Q.searchWords) do
        local l = w:lower()
        if l ~= q then
            local at = l:find(q, 1, true)
            if at == 1 then list[#list + 1] = w elseif at then rest[#rest + 1] = w end
        end
    end
    if #list + #rest == 0 then return hideSuggest() end
    table.sort(list)
    table.sort(rest)
    for _, w in ipairs(rest) do list[#list + 1] = w end
    if not suggest then buildSuggest(box) end
    local n = math.min(SUGGEST, #list)
    local width = box:GetWidth()
    for i, r in ipairs(suggest.rows) do
        r.name = i <= n and list[i] or nil
        r:SetShown(r.name ~= nil)
        if r.name then
            r.text:SetText(lit(r.name, q))
            width = math.max(width, r.text:GetStringWidth() + 32)
        end
    end
    picked = 0
    markPicked()
    suggest:SetSize(math.min(width, 320), n * SUGGEST_ROW + 8)
    DaylightUI.Style.Shell(suggest)   -- again after a resize
    suggest:Show()
end

-- Up/Down move through the list, Tab or Enter take the marked name (Tab the
-- first when none is marked).
local function keys(box)
    local function count()
        local n = 0
        for _, r in ipairs(suggest.rows) do if r:IsShown() then n = n + 1 end end
        return n
    end
    local function open() return suggest and suggest:IsShown() end
    box:SetScript("OnArrowPressed", function(_, key)
        if not open() then return end
        local n = count()
        if key == "DOWN" then picked = picked % n + 1
        elseif key == "UP" then picked = (picked - 2) % n + 1
        else return end
        markPicked()
    end)
    box:SetScript("OnTabPressed", function(self)
        if open() then choose(self, suggest.rows[math.max(picked, 1)].name) end
    end)
    box:HookScript("OnEnterPressed", function(self)
        if open() and picked > 0 then choose(self, suggest.rows[picked].name) end
        hideSuggest()
    end)
    box:HookScript("OnEditFocusGained", showSuggest)
    box:HookScript("OnEditFocusLost", function(self)
        C_Timer.After(0.2, function()
            if not self:HasFocus() then hideSuggest() end
        end)
    end)
end

function Q.ServiceButton()
    if button or not WorldMapFrame.ScrollContainer then return end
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
    -- A search box beside it: only pins whose tooltip mentions the words stay.
    local box
    box = DaylightUI.API.Input(map, { search = true, hint = "Search the map",
        onChange = function(text, user)
            text = strtrim(text or ""):lower()
            local q = text ~= "" and text or nil
            if q ~= Q.search then
                Q.search = q
                Q.Refresh()
            end
            -- Typing suggests; a pick, Escape or the clear button closes the list.
            if user then showSuggest(box) else hideSuggest() end
        end })
    keys(box)
    -- At the right end of the map's breadcrumb bar, clear of the menu at its edge;
    -- beside this button on a map without one.
    local nav = map.NavBar
    if nav and nav:GetHeight() > 0 then
        box:SetSize(180, math.max(18, nav:GetHeight() - 8))
        box:SetPoint("RIGHT", nav, "RIGHT", -40, 0)
        box:SetFrameLevel(nav:GetFrameLevel() + 5)
        -- The bar is already Daylight's input shell: no second box inside it.
        if box.bg then box.bg:Hide() end
        if box.edge then box.edge:Hide() end
        -- No box at all: a thin line under the text instead of the box's (always
        -- round) outline. Faint at rest, grey under the mouse, the accent while typing.
        do
            if box.lit then box.lit:Hide() end
            local style = DaylightUI.Style
            local line = box:CreateTexture(nil, "BORDER")
            line:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 0, 0)
            line:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
            line:SetHeight(DaylightUI.Pixel and DaylightUI.Pixel.Px(box, 1) or 1)
            local function light()
                local n = style.NEUTRAL
                if box:HasFocus() then
                    local r, g, b = style.Accent()
                    line:SetColorTexture(r, g, b, 1)
                elseif box:IsMouseOver() then line:SetColorTexture(n[1], n[2], n[3], 0.9)
                else line:SetColorTexture(n[1], n[2], n[3], 0.35) end
            end
            light()
            for _, script in ipairs({ "OnEnter", "OnLeave", "OnEditFocusGained", "OnEditFocusLost", "OnHide" }) do
                box:HookScript(script, light)
            end
        end
    else
        box:SetSize(170, size)
        box:SetPoint("LEFT", button, "RIGHT", 6, 0)
        box:SetFrameLevel(10000)
    end
    button.search = box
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
    local active = settings.trackActive and activeProfessions()
    for _, row in ipairs(byMap[map] or {}) do
        local e = row[1]
        if wanted(settings, e, active) then add(e.kind, row[2], row[3], nil, e.name, e.title) end
    end
end
