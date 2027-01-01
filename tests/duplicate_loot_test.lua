setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
settings:Hide()
SlashCmdList.EZMASTERLOOT("live")
window:Hide()
setupLiveLoot()

do
    local original = {count = GetNumLootItems, info = GetLootSlotInfo, link = GetLootSlotLink,
        source = GetLootSourceInfo, party = C_PartyInfo, unit = UnitIsUnit, give = GiveMasterLoot,
        candidates = GetMasterLootCandidate, lootFrame = LootFrame, master = MasterLooterFrame,
        history = EZMasterLootDB.history, plus = EZMasterLootDB.plusPlayers,
        confirm = EZMasterLootDB.confirmAwards, seconds = EZMasterLootDB.rollSeconds, clock = clock}
    local link = "|cffa335ee|Hitem:5100:0:0:0|h[Duplicate Sword]|h|r"
    local drops, candidate, awards = {}, "First", {}
    local function resetDrops(firstSource, secondSource)
        drops = {
            {name = "Duplicate Sword", link = link, source = firstSource},
            {name = "Duplicate Sword", link = link, source = secondSource},
        }
    end
    GetNumLootItems = function() return #drops end
    GetLootSlotInfo = function(slot) return "test-icon", drops[slot].name, nil, nil, 3 end
    GetLootSlotLink = function(slot) return drops[slot] and drops[slot].link end
    GetLootSourceInfo = function(slot) return drops[slot].source, 1 end
    GetMasterLootCandidate = function(_, index) if index == 1 then return candidate end end
    GiveMasterLoot = function(slot, index) awards[#awards + 1] = {slot = slot, index = index} end
    C_PartyInfo = {GetLootMethod = function() return "master", 0 end}
    UnitIsUnit = function() return true end
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    EZMasterLootDB.confirmAwards, EZMasterLootDB.rollSeconds, clock = false, 5, 2000
    resetDrops("duplicate-corpse", "duplicate-corpse")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    window.lootTab.scripts.OnClick()
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "OldRoller rolls 65 (1-100)")
    local staleRestartGive = rollButton(rollRow("OldRoller"), "GIVE").scripts.OnClick
    clock = clock + 2
    local restartButton = itemButtons(lootRow("Duplicate Sword"))[1]
    restartButton.scripts.OnEnter(restartButton)
    assert(restartButton.alpha == 1 and GameTooltip.label:find("Restart the current roll", 1, true),
        "the active roll's restart action appeared unavailable")
    restartButton.scripts.OnLeave()
    itemButtons(lootRow("Duplicate Sword"))[1].scripts.OnClick()
    assert(not rollRow("OldRoller") and visibleText("Off spec") and rollSeconds(5),
        "restarting through the addon did not clear entries and reset the timer")
    staleRestartGive()
    assert(#awards == 0 and #EZMasterLootDB.history == 0, "a stale award survived a roll restart")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "OldRoller rolls 70 (1-100)")
    assert(rollRow("OldRoller") and rollRow("OldRoller").score.label == "70",
        "a player could not roll again after a restart")
    EML.StartRoll(2)
    assert(not rollRow("OldRoller") and visibleText("Main spec") and rollSeconds(5),
        "restarting through a verified matching copy did not restart the shared roll")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "CompletedRoller rolls 90 (1-100)")
    clock = clock + 5
    eventFrame.scripts.OnUpdate(eventFrame)
    local staleCompletedGive = rollButton(rollRow("CompletedRoller"), "GIVE").scripts.OnClick
    local secondItem
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and frame.selection and frame.selection.shown and isVisible(frame)
            and frame.text.label:find("Duplicate Sword", 1, true) then secondItem = frame; break end
    end
    local completedButton = itemButtons(secondItem)[1]
    completedButton.scripts.OnEnter(completedButton)
    assert(completedButton.alpha == 1 and GameTooltip.label:find("Restart the completed roll", 1, true),
        "completed undistributed roll did not offer restart")
    completedButton.scripts.OnLeave()
    completedButton.scripts.OnClick()
    assert(not rollRow("CompletedRoller") and visibleText("Off spec") and rollSeconds(5),
        "completed undistributed roll was not restarted through the addon")
    staleCompletedGive()
    assert(#awards == 0 and #EZMasterLootDB.history == 0, "completed roll's stale award survived restart")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "BoundaryRoller rolls 75 (1-100)")
    clock = clock + 5
    EML.StartRoll(1)
    assert(not rollRow("BoundaryRoller") and visibleText("Main spec") and rollSeconds(5),
        "a completed shared roll did not restart from its other verified copy at the deadline")
    SlashCmdList.EZMASTERLOOT("clear")
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-100)")
    clock = clock + 5
    eventFrame.scripts.OnUpdate(eventFrame)
    local firstGive = rollButton(rollRow("First"), "GIVE").scripts.OnClick
    firstGive()
    EML.StartRoll(1)
    candidate = "Second"
    rollRow("Second").deleteButton.scripts.OnClick()
    rollButton(rollRow("Second"), "GIVE").scripts.OnClick()
    assert(rollRow("First") and rollRow("Second") and visibleText("ROLL COMPLETE")
        and #awards == 1 and #EZMasterLootDB.history == 0
        and EZMasterLootDB.plusPlayers.first.count == 0,
        "an unconfirmed addon award was restarted, changed records, or allowed a second request")
    table.remove(drops, 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(#EZMasterLootDB.history == 1 and EZMasterLootDB.history[1].recipient == "First"
        and EZMasterLootDB.plusPlayers.first.count == 1 and rollButton(rollRow("First"), "WON")
        and rollButton(rollRow("Second"), "GIVE"),
        "first addon award did not retain the remaining copy and confirmed winner")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(rollButton(rollRow("First"), "WON") and rollButton(rollRow("Second"), "GIVE"),
        "the verified remaining copy did not reconnect after reopening the corpse")
    firstGive()
    assert(#awards == 1, "stale addon award was accepted after slot compaction")
    rollButton(rollRow("Second"), "GIVE").scripts.OnClick()
    table.remove(drops, 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(#awards == 2 and awards[2].slot == 1 and #EZMasterLootDB.history == 2
        and EZMasterLootDB.history[1].recipient == "Second"
        and EZMasterLootDB.history[1].method == "MS" and EZMasterLootDB.history[1].roll == 80
        and #EZMasterLootDB.history[1].rollHistory.entries == 2
        and EZMasterLootDB.plusPlayers.second.count == 1 and not rollRow("First"),
        "second addon award did not use the compacted slot, update standings, or clear the roll")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    local owner, synchronous, immediate = {}, false, false
    LootFrame = {selectedLootFrame = owner, selectedSlot = 2, selectedItemLink = link}
    MasterLooterFrame = {}
    nativeSelectBody = function(id)
        MasterLooterFrame.slot, MasterLooterFrame.candidateId = LootFrame.selectedSlot, id
        if immediate then MasterLooterFrame_GiveMasterLoot() end
    end
    nativeGiveBody = function()
        if synchronous then
            local slot = MasterLooterFrame.slot
            table.remove(drops, slot)
            eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", slot)
        end
    end
    resetDrops("native-corpse", "native-corpse")
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-100)")
    clock = clock + 5
    eventFrame.scripts.OnUpdate(eventFrame)
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 2)
    MasterLooterFrame_SelectLootRecipient(1, "Second")
    drops[2].source = "different-native-corpse"
    MasterLooterFrame_GiveMasterLoot()
    assert(#EZMasterLootDB.history == 0 and EZMasterLootDB.plusPlayers.second.count == 0,
        "a native selection with a changed source was credited to the tracked roll")
    drops[2].source = "native-corpse"
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 2)
    MasterLooterFrame_SelectLootRecipient(1, "Second")
    MasterLooterFrame_GiveMasterLoot()
    assert(#EZMasterLootDB.history == 0, "unconfirmed native duplicate award entered history")
    table.remove(drops, 2)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 2)
    assert(#EZMasterLootDB.history == 1 and EZMasterLootDB.history[1].recipient == "Second"
        and EZMasterLootDB.history[1].method == "MS" and EZMasterLootDB.history[1].roll == 80
        and EZMasterLootDB.plusPlayers.second.count == 1 and rollButton(rollRow("Second"), "WON")
        and rollButton(rollRow("First"), "GIVE"),
        "native assignment of the other copy did not retain and credit the shared roll")
    synchronous, immediate = true, true
    LootFrame.selectedSlot = 1
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "First")
    assert(#EZMasterLootDB.history == 2 and EZMasterLootDB.history[1].recipient == "First"
        and EZMasterLootDB.history[1].method == "MS" and EZMasterLootDB.plusPlayers.first.count == 1
        and #EZMasterLootDB.history[1].rollHistory.entries == 2 and not rollRow("Second"),
        "synchronous native duplicate award lost its history, standings, or roll cleanup")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    resetDrops("mixed-corpse", "mixed-corpse")
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    LootFrame.selectedSlot = 2
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 2)
    MasterLooterFrame_SelectLootRecipient(1, "First")
    assert(#EZMasterLootDB.history == 1 and EZMasterLootDB.history[1].recipient == "First"
        and EZMasterLootDB.plusPlayers.first.count == 1 and rollButton(rollRow("First"), "WON")
        and rollButton(rollRow("Second"), "GIVE"),
        "synchronous native first award lost the remaining roll or winner")
    candidate = "Second"
    rollButton(rollRow("Second"), "GIVE").scripts.OnClick()
    table.remove(drops, 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(#EZMasterLootDB.history == 2 and EZMasterLootDB.history[1].recipient == "Second"
        and EZMasterLootDB.plusPlayers.second.count == 1 and not rollRow("First"),
        "an addon award did not complete a roll started with a native assignment")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    resetDrops("bank-corpse", "bank-corpse")
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    local oldBank = EZMasterLootDB.bankCharacter
    EZMasterLootDB.bankCharacter, candidate = "First", "First"
    GiveMasterLoot = function(slot)
        table.remove(drops, slot)
        eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", slot)
    end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-100)")
    local rows = {}
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and frame.selection and isVisible(frame)
            and frame.text.label:find("Duplicate Sword", 1, true) then rows[#rows + 1] = frame end
    end
    table.sort(rows, function(a, b) return a.point[3] > b.point[3] end)
    rows[2].scripts.OnClick(rows[2], "LeftButton")
    -- The selected copy now leads the list.
    itemButtons(rows[1])[2].scripts.OnClick()
    assert(#EZMasterLootDB.history == 1 and EZMasterLootDB.history[1].item == link
        and EZMasterLootDB.history[1].method == "Bank" and rollButton(rollRow("First"), "WON")
        and rollButton(rollRow("Second"), "GIVE"),
        "synchronous bank assignment lost its item, winner, or remaining roll")
    candidate = "Second"
    rollButton(rollRow("Second"), "GIVE").scripts.OnClick()
    assert(#EZMasterLootDB.history == 2 and EZMasterLootDB.history[1].method == "MS"
        and EZMasterLootDB.plusPlayers.first.count == 0 and EZMasterLootDB.plusPlayers.second.count == 1
        and not rollRow("First"),
        "addon award did not complete the roll after a banked duplicate")
    EZMasterLootDB.bankCharacter = oldBank
    GiveMasterLoot = function(slot, index) awards[#awards + 1] = {slot = slot, index = index} end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    resetDrops("restart-corpse", "restart-corpse")
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    candidate = "First"
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-100)")
    rollButton(rollRow("First"), "GIVE").scripts.OnClick()
    EML.StartRoll(1)
    assert(rollRow("First") and rollRow("Second") and visibleText("Main spec"),
        "restarting a roll discarded an unconfirmed award")
    table.remove(drops, 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    EML.StartRoll(1)
    assert(not rollRow("First") and not rollRow("Second") and visibleText("Off spec"),
        "restarting after the first award did not clear old roll entries")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 99 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 70 (1-100)")
    assert(not rollRow("First") and rollRow("Second") and EZMasterLootDB.plusPlayers.first.count == 1,
        "restarting allowed a previous winner to receive another copy or changed standings")
    clock = clock + 5
    eventFrame.scripts.OnUpdate(eventFrame)
    EML.StartRoll(1)
    assert(rollRow("Second") and visibleText("NEXT:") and visibleText("ROLL COMPLETE")
        and EZMasterLootDB.plusPlayers.first.count == 1,
        "a completed roll restarted after a copy was distributed")
    SlashCmdList.EZMASTERLOOT("clear")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    synchronous, immediate = false, false
    resetDrops("corpse-one", "corpse-two")
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    LootFrame.selectedSlot = 2
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 2)
    MasterLooterFrame_SelectLootRecipient(1, "First")
    MasterLooterFrame_GiveMasterLoot()
    table.remove(drops, 2)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 2)
    assert(EZMasterLootDB.history[1].method == "Assigned" and EZMasterLootDB.plusPlayers.first.count == 0
        and rollButton(rollRow("First"), "GIVE"),
        "a matching item from another corpse was linked to the tracked roll")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    SlashCmdList.EZMASTERLOOT("clear")

    resetDrops(nil, nil)
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    candidate = "First"
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-99)")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-99)")
    rollButton(rollRow("First"), "GIVE").scripts.OnClick()
    table.remove(drops, 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(rollRow("Second") and not rollButton(rollRow("Second"), "GIVE"),
        "a duplicate with an unknown source was automatically attached")
    lootRow("Duplicate Sword").scripts.OnClick(lootRow("Duplicate Sword"), "LeftButton")
    actionButton("ATTACH ROLL").scripts.OnClick()
    actionButton("CONFIRM ATTACH").scripts.OnClick()
    assert(rollButton(rollRow("First"), "WON") and rollButton(rollRow("Second"), "GIVE"),
        "manually attaching an uncertain copy lost the first winner")
    candidate = "Second"
    rollButton(rollRow("Second"), "GIVE").scripts.OnClick()
    table.remove(drops, 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(#EZMasterLootDB.history == 2 and EZMasterLootDB.history[1].method == "OS"
        and not EZMasterLootDB.plusPlayers.first and not EZMasterLootDB.plusPlayers.second,
        "OS duplicate awards changed standings or failed to save history")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    resetDrops("os-corpse", "os-corpse")
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    LootFrame.selectedSlot = 2
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-99)")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-99)")
    clock = clock + 5
    eventFrame.scripts.OnUpdate(eventFrame)
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 2)
    MasterLooterFrame_SelectLootRecipient(1, "Outsider")
    MasterLooterFrame_GiveMasterLoot()
    EML.StartRoll(1)
    assert(rollRow("First") and visibleText("Off spec") and visibleText("ROLL COMPLETE")
        and #EZMasterLootDB.history == 0, "a completed roll restarted during a pending native assignment")
    table.remove(drops, 2)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 2)
    assert(EZMasterLootDB.history[1].method == "Assigned" and not EZMasterLootDB.plusPlayers.outsider
        and rollButton(rollRow("First"), "GIVE"),
        "native assignment to a nonparticipant was mislabeled or removed the remaining roll")
    EML.StartRoll(1)
    assert(rollRow("First") and visibleText("NEXT:") and visibleText("ROLL COMPLETE"),
        "a completed roll restarted after a native assignment to a nonparticipant")
    LootFrame.selectedSlot, synchronous, immediate = 1, true, true
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "First")
    assert(#EZMasterLootDB.history == 2 and EZMasterLootDB.history[1].method == "OS"
        and not EZMasterLootDB.plusPlayers.first and not rollRow("Second"),
        "native OS assignment changed standings or failed to finish the duplicate roll")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    synchronous, immediate = false, false

    resetDrops(nil, nil)
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    LootFrame.selectedSlot = 2
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-99)")
    clock = clock + 5
    eventFrame.scripts.OnUpdate(eventFrame)
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 2)
    MasterLooterFrame_SelectLootRecipient(1, "Outsider")
    MasterLooterFrame_GiveMasterLoot()
    table.remove(drops, 2)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 2)
    EML.StartRoll(1)
    assert(rollRow("First") and visibleText("Off spec") and visibleText("ROLL COMPLETE")
        and EZMasterLootDB.history[1].method == "Assigned",
        "an ambiguous duplicate assignment incorrectly allowed a completed roll to restart")
    SlashCmdList.EZMASTERLOOT("clear")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    resetDrops("failure-corpse", "failure-corpse")
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    candidate = "First"
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-100)")
    drops[1].source = "different-failure-corpse"
    local priorAwards = #awards
    rollButton(rollRow("First"), "GIVE").scripts.OnClick()
    assert(#awards == priorAwards and #EZMasterLootDB.history == 0,
        "an addon award used a loot slot whose source changed")
    drops[1].source = "failure-corpse"
    EZMasterLootDB.confirmAwards = true
    rollButton(rollRow("First"), "GIVE").scripts.OnClick()
    window.awardConfirmation.cancel.scripts.OnClick()
    assert(#EZMasterLootDB.history == 0 and #drops == 2 and rollButton(rollRow("First"), "GIVE"),
        "canceling a duplicate award changed the roll or history")
    EZMasterLootDB.confirmAwards = false
    GiveMasterLoot = function() error("blocked duplicate") end
    rollButton(rollRow("First"), "GIVE").scripts.OnClick()
    assert(#EZMasterLootDB.history == 0 and rollButton(rollRow("First"), "GIVE"),
        "a failed duplicate award changed history or marked the recipient")
    GiveMasterLoot = function(slot, index) awards[#awards + 1] = {slot = slot, index = index} end
    rollButton(rollRow("First"), "GIVE").scripts.OnClick()
    clock = clock + 11
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#EZMasterLootDB.history == 0 and EZMasterLootDB.plusPlayers.first.count == 0
        and rollRow("First") and not rollButton(rollRow("First"), "GIVE"),
        "timed-out duplicate award changed records or remained linked without verification")
    SlashCmdList.EZMASTERLOOT("clear")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    resetDrops("shift-corpse", "shift-corpse")
    table.insert(drops, 1, {name = "Other Item", link = "|Hitem:5200|h[Other Item]|h", source = "shift-corpse"})
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(2)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    rollButton(rollRow("First"), "GIVE").scripts.OnClick()
    table.remove(drops, 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 2)
    assert(#EZMasterLootDB.history == 0 and EZMasterLootDB.plusPlayers.first.count == 0
        and rollRow("First") and not rollButton(rollRow("First"), "GIVE"),
        "a shifted pending slot was misattributed or kept linked without verification")
    SlashCmdList.EZMASTERLOOT("clear")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    resetDrops(nil, nil)
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    clock = clock + 5
    eventFrame.scripts.OnUpdate(eventFrame)
    EML.StartRoll(2)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-100)")
    candidate = "First"
    rollButton(rollRow("First"), "GIVE").scripts.OnClick()
    table.remove(drops, 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(not rollRow("First") and rollRow("Second") and not rollButton(rollRow("Second"), "GIVE"),
        "compaction merged separately started duplicate rolls")
    SlashCmdList.EZMASTERLOOT("clear")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    nativeSelectBody, nativeGiveBody = nil, nil

    -- Three identical tier tokens between two other drops. A looted slot may be left empty
    -- or the later items may shift down, so both layouts must award the next physical copy.
    local function drop(name, id)
        return {name = name, source = "boss-corpse", link = "|cffa335ee|Hitem:" .. id .. ":0:0:0|h[" .. name .. "]|h|r"}
    end
    GetLootSlotInfo = function(slot)
        if drops[slot].link then return "test-icon", drops[slot].name, nil, nil, 3 end
    end
    local function topCard()
        for _, frame in ipairs(frames) do
            if frame.kind == "Button" and frame.selection and isVisible(frame)
                and frame.selection.shown and frame.point[3] > -40 then return frame.text.label end
        end
        return ""
    end
    local function roll(slot, ...)
        EML.StartRoll(slot)
        for index, name in ipairs({...}) do
            eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", name .. " rolls " .. (91 - index) .. " (1-100)")
        end
        clock = clock + 5
        eventFrame.scripts.OnUpdate(eventFrame)
    end
    for _, shifts in ipairs({true, false}) do
        EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
        drops = {drop("Other Axe", 5201), drop("Tier Token", 5200), drop("Tier Token", 5200),
            drop("Tier Token", 5200), drop("Other Ring", 5202)}
        local tokens = 3
        local function give(name)
            candidate = name
            local before = #awards
            rollButton(rollRow(name), "GIVE").scripts.OnClick()
            local slot = awards[#awards].slot
            assert(#awards == before + 1 and drops[slot] and drops[slot].name == "Tier Token",
                "GIVE did not distribute a token still on the corpse")
            if shifts then table.remove(drops, slot) else drops[slot] = {} end
            tokens = tokens - 1
            eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", slot)
        end
        eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
        roll(3, "First", "Second", "Third")
        give("First")
        assert(topCard():find("Tier Token", 1, true) and rollRow("Second"),
            "the token did not stay on top after the first of three was distributed")
        give("Second")
        assert(topCard():find("Tier Token", 1, true) and rollButton(rollRow("Third"), "GIVE"),
            "the last token did not stay on top for the third highest roller")
        give("Third")
        assert(tokens == 0 and topCard():find("Other Axe", 1, true) and #EZMasterLootDB.history == 3
            and not rollRow("Third"), "the next item was not selected after the last token")
        SlashCmdList.EZMASTERLOOT("clear")
        eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    end

    GetNumLootItems, GetLootSlotInfo, GetLootSlotLink = original.count, original.info, original.link
    GetLootSourceInfo, C_PartyInfo, UnitIsUnit = original.source, original.party, original.unit
    GiveMasterLoot, GetMasterLootCandidate = original.give, original.candidates
    LootFrame, MasterLooterFrame = original.lootFrame, original.master
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = original.history, original.plus
    EZMasterLootDB.confirmAwards, EZMasterLootDB.rollSeconds, clock = original.confirm, original.seconds, original.clock
end

print("duplicate_loot tests passed")
