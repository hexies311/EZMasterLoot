-- EZMasterLoot 0.2.1
-- Target: World of Warcraft: Forever (Interface 16001), Lua 5.1.
-- This addon manages a single active MS/OS roll at a time. The chat /roll
-- protocol does not identify an item, so overlapping roll sessions cannot
-- be safely attributed to an item.

local ADDON, EML = ...
EZMasterLootDB = EZMasterLootDB or {}

local MAX_HISTORY_ENTRIES = 200
local defaults = {
    bankCharacter = "",
    disenchanterCharacter = "",
    rollSeconds = 10,
    confirmAwards = true,
    showOnLoot = true,
    showOnMenuRoll = true,
    keepOpenAfterLoot = false,
    showActiveRollBar = true,
    activeRollBarScale = 1,
    plusEnabled = true,
    recentLootLimit = 3,
    lootRules = "",
    discordLink = "",
    history = {},
    plusPlayers = {},
    windowPoint = nil,
    windowRelativePoint = nil,
    windowX = 0,
    windowY = 0,
    windowScale = 1,
}

local function ValidRollSeconds(value)
    return type(value) == "number" and value >= 1 and value <= 2147483647 and value == math.floor(value)
end

local function ValidRecentLootLimit(value)
    return type(value) == "number" and value >= 1 and value <= MAX_HISTORY_ENTRIES and value == math.floor(value)
end

local function InitDB()
    for k, v in pairs(defaults) do
        if EZMasterLootDB[k] == nil then
            if type(v) == "table" then
                EZMasterLootDB[k] = {}
            else
                EZMasterLootDB[k] = v
            end
        end
    end
    if not ValidRollSeconds(EZMasterLootDB.rollSeconds) then
        print("|cffff5555EZMasterLoot:|r Invalid saved roll duration; using 10 seconds.")
        EZMasterLootDB.rollSeconds = defaults.rollSeconds
    end
    if type(EZMasterLootDB.plusEnabled) ~= "boolean" then
        print("|cffff5555EZMasterLoot:|r Invalid saved +1 setting; enabling +1.")
        EZMasterLootDB.plusEnabled = defaults.plusEnabled
    end
    if type(EZMasterLootDB.keepOpenAfterLoot) ~= "boolean" then
        print("|cffff5555EZMasterLoot:|r Invalid saved keep-open setting; using the default.")
        EZMasterLootDB.keepOpenAfterLoot = defaults.keepOpenAfterLoot
    end
    if type(EZMasterLootDB.showOnLoot) ~= "boolean" then
        print("|cffff5555EZMasterLoot:|r Invalid saved show-on-loot setting; using the default.")
        EZMasterLootDB.showOnLoot = defaults.showOnLoot
    end
    if type(EZMasterLootDB.showOnMenuRoll) ~= "boolean" then
        print("|cffff5555EZMasterLoot:|r Invalid saved show-on-menu-roll setting; using the default.")
        EZMasterLootDB.showOnMenuRoll = defaults.showOnMenuRoll
    end
    if type(EZMasterLootDB.showActiveRollBar) ~= "boolean" then
        print("|cffff5555EZMasterLoot:|r Invalid saved active-roll bar setting; using the default.")
        EZMasterLootDB.showActiveRollBar = defaults.showActiveRollBar
    end
    if not ValidRecentLootLimit(EZMasterLootDB.recentLootLimit) then
        print("|cffff5555EZMasterLoot:|r Invalid saved recent loot limit; using 3 awards.")
        EZMasterLootDB.recentLootLimit = defaults.recentLootLimit
    end
    for _, field in ipairs({{"lootRules", "loot rules"}, {"discordLink", "Discord link"}}) do
        if type(EZMasterLootDB[field[1]]) ~= "string" then
            print("|cffff5555EZMasterLoot:|r Invalid saved " .. field[2] .. "; using an empty field.")
            EZMasterLootDB[field[1]] = ""
        end
    end
end

local function CleanName(name)
    if not name then return nil end
    name = tostring(name)
    return name:match("^([^%-]+)") or name
end

local function SameName(a, b)
    if not a or not b then return false end
    return string.lower(CleanName(a) or "") == string.lower(CleanName(b) or "")
end

local function IsReadable(v)
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, v)
        if not ok or secret then return false end
    end
    return true
end

local function ItemAccent(item, quality)
    if IsReadable(quality) and type(quality) == "number" and ITEM_QUALITY_COLORS then
        local color = ITEM_QUALITY_COLORS[quality]
        if color and IsReadable(color.r) and IsReadable(color.g) and IsReadable(color.b) then
            return color.r, color.g, color.b
        end
    end
    if IsReadable(item) and type(item) == "string" then
        local r, g, b = item:match("|c%x%x(%x%x)(%x%x)(%x%x)")
        if r then return tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 end
    end
    return 0.64, 0.60, 0.52
end

local function FullPlayerKey(name)
    local character, realm = name:match("^([^%-]+)%-(.+)$")
    if not character then return nil end
    return string.lower(character .. "-" .. realm:gsub("%s+", ""))
end

local function RosterClasses()
    local classes = {names = {}, fullNames = {}, firstNames = {}}
    if not RAID_CLASS_COLORS then return classes end
    local homeRealm = GetNormalizedRealmName and GetNormalizedRealmName() or (GetRealmName and GetRealmName())
    if not IsReadable(homeRealm) or type(homeRealm) ~= "string" then homeRealm = nil end
    local interface = GetBuildInfo and select(4, GetBuildInfo())
    local isForever = type(interface) == "number" and interface < 20000
    local seenNames, seenFullNames, seenFirstNames = {}, {}, {}
    local function addKey(map, seen, key, class)
        if seen[key] then map[key] = false else seen[key], map[key] = true, class end
    end
    local function add(unit, listedName, listedClass)
        local name, second
        if UnitName then name, second = UnitName(unit) end
        local fullName = GetUnitName and GetUnitName(unit, true)
        local _, class
        if UnitClass then _, class = UnitClass(unit) end
        if not IsReadable(class) or type(class) ~= "string" or class == "" then class = listedClass end
        local function hasSurname(value)
            return IsReadable(value) and type(value) == "string"
                and CleanName(value):find(" ", 1, true) ~= nil
        end
        if hasSurname(fullName) then
            name = fullName
        elseif hasSurname(listedName) then
            name = listedName
        elseif isForever and IsReadable(name) and IsReadable(second) and type(name) == "string"
            and type(second) == "string" and second ~= "" and not name:find(" ", 1, true)
            and not second:find(" ", 1, true) then
            name, second = name .. " " .. second, nil
        elseif (not IsReadable(name) or type(name) ~= "string" or name == "") then
            name = IsReadable(fullName) and fullName or listedName
        end
        if not IsReadable(name) or type(name) ~= "string" or name == "" then return end
        local color = IsReadable(class) and type(class) == "string" and RAID_CLASS_COLORS[class]
        if not color or not IsReadable(color.r) or not IsReadable(color.g) or not IsReadable(color.b) then class = nil end
        local clean = CleanName(name)
        addKey(classes.names, seenNames, string.lower(clean), class)
        addKey(classes.firstNames, seenFirstNames, string.lower(clean:match("^%S+") or clean), class)
        local qualifiedName = FullPlayerKey(name)
        if not qualifiedName and not name:find("-", 1, true) then
            local realm = not isForever and second or nil
            if not IsReadable(realm) or type(realm) ~= "string" or realm == "" then realm = homeRealm end
            if realm and realm ~= "" then qualifiedName = FullPlayerKey(clean .. "-" .. realm) end
        end
        if qualifiedName then addKey(classes.fullNames, seenFullNames, qualifiedName, class) end
    end
    if IsInRaid and IsInRaid() then
        local count = GetNumGroupMembers and GetNumGroupMembers() or (GetNumRaidMembers and GetNumRaidMembers()) or 0
        for i = 1, count do
            local listedName, listedClass
            if GetRaidRosterInfo then
                local name, _, _, _, _, class = GetRaidRosterInfo(i)
                listedName, listedClass = name, class
            end
            add("raid" .. i, listedName, listedClass)
        end
    else
        add("player")
        local count = GetNumSubgroupMembers and GetNumSubgroupMembers()
            or (GetNumGroupMembers and math.max(0, GetNumGroupMembers() - 1))
            or (GetNumPartyMembers and GetNumPartyMembers()) or 0
        for i = 1, count do add("party" .. i) end
    end
    return classes
end

local function PlayerClass(classes, name, record, updateRecord)
    if type(name) ~= "string" then return nil end
    local clean = CleanName(name)
    local key = string.lower(clean)
    local class
    local fullKey = FullPlayerKey(name)
    if fullKey then
        class = classes.fullNames[fullKey]
    elseif clean:find(" ", 1, true) then
        class = classes.names[key]
    else
        class = classes.firstNames[key]
    end
    if class == false then return nil end
    if class then
        if record and updateRecord ~= false then record.class = class end
        return class
    end
    return record and record.class or nil
end

local function ClassColor(class)
    local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class or ""]
    if color and IsReadable(color.r) and IsReadable(color.g) and IsReadable(color.b)
        and type(color.r) == "number" and type(color.g) == "number" and type(color.b) == "number" then
        return color
    end
end

local function SetClassTextColor(text, class, r, g, b)
    local color = ClassColor(class)
    if color then text:SetTextColor(color.r, color.g, color.b) else text:SetTextColor(r, g, b) end
end

local function ColorPlayerName(name, class)
    local color = ClassColor(class)
    if not color then return name end
    return string.format("|cff%02x%02x%02x%s|r", math.floor(color.r * 255 + 0.5),
        math.floor(color.g * 255 + 0.5), math.floor(color.b * 255 + 0.5), name)
end

local function ChatChannel()
    if IsInRaid and IsInRaid() then return "RAID_WARNING" end
    if IsInGroup and IsInGroup() then return "PARTY" end
    return "SAY"
end

local function SendAnnouncement(message, channel)
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
        and C_ChatInfo.InChatMessagingLockdown() then
        print("|cffff5555EZMasterLoot:|r Chat is restricted right now. Try the announcement again out of combat.")
        return false
    end
    if not SendChatMessage then
        print("|cffff5555EZMasterLoot:|r Chat messaging is unavailable.")
        return false
    end
    local ok, err = pcall(SendChatMessage, message, channel or ChatChannel())
    if not ok then
        print("|cffff5555EZMasterLoot:|r Could not send chat message: " .. tostring(err))
        return false
    end
    return true
end

local masterLootAPIMissingReported, masterLootUnitAPIMissingReported = false, false
local function IsMasterLooter()
    local nativeCheck = _G.IsMasterLooter
    if type(nativeCheck) == "function" and nativeCheck() then return true end
    local getLootMethod = C_PartyInfo and C_PartyInfo.GetLootMethod or GetLootMethod
    if type(getLootMethod) ~= "function" then
        if type(nativeCheck) ~= "function" and not masterLootAPIMissingReported then
            print("|cffff5555EZMasterLoot:|r Cannot determine the master looter; the loot method API is unavailable.")
            masterLootAPIMissingReported = true
        end
        return false
    end
    local method, masterPartyID, masterRaidID = getLootMethod()
    local masterMethod = Enum and Enum.LootMethod and Enum.LootMethod.Masterlooter or 2
    if method ~= "master" and method ~= masterMethod then return false end
    if masterPartyID == 0 then return true end
    if type(masterRaidID) == "number" and masterRaidID > 0 then
        if type(UnitIsUnit) == "function" then
            return not not UnitIsUnit("raid" .. masterRaidID, "player")
        end
        if masterPartyID == nil and type(nativeCheck) ~= "function" and not masterLootUnitAPIMissingReported then
            print("|cffff5555EZMasterLoot:|r Cannot verify the raid master looter; the unit comparison API is unavailable.")
            masterLootUnitAPIMissingReported = true
        end
    end
    return false
end

local function GetCandidates(slot)
    local candidates = {}
    if not GetMasterLootCandidate then return candidates end
    if not slot then return candidates end
    
    -- WoW Forever API: GetMasterLootCandidate(slot, index)
    local index = 1
    while true do
        local ok, name = pcall(GetMasterLootCandidate, slot, index)
        if not ok then
            -- Error occurred, stop trying
            break
        end
        if not name or name == "" then
            -- No more candidates for this slot
            break
        end
        if IsReadable(name) then
            candidates[#candidates + 1] = { index = index, name = name }
        end
        index = index + 1
        if index > 20 then break end  -- Safety limit
    end
    return candidates
end

local testMode = false
local testLoot = {}
local testPlusPlayers = {}
local currentCorpseID, lootSessionSerial = nil, 0
local pendingAwards = {}
local nativeAward = {registered = false}
local rollCopies = {pending = {}}

local function PlusPlayers()
    return testMode and testPlusPlayers or EZMasterLootDB.plusPlayers
end

local function PlusRecord(name)
    local clean = CleanName(name)
    local key = string.lower(clean)
    local players = PlusPlayers()
    if not players[key] then players[key] = {name = clean, count = 0} end
    PlayerClass(RosterClasses(), clean, players[key])
    return players[key]
end

local function PlusCount(name)
    local player = PlusPlayers()[string.lower(CleanName(name))]
    return player and player.count or 0
end

local function PlusClass(classes, name)
    if type(name) ~= "string" then return nil end
    local record
    if not name:find("-", 1, true) then record = PlusPlayers()[string.lower(name)] end
    return PlayerClass(classes, name, record, EZMasterLootDB.plusEnabled)
end

local function AddHistory(entry)
    local classes = RosterClasses()
    entry.class = PlayerClass(classes, entry.recipient, entry) or PlusClass(classes, entry.recipient)
    table.insert(EZMasterLootDB.history, 1, entry)
    while #EZMasterLootDB.history > MAX_HISTORY_ENTRIES do
        table.remove(EZMasterLootDB.history)
    end
end

local function RecordMSAward(name)
    local player = PlusRecord(name)
    player.count = player.count + 1
    print("|cff33ff99EZMasterLoot:|r " .. ColorPlayerName(player.name, PlusClass(RosterClasses(), player.name))
        .. " is now +" .. player.count .. ".")
end

local function CancelPendingAwards()
    local classes = RosterClasses()
    for _, award in pairs(pendingAwards) do
        print("|cffff5555EZMasterLoot:|r Could not confirm the MS award to "
            .. ColorPlayerName(award.name, PlusClass(classes, award.name)) .. "; history and +1 were not updated.")
    end
    for slot, award in pairs(rollCopies.pending) do
        if not pendingAwards[slot] then
            print("|cffff5555EZMasterLoot:|r Could not confirm the award to "
                .. ColorPlayerName(award.name, PlusClass(classes, award.name))
                .. (award.history and "; history was not updated." or "; verify the award and history."))
        end
    end
    pendingAwards = {}
    rollCopies.pending = {}
end

local function GiveItemTo(slot, targetName, trackMS, roll, history)
    if not slot or not targetName then return false, "Missing loot slot or recipient." end
    if testMode then
        print("|cff33ff99EZMasterLoot TEST:|r Simulated award to "
            .. ColorPlayerName(targetName, PlusClass(RosterClasses(), targetName)) .. ". No real loot moved.")
        if trackMS then RecordMSAward(targetName) end
        return true
    end
    local linkedRoll = roll or rollCopies.Resolve(slot)
    if linkedRoll and rollCopies.IsPending(linkedRoll) then
        return false, "An award for this roll is awaiting confirmation."
    end
    if pendingAwards[slot] then return false, "An MS award for this slot is awaiting confirmation." end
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
            local pending
            if trackMS then
                pending = {name = targetName, corpse = currentCorpseID, started = GetTime()}
                pendingAwards[slot] = pending
            end
            local rollPending
            if roll then
                rollPending = {name = targetName, corpse = currentCorpseID, started = GetTime(),
                    roll = roll, history = history}
                rollCopies.pending[slot] = rollPending
            end
            -- GiveMasterLoot signature: GiveMasterLoot(slot, index)
            local ok, err = pcall(GiveMasterLoot, slot, candidate.index)
            if not ok then
                if pendingAwards[slot] == pending then pendingAwards[slot] = nil end
                if rollCopies.pending[slot] == rollPending then rollCopies.pending[slot] = nil end
                return false, "API error: " .. tostring(err)
            end
            if pending and pendingAwards[slot] == pending then
                print("|cffffcc66EZMasterLoot:|r Waiting for the loot slot to clear before adding +1.")
            end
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
    if testMode and testLoot[slot] then 
        return testLoot[slot]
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
    if testMode and testLoot[slot] then return testLoot[slot] end
    
    local link = ItemLink(slot)
    if link then return link end
    
    if GetLootSlotInfo then
        local ok, icon, name = pcall(GetLootSlotInfo, slot)
        if ok and name and name ~= "" then return name end
    end
    
    return "Unknown item"
end

local mainFrame, rowsFrame, settingsFrame
local confirmClearPlus = false
local confirmDeletePlus
local trackedRolls = {}
local lootSlots = {}
local rollSerial = 0
local activeTab = "loot"
local historyExpandedPlayer, historyItem
local historySearch = ""
local historyCollapsedItems = {}
local historyDelete
local currentCorpseName = nil  -- Current corpse's name
local currentActiveSlot = nil
local lootRevision = 0
local nativeLootRevision = 0
local attachConfirmation
local skinAPI = nil  -- Will hold EllesmereUI's skin API if available
local MIN_WINDOW_SCALE, MAX_WINDOW_SCALE = 0.65, 1.5

local function GetActiveRollForSlot(slot)
    for _, roll in ipairs(trackedRolls) do
        if currentCorpseID and roll.session == currentCorpseID and roll.slot == slot then return roll end
    end
    return nil
end

local function GetActiveRoll()
    for _, roll in ipairs(trackedRolls) do
        if not roll.finished then return roll end
    end
end

local function IsTrackedRoll(roll)
    for _, tracked in ipairs(trackedRolls) do
        if tracked == roll then return true end
    end
    return false
end

local function RemoveRoll(roll)
    for index, tracked in ipairs(trackedRolls) do
        if tracked == roll then
            table.remove(trackedRolls, index)
            if attachConfirmation and attachConfirmation.roll == roll then attachConfirmation = nil end
            return
        end
    end
end

local function ClearAllRolls()
    trackedRolls = {}
    attachConfirmation = nil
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
        attachConfirmation = nil
    end
end

function rollCopies.Resolve(slot)
    if not currentCorpseID then return nil end
    local exact = GetActiveRollForSlot(slot)
    if exact then return exact end
    local data
    for _, candidate in ipairs(lootSlots) do
        if candidate.slot == slot then data = candidate; break end
    end
    if not data or not data.source or not data.link then return nil end
    local match
    for _, roll in ipairs(trackedRolls) do
        if roll.session == currentCorpseID and roll.source == data.source and roll.link == data.link then
            if match then return nil end
            match = roll
        end
    end
    return match
end

function rollCopies.BeforeClear(slot)
    if not currentCorpseID then return end
    local roll = rollCopies.Resolve(slot)
    if not roll then
        local cleared
        for _, data in ipairs(lootSlots) do
            if data.slot == slot then cleared = data; break end
        end
        if cleared then
            for _, candidate in ipairs(trackedRolls) do
                if candidate.session == currentCorpseID and SameRollItem(candidate, cleared)
                    and (not candidate.source or not cleared.source or candidate.source == cleared.source) then
                    candidate.distributed = true
                end
            end
        end
        return
    end
    roll.distributed = true
    -- Independently started rolls must not silently claim each other's copies.
    for _, other in ipairs(trackedRolls) do
        if other ~= roll and SameRollItem(roll, other)
            and (not roll.source or not other.source or roll.source == other.source) then
            if roll.slot == slot then RemoveRoll(roll) end
            return
        end
    end
    local count, verified = 0, roll.source ~= nil and roll.link ~= nil
    for _, data in ipairs(lootSlots) do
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
    for index = #trackedRolls, 1, -1 do
        local roll = trackedRolls[index]
        local cleared = roll.copyClear
        if cleared then
            roll.copyClear = nil
            local matches, available = 0, nil
            for _, data in ipairs(lootSlots) do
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
                roll.session, roll.slot = currentCorpseID, available.slot
                roll.needsConfirmation = nil
                roll.autoReattach = matches == 1
            else
                roll.session, roll.needsConfirmation = nil, true
                print("|cffff5555EZMasterLoot:|r Confirm the remaining item before reattaching its roll.")
            end
        end
    end
end

function rollCopies.TestClear(slot)
    local index
    for i, data in ipairs(lootSlots) do
        if data.slot == slot and data.consumable then index = i; break end
    end
    if not index then return false end
    rollCopies.BeforeClear(slot)
    table.remove(lootSlots, index)
    testLoot[slot] = nil
    lootRevision = lootRevision + 1
    if currentActiveSlot == slot then currentActiveSlot = nil end
    rollCopies.AfterScan()
    return true
end

local function CanAttachRoll(roll, data)
    if not roll or roll.session or not currentCorpseID or not data then return false end
    if GetActiveRollForSlot(data.slot) then return false end
    if roll.source and data.source and roll.source ~= data.source then return false end
    return SameRollItem(roll, data)
end

local function AttachRoll(roll, data)
    roll.session, roll.slot = currentCorpseID, data.slot
    roll.source = roll.source or data.source
    roll.link = roll.link or data.link
    roll.itemName = roll.itemName or data.itemName
    roll.needsConfirmation = nil
    local matches = 0
    if roll.source and roll.link then
        for _, candidate in ipairs(lootSlots) do
            if candidate.source == roll.source and candidate.link == roll.link then matches = matches + 1 end
        end
        for _, other in ipairs(trackedRolls) do
            if other ~= roll and other.source == roll.source and other.link == roll.link then
                matches = matches + 1
                other.autoReattach = false
            end
        end
    end
    roll.autoReattach = matches == 1
    attachConfirmation = nil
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
    if testMode then return true end
    for _, data in ipairs(lootSlots) do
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
    if currentActiveSlot == slot then return end
    currentActiveSlot = slot
    attachConfirmation = nil
    EML.Refresh()
end

local function CreateButton(parent, text, width, height)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width or 100, height or 22)
    b:SetText(text)
    return b
