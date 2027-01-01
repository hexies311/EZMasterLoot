-- EZMasterLoot 0.4.1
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
    minibarSeconds = 5,
    plusEnabled = true,
    sharing = true,
    recentLootLimit = 3,
    lootRules = "",
    discordLink = "",
    history = {},
    plusPlayers = {},
    raids = {},
    raidSelections = {},
    raidNextID = 0,
    windowPoint = nil,
    windowRelativePoint = nil,
    windowX = 0,
    windowY = 0,
    windowScale = 1,
    windowHeight = 460,
}

local function ValidRollSeconds(value)
    return type(value) == "number" and value >= 1 and value <= 2147483647 and value == math.floor(value)
end

local function ValidRecentLootLimit(value)
    return type(value) == "number" and value >= 1 and value <= MAX_HISTORY_ENTRIES and value == math.floor(value)
end

function EML.ValidMinibarSeconds(value)
    return type(value) == "number" and value >= 1 and value <= 60 and value == math.floor(value)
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
    if not EML.ValidMinibarSeconds(EZMasterLootDB.minibarSeconds) then
        print("|cffff5555EZMasterLoot:|r Invalid saved Minibar fade delay; using 5 seconds.")
        EZMasterLootDB.minibarSeconds = defaults.minibarSeconds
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
    local classes = {names = {}, fullNames = {}, firstNames = {}, roster = {}}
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
        classes.roster[#classes.roster + 1] = {name = name, class = class}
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
    -- Sample rollers aren't in the roster, so test mode supplies their classes.
    class = class or (EML.testClasses and EML.testClasses[key]) or (EML.demo and EML.demo.classes[key])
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
    -- Countdown ticks stay bare, as do messages the tag would push past the chat limit.
    local tag = "[EZ Loot] "
    if not message:find("^%d+s$") and #tag + #message <= 255 then message = tag .. message end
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
EML.testPlayers = {
    {name = "Aldric", class = "WARRIOR", value = 96},
    {name = "Brenna", class = "DRUID", value = 84},
    {name = "Corvin", class = "ROGUE", value = 71},
    {name = "Dahlia", class = "MAGE", value = 43},
}
local testLoot = {}
local testPlusPlayers = {}
local currentCorpseID, lootSessionSerial = nil, 0
local pendingAwards = {}
local nativeAward = {registered = false}
local rollCopies = {pending = {}}

EML.raid = {}

function EML.raid.Capture()
    return {simulated = testMode, raid = not testMode and EML.raid.active or nil,
        unresolved = not testMode and EML.raid.zone and not EML.raid.active}
end

function EML.raid.Players(context)
    if context then
        if context.simulated then return testPlusPlayers end
        if context.raid then return context.raid.plusPlayers end
        return EZMasterLootDB.plusPlayers
    end
    if testMode then return testPlusPlayers end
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
    local raid = not testMode and EML.raid.active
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
    if not testMode and not EML.raid.active and not EML.raid.FindMatching() then
        EML.raid.New()
    end
    if type(RequestRaidInfo) == "function" then
        if not testMode and not EML.raid.active and not EML.raid.awaitingChoice and not EML.raid.waitingSince then
            EML.raid.waitingSince = GetTime()
        end
        RequestRaidInfo()
    elseif not testMode then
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

local AwardItemDetails
local function GiveItemTo(slot, targetName, trackMS, roll, history)
    if not slot or not targetName then return false, "Missing loot slot or recipient." end
    local raidContext = roll and roll.raidContext or EML.raid.Capture()
    if testMode then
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
            local item, icon = AwardItemDetails(slot)
            local pending
            if trackMS then
                pending = {name = targetName, corpse = currentCorpseID, started = GetTime(), raidContext = raidContext}
                pendingAwards[slot] = pending
            end
            local rollPending
            if roll then
                rollPending = {name = targetName, corpse = currentCorpseID, started = GetTime(),
                    roll = roll, history = history, item = item, icon = icon, raidContext = raidContext}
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
AwardItemDetails = function(slot)
    for _, data in ipairs(lootSlots) do
        if data.slot == slot then return ItemName(slot), data.icon end
    end
    return ItemName(slot)
end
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

-- When the selected item leaves the loot, stay on another copy of it, otherwise take the next item.
function rollCopies.Advance(done)
    local nextSlot, copy
    for _, data in ipairs(lootSlots) do
        nextSlot = nextSlot or data.slot
        if SameRollItem(done, data) then
            if GetActiveRollForSlot(data.slot) then copy = data.slot; break end
            copy = copy or data.slot
        end
    end
    currentActiveSlot = copy or nextSlot
    attachConfirmation = nil
end

function rollCopies.TestClear(slot)
    local index
    for i, data in ipairs(lootSlots) do
        if data.slot == slot then index = i; break end
    end
    if not index then return false end
    rollCopies.BeforeClear(slot)
    local done = table.remove(lootSlots, index)
    testLoot[slot] = nil
    lootRevision = lootRevision + 1
    rollCopies.AfterScan()
    if currentActiveSlot == slot then rollCopies.Advance(done) end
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
    {"ROLL", "MS / OS", 0.50, 0.85, 0.60, function(slot)
        EML.StartRoll(slot)
    end, "Start a roll: /roll 100 for MS or /roll 99 for OS"},
    {"BANK", "Bank", 1, 0.78, 0.43, function(slot)
        local name = EZMasterLootDB.bankCharacter
        if name == "" then print("|cffff5555EZMasterLoot:|r Set a bank character in Settings first."); return end
        local item = ItemName(slot)
        local roll = rollCopies.Resolve(slot)
        local raidContext = roll and roll.raidContext or EML.raid.Capture()
        local rollHistory = SnapshotRoll(roll)
        local ok, err = GiveItemTo(slot, name, nil, roll)
        if ok then
            AddHistory({ item = item, recipient = name, method = "Bank", time = date("%m-%d %H:%M"),
                rollHistory = rollHistory }, raidContext)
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
        local raidContext = roll and roll.raidContext or EML.raid.Capture()
        local rollHistory = SnapshotRoll(roll)
        local ok, err = GiveItemTo(slot, name, nil, roll)
        if ok then
            AddHistory({ item = item, recipient = name, method = "Disenchant", time = date("%m-%d %H:%M"),
                rollHistory = rollHistory }, raidContext)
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
            item = session.item, recipient = entry.name, method = entry.kind, roll = entry.value,
            time = date("%m-%d %H:%M"), rollHistory = rollHistory
        }
        local ok, err = GiveItemTo(slot, entry.name, entry.kind == "MS" and session.plusEnabled, session, history)
        if ok then
            if testMode then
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
    elseif testMode then
        print("|cff33ff99EZMasterLoot TEST:|r " .. message .. " (no raid message sent)")
    elseif not IsInRaid or not IsInRaid() then
        print("|cffff5555EZMasterLoot:|r Join a raid to announce " .. title .. ".")
    else
        SendAnnouncement(message, "RAID")
    end
end

EML.activeRollResults = {}
EML.MEDIA = "Interface\\AddOns\\EZMasterLoot\\media\\"
EML.minibarFadeSeconds = 0.25

-- Gives a flat texture rounded corners; clients without sliced textures keep the square look.
-- SetColorTexture would replace the artwork, so it tints the art instead.
function EML.RoundTexture(texture)
    if not texture.SetTextureSliceMargins then return false end
    texture:SetTexture(EML.MEDIA .. "button.tga")
    texture:SetTextureSliceMargins(8, 8, 8, 8)
    texture:SetTextureSliceMode(0)
    texture.SetColorTexture = function(self, red, green, blue, alpha)
        self.tintAlpha = alpha or 1
        self:SetVertexColor(red, green, blue, self.tintAlpha)
    end
    return true
end

function EML.CreateFade(region, fromAlpha, toAlpha, duration)
    local group = region:CreateAnimationGroup()
    local alpha = group:CreateAnimation("Alpha")
    alpha:SetFromAlpha(fromAlpha)
    alpha:SetToAlpha(toAlpha)
    alpha:SetDuration(duration)
    alpha:SetSmoothing("OUT")
    return group
end

-- Recent awards stay in the shared state long enough to survive a retried message.
EML.sharedAwards, EML.sharedAwardCount = {}, 0

function EML.ShowAwardCard(name, simulated, requested, item, icon)
    table.insert(EML.activeRollResults, 1, {
        item = (simulated and "|cff33ff99[TEST]|r " or "") .. EML.DisplayItem(item),
        link = item,
        awarded = true,
        icon = icon,
        text = (requested and "Award requested: " or "Awarded to ")
            .. ColorPlayerName(name, PlusClass(RosterClasses(), name)),
        expires = GetTime() + EZMasterLootDB.minibarSeconds,
    })
    EML.UpdateActiveRollBar()
end

function EML.AddMinibarAwardResult(name, simulated, requested, item, icon)
    for i = #EML.sharedAwards, 1, -1 do
        if GetTime() >= EML.sharedAwards[i].expires then table.remove(EML.sharedAwards, i) end
    end
    EML.sharedAwardCount = EML.sharedAwardCount + 1
    table.insert(EML.sharedAwards, {id = EML.sharedAwardCount, name = name, simulated = simulated,
        requested = requested, item = item, icon = icon, expires = GetTime() + 60})
    EML.ShowAwardCard(name, simulated, requested, item, icon)
end

EML.escapePopups = {}

-- Escape closes every listed window at once, so unlist the main window while a popup is over it.
function EML.UpdateEscapeTargets()
    if not EML.escapeMain then return end
    local blocked, listed = false, nil
    for _, popup in ipairs(EML.escapePopups) do
        if popup:IsShown() then blocked = true end
    end
    for index, name in ipairs(UISpecialFrames) do
        if name == EML.escapeMain then listed = index end
    end
    if blocked and listed then
        table.remove(UISpecialFrames, listed)
    elseif not blocked and not listed then
        table.insert(UISpecialFrames, EML.escapeMain)
    end
end

-- Call after the frame's OnShow/OnHide scripts are set, or SetScript will drop these hooks.
function EML.CloseOnEscape(frame, isPopup)
    if not UISpecialFrames then return end
    if isPopup then
        table.insert(UISpecialFrames, frame:GetName())
        table.insert(EML.escapePopups, frame)
        frame:HookScript("OnShow", EML.UpdateEscapeTargets)
        frame:HookScript("OnHide", function()
            -- Wait a frame so the Escape press that closed the popup cannot also close the main window.
            if C_Timer then
                C_Timer.After(0, EML.UpdateEscapeTargets)
            else
                EML.UpdateEscapeTargets()
            end
        end)
    else
        EML.escapeMain = frame:GetName()
    end
    EML.UpdateEscapeTargets()
end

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
    button.hoverPolish = true
    button.highlight:SetAlpha(0)
    local function release() button.text:SetPoint("CENTER") end
    button:HookScript("OnMouseDown", function(self)
        if self:IsEnabled() then self.text:SetPoint("CENTER", 0, -1) end
    end)
    button:HookScript("OnMouseUp", release)
    button:HookScript("OnHide", function()
        release()
        button:SetScript("OnUpdate", nil)
        button.highlight:SetAlpha(0)
    end)
end

function EML.FadeHighlightOnHover(button)
    if not button.hoverPolish then return end
    local function transition(target)
        local start, started = button.highlight:GetAlpha(), GetTime()
        button:SetScript("OnUpdate", function(self)
            local fraction = math.min(1, math.max(0, (GetTime() - started) / 0.12))
            self.highlight:SetAlpha(start + (target - start) * fraction)
            if fraction == 1 then self:SetScript("OnUpdate", nil) end
        end)
    end
    button:HookScript("OnEnter", function() transition(1) end)
    button:HookScript("OnLeave", function() transition(0) end)
end

-- Amber until five seconds remain, then blending to red by three.
function EML.CountdownColor(remaining)
    local urgency = math.max(0, math.min(1, (5 - remaining) / 2))
    return 0.86 + 0.09 * urgency, 0.65 - 0.37 * urgency, 0.32 - 0.08 * urgency
end

function EML.UpdateCountdownBar(bar, roll, now, width)
    local remaining = roll.finished and 0 or math.max(0, roll.deadline - now)
    bar:SetWidth(math.max(0.01, width * math.min(1, remaining / roll.duration)))
    local red, green, blue = EML.CountdownColor(roll.finished and roll.duration or remaining)
    bar:SetColorTexture(red, green, blue, 1)
    bar:SetAlpha(remaining > 0 and remaining <= 3
        and 0.55 + 0.45 * math.abs(math.cos(remaining * math.pi)) or 1)
end

function EML.CreateMinibarSlide(row)
    local group = row:CreateAnimationGroup()
    local start = group:CreateAnimation("Translation")
    start:SetOffset(0, 10)
    start:SetDuration(0)
    start:SetOrder(1)
    local slide = group:CreateAnimation("Translation")
    slide:SetOffset(0, -10)
    slide:SetDuration(0.20)
    slide:SetSmoothing("OUT")
    slide:SetOrder(2)
    local fade = group:CreateAnimation("Alpha")
    fade:SetFromAlpha(0)
    fade:SetToAlpha(1)
    fade:SetDuration(0.20)
    fade:SetOrder(2)
    return group
end

EML.MIN_WINDOW_HEIGHT = 260

-- Dragging zooms the frame, or with heightOnly stretches it downwards.
function EML.CreateResizeGrip(frame, anchor, tooltip, save, heightOnly, dragHeight)
    local grip = CreateFrame("Button", nil, anchor or frame)
    frame.resizeGrip = grip
    grip:SetSize(18, 18)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip.icon = grip:CreateTexture(nil, "OVERLAY")
    grip.icon:SetAllPoints()
    grip.icon:SetTexture(EML.MEDIA .. "resize.tga")
    grip.icon:SetVertexColor(0.33, 0.36, 0.43)
    grip:SetScript("OnEnter", function(self)
        self.icon:SetVertexColor(1, 0.78, 0.43)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(tooltip)
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function(self)
        self.icon:SetVertexColor(0.33, 0.36, 0.43)
        GameTooltip:Hide()
    end)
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
        resizing = true
        if heightOnly then
            local startHeight = frame:GetHeight()
            local maxHeight = math.max(startHeight, top)
            -- Anchor the top edge so the window only grows downwards.
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
            grip:SetScript("OnUpdate", function()
                if not IsMouseButtonDown("LeftButton") then stopResize(); return end
                local _, y = GetCursorPosition()
                local height = startHeight + (startY - y) / (startScale * parentScale)
                frame:SetHeight(math.max(EML.MIN_WINDOW_HEIGHT, math.min(maxHeight, height)))
            end)
            return
        end
        local maxWidthScale = (UIParent:GetWidth() - left * startScale) / frame:GetWidth()
        local maxHeightScale = top * startScale / frame:GetHeight()
        local maxScale = math.min(MAX_WINDOW_SCALE, math.max(startScale, maxWidthScale),
            math.max(startScale, maxHeightScale))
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
            end
        end)
    end)
    grip:SetScript("OnMouseUp", stopResize)
    grip:SetScript("OnHide", stopResize)
    frame:HookScript("OnHide", stopResize)
    return grip
end

-- Shared card shell for the active roll and result rows.
function EML.CreateMinibarCard(row)
    row:SetHeight(40)
    row.background = row:CreateTexture(nil, "BACKGROUND")
    row.background:SetAllPoints()
    EML.RoundTexture(row.background)
    row.background:SetColorTexture(0.059, 0.063, 0.078, 0.94)
    row.panel = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    row.panel:SetPoint("TOPLEFT", 3, -3)
    row.panel:SetPoint("BOTTOMRIGHT", -3, 3)
    EML.RoundTexture(row.panel)
    row.stripe = row:CreateTexture(nil, "ARTWORK")
    row.stripe:SetPoint("TOPLEFT", 3, -3)
    row.stripe:SetPoint("BOTTOMLEFT", 3, 3)
    row.stripe:SetWidth(3)
    row.iconBorder = row:CreateTexture(nil, "BORDER")
    row.iconBorder:SetSize(28, 28)
    row.iconBorder:SetPoint("TOPLEFT", 9, -6)
    EML.RoundTexture(row.iconBorder)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(24, 24)
    row.icon:SetPoint("CENTER", row.iconBorder, "CENTER", 0, 0)
    row.item = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.item:SetPoint("TOPLEFT", 42, -6)
    row.item:SetJustifyH("LEFT")
    row.item:SetWordWrap(false)
    row:EnableMouse(true)
    row:SetScript("OnEnter", function(self)
        self.hovered = true
        EML.ShowMinibarTooltip(self)
    end)
    local function leave(self)
        if not self.hovered then return end
        self.hovered = false
        GameTooltip:Hide()
    end
    row:SetScript("OnLeave", leave)
    row:SetScript("OnHide", leave)
end

function EML.ShowMinibarTooltip(row)
    if not row.link then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if row.link:find("|Hitem:", 1, true) and GameTooltip.SetHyperlink then
        GameTooltip:SetHyperlink(row.link)
    else
        GameTooltip:SetText(row.link)
    end
    GameTooltip:Show()
end

function EML.StyleMinibarCard(row, item, awarded)
    -- A card can take on another item while the pointer is still over it.
    if row.link ~= item then
        row.link = item
        if row.hovered then EML.ShowMinibarTooltip(row) end
    end
    local red, green, blue = ItemAccent(item)
    row.stripe:SetColorTexture(red, green, blue, 1)
    row.iconBorder:SetColorTexture(red, green, blue, 1)
    if awarded then
        row.panel:SetColorTexture(0.18, 0.165, 0.133, 0.96)
    else
        row.panel:SetColorTexture(0.118, 0.122, 0.145, 0.96)
    end
end

