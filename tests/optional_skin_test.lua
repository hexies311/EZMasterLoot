setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
settings.closeButton.scripts.OnClick()
EZMasterLootDB.confirmAwards = false

window.rulesTab.scripts.OnClick()
window.historyTab.scripts.OnClick()

local skin = setmetatable({}, {__index = function(_, name)
    return function() error("EllesmereUI skinned an addon window (" .. name .. ")") end
end})
local nativeAssign = EML.ApplyNativeAssignSkin
EML.ApplyNativeAssignSkin = nil
applySkin(skin)
EML.ApplyNativeAssignSkin = nativeAssign
assert(named.EZMasterLootFrame.shellBackground.shown and window.closeButton.icon.shown
    and settings.shellBackground.shown and settings.closeButton.icon.shown,
    "optional skin replaced the addon's own design")

print("optional_skin tests passed")
