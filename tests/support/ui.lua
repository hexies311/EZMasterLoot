local env = assert(loadfile("tests\\support\\environment.lua"))()
setfenv(1, env)

frames, named = {}, {}
local methods = {}
local mt = {__index = methods}

for _, name in ipairs({
    "SetMovable", "EnableMouse", "RegisterForDrag", "SetFrameStrata",
    "SetFrameLevel", "SetBackdrop", "SetBackdropColor", "SetBackdropBorderColor", "SetAutoFocus",
    "SetAllPoints",
    "SetJustifyH", "SetFontObject", "SetShadowColor",
    "SetNormalFontObject", "SetOwner", "SetNormalTexture", "SetHighlightTexture",
    "SetPushedTexture", "SetDisabledTexture", "SetWordWrap", "SetTextInsets", "EnableMouseWheel",
    "SetMultiLine", "SetRotation",
}) do methods[name] = function() end end

local function object(kind, name, parent)
    local o = setmetatable({kind = kind, name = name, parent = parent, shown = true, scripts = {}}, mt)
    frames[#frames + 1] = o
    if name then named[name] = o end
    return o
end

function methods:SetScript(name, fn) self.scripts[name] = fn end
function methods:GetScript(name) return self.scripts[name] end
function methods:RegisterEvent(name)
    self.events = self.events or {}
    self.events[name] = true
end
function methods:HookScript(name, fn)
    local original = self.scripts[name]
    self.scripts[name] = function(...)
        if original then original(...) end
        fn(...)
    end
end
function methods:GetName() return self.name end
function methods:SetFrameStrata(strata) self.strata = strata end
function methods:SetFrameLevel(level) self.frameLevel = level end
function methods:Raise() self.raised = (self.raised or 0) + 1 end
function methods:IsEnabled() return self.enabled ~= false end
function methods:Enable()
    self.enabled = true
    if self.scripts.OnEnable then self.scripts.OnEnable(self) end
end
function methods:Disable()
    self.enabled = false
    if self.scripts.OnDisable then self.scripts.OnDisable(self) end
end
function methods:GetThumbTexture() return self.thumb end
function methods:GetRegions()
    local regions = {}
    for _, child in ipairs(frames) do
        if child.parent == self and (child.kind == "FontString" or child.kind == "Texture") then
            regions[#regions + 1] = child
        end
    end
    return unpack(regions)
end
function methods:EnableMouse(value) self.mouseEnabled = value end
function methods:CreateFontString(_, _, font)
    local text = object("FontString", nil, self)
    text.fontObject = font
    return text
end
function methods:SetFontObject(font) self.fontObject = font end
function methods:CreateTexture(_, layer)
    local texture = object("Texture", nil, self)
    texture.layer = layer
    return texture
end
function methods:CreateAnimationGroup() return object("AnimationGroup", nil, self) end
function methods:CreateAnimation(kind) return object(kind .. "Animation", nil, self) end
function methods:SetLooping(looping) self.looping = looping end
function methods:IsPlaying() return self.playing or false end
function methods:SetBlendMode(mode) self.blendMode = mode end
function methods:SetFromAlpha(alpha) self.fromAlpha = alpha end
function methods:SetToAlpha(alpha) self.toAlpha = alpha end
function methods:SetOffset(x, y) self.offset = {x, y} end
function methods:SetDuration(duration) self.duration = duration end
function methods:SetOrder(order) self.order = order end
function methods:SetSmoothing(smoothing) self.smoothing = smoothing end
function methods:SetToFinalAlpha(value) self.toFinalAlpha = value end
function methods:Play()
    self.playing = true
    self.playCount = (self.playCount or 0) + 1
    -- Close fades finish at once unless a test holds them to inspect the fading state.
    if self.ezMasterLootCloseFade and not holdCloseFades then
        self.playing = false
        self.scripts.OnFinished(self)
    end
end
function methods:Stop() self.playing = false end
function methods:Finish()
    self.playing = false
    if self.toFinalAlpha then
        for _, animation in ipairs(frames) do
            if animation.parent == self and animation.kind == "AlphaAnimation" then
                self.parent:SetAlpha(animation.toAlpha)
            end
        end
    end
    if self.scripts.OnFinished then self.scripts.OnFinished(self) end
end
function methods:SetText(text)
    self.label = text
    if self.kind == "EditBox" and self.scripts.OnTextChanged then self.scripts.OnTextChanged(self, false) end
end
function methods:GetText() return self.label or "" end
function methods:GetStringWidth()
    local text = (self.label or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return #text * 5
end
function methods:RegisterForClicks(...) self.clicks = {...} end
function methods:SetParent(parent) self.parent = parent end
function methods:SetPoint(...) self.point = {...} end
function methods:ClearAllPoints() self.point = nil end
function methods:SetSize(width, height) self.width, self.height = width, height end
function methods:SetWidth(width) self.width = width end
function methods:SetHeight(height) self.height = height end
function methods:StartMoving() self.moving = true end
function methods:StopMovingOrSizing() self.moving = false end
function methods:SetScrollChild(child) self.scrollChild = child end
function methods:UpdateScrollChildRect() end
function methods:GetVerticalScrollRange()
    if self.verticalScrollRange then return self.verticalScrollRange end
    return math.max(0, (self.scrollChild and self.scrollChild.height or 0) - (self.height or 0))
end
function methods:EnableMouseWheel(value) self.mouseWheelEnabled = value end
function methods:SetVerticalScroll(offset) self.scrollOffset = offset end
function methods:GetVerticalScroll() return self.scrollOffset or 0 end
function methods:SetFocus()
    self.focused = true
    self.highlighted = true
    self.focusCalls = (self.focusCalls or 0) + 1
end
function methods:ClearFocus() self.focused = false end
function methods:HasFocus() return self.focused or false end
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:SetTexture(texture) self.texture = texture end
function methods:SetAtlas(atlas) self.atlas = atlas end
function methods:SetTexCoord(...) self.texCoord = {...} end
function methods:SetDesaturated(value) self.desaturated = value end
function methods:SetTextColor(r, g, b, a) self.textColor = {r, g, b, a} end
function methods:SetClampedToScreen(value) self.clamped = value end
function methods:IsMouseOver() return self.mouseOver or false end
function methods:SetAlpha(alpha) self.alpha = alpha end
function methods:GetAlpha() return self.alpha == nil and 1 or self.alpha end
function methods:SetScale(scale) self.scale = scale end
function methods:SetColorTexture(r, g, b, a) self.color = {r, g, b, a} end
function methods:SetVertexColor(r, g, b, a)
    self.vertexColor = {r, g, b, a}
    -- Sliced art is tinted instead of filled, so expose the tint as its color.
    if self.sliceMargins then self.color = self.vertexColor end
end
function methods:SetTextureSliceMargins(...) self.sliceMargins = {...} end
function methods:SetTextureSliceMode(mode) self.sliceMode = mode end
function methods:Show() self.shown = true end
function methods:Hide()
    self.shown = false
    if self.kind == "EditBox" then self:ClearFocus() end
    if self.search then self.search:ClearFocus() end
end
function methods:IsShown() return self.shown end
function methods:GetFrameLevel() return self.frameLevel or 1 end
function methods:GetScale() return self.scale or 1 end
function methods:GetEffectiveScale()
    return self.effectiveScale or (self.parent and self.parent:GetEffectiveScale() * self:GetScale()) or self:GetScale()
end
function methods:GetPoint()
    if self.point and self.point[2] == UIParent then return unpack(self.point) end
    return "CENTER", UIParent, "CENTER", 0, 0
end
function methods:GetLeft()
    if self.point and self.point[3] == "BOTTOMLEFT" then return self.point[4] end
    return 100
end
function methods:GetTop()
    if self.point and self.point[3] == "BOTTOMLEFT" then return self.point[5] end
    return 900
end
function methods:GetObjectType() return self.kind end
function methods:GetChildren()
    local children = {}
    for _, child in ipairs(frames) do
        if child.parent == self and child.kind ~= "FontString" and child.kind ~= "Texture" then
            children[#children + 1] = child
        end
    end
    return unpack(children)
end

UIParent = object("Frame", "UIParent")
UISpecialFrames = {}
UIParent:SetSize(1920, 1080)
UIParent.effectiveScale = 0.8
Minimap = object("Frame", "Minimap", UIParent)
GameTooltip = object("GameTooltip")
function GameTooltip:AddLine(text) self.lastAddedLine = text end
SlashCmdList = {}
useGlobalScrollControls = false
function CreateFrame(kind, name, parent, template)
    local o = object(kind, name, parent)
    o.template = template
    if template == "BasicFrameTemplateWithInset" then o.TitleBg = object("Texture") end
    if template == "UIPanelScrollFrameTemplate" then
        local bar = object("Slider", name and name .. "ScrollBar", o)
        o.ScrollBar = bar
        bar.oldTrack = bar:CreateTexture(nil, "BACKGROUND")
        bar.thumb = bar:CreateTexture(nil, "ARTWORK")
        bar.ScrollUpButton = object("Button", nil, bar)
        bar.ScrollDownButton = object("Button", nil, bar)
        for _, button in ipairs({bar.ScrollUpButton, bar.ScrollDownButton}) do
            button:SetScript("OnClick", function(self) self.originalClicks = (self.originalClicks or 0) + 1 end)
        end
        if useGlobalScrollControls then
            _G[bar.name] = bar
            _G[bar.name .. "ScrollUpButton"] = bar.ScrollUpButton
            _G[bar.name .. "ScrollDownButton"] = bar.ScrollDownButton
            o.ScrollBar, bar.ScrollUpButton, bar.ScrollDownButton = nil, nil, nil
        end
    end
    return o
end
cursorX, cursorY, mouseDown = 100, 100, false
clock = 0
function GetTime() return clock end
function GetCursorPosition() return cursorX, cursorY end
function IsMouseButtonDown() return mouseDown end
function time() return 100 end
function date() return "now" end
function GetNumLootItems() return 0 end
function UnitExists() return false end

applySkin = nil
EllesmereUI = {RegisterSkin = function(_, callback) applySkin = callback end}
menuModifiers = {}
Menu = {ModifyMenu = function(tag, callback) menuModifiers[tag] = callback end}
nativeSelectBody, nativeGiveBody = nil, nil
nativeHookCounts = {}
function MasterLooterFrame_SelectLootRecipient(...)
    if nativeSelectBody then nativeSelectBody(...) end
end
function MasterLooterFrame_GiveMasterLoot(...)
    if nativeGiveBody then nativeGiveBody(...) end
end
function hooksecurefunc(name, callback, methodCallback)
    if type(name) == "table" then
        local target, method = name, callback
        local original = target[method]
        target[method] = function(...)
            original(...)
            methodCallback(...)
        end
        return
    end
    local original = _G[name]
    nativeHookCounts[name] = (nativeHookCounts[name] or 0) + 1
    _G[name] = function(...)
        original(...)
        callback(...)
    end
end
ForeverLootDB = {rollSeconds = 31, history = {{recipient = "OldPlayer"}}}
autoLootProbe = {value = "1", reads = 0, writes = 0,
    oldGet = GetCVar, oldSet = SetCVar, oldNamespace = C_CVar}
GetCVar = function(name)
    if name == "autoLootDefault" then autoLootProbe.reads = autoLootProbe.reads + 1 end
    return autoLootProbe.value
end
SetCVar = function(name, value)
    if name == "autoLootDefault" then
        autoLootProbe.writes = autoLootProbe.writes + 1
        autoLootProbe.value = value
    end
end
C_CVar = {GetCVar = GetCVar, SetCVar = SetCVar}
EML = {}
assert(loadfile("src\\loot\\NativeAssignSkin.lua"))("EZMasterLoot", EML)
assert(loadfile("src\\sharing\\Sync.lua"))("EZMasterLoot", EML)
local addonFiles = {}
for line in io.lines("EZMasterLoot.toc") do
    local file = line:match("^([%w_\\]+%.lua)%s*$")
    if file and not file:match("NativeAssignSkin%.lua$") and not file:match("\\Sync%.lua$") then
        addonFiles[#addonFiles + 1] = assert(loadfile(file))
    end
end
function loadAddon(name, namespace)
    for _, chunk in ipairs(addonFiles) do chunk(name, namespace) end
end
loadAddon("EZMasterLoot", EML)
-- Tests use their own unclassed sample rollers, independent of the shipped names.
defaultTestPlayers = EML.testPlayers
EML.testPlayers = {
    {name = "TestPlayerA", value = 96}, {name = "TestPlayerB", value = 84},
    {name = "TestPlayerC", value = 71}, {name = "TestPlayerD", value = 43},
}

eventFrame = nil
for _, frame in ipairs(frames) do
    if frame.scripts.OnEvent then eventFrame = frame end
end
assert(eventFrame, "event frame missing")
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_LOGIN")
assert(EZMasterLootDB.rollSeconds == 10 and #EZMasterLootDB.history == 0
    and ForeverLootDB.rollSeconds == 31 and #ForeverLootDB.history == 1,
    "fresh addon reused or modified the previous addon's saved data")
ForeverLootDB = nil

window = named.EZMasterLootFrame

function isVisible(frame)
    while frame do
        if not frame.shown then return false end
        frame = frame.parent
    end
    return true
end

function visibleButton(label)
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and isVisible(frame) and frame.label == label then return frame end
    end
end

function visibleText(fragment)
    for _, frame in ipairs(frames) do
        if frame.kind == "FontString" and isVisible(frame) and type(frame.label) == "string"
            and frame.label:find(fragment, 1, true) then
            return frame
        end
    end
end

function rollRow(name)
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and isVisible(frame) and frame.score and frame.text.label:find(name, 1, true) then
            return frame
        end
    end
end

function lootRow(name)
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and isVisible(frame) and frame.selection
            and frame.text.label:find(name, 1, true) then
            return frame
        end
    end
end

function historyPlayerRow(name)
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and isVisible(frame) and frame.historyPlayer and frame.text.label == name then
            return frame
        end
    end
end

function itemButtons(row)
    local buttons = {}
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and frame ~= row.deleteButton and isVisible(frame)
            and frame.point and frame.point[2] == row then
            buttons[#buttons + 1] = frame
        end
    end
    table.sort(buttons, function(a, b) return a.point[4] < b.point[4] end)
    return buttons
end

function rollButton(row, label)
    for _, button in ipairs(itemButtons(row)) do
        if (label == "GIVE" and button == row.giveButton)
            or (row.iconButtons and row.iconButtons[label] == button)
            or (button.text and button.text.label == label) then return button end
    end
end

function statusRow(name)
    for _, frame in ipairs(frames) do
        if frame.kind == "Frame" and isVisible(frame) and frame.countBox
            and frame.text.label == name then return frame end
    end
end

-- Finds a raid's card on the open raid list.
function raidCard(raid)
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and isVisible(frame) and frame.date and frame.raid == raid then return frame end
    end
end

-- Opens a record's card on the raid list (nil opens Global), with fresh view state.
function openRaid(raid)
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and isVisible(frame) and frame.date
            and frame.disclosure.label == "-" then
            frame.scripts.OnClick()
            break
        end
    end
    local card = raidCard(raid)
    assert(card, "raid record is not listed")
    card.scripts.OnClick()
end

function removeStanding(name)
    rollButton(statusRow(name), "MENU").scripts.OnClick()
    actionButton("REMOVE").scripts.OnClick()
end

function standingsTrash()
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and isVisible(frame) and frame.tooltip == "Clear all +1 records" then
            return frame
        end
    end
end

function actionButton(label)
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and isVisible(frame) and frame.text and frame.text.label == label then
            return frame
        end
    end
end

function assertActionAppearance(button, reference)
    assert(button.border and button.highlight and button.highlight.layer == "ARTWORK"
        and button.background.color[4] == 1, "action button is missing its border or hover state")
    for channel = 1, 4 do
        assert(button.border.color[channel] == reference.border.color[channel]
            and button.highlight.color[channel] == reference.highlight.color[channel],
            "action button chrome is inconsistent")
    end
    for channel = 1, 3 do
        assert(button.background.color[channel] >= 0.09 and button.background.color[channel] <= 0.20,
            "action button background is not a muted surface")
    end
end

function historyDetails()
    local details = {}
    for _, frame in ipairs(frames) do
        if frame.historyDetail and isVisible(frame) then
            details[#details + 1] = frame
        end
    end
    table.sort(details, function(a, b) return a.point[3] > b.point[3] end)
    return details
end

function recentHistoryRows()
    local rows = {}
    for _, frame in ipairs(frames) do
        if frame.historyRecent and isVisible(frame) then rows[#rows + 1] = frame end
    end
    table.sort(rows, function(a, b) return a.point[3] > b.point[3] end)
    return rows
end

function countdownBar()
    for _, frame in ipairs(frames) do
        if frame.kind == "Texture" and frame.layer == "ARTWORK" and isVisible(frame)
            and frame.height == 5 and frame.point and frame.point[2] == 0 then return frame end
    end
end

function rollSeconds(seconds)
    return visibleText("|cffffc66d" .. seconds .. "s|r")
end

function cancelRollButton()
    return actionButton("Cancel roll") or actionButton("Clear roll")
end

function openTestSettings()
    SlashCmdList.EZMASTERLOOT("test")
    window.settingsButton.scripts.OnClick()
    settings = named.EZMasterLootSettings
end

function setupLiveLoot()
    function GetNumLootItems() return 1 end
    liveQuality = 3
    oldQualityColors = ITEM_QUALITY_COLORS
    ITEM_QUALITY_COLORS = {[3] = {r = 0.2, g = 0.4, b = 0.9}}
    function GetLootSlotInfo() return "test-icon", "Live Item", nil, nil, liveQuality end
    liveItemLink = nil
    function GetLootSlotLink() return liveItemLink end
    function UnitExists(unit) return unit == "target" end
    function UnitGUID() return "live-corpse" end
    function UnitName() return "Live Boss" end
    liveAwards = 0
    function GetMasterLootCandidate(slot, index)
        if slot == 1 and index == 1 then return "LivePlayer" end
    end
    function GiveMasterLoot() liveAwards = liveAwards + 1 end
end

return env
