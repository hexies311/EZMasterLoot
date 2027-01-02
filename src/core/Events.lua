-- The countdown tick and game events.
local _, EML = ...
local S = EML.private
local InitDB, IsReadable, IsMasterLooter = S.InitDB, S.IsReadable, S.IsMasterLooter
local RosterClasses, ColorPlayerName, PlusClass = S.RosterClasses, S.ColorPlayerName, S.PlusClass
local rollCopies, nativeAward, AddHistory = S.rollCopies, S.nativeAward, S.AddHistory
local RecordMSAward, CancelPendingAwards = S.RecordMSAward, S.CancelPendingAwards
local GetActiveRoll, ClearAllRolls, FinishRoll = S.GetActiveRoll, S.ClearAllRolls, S.FinishRoll
local SendRollCountdown, UpdateRollBar = S.SendRollCountdown, S.UpdateRollBar
local CancelAwardConfirmation, CreateMainWindow = S.CancelAwardConfirmation, S.CreateMainWindow
local RegisterNativeLootMenu, RegisterNativeAwardTracking = S.RegisterNativeLootMenu, S.RegisterNativeAwardTracking
local AbandonNativeAward, NativeAwardEvent = S.AbandonNativeAward, S.NativeAwardEvent
local UpdateNativeAward, CreateSettings = S.UpdateNativeAward, S.CreateSettings
local OnSystemMessage, ScanLoot = S.OnSystemMessage, S.ScanLoot
local BeginLiveLootSession, DisableTestMode = S.BeginLiveLootSession, S.DisableTestMode
local CreateMinimapButton = S.CreateMinimapButton

local eventFrame = CreateFrame("Frame")
local lootDebug = {LOOT_READY = 0, LOOT_OPENED = 0, LOOT_SLOT_CLEARED = 0, LOOT_CLOSED = 0}
eventFrame:SetScript("OnUpdate", function()
    if EML.raid.zone and EML.raid.zone.retryAt and GetTime() >= EML.raid.zone.retryAt then
        EML.raid.UpdateLocation()
        EML.raid.ShowPrompt()
        if S.mainFrame and S.mainFrame:IsShown() then EML.Refresh() end
    end
    if not S.testMode and EML.raid.waitingSince and GetTime() - EML.raid.waitingSince >= 5 then
        EML.raid.Ask("Raid lockout information did not arrive. Choose a record in History or start a new one.")
        EML.raid.ShowPrompt()
    end
    UpdateNativeAward()
    local expired = false
    local now = GetTime()
    EML.UpdateDemo(now)
    EML.UpdateMirror(now)
    for i = #EML.activeRollResults, 1, -1 do
        local result = EML.activeRollResults[i]
        if result.fadeUntil and now >= result.fadeUntil then
            table.remove(EML.activeRollResults, i)
            expired = true
        elseif not result.fadeUntil and now >= result.expires then
            result.fadeUntil = now + EML.minibarFadeSeconds
            expired = true
        end
    end
    if EZMasterLootDB.showActiveRollBar and EML.activeRollBar and EML.activeRollBar.row.fadeUntil
        and now >= EML.activeRollBar.row.fadeUntil then expired = true end
    if expired then EML.UpdateActiveRollBar() end
    local roll = GetActiveRoll()
    if (not roll or roll.finished) and not next(S.pendingAwards) and not next(rollCopies.pending) then return end
    if roll and not roll.finished then
        local remaining = math.ceil(roll.deadline - now)
        if remaining <= 0 then
            FinishRoll(roll)
        elseif remaining < roll.lastCountdown then
            roll.lastCountdown = remaining
            SendRollCountdown(roll, remaining)
            EML.Refresh()
        end
        if not roll.finished and S.mainFrame and S.mainFrame:IsShown() and S.activeTab == "loot" then
            for i = 1, (S.rowsFrame.used.rollBar or 0) do
                local bar = S.rowsFrame.pool.rollBar[i]
                if bar.rollSession == roll then UpdateRollBar(bar, roll, now) end
            end
        end
        local minibar = EML.activeRollBar
        if not roll.finished and minibar and minibar:IsShown() and minibar.row:IsShown() then
            EML.UpdateCountdownBar(minibar.row.progress, roll, now, 200)
        end
    end
    local refresh
    for slot, award in pairs(S.pendingAwards) do
        if now - award.started >= 10 then
            S.pendingAwards[slot] = nil
            if rollCopies.pending[slot] then
                rollCopies.Invalidate(rollCopies.pending[slot].roll)
                refresh = true
            end
            rollCopies.pending[slot] = nil
            print("|cffff5555EZMasterLoot:|r Could not confirm the MS award to "
                .. ColorPlayerName(award.name, PlusClass(RosterClasses(), award.name))
                .. "; history and +1 were not updated.")
        end
    end
    for slot, award in pairs(rollCopies.pending) do
        if now - award.started >= 10 then
            rollCopies.pending[slot] = nil
            rollCopies.Invalidate(award.roll)
            refresh = true
            print("|cffff5555EZMasterLoot:|r Could not confirm the award to "
                .. ColorPlayerName(award.name, PlusClass(RosterClasses(), award.name))
                .. (award.history and "; history was not updated." or "; verify the award and history."))
        end
    end
    if refresh and S.mainFrame and S.mainFrame:IsShown() then EML.Refresh() end
end)
local events = {"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "UPDATE_INSTANCE_INFO",
    "ENCOUNTER_END", "LOOT_OPENED", "LOOT_READY", "OPEN_MASTER_LOOT_LIST", "LOOT_SLOT_CLEARED",
    "LOOT_SLOT_CHANGED", "LOOT_CLOSED", "CHAT_MSG_SYSTEM", "GROUP_ROSTER_UPDATE", "PARTY_LOOT_METHOD_CHANGED"}
