-- Bag auto cleanup: when the bags open and something in them changed since the
-- last cleanup, run Daylight UI's own Clean Up, as if you'd clicked the button.
-- Not promised by Daylight UI's API: it calls the bags' own sort, which can change
-- in any update.

local OPEN_DELAY = 0.5  -- seconds after the bags open, so the window is up first
local QUIET = 4         -- seconds after a cleanup whose bag updates are its own

DaylightUI:RegisterModule("AutoCleanup", {
    plugin = "DaylightUIPlugin_Misc",
    label = "Bag cleanup",
    defaults = { on = true, quiet = true },
    options = { pages = {
        { id = "main", label = "Bag cleanup", desc = "Clean up the bags by themselves.",
          groups = {
              { label = "Bags", items = {
                  { type = "toggle", key = "on", label = "Clean up when the bags open",
                    desc = "Opening the bags runs Clean Up, if anything in them changed since the last one." },
                  { type = "toggle", key = "quiet", label = "Quiet",
                    desc = "No sort sound for these cleanups. Clicking Clean Up yourself still plays it.",
                    disabled = function(get) return not get("on") end },
              } },
          } },
    } },
})

local function setting(key)
    local m = DaylightUI:GetModule("AutoCleanup")
    return m and m.enabled and m.db and m.db[key]
end

local dirty = true      -- changed since the last cleanup; the first open after login tidies
local quietUntil = 0

local function bags()
    local m = DaylightUI:GetModule("Bags")
    return m and m.enabled and type(m.ns) == "table" and m.ns
end

local function tidy()
    local ns = bags()
    local window = DaylightUI.API.GetFrame("bags")
    if not (setting("on") and dirty and ns and ns.Window and type(ns.Window.Sort) == "function") then return end
    if InCombatLockdown() or GetCursorInfo() or not (window and window:IsShown()) then return end
    dirty = false
    quietUntil = GetTime() + QUIET
    if setting("quiet") then
        -- The sort plays its sound right away; mute effects just for that call.
        local was = GetCVar("Sound_EnableSFX")
        SetCVar("Sound_EnableSFX", "0")
        pcall(ns.Window.Sort)
        SetCVar("Sound_EnableSFX", was)
    else
        pcall(ns.Window.Sort)
    end
end

-- Our own frame inside the bag window, so we hear it open.
local hooked = false
local function hook()
    if hooked then return end
    local window = DaylightUI.API.GetFrame("bags")
    if not window then return end
    local f = CreateFrame("Frame", nil, window)
    f:SetScript("OnShow", function() C_Timer.After(OPEN_DELAY, tidy) end)
    hooked = true
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:SetScript("OnEvent", function(_, event)
    hook()
    if event == "BAG_UPDATE_DELAYED" and GetTime() > quietUntil then dirty = true end
end)