function EML.UpdateActiveRollBar()
    local frame = EML.activeRollBar
    local enabled = EZMasterLootDB.showActiveRollBar
    if mainFrame then
        mainFrame.closeButton.icon:SetTexture(EML.MEDIA .. (enabled and "collapse.tga" or "close.tga"))
    end
    -- The full window is the expanded Minibar, so the bar rests while it is open.
    if not enabled or (mainFrame and mainFrame:IsShown()) then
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
        EML.RoundTexture(background)
        background:SetColorTexture(0.059, 0.063, 0.078, 0.94)
        local title = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        frame.title = title
        title:SetPoint("LEFT", 24, 0)
        title:SetWidth(115)
        title:SetJustifyH("LEFT")
        title:SetText("|cffffc66dEZ|rMasterLoot")
        local function addShortcut(name, offset, texture, tooltip, action)
            local button = CreateFrame("Button", nil, header)
            frame[name] = button
            button:SetSize(20, 20)
            button:SetPoint("RIGHT", header, "RIGHT", offset, 0)
            button.key = button:CreateTexture(nil, "BACKGROUND")
            button.key:SetAllPoints()
            EML.RoundTexture(button.key)
            button.key:SetColorTexture(0.165, 0.18, 0.215, 1)
            button.icon = button:CreateTexture(nil, "ARTWORK")
            button.icon:SetSize(14, 14)
            button.icon:SetPoint("CENTER")
            button.icon:SetTexture(texture)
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
                GameTooltip:Hide()
                action()
            end)
        end
        addShortcut("rulesButton", -88, "Interface\\AddOns\\EZMasterLoot\\media\\megaphone.tga",
            "Announce loot rules in raid chat", function() EML.AnnounceInfo("lootRules", "loot rules") end)
        addShortcut("discordButton", -66, "Interface\\AddOns\\EZMasterLoot\\media\\discord.tga",
            "Announce Discord link in raid chat",
            function() EML.AnnounceInfo("discordLink", "the Discord link") end)
        addShortcut("settingsButton", -44, "Interface\\AddOns\\EZMasterLoot\\media\\settings.tga",
            "Settings", function() EML.ToggleSettings() end)
        addShortcut("openButton", -22, "Interface\\AddOns\\EZMasterLoot\\media\\expand.tga",
            "Expand EZMasterLoot", function() EML.ExpandMinibar() end)
        frame.liveDot = EML.AddLiveDot(header, "LEFT", 4, 0)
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
        end, false, frame:GetWidth())

        local row = CreateFrame("Frame", nil, frame)
        frame.row = row
        row.slideIn = EML.CreateMinibarSlide(row)
        row.fadeOut = EML.CreateFade(row, 1, 0, EML.minibarFadeSeconds)
        row.fadeOut:SetToFinalAlpha(true)
        row:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -3)
        row:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -3)
        EML.CreateMinibarCard(row)
        row.item:SetWidth(166)
        row.timer = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        row.timer:SetPoint("TOPRIGHT", -9, -9)
        row.specBox = row:CreateTexture(nil, "BORDER")
        row.specBox:SetSize(22, 13)
        row.specBox:SetPoint("BOTTOMLEFT", 42, 7)
        EML.RoundTexture(row.specBox)
        row.specBox:SetColorTexture(0.055, 0.06, 0.075, 1)
        row.spec = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.spec:SetPoint("CENTER", row.specBox, "CENTER", 0, 0)
        row.leader = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.leader:SetJustifyH("LEFT")
        row.leader:SetWordWrap(false)
        row.leader:SetTextColor(0.55, 0.58, 0.64)
        row.progressTrack = row:CreateTexture(nil, "BORDER")
        row.progressTrack:SetPoint("BOTTOMLEFT", 42, 4)
        row.progressTrack:SetSize(200, 2)
        row.progressTrack:SetColorTexture(0.2, 0.22, 0.27, 1)
        row.progress = row:CreateTexture(nil, "ARTWORK")
        row.progress:SetPoint("BOTTOMLEFT", 42, 4)
        row.progress:SetSize(200, 2)
        frame.resultRows = {}
        EML.AddWindowFades(frame)
        frame:Hide()
    end
    local wasShown = frame:IsShown()
    frame:Show()
    local viewing = EML.Sync and EML.Sync.Active()
    -- Announcing the rules or Discord link is the loot master's job.
    for _, button in ipairs({frame.rulesButton, frame.discordButton}) do
        if viewing then button:Hide() else button:Show() end
    end
    local roll
    if EML.demo then
        roll = EML.demo.roll
    elseif viewing then
        roll = EML.MirrorActiveRoll()
    end
    roll = roll or GetActiveRoll()
    local count = 0
    if roll then
        if frame.row.fadeUntil then
            frame.row.fadeOut:Stop()
            frame.row.fadeUntil = nil
            frame.row:SetAlpha(1)
        end
        local leader, ties = rollCopies.Leader(roll)
        frame.row.icon:SetTexture(roll.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        EML.UpdateCountdownBar(frame.row.progress, roll, GetTime(), 200)
        frame.row.item:SetText((roll.demo and "|cff33ff99[DEMO]|r " or roll.testMode and "|cff33ff99[TEST]|r " or "")
            .. EML.DisplayItem(roll.item))
        EML.StyleMinibarCard(frame.row, roll.item)
        frame.row.timer:SetText(tostring(math.max(0, math.ceil(roll.deadline - GetTime()))))
        frame.row.timer:SetTextColor(EML.CountdownColor(roll.finished and roll.duration
            or math.ceil(roll.deadline - GetTime())))
        local kind
        if roll.trackingInterrupted then
            frame.row.leader:SetText("|cffff7777Tracking interrupted - verify rolls|r")
        elseif ties > 1 then
            frame.row.leader:SetText("Tied lead (" .. ties .. ")  -  " .. leader.value)
        elseif leader then
            kind = leader.kind
            frame.row.leader:SetText(ColorPlayerName(leader.name, PlusClass(RosterClasses(), leader.name))
                .. "  |cffffffff" .. leader.value .. "|r")
        elseif roll.awarded then
            frame.row.leader:SetText("All rollers awarded")
        else
            frame.row.leader:SetText("Waiting for rolls")
        end
        frame.row.leader:ClearAllPoints()
        frame.row.leader:SetPoint("BOTTOMLEFT", kind and 69 or 42, 8)
        frame.row.leader:SetWidth(kind and 143 or 170)
        if kind then
            frame.row.spec:SetText(kind)
            if kind == "MS" then
                frame.row.spec:SetTextColor(0.50, 0.85, 0.60)
            else
                frame.row.spec:SetTextColor(0.53, 0.73, 0.93)
            end
            frame.row.spec:Show()
            frame.row.specBox:Show()
        else
            frame.row.spec:Hide()
            frame.row.specBox:Hide()
        end
        frame.row:Show()
        if frame.row.rollSession ~= roll then
            frame.row.rollSession = roll
            frame.row.slideIn:Stop()
            frame.row:SetAlpha(1)
            frame.row.slideIn:Play()
        end
        count = 1
    else
        local row = frame.row
        if row.rollSession and not row.rollSession.finished and wasShown and not row.fadeUntil then
            row.slideIn:Stop()
            row.fadeUntil = GetTime() + EML.minibarFadeSeconds
            row.fadeOut:Play()
        end
        row.rollSession = nil
        if row.fadeUntil and wasShown and GetTime() < row.fadeUntil then
            count = 1
        else
            row.fadeUntil = nil
            row.slideIn:Stop()
            row:Hide()
            row.fadeOut:Stop()
        end
    end
    local presentResults = {}
    for _, result in ipairs(EML.activeRollResults) do presentResults[result] = true end
    for i, result in ipairs(EML.activeRollResults) do
        local rowIndex
        for j = i, #frame.resultRows do
            if frame.resultRows[j].result == result then rowIndex = j; break end
        end
        if not rowIndex then
            for j = i, #frame.resultRows do
                if not presentResults[frame.resultRows[j].result] then rowIndex = j; break end
            end
        end
        local row
        if rowIndex then
            row = table.remove(frame.resultRows, rowIndex)
            table.insert(frame.resultRows, i, row)
        end
        if not row then
            row = CreateFrame("Frame", nil, frame)
            table.insert(frame.resultRows, i, row)
            row.slideIn = EML.CreateMinibarSlide(row)
            row.fadeOut = EML.CreateFade(row, 1, 0, EML.minibarFadeSeconds)
            row.fadeOut:SetToFinalAlpha(true)
            EML.CreateMinibarCard(row)
            row.item:SetWidth(178)
            row.winner = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.winner:SetPoint("BOTTOMLEFT", 42, 7)
            row.winner:SetWidth(178)
            row.winner:SetJustifyH("LEFT")
            row.winner:SetWordWrap(false)
            row.winner:SetTextColor(0.55, 0.58, 0.64)
            row.check = row:CreateTexture(nil, "ARTWORK")
            row.check:SetSize(16, 16)
            row.check:SetPoint("RIGHT", -11, 0)
            row.check:SetTexture(EML.MEDIA .. "check.tga")
            row.check:SetVertexColor(0.50, 0.85, 0.60)
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", frame.header, "BOTTOMLEFT", 0, -3 - count * 43)
        row:SetPoint("TOPRIGHT", frame.header, "BOTTOMRIGHT", 0, -3 - count * 43)
        row.icon:SetTexture(result.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        row.item:SetText(result.item)
        row.winner:SetText(result.text)
        EML.StyleMinibarCard(row, result.link, result.awarded)
        if result.awarded then row.check:Show() else row.check:Hide() end
        if row.result ~= result then
            row.slideIn:Stop()
            row.fadeOut:Stop()
            row:SetAlpha(1)
            row.result = result
            row.fadingResult = nil
            row:Show()
            if not result.shownInMinibar then
                result.shownInMinibar = true
                row.slideIn:Play()
            end
        else
            row:Show()
        end
        if result.fadeUntil and row.fadingResult ~= result then
            row.slideIn:Stop()
            row.fadingResult = result
            row.fadeOut:Play()
        end
        count = count + 1
    end
    for i = #EML.activeRollResults + 1, #frame.resultRows do
        local row = frame.resultRows[i]
        row.slideIn:Stop()
        row.result = nil
        row.fadingResult = nil
        row:Hide()
        row.fadeOut:Stop()
    end
    frame:SetHeight(24 + count * 43)
end

function EML.ClearFadingMinibarItem()
    local frame = EML.activeRollBar
    if frame and frame.row.fadeUntil then
        frame.row.fadeUntil = nil
        frame.row:Hide()
        frame.row.fadeOut:Stop()
        EML.UpdateActiveRollBar()
    end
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
            name = entry.name, value = entry.value, kind = entry.kind,
            plus = session.plusEnabled and entry.kind == "MS" and RollPlus(session, entry) or nil,
            class = PlusClass(classes, entry.name, session.raidContext)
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
        for _, entry in ipairs(session.rolls) do
            if entry.kind == "MS" then entry.finalPlus = PlusCount(entry.name, session.raidContext) end
        end
    end
    session.finished = true
    session.finishedAt = GetTime()
    SortRolls(session)
    local prefix = "MS/OS roll for " .. session.item .. " is over: "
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
            message = prefix .. leader.kind .. " " .. leader.name .. " wins with a roll of " .. leader.value .. "."
            result = "|cff80e699Winner:|r [" .. leader.kind .. "] " .. colored[1] .. " (" .. leader.value .. ")"
        else
            local names = {}
            for i = 1, math.min(3, #tied) do names[#names + 1] = tied[i] end
            local others = #tied > 3 and (" and " .. (#tied - 3) .. " others") or ""
            message = prefix .. leader.kind .. " " .. table.concat(names, ", ") .. others .. " tied with a roll of "
                .. leader.value .. "; reroll."
            result = "|cffffc66dTie:|r [" .. leader.kind .. "] " .. table.concat(colored, ", ") .. others
                .. " (" .. leader.value .. ")"
        end
    end
    if session.trackingInterrupted then
        message = message .. " Tracking was interrupted; verify rolls manually."
        result = "|cffff7777Verify:|r " .. result
    end
    local bar = EML.activeRollBar
    table.insert(EML.activeRollResults, 1, {
        item = (session.testMode and "|cff33ff99[TEST]|r " or "") .. EML.DisplayItem(session.item),
        link = session.item,
        icon = session.icon, text = result, expires = GetTime() + EZMasterLootDB.minibarSeconds,
        shownInMinibar = bar and bar:IsShown() and bar.row:IsShown() and bar.row.rollSession == session
    })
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
    frame.shellBackground:SetColorTexture(0.071, 0.075, 0.09, 1)
    frame.header = frame:CreateTexture(nil, "ARTWORK", nil, 1)
    frame.header:SetPoint("TOPLEFT", 1, -1)
    frame.header:SetPoint("TOPRIGHT", -1, -1)
    frame.header:SetHeight(headerHeight)
    frame.header:SetColorTexture(0.071, 0.075, 0.09, 1)
    frame.accent = frame:CreateTexture(nil, "ARTWORK", nil, 2)
    frame.accent:SetPoint("TOPLEFT", 1, -headerHeight - 1)
    frame.accent:SetPoint("TOPRIGHT", -1, -headerHeight - 1)
    frame.accent:SetHeight(1)
    frame.accent:SetColorTexture(0.165, 0.18, 0.215, 1)
    frame.borders = {}
    for _, edge in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
        local border = frame:CreateTexture(nil, "OVERLAY")
        border:SetColorTexture(0.165, 0.18, 0.215, 1)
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
    if frame.header.SetTextureSliceMargins then
        -- The rounded artwork replaces the square header and edges, which remain for older clients.
        frame.header:SetAlpha(0)
        frame.accent:SetAlpha(0)
        for _, border in ipairs(frame.borders) do border:SetAlpha(0) end
        local function slice(texture, file, red, green, blue, alpha)
            texture:SetTexture(EML.MEDIA .. file)
            texture:SetTextureSliceMargins(20, 20, 20, 20)
            texture:SetTextureSliceMode(0)
            texture:SetVertexColor(red, green, blue, alpha)
        end
        slice(frame.shellBackground, "panel.tga", 0.071, 0.075, 0.09, 1)
        frame.shellBorder = frame:CreateTexture(nil, "OVERLAY")
        frame.shellBorder:SetAllPoints()
        slice(frame.shellBorder, "panelline.tga", 0.208, 0.227, 0.278, 1)

        frame.shadow = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
        frame.shadow:SetPoint("TOPLEFT", -14, 14)
        frame.shadow:SetPoint("BOTTOMRIGHT", 14, -14)
        frame.shadow:SetTexture(EML.MEDIA .. "panelshadow.tga")
        frame.shadow:SetTextureSliceMargins(32, 32, 32, 32)
        frame.shadow:SetTextureSliceMode(0)
        frame.shadow:SetVertexColor(0, 0, 0, 1)
    end
end

-- Rounded frame shared by the header icon buttons; turns gold on hover.
function EML.AddIconChip(button, file, iconSize)
    button.border = button:CreateTexture(nil, "BACKGROUND")
    button.border:SetAllPoints()
    EML.RoundTexture(button.border)
    button.background = button:CreateTexture(nil, "BACKGROUND", nil, 1)
    button.background:SetPoint("TOPLEFT", 1, -1)
    button.background:SetPoint("BOTTOMRIGHT", -1, 1)
    EML.RoundTexture(button.background)
    button.icon = button:CreateTexture(nil, "OVERLAY")
    button.icon:SetSize(iconSize, iconSize)
    button.icon:SetPoint("CENTER")
    button.icon:SetTexture(EML.MEDIA .. file)
    local function paint(hovered)
        if hovered then
            button.border:SetColorTexture(0.86, 0.65, 0.32, 1)
            button.background:SetColorTexture(0.227, 0.188, 0.133, 1)
            button.icon:SetVertexColor(1, 0.78, 0.43)
        else
            button.border:SetColorTexture(0.208, 0.227, 0.278, 1)
            button.background:SetColorTexture(0.11, 0.118, 0.149, 1)
            button.icon:SetVertexColor(0.72, 0.74, 0.79)
        end
    end
    paint(false)
    button:SetScript("OnEnter", function() paint(true) end)
    button:SetScript("OnLeave", function() paint(false) end)
    return paint
end

local function CreateCloseButton(frame)
    local close = CreateFrame("Button", nil, frame)
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -8, -6)
    local paint = EML.AddIconChip(close, "close.tga", 14)
    close:SetScript("OnClick", function()
        paint(false)
        EML.FadeOut(frame)
    end)
    return close
end

local function CreateHeaderButton(parent, text, width, height)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    button.ezMasterLootHeaderButton = true
    button.background = button:CreateTexture(nil, "BACKGROUND")
    button.background:SetAllPoints()
    button.background:SetColorTexture(0, 0, 0, 0)
    button.highlight = button:CreateTexture(nil, "ARTWORK", nil, 2)
    button.highlight:SetAllPoints()
    button.highlight:SetColorTexture(1, 1, 1, 0.05)
    button.pressed = button:CreateTexture(nil, "ARTWORK", nil, 3)
    button.pressed:SetAllPoints()
    button.pressed:SetColorTexture(1, 1, 1, 0.08)
    button:SetPushedTexture(button.pressed)
    button.text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    button.text:SetPoint("CENTER")
    button.text:SetText(text)
    button.text:SetTextColor(0.72, 0.75, 0.80)
    button.indicator = button:CreateTexture(nil, "OVERLAY")
    button.indicator:SetPoint("BOTTOMLEFT", 0, 0)
    button.indicator:SetPoint("BOTTOMRIGHT", 0, 0)
    button.indicator:SetHeight(2)
    button.indicator:SetColorTexture(0.86, 0.65, 0.32, 1)
    button.indicator:Hide()
    if EML.RoundTexture(button.background) then
        EML.RoundTexture(button.highlight)
        EML.RoundTexture(button.pressed)
        button.background:SetColorTexture(0, 0, 0, 0)
        button.highlight:SetColorTexture(1, 1, 1, 0.05)
        button.pressed:SetColorTexture(1, 1, 1, 0.08)
    end
    EML.AddPressFeedback(button)
    EML.FadeHighlightOnHover(button)
    return button
end

local function SetHeaderTabSelected(button, selected)
    if selected then
        button.text:SetTextColor(1, 0.78, 0.43)
        button.indicator:Show()
    else
        button.text:SetTextColor(0.55, 0.58, 0.65)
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
    -- A slim rounded pill with no track, hidden when there is nothing to scroll.
    scroll.scrollBarHideable = true
    for _, region in ipairs({bar:GetRegions()}) do
        if region ~= thumb then region:Hide() end
    end
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 2, -2)
    bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 2, 16)
    bar:SetWidth(8)
    thumb:SetSize(5, 40)
    EML.RoundTexture(thumb)
    thumb:SetColorTexture(0.27, 0.29, 0.35, 1)
    for _, button in ipairs({up, down}) do
        button:EnableMouse(false)
        button:HookScript("OnShow", function(self) self:Hide() end)
        button:Hide()
    end
end

local function CreateMainWindow()
    if mainFrame then return end
    mainFrame = CreateFrame("Frame", "EZMasterLootFrame", UIParent)
    local height = EZMasterLootDB.windowHeight
    if type(height) ~= "number" or height ~= height then
        print("|cffff5555EZMasterLoot:|r Invalid saved window height; using the default.")
        height = 460
    end
    mainFrame:SetSize(353, math.max(EML.MIN_WINDOW_HEIGHT, math.min(2000, height)))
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
        confirmDeletePlus, EML.raid.plusMenu = nil, nil
    end)
    local scale = EZMasterLootDB.windowScale
    if type(scale) ~= "number" or scale ~= scale then
        print("|cffff5555EZMasterLoot:|r Invalid saved window scale; using the default.")
        scale = 1
    end
    mainFrame:SetScale(math.max(MIN_WINDOW_SCALE, math.min(MAX_WINDOW_SCALE, scale)))
    CreateShell(mainFrame, 66)

    mainFrame.title = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    mainFrame.title:SetPoint("TOPLEFT", 32, -11)
    mainFrame.title:SetWidth(150)
    mainFrame.title:SetJustifyH("LEFT")
    mainFrame.title:SetText("|cffffc66dEZ|rMasterLoot")

    mainFrame.closeButton = CreateCloseButton(mainFrame)
    mainFrame.closeButton:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(EZMasterLootDB.showActiveRollBar and "Minimize to Minibar" or "Close")
        GameTooltip:Show()
    end)
    mainFrame.closeButton:HookScript("OnLeave", function() GameTooltip:Hide() end)
    mainFrame.closeButton:HookScript("OnClick", function() GameTooltip:Hide() end)
    mainFrame.closeButton:ClearAllPoints()
    mainFrame.closeButton:SetPoint("TOPRIGHT", -12, -8)
    mainFrame:SetClampedToScreen(true)
    
    local settings = CreateFrame("Button", nil, mainFrame)
    mainFrame.settingsButton = settings
    settings:SetSize(22, 22)
    settings:SetPoint("TOPRIGHT", mainFrame, "TOPRIGHT", -40, -8)
    EML.AddIconChip(settings, "settings.tga", 14)
    settings:SetScript("OnClick", function() EML.ToggleSettings() end)
    mainFrame.liveDot = EML.AddLiveDot(mainFrame, "TOPLEFT", 10, -10)
    
    local lootTab = CreateHeaderButton(mainFrame, "Loot", 80, 24)
    mainFrame.lootTab = lootTab
    lootTab:SetPoint("TOPLEFT", 12, -40)
    lootTab:SetScript("OnClick", function()
        CancelAwardConfirmation()
        activeTab = "loot"
        confirmClearPlus = false
        EML.Refresh()
    end)
    
    local historyTab = CreateHeaderButton(mainFrame, "History", 79, 24)
    mainFrame.historyTab = historyTab
    historyTab:SetPoint("LEFT", lootTab, "RIGHT", 4, 0)
    historyTab:SetScript("OnClick", function()
        CancelAwardConfirmation()
        activeTab = "history"
        confirmClearPlus = false
        EML.raid.OpenHistory()
        EML.Refresh()
    end)

    local plusTab = CreateHeaderButton(mainFrame, "Standings", 79, 24)
    mainFrame.plusTab = plusTab
    plusTab:SetPoint("LEFT", historyTab, "RIGHT", 4, 0)
    plusTab:SetScript("OnClick", function()
        CancelAwardConfirmation()
        activeTab = "plus"
        confirmClearPlus = false
        EML.Refresh()
    end)
    local rulesTab = CreateHeaderButton(mainFrame, "Rules", 79, 24)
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
    scroll:SetPoint("BOTTOMRIGHT", -12, 12)
    StyleScrollBar(scroll)
    rowsFrame = CreateFrame("Frame", nil, scroll)
    rowsFrame:SetSize(329, 1)
    scroll:SetScrollChild(rowsFrame)

    EML.CreateResizeGrip(mainFrame, nil, "Drag to change the window height", function(frame)
        EZMasterLootDB.windowHeight = frame:GetHeight()
        SaveWindowPosition(frame)
    end, true)
    -- Tucked inside the rounded corner.
    mainFrame.resizeGrip:SetSize(14, 14)
    mainFrame.resizeGrip:ClearAllPoints()
    mainFrame.resizeGrip:SetPoint("BOTTOMRIGHT", -5, 5)

    if settingsFrame then settingsFrame:SetFrameStrata("DIALOG") end
    if EZMasterLootDB.windowPoint then
        mainFrame:ClearAllPoints()
        mainFrame:SetPoint(EZMasterLootDB.windowPoint, UIParent,
            EZMasterLootDB.windowRelativePoint or EZMasterLootDB.windowPoint,
            EZMasterLootDB.windowX or 0, EZMasterLootDB.windowY or 0)
    end
    
    mainFrame:Hide()
    EML.AddWindowFades(mainFrame)
    EML.CloseOnEscape(mainFrame)
    hooksecurefunc(mainFrame, "Show", function() EML.UpdateActiveRollBar() end)
    hooksecurefunc(mainFrame, "Hide", function() EML.UpdateActiveRollBar() end)
    EML.UpdateActiveRollBar()
end

local function CreateActionButton(parent)
    local button = CreateFrame("Button", nil, parent)
    button.border = button:CreateTexture(nil, "BACKGROUND")
    button.border:SetAllPoints()
    button.border:SetColorTexture(0, 0, 0, 0)
    button.background = button:CreateTexture(nil, "BACKGROUND", nil, 1)
    button.background:SetPoint("TOPLEFT", 1, -1)
    button.background:SetPoint("BOTTOMRIGHT", -1, 1)
    button.sheen = button:CreateTexture(nil, "BORDER")
    button.sheen:Hide()
    button.topEdge = button:CreateTexture(nil, "BORDER")
    button.topEdge:Hide()
    button.highlight = button:CreateTexture(nil, "ARTWORK", nil, 2)
    button.highlight:SetAllPoints()
    button.highlight:SetColorTexture(0.72, 0.52, 0.25, 0.20)
    button.pressed = button:CreateTexture(nil, "ARTWORK", nil, 3)
    button.pressed:SetAllPoints()
    button.pressed:SetColorTexture(0, 0, 0, 0.28)
    button:SetPushedTexture(button.pressed)
    button.text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.text:SetPoint("CENTER")
    if EML.RoundTexture(button.border) then
        EML.RoundTexture(button.background)
        EML.RoundTexture(button.highlight)
        EML.RoundTexture(button.pressed)
        button.border:SetColorTexture(0, 0, 0, 0)
        button.highlight:SetColorTexture(0.72, 0.52, 0.25, 0.20)
        button.pressed:SetColorTexture(0, 0, 0, 0.28)
    end
    EML.AddPressFeedback(button)
    return button
