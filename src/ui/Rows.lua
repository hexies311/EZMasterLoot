-- Pooled list rows and the small widgets placed on them.
local ADDON, EML = ...
local S = EML.private
local ColorPlayerName = S.ColorPlayerName
local CreateActionButton, ConfigureActionButton = S.CreateActionButton, S.ConfigureActionButton

local function ClearRows()
    if not S.rowsFrame then return end
    if S.mainFrame.historyRollTooltip then
        S.mainFrame.historyRollTooltip:Hide()
        S.mainFrame.historyRollTooltip.owner = nil
    end
    if S.rowsFrame.children then
        for _, child in ipairs(S.rowsFrame.children) do
            if (S.activeTab ~= "history" or child ~= S.mainFrame.historySearch)
                and (S.activeTab ~= "rules"
                    or child.rulesCard ~= (EML.Sync and EML.Sync.Active() and "mirror" or "own")) then
                child:Hide()
            end
            child:ClearAllPoints()
        end
    end
    S.rowsFrame.children = {}
    S.rowsFrame.used = {}
end

local function AcquireRow(kind, create)
    S.rowsFrame.pool = S.rowsFrame.pool or {}
    local pool = S.rowsFrame.pool[kind]
    if not pool then
        pool = {}
        S.rowsFrame.pool[kind] = pool
    end
    local index = (S.rowsFrame.used[kind] or 0) + 1
    S.rowsFrame.used[kind] = index
    local child = pool[index]
    if not child then
        child = create()
        pool[index] = child
    end
    S.rowsFrame.children[#S.rowsFrame.children + 1] = child
    child:Show()
    return child
end

local function AddActionButton(kind, action, width, height, tooltip, onClick)
    local button = AcquireRow(kind, function() return CreateActionButton(S.rowsFrame) end)
    button:SetFrameLevel(S.rowsFrame:GetFrameLevel() + 2)
    ConfigureActionButton(button, action, width, height, tooltip, onClick)
    return button
end

local function AddLabel(parent, text, y, font)
    local fs = AcquireRow("label", function()
        return parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    end)
    fs:SetFontObject(font or "GameFontNormal")
    fs:SetWidth(0)
    fs:SetPoint("TOPLEFT", 4, y)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    return fs
end

local function AddHint(text, y)
    return AddLabel(S.rowsFrame, "|cff9ba1ad" .. text .. "|r", y, "GameFontHighlightSmall")
end

local function CreateSelectionIndicator(row)
    local selection = row:CreateTexture(nil, "ARTWORK")
    selection:SetPoint("TOPLEFT")
    selection:SetPoint("TOPRIGHT")
    selection:SetHeight(2)
    selection:SetColorTexture(0.86, 0.65, 0.32, 1)
    return selection
end

local function SetRowSelected(row, selected)
    if selected then
        row.background:SetColorTexture(0.165, 0.175, 0.2, 1)
        row.selection:Show()
    else
        row.background:SetColorTexture(0.11, 0.115, 0.14, 1)
        row.selection:Hide()
    end
end

local function CreateListRow(kind, parent)
    local row = CreateFrame("Button", nil, parent or S.rowsFrame)
    row.background = row:CreateTexture(nil, "BACKGROUND")
    row.background:SetAllPoints()
    EML.RoundTexture(row.background)
    row.background:SetColorTexture(0.11, 0.115, 0.14, 1)
    row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
    row.highlight:SetAllPoints()
    row.highlight:SetColorTexture(1, 1, 1, 0.04)
    row.topEdge = row:CreateTexture(nil, "BORDER")
    row.topEdge:SetPoint("TOPLEFT")
    row.topEdge:SetPoint("TOPRIGHT")
    row.topEdge:SetHeight(1)
    row.topEdge:SetColorTexture(1, 1, 1, 0)
    row.text = row:CreateFontString(nil, "OVERLAY", kind == "loot" and "GameFontHighlight" or "GameFontNormal")
    row.text:SetJustifyH("LEFT")
    if kind == "loot" then
        -- Selection and quality state are kept but not drawn; the card and icon border carry them.
        row.selection = CreateSelectionIndicator(row)
        row.selection:SetAlpha(0)
        row.qualityEdge = row:CreateTexture(nil, "ARTWORK")
        row.qualityEdge:SetPoint("TOPLEFT", 0, -2)
        row.qualityEdge:SetPoint("BOTTOMLEFT")
        row.qualityEdge:SetWidth(3)
        row.qualityEdge:SetAlpha(0)
        row.iconBorder = row:CreateTexture(nil, "BORDER")
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(32, 32)
        row.icon:SetPoint("LEFT", 10, 0)
        row.iconBorder:SetPoint("TOPLEFT", row.icon, "TOPLEFT", -2, 2)
        row.iconBorder:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 2, -2)
        EML.RoundTexture(row.iconBorder)
        row.text:SetPoint("LEFT", row.icon, "RIGHT", 10, 0)
        row.text:SetWidth(194)
        row.trackingLabel = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.trackingLabel:SetPoint("RIGHT", -8, 0)
        row.trackingLabel:SetWidth(70)
        row.trackingLabel:SetJustifyH("RIGHT")
        row.trackingLabel:SetTextColor(1, 0.78, 0.43)
        row:RegisterForClicks("LeftButtonUp")
    else
        row.classIcon = row:CreateTexture(nil, "ARTWORK")
        row.classIcon:SetSize(16, 16)
        row.classIcon:SetPoint("LEFT", 25, 0)
        row.classIcon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        row.classIcon:Hide()
        row.crown = row:CreateTexture(nil, "OVERLAY")
        row.crown:SetSize(16, 16)
        row.crown:SetPoint("LEFT", 5, 0)
        row.crown:SetTexture(EML.MEDIA .. "crown.tga")
        row.crown:Hide()
        row.tieBadge = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.tieBadge:SetPoint("LEFT", 2, 0)
        row.tieBadge:SetWidth(22)
        row.tieBadge:SetText("TIE")
        row.tieBadge:SetTextColor(1, 0.78, 0.43)
        row.tieBadge:Hide()
        row.text:SetPoint("LEFT", 47, 0)
        row.text:SetWidth(125)
        row.text:SetWordWrap(false)
        row.winnerGlow = row:CreateTexture(nil, "ARTWORK")
        row.winnerGlow:SetAllPoints()
        row.winnerGlow:SetColorTexture(1, 0.78, 0.30, 0.25)
        row.winnerGlow:Hide()
        row.winnerGlow.animation = row.winnerGlow:CreateAnimationGroup()
        local fadeIn = row.winnerGlow.animation:CreateAnimation("Alpha")
        fadeIn:SetFromAlpha(0)
        fadeIn:SetToAlpha(1)
        fadeIn:SetDuration(0.2)
        fadeIn:SetOrder(1)
        local fadeOut = row.winnerGlow.animation:CreateAnimation("Alpha")
        fadeOut:SetFromAlpha(1)
        fadeOut:SetToAlpha(0)
        fadeOut:SetDuration(1.0)
        fadeOut:SetOrder(2)
        row.winnerGlow.animation:SetScript("OnFinished", function() row.winnerGlow:Hide() end)
        row.plus = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.plus:SetPoint("LEFT", 177, 0)
        row.plus:SetWidth(47)
        row.plus:SetJustifyH("RIGHT")
        row.plus:SetTextColor(1, 0.78, 0.43)
        row.score = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.score:SetPoint("LEFT", 228, 0)
        row.score:SetWidth(36)
        row.score:SetJustifyH("RIGHT")
        row:EnableMouse(false)
    end
    return row
