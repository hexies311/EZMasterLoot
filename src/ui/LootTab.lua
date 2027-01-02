-- The Loot tab: detected items, their actions, and each item's roll.
local ADDON, EML = ...
local S = EML.private
local ColorPlayerName, ItemAccent, PlusClass = S.ColorPlayerName, S.ItemAccent, S.PlusClass
local rollCopies, ItemName, ItemLink, TrackItem = S.rollCopies, S.ItemName, S.ItemLink, S.TrackItem
local GetActiveRollForSlot, GetActiveRoll, IsTrackedRoll = S.GetActiveRollForSlot, S.GetActiveRoll, S.IsTrackedRoll
local RemoveRoll, CanAttachRoll, AttachRoll = S.RemoveRoll, S.CanAttachRoll, S.AttachRoll
local itemActions, rollActions = S.itemActions, S.rollActions
local RollPlus, SameRollPriority = S.RollPlus, S.SameRollPriority
local RunRollAction, RequestAward, RunItemAction = S.RunRollAction, S.RequestAward, S.RunItemAction
local AcquireRow, AddLabel, AddHint = S.AcquireRow, S.AddLabel, S.AddHint
local AddActionButton, CreateDeleteButton = S.AddActionButton, S.CreateDeleteButton
local CreateListRow, SetRowSelected, UpdateRollBar = S.CreateListRow, S.SetRowSelected, S.UpdateRollBar

local function CreateLootRow()
    local r = CreateListRow("loot")
    r.subtitle = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    r.subtitle:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 10, 1)
    return r
end

local function AddItemRow(y, slotData, selected)
    local slot = slotData.slot
    local detached = slotData.roll ~= nil
    local row = AcquireRow("loot", CreateLootRow)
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
    return row
end

-- Why Roll is unavailable for this item, and the tooltip to show with it.
local function RollActionState(slot, tooltip)
    local reason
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
    return reason, tooltip
end

local function AddItemActions(row, slot)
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
        if not setting then reason, tooltip = RollActionState(slot, tooltip) end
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
end

local function FindLootSlot(slot)
    for _, candidate in ipairs(S.lootSlots) do
        if candidate.slot == slot then return candidate end
    end
end

-- Offers to link an unlinked roll to the selected item.
local function AddAttachControl(y, row, roll)
    local attachSlot = S.currentActiveSlot
    if not CanAttachRoll(roll, FindLootSlot(attachSlot)) then return y end
    local corpse, revision = S.currentCorpseID, S.lootRevision
    local function isConfirmed()
        local confirmation = S.attachConfirmation
        return confirmation and confirmation.roll == roll and confirmation.corpse == corpse
            and confirmation.slot == attachSlot and confirmation.revision == revision
    end
    local confirmed = isConfirmed()
    local label = confirmed and "CONFIRM ATTACH" or "ATTACH ROLL"
    local attach = AddActionButton("attachRoll", {label, nil, 1, 0.78, 0.43}, 150, 24,
        "Confirm the selected loot item belongs to this roll.", function()
            local data = FindLootSlot(attachSlot)
            if not IsTrackedRoll(roll) or S.currentCorpseID ~= corpse
                or S.currentActiveSlot ~= attachSlot or S.lootRevision ~= revision
                or not CanAttachRoll(roll, data) then
                S.attachConfirmation = nil
                print("|cffff5555EZMasterLoot:|r Loot changed; select the item again.")
                EML.Refresh()
                return
            end
            if confirmed and isConfirmed() then
                AttachRoll(roll, data)
            else
                S.attachConfirmation = {roll = roll, corpse = corpse, slot = attachSlot, revision = revision}
            end
            EML.Refresh()
        end)
    attach:SetPoint("TOPLEFT", row, "BOTTOMLEFT", 0, -4)
    return y - 30
end

local function RollStatus(roll, classes, leader, ties)
    if roll.trackingInterrupted then return "|cffff7866TRACKING INTERRUPTED|r" end
    if leader and ties > 1 then
        return "|cffffc66d" .. (roll.finished and "TIE (" or "TIED LEAD (")
            .. ties .. (roll.finished and ") - reroll required" or ")") .. "|r"
    elseif leader and roll.awarded then
        return "NEXT: " .. ColorPlayerName(leader.name, PlusClass(classes, leader.name))
            .. " (" .. leader.value .. ")"
    elseif not leader and roll.awarded and #roll.rolls > 0 then
        return "ALL ROLLERS AWARDED"
    end
    return "|cff80d997Main spec|r / |cff86b9edOff spec|r"
