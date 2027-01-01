-- The main window, its tabs and the buttons used across the windows.
local _, EML = ...
local S = EML.private
local MIN_WINDOW_SCALE, MAX_WINDOW_SCALE = S.MIN_WINDOW_SCALE, S.MAX_WINDOW_SCALE

local function SaveWindowPosition(frame)
    local point, _, relativePoint, x, y = frame:GetPoint()
    EZMasterLootDB.windowPoint = point
    EZMasterLootDB.windowRelativePoint = relativePoint or point
    EZMasterLootDB.windowX, EZMasterLootDB.windowY = x, y
end

local function CreateShell(frame)
    local function slice(texture, file, red, green, blue)
        texture:SetTexture(EML.MEDIA .. file)
        texture:SetTextureSliceMargins(20, 20, 20, 20)
        texture:SetTextureSliceMode(0)
        texture:SetVertexColor(red, green, blue, 1)
    end
    frame.shellBackground = frame:CreateTexture(nil, "ARTWORK")
    frame.shellBackground:SetAllPoints()
    slice(frame.shellBackground, "panel.tga", 0.071, 0.075, 0.09)
    frame.shellBorder = frame:CreateTexture(nil, "OVERLAY")
    frame.shellBorder:SetAllPoints()
    slice(frame.shellBorder, "panelline.tga", 0.208, 0.227, 0.278)

    frame.shadow = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    frame.shadow:SetPoint("TOPLEFT", -14, 14)
    frame.shadow:SetPoint("BOTTOMRIGHT", 14, -14)
    frame.shadow:SetTexture(EML.MEDIA .. "panelshadow.tga")
    frame.shadow:SetTextureSliceMargins(32, 32, 32, 32)
    frame.shadow:SetTextureSliceMode(0)
    frame.shadow:SetVertexColor(0, 0, 0, 1)
end

-- Rounded frame shared by the header icon buttons; turns gold on hover.
function EML.AddIconChip(button, file, iconSize)
    button.border = button:CreateTexture(nil, "BACKGROUND")
    button.border:SetAllPoints()
    EML.RoundTexture(button.border)
    button.background = button:CreateTexture(nil, "BACKGROUND", nil, 1)
    button.background:SetPoint("TOPLEFT", 1, -1)
    button.background:SetPoint("BOTTOMRIGHT", -1, 1)
    EML.RoundTexture(button.background)
    button.icon = button:CreateTexture(nil, "OVERLAY")
    button.icon:SetSize(iconSize, iconSize)
    button.icon:SetPoint("CENTER")
    button.icon:SetTexture(EML.MEDIA .. file)
    local function paint(hovered)
        if hovered then
            button.border:SetColorTexture(0.86, 0.65, 0.32, 1)
            button.background:SetColorTexture(0.227, 0.188, 0.133, 1)
            button.icon:SetVertexColor(1, 0.78, 0.43)
        else
            button.border:SetColorTexture(0.208, 0.227, 0.278, 1)
            button.background:SetColorTexture(0.11, 0.118, 0.149, 1)
            button.icon:SetVertexColor(0.72, 0.74, 0.79)
        end
    end
    paint(false)
    button:SetScript("OnEnter", function() paint(true) end)
    button:SetScript("OnLeave", function() paint(false) end)
    return paint
end

local function CreateCloseButton(frame)
    local close = CreateFrame("Button", nil, frame)
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -8, -6)
    local paint = EML.AddIconChip(close, "close.tga", 14)
    close:SetScript("OnClick", function()
        paint(false)
        EML.FadeOut(frame)
    end)
    return close
end

