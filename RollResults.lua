-- Announcing rolls, counting them down and reporting the winner.
local _, EML = ...
local S = EML.private
local ColorPlayerName, SendAnnouncement = S.ColorPlayerName, S.SendAnnouncement
local RosterClasses, PlusClass, PlusCount = S.RosterClasses, S.PlusClass, S.PlusCount
local rollCopies = S.rollCopies
local GetActiveRollForSlot, IsTrackedRoll = S.GetActiveRollForSlot, S.IsTrackedRoll
local SortRolls, SameRollPriority = S.SortRolls, S.SameRollPriority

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

S.SendRollMessage, S.SendRollCountdown = SendRollMessage, SendRollCountdown
S.FinishRoll, S.RunRollAction = FinishRoll, RunRollAction
