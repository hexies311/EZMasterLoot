setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
settings.closeButton.scripts.OnClick()
EZMasterLootDB.confirmAwards = false

SlashCmdList.EZMASTERLOOT("test")
assert(visibleText("TEST MODE"), "test-mode warning missing")
assert(visibleText("Thunderfury"), "sample loot missing")
assert(not visibleButton("Track") and not visibleButton("Actions"), "obsolete item buttons remain")
local firstItem = lootRow("Thunderfury")
local secondItem = lootRow("Brutality Blade")
-- The selected item moves to the top, so rows must be looked up again after a click.
local function selectItem(name, button)
    local row = lootRow(name)
    row.scripts.OnClick(row, button or "LeftButton")
    firstItem, secondItem = lootRow("Thunderfury"), lootRow("Brutality Blade")
end
assert(firstItem.icon.width == 32 and firstItem.iconBorder.color[1] > firstItem.iconBorder.color[2]
    and firstItem.qualityEdge.color[3] > firstItem.qualityEdge.color[2]
    and secondItem.qualityEdge.color[3] > secondItem.qualityEdge.color[2],
    "item cards do not show icons and quality-colored accents")
assert(firstItem.text.fontObject == "GameFontHighlight", "loot item text is not visually prominent")
assert(firstItem.iconBorder.layer == "BORDER" and firstItem.icon.layer == "ARTWORK",
    "item quality border is not behind the icon")
local labels = {"Roll  MS / OS", "Bank", "Disenchant"}
local names = {"Thunderfury", "Brutality Blade", "Fiery Core"}
assert(#itemButtons(firstItem) == 0 and #itemButtons(secondItem) == 0
    and #itemButtons(lootRow("Fiery Core")) == 0 and firstItem.point[3] - secondItem.point[3] == 54,
    "unselected loot items showed action buttons or reserved space for them")
