-- Shared loot state, raid records and +1 counts.
local _, EML = ...
local S = EML.private
local CleanName, IsReadable = S.CleanName, S.IsReadable
local RosterClasses, PlayerClass, ColorPlayerName = S.RosterClasses, S.PlayerClass, S.ColorPlayerName

S.testMode = false
EML.testPlayers = {
    {name = "Aldric", class = "WARRIOR", value = 96},
    {name = "Brenna", class = "DRUID", value = 84},
    {name = "Corvin", class = "ROGUE", value = 71},
    {name = "Dahlia", class = "MAGE", value = 43},
}
S.testLoot = {}
S.testPlusPlayers = {}
S.currentCorpseID, S.lootSessionSerial = nil, 0
S.pendingAwards = {}
local nativeAward = {registered = false}
local rollCopies = {pending = {}}

EML.raid = {}

function EML.raid.Capture()
    return {simulated = S.testMode, raid = not S.testMode and EML.raid.active or nil,
        unresolved = not S.testMode and EML.raid.zone and not EML.raid.active}
end

function EML.raid.Players(context)
    if context then
        if context.simulated then return S.testPlusPlayers end
        if context.raid then return context.raid.plusPlayers end
        return EZMasterLootDB.plusPlayers
    end
    if S.testMode then return S.testPlusPlayers end
    return EML.raid.active and EML.raid.active.plusPlayers or EZMasterLootDB.plusPlayers
end

