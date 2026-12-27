local _, S = ...
local API = DaylightUI and DaylightUI.API

-- The dock is a secure header holding one button per group. A left-click on a
-- group casts the last spell picked from it, a right-click toggles its fly-out
-- (a secure snippet, so it works in a fight). Buttons are only built and
-- placed out of combat; a change during a fight waits for it to end.

local PAD, GAP = 0, 4
local dock
local groupButtons, flyouts = {}, {}
local current = {}
local pending, hadHearth = false, false

-- Where a fly-out sits against its group button, and which way it grows.
local DIRS = {
    up = { point = "BOTTOM", rel = "TOP", dx = 0, dy = 1 },
    down = { point = "TOP", rel = "BOTTOM", dx = 0, dy = -1 },
    left = { point = "RIGHT", rel = "LEFT", dx = -1, dy = 0 },
    right = { point = "LEFT", rel = "RIGHT", dx = 1, dy = 0 },
}

local OPEN = [[
    local mine = self:GetAttribute("fly")
    if not mine or button ~= "RightButton" then return end
    for i = 1, owner:GetAttribute("count") or 0 do
        local f = owner:GetFrameRef("fly" .. i)
        if f and i ~= mine then f:Hide() end
    end
    local f = owner:GetFrameRef("fly" .. mine)
    if f:IsShown() then f:Hide() else f:Show() end
    return false
]]

-- A pick closes the fly-out and becomes the group's left-click. A left-click
-- casts it too; a right-click only picks it.
local PICK = [[
    local fly = self:GetParent()
    fly:Hide()
    local g = fly:GetFrameRef("group")
    if g then g:SetAttribute("spell1", self:GetAttribute("spell")) end
    if button == "RightButton" then return false end
]]

local function spellIcon(id)
    return C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)
end

local function itemCount(id)
    local count = C_Item and C_Item.GetItemCount or GetItemCount
    return count and count(id) or 0
end

local function hideTip() GameTooltip:Hide() end

