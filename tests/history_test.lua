setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
settings.closeButton.scripts.OnClick()
EZMasterLootDB.confirmAwards = false

local firstItem = lootRow("Thunderfury")
local secondItem = lootRow("Brutality Blade")
EML.StartRoll(-1)
rollRow("TestPlayerC").deleteButton.scripts.OnClick()
rollRow("TestPlayerD").deleteButton.scripts.OnClick()
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerD rolls 99 (1-100)")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "testplayerc-Realm rolls 99 (1-100)")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerE rolls 96 (1-100)")
rollButton(rollRow("TestPlayerB"), "GIVE").scripts.OnClick()
local awardedRollHistory = EZMasterLootDB.history[1].rollHistory
awardedRollHistory.trackingInterrupted = true
window.plusTab.scripts.OnClick()
rollButton(statusRow("TestPlayerB"), "+").scripts.OnClick()
window.lootTab.scripts.OnClick()

local originalHistory = EZMasterLootDB.history
EZMasterLootDB.history = {}
assert(not lootRow("Thunderfury"), "an awarded sample item stayed in the test loot")
secondItem = lootRow("Brutality Blade")
secondItem.scripts.OnClick(secondItem, "LeftButton")
-- Selecting an item moves it to the top row.
secondItem = lootRow("Brutality Blade")
itemButtons(secondItem)[1].scripts.OnClick()
assert(secondItem.selection.shown and not secondItem.trackingLabel.shown
    and visibleText("Main spec") and visibleText("Off spec"), "ROLL did not start a combined roll for its item")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerE rolls 55 (1-100)")
assert(rollRow("TestPlayerE") and rollRow("TestPlayerE").score.label == "55",
    "character's first roll was not accepted for a different item")
