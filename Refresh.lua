-- Redraws the main window for the selected tab.
local ADDON, EML = ...
local S = EML.private
local CleanName, RosterClasses, PlayerClass = S.CleanName, S.RosterClasses, S.PlayerClass
local ColorPlayerName, ItemAccent = S.ColorPlayerName, S.ItemAccent
local PlusPlayers, PlusClass, rollCopies = S.PlusPlayers, S.PlusClass, S.rollCopies
local ItemName, ItemLink, TrackItem = S.ItemName, S.ItemLink, S.TrackItem
local GetActiveRollForSlot, GetActiveRoll, IsTrackedRoll = S.GetActiveRollForSlot, S.GetActiveRoll, S.IsTrackedRoll
local RemoveRoll, CanAttachRoll, AttachRoll = S.RemoveRoll, S.CanAttachRoll, S.AttachRoll
local itemActions, rollActions, plusActions = S.itemActions, S.rollActions, S.plusActions
local RunPlusAction, RollPlus, SameRollPriority = S.RunPlusAction, S.RollPlus, S.SameRollPriority
local RunRollAction, RequestAward, RunItemAction = S.RunRollAction, S.RequestAward, S.RunItemAction
local CreateMainWindow, SetHeaderTabSelected = S.CreateMainWindow, S.SetHeaderTabSelected
local ClearRows, AcquireRow, AddLabel, AddHint = S.ClearRows, S.AcquireRow, S.AddLabel, S.AddHint
local AddActionButton, CreateDeleteButton = S.AddActionButton, S.CreateDeleteButton
local CreateListRow, SetRowSelected = S.CreateListRow, S.SetRowSelected
local UpdateRollBar, RefreshHistory = S.UpdateRollBar, S.RefreshHistory
local AddPlusDeleteControls = S.AddPlusDeleteControls

