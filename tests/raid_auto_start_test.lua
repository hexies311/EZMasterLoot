setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

local inInstance, name, map, lockout, requests = true, "Molten Core", 409, nil, 0
RAID_CLASS_COLORS = {MAGE = {r = 0.2, g = 0.7, b = 1}}
function GetBuildInfo() return nil, nil, nil, 16001 end
function IsInRaid() return true end
function GetNumGroupMembers() return 1 end
function GetRaidRosterInfo() return "LivePlayer", nil, nil, nil, nil, "MAGE" end
function UnitName(unit)
    if unit == "raid1" then return "LivePlayer" end
    if unit == "target" then return "Raid Boss" end
end
function UnitClass() return "Mage", "MAGE" end
function GetInstanceInfo()
    if inInstance then return name, "raid", 1, nil, nil, nil, nil, map end
    return "Eastern Kingdoms", "none", 0
end
function RequestRaidInfo() requests = requests + 1 end
function GetNumSavedInstances() return lockout and 1 or 0 end
function GetSavedInstanceInfo()
    return name, lockout, 1000, 1, true, false, 0, true, 40, nil, nil, nil, nil, map
end
local function event(eventName, ...)
    eventFrame.scripts.OnEvent(eventFrame, eventName, ...)
end

event("ZONE_CHANGED_NEW_AREA")
local first = EML.raid.active
assert(first and not first.lockout and first.participants.liveplayer and requests == 1,
    "first entry did not start an unlinked raid before the lockout response")
event("PLAYER_ENTERING_WORLD")
event("UPDATE_INSTANCE_INFO")
assert(EML.raid.active == first and #EZMasterLootDB.raids == 1,
    "repeated zone or lockout events created duplicate records")

local rosterName = UnitName
setupLiveLoot()
UnitName = rosterName
C_PartyInfo = {GetLootMethod = function() return "master", 0 end}
EZMasterLootDB.confirmAwards = false
EZMasterLootDB.bankCharacter = "LivePlayer"
liveItemLink = "|cffa335ee|Hitem:19019:0:0:0|h[Live Item]|h|r"
event("LOOT_OPENED")
window.lootTab.scripts.OnClick()
local item = lootRow("Live Item")
item.scripts.OnClick(item, "LeftButton")
itemButtons(item)[2].scripts.OnClick()
assert(#first.history == 1 and first.history[1].recipient == "LivePlayer" and not first.lockout,
    "loot awarded before lockout availability was not saved to the provisional raid")
event("LOOT_CLOSED")

inInstance = false
event("ZONE_CHANGED_NEW_AREA")
inInstance = true
event("ZONE_CHANGED_NEW_AREA")
event("UPDATE_INSTANCE_INFO")
assert(window.shown and EML.raid.selected == first and not EML.raid.active,
    "returning without a lockout did not ask about the prior record")
actionButton("START NEW").scripts.OnClick()
local second = EML.raid.active
assert(second and second ~= first and #first.history == 1 and #EZMasterLootDB.raids == 2,
    "choosing a new raid merged or removed the previous provisional history")
lockout = 99
event("UPDATE_INSTANCE_INFO")
assert(second.lockout and EZMasterLootDB.raidSelections[second.lockout] == second.id
    and not first.lockout and #first.history == 1,
    "a later lockout did not attach to the explicitly chosen new raid")
inInstance = false
event("ZONE_CHANGED_NEW_AREA")
inInstance = true
event("ZONE_CHANGED_NEW_AREA")
event("UPDATE_INSTANCE_INFO")
assert(EML.raid.active == second and #EZMasterLootDB.raids == 2,
    "a linked raid did not automatically resume on re-entry")

inInstance = false
event("ZONE_CHANGED_NEW_AREA")
inInstance, name, map, lockout = true, "Blackwing Lair", 469, nil
event("ZONE_CHANGED_NEW_AREA")
local third = EML.raid.active
assert(third and third.name == name and not third.lockout,
    "a different fresh raid did not start automatically")