local function CreateHeaderButton(parent, text, width, height)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    button.ezMasterLootHeaderButton = true
    button.background = button:CreateTexture(nil, "BACKGROUND")
    button.background:SetAllPoints()
    button.background:SetColorTexture(0, 0, 0, 0)
    button.highlight = button:CreateTexture(nil, "ARTWORK", nil, 2)
    button.highlight:SetAllPoints()
    button.highlight:SetColorTexture(1, 1, 1, 0.05)
    button.pressed = button:CreateTexture(nil, "ARTWORK", nil, 3)
    button.pressed:SetAllPoints()
    button.pressed:SetColorTexture(1, 1, 1, 0.08)
    button:SetPushedTexture(button.pressed)
    button.text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    button.text:SetPoint("CENTER")
    button.text:SetText(text)
    button.text:SetTextColor(0.72, 0.75, 0.80)
    button.indicator = button:CreateTexture(nil, "OVERLAY")
    button.indicator:SetPoint("BOTTOMLEFT", 0, 0)
    button.indicator:SetPoint("BOTTOMRIGHT", 0, 0)
    button.indicator:SetHeight(2)
    button.indicator:SetColorTexture(0.86, 0.65, 0.32, 1)
    button.indicator:Hide()
    if EML.RoundTexture(button.background) then
        EML.RoundTexture(button.highlight)
        EML.RoundTexture(button.pressed)
        button.background:SetColorTexture(0, 0, 0, 0)
        button.highlight:SetColorTexture(1, 1, 1, 0.05)
        button.pressed:SetColorTexture(1, 1, 1, 0.08)
    end
    EML.AddPressFeedback(button)
    EML.FadeHighlightOnHover(button)
    return button
end

local function SetHeaderTabSelected(button, selected)
    if selected then
        button.text:SetTextColor(1, 0.78, 0.43)
        button.indicator:Show()
    else
        button.text:SetTextColor(0.55, 0.58, 0.65)
        button.indicator:Hide()
    end
end

local function CancelAwardConfirmation()
    if S.mainFrame and S.mainFrame.awardConfirmation then S.mainFrame.awardConfirmation:Hide() end
end

local function StyleScrollBar(scroll)
    local name = scroll:GetName()
    local bar = scroll.ScrollBar or (name and _G[name .. "ScrollBar"])
    local barName = bar and bar:GetName()
    local up = bar and (bar.ScrollUpButton or (barName and _G[barName .. "ScrollUpButton"]))
    local down = bar and (bar.ScrollDownButton or (barName and _G[barName .. "ScrollDownButton"]))
    local thumb = bar and bar:GetThumbTexture()
    if not bar or not up or not down or not thumb then
        print("|cffff5555EZMasterLoot:|r Could not style the scroll bar; using the default controls.")
        return
    end
    scroll.ezMasterLootBar = bar
    -- A slim rounded pill with no track, hidden when there is nothing to scroll.
    scroll.scrollBarHideable = true
    for _, region in ipairs({bar:GetRegions()}) do
        if region ~= thumb then region:Hide() end
    end
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 2, -2)
    bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 2, 16)
    bar:SetWidth(8)
    thumb:SetSize(5, 40)
    EML.RoundTexture(thumb)
    thumb:SetColorTexture(0.27, 0.29, 0.35, 1)
    for _, button in ipairs({up, down}) do
        button:EnableMouse(false)
        button:HookScript("OnShow", function(self) self:Hide() end)
        button:Hide()
    end
end