for _, name in ipairs(names) do
    selectItem(name)
    local item = lootRow(name)
    local buttons = itemButtons(item)
    assert(#buttons == #labels, "selected item is missing action buttons")
    for _, other in ipairs(names) do
        if other ~= name then
            local row = lootRow(other)
            assert(#itemButtons(row) == 0 and row.point[3] < item.point[3],
                "an unselected item showed action buttons or led the selected one")
        end
    end
    local spacing = buttons[2].point[4] - buttons[1].point[4]
    for i, button in ipairs(buttons) do
        assert(button.text.label == labels[i], "incorrect action label")
        assert(button.width == buttons[1].width and button.height == 24
            and spacing - button.width == 2, "action buttons are not consistently sized and spaced")
        assert(button.point[4] == 2 + (i - 1) * spacing, "action buttons are not evenly spaced")
        assert(button.border.color[4] == 0, "segment still has a button border")
    end
    assert(buttons[#buttons].point[4] + buttons[#buttons].width == item.width - 2,
        "action row does not fit the item width")
end
selectItem("Thunderfury")
local firstActions = itemButtons(firstItem)
assert(firstItem.point[3] - secondItem.point[3] == 112 and visibleText("NEXT ITEMS"),
    "selected item action row did not reserve the correct space")
firstActions[2].scripts.OnEnter(firstActions[2])
assert(GameTooltip.label:find("Award", 1, true) and GameTooltip.label:find("Unavailable", 1, true)
    and firstActions[2].alpha < 1, "unconfigured bank action does not explain why it is unavailable")
firstActions[2].scripts.OnLeave()
assert(#firstItem.clicks == 1 and firstItem.clicks[1] == "LeftButtonUp",
    "loot row still registers right-clicks")
selectItem("Thunderfury")
assert(firstItem.selection.shown and not firstItem.trackingLabel.shown,
    "left click did not select the item without a status label")
selectItem("Brutality Blade")
assert(secondItem.selection.shown and not firstItem.selection.shown
    and #itemButtons(firstItem) == 0 and #itemButtons(secondItem) == 3
    and secondItem.point[3] - firstItem.point[3] == 112,
    "selecting another item did not update the highlight")
selectItem("Thunderfury")
selectItem("Brutality Blade")
assert(secondItem.selection.shown and not firstItem.selection.shown,
    "item row did not select its own item")
selectItem("Thunderfury", "RightButton")
assert(not named.EZMasterLootContextMenu and secondItem.selection.shown and not firstItem.selection.shown,
    "right click opened a menu or changed the selected item")
selectItem("Thunderfury")
itemButtons(firstItem)[1].scripts.OnClick()
assert(visibleText("ACTIVE ROLL")
    and firstItem.point[3] - visibleText("ACTIVE ROLL").point[3] == 92,
    "active roll panel is missing or overlaps the selected action bar")
assert(rollRow("TestPlayerA").crown.shown and countdownBar() and countdownBar().width == 329,
    "roll panel did not mark the leader and show a full countdown")
assert(firstItem.selection.shown and not firstItem.trackingLabel.shown,
    "starting a roll did not select the item without a status label")
assert(#itemButtons(firstItem) == 3 and #itemButtons(secondItem) == 0,
    "tracking state showed action buttons for an unselected item")
assert(rollRow("TestPlayerA"), "ranked roll missing")
assert(rollRow("TestPlayerA").background.color[1] > rollRow("TestPlayerB").background.color[1],
    "leader is not highlighted")
assert(not rollRow("TestPlayerA").marker and not rollRow("TestPlayerB").marker
    and not rollRow("TestPlayerA").plusBadge and rollRow("TestPlayerA").plus.label == "+0",
    "roll rows have an unwanted leader marker or +1 backdrop")
do
    local oldName, oldClass, oldRaid, oldCount, oldColors = UnitName, UnitClass, IsInRaid, GetNumSubgroupMembers, RAID_CLASS_COLORS
    UnitName = function(unit) if unit == "player" then return "TestPlayerA" elseif unit == "party1" then return "TestPlayerB" end end
    UnitClass = function(unit) if unit == "player" then return "Mage", "MAGE" elseif unit == "party1" then return "Priest", "PRIEST" end end
    IsInRaid = function() return false end
    GetNumSubgroupMembers = function() return 1 end
    RAID_CLASS_COLORS = {MAGE = {r = 0.2, g = 0.7, b = 1}, PRIEST = {r = 1, g = 1, b = 1}}
    EML.Refresh()
    assert(rollRow("TestPlayerA").text.label == "|cff33b3ffTestPlayerA|r"
        and rollRow("TestPlayerB").text.label == "|cffffffffTestPlayerB|r"
        and rollRow("TestPlayerA").stripe.color[3] == 1
        and rollRow("TestPlayerA").text.textColor[1] == 1
        and rollRow("TestPlayerA").text.textColor[2] == 0.82,
        "roll entries did not color only the player name")
    window.plusTab.scripts.OnClick()
    assert(statusRow("TestPlayerA").text.textColor[1] == 0.2,
        "+1 status did not use the roster class color")
    window.lootTab.scripts.OnClick()
    settings.bankEdit:SetText("TestPlayerA")
    settings.deEdit:SetText("TestPlayerB")
    assert(settings.bankEdit.textColor[1] == 0.2 and settings.deEdit.textColor[2] == 1,
        "configured character fields did not use class colors")
    EZMasterLootDB.confirmAwards = true
    rollButton(rollRow("TestPlayerA"), "GIVE").scripts.OnClick()
    assert(window.awardConfirmation.recipient.label:find("|cff33b3ffTestPlayerA|r", 1, true),
        "award confirmation did not color the recipient")
    window.awardConfirmation.cancel.scripts.OnClick()
    EZMasterLootDB.confirmAwards = false
    UnitName = function() return "TestPlayerA" end
    EML.Refresh()
    assert(rollRow("TestPlayerA").text.label == "TestPlayerA",
        "ambiguous roster names received a class color")
    UnitName = function() return nil end
    GetNumSubgroupMembers = function() return 0 end
    EML.Refresh()
    assert(rollRow("TestPlayerA").text.label == "|cff33b3ffTestPlayerA|r",
        "known class was not retained when the player left the roster")
    settings.bankEdit:SetText("")
    settings.deEdit:SetText("")
    UnitName, UnitClass, IsInRaid, GetNumSubgroupMembers, RAID_CLASS_COLORS = oldName, oldClass, oldRaid, oldCount, oldColors
    EML.Refresh()
    assert(rollRow("TestPlayerA").text.label == "TestPlayerA",
        "missing roster classes did not restore the default color")
end

do
    local oldName, oldFullName, oldClass = UnitName, GetUnitName, UnitClass
    local oldRaid, oldCount, oldBuild, oldColors = IsInRaid, GetNumSubgroupMembers, GetBuildInfo, RAID_CLASS_COLORS
    UnitName = function(unit) if unit == "player" then return "Scout", "Stone" end end
    GetUnitName = function(unit) if unit == "player" then return "Scout Stone" end end
    UnitClass = function() return "Mage", "MAGE" end
    IsInRaid = function() return false end
    GetNumSubgroupMembers = function() return 0 end
    GetBuildInfo = function() return "1.6", "", "", 16001 end
    RAID_CLASS_COLORS = {MAGE = {r = 0.2, g = 0.7, b = 1}}
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Scout Stone rolls 20 (1-100)")
    assert(rollRow("Scout Stone") and rollRow("Scout Stone").text.label:find("|cff33b3ffScout Stone|r", 1, true),
        "a Forever roll entry did not match the roster's full character name")
    window.plusTab.scripts.OnClick()
    assert(statusRow("Scout Stone") and statusRow("Scout Stone").text.textColor[1] == 0.2,
        "a Forever +1 entry did not match the roster's full character name")
    window.lootTab.scripts.OnClick()
    rollRow("Scout Stone").deleteButton.scripts.OnClick()
    UnitName, GetUnitName, UnitClass = oldName, oldFullName, oldClass
    IsInRaid, GetNumSubgroupMembers, GetBuildInfo, RAID_CLASS_COLORS = oldRaid, oldCount, oldBuild, oldColors
    EML.Refresh()
end

selectItem("Brutality Blade")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerZ rolls 70 (1-100)")
assert(rollRow("TestPlayerZ") and rollRow("TestPlayerA")
    and firstItem.point[3] - visibleText("ACTIVE ROLL").point[3] == 62
    and #itemButtons(firstItem) == 0 and #itemButtons(secondItem) == 3,
    "switching selection interrupted the active roll or showed the wrong buttons")
rollRow("TestPlayerZ").deleteButton.scripts.OnClick()
selectItem("Thunderfury")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerE rolls 101 (1-100)")
assert(not rollRow("TestPlayerE"), "out-of-range roll was recorded")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerE rolls 96 (1-100)")
assert(rollRow("TestPlayerE").score.label == "96", "selected item did not receive a new player's roll")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "testplayere-Example rolls 40 (1-100)")
assert(rollRow("TestPlayerE").score.label == "96", "repeat roll replaced the first roll")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerC rolls 70 (1-100)")
assert(rollRow("TestPlayerC").score.label == "71", "sample player's first roll was replaced")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerB rolls 96 (1-100)")
assert(rollRow("TestPlayerB").score.label == "84", "repeat roll replaced the sample player's first roll")
assert(rollRow("TestPlayerA").background.color[1] == rollRow("TestPlayerE").background.color[1],
    "tied leaders should both be highlighted")
assert(visibleText("TIED LEAD (2)"), "an active tie was not identified")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerB rolls 95 (1-100)")
local removed = rollRow("TestPlayerD")
assert(removed.mouseEnabled == false and not removed.scripts.OnClick,
    "roll row still responds to clicks")
removed.deleteButton.scripts.OnClick()
assert(not rollRow("TestPlayerD") and #EZMasterLootDB.history == 0, "remove action awarded loot")
local removedDirectly = rollRow("TestPlayerC")
local removeButton = removedDirectly.deleteButton
local giveButton = rollButton(removedDirectly, "GIVE")
assert(#itemButtons(removedDirectly) == 1 and removeButton and giveButton, "roll action buttons are missing")
assert(removeButton.icon.texture == "Interface\\AddOns\\EZMasterLoot\\media\\trash.tga"
    and removeButton.width == 20 and removeButton.icon.width == 14
    and removeButton.point[1] == "RIGHT" and removeButton.point[3] == "RIGHT"
    and giveButton.point[4] <= removeButton.point[4] - removeButton.width,
    "trash button is not positioned to the right of GIVE")
assert(removedDirectly.text.point[2] + removedDirectly.text.width <= removedDirectly.score.point[2],
    "player name overlaps the roll score")
assert(giveButton.point[1] == "RIGHT" and giveButton.point[3] == "RIGHT"
    and removedDirectly.width + giveButton.point[4] - giveButton.width
    >= removedDirectly.score.point[2] + removedDirectly.score.width, "GIVE overlaps the score")
removeButton.scripts.OnEnter(removeButton)
assert(GameTooltip.label == "Remove roll for TestPlayerC", "remove tooltip is missing")
assert(removeButton.icon.vertexColor[1] == 1 and removeButton.icon.vertexColor[2] == 0.47,
    "remove icon did not highlight on hover")
removeButton.scripts.OnLeave(removeButton)
assert(not GameTooltip.shown and removeButton.icon.vertexColor[1] == 0.65,
    "remove icon did not return to its normal appearance")
removeButton.scripts.OnClick()
assert(not rollRow("TestPlayerC") and rollRow("TestPlayerA") and rollRow("TestPlayerB")
    and #EZMasterLootDB.history == 0, "trash removed the wrong roll or awarded loot")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerD rolls 99 (1-100)")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "testplayerc-Realm rolls 99 (1-100)")
assert(rollRow("TestPlayerD") and rollRow("TestPlayerD").score.label == "99"
    and rollRow("testplayerc") and rollRow("testplayerc").score.label == "99",
    "removing an entry did not allow a new roll")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerC rolls 10 (1-100)")
assert(rollRow("testplayerc").score.label == "99", "reroll replaced the new first roll")
local count = #frames
for i = 1, 10 do EML.Refresh() end
assert(#frames == count, "refresh allocated additional UI objects")

for _, frame in ipairs(frames) do
    assert(not (frame.kind == "Button" and isVisible(frame) and frame.icon
        and frame.icon.texture == "Interface\\Cursor\\LootAll"), "loot-bag button remains")
end
local selectedRoll = rollRow("TestPlayerB")
local awardButton = rollButton(selectedRoll, "GIVE")
assert(awardButton.icon.texture == "Interface\\AddOns\\EZMasterLoot\\media\\give.tga"
    and not awardButton.text, "GIVE is not the hand icon")
awardButton.scripts.OnEnter(awardButton)
assert(GameTooltip.label == "Award item to TestPlayerB", "award tooltip missing")
assert(awardButton.icon.vertexColor[3] == 1, "give icon did not highlight on hover")
awardButton.scripts.OnLeave(awardButton)
assert(awardButton.icon.vertexColor[3] == 0.43, "give icon did not return to gold")
awardButton.scripts.OnClick()
assert(#EZMasterLootDB.history == 1 and EZMasterLootDB.history[1].recipient == "TestPlayerB"
    and EZMasterLootDB.history[1].roll == 84, "direct GIVE awarded the wrong player or roll")
local awardedRollHistory = EZMasterLootDB.history[1].rollHistory
assert(awardedRollHistory and awardedRollHistory.kind == "MS/OS" and not awardedRollHistory.finished
    and not awardedRollHistory.trackingInterrupted and #awardedRollHistory.entries == 5
    and awardedRollHistory.entries[1].name == "testplayerc" and awardedRollHistory.entries[1].value == 99
    and awardedRollHistory.entries[5].name == "TestPlayerB" and awardedRollHistory.entries[5].plus == 0,
    "award did not preserve the ranked roll list and pre-award +1 values")
awardedRollHistory.trackingInterrupted = true
assert(next(EZMasterLootDB.plusPlayers) == nil, "simulated awards changed saved +1 records")
window.plusTab.scripts.OnClick()
assert(window.plusTab.indicator.shown and not window.lootTab.indicator.shown
    and not window.historyTab.indicator.shown, "+1 tab did not show the selected state")
assert(statusRow("TestPlayerB") and statusRow("TestPlayerB").plus.label == "+1",
    "simulated MS award did not update test-mode status")
assert(statusRow("TestPlayerA") and statusRow("TestPlayerA").plus.label == "+0",
    "test-mode participants were not listed")
rollButton(statusRow("TestPlayerB"), "+").scripts.OnClick()
assert(statusRow("TestPlayerB").plus.label == "+2" and next(EZMasterLootDB.plusPlayers) == nil,
    "manual test-mode +1 changed saved counters")
window.lootTab.scripts.OnClick()
assert(window.lootTab.indicator.shown and not window.plusTab.indicator.shown,
    "returning to loot did not update the selected state")

print("test_mode_rolls tests passed")
