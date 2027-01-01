-- The /ezml slash command and the EllesmereUI skin hook.
local _, EML = ...
local S = EML.private
local IsMasterLooter, rollCopies, lootDebug = S.IsMasterLooter, S.rollCopies, S.lootDebug
local ItemName, ItemLink = S.ItemName, S.ItemLink
local GetActiveRollForSlot, GetActiveRoll, RemoveRoll = S.GetActiveRollForSlot, S.GetActiveRoll, S.RemoveRoll
local CreateMainWindow = S.CreateMainWindow
local EnableTestMode, DisableTestMode = S.EnableTestMode, S.DisableTestMode

SLASH_EZMASTERLOOT1 = "/ezml"
SLASH_EZMASTERLOOT2 = "/ezmasterloot"
SlashCmdList["EZMASTERLOOT"] = function(msg)
    msg = string.lower(msg or "")
    if msg == "settings" then
        EML.ToggleSettings()
    elseif msg == "demo" then
        EML.ToggleDemo()
    elseif msg == "test" then
        EnableTestMode()
    elseif msg == "live" then
        DisableTestMode()
    elseif msg == "history" then
        if not S.mainFrame then CreateMainWindow() end
        S.activeTab = "history"
        S.confirmClearPlus = false
        EML.raid.OpenHistory()
        S.mainFrame:Show()
        EML.Refresh()
    elseif msg == "clear" then
        local roll = GetActiveRollForSlot(S.currentActiveSlot) or GetActiveRoll()
        if not roll and #S.trackedRolls == 1 then roll = S.trackedRolls[1] end
        if roll then
            if rollCopies.IsPending(roll) then
                print("|cffff5555EZMasterLoot:|r Wait for the pending award to be confirmed.")
            else
                RemoveRoll(roll)
                EML.Refresh()
                print("|cff33ff99EZMasterLoot:|r Roll cleared.")
            end
        else
            print("|cffff5555EZMasterLoot:|r Select a roll to clear.")
        end
    elseif msg == "lootdebug" then
        local getLootMethod = C_PartyInfo and C_PartyInfo.GetLootMethod or GetLootMethod
        local method, partyID, raidID
        if type(getLootMethod) == "function" then method, partyID, raidID = getLootMethod() end
        print("|cff33ff99EZMasterLoot loot diagnostics:|r")
        print("Mode: " .. (S.testMode and "test" or "live") .. "; master looter: " .. tostring(IsMasterLooter()))
        print("Loot method: " .. tostring(method) .. "; party ID: " .. tostring(partyID)
            .. "; raid ID: " .. tostring(raidID))
        print("Events since reload: READY=" .. lootDebug.LOOT_READY .. ", OPENED=" .. lootDebug.LOOT_OPENED
            .. ", CLEARED=" .. lootDebug.LOOT_SLOT_CLEARED .. ", CLOSED=" .. lootDebug.LOOT_CLOSED)
        print("Last loot event: " .. tostring(lootDebug.lastEvent or "none"))
        local last = lootDebug.lastOpen
        if last then
            print("Last open: " .. last.event .. "; mode=" .. last.mode .. "; master=" .. last.master
                .. "; game slots=" .. tostring(last.slots) .. "; detected=" .. tostring(last.detected or "not scanned"))
        else
            print("Last open: none since reload")
        end
    elseif msg == "sync" then
        EML.Sync.PrintStatus()
    elseif msg == "debug" then
        print("|cff33ff99EZMasterLoot DEBUG INFO:|r")
        print("Test Mode: " .. tostring(S.testMode))
        local activeRoll = GetActiveRoll()
        print("Active Roll: " .. tostring(activeRoll and activeRoll.item or "None"))
        print("Loot Slots: " .. #S.lootSlots)
        
        -- Detailed group/raid info
        print("\n=== GROUP STATUS ===")
        print("IsInRaid: " .. tostring(IsInRaid and IsInRaid() or "N/A"))
        print("IsInGroup: " .. tostring(IsInGroup and IsInGroup() or "N/A"))
        
        if GetNumGroupMembers then
            print("GetNumGroupMembers(): " .. GetNumGroupMembers())
        end
        if GetNumRaidMembers then
            print("GetNumRaidMembers(): " .. GetNumRaidMembers())
        end
        if GetNumPartyMembers then
            print("GetNumPartyMembers(): " .. GetNumPartyMembers())
        end
        
        -- Check if functions exist
        print("\n=== API AVAILABILITY ===")
        print("GetMasterLootCandidate exists: " .. tostring(GetMasterLootCandidate ~= nil))
        print("GiveMasterLoot exists: " .. tostring(GiveMasterLoot ~= nil))
        print("GetLootSlotLink exists: " .. tostring(GetLootSlotLink ~= nil))
        
        -- Check chat/action lockdown
        print("\n=== LOCKDOWN STATUS ===")
        if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown then
            print("Chat locked: " .. tostring(C_ChatInfo.InChatMessagingLockdown()))
        end
        if InCombatLockdown then
            print("Combat lockdown: " .. tostring(InCombatLockdown()))
        end
        
        -- Try calling GetMasterLootCandidate with proper signature
        print("\n=== TESTING GetMasterLootCandidate(slot, index) ===")
        if #S.lootSlots > 0 then
            local testSlot = S.lootSlots[1].slot
            print("Testing with slot " .. testSlot .. ":")
            if GetMasterLootCandidate then
                for i = 1, 10 do
                    local ok, result = pcall(GetMasterLootCandidate, testSlot, i)
                    if ok then
                        if result then
                            print("  Index " .. i .. ": " .. result)
                        else
                            print("  Index " .. i .. ": nil (end of list)")
                            break
                        end
                    else
                        print("  Index " .. i .. ": ERROR - " .. tostring(result))
                        break
                    end
                end
            else
                print("  GetMasterLootCandidate is not available!")
            end
        else
            print("No loot slots available to test. Open a corpse first.")
        end
        
        -- Check master looter
        print("\n=== MASTER LOOT STATUS ===")
        local getLootMethod = C_PartyInfo and C_PartyInfo.GetLootMethod or GetLootMethod
        if type(getLootMethod) == "function" then
            local method, partyID, raidID = getLootMethod()
            print("Loot Method: " .. tostring(method))
            print("Master Looter Party ID: " .. tostring(partyID))
            print("Master Looter Raid ID: " .. tostring(raidID))
            if GetLootThreshold then print("Threshold: " .. tostring(GetLootThreshold())) end
        end
        
        -- Check if raid leader
        print("\n=== LEADER STATUS ===")
        print("IsRaidLeader: " .. tostring(IsRaidLeader and IsRaidLeader() or "N/A"))
        print("IsRaidOfficer: " .. tostring(IsRaidOfficer and IsRaidOfficer() or "N/A"))
        print("IsPartyLeader: " .. tostring(IsPartyLeader and IsPartyLeader() or "N/A"))
        
        print("\n=== CORPSE DATA ===")
        -- Check if we can get target GUID
        if UnitGUID then
            if UnitExists("target") then
                print("Target GUID: " .. tostring(UnitGUID("target")))
                print("Target Name: " .. tostring(UnitName("target")))
                print("Target Level: " .. tostring(UnitLevel("target")))
            else
                print("No target selected")
            end
        end
        
        -- Try to get corpse data
        if UnitExists("corpse") then
            print("Corpse exists!")
            if UnitGUID then print("Corpse GUID: " .. tostring(UnitGUID("corpse"))) end
            if UnitName then print("Corpse Name: " .. tostring(UnitName("corpse"))) end
        else
            print("No corpse unit available")
        end
        
        print("\n=== LOOT SLOT INFO ===")
        for _, slotData in ipairs(S.lootSlots) do
            local slot = slotData.slot
            local name = ItemName(slot)
            local link = ItemLink(slot)
            print("Slot " .. slot .. ":")
            print("  ItemName: " .. tostring(name))
            print("  ItemLink: " .. tostring(link))
            if GetLootSlotInfo then
                local ok, icon, iname, qty, quality = pcall(GetLootSlotInfo, slot)
                if ok then
                    local qualityNames = {
                        [0] = "Poor (Gray)",
                        [1] = "Common (White)",
                        [2] = "Uncommon (Green)",
                        [3] = "Rare (Blue)",
                        [4] = "Epic (Purple)",
                        [5] = "Legendary (Orange)",
                    }
                    local qualityName = qualityNames[quality] or "Unknown (" .. tostring(quality) .. ")"
                    print("  Quality: " .. qualityName .. " (value: " .. tostring(quality) .. ")")
                    print("  Icon: " .. tostring(icon))
                else
                    print("  GetLootSlotInfo error: " .. tostring(iname))
                end
            end
            
        end
        
        if activeRoll then
            print("\n=== ACTIVE ROLL INFO ===")
            print("  Item: " .. activeRoll.item)
            print("  Kind: " .. activeRoll.kind)
            print("  Slot: " .. tostring(activeRoll.slot))
            print("  Rolls: " .. #activeRoll.rolls)
            for i, r in ipairs(activeRoll.rolls) do
                print("    " .. i .. ". " .. r.name .. " - " .. r.value)
            end
        end
    else
        EML.ShowMainWindow()
    end
end

-- Only Blizzard's Assign Loot panel takes the EllesmereUI skin; the addon's own windows keep their design.
if EllesmereUI and EllesmereUI.RegisterSkin then
    EllesmereUI.RegisterSkin("EZMasterLoot", function(skin)
        if EML.ApplyNativeAssignSkin then EML.ApplyNativeAssignSkin(skin) end
    end)
end
