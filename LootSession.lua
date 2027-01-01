-- Scanning the open corpse, switching test mode, and opening the window.
local _, EML = ...
local S = EML.private
local IsReadable, IsMasterLooter, rollCopies = S.IsReadable, S.IsMasterLooter, S.rollCopies
local CancelPendingAwards, ItemName, ItemLink = S.CancelPendingAwards, S.ItemName, S.ItemLink
local LootSource, SameRollItem, AttachRoll = S.LootSource, S.SameRollItem, S.AttachRoll
local GetActiveRollForSlot, ClearAllRolls = S.GetActiveRollForSlot, S.ClearAllRolls
local CancelAwardConfirmation, CreateMainWindow = S.CancelAwardConfirmation, S.CreateMainWindow
local AbandonNativeAward, NativeLootSelection = S.AbandonNativeAward, S.NativeLootSelection

local ScanLoot

local function BeginLiveLootSession()
    if S.currentCorpseID then return end
    -- Target GUIDs can be secret; the loot-window lifetime provides the session boundary.
    S.lootSessionSerial = S.lootSessionSerial + 1
    S.currentCorpseID = "live" .. S.lootSessionSerial
    S.currentCorpseName = nil
    if UnitExists and UnitName then
        local exists = UnitExists("target")
        if IsReadable(exists) and exists then
            local name = UnitName("target")
            if IsReadable(name) and type(name) == "string" and name ~= "" then S.currentCorpseName = name end
        end
    end
end

-- Item links can load after the loot window opens, leaving the earlier scan without the clicked item.
function EML.RefreshNativeLoot(owner)
    local frame = _G.LootFrame
    if S.testMode or not frame or owner ~= frame.selectedLootFrame or not IsMasterLooter()
        or NativeLootSelection(owner) then return end
    local slot, link = frame.selectedSlot, frame.selectedItemLink
    if not IsReadable(slot) or type(slot) ~= "number" or not IsReadable(link) or not link
        or ItemLink(slot) ~= link then return end
    BeginLiveLootSession()
    ScanLoot()
end

local function EnableTestMode()
    if #S.trackedRolls > 0 then
        print("|cffff5555EZMasterLoot:|r Reset or distribute tracked rolls before changing modes.")
        return
    end
    EML.StopDemo()
    EML.ClearFadingMinibarItem()
    CancelAwardConfirmation()
    AbandonNativeAward()
    S.lootRevision = S.lootRevision + 1
    CancelPendingAwards()
    S.confirmClearPlus = false
    S.confirmDeletePlus = nil
    S.testMode = true
    S.testPlusPlayers = {}
    EML.testClasses = {}
    for _, player in ipairs(EML.testPlayers) do EML.testClasses[string.lower(player.name)] = player.class end
    ClearAllRolls()
    S.currentCorpseID = "EZMasterLootTest"
    S.currentCorpseName = nil
    S.currentActiveSlot = nil
    S.testLoot = {
        [-1] = "|cffa335ee[Thunderfury, Blessed Blade of the Windseeker]|r",
        [-2] = "|cff0070dd[Brutality Blade]|r",
        [-3] = "|cff1eff00[Fiery Core]|r",
        [-4] = "|cff1eff00[Fiery Core]|r",
    }
    S.lootSlots = {
        {slot=-1, icon="Interface\\Icons\\INV_Sword_39"},
        {slot=-2, icon="Interface\\Icons\\INV_Sword_25"},
        {slot=-3, icon="Interface\\Icons\\INV_Misc_Gem_Pearl_04",
            link=S.testLoot[-3], itemName="Fiery Core", source="EZMasterLootTest"},
        {slot=-4, icon="Interface\\Icons\\INV_Misc_Gem_Pearl_04",
            link=S.testLoot[-4], itemName="Fiery Core", source="EZMasterLootTest"},
    }
    if S.mainFrame then S.mainFrame:Show() end
    EML.Refresh()
    print("|cff33ff99EZMasterLoot TEST MODE enabled.|r Sample loot loaded; test awards never move real items.")
end