end

local function SetActionButtonHandlers(button, tooltip, onClick)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(tooltip)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    EML.FadeHighlightOnHover(button)
    button:SetScript("OnClick", function()
        GameTooltip:Hide()
        onClick()
    end)
end

local function ConfigureActionButton(button, action, width, height, tooltip, onClick)
    button:SetSize(width, height)
    button.background:SetColorTexture(0.15, 0.165, 0.2, 1)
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
EML.LOOTER_MENU_ROWS = 10

function EML.ShowLooterMenu(anchor, entries)
    local menu = settingsFrame.looterMenu
    if not menu then
        menu = CreateFrame("Frame", nil, settingsFrame)
        settingsFrame.looterMenu = menu
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        CreateShell(menu, 1)
        if menu.shellBorder then
            menu.shellBackground:SetVertexColor(0.11, 0.115, 0.14, 1)
        else
            menu.shellBackground:SetColorTexture(0.11, 0.115, 0.14, 1)
        end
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
                settingsFrame.looterMenu:Hide()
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
    local corpse, item, simulated, revision = currentCorpseID, ItemName(slot), testMode, lootRevision
    local raid, raidZone = EML.raid.active, EML.raid.zone
    if not mainFrame.awardConfirmation then
        local dialog = CreateFrame("Frame", "EZMasterLootConfirmAward", mainFrame)
        mainFrame.awardConfirmation = dialog
        dialog:SetSize(300, 134)
        dialog:SetPoint("CENTER")
        dialog:SetFrameStrata("FULLSCREEN_DIALOG")
        dialog:EnableMouse(true)
        CreateShell(dialog, 30)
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
    local dialog = mainFrame.awardConfirmation
    local parent = mainFrame:IsShown() and mainFrame or UIParent
    dialog:SetParent(parent)
    dialog:ClearAllPoints()
    dialog:SetPoint("CENTER", parent, "CENTER")
    dialog:SetFrameStrata("FULLSCREEN_DIALOG")
    dialog:Raise()
    dialog.itemCard:SetFrameLevel(dialog:GetFrameLevel() + 1)
    dialog.confirm:SetFrameLevel(dialog.itemCard:GetFrameLevel() + 1)
    dialog.cancel:SetFrameLevel(dialog.itemCard:GetFrameLevel() + 1)
    local slotData
    for _, data in ipairs(lootSlots) do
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
            for _, data in ipairs(lootSlots) do
                if data.slot == slot then found = true; break end
            end
            if not found or corpse ~= currentCorpseID or simulated ~= testMode
                or revision ~= lootRevision or ItemName(slot) ~= item then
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
    if not testMode and EML.raid.zone and not EML.raid.active then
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
    if testMode or not currentCorpseID or not frame or owner ~= frame.selectedLootFrame
        or not IsMasterLooter() then return nil end
    local slot, link = frame.selectedSlot, frame.selectedItemLink
    if not IsReadable(slot) or type(slot) ~= "number" or slot < 1 or slot ~= math.floor(slot)
        or not IsReadable(link) or type(link) ~= "string" or link == "" then return nil end
    for _, data in ipairs(lootSlots) do
        if data.slot == slot and data.link == link then
            return {slot = slot, link = link, icon = data.icon, source = data.source, corpse = currentCorpseID,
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
            activeTab = "loot"
            if actionIndex == 1 and EZMasterLootDB.showOnMenuRoll then mainFrame:Show() end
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
            rollHistory = SnapshotRoll(roll), raidContext = roll and roll.raidContext or EML.raid.Capture(),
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

function EML.CreateCard(frame, x, y, width, height, r, g, b)
    local card = frame:CreateTexture(nil, "ARTWORK", nil, -1)
    card:SetPoint("TOPLEFT", x, y)
    card:SetSize(width, height)
    EML.RoundTexture(card)
    card:SetColorTexture(r or 0.11, g or 0.115, b or 0.14, 1)
    return card
end

EML.liveDots = {}

function EML.UpdateLiveDots()
    local status = EML.Sync and EML.Sync.Status()
    for _, dot in ipairs(EML.liveDots) do
        if not status then
            dot:Hide()
        else
            local r, g, b = 1, 0.36, 0.36
            if status == "on" then
                r, g, b = 0.35, 0.86, 0.55
            elseif status == "waiting" then
                r, g, b = 1, 0.82, 0.2
            end
            dot.core:SetVertexColor(r, g, b, 1)
            for i, ring in ipairs(dot.halo.rings) do ring:SetVertexColor(r, g, b, i == 1 and 0.18 or 0.32) end
            if not dot.pulse:IsPlaying() then dot.pulse:Play() end
            dot:Show()
        end
    end
end

-- The circle in a header that shows the state of sharing, and turns it off or on.
function EML.AddLiveDot(parent, point, x, y)
    local dot = CreateFrame("Button", nil, parent)
    dot:SetSize(18, 18)
    dot:SetPoint(point, parent, point, x, y)
    local function circle(owner, size, layer)
        local texture = owner:CreateTexture(nil, layer)
        texture:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
        texture:SetSize(size, size)
        texture:SetPoint("CENTER", dot, "CENTER", 0, 0)
        return texture
    end
    dot.halo = CreateFrame("Frame", nil, dot)
    dot.halo:SetAllPoints()
    dot.halo.rings = {circle(dot.halo, 17, "BACKGROUND"), circle(dot.halo, 12, "BORDER")}
    dot.core = circle(dot, 8, "OVERLAY")
    dot.pulse = dot.halo:CreateAnimationGroup()
    dot.pulse:SetLooping("BOUNCE")
    local fade = dot.pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.25)
    fade:SetDuration(0.9)
    dot:SetScript("OnEnter", function(self)
        local text = "Sharing is off. Click to turn it on."
        if EZMasterLootDB.sharing then
            local connection = "Sharing is on, but no one is connected"
            if EML.Sync.Status() == "on" then
                connection = EML.Sync.Active()
                    and "Viewing " .. CleanName(EML.Sync.Leader()) .. "'s loot"
                    or "Sharing your loot with the group"
            end
            text = connection .. ". Click to turn sharing off."
        end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(text)
        GameTooltip:Show()
    end)
    dot:SetScript("OnLeave", function() GameTooltip:Hide() end)
    dot:SetScript("OnClick", function()
        GameTooltip:Hide()
        EZMasterLootDB.sharing = not EZMasterLootDB.sharing
        if mainFrame then EML.Refresh() end
        if settingsFrame and settingsFrame:IsShown() then settingsFrame.updateSharingButton() end
        EML.UpdateLiveDots()
    end)
    EML.liveDots[#EML.liveDots + 1] = dot
    EML.UpdateLiveDots()
    return dot
end

function EML.CreateToggle(parent)
    local toggle = CreateFrame("Button", nil, parent)
    toggle:SetSize(40, 22)
    toggle.track = {}
    for i, x in ipairs({0, 20, 10}) do
        local part = toggle:CreateTexture(nil, "BACKGROUND")
        part:SetPoint("TOPLEFT", x, -1)
        part:SetSize(20, 20)
        if i < 3 then part:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask") end
        toggle.track[i] = part
    end
    toggle.knob = toggle:CreateTexture(nil, "ARTWORK")
    toggle.knob:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
    toggle.knob:SetSize(16, 16)
    toggle.text = toggle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    toggle.text:Hide()
    return toggle
end

function EML.SetToggle(toggle, on, tooltip, onClick)
    toggle.text:SetText(on and "ON" or "OFF")
    for i, part in ipairs(toggle.track) do
        local r, g, b = 0.23, 0.25, 0.30
        if on then r, g, b = 0.79, 0.59, 0.25 end
        -- The caps are circle art and the middle is a flat fill.
        if i < 3 then part:SetVertexColor(r, g, b, 1) else part:SetColorTexture(r, g, b, 1) end
    end
    toggle.knob:ClearAllPoints()
    toggle.knob:SetPoint("TOPLEFT", on and 22 or 2, -3)
    if on then
        toggle.knob:SetVertexColor(1, 0.96, 0.88, 1)
    else
        toggle.knob:SetVertexColor(0.62, 0.65, 0.71, 1)
    end
    toggle:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(tooltip)
        GameTooltip:Show()
    end)
    toggle:SetScript("OnLeave", function() GameTooltip:Hide() end)
    toggle:SetScript("OnClick", function()
        GameTooltip:Hide()
        onClick()
    end)
end

function EML.SetWindowScale(scale)
    EZMasterLootDB.windowScale = scale
    if settingsFrame then settingsFrame:SetScale(scale) end
    if not mainFrame then return end
    local left, top, oldScale = mainFrame:GetLeft(), mainFrame:GetTop(), mainFrame:GetScale()
    mainFrame:SetScale(scale)
    if IsReadable(left) and IsReadable(top) and type(left) == "number" and type(top) == "number" then
        mainFrame:ClearAllPoints()
        mainFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * oldScale / scale, top * oldScale / scale)
        SaveWindowPosition(mainFrame)
    end
end

local function CreateSettings()
    if settingsFrame then return end
    settingsFrame = CreateFrame("Frame", "EZMasterLootSettings", UIParent)
    settingsFrame:SetSize(416, 540)
    settingsFrame:SetPoint("CENTER")
    settingsFrame:SetFrameStrata("DIALOG")
    settingsFrame:EnableMouse(true)
    CreateShell(settingsFrame, 46)
    settingsFrame.closeButton = CreateCloseButton(settingsFrame)
    -- Centred on the title, with the same margin from the edge.
    settingsFrame.closeButton:ClearAllPoints()
    settingsFrame.closeButton:SetPoint("TOPRIGHT", -16, -12)

    settingsFrame.title = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    settingsFrame.title:SetPoint("TOPLEFT", 16, -15)
    settingsFrame.title:SetText("|cffffc66dEZ|rMasterLoot  Settings")

    -- The options scroll between the fixed title and footer.
    local scroll = CreateFrame("ScrollFrame", "EZMasterLootSettingsScrollFrame", settingsFrame,
        "UIPanelScrollFrameTemplate")
    settingsFrame.scroll = scroll
    scroll:SetPoint("TOPLEFT", 0, -48)
    scroll:SetSize(400, 458)
    StyleScrollBar(scroll)
    local content = CreateFrame("Frame", nil, scroll)
    settingsFrame.content = content
    content:SetSize(400, 600)
    scroll:SetScrollChild(content)
    local function closeLooterMenu()
        if settingsFrame.looterMenu then settingsFrame.looterMenu:Hide() end
    end
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        closeLooterMenu()
        self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(),
            self:GetVerticalScroll() - delta * 38)))
    end)
    scroll:HookScript("OnVerticalScroll", closeLooterMenu)

    local function settingsSection(label, y, cardHeight)
        local title = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        title:SetPoint("TOPLEFT", 18, y)
        title:SetTextColor(1, 0.78, 0.43)
        title:SetText(label)
        EML.CreateCard(content, 10, y - 16, 380, cardHeight)
    end
    settingsSection("LOOTING", -6, 190)
    settingsSection("ROLLS", -224, 66)
    settingsSection("GROUP", -320, 102)
    settingsSection("DISPLAY", -452, 126)

    local function settingsLabel(label, y, detail)
        local title = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        title:SetPoint("TOPLEFT", 18, detail and y or y - 6)
        title:SetText(label)
        if detail then
            local sub = content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            sub:SetPoint("TOPLEFT", 18, y - 13)
            sub:SetText(detail)
        end
        return title
    end

    local inputs = {}
    local function styleInput(input)
        input:SetFontObject("GameFontHighlight")
        input:SetTextInsets(8, 8, 0, 0)
        input:SetAutoFocus(false)
        input:EnableMouse(true)
        input.border = input:CreateTexture(nil, "BACKGROUND")
        input.border:SetAllPoints()
        EML.RoundTexture(input.border)
        input.border:SetColorTexture(0.055, 0.06, 0.075, 1)
        local background = input:CreateTexture(nil, "BACKGROUND", nil, 1)
        background:SetPoint("TOPLEFT", 1, -1)
        background:SetPoint("BOTTOMRIGHT", -1, 1)
        EML.RoundTexture(background)
        background:SetColorTexture(0.055, 0.06, 0.075, 1)
        input:SetScript("OnEditFocusGained", function(self)
            self.border:SetColorTexture(0.72, 0.52, 0.25, 1)
        end)
        inputs[#inputs + 1] = input
    end

    -- Every field saves itself: on focus loss or Enter, while Escape discards the edit.
    local function autoSave(input, commit, restore)
        input:SetScript("OnEditFocusLost", function(self)
            self.border:SetColorTexture(0.055, 0.06, 0.075, 1)
            commit()
        end)
        input:SetScript("OnEnterPressed", function(self)
            commit()
            self:ClearFocus()
        end)
        input:SetScript("OnEscapePressed", function(self)
            restore()
            self:ClearFocus()
        end)
    end

    local function settingsField(label, x, y, width)
        if label then settingsLabel(label, y) end
        local input = CreateFrame("EditBox", nil, content)
        input:SetSize(width, 24)
        input:SetPoint("TOPLEFT", x, y)
        styleInput(input)
        return input
    end

    local function characterField(label, key, y)
        local input = settingsField(label, 188, y, 194)
        input.placeholder = input:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        input.placeholder:SetPoint("LEFT", 8, 0)
        input.placeholder:SetText("Choose a name")
        autoSave(input, function()
            EZMasterLootDB[key] = input:GetText()
            if mainFrame then EML.Refresh() end
        end, function() input:SetText(EZMasterLootDB[key] or "") end)
        return input
    end
    local bank = characterField("Bank character", "bankCharacter", -28)
    local de = characterField("Disenchanter", "disenchanterCharacter", -58)
    local function updateCharacterColors()
        local classes = RosterClasses()
        for _, input in ipairs({bank, de}) do
            SetClassTextColor(input, PlusClass(classes, input:GetText()), 1, 1, 1)
            if input:GetText() == "" then input.placeholder:Show() else input.placeholder:Hide() end
        end
    end
    bank:SetScript("OnTextChanged", updateCharacterColors)
    de:SetScript("OnTextChanged", updateCharacterColors)
    settingsFrame.updateCharacterColors = updateCharacterColors

    settingsLabel("Roll timer", -246)
    -- The minus, value and plus read as one segmented control.
    local function stepper(y, key, unitText, isValid, invalid, maximum, lessTip, moreTip, changed, options)
        options = options or {}
        local minimum, increment = options.minimum or 1, options.increment or 1
        local read = options.read or function() return EZMasterLootDB[key] end
        local write = options.write or function(value) EZMasterLootDB[key] = value end
        EML.CreateCard(content, 272, y, 110, 24, 0.055, 0.06, 0.075)
        local field = settingsField(nil, 302, y, 50)
        field:SetJustifyH("CENTER")
        field.border:SetAlpha(0)
        field:HookScript("OnEditFocusGained", function(self) self.border:SetAlpha(1) end)
        if unitText then
            local unit = field:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            unit:SetPoint("LEFT", field, "CENTER", options.unitOffset or 10, 0)
            unit:SetText(unitText)
        end
        local function show()
            field:SetText(tostring(read()))
        end
        local function save(value)
            if not isValid(value) then
                print("|cffff5555EZMasterLoot:|r " .. invalid)
                show()
                return
            end
            local differs = value ~= read()
            if differs then write(value) end
            show()
            if differs and changed then changed() end
        end
        local function typed()
            local text = field:GetText()
            return text:match("^%s*%d+%s*$") and tonumber(text)
        end
        autoSave(field, function() save(typed()) end, show)
        field:HookScript("OnEditFocusLost", function(self) self.border:SetAlpha(0) end)

        local function stepButton(icon, x, step, tooltip)
            local button = CreateActionButton(content)
            ConfigureActionButton(button, {"", nil, 1, 1, 1}, 28, 24, tooltip, function()
                local value = (typed() or read()) + step * increment
                save(math.max(minimum, math.min(maximum, value)))
                field:ClearFocus()
            end)
            button.background:SetColorTexture(0, 0, 0, 0)
            button.icon = button:CreateTexture(nil, "OVERLAY")
            button.icon:SetPoint("CENTER")
            button.icon:SetSize(12, 12)
            button.icon:SetTexture(EML.MEDIA .. icon .. ".tga")
            button.icon:SetVertexColor(0.72, 0.75, 0.80)
            button:SetPoint("TOPLEFT", x, y)
            return button
        end
        show()
        return field, stepButton("minus", 272, -1, lessTip), stepButton("plus", 354, 1, moreTip)
    end
    local duration
    duration, settingsFrame.durationMinus, settingsFrame.durationPlus = stepper(-246, "rollSeconds", "s",
        ValidRollSeconds, "Roll timer must be a whole number between 1 and 2147483647 seconds.", 2147483647,
        "One second less", "One second more")

    settingsLabel("Master looter", -342)
    local masterButton = CreateActionButton(content)
    settingsFrame.masterLooterButton = masterButton
    masterButton:SetPoint("TOPLEFT", 188, -342)
    masterButton.text:ClearAllPoints()
    masterButton.text:SetPoint("LEFT", 10, 0)
    masterButton.text:SetJustifyH("LEFT")
    masterButton.text:SetWidth(160)
    masterButton.text:SetWordWrap(false)
    masterButton.chevron = masterButton:CreateTexture(nil, "OVERLAY")
    masterButton.chevron:SetPoint("RIGHT", -9, 0)
    masterButton.chevron:SetSize(9, 9)
    masterButton.chevron:SetTexture(EML.MEDIA .. "chevron.tga")
    masterButton.chevron:SetRotation(-math.pi / 2)
    masterButton.chevron:SetVertexColor(0.55, 0.58, 0.65)

    local thresholdLabel = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    thresholdLabel:SetPoint("TOPLEFT", 18, -378)
    thresholdLabel:SetText("Threshold")

    local thresholds = {
        {name = "Poor", value = 0, r = 0.62, g = 0.62, b = 0.62},
        {name = "Common", value = 1, r = 1, g = 1, b = 1},
        {name = "Uncommon", value = 2, r = 0.12, g = 1, b = 0},
        {name = "Rare", value = 3, r = 0.25, g = 0.58, b = 1},
        {name = "Epic", value = 4, r = 0.76, g = 0.40, b = 0.96},
    }

    EML.CreateCard(content, 96, -372, 290, 24, 0.055, 0.06, 0.075)
    settingsFrame.thresholdButtons = {}
    local function updateThreshold()
        local current = GetLootThreshold and GetLootThreshold()
        for i, button in ipairs(settingsFrame.thresholdButtons) do
            if current == thresholds[i].value then
                button.background:SetColorTexture(0.165, 0.175, 0.2, 1)
            else
                button.background:SetColorTexture(0.09, 0.095, 0.11, 1)
            end
        end
    end
    for i, threshold in ipairs(thresholds) do
        local selected = threshold
        local btn = CreateActionButton(content)
        ConfigureActionButton(btn, {selected.name, nil, selected.r, selected.g, selected.b}, 55, 20,
            "Set the minimum master loot quality to " .. selected.name .. " for the group", function()
            if SetLootThreshold then
                local ok, err = pcall(SetLootThreshold, selected.value)
                if ok then
                    print("|cff33ff99EZMasterLoot:|r Loot threshold set to " .. selected.name)
                    updateThreshold()
                else
                    print("|cffff5555EZMasterLoot:|r Could not set threshold: " .. tostring(err))
                end
            else
                print("|cffff5555EZMasterLoot:|r SetLootThreshold API not available")
            end
        end)
        btn:SetPoint("TOPLEFT", 98 + (i - 1) * 57, -374)
        settingsFrame.thresholdButtons[i] = btn
    end

    settingsFrame.updateMasterLooter = function()
        ConfigureActionButton(masterButton, {EML.CurrentMasterLooter(), nil, 1, 0.78, 0.43}, 194, 24,
            "Choose a group member and switch to master loot", function()
                if settingsFrame.looterMenu and settingsFrame.looterMenu:IsShown() then
                    settingsFrame.looterMenu:Hide()
                else
                    EML.OpenMasterLooterMenu(masterButton)
                end
            end)
        masterButton.background:SetColorTexture(0.055, 0.06, 0.075, 1)
        updateThreshold()
    end
    settingsFrame.updateMasterLooter()

    local function toggleSetting(field, updater, label, y, isOn, tooltip, flip, detail)
        local toggle = EML.CreateToggle(content)
        settingsFrame[field] = toggle
        toggle:SetPoint("TOPLEFT", 342, y)
        local function update()
            EML.SetToggle(toggle, isOn(), tooltip, function()
                if flip() ~= false then update() end
            end)
        end
        settingsFrame[updater] = update
        settingsLabel(label, y, detail)
        update()
    end

    local function simpleToggle(field, updater, label, y, key, tooltip, changed, detail)
        toggleSetting(field, updater, label, y, function() return EZMasterLootDB[key] end, tooltip, function()
            EZMasterLootDB[key] = not EZMasterLootDB[key]
            if changed then changed() end
        end, detail)
    end

    simpleToggle("confirmAwardsButton", "updateConfirmButton", "Confirm awards", -92,
        "confirmAwards", "Toggle confirmation before GIVE, BANK, or DE", nil, "Ask before Give, Bank or Disenchant")
    toggleSetting("plusEnabledButton", "updatePlusButton", "MS > OS +1", -278,
        function() return EZMasterLootDB.plusEnabled end, "Toggle MS>OS+1 tracking and priority", function()
            if #trackedRolls > 0 or next(pendingAwards)
                or (mainFrame and mainFrame.awardConfirmation and mainFrame.awardConfirmation:IsShown()) then
                print("|cffff5555EZMasterLoot:|r Award or reset active rolls and resolve pending awards before changing MS>OS+1.")
                return false
            end
            EZMasterLootDB.plusEnabled = not EZMasterLootDB.plusEnabled
            confirmClearPlus = false
            if mainFrame then EML.Refresh() end
        end, "Track priority for main spec wins")
    settingsLabel("Window size", -474)
    local windowSize
    windowSize, settingsFrame.sizeMinus, settingsFrame.sizePlus = stepper(-474, "windowScale", "%",
        function(value)
            return value and value >= MIN_WINDOW_SCALE * 100 and value <= MAX_WINDOW_SCALE * 100
        end,
        "Window size must be a whole number between 65 and 150 percent.", MAX_WINDOW_SCALE * 100,
        "Make the window smaller", "Make the window bigger", nil, {
            minimum = MIN_WINDOW_SCALE * 100, increment = 5, unitOffset = 13,
            read = function() return math.floor(EZMasterLootDB.windowScale * 100 + 0.5) end,
            write = function(value) EML.SetWindowScale(value / 100) end,
        })

    simpleToggle("showOnLootButton", "updateShowOnLootButton", "Open when looting", -126,
        "showOnLoot", "Automatically show the addon window when master loot opens")
    simpleToggle("showOnMenuRollButton", "updateShowOnMenuRollButton", "Open when rolling", -154,
        "showOnMenuRoll", "Show the addon window when starting a roll from the default loot menu")
    toggleSetting("keepOpenButton", "updateKeepOpenButton", "Close after looting", -182,
        function() return not EZMasterLootDB.keepOpenAfterLoot end, "Close the addon window when looting ends",
        function() EZMasterLootDB.keepOpenAfterLoot = not EZMasterLootDB.keepOpenAfterLoot end)

    simpleToggle("sharingButton", "updateSharingButton", "Sharing", -408, "sharing",
        "Share your loot data when you are loot master, and see the loot master's when you aren't",
        function() if mainFrame then EML.Refresh() end end, "With other EZMasterLoot users")

    simpleToggle("activeRollBarButton", "updateActiveRollBarButton", "Minibar", -504,
        "showActiveRollBar", "Show the movable active-roll bar", function() EML.UpdateActiveRollBar() end)

    settingsLabel("Minibar fade after", -532)
    local minibarSeconds
    minibarSeconds, settingsFrame.minibarMinus, settingsFrame.minibarPlus = stepper(-532, "minibarSeconds", "s",
        EML.ValidMinibarSeconds, "Minibar fade delay must be a whole number between 1 and 60 seconds.", 60,
        "Finished cards fade one second sooner", "Finished cards stay one second longer")

    settingsLabel("Recent loot shown", -562)
    local recentLimit
    recentLimit, settingsFrame.recentMinus, settingsFrame.recentPlus = stepper(-562,  "recentLootLimit", nil,
        ValidRecentLootLimit, "Recent loot listings must be a whole number between 1 and 200.", 200,
        "Show one fewer recent award", "Show one more recent award",
        function() if mainFrame then EML.Refresh() end end)

    local saveHelp = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    saveHelp:SetPoint("BOTTOM", 0, 13)
    saveHelp:SetText("Changes save automatically")

    settingsFrame.bankEdit = bank
    settingsFrame.deEdit = de
    settingsFrame.durationEdit = duration
    settingsFrame.minibarSecondsEdit = minibarSeconds
    settingsFrame.recentLimitEdit = recentLimit
    settingsFrame.windowSizeEdit = windowSize
    settingsFrame:Hide()
    EML.AddWindowFades(settingsFrame)
    EML.CloseOnEscape(settingsFrame, true)
    -- A hidden field that keeps focus would never save.
    settingsFrame:HookScript("OnHide", function()
        for _, input in ipairs(inputs) do input:ClearFocus() end
    end)
end

function EML.ToggleSettings()
    CreateSettings()
    if mainFrame then settingsFrame:SetScale(mainFrame:GetScale()) end
    -- Closing must not overwrite a field that is still waiting to save.
    if settingsFrame:IsShown() and not settingsFrame.closing then
        EML.FadeOut(settingsFrame)
        return
    end
    settingsFrame.bankEdit:SetText(EZMasterLootDB.bankCharacter or "")
    settingsFrame.deEdit:SetText(EZMasterLootDB.disenchanterCharacter or "")
    settingsFrame.durationEdit:SetText(tostring(EZMasterLootDB.rollSeconds))
    settingsFrame.minibarSecondsEdit:SetText(tostring(EZMasterLootDB.minibarSeconds))
    settingsFrame.recentLimitEdit:SetText(tostring(EZMasterLootDB.recentLootLimit))
    settingsFrame.windowSizeEdit:SetText(tostring(math.floor(EZMasterLootDB.windowScale * 100 + 0.5)))
    settingsFrame.updateConfirmButton()
    settingsFrame.updateShowOnLootButton()
    settingsFrame.updateShowOnMenuRollButton()
    settingsFrame.updateKeepOpenButton()
    settingsFrame.updateActiveRollBarButton()
    settingsFrame.updateSharingButton()
    settingsFrame.updatePlusButton()
    settingsFrame.updateMasterLooter()
    settingsFrame.scroll:SetVerticalScroll(0)
    settingsFrame:Show()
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
                    or child.rulesCard ~= (EML.Sync and EML.Sync.Active() and "mirror" or "own")) then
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
    if selected then
        row.background:SetColorTexture(0.165, 0.175, 0.2, 1)
        row.selection:Show()
    else
        row.background:SetColorTexture(0.11, 0.115, 0.14, 1)
        row.selection:Hide()
    end
