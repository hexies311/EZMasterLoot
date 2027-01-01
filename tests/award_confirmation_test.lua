setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
settings.closeButton.scripts.OnClick()
EZMasterLootDB.confirmAwards = false

SlashCmdList.EZMASTERLOOT("live")
setupLiveLoot()

do
    local oldHistory, oldBank, oldDE = EZMasterLootDB.history, EZMasterLootDB.bankCharacter, EZMasterLootDB.disenchanterCharacter
    EZMasterLootDB.history = {}
    EZMasterLootDB.confirmAwards = true
    EZMasterLootDB.bankCharacter, EZMasterLootDB.disenchanterCharacter = "BankAlt", "DEAlt"
    SlashCmdList.EZMASTERLOOT("test")
    window.lootTab.scripts.OnClick()
    EML.StartRoll(-1)
    rollButton(rollRow("TestPlayerA"), "GIVE").scripts.OnClick()
    local dialog = window.awardConfirmation
    assert(dialog and dialog.shown and dialog.details.label:find("Thunderfury", 1, true)
        and dialog.recipient.label:find("TestPlayerA", 1, true)
        and #EZMasterLootDB.history == 0, "GIVE did not request confirmation")
    assert(dialog.width == 300 and dialog.height == 134 and dialog.strata == "FULLSCREEN_DIALOG"
        and dialog.raised == 1 and dialog.itemCard:GetFrameLevel() > dialog:GetFrameLevel()
        and dialog.confirm:GetFrameLevel() > dialog.itemCard:GetFrameLevel()
        and dialog.cancel:GetFrameLevel() > dialog.itemCard:GetFrameLevel(),
        "compact confirmation was not raised above other windows with clickable buttons")
    assert(dialog.title.label == "CONFIRM AWARD"
        and dialog.itemCard.icon.texture == "Interface\\Icons\\INV_Sword_39"
        and math.abs(dialog.itemCard.iconBorder.color[1] - 163 / 255) < 0.00001
        and dialog.details.parent == dialog.itemCard and dialog.recipient.parent == dialog.itemCard
        and dialog.details.point[2] == dialog.recipient.point[2]
        and dialog.details.point[3] > dialog.recipient.point[3]
        and dialog.details.point[2] + dialog.details.width < dialog.itemCard.width
        and dialog.confirm.parent == dialog and dialog.cancel.parent == dialog,
        "confirmation item and recipient are not arranged within the card above the buttons")
    assert(dialog.confirm.text.label == "CONFIRM" and dialog.cancel.text.label == "CANCEL",
        "confirmation buttons were not labelled")
    dialog.itemCard.scripts.OnEnter(dialog.itemCard)
    assert(GameTooltip.lastAddedLine:find("TestPlayerA", 1, true),
        "confirmation card tooltip did not show the full recipient")
    dialog.itemCard.scripts.OnLeave()
    dialog.confirm.scripts.OnEnter(dialog.confirm)
    assert(GameTooltip.label == "Confirm this award", "confirm icon did not explain its action")
    dialog.confirm.scripts.OnLeave()
    dialog.cancel.scripts.OnEnter(dialog.cancel)
    assert(GameTooltip.label == "Cancel this award", "cancel icon did not explain its action")
    dialog.cancel.scripts.OnLeave()
    dialog.cancel.scripts.OnClick()
    assert(not dialog.shown and #EZMasterLootDB.history == 0, "canceling an award moved loot")
    local oldName, oldClass, oldRaid, oldCount, oldColors = UnitName, UnitClass, IsInRaid, GetNumSubgroupMembers, RAID_CLASS_COLORS
    UnitName = function(unit) if unit == "player" then return "TestPlayerA" end end
    UnitClass = function() return "Mage", "MAGE" end
    IsInRaid = function() return false end
    GetNumSubgroupMembers = function() return 0 end
    RAID_CLASS_COLORS = {MAGE = {r = 0.2, g = 0.7, b = 1}}
    rollButton(rollRow("TestPlayerA"), "GIVE").scripts.OnClick()
    dialog.confirm.scripts.OnClick()
    assert(#EZMasterLootDB.history == 1 and EZMasterLootDB.history[1].recipient == "TestPlayerA"
        and EZMasterLootDB.history[1].class == "MAGE"
        and EZMasterLootDB.history[1].rollHistory.entries[1].class == "MAGE",
        "confirmed GIVE did not record the selected player's class in the award and roll list")
    UnitName, UnitClass, IsInRaid, GetNumSubgroupMembers, RAID_CLASS_COLORS = oldName, oldClass, oldRaid, oldCount, oldColors
    -- Awarded sample items leave the list, so reload them before awarding the same one again.
    local function reloadTestLoot()
        SlashCmdList.EZMASTERLOOT("live")
        SlashCmdList.EZMASTERLOOT("test")
        window.lootTab.scripts.OnClick()
    end
    assert(not lootRow("Thunderfury"), "an awarded sample item stayed in the test loot")
    reloadTestLoot()
    lootRow("Brutality Blade").scripts.OnClick(lootRow("Brutality Blade"), "LeftButton")
    itemButtons(lootRow("Brutality Blade"))[2].scripts.OnClick()
    assert(dialog.shown and dialog.details.label:find("Brutality Blade", 1, true)
        and dialog.itemCard.icon.texture == "Interface\\Icons\\INV_Sword_25"
        and math.abs(dialog.itemCard.iconBorder.color[3] - 221 / 255) < 0.00001
        and dialog.recipient.label:find("BankAlt", 1, true),
        "reused confirmation did not update its item, quality color, icon, and recipient")
    dialog.cancel.scripts.OnClick()
    assert(#EZMasterLootDB.history == 1, "canceling the reused confirmation awarded loot")
    EML.StartRoll(-1)
    rollButton(rollRow("TestPlayerA"), "GIVE").scripts.OnClick()
    rollRow("TestPlayerA").deleteButton.scripts.OnClick()
    dialog.confirm.scripts.OnClick()
    assert(#EZMasterLootDB.history == 1, "removed roll entry was awarded after confirmation")
    itemButtons(lootRow("Thunderfury"))[2].scripts.OnClick()
    assert(dialog.shown and dialog.recipient.label:find("BankAlt", 1, true), "BANK confirmation is missing")
    EZMasterLootDB.bankCharacter = "ChangedBank"
    dialog.confirm.scripts.OnClick()
    assert(#EZMasterLootDB.history == 1, "changed bank recipient bypassed confirmation")
    itemButtons(lootRow("Thunderfury"))[2].scripts.OnClick()
    dialog.confirm.scripts.OnClick()
    assert(#EZMasterLootDB.history == 2 and EZMasterLootDB.history[1].recipient == "ChangedBank",
        "confirmed BANK did not award the configured recipient")
    reloadTestLoot()
    lootRow("Thunderfury").scripts.OnClick(lootRow("Thunderfury"), "LeftButton")
    itemButtons(lootRow("Thunderfury"))[3].scripts.OnClick()
    assert(dialog.shown and dialog.recipient.label:find("DEAlt", 1, true), "DE confirmation is missing")
    settings.plusEnabledButton.scripts.OnClick()
    assert(EZMasterLootDB.plusEnabled and dialog.shown,
        "+1 setting changed while an award confirmation was open")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", -1)
    assert(not dialog.shown, "loot changes did not dismiss the confirmation")
    dialog.confirm.scripts.OnClick()
    assert(#EZMasterLootDB.history == 2, "stale loot confirmation awarded an item")
    lootRow("Thunderfury").scripts.OnClick(lootRow("Thunderfury"), "LeftButton")
    itemButtons(lootRow("Thunderfury"))[3].scripts.OnClick()
    dialog.confirm.scripts.OnClick()
    assert(#EZMasterLootDB.history == 3 and EZMasterLootDB.history[1].recipient == "DEAlt",
        "confirmed DE did not award the configured recipient")
    EZMasterLootDB.confirmAwards = false
    EZMasterLootDB.history, EZMasterLootDB.bankCharacter, EZMasterLootDB.disenchanterCharacter = oldHistory, oldBank, oldDE
    SlashCmdList.EZMASTERLOOT("live")
end

print("award_confirmation tests passed")
