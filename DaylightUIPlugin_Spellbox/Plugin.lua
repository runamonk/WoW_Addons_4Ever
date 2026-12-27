local addon, S = ...
local API = DaylightUI and DaylightUI.API
if not API or API.major ~= 1 then return end
DaylightUI:RegisterPlugin(addon, {
    needs = { 1, 32 },
    short = "Spellbox",
    blurb = "Teleports, portals, demons and pets in a dock beside your action bars.",
})

DaylightUI:RegisterModule("Spellbox", {
    plugin = addon, label = "Spellbox",
    defaults = { on = true, matchBar = "main", size = 34, direction = "up", grow = "start", hearth = true, sets = true, pair = {}, active = {}, last = {}, order = {}, spells = {} },
    options = { pages = {
        { id = "main", label = "Spellbox", desc = "Move the dock with Unlock frames.",
          groups = {
            { label = "Dock", items = {
                { type = "toggle", key = "on", label = "Show the dock" },
                { type = "dropdown", key = "matchBar", label = "Size and spacing from",
                  desc = "Takes that bar's button size, height and spacing, and follows them when they change.",
                  values = { off = "My own size", main = "Bar 1", bar2 = "Bar 2", left = "Bar 3", right = "Bar 4",
                             bar5 = "Bar 5", bar6 = "Bar 6", bar7 = "Bar 7", bar8 = "Bar 8" },
                  order = { "main", "bar2", "left", "right", "bar5", "bar6", "bar7", "bar8", "off" } },
                { type = "slider", key = "size", label = "Button size", min = 24, max = 48, step = 1, unit = "px",
                  disabled = function(get) return get("matchBar") ~= "off" end },
                { type = "dropdown", key = "direction", label = "Fly-outs open",
                  values = { up = "Up", down = "Down", left = "Left", right = "Right" },
                  order = { "up", "down", "left", "right" } },
                { type = "dropdown", key = "grow", label = "New buttons grow",
                  desc = "Which way the dock grows as you learn new groups. The other end stays where you put it.",
                  values = { start = "Left (or up)", ["end"] = "Right (or down)", center = "Both ways" },
                  order = { "start", "end", "center" } },
                { type = "toggle", key = "hearth", label = "Hearthstone button" },
                { type = "toggle", key = "sets", label = "Equipment sets button",
                  desc = "Your sets from the character window's sets panel. Right-click lists them all, the one you're in in color. Right-click sets there to add them to the swap (a check marks them); a click then goes round those, top to bottom. Without any, a click puts on the next set. In a fight it waits for the fight to end." },
            } },
          } },
    } },
    OnEnable = function(mod)
        S.db = mod.db
        S.Enable(API.For(addon))
    end,
    OnSettingChanged = function()
        S.Layout()
        if S.ApplyGrow then S.ApplyGrow() end
    end,
})