end

-- The loot master's roll list and the viewer's copy share one row layout; only the column positions differ.
function EML.StyleRollRow(row, specX, plusX, scoreX)
    row.stripe = row:CreateTexture(nil, "ARTWORK")
    row.stripe:SetPoint("TOPLEFT")
    row.stripe:SetPoint("BOTTOMLEFT")
    row.stripe:SetWidth(3)
    row.topEdge:Hide()
    row.rank = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.rank:SetPoint("LEFT", 10, 0)
    row.rank:SetWidth(16)
    row.rank:SetTextColor(0.55, 0.58, 0.64)
    row.crown:SetPoint("LEFT", 10, 0)
    row.tieBadge:SetPoint("LEFT", 7, 0)
    row.text:SetPoint("LEFT", 32, 0)
    row.specBox = row:CreateTexture(nil, "ARTWORK")
    row.specBox:SetPoint("LEFT", specX, 0)
    row.specBox:SetSize(30, 18)
    EML.RoundTexture(row.specBox)
    row.specBox:SetColorTexture(0.055, 0.06, 0.075, 1)
    row.spec = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.spec:SetPoint("CENTER", row.specBox, "CENTER", 0, 0)
    row.plus:SetPoint("LEFT", plusX, 0)
    row.plus:SetWidth(32)
    row.score:SetFontObject("GameFontNormalLarge")
    row.score:SetPoint("LEFT", scoreX, 0)
    row.score:SetTextColor(0.91, 0.92, 0.93)
