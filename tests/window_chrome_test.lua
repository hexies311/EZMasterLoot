setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

assert(named.EZMasterLootFrame.shellBackground.shown, "custom shell missing without a skin")
assert(window.title.label == "|cffffc66dEZ|rMasterLoot"
    and SLASH_EZMASTERLOOT1 == "/ezml" and SLASH_EZMASTERLOOT2 == "/ezmasterloot"
    and type(SlashCmdList.EZMASTERLOOT) == "function",
    "addon did not register its commands")
do
    local bar = window.scroll.ScrollBar
    local up, down = bar.ScrollUpButton, bar.ScrollDownButton
    assert(window.scroll.ezMasterLootBar == bar and not bar.oldTrack.shown
        and bar.thumb.width == 4 and bar.thumb.height == 32
        and bar.thumb.color[1] > bar.thumb.color[3] and bar.width == 12
        and bar.point[5] == 2,
        "scrollbar did not use the slim themed track and thumb")
    for _, button in ipairs({up, down}) do
        assert(not button.shown and button.mouseEnabled == false,
            "scroll arrow remained visible or interactive")
        button:Show()
        button.scripts.OnShow(button)
        assert(not button.shown, "scroll arrow reappeared when shown by the template")
    end
end
assert(not window.template, "stock frame trim is still present")
assert(window.title.point[2] >= 10 and window.title.point[3] <= -10, "title is not inset")
assert(window.title.point[2] + window.title.width < window.subtitle.point[2], "title overlaps subtitle")
assert(#window.borders == 4, "window border is incomplete")
for _, button in ipairs({window.lootTab, window.historyTab, window.plusTab, window.rulesTab}) do
    assert(not button.template and button.background.color[4] > 0
        and button.highlight.layer == "HIGHLIGHT" and button.highlight.color[4] > 0,
        "header button is not using the custom theme")
end
assert(window.lootTab.text.label == "Loot" and window.historyTab.text.label == "History"
    and window.plusTab.text.label == "Player Standings" and window.rulesTab.text.label == "Loot Rules"
    and window.settingsButton.text.label == ""
    and window.plusTab.text:GetStringWidth() + 16 <= window.plusTab.width,
    "header button labels changed")
assert(window.settingsButton.icon.texture == "Interface\\Buttons\\UI-OptionsButton"
    and window.settingsButton.icon.desaturated and window.settingsButton.icon.width == 16
    and window.settingsButton.width == 24
    and window.subtitle.point[2] + window.subtitle.width
        < window.width + window.settingsButton.point[4] - window.settingsButton.width
    and window.settingsButton.point[4] < window.closeButton.point[2] - window.closeButton.width,
    "settings button did not use a compact gear icon")
GameTooltip:Hide()
window.settingsButton.scripts.OnEnter(window.settingsButton)
window.closeButton.scripts.OnEnter(window.closeButton)
assert(not GameTooltip.shown
    and window.settingsButton.icon.vertexColor[1] == window.closeButton.text.textColor[1]
    and window.settingsButton.icon.vertexColor[2] == window.closeButton.text.textColor[2]
    and window.settingsButton.icon.vertexColor[3] == window.closeButton.text.textColor[3],
    "settings gear showed a tooltip or used the wrong hover color")
window.settingsButton.scripts.OnLeave(window.settingsButton)
window.closeButton.scripts.OnLeave(window.closeButton)
assert(not GameTooltip.shown
    and window.settingsButton.icon.vertexColor[1] == window.closeButton.text.textColor[1]
    and window.settingsButton.icon.vertexColor[2] == window.closeButton.text.textColor[2]
    and window.settingsButton.icon.vertexColor[3] == window.closeButton.text.textColor[3],
    "settings gear did not restore its normal state")
assert(window.lootTab.indicator.shown and not window.historyTab.indicator.shown
    and not window.plusTab.indicator.shown and not window.rulesTab.indicator.shown
    and not window.settingsButton.indicator.shown,
    "initial header button states are incorrect")
for channel = 1, 4 do
    assert(window.settingsButton.background.color[channel] == window.header.color[channel],
        "settings background does not blend into the header")
end
assert(window.settingsButton.highlight.color[4] == 0 and window.settingsButton.pressed.color[4] == 0,
    "settings gear still has a hover or pressed background")

print("window_chrome tests passed")
