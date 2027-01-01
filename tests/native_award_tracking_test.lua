setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
settings:Hide()
SlashCmdList.EZMASTERLOOT("live")
window:Hide()
setupLiveLoot()

do
    local oldParty, oldLootFrame, oldMaster = C_PartyInfo, LootFrame, MasterLooterFrame
    local oldHistory, oldPlayers, oldLink, oldAwards, oldClock, oldPlusEnabled =
        EZMasterLootDB.history, EZMasterLootDB.plusPlayers, liveItemLink, liveAwards, clock, EZMasterLootDB.plusEnabled
    local oldBank, oldConfirm = EZMasterLootDB.bankCharacter, EZMasterLootDB.confirmAwards
    local owner = {}
    liveItemLink = "|cffa335ee|Hitem:19019:0:0:0|h[Live Item]|h|r"
    LootFrame = {selectedLootFrame = owner, selectedSlot = 1, selectedItemLink = liveItemLink}
    MasterLooterFrame = {}
    C_PartyInfo = {GetLootMethod = function() return "master", 0 end}
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    local immediate, synchronous, closeOnClear = false, false, false
    nativeSelectBody = function(id)
        MasterLooterFrame.slot, MasterLooterFrame.candidateId = LootFrame.selectedSlot, id
        if immediate then MasterLooterFrame_GiveMasterLoot() end
    end
    nativeGiveBody = function()
        GiveMasterLoot(MasterLooterFrame.slot, MasterLooterFrame.candidateId)
        if synchronous then
            eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
            if closeOnClear then eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED") end
        end
    end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    window.lootTab.scripts.OnClick()
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 75 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "LivePlayer")
    assert(#EZMasterLootDB.history == 0, "selecting a native recipient recorded an unconfirmed award")
    MasterLooterFrame_GiveMasterLoot()
    assert(#EZMasterLootDB.history == 0, "native award was recorded before its loot slot cleared")
    assert(#EML.activeRollResults == 0,
        "unconfirmed native award was presented as completed")
    EZMasterLootDB.bankCharacter, EZMasterLootDB.confirmAwards = "LivePlayer", false
    local pendingCount = liveAwards
    itemButtons(lootRow("Live Item"))[2].scripts.OnClick()
    assert(liveAwards == pendingCount and #EZMasterLootDB.history == 0,
        "addon award bypassed a pending native assignment")
    EZMasterLootDB.bankCharacter, EZMasterLootDB.confirmAwards = oldBank, oldConfirm
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 2)
    assert(#EZMasterLootDB.history == 0, "another cleared slot confirmed a native award")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    local entry = EZMasterLootDB.history[1]
    assert(#EZMasterLootDB.history == 1 and entry.item == liveItemLink and entry.recipient == "LivePlayer"
        and entry.method == "MS" and entry.roll == 75
        and entry.rollHistory and entry.rollHistory.kind == "MS/OS"
        and EZMasterLootDB.plusPlayers.liveplayer.count == 1,
        "native MS assignment lost its item, recipient, roll snapshot, or +1 update")
    window:Hide()
    local result = EML.activeRollBar.resultRows[1]
    assert(result.shown and result.item.label == EML.DisplayItem(liveItemLink) and result.icon.texture == "test-icon"
        and result.winner.label:find("Awarded to LivePlayer", 1, true),
        "confirmed native assignment did not show its item and recipient in the Minibar")
    window:Show()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(#EZMasterLootDB.history == 1, "duplicate slot events duplicated native history")

    immediate, synchronous, closeOnClear = true, true, true
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 87 (1-100)")
    MasterLooterFrame_SelectLootRecipient(1, "LivePlayer")
    assert(#EZMasterLootDB.history == 2 and EZMasterLootDB.history[1].recipient == "LivePlayer"
        and EZMasterLootDB.history[1].roll == 87 and EZMasterLootDB.history[1].method == "MS"
        and EZMasterLootDB.plusPlayers.liveplayer.count == 2,
        "synchronous native MS assignment lost a late roll or +1 after the loot window closed")

    immediate, synchronous, closeOnClear = false, false, false
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 50 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "OtherPlayer")
    MasterLooterFrame_GiveMasterLoot()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(#EZMasterLootDB.history == 3 and EZMasterLootDB.history[1].method == "Assigned"
        and EZMasterLootDB.history[1].recipient == "OtherPlayer" and not EZMasterLootDB.plusPlayers.otherplayer
        and EZMasterLootDB.plusPlayers.liveplayer.count == 2,
        "an MS assignment to a nonparticipant changed standings or was mislabeled")

    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 65 (1-99)")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "AnotherMS rolls 1 (1-100)")
    assert(rollRow("AnotherMS").rank.label == "1" and rollRow("LivePlayer").rank.label == "2",
        "native assignment roll did not prioritize MS over OS")
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "LivePlayer")
    MasterLooterFrame_GiveMasterLoot()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(#EZMasterLootDB.history == 4 and EZMasterLootDB.history[1].method == "OS"
        and EZMasterLootDB.plusPlayers.liveplayer.count == 2
        and EZMasterLootDB.history[1].rollHistory.entries[2].kind == "OS",
        "native OS assignment changed +1 standings or lost its roll method")

    EZMasterLootDB.plusEnabled = false
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 70 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "LivePlayer")
    MasterLooterFrame_GiveMasterLoot()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(#EZMasterLootDB.history == 5 and EZMasterLootDB.history[1].method == "MS"
        and EZMasterLootDB.plusPlayers.liveplayer.count == 2,
        "native MS assignment changed standings while +1 was disabled")
    EZMasterLootDB.plusEnabled = oldPlusEnabled

    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "LivePlayer")
    liveItemLink = "|cffa335ee|Hitem:2:0:0:0|h[Other Item]|h|r"
    MasterLooterFrame_GiveMasterLoot()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(#EZMasterLootDB.history == 5 and EZMasterLootDB.plusPlayers.liveplayer.count == 2,
        "a changed item was recorded as the previous native selection")
    liveItemLink = LootFrame.selectedItemLink
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")

    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "LivePlayer")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    clock = clock + 3
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#EZMasterLootDB.history == 5, "canceled native confirmation created history")

    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "LivePlayer")
    MasterLooterFrame_GiveMasterLoot()
    local messages, previousPrint = {}, print
    print = function(message) messages[#messages + 1] = message end
    clock = clock + 11
    eventFrame.scripts.OnUpdate(eventFrame)
    print = previousPrint
    assert(#EZMasterLootDB.history == 5 and messages[1] and messages[1]:find("Could not confirm", 1, true),
        "timed-out native award was recorded or not reported")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    assert(nativeHookCounts.MasterLooterFrame_SelectLootRecipient == 1
        and nativeHookCounts.MasterLooterFrame_GiveMasterLoot == 1,
        "native assignment hooks were registered more than once")
    nativeSelectBody, nativeGiveBody = nil, nil
    C_PartyInfo, LootFrame, MasterLooterFrame, liveItemLink = oldParty, oldLootFrame, oldMaster, oldLink
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers, liveAwards, clock =
        oldHistory, oldPlayers, oldAwards, oldClock
end

print("native_award_tracking tests passed")
