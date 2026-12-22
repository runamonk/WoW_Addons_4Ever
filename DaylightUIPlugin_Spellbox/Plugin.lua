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
    defaults = { on = true, size = 34, direction = "up", hearth = true, last = {} },
    options = { pages = {
        { id = "main", label = "Spellbox", desc = "Move the dock with Unlock frames.",
          groups = {
            { label = "Dock", items = {
                { type = "toggle", key = "on", label = "Show the dock" },
                { type = "slider", key = "size", label = "Button size", min = 24, max = 48, step = 1, unit = "px" },
                { type = "dropdown", key = "direction", label = "Fly-outs open",
                  choices = { { key = "up", text = "Up" }, { key = "down", text = "Down" },
                              { key = "left", text = "Left" }, { key = "right", text = "Right" } } },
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