end

local SnapshotRoll
local itemActions = {
    {"MS", "Main Spec", 0.50, 0.85, 0.60, function(slot)
        EML.StartRoll(slot, "MS")
    end, "Start a Main Spec roll"},
    {"OS", "Off Spec", 0.53, 0.73, 0.93, function(slot)
        EML.StartRoll(slot, "OS")
    end, "Start an Off Spec roll"},
    {"BANK", "Bank", 1, 0.78, 0.43, function(slot)
        local name = EZMasterLootDB.bankCharacter
        if name == "" then print("|cffff5555EZMasterLoot:|r Set a bank character in Settings first."); return end
        local item = ItemName(slot)
        local roll = rollCopies.Resolve(slot)
        local rollHistory = SnapshotRoll(roll)
        local ok, err = GiveItemTo(slot, name, nil, roll)
        if ok then
            AddHistory({ item = item, recipient = name, method = "Bank", time = date("%m-%d %H:%M"),
                rollHistory = rollHistory })
            if testMode then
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
        local rollHistory = SnapshotRoll(roll)
        local ok, err = GiveItemTo(slot, name, nil, roll)
        if ok then
            AddHistory({ item = item, recipient = name, method = "Disenchant", time = date("%m-%d %H:%M"),
                rollHistory = rollHistory })
            if testMode then
                rollCopies.Mark(roll, name)
                if not rollCopies.TestClear(slot) then ClearSlotRoll(slot) end
            end
            EML.Refresh()
        else print("|cffff5555EZMasterLoot:|r " .. err) end
    end, "Award item to the configured disenchanter"},
}

local rollActions = {
    {"GIVE", "Award item", 1, 0.78, 0.43, function(session, entry)
        local rollHistory = SnapshotRoll(session)
        local slot = session.slot
        local history = {
            item = session.item, recipient = entry.name, method = session.kind, roll = entry.value,
            time = date("%m-%d %H:%M"), rollHistory = rollHistory
        }
        local ok, err = GiveItemTo(slot, entry.name, session.kind == "MS" and session.plusEnabled, session, history)
        if ok then
            if testMode then
                AddHistory(history)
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

local resetAction = {"RESET", "Reset roll", 1, 0.47, 0.40}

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
    if session.finished then return entry.finalPlus end
    return PlusCount(entry.name)
end

local function SortRolls(session)
    table.sort(session.rolls, function(a, b)
        if session.kind == "MS" and session.plusEnabled then
            local aPlus, bPlus = RollPlus(session, a), RollPlus(session, b)
            if aPlus ~= bPlus then return aPlus < bPlus end
        end
        if a.value ~= b.value then return a.value > b.value end
        return string.lower(a.name) < string.lower(b.name)
    end)
end

local function SameRollPriority(session, a, b)
    return a.value == b.value and (session.kind ~= "MS" or not session.plusEnabled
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
    elseif testMode then
        print("|cff33ff99EZMasterLoot TEST:|r " .. message .. " (no raid message sent)")
    elseif not IsInRaid or not IsInRaid() then
        print("|cffff5555EZMasterLoot:|r Join a raid to announce " .. title .. ".")
    else
        SendAnnouncement(message, "RAID")
    end
end

EML.activeRollResults = {}

function EML.CreateFade(region, fromAlpha, toAlpha, duration)
    local group = region:CreateAnimationGroup()
    local alpha = group:CreateAnimation("Alpha")
    alpha:SetFromAlpha(fromAlpha)
    alpha:SetToAlpha(toAlpha)
    alpha:SetDuration(duration)
    alpha:SetSmoothing("OUT")
    return group
end

-- Call after the frame's OnShow/OnHide scripts are set, or SetScript will drop these hooks.
function EML.AddWindowFades(frame)
    frame.fadeIn = EML.CreateFade(frame, 0, 1, 0.15)
    frame.fadeOut = EML.CreateFade(frame, 1, 0, 0.12)
    frame.fadeOut.ezMasterLootCloseFade = true
    local function cancelClose()
        frame.closing = nil
        frame.fadeOut:Stop()
    end
    frame.fadeOut:SetScript("OnFinished", function()
        cancelClose()
        frame:Hide()
    end)
    frame:HookScript("OnShow", function() frame.fadeIn:Play() end)
    frame:HookScript("OnHide", function()
        cancelClose()
        frame.fadeIn:Stop()
    end)
    -- Showing a window that is still fading out does not fire OnShow.
    hooksecurefunc(frame, "Show", cancelClose)
end

function EML.FadeOut(frame)
    if not frame.fadeOut or not frame:IsShown() then
        frame:Hide()
    elseif not frame.closing then
        if frame.awardConfirmation then frame.awardConfirmation:Hide() end
        frame.closing = true
        frame.fadeIn:Stop()
        frame.fadeOut:Play()
    end
end

function EML.AddPressFeedback(button)
    button.highlightFade = EML.CreateFade(button.highlight, 0, 1, 0.12)
    local function release() button.text:SetPoint("CENTER") end
    button:HookScript("OnMouseDown", function(self)
        if self:IsEnabled() then self.text:SetPoint("CENTER", 0, -1) end
    end)
    button:HookScript("OnMouseUp", release)
    button:HookScript("OnHide", release)
end

function EML.FadeHighlightOnHover(button)
    if button.highlightFade then
        button:HookScript("OnEnter", function() button.highlightFade:Play() end)
    end
end

-- Amber until five seconds remain, then blending to red by three.
function EML.CountdownColor(remaining)
    local urgency = math.max(0, math.min(1, (5 - remaining) / 2))
    return 0.86 + 0.09 * urgency, 0.65 - 0.37 * urgency, 0.32 - 0.08 * urgency
end

function EML.CreateResizeGrip(frame, anchor, tooltip, save, onScale, dragHeight)
    local grip = CreateFrame("Button", nil, anchor or frame)
    frame.resizeGrip = grip
    grip:SetSize(18, 18)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(tooltip)
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local resizing = false
    local function stopResize()
        if not resizing then return end
        resizing = false
        grip:SetScript("OnUpdate", nil)
        save(frame)
    end
    grip:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        local left, top = frame:GetLeft(), frame:GetTop()
        if not IsReadable(left) or not IsReadable(top)
            or type(left) ~= "number" or type(top) ~= "number" then
            print("|cffff5555EZMasterLoot:|r Cannot resize until the window position is available.")
            return
        end
        GameTooltip:Hide()
        local startX, startY = GetCursorPosition()
        local startScale = frame:GetScale()
        local parentScale = UIParent:GetEffectiveScale()
        local maxWidthScale = (UIParent:GetWidth() - left * startScale) / frame:GetWidth()
        local maxHeightScale = top * startScale / frame:GetHeight()
        local maxScale = math.min(MAX_WINDOW_SCALE, math.max(startScale, maxWidthScale),
            math.max(startScale, maxHeightScale))
        resizing = true
        grip:SetScript("OnUpdate", function()
            if not IsMouseButtonDown("LeftButton") then stopResize(); return end
            local x, y = GetCursorPosition()
            local dx = (x - startX) / (frame:GetWidth() * parentScale)
            local dy = (startY - y) / ((dragHeight or frame:GetHeight()) * parentScale)
            local change = math.abs(dx) >= math.abs(dy) and dx or dy
            local newScale = math.max(MIN_WINDOW_SCALE, math.min(maxScale, startScale + change))
            if newScale ~= frame:GetScale() then
                frame:SetScale(newScale)
                frame:ClearAllPoints()
                frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT",
                    left * startScale / newScale, top * startScale / newScale)
                if onScale then onScale(newScale) end
            end
        end)
    end)
    grip:SetScript("OnMouseUp", stopResize)
    grip:SetScript("OnHide", stopResize)
    frame:HookScript("OnHide", stopResize)
    return grip
end

function EML.UpdateActiveRollBar()
    local frame = EML.activeRollBar
    if not EZMasterLootDB.showActiveRollBar then
        if frame then frame:Hide() end
        return
    end
    if not frame then
        frame = CreateFrame("Frame", "EZMasterLootActiveRollBar", UIParent)
        EML.activeRollBar = frame
        frame:SetSize(250, 24)
        frame:SetFrameStrata("MEDIUM")
        frame:SetMovable(true)
        frame:SetClampedToScreen(true)
        local scale = EZMasterLootDB.activeRollBarScale
        if type(scale) ~= "number" or scale ~= scale then
            print("|cffff5555EZMasterLoot:|r Invalid saved Minibar scale; using the default.")
            scale = 1
        end
        scale = math.max(MIN_WINDOW_SCALE, math.min(MAX_WINDOW_SCALE, scale))
        EZMasterLootDB.activeRollBarScale = scale
        frame:SetScale(scale)
        local position = EZMasterLootDB.activeRollBarPosition
        if position ~= nil and (type(position) ~= "table" or type(position.x) ~= "number"
            or type(position.y) ~= "number" or position.x ~= position.x or position.y ~= position.y
            or math.abs(position.x) > 1000000 or math.abs(position.y) > 1000000) then
            print("|cffff5555EZMasterLoot:|r Invalid saved active-roll bar position; using the default.")
            EZMasterLootDB.activeRollBarPosition, position = nil, nil
        end
        if position then
            frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", position.x, position.y)
        else
            frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 50, -220)
        end
        local header = CreateFrame("Frame", nil, frame)
        frame.header = header
        header:SetPoint("TOPLEFT")
        header:SetPoint("TOPRIGHT")
        header:SetHeight(24)
        header:EnableMouse(true)
        header:RegisterForDrag("LeftButton")
        local background = header:CreateTexture(nil, "BACKGROUND")
        header.background = background
        background:SetAllPoints()
        background:SetColorTexture(0.055, 0.06, 0.075, 0.68)
        local accent = header:CreateTexture(nil, "ARTWORK")
        accent:SetPoint("BOTTOMLEFT")
        accent:SetPoint("BOTTOMRIGHT")
        accent:SetHeight(1)
        accent:SetColorTexture(0.72, 0.52, 0.25, 0.75)
        local title = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        frame.title = title
        title:SetPoint("LEFT", 8, 0)
        title:SetWidth(152)
        title:SetJustifyH("LEFT")
        title:SetText("EZMasterLoot")
        title:SetTextColor(1, 0.78, 0.43)
        local function addShortcut(name, offset, texture, atlas, tooltip, action)
            local button = CreateFrame("Button", nil, header)
            frame[name] = button
            button:SetSize(20, 20)
            button:SetPoint("RIGHT", header, "RIGHT", offset, 0)
            button.icon = button:CreateTexture(nil, "ARTWORK")
            button.icon:SetSize(15, 15)
            button.icon:SetPoint("CENTER")
            if atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
                button.icon:SetAtlas(atlas)
            else
                button.icon:SetTexture(texture)
            end
            button.icon:SetVertexColor(0.82, 0.84, 0.88)
            button:SetScript("OnEnter", function(self)
                self.icon:SetVertexColor(1, 0.78, 0.43)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(tooltip)
                GameTooltip:Show()
            end)
            button:SetScript("OnLeave", function(self)
                self.icon:SetVertexColor(0.82, 0.84, 0.88)
                GameTooltip:Hide()
            end)
            button:SetScript("OnClick", function()
                if not EZMasterLootDB.showActiveRollBar or not frame:IsShown() then
                    print("|cffff5555EZMasterLoot:|r The active-roll bar is not visible.")
                    return
                end
                action()
            end)
        end
        addShortcut("rulesButton", -66, "Interface\\AddOns\\EZMasterLoot\\media\\megaphone.tga", nil,
            "Announce loot rules in raid chat", function() EML.AnnounceInfo("lootRules", "loot rules") end)
        addShortcut("discordButton", -44, "Interface\\AddOns\\EZMasterLoot\\media\\discord.tga",
            "UI-ChatIcon-Discord", "Announce Discord link in raid chat",
            function() EML.AnnounceInfo("discordLink", "the Discord link") end)
        addShortcut("openButton", -22, "Interface\\Icons\\INV_Misc_Bag_08", nil,
            "Open EZMasterLoot", function() EML.ShowMainWindow() end)
        local function savePosition()
            local left, top = frame:GetLeft(), frame:GetTop()
            if not IsReadable(left) or not IsReadable(top)
                or type(left) ~= "number" or type(top) ~= "number" then
                print("|cffff5555EZMasterLoot:|r Could not save the active-roll bar position.")
                return
            end
            EZMasterLootDB.activeRollBarPosition = {x = left, y = top}
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
        end
        local dragging = false
        local function stopMoving()
            if not dragging then return end
            dragging = false
            frame:StopMovingOrSizing()
            savePosition()
        end
        header:SetScript("OnDragStart", function()
            dragging = true
            frame:StartMoving()
        end)
        header:SetScript("OnDragStop", stopMoving)
        frame:SetScript("OnHide", stopMoving)
        EML.CreateResizeGrip(frame, header, "Drag to resize the Minibar", function()
            EZMasterLootDB.activeRollBarScale = frame:GetScale()
            savePosition()
        end, nil, frame:GetWidth())

        local row = CreateFrame("Frame", nil, frame)
        frame.row = row
        row:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -1)
        row:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -1)
        row:SetHeight(40)
        local rowBackground = row:CreateTexture(nil, "BACKGROUND")
        row.background = rowBackground
        rowBackground:SetAllPoints()
        rowBackground:SetColorTexture(0.055, 0.06, 0.075, 0.60)
        row.item = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.item:SetPoint("TOPLEFT", 8, -5)
        row.item:SetWidth(190)
        row.item:SetJustifyH("LEFT")
        row.item:SetWordWrap(false)
        row.timer = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.timer:SetPoint("TOPRIGHT", -8, -5)
        row.timer:SetTextColor(1, 0.78, 0.43)
        row.leader = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.leader:SetPoint("BOTTOMLEFT", 8, 5)
        row.leader:SetWidth(234)
        row.leader:SetJustifyH("LEFT")
        row.leader:SetWordWrap(false)
        frame.resultRows = {}
        EML.AddWindowFades(frame)
        frame:Hide()
    end
    frame:Show()
    local roll = GetActiveRoll()
    local count = 0
    if roll then
        local leader, ties = rollCopies.Leader(roll)
        frame.row.item:SetText((roll.testMode and "|cff33ff99[TEST]|r " or "")
            .. (roll.kind == "MS" and "|cffffc66dMS|r" or "|cff80caffOS|r") .. "  " .. roll.item)
        frame.row.timer:SetText(math.max(0, math.ceil(roll.deadline - GetTime())) .. "s")
        frame.row.timer:SetTextColor(EML.CountdownColor(roll.finished and roll.duration
            or math.ceil(roll.deadline - GetTime())))
        if roll.trackingInterrupted then
            frame.row.leader:SetText("|cffff7777Tracking interrupted - verify rolls|r")
        elseif ties > 1 then
            frame.row.leader:SetText("|cffffc66dTied lead (" .. ties .. ")|r")
        elseif leader then
            frame.row.leader:SetText("Lead: " .. ColorPlayerName(leader.name, PlusClass(RosterClasses(), leader.name))
                .. " (" .. leader.value .. ")")
        elseif roll.awarded then
            frame.row.leader:SetText("All rollers awarded")
        else
            frame.row.leader:SetText("Waiting for rolls")
        end
        frame.row:Show()
        count = 1
    else
        frame.row:Hide()
    end
    for _, row in ipairs(frame.resultRows) do row:Hide() end
    for i, result in ipairs(EML.activeRollResults) do
        local row = frame.resultRows[i]
        if not row then
            row = CreateFrame("Frame", nil, frame)
            frame.resultRows[i] = row
            row:SetHeight(40)
            row.background = row:CreateTexture(nil, "BACKGROUND")
            row.background:SetAllPoints()
            row.background:SetColorTexture(0.055, 0.06, 0.075, 0.60)
            row.item = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.item:SetPoint("TOPLEFT", 8, -5)
            row.item:SetWidth(234)
            row.item:SetJustifyH("LEFT")
            row.item:SetWordWrap(false)
            row.winner = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.winner:SetPoint("BOTTOMLEFT", 8, 5)
            row.winner:SetWidth(234)
            row.winner:SetJustifyH("LEFT")
            row.winner:SetWordWrap(false)
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", frame.header, "BOTTOMLEFT", 0, -1 - count * 41)
        row:SetPoint("TOPRIGHT", frame.header, "BOTTOMRIGHT", 0, -1 - count * 41)
        row.item:SetText(result.item)
        row.winner:SetText(result.text)
        row:Show()
        count = count + 1
    end
    frame:SetHeight(24 + count * 41)
end

SnapshotRoll = function(session)
    if not session then return nil end
    SortRolls(session)
    local snapshot = {
        kind = session.kind, finished = session.finished == true, plusEnabled = session.plusEnabled,
        trackingInterrupted = session.trackingInterrupted == true, entries = {}
    }
    local classes = RosterClasses()
    for _, entry in ipairs(session.rolls) do
        snapshot.entries[#snapshot.entries + 1] = {
            name = entry.name, value = entry.value, plus = session.plusEnabled and RollPlus(session, entry) or nil,
            class = PlusClass(classes, entry.name)
        }
    end
    return snapshot
end

local function SendRollMessage(session, message, warning)
    if session.testMode then
        print("|cff33ff99EZMasterLoot TEST:|r " .. message)
        return true
    end
    local channel
    if IsInRaid and IsInRaid() then
        channel = warning and "RAID_WARNING" or "RAID"
        if warning and UnitIsGroupLeader and UnitIsGroupAssistant
            and not UnitIsGroupLeader("player") and not UnitIsGroupAssistant("player")
            and not (IsEveryoneAssistant and IsEveryoneAssistant()) then
            print("|cffff5555EZMasterLoot:|r Raid warning requires raid leader or assistant; announcing in raid chat.")
            channel = "RAID"
        end
    elseif IsInGroup and IsInGroup() then
        channel = "PARTY"
    else
        channel = "SAY"
    end
    return SendAnnouncement(message, channel)
end

local function SendRollCountdown(session, remaining)
    if remaining % 5 == 0 and not session.countdownFailed then
        session.countdownFailed = not SendRollMessage(session, tostring(remaining) .. "s", false)
    end
end

