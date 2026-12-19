-- Cooldown Manager: the game's icons and bars, which Daylight UI lays out.
-- Click-through: they stop taking the mouse, so clicks go to the world. Daylight UI
-- turns the mouse back on as it lays them out, so we check a few times a second
-- and turn it off again.
-- Show tooltips off: a tooltip that one of them opens is hidden as it shows.

local VIEWERS = { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer" }
local EVERY = 0.25   -- seconds between checks

DaylightUI:RegisterModule("ClickThrough", {
    plugin = "DaylightUIPlugin_Misc",
    label = "Cooldown Manager",
    defaults = { on = true, showTips = false },
    options = { pages = {
        { id = "main", label = "Cooldown Manager", desc = "How the cooldown icons and bars treat the mouse.",
          groups = {
              { label = "Cooldown Manager", items = {
                  { type = "toggle", key = "on", label = "Click through cooldowns",
                    desc = "The icons and bars ignore the mouse: no tooltips, and clicks go through to the world. Turning it off takes a /reload.",
                    reload = true },
                  { type = "toggle", key = "showTips", label = "Show tooltips",
                    desc = "Hovering an icon or bar shows its tooltip. Only matters when click-through is off; with it on they get no tooltips anyway." },
              } },
          } },
    } },
})

local function setting(key)
    local m = DaylightUI:GetModule("ClickThrough")
    return m and m.enabled and m.db and m.db[key]
end

local function on() return setting("on") end

local function mouseOff(item)
    if type(item) == "table" and item.IsMouseEnabled and item:IsMouseEnabled() then
        item:EnableMouse(false)
    end
end

-- The viewer's live items; older builds without the pool, its children that look like items.
local function eachItem(viewer, fn)
    local pool = viewer.itemFramePool
    if type(pool) == "table" and pool.EnumerateActive then
        for item in pool:EnumerateActive() do fn(item) end
    else
        for _, child in ipairs({ viewer:GetChildren() }) do
            if child.Icon or child.Bar then fn(child) end
        end
    end
end

local function check()
    if not on() then return end
    for _, name in ipairs(VIEWERS) do
        local v = _G[name]
        if v then eachItem(v, mouseOff) end
    end
end

C_Timer.NewTicker(EVERY, check)

-- Whether a frame (or its parent, for a bar's inner part) is one of the viewers' items.
local function isCooldownItem(frame)
    if type(frame) ~= "table" then return false end
    local parent = frame.GetParent and frame:GetParent()
    local found = false
    for _, name in ipairs(VIEWERS) do
        local v = _G[name]
        if v then
            eachItem(v, function(item)
                if item == frame or item == parent then found = true end
            end)
            if found then return true end
        end
    end
    return false
end

GameTooltip:HookScript("OnShow", function(tip)
    if not setting("showTips") and isCooldownItem(tip:GetOwner()) then tip:Hide() end
end)
