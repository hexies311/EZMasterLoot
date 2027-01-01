setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

SlashCmdList.EZMASTERLOOT("demo")
local bar = named.EZMasterLootActiveRollBar
assert(bar.shown and bar.row.shown and bar.row.item.label:find("[DEMO]", 1, true), "the demo did not start a roll")

local seen, sent = {}, 0
SendChatMessage = function() sent = sent + 1 end
local function run(seconds)
    for _ = 1, seconds * 2 do
        clock = clock + 0.5
        eventFrame.scripts.OnUpdate(eventFrame)
        for _, result in ipairs(EML.activeRollResults) do seen[result.text:match("^%S+ %S+")] = true end
        if bar.row.shown and bar.row.leader.label:find("Tied lead", 1, true) then seen.tie = true end
    end
end
run(120)
assert(seen.tie and seen["Awarded to"] and seen["Banked to"] and seen["Disenchanted by"],
    "the demo skipped a tie, winner, bank or disenchant award")
assert(EML.demo and #EZMasterLootDB.history == 0 and sent == 0 and next(EZMasterLootDB.plusPlayers) == nil,
    "the demo stopped looping, sent chat or saved records")

SlashCmdList.EZMASTERLOOT("demo")
assert(not EML.demo and #EML.activeRollResults == 0 and not bar.row.shown, "the demo did not stop cleanly")

print("minibar demo tests passed")
