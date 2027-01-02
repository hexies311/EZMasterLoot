-- The History tab: raid record cards and the players under the open one.
local _, EML = ...
local S = EML.private
local PlayerClass, SetClassTextColor, ColorPlayerName = S.PlayerClass, S.SetClassTextColor, S.ColorPlayerName
local PlusClass, nativeAward, rollCopies = S.PlusClass, S.nativeAward, S.rollCopies
local AcquireRow, AddLabel, AddHint, AddActionButton = S.AcquireRow, S.AddLabel, S.AddHint, S.AddActionButton
local CreateSelectionIndicator, SetRowSelected = S.CreateSelectionIndicator, S.SetRowSelected
local CreateDeleteButton = S.CreateDeleteButton
local CreateHistoryPlayerRow, CreateHistorySearch = S.CreateHistoryPlayerRow, S.CreateHistorySearch
local AddRecentHistory, AddHistoryItems = S.AddRecentHistory, S.AddHistoryItems
local HistoryItemKey, RequestHistoryDelete = S.HistoryItemKey, S.RequestHistoryDelete
local AddHistoryDeleteControls = S.AddHistoryDeleteControls

function EML.raid.HasRecords()
    return #EZMasterLootDB.raids > 0 or EML.raid.zone ~= nil
end

function EML.raid.ResetHistoryView()
    EML.raid.confirmDelete = nil
    S.historyExpandedPlayer, S.historyItem, S.historyDelete = nil, nil, nil
    S.historySearch, S.historyCollapsedItems = "", {}
end

function EML.raid.Browse(raid, listOpen)
    local scroll = S.mainFrame.scroll
    if EML.raid.listOpen and not listOpen then EML.raid.listScroll = scroll:GetVerticalScroll() end
    EML.raid.selected, EML.raid.listOpen = raid, listOpen
    EML.raid.ResetHistoryView()
    EML.Refresh()
    scroll:UpdateScrollChildRect()
    scroll:SetVerticalScroll(listOpen and EML.raid.listScroll or 0)
end

function EML.raid.OpenHistory()
    EML.raid.listOpen = true
    EML.raid.ResetHistoryView()
end

-- The record CONTINUE resumes: one that EML.raid.Use accepts, preferring one with no other lockout to claim.
function EML.raid.Resumable()
    local lockout, fallback = EML.raid.lockout, nil
    for _, raid in ipairs(EZMasterLootDB.raids) do
        if EML.raid.Matches(raid, EML.raid.zone)
            and (not lockout or not raid.lockout or raid.lockout == lockout) then
            if not raid.lockout or raid.lockout == lockout then return raid end
            fallback = fallback or raid
        end
    end
    return fallback
end

function EML.raid.AddNewButton(x, y)
    local button = AddActionButton("raidNew", {"START NEW", nil, 0.50, 0.85, 0.60}, 110, 22,
        "Start a new record for the current raid instance", function()
            if S.testMode then
                print("|cffff5555EZMasterLoot:|r Switch to live mode before starting a raid record.")
            elseif EML.raid.New() then
                EML.raid.Browse(EML.raid.active)
            end
        end)
    button:SetPoint("TOPLEFT", S.rowsFrame, "TOPLEFT", x, y)
end

-- Shown while in a raid that nothing is recording.
function EML.raid.AddBanner(y)
    local zone = EML.raid.zone
    local height = zone.invalid and 30 or 66
    local banner = AcquireRow("raidBanner", function()
        local frame = CreateFrame("Frame", nil, S.rowsFrame)
        frame.background = frame:CreateTexture(nil, "BACKGROUND")
        frame.background:SetAllPoints()
        frame.background:SetColorTexture(0.11, 0.115, 0.14, 1)
        frame.accent = CreateSelectionIndicator(frame)
        frame.accent:ClearAllPoints()
        frame.accent:SetPoint("TOPLEFT")
        frame.accent:SetPoint("BOTTOMLEFT")
        frame.accent:SetWidth(3)
        frame.text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        frame.text:SetPoint("TOPLEFT", 8, -8)
        frame.detail = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        frame.detail:SetPoint("TOPLEFT", 8, -23)
        frame.detail:SetWidth(314)
        frame.detail:SetJustifyH("LEFT")
        frame.detail:SetWordWrap(false)
        return frame
    end)
    banner:SetSize(329, height)
    banner:SetPoint("TOPLEFT", S.rowsFrame, "TOPLEFT", 0, y)
    banner.text:SetText(zone.invalid and "Waiting for raid information..." or "Not recording yet")
    banner.detail:SetText(zone.invalid and "" or "You're in " .. zone.name .. ".")
    if not zone.invalid then
        local x = 8
        local raid = EML.raid.Resumable()
        if raid then
            local when = raid.started and (date("%Y-%m-%d", raid.started) == date("%Y-%m-%d")
                and "TODAY" or date("%b %d", raid.started))
            local button = AddActionButton("raidContinue",
                {"CONTINUE" .. (when and (" " .. when) or ""), nil, 1, 0.78, 0.43}, 170, 22,
                "Keep recording into your " .. raid.name .. " history", function()
                    if S.testMode then
                        print("|cffff5555EZMasterLoot:|r Switch to live mode before resuming a raid record.")
                    elseif EML.raid.Use(raid) then
                        EML.raid.Browse(raid)
                    end
                end)
            button:SetPoint("TOPLEFT", S.rowsFrame, "TOPLEFT", x, y - 38)
            x = 211
        end
        EML.raid.AddNewButton(x, y - 38)
    end
    return y - height - 6
