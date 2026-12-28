setfenv(1, assert(loadfile("tests\\support\\ui.lua"))())

openTestSettings()
settings:Hide()
SlashCmdList.EZMASTERLOOT("live")
window:Hide()
setupLiveLoot()

do
    local original = {guid = UnitGUID, name = UnitName, exists = UnitExists, secret = issecretvalue,
        party = C_PartyInfo, unit = UnitIsUnit, print = print}
    local restricted, messages = {}, {}
    issecretvalue = function(value) return value == restricted end
    UnitGUID = function() error("loot sessions must not use a target GUID") end
    UnitName = function(unit) if unit == "target" then return restricted end return "Live Boss" end
    UnitIsUnit = function() return false end
    C_PartyInfo = {GetLootMethod = function() return 2, 0, 1 end}
    print = function(message) messages[#messages + 1] = message end

    SlashCmdList.EZMASTERLOOT("test")
    named.EZMasterLootFrame.lootTab.scripts.OnClick()
    SlashCmdList.EZMASTERLOOT("live")
    assert(lootRow("Live Item"), "switching to live mode failed with a restricted target")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_READY")
    EML.StartRoll(1, "MS")
    assert(visibleText("ACTIVE ROLL"), "loot session did not allow a live roll")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    assert(window.shown and lootRow("Live Item") and visibleText("ACTIVE ROLL"),
        "consecutive loot events lost the current loot session")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_SLOT_CLEARED", restricted)
    assert(visibleText("ACTIVE ROLL") and messages[#messages]:find("loot slot is restricted", 1, true),
        "restricted cleared slot did not preserve the roll and report the restriction")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    SlashCmdList.EZMASTERLOOT("clear")

    UnitExists = function() return false end
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_OPENED")
    EML.StartRoll(1, "MS")
    assert(window.shown and lootRow("Live Item") and visibleText("ACTIVE ROLL"),
        "loot without a selected target did not support rolling")
    eventFrame.scripts.OnEvent(eventFrame, "LOOT_CLOSED")
    SlashCmdList.EZMASTERLOOT("clear")
    UnitGUID, UnitName, UnitExists, issecretvalue = original.guid, original.name, original.exists, original.secret
    C_PartyInfo, UnitIsUnit, print = original.party, original.unit, original.print
end

print("loot_session tests passed")
