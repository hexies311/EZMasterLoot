setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

named.EZMasterLootMinimapButton.scripts.OnClick(named.EZMasterLootMinimapButton, "RightButton")
SlashCmdList.EZMASTERLOOT("test")
window.settingsButton.scripts.OnClick()
settings = named.EZMasterLootSettings
assert(settings.shown, "custom settings button did not open settings")
assert(settings.title.label == "|cffffc66dEZ|rMasterLoot  SETTINGS", "settings title used the old addon name")
assertActionAppearance(named.EZMasterLootMinimapButton.menu.testButton, settings.saveButton)
settings.closeButton.scripts.OnClick()
window.settingsButton.scripts.OnClick()
eventFrame.scripts.OnEvent(eventFrame, "CVAR_UPDATE", "autoLootDefault")
assert(settings.shown and not settings.autoLootButton and not visibleText("Auto Loot")
    and not eventFrame.events.CVAR_UPDATE and autoLootProbe.reads == 0
    and autoLootProbe.writes == 0 and autoLootProbe.value == "1",
    "addon still exposes or changes WoW Auto Loot")
GetCVar, SetCVar, C_CVar = autoLootProbe.oldGet, autoLootProbe.oldSet, autoLootProbe.oldNamespace
do
    local old = {party = C_PartyInfo, legacy = GetLootMethod, setter = SetLootMethod, enum = Enum,
        group = IsInGroup, raid = IsInRaid, leader = UnitIsGroupLeader, exists = UnitExists,
        nameUtil = NameUtil, name = UnitName, fullName = GetUnitName, guid = UnitGUID,
        groupCount = GetNumGroupMembers, subgroupCount = GetNumSubgroupMembers,
        combat = InCombatLockdown, menu = MenuUtil, print = print}
    local output, menu, calls = {}, nil, {}
    local inGroup, leader, combat, method, partyID, raidID = true, true, false, 1, nil, nil
    local members = {player = "Leader Name", party1 = "Alice Mage", party2 = "Bob Warrior"}
    local ids = {player = "one", party1 = "two", party2 = "three"}
    print = function(message) output[#output + 1] = message end
    IsInGroup = function() return inGroup end
    IsInRaid = function() return false end
    UnitIsGroupLeader = function() return leader end
    UnitExists = function(unit) return members[unit] ~= nil end
    UnitGUID = function(unit) return ids[unit] end
    NameUtil = {GetUnmodifiedUnitFullName = function(unit) return members[unit] end}
    GetNumSubgroupMembers = function() return 2 end
    InCombatLockdown = function() return combat end
    Enum = {LootMethod = {Masterlooter = 2}}
    C_PartyInfo = {
        GetLootMethod = function() return method, partyID, raidID end,
        SetLootMethod = function(value, name) calls[#calls + 1] = {value, name}; return true end,
    }
    MenuUtil = {CreateContextMenu = function(_, build)
        menu = {entries = {}}
        function menu:SetScrollMode(height) self.scrollHeight = height end
        function menu:CreateButton(label, callback) self.entries[#self.entries + 1] = {label, callback} end
        build(nil, menu)
    end}
    settings.masterLooterButton.scripts.OnClick()
    assert(not menu and output[#output]:find("Disable test mode", 1, true),
        "master looter settings changed the group in test mode")
    SlashCmdList.EZMASTERLOOT("live")
    settings.updateMasterLooter()
    assert(settings.masterLooterButton.text.label == "Master loot off",
        "master looter selector did not show the current loot method")
    settings.masterLooterButton.scripts.OnClick()
    assert(menu and menu.scrollHeight == 240 and #menu.entries == 3
        and menu.entries[1][1] == "Alice Mage" and menu.entries[2][1] == "Bob Warrior",
        "master looter selector did not list party members")
    menu.entries[1][2]()
    assert(#calls == 1 and calls[1][1] == 2 and calls[1][2] == "Alice Mage"
        and output[#output]:find("Verify the group loot setting", 1, true),
        "selecting a party member did not request master loot using the full name")
    method, partyID = 2, 1
    eventFrame.scripts.OnEvent(eventFrame, "PARTY_LOOT_METHOD_CHANGED")
    assert(settings.masterLooterButton.text.label == "Alice Mage",
        "loot method changes did not refresh the displayed master looter")
    members.party1 = "New Player"
    menu.entries[1][2]()
    assert(#calls == 1 and output[#output]:find("roster changed", 1, true),
        "a stale roster entry changed the master looter")
    members.party1 = "Alice Mage"
    ids.party1 = "different"
    menu.entries[1][2]()
    assert(#calls == 1 and output[#output]:find("roster changed", 1, true),
        "a replaced group member was accepted")
    ids.party1 = "two"
    eventFrame.scripts.OnEvent(eventFrame, "GROUP_ROSTER_UPDATE")
    menu.entries[1][2]()
    assert(#calls == 1 and output[#output]:find("roster changed", 1, true),
        "a menu survived a group roster update")
    settings.masterLooterButton.scripts.OnClick()
    members.party2 = "Alice Mage"
    settings.masterLooterButton.scripts.OnClick()
    menu.entries[1][2]()
    assert(#calls == 1 and output[#output]:find("ambiguous", 1, true),
        "an ambiguous roster name was accepted")
    members.party2 = "Bob Warrior"
    settings.masterLooterButton.scripts.OnClick()
    leader = false
    menu.entries[1][2]()
    settings.masterLooterButton.scripts.OnClick()
    assert(#calls == 1 and output[#output]:find("Only the group leader", 1, true),
        "non-leaders could change the master looter")
    leader, combat = true, true
    settings.masterLooterButton.scripts.OnClick()
    assert(#calls == 1 and output[#output]:find("outside combat", 1, true),
        "master loot changes were allowed in combat")
    combat, inGroup = false, false
    settings.masterLooterButton.scripts.OnClick()
    assert(#calls == 1 and output[#output]:find("Join a group", 1, true),
        "master loot could be changed without a group")
    inGroup = true
    C_PartyInfo.SetLootMethod = function() return false end
    menu.entries[1][2]()
    assert(output[#output]:find("rejected", 1, true), "a rejected loot change was reported as successful")
    C_PartyInfo.SetLootMethod = function() return nil end
    menu.entries[1][2]()
    assert(output[#output]:find("did not confirm", 1, true), "an unconfirmed loot change was reported as successful")
    C_PartyInfo.SetLootMethod = function() error("blocked") end
    menu.entries[1][2]()
    assert(output[#output]:find("Could not change", 1, true), "loot API errors were not reported")
    C_PartyInfo.SetLootMethod = nil
    SetLootMethod = function(value, name) calls[#calls + 1] = {value, name} end
    menu.entries[2][2]()
    assert(calls[2][1] == "master" and calls[2][2] == "Bob Warrior",
        "legacy master loot API did not receive the selected name")
    SetLootMethod = nil
    menu.entries[1][2]()
    assert(output[#output]:find("unavailable", 1, true), "missing loot API was not reported")
    IsInRaid = function() return true end
    GetNumGroupMembers = function() return 2 end
    members.raid1, members.raid2 = "Leader Name", "Alice Mage"
    ids.raid1, ids.raid2 = "one", "two"
    method, partyID, raidID = 2, nil, 2
    eventFrame.scripts.OnEvent(eventFrame, "GROUP_ROSTER_UPDATE")
    assert(settings.masterLooterButton.text.label == "Alice Mage",
        "raid master looter did not refresh on roster changes")
    partyID, raidID = 0, nil
    eventFrame.scripts.OnEvent(eventFrame, "PARTY_LOOT_METHOD_CHANGED")
    assert(settings.masterLooterButton.text.label == "Leader Name",
        "the player's master looter status was not shown in a raid")
    settings.masterLooterButton.scripts.OnClick()
    assert(#menu.entries == 2 and menu.entries[1][1] == "Alice Mage",
        "master looter selector did not list raid members")
    SlashCmdList.EZMASTERLOOT("test")
    C_PartyInfo, GetLootMethod, SetLootMethod, Enum = old.party, old.legacy, old.setter, old.enum
    IsInGroup, IsInRaid, UnitIsGroupLeader, UnitExists = old.group, old.raid, old.leader, old.exists
    NameUtil, UnitName, GetUnitName, UnitGUID = old.nameUtil, old.name, old.fullName, old.guid
    GetNumGroupMembers, GetNumSubgroupMembers = old.groupCount, old.subgroupCount
    InCombatLockdown, MenuUtil, print = old.combat, old.menu, old.print
    settings.updateMasterLooter()
end
do
    local function settingsText(label)
        for _, frame in ipairs(frames) do
            if frame.parent == settings and frame.kind == "FontString" and frame.label == label then return frame end
        end
        error("settings text missing: " .. label)
    end
    local sections = {
        {label = "LOOT DISTRIBUTION", controls = {settings.bankEdit, settings.deEdit, settings.confirmAwardsButton}},
        {label = "ROLLS & STANDINGS", controls = {settings.durationEdit, settings.plusEnabledButton}},
        {label = "WOW LOOT SETTINGS", controls = {settings.masterLooterButton, settings.thresholdButtons[1]}},
        {label = "DISPLAY & HISTORY", controls = {
            settings.showOnLootButton, settings.showOnMenuRollButton,
            settings.keepOpenButton, settings.activeRollBarButton, settings.recentLimitEdit}},
    }
    for i, section in ipairs(sections) do
        local top = settingsText(section.label).point[3]
        local bottom = sections[i + 1] and settingsText(sections[i + 1].label).point[3] or -536
        local previousBottom = top - 14
        for _, control in ipairs(section.controls) do
            assert(control.point[3] < previousBottom and control.point[3] - control.height > bottom,
                section.label .. " controls overlap or are outside their section")
            previousBottom = control.point[3] - control.height
        end
    end
    local rows = {
        {"Bank character", settings.bankEdit},
        {"Disenchanter", settings.deEdit},
        {"Confirm awards (GIVE, BANK, DE)", settings.confirmAwardsButton},
        {"Roll timer (seconds)", settings.durationEdit},
        {"Enable MS>OS+1", settings.plusEnabledButton},
        {"Master looter", settings.masterLooterButton},
        {"Automatically open when looting", settings.showOnLootButton},
        {"Automatically open when rolling", settings.showOnMenuRollButton},
        {"Automatically Close", settings.keepOpenButton},
        {"Minibar", settings.activeRollBarButton},
        {"Recent loot listings", settings.recentLimitEdit},
    }
    for _, row in ipairs(rows) do
        local label, control = settingsText(row[1]), row[2]
        assert(label.point[3] == control.point[3] - 6
            and label.point[2] + label:GetStringWidth() + 8 < control.point[2]
            and control.point[2] + control.width == settings.width - 18,
            row[1] .. " is not aligned or overlaps its control")
    end
    local groupLabel = settingsText("Loot threshold")
    assert(groupLabel.point[3] > settings.thresholdButtons[1].point[3],
        "group loot threshold label is not above its controls")
    for _, label in ipairs({"Toggles and group loot settings apply immediately.",
        "Names: focus loss. Numbers: Enter or Save."}) do
        local help = settingsText(label)
        assert(help.point[2] + help:GetStringWidth() + 8
            < settings.width + settings.saveButton.point[2] - settings.saveButton.width,
            "settings save guidance overlaps the save button")
    end
end
do
    assert(EZMasterLootDB.confirmAwards == true and settings.confirmAwardsButton.text.label == "ON",
        "award confirmations are not enabled by default")
    assert(not settings.motionButton and not visibleText("Subtle winner animation"),
        "winner animation still has a settings control")
    assert(EZMasterLootDB.showOnLoot == true and settings.showOnLootButton.text.label == "ON",
        "automatic loot opening is not enabled by default")
    assert(EZMasterLootDB.showOnMenuRoll == true and settings.showOnMenuRollButton.text.label == "ON",
        "opening on default-menu rolls is not enabled by default")
    assert(EZMasterLootDB.keepOpenAfterLoot == false and settings.keepOpenButton.text.label == "ON",
        "automatic closing did not default to on")
    assert(EZMasterLootDB.showActiveRollBar and settings.activeRollBarButton.text.label == "ON",
        "active-roll bar did not default to on")
    assert(EZMasterLootDB.plusEnabled == true and settings.plusEnabledButton.text.label == "ON",
        "MS>OS+1 is not enabled by default")
    assert(EZMasterLootDB.recentLootLimit == 3 and settings.recentLimitEdit:GetText() == "3",
        "recent loot limit did not default to three")
    settings.plusEnabledButton.scripts.OnClick()
    assert(not EZMasterLootDB.plusEnabled and settings.plusEnabledButton.text.label == "OFF",
        "MS>OS+1 could not be disabled")
    window.plusTab.scripts.OnClick()
    assert(not visibleText("MS>OS+1 DISABLED")
        and visibleText("Enable MS>OS+1 in Settings to use saved records.") and not statusRow("TestPlayerA"),
        "disabled +1 tab exposed player controls")
    window.lootTab.scripts.OnClick()
    EML.StartRoll(-1, "MS")
    assert(rollRow("TestPlayerA") and not rollRow("TestPlayerA").plus.shown,
        "disabled test roll did not hide +1")
    settings.plusEnabledButton.scripts.OnClick()
    assert(not EZMasterLootDB.plusEnabled and settings.plusEnabledButton.text.label == "OFF",
        "+1 setting changed during an active test roll")
    SlashCmdList.EZMASTERLOOT("clear")
    settings.plusEnabledButton.scripts.OnClick()
    window.plusTab.scripts.OnClick()
    assert(EZMasterLootDB.plusEnabled and settings.plusEnabledButton.text.label == "ON"
        and visibleText("No players recorded yet. Rolls and MS awards add players.")
        and visibleText("No players recorded yet."):GetStringWidth() <= 365,
        "disabled test rolls created +1 records or the standings empty state was missing")
    window.lootTab.scripts.OnClick()
    settings.confirmAwardsButton.scripts.OnClick()
    assert(EZMasterLootDB.confirmAwards == false and settings.confirmAwardsButton.text.label == "OFF",
        "award confirmations could not be disabled")
    assert(not settings.template and settings.shellBackground.shown and #settings.borders == 4
        and settings.header.color[1] == window.header.color[1],
        "settings shell does not match the main window")
    assert(not settings.bankEdit.template and not settings.deEdit.template
        and settings.bankEdit.mouseEnabled and settings.deEdit.mouseEnabled
        and settings.bankEdit.width == settings.deEdit.width,
        "settings character fields are not themed consistently")
    settings.bankEdit.scripts.OnEditFocusGained(settings.bankEdit)
    assert(settings.bankEdit.border.color[1] == 0.72, "focused settings field is not highlighted")
    settings.bankEdit:SetText("BankAlt")
    settings.bankEdit.scripts.OnEditFocusLost(settings.bankEdit)
    settings.deEdit:SetText("DisenchanterAlt")
    settings.deEdit.scripts.OnEnterPressed(settings.deEdit)
    assert(EZMasterLootDB.bankCharacter == "BankAlt" and EZMasterLootDB.disenchanterCharacter == "DisenchanterAlt",
        "settings character fields did not save on focus loss or Enter")
    settings.saveButton.scripts.OnClick()
    assert(not settings.shown, "settings save did not close the window")
    window.settingsButton.scripts.OnClick()
    assert(settings.bankEdit:GetText() == "BankAlt" and settings.deEdit:GetText() == "DisenchanterAlt",
        "settings character fields did not restore saved values")
    do
        local previousPrint, errors = print, {}
        print = function(message) errors[#errors + 1] = message end
        for _, invalid in ipairs({"", "0", "-1", "1.5", "2147483648"}) do
            settings.durationEdit:SetText(invalid)
            settings.saveButton.scripts.OnClick()
            assert(settings.shown and EZMasterLootDB.rollSeconds == 10
                and errors[#errors]:find("whole number", 1, true), "invalid timer was accepted or not reported")
        end
        print = previousPrint
        settings.durationEdit:SetText("30")
        settings.durationEdit.scripts.OnEnterPressed(settings.durationEdit)
        assert(EZMasterLootDB.rollSeconds == 30, "timer was not saved on Enter")
    end
    settings.closeButton.scripts.OnClick()
    assert(not settings.shown, "settings close button did not close the window")
    window.settingsButton.scripts.OnClick()
    assert(settings.durationEdit:GetText() == "30", "timer duration did not persist when reopening settings")
    settings.durationEdit:SetText("10")
    settings.durationEdit.scripts.OnEnterPressed(settings.durationEdit)
    EZMasterLootDB.bankCharacter, EZMasterLootDB.disenchanterCharacter = "", ""
    settings.bankEdit:SetText("")
    settings.deEdit:SetText("")

    local names = {"Poor", "Common", "Uncommon", "Rare", "Epic"}
    local colors = {{0.62, 0.62, 0.62}, {1, 1, 1}, {0.12, 1, 0}, {0.25, 0.58, 1}, {0.76, 0.40, 0.96}}
    local oldThreshold, oldPrint, selected = SetLootThreshold, print
    local messages = {}
    SetLootThreshold = function(value) selected = value end
    print = function(message) messages[#messages + 1] = message end
    for i, button in ipairs(settings.thresholdButtons) do
        assert(not button.template and button.text.label == names[i] and button.background.color[4] == 1,
            "threshold button is missing its themed label or background")
        assertActionAppearance(button, settings.saveButton)
        for channel = 1, 3 do
            assert(button.text.textColor[channel] == colors[i][channel],
                "threshold button label does not match its item quality")
        end
        if i > 1 then
            local previous = settings.thresholdButtons[i - 1]
            assert(previous.point[2] + previous.width < button.point[2], "threshold buttons overlap")
        end
        button.scripts.OnClick()
        assert(selected == i - 1, "threshold button selected the wrong quality")
    end
    SetLootThreshold = function() error("blocked") end
    settings.thresholdButtons[1].scripts.OnClick()
    assert(messages[#messages]:find("EZMasterLoot:", 1, true)
        and messages[#messages]:find("Could not set threshold", 1, true),
        "threshold API failure was hidden or used the old addon name")
    SetLootThreshold = nil
    settings.thresholdButtons[1].scripts.OnClick()
    assert(messages[#messages]:find("API not available", 1, true), "missing threshold API was hidden")
    SetLootThreshold, print = oldThreshold, oldPrint
end

print("settings tests passed")
