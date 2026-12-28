setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
settings.closeButton.scripts.OnClick()
EZMasterLootDB.confirmAwards = false

EML.StartRoll(-1, "MS")
rollButton(rollRow("TestPlayerB"), "GIVE").scripts.OnClick()
window.historyTab.scripts.OnClick()
historyPlayerRow("TestPlayerB").scripts.OnClick(historyPlayerRow("TestPlayerB"), "LeftButton")
lootRow("Thunderfury").scripts.OnClick(lootRow("Thunderfury"), "LeftButton")
historyDetails()[1].scripts.OnEnter(historyDetails()[1])
local preview = window.historyRollTooltip
historyDetails()[1].scripts.OnLeave(historyDetails()[1])
SlashCmdList.EZMASTERLOOT("live")
setupLiveLoot()

SlashCmdList.EZMASTERLOOT("test")
named.EZMasterLootFrame.lootTab.scripts.OnClick()
local sampleItem = lootRow("Thunderfury")
function IsShiftKeyDown() return true end
local oldPrint, messages = print, {}
print = function(message) messages[#messages + 1] = message end
sampleItem.scripts.OnClick(sampleItem, "LeftButton")
assert(not sampleItem.selection.shown and messages[#messages]:find("No item link", 1, true),
    "shift-click treated a sample item as a real link")
print = oldPrint
SlashCmdList.EZMASTERLOOT("live")
named.EZMasterLootFrame.lootTab.scripts.OnClick()
local liveItem = lootRow("Live Item")
assert(liveItem.qualityEdge.color[3] == 0.9 and liveItem.qualityEdge.color[1] == 0.2,
    "available item quality was ignored when the item link was missing")
do
    local oldPrint, oldUnitLevel = print, UnitLevel
    print = function() end
    UnitLevel = function() return 60 end
    SlashCmdList.EZMASTERLOOT("debug")
    SlashCmdList.EZMASTERLOOT("lootdebug")
    assert(liveAwards == 0, "a diagnostics command attempted to award real loot")
    print, UnitLevel = oldPrint, oldUnitLevel
end
liveQuality, ITEM_QUALITY_COLORS = nil, oldQualityColors
liveItemLink = "|cffa335ee|Hitem:19019:0:0:0|h[Live Item]|h|r"
local shiftDown, chatOpen, insertedLink = true, true, nil
function IsShiftKeyDown() return shiftDown end
function ChatEdit_InsertLink(link)
    if not chatOpen then return false end
    insertedLink = link
    return true
end
liveItem.scripts.OnClick(liveItem, "LeftButton")
assert(insertedLink == liveItemLink and not liveItem.selection.shown and #itemButtons(liveItem) == 0,
    "shift-click did not link the item without selecting it")
liveItem.scripts.OnClick(liveItem, "RightButton")
assert(not named.EZMasterLootContextMenu and not liveItem.selection.shown,
    "shift-right-click opened a menu or selected the item")
messages = {}
print = function(message) messages[#messages + 1] = message end
insertedLink, chatOpen = nil, false
liveItem.scripts.OnClick(liveItem, "LeftButton")
assert(not insertedLink and not liveItem.selection.shown and messages[#messages]:find("Open a chat input", 1, true),
    "shift-click without open chat did not report the problem")
liveItemLink = nil
liveItem.scripts.OnClick(liveItem, "LeftButton")
assert(not liveItem.selection.shown and messages[#messages]:find("No item link", 1, true),
    "shift-click with no item link did not report the problem")
liveItemLink = "|cffa335ee|Hitem:19019:0:0:0|h[Live Item]|h|r"
local insertLink = ChatEdit_InsertLink
ChatEdit_InsertLink = nil
liveItem.scripts.OnClick(liveItem, "LeftButton")
assert(not liveItem.selection.shown and messages[#messages]:find("Chat linking is unavailable", 1, true),
    "shift-click with no chat API did not report the problem")
ChatEdit_InsertLink, print, shiftDown = insertLink, oldPrint, false
EML.StartRoll(1, "MS")
assert(visibleText("Waiting for rolls"), "empty roll state missing")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 80 (1-100)")
assert(rollRow("LivePlayer"), "live roll was not tracked after leaving test mode")
local liveRow = rollRow("LivePlayer")
local resetLabel = visibleText("RESET")
assert(resetLabel and resetLabel.label == "RESET", "reset button is missing")
local resetButton = resetLabel.parent
liveRow.deleteButton.scripts.OnEnter(liveRow.deleteButton)
local removeColor = liveRow.deleteButton.icon.vertexColor
for channel = 1, 3 do
    assert(resetLabel.textColor[channel] == removeColor[channel]
        and resetButton.background.color[channel] > 0, "reset button is not styled like a destructive action")
end
liveRow.deleteButton.scripts.OnLeave(liveRow.deleteButton)
resetButton.scripts.OnEnter(resetButton)
assert(GameTooltip.label == "End this roll and clear its entries", "reset tooltip is missing")
resetButton.scripts.OnClick()
assert(not visibleText("ACTIVE ROLL") and not rollRow("LivePlayer")
    and liveItem.selection.shown and not liveItem.trackingLabel.shown,
    "reset did not end the roll and keep the item selected")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 80 (1-100)")
assert(not rollRow("LivePlayer"), "reset roll continued tracking new entries")
EML.StartRoll(1, "MS")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 65 (1-100)")
liveRow = rollRow("LivePlayer")
assert(liveRow and liveRow.score.label == "65", "a new first roll was not accepted after reset")
local staleDirectAward = rollButton(liveRow, "GIVE").scripts.OnClick
local staleDirectRemove = liveRow.deleteButton.scripts.OnClick
actionButton("RESET").scripts.OnClick()
EML.StartRoll(1, "OS")
staleDirectAward()
assert(#EZMasterLootDB.history == 1 and liveAwards == 0, "stale roll button awarded loot")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 92 (1-100)")
staleDirectRemove()
assert(rollRow("LivePlayer") and rollRow("LivePlayer").score.label == "92",
    "new roll was not accepted or a stale action removed it")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(not lootRow("Live Item").selection.shown and #itemButtons(lootRow("Live Item")) == 0,
    "cleared loot remained selected or showed action buttons")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
local oldUnitIsUnit = UnitIsUnit
UnitIsUnit = function() return false end
C_PartyInfo = {GetLootMethod = function() return 2, 0, 1 end}
eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
assert(window.shown and lootRow("Live Item") and not lootRow("Live Item").selection.shown,
    "raid master looter did not see live loot or selection leaked to a new loot window")
UnitIsUnit = oldUnitIsUnit
C_PartyInfo = {GetLootMethod = function() return "master", 0 end}

local candidateName = "LivePlayer"
function GetMasterLootCandidate(slot, index)
    if slot == 1 and index == 1 then return candidateName end
end
local function roll(name, value)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", name .. " rolls " .. value .. " (1-100)")
end
local function startAndGive(name, value, kind)
    EML.StartRoll(1, kind)
    roll(name, value)
    candidateName = name
    rollButton(rollRow(name), "GIVE").scripts.OnClick()
end
startAndGive("LivePlayer", 100, "MS")
assert(EZMasterLootDB.plusPlayers.liveplayer.count == 0, "MS award counted before confirmation")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
settings.plusEnabledButton.scripts.OnClick()
assert(EZMasterLootDB.plusEnabled and settings.plusEnabledButton.text.label == "ON",
    "+1 setting changed while an MS award was awaiting confirmation")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 2)
assert(EZMasterLootDB.plusPlayers.liveplayer.count == 0, "unrelated loot slot confirmed an award")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(EZMasterLootDB.plusPlayers.liveplayer.count == 1, "MS award was not counted exactly once")
startAndGive("LivePlayer", 90, "MS")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
startAndGive("Challenger", 70, "MS")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(EZMasterLootDB.plusPlayers.liveplayer.count == 2 and EZMasterLootDB.plusPlayers.challenger.count == 1,
    "multiple MS awards did not accumulate separately")

EML.StartRoll(1, "MS")
roll("LivePlayer", 100)
roll("Fresh", 1)
assert(rollRow("Fresh").text.label:find("^1%.") and rollRow("LivePlayer").text.label:find("^2%."),
    "MS rolls did not prioritize the lower +1")

startAndGive("PendingPlayer", 40, "MS")
startAndGive("SecondPlayer", 50, "MS")
assert(EZMasterLootDB.plusPlayers.secondplayer.count == 0, "a second award replaced a pending award")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(EZMasterLootDB.plusPlayers.pendingplayer.count == 1 and EZMasterLootDB.plusPlayers.secondplayer.count == 0,
    "pending award was credited to the wrong player")
startAndGive("TimeoutPlayer", 50, "MS")
clock = 11
eventFrame.scripts.OnUpdate(eventFrame)
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(EZMasterLootDB.plusPlayers.timeoutplayer.count == 0, "timed-out award added +1")
SlashCmdList.EZMASTERLOOT("clear")
do
    local oldSecret, restricted = issecretvalue, {}
    issecretvalue = function(value) return value == restricted end
    startAndGive("RestrictedPlayer", 40, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", restricted)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(EZMasterLootDB.plusPlayers.restrictedplayer.count == 0,
        "a restricted slot incorrectly confirmed a pending award")
    SlashCmdList.EZMASTERLOOT("clear")
    issecretvalue = oldSecret
end

local giveMasterLoot = GiveMasterLoot
GiveMasterLoot = function() error("blocked") end
local historyBeforeFailedAward = #EZMasterLootDB.history
startAndGive("ErrorPlayer", 50, "MS")
assert(rollRow("ErrorPlayer"), "a failed award discarded the roll")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(EZMasterLootDB.plusPlayers.errorplayer.count == 0 and #EZMasterLootDB.history == historyBeforeFailedAward,
    "failed award added +1 or saved a roll history")
GiveMasterLoot = giveMasterLoot
startAndGive("Unconfirmed", 50, "MS")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(EZMasterLootDB.plusPlayers.unconfirmed.count == 0, "unconfirmed award added +1")
SlashCmdList.EZMASTERLOOT("clear")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
GiveMasterLoot = function()
    liveAwards = liveAwards + 1
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
end
startAndGive("SyncPlayer", 40, "MS")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(EZMasterLootDB.plusPlayers.syncplayer.count == 1, "synchronous slot clear was missed or counted twice")
assert(EZMasterLootDB.history[1].recipient == "SyncPlayer"
    and EZMasterLootDB.history[1].rollHistory.entries[1].name == "SyncPlayer"
    and EZMasterLootDB.history[1].rollHistory.entries[1].plus == 0,
    "synchronous slot clear changed the saved roll list or pre-award +1")
GiveMasterLoot = giveMasterLoot

do
    local originalHistory = EZMasterLootDB.history
    local originalChat, messages = SendChatMessage, {}
    SendChatMessage = function(message) messages[#messages + 1] = message end
    EZMasterLootDB.history = {}
    window.plusTab.scripts.OnClick()
    local stalePlusAction = rollButton(statusRow("LivePlayer"), "+").scripts.OnClick
    local staleClear = actionButton("CLEAR ALL").scripts.OnClick
    settings.plusEnabledButton.scripts.OnClick()
    assert(not EZMasterLootDB.plusEnabled and not visibleText("MS>OS+1 DISABLED")
        and visibleText("Enable MS>OS+1 in Settings to use saved records.")
        and not statusRow("LivePlayer"), "disabling +1 did not hide its controls")
    stalePlusAction()
    staleClear()
    staleClear()
    assert(EZMasterLootDB.plusPlayers.liveplayer.count == 2, "stale +1 control modified a disabled record")

    window.lootTab.scripts.OnClick()
    local oldName, oldClass, oldColors = UnitName, UnitClass, RAID_CLASS_COLORS
    local oldRaid, oldCount, oldSavedClass = IsInRaid, GetNumSubgroupMembers, EZMasterLootDB.plusPlayers.liveplayer.class
    EZMasterLootDB.plusPlayers.liveplayer.class = nil
    UnitName = function(unit) if unit == "player" then return "LivePlayer" end end
    UnitClass = function() return "Mage", "MAGE" end
    IsInRaid = function() return false end
    GetNumSubgroupMembers = function() return 0 end
    RAID_CLASS_COLORS = {MAGE = {r = 0.2, g = 0.7, b = 1}}
    EML.StartRoll(1, "OS")
    assert(messages[1]:find("highest roll wins", 1, true),
        "disabled +1 roll did not announce its ranking rule")
    roll("DisabledOS", 55)
    roll("LivePlayer", 56)
    assert(not EZMasterLootDB.plusPlayers.disabledos and not rollRow("DisabledOS").plus.shown,
        "disabled OS roll created or displayed a +1 record")
    assert(EZMasterLootDB.plusPlayers.liveplayer.class == nil
        and rollRow("LivePlayer").text.label:find("|cff33b3ffLivePlayer|r", 1, true),
        "disabled +1 changed saved records or lost roster class colors")
    actionButton("RESET").scripts.OnClick()
    UnitName, UnitClass, RAID_CLASS_COLORS = oldName, oldClass, oldColors
    IsInRaid, GetNumSubgroupMembers = oldRaid, oldCount
    EZMasterLootDB.plusPlayers.liveplayer.class = oldSavedClass

    EML.StartRoll(1, "MS")
    roll("LivePlayer", 100)
    roll("Challenger", 99)
    roll("DisabledNew", 100)
    assert(rollRow("LivePlayer").text.label:find("^2%.") and rollRow("DisabledNew").text.label:find("^1%.")
        and visibleText("TIED LEAD (2)") and not rollRow("LivePlayer").plus.shown
        and rollRow("LivePlayer").text.width == 175
        and not EZMasterLootDB.plusPlayers.disablednew,
        "disabled MS roll did not rank and tie solely by roll value")
    settings.plusEnabledButton.scripts.OnClick()
    assert(not EZMasterLootDB.plusEnabled, "+1 setting changed during an active roll")
    clock = clock + EZMasterLootDB.rollSeconds
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(visibleText("TIE (2)") and messages[#messages]:find("tied with a roll of 100", 1, true),
        "disabled MS roll did not finish and announce a tie")
    settings.plusEnabledButton.scripts.OnClick()
    assert(not EZMasterLootDB.plusEnabled, "+1 setting changed before a completed roll was awarded")

    candidateName = "LivePlayer"
    rollButton(rollRow("LivePlayer"), "GIVE").scripts.OnClick()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(EZMasterLootDB.plusPlayers.liveplayer.count == 2 and not EZMasterLootDB.plusPlayers.disablednew
        and EZMasterLootDB.history[1].rollHistory.plusEnabled == false
        and EZMasterLootDB.history[1].rollHistory.entries[1].plus == nil,
        "disabled MS award changed +1 records or saved +1 values")
    window.historyTab.scripts.OnClick()
    historyPlayerRow("LivePlayer").scripts.OnClick(historyPlayerRow("LivePlayer"), "LeftButton")
    lootRow("Live Item").scripts.OnClick(lootRow("Live Item"), "LeftButton")
    historyDetails()[1].scripts.OnEnter(historyDetails()[1])
    assert(not preview.plusHeader.shown and not preview.rows[1].plus.shown
        and preview.rows[1].text.label == "1. DisabledNew" and preview.rows[1].score.label == "100"
        and preview.rows[2].text.label == "2. LivePlayer" and preview.rows[2].score.label == "100"
        and preview.rows[2].background.color[1] > preview.rows[1].background.color[1]
        and preview.rows[1].text.point[2] + preview.rows[1].text.width < preview.rows[1].score.point[2],
        "disabled +1 tooltip did not show the saved ordering and roll values without +1")
    historyDetails()[1].scripts.OnLeave(historyDetails()[1])

    EZMasterLootDB.history[#EZMasterLootDB.history + 1] = {
        item = liveItemLink, recipient = "Legacy", method = "MS",
        rollHistory = {kind = "MS", finished = true, entries = {{name = "Legacy", value = 77, plus = 2}}}
    }
    EML.Refresh()
    historyPlayerRow("Legacy").scripts.OnClick(historyPlayerRow("Legacy"), "LeftButton")
    lootRow("Live Item").scripts.OnClick(lootRow("Live Item"), "LeftButton")
    historyDetails()[1].scripts.OnEnter(historyDetails()[1])
    assert(preview.plusHeader.shown and preview.rows[1].plus.shown
        and preview.rows[1].text.label == "1. Legacy" and preview.rows[1].plus.label == "+2"
        and preview.rows[1].score.label == "77",
        "legacy roll history tooltip lost its saved +1 values")
    historyDetails()[1].scripts.OnLeave(historyDetails()[1])
    EZMasterLootDB.history = originalHistory
    SendChatMessage = originalChat
    settings.plusEnabledButton.scripts.OnClick()
    window.plusTab.scripts.OnClick()
    assert(EZMasterLootDB.plusEnabled and statusRow("LivePlayer").plus.label == "+2"
        and statusRow("Challenger").plus.label == "+1", "re-enabling +1 did not restore saved records")
    window.lootTab.scripts.OnClick()
end

EML.StartRoll(1, "OS")
roll("LivePlayer", 100)
roll("Challenger", 1)
roll("Fresh", 100)
roll("Equal", 1)
assert(rollRow("Fresh").text.label:find("^1%.") and rollRow("LivePlayer").text.label:find("^2%.")
    and rollRow("Challenger").text.label:find("^3%.") and rollRow("Equal").text.label:find("^4%."),
    "OS rolls were not ranked by roll value")
assert(rollRow("LivePlayer").plus.label == "+2" and rollRow("Challenger").plus.label == "+1"
    and rollRow("Fresh").plus.label == "+0", "roll rows do not show player +1 counts")
assert(rollRow("LivePlayer").background.color[1] == rollRow("Fresh").background.color[1]
    and rollRow("Fresh").background.color[1] > rollRow("Challenger").background.color[1],
    "OS leader highlighting used +1 instead of the roll value")
window.plusTab.scripts.OnClick()
assert(statusRow("Challenger") and statusRow("Challenger").plus.label == "+1",
    "saved player status was not displayed")
local challengerRow = statusRow("Challenger")
local statusButtons = itemButtons(challengerRow)
assert(#statusButtons == 3 and statusButtons[1].text.label == "+" and statusButtons[2].text.label == "-"
    and statusButtons[3].text.label == "RESET", "status controls are missing or out of order")
assert(challengerRow.plus.point[2] == challengerRow.countBox and challengerRow.countBox.color[4] > 0,
    "status count is not displayed in its own box")
assert(challengerRow.text.point[2] + challengerRow.text.width <= challengerRow.countBox.point[2]
    and challengerRow.countBox.point[2] + challengerRow.countBox.width <= statusButtons[1].point[4],
    "status name, count, and controls overlap")
for i, button in ipairs(statusButtons) do
    assert(button:GetEffectiveScale() == window:GetEffectiveScale(), "status controls did not follow window scale")
    assert(button.height == 22 and challengerRow.countBox.height == 22,
        "status controls do not use the compact control height")
    assertActionAppearance(button, settings.saveButton)
    if i < #statusButtons then
        assert(button.point[4] + button.width < statusButtons[i + 1].point[4],
            "status controls overlap")
    else
        assert(button.point[4] + button.width <= challengerRow.width, "status controls exceed the row")
    end
end
assert(statusButtons[1].text.textColor[2] > statusButtons[1].text.textColor[1]
    and statusButtons[2].text.textColor[1] > statusButtons[2].text.textColor[2]
    and statusButtons[3].text.textColor[1] > statusButtons[3].text.textColor[2],
    "status action colors are incorrect")
assert(statusButtons[2].point[4] - statusButtons[1].point[4] - statusButtons[1].width
    == statusButtons[3].point[4] - statusButtons[2].point[4] - statusButtons[2].width,
    "status controls are not evenly spaced")
assert(challengerRow.deleteButton and challengerRow.deleteButton.icon.texture:find("media\\trash.tga", 1, true)
    and statusButtons[3].point[4] + statusButtons[3].width
        <= challengerRow.width + challengerRow.deleteButton.point[4] - challengerRow.deleteButton.width,
    "standings trash icon is missing or overlaps the controls")
local statusFrameCount = #frames
for i = 1, 5 do EML.Refresh() end
assert(#frames == statusFrameCount, "status refresh allocated additional UI objects")
statusButtons[1].scripts.OnClick()
assert(EZMasterLootDB.plusPlayers.challenger.count == 2 and statusRow("Challenger").plus.label == "+2"
    and EZMasterLootDB.plusPlayers.liveplayer.count == 2, "manual +1 changed the wrong status")
rollButton(statusRow("Challenger"), "+").scripts.OnClick()
assert(EZMasterLootDB.plusPlayers.challenger.count == 3, "repeated increment did not add one")
rollButton(statusRow("Challenger"), "-").scripts.OnClick()
assert(EZMasterLootDB.plusPlayers.challenger.count == 2, "decrement did not subtract one")
window.lootTab.scripts.OnClick()
assert(rollRow("Challenger").text.label:find("^3%.") and rollRow("Challenger").plus.label == "+2"
    and rollRow("LivePlayer").text.label:find("^2%."), "manual +1 changed OS priority")
window.plusTab.scripts.OnClick()
rollButton(statusRow("Challenger"), "RESET").scripts.OnClick()
assert(EZMasterLootDB.plusPlayers.challenger.count == 0
    and EZMasterLootDB.plusPlayers.liveplayer.count == 2, "player reset changed the wrong status")
rollButton(statusRow("Challenger"), "-").scripts.OnClick()
assert(EZMasterLootDB.plusPlayers.challenger.count == 0 and statusRow("Challenger").plus.label == "+0",
    "decrement dropped below zero")
window.lootTab.scripts.OnClick()
assert(rollRow("Challenger").text.label:find("^3%.") and rollRow("Challenger").plus.label == "+0",
    "reset changed OS priority or did not update its displayed count")
candidateName = "Challenger"
rollButton(rollRow("Challenger"), "GIVE").scripts.OnClick()
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(EZMasterLootDB.plusPlayers.challenger.count == 0, "OS award added +1")

EML.StartRoll(1, "MS")
roll("Challenger", 100)
roll("Fresh", 1)
assert(rollRow("Challenger").text.label:find("^1%."), "MS roll order was incorrect before manual +1")
window.plusTab.scripts.OnClick()
rollButton(statusRow("Challenger"), "+").scripts.OnClick()
window.lootTab.scripts.OnClick()
assert(rollRow("Fresh").text.label:find("^1%.") and rollRow("Challenger").text.label:find("^2%."),
    "manual +1 did not update MS roll priority")
window.plusTab.scripts.OnClick()
local challengerStanding = EZMasterLootDB.plusPlayers.challenger
statusRow("Challenger").deleteButton.scripts.OnClick()
actionButton("DELETE").scripts.OnClick()
window.lootTab.scripts.OnClick()
assert(not EZMasterLootDB.plusPlayers.challenger and rollRow("Challenger").plus.label == "+0"
    and rollRow("Challenger").text.label:find("^1%."), "deletion did not update active MS roll priority")
EZMasterLootDB.plusPlayers.challenger = challengerStanding
window.plusTab.scripts.OnClick()
rollButton(statusRow("Challenger"), "-").scripts.OnClick()
window.lootTab.scripts.OnClick()
assert(rollRow("Challenger").text.label:find("^1%."), "decrement did not update MS roll priority")

EZMasterLootDB.bankCharacter = "LivePlayer"
candidateName = "LivePlayer"
itemButtons(lootRow("Live Item"))[3].scripts.OnClick()
EZMasterLootDB.disenchanterCharacter = "LivePlayer"
itemButtons(lootRow("Live Item"))[4].scripts.OnClick()
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(EZMasterLootDB.plusPlayers.liveplayer.count == 2, "BANK or DE award added +1")
EZMasterLootDB.bankCharacter, EZMasterLootDB.disenchanterCharacter = "", ""
window.plusTab.scripts.OnClick()
rollButton(statusRow("Fresh"), "+").scripts.OnClick()
assert(statusRow("Fresh").plus.label == "+1", "manual +1 was not shown")
actionButton("CLEAR ALL").scripts.OnClick()
assert(actionButton("CONFIRM") and statusRow("LivePlayer") and EZMasterLootDB.plusPlayers.liveplayer.count == 2,
    "clear all did not request confirmation")
actionButton("CANCEL").scripts.OnClick()
assert(actionButton("CLEAR ALL") and EZMasterLootDB.plusPlayers.liveplayer.count == 2,
    "canceling clear all removed player records")

do
    local players, history = EZMasterLootDB.plusPlayers, EZMasterLootDB.history
    local historyCount = #history
    local selected = {name = "DeleteMe", count = 3}
    local other = {name = "KeepMe", count = 2}
    players.deleteme, players.keepme = selected, other
    EML.Refresh()
    statusRow("DeleteMe").deleteButton.scripts.OnClick()
    assert(actionButton("DELETE") and visibleText("Loot history is kept") and players.deleteme == selected,
        "standings deletion did not request confirmation")
    local staleDelete = actionButton("DELETE").scripts.OnClick
    actionButton("CANCEL").scripts.OnClick()
    staleDelete()
    assert(players.deleteme == selected and players.keepme == other, "canceled deletion removed a player")
    statusRow("DeleteMe").deleteButton.scripts.OnClick()
    actionButton("CLEAR ALL").scripts.OnClick()
    assert(actionButton("CONFIRM") and not actionButton("DELETE"), "clear-all did not cancel player deletion")
    statusRow("DeleteMe").deleteButton.scripts.OnClick()
    assert(actionButton("DELETE") and actionButton("CLEAR ALL") and not actionButton("CONFIRM"),
        "player deletion did not cancel clear-all confirmation")
    staleDelete = actionButton("DELETE").scripts.OnClick
    rollButton(statusRow("DeleteMe"), "+").scripts.OnClick()
    staleDelete()
    assert(players.deleteme == selected and selected.count == 4, "stale deletion removed a changed record")
    statusRow("DeleteMe").deleteButton.scripts.OnClick()
    staleDelete = actionButton("DELETE").scripts.OnClick
    local replacement = {name = "DeleteMe", count = 5}
    players.deleteme = replacement
    staleDelete()
    assert(players.deleteme == replacement, "stale deletion removed a replacement record")
    EML.Refresh()
    statusRow("DeleteMe").deleteButton.scripts.OnClick()
    staleDelete = actionButton("DELETE").scripts.OnClick
    window.historyTab.scripts.OnClick()
    staleDelete()
    window.plusTab.scripts.OnClick()
    assert(players.deleteme == replacement and not actionButton("DELETE"),
        "leaving standings did not cancel deletion")
    statusRow("DeleteMe").deleteButton.scripts.OnClick()
    staleDelete = actionButton("DELETE").scripts.OnClick
    window:Hide()
    staleDelete()
    window:Show()
    EML.Refresh()
    assert(players.deleteme == replacement and not actionButton("DELETE"),
        "hiding the window did not cancel deletion")
    statusRow("DeleteMe").deleteButton.scripts.OnClick()
    actionButton("DELETE").scripts.OnClick()
    assert(not players.deleteme and not statusRow("DeleteMe") and players.keepme == other
        and EZMasterLootDB.history == history and #history == historyCount,
        "deletion changed another standing or loot history")
    players.keepme = nil
    EML.Refresh()
end

do
    local oldRaid, oldGroup, oldLeader, oldAssistant = IsInRaid, IsInGroup, UnitIsGroupLeader, UnitIsGroupAssistant
    local oldChat, oldChatInfo, oldPrint = SendChatMessage, C_ChatInfo, print
    local chat, errors = {}, {}
    local leader = true
    IsInRaid = function() return true end
    IsInGroup = function() return true end
    UnitIsGroupLeader = function() return leader end
    UnitIsGroupAssistant = function() return false end
    SendChatMessage = function(message, channel) chat[#chat + 1] = {message = message, channel = channel} end
    C_ChatInfo = nil
    EZMasterLootDB.rollSeconds = 4
    window.lootTab.scripts.OnClick()
    local function start(kind, at)
        local reset = actionButton("RESET")
        if reset then reset.scripts.OnClick() end
        clock = at
        EML.StartRoll(1, kind)
    end
    local function lastChat() return chat[#chat] end
    EZMasterLootDB.rollSeconds = 20
    start("OS", 80)
    assert(lastChat().channel == "RAID" and lastChat().message == "20s",
        "initial countdown did not include the seconds suffix")
    clock = 85
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(lastChat().channel == "RAID" and lastChat().message == "15s",
        "countdown tick did not include the seconds suffix")
    EZMasterLootDB.rollSeconds = 4
    local awardsBefore = liveAwards
    start("MS", 100)
    assert(lastChat().channel == "RAID_WARNING" and visibleText("ACTIVE ROLL - 4s"),
        "short countdown did not start correctly")
    roll("LivePlayer", 100)
    roll("Fresh", 1)
    local winnerGlow = rollRow("Fresh").winnerGlow
    local previousPlays = winnerGlow.animation.playCount or 0
    EZMasterLootDB.rollSeconds = 2
    local sent = #chat
    local giveHandler = rollButton(rollRow("Fresh"), "GIVE").scripts.OnClick
    clock = 100.25
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(math.abs(countdownBar().width - 353 * 3.75 / 4) < 0.001
        and visibleText("ACTIVE ROLL - 4s") and #chat == sent
        and rollButton(rollRow("Fresh"), "GIVE").scripts.OnClick == giveHandler,
        "countdown bar did not update smoothly without refreshing or announcing")
    clock = 100.5
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent and math.abs(countdownBar().width - 353 * 3.5 / 4) < 0.001,
        "countdown repeated within the same second or the bar stopped animating")
    window.historyTab.scripts.OnClick()
    clock = 100.75
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(not countdownBar() and #chat == sent, "hidden roll bar affected another tab")
    window.lootTab.scripts.OnClick()
    assert(math.abs(countdownBar().width - 353 * 3.25 / 4) < 0.001,
        "returning to loot did not restore the current countdown progress")
    for remaining = 3, 1, -1 do
        clock = 104 - remaining
        eventFrame.scripts.OnUpdate(eventFrame)
        assert(#chat == sent, "short countdown sent a non-five-second mark")
    end
    EZMasterLootDB.rollSeconds = 4
    clock = 104
    roll("LatePlayer", 100)
    assert(lastChat().channel == "RAID_WARNING" and lastChat().message:find("Live Item", 1, true)
        and lastChat().message:find("Fresh wins with a roll of 1", 1, true)
        and not rollRow("LatePlayer") and visibleText("ROLL COMPLETE") and countdownBar().width == 0.01
        and liveAwards == awardsBefore,
        "MS timer did not announce the correct winner, reject late rolls, or avoid awarding automatically")
    assert(winnerGlow.shown and winnerGlow.animation.playCount == previousPlays + 1,
        "unique winner did not receive a brief animated highlight")
    EML.Refresh()
    assert(winnerGlow.animation.playCount == previousPlays + 1, "winner highlight replayed on refresh")
    EZMasterLootDB.plusPlayers.fresh.count = 999
    EML.Refresh()
    assert(rollRow("Fresh").text.label:find("^1%.") and rollRow("Fresh").plus.label == "+1",
        "completed MS priority changed after the winner was announced")
    EZMasterLootDB.plusPlayers.fresh.count = 1
    sent = #chat
    eventFrame.scripts.OnUpdate(eventFrame)
    roll("LatePlayer", 99)
    assert(#chat == sent and not rollRow("LatePlayer"), "completed roll announced twice or accepted a late roll")

    EZMasterLootDB.rollSeconds = 12
    start("OS", 110)
    sent = #chat
    clock = 111
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent, "non-multiple duration announced before a five-second mark")
    clock = 112
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent + 1 and lastChat().channel == "RAID" and lastChat().message == "10s",
        "countdown did not send a concise 10-second mark")
    assert(countdownBar() and math.abs(countdownBar().width - 353 * 10 / 12) < 0.001,
        "countdown bar did not reflect the remaining duration")
    clock = 117
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent + 2 and lastChat().channel == "RAID" and lastChat().message == "5s",
        "countdown did not send a concise 5-second mark")
    clock = 122
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent + 3 and lastChat().channel == "RAID_WARNING"
        and lastChat().message:find("no rolls were received", 1, true),
        "five-second countdown changed the final warning")
    EZMasterLootDB.rollSeconds = 10
    start("OS", 130)
    assert(lastChat().channel == "RAID" and lastChat().message == "10s",
        "countdown did not announce an initial five-second mark")
    sent = #chat
    for remaining = 9, 1, -1 do
        clock = 140 - remaining
        eventFrame.scripts.OnUpdate(eventFrame)
        if remaining == 5 then
            assert(#chat == sent + 1 and lastChat().message == "5s" and lastChat().channel == "RAID",
                "countdown missed its five-second mark")
        elseif remaining > 5 then
            assert(#chat == sent, "countdown sent a non-five-second mark")
        else
            assert(#chat == sent + 1, "countdown sent a non-five-second mark")
        end
    end
    clock = 140
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent + 2 and lastChat().channel == "RAID_WARNING",
        "countdown did not finish with a raid warning")
    EZMasterLootDB.rollSeconds = 4

    start("OS", 200)
    roll("LivePlayer", 100)
    roll("Fresh", 1)
    EZMasterLootDB.visualMotion = false
    local mutedGlow = rollRow("LivePlayer").winnerGlow
    local mutedPlays = mutedGlow.animation.playCount or 0
    clock = 204
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(lastChat().channel == "RAID_WARNING"
        and lastChat().message:find("LivePlayer wins with a roll of 100", 1, true),
        "OS winner incorrectly used +1 priority")
    assert(mutedGlow.shown and mutedGlow.animation.playCount == mutedPlays + 1,
        "legacy disabled motion preference prevented the winner animation")
    start("OS", 300)
    roll("LivePlayer", 77)
    roll("Fresh", 77)
    assert(visibleText("TIED LEAD (2)"), "active tie summary is missing")
    local tiedGlow = rollRow("Fresh").winnerGlow
    local tiedPlays = tiedGlow.animation.playCount or 0
    clock = 304
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(lastChat().message:find("Fresh", 1, true) and lastChat().message:find("LivePlayer", 1, true)
        and lastChat().message:find("tied with a roll of 77", 1, true)
        and lastChat().message:find("reroll", 1, true) and visibleText("TIE (2) - reroll required"),
        "tied rolls announced an arbitrary winner or omitted the tie state")
    assert(not tiedGlow.shown and (tiedGlow.animation.playCount or 0) == tiedPlays,
        "tied leaders received a unique-winner animation")
    start("MS", 400)
    clock = 404
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(lastChat().channel == "RAID_WARNING" and lastChat().message:find("no rolls were received", 1, true),
        "empty roll did not report that there was no winner")

    start("MS", 500)
    actionButton("RESET").scripts.OnClick()
    assert(not countdownBar(), "reset left a visible countdown bar")
    sent = #chat
    clock = 505
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent, "reset roll continued announcing")
    start("MS", 600)
    start("OS", 601)
    sent = #chat
    clock = 601.5
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(math.abs(countdownBar().width - 353 * 3.5 / 4) < 0.001,
        "restarted roll reused the previous timer's progress")
    clock = 604
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent, "restarting a roll did not cancel the old timer")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    sent = #chat
    clock = 606
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent, "cleared loot continued announcing a roll")
    EZMasterLootDB.rollSeconds = 10
    start("OS", 700)
    clock = 706.2
    sent = #chat
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent,
        "delayed frame replayed expired countdown ticks")
    clock = 710
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(lastChat().channel == "RAID_WARNING", "delayed countdown did not finish")
    EZMasterLootDB.rollSeconds = 4
    start("MS", 750)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    sent = #chat
    clock = 755
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent + 1 and lastChat().message:find("no rolls were received", 1, true),
        "closing loot stopped the countdown or result announcement")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent + 1 and visibleText("ROLL COMPLETE"),
        "reopening loot lost the completed roll or repeated its result")

    leader = false
    print = function(message) errors[#errors + 1] = message end
    start("OS", 800)
    roll("LivePlayer", 33)
    clock = 804
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(lastChat().channel == "RAID" and lastChat().message:find("LivePlayer wins", 1, true)
        and errors[#errors]:find("Raid warning requires", 1, true),
        "missing raid-warning permission did not report and use raid chat")
    leader = true
    IsInRaid = function() return false end
    EZMasterLootDB.rollSeconds = 5
    start("OS", 850)
    assert(lastChat().channel == "PARTY" and lastChat().message == "5s", "party countdown used the wrong channel")
    clock = 855
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(lastChat().channel == "PARTY" and lastChat().message:find("no rolls", 1, true),
        "party result used the wrong channel")
    IsInGroup = function() return false end
    start("OS", 860)
    assert(lastChat().channel == "SAY" and lastChat().message == "5s", "solo countdown used the wrong channel")
    clock = 865
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(lastChat().channel == "SAY", "solo result used the wrong channel")
    IsInRaid = function() return true end
    IsInGroup = function() return true end
    EZMasterLootDB.rollSeconds = 1
    start("OS", 870)
    assert(lastChat().channel == "RAID_WARNING" and not visibleText("ROLL COMPLETE"),
        "one-second timer sent an extra countdown message or did not start")
    clock = 871
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(lastChat().channel == "RAID_WARNING" and lastChat().message:find("no rolls", 1, true),
        "one-second timer did not finish")
    EZMasterLootDB.rollSeconds = 10
    start("OS", 900)
    roll("LivePlayer", 42)
    C_ChatInfo = {InChatMessagingLockdown = function() return true end}
    sent = #chat
    local errorCount = #errors
    clock = 905
    eventFrame.scripts.OnUpdate(eventFrame)
    clock = 906
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent and #errors == errorCount + 1, "blocked countdown did not report once and stop retrying")
    clock = 910
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(errors[#errors]:find("Result was not sent", 1, true)
        and errors[#errors]:find("LivePlayer wins with a roll of 42", 1, true),
        "blocked result was not reported locally")
    C_ChatInfo = nil
    sent = #chat
    actionButton("RESET").scripts.OnClick()
    SlashCmdList.EZMASTERLOOT("test")
    EZMasterLootDB.rollSeconds = 4
    clock = 1000
    EML.StartRoll(-1, "MS")
    lootRow("Brutality Blade").scripts.OnClick(lootRow("Brutality Blade"), "LeftButton")
    roll("SwitchPlayer", 90)
    assert(rollRow("SwitchPlayer") and not visibleText("TRACKING INTERRUPTED"),
        "switching items interrupted the roll")
    clock = 1004
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent and errors[#errors]:find("wins", 1, true)
        and not errors[#errors]:find("Tracking was interrupted", 1, true),
        "test-mode timer sent chat or reported interrupted tracking")
    actionButton("RESET").scripts.OnClick()
    SlashCmdList.EZMASTERLOOT("live")
    IsInRaid, IsInGroup, UnitIsGroupLeader, UnitIsGroupAssistant = oldRaid, oldGroup, oldLeader, oldAssistant
    SendChatMessage, C_ChatInfo, print = oldChat, oldChatInfo, oldPrint
    EZMasterLootDB.rollSeconds = 10
end

print("live_awards_and_standings tests passed")
