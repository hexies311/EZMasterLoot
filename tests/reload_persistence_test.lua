setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
settings.closeButton.scripts.OnClick()
EZMasterLootDB.confirmAwards = false

EZMasterLootDB.lootRules = "MS > OS"
EZMasterLootDB.discordLink = " https://discord.gg/example "
EZMasterLootDB.activeRollBarPosition = {x = 234, y = 765}
EZMasterLootDB.activeRollBarScale = 1.25
window.rulesTab.scripts.OnClick()
window.lootTab.scripts.OnClick()
mouseDown = true
window.resizeGrip.scripts.OnMouseDown(window.resizeGrip, "LeftButton")
cursorX, cursorY = 186, 8
window.resizeGrip.scripts.OnUpdate()
mouseDown = false
window.resizeGrip.scripts.OnMouseUp()
cursorX, cursorY = 100, 100
EZMasterLootDB.rollSeconds = 2
EML.StartRoll(-1)
window.plusTab.scripts.OnClick()
rollButton(statusRow("TestPlayerA"), "+").scripts.OnClick()
window.lootTab.scripts.OnClick()
clock = clock + 2
eventFrame.scripts.OnUpdate(eventFrame)
rollButton(rollRow("TestPlayerA"), "GIVE").scripts.OnClick()
SlashCmdList.EZMASTERLOOT("live")
setupLiveLoot()
EZMasterLootDB.plusPlayers = {
    liveplayer = {name = "LivePlayer", count = 2},
    challenger = {name = "Challenger", count = 0},
    fresh = {name = "Fresh", count = 1},
}
local skin = {Shell = function(frame, opts)
        assert(opts.noBorder and opts.noTopBar, "skin added overlapping window trim")
        frame.header:SetAlpha(0)
        frame.accent:SetAlpha(0)
        for _, border in ipairs(frame.borders) do border:SetAlpha(0) end
    end,
    Panel = function() end,
    Button = function(button)
        assert(not button.ezMasterLootHeaderButton, "optional skin replaced a custom header button")
    end, CloseButton = function() end,
    EditBox = function(edit) edit.wasSkinned = true end,
    ScrollBar = function() error("custom scrollbar was reskinned") end}

local oldName, oldClass, oldRaid, oldGroupCount, oldColors = UnitName, UnitClass, IsInRaid, GetNumSubgroupMembers, RAID_CLASS_COLORS
UnitName = function(unit) if unit == "player" then return "LivePlayer" end end
UnitClass = function() return "Mage", "MAGE" end
IsInRaid = function() return false end
GetNumSubgroupMembers = function() return 0 end
RAID_CLASS_COLORS = {MAGE = {r = 0.2, g = 0.7, b = 1}}
window.plusTab.scripts.OnClick()
assert(EZMasterLootDB.plusPlayers.liveplayer.class == "MAGE", "+1 record did not capture the player's class")
UnitName = function() return nil end
local oldCount = #frames
EZMasterLootDB.rollSeconds = 27
EZMasterLootDB.visualMotion = false
EZMasterLootDB.plusEnabled = false
EZMasterLootDB.keepOpenAfterLoot = true
settings.activeRollBarButton.scripts.OnClick()
assert(not EZMasterLootDB.showActiveRollBar, "active-roll bar could not be disabled before reload")
settings.showOnLootButton.scripts.OnClick()
assert(not EZMasterLootDB.showOnLoot, "show-on-loot preference could not be disabled before reload")
settings.showOnMenuRollButton.scripts.OnClick()
assert(not EZMasterLootDB.showOnMenuRoll, "menu-roll preference could not be disabled before reload")
settings.recentLimitEdit:SetText("7")
settings.recentLimitEdit.scripts.OnEnterPressed(settings.recentLimitEdit)
useGlobalScrollControls = true
loadAddon("EZMasterLoot", {})
applySkin(skin)
local reloadEvent
for i = oldCount + 1, #frames do
    if frames[i].scripts.OnEvent then reloadEvent = frames[i] end
end
reloadEvent.scripts.OnEvent(reloadEvent, "PLAYER_LOGIN")
useGlobalScrollControls = false
local restored = named.EZMasterLootFrame
assert(restored.scroll.ezMasterLootBar == _G.EZMasterLootScrollFrameScrollBar
    and not _G.EZMasterLootScrollFrameScrollBarScrollUpButton.shown
    and not _G.EZMasterLootScrollFrameScrollBarScrollDownButton.shown,
    "named template scrollbar controls were not styled with the skin already loaded")
