-- EZMasterLoot 0.5.0-beta.2
-- Target: World of Warcraft: Forever (Interface 16001), Lua 5.1.
-- This addon manages a single active MS/OS roll at a time. The chat /roll
-- protocol does not identify an item, so overlapping roll sessions cannot
-- be safely attributed to an item.

-- Saved settings, player names and classes, chat, and loot master checks.
local ADDON, EML = ...
EZMasterLootDB = EZMasterLootDB or {}

-- What the addon's files share with each other. Each file reads from it and adds what later files need.
local S = {}
EML.private = S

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
    -- Checked in this order so the warnings for several bad settings print predictably.
    local function isBoolean(value) return type(value) == "boolean" end
    for _, setting in ipairs({
        {"rollSeconds", ValidRollSeconds, "roll duration; using 10 seconds."},
        {"minibarSeconds", EML.ValidMinibarSeconds, "Minibar fade delay; using 5 seconds."},
        {"plusEnabled", isBoolean, "+1 setting; enabling +1."},
        {"keepOpenAfterLoot", isBoolean, "keep-open setting; using the default."},
        {"showOnLoot", isBoolean, "show-on-loot setting; using the default."},
        {"showOnMenuRoll", isBoolean, "show-on-menu-roll setting; using the default."},
        {"showActiveRollBar", isBoolean, "active-roll bar setting; using the default."},
        {"recentLootLimit", ValidRecentLootLimit, "recent loot limit; using 3 awards."},
    }) do
        local key, valid, problem = unpack(setting)
        if not valid(EZMasterLootDB[key]) then
            print("|cffff5555EZMasterLoot:|r Invalid saved " .. problem)
            EZMasterLootDB[key] = defaults[key]
        end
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

S.MAX_HISTORY_ENTRIES, S.defaults, S.InitDB = MAX_HISTORY_ENTRIES, defaults, InitDB
S.CleanName, S.SameName, S.IsReadable, S.ItemAccent = CleanName, SameName, IsReadable, ItemAccent
S.RosterClasses, S.PlayerClass, S.SetClassTextColor = RosterClasses, PlayerClass, SetClassTextColor
S.ColorPlayerName, S.ChatChannel, S.SendAnnouncement = ColorPlayerName, ChatChannel, SendAnnouncement
S.IsMasterLooter, S.GetCandidates = IsMasterLooter, GetCandidates
S.ValidRollSeconds, S.ValidRecentLootLimit = ValidRollSeconds, ValidRecentLootLimit
S.FullPlayerKey = FullPlayerKey
