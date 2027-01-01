-- Giving out loot, and keeping rolls matched to the items they were for.
local _, EML = ...
local S = EML.private
local CleanName, SameName, IsReadable = S.CleanName, S.SameName, S.IsReadable
local RosterClasses, ColorPlayerName, SendAnnouncement = S.RosterClasses, S.ColorPlayerName, S.SendAnnouncement
local GetCandidates = S.GetCandidates
local nativeAward, rollCopies = S.nativeAward, S.rollCopies
local PlusPlayers, PlusCount, PlusClass = S.PlusPlayers, S.PlusCount, S.PlusClass
local AddHistory, RecordMSAward = S.AddHistory, S.RecordMSAward

local AwardItemDetails
local function GiveItemTo(slot, targetName, trackMS, roll, history)
    if not slot or not targetName then return false, "Missing loot slot or recipient." end
    local raidContext = roll and roll.raidContext or EML.raid.Capture()
    if S.testMode then
        print("|cff33ff99EZMasterLoot TEST:|r Simulated award to "
            .. ColorPlayerName(targetName, PlusClass(RosterClasses(), targetName)) .. ". No real loot moved.")
        if trackMS then RecordMSAward(targetName, raidContext) end
        local item, icon = AwardItemDetails(slot)
        EML.AddMinibarAwardResult(targetName, true, false, item, icon)
        return true
    end
    local linkedRoll = roll or rollCopies.Resolve(slot)
    if linkedRoll and rollCopies.IsPending(linkedRoll) then
        return false, "An award for this roll is awaiting confirmation."
    end
    if S.pendingAwards[slot] then return false, "An MS award for this slot is awaiting confirmation." end
    if rollCopies.pending[slot] then return false, "An award for this slot is awaiting confirmation." end
    if roll then
        for _, award in pairs(rollCopies.pending) do
            if award.roll == roll then return false, "An award for this roll is awaiting confirmation." end
        end
    end
    if nativeAward.context and nativeAward.context.attempt and nativeAward.context.selection.slot == slot then
        return false, "A native loot assignment for this slot is awaiting confirmation."
    end
    if roll and nativeAward.context and nativeAward.context.attempt and nativeAward.context.roll == roll then
        return false, "A native award for this roll is awaiting confirmation."
    end

    if not GiveMasterLoot then return false, "Master-loot distribution API (GiveMasterLoot) is unavailable." end

    if InCombatLockdown and InCombatLockdown() then
        return false, "Cannot award loot during combat. Wait until combat ends."
    end

    local candidates = GetCandidates(slot)
    if #candidates == 0 then
        return false, "No eligible master-loot recipients found for this item. Try a different slot."
    end

    for _, candidate in ipairs(candidates) do
        if SameName(candidate.name, targetName) then
            if nativeAward.context and nativeAward.context.selection.slot == slot then
                nativeAward.context = nil
            end
            local item, icon = AwardItemDetails(slot)
            local pending
            if trackMS then
                pending = {name = targetName, corpse = S.currentCorpseID, started = GetTime(), raidContext = raidContext}
                S.pendingAwards[slot] = pending
            end
            local rollPending
            if roll then
                rollPending = {name = targetName, corpse = S.currentCorpseID, started = GetTime(),
                    roll = roll, history = history, item = item, icon = icon, raidContext = raidContext}
                rollCopies.pending[slot] = rollPending
            end
            -- GiveMasterLoot signature: GiveMasterLoot(slot, index)
            local ok, err = pcall(GiveMasterLoot, slot, candidate.index)
            if not ok then
                if S.pendingAwards[slot] == pending then S.pendingAwards[slot] = nil end
                if rollCopies.pending[slot] == rollPending then rollCopies.pending[slot] = nil end
                return false, "API error: " .. tostring(err)
            end
            if pending and S.pendingAwards[slot] == pending then
                print("|cffffcc66EZMasterLoot:|r Waiting for the loot slot to clear before adding +1.")
            end
            if not roll then EML.AddMinibarAwardResult(targetName, false, true, item, icon) end
            return true
        end
    end

    local classes = RosterClasses()
    return false, ColorPlayerName(targetName, PlusClass(classes, targetName))
        .. " is not currently an eligible master-loot recipient. Available: " .. table.concat(
        {(function()
            local names = {}
            for _, c in ipairs(candidates) do
                table.insert(names, ColorPlayerName(c.name, PlusClass(classes, c.name)))
            end
            return table.concat(names, ", ")
        end)()}, "")
