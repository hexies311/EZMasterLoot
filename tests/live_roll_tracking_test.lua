setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
settings:Hide()
SlashCmdList.EZMASTERLOOT("live")
window:Hide()
setupLiveLoot()

do
    local original = {count = GetNumLootItems, info = GetLootSlotInfo, link = GetLootSlotLink,
        source = GetLootSourceInfo, party = C_PartyInfo, unit = UnitIsUnit, secret = issecretvalue,
        give = GiveMasterLoot, candidates = GetMasterLootCandidate, confirm = EZMasterLootDB.confirmAwards,
        history = EZMasterLootDB.history, plus = EZMasterLootDB.plusPlayers,
        clock = clock, seconds = EZMasterLootDB.rollSeconds}
    local sword = "|cffa335ee|Hitem:100:0:0:0|h[Roll Sword]|h|r"
    local other = "|cff0070dd|Hitem:200:0:0:0|h[Other Item]|h|r"
    local drops = {
        {name = "Roll Sword", link = sword, source = "corpse-A"},
        {name = "Other Item", link = other, source = "corpse-A"},
    }
    GetNumLootItems = function() return #drops end
    GetLootSlotInfo = function(slot) return "test-icon", drops[slot].name, nil, nil, 3 end
    GetLootSlotLink = function(slot) return drops[slot].link end
    GetLootSourceInfo = function(slot) return drops[slot].source, 1 end
    C_PartyInfo = {GetLootMethod = function() return "master", 0 end}
    UnitIsUnit = function() return true end
    local awards, candidate = {}, "Third"
    GetMasterLootCandidate = function(_, index) if index == 1 then return candidate end end
    GiveMasterLoot = function(slot, index) awards[#awards + 1] = {slot = slot, index = index} end
    EZMasterLootDB.confirmAwards, EZMasterLootDB.history, EZMasterLootDB.plusPlayers = false, {}, {}
    EZMasterLootDB.rollSeconds = 10
    clock = 0
    SlashCmdList.EZMASTERLOOT("test")
    SlashCmdList.EZMASTERLOOT("live")
    window.lootTab.scripts.OnClick()
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 70 (1-100)")
    local staleGive = rollButton(rollRow("First"), "GIVE").scripts.OnClick
    lootRow("Other Item").scripts.OnClick(lootRow("Other Item"), "LeftButton")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-100)")
    assert(rollRow("Second"), "changing selected items stopped live roll tracking")
    drops = {}
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Third rolls 90 (1-100)")
    assert(not window.shown, "closing loot with an active roll did not close the window")
    clock = 5
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(not window.shown, "the running roll reopened the closed window")
    assert(named.EZMasterLootActiveRollBar.shown and named.EZMasterLootActiveRollBar.row.shown
        and named.EZMasterLootActiveRollBar.row.item.label:find("Roll Sword", 1, true)
        and named.EZMasterLootActiveRollBar.row.icon.texture == "test-icon"
        and named.EZMasterLootActiveRollBar.row.progress.width == 100
        and named.EZMasterLootActiveRollBar.row.timer.label == "5"
        and named.EZMasterLootActiveRollBar.row.spec.label == "MS"
        and named.EZMasterLootActiveRollBar.row.leader.label == "Third  |cffffffff90|r",
        "active-roll bar did not track live rolls after looting closed")
    SlashCmdList.EZMASTERLOOT("")
    assert(window.shown and rollRow("Third") and not rollButton(rollRow("First"), "GIVE"),
        "a hidden roll lost entries or allowed an unlinked award")
    assert(isVisible(rollRow("Third").deleteButton),
        "unlinked roll entry did not retain its trash control")
    staleGive()
    assert(#awards == 0, "a stale award button awarded loot after closing the corpse")
    assert(visibleText("ACTIVE ROLL") and rollSeconds(5), "the roll timer stopped while loot was closed")

    drops = {{name = "Roll Sword", link = sword, source = "corpse-B"}}
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    lootRow("Roll Sword").scripts.OnClick(lootRow("Roll Sword"), "LeftButton")
    assert(not rollButton(rollRow("First"), "GIVE") and not actionButton("ATTACH ROLL"),
        "a matching item on a different known corpse was attachable")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    drops = {
        {name = "Other Item", link = other, source = "corpse-A"},
        {name = "Roll Sword", link = sword, source = "corpse-A"},
    }
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(rollRow("First") and rollRow("Third") and rollButton(rollRow("First"), "GIVE"),
        "reopening the original corpse did not restore the roll at its new slot")
    staleGive()
    assert(#awards == 0, "a stale award control survived reattachment")
    clock = 10
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(visibleText("ROLL COMPLETE") and rollRow("Third"), "reopened roll did not finish normally")
    window:Hide()
    assert(not named.EZMasterLootActiveRollBar.row.shown, "finished live roll remained on the active-roll bar")
    window:Show()
    rollButton(rollRow("Third"), "GIVE").scripts.OnClick()
    assert(#awards == 1 and awards[1].slot == 2 and awards[1].index == 1,
        "reattached roll did not award the verified current slot")
    drops[2] = nil
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 2)
    assert(EZMasterLootDB.plusPlayers.third.count == 1, "reattached MS award was not confirmed")

    local restricted = {}
    issecretvalue = function(value) return value == restricted end
    drops = {{name = "Roll Sword", link = sword, source = restricted}}
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Manual rolls 55 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(rollRow("Manual") and not rollButton(rollRow("Manual"), "GIVE"),
        "a restricted source was attached without confirmation")
    lootRow("Roll Sword").scripts.OnClick(lootRow("Roll Sword"), "LeftButton")
    actionButton("ATTACH ROLL").scripts.OnClick()
    local staleConfirm = actionButton("CONFIRM ATTACH").scripts.OnClick
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    staleConfirm()
    assert(not rollButton(rollRow("Manual"), "GIVE"), "stale confirmation attached a different loot window")
    lootRow("Roll Sword").scripts.OnClick(lootRow("Roll Sword"), "LeftButton")
    actionButton("ATTACH ROLL").scripts.OnClick()
    actionButton("CONFIRM ATTACH").scripts.OnClick()
    assert(rollButton(rollRow("Manual"), "GIVE"), "confirming the matching item did not enable awards")
    candidate = "Manual"
    rollButton(rollRow("Manual"), "GIVE").scripts.OnClick()
    assert(#awards == 2 and awards[2].slot == 1 and awards[2].index == 1,
        "manually confirmed roll did not award the selected slot")

    drops = {
        {name = "Roll Sword", link = sword, source = "corpse-C"},
        {name = "Roll Sword", link = sword, source = "corpse-C"},
    }
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Duplicate rolls 75 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    drops = {{name = "Roll Sword", link = sword, source = "corpse-C"}}
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(rollRow("Duplicate") and not rollButton(rollRow("Duplicate"), "GIVE"),
        "an ambiguous duplicate was automatically attached")
    SlashCmdList.EZMASTERLOOT("clear")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    drops = {
        {name = "Other Item", link = other, source = "corpse-D"},
        {name = "Roll Sword", link = sword, source = "corpse-D"},
    }
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(2)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Compacted rolls 60 (1-100)")
    drops = {{name = "Roll Sword", link = sword, source = "corpse-D"}}
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(rollRow("Compacted") and rollButton(rollRow("Compacted"), "GIVE"),
        "clearing an unrelated slot lost the roll when loot slots moved")
    candidate = "Compacted"
    rollButton(rollRow("Compacted"), "GIVE").scripts.OnClick()
    assert(#awards == 3 and awards[3].slot == 1, "moved loot was awarded from the wrong slot")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    drops = {
        {name = "Roll Sword", link = sword, source = "corpse-E"},
        {name = "Other Item", link = other, source = "corpse-E"},
    }
    clock, EZMasterLootDB.rollSeconds = 100, 5
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Alpha rolls 80 (1-100)")
    EML.StartRoll(2)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "StillFirst rolls 70 (1-100)")
    assert(rollRow("Alpha") and rollRow("StillFirst") and not rollRow("Beta"),
        "starting another roll interrupted the current timer")
    clock = 105
    eventFrame.scripts.OnUpdate(eventFrame)
    EML.StartRoll(2)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Beta rolls 90 (1-100)")
    assert(rollRow("Alpha") and rollRow("Beta") and visibleText("ROLL COMPLETE") and visibleText("ACTIVE ROLL"),
        "starting the next roll discarded completed results")
    SlashCmdList.EZMASTERLOOT("test")
    assert(rollRow("Alpha") and rollRow("Beta") and not visibleText("Thunderfury"),
        "changing modes discarded retained results")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "WhileClosed rolls 85 (1-100)")
    drops = {
        {name = "Other Item", link = other, source = "corpse-E"},
        {name = "Roll Sword", link = sword, source = "corpse-E"},
    }
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(rollRow("Alpha") and rollRow("Beta") and rollRow("WhileClosed")
        and rollButton(rollRow("Alpha"), "GIVE") and rollButton(rollRow("Beta"), "GIVE"),
        "reopening the corpse did not reattach both roll results")
    candidate = "Alpha"
    local oldAlphaGive = rollButton(rollRow("Alpha"), "GIVE").scripts.OnClick
    oldAlphaGive()
    assert(#awards == 4 and awards[4].slot == 2 and rollRow("Alpha") and rollRow("Beta"),
        "the completed roll was discarded before its slot cleared")
    drops[2] = nil
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 2)
    assert(not rollRow("Alpha") and rollRow("Beta"),
        "distributing one item cleared a different roll")
    oldAlphaGive()
    assert(#awards == 4, "a stale button awarded a retained roll twice")
    cancelRollButton().scripts.OnClick()
    assert(not rollRow("Beta"), "reset did not remove the remaining roll")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    drops = {
        {name = "Roll Sword", link = sword, source = "corpse-F"},
        {name = "Other Item", link = other, source = "corpse-F"},
    }
    clock = 200
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "ResetFirst rolls 70 (1-100)")
    clock = 205
    eventFrame.scripts.OnUpdate(eventFrame)
    EML.StartRoll(2)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "KeepSecond rolls 90 (1-100)")
    actionButton("Clear roll").scripts.OnClick()
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "AfterReset rolls 80 (1-100)")
    assert(not rollRow("ResetFirst") and rollRow("KeepSecond") and rollRow("AfterReset"),
        "resetting a completed roll stopped a different active roll")
    cancelRollButton().scripts.OnClick()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    drops = {
        {name = "Roll Sword", link = sword},
        {name = "Roll Sword", link = sword},
    }
    clock = 300
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "DuplicateOne rolls 60 (1-100)")
    clock = 305
    eventFrame.scripts.OnUpdate(eventFrame)
    EML.StartRoll(2)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "DuplicateTwo rolls 70 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(not rollButton(rollRow("DuplicateOne"), "GIVE") and not rollButton(rollRow("DuplicateTwo"), "GIVE"),
        "ambiguous retained rolls attached automatically")
    local function matchingRows(unlinked)
        local rows = {}
        for _, frame in ipairs(frames) do
            if frame.kind == "Button" and frame.selection and frame.trackingLabel and isVisible(frame)
                and frame.text.label:find("Roll Sword", 1, true) and frame.trackingLabel.shown == unlinked then
                rows[#rows + 1] = frame
            end
        end
        table.sort(rows, function(a, b) return a.point[3] > b.point[3] end)
        return rows
    end
    local actual, unlinked = matchingRows(false), matchingRows(true)
    assert(#actual == 2 and #unlinked == 2, "duplicate roll rows were not displayed separately")
    actual[1].scripts.OnClick(actual[1], "LeftButton")
    itemButtons(matchingRows(true)[1])[1].scripts.OnClick()
    itemButtons(matchingRows(true)[1])[1].scripts.OnClick()
    assert(rollButton(rollRow("DuplicateOne"), "GIVE") and not rollButton(rollRow("DuplicateTwo"), "GIVE"),
        "confirming one duplicate attached the wrong roll")
    assert(not actionButton("ATTACH ROLL"), "a second roll could attach to an occupied slot")
    actual = matchingRows(false)
    actual[2].scripts.OnClick(actual[2], "LeftButton")
    itemButtons(matchingRows(true)[1])[1].scripts.OnClick()
    itemButtons(matchingRows(true)[1])[1].scripts.OnClick()
    assert(rollButton(rollRow("DuplicateOne"), "GIVE") and rollButton(rollRow("DuplicateTwo"), "GIVE"),
        "duplicate rolls could not be attached to distinct slots")
    cancelRollButton().scripts.OnClick()
    cancelRollButton().scripts.OnClick()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    GetNumLootItems, GetLootSlotInfo, GetLootSlotLink = original.count, original.info, original.link
    GetLootSourceInfo, C_PartyInfo, UnitIsUnit, issecretvalue = original.source, original.party, original.unit, original.secret
    GiveMasterLoot, GetMasterLootCandidate = original.give, original.candidates
    EZMasterLootDB.confirmAwards, EZMasterLootDB.history, EZMasterLootDB.plusPlayers = original.confirm, original.history, original.plus
    clock, EZMasterLootDB.rollSeconds = original.clock, original.seconds
end

print("live_roll_tracking tests passed")