local function FinishRoll(session)
    if session.finished then return end
    if session.plusEnabled then
        for _, entry in ipairs(session.rolls) do entry.finalPlus = PlusCount(entry.name) end
    end
    session.finished = true
    session.finishedAt = GetTime()
    SortRolls(session)
    local prefix = session.kind .. " roll for " .. session.item .. " is over: "
    local leader = session.rolls[1]
    local message
    local result
    if not leader then
        message = prefix .. "no rolls were received."
        result = "|cffb0b0b0No rolls received|r"
    else
        local tied, colored = {}, {}
        local classes = RosterClasses()
        for _, entry in ipairs(session.rolls) do
            if not SameRollPriority(session, entry, leader) then break end
            tied[#tied + 1] = entry.name
            if #colored < 3 then
                colored[#colored + 1] = ColorPlayerName(entry.name, PlusClass(classes, entry.name))
            end
        end
        if #tied == 1 then
            message = prefix .. leader.name .. " wins with a roll of " .. leader.value .. "."
            result = "|cff80e699Winner:|r " .. colored[1] .. " (" .. leader.value .. ")"
        else
            local names = {}
            for i = 1, math.min(3, #tied) do names[#names + 1] = tied[i] end
            local others = #tied > 3 and (" and " .. (#tied - 3) .. " others") or ""
            message = prefix .. table.concat(names, ", ") .. others .. " tied with a roll of "
                .. leader.value .. "; reroll."
            result = "|cffffc66dTie:|r " .. table.concat(colored, ", ") .. others .. " (" .. leader.value .. ")"
        end
    end
    if session.trackingInterrupted then
        message = message .. " Tracking was interrupted; verify rolls manually."
        result = "|cffff7777Verify:|r " .. result
    end
    EML.activeRollResults[#EML.activeRollResults + 1] = {
        item = (session.testMode and "|cff33ff99[TEST]|r " or "")
            .. (session.kind == "MS" and "|cffffc66dMS|r" or "|cff80caffOS|r") .. "  " .. session.item,
        text = result, expires = GetTime() + 5
    }
    if not SendRollMessage(session, message, true) then
        print("|cffff5555EZMasterLoot:|r Result was not sent: " .. message)
    end
    EML.Refresh()
end

local function RunRollAction(session, entry, action)
    if rollCopies.IsPending(session) then
        print("|cffff5555EZMasterLoot:|r Wait for the pending award to be confirmed.")
        return
    end
    if action[1] == "GIVE" and not rollCopies.SlotMatches(session.slot) then
        print("|cffff5555EZMasterLoot:|r This loot slot changed; reopen the loot window and verify the item.")
        return
    end
    if IsTrackedRoll(session)
        and (action[1] ~= "GIVE" or (GetActiveRollForSlot(session.slot) == session
            and not rollCopies.WasAwarded(session, entry.name))) then
        for _, roll in ipairs(session.rolls) do
            if roll == entry then
                action[6](session, entry)
                return
            end
        end
    end
    print("|cffff5555EZMasterLoot:|r This roll entry is no longer active.")
end

local function SaveWindowPosition(frame)
    local point, _, relativePoint, x, y = frame:GetPoint()
    EZMasterLootDB.windowPoint = point
    EZMasterLootDB.windowRelativePoint = relativePoint or point
    EZMasterLootDB.windowX, EZMasterLootDB.windowY = x, y
end

local function CreateShell(frame, headerHeight)
    frame.shellBackground = frame:CreateTexture(nil, "ARTWORK")
    frame.shellBackground:SetAllPoints()
    frame.shellBackground:SetColorTexture(0.055, 0.06, 0.075, 1)
    frame.panelTone = frame:CreateTexture(nil, "ARTWORK", nil, 1)
    frame.panelTone:SetPoint("TOPLEFT", 1, -headerHeight - 2)
    frame.panelTone:SetPoint("BOTTOMRIGHT", -1, 1)
    frame.panelTone:SetColorTexture(0.13, 0.14, 0.17, 0.10)
    frame.panelTexture = frame:CreateTexture(nil, "ARTWORK", nil, 2)
    frame.panelTexture:SetPoint("TOPLEFT", 1, -headerHeight - 2)
    frame.panelTexture:SetPoint("BOTTOMRIGHT", -1, 1)
    frame.panelTexture:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Background")
    frame.panelTexture:SetVertexColor(1, 1, 1, 0.06)
    frame.header = frame:CreateTexture(nil, "ARTWORK", nil, 1)
    frame.header:SetPoint("TOPLEFT", 1, -1)
    frame.header:SetPoint("TOPRIGHT", -1, -1)
    frame.header:SetHeight(headerHeight)
    frame.header:SetColorTexture(0.09, 0.10, 0.12, 1)
    frame.accent = frame:CreateTexture(nil, "ARTWORK", nil, 2)
    frame.accent:SetPoint("TOPLEFT", 1, -headerHeight - 1)
    frame.accent:SetPoint("TOPRIGHT", -1, -headerHeight - 1)
    frame.accent:SetHeight(1)
    frame.accent:SetColorTexture(0.72, 0.52, 0.25, 1)
    frame.borders = {}
    for _, edge in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
        local border = frame:CreateTexture(nil, "OVERLAY")
        border:SetColorTexture(0.25, 0.27, 0.30, 1)
        if edge == "TOP" or edge == "BOTTOM" then
            border:SetPoint(edge .. "LEFT")
            border:SetPoint(edge .. "RIGHT")
            border:SetHeight(1)
        else
            border:SetPoint("TOP" .. edge)
            border:SetPoint("BOTTOM" .. edge)
            border:SetWidth(1)
        end
        frame.borders[#frame.borders + 1] = border
    end
end

local function ApplyShellSkin(frame)
    skinAPI.Shell(frame, {noBorder = true, noTopBar = true})
    frame.shellBackground:Hide()
    frame.header:SetAlpha(1)
    frame.accent:SetAlpha(1)
    for _, border in ipairs(frame.borders) do border:SetAlpha(1) end
end

local function CreateCloseButton(frame)
    local close = CreateFrame("Button", nil, frame)
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -8, -6)
    close.text = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    close.text:SetPoint("CENTER")
    close.text:SetText("X")
    close:SetScript("OnEnter", function() close.text:SetTextColor(1, 0.78, 0.43) end)
    close:SetScript("OnLeave", function() close.text:SetTextColor(1, 1, 1) end)
    close:SetScript("OnClick", function() EML.FadeOut(frame) end)
    if skinAPI then
        close.text:Hide()
        skinAPI.CloseButton(close)
    end
    return close
end

local function CreateHeaderButton(parent, text, width, height)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    button.ezMasterLootHeaderButton = true
    button.background = button:CreateTexture(nil, "BACKGROUND")
    button.background:SetAllPoints()
    button.background:SetColorTexture(0.10, 0.11, 0.13, 1)
    button.highlight = button:CreateTexture(nil, "HIGHLIGHT")
    button.highlight:SetAllPoints()
    button.highlight:SetColorTexture(0.72, 0.52, 0.25, 0.20)
    button.pressed = button:CreateTexture(nil, "ARTWORK")
    button.pressed:SetAllPoints()
    button.pressed:SetColorTexture(0.72, 0.52, 0.25, 0.28)
    button:SetPushedTexture(button.pressed)
    button.text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.text:SetPoint("CENTER")
    button.text:SetText(text)
    button.text:SetTextColor(0.72, 0.75, 0.80)
    button.indicator = button:CreateTexture(nil, "OVERLAY")
    button.indicator:SetPoint("BOTTOMLEFT", 0, 0)
    button.indicator:SetPoint("BOTTOMRIGHT", 0, 0)
    button.indicator:SetHeight(2)
    button.indicator:SetColorTexture(0.86, 0.65, 0.32, 1)
    button.indicator:Hide()
    EML.AddPressFeedback(button)
    EML.FadeHighlightOnHover(button)
    return button
end

local function SetHeaderTabSelected(button, selected)
    if selected then
        button.background:SetColorTexture(0.22, 0.18, 0.11, 0.95)
        button.text:SetTextColor(1, 0.78, 0.43)
        button.indicator:Show()
    else
        button.background:SetColorTexture(0.10, 0.11, 0.13, 1)
        button.text:SetTextColor(0.72, 0.75, 0.80)
        button.indicator:Hide()
    end
end

local function CancelAwardConfirmation()
    if mainFrame and mainFrame.awardConfirmation then mainFrame.awardConfirmation:Hide() end
end

local function StyleScrollBar(scroll)
    local name = scroll:GetName()
    local bar = scroll.ScrollBar or (name and _G[name .. "ScrollBar"])
    local barName = bar and bar:GetName()
    local up = bar and (bar.ScrollUpButton or (barName and _G[barName .. "ScrollUpButton"]))
    local down = bar and (bar.ScrollDownButton or (barName and _G[barName .. "ScrollDownButton"]))
    local thumb = bar and bar:GetThumbTexture()
    if not bar or not up or not down or not thumb then
        print("|cffff5555EZMasterLoot:|r Could not style the scroll bar; using the default controls.")
        return
    end
    scroll.ezMasterLootBar = bar
    for _, region in ipairs({bar:GetRegions()}) do
        if region ~= thumb then region:Hide() end
    end
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 3, -2)
    bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 3, 2)
    bar:SetWidth(12)
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("TOP")
    track:SetPoint("BOTTOM")
    track:SetWidth(2)
    track:SetColorTexture(0.14, 0.15, 0.17, 0.7)
    thumb:SetSize(4, 32)
    thumb:SetColorTexture(0.72, 0.61, 0.43, 0.8)
    for _, button in ipairs({up, down}) do
        button:EnableMouse(false)
        button:HookScript("OnShow", function(self) self:Hide() end)
        button:Hide()
    end
end

local function CreateMainWindow()
    if mainFrame then return end
    mainFrame = CreateFrame("Frame", "EZMasterLootFrame", UIParent)
    mainFrame:SetSize(430, 460)
    mainFrame:SetPoint("CENTER")
    mainFrame:SetMovable(true)
    mainFrame:EnableMouse(true)
    mainFrame:RegisterForDrag("LeftButton")
    mainFrame:SetScript("OnDragStart", mainFrame.StartMoving)
    mainFrame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SaveWindowPosition(self)
    end)
    mainFrame:SetScript("OnHide", function()
        CancelAwardConfirmation()
        historyDelete = nil
        confirmDeletePlus = nil
    end)
    local scale = EZMasterLootDB.windowScale
    if type(scale) ~= "number" or scale ~= scale then
        print("|cffff5555EZMasterLoot:|r Invalid saved window scale; using the default.")
        scale = 1
    end
    mainFrame:SetScale(math.max(MIN_WINDOW_SCALE, math.min(MAX_WINDOW_SCALE, scale)))
    CreateShell(mainFrame, 66)

    mainFrame.title = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    mainFrame.title:SetPoint("TOPLEFT", 16, -12)
    mainFrame.title:SetWidth(108)
    mainFrame.title:SetJustifyH("LEFT")
    mainFrame.title:SetText("|cffffc66dEZ|rMasterLoot")

    mainFrame.subtitle = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    mainFrame.subtitle:SetPoint("TOPLEFT", 136, -14)
    mainFrame.subtitle:SetWidth(125)
    mainFrame.subtitle:SetJustifyH("LEFT")
    mainFrame.subtitle:SetText("LOOT DISTRIBUTION")
    
    if skinAPI then
        ApplyShellSkin(mainFrame)
    end

    mainFrame.closeButton = CreateCloseButton(mainFrame)
    
    local settings = CreateHeaderButton(mainFrame, "", 24, 20)
    mainFrame.settingsButton = settings
    settings:SetPoint("TOPRIGHT", mainFrame, "TOPRIGHT", -38, -7)
    settings.background:SetColorTexture(0.09, 0.10, 0.12, 1)
    settings.highlight:SetColorTexture(0, 0, 0, 0)
    settings.pressed:SetColorTexture(0, 0, 0, 0)
    settings.icon = settings:CreateTexture(nil, "OVERLAY")
    settings.icon:SetSize(16, 16)
    settings.icon:SetPoint("CENTER", 0, 1)
    settings.icon:SetTexture("Interface\\Buttons\\UI-OptionsButton")
    settings.icon:SetDesaturated(true)
    settings.icon:SetVertexColor(1, 1, 1)
    settings:SetScript("OnEnter", function(self)
        self.icon:SetVertexColor(1, 0.78, 0.43)
    end)
    settings:SetScript("OnLeave", function(self)
        self.icon:SetVertexColor(1, 1, 1)
    end)
    settings:SetScript("OnClick", function() EML.ToggleSettings() end)
    
    local lootTab = CreateHeaderButton(mainFrame, "Loot", 70, 20)
    mainFrame.lootTab = lootTab
    lootTab:SetPoint("TOPLEFT", 12, -38)
    lootTab:SetScript("OnClick", function()
        CancelAwardConfirmation()
        activeTab = "loot"
        confirmClearPlus = false
        EML.Refresh()
    end)
    
    local historyTab = CreateHeaderButton(mainFrame, "History", 70, 20)
    mainFrame.historyTab = historyTab
    historyTab:SetPoint("LEFT", lootTab, "RIGHT", 4, 0)
    historyTab:SetScript("OnClick", function()
        CancelAwardConfirmation()
        activeTab = "history"
        confirmClearPlus = false
        EML.Refresh()
    end)

    local plusTab = CreateHeaderButton(mainFrame, "Player Standings", 130, 20)
    mainFrame.plusTab = plusTab
    plusTab:SetPoint("LEFT", historyTab, "RIGHT", 4, 0)
    plusTab:SetScript("OnClick", function()
        CancelAwardConfirmation()
        activeTab = "plus"
        confirmClearPlus = false
        EML.Refresh()
    end)
    local rulesTab = CreateHeaderButton(mainFrame, "Loot Rules", 100, 20)
    mainFrame.rulesTab = rulesTab
    rulesTab:SetPoint("LEFT", plusTab, "RIGHT", 4, 0)
    rulesTab:SetScript("OnClick", function()
        CancelAwardConfirmation()
        activeTab = "rules"
        confirmClearPlus = false
        EML.Refresh()
    end)
    SetHeaderTabSelected(lootTab, activeTab == "loot")
    SetHeaderTabSelected(historyTab, activeTab == "history")
    SetHeaderTabSelected(plusTab, activeTab == "plus")
    SetHeaderTabSelected(rulesTab, activeTab == "rules")

    local scroll = CreateFrame("ScrollFrame", "EZMasterLootScrollFrame", mainFrame, "UIPanelScrollFrameTemplate")
    mainFrame.scroll = scroll
    scroll:SetPoint("TOPLEFT", 12, -78)
    scroll:SetPoint("BOTTOMRIGHT", -30, 12)
    StyleScrollBar(scroll)
    rowsFrame = CreateFrame("Frame", nil, scroll)
    rowsFrame:SetSize(380, 1)
    scroll:SetScrollChild(rowsFrame)

    EML.CreateResizeGrip(mainFrame, nil, "Drag to resize EZMasterLoot", function(frame)
        EZMasterLootDB.windowScale = frame:GetScale()
        SaveWindowPosition(frame)
    end, function(scale)
        if settingsFrame then settingsFrame:SetScale(scale) end
    end)

    if settingsFrame then settingsFrame:SetFrameStrata("DIALOG") end
    if EZMasterLootDB.windowPoint then
        mainFrame:ClearAllPoints()
        mainFrame:SetPoint(EZMasterLootDB.windowPoint, UIParent,
            EZMasterLootDB.windowRelativePoint or EZMasterLootDB.windowPoint,
            EZMasterLootDB.windowX or 0, EZMasterLootDB.windowY or 0)
    end
    
    mainFrame:Hide()
    EML.AddWindowFades(mainFrame)
end

local function CreateActionButton(parent)
    local button = CreateFrame("Button", nil, parent)
    button.border = button:CreateTexture(nil, "BACKGROUND")
    button.border:SetAllPoints()
    button.border:SetColorTexture(0.25, 0.27, 0.30, 1)
    button.background = button:CreateTexture(nil, "BACKGROUND", nil, 1)
    button.background:SetPoint("TOPLEFT", 1, -1)
    button.background:SetPoint("BOTTOMRIGHT", -1, 1)
    button.sheen = button:CreateTexture(nil, "BORDER")
    button.sheen:SetPoint("TOPLEFT", 1, -1)
    button.sheen:SetPoint("BOTTOMRIGHT", button, "RIGHT", -1, 0)
    button.sheen:SetColorTexture(1, 1, 1, 0.025)
    button.topEdge = button:CreateTexture(nil, "BORDER")
    button.topEdge:SetPoint("TOPLEFT", 1, -1)
    button.topEdge:SetPoint("TOPRIGHT", -1, -1)
    button.topEdge:SetHeight(1)
    button.topEdge:SetColorTexture(1, 1, 1, 0.09)
    button.highlight = button:CreateTexture(nil, "HIGHLIGHT")
    button.highlight:SetAllPoints()
    button.highlight:SetColorTexture(0.72, 0.52, 0.25, 0.20)
    button.pressed = button:CreateTexture(nil, "ARTWORK")
    button.pressed:SetAllPoints()
    button.pressed:SetColorTexture(0, 0, 0, 0.28)
    button:SetPushedTexture(button.pressed)
    button.text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.text:SetPoint("CENTER")
    EML.AddPressFeedback(button)
    return button
end

local function SetActionButtonHandlers(button, tooltip, onClick)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(tooltip)
        GameTooltip:Show()
    end)
    EML.FadeHighlightOnHover(button)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnClick", function()
        GameTooltip:Hide()
        onClick()
    end)
end

local function ConfigureActionButton(button, action, width, height, tooltip, onClick)
    button:SetSize(width, height)
    button.background:SetColorTexture(0.095 + action[3] * 0.08,
        0.10 + action[4] * 0.08, 0.12 + action[5] * 0.08, 1)
    button.text:SetText(action[1])
    button.text:SetTextColor(action[3], action[4], action[5])
    SetActionButtonHandlers(button, tooltip, onClick)
end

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

function EML.OpenMasterLooterMenu(button)
    if not settingsFrame or not settingsFrame:IsShown() then
        print("|cffff5555EZMasterLoot:|r Open Settings to change the master looter.")
        return
    end
    if testMode then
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
    if not MenuUtil or type(MenuUtil.CreateContextMenu) ~= "function" then
        print("|cffff5555EZMasterLoot:|r The group selection menu is unavailable.")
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
    MenuUtil.CreateContextMenu(button, function(_, root)
        root:SetScrollMode(240)
        for _, member in ipairs(members) do
            local selected = member
            root:CreateButton(ColorPlayerName(selected.name, PlusClass(classes, selected.name)), function()
                if not settingsFrame:IsShown() or testMode or not IsInGroup or not IsInGroup()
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
                    settingsFrame.updateMasterLooter()
                end
            end)
        end
    end)
end