-- Equipment sets go on from plain code (it isn't a protected call), as Daylight
-- UI's sets panel does it. The game won't swap most gear in a fight, so a set
-- picked then goes on when it ends; a later pick replaces it.
local waitingSet
local function equip(id)
    if InCombatLockdown() then waitingSet = id return end
    waitingSet = nil
    if type(EquipmentManager_EquipSet) == "function" then EquipmentManager_EquipSet(id)
    elseif C_EquipmentSet and C_EquipmentSet.UseEquipmentSet then C_EquipmentSet.UseEquipmentSet(id) end
end

local function wornSet(g)
    for _, s in ipairs(g.sets) do
        if s.worn then return s end
    end
end

-- Sets are per character, so what we keep about them is too.
local function charKey()
    return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
end

-- The sets a click goes round, picked with a right-click in the fly-out.
local function pair()
    local key = charKey()
    S.db.pair = S.db.pair or {}
    S.db.pair[key] = S.db.pair[key] or {}
    return S.db.pair[key]
end

local function inPair(id)
    for _, v in ipairs(pair()) do
        if v == id then return true end
    end
    return false
end

-- Into the round, or out of it again.
local function togglePair(id)
    local p = pair()
    for k, v in ipairs(p) do
        if v == id then table.remove(p, k) return end
    end
    p[#p + 1] = id
end

-- The set you're in: the last one put on, from here or anywhere else, while
-- it's all still on. The game's own "worn" can't say: it calls a one-item set
-- worn too when a bigger set holds that item.
local function currentSet(g, byId)
    local active = byId[S.db.active and S.db.active[charKey()]]
    if active and active.worn then return active end
    return wornSet(g)
end

-- What a left click puts on: the next set of the round, in the list's order,
-- or its first when you're in none of it. Without a round (or with only the
-- one you're in), the set after the one you're in; in none, the last put on,
-- else the first.
local function nextSet(g)
    local byId = {}
    for _, s in ipairs(g.sets) do byId[s.id] = s end
    local on = currentSet(g, byId)
    local round = {}
    for _, s in ipairs(g.sets) do
        if inPair(s.id) then round[#round + 1] = s end
    end
    for k, s in ipairs(round) do
        if s == on then
            local n = round[k % #round + 1]
            if n ~= on then return n end
        end
    end
    if round[1] and not (on and inPair(on.id)) then return round[1] end
    for k, s in ipairs(g.sets) do
        if s == on then return g.sets[k % #g.sets + 1] end
    end
    return byId[S.db.last.sets] or g.sets[1]
end

-- The action bars' own button skin, while that module is on.
local function barSkin()
    local m = DaylightUI:GetModule("ActionBars")
    return m and m.enabled and type(m.ns) == "table" and m.ns.Skin or nil
end

-- The look lives on a plain child, so it can slide and fade while the secure
-- button underneath stays put. It's a mouse-less Button because the bars'
-- skin expects one; hovers are passed on to it.
local function dress(b)
    local a = CreateFrame("Button", nil, b)
    a:SetAllPoints()
    a:EnableMouse(false)
    a.icon = a:CreateTexture(nil, "ARTWORK")
    a.lit = a:CreateTexture(nil, "OVERLAY")
    a.lit:SetAllPoints(a.icon)
    a.lit:SetColorTexture(1, 1, 1, 0.12)
    a.lit:SetAlpha(0)
    a.cooldown = CreateFrame("Cooldown", nil, a, "CooldownFrameTemplate")
    a.cooldown:SetAllPoints(a.icon)
    b.art = a
    b:RegisterForClicks("AnyUp")
    -- Left nil, the key-down CVar would make it ignore these up clicks.
    b:SetAttribute("useOnKeyDown", false)
    b:HookScript("OnEnter", function()
        API.Light(a.lit, true)
        local f = a:GetScript("OnEnter")
        if f then f(a) end
    end)
    b:HookScript("OnLeave", function()
        API.Light(a.lit, false)
        local f = a:GetScript("OnLeave")
        if f then f(a) end
        hideTip()
    end)
    return a
end

-- The art must never take the mouse, or the secure button under it gets no
-- clicks or drags. The skin hooks OnEnter/OnLeave on it, which can turn the
-- mouse back on, so this runs after every skin.
local function mouseOff(a)
    a:EnableMouse(false)
    if a.SetMouseMotionEnabled then a:SetMouseMotionEnabled(false) end
    if a.SetMouseClickEnabled then a:SetMouseClickEnabled(false) end
end

-- Same look as the action bars, or DUI's plain shell with the bars off.
local function paintLook(a)
    local Skin = barSkin()
    local ok = Skin and pcall(function()
        Skin.SetOwn(a)
        -- Shorter or taller than wide: the skin crops the icon to fit.
        if Skin.SetAspect then Skin.SetAspect(a, a.aspect ~= 1 and a.aspect or nil) end
        Skin.Apply(a)
    end)
    mouseOff(a)
    if ok then
        a.lit:Hide()
        return
    end
    a.lit:Show()
    if a.HotKey then a.HotKey:SetAlpha(1) end
    a.icon:ClearAllPoints()
    a.icon:SetPoint("TOPLEFT", 2, -2)
    a.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    a.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    API.Skin(a, { noBevel = true })
end

local function paintCooldown(cd, spell, item)
    if item then
        local get = C_Container and C_Container.GetItemCooldown or GetItemCooldown
        local ok, start, dur = pcall(get, item)
        if ok and start then cd:SetCooldown(start, dur) else cd:Clear() end
        return
    end
    -- In a fight the times are secret; the duration object still draws.
    local byObject = C_Spell and C_Spell.GetSpellCooldownDuration
    if byObject and cd.SetCooldownFromDurationObject then
        local ok, d = pcall(byObject, spell)
        if ok and d ~= nil and pcall(cd.SetCooldownFromDurationObject, cd, d, true) then return end
    end
    local ok, info = pcall(C_Spell.GetSpellCooldown, spell)
    if ok and type(info) == "table" and pcall(cd.SetCooldown, cd, info.startTime, info.duration) then return end
    cd:Clear()
end

function S.PaintCooldowns()
    for i, g in ipairs(current) do
        local b = groupButtons[i]
        paintCooldown(b.art.cooldown, b.shown, g.item)
        if flyouts[i]:IsShown() then
            for _, fb in ipairs(flyouts[i].buttons) do
                if fb:IsShown() then paintCooldown(fb.art.cooldown, fb.spellID) end
            end
        end
    end
end

function S.PaintCounts()
    local colors = API.Colors()
    for i, g in ipairs(current) do
        local text = groupButtons[i].count
        if g.reagent then
            local n = itemCount(g.reagent)
            local c = n == 0 and colors.BAD or colors.VALUE
            text:SetText(n)
            text:SetTextColor(c[1] or c.r, c[2] or c.g, c[3] or c.b)
            text:Show()
        else
            text:Hide()
        end
    end
end

local function groupTip(self)
    local g = current[self.index]
    if not g then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    if g.item then
        GameTooltip:SetItemByID(g.item)
    elseif g.sets then
        GameTooltip:SetText(g.label, 1, 1, 1)
        local byId = {}
        for _, v in ipairs(g.sets) do byId[v.id] = v end
        local s, worn = nextSet(g), currentSet(g, byId)
        GameTooltip:AddLine("Click: put on " .. s.name, 0.8, 0.8, 0.8)
        if worn then GameTooltip:AddLine("Wearing " .. worn.name, 0.8, 0.8, 0.8) end
        GameTooltip:AddLine("Right-click to open", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("Drag to reorder, Shift-drag onto your bars", 0.8, 0.8, 0.8)
    else
        GameTooltip:SetText(g.label, 1, 1, 1)
        local name = C_Spell.GetSpellName and C_Spell.GetSpellName(self.shown)
        if name then GameTooltip:AddLine("Click: " .. name, 0.8, 0.8, 0.8) end
        GameTooltip:AddLine("Right-click to open", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("Drag to reorder, Shift-drag onto your bars", 0.8, 0.8, 0.8)
        if g.reagent then
            local item = C_Item.GetItemNameByID and C_Item.GetItemNameByID(g.reagent)
            if item then GameTooltip:AddLine(item .. ": " .. itemCount(g.reagent), 0.8, 0.8, 0.8) end
        end
    end
    GameTooltip:Show()
end

local function spellTip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetSpellByID(self.spellID)
    GameTooltip:AddLine("Right-click to pick without casting", 0.8, 0.8, 0.8)
    GameTooltip:Show()
end

local function setTip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if GameTooltip.SetEquipmentSet then GameTooltip:SetEquipmentSet(self.setID)
    else GameTooltip:SetText(self.setName, 1, 1, 1) end
    GameTooltip:AddLine("Click to put it on", 0.8, 0.8, 0.8)
    GameTooltip:AddLine(inPair(self.setID) and "Right-click: take it out of the swap"
        or "Right-click: add it to the swap", 0.8, 0.8, 0.8)
    GameTooltip:Show()
end

local function slideIn(fly)
    local dir = DIRS[S.db.direction] or DIRS.up
    for _, pool in ipairs({ fly.buttons, fly.sets }) do
        for k, fb in ipairs(pool) do
            if fb:IsShown() then
                API.SlideIn(fb.art, -dir.dx * 10, -dir.dy * 10, "FAST", (k - 1) * 0.03)
            end
        end
    end
    -- Again on show: the skin's own gray glides back to none on a fresh button.
    for _, fb in ipairs(fly.sets) do
        if fb.gray and fb.art.icon.SetDesaturation then fb.art.icon:SetDesaturation(fb.gray) end
    end
    S.PaintCooldowns()
end

-- Dragging to reorder, out of combat. Only the art follows the cursor (the
-- secure button can't move in a fight and must stay where it's clicked); an
-- accent line shows where it lands. Shift-drag picks the spell up instead, for
-- the action bars.
local drag, mark, follower

-- How many of the others come before the cursor, along the row's step.
local function dropIndex(d)
    local x, y = GetCursorPosition()
    local s = d.b:GetEffectiveScale()
    x, y = x / s, y / s
    local t = 1
    for _, o in ipairs(d.list) do
        if o ~= d.b then
            local cx, cy = o:GetCenter()
            if (cx - x) * d.sx + (cy - y) * d.sy < 0 then t = t + 1 end
        end
    end
    return t
end

local function others(d)
    local rest = {}
    for _, o in ipairs(d.list) do
        if o ~= d.b then rest[#rest + 1] = o end
    end
    return rest
end

local function follow()
    local d = drag
    if not d then return end
    local x, y = GetCursorPosition()
    local s = d.b.art:GetEffectiveScale()
    d.b.art:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / s, y / s)
    local rest, t = others(d), dropIndex(d)
    local ref, side = rest[t], -1
    if not ref then ref, side = rest[#rest], 1 end
    local w, h = d.b:GetSize()
    mark:ClearAllPoints()
    mark:SetSize(d.sx ~= 0 and 2 or w, d.sx ~= 0 and h or 2)
    mark:SetPoint("CENTER", ref, "CENTER", side * d.sx * (w + GAP) / 2, side * d.sy * (h + GAP) / 2)
    mark:Show()
end

local function startDrag(b, list, sx, sy, save)
    if InCombatLockdown() or drag or #list < 2 then return end
    if not mark then
        mark = CreateFrame("Frame", nil, dock)
        mark:SetFrameStrata("TOOLTIP")
        mark.line = mark:CreateTexture(nil, "OVERLAY")
        mark.line:SetAllPoints()
        follower = CreateFrame("Frame")
        follower:SetScript("OnUpdate", follow)
    end
    API.PaintAccent(mark.line, 1, sx ~= 0 and "VERTICAL" or "HORIZONTAL")
    drag = { b = b, list = list, sx = sx, sy = sy, save = save }
    local a = b.art
    a:SetFrameStrata("TOOLTIP")
    a:ClearAllPoints()
    a:SetSize(b:GetSize())
    hideTip()
    follower:Show()
end

local function stopDrag()
    local d = drag
    if not d then return end
    drag = nil
    follower:Hide()
    mark:Hide()
    local rest, t = others(d), dropIndex(d)
    local a = d.b.art
    a:ClearAllPoints()
    a:SetAllPoints(d.b)
    a:SetFrameStrata(d.b:GetFrameStrata())
    table.insert(rest, t, d.b)
    d.save(rest)
    S.Layout()
end

local function pickup(spell, item)
    if item then
        local f = C_Item and C_Item.PickupItem or PickupItem
        if f then f(item) end
    elseif spell then
        local f = C_Spell and C_Spell.PickupSpell or PickupSpell
        if f then f(spell) end
    end
end

-- The way the next button sits from one to the other.
local function dockStep()
    local dir = DIRS[S.db.direction] or DIRS.up
    if dir.dx == 0 then return 1, 0 end
    return 0, -1
end

local function groupDrag(b)
    local g = current[b.index]
    if not g then return end
    if IsShiftKeyDown() then
        if g.sets and C_EquipmentSet and C_EquipmentSet.PickupEquipmentSet then
            return C_EquipmentSet.PickupEquipmentSet(b.set)
        end
        return pickup(b.shown, g.item)
    end
    if InCombatLockdown() then return end
    local list = {}
    for i = 1, #current do list[i] = groupButtons[i] end
    for _, fly in ipairs(flyouts) do fly:Hide() end
    local sx, sy = dockStep()
    startDrag(b, list, sx, sy, function(order)
        local keys = {}
        for i, o in ipairs(order) do keys[i] = current[o.index].key end
        S.db.order = keys
    end)
end

local function spellDrag(fb, fly)
    if IsShiftKeyDown() then return pickup(fb.spellID) end
    local list = {}
    for _, o in ipairs(fly.buttons) do
        if o:IsShown() then list[#list + 1] = o end
    end
    local dir = DIRS[S.db.direction] or DIRS.up
    startDrag(fb, list, dir.dx, dir.dy, function(order)
        local names = {}
        for i, o in ipairs(order) do names[i] = o.spellName end
        S.db.spells[fly.group.key] = names
    end)
end

local function makeGroup(i)
    -- Named, so a key can click it (bindKeys).
    local b = CreateFrame("Button", "DaylightUISpellboxButton" .. i, dock, "SecureActionButtonTemplate")
    b.index = i
    local a = dress(b)
    a.edge = a:CreateTexture(nil, "OVERLAY")
    -- Count and HotKey are where the bars' skin looks for a button's count and
    -- key; it hides HotKey and draws the key its own way.
    b.count = API.Text(a, "small", "RIGHT")
    b.count:SetPoint("BOTTOMRIGHT", -3, 3)
    a.Count = b.count
    a.HotKey = API.Text(a, "small", "RIGHT")
    a.HotKey:SetPoint("TOPRIGHT", -3, -3)
    b:HookScript("OnEnter", groupTip)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", groupDrag)
    b:SetScript("OnDragStop", stopDrag)
    -- A pick (cast or not) sets spell1 from the secure snippet; remember it
    -- and show it on the button.
    b:HookScript("OnAttributeChanged", function(self, name, value)
        if name ~= "spell1" or type(value) ~= "number" or not self.key then return end
        S.db.last[self.key] = value
        self.shown = value
        self.art.icon:SetTexture(spellIcon(value))
    end)
    -- The sets group has no secure action: its left click puts the shown set on.
    b:HookScript("OnClick", function(self, button)
        if button == "LeftButton" and self.set then
            S.db.last.sets = self.set
            equip(self.set)
        end
    end)

    local fly = CreateFrame("Frame", nil, dock, "SecureHandlerBaseTemplate")
    fly:Hide()
    fly.buttons, fly.sets = {}, {}
    fly:HookScript("OnShow", slideIn)
    SecureHandlerSetFrameRef(fly, "group", b)
    SecureHandlerSetFrameRef(dock, "fly" .. i, fly)
    SecureHandlerWrapScript(b, "OnClick", dock, OPEN)
    groupButtons[i], flyouts[i] = b, fly
    return b
end

local function makeSpell(fly)
    local fb = CreateFrame("Button", nil, fly, "SecureActionButtonTemplate")
    dress(fb)
    fb:SetAttribute("type", "spell")
    fb:HookScript("OnEnter", spellTip)
    fb:RegisterForDrag("LeftButton")
    fb:SetScript("OnDragStart", function(self) spellDrag(self, fly) end)
    fb:SetScript("OnDragStop", stopDrag)
    SecureHandlerWrapScript(fb, "OnClick", dock, PICK)
    fly.buttons[#fly.buttons + 1] = fb
    return fb
end

-- A set in the fly-out: a click closes it (secure, so in a fight too) and puts
-- the set on; a right-click puts it in the swap or takes it out. Those in the
-- swap have a check.
local function makeSet(fly)
    local fb = CreateFrame("Button", nil, fly, "SecureActionButtonTemplate")
    local a = dress(fb)
    fb.check = a:CreateTexture(nil, "OVERLAY", nil, 7)
    fb.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    fb.check:SetPoint("BOTTOMRIGHT", -2, 2)
    fb.check:SetSize(14, 14)
    fb:HookScript("OnEnter", setTip)
    -- A right-click leaves it open, so the check can be seen to move.
    SecureHandlerWrapScript(fb, "OnClick", dock, [[ if button ~= "RightButton" then self:GetParent():Hide() end ]])
    fb:HookScript("OnClick", function(self, button)
        if button == "RightButton" then
            togglePair(self.setID)
            self.check:SetShown(inPair(self.setID))
            if GameTooltip:IsOwned(self) then setTip(self) end
            return S.Layout()
        end
        if button ~= "LeftButton" then return end
        S.db.last.sets = self.setID
        equip(self.setID)
    end)
    fly.sets[#fly.sets + 1] = fb
    return fb
end

-- The accent strip along the side a group's fly-out opens from.
local function paintEdge(a, dir)
    local e = a.edge
    e:ClearAllPoints()
    if dir.dx == 0 then
        e:SetHeight(2)
        e:SetPoint(dir.dy > 0 and "TOPLEFT" or "BOTTOMLEFT", a, dir.dy > 0 and "TOPLEFT" or "BOTTOMLEFT", 3, 0)
        e:SetPoint(dir.dy > 0 and "TOPRIGHT" or "BOTTOMRIGHT", a, dir.dy > 0 and "TOPRIGHT" or "BOTTOMRIGHT", -3, 0)
    else
        e:SetWidth(2)
        e:SetPoint(dir.dx > 0 and "TOPRIGHT" or "TOPLEFT", a, dir.dx > 0 and "TOPRIGHT" or "TOPLEFT", 0, -3)
        e:SetPoint(dir.dx > 0 and "BOTTOMRIGHT" or "BOTTOMLEFT", a, dir.dx > 0 and "BOTTOMRIGHT" or "BOTTOMLEFT", 0, 3)
    end
    API.PaintAccent(e, 0.9, dir.dx == 0 and "HORIZONTAL" or "VERTICAL")
end

-- Spells, or for the sets group its sets, each from its own pool.
local function placeSpells(fly, b, g, w, h, dir)
    local list = g.sets or g.spells
    local pool, other = fly.buttons, fly.sets
    if g.sets then pool, other = fly.sets, fly.buttons end
    local n = #list
    local one = (dir.dx == 0 and h or w) + GAP   -- one step along the fly-out
    local on
    if g.sets then
        local byId = {}
        for _, s in ipairs(g.sets) do byId[s.id] = s end
        on = currentSet(g, byId)
    end
    for k, s in ipairs(list) do
        local fb = pool[k] or (g.sets and makeSet or makeSpell)(fly)
        if g.sets then
            fb.setID, fb.setName = s.id, s.name
            fb.check:SetShown(inPair(s.id))
            -- As the stance bar shows the form you're in: the others go gray,
            -- at the stance bar's strength. In none, all stay in color.
            fb.gray = on and s ~= on and 0.5 or 0
        else
            fb.spellID, fb.spellName = s.id, s.name
            fb:SetAttribute("spell", s.id)
        end
        fb:SetSize(w, h)
        fb.art.aspect = h / w
        fb:ClearAllPoints()
        local step = (k - 1) * one
        local back = (n - k) * one
        fb:SetPoint("TOPLEFT", fly, "TOPLEFT", dir.dx == 0 and 0 or (dir.dx > 0 and step or back),
            dir.dx ~= 0 and 0 or -(dir.dy < 0 and step or back))
        fb.art.icon:SetTexture(g.sets and s.icon or spellIcon(s.id))
        paintLook(fb.art)
        if g.sets and fb.art.icon.SetDesaturation then fb.art.icon:SetDesaturation(fb.gray) end
        fb:Show()
    end
    for k = n + 1, #pool do pool[k]:Hide() end
    for _, o in ipairs(other) do o:Hide() end
    local long = n * one - GAP
    fly:SetSize(dir.dx == 0 and w or long, dir.dx == 0 and long or h)
    fly:ClearAllPoints()
    fly:SetPoint(dir.point, b, dir.rel, dir.dx * (GAP + 2), dir.dy * (GAP + 2))
end

local function known(g, id)
    for _, s in ipairs(g.spells) do
        if s.id == id then return true end
    end
    return false
end

-- Each group's key (Bindings.xml), named for the game's Key Bindings.
local function bindingOf(key) return "DAYLIGHTUI_SPELLBOX_" .. key:upper() end
_G["BINDING_NAME_" .. bindingOf("hearth")] = "Spellbox: Hearthstone"
_G["BINDING_NAME_" .. bindingOf("sets")] = "Spellbox: Equipment sets"
for _, groups in pairs(S.GROUPS) do
    for _, def in ipairs(groups) do _G["BINDING_NAME_" .. bindingOf(def.key)] = "Spellbox: " .. def.label end
end

local function keysOf(g)
    local out = {}
    for _, k in ipairs({ GetBindingKey(bindingOf(g.key)) }) do
        if type(k) == "string" and k ~= "" then out[#out + 1] = k end
    end
    return out
end

-- Points each group's keys at the dock button holding it, as Daylight UI's
-- craft key does (an override, never your saved binds). Only when they
-- changed: setting them fires UPDATE_BINDINGS, which lays out again.
local bindOwner, bound
local function bindKeys()
    local list = {}
    for i, g in ipairs(current) do
        for _, k in ipairs(keysOf(g)) do list[#list + 1] = k .. "=" .. i end
    end
    local now = table.concat(list, " ")
    if now == bound then return end
    bound = now
    bindOwner = bindOwner or CreateFrame("Frame")
    ClearOverrideBindings(bindOwner)
    for k, i in now:gmatch("(%S+)=(%d+)") do
        SetOverrideBindingClick(bindOwner, false, k, groupButtons[tonumber(i)]:GetName(), "LeftButton")
    end
end

function S.Layout()
    if not dock then return end
    if InCombatLockdown() then pending = true return end
    pending = false
    local db = S.db
    local _, class = UnitClass("player")
    current = db.on and S.Build(class, db) or {}
    hadHearth = itemCount(S.HEARTHSTONE) > 0
    local w, h = db.size, db.size
    GAP = 4
    -- The followed bar's own settings, as the bars lay themselves out: a
    -- 45 px button at size %, height % of that, pad between, all in the bar
    -- holder's units (it carries the bar's own scale).
    local key = db.matchBar
    local holder = key ~= "off" and API.GetActionBar(key)
    local size = holder and API.GetSetting("ActionBars", "bars." .. key .. ".size")
    if type(size) == "number" then
        local k = holder:GetEffectiveScale() / dock:GetEffectiveScale()
        local tall = tonumber(API.GetSetting("ActionBars", "bars." .. key .. ".height")) or 100
        local pad = tonumber(API.GetSetting("ActionBars", "bars." .. key .. ".pad")) or 2
        w = 45 * size / 100 * k
        h = w * (tall > 0 and tall or 100) / 100
        GAP = pad * k
    end
    -- Whole screen pixels, or the steps add up off the grid and the last
    -- button's edge rounds away. Daylight UI's own snap (not in the API).
    local Pixel = DaylightUI.Pixel
    local gridX, gridY = 0, 0
    if Pixel and Pixel.Snap then
        w, h, GAP = Pixel.Snap(dock, w), Pixel.Snap(dock, h), Pixel.Snap(dock, GAP)
        -- The dock itself may sit between pixels; the buttons are moved onto
        -- whole ones, as Daylight UI's bars are, or an icon's edge rounds out
        -- over its border (the border is drawn under the button).
        local left, top = dock:GetLeft(), dock:GetTop()
        if type(left) == "number" and type(top) == "number" then
            gridX, gridY = Pixel.Snap(dock, left) - left, Pixel.Snap(dock, top) - top
        end
    end
    local dir = DIRS[db.direction] or DIRS.up
    local across = dir.dx == 0
    for i, g in ipairs(current) do
        local b = groupButtons[i] or makeGroup(i)
        local fly = flyouts[i]
        b.key = g.key
        fly.group = b
        b:SetSize(w, h)
        b.art.aspect = h / w
        b:ClearAllPoints()
        local at = PAD + (i - 1) * ((across and w or h) + GAP)
        b:SetPoint("TOPLEFT", dock, "TOPLEFT", (across and at or PAD) + gridX, (across and -PAD or -at) + gridY)
        b.set = nil
        if g.sets then
            -- No secure action; the click hook puts on b.set.
            local s = nextSet(g)
            b:SetAttribute("type1", nil)
            b:SetAttribute("item1", nil)
            b:SetAttribute("spell1", nil)
            b:SetAttribute("fly", i)
            b.shown, b.set = nil, s.id
            -- It shows the set you're in (the next one only when in none).
            local byId = {}
            for _, v in ipairs(g.sets) do byId[v.id] = v end
            b.art.icon:SetTexture((currentSet(g, byId) or s).icon)
            paintEdge(b.art, dir)
            b.art.edge:Show()
            placeSpells(fly, b, g, w, h, dir)
        elseif g.item then
            -- Left-click only; a right-click on the dock never casts.
            b:SetAttribute("type1", "item")
            b:SetAttribute("item1", "item:" .. g.item)
            b:SetAttribute("spell1", nil)
            b:SetAttribute("fly", nil)
            b.shown = nil
            local icon = C_Item and C_Item.GetItemIconByID or GetItemIcon
            b.art.icon:SetTexture(icon(g.item))
            b.art.edge:Hide()
            fly:Hide()
        else
            local last = db.last[g.key]
            if not known(g, last) then last = g.spells[1].id end
            b:SetAttribute("item1", nil)
            b:SetAttribute("type1", "spell")
            b:SetAttribute("spell1", last)
            b:SetAttribute("fly", i)
            b.shown = last
            b.art.icon:SetTexture(spellIcon(last))
            paintEdge(b.art, dir)
            b.art.edge:Show()
            placeSpells(fly, b, g, w, h, dir)
        end
        local keys = keysOf(g)
        b.art.HotKey:SetText(keys[1] and GetBindingText(keys[1], true) or "")
        paintLook(b.art)
        b:Show()
    end
    for i = #current + 1, #groupButtons do
        groupButtons[i]:Hide()
        flyouts[i]:Hide()
    end
    bindKeys()
    dock:SetAttribute("count", #current)
    local n = math.max(1, #current)
    local step = across and w or h
    local long = PAD * 2 + n * step + (n - 1) * GAP
    dock:SetSize(across and long or PAD * 2 + w, across and PAD * 2 + h or long)
    S.ApplyVisibility()
    S.PaintCounts()
    S.PaintCooldowns()
end

-- Shown when bar 1 is: the same rule the bars give their own state driver
-- (Daylight UI's internal Bars.Rule: Hidden, In combat, Out of combat...), so
-- it shows and hides with it in a fight too. Hidden with nothing to show.
function S.ApplyVisibility()
    if InCombatLockdown() then pending = true return end
    local rule = "show"
    local m = DaylightUI:GetModule("ActionBars")
    local Bars = m and m.enabled and type(m.ns) == "table" and m.ns.Bars
    if Bars and Bars.Rule and Bars.DEFS then
        for _, def in ipairs(Bars.DEFS) do
            if def.key == "main" then
                local ok, r = pcall(Bars.Rule, def)
                if ok and type(r) == "string" then rule = r end
            end
        end
    end
    if #current == 0 then rule = "hide" end
    UnregisterStateDriver(dock, "visibility")
    RegisterStateDriver(dock, "visibility", rule)
end

-- Out of a fight, a click anywhere else closes an open fly-out.
local function clickAway()
    if InCombatLockdown() then return end
    for i, fly in ipairs(flyouts) do
        if fly:IsShown() and not fly:IsMouseOver() and not groupButtons[i]:IsMouseOver() then fly:Hide() end
    end
end

-- Which way new buttons push the dock: the point that stays put. Set through
-- Daylight UI's movers (internal, not in the API), the same pin Unlock frames
-- lets a player pick by hand; a point picked there wins.
local MOVER = "plugin.DaylightUIPlugin_Spellbox.dock"
local PIN = { start = "BOTTOMRIGHT", ["end"] = "TOPLEFT", center = "CENTER" }
local pinned

local function applyGrow()
    local Movers = DaylightUI.Movers
    local at = PIN[S.db.grow] or PIN.start
    if at == pinned or not (Movers and Movers.SetPin and Movers.Apply and Movers.Get and Movers.Get(MOVER)) then return end
    pinned = at
    Movers.SetPin(MOVER, at)
    Movers.Apply(MOVER)
end

function S.Enable(me)
    dock = CreateFrame("Frame", "DaylightUISpellbox", UIParent, "SecureHandlerBaseTemplate")
    dock:SetSize(PAD * 2 + 34, PAD * 2 + 34)
    S.Layout()
    -- Never moved: beside bar 1 growing left, or on top of its left end growing right.
    me.RegisterMover(dock, "dock", "Spellbox", function()
        local first = API.GetActionButton(1, 1)
        if first and S.db.grow == "end" then return { "BOTTOMLEFT", first, "TOPLEFT", 0, 8 } end
        if first then return { "RIGHT", first, "LEFT", -8, 0 } end
        return { "BOTTOM", UIParent, "BOTTOM", 0, 140 }
    end, { page = "Spellbox.main" })
    applyGrow()
    S.ApplyGrow = applyGrow
    -- Again now it's placed: the buttons line up on whole pixels from its spot.
    S.Layout()
    -- Fades with bar 1, from bar 1's own fade settings.
    me.RegisterFade({ key = "dock", scope = "ActionBars", path = "bars.main.fade",
        frames = function() return { dock } end })
    -- Follow the bars' look, size and scale; a frame later so the bars have
    -- taken it first, and once however many changes came in that frame.
    local queued = false
    local function later()
        if queued then return end
        queued = true
        C_Timer.After(0, function()
            queued = false
            S.Layout()
        end)
    end
    me.On("StyleChanged", later)
    me.On("SettingChanged", function(scope) if scope == "ActionBars" then later() end end)
    -- A bar rescaled in Unlock frames (Daylight UI's own event, not in the API).
    if DaylightUI.On then DaylightUI.On("MoverApplied", later) end

    local events = CreateFrame("Frame")
    for _, e in ipairs({ "SPELLS_CHANGED", "UPDATE_BINDINGS", "PLAYER_REGEN_ENABLED", "BAG_UPDATE_DELAYED",
        "SPELL_UPDATE_COOLDOWN", "BAG_UPDATE_COOLDOWN" }) do events:RegisterEvent(e) end
    pcall(events.RegisterEvent, events, "GLOBAL_MOUSE_DOWN")
    -- Sets made, changed or put on: one swap changes many slots, so once a frame.
    pcall(events.RegisterEvent, events, "EQUIPMENT_SETS_CHANGED")
    pcall(events.RegisterEvent, events, "PLAYER_EQUIPMENT_CHANGED")
    -- A set put on, from anywhere: that's the one you're in (as Daylight UI's
    -- info panel tracks it).
    pcall(events.RegisterEvent, events, "EQUIPMENT_SWAP_FINISHED")
    events:SetScript("OnEvent", function(_, event, ok, id)
        if event == "PLAYER_REGEN_ENABLED" and waitingSet then equip(waitingSet) end
        if event == "EQUIPMENT_SWAP_FINISHED" then
            if ok == true and type(id) == "number" then
                S.db.active = S.db.active or {}
                S.db.active[charKey()] = id
            end
            later()
        elseif event == "EQUIPMENT_SETS_CHANGED" or event == "PLAYER_EQUIPMENT_CHANGED" then
            later()
        elseif event == "SPELLS_CHANGED" or event == "UPDATE_BINDINGS" or (event == "PLAYER_REGEN_ENABLED" and pending) then
            S.Layout()
        elseif event == "BAG_UPDATE_DELAYED" then
            if (itemCount(S.HEARTHSTONE) > 0) ~= hadHearth then S.Layout() else S.PaintCounts() end
        elseif event == "GLOBAL_MOUSE_DOWN" then
            clickAway()
        else
            S.PaintCooldowns()
        end
    end)
end
