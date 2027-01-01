setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
settings:Hide()
SlashCmdList.EZMASTERLOOT("live")
setupLiveLoot()

local leading, outbox = true, {}
function IsInGroup() return true end
function IsInRaid() return false end
C_PartyInfo = {GetLootMethod = function() return "master", 0 end}
C_ChatInfo = {SendAddonMessage = function(_, message)
    assert(#message <= 255, "sync message is too long")
    outbox[#outbox + 1] = message
    return 0
end}
EML.IsMasterLooter = function() return leading end
EML.CurrentMasterLooter = function() return "LootBoss" end

local function share()
    outbox = {}
    for _ = 1, 10 do
        clock = clock + 0.5
        EML.Sync.Tick(clock)
    end
    return outbox
end

local function receive(messages, sender)
    for _, message in ipairs(messages) do EML.Sync.OnMessage("EZMLT", message, "PARTY", sender or "LootBoss") end
end

eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
EML.StartRoll(1)
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "FirstRoller rolls 75 (1-100)")
local opening = share()
assert(#opening > 0, "the loot master did not share the roll")

leading = false
receive(opening, "Impostor")
assert(not EML.Sync.Active(), "a message from someone other than the loot master was accepted")
receive(opening, "LootBoss-Realm")
assert(EML.Sync.Active(), "the loot master's messages were ignored")
assert(#EML.Sync.Loot() == 1 and #EML.Sync.Rolls() == 1, "loot and roll were not mirrored")

SlashCmdList.EZMASTERLOOT("clear")
window:Show()
window.lootTab.scripts.OnClick()
assert(visibleText("read only") and visibleText("ACTIVE ROLL") and visibleText("FirstRoller"),
    "the viewer does not see the active roll")
local listed = 0
for _, frame in ipairs(frames) do
    if frame.kind == "Button" and isVisible(frame) and frame.selection
        and frame.text.label:find("Live Item", 1, true) then listed = listed + 1 end
end
assert(listed == 1, "the rolled item is listed more than once")
assert(not rollRow("FirstRoller") or #itemButtons(rollRow("FirstRoller")) == 0,
    "the viewer was given award controls")
window:Hide()
EML.UpdateActiveRollBar()
assert(EML.activeRollBar.row.rollSession == EML.Sync.Rolls()[1] and not EML.activeRollBar.rulesButton.shown,
    "the Minibar does not follow the loot master")
window:Show()

leading = true
EML.StartRoll(1)
share()
eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_SYSTEM", "SecondRoller rolls 90 (1-100)")
clock = clock + EZMasterLootDB.rollSeconds
eventFrame.scripts.OnUpdate(eventFrame)
outbox = {}
EML.Sync.OnMessage("EZMLT", "H", "PARTY", "Viewer")
local resent = share()
assert(resent[1]:find("\nD\t", 1, true) or table.concat(resent):find("\nS\t", 1, true),
    "a hello did not bring a resend")

-- A viewer who joins now gets the whole current state and asks for anything missed.
leading = false
EZMasterLootDB.syncView = false
assert(not EML.Sync.Active(), "following could not be turned off")
EZMasterLootDB.syncView = true
receive(resent)
outbox = {}
clock = clock + 31
EML.Sync.Tick(clock)
assert(outbox[1] == "H", "a viewer with a gap did not ask for a resend")

leading = true
EML.Sync.OnMessage("EZMLT", "H", "PARTY", "Viewer")
clock = clock + 6
local full = share()
leading = false
receive(full)
local newest = EML.Sync.Rolls()[1]
assert(newest.finished and newest.rolls[1].name == "SecondRoller" and newest.rolls[1].value == 90,
    "the finished roll was not mirrored")
window.lootTab.scripts.OnClick()
assert(visibleText("ROLL COMPLETE") and visibleText("SecondRoller"), "the viewer does not see the result")

-- Awards reach the viewer's Minibar once.
leading = true
EML.AddMinibarAwardResult("SecondRoller", false, false, "Live Item", "test-icon")
local awards = share()
leading = false
EML.activeRollResults = {}
receive(awards)
assert(#EML.activeRollResults == 1 and EML.activeRollResults[1].awarded
    and EML.activeRollResults[1].text:find("SecondRoller", 1, true), "the viewer got no award card")
leading = true
EML.Sync.OnMessage("EZMLT", "H", "PARTY", "Viewer")
clock = clock + 6
local repeated = share()
leading = false
receive(repeated)
assert(#EML.activeRollResults == 1, "a resend repeated the award card")

-- Standings and rules reach the viewer without touching the viewer's own.
leading = true
local rules = string.rep("Main spec first \195\169 ", 20)
EZMasterLootDB.lootRules, EZMasterLootDB.plusEnabled = rules, true
EZMasterLootDB.plusPlayers = {standingone = {name = "StandingOne", count = 2, class = "MAGE"}}
EML.Sync.OnMessage("EZMLT", "H", "PARTY", "Viewer")
clock = clock + 6
local shared = share()
EZMasterLootDB.lootRules, EZMasterLootDB.plusPlayers = "My own rules", {}
leading = false
receive(shared)
assert(EML.Sync.Text("lootRules") == rules, "long rules were not rebuilt")
window.plusTab.scripts.OnClick()
local standing = statusRow("StandingOne")
assert(standing and standing.plus.label == "+2" and visibleText("read only"), "the viewer has no standings")
assert(not standingsTrash(), "the viewer can clear standings")
for _, button in pairs(standing.iconButtons) do assert(not isVisible(button), "the viewer can edit standings") end
window.rulesTab.scripts.OnClick()
local edits = {}
for _, frame in ipairs(frames) do
    if frame.kind == "EditBox" and isVisible(frame) and frame:GetText() == rules then edits[#edits + 1] = frame end
end
assert(#edits == 1, "the viewer does not see the rules")
edits[1]:SetText("typed over")
assert(edits[1]:GetText() == rules and EZMasterLootDB.lootRules == "My own rules",
    "the viewer could change rules")
assert(not visibleButton("Announce") and not actionButton("Announce"), "the viewer can announce rules")
EZMasterLootDB.syncView = false
EML.Refresh()
assert(not isVisible(edits[1]), "the shared rules stayed after following was turned off")
EZMasterLootDB.syncView = true
window.lootTab.scripts.OnClick()

-- The raid's history reaches the viewer, follows deletions and offers no editing.
leading = true
local active = {id = 7, name = "Hyjal", started = 100, history = {
    {item = "Newer Blade", recipient = "BladeWinner", method = "MS", roll = 88, time = "now"},
    {item = "Older Shield", recipient = "ShieldWinner", method = "Bank", time = "now"},
}, plusPlayers = {}, participants = {}}
table.insert(EZMasterLootDB.raids, 1, active)
EML.raid.active = active
local function resend()
    leading = true
    EML.Sync.OnMessage("EZMLT", "H", "PARTY", "Viewer")
    clock = clock + 6
    local messages = share()
    leading = false
    receive(messages)
    return messages
end
local before = resend()
local mirrored = EML.Sync.History()
assert(#mirrored == 2 and mirrored[1].recipient == "BladeWinner" and mirrored[1].roll == 88,
    "the raid history was not mirrored newest first")
window.historyTab.scripts.OnClick()
assert(visibleText("Hyjal") and visibleText("Newer Blade") and visibleText("Older Shield"),
    "the viewer does not see the raid history")
local player = historyPlayerRow("BladeWinner")
player.scripts.OnClick(player, "LeftButton")
player = historyPlayerRow("BladeWinner")
player.scripts.OnEnter(player)
assert(not isVisible(player.deleteButton), "the viewer can delete a player's history")
local item
for _, frame in ipairs(frames) do
    if frame.kind == "Button" and isVisible(frame) and frame.trackingLabel and frame.deleteButton then item = frame end
end
assert(item and not isVisible(item.deleteButton), "the viewer can delete an item's history")
item.scripts.OnClick(item, "LeftButton")
assert(#historyDetails() == 1 and not isVisible(historyDetails()[1].deleteButton),
    "the viewer can delete an award")
leading = true
table.remove(active.history, 1)
local removal = share()
assert(table.concat(removal):find("\nD\tH", 1, true), "a deleted award was not sent")
leading = false
receive(before)
receive(removal)
assert(#EML.Sync.History() == 1, "a deleted award stayed with the viewer")
EML.raid.active = nil
resend()
assert(#EML.Sync.History() == 1, "the history was dropped after leaving the raid instance")
window.lootTab.scripts.OnClick()

clock = clock + EML.Sync.STALE_SECONDS
window.lootTab.scripts.OnClick()
assert(visibleText("Connection lost"), "a silent loot master was not reported")

EML.CurrentMasterLooter = function() return "Master loot off" end
EML.Sync.Tick(clock)
assert(not EML.Sync.Active() and not visibleText("read only"),
    "the viewer kept following after master loot ended")
