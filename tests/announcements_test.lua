setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

do
    local oldRaid, oldChat, oldInfo, oldPrint = IsInRaid, SendChatMessage, C_ChatInfo, print
    local raid, restricted, messages, output = false, false, {}, {}
    IsInRaid = function() return raid end
    SendChatMessage = function(message, channel) messages[#messages + 1] = {message, channel} end
    C_ChatInfo = {InChatMessagingLockdown = function() return restricted end}
    print = function(message) output[#output + 1] = message end
    local wasShown = window.shown
    window:Show()
    window.rulesTab.scripts.OnClick()
    local rules, discord = window.lootRulesEdit, window.discordLinkEdit
    local rulesButton, discordButton = window.lootRulesAnnounceButton, window.discordLinkAnnounceButton
    assert(window.rulesTab.indicator.shown and not window.lootTab.indicator.shown
        and isVisible(rules) and isVisible(discord) and isVisible(rulesButton) and isVisible(discordButton),
        "loot rules tab did not show both announcement fields")
    assert(rulesButton.parent == rules.parent and discordButton.parent == discord.parent,
        "announcement buttons are not on their field's card")
    rules:SetText("   ")
    rulesButton.scripts.OnClick()
    assert(#messages == 0 and output[#output]:find("Enter loot rules", 1, true),
        "empty loot rules were not rejected")
    rules:SetText("MS > OS")
    discord:SetText("https://discord.gg/example")
    assert(EZMasterLootDB.lootRules == "MS > OS" and EZMasterLootDB.discordLink == "https://discord.gg/example",
        "loot rules and Discord link did not save independently")
    rules:SetFocus()
    EML.Refresh()
    assert(rules:HasFocus() and rules:GetText() == "MS > OS", "refresh interrupted the rules editor")
    rulesButton.scripts.OnClick()
    assert(#messages == 0 and output[#output]:find("Join a raid", 1, true),
        "rules were sent outside a raid")
    raid = true
    rules:SetText(string.rep("x", 256))
    rulesButton.scripts.OnClick()
    assert(#messages == 0 and output[#output]:find("255 bytes", 1, true)
        and #EZMasterLootDB.lootRules == 256, "overlong rules were sent or lost")
    discord:SetText(string.rep(string.char(195, 169), 128))
    discordButton.scripts.OnClick()
    assert(#messages == 0 and output[#output]:find("255 bytes", 1, true),
        "Discord announcement did not enforce the byte limit")
    rules:SetText(string.rep("x", 255))
    rulesButton.scripts.OnClick()
    discord:SetText(" https://discord.gg/example ")
    discordButton.scripts.OnClick()
    assert(#messages == 2 and #messages[1][1] == 255 and messages[1][2] == "RAID"
        and messages[2][1] == "[EZ Loot] https://discord.gg/example" and messages[2][2] == "RAID",
        "announcements did not send one tagged message each, leaving a full-length one untagged")
    restricted = true
    discordButton.scripts.OnClick()
    assert(#messages == 2 and output[#output]:find("Chat is restricted", 1, true),
        "restricted chat did not report the failed announcement")
    restricted = false
    SendChatMessage = function() error("chat failure") end
    discordButton.scripts.OnClick()
    assert(#messages == 2 and output[#output]:find("Could not send chat message", 1, true),
        "chat send failure was not reported")
    SendChatMessage = function(message, channel) messages[#messages + 1] = {message, channel} end
    rules:SetText("line one\nline two")
    assert(rules:GetText() == "line one line two" and EZMasterLootDB.lootRules == "line one line two",
        "pasted line breaks were not flattened in the rules box")
    EZMasterLootDB.lootRules = "line one\nline two"
    window.lootTab.scripts.OnClick()
    window:Hide()
    named.EZMasterLootActiveRollBar.rulesButton.scripts.OnClick()
    assert(#messages == 2 and output[#output]:find("single line", 1, true),
        "multiline text was sent as a single chat message")
    window:Show()
    window.rulesTab.scripts.OnClick()
    SlashCmdList.EZMASTERLOOT("test")
    rules:SetText("MS > OS")
    rulesButton.scripts.OnClick()
    assert(#messages == 2 and output[#output]:find("no raid message sent", 1, true),
        "test mode sent a live loot rules announcement")
    SlashCmdList.EZMASTERLOOT("live")
    window.lootTab.scripts.OnClick()
    rulesButton.scripts.OnClick()
    assert(#messages == 2 and output[#output]:find("Open Loot Rules", 1, true),
        "a stale announcement button sent a message")
    local bar = named.EZMasterLootActiveRollBar
    window:Hide()
    bar.rulesButton.scripts.OnClick()
    bar.discordButton.scripts.OnClick()
    assert(#messages == 4 and messages[3][1] == "[EZ Loot] MS > OS" and messages[3][2] == "RAID"
        and messages[4][1] == "[EZ Loot] https://discord.gg/example" and messages[4][2] == "RAID",
        "bar shortcuts did not announce the saved fields with the window hidden")
    EZMasterLootDB.lootRules = string.rep("x", 256)
    bar.rulesButton.scripts.OnClick()
    assert(#messages == 4 and output[#output]:find("255 bytes", 1, true),
        "bar announcement bypassed validation")
    EZMasterLootDB.lootRules = "MS > OS"
    restricted = true
    bar.discordButton.scripts.OnClick()
    assert(#messages == 4 and output[#output]:find("Chat is restricted", 1, true),
        "bar announcement bypassed chat lockdown")
    restricted = false
    raid = false
    bar.rulesButton.scripts.OnClick()
    assert(#messages == 4 and output[#output]:find("Join a raid", 1, true),
        "bar announcement sent outside a raid")
    SlashCmdList.EZMASTERLOOT("test")
    window:Hide()
    bar.discordButton.scripts.OnClick()
    assert(#messages == 4 and output[#output]:find("no raid message sent", 1, true),
        "bar announcement sent a live message in test mode")
    SlashCmdList.EZMASTERLOOT("live")
    EZMasterLootDB.showActiveRollBar = false
    EML.UpdateActiveRollBar()
    bar.rulesButton.scripts.OnClick()
    assert(#messages == 4 and output[#output]:find("not visible", 1, true),
        "a hidden bar shortcut sent a message")
    EZMasterLootDB.showActiveRollBar = true
    EML.UpdateActiveRollBar()
    bar.openButton.scripts.OnClick()
    assert(window.shown, "bar shortcut did not open the main window")
    window.rulesTab.scripts.OnClick()
    assert(window.lootRulesEdit:GetText() == "MS > OS"
        and window.discordLinkEdit:GetText() == " https://discord.gg/example ",
        "switching tabs lost saved announcement text")
    window.lootTab.scripts.OnClick()
    if not wasShown then window:Hide() end
    IsInRaid, SendChatMessage, C_ChatInfo, print = oldRaid, oldChat, oldInfo, oldPrint
end

print("announcements tests passed")