end

function EML.PaintRollRow(row, roll, rank, entry, class, leading, ties)
    local color = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
    if color then
        row.stripe:SetColorTexture(color.r, color.g, color.b, 1)
    else
        row.stripe:SetColorTexture(0.36, 0.39, 0.44, 1)
    end
    if leading then
        row.background:SetColorTexture(0.22, 0.18, 0.11, 0.95)
    else
        row.background:SetColorTexture(0.11, 0.12, 0.145, 0.95)
    end
    if leading and ties == 1 and not roll.awarded and not roll.trackingInterrupted then
        row.crown:SetVertexColor(1, roll.finished and 0.82 or 0.67, roll.finished and 0.38 or 0.25)
        row.crown:Show()
    else
        row.crown:Hide()
    end
    if leading and ties > 1 and not roll.trackingInterrupted then row.tieBadge:Show() else row.tieBadge:Hide() end
    row.rank:SetText(tostring(rank))
    if row.crown:IsShown() or row.tieBadge:IsShown() then row.rank:Hide() else row.rank:Show() end
    row.text:SetText(ColorPlayerName(entry.name, class))
    row.text:SetTextColor(1, 0.82, 0)
    row.spec:SetText(entry.kind)
    if entry.kind == "MS" then
        row.spec:SetTextColor(0.50, 0.85, 0.60)
    else
        row.spec:SetTextColor(0.53, 0.73, 0.93)
    end
    row.score:SetText(tostring(entry.value))
end

local function ShowHistoryItemTooltip(frame, item, summary)
    GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
    if item:match("|Hitem:%d+") and GameTooltip.SetHyperlink then
        GameTooltip:SetHyperlink(item)
    else
        GameTooltip:SetText(item)
    end
    if summary then GameTooltip:AddLine(summary, 0.65, 0.68, 0.72, true) end
    GameTooltip:Show()
end

local function CreateDeleteButton(parent)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(20, 20)
    button:SetPoint("RIGHT", parent, "RIGHT", -3, 0)
    button:SetFrameLevel(parent:GetFrameLevel() + 2)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(14, 14)
    button.icon:SetPoint("CENTER")
    button.icon:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\media\\trash.tga")
    button.color, button.hoverColor = {0.65, 0.68, 0.72}, {1, 0.47, 0.40}
    button.icon:SetVertexColor(unpack(button.color))
    button:SetScript("OnEnter", function(self)
        self.icon:SetVertexColor(unpack(self.hoverColor))
        if S.mainFrame.historyRollTooltip then
            S.mainFrame.historyRollTooltip:Hide()
            S.mainFrame.historyRollTooltip.owner = nil
        end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.tooltip)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function(self)
        self.icon:SetVertexColor(unpack(self.color))
        GameTooltip:Hide()
    end)
    return button
end

