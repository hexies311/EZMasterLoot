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
        and bar.thumb.width == 5 and bar.thumb.height == 40
        and bar.thumb.color[3] > bar.thumb.color[1] and bar.width == 8
        and bar.point[5] == 16 and window.scroll.scrollBarHideable,
        "scrollbar did not use the slim themed thumb")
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
assert(#window.borders == 4, "window border is incomplete")
assert(window.shellBorder.sliceMargins and window.shellBackground.sliceMargins
    and window.borders[1].alpha == 0, "square edges still cover the rounded background")
assert(window.shadow.vertexColor[1] == 0 and window.shadow.vertexColor[2] == 0
    and window.shadow.vertexColor[3] == 0, "white shadow artwork was not tinted black")
for _, button in ipairs({window.lootTab, window.historyTab, window.plusTab, window.rulesTab}) do
    assert(not button.template and button.indicator.color[4] > 0
        and button.highlight.layer == "ARTWORK" and button.highlight.color[4] > 0,
        "header button is not using the custom theme")
end
assert(window.lootTab.text.label == "Loot" and window.historyTab.text.label == "History"
    and window.plusTab.text.label == "Standings" and window.rulesTab.text.label == "Rules"
    and window.plusTab.text:GetStringWidth() + 16 <= window.plusTab.width,
    "header button labels changed")
assert(window.settingsButton.icon.texture:find("settings.tga", 1, true)
    and window.closeButton.icon.texture:find("collapse.tga", 1, true) and window.settingsButton.icon.width == 14
    and window.settingsButton.width == window.closeButton.width
    and window.settingsButton.point[5] == window.closeButton.point[3]
    and window.settingsButton.point[4] < window.closeButton.point[2] - window.closeButton.width,
    "settings button did not match the minimize button")
GameTooltip:Hide()
window.settingsButton.scripts.OnEnter(window.settingsButton)
assert(not GameTooltip.shown, "settings gear showed a tooltip")
window.closeButton.scripts.OnEnter(window.closeButton)
assert(GameTooltip.label == "Minimize to Minibar"
    and window.settingsButton.icon.vertexColor[1] == window.closeButton.icon.vertexColor[1]
    and window.settingsButton.icon.vertexColor[2] == window.closeButton.icon.vertexColor[2]
    and window.settingsButton.icon.vertexColor[3] == window.closeButton.icon.vertexColor[3],
    "minimize button was not explained or the header icons use different hover colors")
window.settingsButton.scripts.OnLeave(window.settingsButton)
window.closeButton.scripts.OnLeave(window.closeButton)
assert(not GameTooltip.shown
    and window.settingsButton.icon.vertexColor[1] == window.closeButton.icon.vertexColor[1]
    and window.settingsButton.icon.vertexColor[2] == window.closeButton.icon.vertexColor[2]
    and window.settingsButton.icon.vertexColor[3] == window.closeButton.icon.vertexColor[3],
    "settings gear did not restore its normal state")
assert(window.lootTab.indicator.shown and not window.historyTab.indicator.shown
    and not window.plusTab.indicator.shown and not window.rulesTab.indicator.shown,
    "initial header button states are incorrect")
for channel = 1, 4 do
    assert(window.settingsButton.background.color[channel] == window.closeButton.background.color[channel]
        and window.settingsButton.border.color[channel] == window.closeButton.border.color[channel],
        "header buttons do not share a frame")
end

openTestSettings()
do
    local function escapable(wanted)
        for _, name in ipairs(UISpecialFrames) do
            if name == wanted then return true end
        end
        return false
    end
    settings.scripts.OnShow(settings)
    assert(escapable("EZMasterLootSettings"), "Escape cannot close Settings")
    assert(not escapable("EZMasterLootFrame"), "Escape on Settings would also close the expanded view")
    settings:Hide()
    settings.scripts.OnHide(settings)
    assert(escapable("EZMasterLootFrame"), "Escape cannot close the expanded view after Settings")
    assert(not escapable("EZMasterLootActiveRollBar"), "Escape would dismiss the Minibar")
end
local item = lootRow("Thunderfury")
item.scripts.OnClick(item, "LeftButton")
itemButtons(item)[1].scripts.OnClick()
local content, scroll = window.scroll.scrollChild, window.scroll
local tabsWidth = window.lootTab.width + window.historyTab.width + window.plusTab.width
    + window.rulesTab.width + 3 * 4
assert(item.width == content.width and content.pool.itemTrack[1].width == item.width
    and tabsWidth == item.width and window.width - window.lootTab.point[2] + scroll.point[2] == item.width,
    "tabs, roll panel, and scroll viewport are not aligned with the item edges")
assert(scroll.ezMasterLootBar.point[4] + scroll.ezMasterLootBar.width <= -scroll.point[2],
    "the scrollbar extends beyond the window")

print("window_chrome tests passed")
