local env = assert(loadfile("tests\\support\\ui.lua"))()
setfenv(1, env)

openTestSettings()

holdCloseFades = true
window.closeButton.scripts.OnClick()
assert(window.shown and window.fadeOut.playing, "close button did not start a fade")
window:Show()
assert(not window.closing and not window.fadeOut.playing, "reopening did not cancel the close fade")

window.closeButton.scripts.OnClick()
window.fadeOut.scripts.OnFinished()
assert(not window.shown and not window.closing, "finished fade did not close the window")

EML.ToggleSettings()
assert(settings.closing, "toggling open settings did not fade them out")
EML.ToggleSettings()
assert(settings.shown and not settings.closing, "toggling fading settings did not reopen them")
holdCloseFades = false

local button = settings.saveButton
button.scripts.OnEnter(button)
assert(button.highlightFade.playing, "hover did not fade in the highlight")
button.scripts.OnMouseDown(button)
assert(button.text.point[3] == -1, "pressed label did not move down")
button.scripts.OnMouseUp(button)
assert(not button.text.point[3], "released label did not return to center")

local function green(remaining) return select(2, EML.CountdownColor(remaining)) end
assert(green(10) == green(5) and green(4) < green(5) and green(3) < green(4) and green(1) == green(3),
    "countdown color did not shift to red over the final seconds")
