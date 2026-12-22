local addon, Q = ...
if not Q.db then return end
DaylightUI:RegisterPlugin(addon, {
    needs = { 1, 3 },
    short = "Quest Assistant",
    blurb = "Quest markers on the world map and minimap, linked to the tracker.",
})

local function enable(mod)
    Q.module = mod
    mod.ShowFlightList = Q.ShowFlightList
    Q.EnableHover()
    Q.EnableMinimap()
    local events = CreateFrame("Frame")
    for _, event in ipairs({
        "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "QUEST_WATCH_LIST_CHANGED",
        "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD", "UPDATE_FACTION", "SKILL_LINES_CHANGED", "SUPER_TRACKING_CHANGED",
        "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "MINIMAP_UPDATE_ZOOM",
    }) do events:RegisterEvent(event) end
    events:SetScript("OnEvent", function(self, event)
        if event == "ADDON_LOADED" then
            if WorldMapFrame and MapCanvasPinMixin then
                self:UnregisterEvent(event)
                Q.Attach()
            end
        else
            Q.Refresh()
        end
    end)
    if WorldMapFrame and MapCanvasPinMixin then Q.Attach() else events:RegisterEvent("ADDON_LOADED") end
    if mod.db.on and mod.db.available then Q.IndexStarts() end

    SLASH_DAYLIGHTQUESTASSISTANT1 = "/dqa"
    SlashCmdList.DAYLIGHTQUESTASSISTANT = function()
        local map = WorldMapFrame and WorldMapFrame:IsShown() and WorldMapFrame:GetMapID() or C_Map.GetBestMapForUnit("player")
        if not map then return end
        local n = 0
        local active, missing = Q.Collect(map, mod.db, function() n = n + 1 end)
        print(("Quest Assistant: map %d • %d in log • %d missing from QuestieDB • %d locations before grouping"):format(map, active, missing, n))
    end
end

local defaults = {
    on = true, size = 20, objectives = true, focusOnly = true, hotspots = 2, turnins = true, incomplete = false,
    available = true, low = false, repeatable = true,
    minimap = true, miniSize = 16, hover = true, continents = true, rares = true, named = true, hideCovered = true,
    trackMail = false, trackAuction = false, trackClass = false, trackActive = false,
}
for _, p in ipairs(Q.professions) do defaults["track_" .. p.key] = false end
for _, v in ipairs(Q.vendors) do defaults["vendor_" .. v.key] = false end

DaylightUI:RegisterModule("QuestAssistant", {
    plugin = addon, label = "Quest markers",
    defaults = defaults,
    options = { pages = {
        { id = "main", label = "Quest markers", desc = "Quest filters apply to both maps.",
          groups = {
            { label = "Markers", items = {
                { type = "toggle", key = "on", label = "Show world map markers" },
                { type = "toggle", key = "continents", label = "Count tracked quests on continent maps",
                  desc = "One badge per zone, gold for ready turn-ins. Hover to list quests, then click a title for details." },
                { type = "slider", key = "size", label = "World map marker size", min = 14, max = 32, step = 1, unit = "px" },
                { type = "toggle", key = "minimap", label = "Show minimap markers" },
                { type = "slider", key = "miniSize", label = "Minimap marker size", min = 10, max = 26, step = 1, unit = "px" },
                { type = "toggle", key = "hover", label = "Link map and tracker highlights",
                  desc = "Hover a quest to preview its objectives, or a marker to highlight matching tracker and journal rows." },
                { type = "toggle", key = "objectives", label = "Unfinished objectives" },
                { type = "toggle", key = "hideCovered", label = "Hide markers covered by WoW's quest areas",
                  desc = "Skips kill and loot markers where the game already shades the area. Quests without an area keep them." },
                { type = "toggle", key = "focusOnly", label = "Only show objectives for the focused quest",
                  desc = "Click a quest icon in the tracker to focus it. With no focus, only quest starts and ready turn-ins remain." },
                { type = "slider", key = "hotspots", label = "Hotspots per objective", min = 1, max = 5, step = 1,
                  desc = "World map only. The minimap groups nearby spawns at the current zoom." },
                { type = "toggle", key = "turnins", label = "Ready to turn in" },
                { type = "toggle", key = "incomplete", label = "Turn-in locations for unfinished quests" },
            } },
            { label = "Quest starts", items = {
                { type = "toggle", key = "available", label = "Show available quests",
                  desc = "Estimated from QuestieDB and your character. Some Forever quests have no recorded giver." },
                { type = "toggle", key = "low", label = "Include low-level quests" },
                { type = "toggle", key = "repeatable", label = "Include repeatable quests" },
            } },
            { label = "Notable mobs", items = {
                { type = "toggle", key = "rares", label = "Show rare spawn points",
                  desc = "Silver stars on both maps. A rare may use any of its spawn points." },
                { type = "toggle", key = "named", label = "Show named elites",
                  desc = "Purple crowns for hostile elites with only one or two spawns in the open world." },
            } },
          } },
    } },
    OnEnable = enable,
    OnSettingChanged = function()
        Q.ClearHover()
        Q.Refresh()
    end,
})
