-- The tabs as seen by someone following the loot master.
local _, EML = ...
local S = EML.private
local CleanName, RosterClasses, PlayerClass = S.CleanName, S.RosterClasses, S.PlayerClass
local ColorPlayerName, ItemAccent, PlusClass = S.ColorPlayerName, S.ItemAccent, S.PlusClass
local rollCopies, SameRollPriority = S.rollCopies, S.SameRollPriority
local AcquireRow, AddLabel, AddHint = S.AcquireRow, S.AddLabel, S.AddHint
local CreateListRow, SetRowSelected = S.CreateListRow, S.SetRowSelected
local UpdateRollBar, RefreshHistory = S.UpdateRollBar, S.RefreshHistory

local function AddMirrorStatus(y)
    local age = EML.Sync.Age()
    if age >= EML.Sync.STALE_SECONDS then
        AddHint("Connection lost. Last updated " .. math.floor(age) .. "s ago.", y)
        y = y - 24
    end
    return y
end

function EML.RenderMirrorStandings(y, classes)
    local info, players = EML.Sync.Standings()
    if not info then
        AddHint("Waiting for the loot master's standings.", y)
        return y - 24
    end
    local title, detail = "Global", "Not tied to a raid"
    if info.state == "test" then
        title, detail = "|cffffc66dTEST MODE|r", "Simulated standings"
    elseif info.state == "raid" then
        title, detail = info.name, EML.raid.FormatDate(info)
    elseif info.state == "none" then
        title, detail = "Standings", "No raid record selected"
    end
    EML.raid.StandingsHeader(false, {name = title, detail = detail})
    y = AddMirrorStatus(y)
    if info.state == "none" then
        AddHint("The loot master has not chosen a raid record.", y)
        return y - 24
    elseif not info.plusEnabled then
        AddHint("The loot master has MS > OS +1 turned off.", y)
        return y - 24
    elseif #players == 0 then
        AddHint("No players recorded yet.", y)
        return y - 24
    end
    for _, player in ipairs(players) do
        local row = AcquireRow("mirrorPlayer", function()
            local r = EML.raid.CreatePlusRow()
            for _, button in pairs(r.iconButtons) do button:Hide() end
            return r
        end)
        row:SetPoint("TOPLEFT", 0, y)
        EML.raid.FillPlusRow(row, player, PlayerClass(classes, player.name, player))
        y = y - 33
    end
    return y
end

function EML.RenderMirrorHistory(y, classes)
    EML.raid.readOnly = true
    local leader = CleanName(EML.Sync.Leader())
    AddLabel(S.rowsFrame, "Viewing " .. ColorPlayerName(leader, PlusClass(classes, leader))
        .. "'s history", y, "GameFontHighlight")
    y = AddMirrorStatus(y - 22)
    local info = EML.Sync.Standings()
    if not info or info.state == "none" then
        -- The search box is otherwise kept across redraws.
        if S.mainFrame.historySearch then S.mainFrame.historySearch:Hide() end
        AddHint(info and "The loot master has not chosen a raid record."
            or "Waiting for the loot master's history.", y)
        return y - 24
    end
    local title = "Outside a raid record, last 12 hours"
    if info.state == "test" then
        title = "|cffffc66dTEST MODE|r  simulated awards"
    elseif info.state == "raid" then
        title = info.name .. "  |cff9ba1ad" .. EML.raid.FormatDate(info) .. "|r"
    end
    AddLabel(S.rowsFrame, title, y, "GameFontNormal")
    return RefreshHistory(y - 22, classes)
end

function EML.RenderMirrorRules(y)
    local leader = CleanName(EML.Sync.Leader())
    AddLabel(S.rowsFrame, "Viewing " .. ColorPlayerName(leader, PlusClass(RosterClasses(), leader))
        .. "'s rules", y, "GameFontHighlight")
    y = AddMirrorStatus(y - 24)
    for _, field in ipairs({{"lootRules", "Loot rules"}, {"discordLink", "Discord"}}) do
        local key = field[1]
        local card = AcquireRow(key .. "MirrorCard", function()
            local c = EML.raid.CreateRulesCard(key, field[2])
            c.rulesCard = "mirror"
            c.announce:Hide()
            c.hint:SetText("Click the text to select and copy it")
            -- Still an edit box so the text can be copied; typing is undone.
            c.edit:SetScript("OnTextChanged", function(self)
                if self:GetText() ~= c.value then self:SetText(c.value) end
            end)
            c.edit:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
            return c
        end)
        card:SetPoint("TOPLEFT", S.rowsFrame, "TOPLEFT", 0, y)
        card.value = EML.Sync.Text(key)
        if card.edit:GetText() ~= card.value then card.edit:SetText(card.value) end
        y = y - 172
    end
    return y
end

function EML.MirrorActiveRoll()
    if EML.Sync.Age() >= EML.Sync.STALE_SECONDS then return nil end
    for _, roll in ipairs(EML.Sync.Rolls()) do
        if not roll.finished then return roll end
    end
