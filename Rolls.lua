-- Starting rolls and reading them from chat.
local _, EML = ...
local S = EML.private
local CleanName, SameName, IsReadable = S.CleanName, S.SameName, S.IsReadable
local ValidRollSeconds, PlusRecord, rollCopies = S.ValidRollSeconds, S.PlusRecord, S.rollCopies
local ItemName, ItemLink, GetActiveRoll = S.ItemName, S.ItemLink, S.GetActiveRoll
local RemoveRoll, SortRolls, FinishRoll = S.RemoveRoll, S.SortRolls, S.FinishRoll
local SendRollMessage, SendRollCountdown = S.SendRollMessage, S.SendRollCountdown

function EML.raid.ShowPrompt()
    if S.testMode or not EML.raid.promptRequested or not S.mainFrame then return end
    -- Someone following the loot master has no record of their own to choose.
    if EML.Sync and EML.Sync.Active() then return end
    EML.raid.promptRequested = nil
    EML.raid.OpenHistory()
    S.confirmClearPlus = false
    S.activeTab = "history"
    S.mainFrame:Show()
    EML.Refresh()
    S.mainFrame.scroll:SetVerticalScroll(0)
end

function EML.StartRoll(slot)
    EML.StopDemo()
    if not S.testMode and EML.raid.zone and not EML.raid.active then
        print("|cffff5555EZMasterLoot:|r Select or start a raid record in History before rolling.")
        return
    end
    local duration = EZMasterLootDB.rollSeconds
    if not ValidRollSeconds(duration) then
        print("|cffff5555EZMasterLoot:|r Invalid roll duration. Set a valid timer in Settings.")
        return
    end
    local slotData
    for _, data in ipairs(S.lootSlots) do
        if data.slot == slot then slotData = data; break end
    end
    if not slotData or not S.currentCorpseID then
        print("|cffff5555EZMasterLoot:|r Open the loot window before starting a roll.")
        return
    end
    if not rollCopies.SlotMatches(slot) then
        print("|cffff5555EZMasterLoot:|r This loot slot changed; reopen the loot window and verify the item.")
        return
    end
    local activeRoll = GetActiveRoll()
    if activeRoll and GetTime() >= activeRoll.deadline then
        FinishRoll(activeRoll)
        activeRoll = GetActiveRoll()
    end
    local restarted, linked = nil, rollCopies.Resolve(slot)
    if activeRoll then
        if activeRoll ~= linked then
            print("|cffff5555EZMasterLoot:|r Wait for the current roll to finish before starting another.")
            return
        end
        if rollCopies.IsPending(activeRoll) then
            print("|cffff5555EZMasterLoot:|r Wait for the pending award to be confirmed.")
            return
        end
        restarted = activeRoll
    elseif linked then
        if rollCopies.IsPending(linked) then
            print("|cffff5555EZMasterLoot:|r Wait for the pending award to be confirmed.")
            return
        elseif linked.distributed then
            print("|cffff5555EZMasterLoot:|r Reset or distribute this item's previous roll first.")
            return
        end
        restarted = linked
    end
    local link = ItemName(slot)
    if not link or link == "" then
        print("|cffff5555EZMasterLoot:|r Could not get item name for slot " .. tostring(slot))
        return
    end
    if restarted then RemoveRoll(restarted) end
    S.rollSerial = S.rollSerial + 1
    S.currentActiveSlot = slot
    local newRoll = {
        id = S.rollSerial, slot = slot, item = link, kind = "MS/OS",
        session = S.currentCorpseID, source = slotData.source, link = slotData.link or (S.testMode and ItemLink(slot)),
        itemName = slotData.itemName, icon = slotData.icon, quality = slotData.quality,
        rolls = {}, started = time(), awarded = restarted and restarted.awarded or nil,
        distributed = restarted and restarted.distributed or nil,
        testMode = S.testMode, plusEnabled = EZMasterLootDB.plusEnabled, raidContext = EML.raid.Capture(),
        deadline = GetTime() + duration, duration = duration, lastCountdown = duration
    }
    if newRoll.source and newRoll.link then
        local matches = 0
        for _, data in ipairs(S.lootSlots) do
            if data.source == newRoll.source and data.link == newRoll.link then matches = matches + 1 end
        end
        for _, other in ipairs(S.trackedRolls) do
            if other.source == newRoll.source and other.link == newRoll.link then
                matches = matches + 1
                other.autoReattach = false
            end
        end
        newRoll.autoReattach = matches == 1
    end
    if S.testMode then
        newRoll.rolls = {}
        for _, player in ipairs(EML.testPlayers) do
            newRoll.rolls[#newRoll.rolls + 1] = {name = player.name, value = player.value, kind = "MS"}
        end
        if newRoll.plusEnabled then
            for _, entry in ipairs(newRoll.rolls) do PlusRecord(entry.name, newRoll.raidContext) end
        end
        print("|cff33ff99EZMasterLoot TEST:|r Simulated MS/OS roll. No raid message sent.")
    else
        local announced = SendRollMessage(newRoll,
            "Roll for " .. link .. " — MS /roll 100, OS /roll 99 (MS > OS)", true)
        if announced then print("|cff33ff99EZMasterLoot:|r MS/OS roll started for " .. link) end
    end
    S.trackedRolls[#S.trackedRolls + 1] = newRoll
    SendRollCountdown(newRoll, duration)
    EML.Refresh()
end

local function ParseRoll(message)
    if not IsReadable(message) or type(message) ~= "string" then return nil end
    -- English system message: "Player rolls 87 (1-100)"
    local name, value, low, high = message:match("^(.+) rolls (%d+) %((%d+)%-(%d+)%)$")
    value, low, high = tonumber(value), tonumber(low), tonumber(high)
    if not name or not value or low ~= 1 or (high ~= 99 and high ~= 100)
        or value < low or value > high then return nil end
    return name, value, high == 100 and "MS" or "OS"
end

local function OnSystemMessage(message)
    local activeRoll = GetActiveRoll()
    if not activeRoll then return end
    if activeRoll.finished then return end
    if GetTime() >= activeRoll.deadline then
        FinishRoll(activeRoll)
        return
    end
    local name, value, kind = ParseRoll(message)
    if not name then return end
    name = CleanName(name)
    if rollCopies.WasAwarded(activeRoll, name) then return end
    for _, existing in ipairs(activeRoll.rolls) do
        if SameName(existing.name, name) then return end
    end
    if activeRoll.plusEnabled and kind == "MS" then PlusRecord(name, activeRoll.raidContext) end
    table.insert(activeRoll.rolls, { name = name, value = value, kind = kind })
    SortRolls(activeRoll)
    EML.Refresh()
end

S.OnSystemMessage = OnSystemMessage
