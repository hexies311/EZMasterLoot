setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

local inInstance, lockout, requests, hasMap = true, nil, 0, false
local members = {"LivePlayer", "No Loot"}
RAID_CLASS_COLORS = {MAGE = {r = 0.2, g = 0.7, b = 1}}
function GetBuildInfo() return nil, nil, nil, 16001 end
function IsInRaid() return true end
function GetNumGroupMembers() return #members end
function GetRaidRosterInfo(i) return members[i], nil, nil, nil, nil, "MAGE" end
function UnitName(unit)
    if unit == "target" then return "Raid Boss" end
    local index = unit:match("^raid(%d+)$")
    return index and members[tonumber(index)] or nil
end
function UnitClass() return "Mage", "MAGE" end
function GetInstanceInfo()
    if inInstance then return "Molten Core", "raid", 1, nil, nil, nil, nil, hasMap and 409 or nil end
    return "Eastern Kingdoms", "none", 0
end
function RequestRaidInfo() requests = requests + 1 end
function GetNumSavedInstances() return lockout and 1 or 0 end
function GetSavedInstanceInfo()
    return "Molten Core", lockout, 1000, 1, true, false, 0, true, 40, nil, nil, nil, nil, 409
end
local function event(name, ...)
    eventFrame.scripts.OnEvent(eventFrame, name, ...)
end

EZMasterLootDB.history = {{item = "Old Item", recipient = "OldPlayer", time = "old"}}
EZMasterLootDB.plusPlayers = {liveplayer = {name = "LivePlayer", count = 9}}
event("ZONE_CHANGED_NEW_AREA")
local first = EML.raid.active
assert(first and #EZMasterLootDB.raids == 1 and not first.lockout,
    "entering a new raid did not immediately create an unlinked record")
event("UPDATE_INSTANCE_INFO")
assert(requests == 1 and EML.raid.active == first and not first.lockout,
    "an unavailable lockout interrupted the new raid record")
inInstance = false
event("ZONE_CHANGED_NEW_AREA")
inInstance = true
event("ZONE_CHANGED_NEW_AREA")
assert(not EML.raid.active and #EZMasterLootDB.raids == 1,
    "re-entering with an unlinked record silently started another raid")
event("UPDATE_INSTANCE_INFO")
assert(window.shown and EML.raid.selected == first,
    "returning without a lockout did not open the existing raid selection")
assert(visibleText("Not recording yet") and actionButton("START NEW") and raidCard(first),
    "the unknown-lockout recovery controls were not shown")
actionButton("CONTINUE TODAY").scripts.OnClick()
assert(EML.raid.active == first and #EZMasterLootDB.raids == 1,
    "resuming an unlinked raid created a duplicate")
assert(not visibleText("Not recording yet") and not actionButton("START NEW"),
    "the prompt or a START NEW button stayed after recording resumed")
assert(first and first.participants.liveplayer and first.participants["no loot"]
    and first.participants["no loot"].class == "MAGE" and #first.history == 0,
    "a new raid did not capture all roster members, including non-recipients")
assert(historyPlayerRow("No Loot") and not historyPlayerRow("No Loot").deleteButton.shown,
    "a participant without awards is missing or can delete nonexistent history")
members[3] = "Late Joiner"
event("GROUP_ROSTER_UPDATE")
members[2] = "Replacement"
event("GROUP_ROSTER_UPDATE")
assert(first.participants["no loot"] and first.participants["late joiner"] and first.participants.replacement,
    "raid attendance did not retain departed members and add new members")

lockout = 101
event("UPDATE_INSTANCE_INFO")
assert(first.lockout and EZMasterLootDB.raidSelections[first.lockout] == first.id,
    "the manually started raid was not associated with its first lockout")
hasMap = true
event("ZONE_CHANGED_NEW_AREA")
assert(EML.raid.active == first and EML.raid.zone.instanceID == 409 and first.instanceID == 409,
    "late instance information did not update the active raid")
