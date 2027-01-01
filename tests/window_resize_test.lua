setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
mouseDown = true
window.resizeGrip.scripts.OnMouseDown(window.resizeGrip, "LeftButton")
window.resizeGrip.scripts.OnUpdate()
assert(window:GetScale() == 1, "resize click moved the window")
local width = window:GetWidth()
cursorX, cursorY = 500, 100 - 100 * UIParent:GetEffectiveScale()
window.resizeGrip.scripts.OnUpdate()
assert(math.abs(window.height - 560) < 0.00001 and window.width == width and window:GetScale() == 1,
    "dragging did not change only the height")
assert(window:GetLeft() == 100 and window:GetTop() == 900, "resize moved the top-left corner")
cursorY = -10000
window.resizeGrip.scripts.OnUpdate()
assert(window.height == 900, "resize extended below the screen")
cursorY = 10000
window.resizeGrip.scripts.OnUpdate()
assert(window.height == 260, "resize went below the minimum height")
mouseDown = false
window.resizeGrip.scripts.OnMouseUp()
assert(not window.resizeGrip.scripts.OnUpdate, "resize did not stop")
assert(EZMasterLootDB.windowHeight == 260, "window height was not saved")
assert(EZMasterLootDB.windowRelativePoint == "BOTTOMLEFT", "resize anchor was not saved")

settings.sizePlus.scripts.OnClick()
assert(window:GetScale() == 1.05 and settings:GetScale() == 1.05 and EZMasterLootDB.windowScale == 1.05
    and settings.windowSizeEdit:GetText() == "105", "window size stepper did not scale both windows")
assert(math.abs(window:GetLeft() * window:GetScale() - 100) < 0.00001
    and math.abs(window:GetTop() * window:GetScale() - 900) < 0.00001, "scaling moved the top-left corner")
for _ = 1, 20 do settings.sizePlus.scripts.OnClick() end
assert(window:GetScale() == 1.5, "window size exceeded the maximum")
for _ = 1, 20 do settings.sizeMinus.scripts.OnClick() end
assert(window:GetScale() == 0.65, "window size went below the minimum")
window.settingsButton.scripts.OnClick()
assert(not settings.shown, "custom settings button did not close settings")
window.closeButton.scripts.OnClick()
assert(not window.shown, "close button did not hide the window")
SlashCmdList.EZMASTERLOOT("")
assert(window.shown, "window did not reopen")

print("window_resize tests passed")