local function RequestAward(slot, target, action)
    if not EZMasterLootDB.confirmAwards then
        action()
        return
    end
    local corpse, item, simulated, revision = currentCorpseID, ItemName(slot), testMode, lootRevision
    if not mainFrame.awardConfirmation then
        local dialog = CreateFrame("Frame", nil, mainFrame)
        mainFrame.awardConfirmation = dialog
        dialog:SetSize(340, 94)
        dialog:SetPoint("CENTER")
        dialog:SetFrameStrata("DIALOG")
        dialog:EnableMouse(true)
        CreateShell(dialog, 34)
        dialog.title = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        dialog.title:SetPoint("TOPLEFT", 12, -10)
        dialog.title:SetText("CONFIRM AWARD")
        dialog.itemCard = CreateFrame("Frame", nil, dialog)
        dialog.itemCard:SetPoint("TOPLEFT", 8, -40)
        dialog.itemCard:SetSize(324, 46)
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
        dialog.itemCard.background:SetColorTexture(0.22, 0.18, 0.11, 0.95)
        dialog.itemCard.qualityEdge = dialog.itemCard:CreateTexture(nil, "ARTWORK")
        dialog.itemCard.qualityEdge:SetPoint("TOPLEFT")
        dialog.itemCard.qualityEdge:SetPoint("BOTTOMLEFT")
        dialog.itemCard.qualityEdge:SetWidth(3)
        dialog.itemCard.iconBorder = dialog.itemCard:CreateTexture(nil, "BORDER")
        dialog.itemCard.icon = dialog.itemCard:CreateTexture(nil, "ARTWORK")
        dialog.itemCard.icon:SetSize(38, 38)
        dialog.itemCard.icon:SetPoint("LEFT", 6, 0)
        dialog.itemCard.iconBorder:SetPoint("TOPLEFT", dialog.itemCard.icon, "TOPLEFT", -1, 1)
        dialog.itemCard.iconBorder:SetPoint("BOTTOMRIGHT", dialog.itemCard.icon, "BOTTOMRIGHT", 1, -1)
        dialog.details = dialog.itemCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        dialog.details:SetPoint("TOPLEFT", 52, -7)
        dialog.details:SetWidth(200)
        dialog.details:SetJustifyH("LEFT")
        dialog.details:SetWordWrap(false)
        dialog.recipient = dialog.itemCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        dialog.recipient:SetPoint("TOPLEFT", 52, -25)
        dialog.recipient:SetWidth(200)
        dialog.recipient:SetJustifyH("LEFT")
        dialog.recipient:SetWordWrap(false)
        local function ReadyCheckButton(texture)
            local button = CreateFrame("Button", nil, dialog.itemCard)
            button:SetSize(28, 28)
            button.icon = button:CreateTexture(nil, "ARTWORK")
            button.icon:SetAllPoints()
            button.icon:SetTexture(texture)
            local highlight = button:CreateTexture(nil, "HIGHLIGHT")
            highlight:SetAllPoints()
            highlight:SetColorTexture(1, 1, 1, 0.15)
            return button
        end
        dialog.confirm = ReadyCheckButton("Interface\\RaidFrame\\ReadyCheck-Ready")
        dialog.cancel = ReadyCheckButton("Interface\\RaidFrame\\ReadyCheck-NotReady")
        dialog.cancel:SetPoint("RIGHT", -6, 0)
        dialog.confirm:SetPoint("RIGHT", dialog.cancel, "LEFT", -4, 0)
        EML.AddWindowFades(dialog)
        dialog:Hide()
    end
    local dialog = mainFrame.awardConfirmation
    local parent = mainFrame:IsShown() and mainFrame or UIParent
    dialog:SetParent(parent)
    dialog:ClearAllPoints()
    dialog:SetPoint("CENTER", parent, "CENTER")
    local slotData
    for _, data in ipairs(lootSlots) do
        if data.slot == slot then slotData = data; break end
    end
    dialog.itemCard.icon:SetTexture(slotData and slotData.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    local red, green, blue = ItemAccent(item, slotData and slotData.quality)
    dialog.itemCard.qualityEdge:SetColorTexture(red, green, blue, 0.85)
    dialog.itemCard.iconBorder:SetColorTexture(red, green, blue, 0.8)
    dialog.details:SetText(item)
    dialog.recipientName = target
    dialog.recipient:SetText("To: " .. ColorPlayerName(target, PlusClass(RosterClasses(), target)))
    SetActionButtonHandlers(dialog.confirm, "Confirm this award", function()
            dialog:Hide()
            local found = false
            for _, data in ipairs(lootSlots) do
                if data.slot == slot then found = true; break end
            end
            if not found or corpse ~= currentCorpseID or simulated ~= testMode
                or revision ~= lootRevision or ItemName(slot) ~= item then
                print("|cffff5555EZMasterLoot:|r This item is no longer available for that award.")
                return
            end
            action()
        end)
    SetActionButtonHandlers(dialog.cancel, "Cancel this award", function() dialog:Hide() end)
    dialog:Show()
end

local function RunItemAction(slot, actionIndex, validate)
    if not rollCopies.SlotMatches(slot) then
        print("|cffff5555EZMasterLoot:|r This loot slot changed; reopen the loot window and verify the item.")
        return
    end
    local action = itemActions[actionIndex]
    local setting = actionIndex == 3 and "bankCharacter" or (actionIndex == 4 and "disenchanterCharacter")
    if not setting then
        action[6](slot)
        return
    end
    local target = EZMasterLootDB[setting]
    if target == "" then
        print("|cffff5555EZMasterLoot:|r Set a " ..
            (actionIndex == 3 and "bank character" or "disenchanter") .. " in Settings first.")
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
    if testMode or not currentCorpseID or not frame or owner ~= frame.selectedLootFrame
        or not IsMasterLooter() then return nil end
    local slot, link = frame.selectedSlot, frame.selectedItemLink
    if not IsReadable(slot) or type(slot) ~= "number" or slot < 1 or slot ~= math.floor(slot)
        or not IsReadable(link) or type(link) ~= "string" or link == "" then return nil end
    for _, data in ipairs(lootSlots) do
        if data.slot == slot and data.link == link then
            return {slot = slot, link = link, source = data.source, corpse = currentCorpseID,
                revision = lootRevision, nativeRevision = nativeLootRevision}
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
            activeTab = "loot"
            if actionIndex <= 2 and EZMasterLootDB.showOnMenuRoll then mainFrame:Show() end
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
    if mainFrame and mainFrame:IsShown() then EML.Refresh() end
end

local function FinishNativeAward(context)
    local attempt = context.attempt
    if not attempt or not context.cleared or not attempt.name then return end
    local roll, method
    if context.rollHistory then
        for _, entry in ipairs(context.rollHistory.entries) do
            if SameName(entry.name, attempt.name) then
                roll, method = entry.value, context.rollHistory.kind
                break
            end
        end
    end
    nativeAward.context = nil
    if context.roll and rollCopies.WasAwarded(context.roll, attempt.name) then
        print("|cffffcc66EZMasterLoot:|r This player already received a copy from this roll; verify the assignment.")
    end
    rollCopies.Mark(context.roll, attempt.name)
    if method == "MS" and context.rollHistory.plusEnabled then RecordMSAward(attempt.name) end
    AddHistory({
        item = context.selection.link, recipient = attempt.name, method = method or "Assigned", roll = roll,
        time = date("%m-%d %H:%M"), rollHistory = context.rollHistory,
    })
    if mainFrame and mainFrame:IsShown() then EML.Refresh() end
end

local function NativeAwardEvent(event, slot)
    if event == "OPEN_MASTER_LOOT_LIST" then
        AbandonNativeAward()
        local frame = _G.LootFrame
        local selection = frame and NativeLootSelection(frame.selectedLootFrame)
        if not selection or not NativeLootSelectionValid(frame.selectedLootFrame, selection) then
            if not testMode and currentCorpseID then
                print("|cffff5555EZMasterLoot:|r Could not track this native loot selection.")
            end
            return
        end
        local roll = rollCopies.Resolve(selection.slot)
        local pending = pendingAwards[selection.slot] or rollCopies.pending[selection.slot]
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
            rollHistory = SnapshotRoll(roll),
        }
    elseif event == "LOOT_SLOT_CLEARED" then
        local context = nativeAward.context
        if context and IsReadable(slot) and slot == context.selection.slot
            and currentCorpseID == context.selection.corpse then
            if not context.attempt then
                context.roll = rollCopies.Resolve(slot)
                context.rollHistory = SnapshotRoll(context.roll)
            end
            context.cleared, context.clearedAt = true, GetTime()
            FinishNativeAward(context)
        end
    elseif event == "LOOT_CLOSED" then
        if nativeAward.context then nativeAward.context.closedAt = GetTime() end
    elseif event == "LOOT_OPENED" or event == "LOOT_READY" then
        local context = nativeAward.context
        if context and context.selection.corpse ~= currentCorpseID then AbandonNativeAward() end
    end
end

local function NativeAwardSelected(candidate, name)
    local context, frame = nativeAward.context, _G.MasterLooterFrame
    if not context or testMode or not frame or not IsReadable(candidate) or type(candidate) ~= "number"
        or not IsReadable(name) or type(name) ~= "string" or name == ""
        or not IsReadable(frame.slot) or frame.slot ~= context.selection.slot
        or not IsReadable(frame.candidateId) or frame.candidateId ~= candidate then return end
    if context.cleared then
        if GetTime() - context.clearedAt > 1 then return end
    elseif not NativeLootSelectionValid(context.owner, context.selection) then
        return
    else
        context.roll = rollCopies.Resolve(context.selection.slot)
        context.rollHistory = SnapshotRoll(context.roll)
    end
    context.selected = {id = candidate, name = name}
    if context.attempt and context.attempt.id == candidate then
        context.attempt.name = name
        FinishNativeAward(context)
    end
end

local function NativeAwardGiven()
    local context, frame = nativeAward.context, _G.MasterLooterFrame
    if not context or testMode or not frame or not IsReadable(frame.slot)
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
        context.rollHistory = SnapshotRoll(context.roll)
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

local function CreateSettings()
    if settingsFrame then return end
    settingsFrame = CreateFrame("Frame", "EZMasterLootSettings", UIParent)
    settingsFrame:SetSize(400, 591)
    settingsFrame:SetPoint("CENTER")
    settingsFrame:SetFrameStrata("DIALOG")
    settingsFrame:EnableMouse(true)
    CreateShell(settingsFrame, 50)
    if skinAPI then ApplyShellSkin(settingsFrame) end
    settingsFrame.closeButton = CreateCloseButton(settingsFrame)

    settingsFrame.title = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    settingsFrame.title:SetPoint("TOPLEFT", 16, -10)
    settingsFrame.title:SetText("|cffffc66dEZ|rMasterLoot  SETTINGS")
    settingsFrame.subtitle = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    settingsFrame.subtitle:SetPoint("TOPLEFT", 16, -29)
    settingsFrame.subtitle:SetText("CUSTOMIZE YOUR LOOT WORKFLOW")

    local function settingsSection(label, y)
        local title = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        title:SetPoint("TOPLEFT", 18, y)
        title:SetText(label)
        local divider = settingsFrame:CreateTexture(nil, "ARTWORK")
        divider:SetPoint("TOPLEFT", 18, y - 14)
        divider:SetPoint("TOPRIGHT", -18, y - 14)
        divider:SetHeight(1)
        divider:SetColorTexture(0.25, 0.27, 0.30, 0.7)
    end
    settingsSection("LOOT DISTRIBUTION", -64)
    settingsSection("ROLLS & STANDINGS", -174)
    settingsSection("WOW LOOT SETTINGS", -258)
    settingsSection("DISPLAY & HISTORY", -362)

    local function settingsLabel(label, y)
        local title = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        title:SetPoint("TOPLEFT", 18, y - 6)
        title:SetText(label)
        return title
    end

    local function settingsField(label, key, y, width)
        settingsLabel(label, y)
        local input = CreateFrame("EditBox", nil, settingsFrame)
        width = width or 194
        input:SetSize(width, 24)
        input:SetPoint("TOPLEFT", 382 - width, y)
        input:SetFontObject("GameFontHighlight")
        input:SetTextInsets(8, 8, 0, 0)
        input:SetAutoFocus(false)
        input:EnableMouse(true)
        input.border = input:CreateTexture(nil, "BACKGROUND")
        input.border:SetAllPoints()
        input.border:SetColorTexture(0.25, 0.27, 0.30, 1)
        local background = input:CreateTexture(nil, "BACKGROUND", nil, 1)
        background:SetPoint("TOPLEFT", 1, -1)
        background:SetPoint("BOTTOMRIGHT", -1, 1)
        background:SetColorTexture(0.10, 0.11, 0.13, 1)
        input:SetScript("OnEditFocusGained", function(self)
            self.border:SetColorTexture(0.72, 0.52, 0.25, 1)
        end)
        input:SetScript("OnEditFocusLost", function(self)
            self.border:SetColorTexture(0.25, 0.27, 0.30, 1)
            EZMasterLootDB[key] = self:GetText()
            if mainFrame then EML.Refresh() end
        end)
        input:SetScript("OnEnterPressed", function(self)
            EZMasterLootDB[key] = self:GetText()
            self:ClearFocus()
            if mainFrame then EML.Refresh() end
        end)
        return input
    end
    local bank = settingsField("Bank character", "bankCharacter", -84)
    local de = settingsField("Disenchanter", "disenchanterCharacter", -112)
    local function updateCharacterColors()
        local classes = RosterClasses()
        SetClassTextColor(bank, PlusClass(classes, bank:GetText()), 1, 1, 1)
        SetClassTextColor(de, PlusClass(classes, de:GetText()), 1, 1, 1)
    end
    bank:SetScript("OnTextChanged", updateCharacterColors)
    de:SetScript("OnTextChanged", updateCharacterColors)
    settingsFrame.updateCharacterColors = updateCharacterColors
    local duration = settingsField("Roll timer (seconds)", "rollSeconds", -194, 82)
    duration:SetScript("OnEditFocusLost", function(self)
        self.border:SetColorTexture(0.25, 0.27, 0.30, 1)
    end)
    local function saveDuration()
        local text = duration:GetText()
        local value = text:match("^%s*%d+%s*$") and tonumber(text)
        if not ValidRollSeconds(value) then
            print("|cffff5555EZMasterLoot:|r Roll timer must be a whole number between 1 and 2147483647 seconds.")
            return false
        end
        EZMasterLootDB.rollSeconds = value
        duration:SetText(tostring(value))
        return true
    end
    duration:SetScript("OnEnterPressed", function(self)
        if saveDuration() then self:ClearFocus() end
    end)

    settingsLabel("Master looter", -278)
    local masterButton = CreateActionButton(settingsFrame)
    settingsFrame.masterLooterButton = masterButton
    masterButton:SetPoint("TOPLEFT", 188, -278)
    masterButton.text:SetWidth(182)
    masterButton.text:SetWordWrap(false)
    settingsFrame.updateMasterLooter = function()
        ConfigureActionButton(masterButton, {EML.CurrentMasterLooter(), nil, 1, 0.78, 0.43}, 194, 24,
            "Choose a group member and switch to master loot", function() EML.OpenMasterLooterMenu(masterButton) end)
    end
    settingsFrame.updateMasterLooter()

    local thresholdLabel = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    thresholdLabel:SetPoint("TOPLEFT", 18, -310)
    thresholdLabel:SetText("Loot threshold")

    local thresholds = {
        {name = "Poor", value = 0, r = 0.62, g = 0.62, b = 0.62},
        {name = "Common", value = 1, r = 1, g = 1, b = 1},
        {name = "Uncommon", value = 2, r = 0.12, g = 1, b = 0},
        {name = "Rare", value = 3, r = 0.25, g = 0.58, b = 1},
        {name = "Epic", value = 4, r = 0.76, g = 0.40, b = 0.96},
    }

    settingsFrame.thresholdButtons = {}
    for i, threshold in ipairs(thresholds) do
        local selected = threshold
        local btn = CreateActionButton(settingsFrame)
        ConfigureActionButton(btn, {selected.name, nil, selected.r, selected.g, selected.b}, 69, 24,
            "Set the minimum master loot quality to " .. selected.name .. " for the group", function()
            if SetLootThreshold then
                local ok, err = pcall(SetLootThreshold, selected.value)
                if ok then
                    print("|cff33ff99EZMasterLoot:|r Loot threshold set to " .. selected.name)
                else
                    print("|cffff5555EZMasterLoot:|r Could not set threshold: " .. tostring(err))
                end
            else
                print("|cffff5555EZMasterLoot:|r SetLootThreshold API not available")
            end
        end)
        btn:SetPoint("TOPLEFT", 18 + (i - 1) * 73, -328)
        settingsFrame.thresholdButtons[i] = btn
    end

    local confirmButton = CreateActionButton(settingsFrame)
    settingsFrame.confirmAwardsButton = confirmButton
    confirmButton:SetPoint("TOPLEFT", 330, -140)
    local function updateConfirmButton()
        ConfigureActionButton(confirmButton,
            {EZMasterLootDB.confirmAwards and "ON" or "OFF", nil, 1, 0.78, 0.43}, 52, 22,
            "Toggle confirmation before GIVE, BANK, or DE", function()
                EZMasterLootDB.confirmAwards = not EZMasterLootDB.confirmAwards
                updateConfirmButton()
            end)
    end
    settingsFrame.updateConfirmButton = updateConfirmButton
    settingsLabel("Confirm awards (GIVE, BANK, DE)", -140)
    updateConfirmButton()

    local showOnLootButton = CreateActionButton(settingsFrame)
    settingsFrame.showOnLootButton = showOnLootButton
    showOnLootButton:SetPoint("TOPLEFT", 330, -382)
    local function updateShowOnLootButton()
        ConfigureActionButton(showOnLootButton,
            {EZMasterLootDB.showOnLoot and "ON" or "OFF", nil, 1, 0.78, 0.43}, 52, 22,
            "Automatically show the addon window when master loot opens", function()
                EZMasterLootDB.showOnLoot = not EZMasterLootDB.showOnLoot
                updateShowOnLootButton()
            end)
    end
    settingsFrame.updateShowOnLootButton = updateShowOnLootButton
    settingsLabel("Automatically open when looting", -382)
    updateShowOnLootButton()

    local showOnMenuRollButton = CreateActionButton(settingsFrame)
    settingsFrame.showOnMenuRollButton = showOnMenuRollButton
    showOnMenuRollButton:SetPoint("TOPLEFT", 330, -410)
    local function updateShowOnMenuRollButton()
        ConfigureActionButton(showOnMenuRollButton,
            {EZMasterLootDB.showOnMenuRoll and "ON" or "OFF", nil, 1, 0.78, 0.43}, 52, 22,
            "Show the addon window when starting MS or OS from the default loot menu", function()
                EZMasterLootDB.showOnMenuRoll = not EZMasterLootDB.showOnMenuRoll
                updateShowOnMenuRollButton()
            end)
    end
    settingsFrame.updateShowOnMenuRollButton = updateShowOnMenuRollButton
    settingsLabel("Automatically open when rolling", -410)
    updateShowOnMenuRollButton()

    local keepOpenButton = CreateActionButton(settingsFrame)
    settingsFrame.keepOpenButton = keepOpenButton
    keepOpenButton:SetPoint("TOPLEFT", 330, -438)
    local function updateKeepOpenButton()
        ConfigureActionButton(keepOpenButton,
            {EZMasterLootDB.keepOpenAfterLoot and "OFF" or "ON", nil, 1, 0.78, 0.43}, 52, 22,
            "Close the addon window when looting ends", function()
                EZMasterLootDB.keepOpenAfterLoot = not EZMasterLootDB.keepOpenAfterLoot
                updateKeepOpenButton()
            end)
    end
    settingsFrame.updateKeepOpenButton = updateKeepOpenButton
    settingsLabel("Automatically Close", -438)
    updateKeepOpenButton()

    local activeRollBarButton = CreateActionButton(settingsFrame)
    settingsFrame.activeRollBarButton = activeRollBarButton
    activeRollBarButton:SetPoint("TOPLEFT", 330, -466)
    local function updateActiveRollBarButton()
        ConfigureActionButton(activeRollBarButton,
            {EZMasterLootDB.showActiveRollBar and "ON" or "OFF", nil, 1, 0.78, 0.43}, 52, 22,
            "Show the movable active-roll bar", function()
                EZMasterLootDB.showActiveRollBar = not EZMasterLootDB.showActiveRollBar
                updateActiveRollBarButton()
                EML.UpdateActiveRollBar()
            end)
    end
    settingsFrame.updateActiveRollBarButton = updateActiveRollBarButton
    settingsLabel("Minibar", -466)
    updateActiveRollBarButton()

    local plusButton = CreateActionButton(settingsFrame)
    settingsFrame.plusEnabledButton = plusButton
    plusButton:SetPoint("TOPLEFT", 330, -222)
    local function updatePlusButton()
        ConfigureActionButton(plusButton,
            {EZMasterLootDB.plusEnabled and "ON" or "OFF", nil, 1, 0.78, 0.43}, 52, 22,
            "Toggle MS>OS+1 tracking and priority", function()
                if #trackedRolls > 0 or next(pendingAwards)
                    or (mainFrame and mainFrame.awardConfirmation and mainFrame.awardConfirmation:IsShown()) then
                    print("|cffff5555EZMasterLoot:|r Award or reset active rolls and resolve pending awards before changing MS>OS+1.")
                    return
                end
                EZMasterLootDB.plusEnabled = not EZMasterLootDB.plusEnabled
                confirmClearPlus = false
                updatePlusButton()
                if mainFrame then EML.Refresh() end
            end)
    end
    settingsFrame.updatePlusButton = updatePlusButton
    settingsLabel("Enable MS>OS+1", -222)
    updatePlusButton()

    local recentLimit = settingsField("Recent loot listings", "recentLootLimit", -494, 82)
    recentLimit:SetScript("OnEditFocusLost", function(self)
        self.border:SetColorTexture(0.25, 0.27, 0.30, 1)
    end)
    local function readRecentLimit()
        local text = recentLimit:GetText()
        local value = text:match("^%s*%d+%s*$") and tonumber(text)
        if not ValidRecentLootLimit(value) then
            print("|cffff5555EZMasterLoot:|r Recent loot listings must be a whole number between 1 and 200.")
            return nil
        end
        return value
    end
    recentLimit:SetScript("OnEnterPressed", function(self)
        local value = readRecentLimit()
        if not value then return end
        EZMasterLootDB.recentLootLimit = value
        self:SetText(tostring(value))
        self:ClearFocus()
        if mainFrame then EML.Refresh() end
    end)

    local instantHelp = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    instantHelp:SetPoint("TOPLEFT", 18, -536)
    instantHelp:SetText("Toggles and group loot settings apply immediately.")
    local saveHelp = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    saveHelp:SetPoint("TOPLEFT", 18, -551)
    saveHelp:SetText("Names: focus loss. Numbers: Enter or Save.")

    local save = CreateActionButton(settingsFrame)
    settingsFrame.saveButton = save
    ConfigureActionButton(save, {"SAVE", nil, 1, 0.78, 0.43}, 90, 24, "Save settings", function()
        local recentValue = readRecentLimit()
        if not recentValue then return end
        if not saveDuration() then return end
        EZMasterLootDB.recentLootLimit = recentValue
        recentLimit:SetText(tostring(recentValue))
        EZMasterLootDB.bankCharacter = bank:GetText()
        EZMasterLootDB.disenchanterCharacter = de:GetText()
        settingsFrame:Hide()
        if mainFrame then EML.Refresh() end
        print("|cff33ff99EZMasterLoot:|r Settings saved.")
    end)
    save:SetPoint("BOTTOMRIGHT", -18, 16)
    settingsFrame.bankEdit = bank
    settingsFrame.deEdit = de
    settingsFrame.durationEdit = duration
    settingsFrame.recentLimitEdit = recentLimit
    settingsFrame:Hide()
    EML.AddWindowFades(settingsFrame)