local previousRequests = requests
event("ENCOUNTER_END")
assert(requests == previousRequests + 1, "an encounter did not refresh raid lockout information")

local rosterName = UnitName
setupLiveLoot()
UnitName = rosterName
C_PartyInfo = {GetLootMethod = function() return "master", 0 end}
EZMasterLootDB.confirmAwards = false
liveItemLink = "|cffa335ee|Hitem:19019:0:0:0|h[Live Item]|h|r"
event("LOOT_OPENED")
window.lootTab.scripts.OnClick()
EML.StartRoll(1)
event("CHAT_MSG_SYSTEM", "LivePlayer rolls 80 (1-100)")
assert(first.plusPlayers.liveplayer.count == 0 and EZMasterLootDB.plusPlayers.liveplayer.count == 9,
    "the raid roll used the old global standings")
EZMasterLootDB.confirmAwards = true
rollButton(rollRow("LivePlayer"), "GIVE").scripts.OnClick()
assert(window.awardConfirmation.shown, "the live award confirmation was not shown")
inInstance = false
event("ZONE_CHANGED_NEW_AREA")
inInstance = true
event("ZONE_CHANGED_NEW_AREA")
event("UPDATE_INSTANCE_INFO")
window.awardConfirmation.confirm.scripts.OnClick()
assert(liveAwards == 0 and #first.history == 0, "a stale confirmation survived a raid context change")
EZMasterLootDB.confirmAwards = false
rollButton(rollRow("LivePlayer"), "GIVE").scripts.OnClick()
assert(#first.history == 0 and first.plusPlayers.liveplayer.count == 0,
    "the raid award was recorded before confirmation")

inInstance = false
event("ZONE_CHANGED_NEW_AREA")
inInstance, lockout = true, 202
event("ZONE_CHANGED_NEW_AREA")
event("UPDATE_INSTANCE_INFO")
local second = EML.raid.active
assert(second and second ~= first and #EZMasterLootDB.raids == 2 and not second.plusPlayers.liveplayer,
    "a new lockout reused the previous raid standings")
event("LOOT_SLOT_CLEARED", 1)
assert(#first.history == 1 and first.history[1].recipient == "LivePlayer"
    and first.plusPlayers.liveplayer.count == 1 and #second.history == 0
    and EZMasterLootDB.plusPlayers.liveplayer.count == 9,
    "a pending award was attributed to the raid active at confirmation instead of submission")
event("LOOT_CLOSED")
SlashCmdList.EZMASTERLOOT("clear")

inInstance = false
event("ZONE_CHANGED_NEW_AREA")
inInstance, lockout = true, 101
event("ZONE_CHANGED_NEW_AREA")
event("UPDATE_INSTANCE_INFO")
assert(EML.raid.active == first and #EZMasterLootDB.raids == 2 and first.plusPlayers.liveplayer.count == 1,
    "re-entering the same lockout did not resume its raid and standings")
window:Show()
window.historyTab.scripts.OnClick()
assert(raidCard(first) and raidCard(second) and not historyPlayerRow("No Loot"),
    "History did not open on the raid list during a raid")
openRaid(first)
assert(historyPlayerRow("No Loot") and historyPlayerRow("LivePlayer").unit.label:find("+1", 1, true)
    and not historyPlayerRow("OldPlayer"),
    "raid history did not show its participants and standings separately from legacy history")
openRaid(nil)
raidCard(nil).deleteButton.scripts.OnClick()
local staleClear = actionButton("CONFIRM").scripts.OnClick
second.history[1] = {item = "Keep Item", recipient = "Replacement"}
raidCard(nil).scripts.OnClick()
assert(visibleText("recording") and visibleText("Global") and visibleText("1 award") and visibleText("3 awards")
    and not historyPlayerRow("OldPlayer") and not window.historySearch.shown,
    "clicking the open card did not close it")
openRaid(second)
assert(EML.raid.selected == second and not historyPlayerRow("No Loot") and window.historySearch.shown
    and raidCard(second) and not raidCard(first) and not raidCard(nil),
    "opening a raid did not hide the other cards")
staleClear()
assert(#EZMasterLootDB.history == 1 and #second.history == 1 and #first.history == 1,
    "a stale CLEAR deleted awards after another record was opened")
table.remove(second.history, 1)
actionButton("USE").scripts.OnClick()
assert(EML.raid.active == first, "a record from a different lockout was resumed")
openRaid(nil)
assert(not EML.raid.selected and historyPlayerRow("OldPlayer") and historyPlayerRow("LivePlayer")
    and historyPlayerRow("Replacement") == nil,
    "Global did not combine raid awards with unsorted loot")

function GetNumSavedInstances() return 2 end
function GetSavedInstanceInfo(i)
    return "Molten Core", i == 1 and 101 or 303, 1000, 1, true, false, 0, true, 40, nil, nil, nil, nil, 409
end
event("UPDATE_INSTANCE_INFO")
assert(not EML.raid.active and #EZMasterLootDB.raids == 2,
    "ambiguous lockout data silently selected a raid")
window.lootTab.scripts.OnClick()
event("LOOT_OPENED")
EML.StartRoll(1)
assert(not rollRow("LivePlayer") and EZMasterLootDB.plusPlayers.liveplayer.count == 9,
    "an unresolved raid used global standings")
LootFrame = {selectedLootFrame = {}, selectedSlot = 1, selectedItemLink = liveItemLink}
MasterLooterFrame = {}
nativeSelectBody = function(id)
    MasterLooterFrame.slot, MasterLooterFrame.candidateId = 1, id
end
nativeGiveBody = function() GiveMasterLoot(1, 1) end
local oldPrint, warnings = print, {}
print = function(message) warnings[#warnings + 1] = message end
event("OPEN_MASTER_LOOT_LIST", 1)
MasterLooterFrame_SelectLootRecipient(1, "LivePlayer")
MasterLooterFrame_GiveMasterLoot()
event("LOOT_SLOT_CLEARED", 1)
print = oldPrint
assert(EZMasterLootDB.history[1].recipient == "LivePlayer" and #first.history == 1
    and warnings[#warnings]:find("listed under Global", 1, true),
    "an unresolved native award was not clearly preserved outside raid records")
nativeSelectBody, nativeGiveBody = nil, nil
event("LOOT_CLOSED")
window:Show()
window.historyTab.scripts.OnClick()
openRaid(first)
actionButton("USE").scripts.OnClick()
assert(EML.raid.active == first, "manual selection did not resume an ambiguous raid")
function GetNumSavedInstances() return lockout and 1 or 0 end
function GetSavedInstanceInfo()
    return "Molten Core", lockout, 1000, 1, true, false, 0, true, 40, nil, nil, nil, nil, 409
end
event("UPDATE_INSTANCE_INFO")
assert(EML.raid.active == first, "a resolved lockout did not resume after ambiguity")

window:Show()
window.lootTab.scripts.OnClick()
event("LOOT_OPENED")
LootFrame = {selectedLootFrame = {}, selectedSlot = 1, selectedItemLink = liveItemLink}
MasterLooterFrame = {}
nativeSelectBody = function(id)
    MasterLooterFrame.slot, MasterLooterFrame.candidateId = 1, id
end
nativeGiveBody = function() GiveMasterLoot(1, 1) end
EML.StartRoll(1)
event("CHAT_MSG_SYSTEM", "LivePlayer rolls 75 (1-100)")
event("OPEN_MASTER_LOOT_LIST", 1)
MasterLooterFrame_SelectLootRecipient(1, "LivePlayer")
MasterLooterFrame_GiveMasterLoot()
inInstance = false
event("ZONE_CHANGED_NEW_AREA")
inInstance, lockout = true, 202
event("ZONE_CHANGED_NEW_AREA")
event("UPDATE_INSTANCE_INFO")
event("LOOT_SLOT_CLEARED", 1)
assert(#first.history == 2 and first.plusPlayers.liveplayer.count == 2 and #second.history == 0,
    "a pending native assignment was attributed to the wrong raid")
nativeSelectBody, nativeGiveBody = nil, nil
event("LOOT_CLOSED")

window:Show()
window.lootTab.scripts.OnClick()
event("LOOT_OPENED")
EZMasterLootDB.bankCharacter = "LivePlayer"
local item = lootRow("Live Item")
item.scripts.OnClick(item, "LeftButton")
for i = 1, 201 do
    itemButtons(lootRow("Live Item"))[2].scripts.OnClick()
end
assert(#second.history == 201 and #first.history == 2,
    "raid history was truncated by the former global 200-award limit")
event("LOOT_CLOSED")
window:Show()
window.historyTab.scripts.OnClick()
openRaid(nil)
local keptHistory, keptRaidHistory = EZMasterLootDB.history, second.history
raidCard(nil).deleteButton.scripts.OnClick()
actionButton("CONFIRM").scripts.OnClick()
assert(raidCard(nil) and #EZMasterLootDB.history == 0 and #second.history == 201 and second.history == keptRaidHistory
    and #first.history == 2, "clearing unsorted loot changed a raid record")

-- Deleting from Global removes each award from whichever table holds it.
EZMasterLootDB.history = {
    {item = "Shared Item", recipient = "SharedPlayer", at = 300},
    {item = "Loose Item", recipient = "LoosePlayer", at = 150},
}
table.insert(first.history, 1, {item = "Shared Item", recipient = "SharedPlayer", at = 200})
openRaid(nil)
local combined = EML.raid.History()
assert(combined[1] == EZMasterLootDB.history[1] and combined[2] == first.history[1]
    and combined[3] == EZMasterLootDB.history[2], "Global did not list awards newest first")
historyPlayerRow("SharedPlayer").deleteButton.scripts.OnClick()
assert(visibleText("in all raids?"), "deleting from Global did not warn that it spans raids")
actionButton("DELETE").scripts.OnClick()
assert(#EZMasterLootDB.history == 1 and EZMasterLootDB.history[1].recipient == "LoosePlayer"
    and #first.history == 2 and #second.history == 201,
    "deleting from Global did not remove the awards from their own records")
EZMasterLootDB.history = keptHistory
second.plusPlayers.replacement = {name = "Replacement", count = 2}
window.plusTab.scripts.OnClick()
standingsTrash().scripts.OnClick()
actionButton("CONFIRM").scripts.OnClick()
assert(not next(second.plusPlayers) and first.plusPlayers.liveplayer.count == 2
    and EZMasterLootDB.plusPlayers.liveplayer.count == 9,
    "clearing raid standings changed another raid or the legacy standings")

local historyCount = #first.history
SlashCmdList.EZMASTERLOOT("test")
members[4] = "Test Observer"
event("GROUP_ROSTER_UPDATE")
window.lootTab.scripts.OnClick()
EML.StartRoll(-1)
rollButton(rollRow("TestPlayerA"), "GIVE").scripts.OnClick()
assert(not second.participants["test observer"] and #first.history == historyCount
    and #second.history == 201 and EZMasterLootDB.history[1].simulated,
    "test mode modified real raid attendance or awards")
window.historyTab.scripts.OnClick()
openRaid(nil)
assert(recentHistoryRows()[1].player.label:find("test|r", 1, true),
    "simulated awards are not identified in Global")
SlashCmdList.EZMASTERLOOT("live")
event("LOOT_CLOSED")
window:Show()
window.historyTab.scripts.OnClick()
raidCard(EML.raid.active).deleteButton.scripts.OnClick()
assert(not actionButton("CONFIRM") and #EZMasterLootDB.raids == 2,
    "the active raid could be deleted")

inInstance = false
event("ZONE_CHANGED_NEW_AREA")
window:Show()
window.historyTab.scripts.OnClick()
assert(raidCard(nil).deleteButton.shown, "Global did not offer to clear unsorted loot")

local oldDate, oldTime, firstStarted, secondStarted = date, time, first.started, second.started
local reset = 1798556400 -- Tuesday 2026-12-29, 7am PST
date, time = os.date, function() return reset + 2 * 86400 end
second.started, first.started = reset, reset - 1
window.historyTab.scripts.OnClick()
assert(visibleText("THIS WEEK") and visibleText("LAST WEEK"),
    "raids on either side of the Tuesday reset were not grouped separately")
first.started = reset - 13 * 86400
window.historyTab.scripts.OnClick()
assert(visibleText("WEEK OF Dec 15") and not visibleText("LAST WEEK"), "an older week was mislabeled")
reset = 1773151200 -- Tuesday 2026-03-10, 7am PDT, the first reset after clocks move forward
second.started, first.started = reset, reset - 1
window.historyTab.scripts.OnClick()
assert(visibleText("THIS WEEK") and visibleText("LAST WEEK"), "the reset did not follow daylight saving time")
date, time, first.started, second.started = oldDate, oldTime, firstStarted, secondStarted
window.historyTab.scripts.OnClick()

raidCard(second).deleteButton.scripts.OnClick()
assert(actionButton("CONFIRM") and #EZMasterLootDB.raids == 2,
    "raid deletion did not require confirmation")
actionButton("CANCEL").scripts.OnClick()
assert(not actionButton("CONFIRM") and #EZMasterLootDB.raids == 2, "canceling did not keep the raid")
raidCard(second).deleteButton.scripts.OnClick()
actionButton("CONFIRM").scripts.OnClick()
assert(#EZMasterLootDB.raids == 1 and not EZMasterLootDB.raidSelections[second.lockout]
    and EZMasterLootDB.raids[1] == first, "raid deletion affected the wrong record or kept its lockout mapping")
inInstance, lockout = true, 101
event("ZONE_CHANGED_NEW_AREA")
event("UPDATE_INSTANCE_INFO")
assert(EML.raid.active == first, "the remaining raid could not be resumed after deleting another raid")

local function copySaved(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, entry in pairs(value) do result[copySaved(key)] = copySaved(entry) end
    return result
end
EZMasterLootDB = copySaved(EZMasterLootDB)
local savedFirst, oldFrames = EZMasterLootDB.raids[1], #frames
local reloaded = {}
loadAddon("EZMasterLoot", reloaded)
local reloadEvent
for i = oldFrames + 1, #frames do
    if frames[i].scripts.OnEvent then reloadEvent = frames[i] end
end
reloadEvent.scripts.OnEvent(reloadEvent, "PLAYER_LOGIN")
reloadEvent.scripts.OnEvent(reloadEvent, "UPDATE_INSTANCE_INFO")
assert(reloaded.raid.active == savedFirst and savedFirst ~= first and #EZMasterLootDB.raids == 1
    and savedFirst.plusPlayers.liveplayer.count == 2 and #savedFirst.history == 2,
    "reload did not restore the correct raid by its saved identifier")

inInstance = false
reloadEvent.scripts.OnEvent(reloadEvent, "ZONE_CHANGED_NEW_AREA")
inInstance, lockout = true, 100000000000001
reloadEvent.scripts.OnEvent(reloadEvent, "ZONE_CHANGED_NEW_AREA")
reloadEvent.scripts.OnEvent(reloadEvent, "UPDATE_INSTANCE_INFO")
local largeIDRaid = reloaded.raid.active
inInstance = false
reloadEvent.scripts.OnEvent(reloadEvent, "ZONE_CHANGED_NEW_AREA")
inInstance, lockout = true, 100000000000002
reloadEvent.scripts.OnEvent(reloadEvent, "ZONE_CHANGED_NEW_AREA")
reloadEvent.scripts.OnEvent(reloadEvent, "UPDATE_INSTANCE_INFO")
assert(largeIDRaid and reloaded.raid.active ~= largeIDRaid,
    "distinct large lockout IDs were rounded into the same raid")

print("raid_history tests passed")