end

local function CreateListRow(kind, parent)
    local row = CreateFrame("Button", nil, parent or rowsFrame)
    row.background = row:CreateTexture(nil, "BACKGROUND")
    row.background:SetAllPoints()
    EML.RoundTexture(row.background)
    row.background:SetColorTexture(0.11, 0.115, 0.14, 1)
    row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
    row.highlight:SetAllPoints()
    row.highlight:SetColorTexture(1, 1, 1, 0.04)
    row.topEdge = row:CreateTexture(nil, "BORDER")
    row.topEdge:SetPoint("TOPLEFT")
    row.topEdge:SetPoint("TOPRIGHT")
    row.topEdge:SetHeight(1)
    row.topEdge:SetColorTexture(1, 1, 1, 0)
    row.text = row:CreateFontString(nil, "OVERLAY", kind == "loot" and "GameFontHighlight" or "GameFontNormal")
    row.text:SetJustifyH("LEFT")
    if kind == "loot" then
        -- Selection and quality state are kept but not drawn; the card and icon border carry them.
        row.selection = CreateSelectionIndicator(row)
        row.selection:SetAlpha(0)
        row.qualityEdge = row:CreateTexture(nil, "ARTWORK")
        row.qualityEdge:SetPoint("TOPLEFT", 0, -2)
        row.qualityEdge:SetPoint("BOTTOMLEFT")
        row.qualityEdge:SetWidth(3)
        row.qualityEdge:SetAlpha(0)
        row.iconBorder = row:CreateTexture(nil, "BORDER")
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(32, 32)
        row.icon:SetPoint("LEFT", 10, 0)
        row.iconBorder:SetPoint("TOPLEFT", row.icon, "TOPLEFT", -2, 2)
        row.iconBorder:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 2, -2)
        EML.RoundTexture(row.iconBorder)
        row.text:SetPoint("LEFT", row.icon, "RIGHT", 10, 0)
        row.text:SetWidth(194)
        row.trackingLabel = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.trackingLabel:SetPoint("RIGHT", -8, 0)
        row.trackingLabel:SetWidth(70)
        row.trackingLabel:SetJustifyH("RIGHT")
        row.trackingLabel:SetTextColor(1, 0.78, 0.43)
        row:RegisterForClicks("LeftButtonUp")
    else
        row.classIcon = row:CreateTexture(nil, "ARTWORK")
        row.classIcon:SetSize(16, 16)
        row.classIcon:SetPoint("LEFT", 25, 0)
        row.classIcon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        row.classIcon:Hide()
        row.crown = row:CreateTexture(nil, "OVERLAY")
        row.crown:SetSize(16, 16)
        row.crown:SetPoint("LEFT", 5, 0)
        row.crown:SetTexture(EML.MEDIA .. "crown.tga")
        row.crown:Hide()
        row.tieBadge = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.tieBadge:SetPoint("LEFT", 2, 0)
        row.tieBadge:SetWidth(22)
        row.tieBadge:SetText("TIE")
        row.tieBadge:SetTextColor(1, 0.78, 0.43)
        row.tieBadge:Hide()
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
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(14, 14)
    button.icon:SetPoint("CENTER")
    button.icon:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\media\\trash.tga")
    button.color, button.hoverColor = {0.65, 0.68, 0.72}, {1, 0.47, 0.40}
    button.icon:SetVertexColor(unpack(button.color))
    button:SetScript("OnEnter", function(self)
        self.icon:SetVertexColor(unpack(self.hoverColor))
        if mainFrame.historyRollTooltip then
            mainFrame.historyRollTooltip:Hide()
            mainFrame.historyRollTooltip.owner = nil
        end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.tooltip)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function(self)
        self.icon:SetVertexColor(unpack(self.color))
        GameTooltip:Hide()
    end)
    return button
end

local function CreateHistoryPlayerRow()
    local row = CreateFrame("Button", nil, rowsFrame)
    row.historyPlayer = true
    row.background = row:CreateTexture(nil, "BACKGROUND")
    row.background:SetAllPoints()
    EML.RoundTexture(row.background)
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.04)
    row.selection = CreateSelectionIndicator(row)
    row.selection:SetAlpha(0)
    row.stripe = row:CreateTexture(nil, "ARTWORK")
    row.stripe:SetPoint("TOPLEFT")
    row.stripe:SetPoint("BOTTOMLEFT")
    row.stripe:SetWidth(3)
    -- The +/- state is kept but drawn as a chevron.
    row.disclosure = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.disclosure:Hide()
    row.chevron = row:CreateTexture(nil, "ARTWORK")
    row.chevron:SetPoint("RIGHT", -10, 0)
    row.chevron:SetSize(10, 10)
    row.chevron:SetTexture(EML.MEDIA .. "chevron.tga")
    row.chevron:SetVertexColor(0.45, 0.48, 0.55)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.text:SetPoint("LEFT", 14, 0)
    row.text:SetWidth(170)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.unit = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.unit:SetPoint("RIGHT", -50, 0)
    row.count = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    row.count:SetPoint("RIGHT", row.unit, "LEFT", -6, 0)
    row.count:SetJustifyH("RIGHT")
    row.count:SetTextColor(1, 0.78, 0.43)
    row.countBadge = row:CreateTexture(nil, "ARTWORK")
    row.countBadge:SetPoint("RIGHT", -51, 0)
    row.countBadge:SetSize(98, 18)
    row.countBadge:SetColorTexture(0, 0, 0, 0)
    row.deleteButton = CreateDeleteButton(row)
    row.deleteButton:ClearAllPoints()
    row.deleteButton:SetPoint("RIGHT", row, "RIGHT", -24, 0)
    row.deleteButton:HookScript("OnLeave", function(self)
        if not row.expanded and not row:IsMouseOver() then self:Hide() end
    end)
    row:RegisterForClicks("LeftButtonUp")
    return row
end

local function CreateHistorySearch()
    local input = CreateFrame("EditBox", nil, rowsFrame)
    input:SetSize(329, 26)
    input:SetFontObject("GameFontHighlight")
    input:SetAutoFocus(false)
    input:EnableMouse(true)
    input:SetTextInsets(10, 10, 0, 0)
    input.background = input:CreateTexture(nil, "BACKGROUND")
    input.background:SetAllPoints()
    EML.RoundTexture(input.background)
    input.background:SetColorTexture(0.055, 0.06, 0.075, 1)
    input.searchIcon = input:CreateTexture(nil, "ARTWORK")
    input.searchIcon:SetSize(13, 13)
    input.searchIcon:SetPoint("LEFT", 10, 0)
    input.searchIcon:SetTexture(EML.MEDIA .. "search.tga")
    input.searchIcon:SetVertexColor(0.45, 0.48, 0.55)
    input:SetTextInsets(30, 10, 0, 0)
    input.placeholder = input:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    input.placeholder:SetPoint("LEFT", 30, 0)
    input.placeholder:SetText("Search items or players")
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

-- Test-mode items have no item ID, so the game cannot look up their icons.
EML.sampleIcons = {
    ["Thunderfury, Blessed Blade of the Windseeker"] = "Interface\\Icons\\INV_Sword_39",
    ["Brutality Blade"] = "Interface\\Icons\\INV_Sword_25",
    ["Fiery Core"] = "Interface\\Icons\\INV_Misc_Gem_Pearl_04",
}

local function HistoryItemIcon(item, itemID)
    local icon
    if itemID and C_Item and C_Item.GetItemIconByID then
        icon = C_Item.GetItemIconByID(tonumber(itemID))
    elseif GetItemIcon then
        icon = GetItemIcon(item)
    end
    return icon or (not itemID and EML.sampleIcons[item:match("%[(.-)%]") or item]) or nil
end

local function SetHistoryMethodColor(text, method)
    local r, g, b = 1, 0.78, 0.43
    if method == "MS" then
        r, g, b = 0.45, 0.85, 0.55
    elseif method == "OS" then
        r, g, b = 0.48, 0.70, 1
    elseif method == "Disenchant" then
        r, g, b = 0.78, 0.55, 0.95
    end
    text:SetTextColor(r, g, b)
end

function EML.DisplayItem(item)
    item = item:gsub("|h%[(.-)%]|h", "|h%1|h")
    item = item:gsub("^(|c%x%x%x%x%x%x%x%x)%[(.*)%]|r$", "%1%2|r")
    return (item:gsub("^%[(.*)%]$", "%1"))
end

local function AddHistorySectionHeader(text, y)
    local label = AddLabel(rowsFrame, "|cff8c94a6" .. text .. "|r", y, "GameFontHighlightSmall")
    label:ClearAllPoints()
    label:SetPoint("TOPLEFT", 4, y)
    return label
end

-- A thin line beside the heading while a viewer is still receiving history.
local function AddHistoryLoadingBar(label, y)
    local received, total = EML.Sync.HistoryProgress()
    local now = GetTime()
    if received < total then
        EML.raid.loading, EML.raid.loadedAt = true, nil
    elseif EML.raid.loading then
        EML.raid.loading, EML.raid.loadedAt = nil, now
    end
    if total == 0 or (not EML.raid.loading and now - (EML.raid.loadedAt or -1) >= 0.6) then return end
    local bar = AcquireRow("historyLoading", function()
        local frame = CreateFrame("Frame", nil, rowsFrame)
        frame.track = frame:CreateTexture(nil, "BACKGROUND")
        frame.track:SetAllPoints()
        frame.track:SetColorTexture(0.165, 0.18, 0.215, 1)
        frame.fill = frame:CreateTexture(nil, "ARTWORK")
        frame.fill:SetPoint("LEFT")
        frame.fill:SetHeight(2)
        frame.fill:SetColorTexture(0.86, 0.65, 0.32, 1)
        local function Spark(width, height, alpha)
            local spark = frame:CreateTexture(nil, "OVERLAY")
            spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
            spark:SetBlendMode("ADD")
            spark:SetVertexColor(1, 0.78, 0.30, alpha)
            spark:SetSize(width, height)
            return spark
        end
        frame.glow = Spark(20, 16, 1)
        frame.pulse = frame.glow:CreateAnimationGroup()
        frame.pulse:SetLooping("BOUNCE")
        local pulse = frame.pulse:CreateAnimation("Alpha")
        pulse:SetFromAlpha(1)
        pulse:SetToAlpha(0.35)
        pulse:SetDuration(0.7)
        frame.shimmer = Spark(24, 8, 0.6)
        frame.sweep = frame.shimmer:CreateAnimationGroup()
        frame.sweep:SetLooping("REPEAT")
        frame.move = frame.sweep:CreateAnimation("Translation")
        frame.move:SetDuration(1.2)
        frame.fade = EML.CreateFade(frame, 1, 0, 0.6)
        frame.fade:SetScript("OnFinished", function() frame:Hide() end)
        return frame
    end)
    local left = 4 + label:GetStringWidth() + 10
    local width = 325 - left
    local filled = math.max(1, width * math.min(1, received / total))
    bar:SetSize(width, 2)
    bar:SetPoint("TOPLEFT", left, y - 5)
    bar.fill:SetWidth(filled)
    bar.glow:ClearAllPoints()
    bar.glow:SetPoint("CENTER", bar, "LEFT", filled, 0)
    if not bar.pulse:IsPlaying() then bar.pulse:Play() end
    if bar.filled ~= filled then
        bar.filled = filled
        bar.sweep:Stop()
        bar.shimmer:ClearAllPoints()
        bar.shimmer:SetPoint("CENTER", bar, "LEFT", 0, 0)
        bar.move:SetOffset(filled, 0)
    end
    if not bar.sweep:IsPlaying() then bar.sweep:Play() end
    if EML.raid.loading then
        bar.fade:Stop()
    elseif not bar.fade:IsPlaying() then
        bar.fade:Play()
    end
end

