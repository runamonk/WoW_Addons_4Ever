local _, S = ...

-- What the dock offers, by class. A spell joins a group when its name starts
-- with one of `prefix` or equals one of `names` (English names, as the
-- spellbook shows them). `reagent` is an item counted on the group's button.
S.GROUPS = {
    MAGE = {
        { key = "teleports", label = "Teleports", prefix = { "Teleport: " }, reagent = 17031 },
        { key = "portals", label = "Portals", prefix = { "Portal: " }, reagent = 17032 },
        { key = "conjure", label = "Conjure", prefix = { "Conjure " } },
    },
    WARLOCK = {
        { key = "demons", label = "Demons", reagent = 6265, names = { "Summon Imp", "Summon Voidwalker",
            "Summon Succubus", "Summon Felhunter", "Summon Felguard", "Inferno", "Ritual of Doom" } },
        { key = "stones", label = "Stones & rituals", prefix = { "Create " },
            names = { "Ritual of Summoning", "Ritual of Souls" } },
        { key = "steeds", label = "Steeds", names = { "Summon Felsteed", "Summon Dreadsteed" } },
    },
    HUNTER = {
        { key = "pets", label = "Pets", prefix = { "Call Pet" }, names = { "Dismiss Pet", "Revive Pet",
            "Mend Pet", "Feed Pet", "Tame Beast", "Beast Lore", "Eyes of the Beast", "Beast Training" } },
        { key = "aspects", label = "Aspects", prefix = { "Aspect of " } },
        { key = "tracking", label = "Tracking", prefix = { "Track " } },
    },
}
S.HEARTHSTONE = 6948

local function fits(group, name)
    for _, n in ipairs(group.names or {}) do
        if name == n then return true end
    end
    for _, p in ipairs(group.prefix or {}) do
        if name:sub(1, #p) == p then return true end
    end
    return false
end

local function bank()
    return Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
end

-- Every castable spell in the player's book, highest rank only, in book order:
-- { { id, name } }. Spells kept in a spellbook flyout are read out of it.
function S.ReadBook()
    local book = C_SpellBook
    local out, at = {}, {}
    if type(book) ~= "table" or type(book.GetNumSpellBookSkillLines) ~= "function" then return out end
    local spellType = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell or 1
    local flyoutType = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Flyout or 4
    local function add(id, name)
        if type(id) ~= "number" or type(name) ~= "string" then return end
        -- Ranks come low to high, so a later one with the same name replaces it.
        if at[name] then out[at[name]].id = id
        else
            out[#out + 1] = { id = id, name = name }
            at[name] = #out
        end
    end
    for i = 1, book.GetNumSpellBookSkillLines() or 0 do
        local line = book.GetSpellBookSkillLineInfo(i)
        if type(line) == "table" and not line.shouldHide then
            local first = (line.itemIndexOffset or 0) + 1
            for slot = first, first + (line.numSpellBookItems or 0) - 1 do
                local info = book.GetSpellBookItemInfo(slot, bank())
                if type(info) == "table" and not info.isPassive then
                    if info.itemType == spellType then
                        add(info.spellID, info.name)
                    elseif info.itemType == flyoutType and GetFlyoutInfo and GetFlyoutSlotInfo then
                        local _, _, slots, known = GetFlyoutInfo(info.actionID)
                        for n = 1, (known and slots) or 0 do
                            local id, _, isKnown, name = GetFlyoutSlotInfo(info.actionID, n)
                            if isKnown then add(id, name) end
                        end
                    end
                end
            end
        end
    end
    return out
end

-- Puts list in the player's order (keys from keyOf); ones not in it keep
-- their place among themselves, after the rest.
local function sortBy(list, order, keyOf)
    local rank, at = {}, {}
    for i, k in ipairs(order or {}) do rank[k] = i end
    for i, v in ipairs(list) do at[v] = i end
    table.sort(list, function(a, b)
        local ra, rb = rank[keyOf(a)] or math.huge, rank[keyOf(b)] or math.huge
        if ra ~= rb then return ra < rb end
        return at[a] < at[b]
    end)
end

-- The groups the player can use now: { { key, label, reagent, spells = { { id, name } } } }.
-- Hearthstone, when it's in the bags, is a group of one item. Equipment sets are
-- a group of their own, `sets` in place of spells.
function S.Build(class, settings)
    local groups = {}
    local book = S.ReadBook()
    for _, def in ipairs(S.GROUPS[class] or {}) do
        local spells = {}
        for _, s in ipairs(book) do
            if fits(def, s.name) then spells[#spells + 1] = s end
        end
        if #spells > 0 then
            sortBy(spells, settings.spells and settings.spells[def.key], function(s) return s.name end)
            groups[#groups + 1] = { key = def.key, label = def.label, reagent = def.reagent, spells = spells }
        end
    end
    -- The game's equipment sets (the ones Daylight UI's sets panel makes), in its
    -- order: { id, name, icon, worn }.
    local C = C_EquipmentSet
    if settings.sets and type(C) == "table" and type(C.GetEquipmentSetIDs) == "function" then
        local sets = {}
        for _, id in ipairs(C.GetEquipmentSetIDs() or {}) do
            local name, icon, _, worn = C.GetEquipmentSetInfo(id)
            if name then sets[#sets + 1] = { id = id, name = name, icon = icon, worn = worn == true } end
        end
        if #sets > 0 then
            groups[#groups + 1] = { key = "sets", label = "Equipment sets", sets = sets, spells = {} }
        end
    end
    local count = C_Item and C_Item.GetItemCount or GetItemCount
    if settings.hearth and count and (count(S.HEARTHSTONE) or 0) > 0 then
        groups[#groups + 1] = { key = "hearth", label = "Hearthstone", item = S.HEARTHSTONE, spells = {} }
    end
    sortBy(groups, settings.order, function(g) return g.key end)
    return groups
end
