setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
do
    local bar, oldClock = named.EZMasterLootActiveRollBar, clock
    local oldName, oldClass, oldRaid, oldCount, oldColors = UnitName, UnitClass, IsInRaid, GetNumSubgroupMembers, RAID_CLASS_COLORS
    UnitName = function(unit) if unit == "player" then return "TestPlayerA" end end
    UnitClass = function(unit) if unit == "player" then return "Mage", "MAGE" end end
    IsInRaid = function() return false end
    GetNumSubgroupMembers = function() return 0 end
    RAID_CLASS_COLORS = {MAGE = {r = 0.2, g = 0.7, b = 1}}
    assert(bar and bar.shown and bar.title.label == "EZMasterLoot"
        and not bar.row.shown and bar.clamped and bar.parent == UIParent,
        "enabled active-roll bar did not show its movable empty header")
    assert(bar.width <= 260 and bar.height <= 25
        and bar.header.background.color[4] > 0 and bar.header.background.color[4] < 1
        and bar.row.background.color[4] > 0 and bar.row.background.color[4] < 1
        and bar.rulesButton.width == 20 and bar.discordButton.width == 20 and bar.openButton.width == 20
        and bar.rulesButton.icon.texture:find("megaphone.tga", 1, true)
        and bar.discordButton.icon.texture:find("discord.tga", 1, true),
        "active-roll bar is not slim and translucent")
    bar.header.scripts.OnDragStart()
    assert(bar.moving, "active-roll header did not start moving")
    bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 234, 765)
    bar.header.scripts.OnDragStop()
    assert(not bar.moving and EZMasterLootDB.activeRollBarPosition.x == 234
        and EZMasterLootDB.activeRollBarPosition.y == 765,
        "active-roll bar did not save its dragged position")
    assert(bar.resizeGrip.parent == bar.header and bar.openButton.point[4] <= -22,
        "Minibar resize grip overlaps the header shortcuts")
    bar.resizeGrip.scripts.OnMouseDown(bar.resizeGrip, "RightButton")
    assert(not bar.resizeGrip.scripts.OnUpdate, "right-click started resizing the Minibar")
    mouseDown = true
    bar.resizeGrip.scripts.OnMouseDown(bar.resizeGrip, "LeftButton")
    bar.resizeGrip.scripts.OnUpdate()
    assert(bar:GetScale() == 1, "resize click changed the Minibar scale")
    cursorX, cursorY = 100, 50
    bar.resizeGrip.scripts.OnUpdate()
    assert(math.abs(bar:GetScale() - 1.25) < 0.00001
        and math.abs(bar:GetLeft() * bar:GetScale() - 234) < 0.00001
        and math.abs(bar:GetTop() * bar:GetScale() - 765) < 0.00001
        and window:GetScale() == 1 and settings:GetScale() == 1,
        "Minibar resizing moved its anchor or changed the main window")
    cursorX, cursorY = 10000, -10000
    bar.resizeGrip.scripts.OnUpdate()
    assert(bar:GetScale() == 1.5, "Minibar exceeded its maximum scale")
    cursorX, cursorY = -10000, 10000
    bar.resizeGrip.scripts.OnUpdate()
    assert(bar:GetScale() == 0.65, "Minibar exceeded its minimum scale")
    cursorX, cursorY = 150, 100
    bar.resizeGrip.scripts.OnUpdate()
    mouseDown = false
    bar.resizeGrip.scripts.OnUpdate()
    assert(not bar.resizeGrip.scripts.OnUpdate and EZMasterLootDB.activeRollBarScale == 1.25,
        "Minibar scale was not saved when resizing ended")
    bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 1280, 600)
    cursorX, cursorY, mouseDown = 100, 100, true
    bar.resizeGrip.scripts.OnMouseDown(bar.resizeGrip, "LeftButton")
    cursorX = 300
    bar.resizeGrip.scripts.OnUpdate()
    assert(math.abs(bar:GetScale() - 1.28) < 0.00001,
        "Minibar resizing extended beyond the right edge of the screen")
    cursorX = 100
    bar.resizeGrip.scripts.OnUpdate()
    bar.scripts.OnHide(bar)
    assert(not bar.resizeGrip.scripts.OnUpdate and EZMasterLootDB.activeRollBarScale == 1.25,
        "hiding the Minibar did not stop and save resizing")
    mouseDown = false
    cursorX, cursorY = 100, 100
    bar.header.scripts.OnDragStart()
    bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 234, 765)
    bar.header.scripts.OnDragStop()
    settings.activeRollBarButton.scripts.OnClick()
    assert(not bar.shown and not EZMasterLootDB.showActiveRollBar,
        "active-roll bar could not be disabled")
    EML.StartRoll(-1, "MS")
    assert(not bar.shown, "starting a roll reopened the disabled bar")
    settings.activeRollBarButton.scripts.OnClick()
    assert(bar.shown and bar.row.shown and bar.row.item.label:find("Thunderfury", 1, true)
        and bar.row.item.label:find("[TEST]", 1, true) and bar.row.item.label:find("MS", 1, true)
        and bar.row.timer.label == "10s" and bar.row.leader.label:find("TestPlayerA", 1, true)
        and bar.row.leader.label:find("|cff33b3ffTestPlayerA|r", 1, true)
        and bar.height <= 65,
        "re-enabling the bar did not display the running test roll")
    window:Hide()
    clock = oldClock + 1
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(not window.shown and bar.shown and bar.row.timer.label == "9s",
        "active-roll timer stopped while the main window was hidden")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestTie rolls 96 (1-100)")
    assert(bar.row.leader.label:find("Tied lead (2)", 1, true), "active-roll bar did not report a tied leader")
    clock = oldClock + EZMasterLootDB.rollSeconds
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(bar.shown and not bar.row.shown and not window.shown and bar.resultRows[1].shown
        and bar.resultRows[1].winner.label:find("Tie:", 1, true)
        and bar.resultRows[1].winner.label:find("|cff33b3ffTestPlayerA|r", 1, true)
        and bar.resultRows[1].winner.label:find("TestTie", 1, true),
        "completed tied roll did not show the announced winners")
    settings.activeRollBarButton.scripts.OnClick()
    assert(not bar.shown, "disabling the bar did not hide a completed result")
    settings.activeRollBarButton.scripts.OnClick()
    assert(bar.shown and bar.resultRows[1].shown, "re-enabling the bar lost an unexpired result")
    EZMasterLootDB.rollSeconds = 1
    EML.StartRoll(-2, "OS")
    assert(bar.row.shown and bar.resultRows[1].shown and bar.height == 106,
        "a new roll hid the previous result")
    clock = clock + 1
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(not bar.row.shown and bar.resultRows[1].shown and bar.resultRows[2].shown
        and bar.resultRows[2].winner.label:find("Winner:", 1, true)
        and bar.resultRows[2].winner.label:find("|cff33b3ffTestPlayerA|r", 1, true),
        "overlapping results or the winner were not displayed")
    clock = oldClock + 15
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(bar.resultRows[1].shown and not bar.resultRows[2].shown and not window.shown
        and bar.resultRows[1].winner.label:find("Winner:", 1, true),
        "the first result did not expire independently with the window hidden")
    clock = oldClock + 16
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(not bar.resultRows[1].shown and bar.height == 24,
        "the last result did not expire while idle")
    SlashCmdList.EZMASTERLOOT("clear")
    SlashCmdList.EZMASTERLOOT("clear")
    window:Show()
    EML.StartRoll(-1, "MS")
    local interrupted = countdownBar().rollSession
    interrupted.awarded = {testplayera = true}
    interrupted.trackingInterrupted = true
    EML.Refresh()
    assert(bar.row.leader.label:find("Tracking interrupted", 1, true),
        "interrupted tracking was not flagged on the bar")
    clock = clock + 1
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(bar.resultRows[1].winner.label:find("Verify:", 1, true)
        and bar.resultRows[1].winner.label:find("TestPlayerA", 1, true),
        "interrupted result did not flag the announced winner, including already-awarded winners")
    SlashCmdList.EZMASTERLOOT("clear")
    EML.StartRoll(-2, "OS")
    for _, name in ipairs({"TestPlayerA", "TestPlayerB", "TestPlayerC", "TestPlayerD"}) do
        rollRow(name).deleteButton.scripts.OnClick()
    end
    clock = clock + 1
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(bar.resultRows[2].shown and bar.resultRows[2].winner.label:find("No rolls received", 1, true),
        "empty completed roll did not report that no rolls were received")
    SlashCmdList.EZMASTERLOOT("clear")
    window:Hide()
    clock = clock + 5
    eventFrame.scripts.OnUpdate(eventFrame)
    EZMasterLootDB.rollSeconds = 10
    SlashCmdList.EZMASTERLOOT("live")
    SlashCmdList.EZMASTERLOOT("test")
    clock = oldClock
    UnitName, UnitClass, IsInRaid, GetNumSubgroupMembers, RAID_CLASS_COLORS =
        oldName, oldClass, oldRaid, oldCount, oldColors
end

print("minibar tests passed")
