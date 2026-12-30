local ADDON = ...
local PREFIX = "|cffff7f50Nuisance:|r "

local db

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
end

-- Always "Name-Realm", lowercased so lookups don't care about case.
local function FullName(name, realm)
    if not name or name == "" then return nil end
    if not name:find("-", 1, true) then
        if not realm or realm == "" then realm = GetNormalizedRealmName() end
        if not realm then return nil end
        -- UnitName gives "Argent Dawn", invites use "ArgentDawn"
        name = name .. "-" .. realm:gsub("[%s%-]", "")
    end
    return name:lower()
end

local function IsBNetFriend(guid)
    if guid and C_BattleNet and C_BattleNet.GetGameAccountInfoByGUID then
        return C_BattleNet.GetGameAccountInfoByGUID(guid) ~= nil
    end
    return false
end

-- "Kazea Chili", "Kazea-Chili" and "kazeachili" are the same player.
local function Plain(s)
    return (s:lower():gsub("[%s%-]", ""))
end

-- The invite's name against a listed one, with or without its realm.
local function Same(want, name, realm)
    if type(name) ~= "string" or name == "" then return false end
    return Plain(name) == want or (realm ~= nil and Plain(name .. realm) == want)
end

-- Friends and Battle.net friends, by GUID or by name: an invite may come without a usable
-- GUID, or with the name written differently ("Kazea Chili" vs "Kazea-Chili").
local function IsFriend(name, guid)
    if type(guid) == "string" and (C_FriendList.IsFriend(guid) or IsBNetFriend(guid)) then return true end
    if C_FriendList.GetFriendInfo(name) then return true end
    local want = Plain(name)
    for i = 1, C_FriendList.GetNumFriends and C_FriendList.GetNumFriends() or 0 do
        local f = C_FriendList.GetFriendInfoByIndex(i)
        if f and Same(want, f.name) then return true end
    end
    if BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo then
        for i = 1, BNGetNumFriends() do
            local info = C_BattleNet.GetFriendAccountInfo(i)
            local game = info and info.gameAccountInfo
            if game and Same(want, game.characterName, game.realmName) then return true end
        end
    end
    return false
end

local function IsGuildmate(name, guid)
    if type(guid) == "string" and IsGuildMember(guid) then return true end
    if not (IsInGuild and IsInGuild() and GetNumGuildMembers) then return false end
    local want = Plain(name)
    for i = 1, GetNumGuildMembers() do
        -- The roster says "Name-Realm"; the invite may leave the realm off.
        local full = GetGuildRosterInfo(i)
        if Same(want, full) or Same(want, type(full) == "string" and full:match("^(.+)%-[^%-]+$")) then return true end
    end
    return false
end

local function IsTrusted(name, guid)
    if IsFriend(name, guid) or IsGuildmate(name, guid) then return true end
    local key = FullName(name)
    return key ~= nil and db.known[key] ~= nil
end

-- UI

local ui
local ROW_H = 20

-- "bob-argentdawn" -> "Bob-Argentdawn"
local function Pretty(key)
    return (key:gsub("^%l", string.upper):gsub("%-%l", string.upper))
end