local function CreateMainWindow()
    if S.mainFrame then return end
    S.mainFrame = CreateFrame("Frame", "EZMasterLootFrame", UIParent)
    local height = EZMasterLootDB.windowHeight
    if type(height) ~= "number" or height ~= height then
        print("|cffff5555EZMasterLoot:|r Invalid saved window height; using the default.")
        height = 460
    end
    S.mainFrame:SetSize(353, math.max(EML.MIN_WINDOW_HEIGHT, math.min(2000, height)))
    S.mainFrame:SetPoint("CENTER")
    S.mainFrame:SetMovable(true)
    S.mainFrame:EnableMouse(true)
    S.mainFrame:RegisterForDrag("LeftButton")
    S.mainFrame:SetScript("OnDragStart", S.mainFrame.StartMoving)
    S.mainFrame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SaveWindowPosition(self)
    end)
    S.mainFrame:SetScript("OnHide", function()
        CancelAwardConfirmation()
        S.historyDelete = nil
        S.confirmDeletePlus, EML.raid.plusMenu = nil, nil
    end)
    local scale = EZMasterLootDB.windowScale
    if type(scale) ~= "number" or scale ~= scale then
        print("|cffff5555EZMasterLoot:|r Invalid saved window scale; using the default.")
        scale = 1
    end
    S.mainFrame:SetScale(math.max(MIN_WINDOW_SCALE, math.min(MAX_WINDOW_SCALE, scale)))
    CreateShell(S.mainFrame)

    S.mainFrame.title = S.mainFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    S.mainFrame.title:SetPoint("TOPLEFT", 32, -11)
    S.mainFrame.title:SetWidth(150)
    S.mainFrame.title:SetJustifyH("LEFT")
    S.mainFrame.title:SetText("|cffffc66dEZ|rMasterLoot")

    S.mainFrame.closeButton = CreateCloseButton(S.mainFrame)
    S.mainFrame.closeButton:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(EZMasterLootDB.showActiveRollBar and "Minimize to Minibar" or "Close")
        GameTooltip:Show()
    end)
    S.mainFrame.closeButton:HookScript("OnLeave", function() GameTooltip:Hide() end)
    S.mainFrame.closeButton:HookScript("OnClick", function() GameTooltip:Hide() end)
    S.mainFrame.closeButton:ClearAllPoints()
    S.mainFrame.closeButton:SetPoint("TOPRIGHT", -12, -8)
    S.mainFrame:SetClampedToScreen(true)
    
    local settings = CreateFrame("Button", nil, S.mainFrame)
    S.mainFrame.settingsButton = settings
    settings:SetSize(22, 22)
    settings:SetPoint("TOPRIGHT", S.mainFrame, "TOPRIGHT", -40, -8)
    EML.AddIconChip(settings, "settings.tga", 14)
    settings:SetScript("OnClick", function() EML.ToggleSettings() end)
    S.mainFrame.liveDot = EML.AddLiveDot(S.mainFrame, "TOPLEFT", 10, -10)
    
    local lootTab = CreateHeaderButton(S.mainFrame, "Loot", 80, 24)
    S.mainFrame.lootTab = lootTab
    lootTab:SetPoint("TOPLEFT", 12, -40)
    lootTab:SetScript("OnClick", function()
        CancelAwardConfirmation()
        S.activeTab = "loot"
        S.confirmClearPlus = false
        EML.Refresh()
    end)
    
    local historyTab = CreateHeaderButton(S.mainFrame, "History", 79, 24)
    S.mainFrame.historyTab = historyTab
    historyTab:SetPoint("LEFT", lootTab, "RIGHT", 4, 0)
    historyTab:SetScript("OnClick", function()
        CancelAwardConfirmation()
        S.activeTab = "history"
        S.confirmClearPlus = false
        EML.raid.OpenHistory()
        EML.Refresh()
    end)

    local plusTab = CreateHeaderButton(S.mainFrame, "Standings", 79, 24)
    S.mainFrame.plusTab = plusTab
    plusTab:SetPoint("LEFT", historyTab, "RIGHT", 4, 0)
    plusTab:SetScript("OnClick", function()
        CancelAwardConfirmation()
        S.activeTab = "plus"
        S.confirmClearPlus = false
        EML.Refresh()
    end)
    local rulesTab = CreateHeaderButton(S.mainFrame, "Rules", 79, 24)
    S.mainFrame.rulesTab = rulesTab
    rulesTab:SetPoint("LEFT", plusTab, "RIGHT", 4, 0)
    rulesTab:SetScript("OnClick", function()
        CancelAwardConfirmation()
        S.activeTab = "rules"
        S.confirmClearPlus = false
        EML.Refresh()
    end)
    SetHeaderTabSelected(lootTab, S.activeTab == "loot")
    SetHeaderTabSelected(historyTab, S.activeTab == "history")
    SetHeaderTabSelected(plusTab, S.activeTab == "plus")
    SetHeaderTabSelected(rulesTab, S.activeTab == "rules")

    local scroll = CreateFrame("ScrollFrame", "EZMasterLootScrollFrame", S.mainFrame, "UIPanelScrollFrameTemplate")
    S.mainFrame.scroll = scroll
    scroll:SetPoint("TOPLEFT", 12, -78)
    scroll:SetPoint("BOTTOMRIGHT", -12, 12)
    StyleScrollBar(scroll)
    S.rowsFrame = CreateFrame("Frame", nil, scroll)
    S.rowsFrame:SetSize(329, 1)
    scroll:SetScrollChild(S.rowsFrame)

    EML.CreateResizeGrip(S.mainFrame, nil, "Drag to change the window height", function(frame)
        EZMasterLootDB.windowHeight = frame:GetHeight()
        SaveWindowPosition(frame)
    end, true)
    -- Tucked inside the rounded corner.
    S.mainFrame.resizeGrip:SetSize(14, 14)
    S.mainFrame.resizeGrip:ClearAllPoints()
    S.mainFrame.resizeGrip:SetPoint("BOTTOMRIGHT", -5, 5)

    if S.settingsFrame then S.settingsFrame:SetFrameStrata("DIALOG") end
    if EZMasterLootDB.windowPoint then
        S.mainFrame:ClearAllPoints()
        S.mainFrame:SetPoint(EZMasterLootDB.windowPoint, UIParent,
            EZMasterLootDB.windowRelativePoint or EZMasterLootDB.windowPoint,
            EZMasterLootDB.windowX or 0, EZMasterLootDB.windowY or 0)
    end
    
    S.mainFrame:Hide()
    EML.AddWindowFades(S.mainFrame)
    EML.CloseOnEscape(S.mainFrame)
    hooksecurefunc(S.mainFrame, "Show", function() EML.UpdateActiveRollBar() end)
    hooksecurefunc(S.mainFrame, "Hide", function() EML.UpdateActiveRollBar() end)
    EML.UpdateActiveRollBar()