end

function EML.raid.FormatDate(raid)
    if not raid.started then return raid.label end
    local clock = date("%I:%M %p", raid.started):gsub("^0", "")
    if date("%Y-%m-%d", raid.started) == date("%Y-%m-%d") then return "Today " .. clock end
    local year = date("%Y", raid.started)
    return date("%b %d", raid.started) .. (year ~= date("%Y") and (" " .. year) or "") .. ", " .. clock
end

function EML.raid.CreateListRow()
    local row = CreateFrame("Button", nil, S.rowsFrame)
    row.background = row:CreateTexture(nil, "BACKGROUND")
    row.background:SetAllPoints()
    EML.RoundTexture(row.background)
    row.background:SetColorTexture(0.11, 0.115, 0.14, 1)
    row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
    row.highlight:SetAllPoints()
    row.highlight:SetColorTexture(1, 1, 1, 0.04)
    row.selection = CreateSelectionIndicator(row)
    row.disclosure = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    row.disclosure:Hide()
    row.chevron = row:CreateTexture(nil, "ARTWORK")
    row.chevron:SetPoint("RIGHT", -12, 0)
    row.chevron:SetSize(14, 14)
    row.chevron:SetTexture(EML.MEDIA .. "chevron.tga")
    row.chevron:SetVertexColor(0.72, 0.75, 0.80)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    row.text:SetPoint("TOPLEFT", 14, -8)
    row.text:SetWidth(244)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.date = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.date:SetPoint("BOTTOMLEFT", 14, 8)
    row.date:SetTextColor(0.61, 0.64, 0.68)
    row.deleteButton = CreateDeleteButton(row)
    row.deleteButton:ClearAllPoints()
    row.deleteButton:SetPoint("RIGHT", row, "RIGHT", -32, 0)
    row.deleteButton.tooltip = "Delete this raid record"
    row.stripe = row:CreateTexture(nil, "ARTWORK")
    for _, bar in ipairs({row.stripe, row.selection}) do
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", 0, -6)
        bar:SetPoint("BOTTOMLEFT", 0, 6)
        bar:SetWidth(4)
    end
    row:RegisterForClicks("LeftButtonUp")
    return row
end