end

local function ItemLink(slot)
    if S.testMode and S.testLoot[slot] then
        return S.testLoot[slot]
    end

    if not slot then return nil end

    -- Try GetLootSlotLink
    if GetLootSlotLink then
        local ok, link = pcall(GetLootSlotLink, slot)
        if ok and link and link ~= "" then
            return link
        end
    end

    return nil
end

local function ItemName(slot)
    if S.testMode and S.testLoot[slot] then return S.testLoot[slot] end

    local link = ItemLink(slot)
    if link then return link end

    if GetLootSlotInfo then
        local ok, icon, name = pcall(GetLootSlotInfo, slot)
        if ok and name and name ~= "" then return name end
    end

    return "Unknown item"
end

S.confirmClearPlus = false
S.trackedRolls = {}
S.lootSlots = {}
AwardItemDetails = function(slot)
    for _, data in ipairs(S.lootSlots) do
        if data.slot == slot then return ItemName(slot), data.icon end
    end
    return ItemName(slot)
end
S.rollSerial = 0
S.activeTab = "loot"
S.historySearch = ""
S.historyCollapsedItems = {}
S.currentCorpseName = nil  -- Current corpse's name
S.currentActiveSlot = nil
S.lootRevision = 0
S.nativeLootRevision = 0
local MIN_WINDOW_SCALE, MAX_WINDOW_SCALE = 0.65, 1.5

local function GetActiveRollForSlot(slot)
    for _, roll in ipairs(S.trackedRolls) do
        if S.currentCorpseID and roll.session == S.currentCorpseID and roll.slot == slot then return roll end
    end
    return nil
end

local function GetActiveRoll()
    for _, roll in ipairs(S.trackedRolls) do
        if not roll.finished then return roll end
    end
end

local function IsTrackedRoll(roll)
    for _, tracked in ipairs(S.trackedRolls) do
        if tracked == roll then return true end
    end
    return false
end

local function RemoveRoll(roll)
    for index, tracked in ipairs(S.trackedRolls) do
        if tracked == roll then
            table.remove(S.trackedRolls, index)
            if S.attachConfirmation and S.attachConfirmation.roll == roll then S.attachConfirmation = nil end
            return
        end
    end
end

local function ClearAllRolls()
    S.trackedRolls = {}
    S.attachConfirmation = nil
end

local function ClearSlotRoll(slot)
    RemoveRoll(GetActiveRollForSlot(slot))
end

local function SameRollItem(roll, data)
    if roll.link and data.link then return roll.link == data.link end
    return roll.itemName and data.itemName and roll.itemName == data.itemName
end

function rollCopies.Mark(roll, name)
    if not roll or not name then return end
    roll.awarded = roll.awarded or {}
    roll.awarded[string.lower(CleanName(name))] = true
end

function rollCopies.WasAwarded(roll, name)
    return roll.awarded and roll.awarded[string.lower(CleanName(name))]
end

function rollCopies.IsPending(roll)
    if nativeAward.context and nativeAward.context.attempt and nativeAward.context.roll == roll then return true end
    for _, award in pairs(rollCopies.pending) do
        if award.roll == roll then return true end
    end
    return false
end

function rollCopies.Invalidate(roll)
    if roll and IsTrackedRoll(roll) then
        roll.session, roll.needsConfirmation = nil, true
        S.attachConfirmation = nil
    end
end

function rollCopies.Resolve(slot)
    if not S.currentCorpseID then return nil end
    local exact = GetActiveRollForSlot(slot)
    if exact then return exact end
    local data
    for _, candidate in ipairs(S.lootSlots) do
        if candidate.slot == slot then data = candidate; break end
    end
    if not data or not data.source or not data.link then return nil end
    local match
    for _, roll in ipairs(S.trackedRolls) do
        if roll.session == S.currentCorpseID and roll.source == data.source and roll.link == data.link then
            if match then return nil end
            match = roll
        end
    end
    return match
end

