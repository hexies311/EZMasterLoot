setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
settings:Hide()
SlashCmdList.EZMASTERLOOT("live")
window:Hide()
setupLiveLoot()

do
    local oldHistory, oldConfirm, oldClock = EZMasterLootDB.history, EZMasterLootDB.confirmAwards, clock
    EZMasterLootDB.history, EZMasterLootDB.confirmAwards, clock = {}, false, 1000
    SlashCmdList.EZMASTERLOOT("test")
    window.lootTab.scripts.OnClick()
    local function coreCount()
        local count = 0
        for _, frame in ipairs(frames) do
            if frame.kind == "Button" and frame.selection and isVisible(frame)
                and frame.text.label:find("Fiery Core", 1, true) then count = count + 1 end
        end
        return count
    end
    assert(coreCount() == 2, "test mode did not provide two identical drops")
    EML.StartRoll(-3)
    clock = clock + EZMasterLootDB.rollSeconds
    eventFrame.scripts.OnUpdate(eventFrame)
    EML.StartRoll(-4)
    assert(coreCount() == 2 and #EZMasterLootDB.history == 0 and visibleText("Off spec")
        and visibleText("ACTIVE ROLL"), "test mode could not restart an undistributed completed roll")
    SlashCmdList.EZMASTERLOOT("clear")
    EML.StartRoll(-3)
    clock = clock + EZMasterLootDB.rollSeconds
    eventFrame.scripts.OnUpdate(eventFrame)
    local staleGive = rollButton(rollRow("TestPlayerA"), "GIVE").scripts.OnClick
    staleGive()
    assert(coreCount() == 1 and #EZMasterLootDB.history == 1 and rollRow("TestPlayerB")
        and rollButton(rollRow("TestPlayerA"), "WON") and rollButton(rollRow("TestPlayerB"), "GIVE")
        and visibleText("NEXT:"),
        "first simulated award did not retain the roll and mark its winner")
    -- The selected card stays on the remaining copy, above the other items.
    local function topCard()
        for _, frame in ipairs(frames) do
            if frame.kind == "Button" and frame.selection and isVisible(frame)
                and frame.selection.shown and frame.point[3] > -40 then return frame.text.label end
        end
    end
    assert(topCard() and topCard():find("Fiery Core", 1, true), "the remaining copy did not stay on top")
    staleGive()
    assert(coreCount() == 1 and #EZMasterLootDB.history == 1,
        "stale simulated award distributed the same copy twice")
    rollButton(rollRow("TestPlayerB"), "GIVE").scripts.OnClick()
    assert(topCard() and topCard():find("Thunderfury", 1, true) and not visibleText("Test loot"),
        "the next item was not selected after the current one was distributed")
    assert(coreCount() == 0 and not rollRow("TestPlayerA") and #EZMasterLootDB.history == 2
        and EZMasterLootDB.history[1].recipient == "TestPlayerB"
        and EZMasterLootDB.history[2].recipient == "TestPlayerA"
        and #EZMasterLootDB.history[1].rollHistory.entries == 4,
        "second simulated award did not clear the roll or preserve history")
    window.plusTab.scripts.OnClick()
    assert(statusRow("TestPlayerA").plus.label == "+1" and statusRow("TestPlayerB").plus.label == "+1",
        "simulated duplicate MS awards did not update both standings")
    SlashCmdList.EZMASTERLOOT("live")
    EZMasterLootDB.history, EZMasterLootDB.confirmAwards, clock = oldHistory, oldConfirm, oldClock
end

print("test_duplicate_awards tests passed")