-- Global is brand gold. Other raids keep the same colour every time, chosen from their name.
function EML.raid.Color(raid)
    if not raid then return 1, 0.78, 0.43 end
    local name = raid.name or ""
    if name:find("Hyjal", 1, true) then return 0.53, 0.85, 0.65 end
    if name:find("Black Temple", 1, true) then return 0.73, 0.61, 0.95 end
    local palette = {{0.49, 0.77, 0.94}, {0.95, 0.60, 0.70}, {0.94, 0.64, 0.42}, {0.44, 0.84, 0.81}}
    local sum = 0
    for i = 1, #name do sum = sum + name:byte(i) end
    return unpack(palette[sum % #palette + 1])
end

-- Raids reset Tuesdays at 7am Pacific. 486000 is Tuesday 15:00 UTC (7am PST) just after the Unix epoch.
function EML.raid.Week(timestamp)
    local function Reset(week)
        local reset = 486000 + week * 604800
        local month = tonumber(date("!%m", reset)) or 1
        local day = tonumber(date("!%d", reset)) or 1
        -- US daylight saving: second Sunday of March to first Sunday of November.
        if (month > 3 and month < 11) or (month == 3 and day >= 10) or (month == 11 and day < 3) then
            return reset - 3600
        end
        return reset
    end
    local week = math.floor((timestamp - 486000 + 3600) / 604800)
    if timestamp < Reset(week) then week = week - 1 end
    return week, Reset(week)
end

function EML.raid.WeekTitle(raid)
    if not raid.started then return "EARLIER" end
    local week, start = EML.raid.Week(raid.started)
    local current = EML.raid.Week(time())
    if week == current then return "THIS WEEK" end
    if week == current - 1 then return "LAST WEEK" end
    local year = date("%Y", start)
    return "WEEK OF " .. date("%b %d", start) .. (year ~= date("%Y") and (" " .. year) or "")
end

function EML.raid.CanDelete(raid)
    if raid == EML.raid.active or S.currentCorpseID or #S.trackedRolls > 0
        or next(S.pendingAwards) or next(rollCopies.pending) or nativeAward.context then
        print("|cffff5555EZMasterLoot:|r Leave the raid and finish loot tracking before deleting this record.")
        return false
    end
    return true
end

function EML.raid.Delete(raid)
    if EML.raid.confirmDelete ~= raid then
        print("|cffff5555EZMasterLoot:|r Raid selection changed; click the trash icon again.")
        return
    end
    if not EML.raid.CanDelete(raid) then return end
    for i, saved in ipairs(EZMasterLootDB.raids) do
        if saved == raid then table.remove(EZMasterLootDB.raids, i); break end
    end
    for key, id in pairs(EZMasterLootDB.raidSelections) do
        if id == raid.id then EZMasterLootDB.raidSelections[key] = nil end
    end
    if EML.raid.selected == raid then EML.raid.selected, EML.raid.listOpen = nil, true end
    EML.raid.confirmDelete = nil
    EML.Refresh()
end

function EML.raid.ClearUnassigned()
    if EML.raid.confirmDelete ~= "unassigned" then return end
    EZMasterLootDB.history = {}
    EML.raid.ResetHistoryView()
    EML.Refresh()
end

-- addRecord, when given, shows only the open record's card with its loot underneath.
function EML.raid.RenderList(y, addRecord)
    if not addRecord and S.mainFrame.historySearch then
        S.mainFrame.historySearch:ClearFocus()
        S.mainFrame.historySearch:Hide()
    end
    if EML.raid.zone and not EML.raid.active and not S.testMode then
        y = EML.raid.AddBanner(y)
    end
    local function addRow(raid, name, detail, history, recording)
        local row = AcquireRow("raidListRow", EML.raid.CreateListRow)
        row:SetSize(329, 46)
        row:SetPoint("TOPLEFT", S.rowsFrame, "TOPLEFT", 0, y)
        row.raid = raid
        row.text:SetText(name)
        row.date:SetText(detail .. "  |  " .. #history .. (#history == 1 and " award" or " awards")
            .. (recording and "  |  |cff80d999recording|r" or ""))
        local open = addRecord and raid == EML.raid.selected
        row.disclosure:SetText(open and "-" or "+")
        -- The chevron art points right; turn it down while the record is open.
        row.chevron:SetRotation(open and -math.pi / 2 or 0)
        SetRowSelected(row, open)
        row.background:SetColorTexture(0.11, 0.115, 0.14, 1)
        local r, g, b = EML.raid.Color(raid)
        row.text:SetTextColor(r, g, b)
        row.stripe:SetColorTexture(r, g, b, 1)
        row.selection:SetColorTexture(r, g, b, 1)
        row:SetScript("OnClick", function() EML.raid.Browse(raid, open) end)
        local key = raid or "unassigned"
        row.deleteButton.tooltip = raid and "Delete this raid record" or "Clear unsorted loot (raid records are kept)"
        row.deleteButton:Show()
        row.deleteButton:SetScript("OnClick", function()
            if raid and not EML.raid.CanDelete(raid) then return end
            EML.raid.confirmDelete = key
            EML.Refresh()
        end)
        y = y - 50
        if EML.raid.confirmDelete == key then
            AddHint(raid and "Delete this raid record and its loot?" or "Clear all unsorted loot?", y - 5)
            local confirm = AddActionButton("raidDeleteConfirm", {"CONFIRM", nil, 1, 0.47, 0.40}, 75, 22,
                raid and "Permanently delete this raid record" or "Permanently clear unsorted loot", function()
                    if raid then EML.raid.Delete(raid) else EML.raid.ClearUnassigned() end
                end)
            confirm:SetPoint("TOPLEFT", S.rowsFrame, "TOPLEFT", 179, y)
            local cancel = AddActionButton("raidDeleteCancel", {"CANCEL", nil, 0.8, 0.8, 0.8}, 70, 22,
                "Keep this history", function()
                    EML.raid.confirmDelete = nil
                    EML.Refresh()
                end)
            cancel:SetPoint("TOPLEFT", S.rowsFrame, "TOPLEFT", 259, y)
            y = y - 28
        end
        if open then y = addRecord(y) end
    end
    local function addHeader(title)
        AddLabel(S.rowsFrame, "|cff9ba1ad" .. title .. "|r", y - 2, "GameFontHighlightSmall")
        y = y - 20
    end
    local week
    if not addRecord or not EML.raid.selected then
        -- The Global card has no record of its own, so its count spans every history.
        local all = {}
        for i = 1, #EZMasterLootDB.history do all[#all + 1] = EZMasterLootDB.history[i] end
        for _, raid in ipairs(EZMasterLootDB.raids) do
            for i = 1, #raid.history do all[#all + 1] = raid.history[i] end
        end
        addRow(nil, "Global", "All raids and unsorted loot", all)
    end
    for _, raid in ipairs(EZMasterLootDB.raids) do
        if not addRecord or raid == EML.raid.selected then
            local title = EML.raid.WeekTitle(raid)
            if title ~= week then
                week = title
                addHeader(title)
            end
            addRow(raid, raid.name, EML.raid.FormatDate(raid), raid.history, raid == EML.raid.active)
        end
    end
    return y
end

function EML.raid.AddUseButton(y)
    local selected = EML.raid.selected
    if not (selected and EML.raid.zone and selected ~= EML.raid.active) then return y end
    local useButton = AddActionButton("raidUse", {"USE", nil, 1, 0.78, 0.43}, 55, 22,
        "Resume the selected raid record in its matching instance", function()
            if S.testMode then
                print("|cffff5555EZMasterLoot:|r Switch to live mode before resuming a raid record.")
            elseif EML.raid.selected ~= selected then
                print("|cffff5555EZMasterLoot:|r Raid selection changed; select USE again.")
            elseif EML.raid.Use(selected) then
                EML.raid.Browse(selected)
            end
        end)
    useButton:SetPoint("TOPLEFT", S.rowsFrame, "TOPLEFT", 0, y)
    return y - 28
end

local function RefreshHistory(y, classes)
    local viewing = EML.raid.readOnly
    local history = viewing and EML.Sync.History() or EML.raid.History()
    local selectedRaid = not viewing and EML.raid.selected
    local players, playerNames, playerEntries, playerClasses, items, itemByKey = {}, {}, {}, {}, {}, {}
    local allPlayerNames = {}
    local searchItems, searchItemByKey = {}, {}
    local query = string.lower(S.historySearch)
    local function AddEntryToItem(groups, groupsByKey, entry)
        local item = tostring(entry.item or "Unknown item")
        local key, itemID = HistoryItemKey(entry)
        local group = groupsByKey[key]
        if not group then
            group = {key = key, item = item, itemID = itemID, entries = {}}
            groupsByKey[key] = group
            groups[#groups + 1] = group
        end
        group.entries[#group.entries + 1] = entry
        return group
    end
    if selectedRaid then
        for key, participant in pairs(selectedRaid.participants) do
            allPlayerNames[key] = participant.name
            playerClasses[key] = participant.class
            if string.find(key, query, 1, true) then
                playerNames[key], playerEntries[key] = participant.name, {}
                players[#players + 1] = key
            end
        end
    end
    for _, entry in ipairs(history) do
        local player = tostring(entry.recipient or "Unknown")
        local playerKey = string.lower(player)
        local class = PlayerClass(classes, player, entry)
        if not class then
            class = PlusClass(classes, player)
            if class then entry.class = class end
        end
        if class and not playerClasses[playerKey] then playerClasses[playerKey] = class end
        if not allPlayerNames[playerKey] then
            allPlayerNames[playerKey] = player
        end
        if query ~= "" then
            local group = AddEntryToItem(searchItems, searchItemByKey, entry)
            local itemName = tostring(entry.item or "Unknown item"):gsub("|c%x%x%x%x%x%x%x%x", "")
                :gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
            if string.find(string.lower(itemName), query, 1, true) then group.matches = true end
        end
        if string.find(playerKey, query, 1, true) then
            if not playerNames[playerKey] then
                playerNames[playerKey] = player
                playerEntries[playerKey] = {}
                players[#players + 1] = playerKey
            end
            playerEntries[playerKey][#playerEntries[playerKey] + 1] = entry
        end
    end
    table.sort(players)
    if S.historyExpandedPlayer and not allPlayerNames[S.historyExpandedPlayer] then
        S.historyExpandedPlayer, S.historyItem = nil, nil
    end
    for _, group in ipairs(searchItems) do
        if group.matches then
            items[#items + 1] = group
            itemByKey[group.key] = group
        end
    end
    local itemSearch = #items > 0
    if not itemSearch and S.historyExpandedPlayer then
        for _, entry in ipairs(playerEntries[S.historyExpandedPlayer] or {}) do
            AddEntryToItem(items, itemByKey, entry)
        end
    end
    if not itemSearch and S.historyItem and not itemByKey[S.historyItem] then S.historyItem = nil end

    local function AddRecord(y)
        if not viewing then y = EML.raid.AddUseButton(y) end
    local search = AcquireRow("historySearch", CreateHistorySearch)
    S.mainFrame.historySearch = search
    search:SetPoint("TOPLEFT", S.rowsFrame, "TOPLEFT", 0, y)
    if search:GetText() ~= S.historySearch then search:SetText(S.historySearch) end
    if S.historySearch == "" then search.placeholder:Show() else search.placeholder:Hide() end
    y = y - 34
    y = AddRecentHistory(y, history, playerClasses, itemSearch)

    if #history == 0 and #players == 0 then
        AddHint(viewing and "No awards to show yet." or "No loot history yet. Award loot to build your history.", y)
        y = y - 24
    elseif itemSearch then
        y = AddHistoryItems(items, y, classes, nil, true)
    elseif #players == 0 then
        AddHint("No matching items or players. Try a different search.", y)
        y = y - 24
    else
        for _, playerKey in ipairs(players) do
            local selectedPlayer = playerKey
            local expanded = playerKey == S.historyExpandedPlayer
            local row = AcquireRow("historyPlayerRow", CreateHistoryPlayerRow)
            row:SetSize(329, 28)
            row:SetPoint("TOPLEFT", 0, y)
            row.text:SetText(playerNames[playerKey])
            SetClassTextColor(row.text, playerClasses[playerKey], 1, 0.82, 0)
            local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[playerClasses[playerKey] or ""]
            if color then
                row.stripe:SetColorTexture(color.r, color.g, color.b, 1)
            else
                row.stripe:SetColorTexture(1, 0.82, 0, 1)
            end
            row.disclosure:SetText(expanded and "-" or "+")
            row.chevron:SetRotation(expanded and -math.pi / 2 or 0)
            row.expanded = expanded
            local count = #playerEntries[playerKey]
            local standing
            if viewing then
                standing = EML.Sync.Standing(playerKey)
            elseif selectedRaid then
                standing = selectedRaid.plusPlayers[playerKey]
            end
            row.count:SetText(tostring(count))
            row.unit:SetText((count == 1 and "item" or "items")
                .. (standing and ("  |cffffc66d+" .. standing.count .. "|r") or ""))
            SetRowSelected(row, expanded)
            row:SetScript("OnClick", function(_, button)
                if button == "LeftButton" then
                    S.historyDelete = nil
                    if S.historyExpandedPlayer == selectedPlayer then
                        S.historyExpandedPlayer = nil
                    else
                        S.historyExpandedPlayer = selectedPlayer
                    end
                    S.historyItem = nil
                    EML.Refresh()
                end
            end)
            row.deleteButton.tooltip = "Delete this player's loot history"
            if count > 0 and expanded and not viewing then row.deleteButton:Show() else row.deleteButton:Hide() end
            row.deleteButton:SetScript("OnClick", function()
                RequestHistoryDelete(selectedPlayer, nil, playerEntries[selectedPlayer])
            end)
            row:SetScript("OnEnter", function(self)
                if count > 0 and not viewing then self.deleteButton:Show() end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(ColorPlayerName(playerNames[selectedPlayer], playerClasses[selectedPlayer]))
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function(self)
                if not self.expanded and not self:IsMouseOver() then self.deleteButton:Hide() end
                GameTooltip:Hide()
            end)
            y = y - 32
            y = AddHistoryDeleteControls(y, selectedPlayer, nil)
            if expanded then y = AddHistoryItems(items, y, classes, playerClasses[playerKey]) end
        end
    end
        return y
    end

    -- With no raid records, Global is the only card, so it stays open.
    if viewing then return AddRecord(y) end
    local open = not EML.raid.listOpen or not EML.raid.HasRecords()
    return EML.raid.RenderList(y, open and AddRecord or nil)
end

S.RefreshHistory = RefreshHistory
