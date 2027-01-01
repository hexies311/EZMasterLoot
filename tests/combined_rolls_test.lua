setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
settings:Hide()
SlashCmdList.EZMASTERLOOT("live")
setupLiveLoot()
C_PartyInfo = {GetLootMethod = function() return "master", 0 end}
liveItemLink = "|cffa335ee|Hitem:19019:0:0:0|h[Live Item]|h|r"
EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {
    mshigh = {name = "MSHigh", count = 2},
    oslow = {name = "OSLow", count = 20},
}
EZMasterLootDB.confirmAwards = false
local sent, recipient = {}, "OSHigh"
SendChatMessage = function(message) sent[#sent + 1] = message end
GetMasterLootCandidate = function(_, index) if index == 1 then return recipient end end
eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
window.lootTab.scripts.OnClick()
EML.StartRoll(1)
assert(sent[1]:find("MS /roll 100", 1, true) and sent[1]:find("OS /roll 99", 1, true),
    "combined roll did not announce both ranges")

local function message(text)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", text)
end
message("Invalid rolls 50 (2-100)")
message("Invalid rolls 50 (1-98)")
message("Invalid rolls 100 (1-99)")
message("Invalid rolls 0 (1-100)")
message("Invalid rolls 50")
assert(not rollRow("Invalid"), "unsupported, out-of-range, or range-free roll was accepted")
message("Invalid rolls 1 (1-100)")
message("OSHigh rolls 99 (1-99)")
message("oshigh-Realm rolls 100 (1-100)")
message("OSLow rolls 90 (1-99)")
message("MSHigh rolls 100 (1-100)")
message("MSLow rolls 99 (1-100)")
message("MSLow rolls 99 (1-99)")
assert(rollRow("MSLow").rank.label == "1" and rollRow("Invalid").rank.label == "2"
    and rollRow("MSHigh").rank.label == "3" and rollRow("OSHigh").rank.label == "4"
    and rollRow("OSLow").rank.label == "5",
    "MS, +1, or OS priority was incorrect in a combined roll")
assert(rollRow("OSHigh").score.label == "99" and rollRow("OSHigh").spec.label == "OS"
    and rollRow("MSLow").score.label == "99" and rollRow("MSLow").spec.label == "MS"
    and rollRow("OSLow").plus.label == "-" and not EZMasterLootDB.plusPlayers.oshigh,
    "first-roll policy or OS +1 handling was incorrect")

clock = EZMasterLootDB.rollSeconds
eventFrame.scripts.OnUpdate(eventFrame)
window:Hide()
assert(sent[#sent]:find("MS MSLow wins", 1, true)
    and EML.activeRollBar.resultRows[1].winner.label:find("[MS]", 1, true),
    "combined roll did not announce and display the correct MS winner")
window:Show()
message("Late rolls 99 (1-99)")
assert(not rollRow("Late"), "combined roll accepted a late OS roll")
rollButton(rollRow("OSHigh"), "GIVE").scripts.OnClick()
assert(#EZMasterLootDB.history == 0, "OS award was recorded before the slot cleared")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
local award = EZMasterLootDB.history[1]
assert(award and award.recipient == "OSHigh" and award.method == "OS"
    and not EZMasterLootDB.plusPlayers.oshigh and EZMasterLootDB.plusPlayers.oslow.count == 20
    and award.rollHistory.kind == "MS/OS" and award.rollHistory.entries[4].kind == "OS"
    and award.rollHistory.entries[4].plus == nil,
    "OS award changed standings or failed to preserve the combined roll history")

window.historyTab.scripts.OnClick()
historyPlayerRow("OSHigh").scripts.OnClick(historyPlayerRow("OSHigh"), "LeftButton")
lootRow("Live Item").scripts.OnClick(lootRow("Live Item"), "LeftButton")
historyDetails()[1].scripts.OnEnter(historyDetails()[1])
local preview = window.historyRollTooltip
assert(preview.rows[4].spec.label == "OS" and preview.rows[4].plus.label == "-"
    and preview.rows[3].spec.label == "MS" and preview.rows[3].plus.label == "+2",
    "saved roll history did not distinguish MS and OS")
historyDetails()[1].scripts.OnLeave(historyDetails()[1])

settings.plusEnabledButton.scripts.OnClick()
assert(not EZMasterLootDB.plusEnabled, "could not disable +1 after the award")
window.lootTab.scripts.OnClick()
eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
EML.StartRoll(1)
message("OSOnly rolls 99 (1-99)")
message("MSOnly rolls 1 (1-100)")
assert(rollRow("MSOnly").rank.label == "1" and rollRow("OSOnly").rank.label == "2"
    and not EZMasterLootDB.plusPlayers.msonly and not EZMasterLootDB.plusPlayers.osonly,
    "disabling +1 changed MS-over-OS priority or created standings")

print("combined_rolls tests passed")
