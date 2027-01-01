-- Recent awards, and the tooltip showing the rolls behind an award.
local _, EML = ...
local S = EML.private
local SameName, FullPlayerKey, ItemAccent = S.SameName, S.FullPlayerKey, S.ItemAccent
local PlayerClass, SetClassTextColor, ColorPlayerName = S.PlayerClass, S.SetClassTextColor, S.ColorPlayerName
local PlusClass, StyleScrollBar = S.PlusClass, S.StyleScrollBar
local AcquireRow, AddLabel, AddHint, CreateListRow = S.AcquireRow, S.AddLabel, S.AddHint, S.CreateListRow
local HistoryItemIcon, ShowHistoryItemTooltip = S.HistoryItemIcon, S.ShowHistoryItemTooltip

local function SetHistoryMethodColor(text, method)
    local r, g, b = 1, 0.78, 0.43
    if method == "MS" then
        r, g, b = 0.45, 0.85, 0.55
    elseif method == "OS" then
        r, g, b = 0.48, 0.70, 1
    elseif method == "Disenchant" then
        r, g, b = 0.78, 0.55, 0.95
    end
    text:SetTextColor(r, g, b)
end

function EML.DisplayItem(item)
    item = item:gsub("|h%[(.-)%]|h", "|h%1|h")
    item = item:gsub("^(|c%x%x%x%x%x%x%x%x)%[(.*)%]|r$", "%1%2|r")
    return (item:gsub("^%[(.*)%]$", "%1"))
end

local function AddHistorySectionHeader(text, y)
    local label = AddLabel(S.rowsFrame, "|cff8c94a6" .. text .. "|r", y, "GameFontHighlightSmall")
    label:ClearAllPoints()
    label:SetPoint("TOPLEFT", 4, y)
    return label
end

-- A thin line beside the heading while a viewer is still receiving history.
local function AddHistoryLoadingBar(label, y)
    local received, total = EML.Sync.HistoryProgress()
    local now = GetTime()
    if received < total then
        EML.raid.loading, EML.raid.loadedAt = true, nil
    elseif EML.raid.loading then
        EML.raid.loading, EML.raid.loadedAt = nil, now
    end
    if total == 0 or (not EML.raid.loading and now - (EML.raid.loadedAt or -1) >= 0.6) then return end
    local bar = AcquireRow("historyLoading", function()
        local frame = CreateFrame("Frame", nil, S.rowsFrame)
        frame.track = frame:CreateTexture(nil, "BACKGROUND")
        frame.track:SetAllPoints()
        frame.track:SetColorTexture(0.165, 0.18, 0.215, 1)
        frame.fill = frame:CreateTexture(nil, "ARTWORK")
        frame.fill:SetPoint("LEFT")
        frame.fill:SetHeight(2)
        frame.fill:SetColorTexture(0.86, 0.65, 0.32, 1)
        local function Spark(width, height, alpha)
            local spark = frame:CreateTexture(nil, "OVERLAY")
            spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
            spark:SetBlendMode("ADD")
            spark:SetVertexColor(1, 0.78, 0.30, alpha)
            spark:SetSize(width, height)
            return spark
        end
        frame.glow = Spark(20, 16, 1)
        frame.pulse = frame.glow:CreateAnimationGroup()
        frame.pulse:SetLooping("BOUNCE")
        local pulse = frame.pulse:CreateAnimation("Alpha")
        pulse:SetFromAlpha(1)
        pulse:SetToAlpha(0.35)
        pulse:SetDuration(0.7)
        frame.shimmer = Spark(24, 8, 0.6)
        frame.sweep = frame.shimmer:CreateAnimationGroup()
        frame.sweep:SetLooping("REPEAT")
        frame.move = frame.sweep:CreateAnimation("Translation")
        frame.move:SetDuration(1.2)
        frame.fade = EML.CreateFade(frame, 1, 0, 0.6)
        frame.fade:SetScript("OnFinished", function() frame:Hide() end)
        return frame
    end)
    local left = 4 + label:GetStringWidth() + 10
    local width = 325 - left
    local filled = math.max(1, width * math.min(1, received / total))
    bar:SetSize(width, 2)
    bar:SetPoint("TOPLEFT", left, y - 5)
    bar.fill:SetWidth(filled)
    bar.glow:ClearAllPoints()
    bar.glow:SetPoint("CENTER", bar, "LEFT", filled, 0)
    if not bar.pulse:IsPlaying() then bar.pulse:Play() end
    if bar.filled ~= filled then
        bar.filled = filled
        bar.sweep:Stop()
        bar.shimmer:ClearAllPoints()
        bar.shimmer:SetPoint("CENTER", bar, "LEFT", 0, 0)
        bar.move:SetOffset(filled, 0)
    end
    if not bar.sweep:IsPlaying() then bar.sweep:Play() end
    if EML.raid.loading then
        bar.fade:Stop()
    elseif not bar.fade:IsPlaying() then
        bar.fade:Play()
    end