function EML.Refresh()
    if not S.mainFrame then CreateMainWindow() end
    EML.UpdateActiveRollBar()
    if S.confirmClearPlus and S.confirmClearPlus ~= PlusPlayers() then S.confirmClearPlus = false end
    if S.activeTab ~= "history" then S.historyDelete = nil end
    if S.activeTab ~= "plus" or not EZMasterLootDB.plusEnabled then
        S.confirmDeletePlus, EML.raid.plusMenu = nil, nil
    end
    ClearRows()
    if S.mainFrame.plusHeader and S.mainFrame.plusHeader:IsShown() then
        S.mainFrame.plusHeader:Hide()
        S.mainFrame.scroll:SetPoint("TOPLEFT", 12, -78)
    end
    SetHeaderTabSelected(S.mainFrame.lootTab, S.activeTab == "loot")
    SetHeaderTabSelected(S.mainFrame.historyTab, S.activeTab == "history")
    SetHeaderTabSelected(S.mainFrame.plusTab, S.activeTab == "plus")
    SetHeaderTabSelected(S.mainFrame.rulesTab, S.activeTab == "rules")
    local y = -4
    local classes = RosterClasses()
    local dialog = S.mainFrame.awardConfirmation
    if dialog and dialog:IsShown() then
        dialog.recipient:SetText("To: "
            .. ColorPlayerName(dialog.recipientName, PlusClass(classes, dialog.recipientName)))
    end
    
    if S.activeTab == "rules" and EML.Sync and EML.Sync.Active() then
        y = EML.RenderMirrorRules(y)
    elseif S.activeTab == "rules" then
        y = EML.RenderLootRules(y)
    elseif S.activeTab == "plus" and EML.Sync and EML.Sync.Active() then
        y = EML.RenderMirrorStandings(y, classes)
    elseif S.activeTab == "plus" and not S.testMode and EML.raid.zone and not EML.raid.active then
        AddHint("Select or start a raid in History to use raid standings.", y)
        y = y - 24
    elseif S.activeTab == "plus" and not EZMasterLootDB.plusEnabled then
        AddHint("Enable MS > OS +1 in Settings to use saved records.", y)
        y = y - 24
    elseif S.activeTab == "plus" then
        local players = {}
        for _, player in pairs(PlusPlayers()) do players[#players + 1] = player end
        table.sort(players, function(a, b) return string.lower(a.name) < string.lower(b.name) end)
        EML.raid.StandingsHeader(#players > 0)
        if #players == 0 then
            AddHint("No players recorded yet. Rolls and MS awards add players.", y)
            y = y - 24
        else
            for _, player in ipairs(players) do
                local selected = player
                local row = AcquireRow("plusPlayer", EML.raid.CreatePlusRow)
                row:SetPoint("TOPLEFT", 0, y)
                EML.raid.FillPlusRow(row, selected, PlayerClass(classes, selected.name, selected))
                for _, action in ipairs(plusActions) do
                    local selectedAction = action
                    local button = row.iconButtons[action[1]]
                    if button then
                        button.tooltip = action[7]
                        button:SetScript("OnClick", function()
                            RunPlusAction(selected, selectedAction)
                        end)
                    end
                end
                local menu = row.iconButtons.MENU
                menu.tooltip = "Reset or remove this player"
                menu:SetScript("OnClick", function()
                    S.confirmClearPlus, S.confirmDeletePlus = false, nil
                    EML.raid.plusMenu = EML.raid.plusMenu ~= selected and selected or nil
                    EML.Refresh()
                end)
                y = y - 33
                if EML.raid.plusMenu == selected then
                    y = EML.raid.PlusMenu(y, selected, plusActions[3], RunPlusAction, function()
                        local players = PlusPlayers()
                        local key = string.lower(CleanName(selected.name))
                        if S.activeTab ~= "plus" or not S.mainFrame:IsShown() or not EZMasterLootDB.plusEnabled
                            or players[key] ~= selected then
                            print("|cffff5555EZMasterLoot:|r This player entry is no longer available.")
                            return
                        end
                        EML.raid.plusMenu = nil
                        S.confirmClearPlus = false
                        S.confirmDeletePlus = {
                            players = players, key = key, player = selected,
                            name = selected.name, count = selected.count,
                        }
                        EML.Refresh()
                    end)
                end
                y = AddPlusDeleteControls(y, selected)
            end
        end
    elseif S.activeTab == "history" and EML.Sync and EML.Sync.Active() then
        y = EML.RenderMirrorHistory(y, classes)
    elseif S.activeTab == "history" then
        EML.raid.readOnly = false
        y = RefreshHistory(y, classes)
    elseif EML.Sync and EML.Sync.Active() then
        y = EML.RenderMirror(y, classes)
    else
        -- Loot tab (default)
        if S.testMode then
            AddLabel(S.rowsFrame, "|cffffc66dTEST MODE|r  |cff9ba1adsimulated loot; no real items move|r",
                y, "GameFontHighlight")
            y = y - 24
        end

        if #S.lootSlots == 0 then
            AddHint("No lootable items currently detected. Open a loot window.", y)
            y = y - 24
        end

        local displaySlots = {}
        for _, data in ipairs(S.lootSlots) do displaySlots[#displaySlots + 1] = data end
        local hasDetached
        for _, roll in ipairs(S.trackedRolls) do
            if not S.currentCorpseID or roll.session ~= S.currentCorpseID then
                hasDetached = true
                displaySlots[#displaySlots + 1] = {
                    slot = roll.slot, name = roll.item, icon = roll.icon, quality = roll.quality, roll = roll,
                }
            end
        end
        if hasDetached then
            AddHint("Reopen the original loot to award unlinked rolls.", y)
            y = y - 24
        end
        -- The selected item leads; the rest follow under "NEXT ITEMS".
        local hasSelected
        for index, data in ipairs(displaySlots) do
            if not data.roll and S.currentActiveSlot == data.slot then
                table.insert(displaySlots, 1, table.remove(displaySlots, index))
                hasSelected = true
                break
            end
        end
        for index, slotData in ipairs(displaySlots) do
            if index == 2 and hasSelected then
                AddLabel(S.rowsFrame, "|cff8c94a6NEXT ITEMS|r", y - 8, "GameFontHighlightSmall")
                y = y - 28
            end
            local slot = slotData.slot
            local detached = slotData.roll ~= nil
            local activeRoll = slotData.roll or GetActiveRollForSlot(slot)
            local selected = not detached and S.currentActiveSlot == slot
            local row = AcquireRow("loot", function()
                local r = CreateListRow("loot")
                r.subtitle = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                r.subtitle:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 10, 1)
                return r
            end)
            row:SetSize(329, 50)
            row:SetPoint("TOPLEFT", 0, y)
            local item = slotData.link or slotData.name or ItemName(slot)
            local subtitle = detached and "Unlinked roll" or (not S.testMode and S.currentCorpseName) or nil
            row.text:ClearAllPoints()
            if subtitle then
                row.text:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, -2)
            else
                row.text:SetPoint("LEFT", row.icon, "RIGHT", 10, 0)
            end
            row.subtitle:SetText(subtitle or "")
            row.text:SetText(EML.DisplayItem(item))
            row.icon:SetTexture(slotData.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            local red, green, blue = ItemAccent(item, slotData.quality)
            row.qualityEdge:SetColorTexture(red, green, blue, 0.85)
            row.iconBorder:SetColorTexture(red, green, blue, 0.9)
            SetRowSelected(row, selected)
            row.background:SetColorTexture(0.11, 0.115, 0.14, 1)
            if detached then
                row.trackingLabel:SetText("UNLINKED")
                row.trackingLabel:Show()
            else
                row.trackingLabel:Hide()
            end
            row:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                if detached then
                    GameTooltip:SetText(item)
                elseif not S.testMode and GameTooltip.SetLootItem then
                    GameTooltip:SetLootItem(slot)
                else
                    GameTooltip:SetText(ItemName(slot))
                end
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)

            row:SetScript("OnClick", function(self, button)
                if button == "LeftButton" and not detached then
                    if IsShiftKeyDown and IsShiftKeyDown() then
                        local link = not S.testMode and ItemLink(slot)
                        if not link then
                            print("|cffff5555EZMasterLoot:|r No item link is available.")
                        elseif not ChatEdit_InsertLink then
                            print("|cffff5555EZMasterLoot:|r Chat linking is unavailable.")
                        elseif not ChatEdit_InsertLink(link) then
                            print("|cffff5555EZMasterLoot:|r Open a chat input before linking an item.")
                        end
                    else
                        TrackItem(slot)
                    end
                end
            end)
            y = y - 54

            if selected then
                local track = AcquireRow("itemTrack", function()
                    local texture = S.rowsFrame:CreateTexture(nil, "BACKGROUND")
                    EML.RoundTexture(texture)
                    return texture
                end)
                track:SetPoint("TOPLEFT", row, "BOTTOMLEFT", 0, -2)
                track:SetSize(329, 28)
                track:SetColorTexture(0.055, 0.06, 0.075, 1)
                for i, action in ipairs(itemActions) do
                    local actionIndex = i
                    local setting = i == 2 and "bankCharacter" or (i == 3 and "disenchanterCharacter")
                    local reason = setting and EZMasterLootDB[setting] == ""
                        and ("Set a " .. (i == 2 and "bank character" or "disenchanter") .. " in Settings first.")
                    local tooltip = action[7]
                    if not setting then
                        local collecting = GetActiveRoll()
                        local linked = rollCopies.Resolve(slot)
                        if collecting and GetTime() < collecting.deadline then
                            if collecting ~= linked then
                                reason = "Wait for the current roll to finish."
                            elseif rollCopies.IsPending(collecting) then
                                reason = "Wait for the pending award to be confirmed."
                            end
                            if collecting == linked then
                                tooltip = tooltip .. "\nRestart the current roll and clear its entries."
                            end
                        elseif linked then
                            if rollCopies.IsPending(linked) then
                                reason = "Wait for the pending award to be confirmed."
                            elseif linked.distributed then
                                reason = "Reset or distribute this item's previous roll first."
                            else
                                tooltip = tooltip .. "\nRestart the completed roll and clear its entries."
                            end
                        end
                    end
                    local button = AddActionButton("itemAction", action, 107, 24,
                        reason and (tooltip .. "\nUnavailable: " .. reason) or tooltip, function()
                        RunItemAction(slot, actionIndex)
                    end)
                    button.text:SetText(({"Roll  MS / OS", "Bank", "Disenchant"})[i])
                    button.border:SetColorTexture(0, 0, 0, 0)
                    button.sheen:Hide()
                    button.topEdge:Hide()
                    if i == 1 then
                        button.background:SetColorTexture(0.165, 0.18, 0.215, 1)
                    else
                        button.background:SetColorTexture(0.055, 0.06, 0.075, 1)
                    end
                    button:SetAlpha(reason and 0.55 or 1)
                    button:SetPoint("TOPLEFT", row, "BOTTOMLEFT", 2 + (i - 1) * 109, -4)
                end
                y = y - 30
            end
            if detached and S.currentActiveSlot then
                local attachSlot, selectedData = S.currentActiveSlot, nil
                for _, candidate in ipairs(S.lootSlots) do
                    if candidate.slot == attachSlot then selectedData = candidate; break end
                end
                if CanAttachRoll(activeRoll, selectedData) then
                    local corpse, revision = S.currentCorpseID, S.lootRevision
                    local confirmed = S.attachConfirmation and S.attachConfirmation.roll == activeRoll
                        and S.attachConfirmation.corpse == corpse and S.attachConfirmation.slot == attachSlot
                        and S.attachConfirmation.revision == revision
                    local label = confirmed and "CONFIRM ATTACH" or "ATTACH ROLL"
                    local attach = AddActionButton("attachRoll", {label, nil, 1, 0.78, 0.43}, 150, 24,
                        "Confirm the selected loot item belongs to this roll.", function()
                            local data
                            for _, candidate in ipairs(S.lootSlots) do
                                if candidate.slot == attachSlot then data = candidate; break end
                            end
                            if not IsTrackedRoll(activeRoll) or S.currentCorpseID ~= corpse
                                or S.currentActiveSlot ~= attachSlot or S.lootRevision ~= revision
                                or not CanAttachRoll(activeRoll, data) then
                                S.attachConfirmation = nil
                                print("|cffff5555EZMasterLoot:|r Loot changed; select the item again.")
                                EML.Refresh()
                                return
                            end
                            if confirmed and S.attachConfirmation and S.attachConfirmation.roll == activeRoll
                                and S.attachConfirmation.corpse == corpse and S.attachConfirmation.slot == attachSlot
                                and S.attachConfirmation.revision == revision then
                                AttachRoll(activeRoll, data)
                            else
                                S.attachConfirmation = {roll = activeRoll, corpse = corpse, slot = attachSlot, revision = revision}
                            end
                            EML.Refresh()
                        end)
                    attach:SetPoint("TOPLEFT", row, "BOTTOMLEFT", 0, -4)
                    y = y - 30
                end
            end

            if activeRoll then
                local displayedSession, displayedRevision = S.currentCorpseID, S.lootRevision
                local rowCount = #activeRoll.rolls
                AddLabel(S.rowsFrame, activeRoll.finished and "ROLL COMPLETE" or "ACTIVE ROLL",
                    y - 8, "GameFontNormalLarge")
                local cancelRight = 329
                if not activeRoll.finished then
                    local countdown = AddLabel(S.rowsFrame, "|cffffc66d"
                        .. math.max(0, math.ceil(activeRoll.deadline - GetTime())) .. "s|r", y - 8, "GameFontNormalLarge")
                    countdown:ClearAllPoints()
                    countdown:SetPoint("TOPRIGHT", S.rowsFrame, "TOPLEFT", 325, y - 8)
                    cancelRight = 276
                end

                local barBackground = AcquireRow("rollBarBackground", function()
                    return S.rowsFrame:CreateTexture(nil, "BACKGROUND")
                end)
                barBackground:SetPoint("TOPLEFT", 0, y - 46)
                barBackground:SetSize(329, 5)
                barBackground:SetColorTexture(0.165, 0.18, 0.215, 1)
                local bar = AcquireRow("rollBar", function()
                    return S.rowsFrame:CreateTexture(nil, "ARTWORK")
                end)
                bar:SetPoint("TOPLEFT", 0, y - 46)
                bar:SetSize(329, 5)
                bar.rollSession = activeRoll
                UpdateRollBar(bar, activeRoll, GetTime())
                local leader, ties = rollCopies.Leader(activeRoll)
                local status = "|cff80d997Main spec|r / |cff86b9edOff spec|r"
                if leader and ties > 1 then
                    status = "|cffffc66d" .. (activeRoll.finished and "TIE (" or "TIED LEAD (")
                        .. ties .. (activeRoll.finished and ") - reroll required" or ")") .. "|r"
                elseif leader and activeRoll.awarded then
                    status = "NEXT: " .. ColorPlayerName(leader.name, PlusClass(classes, leader.name))
                        .. " (" .. leader.value .. ")"
                elseif not leader and activeRoll.awarded and rowCount > 0 then
                    status = "ALL ROLLERS AWARDED"
                end
                if activeRoll.trackingInterrupted then status = "|cffff7866TRACKING INTERRUPTED|r" end
                local statusLabel = AddLabel(S.rowsFrame, status, y - 28, "GameFontHighlightSmall")
                statusLabel:SetWidth(321)
                statusLabel:SetWordWrap(false)

                local resetBtn = AddActionButton("resetAction",
                    {activeRoll.finished and "Clear roll" or "Cancel roll", nil, 0.65, 0.68, 0.72}, 80, 20,
                    "End this roll and clear its entries", function()
                        if IsTrackedRoll(activeRoll) and S.currentCorpseID == displayedSession
                            and S.lootRevision == displayedRevision then
                            if rollCopies.IsPending(activeRoll) then
                                print("|cffff5555EZMasterLoot:|r Wait for the pending award to be confirmed.")
                            else
                                RemoveRoll(activeRoll)
                            end
                        else
                            print("|cffff5555EZMasterLoot:|r This roll is no longer active.")
                        end
                        EML.Refresh()
                    end)
                resetBtn.border:SetColorTexture(0, 0, 0, 0)
                resetBtn.background:SetColorTexture(0, 0, 0, 0)
                resetBtn.sheen:Hide()
                resetBtn.topEdge:Hide()
                resetBtn:SetPoint("TOPRIGHT", S.rowsFrame, "TOPLEFT", cancelRight, y - 6)

                y = y - 58
                if rowCount == 0 then
                    AddLabel(S.rowsFrame, activeRoll.finished and "|cff9ba1adNo rolls received.|r"
                        or "|cff9ba1adWaiting for rolls...|r", y - 4, "GameFontHighlightSmall")
                    y = y - 28
                end
                local animateWinner = activeRoll.finished and not activeRoll.visualResultHandled
                    and not activeRoll.trackingInterrupted and ties == 1
                    and GetTime() - activeRoll.finishedAt <= 2
                if activeRoll.finished then activeRoll.visualResultHandled = true end
                for rank, entry in ipairs(activeRoll.rolls) do
                    local r = AcquireRow("roll", function()
                        local row = CreateListRow("roll")
                        row.deleteButton = CreateDeleteButton(row)
                        local give = CreateDeleteButton(row)
                        give:SetPoint("RIGHT", row, "RIGHT", -29, 0)
                        give.icon:SetSize(18, 18)
                        give.icon:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\media\\give.tga")
                        give.color, give.hoverColor = {1, 0.78, 0.43}, {1, 1, 1}
                        give.icon:SetVertexColor(unpack(give.color))
                        row.giveButton = give
                        give:SetSize(30, 24)
                        give.key = give:CreateTexture(nil, "BACKGROUND")
                        give.key:SetAllPoints()
                        EML.RoundTexture(give.key)
                        give.key:SetColorTexture(0.165, 0.18, 0.215, 1)
                        EML.StyleRollRow(row, 154, 186, 224)
                        row.appear = EML.CreateFade(row, 0, 1, 0.15)
                        return row
                    end)
                    r:SetSize(329, 34)
                    r:SetPoint("TOPLEFT", 0, y)
                    r.appear:Stop()
                    if S.mainFrame:IsShown() and not entry.seenInMain then
                        entry.seenInMain = true
                        r.appear:Play()
                    end
                    r.winnerGlow.animation:Stop()
                    r.winnerGlow:Hide()
                    local isLeader = leader and not rollCopies.WasAwarded(activeRoll, entry.name)
                        and SameRollPriority(activeRoll, entry, leader)
                    local class = PlusClass(classes, entry.name)
                    r.text:SetWidth(116)
                    EML.PaintRollRow(r, activeRoll, rank, entry, class, isLeader, ties)
                    if isLeader and animateWinner then
                        r.winnerGlow:Show()
                        r.winnerGlow.animation:Play()
                    end
                    if activeRoll.plusEnabled then
                        r.plus:SetText(entry.kind == "MS" and ("+" .. RollPlus(activeRoll, entry)) or "-")
                        r.plus:Show()
                    else
                        r.plus:Hide()
                    end
                    r.giveButton:Hide()
                    for _, action in ipairs(rollActions) do
                        if action[1] ~= "GIVE" or not detached then
                            local selectedAction, selectedEntry = action, entry
                            local awarded = action[1] == "GIVE" and rollCopies.WasAwarded(activeRoll, entry.name)
                            local buttonAction = awarded and {"WON", nil, 0.6, 0.6, 0.6} or action
                            local tooltip = awarded and "This player already received a copy."
                                or string.format(action[7], ColorPlayerName(entry.name, PlusClass(classes, entry.name)))
                            local function onClick()
                                if awarded then
                                    print("|cffff5555EZMasterLoot:|r This player already received a copy.")
                                    return
                                end
                                if not IsTrackedRoll(activeRoll) or S.currentCorpseID ~= displayedSession
                                    or S.lootRevision ~= displayedRevision
                                    or (detached and activeRoll.session ~= nil)
                                    or (not detached and GetActiveRollForSlot(slot) ~= activeRoll) then
                                    print("|cffff5555EZMasterLoot:|r This roll entry is no longer active.")
                                    return
                                end
                                if selectedAction[1] == "GIVE" then
                                    RequestAward(activeRoll.slot, selectedEntry.name, function()
                                        RunRollAction(activeRoll, selectedEntry, selectedAction)
                                    end)
                                else
                                    RunRollAction(activeRoll, selectedEntry, selectedAction)
                                end
                            end
                            if selectedAction[1] == "X" or not awarded then
                                local icon = selectedAction[1] == "X" and r.deleteButton or r.giveButton
                                icon.tooltip = tooltip
                                icon:SetScript("OnClick", onClick)
                                icon:Show()
                            else
                                local button = AddActionButton("rollAction", buttonAction, 36, 22, tooltip, onClick)
                                button:SetPoint("RIGHT", r, "RIGHT", -27, 0)
                            end
                        end
                    end
                    y = y - 37
                end
                y = y - 12
            end
        end

        local activeRoll = GetActiveRoll()
        if activeRoll and not activeRoll.slot then
            AddLabel(S.rowsFrame, activeRoll.kind .. " — " .. activeRoll.item, y, "GameFontHighlight")
            y = y - 18
            for rank, entry in ipairs(activeRoll.rolls) do
                AddLabel(S.rowsFrame, string.format("%d. %s — %d", rank,
                    ColorPlayerName(entry.name, PlusClass(classes, entry.name)), entry.value), y, "GameFontHighlightSmall")
                y = y - 18
            end
        end
    end

    S.rowsFrame:SetHeight(math.max(1, -y + 10))
end
