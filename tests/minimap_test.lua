setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

do
    local minimap = named.EZMasterLootMinimapButton
    assert(minimap and minimap.parent == Minimap
        and minimap.clicks[1] == "LeftButtonUp" and minimap.clicks[2] == "RightButtonUp",
        "minimap button was not registered for both clicks")
    window:Hide()
    minimap.scripts.OnClick(minimap, "LeftButton")
    assert(window.shown, "left-clicking the minimap button did not show the addon")
    local emptyLoot = visibleText("No lootable items currently detected.")
    assert(emptyLoot and emptyLoot.label:find("Open a loot window.", 1, true)
        and emptyLoot.fontObject == "GameFontHighlightSmall"
        and emptyLoot.label:find("|cff9ba1ad", 1, true) and emptyLoot:GetStringWidth() <= 365,
        "empty loot state did not provide a muted next step")

    minimap.scripts.OnClick(minimap, "RightButton")
    local menu = minimap.menu
    assert(menu.shown and menu.testButton.text.label == "TEST MODE  OFF"
        and menu.liveButton.text.label == "LIVE MODE  ON", "live mode was not shown in the menu")
    local oldGetNumLootItems, scans = GetNumLootItems, 0
    GetNumLootItems = function() scans = scans + 1; return 0 end
    menu.liveButton.scripts.OnClick()
    GetNumLootItems = oldGetNumLootItems
    assert(not menu.shown and scans == 0, "selecting the active live mode reset loot or left the menu open")

    minimap.scripts.OnClick(minimap, "RightButton")
    menu.testButton.scripts.OnClick()
    assert(not menu.shown and visibleText("Thunderfury"), "test mode did not load from the menu")
    EML.StartRoll(-1, "MS")
    assert(visibleText("ACTIVE ROLL"), "test roll did not start")
    minimap.scripts.OnClick(minimap, "RightButton")
    assert(menu.testButton.text.label == "TEST MODE  ON" and menu.liveButton.text.label == "LIVE MODE  OFF",
        "test mode was not shown in the menu")
    menu.testButton.scripts.OnClick()
    assert(visibleText("ACTIVE ROLL") and rollRow("TestPlayerA"),
        "selecting the active test mode reset the roll")
    minimap.scripts.OnClick(minimap, "RightButton")
    menu.liveButton.scripts.OnClick()
    assert(not menu.shown and visibleText("Thunderfury") and visibleText("ACTIVE ROLL"),
        "changing modes discarded an unresolved roll")
    actionButton("RESET").scripts.OnClick()
    minimap.scripts.OnClick(minimap, "RightButton")
    menu.liveButton.scripts.OnClick()
    assert(not menu.shown and not visibleText("Thunderfury") and not visibleText("ACTIVE ROLL"),
        "live mode did not clear simulated loot after resetting the roll")

    minimap.scripts.OnClick(minimap, "RightButton")
    minimap.scripts.OnClick(minimap, "RightButton")
    assert(not menu.shown, "right-clicking again did not close the menu")
    minimap.scripts.OnClick(minimap, "RightButton")
    menu.mouseOver = true
    mouseDown = true
    menu.scripts.OnUpdate(menu)
    assert(menu.shown, "clicking inside the menu closed it before selecting a mode")
    mouseDown, menu.mouseOver = false, false
    menu.scripts.OnUpdate(menu)
    mouseDown = true
    menu.scripts.OnUpdate(menu)
    mouseDown = false
    assert(not menu.shown, "clicking outside the menu did not close it")
    minimap.scripts.OnClick(minimap, "RightButton")
    window:Hide()
    minimap.scripts.OnClick(minimap, "LeftButton")
    assert(window.shown and not menu.shown, "left-click did not show the addon and close the menu")
end

print("minimap tests passed")
