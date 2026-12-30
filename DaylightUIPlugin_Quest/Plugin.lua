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
    Q.EnableGather()
    local events = CreateFrame("Frame")
    for _, event in ipairs({
        "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "QUEST_WATCH_LIST_CHANGED",
        "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD", "UPDATE_FACTION", "SKILL_LINES_CHANGED", "SUPER_TRACKING_CHANGED",
        "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "MINIMAP_UPDATE_ZOOM",
    }) do events:RegisterEvent(event) end
    events:SetScript("OnEvent", function(self, event, questID)
        if event == "ADDON_LOADED" then
            if WorldMapFrame and MapCanvasPinMixin then
                self:UnregisterEvent(event)
                Q.Attach()
            end
        else
            if event == "SUPER_TRACKING_CHANGED" then Q.PickWaypoint()
            elseif event == "QUEST_LOG_UPDATE" then Q.CheckQuestWaypoint()
            elseif event == "QUEST_REMOVED" or event == "QUEST_TURNED_IN" then Q.CheckQuestWaypoint(questID) end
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
        local active, missing = Q.Collect(map, mod.db, false, function() n = n + 1 end)
        print(("Quest Assistant: map %d • %d in log • %d missing from QuestieDB • %d locations before grouping"):format(map, active, missing, n))
    end
end

local defaults = {
    on = true, hideGamePOI = true, size = 20, objectives = true, focusOnly = true, hotspots = 2, turnins = true, incomplete = false,
    available = true, low = false, repeatable = true,
    minimap = true, miniSize = 16, hover = true, continents = true, rares = true, named = true, hideCovered = true,
    trackMail = false, trackAuction = false, trackClass = true, trackActive = true,
    hideStock = true, arrow = true, arrowStyle = "faceted", arrowSize = 22, mapArrowSize = 22,
    arrowAccent = false, arrowAlpha = 1, arrowColor = { 1, 0.84, 0.2 },
    waypointPin = true, waypointStyle = "diamond", waypointSize = 24, waypointMiniSize = 18, waypointAccent = false,
    waypointColor = { 1, 0.84, 0.2 }, waypointPulse = true, pickWaypoint = true, gatherTips = true,
}
for _, p in ipairs(Q.professions) do defaults["track_" .. p.key] = false end
for _, v in ipairs(Q.vendors) do defaults["vendor_" .. v.key] = false end

DaylightUI:RegisterModule("QuestAssistant", {
    plugin = addon, label = "Quest markers",
    defaults = defaults,
    options = { pages = {
        { id = "main", label = "Quest markers", desc = "Quest filters apply to both maps.",
          groups = {
            { label = "World map", switch = "on", items = {
                { type = "toggle", key = "on", label = "Show world map markers",
                  desc = "Everything this plugin draws on the world map: quests, services, rares and zone badges, standing in for the game's own quest pins. The minimap has its own switch." },
                { type = "slider", key = "size", label = "World map marker size", min = 14, max = 32, step = 1, unit = "px",
                  desc = "The size of every marker this plugin puts on the world map.",
                  disabled = function(get) return not get("on") end },
                { type = "toggle", key = "hideGamePOI", label = "Hide the game's quest pins and areas",
                  desc = "Turns off the game's Show Quest POIs & Blobs, including its minimap waypoint arrow. Quest Assistant shows level markers and objective icons instead.",
                  disabled = function(get) return not get("on") end },
                { type = "toggle", key = "continents", label = "Count tracked quests on continent maps",
                  desc = "One badge per zone, gold for ready turn-ins. Hover to list quests, then click a title for details.",
                  disabled = function(get) return not get("on") end },
            } },
            { label = "Minimap", switch = "minimap", items = {
                { type = "toggle", key = "minimap", label = "Show minimap markers",
                  desc = "The same markers on the minimap: quests, services and rares. Nearby spawns are grouped at the current zoom." },
                { type = "slider", key = "miniSize", label = "Minimap marker size", min = 10, max = 26, step = 1, unit = "px",
                  desc = "The size of the markers on the minimap.",
                  disabled = function(get) return not get("minimap") end },
                { type = "toggle", key = "hideStock", label = "Hide the game's own icons for these",
                  desc = "Turns off the game's minimap tracking for what these markers show: flight masters, mailboxes, trainers, innkeepers and other services. Switched back on when this is off.",
                  disabled = function(get) return not get("minimap") end },
            } },
            { label = "Gathering", items = {
                { type = "toggle", key = "gatherTips", label = "Skill needed in the minimap tooltip",
                  desc = "Hovering a herb or vein on the minimap adds the skill it takes, in its color: red too low, then orange, yellow, green and gray. Found by where the cursor is, from QuestieDB's spawns, so where two kinds grow side by side it can name the wrong one." },
            } },
            { label = "Player arrow", switch = "arrow", items = {
                { type = "toggle", key = "arrow", label = "Daylight player arrow",
                  desc = "Your arrow on the minimap and world map in a color of your choice. On the minimap it covers the game's own, which addons can't hide." },
                { type = "dropdown", key = "arrowStyle", label = "Arrow style",
                  values = { faceted = "Faceted", arrowhead = "Arrowhead", chevron = "Chevron", dart = "Dart", teardrop = "Teardrop", pointer = "Pointer", game = "Game arrow" },
                  order = { "faceted", "arrowhead", "chevron", "dart", "teardrop", "pointer", "game" },
                  desc = "The same shape on both maps. Game arrow is the game's own, in your color.",
                  disabled = function(get) return not get("arrow") end },
                { type = "slider", key = "arrowSize", label = "Minimap arrow size", min = 18, max = 64, step = 1, unit = "px",
                  desc = "The game's arrow is underneath and peeks out when this is small; a bigger size or a solid style hides it.",
                  disabled = function(get) return not get("arrow") end },
                { type = "slider", key = "mapArrowSize", label = "World map arrow size", min = 6, max = 48, step = 1, unit = "px",
                  desc = "The game's own arrow is hidden there, so any size works.",
                  disabled = function(get) return not get("arrow") end },
                { type = "toggle", key = "arrowAccent", label = "Use the accent color",
                  desc = "Follows Daylight's accent, and changes with your theme.",
                  disabled = function(get) return not get("arrow") end },
                { type = "color", key = "arrowColor", label = "Arrow color",
                  disabled = function(get) return not get("arrow") or get("arrowAccent") end },
                { type = "slider", key = "arrowAlpha", label = "Arrow opacity", min = 0.2, max = 1, step = 0.05, unit = "%",
                  desc = "See-through lets the game's arrow show through on the minimap.",
                  disabled = function(get) return not get("arrow") end },
            } },
            { label = "Waypoint pin", switch = "waypointPin", items = {
                { type = "toggle", key = "waypointPin", label = "Daylight waypoint pin",
                  desc = "The game's map pin (a waypoint from a marker, a map link or a Ctrl-click) in this look, on the world map and the minimap. On the world map a click takes it off and Shift-click shares it." },
                { type = "dropdown", key = "waypointStyle", label = "Pin style",
                  values = { diamond = "Diamond", dot = "Dot", bullseye = "Bullseye", star = "Star", flag = "Flag", pin = "Pin", crosshair = "Crosshair", arrow = "Arrow" },
                  order = { "diamond", "dot", "bullseye", "star", "flag", "pin", "crosshair", "arrow" },
                  desc = "Flag, pin and arrow stand on the spot, the arrow bobbing over it; the others sit over it.",
                  disabled = function(get) return not get("waypointPin") end },
                { type = "slider", key = "waypointSize", label = "World map pin size", min = 12, max = 48, step = 1, unit = "px",
                  disabled = function(get) return not get("waypointPin") end },
                { type = "slider", key = "waypointMiniSize", label = "Minimap pin size", min = 10, max = 40, step = 1, unit = "px",
                  desc = "Off the minimap's edge it waits on the rim, pointing the way.",
                  disabled = function(get) return not get("waypointPin") end },
                { type = "toggle", key = "waypointAccent", label = "Use the accent color",
                  desc = "Follows Daylight's accent, and changes with your theme.",
                  disabled = function(get) return not get("waypointPin") end },
                { type = "color", key = "waypointColor", label = "Pin color",
                  disabled = function(get) return not get("waypointPin") or get("waypointAccent") end },
                { type = "toggle", key = "waypointPulse", label = "Pulse",
                  desc = "A ring breathes out from the pin while you follow it, so it's easy to find.",
                  disabled = function(get) return not get("waypointPin") end },
                { type = "toggle", key = "pickWaypoint", label = "Waypoint on the picked quest",
                  desc = "Picking a quest (its icon in the tracker) puts a waypoint on its quest area or turn-in, as a marker click does; unpicking takes it down. Not while Daylight UI's own quest marker is on, which does the same." },
            } },
            { label = "Objectives", switch = "objectives", items = {
                { type = "toggle", key = "objectives", label = "Unfinished objectives",
                  desc = "Where to kill, loot or interact for quests you haven't finished. Without data, the quest's own map spot." },
                { type = "slider", key = "hotspots", label = "Usual hotspots per objective", min = 1, max = 5, step = 1,
                  desc = "The world map adds extra pins for different mobs and distant camps, up to five per objective. Required kill targets always get a spot.",
                  disabled = function(get) return not get("objectives") end },
                { type = "toggle", key = "hideCovered", label = "Hide markers covered by WoW's quest areas",
                  desc = "Minimap only. Hides kill and loot markers covered by a quest area. Kill targets with one known spawn on this map keep their pin.",
                  disabled = function(get) return not get("objectives") end },
            } },
            { label = "Turn-ins", items = {
                { type = "toggle", key = "turnins", label = "Ready to turn in",
                  desc = "A gold marker on whoever takes a finished quest back, in place of the game's own turn-in pin." },
                { type = "toggle", key = "incomplete", label = "Turn-in locations for unfinished quests",
                  desc = "A grey marker on whoever will take the quest back, before it's done. Follows the focused quest setting." },
            } },
            { label = "Tracker", items = {
                { type = "toggle", key = "focusOnly", label = "Only show objectives for the focused quest",
                  desc = "Click a quest icon in the tracker to focus it. With no focus, only quest starts and ready turn-ins remain." },
                { type = "toggle", key = "hover", label = "Link map and tracker highlights",
                  desc = "Hover a quest to preview its objectives, or a marker to highlight matching tracker and journal rows." },
            } },
            -- Quest starts, rares and named elites are switched in the map's tracking menu.
          } },
    } },
    OnEnable = enable,
    OnSettingChanged = function()
        Q.ClearHover()
        Q.Refresh()
    end,
})