end

local function AddRecentHistory(y, history, playerClasses, itemSearch)
    AddHistorySectionHeader("RECENT", y)
    y = y - 20
    if #history == 0 then
        if S.mainFrame.recentLootScroll then S.mainFrame.recentLootScroll:SetVerticalScroll(0) end
        AddHint(EML.raid.readOnly and "No recent awards." or "No recent awards. Award loot to see it here.", y)
        y = y - 22
    else
        local count = math.min(EZMasterLootDB.recentLootLimit, #history)
        local recentScroll = AcquireRow("recentScroll", function()
            local scroll = CreateFrame("ScrollFrame", "EZMasterLootRecentScrollFrame", S.rowsFrame, "UIPanelScrollFrameTemplate")
            scroll:SetSize(329, 110)
            StyleScrollBar(scroll)
            scroll.content = CreateFrame("Frame", nil, scroll)
            scroll.content:SetSize(329, 1)
            scroll:SetScrollChild(scroll.content)
            scroll:EnableMouseWheel(true)
            scroll:SetScript("OnMouseWheel", function(self, delta)
                local offset = self:GetVerticalScroll()
                local range = math.max(0, self.content:GetHeight() - self:GetHeight())
                local nextOffset = math.max(0, math.min(range, offset - delta * 38))
                if nextOffset ~= offset then
                    self:SetVerticalScroll(nextOffset)
                else
                    local outer = S.mainFrame.scroll
                    outer:SetVerticalScroll(math.max(0, math.min(outer:GetVerticalScrollRange(),
                        outer:GetVerticalScroll() - delta * 38)))
                end
            end)
            return scroll
        end)
        S.mainFrame.recentLootScroll = recentScroll
        recentScroll:SetPoint("TOPLEFT", 0, y)
        recentScroll.content:SetHeight(count * 38 - 4)
        recentScroll:UpdateScrollChildRect()
        local maxOffset = math.max(0, recentScroll.content:GetHeight() - recentScroll:GetHeight())
        recentScroll:SetVerticalScroll(math.min(recentScroll:GetVerticalScroll(), maxOffset))
        for i = 1, count do
            local entry = history[i]
            local item = tostring(entry.item or "Unknown item")
            local player = tostring(entry.recipient or "Unknown")
            local row = AcquireRow("historyRecent", function()
                local r = CreateFrame("Frame", nil, recentScroll.content)
                r.historyRecent = true
                r.background = r:CreateTexture(nil, "BACKGROUND")
                r.background:SetAllPoints()
                r.background:SetColorTexture(0.11, 0.115, 0.14, 1)
                r.iconBorder = r:CreateTexture(nil, "BORDER")
                r.icon = r:CreateTexture(nil, "ARTWORK")
                r.icon:SetSize(26, 26)
                r.icon:SetPoint("LEFT", 8, 0)
                r.iconBorder:SetPoint("TOPLEFT", r.icon, "TOPLEFT", -2, 2)
                r.iconBorder:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 2, -2)
                EML.RoundTexture(r.background)
                EML.RoundTexture(r.iconBorder)
                r.background:SetColorTexture(0.11, 0.115, 0.14, 1)
                r.item = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                r.item:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 9, 0)
                r.item:SetWidth(194)
                r.item:SetJustifyH("LEFT")
                r.item:SetWordWrap(false)
                r.player = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                r.player:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 9, 0)
                r.player:SetWidth(194)
                r.player:SetJustifyH("LEFT")
                r.player:SetWordWrap(false)
                r.roll = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                r.roll:SetPoint("RIGHT", -10, 0)
                r.method = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                r.method:SetPoint("RIGHT", r.roll, "LEFT", -6, 0)
                r.method:SetJustifyH("RIGHT")
                r.method:SetWordWrap(false)
                r:EnableMouse(true)
                return r
            end)
            row:SetSize(329, 34)
            row:SetPoint("TOPLEFT", 0, -(i - 1) * 38)
            row.item:SetText(EML.DisplayItem(item))
            row.player:SetText(player .. (entry.simulated and "  |cff6b7080test|r" or ""))
            local playerClass = playerClasses[string.lower(player)]
            SetClassTextColor(row.player, playerClass, 1, 0.82, 0)
            local method = tostring(entry.method or "Unknown")
            row.method:SetText(method)
            SetHistoryMethodColor(row.method, entry.method)
            row.roll:SetText(entry.roll and tostring(entry.roll) or "")
            SetHistoryMethodColor(row.roll, entry.method)
            local roll = entry.roll and (" " .. tostring(entry.roll)) or ""
            local summary = (entry.simulated and "Simulated award: " or "Award: ")
                .. ColorPlayerName(player, playerClass) .. " - "
                .. method .. roll .. " - " .. tostring(entry.time or "unknown time")
            row.icon:SetTexture(HistoryItemIcon(item, item:match("|Hitem:(%d+)")) or "Interface\\Icons\\INV_Misc_QuestionMark")
            local red, green, blue = ItemAccent(item)
            row.iconBorder:SetColorTexture(red, green, blue, 0.9)
            local selectedItem = item
            row:SetScript("OnEnter", function(self) ShowHistoryItemTooltip(self, selectedItem, summary) end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        y = y - 114
    end
    local divider = AcquireRow("historySectionDivider", function()
        return S.rowsFrame:CreateTexture(nil, "ARTWORK")
    end)
    divider:SetPoint("TOPLEFT", 0, y - 2)
    divider:SetSize(329, 1)
    divider:SetColorTexture(0.165, 0.18, 0.215, 1)
    y = y - 14
    local heading = AddHistorySectionHeader(itemSearch and "BY ITEM" or "BY PLAYER", y)
    if EML.raid.readOnly then AddHistoryLoadingBar(heading, y) end
    return y - 22
end

local function HistoryRollError(snapshot)
    if snapshot == "loading" then return "Loading roll details..." end
    if snapshot == nil then
        return "No roll history was saved for this award."
    end
    if type(snapshot) ~= "table" or type(snapshot.entries) ~= "table" then
        return "Saved roll history is invalid."
    end
end

local function FindAwardedRoll(award, entries)
    if type(award.recipient) ~= "string" then return nil end
    local recipient = string.lower(award.recipient)
    local recipientFull = FullPlayerKey(award.recipient)
    local match, ambiguous
    for _, entry in ipairs(entries) do
        if type(entry.name) == "string" then
            local entryFull = FullPlayerKey(entry.name)
            if string.lower(entry.name) == recipient or (recipientFull and entryFull == recipientFull) then
                return entry
            end
            if (not recipientFull or not entryFull) and SameName(entry.name, award.recipient) then
                if match then ambiguous = true else match = entry end
            end
        end
    end
    if not ambiguous then return match end
end

local function CreateHistoryRollRow(parent)
    local row = CreateListRow("roll", parent)
    row.stripe = row:CreateTexture(nil, "ARTWORK")
    row.stripe:SetPoint("TOPLEFT")
    row.stripe:SetPoint("BOTTOMLEFT")
    row.stripe:SetWidth(3)
    row.topEdge:Hide()
    row.rank = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.rank:SetPoint("LEFT", 9, 0)
    row.rank:SetWidth(16)
    row.rank:SetTextColor(0.55, 0.58, 0.64)
    row.text:ClearAllPoints()
    row.text:SetPoint("LEFT", 28, 0)
    row.specBox = row:CreateTexture(nil, "ARTWORK")
    row.specBox:SetPoint("LEFT", 144, 0)
    row.specBox:SetSize(28, 17)
    EML.RoundTexture(row.specBox)
    row.specBox:SetColorTexture(0.055, 0.06, 0.075, 1)
    row.spec = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.spec:SetPoint("CENTER", row.specBox, "CENTER", 0, 0)
    row.plus:ClearAllPoints()
    row.plus:SetPoint("LEFT", 176, 0)
    row.plus:SetWidth(32)
    row.score:ClearAllPoints()
    row.score:SetPoint("LEFT", 212, 0)
    row.score:SetFontObject("GameFontNormalLarge")
    row.score:SetTextColor(0.91, 0.92, 0.93)
    return row
end

local function SetHistoryRollRow(row, awarded, snapshot, entry, rank, classes)
    row.background:SetColorTexture(awarded and 0.22 or 0.11, awarded and 0.18 or 0.12,
        awarded and 0.11 or 0.145, 0.95)
    local class = PlayerClass(classes, entry.name, entry) or PlusClass(classes, entry.name)
    local color = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
    if color then
        row.stripe:SetColorTexture(color.r, color.g, color.b, 1)
    else
        row.stripe:SetColorTexture(0.36, 0.39, 0.44, 1)
    end
    row.rank:SetText(tostring(rank))
    row.text:SetWidth(snapshot.plusEnabled == false and 145 or 112)
    row.text:SetText(ColorPlayerName(entry.name, class))
    row.text:SetTextColor(1, 0.82, 0)
    if entry.kind then
        row.spec:SetText(entry.kind)
        if entry.kind == "MS" then
            row.spec:SetTextColor(0.50, 0.85, 0.60)
        else
            row.spec:SetTextColor(0.53, 0.73, 0.93)
        end
        row.spec:Show()
        row.specBox:Show()
    else
        row.spec:Hide()
        row.specBox:Hide()
    end
    if snapshot.plusEnabled ~= false then
        row.plus:SetText(entry.plus ~= nil and ("+" .. entry.plus) or "-")
        row.plus:Show()
    else
        row.plus:Hide()
    end
    row.score:SetText(tostring(entry.value))
end

local function CreateHistoryRollTooltip()
    local tooltip = CreateFrame("Frame", nil, S.mainFrame)
    tooltip:SetWidth(310)
    tooltip:SetFrameStrata("TOOLTIP")
    tooltip:SetClampedToScreen(true)
    tooltip:EnableMouse(false)
    local border = tooltip:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    EML.RoundTexture(border)
    border:SetColorTexture(0.20, 0.215, 0.26, 1)
    local background = tooltip:CreateTexture(nil, "BACKGROUND", nil, 1)
    background:SetPoint("TOPLEFT", 1, -1)
    background:SetPoint("BOTTOMRIGHT", -1, 1)
    EML.RoundTexture(background)
    background:SetColorTexture(0.071, 0.075, 0.094, 0.99)
    local function label(font)
        local text = tooltip:CreateFontString(nil, "OVERLAY", font)
        text:SetJustifyH("LEFT")
        return text
    end
    tooltip.date = label("GameFontDisableSmall")
    tooltip.interrupted = label("GameFontHighlightSmall")
    tooltip.active = label("GameFontHighlightSmall")
    tooltip.message = label("GameFontHighlightSmall")
    tooltip.playerHeader = label("GameFontHighlightSmall")
    tooltip.plusHeader = label("GameFontHighlightSmall")
    tooltip.rollHeader = label("GameFontHighlightSmall")
    tooltip.hint = label("GameFontDisableSmall")
    tooltip.scroll = CreateFrame("ScrollFrame", nil, tooltip)
    tooltip.scroll:SetWidth(298)
    tooltip.scroll:EnableMouse(false)
    tooltip.content = CreateFrame("Frame", nil, tooltip.scroll)
    tooltip.content:SetSize(298, 1)
    tooltip.scroll:SetScrollChild(tooltip.content)
    tooltip.rows = {}
    tooltip:Hide()
    return tooltip
end

local function ShowHistoryRollTooltip(frame, award, classes)
    GameTooltip:Hide()
    local tooltip = S.mainFrame.historyRollTooltip
    if not tooltip then
        tooltip = CreateHistoryRollTooltip()
        S.mainFrame.historyRollTooltip = tooltip
    end
    tooltip.owner = frame
    tooltip:ClearAllPoints()
    tooltip:SetPoint("TOPLEFT", frame, "TOPRIGHT", 8, 0)
    for _, row in ipairs(tooltip.rows) do row:Hide() end
    for _, label in ipairs({tooltip.interrupted, tooltip.active, tooltip.message,
        tooltip.playerHeader, tooltip.plusHeader, tooltip.rollHeader, tooltip.hint}) do
        label:Hide()
    end
    tooltip.scroll:Hide()
    tooltip.date:ClearAllPoints()
    tooltip.date:SetPoint("TOPLEFT", 6, -8)
    tooltip.date:SetText((award.simulated and "Simulated: " or "Awarded: ") .. tostring(award.time or "unknown time"))
    local contentWidth = tooltip.date:GetStringWidth()
    local rowCount = 0
    local y = -25
    local snapshot = award.rollHistory
    local errorMessage = HistoryRollError(snapshot)
    local function showMessage(label, text)
        label:ClearAllPoints()
        label:SetPoint("TOPLEFT", 6, y)
        label:SetText(text)
        label:Show()
        contentWidth = math.max(contentWidth, label:GetStringWidth())
        y = y - 20
    end
    if errorMessage then
        showMessage(tooltip.message, errorMessage)
    else
        if snapshot.trackingInterrupted then
            showMessage(tooltip.interrupted, "|cffffcc66Tracking was interrupted; rolls may be incomplete.|r")
        end
        if not snapshot.finished then
            showMessage(tooltip.active, "|cffffcc66Awarded while the roll was active.|r")
        end
        if #snapshot.entries == 0 then
            showMessage(tooltip.message, "No rolls were recorded.")
        else
            tooltip.playerHeader:ClearAllPoints()
            tooltip.playerHeader:SetPoint("TOPLEFT", 34, y)
            tooltip.playerHeader:SetText("|cff6b7080PLAYER|r")
            tooltip.playerHeader:Show()
            tooltip.plusHeader:ClearAllPoints()
            tooltip.plusHeader:SetPoint("TOPLEFT", 182, y)
            tooltip.plusHeader:SetWidth(32)
            tooltip.plusHeader:SetJustifyH("RIGHT")
            tooltip.plusHeader:SetText("|cff6b7080+1|r")
            if snapshot.plusEnabled ~= false then tooltip.plusHeader:Show() end
            tooltip.rollHeader:ClearAllPoints()
            tooltip.rollHeader:SetPoint("TOPLEFT", 218, y)
            tooltip.rollHeader:SetWidth(36)
            tooltip.rollHeader:SetJustifyH("RIGHT")
            tooltip.rollHeader:SetText("|cff6b7080ROLL|r")
            tooltip.rollHeader:Show()
            y = y - 20
            local count = #snapshot.entries
            local screenHeight = UIParent:GetHeight() * UIParent:GetEffectiveScale() / tooltip:GetEffectiveScale()
            local visibleRows = math.max(1, math.min(10, math.floor((screenHeight + y - 40) / 28)))
            local height = math.min(count, visibleRows) * 28 - 3
            tooltip.scroll:ClearAllPoints()
            tooltip.scroll:SetPoint("TOPLEFT", 6, y)
            tooltip.scroll:SetHeight(height)
            tooltip.content:SetHeight(count * 28 - 3)
            contentWidth = math.max(contentWidth, 260)
            rowCount = count
            local awardedEntry = FindAwardedRoll(award, snapshot.entries)
            for rank, entry in ipairs(snapshot.entries) do
                local row = tooltip.rows[rank]
                if not row then
                    row = CreateHistoryRollRow(tooltip.content)
                    row:SetHeight(25)
                    tooltip.rows[rank] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -(rank - 1) * 28)
                SetHistoryRollRow(row, entry == awardedEntry, snapshot, entry, rank, classes)
                row:Show()
            end
            tooltip.scroll:Show()
            y = y - height - 5
            if count > visibleRows then showMessage(tooltip.hint, "Scroll over the award to see more.") end
        end
    end
    contentWidth = math.ceil(contentWidth)
    tooltip:SetWidth(contentWidth + 12)
    tooltip.scroll:SetWidth(contentWidth)
    tooltip.content:SetWidth(contentWidth)
    for i = 1, rowCount do tooltip.rows[i]:SetWidth(contentWidth) end
    tooltip:SetHeight(-y + 6)
    tooltip:Show()
    tooltip.scroll:UpdateScrollChildRect()
    tooltip.scroll:SetVerticalScroll(0)
end

S.SetHistoryMethodColor, S.AddRecentHistory = SetHistoryMethodColor, AddRecentHistory
S.ShowHistoryRollTooltip = ShowHistoryRollTooltip
