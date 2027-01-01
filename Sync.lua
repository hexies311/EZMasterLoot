-- Read-only sharing of the loot master's current loot and rolls with other addon users.
--
-- A message is newline separated records of tab separated fields:
--   H                                   a viewer asks for everything
--   P                                   a viewer is still following
--   B                                   a viewer stopped following
--   Q  session  award                   a viewer asks for one past award's roll details
--   V  version  session  sequence       starts every loot master message
--   S  key  fields...                   a loot item (L#), roll (R#), entry (E#:name), award (A#),
--                                       standings heading (M), player (P:name), rules text (Tkey:#)
--                                       past award (H#) or its roll details (Q#, X#:n)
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
local nextPing, following, viewers = 0, false, {}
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
    if #changes == 0 and lastSent and now - lastSent < PING_INTERVAL then
        -- Building the snapshot is the costly part, so don't repeat it every frame.
        nextSend = now + SEND_INTERVAL
        return
    end
    if not Send(message, channel) then
        nextSend = now + RETRY_DELAY
        return
    end
    sequence, lastSent, nextSend = sequence + 1, now, now + SEND_INTERVAL
    for _, change in ipairs(changes) do sent[change.key] = change.signature end
end

local function StopSharing(now, channel)
    -- Also answers viewers who missed the first notice.
    if (sequence == 0 and not resendWanted) or now < nextSend then return end
    if not Send("O", channel) then
        nextSend = now + RETRY_DELAY
        return
    end
    sent, sequence, lastSent, resendWanted = {}, 0, nil, false
    nextSend = now + SEND_INTERVAL
end

local function NewMirror(leader, id)
    return {leader = leader, session = id, loot = {}, rolls = {}, players = {}, text = {}, history = {},
        details = {}, detailRolls = {}, requested = {}}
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
    local detail = tonumber(key:match("^Q(%d+)$"))
    local detailID, index = key:match("^X(%d+):(%d+)$")
    if detail then
        mirror.details[detail] = not remove and {count = tonumber(fields[3]) or -1, finished = fields[4] == "1",
            plusEnabled = fields[5] == "1", trackingInterrupted = fields[6] == "1"} or nil
    elseif detailID then
        detailID = tonumber(detailID)
        mirror.detailRolls[detailID] = mirror.detailRolls[detailID] or {}
        mirror.detailRolls[detailID][tonumber(index)] = not remove and {name = fields[3],
            value = tonumber(fields[4]) or fields[4], kind = fields[5] ~= "" and fields[5] or nil,
            plus = tonumber(fields[6]), class = fields[7] ~= "" and fields[7] or nil} or nil
    elseif history then
        mirror.history[history] = not remove and {id = history, item = fields[3], recipient = fields[4],
            class = fields[5] ~= "" and fields[5] or nil, method = fields[6], roll = tonumber(fields[7]),
            time = fields[8] ~= "" and fields[8] or nil, simulated = fields[9] == "1" or nil} or nil
    elseif key == "M" then
        mirror.standings = not remove and {state = fields[3], name = fields[4], started = tonumber(fields[5]),
            label = fields[6], plusEnabled = fields[7] == "1", id = tonumber(fields[8]),
            total = tonumber(fields[9])} or nil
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
    lastHeard = (message == "H" and "a hello" or message == "P" and "a ping"
        or message == "B" and "a goodbye" or "data") .. " from " .. sender
    if message == "H" or message == "P" then
        viewers[sender] = GetTime()
        if message == "H" then resendWanted = true end
        return
    end
    if message == "B" then
        viewers[sender] = nil
        return
    end
    if message:sub(1, 2) == "Q\t" then
        local fields = Split(message)
        local id = tonumber(fields[3])
        if id and fields[2] == session and EML.IsMasterLooter() then EML.ShareRolls(id) end
        return
    end
    if EML.IsMasterLooter() then return end
    local leader = EML.CurrentMasterLooter()
    if not SameName(sender, leader) then return end
    -- The loot master turned sharing off.
    if message == "O" then
        if mirror then
            mirror, wantHello = nil, false
            EML.SyncChanged()
        end
        return
    end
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
    return mirror ~= nil and EZMasterLootDB.sharing and not EML.IsTesting() and not EML.IsMasterLooter()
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

-- How many history entries have arrived, out of how many the loot master is sharing.
function Sync.HistoryProgress()
    local received = 0
    for _ in pairs(mirror and mirror.history or {}) do received = received + 1 end
    return received, mirror and mirror.standings and mirror.standings.total or 0
end

-- "loading" until every roll has arrived, nil when the loot master saved none.
function Sync.RollHistory(id)
    local head = mirror and mirror.details[id]
    if not head then return "loading" end
    if head.count < 0 then return nil end
    local entries = {}
    for index = 1, head.count do
        entries[index] = mirror.detailRolls[id] and mirror.detailRolls[id][index]
        if not entries[index] then return "loading" end
    end
    return {finished = head.finished, plusEnabled = head.plusEnabled,
        trackingInterrupted = head.trackingInterrupted, entries = entries}
end

function Sync.RequestRolls(id)
    local channel, now = Channel(), GetTime()
    if not (mirror and channel) or (mirror.requested[id] and now - mirror.requested[id] < 5) then return end
    if Send(table.concat({"Q", mirror.session, id}, "\t"), channel) then mirror.requested[id] = now end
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
        .. "; sharing: " .. tostring(EZMasterLootDB.sharing))
    print("Last sent: " .. lastSend)
    print("Last received: " .. lastHeard)
    print("Viewing: " .. tostring(Sync.Active() and true or false))
end

-- "on" while connected to someone, "waiting" while sharing with no one, or "off".
function Sync.Status()
    if not EZMasterLootDB or EZMasterLootDB.sharing == nil then return end
    if not EZMasterLootDB.sharing then return "off" end
    if not Channel() then return "waiting" end
    if EML.IsMasterLooter() then
        for _, heard in pairs(viewers) do
            if GetTime() - heard < Sync.STALE_SECONDS then return "on" end
        end
        return "waiting"
    end
    return Sync.Active() and Sync.Age() < Sync.STALE_SECONDS and "on" or "waiting"
end

function Sync.Tick(now)
    if not EZMasterLootDB or EZMasterLootDB.sharing == nil then return end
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
        if EZMasterLootDB.sharing then
            Share(now, channel)
        else
            viewers = {}
            StopSharing(now, channel)
        end
        return
    end
    -- This runs every frame, so don't make new tables unless there is something to clear.
    if next(sent) then sent = {} end
    if next(viewers) then viewers = {} end
    resendWanted, lastSent = false, nil
    if not channel then
        EML.raid.shared = nil
        nextHello, following = 0, false
        return
    end
    if not EZMasterLootDB.sharing then
        if following and now >= nextSend then
            if Send("B", channel) then
                following, nextPing = false, 0
            else
                nextSend = now + RETRY_DELAY
            end
        end
        return
    end
    local heard = mirror and now - mirror.heard < Sync.STALE_SECONDS
    -- No hello while the loot master is being heard and nothing is missing.
    if (not heard or wantHello) and now >= nextHello then
        local leader = EML.CurrentMasterLooter()
        if leader == "Master loot off" or leader == "Unknown" or leader == "Unavailable" then return end
        if Send("H", channel) then
            nextHello, wantHello, nextPing = now + HELLO_INTERVAL, false, now + PING_INTERVAL
            following = true
        end
    elseif heard and now >= nextPing and Send("P", channel) then
        nextPing, following = now + PING_INTERVAL, true
    end
end

local frame = CreateFrame("Frame")
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
end
local ok, err = pcall(frame.RegisterEvent, frame, "CHAT_MSG_ADDON")
if not ok then print("|cffff5555EZMasterLoot:|r Could not register CHAT_MSG_ADDON: " .. tostring(err)) end
frame:SetScript("OnEvent", function(_, _, ...) Sync.OnMessage(...) end)
local nextDots = 0
frame:SetScript("OnUpdate", function()
    local now = GetTime()
    Sync.Tick(now)
    if now >= nextDots then
        nextDots = now + 0.5
        EML.UpdateLiveDots()
    end
end)