end

-- Title, countdown, progress bar, leader and the clear button above a roll's entries.
local function AddRollHeader(y, roll, classes, leader, ties, session, revision)
    AddLabel(S.rowsFrame, roll.finished and "ROLL COMPLETE" or "ACTIVE ROLL", y - 8, "GameFontNormalLarge")
    local cancelRight = 329
    if not roll.finished then
        local countdown = AddLabel(S.rowsFrame, "|cffffc66d"
            .. math.max(0, math.ceil(roll.deadline - GetTime())) .. "s|r", y - 8, "GameFontNormalLarge")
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
    bar.rollSession = roll
    UpdateRollBar(bar, roll, GetTime())
    local statusLabel = AddLabel(S.rowsFrame, RollStatus(roll, classes, leader, ties), y - 28,
        "GameFontHighlightSmall")
    statusLabel:SetWidth(321)
    statusLabel:SetWordWrap(false)

    local resetBtn = AddActionButton("resetAction",
        {roll.finished and "Clear roll" or "Cancel roll", nil, 0.65, 0.68, 0.72}, 80, 20,
        "End this roll and clear its entries", function()
            if IsTrackedRoll(roll) and S.currentCorpseID == session and S.lootRevision == revision then
                if rollCopies.IsPending(roll) then
                    print("|cffff5555EZMasterLoot:|r Wait for the pending award to be confirmed.")
                else
                    RemoveRoll(roll)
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
end

local function CreateRollRow()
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
end

-- The give and remove buttons on one roll entry. "context" is the roll as it was drawn.
local function AddEntryButtons(r, entry, classes, context)
    local roll, slot, detached = context.roll, context.slot, context.detached
    r.giveButton:Hide()
    for _, action in ipairs(rollActions) do
        if action[1] ~= "GIVE" or not detached then
            local selectedAction, selectedEntry = action, entry
            local awarded = action[1] == "GIVE" and rollCopies.WasAwarded(roll, entry.name)
            local buttonAction = awarded and {"WON", nil, 0.6, 0.6, 0.6} or action
            local tooltip = awarded and "This player already received a copy."
                or string.format(action[7], ColorPlayerName(entry.name, PlusClass(classes, entry.name)))
            local function onClick()
                if awarded then
                    print("|cffff5555EZMasterLoot:|r This player already received a copy.")
                    return
                end
                if not IsTrackedRoll(roll) or S.currentCorpseID ~= context.session
                    or S.lootRevision ~= context.revision
                    or (detached and roll.session ~= nil)
                    or (not detached and GetActiveRollForSlot(slot) ~= roll) then
                    print("|cffff5555EZMasterLoot:|r This roll entry is no longer active.")
                    return
                end
                if selectedAction[1] == "GIVE" then
                    RequestAward(roll.slot, selectedEntry.name, function()
                        RunRollAction(roll, selectedEntry, selectedAction)
                    end)
                else
                    RunRollAction(roll, selectedEntry, selectedAction)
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
end

local function AddRoll(y, roll, slot, detached, classes)
    local context = {
        roll = roll, slot = slot, detached = detached,
        session = S.currentCorpseID, revision = S.lootRevision,
    }
    local rowCount = #roll.rolls
    local leader, ties = rollCopies.Leader(roll)
    AddRollHeader(y, roll, classes, leader, ties, context.session, context.revision)

    y = y - 58
    if rowCount == 0 then
        AddLabel(S.rowsFrame, roll.finished and "|cff9ba1adNo rolls received.|r"
            or "|cff9ba1adWaiting for rolls...|r", y - 4, "GameFontHighlightSmall")
        y = y - 28
    end
    local animateWinner = roll.finished and not roll.visualResultHandled
        and not roll.trackingInterrupted and ties == 1
        and GetTime() - roll.finishedAt <= 2
    if roll.finished then roll.visualResultHandled = true end
    for rank, entry in ipairs(roll.rolls) do
        local r = AcquireRow("roll", CreateRollRow)
        r:SetSize(329, 34)
        r:SetPoint("TOPLEFT", 0, y)
        r.appear:Stop()
        if S.mainFrame:IsShown() and not entry.seenInMain then
            entry.seenInMain = true
            r.appear:Play()
        end
        r.winnerGlow.animation:Stop()
        r.winnerGlow:Hide()
        local isLeader = leader and not rollCopies.WasAwarded(roll, entry.name)
            and SameRollPriority(roll, entry, leader)
        local class = PlusClass(classes, entry.name)
        r.text:SetWidth(116)
        EML.PaintRollRow(r, roll, rank, entry, class, isLeader, ties)
        if isLeader and animateWinner then
            r.winnerGlow:Show()
            r.winnerGlow.animation:Play()
        end
        if roll.plusEnabled then
            r.plus:SetText(entry.kind == "MS" and ("+" .. RollPlus(roll, entry)) or "-")
            r.plus:Show()
        else
            r.plus:Hide()
        end
        AddEntryButtons(r, entry, classes, context)
        y = y - 37
    end
    return y - 12
end

-- Detected loot plus any unlinked rolls, with the selected item first.
local function DisplaySlots()
    local slots = {}
    for _, data in ipairs(S.lootSlots) do slots[#slots + 1] = data end
    local hasDetached
    for _, roll in ipairs(S.trackedRolls) do
        if not S.currentCorpseID or roll.session ~= S.currentCorpseID then
            hasDetached = true
            slots[#slots + 1] = {
                slot = roll.slot, name = roll.item, icon = roll.icon, quality = roll.quality, roll = roll,
            }
        end
    end
    local hasSelected
    for index, data in ipairs(slots) do
        if not data.roll and S.currentActiveSlot == data.slot then
            table.insert(slots, 1, table.remove(slots, index))
            hasSelected = true
            break
        end
    end
    return slots, hasDetached, hasSelected
end

-- A roll that is not tied to a loot slot is listed as plain text.
local function AddSlotlessRoll(y, classes)
    local roll = GetActiveRoll()
    if not roll or roll.slot then return y end
    AddLabel(S.rowsFrame, roll.kind .. " — " .. roll.item, y, "GameFontHighlight")
    y = y - 18
    for rank, entry in ipairs(roll.rolls) do
        AddLabel(S.rowsFrame, string.format("%d. %s — %d", rank,
            ColorPlayerName(entry.name, PlusClass(classes, entry.name)), entry.value), y, "GameFontHighlightSmall")
        y = y - 18
    end
    return y
end

function EML.RenderLootTab(y, classes)
    if S.testMode then
        AddLabel(S.rowsFrame, "|cffffc66dTEST MODE|r  |cff9ba1adsimulated loot; no real items move|r",
            y, "GameFontHighlight")
        y = y - 24
    end

    if #S.lootSlots == 0 then
        AddHint("No lootable items currently detected. Open a loot window.", y)
        y = y - 24
    end

    local displaySlots, hasDetached, hasSelected = DisplaySlots()
    if hasDetached then
        AddHint("Reopen the original loot to award unlinked rolls.", y)
        y = y - 24
    end
    -- The selected item leads; the rest follow under "NEXT ITEMS".
    for index, slotData in ipairs(displaySlots) do
        if index == 2 and hasSelected then
            AddLabel(S.rowsFrame, "|cff8c94a6NEXT ITEMS|r", y - 8, "GameFontHighlightSmall")
            y = y - 28
        end
        local slot = slotData.slot
        local detached = slotData.roll ~= nil
        local activeRoll = slotData.roll or GetActiveRollForSlot(slot)
        local selected = not detached and S.currentActiveSlot == slot
        local row = AddItemRow(y, slotData, selected)
        y = y - 54

        if selected then
            AddItemActions(row, slot)
            y = y - 30
        end
        if detached and S.currentActiveSlot then y = AddAttachControl(y, row, activeRoll) end
        if activeRoll then y = AddRoll(y, activeRoll, slot, detached, classes) end
    end

    return AddSlotlessRoll(y, classes)
end
