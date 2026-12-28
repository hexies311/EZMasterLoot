local frames, named = {}, {}
local methods = {}
local mt = {__index = methods}

for _, name in ipairs({
    "SetMovable", "EnableMouse", "RegisterForDrag", "SetFrameStrata",
    "SetFrameLevel", "SetBackdrop", "SetBackdropColor", "SetBackdropBorderColor", "SetAutoFocus",
    "SetAllPoints",
    "SetJustifyH", "SetFontObject",
    "SetNormalFontObject", "SetOwner", "SetNormalTexture", "SetHighlightTexture",
    "SetPushedTexture", "SetDisabledTexture", "SetWordWrap", "SetTextInsets", "EnableMouseWheel",
}) do methods[name] = function() end end

local function object(kind, name, parent)
    local o = setmetatable({kind = kind, name = name, parent = parent, shown = true, scripts = {}}, mt)
    frames[#frames + 1] = o
    if name then named[name] = o end
    return o
end

function methods:SetScript(name, fn) self.scripts[name] = fn end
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
function methods:SetFromAlpha(alpha) self.fromAlpha = alpha end
function methods:SetToAlpha(alpha) self.toAlpha = alpha end
function methods:SetDuration(duration) self.duration = duration end
function methods:SetOrder(order) self.order = order end
function methods:Play()
    self.playing = true
    self.playCount = (self.playCount or 0) + 1
end
function methods:Stop() self.playing = false end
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
function methods:SetDesaturated(value) self.desaturated = value end
function methods:SetTextColor(r, g, b, a) self.textColor = {r, g, b, a} end
function methods:SetClampedToScreen(value) self.clamped = value end
function methods:IsMouseOver() return self.mouseOver or false end
function methods:SetAlpha(alpha) self.alpha = alpha end
function methods:SetScale(scale) self.scale = scale end
function methods:SetColorTexture(r, g, b, a) self.color = {r, g, b, a} end
function methods:SetVertexColor(r, g, b, a) self.vertexColor = {r, g, b, a} end
function methods:Show() self.shown = true end
function methods:Hide()
    self.shown = false
    if self.kind == "EditBox" then self:ClearFocus() end
    if self.search then self.search:ClearFocus() end
end
function methods:IsShown() return self.shown end
function methods:GetFrameLevel() return 1 end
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
UIParent:SetSize(1920, 1080)
UIParent.effectiveScale = 0.8
Minimap = object("Frame", "Minimap", UIParent)
GameTooltip = object("GameTooltip")
function GameTooltip:AddLine(text) self.lastAddedLine = text end
SlashCmdList = {}
local useGlobalScrollControls = false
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
local cursorX, cursorY, mouseDown = 100, 100, false
local clock = 0
function GetTime() return clock end
function GetCursorPosition() return cursorX, cursorY end
function IsMouseButtonDown() return mouseDown end
function time() return 100 end
function date() return "now" end
function GetNumLootItems() return 0 end
function UnitExists() return false end

local applySkin
EllesmereUI = {RegisterSkin = function(_, callback) applySkin = callback end}
local menuModifiers = {}
Menu = {ModifyMenu = function(tag, callback) menuModifiers[tag] = callback end}
local nativeSelectBody, nativeGiveBody
local nativeHookCounts = {}
function MasterLooterFrame_SelectLootRecipient(...)
    if nativeSelectBody then nativeSelectBody(...) end
end
function MasterLooterFrame_GiveMasterLoot(...)
    if nativeGiveBody then nativeGiveBody(...) end
end
function hooksecurefunc(name, callback)
    local original = _G[name]
    nativeHookCounts[name] = (nativeHookCounts[name] or 0) + 1
    _G[name] = function(...)
        original(...)
        callback(...)
    end
end
ForeverLootDB = {rollSeconds = 31, history = {{recipient = "OldPlayer"}}}
local autoLootProbe = {value = "1", reads = 0, writes = 0,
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
local EML = {}
assert(loadfile("NativeAssignSkin.lua"))("EZMasterLoot", EML)
local loadAddon = assert(loadfile("EZMasterLoot.lua"))
loadAddon("EZMasterLoot", EML)

local eventFrame
for _, frame in ipairs(frames) do
    if frame.scripts.OnEvent then eventFrame = frame end
end
assert(eventFrame, "event frame missing")
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_LOGIN")
assert(EZMasterLootDB.rollSeconds == 10 and #EZMasterLootDB.history == 0
    and ForeverLootDB.rollSeconds == 31 and #ForeverLootDB.history == 1,
    "fresh addon reused or modified the previous addon's saved data")
ForeverLootDB = nil
assert(named.EZMasterLootFrame.shellBackground.shown, "custom shell missing without a skin")
local window = named.EZMasterLootFrame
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

local function isVisible(frame)
    while frame do
        if not frame.shown then return false end
        frame = frame.parent
    end
    return true
end

local function visibleButton(label)
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and isVisible(frame) and frame.label == label then return frame end
    end
end

local function visibleText(fragment)
    for _, frame in ipairs(frames) do
        if frame.kind == "FontString" and isVisible(frame) and type(frame.label) == "string"
            and frame.label:find(fragment, 1, true) then
            return frame
        end
    end
end

local function rollRow(name)
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and isVisible(frame) and frame.score and frame.text.label:find(name, 1, true) then
            return frame
        end
    end
end

local function lootRow(name)
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and isVisible(frame) and frame.selection
            and frame.text.label:find(name, 1, true) then
            return frame
        end
    end
end

local function historyPlayerRow(name)
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and isVisible(frame) and frame.historyPlayer and frame.text.label == name then
            return frame
        end
    end
end

local function itemButtons(row)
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

local function rollButton(row, label)
    for _, button in ipairs(itemButtons(row)) do
        if button.text.label == label then return button end
    end
end

local function statusRow(name)
    for _, frame in ipairs(frames) do
        if frame.kind == "Frame" and isVisible(frame) and frame.countBox
            and frame.text.label == name then return frame end
    end
end

local function actionButton(label)
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and isVisible(frame) and frame.text and frame.text.label == label then
            return frame
        end
    end
end

local function assertActionAppearance(button, reference)
    assert(button.border and button.highlight and button.highlight.layer == "HIGHLIGHT"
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

local function historyDetails()
    local details = {}
    for _, frame in ipairs(frames) do
        if frame.historyDetail and isVisible(frame) then
            details[#details + 1] = frame
        end
    end
    table.sort(details, function(a, b) return a.point[3] > b.point[3] end)
    return details
end

local function recentHistoryRows()
    local rows = {}
    for _, frame in ipairs(frames) do
        if frame.historyRecent and isVisible(frame) then rows[#rows + 1] = frame end
    end
    table.sort(rows, function(a, b) return a.point[3] > b.point[3] end)
    return rows
end

local function countdownBar()
    for _, frame in ipairs(frames) do
        if frame.kind == "Texture" and frame.layer == "ARTWORK" and isVisible(frame)
            and frame.height == 5 and frame.point and frame.point[2] == 6 then return frame end
    end
end

do
    local oldRaid, oldChat, oldInfo, oldPrint = IsInRaid, SendChatMessage, C_ChatInfo, print
    local raid, restricted, messages, output = false, false, {}, {}
    IsInRaid = function() return raid end
    SendChatMessage = function(message, channel) messages[#messages + 1] = {message, channel} end
    C_ChatInfo = {InChatMessagingLockdown = function() return restricted end}
    print = function(message) output[#output + 1] = message end
    local wasShown = window.shown
    window:Show()
    window.rulesTab.scripts.OnClick()
    local rules, discord = window.lootRulesEdit, window.discordLinkEdit
    local rulesButton, discordButton = window.lootRulesAnnounceButton, window.discordLinkAnnounceButton
    assert(window.rulesTab.indicator.shown and not window.lootTab.indicator.shown
        and isVisible(rules) and isVisible(discord) and isVisible(rulesButton) and isVisible(discordButton),
        "loot rules tab did not show both announcement fields")
    assert(rulesButton.point[4] > rules.point[4] + rules.width
        and discordButton.point[4] > discord.point[4] + discord.width,
        "announcement buttons overlap their fields")
    rules:SetText("   ")
    rulesButton.scripts.OnClick()
    assert(#messages == 0 and output[#output]:find("Enter loot rules", 1, true),
        "empty loot rules were not rejected")
    rules:SetText("MS > OS")
    discord:SetText("https://discord.gg/example")
    assert(EZMasterLootDB.lootRules == "MS > OS" and EZMasterLootDB.discordLink == "https://discord.gg/example",
        "loot rules and Discord link did not save independently")
    rules:SetFocus()
    EML.Refresh()
    assert(rules:HasFocus() and rules:GetText() == "MS > OS", "refresh interrupted the rules editor")
    rulesButton.scripts.OnClick()
    assert(#messages == 0 and output[#output]:find("Join a raid", 1, true),
        "rules were sent outside a raid")
    raid = true
    rules:SetText(string.rep("x", 256))
    rulesButton.scripts.OnClick()
    assert(#messages == 0 and output[#output]:find("255 bytes", 1, true)
        and #EZMasterLootDB.lootRules == 256, "overlong rules were sent or lost")
    discord:SetText(string.rep(string.char(195, 169), 128))
    discordButton.scripts.OnClick()
    assert(#messages == 0 and output[#output]:find("255 bytes", 1, true),
        "Discord announcement did not enforce the byte limit")
    rules:SetText(string.rep("x", 255))
    rulesButton.scripts.OnClick()
    discord:SetText(" https://discord.gg/example ")
    discordButton.scripts.OnClick()
    assert(#messages == 2 and #messages[1][1] == 255 and messages[1][2] == "RAID"
        and messages[2][1] == "https://discord.gg/example" and messages[2][2] == "RAID",
        "announcements did not send exactly one message to raid chat")
    restricted = true
    discordButton.scripts.OnClick()
    assert(#messages == 2 and output[#output]:find("Chat is restricted", 1, true),
        "restricted chat did not report the failed announcement")
    restricted = false
    SendChatMessage = function() error("chat failure") end
    discordButton.scripts.OnClick()
    assert(#messages == 2 and output[#output]:find("Could not send chat message", 1, true),
        "chat send failure was not reported")
    SendChatMessage = function(message, channel) messages[#messages + 1] = {message, channel} end
    rules:SetText("line one\nline two")
    rulesButton.scripts.OnClick()
    assert(#messages == 2 and output[#output]:find("single line", 1, true),
        "multiline text was sent as a single chat message")
    SlashCmdList.EZMASTERLOOT("test")
    rules:SetText("MS > OS")
    rulesButton.scripts.OnClick()
    assert(#messages == 2 and output[#output]:find("no raid message sent", 1, true),
        "test mode sent a live loot rules announcement")
    SlashCmdList.EZMASTERLOOT("live")
    window.lootTab.scripts.OnClick()
    rulesButton.scripts.OnClick()
    assert(#messages == 2 and output[#output]:find("Open Loot Rules", 1, true),
        "a stale announcement button sent a message")
    local bar = named.EZMasterLootActiveRollBar
    window:Hide()
    bar.rulesButton.scripts.OnClick()
    bar.discordButton.scripts.OnClick()
    assert(#messages == 4 and messages[3][1] == "MS > OS" and messages[3][2] == "RAID"
        and messages[4][1] == "https://discord.gg/example" and messages[4][2] == "RAID",
        "bar shortcuts did not announce the saved fields with the window hidden")
    EZMasterLootDB.lootRules = string.rep("x", 256)
    bar.rulesButton.scripts.OnClick()
    assert(#messages == 4 and output[#output]:find("255 bytes", 1, true),
        "bar announcement bypassed validation")
    EZMasterLootDB.lootRules = "MS > OS"
    restricted = true
    bar.discordButton.scripts.OnClick()
    assert(#messages == 4 and output[#output]:find("Chat is restricted", 1, true),
        "bar announcement bypassed chat lockdown")
    restricted = false
    raid = false
    bar.rulesButton.scripts.OnClick()
    assert(#messages == 4 and output[#output]:find("Join a raid", 1, true),
        "bar announcement sent outside a raid")
    SlashCmdList.EZMASTERLOOT("test")
    bar.discordButton.scripts.OnClick()
    assert(#messages == 4 and output[#output]:find("no raid message sent", 1, true),
        "bar announcement sent a live message in test mode")
    SlashCmdList.EZMASTERLOOT("live")
    EZMasterLootDB.showActiveRollBar = false
    EML.UpdateActiveRollBar()
    bar.rulesButton.scripts.OnClick()
    assert(#messages == 4 and output[#output]:find("not visible", 1, true),
        "a hidden bar shortcut sent a message")
    EZMasterLootDB.showActiveRollBar = true
    EML.UpdateActiveRollBar()
    bar.openButton.scripts.OnClick()
    assert(window.shown, "bar shortcut did not open the main window")
    window.rulesTab.scripts.OnClick()
    assert(window.lootRulesEdit:GetText() == "MS > OS"
        and window.discordLinkEdit:GetText() == " https://discord.gg/example ",
        "switching tabs lost saved announcement text")
    window.lootTab.scripts.OnClick()
    if not wasShown then window:Hide() end
    IsInRaid, SendChatMessage, C_ChatInfo, print = oldRaid, oldChat, oldInfo, oldPrint
end

do
    local original = {party = C_PartyInfo, legacy = GetLootMethod, native = _G.IsMasterLooter,
        unit = UnitIsUnit, enum = Enum, print = print}
    local method, partyID, raidID = 2, nil, 7
    C_PartyInfo = {GetLootMethod = function() return method, partyID, raidID end}
    Enum = {LootMethod = {Masterlooter = 2}}
    GetLootMethod, _G.IsMasterLooter = nil, nil
    UnitIsUnit = function(unit, player) return unit == "raid7" and player == "player" end
    local function lootReport()
        local oldPrint, lines = print, {}
        print = function(line) lines[#lines + 1] = line end
        SlashCmdList.EZMASTERLOOT("lootdebug")
        print = oldPrint
        return table.concat(lines, "\n")
    end

    window:Hide()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown, "raid master looter's loot window did not open")
    _G.IsMasterLooter = function() return false end
    window:Hide()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    assert(window.shown, "raid roster fallback did not recognize the master looter")
    _G.IsMasterLooter = nil
    raidID, partyID = 8, 1
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    assert(not window.shown, "another raid master looter opened the addon")
    local report = lootReport()
    assert(report:find("Loot method: 2; party ID: 1; raid ID: 8", 1, true)
        and report:find("mode=live; master=false; game slots=0; detected=not scanned", 1, true),
        "loot diagnostics did not record the rejected loot event")

    raidID, partyID = 1, 0
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown, "explicit local master-looter ID was rejected by the raid-index comparison")
    raidID, partyID = nil, 0
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    assert(window.shown, "party master looter's loot window did not open")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    report = lootReport()
    assert(report:find("Last loot event: LOOT_CLOSED", 1, true)
        and report:find("mode=live; master=true; game slots=0; detected=0", 1, true),
        "loot diagnostics lost the open snapshot after the loot window closed")
    method = 3
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(not window.shown, "non-master loot method opened the addon")

    C_PartyInfo = nil
    GetLootMethod = function() return "master", nil, 7 end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown, "legacy loot method did not recognize the raid master looter")
    UnitIsUnit = nil
    local errors = {}
    print = function(message) errors[#errors + 1] = message end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(not window.shown and #errors == 1 and errors[1]:find("unit comparison API is unavailable", 1, true),
        "unavailable raid-unit comparison was not reported once")
    UnitIsUnit = original.unit
    window:Hide()
    GetLootMethod = nil
    _G.IsMasterLooter = function() return true end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    assert(window.shown, "native master-looter detection did not open the addon")

    _G.IsMasterLooter = nil
    errors = {}
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(not window.shown and #errors == 1 and errors[1]:find("loot method API is unavailable", 1, true),
        "missing master-looter APIs were not reported once")
    C_PartyInfo, GetLootMethod, _G.IsMasterLooter = original.party, original.legacy, original.native
    UnitIsUnit, Enum, print = original.unit, original.enum, original.print
end

do
    local minimap = named.EZMasterLootMinimapButton
    assert(minimap and minimap.parent == Minimap
        and minimap.clicks[1] == "LeftButtonUp" and minimap.clicks[2] == "RightButtonUp",
        "minimap button was not registered for both clicks")
    window:Hide()
    minimap.scripts.OnClick(minimap, "LeftButton")
    assert(window.shown, "left-clicking the minimap button did not show the addon")
    local emptyLoot = visibleText("No lootable items currently detected.")
    assert(emptyLoot and emptyLoot.label:find("Open a loot window.", 1, true)
        and emptyLoot.fontObject == "GameFontHighlightSmall"
        and emptyLoot.label:find("|cff9ba1ad", 1, true) and emptyLoot:GetStringWidth() <= 365,
        "empty loot state did not provide a muted next step")

    minimap.scripts.OnClick(minimap, "RightButton")
    local menu = minimap.menu
    assert(menu.shown and menu.testButton.text.label == "TEST MODE  OFF"
        and menu.liveButton.text.label == "LIVE MODE  ON", "live mode was not shown in the menu")
    local oldGetNumLootItems, scans = GetNumLootItems, 0
    GetNumLootItems = function() scans = scans + 1; return 0 end
    menu.liveButton.scripts.OnClick()
    GetNumLootItems = oldGetNumLootItems
    assert(not menu.shown and scans == 0, "selecting the active live mode reset loot or left the menu open")

    minimap.scripts.OnClick(minimap, "RightButton")
    menu.testButton.scripts.OnClick()
    assert(not menu.shown and visibleText("Thunderfury"), "test mode did not load from the menu")
    EML.StartRoll(-1, "MS")
    assert(visibleText("ACTIVE ROLL"), "test roll did not start")
    minimap.scripts.OnClick(minimap, "RightButton")
    assert(menu.testButton.text.label == "TEST MODE  ON" and menu.liveButton.text.label == "LIVE MODE  OFF",
        "test mode was not shown in the menu")
    menu.testButton.scripts.OnClick()
    assert(visibleText("ACTIVE ROLL") and rollRow("TestPlayerA"),
        "selecting the active test mode reset the roll")
    minimap.scripts.OnClick(minimap, "RightButton")
    menu.liveButton.scripts.OnClick()
    assert(not menu.shown and visibleText("Thunderfury") and visibleText("ACTIVE ROLL"),
        "changing modes discarded an unresolved roll")
    actionButton("RESET").scripts.OnClick()
    minimap.scripts.OnClick(minimap, "RightButton")
    menu.liveButton.scripts.OnClick()
    assert(not menu.shown and not visibleText("Thunderfury") and not visibleText("ACTIVE ROLL"),
        "live mode did not clear simulated loot after resetting the roll")

    minimap.scripts.OnClick(minimap, "RightButton")
    minimap.scripts.OnClick(minimap, "RightButton")
    assert(not menu.shown, "right-clicking again did not close the menu")
    minimap.scripts.OnClick(minimap, "RightButton")
    menu.mouseOver = true
    mouseDown = true
    menu.scripts.OnUpdate(menu)
    assert(menu.shown, "clicking inside the menu closed it before selecting a mode")
    mouseDown, menu.mouseOver = false, false
    menu.scripts.OnUpdate(menu)
    mouseDown = true
    menu.scripts.OnUpdate(menu)
    mouseDown = false
    assert(not menu.shown, "clicking outside the menu did not close it")
    minimap.scripts.OnClick(minimap, "RightButton")
    window:Hide()
    minimap.scripts.OnClick(minimap, "LeftButton")
    assert(window.shown and not menu.shown, "left-click did not show the addon and close the menu")
end

SlashCmdList.EZMASTERLOOT("test")
window.settingsButton.scripts.OnClick()
local settings = named.EZMasterLootSettings
assert(settings.shown, "custom settings button did not open settings")
assert(settings.title.label == "|cffffc66dEZ|rMasterLoot  SETTINGS", "settings title used the old addon name")
assertActionAppearance(named.EZMasterLootMinimapButton.menu.testButton, settings.saveButton)
settings.closeButton.scripts.OnClick()
window.settingsButton.scripts.OnClick()
eventFrame.scripts.OnEvent(eventFrame, "CVAR_UPDATE", "autoLootDefault")
assert(settings.shown and not settings.autoLootButton and not visibleText("Auto Loot")
    and not eventFrame.events.CVAR_UPDATE and autoLootProbe.reads == 0
    and autoLootProbe.writes == 0 and autoLootProbe.value == "1",
    "addon still exposes or changes WoW Auto Loot")
GetCVar, SetCVar, C_CVar = autoLootProbe.oldGet, autoLootProbe.oldSet, autoLootProbe.oldNamespace
do
    local bar, oldClock = named.EZMasterLootActiveRollBar, clock
    local oldName, oldClass, oldRaid, oldCount, oldColors = UnitName, UnitClass, IsInRaid, GetNumSubgroupMembers, RAID_CLASS_COLORS
    UnitName = function(unit) if unit == "player" then return "TestPlayerA" end end
    UnitClass = function(unit) if unit == "player" then return "Mage", "MAGE" end end
    IsInRaid = function() return false end
    GetNumSubgroupMembers = function() return 0 end
    RAID_CLASS_COLORS = {MAGE = {r = 0.2, g = 0.7, b = 1}}
    assert(bar and bar.shown and bar.title.label == "EZMasterLoot"
        and not bar.row.shown and bar.clamped and bar.parent == UIParent,
        "enabled active-roll bar did not show its movable empty header")
    assert(bar.width <= 260 and bar.height <= 25
        and bar.header.background.color[4] > 0 and bar.header.background.color[4] < 1
        and bar.row.background.color[4] > 0 and bar.row.background.color[4] < 1
        and bar.rulesButton.width == 20 and bar.discordButton.width == 20 and bar.openButton.width == 20
        and bar.rulesButton.icon.texture:find("megaphone.tga", 1, true)
        and bar.discordButton.icon.texture:find("discord.tga", 1, true),
        "active-roll bar is not slim and translucent")
    bar.header.scripts.OnDragStart()
    assert(bar.moving, "active-roll header did not start moving")
    bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 234, 765)
    bar.header.scripts.OnDragStop()
    assert(not bar.moving and EZMasterLootDB.activeRollBarPosition.x == 234
        and EZMasterLootDB.activeRollBarPosition.y == 765,
        "active-roll bar did not save its dragged position")
    assert(bar.resizeGrip.parent == bar.header and bar.openButton.point[4] <= -22,
        "Minibar resize grip overlaps the header shortcuts")
    bar.resizeGrip.scripts.OnMouseDown(bar.resizeGrip, "RightButton")
    assert(not bar.resizeGrip.scripts.OnUpdate, "right-click started resizing the Minibar")
    mouseDown = true
    bar.resizeGrip.scripts.OnMouseDown(bar.resizeGrip, "LeftButton")
    bar.resizeGrip.scripts.OnUpdate()
    assert(bar:GetScale() == 1, "resize click changed the Minibar scale")
    cursorX, cursorY = 100, 50
    bar.resizeGrip.scripts.OnUpdate()
    assert(math.abs(bar:GetScale() - 1.25) < 0.00001
        and math.abs(bar:GetLeft() * bar:GetScale() - 234) < 0.00001
        and math.abs(bar:GetTop() * bar:GetScale() - 765) < 0.00001
        and window:GetScale() == 1 and settings:GetScale() == 1,
        "Minibar resizing moved its anchor or changed the main window")
    cursorX, cursorY = 10000, -10000
    bar.resizeGrip.scripts.OnUpdate()
    assert(bar:GetScale() == 1.5, "Minibar exceeded its maximum scale")
    cursorX, cursorY = -10000, 10000
    bar.resizeGrip.scripts.OnUpdate()
    assert(bar:GetScale() == 0.65, "Minibar exceeded its minimum scale")
    cursorX, cursorY = 150, 100
    bar.resizeGrip.scripts.OnUpdate()
    mouseDown = false
    bar.resizeGrip.scripts.OnUpdate()
    assert(not bar.resizeGrip.scripts.OnUpdate and EZMasterLootDB.activeRollBarScale == 1.25,
        "Minibar scale was not saved when resizing ended")
    bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 1280, 600)
    cursorX, cursorY, mouseDown = 100, 100, true
    bar.resizeGrip.scripts.OnMouseDown(bar.resizeGrip, "LeftButton")
    cursorX = 300
    bar.resizeGrip.scripts.OnUpdate()
    assert(math.abs(bar:GetScale() - 1.28) < 0.00001,
        "Minibar resizing extended beyond the right edge of the screen")
    cursorX = 100
    bar.resizeGrip.scripts.OnUpdate()
    bar.scripts.OnHide(bar)
    assert(not bar.resizeGrip.scripts.OnUpdate and EZMasterLootDB.activeRollBarScale == 1.25,
        "hiding the Minibar did not stop and save resizing")
    mouseDown = false
    cursorX, cursorY = 100, 100
    bar.header.scripts.OnDragStart()
    bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 234, 765)
    bar.header.scripts.OnDragStop()
    settings.activeRollBarButton.scripts.OnClick()
    assert(not bar.shown and not EZMasterLootDB.showActiveRollBar,
        "active-roll bar could not be disabled")
    EML.StartRoll(-1, "MS")
    assert(not bar.shown, "starting a roll reopened the disabled bar")
    settings.activeRollBarButton.scripts.OnClick()
    assert(bar.shown and bar.row.shown and bar.row.item.label:find("Thunderfury", 1, true)
        and bar.row.item.label:find("[TEST]", 1, true) and bar.row.item.label:find("MS", 1, true)
        and bar.row.timer.label == "10s" and bar.row.leader.label:find("TestPlayerA", 1, true)
        and bar.row.leader.label:find("|cff33b3ffTestPlayerA|r", 1, true)
        and bar.height <= 65,
        "re-enabling the bar did not display the running test roll")
    window:Hide()
    clock = oldClock + 1
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(not window.shown and bar.shown and bar.row.timer.label == "9s",
        "active-roll timer stopped while the main window was hidden")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestTie rolls 96 (1-100)")
    assert(bar.row.leader.label:find("Tied lead (2)", 1, true), "active-roll bar did not report a tied leader")
    clock = oldClock + EZMasterLootDB.rollSeconds
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(bar.shown and not bar.row.shown and not window.shown and bar.resultRows[1].shown
        and bar.resultRows[1].winner.label:find("Tie:", 1, true)
        and bar.resultRows[1].winner.label:find("|cff33b3ffTestPlayerA|r", 1, true)
        and bar.resultRows[1].winner.label:find("TestTie", 1, true),
        "completed tied roll did not show the announced winners")
    settings.activeRollBarButton.scripts.OnClick()
    assert(not bar.shown, "disabling the bar did not hide a completed result")
    settings.activeRollBarButton.scripts.OnClick()
    assert(bar.shown and bar.resultRows[1].shown, "re-enabling the bar lost an unexpired result")
    EZMasterLootDB.rollSeconds = 1
    EML.StartRoll(-2, "OS")
    assert(bar.row.shown and bar.resultRows[1].shown and bar.height == 106,
        "a new roll hid the previous result")
    clock = clock + 1
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(not bar.row.shown and bar.resultRows[1].shown and bar.resultRows[2].shown
        and bar.resultRows[2].winner.label:find("Winner:", 1, true)
        and bar.resultRows[2].winner.label:find("|cff33b3ffTestPlayerA|r", 1, true),
        "overlapping results or the winner were not displayed")
    clock = oldClock + 15
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(bar.resultRows[1].shown and not bar.resultRows[2].shown and not window.shown
        and bar.resultRows[1].winner.label:find("Winner:", 1, true),
        "the first result did not expire independently with the window hidden")
    clock = oldClock + 16
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(not bar.resultRows[1].shown and bar.height == 24,
        "the last result did not expire while idle")
    SlashCmdList.EZMASTERLOOT("clear")
    SlashCmdList.EZMASTERLOOT("clear")
    window:Show()
    EML.StartRoll(-1, "MS")
    local interrupted = countdownBar().rollSession
    interrupted.awarded = {testplayera = true}
    interrupted.trackingInterrupted = true
    EML.Refresh()
    assert(bar.row.leader.label:find("Tracking interrupted", 1, true),
        "interrupted tracking was not flagged on the bar")
    clock = clock + 1
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(bar.resultRows[1].winner.label:find("Verify:", 1, true)
        and bar.resultRows[1].winner.label:find("TestPlayerA", 1, true),
        "interrupted result did not flag the announced winner, including already-awarded winners")
    SlashCmdList.EZMASTERLOOT("clear")
    EML.StartRoll(-2, "OS")
    for _, name in ipairs({"TestPlayerA", "TestPlayerB", "TestPlayerC", "TestPlayerD"}) do
        rollRow(name).deleteButton.scripts.OnClick()
    end
    clock = clock + 1
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(bar.resultRows[2].shown and bar.resultRows[2].winner.label:find("No rolls received", 1, true),
        "empty completed roll did not report that no rolls were received")
    SlashCmdList.EZMASTERLOOT("clear")
    window:Hide()
    clock = clock + 5
    eventFrame.scripts.OnUpdate(eventFrame)
    EZMasterLootDB.rollSeconds = 10
    SlashCmdList.EZMASTERLOOT("live")
    SlashCmdList.EZMASTERLOOT("test")
    clock = oldClock
    UnitName, UnitClass, IsInRaid, GetNumSubgroupMembers, RAID_CLASS_COLORS =
        oldName, oldClass, oldRaid, oldCount, oldColors
end
do
    local old = {party = C_PartyInfo, legacy = GetLootMethod, setter = SetLootMethod, enum = Enum,
        group = IsInGroup, raid = IsInRaid, leader = UnitIsGroupLeader, exists = UnitExists,
        nameUtil = NameUtil, name = UnitName, fullName = GetUnitName, guid = UnitGUID,
        groupCount = GetNumGroupMembers, subgroupCount = GetNumSubgroupMembers,
        combat = InCombatLockdown, menu = MenuUtil, print = print}
    local output, menu, calls = {}, nil, {}
    local inGroup, leader, combat, method, partyID, raidID = true, true, false, 1, nil, nil
    local members = {player = "Leader Name", party1 = "Alice Mage", party2 = "Bob Warrior"}
    local ids = {player = "one", party1 = "two", party2 = "three"}
    print = function(message) output[#output + 1] = message end
    IsInGroup = function() return inGroup end
    IsInRaid = function() return false end
    UnitIsGroupLeader = function() return leader end
    UnitExists = function(unit) return members[unit] ~= nil end
    UnitGUID = function(unit) return ids[unit] end
    NameUtil = {GetUnmodifiedUnitFullName = function(unit) return members[unit] end}
    GetNumSubgroupMembers = function() return 2 end
    InCombatLockdown = function() return combat end
    Enum = {LootMethod = {Masterlooter = 2}}
    C_PartyInfo = {
        GetLootMethod = function() return method, partyID, raidID end,
        SetLootMethod = function(value, name) calls[#calls + 1] = {value, name}; return true end,
    }
    MenuUtil = {CreateContextMenu = function(_, build)
        menu = {entries = {}}
        function menu:SetScrollMode(height) self.scrollHeight = height end
        function menu:CreateButton(label, callback) self.entries[#self.entries + 1] = {label, callback} end
        build(nil, menu)
    end}
    settings.masterLooterButton.scripts.OnClick()
    assert(not menu and output[#output]:find("Disable test mode", 1, true),
        "master looter settings changed the group in test mode")
    SlashCmdList.EZMASTERLOOT("live")
    settings.updateMasterLooter()
    assert(settings.masterLooterButton.text.label == "Master loot off",
        "master looter selector did not show the current loot method")
    settings.masterLooterButton.scripts.OnClick()
    assert(menu and menu.scrollHeight == 240 and #menu.entries == 3
        and menu.entries[1][1] == "Alice Mage" and menu.entries[2][1] == "Bob Warrior",
        "master looter selector did not list party members")
    menu.entries[1][2]()
    assert(#calls == 1 and calls[1][1] == 2 and calls[1][2] == "Alice Mage"
        and output[#output]:find("Verify the group loot setting", 1, true),
        "selecting a party member did not request master loot using the full name")
    method, partyID = 2, 1
    eventFrame.scripts.OnEvent(eventFrame, "PARTY_LOOT_METHOD_CHANGED")
    assert(settings.masterLooterButton.text.label == "Alice Mage",
        "loot method changes did not refresh the displayed master looter")
    members.party1 = "New Player"
    menu.entries[1][2]()
    assert(#calls == 1 and output[#output]:find("roster changed", 1, true),
        "a stale roster entry changed the master looter")
    members.party1 = "Alice Mage"
    ids.party1 = "different"
    menu.entries[1][2]()
    assert(#calls == 1 and output[#output]:find("roster changed", 1, true),
        "a replaced group member was accepted")
    ids.party1 = "two"
    eventFrame.scripts.OnEvent(eventFrame, "GROUP_ROSTER_UPDATE")
    menu.entries[1][2]()
    assert(#calls == 1 and output[#output]:find("roster changed", 1, true),
        "a menu survived a group roster update")
    settings.masterLooterButton.scripts.OnClick()
    members.party2 = "Alice Mage"
    settings.masterLooterButton.scripts.OnClick()
    menu.entries[1][2]()
    assert(#calls == 1 and output[#output]:find("ambiguous", 1, true),
        "an ambiguous roster name was accepted")
    members.party2 = "Bob Warrior"
    settings.masterLooterButton.scripts.OnClick()
    leader = false
    menu.entries[1][2]()
    settings.masterLooterButton.scripts.OnClick()
    assert(#calls == 1 and output[#output]:find("Only the group leader", 1, true),
        "non-leaders could change the master looter")
    leader, combat = true, true
    settings.masterLooterButton.scripts.OnClick()
    assert(#calls == 1 and output[#output]:find("outside combat", 1, true),
        "master loot changes were allowed in combat")
    combat, inGroup = false, false
    settings.masterLooterButton.scripts.OnClick()
    assert(#calls == 1 and output[#output]:find("Join a group", 1, true),
        "master loot could be changed without a group")
    inGroup = true
    C_PartyInfo.SetLootMethod = function() return false end
    menu.entries[1][2]()
    assert(output[#output]:find("rejected", 1, true), "a rejected loot change was reported as successful")
    C_PartyInfo.SetLootMethod = function() return nil end
    menu.entries[1][2]()
    assert(output[#output]:find("did not confirm", 1, true), "an unconfirmed loot change was reported as successful")
    C_PartyInfo.SetLootMethod = function() error("blocked") end
    menu.entries[1][2]()
    assert(output[#output]:find("Could not change", 1, true), "loot API errors were not reported")
    C_PartyInfo.SetLootMethod = nil
    SetLootMethod = function(value, name) calls[#calls + 1] = {value, name} end
    menu.entries[2][2]()
    assert(calls[2][1] == "master" and calls[2][2] == "Bob Warrior",
        "legacy master loot API did not receive the selected name")
    SetLootMethod = nil
    menu.entries[1][2]()
    assert(output[#output]:find("unavailable", 1, true), "missing loot API was not reported")
    IsInRaid = function() return true end
    GetNumGroupMembers = function() return 2 end
    members.raid1, members.raid2 = "Leader Name", "Alice Mage"
    ids.raid1, ids.raid2 = "one", "two"
    method, partyID, raidID = 2, nil, 2
    eventFrame.scripts.OnEvent(eventFrame, "GROUP_ROSTER_UPDATE")
    assert(settings.masterLooterButton.text.label == "Alice Mage",
        "raid master looter did not refresh on roster changes")
    partyID, raidID = 0, nil
    eventFrame.scripts.OnEvent(eventFrame, "PARTY_LOOT_METHOD_CHANGED")
    assert(settings.masterLooterButton.text.label == "Leader Name",
        "the player's master looter status was not shown in a raid")
    settings.masterLooterButton.scripts.OnClick()
    assert(#menu.entries == 2 and menu.entries[1][1] == "Alice Mage",
        "master looter selector did not list raid members")
    SlashCmdList.EZMASTERLOOT("test")
    C_PartyInfo, GetLootMethod, SetLootMethod, Enum = old.party, old.legacy, old.setter, old.enum
    IsInGroup, IsInRaid, UnitIsGroupLeader, UnitExists = old.group, old.raid, old.leader, old.exists
    NameUtil, UnitName, GetUnitName, UnitGUID = old.nameUtil, old.name, old.fullName, old.guid
    GetNumGroupMembers, GetNumSubgroupMembers = old.groupCount, old.subgroupCount
    InCombatLockdown, MenuUtil, print = old.combat, old.menu, old.print
    settings.updateMasterLooter()
end
do
    local function settingsText(label)
        for _, frame in ipairs(frames) do
            if frame.parent == settings and frame.kind == "FontString" and frame.label == label then return frame end
        end
        error("settings text missing: " .. label)
    end
    local sections = {
        {label = "LOOT DISTRIBUTION", controls = {settings.bankEdit, settings.deEdit, settings.confirmAwardsButton}},
        {label = "ROLLS & STANDINGS", controls = {settings.durationEdit, settings.plusEnabledButton}},
        {label = "WOW LOOT SETTINGS", controls = {settings.masterLooterButton, settings.thresholdButtons[1]}},
        {label = "DISPLAY & HISTORY", controls = {
            settings.showOnLootButton, settings.showOnMenuRollButton,
            settings.keepOpenButton, settings.activeRollBarButton, settings.recentLimitEdit}},
    }
    for i, section in ipairs(sections) do
        local top = settingsText(section.label).point[3]
        local bottom = sections[i + 1] and settingsText(sections[i + 1].label).point[3] or -536
        local previousBottom = top - 14
        for _, control in ipairs(section.controls) do
            assert(control.point[3] < previousBottom and control.point[3] - control.height > bottom,
                section.label .. " controls overlap or are outside their section")
            previousBottom = control.point[3] - control.height
        end
    end
    local rows = {
        {"Bank character", settings.bankEdit},
        {"Disenchanter", settings.deEdit},
        {"Confirm awards (GIVE, BANK, DE)", settings.confirmAwardsButton},
        {"Roll timer (seconds)", settings.durationEdit},
        {"Enable MS>OS+1", settings.plusEnabledButton},
        {"Master looter", settings.masterLooterButton},
        {"Automatically open when looting", settings.showOnLootButton},
        {"Automatically open when rolling", settings.showOnMenuRollButton},
        {"Automatically Close", settings.keepOpenButton},
        {"Minibar", settings.activeRollBarButton},
        {"Recent loot listings", settings.recentLimitEdit},
    }
    for _, row in ipairs(rows) do
        local label, control = settingsText(row[1]), row[2]
        assert(label.point[3] == control.point[3] - 6
            and label.point[2] + label:GetStringWidth() + 8 < control.point[2]
            and control.point[2] + control.width == settings.width - 18,
            row[1] .. " is not aligned or overlaps its control")
    end
    local groupLabel = settingsText("Loot threshold")
    assert(groupLabel.point[3] > settings.thresholdButtons[1].point[3],
        "group loot threshold label is not above its controls")
    for _, label in ipairs({"Toggles and group loot settings apply immediately.",
        "Names: focus loss. Numbers: Enter or Save."}) do
        local help = settingsText(label)
        assert(help.point[2] + help:GetStringWidth() + 8
            < settings.width + settings.saveButton.point[2] - settings.saveButton.width,
            "settings save guidance overlaps the save button")
    end
end
do
    assert(EZMasterLootDB.confirmAwards == true and settings.confirmAwardsButton.text.label == "ON",
        "award confirmations are not enabled by default")
    assert(not settings.motionButton and not visibleText("Subtle winner animation"),
        "winner animation still has a settings control")
    assert(EZMasterLootDB.showOnLoot == true and settings.showOnLootButton.text.label == "ON",
        "automatic loot opening is not enabled by default")
    assert(EZMasterLootDB.showOnMenuRoll == true and settings.showOnMenuRollButton.text.label == "ON",
        "opening on default-menu rolls is not enabled by default")
    assert(EZMasterLootDB.keepOpenAfterLoot == false and settings.keepOpenButton.text.label == "ON",
        "automatic closing did not default to on")
    assert(EZMasterLootDB.showActiveRollBar and settings.activeRollBarButton.text.label == "ON",
        "active-roll bar did not default to on")
    assert(EZMasterLootDB.plusEnabled == true and settings.plusEnabledButton.text.label == "ON",
        "MS>OS+1 is not enabled by default")
    assert(EZMasterLootDB.recentLootLimit == 3 and settings.recentLimitEdit:GetText() == "3",
        "recent loot limit did not default to three")
    settings.plusEnabledButton.scripts.OnClick()
    assert(not EZMasterLootDB.plusEnabled and settings.plusEnabledButton.text.label == "OFF",
        "MS>OS+1 could not be disabled")
    window.plusTab.scripts.OnClick()
    assert(not visibleText("MS>OS+1 DISABLED")
        and visibleText("Enable MS>OS+1 in Settings to use saved records.") and not statusRow("TestPlayerA"),
        "disabled +1 tab exposed player controls")
    window.lootTab.scripts.OnClick()
    EML.StartRoll(-1, "MS")
    assert(rollRow("TestPlayerA") and not rollRow("TestPlayerA").plus.shown,
        "disabled test roll did not hide +1")
    settings.plusEnabledButton.scripts.OnClick()
    assert(not EZMasterLootDB.plusEnabled and settings.plusEnabledButton.text.label == "OFF",
        "+1 setting changed during an active test roll")
    SlashCmdList.EZMASTERLOOT("clear")
    settings.plusEnabledButton.scripts.OnClick()
    window.plusTab.scripts.OnClick()
    assert(EZMasterLootDB.plusEnabled and settings.plusEnabledButton.text.label == "ON"
        and visibleText("No players recorded yet. Rolls and MS awards add players.")
        and visibleText("No players recorded yet."):GetStringWidth() <= 365,
        "disabled test rolls created +1 records or the standings empty state was missing")
    window.lootTab.scripts.OnClick()
    settings.confirmAwardsButton.scripts.OnClick()
    assert(EZMasterLootDB.confirmAwards == false and settings.confirmAwardsButton.text.label == "OFF",
        "award confirmations could not be disabled")
    assert(not settings.template and settings.shellBackground.shown and #settings.borders == 4
        and settings.header.color[1] == window.header.color[1],
        "settings shell does not match the main window")
    assert(not settings.bankEdit.template and not settings.deEdit.template
        and settings.bankEdit.mouseEnabled and settings.deEdit.mouseEnabled
        and settings.bankEdit.width == settings.deEdit.width,
        "settings character fields are not themed consistently")
    settings.bankEdit.scripts.OnEditFocusGained(settings.bankEdit)
    assert(settings.bankEdit.border.color[1] == 0.72, "focused settings field is not highlighted")
    settings.bankEdit:SetText("BankAlt")
    settings.bankEdit.scripts.OnEditFocusLost(settings.bankEdit)
    settings.deEdit:SetText("DisenchanterAlt")
    settings.deEdit.scripts.OnEnterPressed(settings.deEdit)
    assert(EZMasterLootDB.bankCharacter == "BankAlt" and EZMasterLootDB.disenchanterCharacter == "DisenchanterAlt",
        "settings character fields did not save on focus loss or Enter")
    settings.saveButton.scripts.OnClick()
    assert(not settings.shown, "settings save did not close the window")
    window.settingsButton.scripts.OnClick()
    assert(settings.bankEdit:GetText() == "BankAlt" and settings.deEdit:GetText() == "DisenchanterAlt",
        "settings character fields did not restore saved values")
    do
        local previousPrint, errors = print, {}
        print = function(message) errors[#errors + 1] = message end
        for _, invalid in ipairs({"", "0", "-1", "1.5", "2147483648"}) do
            settings.durationEdit:SetText(invalid)
            settings.saveButton.scripts.OnClick()
            assert(settings.shown and EZMasterLootDB.rollSeconds == 10
                and errors[#errors]:find("whole number", 1, true), "invalid timer was accepted or not reported")
        end
        print = previousPrint
        settings.durationEdit:SetText("30")
        settings.durationEdit.scripts.OnEnterPressed(settings.durationEdit)
        assert(EZMasterLootDB.rollSeconds == 30, "timer was not saved on Enter")
    end
    settings.closeButton.scripts.OnClick()
    assert(not settings.shown, "settings close button did not close the window")
    window.settingsButton.scripts.OnClick()
    assert(settings.durationEdit:GetText() == "30", "timer duration did not persist when reopening settings")
    settings.durationEdit:SetText("10")
    settings.durationEdit.scripts.OnEnterPressed(settings.durationEdit)
    EZMasterLootDB.bankCharacter, EZMasterLootDB.disenchanterCharacter = "", ""
    settings.bankEdit:SetText("")
    settings.deEdit:SetText("")

    local names = {"Poor", "Common", "Uncommon", "Rare", "Epic"}
    local colors = {{0.62, 0.62, 0.62}, {1, 1, 1}, {0.12, 1, 0}, {0.25, 0.58, 1}, {0.76, 0.40, 0.96}}
    local oldThreshold, oldPrint, selected = SetLootThreshold, print
    local messages = {}
    SetLootThreshold = function(value) selected = value end
    print = function(message) messages[#messages + 1] = message end
    for i, button in ipairs(settings.thresholdButtons) do
        assert(not button.template and button.text.label == names[i] and button.background.color[4] == 1,
            "threshold button is missing its themed label or background")
        assertActionAppearance(button, settings.saveButton)
        for channel = 1, 3 do
            assert(button.text.textColor[channel] == colors[i][channel],
                "threshold button label does not match its item quality")
        end
        if i > 1 then
            local previous = settings.thresholdButtons[i - 1]
            assert(previous.point[2] + previous.width < button.point[2], "threshold buttons overlap")
        end
        button.scripts.OnClick()
        assert(selected == i - 1, "threshold button selected the wrong quality")
    end
    SetLootThreshold = function() error("blocked") end
    settings.thresholdButtons[1].scripts.OnClick()
    assert(messages[#messages]:find("EZMasterLoot:", 1, true)
        and messages[#messages]:find("Could not set threshold", 1, true),
        "threshold API failure was hidden or used the old addon name")
    SetLootThreshold = nil
    settings.thresholdButtons[1].scripts.OnClick()
    assert(messages[#messages]:find("API not available", 1, true), "missing threshold API was hidden")
    SetLootThreshold, print = oldThreshold, oldPrint
end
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
SlashCmdList.EZMASTERLOOT("test")
assert(visibleText("TEST MODE"), "test-mode warning missing")
assert(visibleText("Thunderfury"), "sample loot missing")
assert(not visibleButton("Track") and not visibleButton("Actions"), "obsolete item buttons remain")
local firstItem = lootRow("Thunderfury")
local secondItem = lootRow("Brutality Blade")
assert(firstItem.icon.width == 38 and firstItem.iconBorder.color[1] > firstItem.iconBorder.color[2]
    and firstItem.qualityEdge.color[3] > firstItem.qualityEdge.color[2]
    and secondItem.qualityEdge.color[3] > secondItem.qualityEdge.color[2],
    "item cards do not show larger icons and quality-colored accents")
assert(firstItem.text.fontObject == "GameFontHighlight", "loot item text is not visually prominent")
assert(firstItem.iconBorder.layer == "BORDER" and firstItem.icon.layer == "ARTWORK",
    "item quality border is not behind the icon")
local labels = {"MS", "OS", "BANK", "DE"}
local items = {firstItem, secondItem, lootRow("Fiery Core")}
assert(#itemButtons(firstItem) == 0 and #itemButtons(secondItem) == 0
    and #itemButtons(items[3]) == 0 and firstItem.point[3] - secondItem.point[3] == 52,
    "unselected loot items showed action buttons or reserved space for them")
for _, item in ipairs(items) do
    item.scripts.OnClick(item, "LeftButton")
    local buttons = itemButtons(item)
    assert(#buttons == #labels, "selected item is missing action buttons")
    for _, other in ipairs(items) do
        if other ~= item then
            assert(#itemButtons(other) == 0, "an unselected item showed action buttons")
        end
    end
    local spacing = buttons[2].point[4] - buttons[1].point[4]
    for i, button in ipairs(buttons) do
        assert(button.text.label == labels[i], "incorrect action label")
        assert(button.width == buttons[1].width and button.height == 24
            and spacing - button.width == 3, "action buttons are not consistently sized and spaced")
        assert(button.point[4] == (i - 1) * spacing, "action buttons are not evenly spaced")
        assertActionAppearance(button, settings.saveButton)
    end
    assert(buttons[#buttons].point[4] + buttons[#buttons].width == item.width,
        "action row does not fit the item width")
end
firstItem.scripts.OnClick(firstItem, "LeftButton")
local firstActions = itemButtons(firstItem)
assert(firstItem.point[3] - secondItem.point[3] == 82,
    "selected item action row did not reserve the correct space")
firstActions[3].scripts.OnEnter(firstActions[3])
assert(GameTooltip.label:find("Award", 1, true) and GameTooltip.label:find("Unavailable", 1, true)
    and firstActions[3].alpha < 1, "unconfigured bank action does not explain why it is unavailable")
firstActions[3].scripts.OnLeave()
assert(#firstItem.clicks == 1 and firstItem.clicks[1] == "LeftButtonUp",
    "loot row still registers right-clicks")
firstItem.scripts.OnClick(firstItem, "LeftButton")
assert(firstItem.selection.shown and not firstItem.trackingLabel.shown,
    "left click did not select the item without a status label")
secondItem.scripts.OnClick(secondItem, "LeftButton")
assert(secondItem.selection.shown and not firstItem.selection.shown
    and #itemButtons(firstItem) == 0 and #itemButtons(secondItem) == 4
    and firstItem.point[3] - secondItem.point[3] == 52,
    "selecting another item did not update the highlight")
firstItem.scripts.OnClick(firstItem, "LeftButton")
secondItem.scripts.OnClick(secondItem, "LeftButton")
assert(secondItem.selection.shown and not firstItem.selection.shown,
    "item row did not select its own item")
firstItem.scripts.OnClick(firstItem, "RightButton")
assert(not named.EZMasterLootContextMenu and secondItem.selection.shown and not firstItem.selection.shown,
    "right click opened a menu or changed the selected item")
firstItem.scripts.OnClick(firstItem, "LeftButton")
itemButtons(firstItem)[1].scripts.OnClick()
assert(visibleText("ACTIVE ROLL")
    and firstItem.point[3] - visibleText("ACTIVE ROLL").point[3] == 90,
    "active roll panel is missing or overlaps the selected action bar")
assert(visibleText("LEADER: TestPlayerA (96)") and countdownBar() and countdownBar().width == 353,
    "roll summary did not show the leader and full countdown")
assert(firstItem.selection.shown and not firstItem.trackingLabel.shown,
    "starting a roll did not select the item without a status label")
assert(#itemButtons(firstItem) == 4 and #itemButtons(secondItem) == 0,
    "tracking state showed action buttons for an unselected item")
assert(rollRow("TestPlayerA"), "ranked roll missing")
assert(rollRow("TestPlayerA").background.color[1] > rollRow("TestPlayerB").background.color[1],
    "leader is not highlighted")
assert(not rollRow("TestPlayerA").marker and not rollRow("TestPlayerB").marker
    and not rollRow("TestPlayerA").plusBadge and rollRow("TestPlayerA").plus.label == "+0",
    "roll rows have an unwanted leader marker or +1 backdrop")
do
    local oldName, oldClass, oldRaid, oldCount, oldColors = UnitName, UnitClass, IsInRaid, GetNumSubgroupMembers, RAID_CLASS_COLORS
    UnitName = function(unit) if unit == "player" then return "TestPlayerA" elseif unit == "party1" then return "TestPlayerB" end end
    UnitClass = function(unit) if unit == "player" then return "Mage", "MAGE" elseif unit == "party1" then return "Priest", "PRIEST" end end
    IsInRaid = function() return false end
    GetNumSubgroupMembers = function() return 1 end
    RAID_CLASS_COLORS = {MAGE = {r = 0.2, g = 0.7, b = 1}, PRIEST = {r = 1, g = 1, b = 1}}
    EML.Refresh()
    assert(rollRow("TestPlayerA").text.label == "1. |cff33b3ffTestPlayerA|r"
        and rollRow("TestPlayerB").text.label == "2. |cffffffffTestPlayerB|r"
        and rollRow("TestPlayerA").text.textColor[1] == 1
        and rollRow("TestPlayerA").text.textColor[2] == 0.82,
        "roll entries did not color only the player name")
    assert(visibleText("LEADER: |cff33b3ffTestPlayerA|r (96)"), "roll summary did not color the leader's name")
    window.plusTab.scripts.OnClick()
    assert(statusRow("TestPlayerA").text.textColor[1] == 0.2,
        "+1 status did not use the roster class color")
    window.lootTab.scripts.OnClick()
    settings.bankEdit:SetText("TestPlayerA")
    settings.deEdit:SetText("TestPlayerB")
    assert(settings.bankEdit.textColor[1] == 0.2 and settings.deEdit.textColor[2] == 1,
        "configured character fields did not use class colors")
    EZMasterLootDB.confirmAwards = true
    rollButton(rollRow("TestPlayerA"), "GIVE").scripts.OnClick()
    assert(window.awardConfirmation.recipient.label:find("|cff33b3ffTestPlayerA|r", 1, true),
        "award confirmation did not color the recipient")
    window.awardConfirmation.cancel.scripts.OnClick()
    EZMasterLootDB.confirmAwards = false
    UnitName = function() return "TestPlayerA" end
    EML.Refresh()
    assert(rollRow("TestPlayerA").text.label == "1. TestPlayerA",
        "ambiguous roster names received a class color")
    UnitName = function() return nil end
    GetNumSubgroupMembers = function() return 0 end
    EML.Refresh()
    assert(rollRow("TestPlayerA").text.label == "1. |cff33b3ffTestPlayerA|r",
        "known class was not retained when the player left the roster")
    settings.bankEdit:SetText("")
    settings.deEdit:SetText("")
    UnitName, UnitClass, IsInRaid, GetNumSubgroupMembers, RAID_CLASS_COLORS = oldName, oldClass, oldRaid, oldCount, oldColors
    EML.Refresh()
    assert(rollRow("TestPlayerA").text.label == "1. TestPlayerA",
        "missing roster classes did not restore the default color")
end

do
    local oldName, oldFullName, oldClass = UnitName, GetUnitName, UnitClass
    local oldRaid, oldCount, oldBuild, oldColors = IsInRaid, GetNumSubgroupMembers, GetBuildInfo, RAID_CLASS_COLORS
    UnitName = function(unit) if unit == "player" then return "Scout", "Stone" end end
    GetUnitName = function(unit) if unit == "player" then return "Scout Stone" end end
    UnitClass = function() return "Mage", "MAGE" end
    IsInRaid = function() return false end
    GetNumSubgroupMembers = function() return 0 end
    GetBuildInfo = function() return "1.6", "", "", 16001 end
    RAID_CLASS_COLORS = {MAGE = {r = 0.2, g = 0.7, b = 1}}
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Scout Stone rolls 20 (1-100)")
    assert(rollRow("Scout Stone") and rollRow("Scout Stone").text.label:find("|cff33b3ffScout Stone|r", 1, true),
        "a Forever roll entry did not match the roster's full character name")
    window.plusTab.scripts.OnClick()
    assert(statusRow("Scout Stone") and statusRow("Scout Stone").text.textColor[1] == 0.2,
        "a Forever +1 entry did not match the roster's full character name")
    window.lootTab.scripts.OnClick()
    rollRow("Scout Stone").deleteButton.scripts.OnClick()
    UnitName, GetUnitName, UnitClass = oldName, oldFullName, oldClass
    IsInRaid, GetNumSubgroupMembers, GetBuildInfo, RAID_CLASS_COLORS = oldRaid, oldCount, oldBuild, oldColors
    EML.Refresh()
end

secondItem.scripts.OnClick(secondItem, "LeftButton")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerZ rolls 70 (1-100)")
assert(rollRow("TestPlayerZ") and rollRow("TestPlayerA")
    and firstItem.point[3] - visibleText("ACTIVE ROLL").point[3] == 60
    and #itemButtons(firstItem) == 0 and #itemButtons(secondItem) == 4,
    "switching selection interrupted the active roll or showed the wrong buttons")
rollRow("TestPlayerZ").deleteButton.scripts.OnClick()
firstItem.scripts.OnClick(firstItem, "LeftButton")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerE rolls 101 (1-100)")
assert(not rollRow("TestPlayerE"), "out-of-range roll was recorded")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerE rolls 96 (1-100)")
assert(rollRow("TestPlayerE").score.label == "96", "selected item did not receive a new player's roll")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "testplayere-Example rolls 40 (1-100)")
assert(rollRow("TestPlayerE").score.label == "96", "repeat roll replaced the first roll")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerC rolls 70 (1-100)")
assert(rollRow("TestPlayerC").score.label == "71", "sample player's first roll was replaced")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerB rolls 96 (1-100)")
assert(rollRow("TestPlayerB").score.label == "84", "repeat roll replaced the sample player's first roll")
assert(rollRow("TestPlayerA").background.color[1] == rollRow("TestPlayerE").background.color[1],
    "tied leaders should both be highlighted")
assert(visibleText("TIED LEAD (2)"), "an active tie was not identified")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerB rolls 95 (1-100)")
local removed = rollRow("TestPlayerD")
assert(removed.mouseEnabled == false and not removed.scripts.OnClick,
    "roll row still responds to clicks")
removed.deleteButton.scripts.OnClick()
assert(not rollRow("TestPlayerD") and #EZMasterLootDB.history == 0, "remove action awarded loot")
local removedDirectly = rollRow("TestPlayerC")
local removeButton = removedDirectly.deleteButton
local giveButton = rollButton(removedDirectly, "GIVE")
assert(#itemButtons(removedDirectly) == 1 and removeButton and giveButton, "roll action buttons are missing")
assert(removeButton.icon.texture == "Interface\\AddOns\\EZMasterLoot\\media\\trash.tga"
    and removeButton.width == 20 and removeButton.icon.width == 14
    and removeButton.point[1] == "RIGHT" and removeButton.point[3] == "RIGHT"
    and giveButton.point[4] <= removeButton.point[4] - removeButton.width,
    "trash button is not positioned to the right of GIVE")
assert(removedDirectly.text.point[2] + removedDirectly.text.width <= removedDirectly.score.point[2],
    "player name overlaps the roll score")
assert(giveButton.point[1] == "RIGHT" and giveButton.point[3] == "RIGHT"
    and removedDirectly.width + giveButton.point[4] - giveButton.width
    >= removedDirectly.score.point[2] + removedDirectly.score.width, "GIVE overlaps the score")
removeButton.scripts.OnEnter(removeButton)
assert(GameTooltip.label == "Remove roll for TestPlayerC", "remove tooltip is missing")
assert(removeButton.icon.vertexColor[1] == 1 and removeButton.icon.vertexColor[2] == 0.47,
    "remove icon did not highlight on hover")
removeButton.scripts.OnLeave(removeButton)
assert(not GameTooltip.shown and removeButton.icon.vertexColor[1] == 0.65,
    "remove icon did not return to its normal appearance")
removeButton.scripts.OnClick()
assert(not rollRow("TestPlayerC") and rollRow("TestPlayerA") and rollRow("TestPlayerB")
    and #EZMasterLootDB.history == 0, "trash removed the wrong roll or awarded loot")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerD rolls 99 (1-100)")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "testplayerc-Realm rolls 99 (1-100)")
assert(rollRow("TestPlayerD") and rollRow("TestPlayerD").score.label == "99"
    and rollRow("testplayerc") and rollRow("testplayerc").score.label == "99",
    "removing an entry did not allow a new roll")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerC rolls 10 (1-100)")
assert(rollRow("testplayerc").score.label == "99", "reroll replaced the new first roll")
local count = #frames
for i = 1, 10 do EML.Refresh() end
assert(#frames == count, "refresh allocated additional UI objects")

for _, frame in ipairs(frames) do
    assert(not (frame.kind == "Button" and isVisible(frame) and frame.icon
        and frame.icon.texture == "Interface\\Cursor\\LootAll"), "loot-bag button remains")
end
local selectedRoll = rollRow("TestPlayerB")
local awardButton = rollButton(selectedRoll, "GIVE")
assert(awardButton.height == 22, "GIVE does not use the compact control height")
assertActionAppearance(awardButton, settings.saveButton)
awardButton.scripts.OnEnter(awardButton)
assert(GameTooltip.label == "Award item to TestPlayerB", "award tooltip missing")
awardButton.scripts.OnClick()
assert(#EZMasterLootDB.history == 1 and EZMasterLootDB.history[1].recipient == "TestPlayerB"
    and EZMasterLootDB.history[1].roll == 84, "direct GIVE awarded the wrong player or roll")
local awardedRollHistory = EZMasterLootDB.history[1].rollHistory
assert(awardedRollHistory and awardedRollHistory.kind == "MS" and not awardedRollHistory.finished
    and not awardedRollHistory.trackingInterrupted and #awardedRollHistory.entries == 5
    and awardedRollHistory.entries[1].name == "testplayerc" and awardedRollHistory.entries[1].value == 99
    and awardedRollHistory.entries[5].name == "TestPlayerB" and awardedRollHistory.entries[5].plus == 0,
    "award did not preserve the ranked roll list and pre-award +1 values")
awardedRollHistory.trackingInterrupted = true
assert(next(EZMasterLootDB.plusPlayers) == nil, "simulated awards changed saved +1 records")
window.plusTab.scripts.OnClick()
assert(window.plusTab.indicator.shown and not window.lootTab.indicator.shown
    and not window.historyTab.indicator.shown, "+1 tab did not show the selected state")
assert(statusRow("TestPlayerB") and statusRow("TestPlayerB").plus.label == "+1",
    "simulated MS award did not update test-mode status")
assert(statusRow("TestPlayerA") and statusRow("TestPlayerA").plus.label == "+0",
    "test-mode participants were not listed")
rollButton(statusRow("TestPlayerB"), "+").scripts.OnClick()
assert(statusRow("TestPlayerB").plus.label == "+2" and next(EZMasterLootDB.plusPlayers) == nil,
    "manual test-mode +1 changed saved counters")
window.lootTab.scripts.OnClick()
assert(window.lootTab.indicator.shown and not window.plusTab.indicator.shown,
    "returning to loot did not update the selected state")

local originalHistory = EZMasterLootDB.history
EZMasterLootDB.history = {}
secondItem.scripts.OnClick(secondItem, "LeftButton")
itemButtons(secondItem)[2].scripts.OnClick()
assert(secondItem.selection.shown and not secondItem.trackingLabel.shown
    and visibleText("OFF SPEC"), "OS button did not start a roll for its item")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestPlayerE rolls 55 (1-100)")
assert(rollRow("TestPlayerE") and rollRow("TestPlayerE").score.label == "55",
    "character's first roll was not accepted for a different item")
itemButtons(secondItem)[3].scripts.OnClick()
assert(#EZMasterLootDB.history == 0, "BANK awarded without a configured character")
EZMasterLootDB.bankCharacter = "TestBank"
itemButtons(secondItem)[3].scripts.OnClick()
assert(#EZMasterLootDB.history == 1 and EZMasterLootDB.history[1].recipient == "TestBank"
    and EZMasterLootDB.history[1].method == "Bank"
    and EZMasterLootDB.history[1].item:find("Brutality Blade", 1, true), "BANK action used the wrong item")
assert(EZMasterLootDB.history[1].rollHistory and EZMasterLootDB.history[1].rollHistory.kind == "OS"
    and #EZMasterLootDB.history[1].rollHistory.entries == 5,
    "BANK did not preserve the same item's active roll list")
EZMasterLootDB.disenchanterCharacter = "TestDisenchanter"
firstItem.scripts.OnClick(firstItem, "LeftButton")
itemButtons(firstItem)[4].scripts.OnClick()
assert(#EZMasterLootDB.history == 2 and EZMasterLootDB.history[1].recipient == "TestDisenchanter"
    and EZMasterLootDB.history[1].method == "Disenchant"
    and EZMasterLootDB.history[1].item:find("Thunderfury", 1, true), "DE action used the wrong item")
assert(not EZMasterLootDB.history[1].rollHistory, "DE saved a different item's roll list")
EZMasterLootDB.bankCharacter, EZMasterLootDB.disenchanterCharacter = "", ""
EZMasterLootDB.history = originalHistory
EML.Refresh()
named.EZMasterLootFrame.historyTab.scripts.OnClick()
assertActionAppearance(actionButton("CLEAR"), settings.saveButton)
assert(window.historyTab.indicator.shown and not window.lootTab.indicator.shown
    and not window.plusTab.indicator.shown
    and window.historyTab.background.color[1] > window.lootTab.background.color[1],
    "history tab did not show the selected state")
assert(historyPlayerRow("TestPlayerB") and not lootRow("Thunderfury"), "history player did not start collapsed")
historyPlayerRow("TestPlayerB").scripts.OnClick(historyPlayerRow("TestPlayerB"), "LeftButton")
assert(lootRow("Thunderfury") and #historyDetails() == 0, "history player did not reveal their item")
lootRow("Thunderfury").scripts.OnClick(lootRow("Thunderfury"), "LeftButton")
assert(visibleText("TestPlayerB") and visibleText("84"), "history item did not reveal its award")
local sampleAward = historyDetails()[1]
assert(not sampleAward.disclosure and not sampleAward.scripts.OnClick and sampleAward.deleteButton
    and sampleAward.player.point[2] == 8
    and sampleAward.player.point[2] + sampleAward.player.width < sampleAward.methodBadge.point[2]
    and visibleText("hover awards to see rolls"),
    "award row does not support icon deletion or hover details")
sampleAward.scripts.OnEnter(sampleAward)
local preview = window.historyRollTooltip
assert(preview.shown and not GameTooltip.shown and preview.owner == sampleAward
    and preview.interrupted.shown and preview.active.shown
    and preview.rows[1].text.label:find("1. testplayerc", 1, true)
    and preview.rows[1].plus.label == "+0" and preview.rows[1].score.label == "99"
    and preview.rows[5].text.label:find("5. TestPlayerB", 1, true)
    and not preview.rows[5].awardedLabel
    and preview.rows[5].background.color[1] > preview.rows[1].background.color[1]
    and preview.rows[5].plus.label == "+0" and preview.rows[5].score.label == "84",
    "hover did not show the interrupted saved roll list and awarded player")
sampleAward.scripts.OnLeave(sampleAward)
assert(not preview.shown, "roll history tooltip remained visible after leaving the award")
sampleAward.scripts.OnEnter(sampleAward)
sampleAward.deleteButton.scripts.OnEnter(sampleAward.deleteButton)
assert(not preview.shown and GameTooltip.label == "Delete this award only",
    "hovering the award trash icon did not replace the roll preview with its tooltip")
sampleAward.deleteButton.scripts.OnLeave(sampleAward.deleteButton)
assert(preview.width == preview.content.width + 12 and preview.scroll.width == preview.content.width
    and preview.rows[1].width == preview.content.width and preview.content.width < 298
    and preview.rows[1].text.point[2] == 10
    and preview.content.width >= 232
    and preview.content.width >= preview.interrupted:GetStringWidth()
    and preview.playerHeader.point[2] - preview.scroll.point[2] == preview.rows[1].text.point[2]
    and preview.plusHeader.point[2] - preview.scroll.point[2] == preview.rows[1].plus.point[2]
    and preview.rollHeader.point[2] - preview.scroll.point[2] == preview.rows[1].score.point[2]
    and preview.rows[1].text.point[2] + preview.rows[1].text.width < preview.rows[1].plus.point[2]
    and preview.rows[1].plus.point[2] + preview.rows[1].plus.width < preview.rows[1].score.point[2]
    and preview.rows[5].background.color[1] > preview.rows[1].background.color[1]
    and not preview.mouseEnabled and not preview.scroll.mouseEnabled and not preview.rows[1].mouseEnabled,
    "hover preview headers or roll styling are incorrect")
assert(awardedRollHistory.entries[5].plus == 0 and statusRow("TestPlayerB") == nil,
    "the saved +1 changed after the award or history showed status controls")

local historyBeforeViewTest = EZMasterLootDB.history
local historyLink = "|cffa335ee|Hitem:19019:0:0:0|h[History Sword]|h|r"
local historyLinkVariant = "|cffa335ee|Hitem:19019:1:0:0|h[History Sword]|h|r"
local otherLink = "|cff0070dd|Hitem:18832:0:0:0|h[History Blade]|h|r"
EZMasterLootDB.history = {
    {item = historyLink, recipient = "Alice", method = "MS", roll = 77, time = "first",
        rollHistory = {kind = "MS", finished = true, entries = {
            {name = "Alice", value = 77, plus = 0}, {name = "Bob", value = 55, plus = 1}
        }}},
    {item = historyLinkVariant, recipient = "Bob", method = "OS", roll = 12, time = "second"},
    {item = otherLink, recipient = "Alice", method = "Bank", time = "third"},
    {item = historyLink, recipient = "alice", method = "Disenchant", time = "fourth",
        rollHistory = {kind = "OS", finished = true, entries = {{name = "alice", value = 99, plus = 4}}}},
    {item = otherLink, recipient = "Alice-Realm", method = "MS", roll = 22, time = "fifth"},
}
EML.Refresh()
local recent = recentHistoryRows()
assert(#recent == 3 and recent[1].item.label == historyLink and recent[1].player.label == "Alice"
    and recent[1].method.label == "MS"
    and recent[2].item.label == historyLinkVariant and recent[2].method.label == "OS"
    and recent[2].player.label == "Bob" and recent[3].item.label == otherLink
    and recent[3].method.label == "Bank",
    "recent loot did not show the latest three awards in order, including repeated items")
assert(recent[1].methodBadge.color[2] > recent[1].methodBadge.color[1]
    and recent[2].methodBadge.color[3] > recent[2].methodBadge.color[2]
    and recent[3].methodBadge.color[1] > recent[3].methodBadge.color[3],
    "recent method badges are not distinct")
assert(recent[1].height == recent[1].icon.height + 2 and recent[1].icon.width == 20
    and recent[1].item.point[2] == recent[1].icon and recent[1].item.point[3] == "RIGHT"
    and recent[1].item.point[5] == 0 and recent[1].point[3] - recent[2].point[3] == 26
    and recent[1].icon.point[2] + recent[1].icon.width + recent[1].item.point[4] + recent[1].item.width
        < recent[1].player.point[2]
    and recent[1].player.point[2] + recent[1].player.width
        < recent[1].width + recent[1].methodBadge.point[2] - recent[1].methodBadge.width,
    "recent cards are not compact or their contents overlap")
assert(recent[1].iconBorder.layer == "BORDER" and recent[1].icon.layer == "ARTWORK",
    "recent item border is not behind its icon")
assert(recent[1].item.fontObject == "GameFontHighlightSmall"
    and visibleText("RECENT LOOT").label:find("|cffb7a78c", 1, true),
    "history item text and section heading lack visual hierarchy")
do
    local oldItemAPI = C_Item
    C_Item = {GetItemIconByID = function(id) if id == 19019 then return "sword-icon" end end}
    EML.Refresh()
    assert(recentHistoryRows()[1].icon.texture == "sword-icon"
        and recentHistoryRows()[3].icon.texture == "Interface\\Icons\\INV_Misc_QuestionMark",
        "recent loot did not display available icons or the missing-icon fallback")
    C_Item = oldItemAPI
    EML.Refresh()
end
assert(recent[1].parent == window.recentLootScroll.content
    and visibleText("RECENT LOOT").point[3] > window.recentLootScroll.point[3]
    and window.recentLootScroll.point[3] - window.recentLootScroll.height > visibleText("LOOT BY PLAYER").point[3]
    and visibleText("LOOT BY PLAYER").point[3] > historyPlayerRow("Alice").point[3]
    and not visibleText("UNFILTERED") and not visibleText("LAST 3 AWARDS"),
    "recent loot and players are not clearly separated or the caption is still visible")
do
    local recentScroll = window.recentLootScroll
    local input = settings.recentLimitEdit
    window.settingsButton.scripts.OnClick()
    local oldPrint, errors = print, {}
    print = function(message) errors[#errors + 1] = message end
    for _, invalid in ipairs({"", "0", "201", "1.5", "-1"}) do
        input:SetText(invalid)
        input.scripts.OnEnterPressed(input)
        assert(EZMasterLootDB.recentLootLimit == 3 and errors[#errors]:find("between 1 and 200", 1, true),
            "invalid recent loot limit was accepted or not reported")
    end
    input:SetText("201")
    settings.saveButton.scripts.OnClick()
    assert(settings.shown and EZMasterLootDB.recentLootLimit == 3,
        "invalid recent loot limit closed settings or changed the saved value")
    print = oldPrint
    input:SetText("5")
    input.scripts.OnEnterPressed(input)
    assert(EZMasterLootDB.recentLootLimit == 5 and #recentHistoryRows() == 5
        and recentScroll.mouseWheelEnabled and recentScroll.height == 74
        and recentScroll:GetVerticalScrollRange() == 52 and not visibleText("LAST 5 AWARDS"),
        "recent loot limit did not create an independently scrollable list")
    assert(not recentScroll.ScrollBar.ScrollUpButton.shown
        and not recentScroll.ScrollBar.ScrollDownButton.shown
        and recentScroll.ScrollBar.thumb.width == 4,
        "recent loot scrollbar did not use the minimal arrowless style")
    window.scroll.verticalScrollRange = 200
    window.scroll:SetVerticalScroll(30)
    recentScroll.scripts.OnMouseWheel(recentScroll, -1)
    assert(recentScroll:GetVerticalScroll() == 26 and window.scroll:GetVerticalScroll() == 30,
        "mouse wheel did not scroll the recent loot panel independently")
    recentScroll.scripts.OnMouseWheel(recentScroll, -1)
    recentScroll.scripts.OnMouseWheel(recentScroll, -1)
    assert(recentScroll:GetVerticalScroll() == 52 and window.scroll:GetVerticalScroll() == 56,
        "mouse wheel did not pass to the main list at the recent loot boundary")
    recentScroll.scripts.OnMouseWheel(recentScroll, 1)
    EML.Refresh()
    assert(recentScroll:GetVerticalScroll() == 26, "recent loot scroll position was lost on refresh")
    window.historySearch:SetText("not-a-match")
    assert(#recentHistoryRows() == 5 and visibleText("No matching items or players"),
        "player search filtered the recent loot panel")
    window.historySearch:SetText("")
    local fullHistory = EZMasterLootDB.history
    recentScroll:SetVerticalScroll(52)
    EZMasterLootDB.history = {}
    EML.Refresh()
    assert(recentScroll:GetVerticalScroll() == 0 and visibleText("No recent awards."),
        "clearing history did not reset the recent loot scroll position")
    EZMasterLootDB.history = fullHistory
    EML.Refresh()
    recentScroll:SetVerticalScroll(52)
    input:SetText("2")
    input.scripts.OnEnterPressed(input)
    assert(#recentHistoryRows() == 2 and recentScroll:GetVerticalScroll() == 0,
        "reducing the recent loot limit did not clamp its scroll position")
    input:SetText("200")
    input.scripts.OnEnterPressed(input)
    assert(EZMasterLootDB.recentLootLimit == 200 and #recentHistoryRows() == 5,
        "maximum recent loot limit or shorter histories were handled incorrectly")
    input:SetText("1")
    input.scripts.OnEnterPressed(input)
    assert(EZMasterLootDB.recentLootLimit == 1 and #recentHistoryRows() == 1,
        "minimum recent loot limit was not applied")
    input:SetText("4")
    settings.saveButton.scripts.OnClick()
    assert(not settings.shown and EZMasterLootDB.recentLootLimit == 4 and #recentHistoryRows() == 4,
        "saving settings did not apply the recent loot limit")
    window.settingsButton.scripts.OnClick()
    assert(input:GetText() == "4", "reopening settings did not restore the recent loot limit")
    input:SetText("3")
    input.scripts.OnEnterPressed(input)
    window.scroll:SetVerticalScroll(0)
    window.scroll.verticalScrollRange = nil
    settings.closeButton.scripts.OnClick()
end
do
    local fullHistory = EZMasterLootDB.history
    EZMasterLootDB.history = {fullHistory[1], fullHistory[2]}
    EML.Refresh()
    assert(#recentHistoryRows() == 2 and recentHistoryRows()[2].item.label == historyLinkVariant,
        "recent loot did not handle fewer than three awards")
    EZMasterLootDB.history = {fullHistory[1]}
    EML.Refresh()
    assert(#recentHistoryRows() == 1 and recentHistoryRows()[1].item.label == historyLink,
        "recent loot did not handle a single award")
    EZMasterLootDB.history = {{item = historyLink, recipient = "Unknown"}}
    EML.Refresh()
    assert(recentHistoryRows()[1].method.label == "Unknown"
        and recentHistoryRows()[1].methodBadge.color[1] > recentHistoryRows()[1].methodBadge.color[3],
        "reused recent badge did not reset for an unknown method")
    recentHistoryRows()[1].scripts.OnEnter(recentHistoryRows()[1])
    assert(GameTooltip.lastAddedLine == "Award: Unknown - Unknown - unknown time",
        "recent tooltip did not handle missing award details")
    recentHistoryRows()[1].scripts.OnLeave()
    EZMasterLootDB.history = {}
    EML.Refresh()
    local emptyRecent = visibleText("No recent awards.")
    local emptyHistory = visibleText("No loot history yet.")
    assert(#recentHistoryRows() == 0 and emptyRecent and emptyHistory
        and emptyRecent.label:find("Award loot to see it here.", 1, true)
        and emptyHistory.label:find("Award loot to build your history.", 1, true)
        and emptyRecent.fontObject == "GameFontHighlightSmall"
        and emptyHistory.label:find("|cff9ba1ad", 1, true)
        and emptyRecent:GetStringWidth() <= 365 and emptyHistory:GetStringWidth() <= 365,
        "empty history did not show muted, actionable guidance")
    EZMasterLootDB.history = fullHistory
    EML.Refresh()
    assert(recentHistoryRows()[1] == recent[1] and recentHistoryRows()[3] == recent[3],
        "recent loot did not reuse its rows after the history changed")
end
assert(historyPlayerRow("Alice") and historyPlayerRow("Bob") and historyPlayerRow("Alice-Realm")
    and historyPlayerRow("Alice").count.label == "3 AWARDS"
    and not lootRow("History Sword") and not lootRow("History Blade") and #historyDetails() == 0,
    "history did not group players or reset the previous selection")
assert(historyPlayerRow("Alice").height == 22 and historyPlayerRow("Alice").countBadge.height == 18
    and historyPlayerRow("Alice").point[3] - historyPlayerRow("Alice-Realm").point[3] == 26,
    "history player rows are not compact or evenly spaced")
historyPlayerRow("Alice").scripts.OnClick(historyPlayerRow("Alice"), "RightButton")
assert(not lootRow("History Sword") and not actionButton("DELETE"), "right-click changed a history player")
historyPlayerRow("Alice").scripts.OnClick(historyPlayerRow("Alice"), "LeftButton")
assert(lootRow("History Sword") and lootRow("History Blade")
    and lootRow("History Sword").trackingLabel.label == "2 AWARDS" and #historyDetails() == 0
    and historyPlayerRow("Alice").point[3] - lootRow("History Sword").point[3] == 26,
    "expanding a player did not show only their grouped items")
assert(lootRow("History Sword").disclosure.label == "+"
    and lootRow("History Blade").disclosure.label == "+"
    and lootRow("History Sword").disclosure.point[2] < lootRow("History Sword").icon.point[2]
    and lootRow("History Sword").text.point[2] == lootRow("History Sword").icon
    and lootRow("History Sword").text.point[3] == "RIGHT"
    and lootRow("History Sword").text.point[5] == 0
    and lootRow("History Sword").icon.point[2] + lootRow("History Sword").icon.width
        + lootRow("History Sword").text.point[4] + lootRow("History Sword").text.width
        < lootRow("History Sword").width + lootRow("History Sword").trackingLabel.point[2]
            - lootRow("History Sword").trackingLabel.width,
    "collapsed history items lack a disclosure or overlap their award count")
assert(lootRow("History Sword").text.fontObject == "GameFontHighlightSmall"
    and lootRow("History Sword").text.point[4] == recent[1].item.point[4],
    "history item text and icons are not styled or spaced consistently")
assert(lootRow("History Sword").height == lootRow("History Sword").icon.height + 2
    and lootRow("History Sword").icon.width == 20
    and lootRow("History Sword").icon.height == 20
    and lootRow("History Sword").icon.point[1] == "LEFT"
    and lootRow("History Sword").point[3] - lootRow("History Blade").point[3] == 26,
    "history item cards are not compact or the icon is not inline with the item name")
assert(lootRow("History Sword").iconBorder.layer == "BORDER"
    and lootRow("History Sword").icon.layer == "ARTWORK", "history item border is not behind the icon")
assert(lootRow("History Sword").point[2] > historyPlayerRow("Alice").point[2]
    and lootRow("History Sword").point[2] + lootRow("History Sword").width <= historyPlayerRow("Alice").width,
    "history items are not indented within the player row")
lootRow("History Sword").scripts.OnClick(lootRow("History Sword"), "LeftButton")
local details = historyDetails()
assert(lootRow("History Sword").disclosure.label == "-"
    and lootRow("History Blade").disclosure.label == "+"
    and not details[1].disclosure and not details[1].scripts.OnClick and details[1].deleteButton,
    "history disclosure indicators or non-expandable award rows are incorrect")
assert(#details == 2 and details[1].player.label == "Alice" and details[1].method.label == "MS"
    and details[1].roll.label == "Roll: 77"
    and details[2].player.label == "alice" and details[2].method.label == "Disenchant"
    and details[2].roll.label == "No roll",
    "expanded item did not show the player's award data in history order")
assert(details[1].methodBadge.color[2] > details[1].methodBadge.color[1]
    and details[2].methodBadge.color[3] > details[2].methodBadge.color[2],
    "history method badges are missing")
assert(details[1].height == 22 and details[1].point[3] - details[2].point[3] == 26
    and details[1].player.point[1] == "LEFT" and details[1].method.point[1] == "LEFT"
    and details[1].methodBadge.point[2] - details[1].player.point[2] - details[1].player.width == 6
    and details[1].method.point[2] == details[1].methodBadge.point[2] + 4
    and details[1].methodBadge.point[2] + details[1].methodBadge.width < details[1].roll.point[2]
    and details[1].roll.point[1] == "LEFT"
    and not details[1].time and not details[1].timeBadge and not details[1].item,
    "award rows are not compact or still show the time or item")
details[1].scripts.OnEnter(details[1])
assert(preview.shown and not GameTooltip.shown and preview.date.label == "Awarded: first"
    and preview.playerHeader.shown and preview.plusHeader.shown and preview.rollHeader.shown
    and preview.rows[1].text.label == "1. Alice" and preview.rows[1].plus.label == "+0"
    and preview.rows[1].score.label == "77" and not preview.rows[1].awardedLabel
    and preview.rows[2].text.label == "2. Bob" and preview.rows[2].plus.label == "+1"
    and preview.rows[2].score.label == "55"
    and preview.rows[1].background.color[1] > preview.rows[2].background.color[1],
    "first award tooltip omitted its date, roll order, or awarded player")
details[2].scripts.OnEnter(details[2])
assert(preview.date.label == "Awarded: fourth" and preview.rows[1].text.label == "1. alice"
    and preview.rows[1].plus.label == "+4" and preview.rows[1].score.label == "99"
    and not preview.rows[2].shown, "second award tooltip showed the wrong saved roll history")
details[1].scripts.OnLeave(details[1])
assert(preview.shown and preview.owner == details[2], "leaving an old award hid another award's preview")
details[2].scripts.OnLeave(details[2])
do
    local award = EZMasterLootDB.history[1]
    local savedRecipient, savedEntries = award.recipient, award.rollHistory.entries
    award.rollHistory.entries = {
        {name = "Alice-RealmA", value = 99, plus = 0},
        {name = "Alice-RealmB", value = 88, plus = 0},
    }
    award.recipient = "Alice-RealmB"
    details[1].scripts.OnEnter(details[1])
    assert(preview.rows[2].background.color[1] > preview.rows[1].background.color[1],
        "award highlight selected the wrong realm or the roll leader")
    award.recipient = "Alice"
    details[1].scripts.OnEnter(details[1])
    assert(preview.rows[1].background.color[1] == preview.rows[2].background.color[1],
        "ambiguous short recipient highlighted multiple players")
    award.recipient = "Alice-RealmC"
    award.rollHistory.entries = {award.rollHistory.entries[1]}
    details[1].scripts.OnEnter(details[1])
    assert(preview.rows[1].background.color[1] == 0.10,
        "different realm was incorrectly highlighted")
    award.recipient = "Alice-RealmA"
    award.rollHistory.entries[1].name = "Alice"
    details[1].scripts.OnEnter(details[1])
    assert(preview.rows[1].background.color[1] == 0.22,
        "unambiguous short roll name did not match the recipient")
    details[1].scripts.OnLeave(details[1])
    award.recipient, award.rollHistory.entries = savedRecipient, savedEntries
end
do
    local snapshot = EZMasterLootDB.history[1].rollHistory
    local savedEntries = snapshot.entries
    snapshot.entries = {}
    for i = 1, 40 do
        snapshot.entries[i] = {name = "Player" .. i, value = 101 - i, plus = 0}
    end
    EML.Refresh()
    details = historyDetails()
    details[1].scripts.OnEnter(details[1])
    assert(preview.rows[40].text.label == "40. Player40" and preview.rows[40].plus.label == "+0"
        and preview.rows[40].score.label == "61" and preview.hint.shown
        and preview.content.width == 232 and preview.width == 244 and preview.rows[40].width == 232
        and preview.rows[1].background.color[1] == preview.rows[40].background.color[1]
        and preview.scroll.height == 277 and preview.scroll:GetVerticalScrollRange() == 840,
        "roll history tooltip omitted entries from a full raid")
    details[1].scripts.OnMouseWheel(details[1], -1)
    assert(preview.scroll:GetVerticalScroll() == 28, "mouse wheel did not scroll the roll preview")
    preview.scroll:SetVerticalScroll(840)
    window.scroll.verticalScrollRange = 200
    window.scroll:SetVerticalScroll(30)
    details[1].scripts.OnMouseWheel(details[1], -1)
    assert(preview.scroll:GetVerticalScroll() == 840 and window.scroll:GetVerticalScroll() == 56,
        "mouse wheel did not scroll the history list at the preview boundary")
    details[1].scripts.OnMouseWheel(details[1], 1)
    assert(preview.scroll:GetVerticalScroll() == 812, "roll preview could not scroll back up")
    local oldHeight = UIParent:GetHeight()
    UIParent:SetHeight(200 * preview:GetEffectiveScale() / UIParent:GetEffectiveScale())
    details[1].scripts.OnEnter(details[1])
    assert(preview.scroll.height == 109 and preview.height <= 200 and preview.hint.shown
        and preview.scroll:GetVerticalScroll() == 0,
        "roll preview did not fit a small screen or reset its scroll position")
    UIParent:SetHeight(oldHeight)
    details[1].scripts.OnLeave(details[1])
    snapshot.entries = savedEntries
    EML.Refresh()
    details = historyDetails()
    details[1].scripts.OnEnter(details[1])
    assert(preview.content.width == 232 and preview.rows[1].width == preview.content.width
        and preview.rows[1].background.color[1] > preview.rows[2].background.color[1],
        "roll preview did not restore the recipient highlight after a different preview")
    details[1].scripts.OnLeave(details[1])
end
assert(details[1].point[2] > lootRow("History Sword").point[2]
    and details[1].point[2] + details[1].width <= lootRow("History Sword").point[2] + lootRow("History Sword").width
    and details[1].point[3] <= lootRow("History Sword").point[3] - lootRow("History Sword").height
    and details[1].point[2] + details[1].player.point[2] == historyPlayerRow("Alice").text.point[2]
    and details[1].roll.point[2] + details[1].roll.width <= details[1].width,
    "history award details are not indented or overlap the item row")
assert(historyPlayerRow("Alice").selection.shown and lootRow("History Sword").selection.shown
    and historyPlayerRow("Alice").disclosure.label == "-" and historyPlayerRow("Bob").disclosure.label == "+"
    and not historyPlayerRow("Bob").selection.shown and not lootRow("History Blade").selection.shown,
    "history player and item selections were not highlighted")
for _, selectedRow in ipairs({historyPlayerRow("Alice"), lootRow("History Sword")}) do
    assert(selectedRow.selection.point[1] == firstItem.selection.point[1]
        and selectedRow.selection.height == firstItem.selection.height,
        "selected rows do not use the same accent placement")
    for channel = 1, 4 do
        assert(selectedRow.selection.color[channel] == firstItem.selection.color[channel]
            and selectedRow.background.color[channel] == historyPlayerRow("Alice").background.color[channel],
            "selected rows do not use the same colors")
    end
end
lootRow("History Sword").scripts.OnClick(lootRow("History Sword"), "LeftButton")
assert(#historyDetails() == 0 and not lootRow("History Sword").selection.shown,
    "clicking an expanded history item did not collapse it")
assert(lootRow("History Sword").disclosure.label == "+", "collapsed item disclosure did not update")
lootRow("History Blade").scripts.OnClick(lootRow("History Blade"), "LeftButton")
assert(#historyDetails() == 1 and historyDetails()[1].method.label == "Bank",
    "history selection opened the wrong item")
historyPlayerRow("Bob").scripts.OnClick(historyPlayerRow("Bob"), "LeftButton")
assert(not historyPlayerRow("Alice").selection.shown and historyPlayerRow("Bob").selection.shown
    and lootRow("History Sword") and not lootRow("History Blade") and #historyDetails() == 0,
    "selecting another player did not replace the expanded entries")
lootRow("History Sword").scripts.OnClick(lootRow("History Sword"), "LeftButton")
details = historyDetails()
assert(#details == 1 and details[1].player.label == "Bob" and details[1].method.label == "OS",
    "player expansion exposed another recipient's award")
function GameTooltip:SetHyperlink(link) self.link = link end
recentHistoryRows()[2].scripts.OnEnter(recentHistoryRows()[2])
assert(GameTooltip.link == historyLinkVariant and GameTooltip.lastAddedLine == "Award: Bob - OS 12 - second",
    "recent loot tooltip did not show the specific award")
recentHistoryRows()[2].scripts.OnLeave()
recentHistoryRows()[3].scripts.OnEnter(recentHistoryRows()[3])
assert(GameTooltip.lastAddedLine == "Award: Alice - Bank - third",
    "recent loot tooltip did not show the correct award without a roll")
recentHistoryRows()[3].scripts.OnLeave()
details[1].scripts.OnEnter(details[1])
assert(not GameTooltip.shown and preview.date.label == "Awarded: second"
    and preview.message.shown and preview.message.label == "No roll history was saved for this award."
    and preview.width >= preview.message:GetStringWidth() + 12
    and not preview.scroll.shown,
    "history award tooltip showed an item or omitted its award time or missing roll history")
details[1].scripts.OnLeave(details[1])
do
    local savedTime = EZMasterLootDB.history[2].time
    EZMasterLootDB.history[2].time = nil
    EML.Refresh()
    details = historyDetails()
    details[1].scripts.OnEnter(details[1])
    assert(preview.date.label == "Awarded: unknown time", "missing award time was not explained")
    details[1].scripts.OnLeave(details[1])
    EZMasterLootDB.history[2].time = savedTime
    EML.Refresh()
    EZMasterLootDB.history[2].rollHistory = {entries = false}
    EML.Refresh()
    details = historyDetails()
    details[1].scripts.OnEnter(details[1])
    assert(preview.message.shown and preview.message.label == "Saved roll history is invalid.",
        "invalid saved roll history was not explained")
    details[1].scripts.OnLeave(details[1])
    EZMasterLootDB.history[2].rollHistory = nil
    EML.Refresh()
end
historyPlayerRow("Bob").scripts.OnClick(historyPlayerRow("Bob"), "LeftButton")
assert(not lootRow("History Sword") and #historyDetails() == 0,
    "collapsing a player did not hide their items and details")

do
    local oldName, oldClass, oldRaid, oldCount, oldColors = UnitName, UnitClass, IsInRaid, GetNumSubgroupMembers, RAID_CLASS_COLORS
    local oldRealm = GetNormalizedRealmName
    UnitName = function(unit) if unit == "player" then return "Alice" elseif unit == "party1" then return "Bob" end end
    UnitClass = function(unit) if unit == "player" then return "Mage", "MAGE" elseif unit == "party1" then return "Warrior", "WARRIOR" end end
    IsInRaid = function() return false end
    GetNumSubgroupMembers = function() return 1 end
    RAID_CLASS_COLORS = {MAGE = {r = 0.2, g = 0.7, b = 1}, WARRIOR = {r = 0.78, g = 0.61, b = 0.43}}
    EML.Refresh()
    assert(historyPlayerRow("Alice").text.textColor[1] == 0.2
        and historyPlayerRow("Bob").text.textColor[1] == 0.78
        and historyPlayerRow("Alice-Realm").text.textColor[1] == 1,
        "history colors did not distinguish an unknown realm-qualified recipient")
    assert(recentHistoryRows()[1].player.textColor[1] == 0.2
        and recentHistoryRows()[2].player.textColor[1] == 0.78,
        "recent recipients did not use their class colors")
    recentHistoryRows()[1].scripts.OnEnter(recentHistoryRows()[1])
    assert(GameTooltip.lastAddedLine == "Award: |cff33b3ffAlice|r - MS 77 - first",
        "recent award tooltip did not preserve the recipient's class color")
    recentHistoryRows()[1].scripts.OnLeave()
    historyPlayerRow("Alice").scripts.OnClick(historyPlayerRow("Alice"), "LeftButton")
    lootRow("History Sword").scripts.OnClick(lootRow("History Sword"), "LeftButton")
    assert(historyDetails()[1].player.textColor[1] == 0.2 and historyDetails()[2].player.textColor[1] == 0.2,
        "history award details did not use the recipient class color")
    historyDetails()[1].scripts.OnEnter(historyDetails()[1])
    assert(preview.rows[1].text.label:find("|cff33b3ffAlice|r", 1, true)
        and preview.rows[2].text.label:find("|cffc79c6eBob|r", 1, true),
        "roll history tooltip did not use class-colored names")
    historyDetails()[1].scripts.OnLeave(historyDetails()[1])
    GetNormalizedRealmName = function() return "Realm" end
    EML.Refresh()
    assert(historyPlayerRow("Alice-Realm").text.textColor[1] == 0.2,
        "same-realm recipient did not match the roster when UnitName omitted the realm")
    GetNormalizedRealmName = oldRealm
    UnitName = function(unit) if unit == "player" then return "Alice", "Realm" elseif unit == "party1" then return "Bob" end end
    EML.Refresh()
    assert(historyPlayerRow("Alice-Realm").text.textColor[1] == 0.2,
        "realm-qualified recipient did not match the same roster member")
    UnitName = function() return nil end
    GetNumSubgroupMembers = function() return 0 end
    EML.Refresh()
    assert(historyPlayerRow("Alice").text.textColor[1] == 0.2
        and historyPlayerRow("Alice-Realm").text.textColor[1] == 0.2
        and historyDetails()[1].player.textColor[1] == 0.2,
        "history did not retain known classes after players left")
    historyPlayerRow("Alice").scripts.OnClick(historyPlayerRow("Alice"), "LeftButton")
    UnitName, UnitClass, IsInRaid, GetNumSubgroupMembers, RAID_CLASS_COLORS = oldName, oldClass, oldRaid, oldCount, oldColors
    EML.Refresh()
    assert(historyPlayerRow("Alice").text.textColor[1] == 1
        and historyPlayerRow("Alice").text.textColor[2] == 0.82,
        "history did not use the default color when class colors were unavailable")
end

do
    local oldHistory = EZMasterLootDB.history
    local oldName, oldFullName, oldClass = UnitName, GetUnitName, UnitClass
    local oldRaid, oldCount, oldSubgroup = IsInRaid, GetNumGroupMembers, GetNumSubgroupMembers
    local oldRoster, oldBuild, oldColors = GetRaidRosterInfo, GetBuildInfo, RAID_CLASS_COLORS
    EZMasterLootDB.history = {
        {item = historyLink, recipient = "Ada Stone"},
        {item = historyLink, recipient = "Ada Vale"},
        {item = historyLink, recipient = "Ada"},
        {item = historyLink, recipient = "Ada Nobody"},
        {item = historyLink, recipient = "Mira Cloud"},
    }
    local roster = {
        raid1 = {"Ada", "Stone", "MAGE"},
        raid2 = {"Ada", "Vale", "PRIEST"},
        raid3 = {"Mira", "Cloud", "WARRIOR"},
    }
    GetBuildInfo = function() return "1.6", "", "", 16001 end
    IsInRaid = function() return true end
    GetNumGroupMembers = function() return 3 end
    UnitName = function(unit) local p = roster[unit]; if p then return p[1], p[2] end end
    GetUnitName = function(unit) local p = roster[unit]; if p then return p[1] .. " " .. p[2] .. "-" end end
    UnitClass = function(unit) local p = roster[unit]; if p then return p[3], p[3] end end
    GetRaidRosterInfo = function(i)
        local p = roster["raid" .. i]
        if p then return p[1] .. " " .. p[2], nil, nil, nil, nil, p[3] end
    end
    RAID_CLASS_COLORS = {
        MAGE = {r = 0.2, g = 0.7, b = 1},
        PRIEST = {r = 1, g = 1, b = 1},
        WARRIOR = {r = 0.78, g = 0.61, b = 0.43},
    }
    EML.Refresh()
    assert(historyPlayerRow("Ada Stone").text.textColor[1] == 0.2
        and historyPlayerRow("Ada Vale").text.textColor[2] == 1
        and historyPlayerRow("Mira Cloud").text.textColor[1] == 0.78,
        "Forever full names from the roster did not receive class colors")
    assert(historyPlayerRow("Ada").text.textColor[2] == 0.82
        and historyPlayerRow("Ada Nobody").text.textColor[2] == 0.82,
        "ambiguous or different full names received another player's class")
    UnitClass = function(unit)
        local p = roster[unit]
        if p and unit ~= "raid2" then return p[3], p[3] end
    end
    GetRaidRosterInfo = function(i)
        local p = roster["raid" .. i]
        if p then return p[1] .. " " .. p[2] end
    end
    EZMasterLootDB.history[3].class = "MAGE"
    EML.Refresh()
    assert(historyPlayerRow("Ada").text.textColor[2] == 0.82,
        "a missing class hid an ambiguous first name")
    for _, entry in ipairs(EZMasterLootDB.history) do entry.class = nil end
    GetUnitName = nil
    GetRaidRosterInfo = function(i)
        local p = roster["raid" .. i]
        if p and i ~= 3 then return p[1] .. " " .. p[2], nil, nil, nil, nil, p[3] end
    end
    EML.Refresh()
    assert(historyPlayerRow("Ada Vale").text.textColor[2] == 1
        and historyPlayerRow("Mira Cloud").text.textColor[1] == 0.78,
        "raid roster class or split UnitName fallback failed")
    IsInRaid = function() return false end
    GetNumSubgroupMembers = nil
    GetNumGroupMembers = function() return 2 end
    roster = {player = {"Mira", "Cloud", "WARRIOR"}, party1 = {"Ada", "Stone", "MAGE"}}
    UnitClass = function(unit) local p = roster[unit]; if p then return p[3], p[3] end end
    for _, entry in ipairs(EZMasterLootDB.history) do entry.class = nil end
    EML.Refresh()
    assert(historyPlayerRow("Ada Stone").text.textColor[1] == 0.2
        and historyPlayerRow("Mira Cloud").text.textColor[1] == 0.78,
        "party members were not identified using the group-count fallback")
    EZMasterLootDB.history = oldHistory
    UnitName, GetUnitName, UnitClass = oldName, oldFullName, oldClass
    IsInRaid, GetNumGroupMembers, GetNumSubgroupMembers = oldRaid, oldCount, oldSubgroup
    GetRaidRosterInfo, GetBuildInfo, RAID_CLASS_COLORS = oldRoster, oldBuild, oldColors
    EML.Refresh()
end

do
    EZMasterLootDB.history[#EZMasterLootDB.history + 1] = {
        item = historyLink, recipient = "EmptyRoll", method = "Bank",
        rollHistory = {kind = "OS", finished = false, entries = {}}
    }
    EML.Refresh()
    historyPlayerRow("EmptyRoll").scripts.OnClick(historyPlayerRow("EmptyRoll"), "LeftButton")
    lootRow("History Sword").scripts.OnClick(lootRow("History Sword"), "LeftButton")
    historyDetails()[1].scripts.OnEnter(historyDetails()[1])
    assert(preview.message.label == "No rolls were recorded." and preview.message.shown
        and preview.active.shown and preview.active.label:find("Awarded while the roll was active.", 1, true),
        "empty roll history tooltip did not explain its status")
    historyDetails()[1].scripts.OnLeave(historyDetails()[1])
    table.remove(EZMasterLootDB.history)
    EML.Refresh()
end

EZMasterLootDB.history[#EZMasterLootDB.history + 1] = {
    item = historyLink, recipient = "BladeFan", method = "MS", roll = 42, time = "sixth"
}
EML.Refresh()
assert(not actionButton("ALL PLAYERS") and not window.historyDropdown, "history dropdown is still present")
local search = window.historySearch
assert(search.placeholder.label == "Search items or players..." and search.placeholder.shown,
    "history search does not describe both supported search types")
search:SetFocus()
local focusCalls = search.focusCalls
window.scroll:SetVerticalScroll(100)
for character in ("bLaDe"):gmatch(".") do
    local previous = search.highlighted and "" or search:GetText()
    search.highlighted = false
    search:SetText(previous .. character)
end
assert(search:GetText() == "bLaDe" and search.focusCalls == focusCalls and window.scroll.scrollOffset == 0,
    "refreshing search reselected text or did not return to the top")
EML.Refresh()
assert(search:HasFocus() and search.focusCalls == focusCalls,
    "background refresh disturbed the search focus")
assert(visibleText("LOOT BY ITEM") and not visibleText("LOOT BY PLAYER")
    and not historyPlayerRow("Alice") and not historyPlayerRow("Alice-Realm")
    and not historyPlayerRow("BladeFan") and lootRow("History Blade")
    and not lootRow("History Sword") and lootRow("History Blade").trackingLabel.label == "2 AWARDS"
    and #historyDetails() == 2 and historyDetails()[1].player.label == "Alice"
    and historyDetails()[2].player.label == "Alice-Realm",
    "item search did not show all recipients directly or prioritized a matching player")
lootRow("History Blade").scripts.OnEnter(lootRow("History Blade"))
assert(GameTooltip.lastAddedLine == "Latest award: Bank - third",
    "matching item tooltip did not show its latest award date and method")
lootRow("History Blade").scripts.OnLeave()
lootRow("History Blade").scripts.OnClick(lootRow("History Blade"), "LeftButton")
EML.Refresh()
assert(#historyDetails() == 0 and lootRow("History Blade").disclosure.label == "+",
    "collapsed search item did not remain collapsed on refresh")
lootRow("History Blade").scripts.OnClick(lootRow("History Blade"), "LeftButton")
assert(#historyDetails() == 2, "search item did not reopen its recipients")
search:SetText("history")
assert(not historyPlayerRow("Alice") and lootRow("History Sword") and lootRow("History Blade")
    and #historyDetails() == 6 and lootRow("History Sword").trackingLabel.label == "4 AWARDS"
    and historyDetails()[2].player.label == "Bob" and historyDetails()[4].player.label == "BladeFan"
    and historyDetails()[6].player.label == "Alice-Realm",
    "multiple item matches did not show every award across recipients")
lootRow("History Blade").scripts.OnClick(lootRow("History Blade"), "LeftButton")
assert(#historyDetails() == 4 and lootRow("History Sword").disclosure.label == "-"
    and lootRow("History Blade").disclosure.label == "+",
    "collapsing one search item changed another item")
lootRow("History Blade").scripts.OnClick(lootRow("History Blade"), "LeftButton")
historyDetails()[1].scripts.OnEnter(historyDetails()[1])
assert(preview.shown and preview.rows[1].text.label:find("Alice", 1, true),
    "item search award did not show the saved roll history on hover")
historyDetails()[1].scripts.OnLeave(historyDetails()[1])
EZMasterLootDB.history[2].item = "|cffa335ee|Hitem:19019:1:0:0|h[Variant Sword]|h|r"
search:SetText("variant")
assert(lootRow("History Sword") and lootRow("History Sword").trackingLabel.label == "4 AWARDS"
    and #historyDetails() == 4 and historyDetails()[1].player.label == "Alice"
    and historyDetails()[2].player.label == "Bob",
    "an item-name variant did not include every award for the same item ID")
EZMasterLootDB.history[2].item = historyLinkVariant
search:SetText("BladeFan")
historyPlayerRow("BladeFan").scripts.OnClick(historyPlayerRow("BladeFan"), "LeftButton")
assert(lootRow("History Sword") and not lootRow("History Blade"),
    "matching player did not show their awards with nonmatching item names")
search:SetText("aLiCe")
assert(historyPlayerRow("Alice") and historyPlayerRow("Alice-Realm") and not historyPlayerRow("Bob")
    and historyPlayerRow("Alice").count.label == "3 AWARDS",
    "player search did not include all case-insensitive recipient awards")
historyPlayerRow("Alice").scripts.OnClick(historyPlayerRow("Alice"), "LeftButton")
assert(lootRow("History Sword") and lootRow("History Blade"),
    "player search did not retain all of the player's items")
lootRow("History Sword").scripts.OnClick(lootRow("History Sword"), "LeftButton")
assert(#historyDetails() == 2 and historyDetails()[2].player.label == "alice",
    "player search did not include case variants")
search:SetText("alice-r")
assert(historyPlayerRow("Alice-Realm") and not historyPlayerRow("Alice") and not historyPlayerRow("Bob"),
    "player search did not distinguish realm-qualified recipients")
search:SetText("%")
local noMatches = visibleText("No matching items or players")
assert(noMatches and noMatches.label:find("Try a different search.", 1, true)
    and noMatches.label:find("|cff9ba1ad", 1, true) and noMatches:GetStringWidth() <= 365
    and not historyPlayerRow("Alice-Realm"),
    "search did not treat pattern characters literally or show the empty state")
assert(#recentHistoryRows() == 3 and recentHistoryRows()[1].item.label == historyLink
    and recentHistoryRows()[2].item.label == historyLinkVariant
    and recentHistoryRows()[3].item.label == otherLink,
    "search incorrectly filtered recent awards")
search:SetText("")
assert(search.placeholder.shown and historyPlayerRow("Alice") and historyPlayerRow("Bob")
    and historyPlayerRow("Alice-Realm") and historyPlayerRow("BladeFan"),
    "clearing search did not restore all players")
local historyFrameCount = #frames
for i = 1, 5 do EML.Refresh() end
assert(#frames == historyFrameCount, "history refresh allocated additional UI objects")
do
    local originalHistory, originalPlus = EZMasterLootDB.history, EZMasterLootDB.plusPlayers
    local function resetHistory()
        EZMasterLootDB.history = {
            {item = historyLink, recipient = "Alice"},
            {item = historyLinkVariant, recipient = "alice"},
            {item = historyLink, recipient = "Bob"},
            {item = historyLink, recipient = "Alice-Realm"},
            {item = otherLink, recipient = "Alice"},
            {item = otherLink, recipient = "Bob"},
        }
        search:SetText("")
        EML.Refresh()
    end
    EZMasterLootDB.plusPlayers = {alice = {name = "Alice", count = 9}}
    resetHistory()
    local player = historyPlayerRow("Alice")
    assert(player.clicks[2] == nil and player.deleteButton.parent == player
        and player.deleteButton.icon.texture == "Interface\\AddOns\\EZMasterLoot\\media\\trash.tga"
        and player.deleteButton.width == 20 and player.deleteButton.icon.width == 14
        and player.text.point[2] + player.text.width < player.width + player.countBadge.point[2] - player.countBadge.width
        and player.width + player.countBadge.point[2] < player.width + player.deleteButton.point[4] - player.deleteButton.width,
        "player trash icon or row layout is incorrect")
    player.deleteButton.scripts.OnEnter(player.deleteButton)
    assert(GameTooltip.label == "Delete this player's loot history" and player.deleteButton.icon.vertexColor[1] == 1,
        "player trash icon did not show its tooltip or hover state")
    player.deleteButton.scripts.OnLeave(player.deleteButton)
    assert(not GameTooltip.shown and player.deleteButton.icon.vertexColor[1] == 0.65,
        "player trash icon did not restore its normal state")
    player.deleteButton.scripts.OnClick()
    assert(#EZMasterLootDB.history == 6 and visibleText("Delete 3 awards for this player?")
        and actionButton("DELETE") and actionButton("CANCEL"),
        "player trash icon did not request confirmation")
    actionButton("CANCEL").scripts.OnClick()
    assert(#EZMasterLootDB.history == 6 and not actionButton("DELETE"), "cancel deleted player history")
    player = historyPlayerRow("Alice")
    player.deleteButton.scripts.OnClick()
    actionButton("DELETE").scripts.OnClick()
    assert(#EZMasterLootDB.history == 3 and not historyPlayerRow("Alice")
        and historyPlayerRow("Alice-Realm") and historyPlayerRow("Bob")
        and #recentHistoryRows() == 3 and recentHistoryRows()[1].player.label == "Bob"
        and EZMasterLootDB.plusPlayers.alice.count == 9,
        "deleting a player removed other players or changed standings and recent loot")

    resetHistory()
    player = historyPlayerRow("Alice")
    player.scripts.OnClick(player, "LeftButton")
    local item = lootRow("History Sword")
    assert(item.clicks[2] == nil and item.deleteButton.parent == item
        and item.width + item.trackingLabel.point[2] < item.width + item.deleteButton.point[4] - item.deleteButton.width,
        "item trash icon or row layout is incorrect")
    item.scripts.OnClick(item, "RightButton")
    assert(not actionButton("DELETE"), "right-clicking an item still opened deletion")
    item.deleteButton.scripts.OnClick()
    assert(visibleText("Delete 2 awards for this player's item?"), "player item deletion scope is unclear")
    actionButton("DELETE").scripts.OnClick()
    assert(#EZMasterLootDB.history == 4 and historyPlayerRow("Alice").count.label == "1 AWARD"
        and not lootRow("History Sword") and lootRow("History Blade")
        and EZMasterLootDB.history[1].recipient == "Bob" and EZMasterLootDB.history[2].recipient == "Alice-Realm",
        "item deletion removed another player's awards or failed to group matching item IDs")

    resetHistory()
    EZMasterLootDB.history[2].item = historyLink
    EZMasterLootDB.history[2].recipient = "Alice"
    local firstAward, secondAward = EZMasterLootDB.history[1], EZMasterLootDB.history[2]
    player = historyPlayerRow("Alice")
    if player.disclosure.label ~= "-" then player.scripts.OnClick(player, "LeftButton") end
    item = lootRow("History Sword")
    if item.disclosure.label ~= "-" then item.scripts.OnClick(item, "LeftButton") end
    local award = historyDetails()[2]
    assert(not award.scripts.OnClick and award.deleteButton.parent == award
        and award.roll.point[2] + award.roll.width < award.width + award.deleteButton.point[4] - award.deleteButton.width,
        "award trash icon or row layout is incorrect")
    award.deleteButton.scripts.OnClick()
    assert(#EZMasterLootDB.history == 6 and visibleText("Delete this award?")
        and actionButton("DELETE") and actionButton("CANCEL"),
        "award trash icon did not request confirmation")
    actionButton("CANCEL").scripts.OnClick()
    assert(#EZMasterLootDB.history == 6 and not actionButton("DELETE"), "cancel deleted an individual award")
    award = historyDetails()[2]
    award.deleteButton.scripts.OnClick()
    EML.Refresh()
    assert(visibleText("Delete this award?"), "refresh discarded individual award confirmation")
    actionButton("DELETE").scripts.OnClick()
    assert(#EZMasterLootDB.history == 5 and EZMasterLootDB.history[1] == firstAward
        and EZMasterLootDB.history[2] ~= secondAward and historyPlayerRow("Alice").count.label == "2 AWARDS"
        and lootRow("History Sword").trackingLabel.label == "1 AWARD"
        and #recentHistoryRows() == 3 and EZMasterLootDB.plusPlayers.alice.count == 9,
        "deleting an individual award changed another identical award or standings")

    resetHistory()
    search:SetText("History Sword")
    local searchAward = historyDetails()[3]
    assert(searchAward.player.label == "Bob", "item search award order was unexpected")
    searchAward.deleteButton.scripts.OnClick()
    assert(visibleText("Delete this award?"), "item search did not confirm individual award deletion")
    actionButton("DELETE").scripts.OnClick()
    assert(#EZMasterLootDB.history == 5 and not historyPlayerRow("Bob")
        and lootRow("History Sword").trackingLabel.label == "3 AWARDS"
        and EZMasterLootDB.history[1].recipient == "Alice" and EZMasterLootDB.history[2].recipient == "alice",
        "deleting an item search award removed other recipients' records")

    resetHistory()
    search:SetText("History Sword")
    searchAward = historyDetails()[1]
    searchAward.deleteButton.scripts.OnClick()
    local staleAwardConfirm = actionButton("DELETE").scripts.OnClick
    table.remove(EZMasterLootDB.history, 1)
    table.insert(EZMasterLootDB.history, 1, {item = historyLink, recipient = "Alice"})
    local priorPrint, staleMessages = print, {}
    print = function(message) staleMessages[#staleMessages + 1] = message end
    staleAwardConfirm()
    print = priorPrint
    assert(#EZMasterLootDB.history == 6 and not actionButton("DELETE")
        and staleMessages[#staleMessages]:find("History changed", 1, true),
        "a stale individual award confirmation deleted another record")

    resetHistory()
    player = historyPlayerRow("Alice")
    if player.disclosure.label ~= "-" then player.scripts.OnClick(player, "LeftButton") end
    search:SetText("History Sword")
    item = lootRow("History Sword")
    item.deleteButton.scripts.OnClick()
    assert(visibleText("Delete 4 awards for this item (all players)?"),
        "item search did not request confirmation for all players")
    local staleConfirm = actionButton("DELETE").scripts.OnClick
    EZMasterLootDB.history[#EZMasterLootDB.history + 1] = {item = historyLink, recipient = "NewPlayer"}
    local oldPrint, messages = print, {}
    print = function(message) messages[#messages + 1] = message end
    staleConfirm()
    print = oldPrint
    assert(#EZMasterLootDB.history == 7 and not actionButton("DELETE")
        and messages[#messages]:find("History changed", 1, true),
        "a stale confirmation deleted new history or failed to report the change")
    item = lootRow("History Sword")
    item.deleteButton.scripts.OnClick()
    local changedSearchConfirm = actionButton("DELETE").scripts.OnClick
    search:SetText("History Blade")
    print = function(message) messages[#messages + 1] = message end
    changedSearchConfirm()
    print = oldPrint
    assert(#EZMasterLootDB.history == 7 and not actionButton("DELETE"),
        "a stale confirmation survived a search change")
    search:SetText("History Sword")
    item = lootRow("History Sword")
    item.deleteButton.scripts.OnClick()
    assert(visibleText("Delete 5 awards for this item (all players)?"), "updated item count was not confirmed")
    actionButton("DELETE").scripts.OnClick()
    assert(#EZMasterLootDB.history == 2 and not lootRow("History Sword")
        and EZMasterLootDB.history[1].item == otherLink and EZMasterLootDB.history[2].item == otherLink
        and #recentHistoryRows() == 2 and EZMasterLootDB.plusPlayers.alice.count == 9,
        "deleting an item across players did not preserve unrelated awards and standings")
    EZMasterLootDB.history = {
        {item = "Legacy Item", recipient = "Alice"},
        {item = "Legacy Item", recipient = "Bob"},
        {item = "Other Legacy Item", recipient = "Alice"},
    }
    search:SetText("")
    player = historyPlayerRow("Alice")
    if player.disclosure.label ~= "-" then player.scripts.OnClick(player, "LeftButton") end
    item = lootRow("Legacy Item")
    item.deleteButton.scripts.OnClick()
    actionButton("DELETE").scripts.OnClick()
    assert(#EZMasterLootDB.history == 2 and EZMasterLootDB.history[1].recipient == "Bob"
        and EZMasterLootDB.history[2].item == "Other Legacy Item",
        "deleting a legacy item did not preserve other players and items")
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = originalHistory, originalPlus
    search:SetText("")
    EML.Refresh()
end
search:SetText("alice")
actionButton("CLEAR").scripts.OnClick()
assert(#EZMasterLootDB.history == 0 and visibleText("No loot history yet.")
    and #recentHistoryRows() == 0 and visibleText("No recent awards.")
    and search:GetText() == "" and search.placeholder.shown, "clearing history did not reset the view")
EZMasterLootDB.history = historyBeforeViewTest
window.lootTab.scripts.OnClick()
assert(not search.shown and not search:HasFocus(), "history search remained active after leaving history")
SlashCmdList.EZMASTERLOOT("history")
assert(historyPlayerRow("TestPlayerB") and visibleText("LOOT HISTORY"), "/ezml history did not open the history tab")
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

SlashCmdList.EZMASTERLOOT("live")
assert(#EZMasterLootDB.history == 1, "leaving test mode lost history")
function GetNumLootItems() return 1 end
local liveQuality = 3
local oldQualityColors = ITEM_QUALITY_COLORS
ITEM_QUALITY_COLORS = {[3] = {r = 0.2, g = 0.4, b = 0.9}}
function GetLootSlotInfo() return "test-icon", "Live Item", nil, nil, liveQuality end
local liveItemLink
function GetLootSlotLink() return liveItemLink end
function UnitExists(unit) return unit == "target" end
function UnitGUID() return "live-corpse" end
function UnitName() return "Live Boss" end
local liveAwards = 0
function GetMasterLootCandidate(slot, index)
    if slot == 1 and index == 1 then return "LivePlayer" end
end
function GiveMasterLoot() liveAwards = liveAwards + 1 end
do
    local oldParty, oldLootFrame, oldMaster = C_PartyInfo, LootFrame, MasterLooterFrame
    local oldHistory, oldPlayers, oldLink, oldAwards, oldClock, oldPlusEnabled =
        EZMasterLootDB.history, EZMasterLootDB.plusPlayers, liveItemLink, liveAwards, clock, EZMasterLootDB.plusEnabled
    local oldBank, oldConfirm = EZMasterLootDB.bankCharacter, EZMasterLootDB.confirmAwards
    local owner = {}
    liveItemLink = "|cffa335ee|Hitem:19019:0:0:0|h[Live Item]|h|r"
    LootFrame = {selectedLootFrame = owner, selectedSlot = 1, selectedItemLink = liveItemLink}
    MasterLooterFrame = {}
    C_PartyInfo = {GetLootMethod = function() return "master", 0 end}
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    local immediate, synchronous, closeOnClear = false, false, false
    nativeSelectBody = function(id)
        MasterLooterFrame.slot, MasterLooterFrame.candidateId = LootFrame.selectedSlot, id
        if immediate then MasterLooterFrame_GiveMasterLoot() end
    end
    nativeGiveBody = function()
        GiveMasterLoot(MasterLooterFrame.slot, MasterLooterFrame.candidateId)
        if synchronous then
            eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
            if closeOnClear then eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED") end
        end
    end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    window.lootTab.scripts.OnClick()
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 75 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "LivePlayer")
    assert(#EZMasterLootDB.history == 0, "selecting a native recipient recorded an unconfirmed award")
    MasterLooterFrame_GiveMasterLoot()
    assert(#EZMasterLootDB.history == 0, "native award was recorded before its loot slot cleared")
    EZMasterLootDB.bankCharacter, EZMasterLootDB.confirmAwards = "LivePlayer", false
    local pendingCount = liveAwards
    itemButtons(lootRow("Live Item"))[3].scripts.OnClick()
    assert(liveAwards == pendingCount and #EZMasterLootDB.history == 0,
        "addon award bypassed a pending native assignment")
    EZMasterLootDB.bankCharacter, EZMasterLootDB.confirmAwards = oldBank, oldConfirm
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 2)
    assert(#EZMasterLootDB.history == 0, "another cleared slot confirmed a native award")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    local entry = EZMasterLootDB.history[1]
    assert(#EZMasterLootDB.history == 1 and entry.item == liveItemLink and entry.recipient == "LivePlayer"
        and entry.method == "MS" and entry.roll == 75
        and entry.rollHistory and entry.rollHistory.kind == "MS"
        and EZMasterLootDB.plusPlayers.liveplayer.count == 1,
        "native MS assignment lost its item, recipient, roll snapshot, or +1 update")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(#EZMasterLootDB.history == 1, "duplicate slot events duplicated native history")

    immediate, synchronous, closeOnClear = true, true, true
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 87 (1-100)")
    MasterLooterFrame_SelectLootRecipient(1, "LivePlayer")
    assert(#EZMasterLootDB.history == 2 and EZMasterLootDB.history[1].recipient == "LivePlayer"
        and EZMasterLootDB.history[1].roll == 87 and EZMasterLootDB.history[1].method == "MS"
        and EZMasterLootDB.plusPlayers.liveplayer.count == 2,
        "synchronous native MS assignment lost a late roll or +1 after the loot window closed")

    immediate, synchronous, closeOnClear = false, false, false
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 50 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "OtherPlayer")
    MasterLooterFrame_GiveMasterLoot()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(#EZMasterLootDB.history == 3 and EZMasterLootDB.history[1].method == "Assigned"
        and EZMasterLootDB.history[1].recipient == "OtherPlayer" and not EZMasterLootDB.plusPlayers.otherplayer
        and EZMasterLootDB.plusPlayers.liveplayer.count == 2,
        "an MS assignment to a nonparticipant changed standings or was mislabeled")

    EML.StartRoll(1, "OS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 65 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "LivePlayer")
    MasterLooterFrame_GiveMasterLoot()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(#EZMasterLootDB.history == 4 and EZMasterLootDB.history[1].method == "OS"
        and EZMasterLootDB.plusPlayers.liveplayer.count == 2,
        "native OS assignment changed +1 standings or lost its roll method")

    EZMasterLootDB.plusEnabled = false
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 70 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "LivePlayer")
    MasterLooterFrame_GiveMasterLoot()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(#EZMasterLootDB.history == 5 and EZMasterLootDB.history[1].method == "MS"
        and EZMasterLootDB.plusPlayers.liveplayer.count == 2,
        "native MS assignment changed standings while +1 was disabled")
    EZMasterLootDB.plusEnabled = oldPlusEnabled

    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "LivePlayer")
    liveItemLink = "|cffa335ee|Hitem:2:0:0:0|h[Other Item]|h|r"
    MasterLooterFrame_GiveMasterLoot()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(#EZMasterLootDB.history == 5 and EZMasterLootDB.plusPlayers.liveplayer.count == 2,
        "a changed item was recorded as the previous native selection")
    liveItemLink = LootFrame.selectedItemLink
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")

    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "LivePlayer")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    clock = clock + 3
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#EZMasterLootDB.history == 5, "canceled native confirmation created history")

    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "LivePlayer")
    MasterLooterFrame_GiveMasterLoot()
    local messages, previousPrint = {}, print
    print = function(message) messages[#messages + 1] = message end
    clock = clock + 11
    eventFrame.scripts.OnUpdate(eventFrame)
    print = previousPrint
    assert(#EZMasterLootDB.history == 5 and messages[1] and messages[1]:find("Could not confirm", 1, true),
        "timed-out native award was recorded or not reported")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    assert(nativeHookCounts.MasterLooterFrame_SelectLootRecipient == 1
        and nativeHookCounts.MasterLooterFrame_GiveMasterLoot == 1,
        "native assignment hooks were registered more than once")
    nativeSelectBody, nativeGiveBody = nil, nil
    C_PartyInfo, LootFrame, MasterLooterFrame, liveItemLink = oldParty, oldLootFrame, oldMaster, oldLink
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers, liveAwards, clock =
        oldHistory, oldPlayers, oldAwards, oldClock
end
do
    local oldParty, oldLootFrame = C_PartyInfo, LootFrame
    local oldBank, oldDE, oldHistory, oldConfirm = EZMasterLootDB.bankCharacter,
        EZMasterLootDB.disenchanterCharacter, EZMasterLootDB.history, EZMasterLootDB.confirmAwards
    local oldAwards, oldLink, oldClock = liveAwards, liveItemLink, clock
    local owner = {}
    liveItemLink = "|cffa335ee|Hitem:19019:0:0:0|h[Live Item]|h|r"
    LootFrame = {selectedLootFrame = owner, selectedSlot = 1, selectedItemLink = liveItemLink}
    C_PartyInfo = {GetLootMethod = function() return "master", 0 end}
    EZMasterLootDB.bankCharacter, EZMasterLootDB.disenchanterCharacter = "LivePlayer", "LivePlayer"
    EZMasterLootDB.history, EZMasterLootDB.confirmAwards = {}, true
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    local function buildMenu(menuOwner)
        local root = {buttons = {["Assign Loot"] = true, ["Request Roll"] = true}, labels = {}}
        function root:CreateDivider() self.divider = true end
        function root:CreateButton(label, callback)
            local name = label:match("^|cff%x%x%x%x%x%x(.-)|r$") or label
            self.buttons[name], self.labels[name] = callback, label
        end
        menuModifiers.MENU_GROUP_LOOT(menuOwner, root)
        return root
    end
    local root = buildMenu(owner)
    assert(root.divider and root.buttons["Assign Loot"] and root.buttons["Request Roll"]
        and root.buttons.MS and root.buttons.OS and root.buttons.BANK and root.buttons.DE,
        "default master-loot menu did not retain Blizzard entries and add addon actions")
    assert(root.labels.MS == "|cff80d999MS|r" and root.labels.OS == "|cff87baedOS|r"
        and root.labels.BANK == "|cffffc76eBANK|r" and root.labels.DE == "|cffc9a3e8DE|r",
        "default master-loot addon actions did not use their matching button colors")
    assert(not buildMenu({}).buttons.MS, "addon actions appeared in an unrelated menu")
    C_PartyInfo.GetLootMethod = function() return "group", 0 end
    assert(not buildMenu(owner).buttons.MS, "addon actions appeared without master-loot authority")
    C_PartyInfo.GetLootMethod = function() return "master", 0 end
    settings.showOnLootButton.scripts.OnClick()
    settings.showOnMenuRollButton.scripts.OnClick()
    assert(not EZMasterLootDB.showOnMenuRoll and settings.showOnMenuRollButton.text.label == "OFF",
        "opening on default-menu rolls could not be disabled")
    window:Hide()
    root.buttons.MS()
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "HiddenMenuRoller rolls 75 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    assert(not window.shown, "default-menu MS opened the window while the setting was disabled")
    root = buildMenu(owner)
    root.buttons.OS()
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "HiddenMenuRoller rolls 65 (1-100)")
    assert(not window.shown, "default-menu OS opened the window while the setting was disabled")
    clock = clock + EZMasterLootDB.rollSeconds
    eventFrame.scripts.OnUpdate(eventFrame)
    SlashCmdList.EZMASTERLOOT("")
    window.lootTab.scripts.OnClick()
    assert(window.shown and visibleText("OFF SPEC") and visibleText("ROLL COMPLETE")
        and rollRow("HiddenMenuRoller") and rollRow("HiddenMenuRoller").score.label == "65",
        "hidden default-menu roll did not collect, finish, and retain its result")
    root = buildMenu(owner)
    root.buttons.MS()
    assert(window.shown and visibleText("MAIN SPEC") and not rollRow("HiddenMenuRoller"),
        "disabled auto-opening hid an already open window or stopped roll restart")
    actionButton("RESET").scripts.OnClick()
    settings.showOnMenuRollButton.scripts.OnClick()
    settings.showOnLootButton.scripts.OnClick()
    window:Hide()
    root = buildMenu(owner)
    root.buttons.MS()
    assert(window.shown and visibleText("MS") and actionButton("RESET"),
        "enabled default-menu roll did not open the window")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "MenuRoller rolls 75 (1-100)")
    root = buildMenu(owner)
    root.buttons.OS()
    assert(not rollRow("MenuRoller") and visibleText("OFF SPEC") and visibleText("ACTIVE ROLL"),
        "default menu did not restart the active roll with the selected type")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "MenuRoller rolls 65 (1-100)")
    clock = clock + EZMasterLootDB.rollSeconds
    eventFrame.scripts.OnUpdate(eventFrame)
    root = buildMenu(owner)
    root.buttons.MS()
    assert(not rollRow("MenuRoller") and visibleText("MAIN SPEC") and visibleText("ACTIVE ROLL"),
        "default menu did not restart a completed, undistributed roll")
    actionButton("RESET").scripts.OnClick()
    root = buildMenu(owner)
    root.buttons.OS()
    assert(visibleText("OS") and actionButton("RESET"), "default menu did not start an OS roll")
    actionButton("RESET").scripts.OnClick()
    settings.showOnMenuRollButton.scripts.OnClick()
    window:Hide()
    root = buildMenu(owner)
    root.buttons.BANK()
    local dialog = window.awardConfirmation
    assert(window.shown and dialog and dialog.shown and liveAwards == oldAwards,
        "BANK did not open the window and request award confirmation")
    dialog.cancel.scripts.OnClick()
    root.buttons.BANK()
    dialog.confirm.scripts.OnClick()
    assert(liveAwards == oldAwards + 1 and EZMasterLootDB.history[1].method == "Bank",
        "default menu BANK did not use the normal award and history flow")
    window:Hide()
    root.buttons.DE()
    assert(window.shown and dialog.shown and liveAwards == oldAwards + 1,
        "DE did not open the window and request award confirmation")
    dialog.confirm.scripts.OnClick()
    assert(liveAwards == oldAwards + 2 and #EZMasterLootDB.history == 2
        and EZMasterLootDB.history[1].method == "Disenchant",
        "default menu DE did not use the normal award and history flow")
    settings.showOnMenuRollButton.scripts.OnClick()
    root = buildMenu(owner)
    root.buttons.BANK()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CHANGED", 1)
    dialog.confirm.scripts.OnClick()
    assert(liveAwards == oldAwards + 2, "changed loot bypassed native menu award confirmation")
    root = buildMenu(owner)
    local changed = root.buttons.BANK
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CHANGED", 1)
    changed()
    assert(not dialog.shown and liveAwards == oldAwards + 2, "changed loot did not invalidate the menu")
    root = buildMenu(owner)
    local stale = root.buttons.BANK
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    stale()
    assert(not dialog.shown and liveAwards == oldAwards + 2, "stale menu action awarded changed loot")
    root = buildMenu(owner)
    LootFrame.selectedSlot = 2
    root.buttons.BANK()
    assert(not dialog.shown and liveAwards == oldAwards + 2, "menu action used a different selected slot")
    LootFrame.selectedSlot = 1
    root = buildMenu(owner)
    liveItemLink = "|cffa335ee|Hitem:2:0:0:0|h[Other Item]|h|r"
    root.buttons.BANK()
    assert(not dialog.shown and liveAwards == oldAwards + 2, "menu action used a replaced item")
    liveItemLink = LootFrame.selectedItemLink
    root = buildMenu(owner)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    root.buttons.BANK()
    assert(not dialog.shown and liveAwards == oldAwards + 2, "menu action survived a new loot session")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    C_PartyInfo, LootFrame, liveItemLink, liveAwards, clock = oldParty, oldLootFrame, oldLink, oldAwards, oldClock
    EZMasterLootDB.bankCharacter, EZMasterLootDB.disenchanterCharacter = oldBank, oldDE
    EZMasterLootDB.history, EZMasterLootDB.confirmAwards = oldHistory, oldConfirm
end
do
    local oldParty, oldClock, oldPlayers = C_PartyInfo, clock, EZMasterLootDB.plusPlayers
    EZMasterLootDB.plusPlayers = {}
    C_PartyInfo = {GetLootMethod = function() return "master", 0 end}
    window.lootTab.scripts.OnClick()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown and lootRow("Live Item"), "eligible loot did not open the window")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    assert(not window.shown, "window stayed open with the setting disabled")

    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "ClosedRoller rolls 75 (1-100)")
    clock = clock + EZMasterLootDB.rollSeconds
    eventFrame.scripts.OnUpdate(eventFrame)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    assert(not window.shown, "a completed roll kept the window open by default")
    SlashCmdList.EZMASTERLOOT("")
    window.lootTab.scripts.OnClick()
    assert(rollRow("ClosedRoller") and visibleText("ROLL COMPLETE"),
        "closing the window discarded a completed roll")
    SlashCmdList.EZMASTERLOOT("clear")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "OS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "IneligibleRoller rolls 55 (1-100)")
    C_PartyInfo.GetLootMethod = function() return "group", 0 end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    assert(not window.shown, "ineligible loot kept the window open with a retained roll")
    SlashCmdList.EZMASTERLOOT("")
    assert(rollRow("IneligibleRoller"), "ineligible loot discarded the retained roll")
    SlashCmdList.EZMASTERLOOT("clear")
    C_PartyInfo.GetLootMethod = function() return "master", 0 end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    settings.keepOpenButton.scripts.OnClick()
    assert(EZMasterLootDB.keepOpenAfterLoot and settings.keepOpenButton.text.label == "OFF",
        "automatic closing could not be disabled")
    eventFrame.scripts.OnEvent(eventFrame, "PLAYER_LOGIN")
    assert(EZMasterLootDB.keepOpenAfterLoot, "initialization overwrote the saved keep-open setting")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown and lootRow("Live Item"), "eligible loot did not populate the open window")
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "KeptRoller rolls 70 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    assert(window.shown and rollRow("KeptRoller") and not rollButton(rollRow("KeptRoller"), "GIVE"),
        "keep-open did not preserve the window and detached active roll")
    clock = clock + EZMasterLootDB.rollSeconds
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(window.shown and rollRow("KeptRoller") and visibleText("ROLL COMPLETE"),
        "keep-open did not preserve the window when the detached roll completed")
    SlashCmdList.EZMASTERLOOT("clear")
    assert(window.shown and not lootRow("Live Item") and visibleText("No lootable items currently detected. Open a loot window."),
        "closing loot did not keep the window open and clear the old items")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown and lootRow("Live Item"), "next loot did not repopulate the window")
    C_PartyInfo.GetLootMethod = function() return "group", 0 end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown and not lootRow("Live Item"), "ineligible loot closed the window or left stale items")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    C_PartyInfo.GetLootMethod = function() return "master", 0 end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    window.closeButton.scripts.OnClick()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    assert(not window.shown, "closing loot reopened a manually closed window")
    if settings.shown then settings:Hide() end
    window.settingsButton.scripts.OnClick()
    assert(settings.keepOpenButton.text.label == "OFF", "automatic closing did not persist when reopening settings")
    settings.keepOpenButton.scripts.OnClick()
    assert(not EZMasterLootDB.keepOpenAfterLoot and settings.keepOpenButton.text.label == "ON",
        "automatic closing could not be enabled")
    settings.closeButton.scripts.OnClick()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    assert(not window.shown, "disabling keep-open did not restore automatic closing")
    C_PartyInfo, clock, EZMasterLootDB.plusPlayers = oldParty, oldClock, oldPlayers
end
do
    local original = {party = C_PartyInfo, lootFrame = LootFrame, master = MasterLooterFrame,
        link = liveItemLink, history = EZMasterLootDB.history, plus = EZMasterLootDB.plusPlayers}
    local owner = {}
    liveItemLink = "|cffa335ee|Hitem:19019:0:0:0|h[Live Item]|h|r"
    C_PartyInfo = {GetLootMethod = function() return "master", 0 end}
    LootFrame = {selectedLootFrame = owner, selectedSlot = 1, selectedItemLink = liveItemLink}
    MasterLooterFrame = {}
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    settings.showOnLootButton.scripts.OnClick()
    assert(not EZMasterLootDB.showOnLoot and settings.showOnLootButton.text.label == "OFF",
        "automatic loot opening could not be disabled")
    eventFrame.scripts.OnEvent(eventFrame, "PLAYER_LOGIN")
    assert(not EZMasterLootDB.showOnLoot, "initialization overwrote the saved show-on-loot setting")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    assert(not window.shown, "loot automatically opened the window while the setting was disabled")
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "HiddenRoller rolls 80 (1-100)")
    nativeSelectBody = function(id)
        MasterLooterFrame.slot, MasterLooterFrame.candidateId = LootFrame.selectedSlot, id
    end
    nativeGiveBody = function() end
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "HiddenRoller")
    MasterLooterFrame_GiveMasterLoot()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(not window.shown and #EZMasterLootDB.history == 1
        and EZMasterLootDB.history[1].recipient == "HiddenRoller"
        and EZMasterLootDB.plusPlayers.hiddenroller.count == 1,
        "hidden window stopped native award history or +1 tracking")
    SlashCmdList.EZMASTERLOOT("")
    window.lootTab.scripts.OnClick()
    assert(window.shown and lootRow("Live Item"), "manual opening did not show current loot")
    settings.keepOpenButton.scripts.OnClick()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    assert(window.shown and not lootRow("Live Item"),
        "keep-open setting did not preserve a manually opened window")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown and lootRow("Live Item"), "an already open window did not update for new loot")
    window.closeButton.scripts.OnClick()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    assert(not window.shown, "disabled auto-opening reopened a manually closed window")
    settings.keepOpenButton.scripts.OnClick()

    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    local root = {buttons = {}}
    function root:CreateDivider() end
    function root:CreateButton(label, callback)
        self.buttons[label:match("^|cff%x%x%x%x%x%x(.-)|r$")] = callback
    end
    menuModifiers.MENU_GROUP_LOOT(owner, root)
    root.buttons.OS()
    assert(window.shown and visibleText("OFF SPEC"),
        "explicit native menu action did not open the addon with auto-opening disabled")
    SlashCmdList.EZMASTERLOOT("clear")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    SlashCmdList.EZMASTERLOOT("test")
    assert(window.shown and visibleText("TEST MODE"), "test mode did not explicitly open the window")
    SlashCmdList.EZMASTERLOOT("live")
    if settings.shown then settings:Hide() end
    EML.ToggleSettings()
    assert(settings.showOnLootButton.text.label == "OFF", "settings did not restore show-on-loot state")
    settings.showOnLootButton.scripts.OnClick()
    assert(EZMasterLootDB.showOnLoot and settings.showOnLootButton.text.label == "ON",
        "automatic loot opening could not be re-enabled")
    settings:Hide()
    window:Hide()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown, "re-enabling automatic loot opening did not restore existing behavior")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    nativeSelectBody, nativeGiveBody = nil, nil
    C_PartyInfo, LootFrame, MasterLooterFrame, liveItemLink =
        original.party, original.lootFrame, original.master, original.link
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = original.history, original.plus
end
do
    local original = {guid = UnitGUID, name = UnitName, exists = UnitExists, secret = issecretvalue,
        party = C_PartyInfo, unit = UnitIsUnit, print = print}
    local restricted, messages = {}, {}
    issecretvalue = function(value) return value == restricted end
    UnitGUID = function() error("loot sessions must not use a target GUID") end
    UnitName = function(unit) if unit == "target" then return restricted end return "Live Boss" end
    UnitIsUnit = function() return false end
    C_PartyInfo = {GetLootMethod = function() return 2, 0, 1 end}
    print = function(message) messages[#messages + 1] = message end

    SlashCmdList.EZMASTERLOOT("test")
    named.EZMasterLootFrame.lootTab.scripts.OnClick()
    SlashCmdList.EZMASTERLOOT("live")
    assert(lootRow("Live Item"), "switching to live mode failed with a restricted target")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    EML.StartRoll(1, "MS")
    assert(visibleText("ACTIVE ROLL"), "loot session did not allow a live roll")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown and lootRow("Live Item") and visibleText("ACTIVE ROLL"),
        "consecutive loot events lost the current loot session")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", restricted)
    assert(visibleText("ACTIVE ROLL") and messages[#messages]:find("loot slot is restricted", 1, true),
        "restricted cleared slot did not preserve the roll and report the restriction")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    SlashCmdList.EZMASTERLOOT("clear")

    UnitExists = function() return false end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "MS")
    assert(window.shown and lootRow("Live Item") and visibleText("ACTIVE ROLL"),
        "loot without a selected target did not support rolling")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    SlashCmdList.EZMASTERLOOT("clear")
    UnitGUID, UnitName, UnitExists, issecretvalue = original.guid, original.name, original.exists, original.secret
    C_PartyInfo, UnitIsUnit, print = original.party, original.unit, original.print
end
do
    local original = {count = GetNumLootItems, info = GetLootSlotInfo, link = GetLootSlotLink,
        source = GetLootSourceInfo, party = C_PartyInfo, unit = UnitIsUnit, secret = issecretvalue,
        give = GiveMasterLoot, candidates = GetMasterLootCandidate, confirm = EZMasterLootDB.confirmAwards,
        history = EZMasterLootDB.history, plus = EZMasterLootDB.plusPlayers,
        clock = clock, seconds = EZMasterLootDB.rollSeconds}
    local sword = "|cffa335ee|Hitem:100:0:0:0|h[Roll Sword]|h|r"
    local other = "|cff0070dd|Hitem:200:0:0:0|h[Other Item]|h|r"
    local drops = {
        {name = "Roll Sword", link = sword, source = "corpse-A"},
        {name = "Other Item", link = other, source = "corpse-A"},
    }
    GetNumLootItems = function() return #drops end
    GetLootSlotInfo = function(slot) return "test-icon", drops[slot].name, nil, nil, 3 end
    GetLootSlotLink = function(slot) return drops[slot].link end
    GetLootSourceInfo = function(slot) return drops[slot].source, 1 end
    C_PartyInfo = {GetLootMethod = function() return "master", 0 end}
    UnitIsUnit = function() return true end
    local awards, candidate = {}, "Third"
    GetMasterLootCandidate = function(_, index) if index == 1 then return candidate end end
    GiveMasterLoot = function(slot, index) awards[#awards + 1] = {slot = slot, index = index} end
    EZMasterLootDB.confirmAwards, EZMasterLootDB.history, EZMasterLootDB.plusPlayers = false, {}, {}
    EZMasterLootDB.rollSeconds = 10
    clock = 0
    SlashCmdList.EZMASTERLOOT("test")
    SlashCmdList.EZMASTERLOOT("live")
    window.lootTab.scripts.OnClick()
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 70 (1-100)")
    local staleGive = rollButton(rollRow("First"), "GIVE").scripts.OnClick
    lootRow("Other Item").scripts.OnClick(lootRow("Other Item"), "LeftButton")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-100)")
    assert(rollRow("Second"), "changing selected items stopped live roll tracking")
    drops = {}
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Third rolls 90 (1-100)")
    assert(not window.shown, "closing loot with an active roll did not close the window")
    clock = 5
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(not window.shown, "the running roll reopened the closed window")
    assert(named.EZMasterLootActiveRollBar.shown and named.EZMasterLootActiveRollBar.row.shown
        and named.EZMasterLootActiveRollBar.row.item.label:find("Roll Sword", 1, true)
        and named.EZMasterLootActiveRollBar.row.timer.label == "5s"
        and named.EZMasterLootActiveRollBar.row.leader.label == "Lead: Third (90)",
        "active-roll bar did not track live rolls after looting closed")
    SlashCmdList.EZMASTERLOOT("")
    assert(window.shown and rollRow("Third") and not rollButton(rollRow("First"), "GIVE"),
        "a hidden roll lost entries or allowed an unlinked award")
    assert(isVisible(rollRow("Third").deleteButton),
        "unlinked roll entry did not retain its trash control")
    staleGive()
    assert(#awards == 0, "a stale award button awarded loot after closing the corpse")
    assert(visibleText("ACTIVE ROLL - 5s"), "the roll timer stopped while loot was closed")

    drops = {{name = "Roll Sword", link = sword, source = "corpse-B"}}
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    lootRow("Roll Sword").scripts.OnClick(lootRow("Roll Sword"), "LeftButton")
    assert(not rollButton(rollRow("First"), "GIVE") and not actionButton("ATTACH ROLL"),
        "a matching item on a different known corpse was attachable")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    drops = {
        {name = "Other Item", link = other, source = "corpse-A"},
        {name = "Roll Sword", link = sword, source = "corpse-A"},
    }
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(rollRow("First") and rollRow("Third") and rollButton(rollRow("First"), "GIVE"),
        "reopening the original corpse did not restore the roll at its new slot")
    staleGive()
    assert(#awards == 0, "a stale award control survived reattachment")
    clock = 10
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(visibleText("ROLL COMPLETE") and rollRow("Third"), "reopened roll did not finish normally")
    assert(not named.EZMasterLootActiveRollBar.row.shown, "finished live roll remained on the active-roll bar")
    rollButton(rollRow("Third"), "GIVE").scripts.OnClick()
    assert(#awards == 1 and awards[1].slot == 2 and awards[1].index == 1,
        "reattached roll did not award the verified current slot")
    drops[2] = nil
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 2)
    assert(EZMasterLootDB.plusPlayers.third.count == 1, "reattached MS award was not confirmed")

    local restricted = {}
    issecretvalue = function(value) return value == restricted end
    drops = {{name = "Roll Sword", link = sword, source = restricted}}
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "OS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Manual rolls 55 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(rollRow("Manual") and not rollButton(rollRow("Manual"), "GIVE"),
        "a restricted source was attached without confirmation")
    lootRow("Roll Sword").scripts.OnClick(lootRow("Roll Sword"), "LeftButton")
    actionButton("ATTACH ROLL").scripts.OnClick()
    local staleConfirm = actionButton("CONFIRM ATTACH").scripts.OnClick
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    staleConfirm()
    assert(not rollButton(rollRow("Manual"), "GIVE"), "stale confirmation attached a different loot window")
    lootRow("Roll Sword").scripts.OnClick(lootRow("Roll Sword"), "LeftButton")
    actionButton("ATTACH ROLL").scripts.OnClick()
    actionButton("CONFIRM ATTACH").scripts.OnClick()
    assert(rollButton(rollRow("Manual"), "GIVE"), "confirming the matching item did not enable awards")
    candidate = "Manual"
    rollButton(rollRow("Manual"), "GIVE").scripts.OnClick()
    assert(#awards == 2 and awards[2].slot == 1 and awards[2].index == 1,
        "manually confirmed roll did not award the selected slot")

    drops = {
        {name = "Roll Sword", link = sword, source = "corpse-C"},
        {name = "Roll Sword", link = sword, source = "corpse-C"},
    }
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Duplicate rolls 75 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    drops = {{name = "Roll Sword", link = sword, source = "corpse-C"}}
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(rollRow("Duplicate") and not rollButton(rollRow("Duplicate"), "GIVE"),
        "an ambiguous duplicate was automatically attached")
    SlashCmdList.EZMASTERLOOT("clear")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    drops = {
        {name = "Other Item", link = other, source = "corpse-D"},
        {name = "Roll Sword", link = sword, source = "corpse-D"},
    }
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(2, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Compacted rolls 60 (1-100)")
    drops = {{name = "Roll Sword", link = sword, source = "corpse-D"}}
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(rollRow("Compacted") and rollButton(rollRow("Compacted"), "GIVE"),
        "clearing an unrelated slot lost the roll when loot slots moved")
    candidate = "Compacted"
    rollButton(rollRow("Compacted"), "GIVE").scripts.OnClick()
    assert(#awards == 3 and awards[3].slot == 1, "moved loot was awarded from the wrong slot")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    drops = {
        {name = "Roll Sword", link = sword, source = "corpse-E"},
        {name = "Other Item", link = other, source = "corpse-E"},
    }
    clock, EZMasterLootDB.rollSeconds = 100, 5
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Alpha rolls 80 (1-100)")
    EML.StartRoll(2, "OS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "StillFirst rolls 70 (1-100)")
    assert(rollRow("Alpha") and rollRow("StillFirst") and not rollRow("Beta"),
        "starting another roll interrupted the current timer")
    clock = 105
    eventFrame.scripts.OnUpdate(eventFrame)
    EML.StartRoll(2, "OS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Beta rolls 90 (1-100)")
    assert(rollRow("Alpha") and rollRow("Beta") and visibleText("ROLL COMPLETE") and visibleText("ACTIVE ROLL"),
        "starting the next roll discarded completed results")
    SlashCmdList.EZMASTERLOOT("test")
    assert(rollRow("Alpha") and rollRow("Beta") and not visibleText("Thunderfury"),
        "changing modes discarded retained results")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "WhileClosed rolls 85 (1-100)")
    drops = {
        {name = "Other Item", link = other, source = "corpse-E"},
        {name = "Roll Sword", link = sword, source = "corpse-E"},
    }
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(rollRow("Alpha") and rollRow("Beta") and rollRow("WhileClosed")
        and rollButton(rollRow("Alpha"), "GIVE") and rollButton(rollRow("Beta"), "GIVE"),
        "reopening the corpse did not reattach both roll results")
    candidate = "Alpha"
    local oldAlphaGive = rollButton(rollRow("Alpha"), "GIVE").scripts.OnClick
    oldAlphaGive()
    assert(#awards == 4 and awards[4].slot == 2 and rollRow("Alpha") and rollRow("Beta"),
        "the completed roll was discarded before its slot cleared")
    drops[2] = nil
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 2)
    assert(not rollRow("Alpha") and rollRow("Beta"),
        "distributing one item cleared a different roll")
    oldAlphaGive()
    assert(#awards == 4, "a stale button awarded a retained roll twice")
    actionButton("RESET").scripts.OnClick()
    assert(not rollRow("Beta"), "reset did not remove the remaining roll")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    drops = {
        {name = "Roll Sword", link = sword, source = "corpse-F"},
        {name = "Other Item", link = other, source = "corpse-F"},
    }
    clock = 200
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "ResetFirst rolls 70 (1-100)")
    clock = 205
    eventFrame.scripts.OnUpdate(eventFrame)
    EML.StartRoll(2, "OS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "KeepSecond rolls 90 (1-100)")
    actionButton("RESET").scripts.OnClick()
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "AfterReset rolls 80 (1-100)")
    assert(not rollRow("ResetFirst") and rollRow("KeepSecond") and rollRow("AfterReset"),
        "resetting a completed roll stopped a different active roll")
    actionButton("RESET").scripts.OnClick()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    drops = {
        {name = "Roll Sword", link = sword},
        {name = "Roll Sword", link = sword},
    }
    clock = 300
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "DuplicateOne rolls 60 (1-100)")
    clock = 305
    eventFrame.scripts.OnUpdate(eventFrame)
    EML.StartRoll(2, "OS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "DuplicateTwo rolls 70 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(not rollButton(rollRow("DuplicateOne"), "GIVE") and not rollButton(rollRow("DuplicateTwo"), "GIVE"),
        "ambiguous retained rolls attached automatically")
    local function matchingRows(unlinked)
        local rows = {}
        for _, frame in ipairs(frames) do
            if frame.kind == "Button" and frame.selection and frame.trackingLabel and isVisible(frame)
                and frame.text.label:find("Roll Sword", 1, true) and frame.trackingLabel.shown == unlinked then
                rows[#rows + 1] = frame
            end
        end
        table.sort(rows, function(a, b) return a.point[3] > b.point[3] end)
        return rows
    end
    local actual, unlinked = matchingRows(false), matchingRows(true)
    assert(#actual == 2 and #unlinked == 2, "duplicate roll rows were not displayed separately")
    actual[1].scripts.OnClick(actual[1], "LeftButton")
    itemButtons(matchingRows(true)[1])[1].scripts.OnClick()
    itemButtons(matchingRows(true)[1])[1].scripts.OnClick()
    assert(rollButton(rollRow("DuplicateOne"), "GIVE") and not rollButton(rollRow("DuplicateTwo"), "GIVE"),
        "confirming one duplicate attached the wrong roll")
    assert(not actionButton("ATTACH ROLL"), "a second roll could attach to an occupied slot")
    actual = matchingRows(false)
    actual[2].scripts.OnClick(actual[2], "LeftButton")
    itemButtons(matchingRows(true)[1])[1].scripts.OnClick()
    itemButtons(matchingRows(true)[1])[1].scripts.OnClick()
    assert(rollButton(rollRow("DuplicateOne"), "GIVE") and rollButton(rollRow("DuplicateTwo"), "GIVE"),
        "duplicate rolls could not be attached to distinct slots")
    actionButton("RESET").scripts.OnClick()
    actionButton("RESET").scripts.OnClick()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    GetNumLootItems, GetLootSlotInfo, GetLootSlotLink = original.count, original.info, original.link
    GetLootSourceInfo, C_PartyInfo, UnitIsUnit, issecretvalue = original.source, original.party, original.unit, original.secret
    GiveMasterLoot, GetMasterLootCandidate = original.give, original.candidates
    EZMasterLootDB.confirmAwards, EZMasterLootDB.history, EZMasterLootDB.plusPlayers = original.confirm, original.history, original.plus
    clock, EZMasterLootDB.rollSeconds = original.clock, original.seconds
end

do
    local oldHistory, oldConfirm, oldClock = EZMasterLootDB.history, EZMasterLootDB.confirmAwards, clock
    EZMasterLootDB.history, EZMasterLootDB.confirmAwards, clock = {}, false, 1000
    SlashCmdList.EZMASTERLOOT("test")
    window.lootTab.scripts.OnClick()
    local function coreCount()
        local count = 0
        for _, frame in ipairs(frames) do
            if frame.kind == "Button" and frame.selection and isVisible(frame)
                and frame.text.label:find("Fiery Core", 1, true) then count = count + 1 end
        end
        return count
    end
    assert(coreCount() == 2, "test mode did not provide two identical drops")
    EML.StartRoll(-3, "MS")
    clock = clock + EZMasterLootDB.rollSeconds
    eventFrame.scripts.OnUpdate(eventFrame)
    EML.StartRoll(-4, "OS")
    assert(coreCount() == 2 and #EZMasterLootDB.history == 0 and visibleText("OFF SPEC")
        and visibleText("ACTIVE ROLL"), "test mode could not restart an undistributed completed roll")
    SlashCmdList.EZMASTERLOOT("clear")
    EML.StartRoll(-3, "MS")
    clock = clock + EZMasterLootDB.rollSeconds
    eventFrame.scripts.OnUpdate(eventFrame)
    local staleGive = rollButton(rollRow("TestPlayerA"), "GIVE").scripts.OnClick
    staleGive()
    assert(coreCount() == 1 and #EZMasterLootDB.history == 1 and rollRow("TestPlayerB")
        and rollButton(rollRow("TestPlayerA"), "WON") and rollButton(rollRow("TestPlayerB"), "GIVE")
        and visibleText("NEXT:"),
        "first simulated award did not retain the roll and mark its winner")
    staleGive()
    assert(coreCount() == 1 and #EZMasterLootDB.history == 1,
        "stale simulated award distributed the same copy twice")
    rollButton(rollRow("TestPlayerB"), "GIVE").scripts.OnClick()
    assert(coreCount() == 0 and not rollRow("TestPlayerA") and #EZMasterLootDB.history == 2
        and EZMasterLootDB.history[1].recipient == "TestPlayerB"
        and EZMasterLootDB.history[2].recipient == "TestPlayerA"
        and #EZMasterLootDB.history[1].rollHistory.entries == 4,
        "second simulated award did not clear the roll or preserve history")
    window.plusTab.scripts.OnClick()
    assert(statusRow("TestPlayerA").plus.label == "+1" and statusRow("TestPlayerB").plus.label == "+1",
        "simulated duplicate MS awards did not update both standings")
    SlashCmdList.EZMASTERLOOT("live")
    EZMasterLootDB.history, EZMasterLootDB.confirmAwards, clock = oldHistory, oldConfirm, oldClock
end

do
    local original = {count = GetNumLootItems, info = GetLootSlotInfo, link = GetLootSlotLink,
        source = GetLootSourceInfo, party = C_PartyInfo, unit = UnitIsUnit, give = GiveMasterLoot,
        candidates = GetMasterLootCandidate, lootFrame = LootFrame, master = MasterLooterFrame,
        history = EZMasterLootDB.history, plus = EZMasterLootDB.plusPlayers,
        confirm = EZMasterLootDB.confirmAwards, seconds = EZMasterLootDB.rollSeconds, clock = clock}
    local link = "|cffa335ee|Hitem:5100:0:0:0|h[Duplicate Sword]|h|r"
    local drops, candidate, awards = {}, "First", {}
    local function resetDrops(firstSource, secondSource)
        drops = {
            {name = "Duplicate Sword", link = link, source = firstSource},
            {name = "Duplicate Sword", link = link, source = secondSource},
        }
    end
    GetNumLootItems = function() return #drops end
    GetLootSlotInfo = function(slot) return "test-icon", drops[slot].name, nil, nil, 3 end
    GetLootSlotLink = function(slot) return drops[slot] and drops[slot].link end
    GetLootSourceInfo = function(slot) return drops[slot].source, 1 end
    GetMasterLootCandidate = function(_, index) if index == 1 then return candidate end end
    GiveMasterLoot = function(slot, index) awards[#awards + 1] = {slot = slot, index = index} end
    C_PartyInfo = {GetLootMethod = function() return "master", 0 end}
    UnitIsUnit = function() return true end
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    EZMasterLootDB.confirmAwards, EZMasterLootDB.rollSeconds, clock = false, 5, 2000
    resetDrops("duplicate-corpse", "duplicate-corpse")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    window.lootTab.scripts.OnClick()
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "OldRoller rolls 65 (1-100)")
    local staleRestartGive = rollButton(rollRow("OldRoller"), "GIVE").scripts.OnClick
    clock = clock + 2
    local restartButton = itemButtons(lootRow("Duplicate Sword"))[2]
    restartButton.scripts.OnEnter(restartButton)
    assert(restartButton.alpha == 1 and GameTooltip.label:find("Restart the current roll", 1, true),
        "the active roll's restart action appeared unavailable")
    restartButton.scripts.OnLeave()
    itemButtons(lootRow("Duplicate Sword"))[2].scripts.OnClick()
    assert(not rollRow("OldRoller") and visibleText("OFF SPEC") and visibleText("ACTIVE ROLL - 5s"),
        "restarting through the addon did not clear entries, switch type, and reset the timer")
    staleRestartGive()
    assert(#awards == 0 and #EZMasterLootDB.history == 0, "a stale award survived a roll restart")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "OldRoller rolls 70 (1-100)")
    assert(rollRow("OldRoller") and rollRow("OldRoller").score.label == "70",
        "a player could not roll again after a restart")
    EML.StartRoll(2, "MS")
    assert(not rollRow("OldRoller") and visibleText("MAIN SPEC") and visibleText("ACTIVE ROLL - 5s"),
        "restarting through a verified matching copy did not restart the shared roll")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "CompletedRoller rolls 90 (1-100)")
    clock = clock + 5
    eventFrame.scripts.OnUpdate(eventFrame)
    local staleCompletedGive = rollButton(rollRow("CompletedRoller"), "GIVE").scripts.OnClick
    local secondItem
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and frame.selection and frame.selection.shown and isVisible(frame)
            and frame.text.label:find("Duplicate Sword", 1, true) then secondItem = frame; break end
    end
    local completedButton = itemButtons(secondItem)[2]
    completedButton.scripts.OnEnter(completedButton)
    assert(completedButton.alpha == 1 and GameTooltip.label:find("Restart the completed roll", 1, true),
        "completed undistributed roll did not offer restart")
    completedButton.scripts.OnLeave()
    completedButton.scripts.OnClick()
    assert(not rollRow("CompletedRoller") and visibleText("OFF SPEC") and visibleText("ACTIVE ROLL - 5s"),
        "completed undistributed roll was not restarted through the addon")
    staleCompletedGive()
    assert(#awards == 0 and #EZMasterLootDB.history == 0, "completed roll's stale award survived restart")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "BoundaryRoller rolls 75 (1-100)")
    clock = clock + 5
    EML.StartRoll(1, "MS")
    assert(not rollRow("BoundaryRoller") and visibleText("MAIN SPEC") and visibleText("ACTIVE ROLL - 5s"),
        "a completed shared roll did not restart from its other verified copy at the deadline")
    SlashCmdList.EZMASTERLOOT("clear")
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-100)")
    clock = clock + 5
    eventFrame.scripts.OnUpdate(eventFrame)
    local firstGive = rollButton(rollRow("First"), "GIVE").scripts.OnClick
    firstGive()
    EML.StartRoll(1, "OS")
    candidate = "Second"
    rollRow("Second").deleteButton.scripts.OnClick()
    rollButton(rollRow("Second"), "GIVE").scripts.OnClick()
    assert(rollRow("First") and rollRow("Second") and visibleText("ROLL COMPLETE")
        and #awards == 1 and #EZMasterLootDB.history == 0
        and EZMasterLootDB.plusPlayers.first.count == 0,
        "an unconfirmed addon award was restarted, changed records, or allowed a second request")
    table.remove(drops, 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(#EZMasterLootDB.history == 1 and EZMasterLootDB.history[1].recipient == "First"
        and EZMasterLootDB.plusPlayers.first.count == 1 and rollButton(rollRow("First"), "WON")
        and rollButton(rollRow("Second"), "GIVE"),
        "first addon award did not retain the remaining copy and confirmed winner")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(rollButton(rollRow("First"), "WON") and rollButton(rollRow("Second"), "GIVE"),
        "the verified remaining copy did not reconnect after reopening the corpse")
    firstGive()
    assert(#awards == 1, "stale addon award was accepted after slot compaction")
    rollButton(rollRow("Second"), "GIVE").scripts.OnClick()
    table.remove(drops, 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(#awards == 2 and awards[2].slot == 1 and #EZMasterLootDB.history == 2
        and EZMasterLootDB.history[1].recipient == "Second"
        and EZMasterLootDB.history[1].method == "MS" and EZMasterLootDB.history[1].roll == 80
        and #EZMasterLootDB.history[1].rollHistory.entries == 2
        and EZMasterLootDB.plusPlayers.second.count == 1 and not rollRow("First"),
        "second addon award did not use the compacted slot, update standings, or clear the roll")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    local owner, synchronous, immediate = {}, false, false
    LootFrame = {selectedLootFrame = owner, selectedSlot = 2, selectedItemLink = link}
    MasterLooterFrame = {}
    nativeSelectBody = function(id)
        MasterLooterFrame.slot, MasterLooterFrame.candidateId = LootFrame.selectedSlot, id
        if immediate then MasterLooterFrame_GiveMasterLoot() end
    end
    nativeGiveBody = function()
        if synchronous then
            local slot = MasterLooterFrame.slot
            table.remove(drops, slot)
            eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", slot)
        end
    end
    resetDrops("native-corpse", "native-corpse")
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-100)")
    clock = clock + 5
    eventFrame.scripts.OnUpdate(eventFrame)
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 2)
    MasterLooterFrame_SelectLootRecipient(1, "Second")
    drops[2].source = "different-native-corpse"
    MasterLooterFrame_GiveMasterLoot()
    assert(#EZMasterLootDB.history == 0 and EZMasterLootDB.plusPlayers.second.count == 0,
        "a native selection with a changed source was credited to the tracked roll")
    drops[2].source = "native-corpse"
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 2)
    MasterLooterFrame_SelectLootRecipient(1, "Second")
    MasterLooterFrame_GiveMasterLoot()
    assert(#EZMasterLootDB.history == 0, "unconfirmed native duplicate award entered history")
    table.remove(drops, 2)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 2)
    assert(#EZMasterLootDB.history == 1 and EZMasterLootDB.history[1].recipient == "Second"
        and EZMasterLootDB.history[1].method == "MS" and EZMasterLootDB.history[1].roll == 80
        and EZMasterLootDB.plusPlayers.second.count == 1 and rollButton(rollRow("Second"), "WON")
        and rollButton(rollRow("First"), "GIVE"),
        "native assignment of the other copy did not retain and credit the shared roll")
    synchronous, immediate = true, true
    LootFrame.selectedSlot = 1
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "First")
    assert(#EZMasterLootDB.history == 2 and EZMasterLootDB.history[1].recipient == "First"
        and EZMasterLootDB.history[1].method == "MS" and EZMasterLootDB.plusPlayers.first.count == 1
        and #EZMasterLootDB.history[1].rollHistory.entries == 2 and not rollRow("Second"),
        "synchronous native duplicate award lost its history, standings, or roll cleanup")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    resetDrops("mixed-corpse", "mixed-corpse")
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    LootFrame.selectedSlot = 2
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 2)
    MasterLooterFrame_SelectLootRecipient(1, "First")
    assert(#EZMasterLootDB.history == 1 and EZMasterLootDB.history[1].recipient == "First"
        and EZMasterLootDB.plusPlayers.first.count == 1 and rollButton(rollRow("First"), "WON")
        and rollButton(rollRow("Second"), "GIVE"),
        "synchronous native first award lost the remaining roll or winner")
    candidate = "Second"
    rollButton(rollRow("Second"), "GIVE").scripts.OnClick()
    table.remove(drops, 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(#EZMasterLootDB.history == 2 and EZMasterLootDB.history[1].recipient == "Second"
        and EZMasterLootDB.plusPlayers.second.count == 1 and not rollRow("First"),
        "an addon award did not complete a roll started with a native assignment")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    resetDrops("bank-corpse", "bank-corpse")
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    local oldBank = EZMasterLootDB.bankCharacter
    EZMasterLootDB.bankCharacter, candidate = "First", "First"
    GiveMasterLoot = function(slot)
        table.remove(drops, slot)
        eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", slot)
    end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-100)")
    local rows = {}
    for _, frame in ipairs(frames) do
        if frame.kind == "Button" and frame.selection and isVisible(frame)
            and frame.text.label:find("Duplicate Sword", 1, true) then rows[#rows + 1] = frame end
    end
    table.sort(rows, function(a, b) return a.point[3] > b.point[3] end)
    rows[2].scripts.OnClick(rows[2], "LeftButton")
    itemButtons(rows[2])[3].scripts.OnClick()
    assert(#EZMasterLootDB.history == 1 and EZMasterLootDB.history[1].item == link
        and EZMasterLootDB.history[1].method == "Bank" and rollButton(rollRow("First"), "WON")
        and rollButton(rollRow("Second"), "GIVE"),
        "synchronous bank assignment lost its item, winner, or remaining roll")
    candidate = "Second"
    rollButton(rollRow("Second"), "GIVE").scripts.OnClick()
    assert(#EZMasterLootDB.history == 2 and EZMasterLootDB.history[1].method == "MS"
        and EZMasterLootDB.plusPlayers.first.count == 0 and EZMasterLootDB.plusPlayers.second.count == 1
        and not rollRow("First"),
        "addon award did not complete the roll after a banked duplicate")
    EZMasterLootDB.bankCharacter = oldBank
    GiveMasterLoot = function(slot, index) awards[#awards + 1] = {slot = slot, index = index} end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    resetDrops("restart-corpse", "restart-corpse")
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    candidate = "First"
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-100)")
    rollButton(rollRow("First"), "GIVE").scripts.OnClick()
    EML.StartRoll(1, "OS")
    assert(rollRow("First") and rollRow("Second") and visibleText("MAIN SPEC"),
        "restarting a roll discarded an unconfirmed award")
    table.remove(drops, 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    EML.StartRoll(1, "OS")
    assert(not rollRow("First") and not rollRow("Second") and visibleText("OFF SPEC"),
        "restarting after the first award did not clear old roll entries")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 99 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 70 (1-100)")
    assert(not rollRow("First") and rollRow("Second") and EZMasterLootDB.plusPlayers.first.count == 1,
        "restarting allowed a previous winner to receive another copy or changed standings")
    clock = clock + 5
    eventFrame.scripts.OnUpdate(eventFrame)
    EML.StartRoll(1, "MS")
    assert(rollRow("Second") and visibleText("OFF SPEC") and visibleText("ROLL COMPLETE")
        and EZMasterLootDB.plusPlayers.first.count == 1,
        "a completed roll restarted after a copy was distributed")
    SlashCmdList.EZMASTERLOOT("clear")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    synchronous, immediate = false, false
    resetDrops("corpse-one", "corpse-two")
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    LootFrame.selectedSlot = 2
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 2)
    MasterLooterFrame_SelectLootRecipient(1, "First")
    MasterLooterFrame_GiveMasterLoot()
    table.remove(drops, 2)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 2)
    assert(EZMasterLootDB.history[1].method == "Assigned" and EZMasterLootDB.plusPlayers.first.count == 0
        and rollButton(rollRow("First"), "GIVE"),
        "a matching item from another corpse was linked to the tracked roll")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    SlashCmdList.EZMASTERLOOT("clear")

    resetDrops(nil, nil)
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    candidate = "First"
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "OS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-100)")
    rollButton(rollRow("First"), "GIVE").scripts.OnClick()
    table.remove(drops, 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(rollRow("Second") and not rollButton(rollRow("Second"), "GIVE"),
        "a duplicate with an unknown source was automatically attached")
    lootRow("Duplicate Sword").scripts.OnClick(lootRow("Duplicate Sword"), "LeftButton")
    actionButton("ATTACH ROLL").scripts.OnClick()
    actionButton("CONFIRM ATTACH").scripts.OnClick()
    assert(rollButton(rollRow("First"), "WON") and rollButton(rollRow("Second"), "GIVE"),
        "manually attaching an uncertain copy lost the first winner")
    candidate = "Second"
    rollButton(rollRow("Second"), "GIVE").scripts.OnClick()
    table.remove(drops, 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(#EZMasterLootDB.history == 2 and EZMasterLootDB.history[1].method == "OS"
        and EZMasterLootDB.plusPlayers.first.count == 0 and EZMasterLootDB.plusPlayers.second.count == 0,
        "OS duplicate awards changed standings or failed to save history")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    resetDrops("os-corpse", "os-corpse")
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    LootFrame.selectedSlot = 2
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "OS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-100)")
    clock = clock + 5
    eventFrame.scripts.OnUpdate(eventFrame)
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 2)
    MasterLooterFrame_SelectLootRecipient(1, "Outsider")
    MasterLooterFrame_GiveMasterLoot()
    EML.StartRoll(1, "MS")
    assert(rollRow("First") and visibleText("OFF SPEC") and visibleText("ROLL COMPLETE")
        and #EZMasterLootDB.history == 0, "a completed roll restarted during a pending native assignment")
    table.remove(drops, 2)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 2)
    assert(EZMasterLootDB.history[1].method == "Assigned" and not EZMasterLootDB.plusPlayers.outsider
        and rollButton(rollRow("First"), "GIVE"),
        "native assignment to a nonparticipant was mislabeled or removed the remaining roll")
    EML.StartRoll(1, "MS")
    assert(rollRow("First") and visibleText("OFF SPEC") and visibleText("ROLL COMPLETE"),
        "a completed roll restarted after a native assignment to a nonparticipant")
    LootFrame.selectedSlot, synchronous, immediate = 1, true, true
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 1)
    MasterLooterFrame_SelectLootRecipient(1, "First")
    assert(#EZMasterLootDB.history == 2 and EZMasterLootDB.history[1].method == "OS"
        and EZMasterLootDB.plusPlayers.first.count == 0 and not rollRow("Second"),
        "native OS assignment changed standings or failed to finish the duplicate roll")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    synchronous, immediate = false, false

    resetDrops(nil, nil)
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    LootFrame.selectedSlot = 2
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "OS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    clock = clock + 5
    eventFrame.scripts.OnUpdate(eventFrame)
    eventFrame.scripts.OnEvent(eventFrame, "OPEN_MASTER_LOOT_LIST", 2)
    MasterLooterFrame_SelectLootRecipient(1, "Outsider")
    MasterLooterFrame_GiveMasterLoot()
    table.remove(drops, 2)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 2)
    EML.StartRoll(1, "MS")
    assert(rollRow("First") and visibleText("OFF SPEC") and visibleText("ROLL COMPLETE")
        and EZMasterLootDB.history[1].method == "Assigned",
        "an ambiguous duplicate assignment incorrectly allowed a completed roll to restart")
    SlashCmdList.EZMASTERLOOT("clear")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    resetDrops("failure-corpse", "failure-corpse")
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    candidate = "First"
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-100)")
    drops[1].source = "different-failure-corpse"
    local priorAwards = #awards
    rollButton(rollRow("First"), "GIVE").scripts.OnClick()
    assert(#awards == priorAwards and #EZMasterLootDB.history == 0,
        "an addon award used a loot slot whose source changed")
    drops[1].source = "failure-corpse"
    EZMasterLootDB.confirmAwards = true
    rollButton(rollRow("First"), "GIVE").scripts.OnClick()
    window.awardConfirmation.cancel.scripts.OnClick()
    assert(#EZMasterLootDB.history == 0 and #drops == 2 and rollButton(rollRow("First"), "GIVE"),
        "canceling a duplicate award changed the roll or history")
    EZMasterLootDB.confirmAwards = false
    GiveMasterLoot = function() error("blocked duplicate") end
    rollButton(rollRow("First"), "GIVE").scripts.OnClick()
    assert(#EZMasterLootDB.history == 0 and rollButton(rollRow("First"), "GIVE"),
        "a failed duplicate award changed history or marked the recipient")
    GiveMasterLoot = function(slot, index) awards[#awards + 1] = {slot = slot, index = index} end
    rollButton(rollRow("First"), "GIVE").scripts.OnClick()
    clock = clock + 11
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#EZMasterLootDB.history == 0 and EZMasterLootDB.plusPlayers.first.count == 0
        and rollRow("First") and not rollButton(rollRow("First"), "GIVE"),
        "timed-out duplicate award changed records or remained linked without verification")
    SlashCmdList.EZMASTERLOOT("clear")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    resetDrops("shift-corpse", "shift-corpse")
    table.insert(drops, 1, {name = "Other Item", link = "|Hitem:5200|h[Other Item]|h", source = "shift-corpse"})
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(2, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    rollButton(rollRow("First"), "GIVE").scripts.OnClick()
    table.remove(drops, 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 2)
    assert(#EZMasterLootDB.history == 0 and EZMasterLootDB.plusPlayers.first.count == 0
        and rollRow("First") and not rollButton(rollRow("First"), "GIVE"),
        "a shifted pending slot was misattributed or kept linked without verification")
    SlashCmdList.EZMASTERLOOT("clear")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    resetDrops(nil, nil)
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = {}, {}
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "First rolls 90 (1-100)")
    clock = clock + 5
    eventFrame.scripts.OnUpdate(eventFrame)
    EML.StartRoll(2, "OS")
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "Second rolls 80 (1-100)")
    candidate = "First"
    rollButton(rollRow("First"), "GIVE").scripts.OnClick()
    table.remove(drops, 1)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(not rollRow("First") and rollRow("Second") and not rollButton(rollRow("Second"), "GIVE"),
        "compaction merged separately started duplicate rolls")
    SlashCmdList.EZMASTERLOOT("clear")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")

    nativeSelectBody, nativeGiveBody = nil, nil
    GetNumLootItems, GetLootSlotInfo, GetLootSlotLink = original.count, original.info, original.link
    GetLootSourceInfo, C_PartyInfo, UnitIsUnit = original.source, original.party, original.unit
    GiveMasterLoot, GetMasterLootCandidate = original.give, original.candidates
    LootFrame, MasterLooterFrame = original.lootFrame, original.master
    EZMasterLootDB.history, EZMasterLootDB.plusPlayers = original.history, original.plus
    EZMasterLootDB.confirmAwards, EZMasterLootDB.rollSeconds, clock = original.confirm, original.seconds, original.clock
end
SlashCmdList.EZMASTERLOOT("test")
named.EZMasterLootFrame.lootTab.scripts.OnClick()
local sampleItem = lootRow("Thunderfury")
function IsShiftKeyDown() return true end
local oldPrint, messages = print, {}
print = function(message) messages[#messages + 1] = message end
sampleItem.scripts.OnClick(sampleItem, "LeftButton")
assert(not sampleItem.selection.shown and messages[#messages]:find("No item link", 1, true),
    "shift-click treated a sample item as a real link")
print = oldPrint
SlashCmdList.EZMASTERLOOT("live")
named.EZMasterLootFrame.lootTab.scripts.OnClick()
local liveItem = lootRow("Live Item")
assert(liveItem.qualityEdge.color[3] == 0.9 and liveItem.qualityEdge.color[1] == 0.2,
    "available item quality was ignored when the item link was missing")
do
    local oldPrint, oldUnitLevel = print, UnitLevel
    print = function() end
    UnitLevel = function() return 60 end
    SlashCmdList.EZMASTERLOOT("debug")
    SlashCmdList.EZMASTERLOOT("lootdebug")
    assert(liveAwards == 0, "a diagnostics command attempted to award real loot")
    print, UnitLevel = oldPrint, oldUnitLevel
end
liveQuality, ITEM_QUALITY_COLORS = nil, oldQualityColors
liveItemLink = "|cffa335ee|Hitem:19019:0:0:0|h[Live Item]|h|r"
local shiftDown, chatOpen, insertedLink = true, true, nil
function IsShiftKeyDown() return shiftDown end
function ChatEdit_InsertLink(link)
    if not chatOpen then return false end
    insertedLink = link
    return true
end
liveItem.scripts.OnClick(liveItem, "LeftButton")
assert(insertedLink == liveItemLink and not liveItem.selection.shown and #itemButtons(liveItem) == 0,
    "shift-click did not link the item without selecting it")
liveItem.scripts.OnClick(liveItem, "RightButton")
assert(not named.EZMasterLootContextMenu and not liveItem.selection.shown,
    "shift-right-click opened a menu or selected the item")
messages = {}
print = function(message) messages[#messages + 1] = message end
insertedLink, chatOpen = nil, false
liveItem.scripts.OnClick(liveItem, "LeftButton")
assert(not insertedLink and not liveItem.selection.shown and messages[#messages]:find("Open a chat input", 1, true),
    "shift-click without open chat did not report the problem")
liveItemLink = nil
liveItem.scripts.OnClick(liveItem, "LeftButton")
assert(not liveItem.selection.shown and messages[#messages]:find("No item link", 1, true),
    "shift-click with no item link did not report the problem")
liveItemLink = "|cffa335ee|Hitem:19019:0:0:0|h[Live Item]|h|r"
local insertLink = ChatEdit_InsertLink
ChatEdit_InsertLink = nil
liveItem.scripts.OnClick(liveItem, "LeftButton")
assert(not liveItem.selection.shown and messages[#messages]:find("Chat linking is unavailable", 1, true),
    "shift-click with no chat API did not report the problem")
ChatEdit_InsertLink, print, shiftDown = insertLink, oldPrint, false
EML.StartRoll(1, "MS")
assert(visibleText("Waiting for rolls"), "empty roll state missing")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 80 (1-100)")
assert(rollRow("LivePlayer"), "live roll was not tracked after leaving test mode")
local liveRow = rollRow("LivePlayer")
local resetLabel = visibleText("RESET")
assert(resetLabel and resetLabel.label == "RESET", "reset button is missing")
local resetButton = resetLabel.parent
liveRow.deleteButton.scripts.OnEnter(liveRow.deleteButton)
local removeColor = liveRow.deleteButton.icon.vertexColor
for channel = 1, 3 do
    assert(resetLabel.textColor[channel] == removeColor[channel]
        and resetButton.background.color[channel] > 0, "reset button is not styled like a destructive action")
end
liveRow.deleteButton.scripts.OnLeave(liveRow.deleteButton)
resetButton.scripts.OnEnter(resetButton)
assert(GameTooltip.label == "End this roll and clear its entries", "reset tooltip is missing")
resetButton.scripts.OnClick()
assert(not visibleText("ACTIVE ROLL") and not rollRow("LivePlayer")
    and liveItem.selection.shown and not liveItem.trackingLabel.shown,
    "reset did not end the roll and keep the item selected")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 80 (1-100)")
assert(not rollRow("LivePlayer"), "reset roll continued tracking new entries")
EML.StartRoll(1, "MS")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 65 (1-100)")
liveRow = rollRow("LivePlayer")
assert(liveRow and liveRow.score.label == "65", "a new first roll was not accepted after reset")
local staleDirectAward = rollButton(liveRow, "GIVE").scripts.OnClick
local staleDirectRemove = liveRow.deleteButton.scripts.OnClick
actionButton("RESET").scripts.OnClick()
EML.StartRoll(1, "OS")
staleDirectAward()
assert(#EZMasterLootDB.history == 1 and liveAwards == 0, "stale roll button awarded loot")
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "LivePlayer rolls 92 (1-100)")
staleDirectRemove()
assert(rollRow("LivePlayer") and rollRow("LivePlayer").score.label == "92",
    "new roll was not accepted or a stale action removed it")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(not lootRow("Live Item").selection.shown and #itemButtons(lootRow("Live Item")) == 0,
    "cleared loot remained selected or showed action buttons")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
local oldUnitIsUnit = UnitIsUnit
UnitIsUnit = function() return false end
C_PartyInfo = {GetLootMethod = function() return 2, 0, 1 end}
eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
assert(window.shown and lootRow("Live Item") and not lootRow("Live Item").selection.shown,
    "raid master looter did not see live loot or selection leaked to a new loot window")
UnitIsUnit = oldUnitIsUnit
C_PartyInfo = {GetLootMethod = function() return "master", 0 end}

local candidateName = "LivePlayer"
function GetMasterLootCandidate(slot, index)
    if slot == 1 and index == 1 then return candidateName end
end
local function roll(name, value)
    eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", name .. " rolls " .. value .. " (1-100)")
end
local function startAndGive(name, value, kind)
    EML.StartRoll(1, kind)
    roll(name, value)
    candidateName = name
    rollButton(rollRow(name), "GIVE").scripts.OnClick()
end
startAndGive("LivePlayer", 100, "MS")
assert(EZMasterLootDB.plusPlayers.liveplayer.count == 0, "MS award counted before confirmation")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
settings.plusEnabledButton.scripts.OnClick()
assert(EZMasterLootDB.plusEnabled and settings.plusEnabledButton.text.label == "ON",
    "+1 setting changed while an MS award was awaiting confirmation")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 2)
assert(EZMasterLootDB.plusPlayers.liveplayer.count == 0, "unrelated loot slot confirmed an award")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(EZMasterLootDB.plusPlayers.liveplayer.count == 1, "MS award was not counted exactly once")
startAndGive("LivePlayer", 90, "MS")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
startAndGive("Challenger", 70, "MS")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(EZMasterLootDB.plusPlayers.liveplayer.count == 2 and EZMasterLootDB.plusPlayers.challenger.count == 1,
    "multiple MS awards did not accumulate separately")

EML.StartRoll(1, "MS")
roll("LivePlayer", 100)
roll("Fresh", 1)
assert(rollRow("Fresh").text.label:find("^1%.") and rollRow("LivePlayer").text.label:find("^2%."),
    "MS rolls did not prioritize the lower +1")

startAndGive("PendingPlayer", 40, "MS")
startAndGive("SecondPlayer", 50, "MS")
assert(EZMasterLootDB.plusPlayers.secondplayer.count == 0, "a second award replaced a pending award")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(EZMasterLootDB.plusPlayers.pendingplayer.count == 1 and EZMasterLootDB.plusPlayers.secondplayer.count == 0,
    "pending award was credited to the wrong player")
startAndGive("TimeoutPlayer", 50, "MS")
clock = 11
eventFrame.scripts.OnUpdate(eventFrame)
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(EZMasterLootDB.plusPlayers.timeoutplayer.count == 0, "timed-out award added +1")
SlashCmdList.EZMASTERLOOT("clear")
do
    local oldSecret, restricted = issecretvalue, {}
    issecretvalue = function(value) return value == restricted end
    startAndGive("RestrictedPlayer", 40, "MS")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", restricted)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(EZMasterLootDB.plusPlayers.restrictedplayer.count == 0,
        "a restricted slot incorrectly confirmed a pending award")
    SlashCmdList.EZMASTERLOOT("clear")
    issecretvalue = oldSecret
end

local giveMasterLoot = GiveMasterLoot
GiveMasterLoot = function() error("blocked") end
local historyBeforeFailedAward = #EZMasterLootDB.history
startAndGive("ErrorPlayer", 50, "MS")
assert(rollRow("ErrorPlayer"), "a failed award discarded the roll")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(EZMasterLootDB.plusPlayers.errorplayer.count == 0 and #EZMasterLootDB.history == historyBeforeFailedAward,
    "failed award added +1 or saved a roll history")
GiveMasterLoot = giveMasterLoot
startAndGive("Unconfirmed", 50, "MS")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(EZMasterLootDB.plusPlayers.unconfirmed.count == 0, "unconfirmed award added +1")
SlashCmdList.EZMASTERLOOT("clear")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
GiveMasterLoot = function()
    liveAwards = liveAwards + 1
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
end
startAndGive("SyncPlayer", 40, "MS")
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(EZMasterLootDB.plusPlayers.syncplayer.count == 1, "synchronous slot clear was missed or counted twice")
assert(EZMasterLootDB.history[1].recipient == "SyncPlayer"
    and EZMasterLootDB.history[1].rollHistory.entries[1].name == "SyncPlayer"
    and EZMasterLootDB.history[1].rollHistory.entries[1].plus == 0,
    "synchronous slot clear changed the saved roll list or pre-award +1")
GiveMasterLoot = giveMasterLoot

do
    local originalHistory = EZMasterLootDB.history
    local originalChat, messages = SendChatMessage, {}
    SendChatMessage = function(message) messages[#messages + 1] = message end
    EZMasterLootDB.history = {}
    window.plusTab.scripts.OnClick()
    local stalePlusAction = rollButton(statusRow("LivePlayer"), "+").scripts.OnClick
    local staleClear = actionButton("CLEAR ALL").scripts.OnClick
    settings.plusEnabledButton.scripts.OnClick()
    assert(not EZMasterLootDB.plusEnabled and not visibleText("MS>OS+1 DISABLED")
        and visibleText("Enable MS>OS+1 in Settings to use saved records.")
        and not statusRow("LivePlayer"), "disabling +1 did not hide its controls")
    stalePlusAction()
    staleClear()
    staleClear()
    assert(EZMasterLootDB.plusPlayers.liveplayer.count == 2, "stale +1 control modified a disabled record")

    window.lootTab.scripts.OnClick()
    local oldName, oldClass, oldColors = UnitName, UnitClass, RAID_CLASS_COLORS
    local oldRaid, oldCount, oldSavedClass = IsInRaid, GetNumSubgroupMembers, EZMasterLootDB.plusPlayers.liveplayer.class
    EZMasterLootDB.plusPlayers.liveplayer.class = nil
    UnitName = function(unit) if unit == "player" then return "LivePlayer" end end
    UnitClass = function() return "Mage", "MAGE" end
    IsInRaid = function() return false end
    GetNumSubgroupMembers = function() return 0 end
    RAID_CLASS_COLORS = {MAGE = {r = 0.2, g = 0.7, b = 1}}
    EML.StartRoll(1, "OS")
    assert(messages[1]:find("highest roll wins", 1, true),
        "disabled +1 roll did not announce its ranking rule")
    roll("DisabledOS", 55)
    roll("LivePlayer", 56)
    assert(not EZMasterLootDB.plusPlayers.disabledos and not rollRow("DisabledOS").plus.shown,
        "disabled OS roll created or displayed a +1 record")
    assert(EZMasterLootDB.plusPlayers.liveplayer.class == nil
        and rollRow("LivePlayer").text.label:find("|cff33b3ffLivePlayer|r", 1, true),
        "disabled +1 changed saved records or lost roster class colors")
    actionButton("RESET").scripts.OnClick()
    UnitName, UnitClass, RAID_CLASS_COLORS = oldName, oldClass, oldColors
    IsInRaid, GetNumSubgroupMembers = oldRaid, oldCount
    EZMasterLootDB.plusPlayers.liveplayer.class = oldSavedClass

    EML.StartRoll(1, "MS")
    roll("LivePlayer", 100)
    roll("Challenger", 99)
    roll("DisabledNew", 100)
    assert(rollRow("LivePlayer").text.label:find("^2%.") and rollRow("DisabledNew").text.label:find("^1%.")
        and visibleText("TIED LEAD (2)") and not rollRow("LivePlayer").plus.shown
        and rollRow("LivePlayer").text.width == 175
        and not EZMasterLootDB.plusPlayers.disablednew,
        "disabled MS roll did not rank and tie solely by roll value")
    settings.plusEnabledButton.scripts.OnClick()
    assert(not EZMasterLootDB.plusEnabled, "+1 setting changed during an active roll")
    clock = clock + EZMasterLootDB.rollSeconds
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(visibleText("TIE (2)") and messages[#messages]:find("tied with a roll of 100", 1, true),
        "disabled MS roll did not finish and announce a tie")
    settings.plusEnabledButton.scripts.OnClick()
    assert(not EZMasterLootDB.plusEnabled, "+1 setting changed before a completed roll was awarded")

    candidateName = "LivePlayer"
    rollButton(rollRow("LivePlayer"), "GIVE").scripts.OnClick()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    assert(EZMasterLootDB.plusPlayers.liveplayer.count == 2 and not EZMasterLootDB.plusPlayers.disablednew
        and EZMasterLootDB.history[1].rollHistory.plusEnabled == false
        and EZMasterLootDB.history[1].rollHistory.entries[1].plus == nil,
        "disabled MS award changed +1 records or saved +1 values")
    window.historyTab.scripts.OnClick()
    historyPlayerRow("LivePlayer").scripts.OnClick(historyPlayerRow("LivePlayer"), "LeftButton")
    lootRow("Live Item").scripts.OnClick(lootRow("Live Item"), "LeftButton")
    historyDetails()[1].scripts.OnEnter(historyDetails()[1])
    assert(not preview.plusHeader.shown and not preview.rows[1].plus.shown
        and preview.rows[1].text.label == "1. DisabledNew" and preview.rows[1].score.label == "100"
        and preview.rows[2].text.label == "2. LivePlayer" and preview.rows[2].score.label == "100"
        and preview.rows[2].background.color[1] > preview.rows[1].background.color[1]
        and preview.rows[1].text.point[2] + preview.rows[1].text.width < preview.rows[1].score.point[2],
        "disabled +1 tooltip did not show the saved ordering and roll values without +1")
    historyDetails()[1].scripts.OnLeave(historyDetails()[1])

    EZMasterLootDB.history[#EZMasterLootDB.history + 1] = {
        item = liveItemLink, recipient = "Legacy", method = "MS",
        rollHistory = {kind = "MS", finished = true, entries = {{name = "Legacy", value = 77, plus = 2}}}
    }
    EML.Refresh()
    historyPlayerRow("Legacy").scripts.OnClick(historyPlayerRow("Legacy"), "LeftButton")
    lootRow("Live Item").scripts.OnClick(lootRow("Live Item"), "LeftButton")
    historyDetails()[1].scripts.OnEnter(historyDetails()[1])
    assert(preview.plusHeader.shown and preview.rows[1].plus.shown
        and preview.rows[1].text.label == "1. Legacy" and preview.rows[1].plus.label == "+2"
        and preview.rows[1].score.label == "77",
        "legacy roll history tooltip lost its saved +1 values")
    historyDetails()[1].scripts.OnLeave(historyDetails()[1])
    EZMasterLootDB.history = originalHistory
    SendChatMessage = originalChat
    settings.plusEnabledButton.scripts.OnClick()
    window.plusTab.scripts.OnClick()
    assert(EZMasterLootDB.plusEnabled and statusRow("LivePlayer").plus.label == "+2"
        and statusRow("Challenger").plus.label == "+1", "re-enabling +1 did not restore saved records")
    window.lootTab.scripts.OnClick()
end

EML.StartRoll(1, "OS")
roll("LivePlayer", 100)
roll("Challenger", 1)
roll("Fresh", 100)
roll("Equal", 1)
assert(rollRow("Fresh").text.label:find("^1%.") and rollRow("LivePlayer").text.label:find("^2%.")
    and rollRow("Challenger").text.label:find("^3%.") and rollRow("Equal").text.label:find("^4%."),
    "OS rolls were not ranked by roll value")
assert(rollRow("LivePlayer").plus.label == "+2" and rollRow("Challenger").plus.label == "+1"
    and rollRow("Fresh").plus.label == "+0", "roll rows do not show player +1 counts")
assert(rollRow("LivePlayer").background.color[1] == rollRow("Fresh").background.color[1]
    and rollRow("Fresh").background.color[1] > rollRow("Challenger").background.color[1],
    "OS leader highlighting used +1 instead of the roll value")
window.plusTab.scripts.OnClick()
assert(statusRow("Challenger") and statusRow("Challenger").plus.label == "+1",
    "saved player status was not displayed")
local challengerRow = statusRow("Challenger")
local statusButtons = itemButtons(challengerRow)
assert(#statusButtons == 3 and statusButtons[1].text.label == "+" and statusButtons[2].text.label == "-"
    and statusButtons[3].text.label == "RESET", "status controls are missing or out of order")
assert(challengerRow.plus.point[2] == challengerRow.countBox and challengerRow.countBox.color[4] > 0,
    "status count is not displayed in its own box")
assert(challengerRow.text.point[2] + challengerRow.text.width <= challengerRow.countBox.point[2]
    and challengerRow.countBox.point[2] + challengerRow.countBox.width <= statusButtons[1].point[4],
    "status name, count, and controls overlap")
for i, button in ipairs(statusButtons) do
    assert(button:GetEffectiveScale() == window:GetEffectiveScale(), "status controls did not follow window scale")
    assert(button.height == 22 and challengerRow.countBox.height == 22,
        "status controls do not use the compact control height")
    assertActionAppearance(button, settings.saveButton)
    if i < #statusButtons then
        assert(button.point[4] + button.width < statusButtons[i + 1].point[4],
            "status controls overlap")
    else
        assert(button.point[4] + button.width <= challengerRow.width, "status controls exceed the row")
    end
end
assert(statusButtons[1].text.textColor[2] > statusButtons[1].text.textColor[1]
    and statusButtons[2].text.textColor[1] > statusButtons[2].text.textColor[2]
    and statusButtons[3].text.textColor[1] > statusButtons[3].text.textColor[2],
    "status action colors are incorrect")
assert(statusButtons[2].point[4] - statusButtons[1].point[4] - statusButtons[1].width
    == statusButtons[3].point[4] - statusButtons[2].point[4] - statusButtons[2].width,
    "status controls are not evenly spaced")
assert(challengerRow.deleteButton and challengerRow.deleteButton.icon.texture:find("media\\trash.tga", 1, true)
    and statusButtons[3].point[4] + statusButtons[3].width
        <= challengerRow.width + challengerRow.deleteButton.point[4] - challengerRow.deleteButton.width,
    "standings trash icon is missing or overlaps the controls")
local statusFrameCount = #frames
for i = 1, 5 do EML.Refresh() end
assert(#frames == statusFrameCount, "status refresh allocated additional UI objects")
statusButtons[1].scripts.OnClick()
assert(EZMasterLootDB.plusPlayers.challenger.count == 2 and statusRow("Challenger").plus.label == "+2"
    and EZMasterLootDB.plusPlayers.liveplayer.count == 2, "manual +1 changed the wrong status")
rollButton(statusRow("Challenger"), "+").scripts.OnClick()
assert(EZMasterLootDB.plusPlayers.challenger.count == 3, "repeated increment did not add one")
rollButton(statusRow("Challenger"), "-").scripts.OnClick()
assert(EZMasterLootDB.plusPlayers.challenger.count == 2, "decrement did not subtract one")
window.lootTab.scripts.OnClick()
assert(rollRow("Challenger").text.label:find("^3%.") and rollRow("Challenger").plus.label == "+2"
    and rollRow("LivePlayer").text.label:find("^2%."), "manual +1 changed OS priority")
window.plusTab.scripts.OnClick()
rollButton(statusRow("Challenger"), "RESET").scripts.OnClick()
assert(EZMasterLootDB.plusPlayers.challenger.count == 0
    and EZMasterLootDB.plusPlayers.liveplayer.count == 2, "player reset changed the wrong status")
rollButton(statusRow("Challenger"), "-").scripts.OnClick()
assert(EZMasterLootDB.plusPlayers.challenger.count == 0 and statusRow("Challenger").plus.label == "+0",
    "decrement dropped below zero")
window.lootTab.scripts.OnClick()
assert(rollRow("Challenger").text.label:find("^3%.") and rollRow("Challenger").plus.label == "+0",
    "reset changed OS priority or did not update its displayed count")
candidateName = "Challenger"
rollButton(rollRow("Challenger"), "GIVE").scripts.OnClick()
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(EZMasterLootDB.plusPlayers.challenger.count == 0, "OS award added +1")

EML.StartRoll(1, "MS")
roll("Challenger", 100)
roll("Fresh", 1)
assert(rollRow("Challenger").text.label:find("^1%."), "MS roll order was incorrect before manual +1")
window.plusTab.scripts.OnClick()
rollButton(statusRow("Challenger"), "+").scripts.OnClick()
window.lootTab.scripts.OnClick()
assert(rollRow("Fresh").text.label:find("^1%.") and rollRow("Challenger").text.label:find("^2%."),
    "manual +1 did not update MS roll priority")
window.plusTab.scripts.OnClick()
local challengerStanding = EZMasterLootDB.plusPlayers.challenger
statusRow("Challenger").deleteButton.scripts.OnClick()
actionButton("DELETE").scripts.OnClick()
window.lootTab.scripts.OnClick()
assert(not EZMasterLootDB.plusPlayers.challenger and rollRow("Challenger").plus.label == "+0"
    and rollRow("Challenger").text.label:find("^1%."), "deletion did not update active MS roll priority")
EZMasterLootDB.plusPlayers.challenger = challengerStanding
window.plusTab.scripts.OnClick()
rollButton(statusRow("Challenger"), "-").scripts.OnClick()
window.lootTab.scripts.OnClick()
assert(rollRow("Challenger").text.label:find("^1%."), "decrement did not update MS roll priority")

EZMasterLootDB.bankCharacter = "LivePlayer"
candidateName = "LivePlayer"
itemButtons(lootRow("Live Item"))[3].scripts.OnClick()
EZMasterLootDB.disenchanterCharacter = "LivePlayer"
itemButtons(lootRow("Live Item"))[4].scripts.OnClick()
eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
assert(EZMasterLootDB.plusPlayers.liveplayer.count == 2, "BANK or DE award added +1")
EZMasterLootDB.bankCharacter, EZMasterLootDB.disenchanterCharacter = "", ""
window.plusTab.scripts.OnClick()
rollButton(statusRow("Fresh"), "+").scripts.OnClick()
assert(statusRow("Fresh").plus.label == "+1", "manual +1 was not shown")
actionButton("CLEAR ALL").scripts.OnClick()
assert(actionButton("CONFIRM") and statusRow("LivePlayer") and EZMasterLootDB.plusPlayers.liveplayer.count == 2,
    "clear all did not request confirmation")
actionButton("CANCEL").scripts.OnClick()
assert(actionButton("CLEAR ALL") and EZMasterLootDB.plusPlayers.liveplayer.count == 2,
    "canceling clear all removed player records")

do
    local players, history = EZMasterLootDB.plusPlayers, EZMasterLootDB.history
    local historyCount = #history
    local selected = {name = "DeleteMe", count = 3}
    local other = {name = "KeepMe", count = 2}
    players.deleteme, players.keepme = selected, other
    EML.Refresh()
    statusRow("DeleteMe").deleteButton.scripts.OnClick()
    assert(actionButton("DELETE") and visibleText("Loot history is kept") and players.deleteme == selected,
        "standings deletion did not request confirmation")
    local staleDelete = actionButton("DELETE").scripts.OnClick
    actionButton("CANCEL").scripts.OnClick()
    staleDelete()
    assert(players.deleteme == selected and players.keepme == other, "canceled deletion removed a player")
    statusRow("DeleteMe").deleteButton.scripts.OnClick()
    actionButton("CLEAR ALL").scripts.OnClick()
    assert(actionButton("CONFIRM") and not actionButton("DELETE"), "clear-all did not cancel player deletion")
    statusRow("DeleteMe").deleteButton.scripts.OnClick()
    assert(actionButton("DELETE") and actionButton("CLEAR ALL") and not actionButton("CONFIRM"),
        "player deletion did not cancel clear-all confirmation")
    staleDelete = actionButton("DELETE").scripts.OnClick
    rollButton(statusRow("DeleteMe"), "+").scripts.OnClick()
    staleDelete()
    assert(players.deleteme == selected and selected.count == 4, "stale deletion removed a changed record")
    statusRow("DeleteMe").deleteButton.scripts.OnClick()
    staleDelete = actionButton("DELETE").scripts.OnClick
    local replacement = {name = "DeleteMe", count = 5}
    players.deleteme = replacement
    staleDelete()
    assert(players.deleteme == replacement, "stale deletion removed a replacement record")
    EML.Refresh()
    statusRow("DeleteMe").deleteButton.scripts.OnClick()
    staleDelete = actionButton("DELETE").scripts.OnClick
    window.historyTab.scripts.OnClick()
    staleDelete()
    window.plusTab.scripts.OnClick()
    assert(players.deleteme == replacement and not actionButton("DELETE"),
        "leaving standings did not cancel deletion")
    statusRow("DeleteMe").deleteButton.scripts.OnClick()
    staleDelete = actionButton("DELETE").scripts.OnClick
    window:Hide()
    staleDelete()
    window:Show()
    EML.Refresh()
    assert(players.deleteme == replacement and not actionButton("DELETE"),
        "hiding the window did not cancel deletion")
    statusRow("DeleteMe").deleteButton.scripts.OnClick()
    actionButton("DELETE").scripts.OnClick()
    assert(not players.deleteme and not statusRow("DeleteMe") and players.keepme == other
        and EZMasterLootDB.history == history and #history == historyCount,
        "deletion changed another standing or loot history")
    players.keepme = nil
    EML.Refresh()
end

do
    local oldRaid, oldGroup, oldLeader, oldAssistant = IsInRaid, IsInGroup, UnitIsGroupLeader, UnitIsGroupAssistant
    local oldChat, oldChatInfo, oldPrint = SendChatMessage, C_ChatInfo, print
    local chat, errors = {}, {}
    local leader = true
    IsInRaid = function() return true end
    IsInGroup = function() return true end
    UnitIsGroupLeader = function() return leader end
    UnitIsGroupAssistant = function() return false end
    SendChatMessage = function(message, channel) chat[#chat + 1] = {message = message, channel = channel} end
    C_ChatInfo = nil
    EZMasterLootDB.rollSeconds = 4
    window.lootTab.scripts.OnClick()
    local function start(kind, at)
        local reset = actionButton("RESET")
        if reset then reset.scripts.OnClick() end
        clock = at
        EML.StartRoll(1, kind)
    end
    local function lastChat() return chat[#chat] end
    EZMasterLootDB.rollSeconds = 20
    start("OS", 80)
    assert(lastChat().channel == "RAID" and lastChat().message == "20s",
        "initial countdown did not include the seconds suffix")
    clock = 85
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(lastChat().channel == "RAID" and lastChat().message == "15s",
        "countdown tick did not include the seconds suffix")
    EZMasterLootDB.rollSeconds = 4
    local awardsBefore = liveAwards
    start("MS", 100)
    assert(lastChat().channel == "RAID_WARNING" and visibleText("ACTIVE ROLL - 4s"),
        "short countdown did not start correctly")
    roll("LivePlayer", 100)
    roll("Fresh", 1)
    local winnerGlow = rollRow("Fresh").winnerGlow
    local previousPlays = winnerGlow.animation.playCount or 0
    EZMasterLootDB.rollSeconds = 2
    local sent = #chat
    local giveHandler = rollButton(rollRow("Fresh"), "GIVE").scripts.OnClick
    clock = 100.25
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(math.abs(countdownBar().width - 353 * 3.75 / 4) < 0.001
        and visibleText("ACTIVE ROLL - 4s") and #chat == sent
        and rollButton(rollRow("Fresh"), "GIVE").scripts.OnClick == giveHandler,
        "countdown bar did not update smoothly without refreshing or announcing")
    clock = 100.5
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent and math.abs(countdownBar().width - 353 * 3.5 / 4) < 0.001,
        "countdown repeated within the same second or the bar stopped animating")
    window.historyTab.scripts.OnClick()
    clock = 100.75
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(not countdownBar() and #chat == sent, "hidden roll bar affected another tab")
    window.lootTab.scripts.OnClick()
    assert(math.abs(countdownBar().width - 353 * 3.25 / 4) < 0.001,
        "returning to loot did not restore the current countdown progress")
    for remaining = 3, 1, -1 do
        clock = 104 - remaining
        eventFrame.scripts.OnUpdate(eventFrame)
        assert(#chat == sent, "short countdown sent a non-five-second mark")
    end
    EZMasterLootDB.rollSeconds = 4
    clock = 104
    roll("LatePlayer", 100)
    assert(lastChat().channel == "RAID_WARNING" and lastChat().message:find("Live Item", 1, true)
        and lastChat().message:find("Fresh wins with a roll of 1", 1, true)
        and not rollRow("LatePlayer") and visibleText("ROLL COMPLETE") and countdownBar().width == 0.01
        and liveAwards == awardsBefore,
        "MS timer did not announce the correct winner, reject late rolls, or avoid awarding automatically")
    assert(winnerGlow.shown and winnerGlow.animation.playCount == previousPlays + 1,
        "unique winner did not receive a brief animated highlight")
    EML.Refresh()
    assert(winnerGlow.animation.playCount == previousPlays + 1, "winner highlight replayed on refresh")
    EZMasterLootDB.plusPlayers.fresh.count = 999
    EML.Refresh()
    assert(rollRow("Fresh").text.label:find("^1%.") and rollRow("Fresh").plus.label == "+1",
        "completed MS priority changed after the winner was announced")
    EZMasterLootDB.plusPlayers.fresh.count = 1
    sent = #chat
    eventFrame.scripts.OnUpdate(eventFrame)
    roll("LatePlayer", 99)
    assert(#chat == sent and not rollRow("LatePlayer"), "completed roll announced twice or accepted a late roll")

    EZMasterLootDB.rollSeconds = 12
    start("OS", 110)
    sent = #chat
    clock = 111
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent, "non-multiple duration announced before a five-second mark")
    clock = 112
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent + 1 and lastChat().channel == "RAID" and lastChat().message == "10s",
        "countdown did not send a concise 10-second mark")
    assert(countdownBar() and math.abs(countdownBar().width - 353 * 10 / 12) < 0.001,
        "countdown bar did not reflect the remaining duration")
    clock = 117
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent + 2 and lastChat().channel == "RAID" and lastChat().message == "5s",
        "countdown did not send a concise 5-second mark")
    clock = 122
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent + 3 and lastChat().channel == "RAID_WARNING"
        and lastChat().message:find("no rolls were received", 1, true),
        "five-second countdown changed the final warning")
    EZMasterLootDB.rollSeconds = 10
    start("OS", 130)
    assert(lastChat().channel == "RAID" and lastChat().message == "10s",
        "countdown did not announce an initial five-second mark")
    sent = #chat
    for remaining = 9, 1, -1 do
        clock = 140 - remaining
        eventFrame.scripts.OnUpdate(eventFrame)
        if remaining == 5 then
            assert(#chat == sent + 1 and lastChat().message == "5s" and lastChat().channel == "RAID",
                "countdown missed its five-second mark")
        elseif remaining > 5 then
            assert(#chat == sent, "countdown sent a non-five-second mark")
        else
            assert(#chat == sent + 1, "countdown sent a non-five-second mark")
        end
    end
    clock = 140
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent + 2 and lastChat().channel == "RAID_WARNING",
        "countdown did not finish with a raid warning")
    EZMasterLootDB.rollSeconds = 4

    start("OS", 200)
    roll("LivePlayer", 100)
    roll("Fresh", 1)
    EZMasterLootDB.visualMotion = false
    local mutedGlow = rollRow("LivePlayer").winnerGlow
    local mutedPlays = mutedGlow.animation.playCount or 0
    clock = 204
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(lastChat().channel == "RAID_WARNING"
        and lastChat().message:find("LivePlayer wins with a roll of 100", 1, true),
        "OS winner incorrectly used +1 priority")
    assert(mutedGlow.shown and mutedGlow.animation.playCount == mutedPlays + 1,
        "legacy disabled motion preference prevented the winner animation")
    start("OS", 300)
    roll("LivePlayer", 77)
    roll("Fresh", 77)
    assert(visibleText("TIED LEAD (2)"), "active tie summary is missing")
    local tiedGlow = rollRow("Fresh").winnerGlow
    local tiedPlays = tiedGlow.animation.playCount or 0
    clock = 304
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(lastChat().message:find("Fresh", 1, true) and lastChat().message:find("LivePlayer", 1, true)
        and lastChat().message:find("tied with a roll of 77", 1, true)
        and lastChat().message:find("reroll", 1, true) and visibleText("TIE (2) - reroll required"),
        "tied rolls announced an arbitrary winner or omitted the tie state")
    assert(not tiedGlow.shown and (tiedGlow.animation.playCount or 0) == tiedPlays,
        "tied leaders received a unique-winner animation")
    start("MS", 400)
    clock = 404
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(lastChat().channel == "RAID_WARNING" and lastChat().message:find("no rolls were received", 1, true),
        "empty roll did not report that there was no winner")

    start("MS", 500)
    actionButton("RESET").scripts.OnClick()
    assert(not countdownBar(), "reset left a visible countdown bar")
    sent = #chat
    clock = 505
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent, "reset roll continued announcing")
    start("MS", 600)
    start("OS", 601)
    sent = #chat
    clock = 601.5
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(math.abs(countdownBar().width - 353 * 3.5 / 4) < 0.001,
        "restarted roll reused the previous timer's progress")
    clock = 604
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent, "restarting a roll did not cancel the old timer")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", 1)
    sent = #chat
    clock = 606
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent, "cleared loot continued announcing a roll")
    EZMasterLootDB.rollSeconds = 10
    start("OS", 700)
    clock = 706.2
    sent = #chat
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent,
        "delayed frame replayed expired countdown ticks")
    clock = 710
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(lastChat().channel == "RAID_WARNING", "delayed countdown did not finish")
    EZMasterLootDB.rollSeconds = 4
    start("MS", 750)
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    sent = #chat
    clock = 755
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent + 1 and lastChat().message:find("no rolls were received", 1, true),
        "closing loot stopped the countdown or result announcement")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent + 1 and visibleText("ROLL COMPLETE"),
        "reopening loot lost the completed roll or repeated its result")

    leader = false
    print = function(message) errors[#errors + 1] = message end
    start("OS", 800)
    roll("LivePlayer", 33)
    clock = 804
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(lastChat().channel == "RAID" and lastChat().message:find("LivePlayer wins", 1, true)
        and errors[#errors]:find("Raid warning requires", 1, true),
        "missing raid-warning permission did not report and use raid chat")
    leader = true
    IsInRaid = function() return false end
    EZMasterLootDB.rollSeconds = 5
    start("OS", 850)
    assert(lastChat().channel == "PARTY" and lastChat().message == "5s", "party countdown used the wrong channel")
    clock = 855
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(lastChat().channel == "PARTY" and lastChat().message:find("no rolls", 1, true),
        "party result used the wrong channel")
    IsInGroup = function() return false end
    start("OS", 860)
    assert(lastChat().channel == "SAY" and lastChat().message == "5s", "solo countdown used the wrong channel")
    clock = 865
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(lastChat().channel == "SAY", "solo result used the wrong channel")
    IsInRaid = function() return true end
    IsInGroup = function() return true end
    EZMasterLootDB.rollSeconds = 1
    start("OS", 870)
    assert(lastChat().channel == "RAID_WARNING" and not visibleText("ROLL COMPLETE"),
        "one-second timer sent an extra countdown message or did not start")
    clock = 871
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(lastChat().channel == "RAID_WARNING" and lastChat().message:find("no rolls", 1, true),
        "one-second timer did not finish")
    EZMasterLootDB.rollSeconds = 10
    start("OS", 900)
    roll("LivePlayer", 42)
    C_ChatInfo = {InChatMessagingLockdown = function() return true end}
    sent = #chat
    local errorCount = #errors
    clock = 905
    eventFrame.scripts.OnUpdate(eventFrame)
    clock = 906
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent and #errors == errorCount + 1, "blocked countdown did not report once and stop retrying")
    clock = 910
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(errors[#errors]:find("Result was not sent", 1, true)
        and errors[#errors]:find("LivePlayer wins with a roll of 42", 1, true),
        "blocked result was not reported locally")
    C_ChatInfo = nil
    sent = #chat
    actionButton("RESET").scripts.OnClick()
    SlashCmdList.EZMASTERLOOT("test")
    EZMasterLootDB.rollSeconds = 4
    clock = 1000
    EML.StartRoll(-1, "MS")
    lootRow("Brutality Blade").scripts.OnClick(lootRow("Brutality Blade"), "LeftButton")
    roll("SwitchPlayer", 90)
    assert(rollRow("SwitchPlayer") and not visibleText("TRACKING INTERRUPTED"),
        "switching items interrupted the roll")
    clock = 1004
    eventFrame.scripts.OnUpdate(eventFrame)
    assert(#chat == sent and errors[#errors]:find("wins", 1, true)
        and not errors[#errors]:find("Tracking was interrupted", 1, true),
        "test-mode timer sent chat or reported interrupted tracking")
    actionButton("RESET").scripts.OnClick()
    SlashCmdList.EZMASTERLOOT("live")
    IsInRaid, IsInGroup, UnitIsGroupLeader, UnitIsGroupAssistant = oldRaid, oldGroup, oldLeader, oldAssistant
    SendChatMessage, C_ChatInfo, print = oldChat, oldChatInfo, oldPrint
    EZMasterLootDB.rollSeconds = 10
end

do
    local oldHistory, oldBank, oldDE = EZMasterLootDB.history, EZMasterLootDB.bankCharacter, EZMasterLootDB.disenchanterCharacter
    EZMasterLootDB.history = {}
    EZMasterLootDB.confirmAwards = true
    EZMasterLootDB.bankCharacter, EZMasterLootDB.disenchanterCharacter = "BankAlt", "DEAlt"
    SlashCmdList.EZMASTERLOOT("test")
    window.lootTab.scripts.OnClick()
    EML.StartRoll(-1, "MS")
    rollButton(rollRow("TestPlayerA"), "GIVE").scripts.OnClick()
    local dialog = window.awardConfirmation
    assert(dialog and dialog.shown and dialog.details.label:find("Thunderfury", 1, true)
        and dialog.recipient.label:find("TestPlayerA", 1, true)
        and #EZMasterLootDB.history == 0, "GIVE did not request confirmation")
    assert(dialog.title.label == "CONFIRM AWARD"
        and dialog.itemCard.icon.texture == "Interface\\Icons\\INV_Sword_39"
        and dialog.itemCard.background.color[1] > dialog.itemCard.background.color[3]
        and math.abs(dialog.itemCard.iconBorder.color[1] - 163 / 255) < 0.00001
        and dialog.details.parent == dialog.itemCard and dialog.recipient.parent == dialog.itemCard
        and dialog.details.point[2] == dialog.recipient.point[2]
        and dialog.details.point[3] > dialog.recipient.point[3]
        and dialog.confirm.parent == dialog.itemCard and dialog.cancel.parent == dialog.itemCard
        and dialog.details.point[2] + dialog.details.width
            < dialog.itemCard.width + dialog.cancel.point[2] - dialog.cancel.width
                + dialog.confirm.point[4] - dialog.confirm.width,
        "confirmation item, recipient, and buttons are not arranged within the card")
    assert(dialog.confirm.icon.texture == "Interface\\RaidFrame\\ReadyCheck-Ready"
        and dialog.cancel.icon.texture == "Interface\\RaidFrame\\ReadyCheck-NotReady",
        "confirmation buttons did not use the ready-check icons")
    dialog.itemCard.scripts.OnEnter(dialog.itemCard)
    assert(GameTooltip.lastAddedLine:find("TestPlayerA", 1, true),
        "confirmation card tooltip did not show the full recipient")
    dialog.itemCard.scripts.OnLeave()
    dialog.confirm.scripts.OnEnter(dialog.confirm)
    assert(GameTooltip.label == "Confirm this award", "confirm icon did not explain its action")
    dialog.confirm.scripts.OnLeave()
    dialog.cancel.scripts.OnEnter(dialog.cancel)
    assert(GameTooltip.label == "Cancel this award", "cancel icon did not explain its action")
    dialog.cancel.scripts.OnLeave()
    dialog.cancel.scripts.OnClick()
    assert(not dialog.shown and #EZMasterLootDB.history == 0, "canceling an award moved loot")
    local oldName, oldClass, oldRaid, oldCount, oldColors = UnitName, UnitClass, IsInRaid, GetNumSubgroupMembers, RAID_CLASS_COLORS
    UnitName = function(unit) if unit == "player" then return "TestPlayerA" end end
    UnitClass = function() return "Mage", "MAGE" end
    IsInRaid = function() return false end
    GetNumSubgroupMembers = function() return 0 end
    RAID_CLASS_COLORS = {MAGE = {r = 0.2, g = 0.7, b = 1}}
    rollButton(rollRow("TestPlayerA"), "GIVE").scripts.OnClick()
    dialog.confirm.scripts.OnClick()
    assert(#EZMasterLootDB.history == 1 and EZMasterLootDB.history[1].recipient == "TestPlayerA"
        and EZMasterLootDB.history[1].class == "MAGE"
        and EZMasterLootDB.history[1].rollHistory.entries[1].class == "MAGE",
        "confirmed GIVE did not record the selected player's class in the award and roll list")
    UnitName, UnitClass, IsInRaid, GetNumSubgroupMembers, RAID_CLASS_COLORS = oldName, oldClass, oldRaid, oldCount, oldColors
    lootRow("Brutality Blade").scripts.OnClick(lootRow("Brutality Blade"), "LeftButton")
    itemButtons(lootRow("Brutality Blade"))[3].scripts.OnClick()
    assert(dialog.shown and dialog.details.label:find("Brutality Blade", 1, true)
        and dialog.itemCard.icon.texture == "Interface\\Icons\\INV_Sword_25"
        and math.abs(dialog.itemCard.iconBorder.color[3] - 221 / 255) < 0.00001
        and dialog.recipient.label:find("BankAlt", 1, true),
        "reused confirmation did not update its item, quality color, icon, and recipient")
    dialog.cancel.scripts.OnClick()
    assert(#EZMasterLootDB.history == 1, "canceling the reused confirmation awarded loot")
    EML.StartRoll(-1, "MS")
    rollButton(rollRow("TestPlayerA"), "GIVE").scripts.OnClick()
    rollRow("TestPlayerA").deleteButton.scripts.OnClick()
    dialog.confirm.scripts.OnClick()
    assert(#EZMasterLootDB.history == 1, "removed roll entry was awarded after confirmation")
    itemButtons(lootRow("Thunderfury"))[3].scripts.OnClick()
    assert(dialog.shown and dialog.recipient.label:find("BankAlt", 1, true), "BANK confirmation is missing")
    EZMasterLootDB.bankCharacter = "ChangedBank"
    dialog.confirm.scripts.OnClick()
    assert(#EZMasterLootDB.history == 1, "changed bank recipient bypassed confirmation")
    itemButtons(lootRow("Thunderfury"))[3].scripts.OnClick()
    dialog.confirm.scripts.OnClick()
    assert(#EZMasterLootDB.history == 2 and EZMasterLootDB.history[1].recipient == "ChangedBank",
        "confirmed BANK did not award the configured recipient")
    itemButtons(lootRow("Thunderfury"))[4].scripts.OnClick()
    assert(dialog.shown and dialog.recipient.label:find("DEAlt", 1, true), "DE confirmation is missing")
    settings.plusEnabledButton.scripts.OnClick()
    assert(EZMasterLootDB.plusEnabled and dialog.shown,
        "+1 setting changed while an award confirmation was open")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", -1)
    assert(not dialog.shown, "loot changes did not dismiss the confirmation")
    dialog.confirm.scripts.OnClick()
    assert(#EZMasterLootDB.history == 2, "stale loot confirmation awarded an item")
    lootRow("Thunderfury").scripts.OnClick(lootRow("Thunderfury"), "LeftButton")
    itemButtons(lootRow("Thunderfury"))[4].scripts.OnClick()
    dialog.confirm.scripts.OnClick()
    assert(#EZMasterLootDB.history == 3 and EZMasterLootDB.history[1].recipient == "DEAlt",
        "confirmed DE did not award the configured recipient")
    EZMasterLootDB.confirmAwards = false
    EZMasterLootDB.history, EZMasterLootDB.bankCharacter, EZMasterLootDB.disenchanterCharacter = oldHistory, oldBank, oldDE
    SlashCmdList.EZMASTERLOOT("live")
end

local finishedAward
do
    local oldHistory, oldSeconds = EZMasterLootDB.history, EZMasterLootDB.rollSeconds
    EZMasterLootDB.history = {}
    EZMasterLootDB.rollSeconds = 2
    SlashCmdList.EZMASTERLOOT("test")
    window.lootTab.scripts.OnClick()
    clock = 2000
    EML.StartRoll(-1, "MS")
    window.plusTab.scripts.OnClick()
    rollButton(statusRow("TestPlayerA"), "+").scripts.OnClick()
    window.lootTab.scripts.OnClick()
    clock = 2002
    eventFrame.scripts.OnUpdate(eventFrame)
    window.plusTab.scripts.OnClick()
    rollButton(statusRow("TestPlayerA"), "+").scripts.OnClick()
    window.lootTab.scripts.OnClick()
    rollButton(rollRow("TestPlayerA"), "GIVE").scripts.OnClick()
    finishedAward = EZMasterLootDB.history[1]
    local snapshot = finishedAward and finishedAward.rollHistory
    assert(snapshot and snapshot.finished and snapshot.kind == "MS" and not snapshot.trackingInterrupted
        and #snapshot.entries == 4 and snapshot.entries[1].name == "TestPlayerB"
        and snapshot.entries[4].name == "TestPlayerA" and snapshot.entries[4].plus == 1,
        "completed roll did not preserve the frozen order and +1 values")
    local livePlayers = EZMasterLootDB.plusPlayers
    local livePlayer = livePlayers.testplayera
    window.plusTab.scripts.OnClick()
    statusRow("TestPlayerA").deleteButton.scripts.OnClick()
    actionButton("DELETE").scripts.OnClick()
    assert(not statusRow("TestPlayerA") and EZMasterLootDB.plusPlayers == livePlayers
        and livePlayers.testplayera == livePlayer and EZMasterLootDB.history[1] == finishedAward,
        "test-mode deletion changed live standings or history")
    statusRow("TestPlayerB").deleteButton.scripts.OnClick()
    local staleTestDelete = actionButton("DELETE").scripts.OnClick
    EZMasterLootDB.history, EZMasterLootDB.rollSeconds = oldHistory, oldSeconds
    SlashCmdList.EZMASTERLOOT("live")
    staleTestDelete()
    assert(EZMasterLootDB.plusPlayers == livePlayers and livePlayers.testplayera == livePlayer,
        "mode switching allowed a stale test-mode deletion")
    table.insert(EZMasterLootDB.history, 1, finishedAward)
end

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
    and not restored.settingsButton.indicator.shown and restored.settingsButton.icon.shown,
    "early skin loading replaced the custom header")
assert(not named.EZMasterLootSettings.shellBackground.shown
    and named.EZMasterLootSettings.thresholdButtons[5].text.textColor[3] == 0.96,
    "early skin loading replaced the custom settings window")
assert(restored:GetScale() == EZMasterLootDB.windowScale, "saved scale was not restored")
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
actionButton("CLEAR ALL").scripts.OnClick()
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
    local oldTexture = C_Texture
    C_Texture = {GetAtlasInfo = function(name) if name == "UI-ChatIcon-Discord" then return {} end end}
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
    C_Texture = oldTexture
    assert(named.EZMasterLootActiveRollBar.discordButton.icon.atlas == "UI-ChatIcon-Discord",
        "bar did not use the game's Discord icon when available")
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
print("EZMasterLoot UI tests passed")