function rollCopies.BeforeClear(slot)
    if not S.currentCorpseID then return end
    local roll = rollCopies.Resolve(slot)
    if not roll then
        local cleared
        for _, data in ipairs(S.lootSlots) do
            if data.slot == slot then cleared = data; break end
        end
        if cleared then
            for _, candidate in ipairs(S.trackedRolls) do
                if candidate.session == S.currentCorpseID and SameRollItem(candidate, cleared)
                    and (not candidate.source or not cleared.source or candidate.source == cleared.source) then
                    candidate.distributed = true
                end
            end
        end
        return
    end
    roll.distributed = true
    -- Independently started rolls must not silently claim each other's copies.
    for _, other in ipairs(S.trackedRolls) do
        if other ~= roll and SameRollItem(roll, other)
            and (not roll.source or not other.source or roll.source == other.source) then
            if roll.slot == slot then RemoveRoll(roll) end
            return
        end
    end
    local count, verified = 0, roll.source ~= nil and roll.link ~= nil
    for _, data in ipairs(S.lootSlots) do
        if SameRollItem(roll, data) and (not roll.source or not data.source or roll.source == data.source) then
            count = count + 1
            if not data.source or not data.link then verified = false end
        end
    end
    if count > 1 then
        roll.copyClear = {count = count, verified = verified}
    elseif roll.slot == slot then
        RemoveRoll(roll)
    end
end

function rollCopies.AfterScan()
    for index = #S.trackedRolls, 1, -1 do
        local roll = S.trackedRolls[index]
        local cleared = roll.copyClear
        if cleared then
            roll.copyClear = nil
            local matches, available = 0, nil
            for _, data in ipairs(S.lootSlots) do
                if SameRollItem(roll, data) and (not roll.source or not data.source or roll.source == data.source) then
                    matches = matches + 1
                    if not data.source or not data.link then cleared.verified = false end
                    local owner = GetActiveRollForSlot(data.slot)
                    if not owner or owner == roll then
                        if not available or data.slot == roll.slot then available = data end
                    end
                end
            end
            if matches == 0 or not available then
                RemoveRoll(roll)
            elseif cleared.verified and matches < cleared.count then
                roll.session, roll.slot = S.currentCorpseID, available.slot
                roll.needsConfirmation = nil
                roll.autoReattach = matches == 1
            else
                roll.session, roll.needsConfirmation = nil, true
                print("|cffff5555EZMasterLoot:|r Confirm the remaining item before reattaching its roll.")
            end
        end
    end
end

-- When the selected item leaves the loot, stay on another copy of it, otherwise take the next item.
function rollCopies.Advance(done)
    local nextSlot, copy
    for _, data in ipairs(S.lootSlots) do
        nextSlot = nextSlot or data.slot
        if SameRollItem(done, data) then
            if GetActiveRollForSlot(data.slot) then copy = data.slot; break end
            copy = copy or data.slot
        end
    end
    S.currentActiveSlot = copy or nextSlot
    S.attachConfirmation = nil
end

function rollCopies.TestClear(slot)
    local index
    for i, data in ipairs(S.lootSlots) do
        if data.slot == slot then index = i; break end
    end
    if not index then return false end
    rollCopies.BeforeClear(slot)
    local done = table.remove(S.lootSlots, index)
    S.testLoot[slot] = nil
    S.lootRevision = S.lootRevision + 1
    rollCopies.AfterScan()
    if S.currentActiveSlot == slot then rollCopies.Advance(done) end
    return true
end

local function CanAttachRoll(roll, data)
    if not roll or roll.session or not S.currentCorpseID or not data then return false end
    if GetActiveRollForSlot(data.slot) then return false end
    if roll.source and data.source and roll.source ~= data.source then return false end
    return SameRollItem(roll, data)
end

local function AttachRoll(roll, data)
    roll.session, roll.slot = S.currentCorpseID, data.slot
    roll.source = roll.source or data.source
    roll.link = roll.link or data.link
    roll.itemName = roll.itemName or data.itemName
    roll.needsConfirmation = nil
    local matches = 0
    if roll.source and roll.link then
        for _, candidate in ipairs(S.lootSlots) do
            if candidate.source == roll.source and candidate.link == roll.link then matches = matches + 1 end
        end
        for _, other in ipairs(S.trackedRolls) do
            if other ~= roll and other.source == roll.source and other.link == roll.link then
                matches = matches + 1
                other.autoReattach = false
            end
        end
    end
    roll.autoReattach = matches == 1
    S.attachConfirmation = nil
end

