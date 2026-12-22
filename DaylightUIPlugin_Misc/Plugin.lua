-- One plugin section in Daylight UI's options; each feature adds its own module and page.
DaylightUI:RegisterPlugin("DaylightUIPlugin_Misc", {
    needs = { 1, 3 },   -- 1.3 for me.Wrap (QuestTips.lua)
    formerly = "DaylightUI_Plugin_Misc",   -- old folder name; DaylightUI refuses DaylightUI_ folders
    short = "Misc",
    blurb = "Small extras: bag cleanup, click-through cooldowns, /cls, quest tooltips, flight map turn-ins, breath bar size.",
})

-- One line at login with what's on, as saved in the profile.
local function settings(name)
    local m = DaylightUI:GetModule(name)
    return m and m.enabled and m.db
end

local function onOff(v) return v and "on" or "off" end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    -- Daylight UI turns its modules on at login too; give it a moment.
    C_Timer.After(1, function()
        local parts = {}
        local a = settings("AutoCleanup")
        if a then parts[#parts + 1] = a.on and ("bag cleanup on open" .. (a.quiet and " (quiet)" or "")) or "bag cleanup off" end
        local c = settings("ClickThrough")
        if c then parts[#parts + 1] = "click-through " .. onOff(c.on) end
        if #parts > 0 then print("|cffa335eeDaylightUI Misc:|r " .. table.concat(parts, ", ")) end
    end)
end)