local function AddRecentHistory(y, history, playerClasses, itemSearch)
    AddHistorySectionHeader("RECENT", y)
    y = y - 20
    if #history == 0 then
        if mainFrame.recentLootScroll then mainFrame.recentLootScroll:SetVerticalScroll(0) end
        AddHint(EML.raid.readOnly and "No recent awards." or "No recent awards. Award loot to see it here.", y)
        y = y - 22
    else
        local count = math.min(EZMasterLootDB.recentLootLimit, #history)
        local recentScroll = AcquireRow("recentScroll", function()
            local scroll = CreateFrame("ScrollFrame", "EZMasterLootRecentScrollFrame", rowsFrame, "UIPanelScrollFrameTemplate")
            scroll:SetSize(329, 110)
            StyleScrollBar(scroll)
            scroll.content = CreateFrame("Frame", nil, scroll)
            scroll.content:SetSize(329, 1)
            scroll:SetScrollChild(scroll.content)
            scroll:EnableMouseWheel(true)
            scroll:SetScript("OnMouseWheel", function(self, delta)
                local offset = self:GetVerticalScroll()
                local range = math.max(0, self.content:GetHeight() - self:GetHeight())
                local nextOffset = math.max(0, math.min(range, offset - delta * 38))
                if nextOffset ~= offset then
                    self:SetVerticalScroll(nextOffset)
                else
                    local outer = mainFrame.scroll
                    outer:SetVerticalScroll(math.max(0, math.min(outer:GetVerticalScrollRange(),
                        outer:GetVerticalScroll() - delta * 38)))
                end
            end)
            return scroll
        end)
        mainFrame.recentLootScroll = recentScroll
        recentScroll:SetPoint("TOPLEFT", 0, y)
        recentScroll.content:SetHeight(count * 38 - 4)
        recentScroll:UpdateScrollChildRect()
        local maxOffset = math.max(0, recentScroll.content:GetHeight() - recentScroll:GetHeight())
        recentScroll:SetVerticalScroll(math.min(recentScroll:GetVerticalScroll(), maxOffset))
        for i = 1, count do
            local entry = history[i]
            local item = tostring(entry.item or "Unknown item")
            local player = tostring(entry.recipient or "Unknown")
            local row = AcquireRow("historyRecent", function()
                local r = CreateFrame("Frame", nil, recentScroll.content)
                r.historyRecent = true
                r.background = r:CreateTexture(nil, "BACKGROUND")
                r.background:SetAllPoints()
                r.background:SetColorTexture(0.11, 0.115, 0.14, 1)
                r.iconBorder = r:CreateTexture(nil, "BORDER")
                r.icon = r:CreateTexture(nil, "ARTWORK")
                r.icon:SetSize(26, 26)
                r.icon:SetPoint("LEFT", 8, 0)
                r.iconBorder:SetPoint("TOPLEFT", r.icon, "TOPLEFT", -2, 2)
                r.iconBorder:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 2, -2)
                EML.RoundTexture(r.background)
                EML.RoundTexture(r.iconBorder)
                r.background:SetColorTexture(0.11, 0.115, 0.14, 1)
                r.item = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                r.item:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 9, 0)
                r.item:SetWidth(194)
                r.item:SetJustifyH("LEFT")
                r.item:SetWordWrap(false)
                r.player = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                r.player:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 9, 0)
                r.player:SetWidth(194)
                r.player:SetJustifyH("LEFT")
                r.player:SetWordWrap(false)
                r.roll = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                r.roll:SetPoint("RIGHT", -10, 0)
                r.method = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                r.method:SetPoint("RIGHT", r.roll, "LEFT", -6, 0)
                r.method:SetJustifyH("RIGHT")
                r.method:SetWordWrap(false)
                r:EnableMouse(true)
                return r
            end)
            row:SetSize(329, 34)
            row:SetPoint("TOPLEFT", 0, -(i - 1) * 38)
            row.item:SetText(EML.DisplayItem(item))
            row.player:SetText(player .. (entry.simulated and "  |cff6b7080test|r" or ""))
            local playerClass = playerClasses[string.lower(player)]
            SetClassTextColor(row.player, playerClass, 1, 0.82, 0)
            local method = tostring(entry.method or "Unknown")
            row.method:SetText(method)
            SetHistoryMethodColor(row.method, entry.method)
            row.roll:SetText(entry.roll and tostring(entry.roll) or "")
            SetHistoryMethodColor(row.roll, entry.method)
            local roll = entry.roll and (" " .. tostring(entry.roll)) or ""
            local summary = (entry.simulated and "Simulated award: " or "Award: ")
                .. ColorPlayerName(player, playerClass) .. " - "
                .. method .. roll .. " - " .. tostring(entry.time or "unknown time")
            row.icon:SetTexture(HistoryItemIcon(item, item:match("|Hitem:(%d+)")) or "Interface\\Icons\\INV_Misc_QuestionMark")
            local red, green, blue = ItemAccent(item)
            row.iconBorder:SetColorTexture(red, green, blue, 0.9)
            local selectedItem = item
            row:SetScript("OnEnter", function(self) ShowHistoryItemTooltip(self, selectedItem, summary) end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        y = y - 114
    end
    local divider = AcquireRow("historySectionDivider", function()
        return rowsFrame:CreateTexture(nil, "ARTWORK")
    end)
    divider:SetPoint("TOPLEFT", 0, y - 2)
    divider:SetSize(329, 1)
    divider:SetColorTexture(0.165, 0.18, 0.215, 1)
    y = y - 14
    local heading = AddHistorySectionHeader(itemSearch and "BY ITEM" or "BY PLAYER", y)
    if EML.raid.readOnly then AddHistoryLoadingBar(heading, y) end
    return y - 22
end

local function HistoryRollError(snapshot)
    if snapshot == "loading" then return "Loading roll details..." end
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
    row.stripe = row:CreateTexture(nil, "ARTWORK")
    row.stripe:SetPoint("TOPLEFT")
    row.stripe:SetPoint("BOTTOMLEFT")
    row.stripe:SetWidth(3)
    row.topEdge:Hide()
    row.rank = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.rank:SetPoint("LEFT", 9, 0)
    row.rank:SetWidth(16)
    row.rank:SetTextColor(0.55, 0.58, 0.64)
    row.text:ClearAllPoints()
    row.text:SetPoint("LEFT", 28, 0)
    row.specBox = row:CreateTexture(nil, "ARTWORK")
    row.specBox:SetPoint("LEFT", 144, 0)
    row.specBox:SetSize(28, 17)
    EML.RoundTexture(row.specBox)
    row.specBox:SetColorTexture(0.055, 0.06, 0.075, 1)
    row.spec = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.spec:SetPoint("CENTER", row.specBox, "CENTER", 0, 0)
    row.plus:ClearAllPoints()
    row.plus:SetPoint("LEFT", 176, 0)
    row.plus:SetWidth(32)
    row.score:ClearAllPoints()
    row.score:SetPoint("LEFT", 212, 0)
    row.score:SetFontObject("GameFontNormalLarge")
    row.score:SetTextColor(0.91, 0.92, 0.93)
    return row
end

local function SetHistoryRollRow(row, awarded, snapshot, entry, rank, classes)
    row.background:SetColorTexture(awarded and 0.22 or 0.11, awarded and 0.18 or 0.12,
        awarded and 0.11 or 0.145, 0.95)
    local class = PlayerClass(classes, entry.name, entry) or PlusClass(classes, entry.name)
    local color = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
    if color then
        row.stripe:SetColorTexture(color.r, color.g, color.b, 1)
    else
        row.stripe:SetColorTexture(0.36, 0.39, 0.44, 1)
    end
    row.rank:SetText(tostring(rank))
    row.text:SetWidth(snapshot.plusEnabled == false and 145 or 112)
    row.text:SetText(ColorPlayerName(entry.name, class))
    row.text:SetTextColor(1, 0.82, 0)
    if entry.kind then
        row.spec:SetText(entry.kind)
        if entry.kind == "MS" then
            row.spec:SetTextColor(0.50, 0.85, 0.60)
        else
            row.spec:SetTextColor(0.53, 0.73, 0.93)
        end
        row.spec:Show()
        row.specBox:Show()
    else
        row.spec:Hide()
        row.specBox:Hide()
    end
    if snapshot.plusEnabled ~= false then
        row.plus:SetText(entry.plus ~= nil and ("+" .. entry.plus) or "-")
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
    EML.RoundTexture(border)
    border:SetColorTexture(0.20, 0.215, 0.26, 1)
    local background = tooltip:CreateTexture(nil, "BACKGROUND", nil, 1)
    background:SetPoint("TOPLEFT", 1, -1)
    background:SetPoint("BOTTOMRIGHT", -1, 1)
    EML.RoundTexture(background)
    background:SetColorTexture(0.071, 0.075, 0.094, 0.99)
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
    tooltip.date:SetText((award.simulated and "Simulated: " or "Awarded: ") .. tostring(award.time or "unknown time"))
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
            tooltip.playerHeader:SetPoint("TOPLEFT", 34, y)
            tooltip.playerHeader:SetText("|cff6b7080PLAYER|r")
            tooltip.playerHeader:Show()
            tooltip.plusHeader:ClearAllPoints()
            tooltip.plusHeader:SetPoint("TOPLEFT", 182, y)
            tooltip.plusHeader:SetWidth(32)
            tooltip.plusHeader:SetJustifyH("RIGHT")
            tooltip.plusHeader:SetText("|cff6b7080+1|r")
            if snapshot.plusEnabled ~= false then tooltip.plusHeader:Show() end
            tooltip.rollHeader:ClearAllPoints()
            tooltip.rollHeader:SetPoint("TOPLEFT", 218, y)
            tooltip.rollHeader:SetWidth(36)
            tooltip.rollHeader:SetJustifyH("RIGHT")
            tooltip.rollHeader:SetText("|cff6b7080ROLL|r")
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
            contentWidth = math.max(contentWidth, 260)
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
    EML.UpdateCountdownBar(bar, roll, now, 329)
end

local function HistoryItemKey(entry)
    local item = tostring(entry.item or "Unknown item")
    local itemID = item:match("|Hitem:(%d+)")
    return itemID and ("id:" .. itemID) or ("name:" .. item), itemID
end

local function RequestHistoryDelete(playerKey, itemKey, entries, record)
    local records = {}
    for _, entry in ipairs(entries) do records[entry] = true end
    historyDelete = {playerKey = playerKey, itemKey = itemKey, record = record, records = records, count = #entries,
        sources = EML.raid.Sources()}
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
    if not record and #request.sources > 1 then prompt = prompt:gsub("%?$", " in all raids?") end
    AddHint(prompt, y)
    y = y - 22
    local confirm = AddActionButton("historyDeleteConfirm", {"DELETE", nil, 1, 0.47, 0.40}, 86, 22,
        "Permanently delete these history awards", function()
            if historyDelete ~= request or activeTab ~= "history" or not mainFrame:IsShown() then
                print("|cffff5555EZMasterLoot:|r History changed; select the delete icon again.")
                return
            end
            local sources = EML.raid.Sources()
            local same = #sources == #request.sources
            for i, source in ipairs(sources) do same = same and source == request.sources[i] end
            if not same then
                historyDelete = nil
                print("|cffff5555EZMasterLoot:|r History changed; select the delete icon again.")
                EML.Refresh()
                return
            end
            local count, changed = 0, false
            for _, source in ipairs(sources) do
                for _, entry in ipairs(source) do
                    if HistoryDeleteMatches(request, entry) then
                        count = count + 1
                        if not request.records[entry] then changed = true end
                    end
                end
            end
            if changed or count ~= request.count then
                historyDelete = nil
                print("|cffff5555EZMasterLoot:|r History changed; select the delete icon again.")
                EML.Refresh()
                return
            end
            for _, source in ipairs(sources) do
                for i = #source, 1, -1 do
                    if HistoryDeleteMatches(request, source[i]) then table.remove(source, i) end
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
            r.disclosure:Hide()
            r.chevron = r:CreateTexture(nil, "ARTWORK")
            r.chevron:SetPoint("LEFT", 8, 0)
            r.chevron:SetSize(9, 9)
            r.chevron:SetTexture(EML.MEDIA .. "chevron.tga")
            r.chevron:SetVertexColor(1, 0.78, 0.43)
            r.icon:ClearAllPoints()
            r.icon:SetSize(20, 20)
            r.icon:SetPoint("LEFT", 21, 0)
            r.trackingLabel:ClearAllPoints()
            r.trackingLabel:SetPoint("RIGHT", -28, 0)
            r.deleteButton = CreateDeleteButton(r)
            return r
        end)
        row:SetSize(317, 22)
        row:SetPoint("TOPLEFT", 6, y)
        row.text:SetWidth(168)
        row.text:SetWordWrap(false)
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
        row.text:SetText(EML.DisplayItem(group.item))
        local latest = group.entries[1]
        local summary = (latest.simulated and "Latest simulated award: " or "Latest award: ")
            .. tostring(latest.method or "Unknown")
            .. " - " .. tostring(latest.time or "unknown time")
        local icon = HistoryItemIcon(group.item, group.itemID)
        row.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        local red, green, blue = ItemAccent(group.item)
        row.iconBorder:SetColorTexture(red, green, blue, 0.9)
        SetRowSelected(row, selected)
        row.disclosure:SetText(selected and "-" or "+")
        row.chevron:SetRotation(selected and -math.pi / 2 or 0)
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
        if EML.raid.readOnly then row.deleteButton:Hide() else row.deleteButton:Show() end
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
                    r.player = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                    r.player:SetPoint("LEFT", 8, 0)
                    r.player:SetWidth(115)
                    r.player:SetJustifyH("LEFT")
                    r.player:SetWordWrap(false)
                    r.method = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    r.method:SetPoint("LEFT", 130, 0)
                    r.method:SetWidth(74)
                    r.method:SetJustifyH("LEFT")
                    r.method:SetWordWrap(false)
                    r.roll = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    r.roll:SetPoint("LEFT", 210, 0)
                    r.roll:SetWidth(62)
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
                detail:SetSize(300, 22)
                detail:SetPoint("TOPLEFT", 17, y)
                detail.player:SetText(tostring(entry.recipient or "Unknown"))
                SetClassTextColor(detail.player, PlayerClass(classes, entry.recipient, entry) or playerClass, 1, 0.82, 0)
                local method = tostring(entry.method or "Unknown")
                detail.method:SetText(entry.simulated and ("TEST " .. method) or method)
                SetHistoryMethodColor(detail.method, entry.method)
                detail.roll:SetText(entry.roll and ("Roll: " .. tostring(entry.roll)) or "No roll")
                local selectedEntry = entry
                detail.deleteButton.tooltip = "Delete this award only"
                if EML.raid.readOnly then detail.deleteButton:Hide() else detail.deleteButton:Show() end
                detail.deleteButton:SetScript("OnClick", function()
                    RequestHistoryDelete(deletePlayerKey, selectedGroup.key, {selectedEntry}, selectedEntry)
                end)
                detail:SetScript("OnEnter", function(self)
                    if EML.raid.readOnly then
                        selectedEntry.rollHistory = EML.Sync.RollHistory(selectedEntry.id)
                        if selectedEntry.rollHistory == "loading" then EML.Sync.RequestRolls(selectedEntry.id) end
                    end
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

function EML.raid.HasRecords()
    return #EZMasterLootDB.raids > 0 or EML.raid.zone ~= nil
end

function EML.raid.ResetHistoryView()
    EML.raid.confirmDelete = nil
    historyExpandedPlayer, historyItem, historyDelete = nil, nil, nil
    historySearch, historyCollapsedItems = "", {}
end

function EML.raid.Browse(raid, listOpen)
    local scroll = mainFrame.scroll
    if EML.raid.listOpen and not listOpen then EML.raid.listScroll = scroll:GetVerticalScroll() end
    EML.raid.selected, EML.raid.listOpen = raid, listOpen
    EML.raid.ResetHistoryView()
    EML.Refresh()
    scroll:UpdateScrollChildRect()
    scroll:SetVerticalScroll(listOpen and EML.raid.listScroll or 0)
end

function EML.raid.OpenHistory()
    EML.raid.listOpen = true
    EML.raid.ResetHistoryView()
end

-- The record CONTINUE resumes: one that EML.raid.Use accepts, preferring one with no other lockout to claim.
function EML.raid.Resumable()
    local lockout, fallback = EML.raid.lockout, nil
    for _, raid in ipairs(EZMasterLootDB.raids) do
        if EML.raid.Matches(raid, EML.raid.zone)
            and (not lockout or not raid.lockout or raid.lockout == lockout) then
            if not raid.lockout or raid.lockout == lockout then return raid end
            fallback = fallback or raid
        end
    end
    return fallback
end

function EML.raid.AddNewButton(x, y)
    local button = AddActionButton("raidNew", {"START NEW", nil, 0.50, 0.85, 0.60}, 110, 22,
        "Start a new record for the current raid instance", function()
            if testMode then
                print("|cffff5555EZMasterLoot:|r Switch to live mode before starting a raid record.")
            elseif EML.raid.New() then
                EML.raid.Browse(EML.raid.active)
            end
        end)
    button:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", x, y)
end

-- Shown while in a raid that nothing is recording.
function EML.raid.AddBanner(y)
    local zone = EML.raid.zone
    local height = zone.invalid and 30 or 66
    local banner = AcquireRow("raidBanner", function()
        local frame = CreateFrame("Frame", nil, rowsFrame)
        frame.background = frame:CreateTexture(nil, "BACKGROUND")
        frame.background:SetAllPoints()
        frame.background:SetColorTexture(0.11, 0.115, 0.14, 1)
        frame.accent = CreateSelectionIndicator(frame)
        frame.accent:ClearAllPoints()
        frame.accent:SetPoint("TOPLEFT")
        frame.accent:SetPoint("BOTTOMLEFT")
        frame.accent:SetWidth(3)
        frame.text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        frame.text:SetPoint("TOPLEFT", 8, -8)
        frame.detail = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        frame.detail:SetPoint("TOPLEFT", 8, -23)
        frame.detail:SetWidth(314)
        frame.detail:SetJustifyH("LEFT")
        frame.detail:SetWordWrap(false)
        return frame
    end)
    banner:SetSize(329, height)
    banner:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 0, y)
    banner.text:SetText(zone.invalid and "Waiting for raid information..." or "Not recording yet")
    banner.detail:SetText(zone.invalid and "" or "You're in " .. zone.name .. ".")
    if not zone.invalid then
        local x = 8
        local raid = EML.raid.Resumable()
        if raid then
            local when = raid.started and (date("%Y-%m-%d", raid.started) == date("%Y-%m-%d")
                and "TODAY" or date("%b %d", raid.started))
            local button = AddActionButton("raidContinue",
                {"CONTINUE" .. (when and (" " .. when) or ""), nil, 1, 0.78, 0.43}, 170, 22,
                "Keep recording into your " .. raid.name .. " history", function()
                    if testMode then
                        print("|cffff5555EZMasterLoot:|r Switch to live mode before resuming a raid record.")
                    elseif EML.raid.Use(raid) then
                        EML.raid.Browse(raid)
                    end
                end)
            button:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", x, y - 38)
            x = 211
        end
        EML.raid.AddNewButton(x, y - 38)
    end
    return y - height - 6
end

function EML.raid.FormatDate(raid)
    if not raid.started then return raid.label end
    local clock = date("%I:%M %p", raid.started):gsub("^0", "")
    if date("%Y-%m-%d", raid.started) == date("%Y-%m-%d") then return "Today " .. clock end
    local year = date("%Y", raid.started)
    return date("%b %d", raid.started) .. (year ~= date("%Y") and (" " .. year) or "") .. ", " .. clock
end

function EML.raid.CreateListRow()
    local row = CreateFrame("Button", nil, rowsFrame)
    row.background = row:CreateTexture(nil, "BACKGROUND")
    row.background:SetAllPoints()
    EML.RoundTexture(row.background)
    row.background:SetColorTexture(0.11, 0.115, 0.14, 1)
    row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
    row.highlight:SetAllPoints()
    row.highlight:SetColorTexture(1, 1, 1, 0.04)
    row.selection = CreateSelectionIndicator(row)
    row.disclosure = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    row.disclosure:Hide()
    row.chevron = row:CreateTexture(nil, "ARTWORK")
    row.chevron:SetPoint("RIGHT", -12, 0)
    row.chevron:SetSize(14, 14)
    row.chevron:SetTexture(EML.MEDIA .. "chevron.tga")
    row.chevron:SetVertexColor(0.72, 0.75, 0.80)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    row.text:SetPoint("TOPLEFT", 14, -8)
    row.text:SetWidth(244)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.date = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.date:SetPoint("BOTTOMLEFT", 14, 8)
    row.date:SetTextColor(0.61, 0.64, 0.68)
    row.deleteButton = CreateDeleteButton(row)
    row.deleteButton:ClearAllPoints()
    row.deleteButton:SetPoint("RIGHT", row, "RIGHT", -32, 0)
    row.deleteButton.tooltip = "Delete this raid record"
    row.stripe = row:CreateTexture(nil, "ARTWORK")
    for _, bar in ipairs({row.stripe, row.selection}) do
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", 0, -6)
        bar:SetPoint("BOTTOMLEFT", 0, 6)
        bar:SetWidth(4)
    end
    row:RegisterForClicks("LeftButtonUp")
    return row
end

-- Global is brand gold. Other raids keep the same colour every time, chosen from their name.
function EML.raid.Color(raid)
    if not raid then return 1, 0.78, 0.43 end
    local name = raid.name or ""
    if name:find("Hyjal", 1, true) then return 0.53, 0.85, 0.65 end
    if name:find("Black Temple", 1, true) then return 0.73, 0.61, 0.95 end
    local palette = {{0.49, 0.77, 0.94}, {0.95, 0.60, 0.70}, {0.94, 0.64, 0.42}, {0.44, 0.84, 0.81}}
    local sum = 0
    for i = 1, #name do sum = sum + name:byte(i) end
    return unpack(palette[sum % #palette + 1])
end

-- Raids reset Tuesdays at 7am Pacific. 486000 is Tuesday 15:00 UTC (7am PST) just after the Unix epoch.
function EML.raid.Week(timestamp)
    local function Reset(week)
        local reset = 486000 + week * 604800
        local month = tonumber(date("!%m", reset)) or 1
        local day = tonumber(date("!%d", reset)) or 1
        -- US daylight saving: second Sunday of March to first Sunday of November.
        if (month > 3 and month < 11) or (month == 3 and day >= 10) or (month == 11 and day < 3) then
            return reset - 3600
        end
        return reset
    end
    local week = math.floor((timestamp - 486000 + 3600) / 604800)
    if timestamp < Reset(week) then week = week - 1 end
    return week, Reset(week)
end

function EML.raid.WeekTitle(raid)
    if not raid.started then return "EARLIER" end
    local week, start = EML.raid.Week(raid.started)
    local current = EML.raid.Week(time())
    if week == current then return "THIS WEEK" end
    if week == current - 1 then return "LAST WEEK" end
    local year = date("%Y", start)
    return "WEEK OF " .. date("%b %d", start) .. (year ~= date("%Y") and (" " .. year) or "")
end

function EML.raid.CanDelete(raid)
    if raid == EML.raid.active or currentCorpseID or #trackedRolls > 0
        or next(pendingAwards) or next(rollCopies.pending) or nativeAward.context then
        print("|cffff5555EZMasterLoot:|r Leave the raid and finish loot tracking before deleting this record.")
        return false
    end
    return true
end

function EML.raid.Delete(raid)
    if EML.raid.confirmDelete ~= raid then
        print("|cffff5555EZMasterLoot:|r Raid selection changed; click the trash icon again.")
        return
    end
    if not EML.raid.CanDelete(raid) then return end
    for i, saved in ipairs(EZMasterLootDB.raids) do
        if saved == raid then table.remove(EZMasterLootDB.raids, i); break end
    end
    for key, id in pairs(EZMasterLootDB.raidSelections) do
        if id == raid.id then EZMasterLootDB.raidSelections[key] = nil end
    end
    if EML.raid.selected == raid then EML.raid.selected, EML.raid.listOpen = nil, true end
    EML.raid.confirmDelete = nil
    EML.Refresh()
end

function EML.raid.ClearUnassigned()
    if EML.raid.confirmDelete ~= "unassigned" then return end
    EZMasterLootDB.history = {}
    EML.raid.ResetHistoryView()
    EML.Refresh()
end

-- addRecord, when given, shows only the open record's card with its loot underneath.
function EML.raid.RenderList(y, addRecord)
    if not addRecord and mainFrame.historySearch then
        mainFrame.historySearch:ClearFocus()
        mainFrame.historySearch:Hide()
    end
    if EML.raid.zone and not EML.raid.active and not testMode then
        y = EML.raid.AddBanner(y)
    end
    local function addRow(raid, name, detail, history, recording)
        local row = AcquireRow("raidListRow", EML.raid.CreateListRow)
        row:SetSize(329, 46)
        row:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 0, y)
        row.raid = raid
        row.text:SetText(name)
        row.date:SetText(detail .. "  |  " .. #history .. (#history == 1 and " award" or " awards")
            .. (recording and "  |  |cff80d999recording|r" or ""))
        local open = addRecord and raid == EML.raid.selected
        row.disclosure:SetText(open and "-" or "+")
        -- The chevron art points right; turn it down while the record is open.
        row.chevron:SetRotation(open and -math.pi / 2 or 0)
        SetRowSelected(row, open)
        row.background:SetColorTexture(0.11, 0.115, 0.14, 1)
        local r, g, b = EML.raid.Color(raid)
        row.text:SetTextColor(r, g, b)
        row.stripe:SetColorTexture(r, g, b, 1)
        row.selection:SetColorTexture(r, g, b, 1)
        row:SetScript("OnClick", function() EML.raid.Browse(raid, open) end)
        local key = raid or "unassigned"
        row.deleteButton.tooltip = raid and "Delete this raid record" or "Clear unsorted loot (raid records are kept)"
        row.deleteButton:Show()
        row.deleteButton:SetScript("OnClick", function()
            if raid and not EML.raid.CanDelete(raid) then return end
            EML.raid.confirmDelete = key
            EML.Refresh()
        end)
        y = y - 50
        if EML.raid.confirmDelete == key then
            AddHint(raid and "Delete this raid record and its loot?" or "Clear all unsorted loot?", y - 5)
            local confirm = AddActionButton("raidDeleteConfirm", {"CONFIRM", nil, 1, 0.47, 0.40}, 75, 22,
                raid and "Permanently delete this raid record" or "Permanently clear unsorted loot", function()
                    if raid then EML.raid.Delete(raid) else EML.raid.ClearUnassigned() end
                end)
            confirm:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 179, y)
            local cancel = AddActionButton("raidDeleteCancel", {"CANCEL", nil, 0.8, 0.8, 0.8}, 70, 22,
                "Keep this history", function()
                    EML.raid.confirmDelete = nil
                    EML.Refresh()
                end)
            cancel:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 259, y)
            y = y - 28
        end
        if open then y = addRecord(y) end
    end
    local function addHeader(title)
        AddLabel(rowsFrame, "|cff9ba1ad" .. title .. "|r", y - 2, "GameFontHighlightSmall")
        y = y - 20
    end
    local week
    if not addRecord or not EML.raid.selected then
        -- The Global card has no record of its own, so its count spans every history.
        local all = {}
        for i = 1, #EZMasterLootDB.history do all[#all + 1] = EZMasterLootDB.history[i] end
        for _, raid in ipairs(EZMasterLootDB.raids) do
            for i = 1, #raid.history do all[#all + 1] = raid.history[i] end
        end
        addRow(nil, "Global", "All raids and unsorted loot", all)
    end
    for _, raid in ipairs(EZMasterLootDB.raids) do
        if not addRecord or raid == EML.raid.selected then
            local title = EML.raid.WeekTitle(raid)
            if title ~= week then
                week = title
                addHeader(title)
            end
            addRow(raid, raid.name, EML.raid.FormatDate(raid), raid.history, raid == EML.raid.active)
        end
    end
    return y
