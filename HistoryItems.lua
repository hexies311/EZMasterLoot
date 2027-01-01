-- History awards grouped by item, and deleting them.
local _, EML = ...
local S = EML.private
local ItemAccent, PlayerClass, SetClassTextColor = S.ItemAccent, S.PlayerClass, S.SetClassTextColor
local AcquireRow, AddHint, AddActionButton = S.AcquireRow, S.AddHint, S.AddActionButton
local CreateListRow, CreateDeleteButton, SetRowSelected = S.CreateListRow, S.CreateDeleteButton, S.SetRowSelected
local HistoryItemIcon, ShowHistoryItemTooltip = S.HistoryItemIcon, S.ShowHistoryItemTooltip
local SetHistoryMethodColor, ShowHistoryRollTooltip = S.SetHistoryMethodColor, S.ShowHistoryRollTooltip

local function UpdateRollBar(bar, roll, now)
    EML.UpdateCountdownBar(bar, roll, now, 329)
end

local function HistoryItemKey(entry)
    local item = tostring(entry.item or "Unknown item")
    local itemID = item:match("|Hitem:(%d+)")
    return itemID and ("id:" .. itemID) or ("name:" .. item), itemID
end

local function RequestHistoryDelete(playerKey, itemKey, entries, record)
    local records = {}
    for _, entry in ipairs(entries) do records[entry] = true end
    S.historyDelete = {playerKey = playerKey, itemKey = itemKey, record = record, records = records, count = #entries,
        sources = EML.raid.Sources()}
    GameTooltip:Hide()
    EML.Refresh()
end

local function HistoryDeleteMatches(request, entry)
    return (not request.record or request.record == entry)
        and (not request.playerKey or string.lower(tostring(entry.recipient or "Unknown")) == request.playerKey)
        and (not request.itemKey or HistoryItemKey(entry) == request.itemKey)
end

local function AddHistoryDeleteControls(y, playerKey, itemKey, record)
    local request = S.historyDelete
    if not request or request.playerKey ~= playerKey or request.itemKey ~= itemKey or request.record ~= record then
        return y
    end
    local scope = itemKey and (playerKey and "this player's item" or "this item (all players)") or "this player"
    local prompt = record and "Delete this award?"
        or ("Delete " .. request.count .. (request.count == 1 and " award for " or " awards for ") .. scope .. "?")
    if not record and #request.sources > 1 then prompt = prompt:gsub("%?$", " in all raids?") end
    AddHint(prompt, y)
    y = y - 22
    local confirm = AddActionButton("historyDeleteConfirm", {"DELETE", nil, 1, 0.47, 0.40}, 86, 22,
        "Permanently delete these history awards", function()
            if S.historyDelete ~= request or S.activeTab ~= "history" or not S.mainFrame:IsShown() then
                print("|cffff5555EZMasterLoot:|r History changed; select the delete icon again.")
                return
            end
            local sources = EML.raid.Sources()
            local same = #sources == #request.sources
            for i, source in ipairs(sources) do same = same and source == request.sources[i] end
            if not same then
                S.historyDelete = nil
                print("|cffff5555EZMasterLoot:|r History changed; select the delete icon again.")
                EML.Refresh()
                return
            end
            local count, changed = 0, false
            for _, source in ipairs(sources) do
                for _, entry in ipairs(source) do
                    if HistoryDeleteMatches(request, entry) then
                        count = count + 1
                        if not request.records[entry] then changed = true end
                    end
                end
            end
            if changed or count ~= request.count then
                S.historyDelete = nil
                print("|cffff5555EZMasterLoot:|r History changed; select the delete icon again.")
                EML.Refresh()
                return
            end
            for _, source in ipairs(sources) do
                for i = #source, 1, -1 do
                    if HistoryDeleteMatches(request, source[i]) then table.remove(source, i) end
                end
            end
            S.historyDelete = nil
            EML.Refresh()
        end)
    confirm:SetPoint("TOPLEFT", S.rowsFrame, "TOPLEFT", 10, y)
    local cancel = AddActionButton("historyDeleteCancel", {"CANCEL", nil, 0.65, 0.68, 0.72}, 70, 22,
        "Cancel deleting history", function()
            if S.historyDelete ~= request then return end
            S.historyDelete = nil
            EML.Refresh()
        end)
    cancel:SetPoint("TOPLEFT", S.rowsFrame, "TOPLEFT", 102, y)
    return y - 28
