-- What the loot master's addon shares with viewers.
local _, EML = ...
local S = EML.private
local IsReadable, IsMasterLooter, rollCopies = S.IsReadable, S.IsMasterLooter, S.rollCopies
local ItemName, RollPlus, GetActiveRollForSlot = S.ItemName, S.RollPlus, S.GetActiveRollForSlot

EML.IsMasterLooter = IsMasterLooter
function EML.IsTesting()
    return S.testMode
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
    for index, data in ipairs(S.lootSlots) do
        local linked = GetActiveRollForSlot(data.slot)
        add("L" .. index, {data.link or data.name or ItemName(data.slot), data.icon or "",
            linked and linked.id or "", S.currentActiveSlot == data.slot and 1 or 0,
            not S.testMode and S.currentCorpseName or ""})
    end
    for _, roll in ipairs(S.trackedRolls) do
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
    if S.testMode then return "test" end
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
