local DUI = DaylightUI
local Mail = DUI.Mail and DUI.Mail.Window
local Win = DUI.Win
if not (Mail and Win and Win.ShowTabs) then return end

local me = DUI.API.For("DaylightUIPlugin_Misc")
local ledgerOnly = false

local function setLedgerOnly(frame, on)
    ledgerOnly = on
    Win.ShowTabs(frame, function() return not on end)
    if frame.swap then frame.swap:SetShown(not on) end
    Win.SetIcon(frame, on and "Interface\\Icons\\INV_Misc_Coin_01" or Mail.ICON)
    if on then Win.SetTitle(frame, DUI.L["Ledger"]) end
end

-- Inbox updates can repaint the header even when looking at the ledger.
me.Wrap(Mail, "Header", function(original)
    if not ledgerOnly then return original() end
end)

-- A real mailbox can open while the ledger is already on screen.
me.Wrap(Mail, "Open", function(original)
    local frame = Mail.frame
    if not ledgerOnly then return original() end
    local wasOpen = Win.IsOpen(frame)
    setLedgerOnly(frame, false)
    Mail.Trial()
    original()
    if wasOpen then
        Mail.ShowTab("inbox")
        Win.KeysOn(frame, true)
    end
end)

me.AddDataText("goldLedger", {
    label = "Gold Ledger",
    events = { "PLAYER_MONEY" },
    text = function()
        local panel = DUI:GetModule("InfoPanel")
        local texts = panel and panel.ns and panel.ns.DataTexts
        local copper = GetMoney()
        if DUI.IsSecret(copper) then return end
        return nil, texts and texts.ShortMoney(copper) or DUI.MoneyString(copper)
    end,
    tooltip = function(tip)
        local copper = GetMoney()
        if not DUI.IsSecret(copper) then tip.Line("This character", DUI.MoneyString(copper)) end
        tip.Hint("Click to open the gold ledger")
    end,
    click = function(button)
        if button ~= "LeftButton" then return end
        local frame = Mail.frame
        if not (frame and DUI.mailOwnWindow) then
            DUI.Print("Enable Daylight UI's mailbox window to open the gold ledger.")
            return
        end
        local game = Mail.Game()
        if game and game:IsShown() then
            Mail.Open()
            Mail.ShowTab("ledger")
            return
        end
        if ledgerOnly and Win.IsOpen(frame) then
            Mail.Close()
            return
        end
        Mail.Open()
        setLedgerOnly(frame, true)
        Mail.ShowTab("ledger")
        Win.KeysOn(frame, false)
    end,
})
