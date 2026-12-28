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
        and root.buttons.MS and root.buttons.OS and root.buttons.BANK and root.buttons.DE,
        "default master-loot menu did not retain Blizzard entries and add addon actions")
    assert(root.labels.MS == "|cff80d999MS|r" and root.labels.OS == "|cff87baedOS|r"
        and root.labels.BANK == "|cffffc76eBANK|r" and root.labels.DE == "|cffc9a3e8DE|r",
        "default master-loot addon actions did not use their matching button colors")
    assert(not buildMenu({}).buttons.MS, "addon actions appeared in an unrelated menu")
    C_PartyInfo.GetLootMethod = function() return "group", 0 end
    assert(not buildMenu(owner).buttons.MS, "addon actions appeared without master-loot authority")
    C_PartyInfo.GetLootMethod = function() return "master", 0 end
    settings.showOnLootButton.scripts.OnClick()
    settings.showOnMenuRollButton.scripts.OnClick()
    assert(not EZMasterLootDB.showOnMenuRoll and settings.showOnMenuRollButton.text.label == "OFF",
        "opening on default-menu rolls could not be disabled")
    window:Hide()
    root.buttons.MS()
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "HiddenMenuRoller rolls 75 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    assert(not window.shown, "default-menu MS opened the window while the setting was disabled")
    root = buildMenu(owner)
    root.buttons.OS()
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "HiddenMenuRoller rolls 65 (1-100)")
    assert(not window.shown, "default-menu OS opened the window while the setting was disabled")
    clock = clock + EZMasterLootDB.rollSeconds
    eventFrame.scripts.OnUpdate(eventFrame)
    SlashCmdList.EZMASTERLOOT("")
    window.lootTab.scripts.OnClick()
    assert(window.shown and visibleText("OFF SPEC") and visibleText("ROLL COMPLETE")
        and rollRow("HiddenMenuRoller") and rollRow("HiddenMenuRoller").score.label == "65",
        "hidden default-menu roll did not collect, finish, and retain its result")
    root = buildMenu(owner)
    root.buttons.MS()
    assert(window.shown and visibleText("MAIN SPEC") and not rollRow("HiddenMenuRoller"),
        "disabled auto-opening hid an already open window or stopped roll restart")
    actionButton("RESET").scripts.OnClick()
    settings.showOnMenuRollButton.scripts.OnClick()
    settings.showOnLootButton.scripts.OnClick()
    window:Hide()
    root = buildMenu(owner)
    root.buttons.MS()
    assert(window.shown and visibleText("MS") and actionButton("RESET"),
        "enabled default-menu roll did not open the window")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "MenuRoller rolls 75 (1-100)")
    root = buildMenu(owner)
    root.buttons.OS()
    assert(not rollRow("MenuRoller") and visibleText("OFF SPEC") and visibleText("ACTIVE ROLL"),
        "default menu did not restart the active roll with the selected type")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "MenuRoller rolls 65 (1-100)")
    clock = clock + EZMasterLootDB.rollSeconds
    eventFrame.scripts.OnUpdate(eventFrame)
    root = buildMenu(owner)
    root.buttons.MS()
    assert(not rollRow("MenuRoller") and visibleText("MAIN SPEC") and visibleText("ACTIVE ROLL"),
        "default menu did not restart a completed, undistributed roll")
    actionButton("RESET").scripts.OnClick()
    root = buildMenu(owner)
    root.buttons.OS()
    assert(visibleText("OS") and actionButton("RESET"), "default menu did not start an OS roll")
    actionButton("RESET").scripts.OnClick()
    settings.showOnMenuRollButton.scripts.OnClick()
    window:Hide()
    root = buildMenu(owner)
    root.buttons.BANK()
    local dialog = window.awardConfirmation
    assert(window.shown and dialog and dialog.shown and liveAwards == oldAwards,
        "BANK did not open the window and request award confirmation")
    dialog.cancel.scripts.OnClick()
    root.buttons.BANK()
    dialog.confirm.scripts.OnClick()
    assert(liveAwards == oldAwards + 1 and EZMasterLootDB.history[1].method == "Bank",
        "default menu BANK did not use the normal award and history flow")
    window:Hide()
    root.buttons.DE()
    assert(window.shown and dialog.shown and liveAwards == oldAwards + 1,
        "DE did not open the window and request award confirmation")
    dialog.confirm.scripts.OnClick()
    assert(liveAwards == oldAwards + 2 and #EZMasterLootDB.history == 2
        and EZMasterLootDB.history[1].method == "Disenchant",
        "default menu DE did not use the normal award and history flow")
    settings.showOnMenuRollButton.scripts.OnClick()
    root = buildMenu(owner)
    root.buttons.BANK()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CHANGED", 1)
    dialog.confirm.scripts.OnClick()
    assert(liveAwards == oldAwards + 2, "changed loot bypassed native menu award confirmation")
    root = buildMenu(owner)
    local changed = root.buttons.BANK
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CHANGED", 1)
    changed()
    assert(not dialog.shown and liveAwards == oldAwards + 2, "changed loot did not invalidate the menu")
    root = buildMenu(owner)
    local stale = root.buttons.BANK
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    stale()
    assert(not dialog.shown and liveAwards == oldAwards + 2, "stale menu action awarded changed loot")
    root = buildMenu(owner)
    LootFrame.selectedSlot = 2
    root.buttons.BANK()
    assert(not dialog.shown and liveAwards == oldAwards + 2, "menu action used a different selected slot")
    LootFrame.selectedSlot = 1
    root = buildMenu(owner)
    liveItemLink = "|cffa335ee|Hitem:2:0:0:0|h[Other Item]|h|r"
    root.buttons.BANK()
    assert(not dialog.shown and liveAwards == oldAwards + 2, "menu action used a replaced item")
    liveItemLink = LootFrame.selectedItemLink
    root = buildMenu(owner)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    root.buttons.BANK()
    assert(not dialog.shown and liveAwards == oldAwards + 2, "menu action survived a new loot session")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    C_PartyInfo, LootFrame, liveItemLink, liveAwards, clock = oldParty, oldLootFrame, oldLink, oldAwards, oldClock
    EZMasterLootDB.bankCharacter, EZMasterLootDB.disenchanterCharacter = oldBank, oldDE
    EZMasterLootDB.history, EZMasterLootDB.confirmAwards = oldHistory, oldConfirm
end

print("native_loot_menu tests passed")
