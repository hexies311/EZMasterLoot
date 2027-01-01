setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
settings:Hide()
SlashCmdList.EZMASTERLOOT("live")
window:Hide()
setupLiveLoot()

do
    local oldParty, oldLootFrame = C_PartyInfo, LootFrame
    local oldBank, oldDE, oldHistory, oldConfirm = EZMasterLootDB.bankCharacter,
        EZMasterLootDB.disenchanterCharacter, EZMasterLootDB.history, EZMasterLootDB.confirmAwards
    local oldAwards, oldLink, oldClock = liveAwards, liveItemLink, clock
    local owner = {}
    liveItemLink = "|cffa335ee|Hitem:19019:0:0:0|h[Live Item]|h|r"
    LootFrame = {selectedLootFrame = owner, selectedSlot = 1, selectedItemLink = liveItemLink}
    C_PartyInfo = {GetLootMethod = function() return "master", 0 end}
    EZMasterLootDB.bankCharacter, EZMasterLootDB.disenchanterCharacter = "LivePlayer", "LivePlayer"
    EZMasterLootDB.history, EZMasterLootDB.confirmAwards = {}, true
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    local function buildMenu(menuOwner)
        local root = {buttons = {["Assign Loot"] = true, ["Request Roll"] = true}, labels = {}}
        function root:CreateDivider() self.divider = true end
        function root:CreateButton(label, callback)
            local name = label:match("^|cff%x%x%x%x%x%x(.-)|r$") or label
            self.buttons[name], self.labels[name] = callback, label
        end
        menuModifiers.MENU_GROUP_LOOT(menuOwner, root)
        return root
    end
    local root = buildMenu(owner)
    assert(root.divider and root.buttons["Assign Loot"] and root.buttons["Request Roll"]
        and root.buttons.ROLL and not root.buttons.MS and not root.buttons.OS
        and root.buttons.BANK and root.buttons.DE,
        "default master-loot menu did not retain Blizzard entries and add addon actions")
    assert(root.labels.ROLL == "|cff80d999ROLL|r"
        and root.labels.BANK == "|cffffc76eBANK|r" and root.labels.DE == "|cffc9a3e8DE|r",
        "default master-loot addon actions did not use their matching button colors")
    assert(not buildMenu({}).buttons.ROLL, "addon actions appeared in an unrelated menu")
    C_PartyInfo.GetLootMethod = function() return "group", 0 end
    assert(not buildMenu(owner).buttons.ROLL, "addon actions appeared without master-loot authority")
    C_PartyInfo.GetLootMethod = function() return "master", 0 end
    settings.showOnLootButton.scripts.OnClick()
    settings.showOnMenuRollButton.scripts.OnClick()
    assert(not EZMasterLootDB.showOnMenuRoll and settings.showOnMenuRollButton.text.label == "OFF",
        "opening on default-menu rolls could not be disabled")
    window:Hide()
    root.buttons.ROLL()
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "HiddenMenuRoller rolls 75 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    assert(not window.shown, "default-menu roll opened the window while the setting was disabled")
    root = buildMenu(owner)
    root.buttons.ROLL()
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "HiddenMenuRoller rolls 65 (1-100)")
    assert(not window.shown, "restarting a default-menu roll opened the window while disabled")
    clock = clock + EZMasterLootDB.rollSeconds
    eventFrame.scripts.OnUpdate(eventFrame)
    SlashCmdList.EZMASTERLOOT("")
    window.lootTab.scripts.OnClick()
    assert(window.shown and visibleText("Off spec") and visibleText("ROLL COMPLETE")
        and rollRow("HiddenMenuRoller") and rollRow("HiddenMenuRoller").score.label == "65",
        "hidden default-menu roll did not collect, finish, and retain its result")
    root = buildMenu(owner)
    root.buttons.ROLL()
    assert(window.shown and visibleText("Main spec") and not rollRow("HiddenMenuRoller"),
        "disabled auto-opening hid an already open window or stopped roll restart")
    cancelRollButton().scripts.OnClick()
    settings.showOnMenuRollButton.scripts.OnClick()
    settings.showOnLootButton.scripts.OnClick()
    window:Hide()
    root = buildMenu(owner)
    root.buttons.ROLL()
    assert(window.shown and visibleText("MS") and cancelRollButton(),
        "enabled default-menu roll did not open the window")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "MenuRoller rolls 75 (1-100)")
    root = buildMenu(owner)
    root.buttons.ROLL()
    assert(not rollRow("MenuRoller") and visibleText("Off spec") and visibleText("ACTIVE ROLL"),
        "default menu did not restart the active combined roll")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "MenuRoller rolls 65 (1-100)")
    clock = clock + EZMasterLootDB.rollSeconds
    eventFrame.scripts.OnUpdate(eventFrame)
    root = buildMenu(owner)
    root.buttons.ROLL()
    assert(not rollRow("MenuRoller") and visibleText("Main spec") and visibleText("ACTIVE ROLL"),
        "default menu did not restart a completed, undistributed roll")
    cancelRollButton().scripts.OnClick()
    root = buildMenu(owner)
    root.buttons.ROLL()
    assert(visibleText("Main spec") and visibleText("Off spec") and cancelRollButton(),
        "default menu did not start a combined roll")
    cancelRollButton().scripts.OnClick()
    settings.showOnMenuRollButton.scripts.OnClick()
    window:Hide()
    root = buildMenu(owner)
    root.buttons.BANK()
    local dialog = window.awardConfirmation
    assert(not window.shown and dialog and isVisible(dialog) and dialog.parent == UIParent
        and liveAwards == oldAwards, "BANK did not request visible confirmation without opening the window")
    dialog.cancel.scripts.OnClick()
    assert(not window.shown and not dialog.shown and liveAwards == oldAwards,
        "canceling a hidden-window BANK confirmation awarded loot or opened the window")
    root.buttons.BANK()
    dialog.confirm.scripts.OnClick()
    assert(not window.shown and liveAwards == oldAwards + 1 and EZMasterLootDB.history[1].method == "Bank",
        "default menu BANK did not use the normal award and history flow")
    local result = EML.activeRollBar.resultRows[1]
    assert(result.shown and result.item.label:find("Live Item", 1, true) and result.icon.texture == "test-icon"
        and result.winner.label:find("Award requested: LivePlayer", 1, true) and not window.shown,
        "untracked BANK request was mislabeled, lacked its item, or opened the main window")
    root.buttons.DE()
    assert(not window.shown and isVisible(dialog) and dialog.parent == UIParent and liveAwards == oldAwards + 1,
        "DE did not request visible confirmation without opening the window")
    dialog.confirm.scripts.OnClick()
    assert(not window.shown and liveAwards == oldAwards + 2 and #EZMasterLootDB.history == 2
        and EZMasterLootDB.history[1].method == "Disenchant",
        "default menu DE did not use the normal award and history flow")
    assert(EML.activeRollBar.resultRows[1].winner.label:find("Award requested: LivePlayer", 1, true)
        and EML.activeRollBar.resultRows[2] == result and result.shown,
        "consecutive award requests did not remain as separate Minibar results")

    window:Show()
    root.buttons.BANK()
    assert(window.shown and isVisible(dialog) and dialog.parent == window,
        "an already open window did not retain its normal award confirmation")
    dialog.cancel.scripts.OnClick()
    window:Hide()
    EZMasterLootDB.confirmAwards = false
    root.buttons.BANK()
    root.buttons.DE()
    assert(not window.shown and not dialog.shown and liveAwards == oldAwards + 4
        and #EZMasterLootDB.history == 4 and EZMasterLootDB.history[1].method == "Disenchant"
        and EZMasterLootDB.history[2].method == "Bank",
        "one-click BANK and DE did not award and record loot without opening the window")
    EZMasterLootDB.confirmAwards = true
    local awardsAfterDirect = liveAwards
    settings.showOnMenuRollButton.scripts.OnClick()
    root = buildMenu(owner)
    root.buttons.DE()
    assert(not window.shown and isVisible(dialog) and dialog.parent == UIParent,
        "enabling automatic roll opening also opened the window for DE")
    dialog.cancel.scripts.OnClick()
    root.buttons.BANK()
    assert(not window.shown and isVisible(dialog) and dialog.parent == UIParent,
        "enabling automatic roll opening also opened the window for BANK")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CHANGED", 1)
    dialog.confirm.scripts.OnClick()
    assert(liveAwards == awardsAfterDirect, "changed loot bypassed native menu award confirmation")
    root = buildMenu(owner)
    local changed = root.buttons.BANK
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CHANGED", 1)
    changed()
    assert(not dialog.shown and liveAwards == awardsAfterDirect, "changed loot did not invalidate the menu")
    root = buildMenu(owner)
    local stale = root.buttons.BANK
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    stale()
    assert(not dialog.shown and liveAwards == awardsAfterDirect, "stale menu action awarded changed loot")
    root = buildMenu(owner)
    LootFrame.selectedSlot = 2
    root.buttons.BANK()
    assert(not dialog.shown and liveAwards == awardsAfterDirect, "menu action used a different selected slot")
    LootFrame.selectedSlot = 1
    root = buildMenu(owner)
    liveItemLink = "|cffa335ee|Hitem:2:0:0:0|h[Other Item]|h|r"
    root.buttons.BANK()
    assert(not dialog.shown and liveAwards == awardsAfterDirect, "menu action used a replaced item")
    liveItemLink = LootFrame.selectedItemLink
    root = buildMenu(owner)
    root.buttons.DE()
    assert(isVisible(dialog), "DE confirmation was not visible before loot closed")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    dialog.confirm.scripts.OnClick()
    assert(not dialog.shown and liveAwards == awardsAfterDirect, "loot closing did not dismiss DE confirmation")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    root.buttons.BANK()
    assert(not dialog.shown and liveAwards == awardsAfterDirect, "menu action survived a new loot session")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    liveItemLink = nil
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    liveItemLink = LootFrame.selectedItemLink
    assert(buildMenu(owner).buttons.ROLL, "a late-loading item link hid the addon actions")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    C_PartyInfo.GetLootMethod = function() return "group", 0 end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    C_PartyInfo.GetLootMethod = function() return "master", 0 end
    assert(buildMenu(owner).buttons.ROLL, "late master-loot authority hid the addon actions")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    SlashCmdList.EZMASTERLOOT("test")
    C_PartyInfo.GetLootMethod = function() return "group", 0 end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(visibleText("TEST MODE"), "loot without master-loot authority left test mode")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    window:Show()
    local sample = lootRow("Thunderfury")
    sample.scripts.OnClick(sample, "LeftButton")
    itemButtons(lootRow("Thunderfury"))[1].scripts.OnClick()
    assert(cancelRollButton(), "test roll did not start")
    C_PartyInfo.GetLootMethod = function() return "master", 0 end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(not visibleText("TEST MODE") and not cancelRollButton() and buildMenu(owner).buttons.ROLL,
        "real master loot did not leave test mode and restore the menu actions")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    C_PartyInfo, LootFrame, liveItemLink, liveAwards, clock = oldParty, oldLootFrame, oldLink, oldAwards, oldClock
    EZMasterLootDB.bankCharacter, EZMasterLootDB.disenchanterCharacter = oldBank, oldDE
    EZMasterLootDB.history, EZMasterLootDB.confirmAwards = oldHistory, oldConfirm
end

print("native_loot_menu tests passed")