local function RefreshUI()
    if not ui or not ui:IsShown() then return end
    ui.enabled:SetChecked(db.enabled)
    ui.duels:SetChecked(db.duels)
    ui.accept:SetChecked(db.accept)

    local names = {}
    for k in pairs(db.known) do names[#names + 1] = k end
    table.sort(names)
    ui.count:SetText(#names .. " known players")

    for i, key in ipairs(names) do
        local row = ui.rows[i]
        if not row then
            row = CreateFrame("Frame", nil, ui.list)
            row:SetSize(ui.list:GetWidth(), ROW_H)
            row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
            row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            row.name:SetPoint("LEFT", 4, 0)
            row.date = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            row.date:SetPoint("RIGHT", -28, 0)
            row.remove = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            row.remove:SetSize(22, 18)
            row.remove:SetPoint("RIGHT")
            row.remove:SetText("X")
            row.remove:SetScript("OnClick", function()
                db.known[row.key] = nil
                RefreshUI()
            end)
            ui.rows[i] = row
        end
        row.key = key
        row.name:SetText(Pretty(key))
        row.date:SetText(date("%Y-%m-%d", db.known[key]))
        row:Show()
    end
    for i = #names + 1, #ui.rows do ui.rows[i]:Hide() end
    ui.list:SetHeight(math.max(#names * ROW_H, 1))
end

local function CreateUI()
    ui = CreateFrame("Frame", "NuisanceFrame", UIParent, "BasicFrameTemplateWithInset")
    ui:SetSize(320, 420)
    ui:SetPoint("CENTER")
    ui:SetClampedToScreen(true)
    ui:SetMovable(true)
    ui:EnableMouse(true)
    ui:RegisterForDrag("LeftButton")
    ui:SetScript("OnDragStart", ui.StartMoving)
    ui:SetScript("OnDragStop", ui.StopMovingOrSizing)
    ui:SetScript("OnShow", RefreshUI)
    tinsert(UISpecialFrames, "NuisanceFrame") -- Esc closes it

    local title = ui.TitleText or ui:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", 0, -5)
    title:SetText("Nuisance")

    ui.enabled = CreateFrame("CheckButton", nil, ui, "UICheckButtonTemplate")
    ui.enabled:SetPoint("TOPLEFT", 12, -28)
    ui.enabled:SetScript("OnClick", function(self)
        db.enabled = self:GetChecked() and true or false -- nil would reset to on at load
        Print(db.enabled and "enabled" or "disabled")
    end)
    local label = ui:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", ui.enabled, "RIGHT", 2, 0)
    label:SetText("Decline invites from strangers")

    ui.duels = CreateFrame("CheckButton", nil, ui, "UICheckButtonTemplate")
    ui.duels:SetPoint("TOPLEFT", 12, -52)
    ui.duels:SetScript("OnClick", function(self)
        db.duels = self:GetChecked() and true or false
        Print("duel decline " .. (db.duels and "enabled" or "disabled"))
    end)
    local duelLabel = ui:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    duelLabel:SetPoint("LEFT", ui.duels, "RIGHT", 2, 0)
    duelLabel:SetText("Decline all duels")

    ui.accept = CreateFrame("CheckButton", nil, ui, "UICheckButtonTemplate")
    ui.accept:SetPoint("TOPLEFT", 12, -76)
    ui.accept:SetScript("OnClick", function(self)
        db.accept = self:GetChecked() and true or false
        Print("auto accept " .. (db.accept and "enabled" or "disabled"))
    end)
    local acceptLabel = ui:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    acceptLabel:SetPoint("LEFT", ui.accept, "RIGHT", 2, 0)
    acceptLabel:SetText("Accept invites from friends and guild")

    local input = CreateFrame("EditBox", nil, ui, "InputBoxTemplate")
    input:SetSize(200, 20)
    input:SetPoint("TOPLEFT", 22, -112)
    input:SetAutoFocus(false)
    local add = CreateFrame("Button", nil, ui, "UIPanelButtonTemplate")
    add:SetSize(70, 22)
    add:SetPoint("LEFT", input, "RIGHT", 8, 0)
    add:SetText("Add")
    local function DoAdd()
        local text = strtrim(input:GetText())
        if text ~= "" then
            db.known[FullName(text)] = time()
            Print("added " .. text)
            RefreshUI()
        end
        input:SetText("")
        input:ClearFocus()
    end
    add:SetScript("OnClick", DoAdd)
    input:SetScript("OnEnterPressed", DoAdd)
    input:SetScript("OnEscapePressed", input.ClearFocus)

    ui.count = ui:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ui.count:SetPoint("TOPLEFT", 16, -142)

    local scroll = CreateFrame("ScrollFrame", nil, ui, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -158)
    scroll:SetPoint("BOTTOMRIGHT", -32, 12)
    ui.list = CreateFrame("Frame", nil, scroll)
    ui.list:SetSize(270, 1)
    scroll:SetScrollChild(ui.list)
    ui.rows = {}

    ui:Hide()
end

local function ToggleUI()
    if not ui then CreateUI() end
    ui:SetShown(not ui:IsShown())
end

-- Remember everyone currently in the group.
local function RecordGroup()
    local n = GetNumGroupMembers()
    if n == 0 then return end
    local prefix = IsInRaid() and "raid" or "party"
    local count = IsInRaid() and n or n - 1
    for i = 1, count do
        local key = FullName(UnitName(prefix .. i))
        if key and key ~= FullName(UnitName("player")) then
            db.known[key] = time()
        end
    end
    RefreshUI()
end

local REPLY = "No thanks, have a great day!"
local replied = {} -- who got the reply this session, so repeat invites don't get it again

local function OnInvite(name, guid)
    if db.accept and (IsFriend(name, guid) or IsGuildmate(name, guid)) then
        AcceptGroup()
        StaticPopup_Hide("PARTY_INVITE")
        Print("accepted invite from " .. name)
        return
    end
    if not db.enabled or IsTrusted(name, guid) then return end
    DeclineGroup()
    StaticPopup_Hide("PARTY_INVITE")
    Print("declined invite from " .. name)
    local key = FullName(name)
    if key and not replied[key] then
        replied[key] = true
        SendChatMessage(REPLY, "WHISPER", nil, name)
    end
end

local function OnDuel(name)
    if not db.duels then return end
    CancelDuel()
    StaticPopup_Hide("DUEL_REQUESTED")
    Print("declined duel from " .. tostring(name))
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= ADDON then return end
        NuisanceDB = NuisanceDB or {}
        db = NuisanceDB
        if db.enabled == nil then db.enabled = true end
        if db.duels == nil then db.duels = true end
        if db.accept == nil then db.accept = true end
        db.known = db.known or {}
        self:UnregisterEvent("ADDON_LOADED")
        self:RegisterEvent("PARTY_INVITE_REQUEST")
        self:RegisterEvent("DUEL_REQUESTED")
        self:RegisterEvent("GROUP_ROSTER_UPDATE")
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
    elseif event == "PARTY_INVITE_REQUEST" then
        local name, _, _, _, _, _, guid = ...
        OnInvite(name, guid)
    elseif event == "DUEL_REQUESTED" then
        OnDuel(...)
    else
        RecordGroup()
    end
end)

SLASH_NUISANCE1 = "/nuisance"
SLASH_NUISANCE2 = "/nu"
SlashCmdList.NUISANCE = function(msg)
    local cmd, arg = msg:match("^(%S*)%s*(.-)$")
    cmd = cmd:lower()
    if cmd == "" then
        ToggleUI()
    elseif cmd == "on" or cmd == "off" then
        db.enabled = (cmd == "on")
        Print(db.enabled and "enabled" or "disabled")
        RefreshUI()
    elseif cmd == "duels" then
        db.duels = not db.duels
        Print("duel decline " .. (db.duels and "enabled" or "disabled"))
        RefreshUI()
    elseif cmd == "accept" then
        db.accept = not db.accept
        Print("auto accept " .. (db.accept and "enabled" or "disabled"))
        RefreshUI()
    elseif cmd == "add" and arg ~= "" then
        db.known[FullName(arg)] = time()
        Print("added " .. arg)
        RefreshUI()
    elseif cmd == "remove" and arg ~= "" then
        db.known[FullName(arg)] = nil
        Print("removed " .. arg)
        RefreshUI()
    elseif cmd == "list" then
        local names = {}
        for k in pairs(db.known) do names[#names + 1] = k end
        table.sort(names)
        Print(#names .. " known players")
        for _, k in ipairs(names) do Print("  " .. k) end
    else
        Print((db.enabled and "enabled" or "disabled") .. ", duel decline " .. (db.duels and "on" or "off")
            .. ", auto accept " .. (db.accept and "on" or "off")
            .. ". /nu opens the window. Commands: on, off, duels, accept, add <name>, remove <name>, list")
    end
end
