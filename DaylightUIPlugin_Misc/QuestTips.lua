-- No quest tracker tooltips in a fight: hovering a quest (or achievement) row in
-- Daylight UI's tracker still lights it up, but its tooltip stays hidden.

DaylightUI:RegisterModule("QuestTips", {
    plugin = "DaylightUIPlugin_Misc",
    label = "Quest tooltips",
    defaults = { combatHide = true },
    options = { pages = {
        { id = "main", label = "Quest tooltips", desc = "When the quest tracker's tooltips show.",
          groups = {
              { label = "Quest tracker", items = {
                  { type = "toggle", key = "combatHide", label = "Hide quest tooltips in combat",
                    desc = "Hovering a quest in the tracker during a fight shows no tooltip. The row still lights up and clicks still work." },
              } },
          } },
    } },
})

local function wanted()
    local m = DaylightUI:GetModule("QuestTips")
    return m and m.enabled and m.db and m.db.combatHide
end

local function hiding() return wanted() and InCombatLockdown() end

-- A tooltip that belongs to one of the tracker's rows.
local function trackerTip()
    local owner = GameTooltip:IsShown() and GameTooltip:GetOwner()
    local b = owner and owner.block
    return type(b) == "table" and (b.kind == "quest" or b.kind == "ach")
end

local hooked = false
local function hook()
    if hooked then return end
    -- Not promised by Daylight UI's API: a hooked function can change in any update.
    local q = DaylightUI:GetModule("Quests")
    local Clicks = q and type(q.ns) == "table" and q.ns.Clicks
    if not (Clicks and type(Clicks.OnEnter) == "function") then return end
    local me = DaylightUI.API.For("DaylightUIPlugin_Misc")
    me.Wrap(Clicks, "OnEnter", function(original, f, ...)
        original(f, ...)   -- the row's hover light and dimming
        if hiding() and trackerTip() then GameTooltip:Hide() end
    end)
    hooked = true
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        hook()
    elseif wanted() and trackerTip() then
        -- The fight started while one was already up (lockdown may not be on yet here).
        GameTooltip:Hide()
    end
end)
