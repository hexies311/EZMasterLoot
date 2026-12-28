setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
mouseDown = true
window.resizeGrip.scripts.OnMouseDown(window.resizeGrip, "LeftButton")
window.resizeGrip.scripts.OnUpdate()
assert(window:GetScale() == 1, "resize click moved the window")
cursorX, cursorY = 186, 8
window.resizeGrip.scripts.OnUpdate()
assert(math.abs(window:GetScale() - 1.25) < 0.00001, "window did not scale proportionally")
assert(math.abs(window:GetLeft() * window:GetScale() - 100) < 0.00001, "resize moved the left edge")
assert(math.abs(window:GetTop() * window:GetScale() - 900) < 0.00001, "resize moved the top edge")
assert(settings:GetScale() == window:GetScale(), "settings did not follow window scale")
cursorX, cursorY = 10000, -10000
window.resizeGrip.scripts.OnUpdate()
assert(window:GetScale() == 1.5, "resize exceeded maximum scale")
cursorX, cursorY = -10000, 10000
window.resizeGrip.scripts.OnUpdate()
assert(window:GetScale() == 0.65, "resize exceeded minimum scale")
cursorX, cursorY = 186, 8
window.resizeGrip.scripts.OnUpdate()
mouseDown = false
window.resizeGrip.scripts.OnMouseUp()
assert(not window.resizeGrip.scripts.OnUpdate, "resize did not stop")
assert(EZMasterLootDB.windowScale == window:GetScale(), "window scale was not saved")
assert(EZMasterLootDB.windowRelativePoint == "BOTTOMLEFT", "resize anchor was not saved")
window.settingsButton.scripts.OnClick()
assert(not settings.shown, "custom settings button did not close settings")
window.closeButton.scripts.OnClick()
assert(not window.shown, "close button did not hide the window")
SlashCmdList.EZMASTERLOOT("")
assert(window.shown, "window did not reopen")

print("window_resize tests passed")