itemButtons(secondItem)[2].scripts.OnClick()
assert(#EZMasterLootDB.history == 0, "BANK awarded without a configured character")
EZMasterLootDB.bankCharacter = "TestBank"
itemButtons(secondItem)[2].scripts.OnClick()
assert(#EZMasterLootDB.history == 1 and EZMasterLootDB.history[1].recipient == "TestBank"
    and EZMasterLootDB.history[1].method == "Bank"
    and EZMasterLootDB.history[1].item:find("Brutality Blade", 1, true), "BANK action used the wrong item")
assert(EZMasterLootDB.history[1].rollHistory and EZMasterLootDB.history[1].rollHistory.kind == "MS/OS"
    and #EZMasterLootDB.history[1].rollHistory.entries == 5,
    "BANK did not preserve the same item's active roll list")
EZMasterLootDB.disenchanterCharacter = "TestDisenchanter"
firstItem = lootRow("Fiery Core")
firstItem.scripts.OnClick(firstItem, "LeftButton")
firstItem = lootRow("Fiery Core")
itemButtons(firstItem)[3].scripts.OnClick()
assert(#EZMasterLootDB.history == 2 and EZMasterLootDB.history[1].recipient == "TestDisenchanter"
    and EZMasterLootDB.history[1].method == "Disenchant"
    and EZMasterLootDB.history[1].item:find("Fiery Core", 1, true), "DE action used the wrong item")
assert(not EZMasterLootDB.history[1].rollHistory, "DE saved a different item's roll list")
EZMasterLootDB.bankCharacter, EZMasterLootDB.disenchanterCharacter = "", ""
EZMasterLootDB.history = originalHistory
EML.Refresh()
named.EZMasterLootFrame.historyTab.scripts.OnClick()
assert(raidCard(nil).deleteButton.shown and not actionButton("CLEAR"),
    "Global did not offer its trash icon in place of CLEAR")
assert(window.historyTab.indicator.shown and not window.lootTab.indicator.shown
    and not window.plusTab.indicator.shown
    and window.historyTab.text.textColor[1] == 1 and window.lootTab.text.textColor[1] < 1,
    "history tab did not show the selected state")
assert(historyPlayerRow("TestPlayerB") and not lootRow("Thunderfury"), "history player did not start collapsed")
historyPlayerRow("TestPlayerB").scripts.OnClick(historyPlayerRow("TestPlayerB"), "LeftButton")
assert(lootRow("Thunderfury") and #historyDetails() == 0, "history player did not reveal their item")
lootRow("Thunderfury").scripts.OnClick(lootRow("Thunderfury"), "LeftButton")
assert(visibleText("TestPlayerB") and visibleText("84"), "history item did not reveal its award")
local sampleAward = historyDetails()[1]
assert(not sampleAward.disclosure and not sampleAward.scripts.OnClick and sampleAward.deleteButton
    and sampleAward.player.point[2] == 8
    and sampleAward.player.point[2] + sampleAward.player.width < sampleAward.method.point[2],
    "award row does not support icon deletion or hover details")
sampleAward.scripts.OnEnter(sampleAward)
local preview = window.historyRollTooltip
assert(preview.shown and not GameTooltip.shown and preview.owner == sampleAward
    and preview.interrupted.shown and preview.active.shown
    and preview.rows[1].rank.label == "1" and preview.rows[1].spec.label == "MS"
    and preview.rows[1].text.label:find("testplayerc", 1, true)
    and preview.rows[1].plus.label == "+0" and preview.rows[1].score.label == "99"
    and preview.rows[5].rank.label == "5" and preview.rows[5].text.label:find("TestPlayerB", 1, true)
    and not preview.rows[5].awardedLabel
    and preview.rows[5].background.color[1] > preview.rows[1].background.color[1]
    and preview.rows[5].plus.label == "+0" and preview.rows[5].score.label == "84",
    "hover did not show the interrupted saved roll list and awarded player")
sampleAward.scripts.OnLeave(sampleAward)
assert(not preview.shown, "roll history tooltip remained visible after leaving the award")
sampleAward.scripts.OnEnter(sampleAward)
sampleAward.deleteButton.scripts.OnEnter(sampleAward.deleteButton)
assert(not preview.shown and GameTooltip.label == "Delete this award only",
    "hovering the award trash icon did not replace the roll preview with its tooltip")
sampleAward.deleteButton.scripts.OnLeave(sampleAward.deleteButton)
assert(preview.width == preview.content.width + 12 and preview.scroll.width == preview.content.width
    and preview.rows[1].width == preview.content.width and preview.content.width < 298
    and preview.rows[1].text.point[2] == 28
    and preview.content.width >= 260
    and preview.content.width >= preview.interrupted:GetStringWidth()
    and preview.playerHeader.point[2] - preview.scroll.point[2] == preview.rows[1].text.point[2]
    and preview.plusHeader.point[2] - preview.scroll.point[2] == preview.rows[1].plus.point[2]
    and preview.rollHeader.point[2] - preview.scroll.point[2] == preview.rows[1].score.point[2]
    and preview.rows[1].text.point[2] + preview.rows[1].text.width < preview.rows[1].plus.point[2]
    and preview.rows[1].plus.point[2] + preview.rows[1].plus.width < preview.rows[1].score.point[2]
    and preview.rows[5].background.color[1] > preview.rows[1].background.color[1]
    and not preview.mouseEnabled and not preview.scroll.mouseEnabled and not preview.rows[1].mouseEnabled,
    "hover preview headers or roll styling are incorrect")
assert(awardedRollHistory.entries[5].plus == 0 and statusRow("TestPlayerB") == nil,
    "the saved +1 changed after the award or history showed status controls")

local historyBeforeViewTest = EZMasterLootDB.history
local historyLink = "|cffa335ee|Hitem:19019:0:0:0|h[History Sword]|h|r"
local historyLinkVariant = "|cffa335ee|Hitem:19019:1:0:0|h[History Sword]|h|r"
local otherLink = "|cff0070dd|Hitem:18832:0:0:0|h[History Blade]|h|r"
EZMasterLootDB.history = {
    {item = historyLink, recipient = "Alice", method = "MS", roll = 77, time = "first",
        rollHistory = {kind = "MS", finished = true, entries = {
            {name = "Alice", value = 77, plus = 0}, {name = "Bob", value = 55, plus = 1}
        }}},
    {item = historyLinkVariant, recipient = "Bob", method = "OS", roll = 12, time = "second"},
    {item = otherLink, recipient = "Alice", method = "Bank", time = "third"},
    {item = historyLink, recipient = "alice", method = "Disenchant", time = "fourth",
        rollHistory = {kind = "OS", finished = true, entries = {{name = "alice", value = 99, plus = 4}}}},
    {item = otherLink, recipient = "Alice-Realm", method = "MS", roll = 22, time = "fifth"},
}
EML.Refresh()
local historyName = "|cffa335ee|Hitem:19019:0:0:0|hHistory Sword|h|r"
local historyNameVariant = "|cffa335ee|Hitem:19019:1:0:0|hHistory Sword|h|r"
local recent = recentHistoryRows()
assert(#recent == 3 and recent[1].item.label == historyName and recent[1].player.label == "Alice"
    and recent[1].method.label == "MS"
    and recent[2].item.label == historyNameVariant and recent[2].method.label == "OS"
    and recent[2].player.label == "Bob" and recent[3].item.label == "|cff0070dd|Hitem:18832:0:0:0|hHistory Blade|h|r"
    and recent[3].method.label == "Bank",
    "recent loot did not show the latest three awards in order, including repeated items")
assert(recent[1].method.textColor[2] > recent[1].method.textColor[1]
    and recent[2].method.textColor[3] > recent[2].method.textColor[2]
    and recent[3].method.textColor[1] > recent[3].method.textColor[3],
    "recent method colors are not distinct")
assert(recent[1].height == recent[1].icon.height + 8 and recent[1].icon.width == 26
    and recent[1].item.point[2] == recent[1].icon and recent[1].player.point[2] == recent[1].icon
    and recent[1].point[3] - recent[2].point[3] == 38
    and recent[1].icon.point[2] + recent[1].icon.width + recent[1].item.point[4] + recent[1].item.width
        < recent[1].width - 80,
    "recent cards are not compact or their contents overlap")
assert(recent[1].iconBorder.layer == "BORDER" and recent[1].icon.layer == "ARTWORK",
    "recent item border is not behind its icon")
assert(recent[1].item.fontObject == "GameFontHighlightSmall"
    and visibleText("RECENT").label:find("|cff8c94a6", 1, true),
    "history item text and section heading lack visual hierarchy")
do
    local oldItemAPI = C_Item
    C_Item = {GetItemIconByID = function(id) if id == 19019 then return "sword-icon" end end}
    EML.Refresh()
    assert(recentHistoryRows()[1].icon.texture == "sword-icon"
        and recentHistoryRows()[3].icon.texture == "Interface\\Icons\\INV_Misc_QuestionMark",
        "recent loot did not display available icons or the missing-icon fallback")
    C_Item = oldItemAPI
    local oldItem = EZMasterLootDB.history[1].item
    EZMasterLootDB.history[1].item = "|cffa335ee[Brutality Blade]|r"
    EML.Refresh()
    assert(recentHistoryRows()[1].icon.texture == "Interface\\Icons\\INV_Sword_25",
        "a test-mode award did not show its sample icon")
    EZMasterLootDB.history[1].item = oldItem
    EML.Refresh()
end
assert(recent[1].parent == window.recentLootScroll.content
    and visibleText("RECENT").point[3] > window.recentLootScroll.point[3]
    and window.recentLootScroll.point[3] - window.recentLootScroll.height > visibleText("BY PLAYER").point[3]
    and visibleText("BY PLAYER").point[3] > historyPlayerRow("Alice").point[3]
    and not visibleText("UNFILTERED") and not visibleText("LAST 3 AWARDS"),
    "recent loot and players are not clearly separated or the caption is still visible")
do
    local recentScroll = window.recentLootScroll
    local input = settings.recentLimitEdit
    window.settingsButton.scripts.OnClick()
    local oldPrint, errors = print, {}
    print = function(message) errors[#errors + 1] = message end
    for _, invalid in ipairs({"", "0", "201", "1.5", "-1"}) do
        input:SetText(invalid)
        input.scripts.OnEnterPressed(input)
        assert(EZMasterLootDB.recentLootLimit == 3 and errors[#errors]:find("between 1 and 200", 1, true),
            "invalid recent loot limit was accepted or not reported")
    end
    input:SetText("201")
    input.scripts.OnEditFocusLost(input)
    assert(EZMasterLootDB.recentLootLimit == 3 and input:GetText() == "3",
        "invalid recent loot limit changed the saved value or stayed in the field")
    print = oldPrint
    input:SetText("5")
    input.scripts.OnEnterPressed(input)
    assert(EZMasterLootDB.recentLootLimit == 5 and #recentHistoryRows() == 5
        and recentScroll.mouseWheelEnabled and recentScroll.height == 110
        and recentScroll:GetVerticalScrollRange() == 76 and not visibleText("LAST 5 AWARDS"),
        "recent loot limit did not create an independently scrollable list")
    assert(not recentScroll.ScrollBar.ScrollUpButton.shown
        and not recentScroll.ScrollBar.ScrollDownButton.shown
        and recentScroll.ScrollBar.thumb.width == 5,
        "recent loot scrollbar did not use the minimal arrowless style")
    window.scroll.verticalScrollRange = 200
    window.scroll:SetVerticalScroll(30)
    recentScroll.scripts.OnMouseWheel(recentScroll, -1)
    assert(recentScroll:GetVerticalScroll() == 38 and window.scroll:GetVerticalScroll() == 30,
        "mouse wheel did not scroll the recent loot panel independently")
    recentScroll.scripts.OnMouseWheel(recentScroll, -1)
    recentScroll.scripts.OnMouseWheel(recentScroll, -1)
    assert(recentScroll:GetVerticalScroll() == 76 and window.scroll:GetVerticalScroll() == 68,
        "mouse wheel did not pass to the main list at the recent loot boundary")
    recentScroll.scripts.OnMouseWheel(recentScroll, 1)
    EML.Refresh()
    assert(recentScroll:GetVerticalScroll() == 38, "recent loot scroll position was lost on refresh")
    window.historySearch:SetText("not-a-match")
    assert(#recentHistoryRows() == 5 and visibleText("No matching items or players"),
        "player search filtered the recent loot panel")
    window.historySearch:SetText("")
    local fullHistory = EZMasterLootDB.history
    recentScroll:SetVerticalScroll(52)
    EZMasterLootDB.history = {}
    EML.Refresh()
    assert(recentScroll:GetVerticalScroll() == 0 and visibleText("No recent awards."),
        "clearing history did not reset the recent loot scroll position")
    EZMasterLootDB.history = fullHistory
    EML.Refresh()
    recentScroll:SetVerticalScroll(52)
    input:SetText("2")
    input.scripts.OnEnterPressed(input)
    assert(#recentHistoryRows() == 2 and recentScroll:GetVerticalScroll() == 0,
        "reducing the recent loot limit did not clamp its scroll position")
    input:SetText("200")
    input.scripts.OnEnterPressed(input)
    assert(EZMasterLootDB.recentLootLimit == 200 and #recentHistoryRows() == 5,
        "maximum recent loot limit or shorter histories were handled incorrectly")
    input:SetText("1")
    input.scripts.OnEnterPressed(input)
    assert(EZMasterLootDB.recentLootLimit == 1 and #recentHistoryRows() == 1,
        "minimum recent loot limit was not applied")
    input:SetText("4")
    input.scripts.OnEditFocusLost(input)
    assert(EZMasterLootDB.recentLootLimit == 4 and #recentHistoryRows() == 4,
        "leaving the field did not apply the recent loot limit")
    settings.recentPlus.scripts.OnClick()
    assert(EZMasterLootDB.recentLootLimit == 5 and input:GetText() == "5" and #recentHistoryRows() == 5,
        "the recent loot plus button did not apply")
    settings.recentMinus.scripts.OnClick()
    assert(EZMasterLootDB.recentLootLimit == 4 and #recentHistoryRows() == 4,
        "the recent loot minus button did not apply")
    settings.closeButton.scripts.OnClick()
    window.settingsButton.scripts.OnClick()
    assert(input:GetText() == "4", "reopening settings did not restore the recent loot limit")
    input:SetText("3")
    input.scripts.OnEnterPressed(input)
    window.scroll:SetVerticalScroll(0)
    window.scroll.verticalScrollRange = nil
    settings.closeButton.scripts.OnClick()
end
do
    local fullHistory = EZMasterLootDB.history
    EZMasterLootDB.history = {fullHistory[1], fullHistory[2]}
    EML.Refresh()
    assert(#recentHistoryRows() == 2 and recentHistoryRows()[2].item.label == historyNameVariant,
        "recent loot did not handle fewer than three awards")
    EZMasterLootDB.history = {fullHistory[1]}
    EML.Refresh()
    assert(#recentHistoryRows() == 1 and recentHistoryRows()[1].item.label == historyName,
        "recent loot did not handle a single award")
    EZMasterLootDB.history = {{item = historyLink, recipient = "Unknown"}}
    EML.Refresh()
    assert(recentHistoryRows()[1].method.label == "Unknown"
        and recentHistoryRows()[1].method.textColor[1] > recentHistoryRows()[1].method.textColor[3],
        "reused recent row did not reset for an unknown method")
    recentHistoryRows()[1].scripts.OnEnter(recentHistoryRows()[1])
    assert(GameTooltip.lastAddedLine == "Award: Unknown - Unknown - unknown time",
        "recent tooltip did not handle missing award details")
    recentHistoryRows()[1].scripts.OnLeave()
    EZMasterLootDB.history = {}
    EML.Refresh()
    local emptyRecent = visibleText("No recent awards.")
    local emptyHistory = visibleText("No loot history yet.")
    assert(#recentHistoryRows() == 0 and emptyRecent and emptyHistory
        and emptyRecent.label:find("Award loot to see it here.", 1, true)
        and emptyHistory.label:find("Award loot to build your history.", 1, true)
        and emptyRecent.fontObject == "GameFontHighlightSmall"
        and emptyHistory.label:find("|cff9ba1ad", 1, true)
        and emptyRecent:GetStringWidth() <= 365 and emptyHistory:GetStringWidth() <= 365,
        "empty history did not show muted, actionable guidance")
    EZMasterLootDB.history = fullHistory
    EML.Refresh()
    assert(recentHistoryRows()[1] == recent[1] and recentHistoryRows()[3] == recent[3],
        "recent loot did not reuse its rows after the history changed")
end
assert(historyPlayerRow("Alice") and historyPlayerRow("Bob") and historyPlayerRow("Alice-Realm")
    and historyPlayerRow("Alice").count.label == "3"
    and not lootRow("History Sword") and not lootRow("History Blade") and #historyDetails() == 0,
    "history did not group players or reset the previous selection")
assert(historyPlayerRow("Alice").height == 28 and historyPlayerRow("Alice").countBadge.height == 18
    and historyPlayerRow("Alice").point[3] - historyPlayerRow("Alice-Realm").point[3] == 32,
    "history player rows are not compact or evenly spaced")
historyPlayerRow("Alice").scripts.OnClick(historyPlayerRow("Alice"), "RightButton")
assert(not lootRow("History Sword") and not actionButton("DELETE"), "right-click changed a history player")
historyPlayerRow("Alice").scripts.OnClick(historyPlayerRow("Alice"), "LeftButton")
assert(lootRow("History Sword") and lootRow("History Blade")
    and lootRow("History Sword").trackingLabel.label == "2 AWARDS" and #historyDetails() == 0
    and historyPlayerRow("Alice").point[3] - lootRow("History Sword").point[3] == 32,
    "expanding a player did not show only their grouped items")
assert(lootRow("History Sword").disclosure.label == "+"
    and lootRow("History Blade").disclosure.label == "+"
    and lootRow("History Sword").disclosure.point[2] < lootRow("History Sword").icon.point[2]
    and lootRow("History Sword").text.point[2] == lootRow("History Sword").icon
    and lootRow("History Sword").text.point[3] == "RIGHT"
    and lootRow("History Sword").text.point[5] == 0
    and lootRow("History Sword").icon.point[2] + lootRow("History Sword").icon.width
        + lootRow("History Sword").text.point[4] + lootRow("History Sword").text.width
        < lootRow("History Sword").width + lootRow("History Sword").trackingLabel.point[2]
            - lootRow("History Sword").trackingLabel.width,
    "collapsed history items lack a disclosure or overlap their award count")
assert(lootRow("History Sword").text.fontObject == "GameFontHighlightSmall"
    and lootRow("History Sword").text.point[4] == 6,
    "history item text and icons are not styled or spaced consistently")
assert(lootRow("History Sword").height == lootRow("History Sword").icon.height + 2
    and lootRow("History Sword").icon.width == 20
    and lootRow("History Sword").icon.height == 20
    and lootRow("History Sword").icon.point[1] == "LEFT"
    and lootRow("History Sword").point[3] - lootRow("History Blade").point[3] == 26,
    "history item cards are not compact or the icon is not inline with the item name")
assert(lootRow("History Sword").iconBorder.layer == "BORDER"
    and lootRow("History Sword").icon.layer == "ARTWORK", "history item border is not behind the icon")
assert(lootRow("History Sword").point[2] > historyPlayerRow("Alice").point[2]
    and lootRow("History Sword").point[2] + lootRow("History Sword").width <= historyPlayerRow("Alice").width,
    "history items are not indented within the player row")
lootRow("History Sword").scripts.OnClick(lootRow("History Sword"), "LeftButton")
local details = historyDetails()
assert(lootRow("History Sword").disclosure.label == "-"
    and lootRow("History Blade").disclosure.label == "+"
    and not details[1].disclosure and not details[1].scripts.OnClick and details[1].deleteButton,
    "history disclosure indicators or non-expandable award rows are incorrect")
assert(#details == 2 and details[1].player.label == "Alice" and details[1].method.label == "MS"
    and details[1].roll.label == "Roll: 77"
    and details[2].player.label == "alice" and details[2].method.label == "Disenchant"
    and details[2].roll.label == "No roll",
    "expanded item did not show the player's award data in history order")
assert(details[1].method.textColor[2] > details[1].method.textColor[1]
    and details[2].method.textColor[3] > details[2].method.textColor[2],
    "history method colors are missing")
assert(details[1].height == 22 and details[1].point[3] - details[2].point[3] == 26
    and details[1].player.point[1] == "LEFT" and details[1].method.point[1] == "LEFT"
    and details[1].player.point[2] + details[1].player.width < details[1].method.point[2]
    and details[1].method.point[2] + details[1].method.width < details[1].roll.point[2]
    and details[1].roll.point[1] == "LEFT"
    and not details[1].time and not details[1].timeBadge and not details[1].item,
    "award rows are not compact or still show the time or item")
details[1].scripts.OnEnter(details[1])
assert(preview.shown and not GameTooltip.shown and preview.date.label == "Awarded: first"
    and preview.playerHeader.shown and preview.plusHeader.shown and preview.rollHeader.shown
    and preview.rows[1].text.label == "Alice" and preview.rows[1].plus.label == "+0"
    and preview.rows[1].score.label == "77" and not preview.rows[1].awardedLabel
    and preview.rows[2].text.label == "Bob" and preview.rows[2].plus.label == "+1"
    and preview.rows[2].score.label == "55"
    and preview.rows[1].background.color[1] > preview.rows[2].background.color[1],
    "first award tooltip omitted its date, roll order, or awarded player")
details[2].scripts.OnEnter(details[2])
assert(preview.date.label == "Awarded: fourth" and preview.rows[1].text.label == "alice"
    and preview.rows[1].plus.label == "+4" and preview.rows[1].score.label == "99"
    and not preview.rows[2].shown, "second award tooltip showed the wrong saved roll history")
details[1].scripts.OnLeave(details[1])
assert(preview.shown and preview.owner == details[2], "leaving an old award hid another award's preview")
details[2].scripts.OnLeave(details[2])
do
    local award = EZMasterLootDB.history[1]
    local savedRecipient, savedEntries = award.recipient, award.rollHistory.entries
    award.rollHistory.entries = {
        {name = "Alice-RealmA", value = 99, plus = 0},
        {name = "Alice-RealmB", value = 88, plus = 0},
    }
    award.recipient = "Alice-RealmB"
    details[1].scripts.OnEnter(details[1])
    assert(preview.rows[2].background.color[1] > preview.rows[1].background.color[1],
        "award highlight selected the wrong realm or the roll leader")
    award.recipient = "Alice"
    details[1].scripts.OnEnter(details[1])
    assert(preview.rows[1].background.color[1] == preview.rows[2].background.color[1],
        "ambiguous short recipient highlighted multiple players")
    award.recipient = "Alice-RealmC"
    award.rollHistory.entries = {award.rollHistory.entries[1]}
    details[1].scripts.OnEnter(details[1])
    assert(preview.rows[1].background.color[1] == 0.11,
        "different realm was incorrectly highlighted")
    award.recipient = "Alice-RealmA"
    award.rollHistory.entries[1].name = "Alice"
    details[1].scripts.OnEnter(details[1])
    assert(preview.rows[1].background.color[1] == 0.22,
        "unambiguous short roll name did not match the recipient")
    details[1].scripts.OnLeave(details[1])
    award.recipient, award.rollHistory.entries = savedRecipient, savedEntries
end
do
    local snapshot = EZMasterLootDB.history[1].rollHistory
    local savedEntries = snapshot.entries
    snapshot.entries = {}
    for i = 1, 40 do
        snapshot.entries[i] = {name = "Player" .. i, value = 101 - i, plus = 0}
    end
    EML.Refresh()
    details = historyDetails()
    details[1].scripts.OnEnter(details[1])
    assert(preview.rows[40].rank.label == "40" and preview.rows[40].text.label == "Player40"
        and preview.rows[40].plus.label == "+0"
        and preview.rows[40].score.label == "61" and preview.hint.shown
        and preview.content.width == 260 and preview.width == 272 and preview.rows[40].width == 260
        and preview.rows[1].background.color[1] == preview.rows[40].background.color[1]
        and preview.scroll.height == 277 and preview.scroll:GetVerticalScrollRange() == 840,
        "roll history tooltip omitted entries from a full raid")
    details[1].scripts.OnMouseWheel(details[1], -1)
    assert(preview.scroll:GetVerticalScroll() == 28, "mouse wheel did not scroll the roll preview")
    preview.scroll:SetVerticalScroll(840)
    window.scroll.verticalScrollRange = 200
    window.scroll:SetVerticalScroll(30)
    details[1].scripts.OnMouseWheel(details[1], -1)
    assert(preview.scroll:GetVerticalScroll() == 840 and window.scroll:GetVerticalScroll() == 56,
        "mouse wheel did not scroll the history list at the preview boundary")
    details[1].scripts.OnMouseWheel(details[1], 1)
    assert(preview.scroll:GetVerticalScroll() == 812, "roll preview could not scroll back up")
    local oldHeight = UIParent:GetHeight()
    UIParent:SetHeight(200 * preview:GetEffectiveScale() / UIParent:GetEffectiveScale())
    details[1].scripts.OnEnter(details[1])
    assert(preview.scroll.height == 109 and preview.height <= 200 and preview.hint.shown
        and preview.scroll:GetVerticalScroll() == 0,
        "roll preview did not fit a small screen or reset its scroll position")
    UIParent:SetHeight(oldHeight)
    details[1].scripts.OnLeave(details[1])
    snapshot.entries = savedEntries
    EML.Refresh()
    details = historyDetails()
    details[1].scripts.OnEnter(details[1])
    assert(preview.content.width == 260 and preview.rows[1].width == preview.content.width
        and preview.rows[1].background.color[1] > preview.rows[2].background.color[1],
        "roll preview did not restore the recipient highlight after a different preview")
    details[1].scripts.OnLeave(details[1])
end
assert(details[1].point[2] > lootRow("History Sword").point[2]
    and details[1].point[2] + details[1].width <= lootRow("History Sword").point[2] + lootRow("History Sword").width
    and details[1].point[3] <= lootRow("History Sword").point[3] - lootRow("History Sword").height
    and details[1].point[2] + details[1].player.point[2] > historyPlayerRow("Alice").text.point[2]
    and details[1].roll.point[2] + details[1].roll.width <= details[1].width,
    "history award details are not indented or overlap the item row")
assert(historyPlayerRow("Alice").selection.shown and lootRow("History Sword").selection.shown
    and historyPlayerRow("Alice").disclosure.label == "-" and historyPlayerRow("Bob").disclosure.label == "+"
    and not historyPlayerRow("Bob").selection.shown and not lootRow("History Blade").selection.shown,
    "history player and item selections were not highlighted")
for _, selectedRow in ipairs({historyPlayerRow("Alice"), lootRow("History Sword")}) do
    assert(selectedRow.selection.point[1] == firstItem.selection.point[1]
        and selectedRow.selection.height == firstItem.selection.height,
        "selected rows do not use the same accent placement")
    for channel = 1, 4 do
        assert(selectedRow.selection.color[channel] == firstItem.selection.color[channel]
            and selectedRow.background.color[channel] == historyPlayerRow("Alice").background.color[channel],
            "selected rows do not use the same colors")
    end
end
lootRow("History Sword").scripts.OnClick(lootRow("History Sword"), "LeftButton")
assert(#historyDetails() == 0 and not lootRow("History Sword").selection.shown,
    "clicking an expanded history item did not collapse it")
assert(lootRow("History Sword").disclosure.label == "+", "collapsed item disclosure did not update")
lootRow("History Blade").scripts.OnClick(lootRow("History Blade"), "LeftButton")
assert(#historyDetails() == 1 and historyDetails()[1].method.label == "Bank",
    "history selection opened the wrong item")
historyPlayerRow("Bob").scripts.OnClick(historyPlayerRow("Bob"), "LeftButton")
assert(not historyPlayerRow("Alice").selection.shown and historyPlayerRow("Bob").selection.shown
    and lootRow("History Sword") and not lootRow("History Blade") and #historyDetails() == 0,
    "selecting another player did not replace the expanded entries")
lootRow("History Sword").scripts.OnClick(lootRow("History Sword"), "LeftButton")
details = historyDetails()
assert(#details == 1 and details[1].player.label == "Bob" and details[1].method.label == "OS",
    "player expansion exposed another recipient's award")
function GameTooltip:SetHyperlink(link) self.link = link end
recentHistoryRows()[2].scripts.OnEnter(recentHistoryRows()[2])
assert(GameTooltip.link == historyLinkVariant and GameTooltip.lastAddedLine == "Award: Bob - OS 12 - second",
    "recent loot tooltip did not show the specific award")
recentHistoryRows()[2].scripts.OnLeave()
recentHistoryRows()[3].scripts.OnEnter(recentHistoryRows()[3])
assert(GameTooltip.lastAddedLine == "Award: Alice - Bank - third",
    "recent loot tooltip did not show the correct award without a roll")
recentHistoryRows()[3].scripts.OnLeave()
details[1].scripts.OnEnter(details[1])
assert(not GameTooltip.shown and preview.date.label == "Awarded: second"
    and preview.message.shown and preview.message.label == "No roll history was saved for this award."
    and preview.width >= preview.message:GetStringWidth() + 12
    and not preview.scroll.shown,
    "history award tooltip showed an item or omitted its award time or missing roll history")
details[1].scripts.OnLeave(details[1])
do
    local savedTime = EZMasterLootDB.history[2].time
    EZMasterLootDB.history[2].time = nil
    EML.Refresh()
    details = historyDetails()
    details[1].scripts.OnEnter(details[1])
    assert(preview.date.label == "Awarded: unknown time", "missing award time was not explained")
    details[1].scripts.OnLeave(details[1])
    EZMasterLootDB.history[2].time = savedTime
    EML.Refresh()
    EZMasterLootDB.history[2].rollHistory = {entries = false}
    EML.Refresh()
    details = historyDetails()
    details[1].scripts.OnEnter(details[1])
    assert(preview.message.shown and preview.message.label == "Saved roll history is invalid.",
        "invalid saved roll history was not explained")
    details[1].scripts.OnLeave(details[1])
    EZMasterLootDB.history[2].rollHistory = nil
    EML.Refresh()
end
historyPlayerRow("Bob").scripts.OnClick(historyPlayerRow("Bob"), "LeftButton")
assert(not lootRow("History Sword") and #historyDetails() == 0,
    "collapsing a player did not hide their items and details")

do
    local oldName, oldClass, oldRaid, oldCount, oldColors = UnitName, UnitClass, IsInRaid, GetNumSubgroupMembers, RAID_CLASS_COLORS
    local oldRealm = GetNormalizedRealmName
    UnitName = function(unit) if unit == "player" then return "Alice" elseif unit == "party1" then return "Bob" end end
    UnitClass = function(unit) if unit == "player" then return "Mage", "MAGE" elseif unit == "party1" then return "Warrior", "WARRIOR" end end
    IsInRaid = function() return false end
    GetNumSubgroupMembers = function() return 1 end
    RAID_CLASS_COLORS = {MAGE = {r = 0.2, g = 0.7, b = 1}, WARRIOR = {r = 0.78, g = 0.61, b = 0.43}}
    EML.Refresh()
    assert(historyPlayerRow("Alice").text.textColor[1] == 0.2
        and historyPlayerRow("Bob").text.textColor[1] == 0.78
        and historyPlayerRow("Alice-Realm").text.textColor[1] == 1,
        "history colors did not distinguish an unknown realm-qualified recipient")
    assert(recentHistoryRows()[1].player.textColor[1] == 0.2
        and recentHistoryRows()[2].player.textColor[1] == 0.78,
        "recent recipients did not use their class colors")
    recentHistoryRows()[1].scripts.OnEnter(recentHistoryRows()[1])
    assert(GameTooltip.lastAddedLine == "Award: |cff33b3ffAlice|r - MS 77 - first",
        "recent award tooltip did not preserve the recipient's class color")
    recentHistoryRows()[1].scripts.OnLeave()
    historyPlayerRow("Alice").scripts.OnClick(historyPlayerRow("Alice"), "LeftButton")
    lootRow("History Sword").scripts.OnClick(lootRow("History Sword"), "LeftButton")
    assert(historyDetails()[1].player.textColor[1] == 0.2 and historyDetails()[2].player.textColor[1] == 0.2,
        "history award details did not use the recipient class color")
    historyDetails()[1].scripts.OnEnter(historyDetails()[1])
    assert(preview.rows[1].text.label:find("|cff33b3ffAlice|r", 1, true)
        and preview.rows[2].text.label:find("|cffc79c6eBob|r", 1, true),
        "roll history tooltip did not use class-colored names")
    historyDetails()[1].scripts.OnLeave(historyDetails()[1])
    GetNormalizedRealmName = function() return "Realm" end
    EML.Refresh()
    assert(historyPlayerRow("Alice-Realm").text.textColor[1] == 0.2,
        "same-realm recipient did not match the roster when UnitName omitted the realm")
    GetNormalizedRealmName = oldRealm
    UnitName = function(unit) if unit == "player" then return "Alice", "Realm" elseif unit == "party1" then return "Bob" end end
    EML.Refresh()
    assert(historyPlayerRow("Alice-Realm").text.textColor[1] == 0.2,
        "realm-qualified recipient did not match the same roster member")
    UnitName = function() return nil end
    GetNumSubgroupMembers = function() return 0 end
    EML.Refresh()
    assert(historyPlayerRow("Alice").text.textColor[1] == 0.2
        and historyPlayerRow("Alice-Realm").text.textColor[1] == 0.2
        and historyDetails()[1].player.textColor[1] == 0.2,
        "history did not retain known classes after players left")
    historyPlayerRow("Alice").scripts.OnClick(historyPlayerRow("Alice"), "LeftButton")
    UnitName, UnitClass, IsInRaid, GetNumSubgroupMembers, RAID_CLASS_COLORS = oldName, oldClass, oldRaid, oldCount, oldColors
    EML.Refresh()
    assert(historyPlayerRow("Alice").text.textColor[1] == 1
        and historyPlayerRow("Alice").text.textColor[2] == 0.82,
        "history did not use the default color when class colors were unavailable")
end

do
    local oldHistory = EZMasterLootDB.history
    local oldName, oldFullName, oldClass = UnitName, GetUnitName, UnitClass
    local oldRaid, oldCount, oldSubgroup = IsInRaid, GetNumGroupMembers, GetNumSubgroupMembers
    local oldRoster, oldBuild, oldColors = GetRaidRosterInfo, GetBuildInfo, RAID_CLASS_COLORS
    EZMasterLootDB.history = {
        {item = historyLink, recipient = "Ada Stone"},
        {item = historyLink, recipient = "Ada Vale"},
        {item = historyLink, recipient = "Ada"},
        {item = historyLink, recipient = "Ada Nobody"},
        {item = historyLink, recipient = "Mira Cloud"},
    }
    local roster = {
        raid1 = {"Ada", "Stone", "MAGE"},
        raid2 = {"Ada", "Vale", "PRIEST"},
        raid3 = {"Mira", "Cloud", "WARRIOR"},
    }
    GetBuildInfo = function() return "1.6", "", "", 16001 end
    IsInRaid = function() return true end
    GetNumGroupMembers = function() return 3 end
    UnitName = function(unit) local p = roster[unit]; if p then return p[1], p[2] end end
    GetUnitName = function(unit) local p = roster[unit]; if p then return p[1] .. " " .. p[2] .. "-" end end
    UnitClass = function(unit) local p = roster[unit]; if p then return p[3], p[3] end end
    GetRaidRosterInfo = function(i)
        local p = roster["raid" .. i]
        if p then return p[1] .. " " .. p[2], nil, nil, nil, nil, p[3] end
    end
    RAID_CLASS_COLORS = {
        MAGE = {r = 0.2, g = 0.7, b = 1},
        PRIEST = {r = 1, g = 1, b = 1},
        WARRIOR = {r = 0.78, g = 0.61, b = 0.43},
    }
    EML.Refresh()
    assert(historyPlayerRow("Ada Stone").text.textColor[1] == 0.2
        and historyPlayerRow("Ada Vale").text.textColor[2] == 1
        and historyPlayerRow("Mira Cloud").text.textColor[1] == 0.78,
        "Forever full names from the roster did not receive class colors")
    assert(historyPlayerRow("Ada").text.textColor[2] == 0.82
        and historyPlayerRow("Ada Nobody").text.textColor[2] == 0.82,
        "ambiguous or different full names received another player's class")
    UnitClass = function(unit)
        local p = roster[unit]
        if p and unit ~= "raid2" then return p[3], p[3] end
    end
    GetRaidRosterInfo = function(i)
        local p = roster["raid" .. i]
        if p then return p[1] .. " " .. p[2] end
    end
    EZMasterLootDB.history[3].class = "MAGE"
    EML.Refresh()
    assert(historyPlayerRow("Ada").text.textColor[2] == 0.82,
        "a missing class hid an ambiguous first name")
    for _, entry in ipairs(EZMasterLootDB.history) do entry.class = nil end
    GetUnitName = nil
    GetRaidRosterInfo = function(i)
        local p = roster["raid" .. i]
        if p and i ~= 3 then return p[1] .. " " .. p[2], nil, nil, nil, nil, p[3] end
    end
    EML.Refresh()
    assert(historyPlayerRow("Ada Vale").text.textColor[2] == 1
        and historyPlayerRow("Mira Cloud").text.textColor[1] == 0.78,
        "raid roster class or split UnitName fallback failed")
    IsInRaid = function() return false end
    GetNumSubgroupMembers = nil
    GetNumGroupMembers = function() return 2 end
    roster = {player = {"Mira", "Cloud", "WARRIOR"}, party1 = {"Ada", "Stone", "MAGE"}}
    UnitClass = function(unit) local p = roster[unit]; if p then return p[3], p[3] end end
    for _, entry in ipairs(EZMasterLootDB.history) do entry.class = nil end
    EML.Refresh()
    assert(historyPlayerRow("Ada Stone").text.textColor[1] == 0.2
        and historyPlayerRow("Mira Cloud").text.textColor[1] == 0.78,
        "party members were not identified using the group-count fallback")
    EZMasterLootDB.history = oldHistory
    UnitName, GetUnitName, UnitClass = oldName, oldFullName, oldClass
    IsInRaid, GetNumGroupMembers, GetNumSubgroupMembers = oldRaid, oldCount, oldSubgroup
    GetRaidRosterInfo, GetBuildInfo, RAID_CLASS_COLORS = oldRoster, oldBuild, oldColors
    EML.Refresh()
end

do
    EZMasterLootDB.history[#EZMasterLootDB.history + 1] = {
        item = historyLink, recipient = "EmptyRoll", method = "Bank",
        rollHistory = {kind = "OS", finished = false, entries = {}}
    }
    EML.Refresh()
    historyPlayerRow("EmptyRoll").scripts.OnClick(historyPlayerRow("EmptyRoll"), "LeftButton")
    lootRow("History Sword").scripts.OnClick(lootRow("History Sword"), "LeftButton")
    historyDetails()[1].scripts.OnEnter(historyDetails()[1])
    assert(preview.message.label == "No rolls were recorded." and preview.message.shown
        and preview.active.shown and preview.active.label:find("Awarded while the roll was active.", 1, true),
        "empty roll history tooltip did not explain its status")
    historyDetails()[1].scripts.OnLeave(historyDetails()[1])
    table.remove(EZMasterLootDB.history)
    EML.Refresh()
end

EZMasterLootDB.history[#EZMasterLootDB.history + 1] = {
    item = historyLink, recipient = "BladeFan", method = "MS", roll = 42, time = "sixth"
}
EML.Refresh()
assert(not actionButton("ALL PLAYERS") and not window.historyDropdown, "history dropdown is still present")
local search = window.historySearch
assert(search.placeholder.label == "Search items or players" and search.placeholder.shown,
    "history search does not describe both supported search types")
search:SetFocus()
local focusCalls = search.focusCalls
window.scroll:SetVerticalScroll(100)
for character in ("bLaDe"):gmatch(".") do
    local previous = search.highlighted and "" or search:GetText()
    search.highlighted = false
    search:SetText(previous .. character)
end
assert(search:GetText() == "bLaDe" and search.focusCalls == focusCalls and window.scroll.scrollOffset == 0,
    "refreshing search reselected text or did not return to the top")
EML.Refresh()
assert(search:HasFocus() and search.focusCalls == focusCalls,
    "background refresh disturbed the search focus")
assert(visibleText("BY ITEM") and not visibleText("BY PLAYER")
    and not historyPlayerRow("Alice") and not historyPlayerRow("Alice-Realm")
    and not historyPlayerRow("BladeFan") and lootRow("History Blade")
    and not lootRow("History Sword") and lootRow("History Blade").trackingLabel.label == "2 AWARDS"
    and #historyDetails() == 2 and historyDetails()[1].player.label == "Alice"
    and historyDetails()[2].player.label == "Alice-Realm",
    "item search did not show all recipients directly or prioritized a matching player")
lootRow("History Blade").scripts.OnEnter(lootRow("History Blade"))
assert(GameTooltip.lastAddedLine == "Latest award: Bank - third",
    "matching item tooltip did not show its latest award date and method")
lootRow("History Blade").scripts.OnLeave()
lootRow("History Blade").scripts.OnClick(lootRow("History Blade"), "LeftButton")
EML.Refresh()
assert(#historyDetails() == 0 and lootRow("History Blade").disclosure.label == "+",
    "collapsed search item did not remain collapsed on refresh")
lootRow("History Blade").scripts.OnClick(lootRow("History Blade"), "LeftButton")
assert(#historyDetails() == 2, "search item did not reopen its recipients")
search:SetText("history")
assert(not historyPlayerRow("Alice") and lootRow("History Sword") and lootRow("History Blade")
    and #historyDetails() == 6 and lootRow("History Sword").trackingLabel.label == "4 AWARDS"
    and historyDetails()[2].player.label == "Bob" and historyDetails()[4].player.label == "BladeFan"
    and historyDetails()[6].player.label == "Alice-Realm",
    "multiple item matches did not show every award across recipients")
lootRow("History Blade").scripts.OnClick(lootRow("History Blade"), "LeftButton")
assert(#historyDetails() == 4 and lootRow("History Sword").disclosure.label == "-"
    and lootRow("History Blade").disclosure.label == "+",
    "collapsing one search item changed another item")
lootRow("History Blade").scripts.OnClick(lootRow("History Blade"), "LeftButton")
historyDetails()[1].scripts.OnEnter(historyDetails()[1])
assert(preview.shown and preview.rows[1].text.label:find("Alice", 1, true),
    "item search award did not show the saved roll history on hover")
historyDetails()[1].scripts.OnLeave(historyDetails()[1])
EZMasterLootDB.history[2].item = "|cffa335ee|Hitem:19019:1:0:0|h[Variant Sword]|h|r"
search:SetText("variant")
assert(lootRow("History Sword") and lootRow("History Sword").trackingLabel.label == "4 AWARDS"
    and #historyDetails() == 4 and historyDetails()[1].player.label == "Alice"
    and historyDetails()[2].player.label == "Bob",
    "an item-name variant did not include every award for the same item ID")
EZMasterLootDB.history[2].item = historyLinkVariant
search:SetText("BladeFan")
historyPlayerRow("BladeFan").scripts.OnClick(historyPlayerRow("BladeFan"), "LeftButton")
assert(lootRow("History Sword") and not lootRow("History Blade"),
    "matching player did not show their awards with nonmatching item names")
search:SetText("aLiCe")
assert(historyPlayerRow("Alice") and historyPlayerRow("Alice-Realm") and not historyPlayerRow("Bob")
    and historyPlayerRow("Alice").count.label == "3",
    "player search did not include all case-insensitive recipient awards")
historyPlayerRow("Alice").scripts.OnClick(historyPlayerRow("Alice"), "LeftButton")
assert(lootRow("History Sword") and lootRow("History Blade"),
    "player search did not retain all of the player's items")
lootRow("History Sword").scripts.OnClick(lootRow("History Sword"), "LeftButton")
assert(#historyDetails() == 2 and historyDetails()[2].player.label == "alice",
    "player search did not include case variants")
search:SetText("alice-r")
assert(historyPlayerRow("Alice-Realm") and not historyPlayerRow("Alice") and not historyPlayerRow("Bob"),
    "player search did not distinguish realm-qualified recipients")
search:SetText("%")
local noMatches = visibleText("No matching items or players")
assert(noMatches and noMatches.label:find("Try a different search.", 1, true)
    and noMatches.label:find("|cff9ba1ad", 1, true) and noMatches:GetStringWidth() <= 365
    and not historyPlayerRow("Alice-Realm"),
    "search did not treat pattern characters literally or show the empty state")
assert(#recentHistoryRows() == 3 and recentHistoryRows()[1].item.label == historyName
    and recentHistoryRows()[2].item.label == historyNameVariant
    and recentHistoryRows()[3].item.label == "|cff0070dd|Hitem:18832:0:0:0|hHistory Blade|h|r",
    "search incorrectly filtered recent awards")
search:SetText("")
assert(search.placeholder.shown and historyPlayerRow("Alice") and historyPlayerRow("Bob")
    and historyPlayerRow("Alice-Realm") and historyPlayerRow("BladeFan"),
    "clearing search did not restore all players")
local historyFrameCount = #frames
for i = 1, 5 do EML.Refresh() end
assert(#frames == historyFrameCount, "history refresh allocated additional UI objects")
do
    local originalHistory, originalPlus = EZMasterLootDB.history, EZMasterLootDB.plusPlayers
    local function resetHistory()
        EZMasterLootDB.history = {
            {item = historyLink, recipient = "Alice"},
            {item = historyLinkVariant, recipient = "alice"},
            {item = historyLink, recipient = "Bob"},
            {item = historyLink, recipient = "Alice-Realm"},
            {item = otherLink, recipient = "Alice"},
            {item = otherLink, recipient = "Bob"},
        }
        search:SetText("")
        EML.Refresh()
    end
    EZMasterLootDB.plusPlayers = {alice = {name = "Alice", count = 9}}
    resetHistory()
    local player = historyPlayerRow("Alice")
    assert(player.clicks[2] == nil and player.deleteButton.parent == player
        and player.deleteButton.icon.texture == "Interface\\AddOns\\EZMasterLoot\\media\\trash.tga"
        and player.deleteButton.width == 20 and player.deleteButton.icon.width == 14
        and player.text.point[2] + player.text.width < player.width + player.deleteButton.point[4] - player.deleteButton.width,
        "player trash icon or row layout is incorrect")
    local collapsed = historyPlayerRow("Bob")
    assert(not collapsed.deleteButton.shown, "a collapsed player showed a trash icon without hover")
    collapsed.scripts.OnEnter(collapsed)
    assert(collapsed.deleteButton.shown, "hovering a player did not reveal their trash icon")
    collapsed.scripts.OnLeave(collapsed)
    player.deleteButton.scripts.OnEnter(player.deleteButton)
    assert(GameTooltip.label == "Delete this player's loot history" and player.deleteButton.icon.vertexColor[1] == 1,
        "player trash icon did not show its tooltip or hover state")
    player.deleteButton.scripts.OnLeave(player.deleteButton)
    assert(not GameTooltip.shown and player.deleteButton.icon.vertexColor[1] == 0.65,
        "player trash icon did not restore its normal state")
    player.deleteButton.scripts.OnClick()
    assert(#EZMasterLootDB.history == 6 and visibleText("Delete 3 awards for this player?")
        and actionButton("DELETE") and actionButton("CANCEL"),
        "player trash icon did not request confirmation")
    actionButton("CANCEL").scripts.OnClick()
    assert(#EZMasterLootDB.history == 6 and not actionButton("DELETE"), "cancel deleted player history")
    player = historyPlayerRow("Alice")
    player.deleteButton.scripts.OnClick()
    actionButton("DELETE").scripts.OnClick()
    assert(#EZMasterLootDB.history == 3 and not historyPlayerRow("Alice")
        and historyPlayerRow("Alice-Realm") and historyPlayerRow("Bob")
        and #recentHistoryRows() == 3 and recentHistoryRows()[1].player.label == "Bob"
        and EZMasterLootDB.plusPlayers.alice.count == 9,
        "deleting a player removed other players or changed standings and recent loot")

    resetHistory()
    player = historyPlayerRow("Alice")
    player.scripts.OnClick(player, "LeftButton")
    local item = lootRow("History Sword")
    assert(item.clicks[2] == nil and item.deleteButton.parent == item
        and item.width + item.trackingLabel.point[2] < item.width + item.deleteButton.point[4] - item.deleteButton.width,
        "item trash icon or row layout is incorrect")
    item.scripts.OnClick(item, "RightButton")
    assert(not actionButton("DELETE"), "right-clicking an item still opened deletion")
    item.deleteButton.scripts.OnClick()
    assert(visibleText("Delete 2 awards for this player's item?"), "player item deletion scope is unclear")
    actionButton("DELETE").scripts.OnClick()
    assert(#EZMasterLootDB.history == 4 and historyPlayerRow("Alice").count.label == "1"
        and not lootRow("History Sword") and lootRow("History Blade")
        and EZMasterLootDB.history[1].recipient == "Bob" and EZMasterLootDB.history[2].recipient == "Alice-Realm",
        "item deletion removed another player's awards or failed to group matching item IDs")

    resetHistory()
    EZMasterLootDB.history[2].item = historyLink
    EZMasterLootDB.history[2].recipient = "Alice"
    local firstAward, secondAward = EZMasterLootDB.history[1], EZMasterLootDB.history[2]
    player = historyPlayerRow("Alice")
    if player.disclosure.label ~= "-" then player.scripts.OnClick(player, "LeftButton") end
    item = lootRow("History Sword")
    if item.disclosure.label ~= "-" then item.scripts.OnClick(item, "LeftButton") end
    local award = historyDetails()[2]
    assert(not award.scripts.OnClick and award.deleteButton.parent == award
        and award.roll.point[2] + award.roll.width < award.width + award.deleteButton.point[4] - award.deleteButton.width,
        "award trash icon or row layout is incorrect")
    award.deleteButton.scripts.OnClick()
    assert(#EZMasterLootDB.history == 6 and visibleText("Delete this award?")
        and actionButton("DELETE") and actionButton("CANCEL"),
        "award trash icon did not request confirmation")
    actionButton("CANCEL").scripts.OnClick()
    assert(#EZMasterLootDB.history == 6 and not actionButton("DELETE"), "cancel deleted an individual award")
    award = historyDetails()[2]
    award.deleteButton.scripts.OnClick()
    EML.Refresh()
    assert(visibleText("Delete this award?"), "refresh discarded individual award confirmation")
    actionButton("DELETE").scripts.OnClick()
    assert(#EZMasterLootDB.history == 5 and EZMasterLootDB.history[1] == firstAward
        and EZMasterLootDB.history[2] ~= secondAward and historyPlayerRow("Alice").count.label == "2"
        and lootRow("History Sword").trackingLabel.label == "1 AWARD"
        and #recentHistoryRows() == 3 and EZMasterLootDB.plusPlayers.alice.count == 9,
        "deleting an individual award changed another identical award or standings")

    resetHistory()
    search:SetText("History Sword")
    local searchAward = historyDetails()[3]
    assert(searchAward.player.label == "Bob", "item search award order was unexpected")
    searchAward.deleteButton.scripts.OnClick()
    assert(visibleText("Delete this award?"), "item search did not confirm individual award deletion")
    actionButton("DELETE").scripts.OnClick()
    assert(#EZMasterLootDB.history == 5 and not historyPlayerRow("Bob")
        and lootRow("History Sword").trackingLabel.label == "3 AWARDS"
        and EZMasterLootDB.history[1].recipient == "Alice" and EZMasterLootDB.history[2].recipient == "alice",
        "deleting an item search award removed other recipients' records")

    resetHistory()
    search:SetText("History Sword")
    searchAward = historyDetails()[1]
    searchAward.deleteButton.scripts.OnClick()
    local staleAwardConfirm = actionButton("DELETE").scripts.OnClick
    table.remove(EZMasterLootDB.history, 1)
    table.insert(EZMasterLootDB.history, 1, {item = historyLink, recipient = "Alice"})
    local priorPrint, staleMessages = print, {}
    print = function(message) staleMessages[#staleMessages + 1] = message end
    staleAwardConfirm()
    print = priorPrint
    assert(#EZMasterLootDB.history == 6 and not actionButton("DELETE")
        and staleMessages[#staleMessages]:find("History changed", 1, true),
        "a stale individual award confirmation deleted another record")

    resetHistory()
    player = historyPlayerRow("Alice")
    if player.disclosure.label ~= "-" then player.scripts.OnClick(player, "LeftButton") end
    search:SetText("History Sword")
    item = lootRow("History Sword")
    item.deleteButton.scripts.OnClick()
    assert(visibleText("Delete 4 awards for this item (all players)?"),
        "item search did not request confirmation for all players")
    local staleConfirm = actionButton("DELETE").scripts.OnClick
    EZMasterLootDB.history[#EZMasterLootDB.history + 1] = {item = historyLink, recipient = "NewPlayer"}
    local oldPrint, messages = print, {}
    print = function(message) messages[#messages + 1] = message end
    staleConfirm()
    print = oldPrint
    assert(#EZMasterLootDB.history == 7 and not actionButton("DELETE")
        and messages[#messages]:find("History changed", 1, true),
        "a stale confirmation deleted new history or failed to report the change")
    item = lootRow("History Sword")
    item.deleteButton.scripts.OnClick()
    local changedSearchConfirm = actionButton("DELETE").scripts.OnClick
    search:SetText("History Blade")
    print = function(message) messages[#messages + 1] = message end
    changedSearchConfirm()
    print = oldPrint
    assert(#EZMasterLootDB.history == 7 and not actionButton("DELETE"),
        "a stale confirmation survived a search change")
    search:SetText("History Sword")
    item = lootRow("History Sword")
    item.deleteButton.scripts.OnClick()
    assert(visibleText("Delete 5 awards for this item (all players)?"), "updated item count was not confirmed")
    actionButton("DELETE").scripts.OnClick()
    assert(#EZMasterLootDB.history == 2 and not lootRow("History Sword")
        and EZMasterLootDB.history[1].item == otherLink and EZMasterLootDB.history[2].item == otherLink
        and #recentHistoryRows() == 2 and EZMasterLootDB.plusPlayers.alice.count == 9,
        "deleting an item across players did not preserve unrelated awards and standings")
    EZMasterLootDB.history = {
        {item = "Legacy Item", recipient = "Alice"},
        {item = "Legacy Item", recipient = "Bob"},
        {item = "Other Legacy Item", recipient = "Alice"},
    }
    search:SetText("")
    player = historyPlayerRow("Alice")
    if player.disclosure.label ~= "-" then player.scripts.OnClick(player, "LeftButton") end
    item = lootRow("Legacy Item")
    item.deleteButton.scripts.OnClick()
    actionButton("DELETE").scripts.OnClick()
    assert(#EZMasterLootDB.history == 2 and EZMasterLootDB.history[1].recipient == "Bob"
        and EZMasterLootDB.history[2].item == "Other Legacy Item",
        "deleting a legacy item did not preserve other players and items")
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = originalHistory, originalPlus
    search:SetText("")
    EML.Refresh()
end
search:SetText("alice")
raidCard(nil).deleteButton.scripts.OnClick()
assert(#EZMasterLootDB.history > 0, "clearing history did not ask for confirmation")
actionButton("CONFIRM").scripts.OnClick()
assert(#EZMasterLootDB.history == 0 and visibleText("No loot history yet.")
    and #recentHistoryRows() == 0 and visibleText("No recent awards.")
    and search:GetText() == "" and search.placeholder.shown, "clearing history did not reset the view")
EZMasterLootDB.history = historyBeforeViewTest
window.lootTab.scripts.OnClick()
assert(not search.shown and not search:HasFocus(), "history search remained active after leaving history")
SlashCmdList.EZMASTERLOOT("history")
assert(historyPlayerRow("TestPlayerB") and window.historyTab.indicator.shown, "/ezml history did not open the history tab")

SlashCmdList.EZMASTERLOOT("live")
assert(#EZMasterLootDB.history == 1, "leaving test mode lost history")

print("history tests passed")