local function CreateHistoryPlayerRow()
    local row = CreateFrame("Button", nil, S.rowsFrame)
    row.historyPlayer = true
    row.background = row:CreateTexture(nil, "BACKGROUND")
    row.background:SetAllPoints()
    EML.RoundTexture(row.background)
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.04)
    row.selection = CreateSelectionIndicator(row)
    row.selection:SetAlpha(0)
    row.stripe = row:CreateTexture(nil, "ARTWORK")
    row.stripe:SetPoint("TOPLEFT")
    row.stripe:SetPoint("BOTTOMLEFT")
    row.stripe:SetWidth(3)
    -- The +/- state is kept but drawn as a chevron.
    row.disclosure = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.disclosure:Hide()
    row.chevron = row:CreateTexture(nil, "ARTWORK")
    row.chevron:SetPoint("RIGHT", -10, 0)
    row.chevron:SetSize(10, 10)
    row.chevron:SetTexture(EML.MEDIA .. "chevron.tga")
    row.chevron:SetVertexColor(0.45, 0.48, 0.55)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.text:SetPoint("LEFT", 14, 0)
    row.text:SetWidth(170)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.unit = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.unit:SetPoint("RIGHT", -50, 0)
    row.count = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    row.count:SetPoint("RIGHT", row.unit, "LEFT", -6, 0)
    row.count:SetJustifyH("RIGHT")
    row.count:SetTextColor(1, 0.78, 0.43)
    row.countBadge = row:CreateTexture(nil, "ARTWORK")
    row.countBadge:SetPoint("RIGHT", -51, 0)
    row.countBadge:SetSize(98, 18)
    row.countBadge:SetColorTexture(0, 0, 0, 0)
    row.deleteButton = CreateDeleteButton(row)
    row.deleteButton:ClearAllPoints()
    row.deleteButton:SetPoint("RIGHT", row, "RIGHT", -24, 0)
    row.deleteButton:HookScript("OnLeave", function(self)
        if not row.expanded and not row:IsMouseOver() then self:Hide() end
    end)
    row:RegisterForClicks("LeftButtonUp")
    return row
end

local function CreateHistorySearch()
    local input = CreateFrame("EditBox", nil, S.rowsFrame)
    input:SetSize(329, 26)
    input:SetFontObject("GameFontHighlight")
    input:SetAutoFocus(false)
    input:EnableMouse(true)
    input:SetTextInsets(10, 10, 0, 0)
    input.background = input:CreateTexture(nil, "BACKGROUND")
    input.background:SetAllPoints()
    EML.RoundTexture(input.background)
    input.background:SetColorTexture(0.055, 0.06, 0.075, 1)
    input.searchIcon = input:CreateTexture(nil, "ARTWORK")
    input.searchIcon:SetSize(13, 13)
    input.searchIcon:SetPoint("LEFT", 10, 0)
    input.searchIcon:SetTexture(EML.MEDIA .. "search.tga")
    input.searchIcon:SetVertexColor(0.45, 0.48, 0.55)
    input:SetTextInsets(30, 10, 0, 0)
    input.placeholder = input:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    input.placeholder:SetPoint("LEFT", 30, 0)
    input.placeholder:SetText("Search items or players")
    input:SetScript("OnTextChanged", function(self)
        local text = self:GetText()
        if text == "" then self.placeholder:Show() else self.placeholder:Hide() end
        if S.historySearch ~= text then
            S.historySearch = text
            S.historyCollapsedItems = {}
            S.historyDelete = nil
            EML.Refresh()
            S.mainFrame.scroll:SetVerticalScroll(0)
        end
    end)
    input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    input:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    return input
end

-- Test-mode items have no item ID, so the game cannot look up their icons.
EML.sampleIcons = {
    ["Thunderfury, Blessed Blade of the Windseeker"] = "Interface\\Icons\\INV_Sword_39",
    ["Brutality Blade"] = "Interface\\Icons\\INV_Sword_25",
    ["Fiery Core"] = "Interface\\Icons\\INV_Misc_Gem_Pearl_04",
}

local function HistoryItemIcon(item, itemID)
    local icon
    if itemID and C_Item and C_Item.GetItemIconByID then
        icon = C_Item.GetItemIconByID(tonumber(itemID))
    elseif GetItemIcon then
        icon = GetItemIcon(item)
    end
    return icon or (not itemID and EML.sampleIcons[item:match("%[(.-)%]") or item]) or nil
end

S.ClearRows, S.AcquireRow, S.AddActionButton = ClearRows, AcquireRow, AddActionButton
S.AddLabel, S.AddHint, S.SetRowSelected = AddLabel, AddHint, SetRowSelected
S.CreateSelectionIndicator, S.CreateListRow = CreateSelectionIndicator, CreateListRow
S.ShowHistoryItemTooltip, S.CreateDeleteButton = ShowHistoryItemTooltip, CreateDeleteButton
S.CreateHistoryPlayerRow, S.CreateHistorySearch = CreateHistoryPlayerRow, CreateHistorySearch
S.HistoryItemIcon = HistoryItemIcon
