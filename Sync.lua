-- Read-only sharing of the loot master's current loot and rolls with other addon users.
--
-- A message is newline separated records of tab separated fields:
--   H                                   a viewer asks for everything
--   V  version  session  sequence       starts every loot master message
--   S  key  fields...                   a loot item (L#), roll (R#), entry (E#:name), award (A#),
--                                       standings heading (M), player (P:name), rules text (Tkey:#)
--                                       or past award (H#)
--   D  key                              that record is gone

local _, EML = ...

local Sync = {}
EML.Sync = Sync

local PREFIX, VERSION, LIMIT = "EZMLT", "1", 255
local SEND_INTERVAL, RETRY_DELAY, PING_INTERVAL = 0.5, 2, 15
local HELLO_INTERVAL, RESEND_COOLDOWN = 30, 5
Sync.STALE_SECONDS = 45

local sent, sequence, session = {}, 0, nil
local nextSend, lastSent, lastResend, resendWanted = 0, nil, nil, false
local mirror, nextHello, wantHello = nil, 0, false
local lastSend, lastHeard = "nothing sent yet", "nothing received"
local seenAwards = {}

local function Readable(value)
    return type(issecretvalue) ~= "function" or not issecretvalue(value)
end

local function SameName(a, b)
    return string.lower(a:match("^([^%-]+)") or a) == string.lower(b:match("^([^%-]+)") or b)
end

local function Channel()
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
end

local function Send(message, channel)
    if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return false end
    local ok, result = pcall(C_ChatInfo.SendAddonMessage, PREFIX, message, channel)
    lastSend = channel .. " at " .. math.floor(GetTime()) .. "s, result " .. tostring(result)
    return ok and (result == nil or result == true or result == 0)
end

local function Split(record)
    local fields = {}
    for field in (record .. "\t"):gmatch("([^\t]*)\t") do fields[#fields + 1] = field end
    return fields
end

local function Share(now, channel)
    if now < nextSend then return end
    if resendWanted and (not lastResend or now - lastResend >= RESEND_COOLDOWN) then
        -- Keys are kept so that pending deletions still go out.
        for key in pairs(sent) do sent[key] = false end
        resendWanted, lastResend = false, now
    end
    session = session or tostring(time())
    local records = EML.SyncSnapshot(now)
    local message = table.concat({"V", VERSION, session, sequence + 1}, "\t")
    local present, changes = {}, {}
    local function add(line, key, signature)
        if #message + 1 + #line > LIMIT then return false end
        message = message .. "\n" .. line
        changes[#changes + 1] = {key = key, signature = signature}
        return true
    end
    for _, record in ipairs(records) do present[record.key] = true end
    local full
    for key in pairs(sent) do
        if not present[key] and not add("D\t" .. key, key, nil) then full = true; break end
    end
    if not full then
        for _, record in ipairs(records) do
            if sent[record.key] ~= record.signature
                and not add("S\t" .. record.key .. "\t" .. record.wire, record.key, record.signature) then
                break
            end
        end
    end
    if #changes == 0 and lastSent and now - lastSent < PING_INTERVAL then return end
    if not Send(message, channel) then
        nextSend = now + RETRY_DELAY
        return
    end
    sequence, lastSent, nextSend = sequence + 1, now, now + SEND_INTERVAL
    for _, change in ipairs(changes) do sent[change.key] = change.signature end
end

local function NewMirror(leader, id)
    return {leader = leader, session = id, loot = {}, rolls = {}, players = {}, text = {}, history = {}}
end

local function MirrorRoll(id)
    local roll = mirror.rolls[id]
    if not roll then
        roll = {id = id, mirror = true, entries = {}, rolls = {}}
        mirror.rolls[id] = roll
    end
    return roll
end

local function RebuildEntries(roll)
    roll.rolls, roll.awarded = {}, nil
    for name, entry in pairs(roll.entries) do
        roll.rolls[#roll.rolls + 1] = entry
        if entry.won then
            roll.awarded = roll.awarded or {}
            roll.awarded[string.lower(name:match("^([^%-]+)") or name)] = true
        end
    end
end

local function Apply(fields, now)
    local remove = fields[1] == "D"
    local key = fields[2]
    if not key then return end
    local loot = tonumber(key:match("^L(%d+)$"))
    local rollID = tonumber(key:match("^R(%d+)$"))
    local entryID, name = key:match("^E(%d+):(.+)$")
    local award = key:match("^A(%d+)$")
    local player = key:match("^P:(.+)$")
    local textKey, part = key:match("^T(%a+):(%d+)$")
    local history = tonumber(key:match("^H(%d+)$"))
    if history then
        mirror.history[history] = not remove and {id = history, item = fields[3], recipient = fields[4],
            class = fields[5] ~= "" and fields[5] or nil, method = fields[6], roll = tonumber(fields[7]),
            time = fields[8] ~= "" and fields[8] or nil, simulated = fields[9] == "1" or nil} or nil
    elseif key == "M" then
        mirror.standings = not remove and {state = fields[3], name = fields[4], started = tonumber(fields[5]),
            label = fields[6], plusEnabled = fields[7] == "1", id = tonumber(fields[8])} or nil
    elseif player then
        mirror.players[player] = not remove and {name = fields[3], count = tonumber(fields[4]) or 0,
            class = fields[5] ~= "" and fields[5] or nil} or nil
    elseif textKey then
        mirror.text[textKey] = mirror.text[textKey] or {}
        mirror.text[textKey][tonumber(part)] = not remove and fields[3] or nil
    elseif award then
        -- A card shows once, even when a resend repeats the record.
        local id = tostring(mirror.session) .. ":" .. award
        if not remove and not seenAwards[id] and fields[5] and Sync.Active() then
            seenAwards[id] = true
            EML.ShowAwardCard(fields[5], fields[7] == "1", fields[6] == "1", fields[3],
                tonumber(fields[4]) or (fields[4] ~= "" and fields[4] or nil))
        end
    elseif loot then
        mirror.loot[loot] = not remove and {item = fields[3], icon = tonumber(fields[4]) or fields[4],
            rollID = tonumber(fields[5]), selected = fields[6] == "1",
            subtitle = fields[7] ~= "" and fields[7] or nil} or nil
    elseif rollID then
        if remove then
            mirror.rolls[rollID] = nil
            return
        end
        local roll = MirrorRoll(rollID)
        local duration, remaining = tonumber(fields[5]), tonumber(fields[6])
        if not duration or duration <= 0 or not remaining then return end
        roll.item, roll.icon = fields[3], tonumber(fields[4]) or (fields[4] ~= "" and fields[4] or nil)
        roll.duration, roll.deadline = duration, now + remaining
        if fields[7] == "1" and not roll.finished then roll.finishedAt = now end
        roll.finished = fields[7] == "1"
        roll.plusEnabled = fields[8] == "1"
        roll.trackingInterrupted = fields[9] == "1"
        roll.testMode = fields[10] == "1"
    elseif entryID then
        entryID = tonumber(entryID)
        if remove and not mirror.rolls[entryID] then return end
        local roll = MirrorRoll(entryID)
        local value = tonumber(fields[3])
        if remove then
            roll.entries[name] = nil
        elseif value and (fields[4] == "MS" or fields[4] == "OS") then
            local previous = roll.entries[name]
            roll.entries[name] = {name = name, value = value, kind = fields[4],
                finalPlus = tonumber(fields[5]) or 0, won = fields[6] == "1",
                seenInMain = previous and previous.seenInMain}
        end
        RebuildEntries(roll)
    end
end

function Sync.OnMessage(prefix, message, channel, sender)
    if not Readable(prefix) or prefix ~= PREFIX or not Readable(message) or not Readable(sender)
        or type(message) ~= "string" or type(sender) ~= "string" then return end
    lastHeard = (message == "H" and "a hello" or "data") .. " from " .. sender
    if message == "H" then
        resendWanted = true
        return
    end
    if EML.IsMasterLooter() then return end
    local leader = EML.CurrentMasterLooter()
    if not SameName(sender, leader) then return end
    local header, changed, now = nil, false, GetTime()
    for record in message:gmatch("[^\n]+") do
        local fields = Split(record)
        if not header then
            header = fields
            local number = tonumber(fields[4])
            if fields[1] ~= "V" or fields[2] ~= VERSION or not number then return end
            local known = mirror and mirror.leader == leader and mirror.session == fields[3]
            local missed = known and number ~= mirror.sequence + 1
            if not known or missed then
                mirror = NewMirror(leader, fields[3])
                changed = true
                -- A gap or an unrequested late join leaves holes, so ask for everything again.
                if missed or (number > 1 and now >= nextHello) then
                    wantHello, nextHello = true, math.min(nextHello, now)
                end
            elseif now - mirror.heard >= Sync.STALE_SECONDS then
                changed = true
            end
            mirror.sequence, mirror.heard = number, now
        elseif fields[1] == "S" or fields[1] == "D" then
            Apply(fields, now)
            changed = true
        end
    end
    if changed then EML.SyncChanged() end
end

function Sync.Active()
    return mirror ~= nil and EZMasterLootDB.syncView and not EML.IsTesting() and not EML.IsMasterLooter()
end

function Sync.Leader()
    return mirror and mirror.leader
end

function Sync.Age()
    return mirror and GetTime() - mirror.heard or 0
end

function Sync.Loot()
    local indexes, items = {}, {}
    for index in pairs(mirror and mirror.loot or {}) do indexes[#indexes + 1] = index end
    table.sort(indexes)
    for _, index in ipairs(indexes) do items[#items + 1] = mirror.loot[index] end
    return items
end

function Sync.Standings()
    local players = {}
    for _, player in pairs(mirror and mirror.players or {}) do players[#players + 1] = player end
    table.sort(players, function(a, b) return string.lower(a.name) < string.lower(b.name) end)
    return mirror and mirror.standings, players
end

function Sync.Standing(key)
    return mirror and mirror.players[key]
end

-- Newest first.
function Sync.History()
    local history = {}
    for _, entry in pairs(mirror and mirror.history or {}) do history[#history + 1] = entry end
    table.sort(history, function(a, b) return a.id > b.id end)
    return history
end

function Sync.Text(key)
    local parts, text = mirror and mirror.text[key] or {}, ""
    local index = 1
    while parts[index] do
        text, index = text .. parts[index], index + 1
    end
    return text
end

-- Newest first; entries can arrive before their roll, which has no item until then.
function Sync.Rolls()
    local rolls = {}
    for _, roll in pairs(mirror and mirror.rolls or {}) do
        if roll.item then rolls[#rolls + 1] = roll end
    end
    table.sort(rolls, function(a, b) return a.id > b.id end)
    return rolls
end

function Sync.PrintStatus()
    print("|cff33ff99EZMasterLoot sync:|r")
    print("Group channel: " .. tostring(Channel()) .. "; loot master: " .. tostring(EML.CurrentMasterLooter()))
    print("I am loot master: " .. tostring(EML.IsMasterLooter()) .. "; test mode: " .. tostring(EML.IsTesting())
        .. "; follow: " .. tostring(EZMasterLootDB.syncView))
    print("Last sent: " .. lastSend)
    print("Last received: " .. lastHeard)
    print("Viewing: " .. tostring(Sync.Active() and true or false))
end

function Sync.Tick(now)
    if not EZMasterLootDB or EZMasterLootDB.syncView == nil then return end
    local channel = Channel()
    local leading = channel and EML.IsMasterLooter()
    if mirror then
        local leader = channel and not leading and EML.CurrentMasterLooter()
        if not leader or (leader ~= mirror.leader and leader ~= "Unknown") then
            mirror, nextHello, wantHello = nil, 0, false
            EML.SyncChanged()
        end
    end
    if leading then
        Share(now, channel)
        return
    end
    sent, resendWanted, lastSent = {}, false, nil
    if not channel then
        EML.raid.shared = nil
        nextHello = 0
        return
    end
    if not EZMasterLootDB.syncView or now < nextHello then return end
    -- Quiet while the loot master is being heard and nothing is missing.
    if mirror and not wantHello and now - mirror.heard < Sync.STALE_SECONDS then return end
    local leader = EML.CurrentMasterLooter()
    if leader == "Master loot off" or leader == "Unknown" or leader == "Unavailable" then return end
    if Send("H", channel) then nextHello, wantHello = now + HELLO_INTERVAL, false end
end

local frame = CreateFrame("Frame")
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
end
local ok, err = pcall(frame.RegisterEvent, frame, "CHAT_MSG_ADDON")
if not ok then print("|cffff5555EZMasterLoot:|r Could not register CHAT_MSG_ADDON: " .. tostring(err)) end
frame:SetScript("OnEvent", function(_, _, ...) Sync.OnMessage(...) end)
frame:SetScript("OnUpdate", function() Sync.Tick(GetTime()) end)