end

local function RedrawMirror()
    if not (S.mainFrame and S.mainFrame:IsShown()) then return EML.UpdateActiveRollBar() end
    local tooltip = S.mainFrame.historyRollTooltip
    local offset = tooltip and tooltip:IsShown() and tooltip.scroll:GetVerticalScroll()
    EML.Refresh()
    -- Redrawing closes the roll tooltip, so reopen it for the award still under the mouse.
    if not (EML.raid.readOnly and S.mainFrame.scroll:IsMouseOver()) then return end
    for index = 1, S.rowsFrame.used.historyDetail or 0 do
        local row = S.rowsFrame.pool.historyDetail[index]
        if row:IsMouseOver() then
            row:GetScript("OnEnter")(row)
            if offset then S.mainFrame.historyRollTooltip.scroll:SetVerticalScroll(offset) end
            return
        end
    end
end

function EML.SyncChanged()
    if EML.Sync.Active() then
        for _, roll in ipairs(EML.Sync.Rolls()) do
            if not roll.finished then
                roll.watched = true
            elseif roll.watched then
                roll.watched = nil
                local leader, ties = rollCopies.Leader(roll)
                local text = "|cffb0b0b0No rolls received|r"
                if leader then
                    local name = ColorPlayerName(leader.name, PlusClass(RosterClasses(), leader.name))
                    text = (ties > 1 and "|cffffc66dTie (" .. ties .. "):|r [" or "|cff80e699Winner:|r [")
                        .. leader.kind .. "] " .. name .. " (" .. leader.value .. ")"
                end
                if roll.trackingInterrupted then text = "|cffff7777Verify:|r " .. text end
                local bar = EML.activeRollBar
                table.insert(EML.activeRollResults, 1, {
                    item = (roll.testMode and "|cff33ff99[TEST]|r " or "") .. EML.DisplayItem(roll.item),
                    link = roll.item, icon = roll.icon, text = text,
                    expires = GetTime() + EZMasterLootDB.minibarSeconds,
                    shownInMinibar = bar and bar:IsShown() and bar.row:IsShown() and bar.row.rollSession == roll,
                })
            end
        end
    end
    RedrawMirror()
end

local mirrorClock
function EML.UpdateMirror(now)
    if not (EML.Sync and EML.Sync.Active()) then return end
    local roll, age = EML.MirrorActiveRoll(), EML.Sync.Age()
    local clock = (roll and math.max(0, math.ceil(roll.deadline - now)) or "")
        .. ":" .. (age >= EML.Sync.STALE_SECONDS and math.floor(age / 15) or "")
    if clock ~= mirrorClock then
        mirrorClock = clock
        RedrawMirror()
    end
    if not roll then return end
    if S.mainFrame and S.mainFrame:IsShown() and S.activeTab == "loot" then
        for i = 1, (S.rowsFrame.used.rollBar or 0) do
            local bar = S.rowsFrame.pool.rollBar[i]
            if bar.rollSession == roll then UpdateRollBar(bar, roll, now) end
        end
    end
    local minibar = EML.activeRollBar
    if minibar and minibar:IsShown() and minibar.row:IsShown() then
        EML.UpdateCountdownBar(minibar.row.progress, roll, now, 200)
    end
end