assert(EZMasterLootDB.rollSeconds == 27, "timer duration did not persist across reload")
assert(EZMasterLootDB.recentLootLimit == 7, "recent loot limit did not persist across reload")
assert(EZMasterLootDB.confirmAwards == false and named.EZMasterLootSettings.confirmAwardsButton.text.label == "OFF",
    "award confirmation preference did not persist across reload")
assert(not named.EZMasterLootSettings.motionButton,
    "winner animation control returned after reload")
assert(EZMasterLootDB.keepOpenAfterLoot and named.EZMasterLootSettings.keepOpenButton.text.label == "OFF",
    "saved keep-open preference did not remain reflected as automatic closing off")
named.EZMasterLootSettings.keepOpenButton.scripts.OnClick()
assert(not EZMasterLootDB.showActiveRollBar and named.EZMasterLootSettings.activeRollBarButton.text.label == "OFF",
    "active-roll bar setting did not persist across reload")
named.EZMasterLootSettings.activeRollBarButton.scripts.OnClick()
assert(named.EZMasterLootActiveRollBar.shown and named.EZMasterLootActiveRollBar.point[3] == "BOTTOMLEFT"
    and named.EZMasterLootActiveRollBar.point[4] == 234 and named.EZMasterLootActiveRollBar.point[5] == 765
    and named.EZMasterLootActiveRollBar:GetScale() == 1.25,
    "active-roll bar position and scale were not restored after re-enabling")
assert(not EZMasterLootDB.showOnLoot and named.EZMasterLootSettings.showOnLootButton.text.label == "OFF",
    "show-on-loot preference did not persist across reload")
assert(not EZMasterLootDB.showOnMenuRoll and named.EZMasterLootSettings.showOnMenuRollButton.text.label == "OFF",
    "menu-roll preference did not persist across reload")
named.EZMasterLootSettings.showOnLootButton.scripts.OnClick()
named.EZMasterLootSettings.showOnMenuRollButton.scripts.OnClick()
assert(not EZMasterLootDB.plusEnabled and named.EZMasterLootSettings.plusEnabledButton.text.label == "OFF",
    "+1 preference did not persist across reload")
named.EZMasterLootSettings.plusEnabledButton.scripts.OnClick()
assert(EZMasterLootDB.plusEnabled, "saved +1 records could not be re-enabled after reload")
restored.settingsButton.scripts.OnClick()
assert(named.EZMasterLootSettings.durationEdit:GetText() == "27", "saved timer was not restored in settings")
assert(named.EZMasterLootSettings.recentLimitEdit:GetText() == "7", "recent loot limit was not restored in settings")
restored.settingsButton.scripts.OnClick()
assert(not restored.lootTab.template and restored.lootTab.indicator.shown
    and restored.settingsButton.icon.shown,
    "early skin loading replaced the custom header")
assert(named.EZMasterLootSettings.shellBackground.shown
    and named.EZMasterLootSettings.thresholdButtons[5].text.textColor[3] == 0.96,
    "early skin loading replaced the custom settings window")
assert(restored:GetScale() == EZMasterLootDB.windowScale, "saved scale was not restored")
assert(EZMasterLootDB.windowHeight > 460 and restored.height == EZMasterLootDB.windowHeight,
    "saved window height was not restored")
assert(restored.point[3] == "BOTTOMLEFT", "saved relative anchor was not restored")
assert(math.abs(restored:GetLeft() * restored:GetScale() - 100) < 0.00001,
    "window position changed after reload")
restored.rulesTab.scripts.OnClick()
assert(restored.lootRulesEdit:GetText() == "MS > OS"
    and restored.discordLinkEdit:GetText() == " https://discord.gg/example ",
    "loot rules and Discord link did not persist across reload")
restored.lootTab.scripts.OnClick()
SlashCmdList.EZMASTERLOOT("")
restored.historyTab.scripts.OnClick()
historyPlayerRow("TestPlayerA").scripts.OnClick(historyPlayerRow("TestPlayerA"), "LeftButton")
lootRow("Thunderfury").scripts.OnClick(lootRow("Thunderfury"), "LeftButton")
historyDetails()[1].scripts.OnEnter(historyDetails()[1])
assert(restored.historyRollTooltip.rows[4].plus.label == "+1"
    and restored.historyRollTooltip.rows[4].background.color[1]
        > restored.historyRollTooltip.rows[1].background.color[1],
    "saved roll history did not survive reload")
