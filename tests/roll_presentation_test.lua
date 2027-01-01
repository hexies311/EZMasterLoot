setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
settings:Hide()
UnitName = function(unit) if unit == "player" then return "TestPlayerA" end end
UnitClass = function(unit) if unit == "player" then return "Mage", "MAGE" end end
IsInRaid = function() return false end
GetNumSubgroupMembers = function() return 0 end
RAID_CLASS_COLORS = {MAGE = {r = 0.2, g = 0.7, b = 1}}
CLASS_ICON_TCOORDS = {MAGE = {0.25, 0.5, 0, 0.25}}

EML.StartRoll(-1)
local leader = rollRow("TestPlayerA")
assert(leader.crown.shown and not leader.tieBadge.shown and not leader.rank.shown
    and rollRow("TestPlayerB").rank.shown,
    "the unique leader's crown did not replace its rank")
assert(leader.appear.playCount == 1, "new roll row did not fade in")
EML.Refresh()
assert(rollRow("TestPlayerA").appear.playCount == 1, "refresh replayed a roll row's entrance")

eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "TestTie rolls 96 (1-100)")
assert(rollRow("TestPlayerA").tieBadge.shown and not rollRow("TestPlayerA").crown.shown
    and rollRow("TestTie").tieBadge.shown and not rollRow("TestTie").crown.shown,
    "tied leaders were shown as a unique winner")
local session = countdownBar().rollSession
session.trackingInterrupted = true
EML.Refresh()
assert(visibleText("TRACKING INTERRUPTED") and not rollRow("TestPlayerA").crown.shown
    and not rollRow("TestPlayerA").tieBadge.shown,
    "interrupted tracking did not suppress the winner and tie badges")

SlashCmdList.EZMASTERLOOT("clear")
EML.StartRoll(-1)
clock = 10
eventFrame.scripts.OnUpdate(eventFrame)
assert(rollRow("TestPlayerA").crown.shown and rollRow("TestPlayerA").crown.vertexColor[2] == 0.82,
    "completed unique winner did not receive the brighter crown")
local finished = countdownBar().rollSession
finished.awarded = {testplayera = true}
EML.Refresh()
assert(not rollRow("TestPlayerB").crown.shown, "the next unawarded player was shown as the winner")

SlashCmdList.EZMASTERLOOT("clear")
EML.testPlayers = defaultTestPlayers
RAID_CLASS_COLORS.ROGUE = {r = 1, g = 0.96, b = 0.41}
openTestSettings()
settings:Hide()
EML.StartRoll(-1)
assert(rollRow("Corvin").text.label == "|cfffff569Corvin|r", "sample roller lost its class color")

print("roll presentation tests passed")