end

function EML.ToggleSettings()
    CreateSettings()
    if mainFrame then settingsFrame:SetScale(mainFrame:GetScale()) end
    settingsFrame.bankEdit:SetText(EZMasterLootDB.bankCharacter or "")
    settingsFrame.deEdit:SetText(EZMasterLootDB.disenchanterCharacter or "")
    settingsFrame.durationEdit:SetText(tostring(EZMasterLootDB.rollSeconds))
    settingsFrame.recentLimitEdit:SetText(tostring(EZMasterLootDB.recentLootLimit))
    settingsFrame.updateConfirmButton()
    settingsFrame.updateShowOnLootButton()
    settingsFrame.updateShowOnMenuRollButton()
    settingsFrame.updateKeepOpenButton()
    settingsFrame.updateActiveRollBarButton()
    settingsFrame.updatePlusButton()
    settingsFrame.updateMasterLooter()
    if settingsFrame:IsShown() and not settingsFrame.closing then
        EML.FadeOut(settingsFrame)
    else
        settingsFrame:Show()
    end
end

local function ClearRows()
    if not rowsFrame then return end
    if mainFrame.historyRollTooltip then
        mainFrame.historyRollTooltip:Hide()
        mainFrame.historyRollTooltip.owner = nil
    end
    if rowsFrame.children then
        for _, child in ipairs(rowsFrame.children) do
            if (activeTab ~= "history" or child ~= mainFrame.historySearch)
                and (activeTab ~= "rules"
                    or (child ~= mainFrame.lootRulesEdit and child ~= mainFrame.discordLinkEdit)) then
                child:Hide()
            end
            child:ClearAllPoints()
        end
    end
    rowsFrame.children = {}
    rowsFrame.used = {}
end

local function AcquireRow(kind, create)
    rowsFrame.pool = rowsFrame.pool or {}
    local pool = rowsFrame.pool[kind]
    if not pool then
        pool = {}
        rowsFrame.pool[kind] = pool
    end
    local index = (rowsFrame.used[kind] or 0) + 1
    rowsFrame.used[kind] = index
    local child = pool[index]
    if not child then
        child = create()
        pool[index] = child
    end
    rowsFrame.children[#rowsFrame.children + 1] = child
    child:Show()
    return child
end

local function AddRowButton(text, width, height)
    local button = AcquireRow("button", function()
        local b = CreateButton(rowsFrame, "", width, height)
        if skinAPI then skinAPI.Button(b) end
        return b
    end)
    button:SetSize(width, height)
    button:SetText(text)
    button:SetFrameLevel(rowsFrame:GetFrameLevel() + 2)
    return button
end

local function AddActionButton(kind, action, width, height, tooltip, onClick)
    local button = AcquireRow(kind, function() return CreateActionButton(rowsFrame) end)
    button:SetFrameLevel(rowsFrame:GetFrameLevel() + 2)
    ConfigureActionButton(button, action, width, height, tooltip, onClick)
    return button
end

local function AddLabel(parent, text, y, font)
    local fs = AcquireRow("label", function()
        return parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    end)
    fs:SetFontObject(font or "GameFontNormal")
    fs:SetWidth(0)
    fs:SetPoint("TOPLEFT", 4, y)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    return fs
end

local function AddHint(text, y)
    return AddLabel(rowsFrame, "|cff9ba1ad" .. text .. "|r", y, "GameFontHighlightSmall")
end

local function CreateSelectionIndicator(row)
    local selection = row:CreateTexture(nil, "ARTWORK")
    selection:SetPoint("TOPLEFT")
    selection:SetPoint("TOPRIGHT")
    selection:SetHeight(2)
    selection:SetColorTexture(0.86, 0.65, 0.32, 1)
    return selection
end

local function SetRowSelected(row, selected)
    row.background:SetColorTexture(selected and 0.22 or 0.10, selected and 0.18 or 0.11,
        selected and 0.11 or 0.13, selected and 0.95 or 0.85)
    if selected then row.selection:Show() else row.selection:Hide() end
end

local function CreateListRow(kind, parent)
    local row = CreateFrame("Button", nil, parent or rowsFrame)
    row.background = row:CreateTexture(nil, "BACKGROUND")
    row.background:SetAllPoints()
    row.background:SetColorTexture(0.10, 0.11, 0.13, 0.85)
    row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
    row.highlight:SetAllPoints()
    row.highlight:SetColorTexture(0.35, 0.42, 0.50, 0.30)
    row.topEdge = row:CreateTexture(nil, "BORDER")
    row.topEdge:SetPoint("TOPLEFT")
    row.topEdge:SetPoint("TOPRIGHT")
    row.topEdge:SetHeight(1)
    row.topEdge:SetColorTexture(1, 1, 1, 0.09)
    row.text = row:CreateFontString(nil, "OVERLAY", kind == "loot" and "GameFontHighlight" or "GameFontNormal")
    row.text:SetJustifyH("LEFT")
    if kind == "loot" then
        row.selection = CreateSelectionIndicator(row)
        row.qualityEdge = row:CreateTexture(nil, "ARTWORK")
        row.qualityEdge:SetPoint("TOPLEFT", 0, -2)
        row.qualityEdge:SetPoint("BOTTOMLEFT")
        row.qualityEdge:SetWidth(3)
        row.iconBorder = row:CreateTexture(nil, "BORDER")
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(38, 38)
        row.icon:SetPoint("LEFT", 6, 0)
        row.iconBorder:SetPoint("TOPLEFT", row.icon, "TOPLEFT", -1, 1)
        row.iconBorder:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 1, -1)
        row.text:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
        row.text:SetWidth(230)
        row.trackingLabel = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.trackingLabel:SetPoint("RIGHT", -8, 0)
        row.trackingLabel:SetWidth(70)
        row.trackingLabel:SetJustifyH("RIGHT")
        row.trackingLabel:SetTextColor(1, 0.78, 0.43)
        row:RegisterForClicks("LeftButtonUp")
    else
        row.text:SetPoint("LEFT", 47, 0)
        row.text:SetWidth(125)
        row.text:SetWordWrap(false)
        row.winnerGlow = row:CreateTexture(nil, "ARTWORK")
        row.winnerGlow:SetAllPoints()
        row.winnerGlow:SetColorTexture(1, 0.78, 0.30, 0.25)
        row.winnerGlow:Hide()
        row.winnerGlow.animation = row.winnerGlow:CreateAnimationGroup()
        local fadeIn = row.winnerGlow.animation:CreateAnimation("Alpha")
        fadeIn:SetFromAlpha(0)
        fadeIn:SetToAlpha(1)
        fadeIn:SetDuration(0.2)
        fadeIn:SetOrder(1)
        local fadeOut = row.winnerGlow.animation:CreateAnimation("Alpha")
        fadeOut:SetFromAlpha(1)
        fadeOut:SetToAlpha(0)
        fadeOut:SetDuration(1.0)
        fadeOut:SetOrder(2)
        row.winnerGlow.animation:SetScript("OnFinished", function() row.winnerGlow:Hide() end)
        row.plus = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.plus:SetPoint("LEFT", 177, 0)
        row.plus:SetWidth(47)
        row.plus:SetJustifyH("RIGHT")
        row.plus:SetTextColor(1, 0.78, 0.43)
        row.score = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.score:SetPoint("LEFT", 228, 0)
        row.score:SetWidth(36)
        row.score:SetJustifyH("RIGHT")
        row:EnableMouse(false)
    end
    return row
end

local function ShowHistoryItemTooltip(frame, item, summary)
    GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
    if item:match("|Hitem:%d+") and GameTooltip.SetHyperlink then
        GameTooltip:SetHyperlink(item)
    else
        GameTooltip:SetText(item)
    end
    if summary then GameTooltip:AddLine(summary, 0.65, 0.68, 0.72, true) end
    GameTooltip:Show()
end

local function CreateDeleteButton(parent)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(20, 20)
    button:SetPoint("RIGHT", parent, "RIGHT", -3, 0)
    button:SetFrameLevel(parent:GetFrameLevel() + 2)
    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 0.3, 0.25, 0.15)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(14, 14)
    button.icon:SetPoint("CENTER")
    button.icon:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\media\\trash.tga")
    button.icon:SetVertexColor(0.65, 0.68, 0.72)
    button:SetScript("OnEnter", function(self)
        self.icon:SetVertexColor(1, 0.47, 0.40)
        if mainFrame.historyRollTooltip then
            mainFrame.historyRollTooltip:Hide()
            mainFrame.historyRollTooltip.owner = nil
        end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.tooltip)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function(self)
        self.icon:SetVertexColor(0.65, 0.68, 0.72)
        GameTooltip:Hide()
    end)
    return button
end

local function CreateHistoryPlayerRow()
    local row = CreateFrame("Button", nil, rowsFrame)
    row.historyPlayer = true
    row.background = row:CreateTexture(nil, "BACKGROUND")
    row.background:SetAllPoints()
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(0.35, 0.42, 0.50, 0.30)
    row.selection = CreateSelectionIndicator(row)
    row.disclosure = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.disclosure:SetPoint("LEFT", 9, 0)
    row.disclosure:SetTextColor(1, 0.78, 0.43)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.text:SetPoint("LEFT", 25, 0)
    row.text:SetWidth(205)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.count = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.count:SetPoint("RIGHT", -32, 0)
    row.count:SetWidth(95)
    row.count:SetJustifyH("RIGHT")
    row.count:SetTextColor(1, 0.78, 0.43)
    row.countBadge = row:CreateTexture(nil, "ARTWORK")
    row.countBadge:SetPoint("RIGHT", -27, 0)
    row.countBadge:SetSize(98, 18)
    row.countBadge:SetColorTexture(0.28, 0.22, 0.13, 0.65)
    row.deleteButton = CreateDeleteButton(row)
    row:RegisterForClicks("LeftButtonUp")
    return row
end

local function CreateHistorySearch()
    local input = CreateFrame("EditBox", nil, rowsFrame, "InputBoxTemplate")
    input:SetSize(355, 22)
    input:SetAutoFocus(false)
    input:SetTextInsets(6, 6, 0, 0)
    if skinAPI then skinAPI.EditBox(input) end
    input.placeholder = input:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    input.placeholder:SetPoint("LEFT", 6, 0)
    input.placeholder:SetText("Search items or players...")
    input:SetScript("OnTextChanged", function(self)
        local text = self:GetText()
        if text == "" then self.placeholder:Show() else self.placeholder:Hide() end
        if historySearch ~= text then
            historySearch = text
            historyCollapsedItems = {}
            historyDelete = nil
            EML.Refresh()
            mainFrame.scroll:SetVerticalScroll(0)
        end
    end)
    input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    input:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    return input
end

local function HistoryItemIcon(item, itemID)
    if itemID and C_Item and C_Item.GetItemIconByID then
        return C_Item.GetItemIconByID(tonumber(itemID))
    elseif GetItemIcon then
        return GetItemIcon(item)
    end
end

local function SetHistoryMethodBadge(badge, method)
    if method == "MS" then
        badge:SetColorTexture(0.12, 0.28, 0.18, 0.9)
    elseif method == "OS" then
        badge:SetColorTexture(0.12, 0.21, 0.31, 0.9)
    elseif method == "Disenchant" then
        badge:SetColorTexture(0.24, 0.16, 0.30, 0.9)
    else
        badge:SetColorTexture(0.27, 0.21, 0.13, 0.9)
    end
end

local function AddHistorySectionHeader(text, y)
    local label = AddLabel(rowsFrame, "|cffb7a78c" .. text .. "|r", y, "GameFontHighlightSmall")
    label:ClearAllPoints()
    label:SetPoint("TOPLEFT", 9, y)
    local accent = AcquireRow("historySectionAccent", function()
        return rowsFrame:CreateTexture(nil, "ARTWORK")
    end)
    accent:SetPoint("TOPLEFT", 0, y - 1)
    accent:SetSize(3, 10)
    accent:SetColorTexture(0.72, 0.61, 0.43, 0.75)
end

local function AddRecentHistory(y, playerClasses, itemSearch)
    AddHistorySectionHeader("RECENT LOOT", y)
    y = y - 20
    if #EZMasterLootDB.history == 0 then
        if mainFrame.recentLootScroll then mainFrame.recentLootScroll:SetVerticalScroll(0) end
        AddHint("No recent awards. Award loot to see it here.", y)
        y = y - 22
    else
        local count = math.min(EZMasterLootDB.recentLootLimit, #EZMasterLootDB.history)
        local recentScroll = AcquireRow("recentScroll", function()
            local scroll = CreateFrame("ScrollFrame", "EZMasterLootRecentScrollFrame", rowsFrame, "UIPanelScrollFrameTemplate")
            scroll:SetSize(365, 74)
            StyleScrollBar(scroll)
            scroll.content = CreateFrame("Frame", nil, scroll)
            scroll.content:SetSize(365, 1)
            scroll:SetScrollChild(scroll.content)
            scroll:EnableMouseWheel(true)
            scroll:SetScript("OnMouseWheel", function(self, delta)
                local offset = self:GetVerticalScroll()
                local range = math.max(0, self.content:GetHeight() - self:GetHeight())
                local nextOffset = math.max(0, math.min(range, offset - delta * 26))
                if nextOffset ~= offset then
                    self:SetVerticalScroll(nextOffset)
                else
                    local outer = mainFrame.scroll
                    outer:SetVerticalScroll(math.max(0, math.min(outer:GetVerticalScrollRange(),
                        outer:GetVerticalScroll() - delta * 26)))
                end
            end)
            return scroll
        end)
        mainFrame.recentLootScroll = recentScroll
        recentScroll:SetPoint("TOPLEFT", 0, y)
        recentScroll.content:SetHeight(count * 26 - 4)
        recentScroll:UpdateScrollChildRect()
        local maxOffset = math.max(0, recentScroll.content:GetHeight() - recentScroll:GetHeight())
        recentScroll:SetVerticalScroll(math.min(recentScroll:GetVerticalScroll(), maxOffset))
        for i = 1, count do
            local entry = EZMasterLootDB.history[i]
            local item = tostring(entry.item or "Unknown item")
            local player = tostring(entry.recipient or "Unknown")
            local row = AcquireRow("historyRecent", function()
                local r = CreateFrame("Frame", nil, recentScroll.content)
                r.historyRecent = true
                r.background = r:CreateTexture(nil, "BACKGROUND")
                r.background:SetAllPoints()
                r.background:SetColorTexture(0.10, 0.11, 0.13, 0.85)
                r.qualityEdge = r:CreateTexture(nil, "ARTWORK")
                r.qualityEdge:SetPoint("TOPLEFT")
                r.qualityEdge:SetPoint("BOTTOMLEFT")
                r.qualityEdge:SetWidth(3)
                r.iconBorder = r:CreateTexture(nil, "BORDER")
                r.icon = r:CreateTexture(nil, "ARTWORK")
                r.icon:SetSize(20, 20)
                r.icon:SetPoint("LEFT", 7, 0)
                r.iconBorder:SetPoint("TOPLEFT", r.icon, "TOPLEFT", -1, 1)
                r.iconBorder:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 1, -1)
                r.item = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                r.item:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
                r.item:SetWidth(143)
                r.item:SetJustifyH("LEFT")
                r.item:SetWordWrap(false)
                r.player = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                r.player:SetPoint("LEFT", 180, 0)
                r.player:SetWidth(105)
                r.player:SetJustifyH("LEFT")
                r.player:SetWordWrap(false)
                r.methodBadge = r:CreateTexture(nil, "ARTWORK")
                r.methodBadge:SetPoint("RIGHT", -8, 0)
                r.methodBadge:SetSize(67, 16)
                r.method = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                r.method:SetPoint("CENTER", r.methodBadge, "CENTER", 0, 0)
                r.method:SetWidth(63)
                r.method:SetJustifyH("CENTER")
                r.method:SetWordWrap(false)
                r:EnableMouse(true)
                return r
            end)
            row:SetSize(365, 22)
            row:SetPoint("TOPLEFT", 0, -(i - 1) * 26)
            row.item:SetText(item)
            row.player:SetText(player)
            local playerClass = playerClasses[string.lower(player)]
            SetClassTextColor(row.player, playerClass, 1, 0.82, 0)
            local method = tostring(entry.method or "Unknown")
            row.method:SetText(method)
            SetHistoryMethodBadge(row.methodBadge, entry.method)
            local roll = entry.roll and (" " .. tostring(entry.roll)) or ""
            local summary = "Award: " .. ColorPlayerName(player, playerClass) .. " - "
                .. method .. roll .. " - " .. tostring(entry.time or "unknown time")
            row.icon:SetTexture(HistoryItemIcon(item, item:match("|Hitem:(%d+)")) or "Interface\\Icons\\INV_Misc_QuestionMark")
            local red, green, blue = ItemAccent(item)
            row.qualityEdge:SetColorTexture(red, green, blue, 0.85)
            row.iconBorder:SetColorTexture(red, green, blue, 0.8)
            local selectedItem = item
            row:SetScript("OnEnter", function(self) ShowHistoryItemTooltip(self, selectedItem, summary) end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        y = y - 78
    end
    local divider = AcquireRow("historySectionDivider", function()
        return rowsFrame:CreateTexture(nil, "ARTWORK")
    end)
    divider:SetPoint("TOPLEFT", 0, y - 2)
    divider:SetSize(365, 1)
    divider:SetColorTexture(0.45, 0.36, 0.22, 0.8)
    y = y - 14
    AddHistorySectionHeader(itemSearch and "LOOT BY ITEM" or "LOOT BY PLAYER", y)
    return y - 22
end

local function HistoryRollError(snapshot)
    if snapshot == nil then
        return "No roll history was saved for this award."
    end
    if type(snapshot) ~= "table" or type(snapshot.entries) ~= "table" then
        return "Saved roll history is invalid."
    end
end

local function FindAwardedRoll(award, entries)
    if type(award.recipient) ~= "string" then return nil end
    local recipient = string.lower(award.recipient)
    local recipientFull = FullPlayerKey(award.recipient)
    local match, ambiguous
    for _, entry in ipairs(entries) do
        if type(entry.name) == "string" then
            local entryFull = FullPlayerKey(entry.name)
            if string.lower(entry.name) == recipient or (recipientFull and entryFull == recipientFull) then
                return entry
            end
            if (not recipientFull or not entryFull) and SameName(entry.name, award.recipient) then
                if match then ambiguous = true else match = entry end
            end
        end
    end
    if not ambiguous then return match end
end

local function CreateHistoryRollRow(parent)
    local row = CreateListRow("roll", parent)
    row.text:ClearAllPoints()
    row.text:SetPoint("LEFT", 10, 0)
    row.plus:ClearAllPoints()
    row.plus:SetPoint("LEFT", 140, 0)
    row.score:ClearAllPoints()
    row.score:SetPoint("LEFT", 191, 0)
    return row
end

local function SetHistoryRollRow(row, awarded, snapshot, entry, rank, classes)
    row.background:SetColorTexture(awarded and 0.22 or 0.10, awarded and 0.18 or 0.11,
        awarded and 0.11 or 0.13, awarded and 0.95 or 0.85)
    local class = PlayerClass(classes, entry.name, entry) or PlusClass(classes, entry.name)
    row.text:SetWidth(snapshot.plusEnabled == false and 175 or 125)
    row.text:SetText(string.format("%d. %s", rank, ColorPlayerName(entry.name, class)))
    row.text:SetTextColor(1, 0.82, 0)
    if snapshot.plusEnabled ~= false then
        row.plus:SetText("+" .. entry.plus)
        row.plus:Show()
    else
        row.plus:Hide()
    end
    row.score:SetText(tostring(entry.value))
end

local function CreateHistoryRollTooltip()
    local tooltip = CreateFrame("Frame", nil, mainFrame)
    tooltip:SetWidth(310)
    tooltip:SetFrameStrata("TOOLTIP")
    tooltip:SetClampedToScreen(true)
    tooltip:EnableMouse(false)
    local border = tooltip:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(0.35, 0.30, 0.22, 1)
    local background = tooltip:CreateTexture(nil, "BACKGROUND", nil, 1)
    background:SetPoint("TOPLEFT", 1, -1)
    background:SetPoint("BOTTOMRIGHT", -1, 1)
    background:SetColorTexture(0.045, 0.05, 0.06, 0.98)
    local function label(font)
        local text = tooltip:CreateFontString(nil, "OVERLAY", font)
        text:SetJustifyH("LEFT")
        return text
    end
    tooltip.date = label("GameFontDisableSmall")
    tooltip.interrupted = label("GameFontHighlightSmall")
    tooltip.active = label("GameFontHighlightSmall")
    tooltip.message = label("GameFontHighlightSmall")
    tooltip.playerHeader = label("GameFontHighlightSmall")
    tooltip.plusHeader = label("GameFontHighlightSmall")
    tooltip.rollHeader = label("GameFontHighlightSmall")
    tooltip.hint = label("GameFontDisableSmall")
    tooltip.scroll = CreateFrame("ScrollFrame", nil, tooltip)
    tooltip.scroll:SetWidth(298)
    tooltip.scroll:EnableMouse(false)
    tooltip.content = CreateFrame("Frame", nil, tooltip.scroll)
    tooltip.content:SetSize(298, 1)
    tooltip.scroll:SetScrollChild(tooltip.content)
    tooltip.rows = {}
    tooltip:Hide()
    return tooltip
end

local function ShowHistoryRollTooltip(frame, award, classes)
    GameTooltip:Hide()
    local tooltip = mainFrame.historyRollTooltip
    if not tooltip then
        tooltip = CreateHistoryRollTooltip()
        mainFrame.historyRollTooltip = tooltip
    end
    tooltip.owner = frame
    tooltip:ClearAllPoints()
    tooltip:SetPoint("TOPLEFT", frame, "TOPRIGHT", 8, 0)
    for _, row in ipairs(tooltip.rows) do row:Hide() end
    for _, label in ipairs({tooltip.interrupted, tooltip.active, tooltip.message,
        tooltip.playerHeader, tooltip.plusHeader, tooltip.rollHeader, tooltip.hint}) do
        label:Hide()
    end
    tooltip.scroll:Hide()
    tooltip.date:ClearAllPoints()
    tooltip.date:SetPoint("TOPLEFT", 6, -8)
    tooltip.date:SetText("Awarded: " .. tostring(award.time or "unknown time"))
    local contentWidth = tooltip.date:GetStringWidth()
    local rowCount = 0
    local y = -25
    local snapshot = award.rollHistory
    local errorMessage = HistoryRollError(snapshot)
    local function showMessage(label, text)
        label:ClearAllPoints()
        label:SetPoint("TOPLEFT", 6, y)
        label:SetText(text)
        label:Show()
        contentWidth = math.max(contentWidth, label:GetStringWidth())
        y = y - 20
    end
    if errorMessage then
        showMessage(tooltip.message, errorMessage)
    else
        if snapshot.trackingInterrupted then
            showMessage(tooltip.interrupted, "|cffffcc66Tracking was interrupted; rolls may be incomplete.|r")
        end
        if not snapshot.finished then
            showMessage(tooltip.active, "|cffffcc66Awarded while the roll was active.|r")
        end
        if #snapshot.entries == 0 then
            showMessage(tooltip.message, "No rolls were recorded.")
        else
            tooltip.playerHeader:ClearAllPoints()
            tooltip.playerHeader:SetPoint("TOPLEFT", 16, y)
            tooltip.playerHeader:SetText("|cff9ba1adPLAYER|r")
            tooltip.playerHeader:Show()
            tooltip.plusHeader:ClearAllPoints()
            tooltip.plusHeader:SetPoint("TOPLEFT", 146, y)
            tooltip.plusHeader:SetWidth(47)
            tooltip.plusHeader:SetJustifyH("RIGHT")
            tooltip.plusHeader:SetText("|cff9ba1ad+1|r")
            if snapshot.plusEnabled ~= false then tooltip.plusHeader:Show() end
            tooltip.rollHeader:ClearAllPoints()
            tooltip.rollHeader:SetPoint("TOPLEFT", 197, y)
            tooltip.rollHeader:SetWidth(36)
            tooltip.rollHeader:SetJustifyH("RIGHT")
            tooltip.rollHeader:SetText("|cff9ba1adROLL|r")
            tooltip.rollHeader:Show()
            y = y - 20
            local count = #snapshot.entries
            local screenHeight = UIParent:GetHeight() * UIParent:GetEffectiveScale() / tooltip:GetEffectiveScale()
            local visibleRows = math.max(1, math.min(10, math.floor((screenHeight + y - 40) / 28)))
            local height = math.min(count, visibleRows) * 28 - 3
            tooltip.scroll:ClearAllPoints()
            tooltip.scroll:SetPoint("TOPLEFT", 6, y)
            tooltip.scroll:SetHeight(height)
            tooltip.content:SetHeight(count * 28 - 3)
            contentWidth = math.max(contentWidth, 232)
            rowCount = count
            local awardedEntry = FindAwardedRoll(award, snapshot.entries)
            for rank, entry in ipairs(snapshot.entries) do
                local row = tooltip.rows[rank]
                if not row then
                    row = CreateHistoryRollRow(tooltip.content)
                    row:SetHeight(25)
                    tooltip.rows[rank] = row
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -(rank - 1) * 28)
                SetHistoryRollRow(row, entry == awardedEntry, snapshot, entry, rank, classes)
                row:Show()
            end
            tooltip.scroll:Show()
            y = y - height - 5
            if count > visibleRows then showMessage(tooltip.hint, "Scroll over the award to see more.") end
        end
    end
    contentWidth = math.ceil(contentWidth)
    tooltip:SetWidth(contentWidth + 12)
    tooltip.scroll:SetWidth(contentWidth)
    tooltip.content:SetWidth(contentWidth)
    for i = 1, rowCount do tooltip.rows[i]:SetWidth(contentWidth) end
    tooltip:SetHeight(-y + 6)
    tooltip:Show()
    tooltip.scroll:UpdateScrollChildRect()
    tooltip.scroll:SetVerticalScroll(0)
