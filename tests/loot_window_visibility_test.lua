setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
settings:Hide()
SlashCmdList.EZMASTERLOOT("live")
window:Hide()
setupLiveLoot()

do
    local oldParty, oldClock, oldPlayers = C_PartyInfo, clock, EZMasterLootDB.plusPlayers
    EZMasterLootDB.plusPlayers = {}
    C_PartyInfo = {GetLootMethod = function() return "master", 0 end}
    window.lootTab.scripts.OnClick()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown and lootRow("Live Item"), "eligible loot did not open the window")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    assert(not window.shown, "window stayed open with the setting disabled")

    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "ClosedRoller rolls 75 (1-100)")
    clock = clock + EZMasterLootDB.rollSeconds
    eventFrame.scripts.OnUpdate(eventFrame)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    assert(not window.shown, "a completed roll kept the window open by default")
    SlashCmdList.EZMASTERLOOT("")
    window.lootTab.scripts.OnClick()
    assert(rollRow("ClosedRoller") and visibleText("ROLL COMPLETE"),
        "closing the window discarded a completed roll")
    SlashCmdList.EZMASTERLOOT("clear")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "OS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "IneligibleRoller rolls 55 (1-100)")
    C_PartyInfo.GetLootMethod = function() return "group", 0 end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    assert(not window.shown, "ineligible loot kept the window open with a retained roll")
    SlashCmdList.EZMASTERLOOT("")
    assert(rollRow("IneligibleRoller"), "ineligible loot discarded the retained roll")
    SlashCmdList.EZMASTERLOOT("clear")
    C_PartyInfo.GetLootMethod = function() return "master", 0 end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    settings.keepOpenButton.scripts.OnClick()
    assert(EZMasterLootDB.keepOpenAfterLoot and settings.keepOpenButton.text.label == "OFF",
        "automatic closing could not be disabled")
    eventFrame.scripts.OnEvent(eventFrame, "PLAYER_LOGIN")
    assert(EZMasterLootDB.keepOpenAfterLoot, "initialization overwrote the saved keep-open setting")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown and lootRow("Live Item"), "eligible loot did not populate the open window")
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "KeptRoller rolls 70 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    assert(window.shown and rollRow("KeptRoller") and not rollButton(rollRow("KeptRoller"), "GIVE"),
        "keep-open did not preserve the window and detached active roll")
    clock = clock + EZMasterLootDB.rollSeconds
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(window.shown and rollRow("KeptRoller") and visibleText("ROLL COMPLETE"),
        "keep-open did not preserve the window when the detached roll completed")
    SlashCmdList.EZMASTERLOOT("clear")
    assert(window.shown and not lootRow("Live Item") and visibleText("No lootable items currently detected. Open a loot window."),
        "closing loot did not keep the window open and clear the old items")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown and lootRow("Live Item"), "next loot did not repopulate the window")
    C_PartyInfo.GetLootMethod = function() return "group", 0 end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown and not lootRow("Live Item"), "ineligible loot closed the window or left stale items")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    C_PartyInfo.GetLootMethod = function() return "master", 0 end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    window.closeButton.scripts.OnClick()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    assert(not window.shown, "closing loot reopened a manually closed window")
    if settings.shown then settings:Hide() end
    window.settingsButton.scripts.OnClick()
    assert(settings.keepOpenButton.text.label == "OFF", "automatic closing did not persist when reopening settings")
    settings.keepOpenButton.scripts.OnClick()
    assert(not EZMasterLootDB.keepOpenAfterLoot and settings.keepOpenButton.text.label == "ON",
        "automatic closing could not be enabled")
    settings.closeButton.scripts.OnClick()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    assert(not window.shown, "disabling keep-open did not restore automatic closing")
    C_PartyInfo, clock, EZMasterLootDB.plusPlayers = oldParty, oldClock, oldPlayers
end
do
    local original = {party = C_PartyInfo, lootFrame = LootFrame, master = MasterLooterFrame,
        link = liveItemLink, history = EZMasterLootDB.history, plus = EZMasterLootDB.plusPlayers}
    local owner = {}
    liveItemLink = "|cffa335ee|Hitem:19019:0:0:0|h[Live Item]|h|r"
    C_PartyInfo = {GetLootMethod = function() return "master", 0 end}
    LootFrame = {selectedLootFrame = owner, selectedSlot = 1, selectedItemLink = liveItemLink}
    MasterLooterFrame = {}
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    settings.showOnLootButton.scripts.OnClick()
    assert(not EZMasterLootDB.showOnLoot and settings.showOnLootButton.text.label == "OFF",
        "automatic loot opening could not be disabled")
    eventFrame.scripts.OnEvent(eventFrame, "PLAYER_LOGIN")
    assert(not EZMasterLootDB.showOnLoot, "initialization overwrote the saved show-on-loot setting")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    assert(not window.shown, "loot automatically opened the window while the setting was disabled")
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "HiddenRoller rolls 80 (1-100)")
    nativeSelectBody = function(id)
        MasterLooterFrame.slot, MasterLooterFrame.candidateId = LootFrame.selectedSlot, id
    end
    nativeGiveBody = function() end
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "HiddenRoller")
    MasterLooterFrame_GiveMasterLoot()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(not window.shown and #EZMasterLootDB.history == 1
        and EZMasterLootDB.history[1].recipient == "HiddenRoller"
        and EZMasterLootDB.plusPlayers.hiddenroller.count == 1,
        "hidden window stopped native award history or +1 tracking")
    SlashCmdList.EZMASTERLOOT("")
    window.lootTab.scripts.OnClick()
    assert(window.shown and lootRow("Live Item"), "manual opening did not show current loot")
    settings.keepOpenButton.scripts.OnClick()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    assert(window.shown and not lootRow("Live Item"),
        "keep-open setting did not preserve a manually opened window")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown and lootRow("Live Item"), "an already open window did not update for new loot")
    window.closeButton.scripts.OnClick()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    assert(not window.shown, "disabled auto-opening reopened a manually closed window")
    settings.keepOpenButton.scripts.OnClick()

    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    local root = {buttons = {}}
    function root:CreateDivider() end
    function root:CreateButton(label, callback)
        self.buttons[label:match("^|cff%x%x%x%x%x%x(.-)|r$")] = callback
    end
    menuModifiers.MENU_GROUP_LOOT(owner, root)
    root.buttons.OS()
    assert(window.shown and visibleText("OFF SPEC"),
        "explicit native menu action did not open the addon with auto-opening disabled")
    SlashCmdList.EZMASTERLOOT("clear")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    SlashCmdList.EZMASTERLOOT("test")
    assert(window.shown and visibleText("TEST MODE"), "test mode did not explicitly open the window")
    SlashCmdList.EZMASTERLOOT("live")
    if settings.shown then settings:Hide() end
    EML.ToggleSettings()
    assert(settings.showOnLootButton.text.label == "OFF", "settings did not restore show-on-loot state")
    settings.showOnLootButton.scripts.OnClick()
    assert(EZMasterLootDB.showOnLoot and settings.showOnLootButton.text.label == "ON",
        "automatic loot opening could not be re-enabled")
    settings:Hide()
    window:Hide()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown, "re-enabling automatic loot opening did not restore existing behavior")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    nativeSelectBody, nativeGiveBody = nil, nil
    C_PartyInfo, LootFrame, MasterLooterFrame, liveItemLink =
        original.party, original.lootFrame, original.master, original.link
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = original.history, original.plus
end

print("loot_window_visibility tests passed")
