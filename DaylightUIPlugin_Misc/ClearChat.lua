-- /cls: clears the chat tab you're looking at.
-- Daylight UI's chat keeps one list of lines and each tab shows the ones it
-- wants, so a tab is cleared by taking its lines out of that list (a line it
-- shares with another tab goes from there too). With Daylight's chat off, the
-- game's selected chat window is cleared instead.

local function daylightChat()
    -- Not promised by Daylight UI's API; if it moves we fall back to the game's chat.
    local m = DaylightUI:GetModule("Chat")
    local ns = m and m.enabled and type(m.ns) == "table" and m.ns
    local Box, Kinds = ns and ns.Box, ns and ns.Kinds
    if Box and Kinds and Box.On and Box.On() and Box.Log and Box.Tabs and Box.Picked and Box.Refill and Box.Panes then
        return Box, Kinds
    end
end

SLASH_MISCCLS1 = "/cls"
SlashCmdList.MISCCLS = function()
    local Box, Kinds = daylightChat()
    if not Box then
        local cf = SELECTED_CHAT_FRAME or DEFAULT_CHAT_FRAME
        if cf then cf:Clear() end
        return
    end
    local tab = Box.Tabs()[Box.Picked()]
    if not tab or tab.combat then return end   -- the combat log keeps its own lines
    local log = Box.Log()
    -- A line shows on a tab when it's for every tab, was asked from it, or is a kind it shows.
    local kept = 0
    for i = 1, #log do
        local e = log[i]
        if not (e[5] == "*" or e.here == tab or Kinds.Shows(tab, e[5])) then
            kept = kept + 1
            log[kept] = e
        end
    end
    for i = #log, kept + 1, -1 do log[i] = nil end
    for _, P in ipairs(Box.Panes()) do Box.Refill(P) end
end
