-- The master looter menu, award confirmation and the game's own loot menu.
local _, EML = ...
local S = EML.private
local IsReadable, SameName, ItemAccent = S.IsReadable, S.SameName, S.ItemAccent
local RosterClasses, ColorPlayerName, IsMasterLooter = S.RosterClasses, S.ColorPlayerName, S.IsMasterLooter
local PlusClass, AddHistory, RecordMSAward = S.PlusClass, S.AddHistory, S.RecordMSAward
local nativeAward, rollCopies = S.nativeAward, S.rollCopies
local ItemName, LootSource, TrackItem, itemActions = S.ItemName, S.LootSource, S.TrackItem, S.itemActions
local CreateShell, CreateActionButton = S.CreateShell, S.CreateActionButton
local ConfigureActionButton = S.ConfigureActionButton

function EML.GroupMemberName(unit)
    if UnitExists and not UnitExists(unit) then return nil end
    local name
    if NameUtil and type(NameUtil.GetUnmodifiedUnitFullName) == "function" then
        local ok, value = pcall(NameUtil.GetUnmodifiedUnitFullName, unit)
        if not ok then return nil end
        name = value
    elseif GetUnitName then
        name = GetUnitName(unit, true)
    elseif UnitName then
        local first, second = UnitName(unit)
        if IsReadable(first) and IsReadable(second) and type(first) == "string"
            and type(second) == "string" and second ~= "" then
            name = first .. " " .. second
        else
            name = first
        end
    end
    if IsReadable(name) and type(name) == "string" and name ~= "" then return name end
end

function EML.CurrentMasterLooter()
    local getMethod = C_PartyInfo and C_PartyInfo.GetLootMethod or GetLootMethod
    if type(getMethod) ~= "function" then return "Unavailable" end
    local method, partyID, raidID = getMethod()
    if not IsReadable(method) then return "Unavailable" end
    local masterMethod = Enum and Enum.LootMethod and Enum.LootMethod.Masterlooter or 2
    if method ~= "master" and method ~= masterMethod then return "Master loot off" end
    local unit
    if IsReadable(partyID) and partyID == 0 then
        unit = "player"
    elseif IsInRaid and IsInRaid() then
        if IsReadable(raidID) and type(raidID) == "number" and raidID > 0 then unit = "raid" .. raidID end
    elseif IsReadable(partyID) and type(partyID) == "number" then
        if partyID > 0 then unit = "party" .. partyID end
    end
    return unit and EML.GroupMemberName(unit) or "Unknown"
end

EML.groupRosterRevision = 0
EML.LOOTER_MENU_ROWS = 10

