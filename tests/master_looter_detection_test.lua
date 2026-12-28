setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

do
    local original = {party = C_PartyInfo, legacy = GetLootMethod, native = _G.IsMasterLooter,
        unit = UnitIsUnit, enum = Enum, print = print}
    local method, partyID, raidID = 2, nil, 7
    C_PartyInfo = {GetLootMethod = function() return method, partyID, raidID end}
    Enum = {LootMethod = {Masterlooter = 2}}
    GetLootMethod, _G.IsMasterLooter = nil, nil
    UnitIsUnit = function(unit, player) return unit == "raid7" and player == "player" end
    local function lootReport()
        local oldPrint, lines = print, {}
        print = function(line) lines[#lines + 1] = line end
        SlashCmdList.EZMASTERLOOT("lootdebug")
        print = oldPrint
        return table.concat(lines, "\n")
    end

    window:Hide()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown, "raid master looter's loot window did not open")
    _G.IsMasterLooter = function() return false end
    window:Hide()
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    assert(window.shown, "raid roster fallback did not recognize the master looter")
    _G.IsMasterLooter = nil
    raidID, partyID = 8, 1
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    assert(not window.shown, "another raid master looter opened the addon")
    local report = lootReport()
    assert(report:find("Loot method: 2; party ID: 1; raid ID: 8", 1, true)
        and report:find("mode=live; master=false; game slots=0; detected=not scanned", 1, true),
        "loot diagnostics did not record the rejected loot event")

    raidID, partyID = 1, 0
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown, "explicit local master-looter ID was rejected by the raid-index comparison")
    raidID, partyID = nil, 0
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    assert(window.shown, "party master looter's loot window did not open")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    report = lootReport()
    assert(report:find("Last loot event: LOOT_CLOSED", 1, true)
        and report:find("mode=live; master=true; game slots=0; detected=0", 1, true),
        "loot diagnostics lost the open snapshot after the loot window closed")
    method = 3
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(not window.shown, "non-master loot method opened the addon")

    C_PartyInfo = nil
    GetLootMethod = function() return "master", nil, 7 end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown, "legacy loot method did not recognize the raid master looter")
    UnitIsUnit = nil
    local errors = {}
    print = function(message) errors[#errors + 1] = message end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(not window.shown and #errors == 1 and errors[1]:find("unit comparison API is unavailable", 1, true),
        "unavailable raid-unit comparison was not reported once")
    UnitIsUnit = original.unit
    window:Hide()
    GetLootMethod = nil
    _G.IsMasterLooter = function() return true end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    assert(window.shown, "native master-looter detection did not open the addon")

    _G.IsMasterLooter = nil
    errors = {}
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(not window.shown and #errors == 1 and errors[1]:find("loot method API is unavailable", 1, true),
        "missing master-looter APIs were not reported once")
    C_PartyInfo, GetLootMethod, _G.IsMasterLooter = original.party, original.legacy, original.native
    UnitIsUnit, Enum, print = original.unit, original.enum, original.print
end

print("master_looter_detection tests passed")
