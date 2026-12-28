setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
settings.closeButton.scripts.OnClick()
EZMasterLootDB.confirmAwards = false

window.rulesTab.scripts.OnClick()
window.historyTab.scripts.OnClick()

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
applySkin(skin)
assert(window.lootRulesEdit.wasSkinned and window.discordLinkEdit.wasSkinned,
    "late skin registration did not style the announcement fields")
assert(not named.EZMasterLootFrame.shellBackground.shown, "custom shell obscures optional skin")
assert(window.header.alpha == 1 and window.accent.alpha == 1, "skin hid the custom header")
for _, border in ipairs(window.borders) do
    assert(border.alpha == 1, "skin hid the custom border")
end
assert(not window.closeButton.text.shown, "custom and skinned close glyphs overlap")
assert(window.historyTab.indicator.shown and not window.settingsButton.indicator.shown
    and window.settingsButton.icon.shown,
    "optional skin hid custom header states")
assert(not settings.shellBackground.shown and settings.header.alpha == 1 and settings.accent.alpha == 1
    and not settings.closeButton.text.shown and settings.thresholdButtons[3].text.textColor[2] == 1,
    "optional skin obscured the custom settings window")

print("optional_skin tests passed")