end

function EML.raid.AddUseButton(y)
    local selected = EML.raid.selected
    if not (selected and EML.raid.zone and selected ~= EML.raid.active) then return y end
    local useButton = AddActionButton("raidUse", {"USE", nil, 1, 0.78, 0.43}, 55, 22,
        "Resume the selected raid record in its matching instance", function()
            if testMode then
                print("|cffff5555EZMasterLoot:|r Switch to live mode before resuming a raid record.")
            elseif EML.raid.selected ~= selected then
                print("|cffff5555EZMasterLoot:|r Raid selection changed; select USE again.")
            elseif EML.raid.Use(selected) then
                EML.raid.Browse(selected)
            end
        end)
    useButton:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 0, y)
    return y - 28
end

local function RefreshHistory(y, classes)
    local viewing = EML.raid.readOnly
    local history = viewing and EML.Sync.History() or EML.raid.History()
    local selectedRaid = not viewing and EML.raid.selected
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
    if selectedRaid then
        for key, participant in pairs(selectedRaid.participants) do
            allPlayerNames[key] = participant.name
            playerClasses[key] = participant.class
            if string.find(key, query, 1, true) then
                playerNames[key], playerEntries[key] = participant.name, {}
                players[#players + 1] = key
            end
        end
    end
    for _, entry in ipairs(history) do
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

    local function AddRecord(y)
        if not viewing then y = EML.raid.AddUseButton(y) end
    local search = AcquireRow("historySearch", CreateHistorySearch)
    mainFrame.historySearch = search
    search:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 0, y)
    if search:GetText() ~= historySearch then search:SetText(historySearch) end
    if historySearch == "" then search.placeholder:Show() else search.placeholder:Hide() end
    y = y - 34
    y = AddRecentHistory(y, history, playerClasses, itemSearch)

    if #history == 0 and #players == 0 then
        AddHint(viewing and "No awards to show yet." or "No loot history yet. Award loot to build your history.", y)
        y = y - 24
    elseif itemSearch then
        y = AddHistoryItems(items, y, classes, nil, true)
    elseif #players == 0 then
        AddHint("No matching items or players. Try a different search.", y)
        y = y - 24
    else
        for _, playerKey in ipairs(players) do
            local selectedPlayer = playerKey
            local expanded = playerKey == historyExpandedPlayer
            local row = AcquireRow("historyPlayerRow", CreateHistoryPlayerRow)
            row:SetSize(329, 28)
            row:SetPoint("TOPLEFT", 0, y)
            row.text:SetText(playerNames[playerKey])
            SetClassTextColor(row.text, playerClasses[playerKey], 1, 0.82, 0)
            local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[playerClasses[playerKey] or ""]
            if color then
                row.stripe:SetColorTexture(color.r, color.g, color.b, 1)
            else
                row.stripe:SetColorTexture(1, 0.82, 0, 1)
            end
            row.disclosure:SetText(expanded and "-" or "+")
            row.chevron:SetRotation(expanded and -math.pi / 2 or 0)
            row.expanded = expanded
            local count = #playerEntries[playerKey]
            local standing
            if viewing then
                standing = EML.Sync.Standing(playerKey)
            elseif selectedRaid then
                standing = selectedRaid.plusPlayers[playerKey]
            end
            row.count:SetText(tostring(count))
            row.unit:SetText((count == 1 and "item" or "items")
                .. (standing and ("  |cffffc66d+" .. standing.count .. "|r") or ""))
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
            if count > 0 and expanded and not viewing then row.deleteButton:Show() else row.deleteButton:Hide() end
            row.deleteButton:SetScript("OnClick", function()
                RequestHistoryDelete(selectedPlayer, nil, playerEntries[selectedPlayer])
            end)
            row:SetScript("OnEnter", function(self)
                if count > 0 and not viewing then self.deleteButton:Show() end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(ColorPlayerName(playerNames[selectedPlayer], playerClasses[selectedPlayer]))
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", function(self)
                if not self.expanded and not self:IsMouseOver() then self.deleteButton:Hide() end
                GameTooltip:Hide()
            end)
            y = y - 32
            y = AddHistoryDeleteControls(y, selectedPlayer, nil)
            if expanded then y = AddHistoryItems(items, y, classes, playerClasses[playerKey]) end
        end
    end
        return y
    end

    -- With no raid records, Global is the only card, so it stays open.
    if viewing then return AddRecord(y) end
    local open = not EML.raid.listOpen or not EML.raid.HasRecords()
    return EML.raid.RenderList(y, open and AddRecord or nil)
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

function EML.raid.PlusMenu(y, player, reset, run, remove)
    local resetButton = AddActionButton("plusReset", {"RESET", nil, 0.65, 0.68, 0.72}, 70, 22, reset[7], function()
        EML.raid.plusMenu = nil
        run(player, reset)
        EML.Refresh()
    end)
    resetButton:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 179, y)
    local removeButton = AddActionButton("plusRemove", {"REMOVE", nil, 1, 0.47, 0.40}, 75, 22,
        "Delete this player's +1 record (loot history is kept)", remove)
    removeButton:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 254, y)
    return y - 29
end

function EML.raid.CreateRulesCard(key, title)
    local card = CreateFrame("Frame", nil, rowsFrame)
    card.rulesCard = "own"
    card:SetSize(329, 164)
    card:EnableMouse(true)
    EML.CreateCard(card, 0, 0, 329, 164)
    local box = card:CreateTexture(nil, "ARTWORK")
    box:SetPoint("TOPLEFT", 8, -30)
    box:SetSize(313, 92)
    EML.RoundTexture(box)
    box:SetColorTexture(0.055, 0.06, 0.075, 1)
    local heading = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    heading:SetPoint("TOPLEFT", 10, -10)
    heading:SetText(title)
    local counter = card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    counter:SetPoint("TOPRIGHT", -10, -12)
    local edit = CreateFrame("EditBox", nil, card)
    card.edit = edit
    edit:SetPoint("TOPLEFT", 16, -36)
    edit:SetSize(297, 80)
    edit:SetMultiLine(true)
    edit:SetFontObject("GameFontHighlight")
    edit:SetAutoFocus(false)
    edit:EnableMouse(true)
    edit:SetScript("OnTextChanged", function(self)
        local text = self:GetText()
        -- Chat announcements are a single line, so pasted line breaks become spaces.
        if text:find("[\r\n]") then
            self:SetText((text:gsub("[\r\n]+", " ")))
            return
        end
        EZMasterLootDB[key] = text
        counter:SetText((#text > 255 and "|cffff5555" or "") .. #text .. " / 255")
    end)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    card:SetScript("OnMouseDown", function() edit:SetFocus() end)
    local hint = card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    card.hint = hint
    hint:SetPoint("BOTTOMLEFT", 10, 15)
    hint:SetText("Posts to raid chat")
    card.announce = CreateActionButton(card)
    card.announce:SetPoint("BOTTOMRIGHT", -8, 8)
    return card
end

function EML.RenderLootRules(y)
    local function addField(key, title, announceName)
        local card = AcquireRow(key .. "Card", function() return EML.raid.CreateRulesCard(key, title) end)
        card:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 0, y)
        local input, announce = card.edit, card.announce
        mainFrame[key .. "Edit"] = input
        mainFrame[key .. "AnnounceButton"] = announce
        if input:GetText() ~= EZMasterLootDB[key] then input:SetText(EZMasterLootDB[key]) end
        ConfigureActionButton(announce, {"Announce", nil, 0.08, 0.07, 0.05}, 80, 24,
            "Announce " .. announceName .. " in raid chat", function()
                if activeTab ~= "rules" or not mainFrame:IsShown() then
                    print("|cffff5555EZMasterLoot:|r Open Loot Rules before announcing.")
                    return
                end
                EML.AnnounceInfo(key, announceName)
            end)
        announce.background:SetColorTexture(0.79, 0.59, 0.25, 1)
        -- The font's default black shadow smears dark text on the gold fill.
        announce.text:SetShadowColor(0, 0, 0, 0)
        announce.highlight:SetColorTexture(1, 1, 1, 0.15)
        y = y - 172
    end

    addField("lootRules", "Loot rules", "loot rules")
    addField("discordLink", "Discord", "the Discord link")
    AddHint("Saved automatically. Announcements: 255 bytes maximum.", y)
    return y - 20
end

function EML.raid.CreatePlusRow()
    local r = CreateFrame("Frame", nil, rowsFrame)
    r.background = r:CreateTexture(nil, "BACKGROUND")
    r.background:SetAllPoints()
    r.background:SetColorTexture(0.11, 0.12, 0.145, 0.95)
    r.stripe = r:CreateTexture(nil, "ARTWORK")
    r.stripe:SetPoint("TOPLEFT")
    r.stripe:SetPoint("BOTTOMLEFT")
    r.stripe:SetWidth(3)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.text:SetPoint("LEFT", 12, 0)
    r.text:SetWidth(164)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    r.countBox = r:CreateTexture(nil, "ARTWORK")
    r.countBox:SetPoint("LEFT", 188, 0)
    r.countBox:SetSize(98, 24)
    r.countBox:SetColorTexture(0.055, 0.06, 0.075, 1)
    EML.RoundTexture(r.countBox)
    r.countBox:SetColorTexture(0.055, 0.06, 0.075, 1)
    r.plus = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.plus:SetPoint("CENTER", r.countBox, "CENTER", 0, 0)
    r.plus:SetWidth(40)
    r.plus:SetWordWrap(false)
    r.iconButtons = {}
    -- name, texture, left edge, width, icon size
    for _, spec in ipairs({
        {"-", "minus", 190, 26, 14},
        {"+", "plus", 258, 26, 14},
        {"MENU", "more", 300, 20, 16},
    }) do
        local button = CreateDeleteButton(r)
        button:SetSize(spec[4], 20)
        button:SetPoint("RIGHT", r, "LEFT", spec[3] + spec[4], 0)
        button.icon:SetSize(spec[5], spec[5])
        button.icon:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\media\\" .. spec[2] .. ".tga")
        if spec[1] ~= "MENU" then
            button.key = button:CreateTexture(nil, "BACKGROUND")
            button.key:SetAllPoints()
            EML.RoundTexture(button.key)
            button.key:SetColorTexture(0.165, 0.18, 0.215, 1)
            button.color = {0.91, 0.92, 0.93}
            button.icon:SetVertexColor(unpack(button.color))
        end
        button.hoverColor = {1, 0.78, 0.43}
        r.iconButtons[spec[1]] = button
    end
    r:SetSize(329, 30)
    return r
end

function EML.raid.FillPlusRow(row, player, class)
    row.text:SetText(player.name)
    SetClassTextColor(row.text, class, 1, 0.82, 0)
    local color = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
    if color then
        row.stripe:SetColorTexture(color.r, color.g, color.b, 1)
    else
        row.stripe:SetColorTexture(1, 0.82, 0, 1)
    end
    row.plus:SetText("+" .. player.count)
    if player.count > 0 then
        row.plus:SetTextColor(1, 0.78, 0.43)
    else
        row.plus:SetTextColor(0.42, 0.45, 0.50)
    end
end

-- Standings heading and its controls, pinned above the scrolling player list.
function EML.raid.StandingsHeader(hasPlayers, shared)
    local header = mainFrame.plusHeader
    if not header then
        header = CreateFrame("Frame", nil, mainFrame)
        header:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 12, -82)
        header.name = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        header.name:SetPoint("TOPLEFT", 4, 0)
        header.detail = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        header.detail:SetPoint("TOPLEFT", 4, -20)
        header.detail:SetTextColor(0.61, 0.64, 0.68)
        header.divider = header:CreateTexture(nil, "ARTWORK")
        header.divider:SetColorTexture(0.86, 0.65, 0.32, 0.55)
        header.divider:SetSize(329, 1)
        header.divider:SetPoint("TOPLEFT", 0, -37)
        header.reset = CreateDeleteButton(header)
        header.reset.icon:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\media\\reset.tga")
        header.reset.tooltip = "Reset all +1 counts to 0"
        header.clear = CreateDeleteButton(header)
        header.clear.tooltip = "Clear all +1 records"
        for button, x in pairs({[header.reset] = 282, [header.clear] = 306}) do
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", header, "TOPLEFT", x, -7)
        end
        header.prompt = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        header.prompt:SetPoint("TOPLEFT", 4, -51)
        header.prompt:SetTextColor(0.61, 0.64, 0.68)
        header.confirm = CreateActionButton(header)
        header.confirm:SetPoint("TOPLEFT", header, "TOPLEFT", 179, -46)
        header.cancel = CreateActionButton(header)
        header.cancel:SetPoint("TOPLEFT", header, "TOPLEFT", 259, -46)
        mainFrame.plusHeader = header
    end

    if shared then
        header.name:SetText(shared.name)
        header.detail:SetText(shared.detail)
        for _, control in ipairs({header.reset, header.clear, header.prompt, header.confirm, header.cancel}) do
            control:Hide()
        end
        header:SetSize(329, 42)
        header:Show()
        mainFrame.scroll:SetPoint("TOPLEFT", 12, -124)
        return
    end

    local raid = EML.raid.active
    header.name:SetText(testMode and "|cffffc66dTEST MODE|r" or raid and raid.name or "Global")
    header.detail:SetText(testMode and "Simulated standings" or raid and EML.raid.FormatDate(raid)
        or "Not tied to a raid")

    local displayedPlayers = PlusPlayers()
    local function Blocked()
        if not EZMasterLootDB.plusEnabled then
            print("|cffff5555EZMasterLoot:|r MS>OS+1 is disabled in Settings.")
            return true
        end
        if PlusPlayers() ~= displayedPlayers then
            confirmClearPlus = false
            print("|cffff5555EZMasterLoot:|r Standings changed; select the icon again.")
            EML.Refresh()
            return true
        end
    end
    for button, reset in pairs({[header.reset] = true, [header.clear] = false}) do
        button:SetScript("OnClick", function()
            if Blocked() then return end
            confirmDeletePlus, EML.raid.plusMenu = nil, nil
            confirmClearPlus, EML.raid.confirmReset = displayedPlayers, reset
            EML.Refresh()
        end)
        if hasPlayers then button:Show() else button:Hide() end
    end

    local height = 42
    if hasPlayers and confirmClearPlus then
        local reset = EML.raid.confirmReset
        header.prompt:SetText(reset and "Reset all counts to +0?" or "Clear all +1 records?")
        ConfigureActionButton(header.confirm, {"CONFIRM", nil, 1, 0.47, 0.40}, 75, 22,
            reset and "Set every player's +1 count to 0" or "Permanently clear all +1 records", function()
                if Blocked() or not confirmClearPlus or EML.raid.confirmReset ~= reset then return end
                if reset then
                    for _, player in pairs(displayedPlayers) do player.count = 0 end
                elseif testMode then
                    testPlusPlayers = {}
                elseif EML.raid.active then
                    EML.raid.active.plusPlayers = {}
                else
                    EZMasterLootDB.plusPlayers = {}
                end
                confirmClearPlus = false
                EML.Refresh()
            end)
        ConfigureActionButton(header.cancel, {"CANCEL", nil, 0.8, 0.8, 0.8}, 70, 22, "Keep these records", function()
            confirmClearPlus = false
            EML.Refresh()
        end)
        header.prompt:Show()
        header.confirm:Show()
        header.cancel:Show()
        height = 74
    else
        header.prompt:Hide()
        header.confirm:Hide()
        header.cancel:Hide()
    end
    header:SetSize(329, height)
    header:Show()
    mainFrame.scroll:SetPoint("TOPLEFT", 12, -(82 + height))
end