historyDetails()[1].scripts.OnLeave(historyDetails()[1])
restored.plusTab.scripts.OnClick()
assert(restored.plusTab.indicator.shown and not restored.lootTab.indicator.shown,
    "skinned window did not update its selected tab")
assert(statusRow("LivePlayer") and statusRow("LivePlayer").plus.label == "+2"
    and statusRow("Challenger") and statusRow("Challenger").plus.label == "+0"
    and statusRow("Fresh") and statusRow("Fresh").plus.label == "+1",
    "+1 records did not survive reload")
assert(statusRow("LivePlayer").text.textColor[1] == 0.2,
    "saved +1 class color did not survive reload without the player in the roster")
UnitName, UnitClass, IsInRaid, GetNumSubgroupMembers, RAID_CLASS_COLORS = oldName, oldClass, oldRaid, oldGroupCount, oldColors
local stalePlayer = EZMasterLootDB.plusPlayers.fresh
local staleAction = rollButton(statusRow("Fresh"), "+").scripts.OnClick
local function standingsReset()
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and isVisible(frame) and frame.tooltip == "Reset all +1 counts to 0" then
            return frame
        end
    end
end
standingsReset().scripts.OnClick()
assert(visibleText("Reset all counts to +0?") and stalePlayer.count == 1, "reset did not request confirmation")
actionButton("CONFIRM").scripts.OnClick()
assert(EZMasterLootDB.plusPlayers.fresh == stalePlayer and stalePlayer.count == 0 and statusRow("Fresh").plus.label == "+0",
    "reset did not keep players listed at +0")
rollButton(statusRow("Fresh"), "+").scripts.OnClick()
assert(restored.plusHeader.shown and restored.scroll.point[3] == -124 and restored.plusHeader.clear.shown,
    "the standings header is not pinned above the scrolling list")
restored.lootTab.scripts.OnClick()
assert(not restored.plusHeader.shown and restored.scroll.point[3] == -78,
    "the standings header stayed on another tab")
restored.plusTab.scripts.OnClick()
standingsTrash().scripts.OnClick()
actionButton("CONFIRM").scripts.OnClick()
assert(next(EZMasterLootDB.plusPlayers) == nil and visibleText("No players recorded yet."),
    "confirmed clear all did not remove the records")
staleAction()
assert(next(EZMasterLootDB.plusPlayers) == nil and stalePlayer.count == 1,
    "stale status action modified a cleared player")
do
    EZMasterLootDB.recentLootLimit = 201
    EZMasterLootDB.showOnLoot = "invalid"
    EZMasterLootDB.showOnMenuRoll = "invalid"
    EZMasterLootDB.showActiveRollBar = "invalid"
    EZMasterLootDB.activeRollBarScale = 0 / 0
    EZMasterLootDB.activeRollBarPosition = {x = 0 / 0, y = 10}
    EZMasterLootDB.lootRules = false
    EZMasterLootDB.discordLink = 123
    local oldPrint, errors = print, {}
    print = function(message) errors[#errors + 1] = message end
    local frameCount = #frames
    loadAddon("EZMasterLoot", {})
    local login
    for i = frameCount + 1, #frames do
        if frames[i].scripts.OnEvent then login = frames[i] end
    end
    login.scripts.OnEvent(login, "PLAYER_LOGIN")
    print = oldPrint
    assert(EZMasterLootDB.recentLootLimit == 3 and EZMasterLootDB.showOnLoot == true
        and EZMasterLootDB.showOnMenuRoll == true and EZMasterLootDB.showActiveRollBar == true
        and EZMasterLootDB.lootRules == ""
        and EZMasterLootDB.discordLink == ""
        and errors[1]:find("Invalid saved show-on-loot setting", 1, true)
        and errors[2]:find("Invalid saved show-on-menu-roll setting", 1, true)
        and errors[3]:find("Invalid saved active-roll bar setting", 1, true)
        and errors[4]:find("Invalid saved recent loot limit", 1, true)
        and errors[5]:find("Invalid saved loot rules", 1, true)
        and errors[6]:find("Invalid saved Discord link", 1, true)
        and errors[7]:find("Invalid saved Minibar scale", 1, true)
        and errors[8]:find("Invalid saved active-roll bar position", 1, true)
        and EZMasterLootDB.activeRollBarScale == 1
        and EZMasterLootDB.activeRollBarPosition == nil,
        "invalid saved settings were not reported and reset")
end

print("reload_persistence tests passed")
