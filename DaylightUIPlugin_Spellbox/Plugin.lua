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
    defaults = { on = true, matchBars = true, size = 34, direction = "up", hearth = true, last = {}, order = {}, spells = {} },
    options = { pages = {
        { id = "main", label = "Spellbox", desc = "Move the dock with Unlock frames.",
          groups = {
            { label = "Dock", items = {
                { type = "toggle", key = "on", label = "Show the dock" },
                { type = "toggle", key = "matchBars", label = "Match the action bars' size and spacing",
                  desc = "Follows your first action buttons. Switch off to pick a size of your own." },
                { type = "slider", key = "size", label = "Button size", min = 24, max = 48, step = 1, unit = "px",
                  disabled = function(get) return get("matchBars") end },
                { type = "dropdown", key = "direction", label = "Fly-outs open",
                  values = { up = "Up", down = "Down", left = "Left", right = "Right" },
                  order = { "up", "down", "left", "right" } },
                { type = "toggle", key = "hearth", label = "Hearthstone button" },
            } },
          } },
    } },
    OnEnable = function(mod)
        S.db = mod.db
        S.Enable(API.For(addon))
    end,
    OnSettingChanged = function() S.Layout() end,
})