local lootSourceErrorReported = false
local function LootSource(slot)
    if type(GetLootSourceInfo) ~= "function" then return nil end
    local ok, source, _, other = pcall(GetLootSourceInfo, slot)
    if not ok then
        if not lootSourceErrorReported then
            print("|cffff5555EZMasterLoot:|r Could not read loot source: " .. tostring(source))
            lootSourceErrorReported = true
        end
        return nil
    end
    if not IsReadable(source) or not IsReadable(other) then return nil end
    if type(source) ~= "string" or source == "" or other ~= nil then return nil end
    return source
end

function rollCopies.SlotMatches(slot)
    if S.testMode then return true end
    for _, data in ipairs(S.lootSlots) do
        if data.slot == slot then
            if data.link then
                if ItemLink(slot) ~= data.link then return false end
            elseif data.itemName and GetLootSlotInfo then
                local ok, _, name = pcall(GetLootSlotInfo, slot)
                if not ok or not IsReadable(name) or name ~= data.itemName then return false end
            elseif ItemName(slot) ~= data.name then
                return false
            end
            return not data.source or LootSource(slot) == data.source
        end
    end
    return false
end

local function TrackItem(slot)
    if S.currentActiveSlot == slot then return end
    S.currentActiveSlot = slot
    S.attachConfirmation = nil
    EML.Refresh()
end

local function CreateButton(parent, text, width, height)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width or 100, height or 22)
    b:SetText(text)
    return b
end

-- S.SnapshotRoll is defined with the roll timer code, which loads later.
local itemActions = {
    {"ROLL", "MS / OS", 0.50, 0.85, 0.60, function(slot)
        EML.StartRoll(slot)
    end, "Start a roll: /roll 100 for MS or /roll 99 for OS"},
    {"BANK", "Bank", 1, 0.78, 0.43, function(slot)
        local name = EZMasterLootDB.bankCharacter
        if name == "" then print("|cffff5555EZMasterLoot:|r Set a bank character in Settings first."); return end
        local item = ItemName(slot)
        local roll = rollCopies.Resolve(slot)
        local raidContext = roll and roll.raidContext or EML.raid.Capture()
        local rollHistory = S.SnapshotRoll(roll)
        local ok, err = GiveItemTo(slot, name, nil, roll)
        if ok then
            AddHistory({ item = item, recipient = name, method = "Bank", time = date("%m-%d %H:%M"),
                rollHistory = rollHistory }, raidContext)
            if S.testMode then
                rollCopies.Mark(roll, name)
                if not rollCopies.TestClear(slot) then ClearSlotRoll(slot) end
            end
            EML.Refresh()
        else print("|cffff5555EZMasterLoot:|r " .. err) end
    end, "Award item to the configured bank character"},
    {"DE", "Disenchant", 0.79, 0.64, 0.91, function(slot)
        local name = EZMasterLootDB.disenchanterCharacter
        if name == "" then print("|cffff5555EZMasterLoot:|r Set a disenchanter in Settings first."); return end
        local item = ItemName(slot)
        local roll = rollCopies.Resolve(slot)
        local raidContext = roll and roll.raidContext or EML.raid.Capture()
        local rollHistory = S.SnapshotRoll(roll)
        local ok, err = GiveItemTo(slot, name, nil, roll)
        if ok then
            AddHistory({ item = item, recipient = name, method = "Disenchant", time = date("%m-%d %H:%M"),
                rollHistory = rollHistory }, raidContext)
            if S.testMode then
                rollCopies.Mark(roll, name)
                if not rollCopies.TestClear(slot) then ClearSlotRoll(slot) end
            end
            EML.Refresh()
        else print("|cffff5555EZMasterLoot:|r " .. err) end
    end, "Award item to the configured disenchanter"},
}

local rollActions = {
    {"GIVE", "Award item", 1, 0.78, 0.43, function(session, entry)
        local rollHistory = S.SnapshotRoll(session)
        local slot = session.slot
        local history = {
            item = session.item, recipient = entry.name, method = entry.kind, roll = entry.value,
            time = date("%m-%d %H:%M"), rollHistory = rollHistory
        }
        local ok, err = GiveItemTo(slot, entry.name, entry.kind == "MS" and session.plusEnabled, session, history)
        if ok then
            if S.testMode then
                AddHistory(history, session.raidContext)
                rollCopies.Mark(session, entry.name)
                if not rollCopies.TestClear(slot) then RemoveRoll(session) end
            end
            EML.Refresh()
        else
            print("|cffff5555EZMasterLoot:|r " .. err)
        end
    end, "Award item to %s"},
    {"X", "Remove roll", 1, 0.47, 0.40, function(session, entry)
        for i, roll in ipairs(session.rolls) do
            if roll == entry then table.remove(session.rolls, i); break end
        end
        EML.Refresh()
    end, "Remove roll for %s"},
}

