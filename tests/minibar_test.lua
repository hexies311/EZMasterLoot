setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
do
    local bar = named.EZMasterLootActiveRollBar
    assert(window.shown and not bar.shown and window.closeButton.icon.texture:find("collapse.tga", 1, true),
        "the Minibar stayed visible while the full window was open")
    window.closeButton.scripts.OnClick()
    assert(not window.shown and bar.shown, "minimizing did not bring the Minibar back")
    settings.closeButton.scripts.OnClick()
    bar.settingsButton.scripts.OnClick()
    assert(settings.shown and bar.shown and not window.shown, "Minibar settings shortcut expanded the window")
    bar:SetScale(0.8)
    bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 500, 600)
    bar.openButton.scripts.OnClick()
    assert(window.shown and not bar.shown and window.point[4] == 400 and window.point[5] == 480,
        "the window did not expand from the Minibar's position")
    window:Hide()
    assert(bar.shown, "hiding the window did not resume the Minibar")
    bar:SetScale(1)
end
do
    local bar, oldClock = named.EZMasterLootActiveRollBar, clock
    local oldName, oldClass, oldRaid, oldCount, oldColors = UnitName, UnitClass, IsInRaid, GetNumSubgroupMembers, RAID_CLASS_COLORS
    UnitName = function(unit) if unit == "player" then return "TestPlayerA" end end
    UnitClass = function(unit) if unit == "player" then return "Mage", "MAGE" end end
    IsInRaid = function() return false end
    GetNumSubgroupMembers = function() return 0 end
    RAID_CLASS_COLORS = {MAGE = {r = 0.2, g = 0.7, b = 1}}
    assert(bar and bar.shown and bar.title.label == "|cffffc66dEZ|rMasterLoot"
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
    EML.StartRoll(-1)
    assert(not bar.shown, "starting a roll reopened the disabled bar")
    settings.activeRollBarButton.scripts.OnClick()
    assert(bar.shown and bar.row.shown and bar.row.item.label:find("Thunderfury", 1, true)
        and bar.row.item.label:find("[TEST]", 1, true) and bar.row.spec.label == "MS"
        and bar.row.timer.label == "10" and bar.row.leader.label:find("TestPlayerA", 1, true)
        and bar.row.leader.label:find("|cff33b3ffTestPlayerA|r", 1, true)
        and bar.height <= 67,
        "re-enabling the bar did not display the running test roll")
    assert(bar.row.icon.texture == "Interface\\Icons\\INV_Sword_39" and bar.row.progress.width == 200,
        "active Minibar did not show the item icon and full countdown")
    bar.row.scripts.OnEnter(bar.row)
    assert(GameTooltip.shown
        and (GameTooltip.link or GameTooltip.label):find("Thunderfury", 1, true),
        "hovering the Minibar card did not show its item")
    bar.row.scripts.OnLeave(bar.row)
    assert(not GameTooltip.shown, "leaving the Minibar card left the item tooltip open")
    bar.row.scripts.OnEnter(bar.row)
    bar.row.scripts.OnHide(bar.row)
    assert(not GameTooltip.shown, "a hidden Minibar card left the item tooltip open")
    assert(bar.row.slideIn.playCount == 1, "new active item did not slide in")
    window:Hide()
    clock = oldClock + 0.5
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(math.abs(bar.row.progress.width - 190) < 0.001 and bar.row.timer.label == "10",
        "Minibar progress did not update smoothly while the main window was hidden")
    clock = oldClock + 1
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(not window.shown and bar.shown and bar.row.timer.label == "9",
        "active-roll timer stopped while the main window was hidden")
    assert(bar.row.slideIn.playCount == 1, "timer refresh replayed the item slide")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestTie rolls 96 (1-100)")
    assert(bar.row.leader.label:find("Tied lead (2)", 1, true), "active-roll bar did not report a tied leader")
    clock = oldClock + 7.5
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(math.abs(bar.row.progress.width - 50) < 0.001 and math.abs(bar.row.progress.color[2] - 0.28) < 0.001
        and math.abs(bar.row.progress.alpha - 0.55) < 0.001,
        "Minibar progress did not show the urgent countdown color and pulse")
    clock = oldClock + EZMasterLootDB.rollSeconds
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(bar.shown and not bar.row.shown and not window.shown and bar.resultRows[1].shown
        and bar.resultRows[1].icon.texture == "Interface\\Icons\\INV_Sword_39"
        and bar.resultRows[1].winner.label:find("Tie:", 1, true)
        and bar.resultRows[1].winner.label:find("|cff33b3ffTestPlayerA|r", 1, true)
        and bar.resultRows[1].winner.label:find("TestTie", 1, true),
        "completed tied roll did not show the announced winners")
    assert(not bar.resultRows[1].slideIn.playCount and bar.resultRows[1].point[5] == -3,
        "the visible roll replayed its entrance or moved when it completed")
    assert(not bar.resultRows[1].check.shown, "a roll winner was marked as awarded")
    settings.activeRollBarButton.scripts.OnClick()
    assert(not bar.shown, "disabling the bar did not hide a completed result")
    settings.activeRollBarButton.scripts.OnClick()
    assert(bar.shown and bar.resultRows[1].shown and not bar.resultRows[1].slideIn.playCount,
        "re-enabling the bar lost or replayed an unexpired result")
    EZMasterLootDB.rollSeconds = 1
    EML.StartRoll(-2)
    assert(bar.row.shown and bar.row.icon.texture == "Interface\\Icons\\INV_Sword_25"
        and bar.row.progress.width == 200 and bar.resultRows[1].shown
        and bar.resultRows[1].icon.texture == "Interface\\Icons\\INV_Sword_39" and bar.height == 110,
        "a new roll hid the previous result")
    assert(bar.row.slideIn.playCount == 2 and not bar.resultRows[1].slideIn.playCount,
        "a new roll did not slide in independently of the previous result")
    clock = clock + 1
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(not bar.row.shown and bar.resultRows[1].shown and bar.resultRows[2].shown
        and bar.resultRows[1].icon.texture == "Interface\\Icons\\INV_Sword_25"
        and bar.resultRows[1].winner.label:find("Winner:", 1, true)
        and bar.resultRows[1].winner.label:find("|cff33b3ffTestPlayerA|r", 1, true)
        and bar.resultRows[2].icon.texture == "Interface\\Icons\\INV_Sword_39",
        "overlapping results or the winner were not displayed")
    assert(not bar.resultRows[1].slideIn.playCount and bar.resultRows[1].point[5] == -3,
        "newly completed result replayed its entrance or moved")
    clock = oldClock + 15
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(bar.resultRows[1].shown and bar.resultRows[2].shown
        and bar.resultRows[2].fadeOut.playing and bar.resultRows[2].fadeOut.playCount == 1
        and not bar.resultRows[1].fadeOut.playing,
        "expired result did not fade independently")
    bar.resultRows[2].fadeOut:Finish()
    EML.Refresh()
    assert(bar.resultRows[2].fadeOut.playCount == 1 and bar.resultRows[2].alpha == 0,
        "refresh restarted the result fade or made it visible after finishing")
    clock = oldClock + 15.26
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(bar.resultRows[1].shown and not bar.resultRows[2].shown and not window.shown
        and bar.resultRows[1].winner.label:find("Winner:", 1, true),
        "the first result did not expire independently with the window hidden")
    assert(not bar.resultRows[1].slideIn.playCount, "repositioning an existing result replayed its slide")
    clock = oldClock + 16
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(bar.resultRows[1].shown and bar.resultRows[1].fadeOut.playing,
        "last completed result disappeared without fading")
    bar.resultRows[1].fadeOut:Finish()
    assert(bar.resultRows[1].alpha == 0, "finished result fade did not retain zero alpha")
    clock = oldClock + 16.26
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(not bar.resultRows[1].shown and bar.height == 24,
        "the last result did not expire while idle")
    SlashCmdList.EZMASTERLOOT("clear")
    SlashCmdList.EZMASTERLOOT("clear")
    EML.StartRoll(-1)
    SlashCmdList.EZMASTERLOOT("clear")
    assert(bar.row.shown and bar.row.fadeOut.playing, "cleared active item did not fade")
    bar.row.fadeOut:Finish()
    EML.StartRoll(-2)
    assert(bar.row.shown and bar.row.alpha == 1 and not bar.row.fadeOut.playing and not bar.row.fadeUntil
        and bar.row.icon.texture == "Interface\\Icons\\INV_Sword_25",
        "a new roll did not replace the fading item")
    SlashCmdList.EZMASTERLOOT("clear")
    clock = clock + 0.26
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(not bar.row.shown and bar.height == 24, "cleared active item did not finish fading")
    EML.StartRoll(-1)
    SlashCmdList.EZMASTERLOOT("clear")
    settings.activeRollBarButton.scripts.OnClick()
    clock = clock + 0.26
    eventFrame.scripts.OnUpdate(eventFrame)
    settings.activeRollBarButton.scripts.OnClick()
    assert(bar.shown and not bar.row.shown and bar.height == 24,
        "re-enabling the Minibar revived a cleared item")
    EML.StartRoll(-1)
    window:Show()
    local interrupted = countdownBar().rollSession
    interrupted.awarded = {testplayera = true}
    interrupted.trackingInterrupted = true
    interrupted.icon = nil
    window:Hide()
    EML.Refresh()
    assert(bar.row.leader.label:find("Tracking interrupted", 1, true)
        and bar.row.icon.texture == "Interface\\Icons\\INV_Misc_QuestionMark",
        "interrupted tracking or missing item icon was not shown on the bar")
    clock = clock + 1
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(bar.resultRows[1].alpha == 1 and bar.resultRows[1].winner.label:find("Verify:", 1, true)
        and bar.resultRows[1].icon.texture == "Interface\\Icons\\INV_Misc_QuestionMark"
        and bar.resultRows[1].winner.label:find("TestPlayerA", 1, true),
        "interrupted result did not flag the announced winner, including already-awarded winners")
    SlashCmdList.EZMASTERLOOT("clear")
    EML.StartRoll(-2)
    window:Show()
    for _, name in ipairs({"TestPlayerA", "TestPlayerB", "TestPlayerC", "TestPlayerD"}) do
        rollRow(name).deleteButton.scripts.OnClick()
    end
    window:Hide()
    clock = clock + 1
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(bar.resultRows[1].shown and bar.resultRows[1].winner.label:find("No rolls received", 1, true),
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

do
    local bar = named.EZMasterLootActiveRollBar
    window:Hide()
    clock = 100
    eventFrame.scripts.OnUpdate(eventFrame)
    settings.activeRollBarButton.scripts.OnClick()
    EZMasterLootDB.rollSeconds = 1
    EML.StartRoll(-1)
    clock = 101
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(not bar.shown, "disabled Minibar opened for a completed roll")
    settings.activeRollBarButton.scripts.OnClick()
    assert(bar.resultRows[1].shown and bar.resultRows[1].slideIn.playCount == 1,
        "result unseen while the Minibar was disabled did not slide in when enabled")
end

print("minibar tests passed")
