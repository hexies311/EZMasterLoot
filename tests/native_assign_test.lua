setfenv(1, assert(loadfile("tests\\support\\environment.lua"))())

local events, inCombat
local function region()
    return {SetAlpha = function(self, alpha) self.alpha = alpha end}
end
local function player()
    return {Name = {}, click = function() return "native click" end}
end
local loot = {
    left = 200, right = 420, scale = 1,
    GetLeft = function(self) return self.left end,
    GetRight = function(self) return self.right end,
    GetEffectiveScale = function(self) return self.scale end,
    IsProtected = function() return false end,
}
local frame = {
    shown = true, width = 216, scale = 1,
    NineSlice = {}, CloseButton = {}, TitleContainer = {TitleText = {}},
    Item = {NameBorderLeft = region(), NameBorderMid = region(), NameBorderRight = region(),
        Icon = {}, IconBorder = region(), ItemName = {}},
    player1 = player(),
    IsShown = function(self) return self.shown end,
    IsForbidden = function() return false end,
    IsProtected = function(self) return self.protected end,
    GetEffectiveScale = function(self) return self.scale end,
    GetWidth = function(self) return self.width end,
    ClearAllPoints = function(self) self.point = nil end,
    SetPoint = function(self, ...) self.point = {...} end,
}
UIParent = {
    GetLeft = function() return 0 end,
    GetRight = function() return 1000 end,
    GetEffectiveScale = function() return 1 end,
}
LootFrame, MasterLooterFrame = loot, frame
InCombatLockdown = function() return inCombat end
CreateFrame = function()
    events = {registered = {}}
    function events:RegisterEvent(name) self.registered[name] = true end
    function events:SetScript(_, fn) self.onEvent = fn end
    return events
end
local hookCount = {}
hooksecurefunc = function(name, callback)
    local original = _G[name]
    hookCount[name] = (hookCount[name] or 0) + 1
    _G[name] = function(...)
        original(...)
        callback(...)
    end
end

local ns = {}
assert(loadfile("src\\loot\\NativeAssignSkin.lua"))("EZMasterLoot", ns)
events.onEvent(events, "PLAYER_LOGIN")
assert(not hookCount.MasterLooterFrame_Show, "hooks installed before Blizzard functions existed")

function MasterLooterFrame_UpdatePlayers()
    frame.player11 = frame.player11 or player()
end
function MasterLooterFrame_Show()
    MasterLooterFrame_UpdatePlayers()
    frame:SetPoint("TOPLEFT", {}, "TOPLEFT", 0, 0)
end
events.onEvent(events, "ADDON_LOADED")
events.onEvent(events, "ADDON_LOADED")
assert(hookCount.MasterLooterFrame_Show == 1 and hookCount.MasterLooterFrame_UpdatePlayers == 1,
    "native hooks were not installed exactly once")
MasterLooterFrame_Show()
assert(frame.point[1] == "TOPLEFT" and frame.point[2] == loot and frame.point[3] == "TOPRIGHT",
    "assignment panel was not anchored beside the loot window after Blizzard positioned it")
assert(frame.player1.click() == "native click" and frame.Item.IconBorder.alpha == nil,
    "repositioning altered native assignment controls")

loot.left, loot.right = 800, 990
MasterLooterFrame_Show()
assert(frame.point[1] == "TOPRIGHT" and frame.point[2] == loot and frame.point[3] == "TOPLEFT",
    "assignment panel did not switch sides near the right screen edge")
loot.left, loot.right, loot.scale = 400, 490, 2
MasterLooterFrame_Show()
assert(frame.point[1] == "TOPRIGHT", "side selection ignored UI scale")
loot.left, loot.right, loot.scale, frame.width = 500, 720, 1, 200
MasterLooterFrame_Show()
assert(frame.point[1] == "TOPLEFT", "panel switched sides despite sufficient space")
frame.width = 450
MasterLooterFrame_UpdatePlayers()
assert(frame.point[1] == "TOPRIGHT", "resizing the player list did not update the side")

local calls = {buttons = {}, fonts = {}}
local skin = {
    Shell = function(value) calls.shell = (calls.shell or 0) + 1; assert(value == frame) end,
    FadeNineSlice = function(value) calls.nine = value end,
    CloseButton = function(value) calls.close = value end,
    Font = function(value) calls.fonts[value] = (calls.fonts[value] or 0) + 1 end,
    White = function(value) calls.title = value end,
    SquareIcon = function(value) calls.icon = value end,
    Button = function(value) calls.buttons[value] = (calls.buttons[value] or 0) + 1 end,
}
frame.protected, inCombat = true, true
ns.ApplyNativeAssignSkin(skin)
MasterLooterFrame_Show()
assert(not calls.shell and frame.point[2] ~= loot, "protected frame changed during combat")
inCombat = false
events.onEvent(events, "PLAYER_REGEN_ENABLED")
assert(calls.shell == 1 and frame.point[2] == loot, "deferred skin and positioning did not apply after combat")
assert(calls.nine == frame.NineSlice and calls.close == frame.CloseButton
    and calls.title == frame.TitleContainer.TitleText and calls.icon == frame.Item.Icon,
    "assignment panel chrome was not skinned")
assert(frame.Item.NameBorderLeft.alpha == 0 and frame.Item.NameBorderMid.alpha == 0
    and frame.Item.NameBorderRight.alpha == 0 and frame.Item.IconBorder.alpha == nil,
    "item art was not cleaned up or the quality border was hidden")
assert(calls.buttons[frame.player1] == 1 and calls.buttons[frame.player11] == 1,
    "existing player buttons were not skinned")
frame.player2 = player()
MasterLooterFrame_UpdatePlayers()
assert(calls.buttons[frame.player2] == 1 and calls.buttons[frame.player1] == 1 and calls.shell == 1,
    "new player buttons were not skinned once without repainting existing controls")
assert(frame.player2.click() == "native click", "skinning replaced a native player action")

print("EZMasterLoot native assignment skin tests passed")
