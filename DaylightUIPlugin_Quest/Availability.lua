local _, Q = ...
local db = Q.db
local starts = {}
local indexing, indexed

-- Index by giver location, not the quest's journal heading. Some start far away.
function Q.IndexStarts()
    if indexing or indexed then return end
    indexing = true
    local ids = db.GetAllIds()
    local race = select(3, UnitRace("player"))
    local class = select(3, UnitClass("player"))
    local faction = UnitFactionGroup("player")
    local side = faction == "Alliance" and "A" or faction == "Horde" and "H" or nil
    -- The database lists event givers even while the event is inactive.
    local sort = Q.sortKeys
    local event = {
        [sort.SEASONAL] = true, [sort.DARKMOON_FAIRE] = true, [sort.LUNAR_FESTIVAL] = true,
        [sort.MIDSUMMER] = true, [sort.INVASION] = true, [sort.AHN_QIRAJ_WAR] = true,
    }
    local function matches(mask, id)
        -- Forever race masks can exceed 32 bits.
        return mask == 0 or (id and math.floor(mask / 2^(id - 1)) % 2 == 1)
    end
    local function index(id)
        if event[db.zoneOrSort(id)] then return end
        if not matches(db.requiredRaces(id), race) or not matches(db.requiredClasses(id), class) then return end
        Q.Givers(db.startedBy(id), function(map, x, y, name)
            starts[map] = starts[map] or {}
            local row = starts[map][id] or {}
            starts[map][id] = row
            row[#row + 1] = { x, y, name }
        end, side)
    end
    local cursor = 1
    local function batch()
        for i = cursor, math.min(cursor + 49, #ids) do index(ids[i]) end
        cursor = cursor + 50
        if cursor <= #ids then
            C_Timer.After(0, batch)
        else
            indexed, indexing = true, false
            Q.Refresh()
        end
    end
    C_Timer.After(0, batch)
end

local function standing(req)
    local get = C_Reputation and C_Reputation.GetFactionDataByID
    local data = get and get(req[1])
    return data and data.currentStanding or 0
end

local function eligible(id, level, active, done, skills, repeatable)
    if active(id) or (done(id) and not repeatable) or db.requiredLevel(id) > level then return false end
    local cap = db.requiredMaxLevel(id)
    if cap > 0 and level > cap then return false end
    local alternatives = db.preQuestSingle(id)
    if alternatives and #alternatives > 0 then
        local met = false
        for _, prev in ipairs(alternatives) do if done(prev) then met = true; break end end
        if not met then return false end
    end
    for _, prev in ipairs(db.preQuestGroup(id) or {}) do if not done(prev) then return false end end
    for _, other in ipairs(db.exclusiveTo(id) or {}) do if active(other) or done(other) then return false end end
    local parent, first = db.parentQuest(id), db.availableStartingWith(id)
    if parent > 0 and not active(parent) then return false end
    if first > 0 and not (active(first) or done(first)) then return false end
    local last, blocked = db.availableUntilCompleted(id), db.disabledByQuest(id)
    if last > 0 and done(last) or blocked > 0 and active(blocked) then return false end
    local nextID = db.breadcrumbForQuestId(id)
    if nextID > 0 and (active(nextID) or done(nextID)) then return false end
    local skill = db.requiredSkill(id)
    if skill and (not skills[skill[1]] or skills[skill[1]] < skill[2]) then return false end
    local spell = db.requiredSpell(id)
    if spell > 0 and IsPlayerSpell and not IsPlayerSpell(spell) then return false end
    local min, max = db.requiredMinRep(id), db.requiredMaxRep(id)
    if min and standing(min) < min[2] or max and standing(max) >= max[2] then return false end
    return true
end

function Q.Available(map, log, settings, add)
    Q.IndexStarts()
    if not indexed or not starts[map] then return end
    local function active(id)
        return log[id] or (C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id))
    end
    local level, skills = UnitLevel("player"), {}
    local range = UnitQuestTrivialLevelRange and UnitQuestTrivialLevelRange("player") or 5
    if C_SkillInfo and C_SkillInfo.GetNumSkillLines then
        for i = 1, C_SkillInfo.GetNumSkillLines() do
            local s = C_SkillInfo.GetSkillLineInfo(i)
            if s and s.skillID and not s.isHeader then skills[s.skillID] = s.rank end
        end
    end
    local done = C_QuestLog.IsQuestFlaggedCompleted or IsQuestFlaggedCompleted
    if not done then
        local completed = {}
        for _, id in ipairs(C_QuestLog.GetAllCompletedQuestIDs() or {}) do completed[id] = true end
        done = function(id) return completed[id] end
    end
    for id, points in pairs(starts[map]) do
        local repeatable = bit.band(db.specialFlags(id), 1) ~= 0
        if eligible(id, level, active, done, skills, repeatable) then
            local ql = db.questLevel(id)
            local low = ql > 0 and level - ql > range
            if (not low or settings.low) and (not repeatable or settings.repeatable) then
                local kind = repeatable and "repeatable" or low and "low" or "start"
                for _, p in ipairs(points) do add(kind, p[1], p[2], id, db.name(id), p[3]) end
            end
        end
    end
end