end

local function CreateActionButton(parent)
    local button = CreateFrame("Button", nil, parent)
    button.border = button:CreateTexture(nil, "BACKGROUND")
    button.border:SetAllPoints()
    button.border:SetColorTexture(0, 0, 0, 0)
    button.background = button:CreateTexture(nil, "BACKGROUND", nil, 1)
    button.background:SetPoint("TOPLEFT", 1, -1)
    button.background:SetPoint("BOTTOMRIGHT", -1, 1)
    button.sheen = button:CreateTexture(nil, "BORDER")
    button.sheen:Hide()
    button.topEdge = button:CreateTexture(nil, "BORDER")
    button.topEdge:Hide()
    button.highlight = button:CreateTexture(nil, "ARTWORK", nil, 2)
    button.highlight:SetAllPoints()
    button.highlight:SetColorTexture(0.72, 0.52, 0.25, 0.20)
    button.pressed = button:CreateTexture(nil, "ARTWORK", nil, 3)
    button.pressed:SetAllPoints()
    button.pressed:SetColorTexture(0, 0, 0, 0.28)
    button:SetPushedTexture(button.pressed)
    button.text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.text:SetPoint("CENTER")
    if EML.RoundTexture(button.border) then
        EML.RoundTexture(button.background)
        EML.RoundTexture(button.highlight)
        EML.RoundTexture(button.pressed)
        button.border:SetColorTexture(0, 0, 0, 0)
        button.highlight:SetColorTexture(0.72, 0.52, 0.25, 0.20)
        button.pressed:SetColorTexture(0, 0, 0, 0.28)
    end
    EML.AddPressFeedback(button)
    return button
end

local function SetActionButtonHandlers(button, tooltip, onClick)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(tooltip)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    EML.FadeHighlightOnHover(button)
    button:SetScript("OnClick", function()
        GameTooltip:Hide()
        onClick()
    end)
end

local function ConfigureActionButton(button, action, width, height, tooltip, onClick)
    button:SetSize(width, height)
    button.background:SetColorTexture(0.15, 0.165, 0.2, 1)
    button.text:SetText(action[1])
    button.text:SetTextColor(action[3], action[4], action[5])
    SetActionButtonHandlers(button, tooltip, onClick)
end

S.SaveWindowPosition, S.CreateShell, S.CreateCloseButton = SaveWindowPosition, CreateShell, CreateCloseButton
S.CreateHeaderButton, S.SetHeaderTabSelected = CreateHeaderButton, SetHeaderTabSelected
S.CancelAwardConfirmation, S.StyleScrollBar, S.CreateMainWindow = CancelAwardConfirmation, StyleScrollBar, CreateMainWindow
S.CreateActionButton, S.SetActionButtonHandlers = CreateActionButton, SetActionButtonHandlers
S.ConfigureActionButton = ConfigureActionButton