-- The Loot tab for someone following the loot master: everything shown, nothing to press.
function EML.RenderMirror(y, classes)
    local leader = CleanName(EML.Sync.Leader())
    AddLabel(S.rowsFrame, "Viewing " .. ColorPlayerName(leader, PlusClass(classes, leader))
        .. "'s loot", y, "GameFontHighlight")
    y = y - 24
    local age = EML.Sync.Age()
    if age >= EML.Sync.STALE_SECONDS then
        AddHint("Connection lost. Last updated " .. math.floor(age) .. "s ago.", y)
        y = y - 24
    end

    local function itemRow(data)
        local item = data.item
        local row = AcquireRow("mirrorItem", function()
            local r = CreateListRow("loot")
            r.subtitle = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            r.subtitle:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 10, 1)
            return r
        end)
        row:SetSize(329, 50)
        row:SetPoint("TOPLEFT", 0, y)
        row.text:ClearAllPoints()
        if data.subtitle then
            row.text:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, -2)
        else
            row.text:SetPoint("LEFT", row.icon, "RIGHT", 10, 0)
        end
        row.subtitle:SetText(data.subtitle or "")
        row.text:SetText(EML.DisplayItem(item))
        row.icon:SetTexture(data.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        local red, green, blue = ItemAccent(item)
        row.qualityEdge:SetColorTexture(red, green, blue, 0.85)
        row.iconBorder:SetColorTexture(red, green, blue, 0.9)
        SetRowSelected(row, data.selected)
        row.background:SetColorTexture(0.11, 0.115, 0.14, 1)
        row.trackingLabel:Hide()
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if item:find("|Hitem:", 1, true) and GameTooltip.SetHyperlink then
                GameTooltip:SetHyperlink(item)
            else
                GameTooltip:SetText(item)
            end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        y = y - 54
    end

    local function createRollRow()
        local row = CreateListRow("roll")
        -- With no award buttons, the columns sit further right so full names fit.
        EML.StyleRollRow(row, 194, 224, 254)
        row.won = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.won:SetPoint("RIGHT", -7, 0)
        row.won:SetText("WON")
        return row
    end

    local function rollPanel(roll)
        AddLabel(S.rowsFrame, (roll.testMode and "|cff33ff99[TEST]|r " or "")
            .. (roll.finished and "ROLL COMPLETE" or "ACTIVE ROLL"), y - 8, "GameFontNormalLarge")
        if not roll.finished then
            local countdown = AddLabel(S.rowsFrame, "|cffffc66d"
                .. math.max(0, math.ceil(roll.deadline - GetTime())) .. "s|r", y - 8, "GameFontNormalLarge")
            countdown:ClearAllPoints()
            countdown:SetPoint("TOPRIGHT", S.rowsFrame, "TOPLEFT", 325, y - 8)
        end
        local background = AcquireRow("rollBarBackground", function()
            return S.rowsFrame:CreateTexture(nil, "BACKGROUND")
        end)
        background:SetPoint("TOPLEFT", 0, y - 46)
        background:SetSize(329, 5)
        background:SetColorTexture(0.165, 0.18, 0.215, 1)
        local bar = AcquireRow("rollBar", function() return S.rowsFrame:CreateTexture(nil, "ARTWORK") end)
        bar:SetPoint("TOPLEFT", 0, y - 46)
        bar:SetSize(329, 5)
        bar.rollSession = roll
        UpdateRollBar(bar, roll, GetTime())
        local best, ties = rollCopies.Leader(roll)
        local status = "|cff80d997Main spec|r / |cff86b9edOff spec|r"
        if best and ties > 1 then
            status = "|cffffc66d" .. (roll.finished and "TIE (" or "TIED LEAD (")
                .. ties .. (roll.finished and ") - reroll required" or ")") .. "|r"
        elseif best and roll.awarded then
            status = "NEXT: " .. ColorPlayerName(best.name, PlusClass(classes, best.name))
                .. " (" .. best.value .. ")"
        elseif not best and roll.awarded and #roll.rolls > 0 then
            status = "ALL ROLLERS AWARDED"
        end
        if roll.trackingInterrupted then status = "|cffff7866TRACKING INTERRUPTED|r" end
        local statusLabel = AddLabel(S.rowsFrame, status, y - 28, "GameFontHighlightSmall")
        statusLabel:SetWidth(321)
        statusLabel:SetWordWrap(false)
        y = y - 58
        if #roll.rolls == 0 then
            AddLabel(S.rowsFrame, roll.finished and "|cff9ba1adNo rolls received.|r"
                or "|cff9ba1adWaiting for rolls...|r", y - 4, "GameFontHighlightSmall")
            y = y - 28
        end
        for rank, entry in ipairs(roll.rolls) do
            local r = AcquireRow("mirrorRoll", createRollRow)
            r:SetSize(329, 34)
            r:SetPoint("TOPLEFT", 0, y)
            local won = rollCopies.WasAwarded(roll, entry.name)
            local leading = best and not won and SameRollPriority(roll, entry, best)
            local class = PlusClass(classes, entry.name)
            r.text:SetWidth(158)
            EML.PaintRollRow(r, roll, rank, entry, class, leading, ties)
            r.plus:SetText(roll.plusEnabled and (entry.kind == "MS" and ("+" .. entry.finalPlus) or "-") or "")
            if won then r.won:Show() else r.won:Hide() end
            y = y - 37
        end
        y = y - 12
    end

    -- Same order as the loot master's tab: each roll under its item, the selected item first.
    local unplaced, shown, hasSelected = {}, {}, false
    for _, roll in ipairs(EML.Sync.Rolls()) do unplaced[roll.id] = roll end
    for _, data in ipairs(EML.Sync.Loot()) do
        local slot = {item = data.item, icon = data.icon, subtitle = data.subtitle,
            selected = data.selected, roll = unplaced[data.rollID]}
        if data.rollID then unplaced[data.rollID] = nil end
        if slot.selected then
            table.insert(shown, 1, slot)
            hasSelected = true
        else
            shown[#shown + 1] = slot
        end
    end
    for _, roll in ipairs(EML.Sync.Rolls()) do
        if unplaced[roll.id] then shown[#shown + 1] = {item = roll.item, icon = roll.icon, roll = roll} end
    end
    if #shown == 0 then
        AddHint("Waiting for the loot master to open loot.", y)
        y = y - 24
    end
    for index, slot in ipairs(shown) do
        if index == 2 and hasSelected then
            AddLabel(S.rowsFrame, "|cff8c94a6NEXT ITEMS|r", y - 8, "GameFontHighlightSmall")
            y = y - 28
        end
        itemRow(slot)
        if slot.roll then rollPanel(slot.roll) end
    end
    return y
end