function EML.ShowLooterMenu(anchor, entries)
    local menu = S.settingsFrame.looterMenu
    if not menu then
        menu = CreateFrame("Frame", nil, S.settingsFrame)
        S.settingsFrame.looterMenu = menu
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        CreateShell(menu)
        menu.shellBackground:SetVertexColor(0.11, 0.115, 0.14, 1)
        menu.thumb = menu:CreateTexture(nil, "OVERLAY")
        menu.thumb:SetColorTexture(0.33, 0.36, 0.43, 1)
        menu.thumb:SetWidth(3)
        menu.rows = {}
        menu:EnableMouseWheel(true)
        menu:SetScript("OnMouseWheel", function(self, delta)
            self.offset = self.offset - delta
            self:Update()
        end)
        function menu:Update()
            local shown = math.min(#self.entries, EML.LOOTER_MENU_ROWS)
            local hidden = #self.entries - shown
            self.offset = math.max(0, math.min(self.offset, hidden))
            for i = 1, EML.LOOTER_MENU_ROWS do
                local row, entry = self.rows[i], i <= shown and self.entries[i + self.offset]
                if entry and not row then
                    row = CreateFrame("Button", nil, self)
                    self.rows[i] = row
                    row:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 24)
                    row.highlight = row:CreateTexture(nil, "ARTWORK", nil, 3)
                    row.highlight:SetAllPoints()
                    EML.RoundTexture(row.highlight)
                    row.highlight:SetColorTexture(1, 1, 1, 0.08)
                    row:SetHighlightTexture(row.highlight)
                    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    row.text:SetPoint("LEFT", 8, 0)
                    row.text:SetPoint("RIGHT", -24, 0)
                    row.text:SetJustifyH("LEFT")
                    row.text:SetWordWrap(false)
                    row.check = row:CreateTexture(nil, "OVERLAY")
                    row.check:SetPoint("RIGHT", -8, 0)
                    row.check:SetSize(11, 11)
                    row.check:SetTexture(EML.MEDIA .. "check.tga")
                    row.check:SetVertexColor(1, 0.78, 0.43)
                    row:SetScript("OnClick", function(clicked) clicked.entry.select() end)
                end
                if row then
                    if entry then
                        row.entry = entry
                        row:SetSize(self:GetWidth() - (hidden > 0 and 14 or 8), 24)
                        row.text:SetText(entry.label)
                        if entry.current then row.check:Show() else row.check:Hide() end
                        row:Show()
                    else
                        row:Hide()
                    end
                end
            end
            if hidden > 0 then self.thumb:Show() else self.thumb:Hide() end
            if hidden > 0 then
                local track = shown * 24
                local height = track * shown / #self.entries
                self.thumb:SetHeight(height)
                self.thumb:ClearAllPoints()
                self.thumb:SetPoint("TOPRIGHT", -4, -4 - (track - height) * self.offset / hidden)
            end
        end
        menu:SetScript("OnUpdate", function(self)
            local down = IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")
            if down and not self.mouseDown and not self:IsMouseOver() and not self.anchor:IsMouseOver() then
                self:Hide()
            end
            self.mouseDown = down
        end)
        -- Stays closed when Settings is reopened.
        menu:SetScript("OnHide", function(self) self:Hide() end)
        EML.AddWindowFades(menu)
    end
    menu.anchor, menu.entries, menu.offset, menu.mouseDown = anchor, entries, 0, true
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
    menu:SetSize(anchor:GetWidth(), math.min(#entries, EML.LOOTER_MENU_ROWS) * 24 + 8)
    menu:Update()
    menu:Show()
end

function EML.OpenMasterLooterMenu(button)
    if not S.settingsFrame or not S.settingsFrame:IsShown() then
        print("|cffff5555EZMasterLoot:|r Open Settings to change the master looter.")
        return
    end
    if S.testMode then
        print("|cffff5555EZMasterLoot:|r Disable test mode before changing group loot settings.")
        return
    end
    if not IsInGroup or not IsInGroup() then
        print("|cffff5555EZMasterLoot:|r Join a group to choose a master looter.")
        return
    end
    if not UnitIsGroupLeader or not UnitIsGroupLeader("player") then
        print("|cffff5555EZMasterLoot:|r Only the group leader can change the master looter.")
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        print("|cffff5555EZMasterLoot:|r Change the master looter outside combat.")
        return
    end
    local units = {}
    if IsInRaid and IsInRaid() then
        local count = GetNumGroupMembers and GetNumGroupMembers() or 0
        for i = 1, count do units[#units + 1] = "raid" .. i end
    else
        units[1] = "player"
        local count = GetNumSubgroupMembers and GetNumSubgroupMembers()
            or (GetNumGroupMembers and math.max(0, GetNumGroupMembers() - 1)) or 0
        for i = 1, count do units[#units + 1] = "party" .. i end
    end
    local members, nameCounts = {}, {}
    for _, unit in ipairs(units) do
        local name = EML.GroupMemberName(unit)
        if name then
            local guid = UnitGUID and UnitGUID(unit)
            if not IsReadable(guid) then guid = nil end
            members[#members + 1] = {unit = unit, name = name, guid = guid}
            local key = string.lower(name)
            nameCounts[key] = (nameCounts[key] or 0) + 1
        end
    end
    if #members == 0 then
        print("|cffff5555EZMasterLoot:|r No readable group members are available.")
        return
    end
    table.sort(members, function(a, b) return string.lower(a.name) < string.lower(b.name) end)
    local classes = RosterClasses()
    local rosterRevision = EML.groupRosterRevision
    local current = EML.CurrentMasterLooter()
    local entries = {}
    for _, member in ipairs(members) do
        local selected = member
        entries[#entries + 1] = {
            label = ColorPlayerName(selected.name, PlusClass(classes, selected.name)),
            current = selected.name == current,
            select = function()
                S.settingsFrame.looterMenu:Hide()
                if not S.settingsFrame:IsShown() or S.testMode or not IsInGroup or not IsInGroup()
                    or not UnitIsGroupLeader or not UnitIsGroupLeader("player") then
                    print("|cffff5555EZMasterLoot:|r Group settings changed; reopen the master looter menu.")
                    return
                end
                if InCombatLockdown and InCombatLockdown() then
                    print("|cffff5555EZMasterLoot:|r Change the master looter outside combat.")
                    return
                end
                local guid = UnitGUID and UnitGUID(selected.unit)
                if rosterRevision ~= EML.groupRosterRevision or EML.GroupMemberName(selected.unit) ~= selected.name
                    or (selected.guid and (not IsReadable(guid) or guid ~= selected.guid)) then
                    print("|cffff5555EZMasterLoot:|r The group roster changed; choose the master looter again.")
                    return
                end
                if nameCounts[string.lower(selected.name)] ~= 1 then
                    print("|cffff5555EZMasterLoot:|r This group member's name is ambiguous; use the game's loot settings.")
                    return
                end
                local modern = C_PartyInfo and C_PartyInfo.SetLootMethod
                local legacy = SetLootMethod
                local ok, result
                if type(modern) == "function" then
                    local method = Enum and Enum.LootMethod and Enum.LootMethod.Masterlooter or 2
                    ok, result = pcall(modern, method, selected.name)
                elseif type(legacy) == "function" then
                    ok, result = pcall(legacy, "master", selected.name)
                else
                    print("|cffff5555EZMasterLoot:|r Changing the loot method is unavailable.")
                    return
                end
                if not ok then
                    print("|cffff5555EZMasterLoot:|r Could not change the master looter: " .. tostring(result))
                elseif not IsReadable(result) or (type(modern) == "function" and result ~= true and result ~= false) then
                    print("|cffff5555EZMasterLoot:|r The game did not confirm the master looter change; verify loot settings.")
                elseif result == false then
                    print("|cffff5555EZMasterLoot:|r The game rejected the master looter change.")
                else
                    print("|cff33ff99EZMasterLoot:|r Master loot requested for " .. selected.name
                        .. ". Verify the group loot setting.")
                    S.settingsFrame.updateMasterLooter()
                end
            end,
        }
    end
    EML.ShowLooterMenu(button, entries)
end

local function RequestAward(slot, target, action)
    if not EZMasterLootDB.confirmAwards then
        action()
        return
    end
    local corpse, item, simulated, revision = S.currentCorpseID, ItemName(slot), S.testMode, S.lootRevision
    local raid, raidZone = EML.raid.active, EML.raid.zone
    if not S.mainFrame.awardConfirmation then
        local dialog = CreateFrame("Frame", "EZMasterLootConfirmAward", S.mainFrame)
        S.mainFrame.awardConfirmation = dialog
        dialog:SetSize(300, 134)
        dialog:SetPoint("CENTER")
        dialog:SetFrameStrata("FULLSCREEN_DIALOG")
        dialog:EnableMouse(true)
        CreateShell(dialog)
        dialog.title = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        dialog.title:SetPoint("TOPLEFT", 12, -10)
        dialog.title:SetText("CONFIRM AWARD")
        dialog.title:SetTextColor(1, 0.78, 0.43)
        dialog.itemCard = CreateFrame("Frame", nil, dialog)
        dialog.itemCard:SetPoint("TOPLEFT", 10, -40)
        dialog.itemCard:SetSize(280, 48)
        dialog.itemCard:EnableMouse(true)
        dialog.itemCard:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local item = dialog.details:GetText()
            if item:match("|Hitem:%d+") and GameTooltip.SetHyperlink then
                GameTooltip:SetHyperlink(item)
            else
                GameTooltip:SetText(item)
            end
            GameTooltip:AddLine("Recipient: "
                .. ColorPlayerName(dialog.recipientName, PlusClass(RosterClasses(), dialog.recipientName)))
            GameTooltip:Show()
        end)
        dialog.itemCard:SetScript("OnLeave", function() GameTooltip:Hide() end)
        dialog.itemCard.background = dialog.itemCard:CreateTexture(nil, "BACKGROUND")
        dialog.itemCard.background:SetAllPoints()
        EML.RoundTexture(dialog.itemCard.background)
        dialog.itemCard.background:SetColorTexture(0.11, 0.115, 0.14, 1)
        dialog.itemCard.iconBorder = dialog.itemCard:CreateTexture(nil, "BORDER")
        EML.RoundTexture(dialog.itemCard.iconBorder)
        dialog.itemCard.icon = dialog.itemCard:CreateTexture(nil, "ARTWORK")
        dialog.itemCard.icon:SetSize(32, 32)
        dialog.itemCard.icon:SetPoint("LEFT", 10, 0)
        dialog.itemCard.iconBorder:SetPoint("TOPLEFT", dialog.itemCard.icon, "TOPLEFT", -2, 2)
        dialog.itemCard.iconBorder:SetPoint("BOTTOMRIGHT", dialog.itemCard.icon, "BOTTOMRIGHT", 2, -2)
        dialog.details = dialog.itemCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        dialog.details:SetPoint("TOPLEFT", 52, -9)
        dialog.details:SetWidth(218)
        dialog.details:SetJustifyH("LEFT")
        dialog.details:SetWordWrap(false)
        dialog.recipient = dialog.itemCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        dialog.recipient:SetPoint("TOPLEFT", 52, -28)
        dialog.recipient:SetWidth(218)
        dialog.recipient:SetJustifyH("LEFT")
        dialog.recipient:SetWordWrap(false)
        dialog.recipient:SetTextColor(0.61, 0.64, 0.68)
        dialog.cancel = CreateActionButton(dialog)
        dialog.cancel:SetPoint("BOTTOMLEFT", 10, 10)
        dialog.confirm = CreateActionButton(dialog)
        dialog.confirm:SetPoint("BOTTOMRIGHT", -10, 10)
        EML.AddWindowFades(dialog)
        EML.CloseOnEscape(dialog, true)
        dialog:Hide()
    end
    local dialog = S.mainFrame.awardConfirmation
    local parent = S.mainFrame:IsShown() and S.mainFrame or UIParent
    dialog:SetParent(parent)
    dialog:ClearAllPoints()
    dialog:SetPoint("CENTER", parent, "CENTER")
    dialog:SetFrameStrata("FULLSCREEN_DIALOG")
    dialog:Raise()
    dialog.itemCard:SetFrameLevel(dialog:GetFrameLevel() + 1)
    dialog.confirm:SetFrameLevel(dialog.itemCard:GetFrameLevel() + 1)
    dialog.cancel:SetFrameLevel(dialog.itemCard:GetFrameLevel() + 1)
    local slotData
    for _, data in ipairs(S.lootSlots) do
        if data.slot == slot then slotData = data; break end
    end
    dialog.itemCard.icon:SetTexture(slotData and slotData.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    local red, green, blue = ItemAccent(item, slotData and slotData.quality)
    dialog.itemCard.iconBorder:SetColorTexture(red, green, blue, 0.8)
    dialog.details:SetText(item)
    dialog.recipientName = target
    dialog.recipient:SetText("To: " .. ColorPlayerName(target, PlusClass(RosterClasses(), target)))
    ConfigureActionButton(dialog.confirm, {"CONFIRM", nil, 1, 0.78, 0.43}, 137, 26, "Confirm this award", function()
            dialog:Hide()
            local found = false
            for _, data in ipairs(S.lootSlots) do
                if data.slot == slot then found = true; break end
            end
            if not found or corpse ~= S.currentCorpseID or simulated ~= S.testMode
                or revision ~= S.lootRevision or ItemName(slot) ~= item then
                print("|cffff5555EZMasterLoot:|r This item is no longer available for that award.")
                return
            end
            if EML.raid.active ~= raid or EML.raid.zone ~= raidZone then
                print("|cffff5555EZMasterLoot:|r Raid context changed; select the award again.")
                return
            end
            action()
        end)
    ConfigureActionButton(dialog.cancel, {"CANCEL", nil, 0.72, 0.75, 0.80}, 137, 26, "Cancel this award",
        function() dialog:Hide() end)
    dialog:Show()
end

local function RunItemAction(slot, actionIndex, validate)
    if not S.testMode and EML.raid.zone and not EML.raid.active then
        print("|cffff5555EZMasterLoot:|r Select or start a raid record in History before awarding loot.")
        return
    end
    if not rollCopies.SlotMatches(slot) then
        print("|cffff5555EZMasterLoot:|r This loot slot changed; reopen the loot window and verify the item.")
        return
    end
    local action = itemActions[actionIndex]
    local setting = actionIndex == 2 and "bankCharacter" or (actionIndex == 3 and "disenchanterCharacter")
    if not setting then
        action[6](slot)
        return
    end
    local target = EZMasterLootDB[setting]
    if target == "" then
        print("|cffff5555EZMasterLoot:|r Set a " ..
            (actionIndex == 2 and "bank character" or "disenchanter") .. " in Settings first.")
        return
    end
    RequestAward(slot, target, function()
        if validate and not validate() then
            print("|cffff5555EZMasterLoot:|r This loot selection is no longer available.")
            return
        end
        if EZMasterLootDB[setting] ~= target then
            print("|cffff5555EZMasterLoot:|r The configured recipient changed; choose the award again.")
            return
        end
        action[6](slot)
    end)
end

local function NativeLootSelection(owner)
    local frame = _G.LootFrame
    if S.testMode or not S.currentCorpseID or not frame or owner ~= frame.selectedLootFrame
        or not IsMasterLooter() then return nil end
    local slot, link = frame.selectedSlot, frame.selectedItemLink
    if not IsReadable(slot) or type(slot) ~= "number" or slot < 1 or slot ~= math.floor(slot)
        or not IsReadable(link) or type(link) ~= "string" or link == "" then return nil end
    for _, data in ipairs(S.lootSlots) do
        if data.slot == slot and data.link == link then
            return {slot = slot, link = link, icon = data.icon, source = data.source, corpse = S.currentCorpseID,
                revision = S.lootRevision, nativeRevision = S.nativeLootRevision}
        end
    end
end

local function NativeLootSelectionValid(owner, selection)
    local current = NativeLootSelection(owner)
    if not current or current.slot ~= selection.slot or current.link ~= selection.link
        or current.source ~= selection.source
        or current.corpse ~= selection.corpse or current.revision ~= selection.revision
        or current.nativeRevision ~= selection.nativeRevision then return false end
    if type(GetLootSlotLink) ~= "function" then return false end
    local ok, link = pcall(GetLootSlotLink, selection.slot)
    return ok and IsReadable(link) and link == selection.link
        and (not selection.source or LootSource(selection.slot) == selection.source)
end

local function AddNativeLootMenu(owner, root)
    EML.RefreshNativeLoot(owner)
    local selection = NativeLootSelection(owner)
    if not selection or not NativeLootSelectionValid(owner, selection) then return end
    root:CreateDivider()
    for index, action in ipairs(itemActions) do
        local actionIndex = index
        local label = string.format("|cff%02x%02x%02x%s|r",
            math.floor(action[3] * 255 + 0.5), math.floor(action[4] * 255 + 0.5),
            math.floor(action[5] * 255 + 0.5), action[1])
        root:CreateButton(label, function()
            if not NativeLootSelectionValid(owner, selection) then
                print("|cffff5555EZMasterLoot:|r This loot selection is no longer available.")
                return
            end
            S.activeTab = "loot"
            if actionIndex == 1 and EZMasterLootDB.showOnMenuRoll then S.mainFrame:Show() end
            TrackItem(selection.slot)
            EML.Refresh()
            RunItemAction(selection.slot, actionIndex, function()
                return NativeLootSelectionValid(owner, selection)
            end)
        end)
    end
end

local nativeLootMenuRegistered = false
local function RegisterNativeLootMenu()
    if nativeLootMenuRegistered then return end
    if not Menu or type(Menu.ModifyMenu) ~= "function" then
        print("|cffff5555EZMasterLoot:|r Default loot menu integration is unavailable on this client.")
        return
    end
    Menu.ModifyMenu("MENU_GROUP_LOOT", AddNativeLootMenu)
    nativeLootMenuRegistered = true
end

local function AbandonNativeAward()
    if nativeAward.context and nativeAward.context.attempt then
        print("|cffff5555EZMasterLoot:|r Could not confirm the native loot assignment; history was not updated.")
        rollCopies.Invalidate(nativeAward.context.roll)
    end
    nativeAward.context = nil
    if S.mainFrame and S.mainFrame:IsShown() then EML.Refresh() end
end

local function FinishNativeAward(context)
    local attempt = context.attempt
    if not attempt or not context.cleared or not attempt.name then return end
    local roll, method
    if context.rollHistory then
        for _, entry in ipairs(context.rollHistory.entries) do
            if SameName(entry.name, attempt.name) then
                roll, method = entry.value, entry.kind or context.rollHistory.kind
                break
            end
        end
    end
    nativeAward.context = nil
    if context.roll and rollCopies.WasAwarded(context.roll, attempt.name) then
        print("|cffffcc66EZMasterLoot:|r This player already received a copy from this roll; verify the assignment.")
    end
    rollCopies.Mark(context.roll, attempt.name)
    local raidContext = context.roll and context.roll.raidContext or context.raidContext
    if method == "MS" and context.rollHistory.plusEnabled then RecordMSAward(attempt.name, raidContext) end
    AddHistory({
        item = context.selection.link, recipient = attempt.name, method = method or "Assigned", roll = roll,
        time = date("%m-%d %H:%M"), rollHistory = context.rollHistory,
    }, raidContext)
    EML.AddMinibarAwardResult(attempt.name, false, false, context.selection.link, context.selection.icon)
    if S.mainFrame and S.mainFrame:IsShown() then EML.Refresh() end
end

local function NativeAwardEvent(event, slot)
    if event == "OPEN_MASTER_LOOT_LIST" then
        AbandonNativeAward()
        local frame = _G.LootFrame
        local selection = frame and NativeLootSelection(frame.selectedLootFrame)
        if not selection or not NativeLootSelectionValid(frame.selectedLootFrame, selection) then
            if not S.testMode and S.currentCorpseID then
                print("|cffff5555EZMasterLoot:|r Could not track this native loot selection.")
            end
            return
        end
        local roll = rollCopies.Resolve(selection.slot)
        local pending = S.pendingAwards[selection.slot] or rollCopies.pending[selection.slot]
        if roll then
            for _, award in pairs(rollCopies.pending) do
                if award.roll == roll then pending = award; break end
            end
        end
        if pending then
            print("|cffff5555EZMasterLoot:|r An addon award for this item is awaiting confirmation.")
            return
        end
        nativeAward.context = {
            selection = selection, owner = frame.selectedLootFrame, roll = roll,
            rollHistory = S.SnapshotRoll(roll), raidContext = roll and roll.raidContext or EML.raid.Capture(),
        }
    elseif event == "LOOT_SLOT_CLEARED" then
        local context = nativeAward.context
        if context and IsReadable(slot) and slot == context.selection.slot
            and S.currentCorpseID == context.selection.corpse then
            if not context.attempt then
                context.roll = rollCopies.Resolve(slot)
                context.rollHistory = S.SnapshotRoll(context.roll)
            end
            context.cleared, context.clearedAt = true, GetTime()
            FinishNativeAward(context)
        end
    elseif event == "LOOT_CLOSED" then
        if nativeAward.context then nativeAward.context.closedAt = GetTime() end
    elseif event == "LOOT_OPENED" or event == "LOOT_READY" then
        local context = nativeAward.context
        if context and context.selection.corpse ~= S.currentCorpseID then AbandonNativeAward() end
    end
end

local function NativeAwardSelected(candidate, name)
    local context, frame = nativeAward.context, _G.MasterLooterFrame
    if not context or S.testMode or not frame or not IsReadable(candidate) or type(candidate) ~= "number"
        or not IsReadable(name) or type(name) ~= "string" or name == ""
        or not IsReadable(frame.slot) or frame.slot ~= context.selection.slot
        or not IsReadable(frame.candidateId) or frame.candidateId ~= candidate then return end
    if context.cleared then
        if GetTime() - context.clearedAt > 1 then return end
    elseif not NativeLootSelectionValid(context.owner, context.selection) then
        return
    else
        context.roll = rollCopies.Resolve(context.selection.slot)
        context.rollHistory = S.SnapshotRoll(context.roll)
    end
    context.selected = {id = candidate, name = name}
    if context.attempt and context.attempt.id == candidate then
        context.attempt.name = name
        FinishNativeAward(context)
    end
end

local function NativeAwardGiven()
    local context, frame = nativeAward.context, _G.MasterLooterFrame
    if not context or S.testMode or not frame or not IsReadable(frame.slot)
        or frame.slot ~= context.selection.slot or not IsReadable(frame.candidateId)
        or type(frame.candidateId) ~= "number" then return end
    if context.attempt then
        print("|cffff5555EZMasterLoot:|r Could not track a repeated native loot assignment.")
        AbandonNativeAward()
        return
    end
    if context.cleared then
        if GetTime() - context.clearedAt > 1 then return end
    elseif not NativeLootSelectionValid(context.owner, context.selection) then
        print("|cffff5555EZMasterLoot:|r Could not track the changed native loot selection.")
        nativeAward.context = nil
        return
    else
        context.roll = rollCopies.Resolve(context.selection.slot)
        context.rollHistory = S.SnapshotRoll(context.roll)
    end
    context.attempt = {id = frame.candidateId, started = GetTime()}
    if context.selected and context.selected.id == frame.candidateId then
        context.attempt.name = context.selected.name
    end
    FinishNativeAward(context)
end

local function UpdateNativeAward()
    local context = nativeAward.context
    if not context then return end
    local now = GetTime()
    if context.attempt and now - context.attempt.started >= 10 then
        AbandonNativeAward()
    elseif not context.attempt and context.closedAt and now - context.closedAt >= 2 then
        AbandonNativeAward()
    end
end

local function RegisterNativeAwardTracking()
    if nativeAward.registered then return end
    if type(hooksecurefunc) ~= "function" or type(MasterLooterFrame_SelectLootRecipient) ~= "function"
        or type(MasterLooterFrame_GiveMasterLoot) ~= "function" then
        print("|cffff5555EZMasterLoot:|r Native loot assignment tracking is unavailable on this client.")
        return
    end
    hooksecurefunc("MasterLooterFrame_SelectLootRecipient", NativeAwardSelected)
    hooksecurefunc("MasterLooterFrame_GiveMasterLoot", NativeAwardGiven)
    nativeAward.registered = true
end

S.RequestAward, S.RunItemAction = RequestAward, RunItemAction
S.RegisterNativeLootMenu, S.AbandonNativeAward = RegisterNativeLootMenu, AbandonNativeAward
S.NativeAwardEvent, S.UpdateNativeAward = NativeAwardEvent, UpdateNativeAward
S.RegisterNativeAwardTracking = RegisterNativeAwardTracking
S.NativeLootSelection = NativeLootSelection