local plusActions = {
    {"+", nil, 0.50, 0.85, 0.60, function(player)
        RecordMSAward(player.name)
    end, "Add 1 to this player's count"},
    {"-", nil, 1, 0.47, 0.40, function(player)
        player.count = math.max(0, player.count - 1)
    end, "Subtract 1 from this player's count (minimum 0)"},
    {"RESET", nil, 1, 0.47, 0.40, function(player)
        player.count = 0
    end, "Reset this player's count to 0"},
}

local function RunPlusAction(player, action)
    if not EZMasterLootDB.plusEnabled then
        print("|cffff5555EZMasterLoot:|r MS>OS+1 is disabled in Settings.")
        return
    end
    if PlusPlayers()[string.lower(CleanName(player.name))] ~= player then
        print("|cffff5555EZMasterLoot:|r This player entry is no longer available.")
        return
    end
    action[6](player)
    EML.Refresh()
end

local function RollPlus(session, entry)
    -- A mirrored roll carries the loot master's counts, not this player's.
    if session.finished or session.mirror then return entry.finalPlus end
    return PlusCount(entry.name, session.raidContext)
end

local function SortRolls(session)
    table.sort(session.rolls, function(a, b)
        if a.kind ~= b.kind then return a.kind == "MS" end
        if a.kind == "MS" and session.plusEnabled then
            local aPlus, bPlus = RollPlus(session, a), RollPlus(session, b)
            if aPlus ~= bPlus then return aPlus < bPlus end
        end
        if a.value ~= b.value then return a.value > b.value end
        return string.lower(a.name) < string.lower(b.name)
    end)
end

local function SameRollPriority(session, a, b)
    return a.kind == b.kind and a.value == b.value and (a.kind ~= "MS" or not session.plusEnabled
        or RollPlus(session, a) == RollPlus(session, b))
end

function rollCopies.Leader(session)
    SortRolls(session)
    local leader, ties = nil, 0
    for _, entry in ipairs(session.rolls) do
        if not rollCopies.WasAwarded(session, entry.name) then
            if not leader then leader = entry end
            if not SameRollPriority(session, entry, leader) then break end
            ties = ties + 1
        end
    end
    return leader, ties
end

function EML.AnnounceInfo(key, title)
    local message = EZMasterLootDB[key]:match("^%s*(.-)%s*$")
    if message == "" then
        print("|cffff5555EZMasterLoot:|r Enter " .. title .. " before announcing.")
    elseif message:find("[%c]") then
        print("|cffff5555EZMasterLoot:|r " .. title .. " must be a single line.")
    elseif #message > 255 then
        print("|cffff5555EZMasterLoot:|r " .. title .. " must be at most 255 bytes.")
    elseif S.testMode then
        print("|cff33ff99EZMasterLoot TEST:|r " .. message .. " (no raid message sent)")
    elseif not IsInRaid or not IsInRaid() then
        print("|cffff5555EZMasterLoot:|r Join a raid to announce " .. title .. ".")
    else
        SendAnnouncement(message, "RAID")
    end
end

S.AwardItemDetails, S.GiveItemTo, S.ItemName, S.ItemLink = AwardItemDetails, GiveItemTo, ItemName, ItemLink
S.MIN_WINDOW_SCALE, S.MAX_WINDOW_SCALE = MIN_WINDOW_SCALE, MAX_WINDOW_SCALE
S.GetActiveRollForSlot, S.GetActiveRoll, S.IsTrackedRoll = GetActiveRollForSlot, GetActiveRoll, IsTrackedRoll
S.RemoveRoll, S.ClearAllRolls, S.ClearSlotRoll, S.SameRollItem = RemoveRoll, ClearAllRolls, ClearSlotRoll, SameRollItem
S.CanAttachRoll, S.AttachRoll, S.LootSource = CanAttachRoll, AttachRoll, LootSource
S.TrackItem, S.CreateButton = TrackItem, CreateButton
S.itemActions, S.rollActions, S.plusActions, S.RunPlusAction = itemActions, rollActions, plusActions, RunPlusAction
S.RollPlus, S.SortRolls, S.SameRollPriority = RollPlus, SortRolls, SameRollPriority