end

local function AddHistoryItems(items, y, classes, playerClass, itemSearch)
    local deletePlayerKey
    if not itemSearch then deletePlayerKey = S.historyExpandedPlayer end
    for _, group in ipairs(items) do
        local selectedGroup = group
        local selected = (itemSearch and not S.historyCollapsedItems[group.key])
            or (not itemSearch and group.key == S.historyItem)
        local row = AcquireRow("historyItem", function()
            local r = CreateListRow("loot")
            r.text:SetFontObject("GameFontHighlightSmall")
            r.disclosure = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.disclosure:SetPoint("LEFT", 8, 0)
            r.disclosure:Hide()
            r.chevron = r:CreateTexture(nil, "ARTWORK")
            r.chevron:SetPoint("LEFT", 8, 0)
            r.chevron:SetSize(9, 9)
            r.chevron:SetTexture(EML.MEDIA .. "chevron.tga")
            r.chevron:SetVertexColor(1, 0.78, 0.43)
            r.icon:ClearAllPoints()
            r.icon:SetSize(20, 20)
            r.icon:SetPoint("LEFT", 21, 0)
            r.trackingLabel:ClearAllPoints()
            r.trackingLabel:SetPoint("RIGHT", -28, 0)
            r.deleteButton = CreateDeleteButton(r)
            return r
        end)
        row:SetSize(317, 22)
        row:SetPoint("TOPLEFT", 6, y)
        row.text:SetWidth(168)
        row.text:SetWordWrap(false)
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
        row.text:SetText(EML.DisplayItem(group.item))
        local latest = group.entries[1]
        local summary = (latest.simulated and "Latest simulated award: " or "Latest award: ")
            .. tostring(latest.method or "Unknown")
            .. " - " .. tostring(latest.time or "unknown time")
        local icon = HistoryItemIcon(group.item, group.itemID)
        row.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        local red, green, blue = ItemAccent(group.item)
        row.iconBorder:SetColorTexture(red, green, blue, 0.9)
        SetRowSelected(row, selected)
        row.disclosure:SetText(selected and "-" or "+")
        row.chevron:SetRotation(selected and -math.pi / 2 or 0)
        row.trackingLabel:SetText(#group.entries .. (#group.entries == 1 and " AWARD" or " AWARDS"))
        row.trackingLabel:Show()
        row:SetScript("OnClick", function(_, button)
            if button == "LeftButton" then
                S.historyDelete = nil
                if itemSearch then
                    S.historyCollapsedItems[selectedGroup.key] = selected and true or nil
                elseif selected then
                    S.historyItem = nil
                else
                    S.historyItem = selectedGroup.key
                end
                EML.Refresh()
            end
        end)
        row.deleteButton.tooltip = itemSearch and "Delete this item's history for all players"
            or "Delete this player's history for this item"
        if EML.raid.readOnly then row.deleteButton:Hide() else row.deleteButton:Show() end
        row.deleteButton:SetScript("OnClick", function()
            RequestHistoryDelete(deletePlayerKey, selectedGroup.key, selectedGroup.entries)
        end)
        row:SetScript("OnEnter", function(self)
            ShowHistoryItemTooltip(self, selectedGroup.item, summary)
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        y = y - 26
        y = AddHistoryDeleteControls(y, deletePlayerKey, selectedGroup.key)

        if selected then
            for _, entry in ipairs(group.entries) do
                local detail = AcquireRow("historyDetail", function()
                    local r = CreateFrame("Button", nil, S.rowsFrame)
                    r.historyDetail = true
                    r.background = r:CreateTexture(nil, "BACKGROUND")
                    r.background:SetAllPoints()
                    r.background:SetColorTexture(0.075, 0.085, 0.10, 1)
                    local highlight = r:CreateTexture(nil, "HIGHLIGHT")
                    highlight:SetAllPoints()
                    highlight:SetColorTexture(0.35, 0.42, 0.50, 0.30)
                    r.player = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                    r.player:SetPoint("LEFT", 8, 0)
                    r.player:SetWidth(115)
                    r.player:SetJustifyH("LEFT")
                    r.player:SetWordWrap(false)
                    r.method = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    r.method:SetPoint("LEFT", 130, 0)
                    r.method:SetWidth(74)
                    r.method:SetJustifyH("LEFT")
                    r.method:SetWordWrap(false)
                    r.roll = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    r.roll:SetPoint("LEFT", 210, 0)
                    r.roll:SetWidth(62)
                    r.roll:SetJustifyH("LEFT")
                    r.deleteButton = CreateDeleteButton(r)
                    r:EnableMouseWheel(true)
                    r:SetScript("OnMouseWheel", function(self, delta)
                        local tooltip = S.mainFrame.historyRollTooltip
                        if tooltip and tooltip.owner == self and tooltip.scroll:IsShown() then
                            local offset = tooltip.scroll:GetVerticalScroll()
                            local range = math.max(0, tooltip.content:GetHeight() - tooltip.scroll:GetHeight())
                            local nextOffset = math.max(0, math.min(range, offset - delta * 28))
                            if nextOffset ~= offset then
                                tooltip.scroll:SetVerticalScroll(nextOffset)
                                return
                            end
                        end
                        local outer = S.mainFrame.scroll
                        outer:SetVerticalScroll(math.max(0, math.min(outer:GetVerticalScrollRange(),
                            outer:GetVerticalScroll() - delta * 26)))
                    end)
                    return r
                end)
                detail:SetSize(300, 22)
                detail:SetPoint("TOPLEFT", 17, y)
                detail.player:SetText(tostring(entry.recipient or "Unknown"))
                SetClassTextColor(detail.player, PlayerClass(classes, entry.recipient, entry) or playerClass, 1, 0.82, 0)
                local method = tostring(entry.method or "Unknown")
                detail.method:SetText(entry.simulated and ("TEST " .. method) or method)
                SetHistoryMethodColor(detail.method, entry.method)
                detail.roll:SetText(entry.roll and ("Roll: " .. tostring(entry.roll)) or "No roll")
                local selectedEntry = entry
                detail.deleteButton.tooltip = "Delete this award only"
                if EML.raid.readOnly then detail.deleteButton:Hide() else detail.deleteButton:Show() end
                detail.deleteButton:SetScript("OnClick", function()
                    RequestHistoryDelete(deletePlayerKey, selectedGroup.key, {selectedEntry}, selectedEntry)
                end)
                detail:SetScript("OnEnter", function(self)
                    if EML.raid.readOnly then
                        selectedEntry.rollHistory = EML.Sync.RollHistory(selectedEntry.id)
                        if selectedEntry.rollHistory == "loading" then EML.Sync.RequestRolls(selectedEntry.id) end
                    end
                    ShowHistoryRollTooltip(self, selectedEntry, classes)
                end)
                detail:SetScript("OnLeave", function(self)
                    local tooltip = S.mainFrame.historyRollTooltip
                    if tooltip and tooltip.owner == self then
                        tooltip:Hide()
                        tooltip.owner = nil
                    end
                end)
                y = y - 26
                y = AddHistoryDeleteControls(y, deletePlayerKey, selectedGroup.key, selectedEntry)
            end
            y = y - 5
        end
    end
    return y
end

S.UpdateRollBar, S.HistoryItemKey, S.RequestHistoryDelete = UpdateRollBar, HistoryItemKey, RequestHistoryDelete
S.AddHistoryDeleteControls, S.AddHistoryItems = AddHistoryDeleteControls, AddHistoryItems
