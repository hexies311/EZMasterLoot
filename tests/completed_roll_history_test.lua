setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
settings.closeButton.scripts.OnClick()
EZMasterLootDB.confirmAwards = false

SlashCmdList.EZMASTERLOOT("live")
setupLiveLoot()

local finishedAward
do
    local oldHistory, oldSeconds = EZMasterLootDB.history, EZMasterLootDB.rollSeconds
    EZMasterLootDB.history = {}
    EZMasterLootDB.rollSeconds = 2
    SlashCmdList.EZMASTERLOOT("test")
    window.lootTab.scripts.OnClick()
    clock = 2000
    EML.StartRoll(-1, "MS")
    window.plusTab.scripts.OnClick()
    rollButton(statusRow("TestPlayerA"), "+").scripts.OnClick()
    window.lootTab.scripts.OnClick()
    clock = 2002
    eventFrame.scripts.OnUpdate(eventFrame)
    window.plusTab.scripts.OnClick()
    rollButton(statusRow("TestPlayerA"), "+").scripts.OnClick()
    window.lootTab.scripts.OnClick()
    rollButton(rollRow("TestPlayerA"), "GIVE").scripts.OnClick()
    finishedAward = EZMasterLootDB.history[1]
    local snapshot = finishedAward and finishedAward.rollHistory
    assert(snapshot and snapshot.finished and snapshot.kind == "MS" and not snapshot.trackingInterrupted
        and #snapshot.entries == 4 and snapshot.entries[1].name == "TestPlayerB"
        and snapshot.entries[4].name == "TestPlayerA" and snapshot.entries[4].plus == 1,
        "completed roll did not preserve the frozen order and +1 values")
    local livePlayers = EZMasterLootDB.plusPlayers
    local livePlayer = livePlayers.testplayera
    window.plusTab.scripts.OnClick()
    statusRow("TestPlayerA").deleteButton.scripts.OnClick()
    actionButton("DELETE").scripts.OnClick()
    assert(not statusRow("TestPlayerA") and EZMasterLootDB.plusPlayers == livePlayers
        and livePlayers.testplayera == livePlayer and EZMasterLootDB.history[1] == finishedAward,
        "test-mode deletion changed live standings or history")
    statusRow("TestPlayerB").deleteButton.scripts.OnClick()
    local staleTestDelete = actionButton("DELETE").scripts.OnClick
    EZMasterLootDB.history, EZMasterLootDB.rollSeconds = oldHistory, oldSeconds
    SlashCmdList.EZMASTERLOOT("live")
    staleTestDelete()
    assert(EZMasterLootDB.plusPlayers == livePlayers and livePlayers.testplayera == livePlayer,
        "mode switching allowed a stale test-mode deletion")
    table.insert(EZMasterLootDB.history, 1, finishedAward)
end

print("completed_roll_history tests passed")