function EML.Refresh()
    if not mainFrame then CreateMainWindow() end
    EML.UpdateActiveRollBar()
    if confirmClearPlus and confirmClearPlus ~= PlusPlayers() then confirmClearPlus = false end
    if activeTab ~= "history" then historyDelete = nil end
    if activeTab ~= "plus" or not EZMasterLootDB.plusEnabled then
        confirmDeletePlus, EML.raid.plusMenu = nil, nil
    end
    ClearRows()
    if mainFrame.plusHeader and mainFrame.plusHeader:IsShown() then
        mainFrame.plusHeader:Hide()
        mainFrame.scroll:SetPoint("TOPLEFT", 12, -78)
    end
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
    
    if activeTab == "rules" and EML.Sync and EML.Sync.Active() then
        y = EML.RenderMirrorRules(y)
    elseif activeTab == "rules" then
        y = EML.RenderLootRules(y)
    elseif activeTab == "plus" and EML.Sync and EML.Sync.Active() then
        y = EML.RenderMirrorStandings(y, classes)
    elseif activeTab == "plus" and not testMode and EML.raid.zone and not EML.raid.active then
        AddHint("Select or start a raid in History to use raid standings.", y)
        y = y - 24
    elseif activeTab == "plus" and not EZMasterLootDB.plusEnabled then
        AddHint("Enable MS > OS +1 in Settings to use saved records.", y)
        y = y - 24
    elseif activeTab == "plus" then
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
                    confirmClearPlus, confirmDeletePlus = false, nil
                    EML.raid.plusMenu = EML.raid.plusMenu ~= selected and selected or nil
                    EML.Refresh()
                end)
                y = y - 33
                if EML.raid.plusMenu == selected then
                    y = EML.raid.PlusMenu(y, selected, plusActions[3], RunPlusAction, function()
                        local players = PlusPlayers()
                        local key = string.lower(CleanName(selected.name))
                        if activeTab ~= "plus" or not mainFrame:IsShown() or not EZMasterLootDB.plusEnabled
                            or players[key] ~= selected then
                            print("|cffff5555EZMasterLoot:|r This player entry is no longer available.")
                            return
                        end
                        EML.raid.plusMenu = nil
                        confirmClearPlus = false
                        confirmDeletePlus = {
                            players = players, key = key, player = selected,
                            name = selected.name, count = selected.count,
                        }
                        EML.Refresh()
                    end)
                end
                y = AddPlusDeleteControls(y, selected)
            end
        end
    elseif activeTab == "history" and EML.Sync and EML.Sync.Active() then
        y = EML.RenderMirrorHistory(y, classes)
    elseif activeTab == "history" then
        EML.raid.readOnly = false
        y = RefreshHistory(y, classes)
    elseif EML.Sync and EML.Sync.Active() then
        y = EML.RenderMirror(y, classes)
    else
        -- Loot tab (default)
        if testMode then
            AddLabel(rowsFrame, "|cffffc66dTEST MODE|r  |cff9ba1adsimulated loot; no real items move|r",
                y, "GameFontHighlight")
            y = y - 24
        end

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
        -- The selected item leads; the rest follow under "NEXT ITEMS".
        local hasSelected
        for index, data in ipairs(displaySlots) do
            if not data.roll and currentActiveSlot == data.slot then
                table.insert(displaySlots, 1, table.remove(displaySlots, index))
                hasSelected = true
                break
            end
        end
        for index, slotData in ipairs(displaySlots) do
            if index == 2 and hasSelected then
                AddLabel(rowsFrame, "|cff8c94a6NEXT ITEMS|r", y - 8, "GameFontHighlightSmall")
                y = y - 28
            end
            local slot = slotData.slot
            local detached = slotData.roll ~= nil
            local activeRoll = slotData.roll or GetActiveRollForSlot(slot)
            local selected = not detached and currentActiveSlot == slot
            local row = AcquireRow("loot", function()
                local r = CreateListRow("loot")
                r.subtitle = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                r.subtitle:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 10, 1)
                return r
            end)
            row:SetSize(329, 50)
            row:SetPoint("TOPLEFT", 0, y)
            local item = slotData.link or slotData.name or ItemName(slot)
            local subtitle = detached and "Unlinked roll" or (not testMode and currentCorpseName) or nil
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
            y = y - 54

            if selected then
                local track = AcquireRow("itemTrack", function()
                    local texture = rowsFrame:CreateTexture(nil, "BACKGROUND")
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
                AddLabel(rowsFrame, activeRoll.finished and "ROLL COMPLETE" or "ACTIVE ROLL",
                    y - 8, "GameFontNormalLarge")
                local cancelRight = 329
                if not activeRoll.finished then
                    local countdown = AddLabel(rowsFrame, "|cffffc66d"
                        .. math.max(0, math.ceil(activeRoll.deadline - GetTime())) .. "s|r", y - 8, "GameFontNormalLarge")
                    countdown:ClearAllPoints()
                    countdown:SetPoint("TOPRIGHT", rowsFrame, "TOPLEFT", 325, y - 8)
                    cancelRight = 276
                end

                local barBackground = AcquireRow("rollBarBackground", function()
                    return rowsFrame:CreateTexture(nil, "BACKGROUND")
                end)
                barBackground:SetPoint("TOPLEFT", 0, y - 46)
                barBackground:SetSize(329, 5)
                barBackground:SetColorTexture(0.165, 0.18, 0.215, 1)
                local bar = AcquireRow("rollBar", function()
                    return rowsFrame:CreateTexture(nil, "ARTWORK")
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
                local statusLabel = AddLabel(rowsFrame, status, y - 28, "GameFontHighlightSmall")
                statusLabel:SetWidth(321)
                statusLabel:SetWordWrap(false)

                local resetBtn = AddActionButton("resetAction",
                    {activeRoll.finished and "Clear roll" or "Cancel roll", nil, 0.65, 0.68, 0.72}, 80, 20,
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
                resetBtn.border:SetColorTexture(0, 0, 0, 0)
                resetBtn.background:SetColorTexture(0, 0, 0, 0)
                resetBtn.sheen:Hide()
                resetBtn.topEdge:Hide()
                resetBtn:SetPoint("TOPRIGHT", rowsFrame, "TOPLEFT", cancelRight, y - 6)

                y = y - 58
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
                        row.stripe = row:CreateTexture(nil, "ARTWORK")
                        row.stripe:SetPoint("TOPLEFT")
                        row.stripe:SetPoint("BOTTOMLEFT")
                        row.stripe:SetWidth(3)
                        row.topEdge:Hide()
                        row.rank = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        row.rank:SetPoint("LEFT", 10, 0)
                        row.rank:SetWidth(16)
                        row.rank:SetTextColor(0.55, 0.58, 0.64)
                        row.crown:SetPoint("LEFT", 10, 0)
                        row.tieBadge:SetPoint("LEFT", 7, 0)
                        row.text:SetPoint("LEFT", 32, 0)
                        row.specBox = row:CreateTexture(nil, "ARTWORK")
                        row.specBox:SetPoint("LEFT", 154, 0)
                        row.specBox:SetSize(30, 18)
                        row.specBox:SetColorTexture(0.055, 0.06, 0.075, 1)
                        EML.RoundTexture(row.specBox)
                        row.specBox:SetColorTexture(0.055, 0.06, 0.075, 1)
                        row.spec = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                        row.spec:SetPoint("CENTER", row.specBox, "CENTER", 0, 0)
                        row.plus:SetPoint("LEFT", 186, 0)
                        row.plus:SetWidth(32)
                        row.score:SetFontObject("GameFontNormalLarge")
                        row.score:SetPoint("LEFT", 224, 0)
                        row.score:SetTextColor(0.91, 0.92, 0.93)
                        row.appear = EML.CreateFade(row, 0, 1, 0.15)
                        return row
                    end)
                    r:SetSize(329, 34)
                    r:SetPoint("TOPLEFT", 0, y)
                    r.appear:Stop()
                    if mainFrame:IsShown() and not entry.seenInMain then
                        entry.seenInMain = true
                        r.appear:Play()
                    end
                    r.winnerGlow.animation:Stop()
                    r.winnerGlow:Hide()
                    local isLeader = leader and not rollCopies.WasAwarded(activeRoll, entry.name)
                        and SameRollPriority(activeRoll, entry, leader)
                    local class = PlusClass(classes, entry.name)
                    local color = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
                    if color then
                        r.stripe:SetColorTexture(color.r, color.g, color.b, 1)
                    else
                        r.stripe:SetColorTexture(0.36, 0.39, 0.44, 1)
                    end
                    if isLeader and not activeRoll.awarded and not activeRoll.trackingInterrupted and ties == 1 then
                        r.crown:SetVertexColor(1, activeRoll.finished and 0.82 or 0.67,
                            activeRoll.finished and 0.38 or 0.25)
                        r.crown:Show()
                    else
                        r.crown:Hide()
                    end
                    if isLeader and not activeRoll.trackingInterrupted and ties > 1 then
                        r.tieBadge:Show()
                    else
                        r.tieBadge:Hide()
                    end
                    if isLeader then
                        r.background:SetColorTexture(0.22, 0.18, 0.11, 0.95)
                    else
                        r.background:SetColorTexture(0.11, 0.12, 0.145, 0.95)
                    end
                    r.rank:SetText(tostring(rank))
                    if r.crown:IsShown() or r.tieBadge:IsShown() then r.rank:Hide() else r.rank:Show() end
                    r.text:SetWidth(116)
                    r.text:SetText(ColorPlayerName(entry.name, class))
                    r.text:SetTextColor(1, 0.82, 0)
                    r.spec:SetText(entry.kind)
                    if entry.kind == "MS" then
                        r.spec:SetTextColor(0.50, 0.85, 0.60)
                    else
                        r.spec:SetTextColor(0.53, 0.73, 0.93)
                    end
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
                    r.score:SetText(tostring(entry.value))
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

EML.IsMasterLooter = IsMasterLooter
function EML.IsTesting()
    return testMode
end

-- What the loot master shares. A record is resent when its signature changes.
function EML.SyncSnapshot(now)
    local records = {}
    local function add(key, fields, extra)
        for i, value in ipairs(fields) do
            fields[i] = IsReadable(value) and tostring(value or ""):gsub("[\t\n]", " ") or "?"
        end
        -- Long links must still fit in one addon message.
        if fields[1] and #fields[1] > 160 then fields[1] = fields[1]:match("%[.-%]") or fields[1]:sub(1, 160) end
        local signature = table.concat(fields, "\t")
        local wire = signature
        if extra then wire = extra(fields) end
        records[#records + 1] = {key = key, signature = signature, wire = wire}
    end
    for index, data in ipairs(lootSlots) do
        local linked = GetActiveRollForSlot(data.slot)
        add("L" .. index, {data.link or data.name or ItemName(data.slot), data.icon or "",
            linked and linked.id or "", currentActiveSlot == data.slot and 1 or 0,
            not testMode and currentCorpseName or ""})
    end
    for _, roll in ipairs(trackedRolls) do
        for _, entry in ipairs(roll.rolls) do
            add("E" .. roll.id .. ":" .. entry.name, {
                entry.value, entry.kind,
                roll.plusEnabled and entry.kind == "MS" and RollPlus(roll, entry) or 0,
                rollCopies.WasAwarded(roll, entry.name) and 1 or 0,
            })
        end
        -- The time left changes constantly, so it is sent along but not part of the signature.
        add("R" .. roll.id, {
            roll.item, roll.icon or "", roll.duration, roll.finished and 1 or 0, roll.plusEnabled and 1 or 0,
            roll.trackingInterrupted and 1 or 0, roll.testMode and 1 or 0,
        }, function(fields)
            local remaining = roll.finished and 0 or math.max(0, math.ceil(roll.deadline - now))
            return table.concat({fields[1], fields[2], fields[3], remaining, fields[4], fields[5],
                fields[6], fields[7]}, "\t")
        end)
    end
    for _, award in ipairs(EML.sharedAwards) do
        if now < award.expires then
            add("A" .. award.id, {award.item, award.icon or "", award.name,
                award.requested and 1 or 0, award.simulated and 1 or 0})
        end
    end

    -- Standings and rules come after the live records, so rolls are always sent first.
    local state, raid = EML.SyncRaid()
    -- History is numbered and picked first, because viewers are told how many entries to expect.
    local shared = {}
    if state ~= "none" then
        local source = state == "raid" and raid.history or EZMasterLootDB.history
        -- Numbered oldest first, so a higher number is always a newer award.
        for i = #source, 1, -1 do
            if not EML.historyIDs[source[i]] then
                EML.lastHistoryID = EML.lastHistoryID + 1
                EML.historyIDs[source[i]] = EML.lastHistoryID
            end
        end
        for _, entry in ipairs(source) do
            -- Outside a raid record, only tonight's awards (or the simulated ones in test mode) are shared.
            if state == "raid" or (state == "test" and entry.simulated)
                or (state == "global" and not entry.simulated and entry.at and time() - entry.at < 43200) then
                shared[#shared + 1] = entry
            end
        end
    end
    add("M", {state, raid and raid.name or "", raid and raid.started or "", raid and raid.label or "",
        EZMasterLootDB.plusEnabled and 1 or 0, raid and raid.id or "", #shared})
    if state ~= "none" and EZMasterLootDB.plusEnabled then
        local players = state == "test" and EML.raid.Players() or raid and raid.plusPlayers
            or EZMasterLootDB.plusPlayers
        for key, player in pairs(players) do
            add("P:" .. key, {player.name, player.count, player.class or ""})
        end
    end
    for _, key in ipairs({"lootRules", "discordLink"}) do
        local text, position, part = EZMasterLootDB[key], 1, 0
        while position <= #text do
            local stop = math.min(position + 149, #text)
            -- Never split a multi-byte character.
            while stop < #text and stop > position and text:byte(stop + 1) >= 128 and text:byte(stop + 1) < 192 do
                stop = stop - 1
            end
            part = part + 1
            add("T" .. key .. ":" .. part, {text:sub(position, stop)})
            position = stop + 1
        end
    end

    -- History is the largest part, so it goes last, newest award first.
    if state ~= "none" then
        -- Roll details somebody asked for go ahead of the rest of the history.
        for _, id in ipairs(EML.rollRequests) do
            for _, entry in ipairs(shared) do
                if EML.historyIDs[entry] == id then
                    local snapshot = type(entry.rollHistory) == "table" and entry.rollHistory
                    local rolls = snapshot and type(snapshot.entries) == "table" and snapshot.entries
                    add("Q" .. id, {rolls and #rolls or -1, snapshot and snapshot.finished and 1 or 0,
                        snapshot and snapshot.plusEnabled == false and 0 or 1,
                        snapshot and snapshot.trackingInterrupted and 1 or 0})
                    for index, roll in ipairs(rolls or {}) do
                        add("X" .. id .. ":" .. index, {roll.name or "Unknown", roll.value or "", roll.kind or "",
                            roll.plus or "", roll.class or ""})
                    end
                end
            end
        end
        for _, entry in ipairs(shared) do
            local item = tostring(entry.item or "Unknown item")
            if #item > 130 then item = item:match("%[.-%]") or item:sub(1, 130) end
            add("H" .. EML.historyIDs[entry], {item, entry.recipient or "Unknown", entry.class or "",
                entry.method or "Unknown", entry.roll or "", entry.time or "", entry.simulated and 1 or 0})
        end
    end
    return records
end

EML.historyIDs, EML.lastHistoryID = setmetatable({}, {__mode = "k"}), 0
EML.rollRequests = {}

-- Only the last few awards that viewers hovered keep their roll details shared.
function EML.ShareRolls(id)
    for index, requested in ipairs(EML.rollRequests) do
        if requested == id then
            table.remove(EML.rollRequests, index)
            break
        end
    end
    table.insert(EML.rollRequests, id)
    if #EML.rollRequests > 8 then table.remove(EML.rollRequests, 1) end
end

-- The raid viewers are shown: the active one, or the last one after stepping outside it.
function EML.SyncRaid()
    if testMode then return "test" end
    if EML.raid.active then
        EML.raid.shared = EML.raid.active
    elseif EML.raid.zone then
        return "none"
    end
    for _, raid in ipairs(EZMasterLootDB.raids) do
        if raid == EML.raid.shared then return "raid", raid end
    end
    return "global"
end

local function AddMirrorStatus(y)
    local age = EML.Sync.Age()
    if age >= EML.Sync.STALE_SECONDS then
        AddHint("Connection lost. Last updated " .. math.floor(age) .. "s ago.", y)
        y = y - 24
    end
    return y
end

function EML.RenderMirrorStandings(y, classes)
    local info, players = EML.Sync.Standings()
    if not info then
        AddHint("Waiting for the loot master's standings.", y)
        return y - 24
    end
    local title, detail = "Global", "Not tied to a raid"
    if info.state == "test" then
        title, detail = "|cffffc66dTEST MODE|r", "Simulated standings"
    elseif info.state == "raid" then
        title, detail = info.name, EML.raid.FormatDate(info)
    elseif info.state == "none" then
        title, detail = "Standings", "No raid record selected"
    end
    EML.raid.StandingsHeader(false, {name = title, detail = detail})
    y = AddMirrorStatus(y)
    if info.state == "none" then
        AddHint("The loot master has not chosen a raid record.", y)
        return y - 24
    elseif not info.plusEnabled then
        AddHint("The loot master has MS > OS +1 turned off.", y)
        return y - 24
    elseif #players == 0 then
        AddHint("No players recorded yet.", y)
        return y - 24
    end
    for _, player in ipairs(players) do
        local row = AcquireRow("mirrorPlayer", function()
            local r = EML.raid.CreatePlusRow()
            for _, button in pairs(r.iconButtons) do button:Hide() end
            return r
        end)
        row:SetPoint("TOPLEFT", 0, y)
        EML.raid.FillPlusRow(row, player, PlayerClass(classes, player.name, player))
        y = y - 33
    end
    return y
end

function EML.RenderMirrorHistory(y, classes)
    EML.raid.readOnly = true
    local leader = CleanName(EML.Sync.Leader())
    AddLabel(rowsFrame, "Viewing " .. ColorPlayerName(leader, PlusClass(classes, leader))
        .. "'s history", y, "GameFontHighlight")
    y = AddMirrorStatus(y - 22)
    local info = EML.Sync.Standings()
    if not info or info.state == "none" then
        -- The search box is otherwise kept across redraws.
        if mainFrame.historySearch then mainFrame.historySearch:Hide() end
        AddHint(info and "The loot master has not chosen a raid record."
            or "Waiting for the loot master's history.", y)
        return y - 24
    end
    local title = "Outside a raid record, last 12 hours"
    if info.state == "test" then
        title = "|cffffc66dTEST MODE|r  simulated awards"
    elseif info.state == "raid" then
        title = info.name .. "  |cff9ba1ad" .. EML.raid.FormatDate(info) .. "|r"
    end
    AddLabel(rowsFrame, title, y, "GameFontNormal")
    return RefreshHistory(y - 22, classes)
end

function EML.RenderMirrorRules(y)
    local leader = CleanName(EML.Sync.Leader())
    AddLabel(rowsFrame, "Viewing " .. ColorPlayerName(leader, PlusClass(RosterClasses(), leader))
        .. "'s rules", y, "GameFontHighlight")
    y = AddMirrorStatus(y - 24)
    for _, field in ipairs({{"lootRules", "Loot rules"}, {"discordLink", "Discord"}}) do
        local key = field[1]
        local card = AcquireRow(key .. "MirrorCard", function()
            local c = EML.raid.CreateRulesCard(key, field[2])
            c.rulesCard = "mirror"
            c.announce:Hide()
            c.hint:SetText("Click the text to select and copy it")
            -- Still an edit box so the text can be copied; typing is undone.
            c.edit:SetScript("OnTextChanged", function(self)
                if self:GetText() ~= c.value then self:SetText(c.value) end
            end)
            c.edit:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
            return c
        end)
        card:SetPoint("TOPLEFT", rowsFrame, "TOPLEFT", 0, y)
        card.value = EML.Sync.Text(key)
        if card.edit:GetText() ~= card.value then card.edit:SetText(card.value) end
        y = y - 172
    end
    return y
end

function EML.MirrorActiveRoll()
    if EML.Sync.Age() >= EML.Sync.STALE_SECONDS then return nil end
    for _, roll in ipairs(EML.Sync.Rolls()) do
        if not roll.finished then return roll end
    end
end

local function RedrawMirror()
    if not (mainFrame and mainFrame:IsShown()) then return EML.UpdateActiveRollBar() end
    local tooltip = mainFrame.historyRollTooltip
    local offset = tooltip and tooltip:IsShown() and tooltip.scroll:GetVerticalScroll()
    EML.Refresh()
    -- Redrawing closes the roll tooltip, so reopen it for the award still under the mouse.
    if not (EML.raid.readOnly and mainFrame.scroll:IsMouseOver()) then return end
    for index = 1, rowsFrame.used.historyDetail or 0 do
        local row = rowsFrame.pool.historyDetail[index]
        if row:IsMouseOver() then
            row:GetScript("OnEnter")(row)
            if offset then mainFrame.historyRollTooltip.scroll:SetVerticalScroll(offset) end
            return
        end
    end
end

function EML.SyncChanged()
    if EML.Sync.Active() then
        for _, roll in ipairs(EML.Sync.Rolls()) do
            if not roll.finished then
                roll.watched = true
            elseif roll.watched then
                roll.watched = nil
                local leader, ties = rollCopies.Leader(roll)
                local text = "|cffb0b0b0No rolls received|r"
                if leader then
                    local name = ColorPlayerName(leader.name, PlusClass(RosterClasses(), leader.name))
                    text = (ties > 1 and "|cffffc66dTie (" .. ties .. "):|r [" or "|cff80e699Winner:|r [")
                        .. leader.kind .. "] " .. name .. " (" .. leader.value .. ")"
                end
                if roll.trackingInterrupted then text = "|cffff7777Verify:|r " .. text end
                local bar = EML.activeRollBar
                table.insert(EML.activeRollResults, 1, {
                    item = (roll.testMode and "|cff33ff99[TEST]|r " or "") .. EML.DisplayItem(roll.item),
                    link = roll.item, icon = roll.icon, text = text,
                    expires = GetTime() + EZMasterLootDB.minibarSeconds,
                    shownInMinibar = bar and bar:IsShown() and bar.row:IsShown() and bar.row.rollSession == roll,
                })
            end
        end
    end
    RedrawMirror()
end

local mirrorClock
function EML.UpdateMirror(now)
    if not (EML.Sync and EML.Sync.Active()) then return end
    local roll, age = EML.MirrorActiveRoll(), EML.Sync.Age()
    local clock = (roll and math.max(0, math.ceil(roll.deadline - now)) or "")
        .. ":" .. (age >= EML.Sync.STALE_SECONDS and math.floor(age / 15) or "")
    if clock ~= mirrorClock then
        mirrorClock = clock
        RedrawMirror()
    end
    if not roll then return end
    if mainFrame and mainFrame:IsShown() and activeTab == "loot" then
        for i = 1, (rowsFrame.used.rollBar or 0) do
            local bar = rowsFrame.pool.rollBar[i]
            if bar.rollSession == roll then UpdateRollBar(bar, roll, now) end
        end
    end
    local minibar = EML.activeRollBar
    if minibar and minibar:IsShown() and minibar.row:IsShown() then
        EML.UpdateCountdownBar(minibar.row.progress, roll, now, 200)
    end
end

-- The Loot tab for someone following the loot master: everything shown, nothing to press.
function EML.RenderMirror(y, classes)
    local leader = CleanName(EML.Sync.Leader())
    AddLabel(rowsFrame, "Viewing " .. ColorPlayerName(leader, PlusClass(classes, leader))
        .. "'s loot", y, "GameFontHighlight")
    y = y - 24
    local age = EML.Sync.Age()
    if age >= EML.Sync.STALE_SECONDS then
        AddHint("Connection lost. Last updated " .. math.floor(age) .. "s ago.", y)
        y = y - 24
    end

    local function itemRow(data)
        local item = data.item
        local row = AcquireRow("mirrorItem", function()
            local r = CreateListRow("loot")
            r.subtitle = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            r.subtitle:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 10, 1)
            return r
        end)
        row:SetSize(329, 50)
        row:SetPoint("TOPLEFT", 0, y)
        row.text:ClearAllPoints()
        if data.subtitle then
            row.text:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, -2)
        else
            row.text:SetPoint("LEFT", row.icon, "RIGHT", 10, 0)
        end
        row.subtitle:SetText(data.subtitle or "")
        row.text:SetText(EML.DisplayItem(item))
        row.icon:SetTexture(data.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        local red, green, blue = ItemAccent(item)
        row.qualityEdge:SetColorTexture(red, green, blue, 0.85)
        row.iconBorder:SetColorTexture(red, green, blue, 0.9)
        SetRowSelected(row, data.selected)
        row.background:SetColorTexture(0.11, 0.115, 0.14, 1)
        row.trackingLabel:Hide()
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if item:find("|Hitem:", 1, true) and GameTooltip.SetHyperlink then
                GameTooltip:SetHyperlink(item)
            else
                GameTooltip:SetText(item)
            end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        y = y - 54
    end

    local function createRollRow()
        local row = CreateListRow("roll")
        row.stripe = row:CreateTexture(nil, "ARTWORK")
        row.stripe:SetPoint("TOPLEFT")
        row.stripe:SetPoint("BOTTOMLEFT")
        row.stripe:SetWidth(3)
        row.topEdge:Hide()
        row.rank = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.rank:SetPoint("LEFT", 10, 0)
        row.rank:SetWidth(16)
        row.rank:SetTextColor(0.55, 0.58, 0.64)
        row.crown:SetPoint("LEFT", 10, 0)
        row.tieBadge:SetPoint("LEFT", 7, 0)
        row.text:SetPoint("LEFT", 32, 0)
        -- With no award buttons, the columns sit further right so full names fit.
        row.specBox = row:CreateTexture(nil, "ARTWORK")
        row.specBox:SetPoint("LEFT", 194, 0)
        row.specBox:SetSize(30, 18)
        EML.RoundTexture(row.specBox)
        row.specBox:SetColorTexture(0.055, 0.06, 0.075, 1)
        row.spec = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.spec:SetPoint("CENTER", row.specBox, "CENTER", 0, 0)
        row.plus:SetPoint("LEFT", 224, 0)
        row.plus:SetWidth(32)
        row.score:SetFontObject("GameFontNormalLarge")
        row.score:SetPoint("LEFT", 254, 0)
        row.score:SetTextColor(0.91, 0.92, 0.93)
        row.won = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.won:SetPoint("RIGHT", -7, 0)
        row.won:SetText("WON")
        return row
    end

    local function rollPanel(roll)
        AddLabel(rowsFrame, (roll.testMode and "|cff33ff99[TEST]|r " or "")
            .. (roll.finished and "ROLL COMPLETE" or "ACTIVE ROLL"), y - 8, "GameFontNormalLarge")
        if not roll.finished then
            local countdown = AddLabel(rowsFrame, "|cffffc66d"
                .. math.max(0, math.ceil(roll.deadline - GetTime())) .. "s|r", y - 8, "GameFontNormalLarge")
            countdown:ClearAllPoints()
            countdown:SetPoint("TOPRIGHT", rowsFrame, "TOPLEFT", 325, y - 8)
        end
        local background = AcquireRow("rollBarBackground", function()
            return rowsFrame:CreateTexture(nil, "BACKGROUND")
        end)
        background:SetPoint("TOPLEFT", 0, y - 46)
        background:SetSize(329, 5)
        background:SetColorTexture(0.165, 0.18, 0.215, 1)
        local bar = AcquireRow("rollBar", function() return rowsFrame:CreateTexture(nil, "ARTWORK") end)
        bar:SetPoint("TOPLEFT", 0, y - 46)
        bar:SetSize(329, 5)
        bar.rollSession = roll
        UpdateRollBar(bar, roll, GetTime())
        local best, ties = rollCopies.Leader(roll)
        local status = "|cff80d997Main spec|r / |cff86b9edOff spec|r"
        if best and ties > 1 then
            status = "|cffffc66d" .. (roll.finished and "TIE (" or "TIED LEAD (")
                .. ties .. (roll.finished and ") - reroll required" or ")") .. "|r"
        elseif best and roll.awarded then
            status = "NEXT: " .. ColorPlayerName(best.name, PlusClass(classes, best.name))
                .. " (" .. best.value .. ")"
        elseif not best and roll.awarded and #roll.rolls > 0 then
            status = "ALL ROLLERS AWARDED"
        end
        if roll.trackingInterrupted then status = "|cffff7866TRACKING INTERRUPTED|r" end
        local statusLabel = AddLabel(rowsFrame, status, y - 28, "GameFontHighlightSmall")
        statusLabel:SetWidth(321)
        statusLabel:SetWordWrap(false)
        y = y - 58
        if #roll.rolls == 0 then
            AddLabel(rowsFrame, roll.finished and "|cff9ba1adNo rolls received.|r"
                or "|cff9ba1adWaiting for rolls...|r", y - 4, "GameFontHighlightSmall")
            y = y - 28
        end
        for rank, entry in ipairs(roll.rolls) do
            local r = AcquireRow("mirrorRoll", createRollRow)
            r:SetSize(329, 34)
            r:SetPoint("TOPLEFT", 0, y)
            local won = rollCopies.WasAwarded(roll, entry.name)
            local leading = best and not won and SameRollPriority(roll, entry, best)
            local class = PlusClass(classes, entry.name)
            local color = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
            if color then
                r.stripe:SetColorTexture(color.r, color.g, color.b, 1)
            else
                r.stripe:SetColorTexture(0.36, 0.39, 0.44, 1)
            end
            if leading then
                r.background:SetColorTexture(0.22, 0.18, 0.11, 0.95)
            else
                r.background:SetColorTexture(0.11, 0.12, 0.145, 0.95)
            end
            if leading and ties == 1 and not roll.awarded and not roll.trackingInterrupted then
                r.crown:SetVertexColor(1, roll.finished and 0.82 or 0.67, roll.finished and 0.38 or 0.25)
                r.crown:Show()
            else
                r.crown:Hide()
            end
            if leading and ties > 1 and not roll.trackingInterrupted then r.tieBadge:Show() else r.tieBadge:Hide() end
            r.rank:SetText(tostring(rank))
            if r.crown:IsShown() or r.tieBadge:IsShown() then r.rank:Hide() else r.rank:Show() end
            r.text:SetWidth(158)
            r.text:SetText(ColorPlayerName(entry.name, class))
            r.text:SetTextColor(1, 0.82, 0)
            r.spec:SetText(entry.kind)
            if entry.kind == "MS" then
                r.spec:SetTextColor(0.50, 0.85, 0.60)
            else
                r.spec:SetTextColor(0.53, 0.73, 0.93)
            end
            r.plus:SetText(roll.plusEnabled and (entry.kind == "MS" and ("+" .. entry.finalPlus) or "-") or "")
            r.score:SetText(tostring(entry.value))
            if won then r.won:Show() else r.won:Hide() end
            y = y - 37
        end
        y = y - 12
    end

    -- Same order as the loot master's tab: each roll under its item, the selected item first.
    local unplaced, shown, hasSelected = {}, {}, false
    for _, roll in ipairs(EML.Sync.Rolls()) do unplaced[roll.id] = roll end
    for _, data in ipairs(EML.Sync.Loot()) do
        local slot = {item = data.item, icon = data.icon, subtitle = data.subtitle,
            selected = data.selected, roll = unplaced[data.rollID]}
        if data.rollID then unplaced[data.rollID] = nil end
        if slot.selected then
            table.insert(shown, 1, slot)
            hasSelected = true
        else
            shown[#shown + 1] = slot
        end
    end
    for _, roll in ipairs(EML.Sync.Rolls()) do
        if unplaced[roll.id] then shown[#shown + 1] = {item = roll.item, icon = roll.icon, roll = roll} end
    end
    if #shown == 0 then
        AddHint("Waiting for the loot master to open loot.", y)
        y = y - 24
    end
    for index, slot in ipairs(shown) do
        if index == 2 and hasSelected then
            AddLabel(rowsFrame, "|cff8c94a6NEXT ITEMS|r", y - 8, "GameFontHighlightSmall")
            y = y - 28
        end
        itemRow(slot)
        if slot.roll then rollPanel(slot.roll) end
    end
    return y
end

function EML.raid.ShowPrompt()
    if testMode or not EML.raid.promptRequested or not mainFrame then return end
    -- Someone following the loot master has no record of their own to choose.
    if EML.Sync and EML.Sync.Active() then return end
    EML.raid.promptRequested = nil
    EML.raid.OpenHistory()
    confirmClearPlus = false
    activeTab = "history"
    mainFrame:Show()
    EML.Refresh()
    mainFrame.scroll:SetVerticalScroll(0)
end

function EML.StartRoll(slot)
    EML.StopDemo()
    if not testMode and EML.raid.zone and not EML.raid.active then
        print("|cffff5555EZMasterLoot:|r Select or start a raid record in History before rolling.")
        return
    end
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
        id = rollSerial, slot = slot, item = link, kind = "MS/OS",
        session = currentCorpseID, source = slotData.source, link = slotData.link or (testMode and ItemLink(slot)),
        itemName = slotData.itemName, icon = slotData.icon, quality = slotData.quality,
        rolls = {}, started = time(), awarded = restarted and restarted.awarded or nil,
        distributed = restarted and restarted.distributed or nil,
        testMode = testMode, plusEnabled = EZMasterLootDB.plusEnabled, raidContext = EML.raid.Capture(),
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
    trackedRolls[#trackedRolls + 1] = newRoll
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

-- Item links can load after the loot window opens, leaving the earlier scan without the clicked item.
function EML.RefreshNativeLoot(owner)
    local frame = _G.LootFrame
    if testMode or not frame or owner ~= frame.selectedLootFrame or not IsMasterLooter()
        or NativeLootSelection(owner) then return end
    local slot, link = frame.selectedSlot, frame.selectedItemLink
    if not IsReadable(slot) or type(slot) ~= "number" or not IsReadable(link) or not link
        or ItemLink(slot) ~= link then return end
    BeginLiveLootSession()
    ScanLoot()
end

local function EnableTestMode()
    if #trackedRolls > 0 then
        print("|cffff5555EZMasterLoot:|r Reset or distribute tracked rolls before changing modes.")
        return
    end
    EML.StopDemo()
    EML.ClearFadingMinibarItem()
    CancelAwardConfirmation()
    AbandonNativeAward()
    lootRevision = lootRevision + 1
    CancelPendingAwards()
    confirmClearPlus = false
    confirmDeletePlus = nil
    testMode = true
    testPlusPlayers = {}
    EML.testClasses = {}
    for _, player in ipairs(EML.testPlayers) do EML.testClasses[string.lower(player.name)] = player.class end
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
            link=testLoot[-3], itemName="Fiery Core", source="EZMasterLootTest"},
        {slot=-4, icon="Interface\\Icons\\INV_Misc_Gem_Pearl_04",
            link=testLoot[-4], itemName="Fiery Core", source="EZMasterLootTest"},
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
    EML.StopDemo()
    EML.ClearFadingMinibarItem()
    CancelAwardConfirmation()
    AbandonNativeAward()
    lootRevision = lootRevision + 1
    CancelPendingAwards()
    confirmClearPlus = false
    confirmDeletePlus = nil
    testMode = false
    EML.testClasses = nil
    EML.raid.UpdateLocation()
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
    EML.raid.ShowPrompt()
    print("|cff33ff99EZMasterLoot:|r Test mode disabled.")
end

function EML.ShowMainWindow()
    if not mainFrame then CreateMainWindow() end
    mainFrame:Show()
    EML.Refresh()
end

function EML.ExpandMinibar()
    if not mainFrame then CreateMainWindow() end
    local bar = EML.activeRollBar
    local left, top = bar:GetLeft(), bar:GetTop()
    if IsReadable(left) and IsReadable(top) and type(left) == "number" and type(top) == "number" then
        local ratio = bar:GetScale() / mainFrame:GetScale()
        mainFrame:ClearAllPoints()
        mainFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * ratio, top * ratio)
    end
    EML.ShowMainWindow()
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
    local backdrop = button:CreateTexture(nil, "BACKGROUND")
    backdrop:SetSize(20, 20)
    backdrop:SetPoint("TOPLEFT", 7, -5)
    backdrop:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(20, 20)
    button.icon:SetPoint("TOPLEFT", 7, -5)
    button.icon:SetTexture(EML.MEDIA .. "icon.tga")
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
                local menu = CreateFrame("Frame", "EZMasterLootMinimapMenu", UIParent)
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
                EML.CloseOnEscape(menu, true)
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

-- The Minibar demo only feeds the display: no tracked rolls, history, +1 or chat.
-- Rolls are {seconds after start, EML.testPlayers index, kind, value}.
EML.demoScenes = {
    {item = "|cffa335ee[Thunderfury, Blessed Blade of the Windseeker]|r", icon = "INV_Sword_39", duration = 15,
        rolls = {{2, 1, "OS", 88}, {4, 2, "MS", 62}, {7, 3, "MS", 62}, {11, 4, "MS", 91}}},
    {item = "|cff0070dd[Aurastone Hammer]|r", icon = "INV_Hammer_05", duration = 8, rolls = {},
        send = "Disenchant"},
    {item = "|cffa335ee[Nightslayer Boots]|r", icon = "INV_Boots_08", send = "Bank"},
    {item = "|cff0070dd[Brutality Blade]|r", icon = "INV_Sword_25", duration = 15,
        rolls = {{2, 3, "MS", 77}, {4, 1, "MS", 45}, {7, 4, "OS", 99}, {10, 2, "MS", 93}}},
    {item = "|cff1eff00[Fiery Core]|r", icon = "INV_Misc_Gem_Pearl_04", send = "Bank"},
    {item = "|cff0070dd[Wristguards of Stability]|r", icon = "INV_Bracer_07", send = "Disenchant"},
}

function EML.StopDemo()
    local demo = EML.demo
    if not demo then return false end
    EML.demo = nil
    if demo.roll then demo.roll.finished = true end
    for i = #EML.activeRollResults, 1, -1 do
        if EML.activeRollResults[i].demo then table.remove(EML.activeRollResults, i) end
    end
    EML.UpdateActiveRollBar()
    return true
end

local function AddDemoResult(scene, text, awarded, shown)
    table.insert(EML.activeRollResults, 1, {
        demo = true, item = "|cff33ff99[DEMO]|r " .. scene.item, link = scene.item,
        icon = "Interface\\Icons\\" .. scene.icon, text = text, awarded = awarded,
        expires = GetTime() + EZMasterLootDB.minibarSeconds, shownInMinibar = shown,
    })
end

local function DemoAward(scene, winner)
    local text
    if winner then
        text = "Awarded to " .. ColorPlayerName(winner.name, EML.demo.classes[string.lower(winner.name)])
    elseif scene.send == "Bank" then
        local name = EZMasterLootDB.bankCharacter
        text = "Banked to " .. ColorPlayerName(name ~= "" and name or "Vaultie", PlusClass(RosterClasses(), name))
    else
        local name = EZMasterLootDB.disenchanterCharacter
        text = "Disenchanted by "
            .. ColorPlayerName(name ~= "" and name or "Shardwick", PlusClass(RosterClasses(), name))
    end
    AddDemoResult(scene, text, true)
end

function EML.UpdateDemo(now)
    local demo = EML.demo
    if not demo then return end
    if not EZMasterLootDB.showActiveRollBar then EML.StopDemo(); return end
    local roll = demo.roll
    if roll then
        local scene, changed = demo.scene, false
        local nextRoll = scene.rolls[#roll.rolls + 1]
        if nextRoll and now - demo.started >= nextRoll[1] then
            local player = EML.testPlayers[nextRoll[2]]
            roll.rolls[#roll.rolls + 1] = {name = player.name, kind = nextRoll[3], value = nextRoll[4]}
            changed = true
        end
        local remaining = math.ceil(roll.deadline - now)
        if remaining <= 0 then
            local winner = rollCopies.Leader(roll)
            local text = "|cffb0b0b0No rolls received|r"
            if winner then
                text = "|cff80e699Winner:|r [" .. winner.kind .. "] "
                    .. ColorPlayerName(winner.name, demo.classes[string.lower(winner.name)])
                    .. " (" .. winner.value .. ")"
            end
            local bar = EML.activeRollBar
            roll.finished = true
            demo.roll, demo.winner, demo.awardAt = nil, winner, now + 2.5
            AddDemoResult(scene, text, nil, bar and bar:IsShown() and bar.row.rollSession == roll)
            EML.UpdateActiveRollBar()
            return
        end
        if changed or remaining ~= demo.remaining then
            demo.remaining = remaining
            EML.UpdateActiveRollBar()
        end
        local bar = EML.activeRollBar
        if bar and bar:IsShown() then EML.UpdateCountdownBar(bar.row.progress, roll, now, 200) end
    elseif demo.awardAt then
        if now < demo.awardAt then return end
        demo.awardAt = nil
        demo.nextAt = now + 4
        DemoAward(demo.scene, demo.winner)
        EML.UpdateActiveRollBar()
    elseif now >= demo.nextAt then
        demo.index = demo.index % #EML.demoScenes + 1
        local scene = EML.demoScenes[demo.index]
        demo.scene, demo.started, demo.winner, demo.remaining = scene, now, nil, nil
        if scene.duration then
            demo.roll = {item = scene.item, icon = "Interface\\Icons\\" .. scene.icon, rolls = {},
                duration = scene.duration, deadline = now + scene.duration, demo = true}
        else
            demo.nextAt = now + 4
            DemoAward(scene)
        end
        EML.UpdateActiveRollBar()
    end
end

function EML.ToggleDemo()
    if EML.StopDemo() then
        print("|cff33ff99EZMasterLoot:|r Minibar demo stopped.")
        return
    end
    if not EZMasterLootDB.showActiveRollBar then
        print("|cffff5555EZMasterLoot:|r Turn on Minibar in Settings to run the demo.")
        return
    end
    if #trackedRolls > 0 then
        print("|cffff5555EZMasterLoot:|r Reset or distribute tracked rolls before running the demo.")
        return
    end
    local classes = {}
    for _, player in ipairs(EML.testPlayers) do classes[string.lower(player.name)] = player.class end
    EML.demo = {index = 0, nextAt = GetTime(), classes = classes}
    if mainFrame then mainFrame:Hide() end
    EML.UpdateActiveRollBar()
    EML.UpdateDemo(GetTime())
    print("|cff33ff99EZMasterLoot:|r Minibar demo running. Type /ezml demo again to stop.")
end

local eventFrame = CreateFrame("Frame")
local lootDebug = {LOOT_READY = 0, LOOT_OPENED = 0, LOOT_SLOT_CLEARED = 0, LOOT_CLOSED = 0}
eventFrame:SetScript("OnUpdate", function()
    if EML.raid.zone and EML.raid.zone.retryAt and GetTime() >= EML.raid.zone.retryAt then
        EML.raid.UpdateLocation()
        EML.raid.ShowPrompt()
        if mainFrame and mainFrame:IsShown() then EML.Refresh() end
    end
    if not testMode and EML.raid.waitingSince and GetTime() - EML.raid.waitingSince >= 5 then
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
        local minibar = EML.activeRollBar
        if not roll.finished and minibar and minibar:IsShown() and minibar.row:IsShown() then
            EML.UpdateCountdownBar(minibar.row.progress, roll, now, 200)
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
        if testMode and IsMasterLooter() then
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
        if mainFrame and mainFrame:IsShown() then EML.Refresh() end
    elseif event == "UPDATE_INSTANCE_INFO" then
        if not testMode then EML.raid.UpdateLockout() end
        if mainFrame and mainFrame:IsShown() then EML.Refresh() end
    elseif event == "ENCOUNTER_END" then
        if not testMode and EML.raid.zone and type(RequestRaidInfo) == "function" then RequestRaidInfo() end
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
            -- A viewer opening their own loot keeps the window they are following along in.
            local viewing = EML.Sync and EML.Sync.Active()
            if mainFrame and not viewing and not EZMasterLootDB.keepOpenAfterLoot then mainFrame:Hide() end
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
            if rollAward.history then AddHistory(rollAward.history, rollAward.raidContext) end
            EML.AddMinibarAwardResult(rollAward.name, false, false, rollAward.item, rollAward.icon)
        end
        if award and award.corpse == currentCorpseID then
            pendingAwards[slot] = nil
            RecordMSAward(award.name, award.raidContext)
        end
        rollCopies.BeforeClear(slot)
        local done, count = nil, #lootSlots
        if slot == currentActiveSlot then
            for _, data in ipairs(lootSlots) do
                if data.slot == slot then done = data; break end
            end
            currentActiveSlot = nil
        end
        ScanLoot()
        if done and #lootSlots < count then
            rollCopies.Advance(done)
            EML.Refresh()
        end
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
        if mainFrame and not (EML.Sync and EML.Sync.Active()) and not EZMasterLootDB.keepOpenAfterLoot then
            mainFrame:Hide()
        end
        EML.Refresh()
    elseif event == "CHAT_MSG_SYSTEM" then
        OnSystemMessage(...)
    elseif event == "GROUP_ROSTER_UPDATE" then
        EML.groupRosterRevision = EML.groupRosterRevision + 1
        EML.raid.RecordRoster()
        if mainFrame and mainFrame:IsShown() then EML.Refresh() end
        if settingsFrame and settingsFrame:IsShown() then
            settingsFrame.updateCharacterColors()
            settingsFrame.updateMasterLooter()
        end
    elseif event == "PARTY_LOOT_METHOD_CHANGED" then
        if settingsFrame and settingsFrame:IsShown() then settingsFrame.updateMasterLooter() end
    end
    EML.raid.ShowPrompt()
end)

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
        if not mainFrame then CreateMainWindow() end
        activeTab = "history"
        confirmClearPlus = false
        EML.raid.OpenHistory()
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
    elseif msg == "sync" then
        EML.Sync.PrintStatus()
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

-- Only Blizzard's Assign Loot panel takes the EllesmereUI skin; the addon's own windows keep their design.
if EllesmereUI and EllesmereUI.RegisterSkin then
    EllesmereUI.RegisterSkin("EZMasterLoot", function(S)
        if EML.ApplyNativeAssignSkin then EML.ApplyNativeAssignSkin(S) end
    end)
end
