setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
settings:Hide()
EZMasterLootDB.confirmAwards = false
local bar = named.EZMasterLootActiveRollBar
settings.activeRollBarButton.scripts.OnClick()
EML.StartRoll(-1)
rollButton(rollRow("TestPlayerA"), "GIVE").scripts.OnClick()
assert(not bar.shown and not named.EZMasterLootAwardNotice and #EML.activeRollResults == 1,
    "simulated award opened a separate notice or a disabled Minibar")
settings.activeRollBarButton.scripts.OnClick()
window:Hide()
local row = bar.resultRows[1]
assert(row.shown and row.parent == bar and row.item.label:find("[TEST]", 1, true)
    and row.item.label:find("Thunderfury", 1, true)
    and row.icon.texture == "Interface\\Icons\\INV_Sword_39"
    and row.winner.label:find("Awarded to TestPlayerA", 1, true),
    "simulated Minibar result did not identify its item, recipient, and test mode")
clock = 5.1
eventFrame.scripts.OnUpdate(eventFrame)
assert(row.shown and row.fadeOut.playing, "award result did not fade while idle")
row.fadeOut:Finish()
clock = 5.36
eventFrame.scripts.OnUpdate(eventFrame)
assert(not row.shown, "award result did not expire while idle")

settings.minibarSecondsEdit:SetText("99")
settings.minibarSecondsEdit.scripts.OnEnterPressed(settings.minibarSecondsEdit)
assert(EZMasterLootDB.minibarSeconds == 5, "an out-of-range Minibar fade delay was saved")
settings.minibarSecondsEdit:SetText("11")
settings.minibarPlus.scripts.OnClick()
assert(EZMasterLootDB.minibarSeconds == 12 and settings.minibarSecondsEdit:GetText() == "12",
    "the Minibar fade delay could not be changed")
window:Show()
EML.StartRoll(-2)
rollButton(rollRow("TestPlayerA"), "GIVE").scripts.OnClick()
window:Hide()
row = bar.resultRows[1]
clock = clock + 11.9
eventFrame.scripts.OnUpdate(eventFrame)
assert(row.shown and not row.fadeOut.playing, "the card faded before the chosen delay")
clock = clock + 0.2
eventFrame.scripts.OnUpdate(eventFrame)
assert(row.fadeOut.playing, "the card did not fade after the chosen delay")
row.fadeOut:Finish()
clock = clock + 0.3
eventFrame.scripts.OnUpdate(eventFrame)
EZMasterLootDB.minibarSeconds = 5

SlashCmdList.EZMASTERLOOT("live")
window:Hide()
setupLiveLoot()
C_PartyInfo = {GetLootMethod = function() return "master", 0 end}
eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
EML.StartRoll(1)
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 80 (1-100)")
rollButton(rollRow("LivePlayer"), "GIVE").scripts.OnClick()
assert(#EML.activeRollResults == 0, "unconfirmed live award was presented as completed")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
window:Hide()
row = bar.resultRows[1]
assert(row.shown and row.item.label:find("Live Item", 1, true) and row.icon.texture == "test-icon"
    and row.winner.label:find("Awarded to LivePlayer", 1, true)
    and not row.item.label:find("[TEST]", 1, true),
    "confirmed live award did not show its item and recipient in the Minibar")
clock = clock + 5.1
eventFrame.scripts.OnUpdate(eventFrame)
clock = clock + 0.26
eventFrame.scripts.OnUpdate(eventFrame)
GiveMasterLoot = function() error("blocked") end
window:Show()
EML.StartRoll(1)
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 80 (1-100)")
rollButton(rollRow("LivePlayer"), "GIVE").scripts.OnClick()
assert(#EML.activeRollResults == 0, "failed award displayed a success result")

SlashCmdList.EZMASTERLOOT("clear")
EZMasterLootDB.bankCharacter = "LivePlayer"
GiveMasterLoot = function()
    GetLootSlotInfo = function() return "changed-icon", "Different Item", nil, nil, liveQuality end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
end
itemButtons(lootRow("Live Item"))[2].scripts.OnClick()
window:Hide()
row = bar.resultRows[1]
assert(row.shown and row.item.label:find("Live Item", 1, true) and row.icon.texture == "test-icon"
    and row.winner.label:find("Award requested: LivePlayer", 1, true),
    "a synchronous slot change lost or mislabeled the requested award's item")

print("award notice tests passed")