inInstance = false
event("ZONE_CHANGED_NEW_AREA")
inInstance, lockout = true, 1000
event("ZONE_CHANGED_NEW_AREA")
event("UPDATE_INSTANCE_INFO")
assert(not EML.raid.active and EML.raid.selected == third and window.shown,
    "an unmapped lockout silently bypassed an existing unlinked record")
openRaid(third)
actionButton("USE").scripts.OnClick()
assert(EML.raid.active == third and EZMasterLootDB.raidSelections[third.lockout] == third.id,
    "resuming an unlinked record did not attach the newly available lockout")

inInstance = false
event("ZONE_CHANGED_NEW_AREA")
inInstance = true
event("ZONE_CHANGED_NEW_AREA")
window:Hide()
clock = clock + 5
eventFrame.scripts.OnUpdate(eventFrame)
assert(window.shown and not EML.raid.active and EML.raid.selected == third,
    "a missing lockout response did not prompt after the timeout")
actionButton("START NEW").scripts.OnClick()
local fourth = EML.raid.active
event("UPDATE_INSTANCE_INFO")
assert(not EML.raid.active and EML.raid.selected == fourth and fourth ~= third
    and EZMasterLootDB.raidSelections[third.lockout] == third.id,
    "a late conflicting lockout silently merged separate raid records")

local raidCount = #EZMasterLootDB.raids
SlashCmdList.EZMASTERLOOT("test")
inInstance = false
event("ZONE_CHANGED_NEW_AREA")
RequestRaidInfo = nil
inInstance, name, map, lockout = true, "Onyxia's Lair", 249, nil
event("ZONE_CHANGED_NEW_AREA")
assert(#EZMasterLootDB.raids == raidCount and not EML.raid.active,
    "entering a different raid in test mode created a real raid record")
SlashCmdList.EZMASTERLOOT("live")
assert(EML.raid.active and EML.raid.active.name == name and not EML.raid.active.lockout,
    "an unavailable lockout API prevented automatic creation of a new raid")

function RequestRaidInfo() requests = requests + 1 end
lockout = 321
event("UPDATE_INSTANCE_INFO")
local linked, count = EML.raid.active, #EZMasterLootDB.raids
assert(linked.lockout, "the fresh raid did not link its lockout")
inInstance = false
event("ZONE_CHANGED_NEW_AREA")
inInstance, lockout = true, nil
event("ZONE_CHANGED_NEW_AREA")
event("UPDATE_INSTANCE_INFO")
event("UPDATE_INSTANCE_INFO")
assert(not EML.raid.active and #EZMasterLootDB.raids == count and window.shown,
    "an empty lockout response created another record for a previously linked raid")
lockout = 321
event("UPDATE_INSTANCE_INFO")
assert(EML.raid.active == linked and #EZMasterLootDB.raids == count,
    "a later lockout response did not restore the linked raid")

local loadedInfo, difficulty = GetInstanceInfo, 0
function GetInstanceInfo()
    if inInstance then return name, "raid", difficulty, nil, nil, nil, nil, map end
    return loadedInfo()
end
inInstance = false
event("ZONE_CHANGED_NEW_AREA")
inInstance, name, map, lockout = true, "Hyjal Summit", 2981, nil
count = #EZMasterLootDB.raids
event("ZONE_CHANGED_NEW_AREA")
assert(not EML.raid.active and #EZMasterLootDB.raids == count,
    "a still-loading raid difficulty created a record")
difficulty, clock = 242, clock + 1
eventFrame.scripts.OnUpdate(eventFrame)
local loaded = EML.raid.active
assert(loaded and loaded.difficulty == 242 and #EZMasterLootDB.raids == count + 1,
    "the raid record was not started once the difficulty loaded")
difficulty = 0
event("ZONE_CHANGED_NEW_AREA")
assert(EML.raid.active == loaded and #EZMasterLootDB.raids == count + 1,
    "a transient difficulty inside the raid dropped the active record")

print("raid_auto_start tests passed")
