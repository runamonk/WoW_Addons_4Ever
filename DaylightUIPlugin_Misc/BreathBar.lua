-- Breath bar size: Daylight UI draws the breath bar (and fatigue, feign death)
-- at a fixed size. This sets it, then asks Daylight to lay the bar out again.
-- Not promised by Daylight UI's API: the size lives in its skins' own table, which
-- can change in any update. If it does, the bar just keeps Daylight's size.

local function apply(db)
    local skins = DaylightUI:GetModule("Skins")
    local Breath = skins and type(skins.ns) == "table" and skins.ns.Breath
    if not (db and type(Breath) == "table" and type(Breath.HEIGHT) == "number") then return end
    Breath.HEIGHT = tonumber(db.height) or Breath.HEIGHT
    Breath.WIDTH = tonumber(db.width) or Breath.WIDTH
    -- Daylight lays the bar out again when its slant setting changes; say it did.
    DaylightUI.Fire("SettingChanged", "Skins", "barSlant")
end

DaylightUI:RegisterModule("BreathBar", {
    plugin = "DaylightUIPlugin_Misc",
    label = "Breath bar",
    defaults = { height = 8, width = 200 },
    options = { pages = {
        { id = "main", label = "Breath bar", desc = "The size of the breath bar. Fatigue and feign death use it too.",
          groups = {
              { label = "Size", items = {
                  { type = "slider", key = "height", label = "Height", min = 4, max = 30, step = 1,
                    desc = "The bar's height, not counting its border. Daylight's own is 8." },
                  { type = "slider", key = "width", label = "Width", min = 100, max = 400, step = 10,
                    desc = "The bar's width. Daylight's own is 200." },
              } },
          } },
    } },
    OnEnable = function(mod) apply(mod.db) end,
    OnSettingChanged = function(mod) apply(mod.db) end,
})

-- Skins may build the bar after we're turned on; set it again once it's all up.
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    C_Timer.After(1, function()
        local m = DaylightUI:GetModule("BreathBar")
        if m and m.enabled then apply(m.db) end
    end)
end)