-- The history tables behind the open view. With no raid open (Global), that is all of them.
function EML.raid.Sources()
    if EML.raid.selected then return {EML.raid.selected.history} end
    local sources = {EZMasterLootDB.history}
    for _, raid in ipairs(EZMasterLootDB.raids) do sources[#sources + 1] = raid.history end
    return sources
end

function EML.raid.History()
    if EML.raid.selected then return EML.raid.selected.history end
    local sources, all, heads = EML.raid.Sources(), {}, {}
    while true do
        local newest, from
        for i, source in ipairs(sources) do
            local entry = source[heads[i] or 1]
            -- Older awards have no "at" and only a year-less time string.
            if entry and (not newest or (entry.at or 0) > (newest.at or 0) or ((entry.at or 0) == (newest.at or 0)
                and tostring(entry.time or "") > tostring(newest.time or ""))) then
                newest, from = entry, i
            end
        end
        if not newest then return all end
        all[#all + 1] = newest
        heads[from] = (heads[from] or 1) + 1
    end
end

function EML.raid.RecordRoster()
    local raid = not S.testMode and EML.raid.active
    if not raid then return end
    for _, player in ipairs(RosterClasses().roster) do
        local name = CleanName(player.name)
        local key = string.lower(name)
        local saved = raid.participants[key]
        if not saved then
            saved = {name = name}
            raid.participants[key] = saved
        end
        if player.class then saved.class = player.class end
    end
end

function EML.raid.Matches(raid, zone)
    if not zone or zone.invalid or raid.difficulty ~= zone.difficulty then return false end
    if raid.instanceID and zone.instanceID then return raid.instanceID == zone.instanceID end
    return raid.name == zone.name
end

function EML.raid.SetActive(raid)
    if EML.raid.active ~= raid then
        EML.raid.active = raid
        if raid then EML.raid.selected = raid end
    end
    if raid then EML.raid.awaitingChoice, EML.raid.promptRequested, EML.raid.waitingSince = nil, nil, nil end
    EML.raid.RecordRoster()
end

function EML.raid.Notice(message)
    if EML.raid.lastNotice ~= message then
        EML.raid.lastNotice = message
        print("|cffffcc66EZMasterLoot:|r " .. message)
    end
end

function EML.raid.FindMatching(unlinkedOnly)
    for _, raid in ipairs(EZMasterLootDB.raids) do
        if (not unlinkedOnly or not raid.lockout) and EML.raid.Matches(raid, EML.raid.zone) then
            return raid
        end
    end
end

function EML.raid.Ask(message)
    EML.raid.waitingSince = nil
    if not EML.raid.awaitingChoice then
        EML.raid.selected = EML.raid.FindMatching(true) or EML.raid.FindMatching()
        EML.raid.awaitingChoice, EML.raid.promptRequested = true, true
    end
    EML.raid.Notice(message)
end

function EML.raid.UpdateLocation()
    if type(GetInstanceInfo) ~= "function" then return end
    local name, kind, difficulty, _, _, _, _, instanceID = GetInstanceInfo()
    if not IsReadable(kind) or type(kind) ~= "string" then
        EML.raid.zone, EML.raid.lockout = {invalid = true}, nil
        EML.raid.SetActive(nil)
        EML.raid.awaitingChoice, EML.raid.promptRequested, EML.raid.waitingSince = nil, nil, nil
        EML.raid.Notice("The current instance is unavailable. Wait for it to load before rolling.")
        return
    end
    if kind ~= "raid" then
        EML.raid.zone, EML.raid.lockout = nil, nil
        EML.raid.SetActive(nil)
        EML.raid.awaitingChoice, EML.raid.promptRequested, EML.raid.waitingSince = nil, nil, nil
        EML.raid.lastNotice = nil
        return
    end
    if not IsReadable(name) or type(name) ~= "string" or name == ""
        or not IsReadable(difficulty) or type(difficulty) ~= "number" or difficulty < 0
        or difficulty > 9007199254740991 or difficulty ~= math.floor(difficulty) then
        EML.raid.zone, EML.raid.lockout = {invalid = true}, nil
        EML.raid.SetActive(nil)
        EML.raid.awaitingChoice, EML.raid.promptRequested, EML.raid.waitingSince = nil, nil, nil
        EML.raid.Notice("Raid instance information is unavailable. Wait for it to load before rolling.")
        return
    end
    if not IsReadable(instanceID) or type(instanceID) ~= "number" or instanceID <= 0 then instanceID = nil end
    -- The client briefly reports difficulty 0 while a raid is loading.
    if difficulty == 0 then
        local current = EML.raid.zone
        if current and not current.invalid and current.name == name and current.instanceID == instanceID then return end
        EML.raid.zone, EML.raid.lockout = {invalid = true, retryAt = GetTime() + 1}, nil
        EML.raid.SetActive(nil)
        EML.raid.awaitingChoice, EML.raid.promptRequested, EML.raid.waitingSince = nil, nil, nil
        return
    end
    local zone = {name = name, difficulty = difficulty, instanceID = instanceID}
    if not EML.raid.Matches(EML.raid.zone or {}, zone) then
        EML.raid.zone, EML.raid.lockout = zone, nil
        EML.raid.SetActive(nil)
        EML.raid.awaitingChoice, EML.raid.promptRequested, EML.raid.waitingSince = nil, nil, nil
        EML.raid.lastNotice = nil
    elseif not EML.raid.zone.instanceID and zone.instanceID then
        EML.raid.zone.instanceID = zone.instanceID
        if EML.raid.active and not EML.raid.active.instanceID then
            EML.raid.active.instanceID = zone.instanceID
        end
    end
    if not S.testMode and not EML.raid.active and not EML.raid.FindMatching() then
        EML.raid.New()
    end
    if type(RequestRaidInfo) == "function" then
        if not S.testMode and not EML.raid.active and not EML.raid.awaitingChoice and not EML.raid.waitingSince then
            EML.raid.waitingSince = GetTime()
        end
        RequestRaidInfo()
    elseif not S.testMode then
        if EML.raid.active then
            EML.raid.Notice("Raid lockout information is unavailable; verify the active raid record.")
        else
            EML.raid.Ask("Raid lockout information is unavailable. Choose a record in History or start a new one.")
        end
    end
end

function EML.raid.New()
    local zone = EML.raid.zone
    if not zone or zone.invalid then
        print("|cffff5555EZMasterLoot:|r Enter a raid instance and wait for it to load before starting a record.")
        return false
    end
    EZMasterLootDB.raidNextID = EZMasterLootDB.raidNextID + 1
    local raid = {
        id = EZMasterLootDB.raidNextID,
        name = zone.name, instanceID = zone.instanceID, difficulty = zone.difficulty,
        started = time(), label = date("%Y-%m-%d %H:%M"),
        history = {}, plusPlayers = {}, participants = {}, lockout = EML.raid.lockout,
    }
    table.insert(EZMasterLootDB.raids, 1, raid)
    if raid.lockout then EZMasterLootDB.raidSelections[raid.lockout] = raid.id end
    EML.raid.SetActive(raid)
    EML.raid.lastNotice = nil
    return true
end

function EML.raid.Use(raid)
    if not raid or not EML.raid.Matches(raid, EML.raid.zone) then
        print("|cffff5555EZMasterLoot:|r Enter the matching raid instance before resuming this record.")
        return false
    end
    local exists = false
    for _, saved in ipairs(EZMasterLootDB.raids) do
        if saved == raid then exists = true; break end
    end
    if not exists then
        print("|cffff5555EZMasterLoot:|r This raid record is no longer available.")
        return false
    end
    local lockout = EML.raid.lockout
    if lockout and raid.lockout and raid.lockout ~= lockout then
        print("|cffff5555EZMasterLoot:|r This record belongs to a different lockout. Start a new raid instead.")
        return false
    end
    if lockout then
        raid.lockout = lockout
        EZMasterLootDB.raidSelections[lockout] = raid.id
    end
    EML.raid.SetActive(raid)
    EML.raid.lastNotice = nil
    return true
end

function EML.raid.UpdateLockout()
    local zone = EML.raid.zone
    if not zone or zone.invalid then return end
    EML.raid.waitingSince = nil
    if type(GetNumSavedInstances) ~= "function" or type(GetSavedInstanceInfo) ~= "function" then
        if EML.raid.active then
            EML.raid.Notice("Raid lockout information is unavailable; verify the active raid record.")
        else
            EML.raid.Ask("Raid lockout information is unavailable. Choose a record in History or start a new one.")
        end
        return
    end
    local found, ambiguous
    local count = GetNumSavedInstances()
    if not IsReadable(count) or type(count) ~= "number" then
        if EML.raid.active then
            EML.raid.Notice("Raid lockout information is unavailable; verify the active raid record.")
        else
            EML.raid.Ask("Raid lockout information is unavailable. Choose a record in History or start a new one.")
        end
        return
    end
    for i = 1, count do
        local name, id, _, difficulty, locked, _, high, isRaid, _, _, _, _, _, instanceID = GetSavedInstanceInfo(i)
        if IsReadable(name) and IsReadable(id) and IsReadable(difficulty) and IsReadable(locked)
            and IsReadable(high) and IsReadable(isRaid) and IsReadable(instanceID)
            and locked and isRaid and type(id) == "number" and id > 0
            and id <= 9007199254740991 and id == math.floor(id)
            and (high == nil or (type(high) == "number" and high >= 0
                and high <= 9007199254740991 and high == math.floor(high)))
            and difficulty == zone.difficulty
            and ((type(instanceID) == "number" and instanceID > 0 and zone.instanceID and instanceID == zone.instanceID)
                or ((type(instanceID) ~= "number" or instanceID <= 0 or not zone.instanceID) and name == zone.name)) then
            local key = string.format("%.0f:%.0f:%.0f", difficulty, high or 0, id)
            if found and found ~= key then ambiguous = true else found = key end
        end
    end
    if ambiguous or not found then
        EML.raid.lockout = nil
        local hadLinked = EML.raid.active and EML.raid.active.lockout
        if hadLinked then EML.raid.SetActive(nil) end
        if not EML.raid.active then
            if not ambiguous and not hadLinked and not EML.raid.FindMatching() then
                EML.raid.New()
            else
                EML.raid.Ask("No unique raid lockout is available. Choose a record in History or start a new one.")
            end
        elseif ambiguous then
            EML.raid.Notice("Multiple raid lockouts are available; this raid record remains unlinked.")
        end
        return
    end
    EML.raid.lockout = found
    local active = EML.raid.active
    local savedID, saved = EZMasterLootDB.raidSelections[found], nil
    for _, raid in ipairs(EZMasterLootDB.raids) do
        if raid.id == savedID then saved = raid; break end
    end
    if saved and not EML.raid.Matches(saved, zone) then
        EML.raid.SetActive(nil)
        EML.raid.Ask("A saved lockout conflicts with another raid. Choose a record in History.")
        return
    end
    if active and active.lockout and active.lockout ~= found then
        EML.raid.SetActive(nil)
        EML.raid.Ask("The raid lockout changed. Choose a record in History.")
        return
    end
    if active and not active.lockout then
        if saved and saved ~= active then
            EML.raid.SetActive(nil)
            EML.raid.Ask("This lockout already has a raid record. Choose a record in History.")
            return
        end
        active.lockout = found
        EZMasterLootDB.raidSelections[found] = active.id
    elseif not active then
        if saved then
            EML.raid.SetActive(saved)
        elseif EML.raid.FindMatching(true) then
            EML.raid.Ask("A raid record without a lockout exists. Resume it or start a new record in History.")
            return
        else
            EML.raid.New()
        end
    end
    EML.raid.lastNotice = nil
    EML.raid.RecordRoster()
end

local function PlusPlayers(context)
    return EML.raid.Players(context)
end

local function PlusRecord(name, context)
    local clean = CleanName(name)
    local key = string.lower(clean)
    local players = PlusPlayers(context)
    if not players[key] then players[key] = {name = clean, count = 0} end
    PlayerClass(RosterClasses(), clean, players[key])
    return players[key]
end

local function PlusCount(name, context)
    local player = PlusPlayers(context)[string.lower(CleanName(name))]
    return player and player.count or 0
end

local function PlusClass(classes, name, context)
    if type(name) ~= "string" then return nil end
    local record
    if not name:find("-", 1, true) then record = PlusPlayers(context)[string.lower(name)] end
    return PlayerClass(classes, name, record, EZMasterLootDB.plusEnabled)
end

local function AddHistory(entry, context)
    local classes = RosterClasses()
    entry.class = PlayerClass(classes, entry.recipient, entry) or PlusClass(classes, entry.recipient, context)
    if context and context.simulated then entry.simulated = true end
    entry.at = time()
    local history = context and context.raid and not context.simulated and context.raid.history or EZMasterLootDB.history
    table.insert(history, 1, entry)
    if context and context.unresolved then
        EML.raid.Notice("A native award was saved outside any raid because no raid record was active. It is listed under Global.")
    end
end

local function RecordMSAward(name, context)
    local player = PlusRecord(name, context)
    player.count = player.count + 1
    print("|cff33ff99EZMasterLoot:|r " .. ColorPlayerName(player.name, PlusClass(RosterClasses(), player.name, context))
        .. " is now +" .. player.count .. ".")
end

local function CancelPendingAwards()
    local classes = RosterClasses()
    for _, award in pairs(S.pendingAwards) do
        print("|cffff5555EZMasterLoot:|r Could not confirm the MS award to "
            .. ColorPlayerName(award.name, PlusClass(classes, award.name)) .. "; history and +1 were not updated.")
    end
    for slot, award in pairs(rollCopies.pending) do
        if not S.pendingAwards[slot] then
            print("|cffff5555EZMasterLoot:|r Could not confirm the award to "
                .. ColorPlayerName(award.name, PlusClass(classes, award.name))
                .. (award.history and "; history was not updated." or "; verify the award and history."))
        end
    end
    S.pendingAwards = {}
    rollCopies.pending = {}
end

S.nativeAward, S.rollCopies = nativeAward, rollCopies
S.PlusPlayers, S.PlusRecord, S.PlusCount, S.PlusClass = PlusPlayers, PlusRecord, PlusCount, PlusClass
S.AddHistory, S.RecordMSAward, S.CancelPendingAwards = AddHistory, RecordMSAward, CancelPendingAwards