local function DisableTestMode()
    if #S.trackedRolls > 0 then
        print("|cffff5555EZMasterLoot:|r Reset or distribute tracked rolls before changing modes.")
        return
    end
    EML.StopDemo()
    EML.ClearFadingMinibarItem()
    CancelAwardConfirmation()
    AbandonNativeAward()
    S.lootRevision = S.lootRevision + 1
    CancelPendingAwards()
    S.confirmClearPlus = false
    S.confirmDeletePlus = nil
    S.testMode = false
    EML.testClasses = nil
    EML.raid.UpdateLocation()
    ClearAllRolls()
    S.currentCorpseID = nil
    S.currentCorpseName = nil
    S.currentActiveSlot = nil
    S.testLoot = {}
    S.lootSlots = {}
    ScanLoot()
    if #S.lootSlots > 0 then
        BeginLiveLootSession()
        EML.Refresh()
    end
    EML.raid.ShowPrompt()
    print("|cff33ff99EZMasterLoot:|r Test mode disabled.")
end

function EML.ShowMainWindow()
    if not S.mainFrame then CreateMainWindow() end
    S.mainFrame:Show()
    EML.Refresh()
end

function EML.ExpandMinibar()
    if not S.mainFrame then CreateMainWindow() end
    local bar = EML.activeRollBar
    local left, top = bar:GetLeft(), bar:GetTop()
    if IsReadable(left) and IsReadable(top) and type(left) == "number" and type(top) == "number" then
        local ratio = bar:GetScale() / S.mainFrame:GetScale()
        S.mainFrame:ClearAllPoints()
        S.mainFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * ratio, top * ratio)
    end
    EML.ShowMainWindow()
end

ScanLoot = function()
    if S.testMode then EML.Refresh(); return end
    S.lootSlots = {}
    local count = GetNumLootItems and GetNumLootItems() or 0
    for slot = 1, count do
        local hasItem = true
        if LootSlotHasItem then
            local ok, result = pcall(LootSlotHasItem, slot)
            if ok then hasItem = result end
        end
        if hasItem and ItemName(slot) ~= "Unknown item" then
            local icon, quality, itemName
            if GetLootSlotInfo then
                local texture, name, _, _, itemQuality = GetLootSlotInfo(slot)
                icon, quality = texture, itemQuality
                if IsReadable(name) and type(name) == "string" and name ~= "" then itemName = name end
            end
            S.lootSlots[#S.lootSlots + 1] = { slot = slot, link = ItemLink(slot), name = ItemName(slot),
                itemName = itemName, icon = icon, quality = quality, source = LootSource(slot) }
        end
    end
    for _, roll in ipairs(S.trackedRolls) do
        if roll.session == S.currentCorpseID and S.currentCorpseID then
            local current
            for _, data in ipairs(S.lootSlots) do
                if data.slot == roll.slot then current = data; break end
            end
            if not current or not SameRollItem(roll, current)
                or (roll.source and current.source and roll.source ~= current.source) then
                roll.session = nil
                S.attachConfirmation = nil
            end
        end
    end
    rollCopies.AfterScan()
    for _, roll in ipairs(S.trackedRolls) do
        if not roll.session and not roll.needsConfirmation and roll.autoReattach and roll.source and roll.link then
            local match, claims = nil, 0
            for _, other in ipairs(S.trackedRolls) do
                if other.source == roll.source and other.link == roll.link then claims = claims + 1 end
            end
            for _, data in ipairs(S.lootSlots) do
                if data.source == roll.source and data.link == roll.link and not GetActiveRollForSlot(data.slot) then
                    if match then match = false; break end
                    match = data
                end
            end
            if claims == 1 and match then AttachRoll(roll, match) end
        end
    end
    if S.currentActiveSlot then
        local found = false
        for _, slotData in ipairs(S.lootSlots) do
            if slotData.slot == S.currentActiveSlot then found = true; break end
        end
        if not found then S.currentActiveSlot = nil end
    end
    EML.Refresh()
end

S.ScanLoot, S.BeginLiveLootSession = ScanLoot, BeginLiveLootSession
S.EnableTestMode, S.DisableTestMode = EnableTestMode, DisableTestMode
