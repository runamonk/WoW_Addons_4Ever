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

-- Keep the checkbox over the map, outside the scrolling artwork.
local DUI = DaylightUI
local function setupMapFog(self)
    local box = CreateFrame("CheckButton", "DaylightUIMiscMapFog", UIParent, "UICheckButtonTemplate")
    box:Hide()
    box:SetSize(24, 24)
    local label = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetText("Hide fog of war")
    label:SetPoint("LEFT", box, "RIGHT", 1, 0)
    local width = math.ceil(label:GetStringWidth()) + 8
    box:SetHitRectInsets(0, -width, 0, 0)
    local bg = box:CreateTexture(nil, "BACKGROUND")
    bg:SetColorTexture(0, 0, 0, 0.35)
    bg:SetPoint("TOPLEFT", -2, 0)
    bg:SetPoint("BOTTOMRIGHT", width, 0)

    local function sync()
        box:SetChecked(DUI:Get("Skins", "mapReveal") == true)
        box:SetShown(not DUI.OpenMap.Stitched())
    end
    box:SetScript("OnClick", function(self)
        DUI:Set("Skins", "mapReveal", not not self:GetChecked())
    end)
    local function attach()
        local map = WorldMapFrame and WorldMapFrame.ScrollContainer
        if not map or not DUI:GetModule("Skins") then return end
        self:UnregisterAllEvents()
        if EventRegistry then EventRegistry:UnregisterCallback("MapCanvas.MapSet", box) end
        box:SetParent(WorldMapFrame)
        box:SetFrameLevel(10000)
        box:SetPoint("TOPRIGHT", map, "TOPRIGHT", -width - 8, -8)
        WorldMapFrame:HookScript("OnShow", sync)
        DUI.On("OpenMapStitched", sync)
        DUI.On("SettingChanged", function(scope, key)
            if scope == "Skins" and key == "mapReveal" then sync() end
        end)
        sync()
    end
    self:SetScript("OnEvent", attach)
    self:RegisterEvent("ADDON_LOADED")
    self:RegisterEvent("PLAYER_ENTERING_WORLD")
    if EventRegistry then EventRegistry:RegisterCallback("MapCanvas.MapSet", attach, box) end
    attach()
end

local fog = CreateFrame("Frame")
fog:RegisterEvent("PLAYER_LOGIN")
fog:SetScript("OnEvent", setupMapFog)