end

local function UpdateRollBar(bar, roll, now)
    local remaining = roll.finished and 0 or math.max(0, roll.deadline - now)
    bar:SetWidth(math.max(0.01, 353 * math.min(1, remaining / roll.duration)))
    local red, green, blue = EML.CountdownColor(roll.finished and roll.duration or remaining)
    bar:SetColorTexture(red, green, blue, 1)
    -- One pulse per second during the last three seconds.
    bar:SetAlpha(remaining > 0 and remaining <= 3
        and 0.55 + 0.45 * math.abs(math.cos(remaining * math.pi)) or 1)
end

local function HistoryItemKey(entry)
    local item = tostring(entry.item or "Unknown item")
    local itemID = item:match("|Hitem:(%d+)")
    return itemID and ("id:" .. itemID) or ("name:" .. item), itemID
end

local function RequestHistoryDelete(playerKey, itemKey, entries, record)
    local records = {}
    for _, entry in ipairs(entries) do records[entry] = true end
    historyDelete = {playerKey = playerKey, itemKey = itemKey, record = record, records = records, count = #entries}
    GameTooltip:Hide()
    EML.Refresh()
end

local function HistoryDeleteMatches(request, entry)
    return (not request.record or request.record == entry)
        and (not request.playerKey or string.lower(tostring(entry.recipient or "Unknown")) == request.playerKey)
        and (not request.itemKey or HistoryItemKey(entry) == request.itemKey)
end

local function AddHistoryDeleteControls(y, playerKey, itemKey, record)
    local request = historyDelete
    if not request or request.playerKey ~= playerKey or request.itemKey ~= itemKey or request.record ~= record then
        return y
    end
    local scope = itemKey and (playerKey and "this player's item" or "this item (all players)") or "this player"
    local prompt = record and "Delete this award?"
        or ("Delete " .. request.count .. (request.count == 1 and " award for " or " awards for ") .. scope .. "?")
    AddHint(prompt, y)
    y = y - 22
    local confirm = AddActionButton("historyDeleteConfirm", {"DELETE", nil, 1, 0.47, 0.40}, 86, 22,
        "Permanently delete these history awards", function()
            if historyDelete ~= request or activeTab ~= "history" or not mainFrame:IsShown() then
                print("|cffff5555EZMasterLoot:|r History changed; select the delete icon again.")
                return
            end
            local count, changed = 0, false
            for _, entry in ipairs(EZMasterLootDB.history) do
                if HistoryDeleteMatches(request, entry) then
                    count = count + 1
                    if not request.records[entry] then changed = true end
                end
            end
            if changed or count ~= request.count then
                historyDelete = nil
                print("|cffff5555EZMasterLoot:|r History changed; select the delete icon again.")
                EML.Refresh()
                return
            end
            for i = #EZMasterLootDB.history, 1, -1 do
                if HistoryDeleteMatches(request, EZMasterLootDB.history[i]) then
                    table.remove(EZMasterLootDB.history, i)
                end
            end
            historyDelete = nil
            EML.Refresh()
        end)
    confirm:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 10, y)
    local cancel = AddActionButton("historyDeleteCancel", {"CANCEL", nil, 0.65, 0.68, 0.72}, 70, 22,
        "Cancel deleting history", function()
            if historyDelete ~= request then return end
            historyDelete = nil
            EML.Refresh()
        end)
    cancel:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 102, y)
    return y - 28
end

local function AddHistoryItems(items, y, classes, playerClass, itemSearch)
    local deletePlayerKey
    if not itemSearch then deletePlayerKey = historyExpandedPlayer end
    for _, group in ipairs(items) do
        local selectedGroup = group
        local selected = (itemSearch and not historyCollapsedItems[group.key])
            or (not itemSearch and group.key == historyItem)
        local row = AcquireRow("historyItem", function()
            local r = CreateListRow("loot")
            r.text:SetFontObject("GameFontHighlightSmall")
            r.disclosure = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.disclosure:SetPoint("LEFT", 8, 0)
            r.disclosure:SetTextColor(1, 0.78, 0.43)
            r.icon:ClearAllPoints()
            r.icon:SetSize(20, 20)
            r.icon:SetPoint("LEFT", 21, 0)
            r.trackingLabel:ClearAllPoints()
            r.trackingLabel:SetPoint("RIGHT", -28, 0)
            r.deleteButton = CreateDeleteButton(r)
            return r
        end)
        row:SetSize(353, 22)
        row:SetPoint("TOPLEFT", 6, y)
        row.text:SetWidth(200)
        row.text:SetWordWrap(false)
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
        row.text:SetText(group.item)
        local latest = group.entries[1]
        local summary = "Latest award: " .. tostring(latest.method or "Unknown")
            .. " - " .. tostring(latest.time or "unknown time")
        local icon = HistoryItemIcon(group.item, group.itemID)
        row.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        local red, green, blue = ItemAccent(group.item)
        row.qualityEdge:SetColorTexture(red, green, blue, 0.85)
        row.iconBorder:SetColorTexture(red, green, blue, 0.8)
        SetRowSelected(row, selected)
        row.disclosure:SetText(selected and "-" or "+")
        row.trackingLabel:SetText(#group.entries .. (#group.entries == 1 and " AWARD" or " AWARDS"))
        row.trackingLabel:Show()
        row:SetScript("OnClick", function(_, button)
            if button == "LeftButton" then
                historyDelete = nil
                if itemSearch then
                    historyCollapsedItems[selectedGroup.key] = selected and true or nil
                elseif selected then
                    historyItem = nil
                else
                    historyItem = selectedGroup.key
                end
                EML.Refresh()
            end
        end)
        row.deleteButton.tooltip = itemSearch and "Delete this item's history for all players"
            or "Delete this player's history for this item"
        row.deleteButton:SetScript("OnClick", function()
            RequestHistoryDelete(deletePlayerKey, selectedGroup.key, selectedGroup.entries)
        end)
        row:SetScript("OnEnter", function(self)
            ShowHistoryItemTooltip(self, selectedGroup.item, summary)
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        y = y - 26
        y = AddHistoryDeleteControls(y, deletePlayerKey, selectedGroup.key)

        if selected then
            for _, entry in ipairs(group.entries) do
                local detail = AcquireRow("historyDetail", function()
                    local r = CreateFrame("Button", nil, rowsFrame)
                    r.historyDetail = true
                    r.background = r:CreateTexture(nil, "BACKGROUND")
                    r.background:SetAllPoints()
                    r.background:SetColorTexture(0.075, 0.085, 0.10, 1)
                    local highlight = r:CreateTexture(nil, "HIGHLIGHT")
                    highlight:SetAllPoints()
                    highlight:SetColorTexture(0.35, 0.42, 0.50, 0.30)
                    r.methodBadge = r:CreateTexture(nil, "ARTWORK")
                    r.methodBadge:SetPoint("LEFT", 149, 0)
                    r.methodBadge:SetSize(84, 16)
                    r.player = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                    r.player:SetPoint("LEFT", 8, 0)
                    r.player:SetWidth(135)
                    r.player:SetJustifyH("LEFT")
                    r.player:SetWordWrap(false)
                    r.method = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    r.method:SetPoint("LEFT", 153, 0)
                    r.method:SetWidth(78)
                    r.method:SetJustifyH("LEFT")
                    r.method:SetWordWrap(false)
                    r.roll = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    r.roll:SetPoint("LEFT", 245, 0)
                    r.roll:SetWidth(64)
                    r.roll:SetJustifyH("LEFT")
                    r.deleteButton = CreateDeleteButton(r)
                    r:EnableMouseWheel(true)
                    r:SetScript("OnMouseWheel", function(self, delta)
                        local tooltip = mainFrame.historyRollTooltip
                        if tooltip and tooltip.owner == self and tooltip.scroll:IsShown() then
                            local offset = tooltip.scroll:GetVerticalScroll()
                            local range = math.max(0, tooltip.content:GetHeight() - tooltip.scroll:GetHeight())
                            local nextOffset = math.max(0, math.min(range, offset - delta * 28))
                            if nextOffset ~= offset then
                                tooltip.scroll:SetVerticalScroll(nextOffset)
                                return
                            end
                        end
                        local outer = mainFrame.scroll
                        outer:SetVerticalScroll(math.max(0, math.min(outer:GetVerticalScrollRange(),
                            outer:GetVerticalScroll() - delta * 26)))
                    end)
                    return r
                end)
                detail:SetSize(336, 22)
                detail:SetPoint("TOPLEFT", 17, y)
                detail.player:SetText(tostring(entry.recipient or "Unknown"))
                SetClassTextColor(detail.player, PlayerClass(classes, entry.recipient, entry) or playerClass, 1, 0.82, 0)
                detail.method:SetText(tostring(entry.method or "Unknown"))
                SetHistoryMethodBadge(detail.methodBadge, entry.method)
                detail.roll:SetText(entry.roll and ("Roll: " .. tostring(entry.roll)) or "No roll")
                local selectedEntry = entry
                detail.deleteButton.tooltip = "Delete this award only"
                detail.deleteButton:SetScript("OnClick", function()
                    RequestHistoryDelete(deletePlayerKey, selectedGroup.key, {selectedEntry}, selectedEntry)
                end)
                detail:SetScript("OnEnter", function(self)
                    ShowHistoryRollTooltip(self, selectedEntry, classes)
                end)
                detail:SetScript("OnLeave", function(self)
                    local tooltip = mainFrame.historyRollTooltip
                    if tooltip and tooltip.owner == self then
                        tooltip:Hide()
                        tooltip.owner = nil
                    end
                end)
                y = y - 26
                y = AddHistoryDeleteControls(y, deletePlayerKey, selectedGroup.key, selectedEntry)
            end
            y = y - 5
        end
    end
    return y
end

local function RefreshHistory(y, classes)
    local players, playerNames, playerEntries, playerClasses, items, itemByKey = {}, {}, {}, {}, {}, {}
    local allPlayerNames = {}
    local searchItems, searchItemByKey = {}, {}
    local query = string.lower(historySearch)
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
    for _, entry in ipairs(EZMasterLootDB.history) do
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
    if historyExpandedPlayer and not allPlayerNames[historyExpandedPlayer] then
        historyExpandedPlayer, historyItem = nil, nil
    end
    for _, group in ipairs(searchItems) do
        if group.matches then
            items[#items + 1] = group
            itemByKey[group.key] = group
        end
    end
    local itemSearch = #items > 0
    if not itemSearch and historyExpandedPlayer then
        for _, entry in ipairs(playerEntries[historyExpandedPlayer] or {}) do
            AddEntryToItem(items, itemByKey, entry)
        end
    end
    if not itemSearch and historyItem and not itemByKey[historyItem] then historyItem = nil end

    AddLabel(rowsFrame, "LOOT HISTORY", y, "GameFontHighlight")
    local clearBtn = AddActionButton("historyClear", {"CLEAR", nil, 1, 0.47, 0.40}, 115, 22,
        "Clear all loot history", function()
        EZMasterLootDB.history = {}
        historyExpandedPlayer, historyItem = nil, nil
        historySearch = ""
        historyDelete = nil
        EML.Refresh()
    end)
    clearBtn:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 250, y)
    y = y - 28

    local search = AcquireRow("historySearch", CreateHistorySearch)
    mainFrame.historySearch = search
    search:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 5, y)
    if search:GetText() ~= historySearch then search:SetText(historySearch) end
    if historySearch == "" then search.placeholder:Show() else search.placeholder:Hide() end
    y = y - 28
    y = AddRecentHistory(y, playerClasses, itemSearch)

    if #EZMasterLootDB.history == 0 then
        AddHint("No loot history yet. Award loot to build your history.", y)
        y = y - 24
    elseif itemSearch then
        AddHint("Use trash icons to delete; hover awards to see rolls.", y)
        y = y - 22
        y = AddHistoryItems(items, y, classes, nil, true)
    elseif #players == 0 then
        AddHint("No matching items or players. Try a different search.", y)
        y = y - 24
    else
        AddHint("Use trash icons to delete; hover awards to see rolls.", y)
        y = y - 22
        for _, playerKey in ipairs(players) do
            local selectedPlayer = playerKey
            local expanded = playerKey == historyExpandedPlayer
            local row = AcquireRow("historyPlayerRow", CreateHistoryPlayerRow)
            row:SetSize(365, 22)
            row:SetPoint("TOPLEFT", 0, y)
            row.text:SetText(playerNames[playerKey])
            SetClassTextColor(row.text, playerClasses[playerKey], 1, 0.82, 0)
            row.disclosure:SetText(expanded and "-" or "+")
            local count = #playerEntries[playerKey]
            row.count:SetText(count .. (count == 1 and " AWARD" or " AWARDS"))
            SetRowSelected(row, expanded)
            row:SetScript("OnClick", function(_, button)
                if button == "LeftButton" then
                    historyDelete = nil
                    if historyExpandedPlayer == selectedPlayer then
                        historyExpandedPlayer = nil
                    else
                        historyExpandedPlayer = selectedPlayer
                    end
                    historyItem = nil
                    EML.Refresh()
                end
            end)
            row.deleteButton.tooltip = "Delete this player's loot history"
            row.deleteButton:SetScript("OnClick", function()
                RequestHistoryDelete(selectedPlayer, nil, playerEntries[selectedPlayer])
            end)
            row:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(ColorPlayerName(playerNames[selectedPlayer], playerClasses[selectedPlayer]))
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)
            y = y - 26
            y = AddHistoryDeleteControls(y, selectedPlayer, nil)
            if expanded then y = AddHistoryItems(items, y, classes, playerClasses[playerKey]) end
        end
    end
    return y
end