for _, event in ipairs(events) do
    local ok, err = pcall(eventFrame.RegisterEvent, eventFrame, event)
    if not ok then
        print("|cffff5555EZMasterLoot:|r Could not register " .. event .. ": " .. tostring(err))
    end
end
eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "LOOT_READY" or event == "LOOT_OPENED" then
        EML.StopDemo()
        -- Test mode hides the loot menu actions, so real master loot switches back to live.
        if S.testMode and IsMasterLooter() then
            print("|cff33ff99EZMasterLoot:|r Real loot opened, so test rolls were cleared.")
            ClearAllRolls()
            DisableTestMode()
        end
    end
    NativeAwardEvent(event, ...)
    if lootDebug[event] then
        lootDebug[event] = lootDebug[event] + 1
        lootDebug.lastEvent = event
    end
    if event == "PLAYER_LOGIN" then
        InitDB()
        EML.raid.UpdateLocation()
        EML.UpdateActiveRollBar()
        RegisterNativeLootMenu()
        RegisterNativeAwardTracking()
        CreateMainWindow()
        CreateSettings()
        CreateMinimapButton()
        print("|cff33ff99EZMasterLoot loaded.|r Type /ezml or /ezmasterloot to open.")
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        EML.raid.UpdateLocation()
        if S.mainFrame and S.mainFrame:IsShown() then EML.Refresh() end
    elseif event == "UPDATE_INSTANCE_INFO" then
        if not S.testMode then EML.raid.UpdateLockout() end
        if S.mainFrame and S.mainFrame:IsShown() then EML.Refresh() end
    elseif event == "ENCOUNTER_END" then
        if not S.testMode and EML.raid.zone and type(RequestRaidInfo) == "function" then RequestRaidInfo() end
    elseif event == "LOOT_OPENED" or event == "LOOT_READY" then
        local masterLooter = not S.testMode and IsMasterLooter()
        lootDebug.lastOpen = {
            event = event, mode = S.testMode and "test" or "live",
            master = S.testMode and "bypassed" or tostring(masterLooter),
            slots = GetNumLootItems and GetNumLootItems() or nil,
        }
        if not S.testMode and not masterLooter then
            if S.currentCorpseID or next(S.pendingAwards) then
                CancelAwardConfirmation()
                S.lootRevision = S.lootRevision + 1
                CancelPendingAwards()
            end
            for _, roll in ipairs(S.trackedRolls) do
                if roll.session == S.currentCorpseID then roll.session = nil end
            end
            S.lootSlots, S.currentCorpseID, S.currentCorpseName, S.currentActiveSlot = {}, nil, nil, nil
            S.attachConfirmation = nil
            -- A viewer opening their own loot keeps the window they are following along in.
            local viewing = EML.Sync and EML.Sync.Active()
            if S.mainFrame and not viewing and not EZMasterLootDB.keepOpenAfterLoot then S.mainFrame:Hide() end
            if #S.trackedRolls > 0 or (S.mainFrame and S.mainFrame:IsShown()) then EML.Refresh() end
            return
        end
        
        if not S.testMode then BeginLiveLootSession() end
        ScanLoot()
        lootDebug.lastOpen.detected = #S.lootSlots
        if S.mainFrame and (S.testMode or EZMasterLootDB.showOnLoot) then S.mainFrame:Show() end
    elseif event == "LOOT_SLOT_CHANGED" then
        S.nativeLootRevision = S.nativeLootRevision + 1
    elseif event == "LOOT_SLOT_CLEARED" then
        local slot = ...
        if not IsReadable(slot) then
            print("|cffff5555EZMasterLoot:|r The cleared loot slot is restricted; verify the items before awarding.")
            CancelAwardConfirmation()
            S.lootRevision = S.lootRevision + 1
            CancelPendingAwards()
            for _, roll in ipairs(S.trackedRolls) do
                if roll.session == S.currentCorpseID then roll.session, roll.needsConfirmation = nil, true end
            end
            S.attachConfirmation = nil
            S.currentActiveSlot = nil
            ScanLoot()
            return
        end
        if slot then
            CancelAwardConfirmation()
            S.lootRevision = S.lootRevision + 1
            -- A lower cleared slot can renumber pending slots, so their recipients cannot be verified.
            if type(slot) == "number" then
                for pendingSlot, pending in pairs(rollCopies.pending) do
                    if pendingSlot > slot then
                        rollCopies.pending[pendingSlot] = nil
                        S.pendingAwards[pendingSlot] = nil
                        rollCopies.Invalidate(pending.roll)
                        print("|cffff5555EZMasterLoot:|r Loot slots moved before the award to "
                            .. ColorPlayerName(pending.name, PlusClass(RosterClasses(), pending.name))
                            .. (pending.history and " could be confirmed; history and standings were not updated."
                                or " could be confirmed; verify the award and history."))
                    end
                end
                if nativeAward.context and nativeAward.context.selection.slot > slot then AbandonNativeAward() end
            end
        end
        local award = slot and S.pendingAwards[slot]
        local rollAward = slot and rollCopies.pending[slot]
        if rollAward and rollAward.corpse == S.currentCorpseID then
            rollCopies.pending[slot] = nil
            rollCopies.Mark(rollAward.roll, rollAward.name)
            if rollAward.history then AddHistory(rollAward.history, rollAward.raidContext) end
            EML.AddMinibarAwardResult(rollAward.name, false, false, rollAward.item, rollAward.icon)
        end
        if award and award.corpse == S.currentCorpseID then
            S.pendingAwards[slot] = nil
            RecordMSAward(award.name, award.raidContext)
        end
        rollCopies.BeforeClear(slot)
        local done, count = nil, #S.lootSlots
        if slot == S.currentActiveSlot then
            for _, data in ipairs(S.lootSlots) do
                if data.slot == slot then done = data; break end
            end
            S.currentActiveSlot = nil
        end
        ScanLoot()
        if done and #S.lootSlots < count then
            rollCopies.Advance(done)
            EML.Refresh()
        end
    elseif event == "LOOT_CLOSED" then
        if S.testMode then return end
        CancelAwardConfirmation()
        S.lootRevision = S.lootRevision + 1
        CancelPendingAwards()
        for _, roll in ipairs(S.trackedRolls) do
            if roll.session == S.currentCorpseID then roll.session = nil end
        end
        S.attachConfirmation = nil
        S.lootSlots = {}
        S.currentCorpseID = nil
        S.currentCorpseName = nil
        S.currentActiveSlot = nil
        if S.mainFrame and not (EML.Sync and EML.Sync.Active()) and not EZMasterLootDB.keepOpenAfterLoot then
            S.mainFrame:Hide()
        end
        EML.Refresh()
    elseif event == "CHAT_MSG_SYSTEM" then
        OnSystemMessage(...)
    elseif event == "GROUP_ROSTER_UPDATE" then
        EML.groupRosterRevision = EML.groupRosterRevision + 1
        EML.raid.RecordRoster()
        if S.mainFrame and S.mainFrame:IsShown() then EML.Refresh() end
        if S.settingsFrame and S.settingsFrame:IsShown() then
            S.settingsFrame.updateCharacterColors()
            S.settingsFrame.updateMasterLooter()
        end
    elseif event == "PARTY_LOOT_METHOD_CHANGED" then
        if S.settingsFrame and S.settingsFrame:IsShown() then S.settingsFrame.updateMasterLooter() end
    end
    EML.raid.ShowPrompt()
end)

S.lootDebug = lootDebug