local function AddPlusDeleteControls(y, player)
    local request = confirmDeletePlus
    if not request or request.player ~= player then return y end
    AddHint("Delete this player's +1 record? Loot history is kept.", y)
    y = y - 22
    local delete = AddActionButton("plusDelete", {"DELETE", nil, 1, 0.47, 0.40}, 70, 22,
        "Delete this player's +1 record", function()
            if confirmDeletePlus ~= request or activeTab ~= "plus" or not mainFrame:IsShown()
                or not EZMasterLootDB.plusEnabled or PlusPlayers() ~= request.players
                or request.players[request.key] ~= request.player
                or request.player.name ~= request.name or request.player.count ~= request.count then
                print("|cffff5555EZMasterLoot:|r This player entry is no longer available or has changed.")
                if confirmDeletePlus == request then
                    confirmDeletePlus = nil
                    EML.Refresh()
                end
                return
            end
            request.players[request.key] = nil
            confirmDeletePlus = nil
            EML.Refresh()
        end)
    delete:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 4, y)
    local cancel = AddActionButton("plusDeleteCancel", {"CANCEL", nil, 0.65, 0.68, 0.72}, 70, 22,
        "Cancel deleting this player record", function()
            if confirmDeletePlus == request then
                confirmDeletePlus = nil
                EML.Refresh()
            end
        end)
    cancel:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 80, y)
    return y - 29
end

function EML.RenderLootRules(y)
    AddLabel(rowsFrame, "LOOT RULES", y, "GameFontHighlight")
    y = y - 25
    AddHint("Saved automatically. Announcements: 255 bytes maximum.", y)
    y = y - 26

    local function addField(key, label, title)
        AddLabel(rowsFrame, label, y, "GameFontHighlightSmall")
        y = y - 20
        local input = AcquireRow(key .. "Input", function()
            local edit = CreateFrame("EditBox", nil, rowsFrame)
            edit:SetSize(250, 24)
            edit:SetFontObject("GameFontHighlight")
            edit:SetTextInsets(8, 8, 0, 0)
            edit:SetAutoFocus(false)
            edit:EnableMouse(true)
            local border = edit:CreateTexture(nil, "BACKGROUND")
            border:SetAllPoints()
            border:SetColorTexture(0.25, 0.27, 0.30, 1)
            local background = edit:CreateTexture(nil, "BACKGROUND", nil, 1)
            background:SetPoint("TOPLEFT", 1, -1)
            background:SetPoint("BOTTOMRIGHT", -1, 1)
            background:SetColorTexture(0.10, 0.11, 0.13, 1)
            if skinAPI then skinAPI.EditBox(edit) end
            edit:SetScript("OnTextChanged", function(self) EZMasterLootDB[key] = self:GetText() end)
            edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
            edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
            return edit
        end)
        mainFrame[key .. "Edit"] = input
        input:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 4, y)
        if input:GetText() ~= EZMasterLootDB[key] then input:SetText(EZMasterLootDB[key]) end
        local announce = AddActionButton(key .. "Announce", {"ANNOUNCE", nil, 1, 0.78, 0.43}, 100, 24,
            "Announce " .. title .. " in raid chat", function()
                if activeTab ~= "rules" or not mainFrame:IsShown() then
                    print("|cffff5555EZMasterLoot:|r Open Loot Rules before announcing.")
                    return
                end
                EML.AnnounceInfo(key, title)
            end)
        mainFrame[key .. "AnnounceButton"] = announce
        announce:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 262, y)
        y = y - 40
    end

    addField("lootRules", "Loot rules", "loot rules")
    addField("discordLink", "Discord link", "the Discord link")
    return y
end

function EML.Refresh()
    if not mainFrame then CreateMainWindow() end
    EML.UpdateActiveRollBar()
    if activeTab ~= "history" then historyDelete = nil end
    if activeTab ~= "plus" or not EZMasterLootDB.plusEnabled then confirmDeletePlus = nil end
    ClearRows()
    SetHeaderTabSelected(mainFrame.lootTab, activeTab == "loot")
    SetHeaderTabSelected(mainFrame.historyTab, activeTab == "history")
    SetHeaderTabSelected(mainFrame.plusTab, activeTab == "plus")
    SetHeaderTabSelected(mainFrame.rulesTab, activeTab == "rules")
    local y = -4
    local classes = RosterClasses()
    local dialog = mainFrame.awardConfirmation
    if dialog and dialog:IsShown() then
        dialog.recipient:SetText("To: "
            .. ColorPlayerName(dialog.recipientName, PlusClass(classes, dialog.recipientName)))
    end
    
    if activeTab == "rules" then
        y = EML.RenderLootRules(y)
    elseif activeTab == "plus" and not EZMasterLootDB.plusEnabled then
        AddHint("Enable MS>OS+1 in Settings to use saved records.", y)
        y = y - 24
    elseif activeTab == "plus" then
        local players = {}
        for _, player in pairs(PlusPlayers()) do players[#players + 1] = player end
        table.sort(players, function(a, b) return string.lower(a.name) < string.lower(b.name) end)
        local title = AddLabel(rowsFrame, testMode and "PLAYER STANDINGS  |cffffc66dTEST MODE|r" or "PLAYER STANDINGS", y, "GameFontHighlight")
        y = y - 25
        if #players == 0 then
            AddHint("No players recorded yet. Rolls and MS awards add players.", y)
            y = y - 24
        else
            local clearStyle = {confirmClearPlus and "CONFIRM" or "CLEAR ALL", nil, 1, 0.47, 0.40}
            local clear = AddActionButton("plusClear", clearStyle, 86, 22,
                confirmClearPlus and "Clear all player +1 records" or "Clear all player +1 records (confirmation required)",
                function()
                    if not EZMasterLootDB.plusEnabled then
                        print("|cffff5555EZMasterLoot:|r MS>OS+1 is disabled in Settings.")
                        return
                    end
                    confirmDeletePlus = nil
                    if confirmClearPlus then
                        if testMode then testPlusPlayers = {} else EZMasterLootDB.plusPlayers = {} end
                        confirmClearPlus = false
                    else
                        confirmClearPlus = true
                    end
                    EML.Refresh()
                end)
            clear:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 4, y)
            if confirmClearPlus then
                local cancel = AddActionButton("plusCancel", {"CANCEL", nil, 0.65, 0.68, 0.72}, 70, 22,
                    "Cancel clearing player records", function()
                        confirmClearPlus = false
                        EML.Refresh()
                    end)
                cancel:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 96, y)
            end
            y = y - 29
            AddHint("Adjust each player's +1 below.", y)
            y = y - 22
            for _, player in ipairs(players) do
                local selected = player
                local row = AcquireRow("plusPlayer", function()
                    local r = CreateFrame("Frame", nil, rowsFrame)
                    r.background = r:CreateTexture(nil, "BACKGROUND")
                    r.background:SetAllPoints()
                    r.background:SetColorTexture(0.10, 0.11, 0.13, 0.85)
                    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    r.text:SetPoint("LEFT", 8, 0)
                    r.text:SetWidth(133)
                    r.text:SetJustifyH("LEFT")
                    r.text:SetWordWrap(false)
                    r.countBox = r:CreateTexture(nil, "ARTWORK")
                    r.countBox:SetPoint("LEFT", 147, 0)
                    r.countBox:SetSize(43, 22)
                    r.countBox:SetColorTexture(0.18, 0.16, 0.12, 1)
                    r.plus = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    r.plus:SetPoint("CENTER", r.countBox, "CENTER", 0, 0)
                    r.plus:SetWidth(43)
                    r.plus:SetWordWrap(false)
                    r.plus:SetTextColor(1, 0.78, 0.43)
                    r.deleteButton = CreateDeleteButton(r)
                    return r
                end)
                row:SetSize(365, 25)
                row:SetPoint("TOPLEFT", 0, y)
                row.text:SetText(selected.name)
                SetClassTextColor(row.text, PlayerClass(classes, selected.name, selected), 1, 0.82, 0)
                row.plus:SetText("+" .. selected.count)
                row.deleteButton.tooltip = "Delete this player's +1 record (loot history is kept)"
                row.deleteButton:SetScript("OnClick", function()
                    local players = PlusPlayers()
                    local key = string.lower(CleanName(selected.name))
                    if activeTab ~= "plus" or not mainFrame:IsShown() or not EZMasterLootDB.plusEnabled
                        or players[key] ~= selected then
                        print("|cffff5555EZMasterLoot:|r This player entry is no longer available.")
                        return
                    end
                    confirmClearPlus = false
                    confirmDeletePlus = {
                        players = players, key = key, player = selected,
                        name = selected.name, count = selected.count,
                    }
                    EML.Refresh()
                end)
                for i, action in ipairs(plusActions) do
                    local selectedAction = action
                    local button = AddActionButton("plusAction", action, i == 3 and 68 or 31, 22, action[7], function()
                        RunPlusAction(selected, selectedAction)
                    end)
                    button:SetPoint("LEFT", row, "LEFT", 196 + (i - 1) * 35, 0)
                end
                y = y - 28
                y = AddPlusDeleteControls(y, selected)
            end
        end
    elseif activeTab == "history" then
        y = RefreshHistory(y, classes)
    else
        -- Loot tab (default)
        local corpseTitle = currentCorpseName or "LOOT"
        local title = AddLabel(rowsFrame, testMode
            and "|cffffc66dTEST MODE|r  |cff9ba1adsimulated loot; no real items move|r"
            or (corpseTitle .. "  |cff9ba1adleft-click to select|r"), y, "GameFontHighlight")
        y = y - 24

        if #lootSlots == 0 then
            AddHint("No lootable items currently detected. Open a loot window.", y)
            y = y - 24
        end

        local displaySlots = {}
        for _, data in ipairs(lootSlots) do displaySlots[#displaySlots + 1] = data end
        local hasDetached
        for _, roll in ipairs(trackedRolls) do
            if not currentCorpseID or roll.session ~= currentCorpseID then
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
        for _, slotData in ipairs(displaySlots) do
            local slot = slotData.slot
            local detached = slotData.roll ~= nil
            local activeRoll = slotData.roll or GetActiveRollForSlot(slot)
            local selected = not detached and currentActiveSlot == slot
            local row = AcquireRow("loot", function() return CreateListRow("loot") end)
            row:SetSize(365, 48)
            row:SetPoint("TOPLEFT", 0, y)
            local item = slotData.link or slotData.name or ItemName(slot)
            row.text:SetText(item)
            row.icon:SetTexture(slotData.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            local red, green, blue = ItemAccent(item, slotData.quality)
            row.qualityEdge:SetColorTexture(red, green, blue, 0.85)
            row.iconBorder:SetColorTexture(red, green, blue, 0.8)
            SetRowSelected(row, selected)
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
                elseif not testMode and GameTooltip.SetLootItem then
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
                        local link = not testMode and ItemLink(slot)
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
            y = y - 52

            if selected then
                for i, action in ipairs(itemActions) do
                    local actionIndex = i
                    local setting = i == 3 and "bankCharacter" or (i == 4 and "disenchanterCharacter")
                    local reason = setting and EZMasterLootDB[setting] == ""
                        and ("Set a " .. (i == 3 and "bank character" or "disenchanter") .. " in Settings first.")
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
                    local button = AddActionButton("itemAction", action, 89, 24,
                        reason and (tooltip .. "\nUnavailable: " .. reason) or tooltip, function()
                        RunItemAction(slot, actionIndex)
                    end)
                    button:SetAlpha(reason and 0.55 or 1)
                    button:SetPoint("TOPLEFT", row, "BOTTOMLEFT", (i - 1) * 92, -4)
                end
                y = y - 30
            end
            if detached and currentActiveSlot then
                local attachSlot, selectedData = currentActiveSlot, nil
                for _, candidate in ipairs(lootSlots) do
                    if candidate.slot == attachSlot then selectedData = candidate; break end
                end
                if CanAttachRoll(activeRoll, selectedData) then
                    local corpse, revision = currentCorpseID, lootRevision
                    local confirmed = attachConfirmation and attachConfirmation.roll == activeRoll
                        and attachConfirmation.corpse == corpse and attachConfirmation.slot == attachSlot
                        and attachConfirmation.revision == revision
                    local label = confirmed and "CONFIRM ATTACH" or "ATTACH ROLL"
                    local attach = AddActionButton("attachRoll", {label, nil, 1, 0.78, 0.43}, 150, 24,
                        "Confirm the selected loot item belongs to this roll.", function()
                            local data
                            for _, candidate in ipairs(lootSlots) do
                                if candidate.slot == attachSlot then data = candidate; break end
                            end
                            if not IsTrackedRoll(activeRoll) or currentCorpseID ~= corpse
                                or currentActiveSlot ~= attachSlot or lootRevision ~= revision
                                or not CanAttachRoll(activeRoll, data) then
                                attachConfirmation = nil
                                print("|cffff5555EZMasterLoot:|r Loot changed; select the item again.")
                                EML.Refresh()
                                return
                            end
                            if confirmed and attachConfirmation and attachConfirmation.roll == activeRoll
                                and attachConfirmation.corpse == corpse and attachConfirmation.slot == attachSlot
                                and attachConfirmation.revision == revision then
                                AttachRoll(activeRoll, data)
                            else
                                attachConfirmation = {roll = activeRoll, corpse = corpse, slot = attachSlot, revision = revision}
                            end
                            EML.Refresh()
                        end)
                    attach:SetPoint("TOPLEFT", row, "BOTTOMLEFT", 0, -4)
                    y = y - 30
                end
            end

            if activeRoll then
                local displayedSession, displayedRevision = currentCorpseID, lootRevision
                local rowCount = #activeRoll.rolls
                local panel = AcquireRow("rollPanel", function()
                    return rowsFrame:CreateTexture(nil, "BACKGROUND")
                end)
                panel:SetPoint("TOPLEFT", 0, y)
                panel:SetSize(365, 86 + math.max(1, rowCount) * 28)
                panel:SetColorTexture(0.075, 0.085, 0.10, 1)
                local panelEdge = AcquireRow("rollPanelEdge", function()
                    return rowsFrame:CreateTexture(nil, "ARTWORK")
                end)
                panelEdge:SetPoint("TOPLEFT", 0, y)
                panelEdge:SetSize(365, 2)
                panelEdge:SetColorTexture(0.72, 0.52, 0.25, 0.8)

                local rollLabel = activeRoll.kind == "MS" and "|cff80d997MAIN SPEC|r" or "|cff86b9edOFF SPEC|r"
                local rollStatus = activeRoll.finished and "ROLL COMPLETE"
                    or ("ACTIVE ROLL - " .. math.max(0, math.ceil(activeRoll.deadline - GetTime())) .. "s")
                AddLabel(rowsFrame, rollLabel .. "   |cffffc66d" .. rollStatus .. "|r", y - 8, "GameFontHighlightSmall")

                local barBackground = AcquireRow("rollBarBackground", function()
                    return rowsFrame:CreateTexture(nil, "BACKGROUND")
                end)
                barBackground:SetPoint("TOPLEFT", 6, y - 30)
                barBackground:SetSize(353, 5)
                barBackground:SetColorTexture(0.18, 0.18, 0.19, 1)
                local bar = AcquireRow("rollBar", function()
                    return rowsFrame:CreateTexture(nil, "ARTWORK")
                end)
                bar:SetPoint("TOPLEFT", 6, y - 30)
                bar:SetSize(353, 5)
                bar.rollSession = activeRoll
                UpdateRollBar(bar, activeRoll, GetTime())
                local leader, ties = rollCopies.Leader(activeRoll)
                local summary
                if not leader then
                    summary = activeRoll.awarded and "ALL ROLLERS AWARDED"
                        or (activeRoll.finished and "NO ROLLS" or "Waiting for rolls")
                else
                    summary = ties > 1 and ((activeRoll.finished and "TIE (" or "TIED LEAD (")
                        .. ties .. (activeRoll.finished and ") - reroll required" or ")"))
                        or ((activeRoll.awarded and "NEXT: " or (activeRoll.finished and "WINNER: " or "LEADER: "))
                            .. ColorPlayerName(leader.name, PlusClass(classes, leader.name)) .. " (" .. leader.value .. ")")
                end
                if activeRoll.trackingInterrupted then summary = "TRACKING INTERRUPTED - " .. summary end
                local summaryBadge = AcquireRow("rollSummaryBadge", function()
                    return rowsFrame:CreateTexture(nil, "BACKGROUND")
                end)
                summaryBadge:SetPoint("TOPLEFT", 4, y - 37)
                summaryBadge:SetSize(355, 17)
                summaryBadge:SetColorTexture(0.24, 0.19, 0.11, 0.65)
                local summaryLabel = AddLabel(rowsFrame, summary, y - 40, "GameFontHighlightSmall")
                summaryLabel:SetWidth(350)
                summaryLabel:SetWordWrap(false)

                local resetBtn = AddActionButton("resetAction", resetAction, 69, 22,
                    "End this roll and clear its entries", function()
                        if IsTrackedRoll(activeRoll) and currentCorpseID == displayedSession
                            and lootRevision == displayedRevision then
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
                resetBtn:SetPoint("TOPRIGHT", rowsFrame, "TOPLEFT", 359, y - 4)

                y = y - 58
                local playerHeader = AddLabel(rowsFrame, "|cff9ba1adPLAYER|r", y, "GameFontHighlightSmall")
                playerHeader:ClearAllPoints()
                playerHeader:SetPoint("TOPLEFT", 53, y)
                if activeRoll.plusEnabled then
                    local plusHeader = AddLabel(rowsFrame, "|cff9ba1ad+1|r", y, "GameFontHighlightSmall")
                    plusHeader:ClearAllPoints()
                    plusHeader:SetPoint("TOPLEFT", 183, y)
                    plusHeader:SetWidth(47)
                    plusHeader:SetJustifyH("RIGHT")
                end
                local scoreHeader = AddLabel(rowsFrame, "|cff9ba1adROLL|r", y, "GameFontHighlightSmall")
                scoreHeader:ClearAllPoints()
                scoreHeader:SetPoint("TOPLEFT", 234, y)
                scoreHeader:SetWidth(36)
                scoreHeader:SetJustifyH("RIGHT")
                y = y - 22
                if rowCount == 0 then
                    AddLabel(rowsFrame, activeRoll.finished and "|cff9ba1adNo rolls received.|r"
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
                        return row
                    end)
                    r:SetSize(353, 25)
                    r:SetPoint("TOPLEFT", 6, y)
                    r.winnerGlow.animation:Stop()
                    r.winnerGlow:Hide()
                    local isLeader = leader and not rollCopies.WasAwarded(activeRoll, entry.name)
                        and SameRollPriority(activeRoll, entry, leader)
                    if isLeader then
                        r.background:SetColorTexture(0.22, 0.18, 0.11, 0.95)
                    else
                        r.background:SetColorTexture(0.10, 0.11, 0.13, 0.85)
                    end
                    r.text:SetWidth(activeRoll.plusEnabled and 125 or 175)
                    r.text:SetText(string.format("%d. %s", rank,
                        ColorPlayerName(entry.name, PlusClass(classes, entry.name))))
                    r.text:SetTextColor(1, 0.82, 0)
                    if isLeader and animateWinner then
                        r.winnerGlow:Show()
                        r.winnerGlow.animation:Play()
                    end
                    if activeRoll.plusEnabled then
                        r.plus:SetText("+" .. RollPlus(activeRoll, entry))
                        r.plus:Show()
                    else
                        r.plus:Hide()
                    end
                    r.score:SetText(tostring(entry.value))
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
                                if not IsTrackedRoll(activeRoll) or currentCorpseID ~= displayedSession
                                    or lootRevision ~= displayedRevision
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
                            if selectedAction[1] == "X" then
                                r.deleteButton.tooltip = tooltip
                                r.deleteButton:SetScript("OnClick", onClick)
                                r.deleteButton:Show()
                            else
                                local button = AddActionButton("rollAction", buttonAction, 36, 22, tooltip, onClick)
                                button:SetPoint("RIGHT", r, "RIGHT", -27, 0)
                            end
                        end
                    end
                    y = y - 28
                end
                y = y - 12
            end
        end

        local activeRoll = GetActiveRoll()
        if activeRoll and not activeRoll.slot then
            AddLabel(rowsFrame, activeRoll.kind .. " — " .. activeRoll.item, y, "GameFontHighlight")
            y = y - 18
            for rank, entry in ipairs(activeRoll.rolls) do
                AddLabel(rowsFrame, string.format("%d. %s — %d", rank,
                    ColorPlayerName(entry.name, PlusClass(classes, entry.name)), entry.value), y, "GameFontHighlightSmall")
                y = y - 18
            end
        end
    end

    rowsFrame:SetHeight(math.max(1, -y + 10))
end

function EML.StartRoll(slot, kind)
    local duration = EZMasterLootDB.rollSeconds
    if not ValidRollSeconds(duration) then
        print("|cffff5555EZMasterLoot:|r Invalid roll duration. Set a valid timer in Settings.")
        return
    end
    local slotData
    for _, data in ipairs(lootSlots) do
        if data.slot == slot then slotData = data; break end
    end
    if not slotData or not currentCorpseID then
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
    rollSerial = rollSerial + 1
    currentActiveSlot = slot
    local newRoll = {
        id = rollSerial, slot = slot, item = link, kind = kind,
        session = currentCorpseID, source = slotData.source, link = slotData.link or (testMode and ItemLink(slot)),
        itemName = slotData.itemName, icon = slotData.icon, quality = slotData.quality,
        rolls = {}, started = time(), awarded = restarted and restarted.awarded or nil,
        distributed = restarted and restarted.distributed or nil,
        testMode = testMode, plusEnabled = EZMasterLootDB.plusEnabled,
        deadline = GetTime() + duration, duration = duration, lastCountdown = duration
    }
    if newRoll.source and newRoll.link then
        local matches = 0
        for _, data in ipairs(lootSlots) do
            if data.source == newRoll.source and data.link == newRoll.link then matches = matches + 1 end
        end
        for _, other in ipairs(trackedRolls) do
            if other.source == newRoll.source and other.link == newRoll.link then
                matches = matches + 1
                other.autoReattach = false
            end
        end
        newRoll.autoReattach = matches == 1
    end
    if testMode then
        newRoll.rolls = {
            {name="TestPlayerA", value=96}, {name="TestPlayerB", value=84},
            {name="TestPlayerC", value=71}, {name="TestPlayerD", value=43},
        }
        if newRoll.plusEnabled then
            for _, entry in ipairs(newRoll.rolls) do PlusRecord(entry.name) end
        end
        print("|cff33ff99EZMasterLoot TEST:|r Simulated " .. kind .. " roll. No raid message sent.")
    else
        local rules = newRoll.plusEnabled and "" or " (highest roll wins)"
        local announced = SendRollMessage(newRoll, "Roll " .. kind .. " for " .. link .. " — /roll 100" .. rules, true)
        if announced then print("|cff33ff99EZMasterLoot:|r " .. kind .. " roll started for " .. link) end
    end
    trackedRolls[#trackedRolls + 1] = newRoll
    SendRollCountdown(newRoll, duration)
    EML.Refresh()
end

local function ParseRoll(message)
    if not IsReadable(message) or type(message) ~= "string" then return nil end
    -- English system message: "Player rolls 87 (1-100)"
    local name, value = message:match("^(.+) rolls (%d+) %(%d+%-%d+%)")
    if not name then
        name, value = message:match("^(.+) rolls (%d+)")
    end
    if not name or not value then return nil end
    return name, tonumber(value)
end

local function OnSystemMessage(message)
    local activeRoll = GetActiveRoll()
    if not activeRoll then return end
    if activeRoll.finished then return end
    if GetTime() >= activeRoll.deadline then
        FinishRoll(activeRoll)
        return
    end
    local name, value = ParseRoll(message)
    if not name or not value then return end
    if value < 1 or value > 100 then return end
    name = CleanName(name)
    if rollCopies.WasAwarded(activeRoll, name) then return end
    for _, existing in ipairs(activeRoll.rolls) do
        if SameName(existing.name, name) then return end
    end
    if activeRoll.plusEnabled then PlusRecord(name) end
    table.insert(activeRoll.rolls, { name = name, value = value })
    SortRolls(activeRoll)
    EML.Refresh()
end

local ScanLoot

local function BeginLiveLootSession()
    if currentCorpseID then return end
    -- Target GUIDs can be secret; the loot-window lifetime provides the session boundary.
    lootSessionSerial = lootSessionSerial + 1
    currentCorpseID = "live" .. lootSessionSerial
    currentCorpseName = nil
    if UnitExists and UnitName then
        local exists = UnitExists("target")
        if IsReadable(exists) and exists then
            local name = UnitName("target")
            if IsReadable(name) and type(name) == "string" and name ~= "" then currentCorpseName = name end
        end
    end
end

local function EnableTestMode()
    if #trackedRolls > 0 then
        print("|cffff5555EZMasterLoot:|r Reset or distribute tracked rolls before changing modes.")
        return
    end
    CancelAwardConfirmation()
    AbandonNativeAward()
    lootRevision = lootRevision + 1
    CancelPendingAwards()
    confirmClearPlus = false
    confirmDeletePlus = nil
    testMode = true
    testPlusPlayers = {}
    ClearAllRolls()
    currentCorpseID = "EZMasterLootTest"
    currentCorpseName = nil
    currentActiveSlot = nil
    testLoot = {
        [-1] = "|cffa335ee[Thunderfury, Blessed Blade of the Windseeker]|r",
        [-2] = "|cff0070dd[Brutality Blade]|r",
        [-3] = "|cff1eff00[Fiery Core]|r",
        [-4] = "|cff1eff00[Fiery Core]|r",
    }
    lootSlots = {
        {slot=-1, icon="Interface\\Icons\\INV_Sword_39"},
        {slot=-2, icon="Interface\\Icons\\INV_Sword_25"},
        {slot=-3, icon="Interface\\Icons\\INV_Misc_Gem_Pearl_04",
            link=testLoot[-3], itemName="Fiery Core", source="EZMasterLootTest", consumable=true},
        {slot=-4, icon="Interface\\Icons\\INV_Misc_Gem_Pearl_04",
            link=testLoot[-4], itemName="Fiery Core", source="EZMasterLootTest", consumable=true},
    }
    if mainFrame then mainFrame:Show() end
    EML.Refresh()
    print("|cff33ff99EZMasterLoot TEST MODE enabled.|r Sample loot loaded; test awards never move real items.")
end

local function DisableTestMode()
    if #trackedRolls > 0 then
        print("|cffff5555EZMasterLoot:|r Reset or distribute tracked rolls before changing modes.")
        return
    end
    CancelAwardConfirmation()
    AbandonNativeAward()
    lootRevision = lootRevision + 1
    CancelPendingAwards()
    confirmClearPlus = false
    confirmDeletePlus = nil
    testMode = false
    ClearAllRolls()
    currentCorpseID = nil
    currentCorpseName = nil
    currentActiveSlot = nil
    testLoot = {}
    lootSlots = {}
    ScanLoot()
    if #lootSlots > 0 then
        BeginLiveLootSession()
        EML.Refresh()
    end
    print("|cff33ff99EZMasterLoot:|r Test mode disabled.")
end

function EML.ShowMainWindow()
    if not mainFrame then CreateMainWindow() end
    mainFrame:Show()
    EML.Refresh()
end

local function CreateMinimapButton()
    if not Minimap then
        print("|cffff5555EZMasterLoot:|r Minimap is unavailable; the minimap button could not be created.")
        return
    end
    local button = CreateFrame("Button", "EZMasterLootMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetPoint("TOPLEFT", Minimap, "TOPRIGHT", -28, -28)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button.icon = button:CreateTexture(nil, "BACKGROUND")
    button.icon:SetSize(20, 20)
    button.icon:SetPoint("TOPLEFT", 7, -5)
    button.icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_08")
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("EZMasterLoot")
        GameTooltip:AddLine("Left-click: Show addon")
        GameTooltip:AddLine("Right-click: Choose test or live mode")
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnClick", function(self, mouseButton)
        GameTooltip:Hide()
        if mouseButton == "LeftButton" then
            if self.menu then self.menu:Hide() end
            EML.ShowMainWindow()
        elseif mouseButton == "RightButton" then
            if not self.menu then
                local menu = CreateFrame("Frame", nil, UIParent)
                self.menu = menu
                menu:SetSize(176, 90)
                menu:SetPoint("TOPRIGHT", self, "BOTTOMLEFT", -2, 0)
                menu:SetFrameStrata("DIALOG")
                menu:SetClampedToScreen(true)
                menu:EnableMouse(true)
                CreateShell(menu, 26)
                local title = menu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                title:SetPoint("TOPLEFT", 10, -8)
                title:SetText("EZMasterLoot")
                menu.testButton = CreateActionButton(menu)
                menu.testButton:SetPoint("TOPLEFT", 8, -32)
                menu.liveButton = CreateActionButton(menu)
                menu.liveButton:SetPoint("TOPLEFT", 8, -60)
                menu:SetScript("OnUpdate", function(frame)
                    local down = IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")
                    if down and not frame.mouseDown and not frame:IsMouseOver() and not self:IsMouseOver() then
                        frame:Hide()
                    end
                    frame.mouseDown = down
                end)
                menu:Hide()
                EML.AddWindowFades(menu)
            end
            local menu = self.menu
            if menu:IsShown() then
                menu:Hide()
                return
            end
            ConfigureActionButton(menu.testButton, {testMode and "TEST MODE  ON" or "TEST MODE  OFF",
                nil, 1, 0.78, 0.43}, 160, 24, "Use simulated loot; no real items move", function()
                menu:Hide()
                if not testMode then EnableTestMode() end
            end)
            ConfigureActionButton(menu.liveButton, {testMode and "LIVE MODE  OFF" or "LIVE MODE  ON",
                nil, 1, 0.78, 0.43}, 160, 24, "Use live loot", function()
                menu:Hide()
                if testMode then DisableTestMode() end
            end)
            menu.mouseDown = false
            menu:Show()
        end
    end)
end

ScanLoot = function()
    if testMode then EML.Refresh(); return end
    lootSlots = {}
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
            lootSlots[#lootSlots + 1] = { slot = slot, link = ItemLink(slot), name = ItemName(slot),
                itemName = itemName, icon = icon, quality = quality, source = LootSource(slot) }
        end
    end
    for _, roll in ipairs(trackedRolls) do
        if roll.session == currentCorpseID and currentCorpseID then
            local current
            for _, data in ipairs(lootSlots) do
                if data.slot == roll.slot then current = data; break end
            end
            if not current or not SameRollItem(roll, current)
                or (roll.source and current.source and roll.source ~= current.source) then
                roll.session = nil
                attachConfirmation = nil
            end
        end
    end
    rollCopies.AfterScan()
    for _, roll in ipairs(trackedRolls) do
        if not roll.session and not roll.needsConfirmation and roll.autoReattach and roll.source and roll.link then
            local match, claims = nil, 0
            for _, other in ipairs(trackedRolls) do
                if other.source == roll.source and other.link == roll.link then claims = claims + 1 end
            end
            for _, data in ipairs(lootSlots) do
                if data.source == roll.source and data.link == roll.link and not GetActiveRollForSlot(data.slot) then
                    if match then match = false; break end
                    match = data
                end
            end
            if claims == 1 and match then AttachRoll(roll, match) end
        end
    end
    if currentActiveSlot then
        local found = false
        for _, slotData in ipairs(lootSlots) do
            if slotData.slot == currentActiveSlot then found = true; break end
        end
        if not found then currentActiveSlot = nil end
    end
    EML.Refresh()
end

local eventFrame = CreateFrame("Frame")
local lootDebug = {LOOT_READY = 0, LOOT_OPENED = 0, LOOT_SLOT_CLEARED = 0, LOOT_CLOSED = 0}
eventFrame:SetScript("OnUpdate", function()
    UpdateNativeAward()
    local expired = false
    local now = GetTime()
    for i = #EML.activeRollResults, 1, -1 do
        if now >= EML.activeRollResults[i].expires then
            table.remove(EML.activeRollResults, i)
            expired = true
        end
    end
    if expired then EML.UpdateActiveRollBar() end
    local roll = GetActiveRoll()
    if (not roll or roll.finished) and not next(pendingAwards) and not next(rollCopies.pending) then return end
    if roll and not roll.finished then
        local remaining = math.ceil(roll.deadline - now)
        if remaining <= 0 then
            FinishRoll(roll)
        elseif remaining < roll.lastCountdown then
            roll.lastCountdown = remaining
            SendRollCountdown(roll, remaining)
            EML.Refresh()
        end
        if not roll.finished and mainFrame and mainFrame:IsShown() and activeTab == "loot" then
            for i = 1, (rowsFrame.used.rollBar or 0) do
                local bar = rowsFrame.pool.rollBar[i]
                if bar.rollSession == roll then UpdateRollBar(bar, roll, now) end
            end
        end
    end
    local refresh
    for slot, award in pairs(pendingAwards) do
        if now - award.started >= 10 then
            pendingAwards[slot] = nil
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
    if refresh and mainFrame and mainFrame:IsShown() then EML.Refresh() end
end)
local events = {"PLAYER_LOGIN", "LOOT_OPENED", "LOOT_READY", "OPEN_MASTER_LOOT_LIST", "LOOT_SLOT_CLEARED", "LOOT_SLOT_CHANGED", "LOOT_CLOSED", "CHAT_MSG_SYSTEM", "GROUP_ROSTER_UPDATE", "PARTY_LOOT_METHOD_CHANGED"}
for _, event in ipairs(events) do
    local ok, err = pcall(eventFrame.RegisterEvent, eventFrame, event)
    if not ok then
        print("|cffff5555EZMasterLoot:|r Could not register " .. event .. ": " .. tostring(err))
    end
end
eventFrame:SetScript("OnEvent", function(self, event, ...)
    NativeAwardEvent(event, ...)
    if lootDebug[event] then
        lootDebug[event] = lootDebug[event] + 1
        lootDebug.lastEvent = event
    end
    if event == "PLAYER_LOGIN" then
        InitDB()
        EML.UpdateActiveRollBar()
        RegisterNativeLootMenu()
        RegisterNativeAwardTracking()
        CreateMainWindow()
        CreateSettings()
        CreateMinimapButton()
        print("|cff33ff99EZMasterLoot loaded.|r Type /ezml or /ezmasterloot to open.")
    elseif event == "LOOT_OPENED" or event == "LOOT_READY" then
        local masterLooter = not testMode and IsMasterLooter()
        lootDebug.lastOpen = {
            event = event, mode = testMode and "test" or "live",
            master = testMode and "bypassed" or tostring(masterLooter),
            slots = GetNumLootItems and GetNumLootItems() or nil,
        }
        if not testMode and not masterLooter then
            if currentCorpseID or next(pendingAwards) then
                CancelAwardConfirmation()
                lootRevision = lootRevision + 1
                CancelPendingAwards()
            end
            for _, roll in ipairs(trackedRolls) do
                if roll.session == currentCorpseID then roll.session = nil end
            end
            lootSlots, currentCorpseID, currentCorpseName, currentActiveSlot = {}, nil, nil, nil
            attachConfirmation = nil
            if mainFrame and not EZMasterLootDB.keepOpenAfterLoot then mainFrame:Hide() end
            if #trackedRolls > 0 or (mainFrame and mainFrame:IsShown()) then EML.Refresh() end
            return
        end
        
        if not testMode then BeginLiveLootSession() end
        ScanLoot()
        lootDebug.lastOpen.detected = #lootSlots
        if mainFrame and (testMode or EZMasterLootDB.showOnLoot) then mainFrame:Show() end
    elseif event == "LOOT_SLOT_CHANGED" then
        nativeLootRevision = nativeLootRevision + 1
    elseif event == "LOOT_SLOT_CLEARED" then
        local slot = ...
        if not IsReadable(slot) then
            print("|cffff5555EZMasterLoot:|r The cleared loot slot is restricted; verify the items before awarding.")
            CancelAwardConfirmation()
            lootRevision = lootRevision + 1
            CancelPendingAwards()
            for _, roll in ipairs(trackedRolls) do
                if roll.session == currentCorpseID then roll.session, roll.needsConfirmation = nil, true end
            end
            attachConfirmation = nil
            currentActiveSlot = nil
            ScanLoot()
            return
        end
        if slot then
            CancelAwardConfirmation()
            lootRevision = lootRevision + 1
            -- A lower cleared slot can renumber pending slots, so their recipients cannot be verified.
            if type(slot) == "number" then
                for pendingSlot, pending in pairs(rollCopies.pending) do
                    if pendingSlot > slot then
                        rollCopies.pending[pendingSlot] = nil
                        pendingAwards[pendingSlot] = nil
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
        local award = slot and pendingAwards[slot]
        local rollAward = slot and rollCopies.pending[slot]
        if rollAward and rollAward.corpse == currentCorpseID then
            rollCopies.pending[slot] = nil
            rollCopies.Mark(rollAward.roll, rollAward.name)
            if rollAward.history then AddHistory(rollAward.history) end
        end
        if award and award.corpse == currentCorpseID then
            pendingAwards[slot] = nil
            RecordMSAward(award.name)
        end
        rollCopies.BeforeClear(slot)
        if slot == currentActiveSlot then currentActiveSlot = nil end
        ScanLoot()
    elseif event == "LOOT_CLOSED" then
        if testMode then return end
        CancelAwardConfirmation()
        lootRevision = lootRevision + 1
        CancelPendingAwards()
        for _, roll in ipairs(trackedRolls) do
            if roll.session == currentCorpseID then roll.session = nil end
        end
        attachConfirmation = nil
        lootSlots = {}
        currentCorpseID = nil
        currentCorpseName = nil
        currentActiveSlot = nil
        if mainFrame and not EZMasterLootDB.keepOpenAfterLoot then mainFrame:Hide() end
        EML.Refresh()
    elseif event == "CHAT_MSG_SYSTEM" then
        OnSystemMessage(...)
    elseif event == "GROUP_ROSTER_UPDATE" then
        EML.groupRosterRevision = EML.groupRosterRevision + 1
        if mainFrame and mainFrame:IsShown() then EML.Refresh() end
        if settingsFrame and settingsFrame:IsShown() then
            settingsFrame.updateCharacterColors()
            settingsFrame.updateMasterLooter()
        end
    elseif event == "PARTY_LOOT_METHOD_CHANGED" then
        if settingsFrame and settingsFrame:IsShown() then settingsFrame.updateMasterLooter() end
    end
end)

SLASH_EZMASTERLOOT1 = "/ezml"
SLASH_EZMASTERLOOT2 = "/ezmasterloot"
SlashCmdList["EZMASTERLOOT"] = function(msg)
    msg = string.lower(msg or "")
    if msg == "settings" then
        EML.ToggleSettings()
    elseif msg == "test" then
        EnableTestMode()
    elseif msg == "live" then
        DisableTestMode()
    elseif msg == "history" then
        if not mainFrame then CreateMainWindow() end
        activeTab = "history"
        confirmClearPlus = false
        mainFrame:Show()
        EML.Refresh()
    elseif msg == "clear" then
        local roll = GetActiveRollForSlot(currentActiveSlot) or GetActiveRoll()
        if not roll and #trackedRolls == 1 then roll = trackedRolls[1] end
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
        print("Mode: " .. (testMode and "test" or "live") .. "; master looter: " .. tostring(IsMasterLooter()))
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
    elseif msg == "debug" then
        print("|cff33ff99EZMasterLoot DEBUG INFO:|r")
        print("Test Mode: " .. tostring(testMode))
        local activeRoll = GetActiveRoll()
        print("Active Roll: " .. tostring(activeRoll and activeRoll.item or "None"))
        print("Loot Slots: " .. #lootSlots)
        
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
        if #lootSlots > 0 then
            local testSlot = lootSlots[1].slot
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
        for _, slotData in ipairs(lootSlots) do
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

if EllesmereUI and EllesmereUI.RegisterSkin then
    EllesmereUI.RegisterSkin("EZMasterLoot", function(S)
        skinAPI = S
        if EML.ApplyNativeAssignSkin then EML.ApplyNativeAssignSkin(S) end
        
        if mainFrame then
            ApplyShellSkin(mainFrame)
            mainFrame.closeButton.text:Hide()
            S.CloseButton(mainFrame.closeButton)
            if mainFrame.lootRulesEdit then S.EditBox(mainFrame.lootRulesEdit) end
            if mainFrame.discordLinkEdit then S.EditBox(mainFrame.discordLinkEdit) end
            for _, child in ipairs({mainFrame:GetChildren()}) do
                if child:GetObjectType() == "Button" and child ~= mainFrame.closeButton
                    and child ~= mainFrame.resizeGrip and not child.ezMasterLootHeaderButton then
                    S.Button(child)
                end
            end
            if rowsFrame and rowsFrame.pool and rowsFrame.pool.button then
                for _, button in ipairs(rowsFrame.pool.button) do S.Button(button) end
            end
        end
        if settingsFrame then
            ApplyShellSkin(settingsFrame)
            settingsFrame.closeButton.text:Hide()
            S.CloseButton(settingsFrame.closeButton)
        end
    end)
end
