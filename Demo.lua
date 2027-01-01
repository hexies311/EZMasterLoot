-- The Minibar demo.
local _, EML = ...
local S = EML.private
local ColorPlayerName, RosterClasses = S.ColorPlayerName, S.RosterClasses
local PlusClass, rollCopies = S.PlusClass, S.rollCopies

-- The Minibar demo only feeds the display: no tracked rolls, history, +1 or chat.
-- Rolls are {seconds after start, EML.testPlayers index, kind, value}.
EML.demoScenes = {
    {item = "|cffa335ee[Thunderfury, Blessed Blade of the Windseeker]|r", icon = "INV_Sword_39", duration = 15,
        rolls = {{2, 1, "OS", 88}, {4, 2, "MS", 62}, {7, 3, "MS", 62}, {11, 4, "MS", 91}}},
    {item = "|cff0070dd[Aurastone Hammer]|r", icon = "INV_Hammer_05", duration = 8, rolls = {},
        send = "Disenchant"},
    {item = "|cffa335ee[Nightslayer Boots]|r", icon = "INV_Boots_08", send = "Bank"},
    {item = "|cff0070dd[Brutality Blade]|r", icon = "INV_Sword_25", duration = 15,
        rolls = {{2, 3, "MS", 77}, {4, 1, "MS", 45}, {7, 4, "OS", 99}, {10, 2, "MS", 93}}},
    {item = "|cff1eff00[Fiery Core]|r", icon = "INV_Misc_Gem_Pearl_04", send = "Bank"},
    {item = "|cff0070dd[Wristguards of Stability]|r", icon = "INV_Bracer_07", send = "Disenchant"},
}

function EML.StopDemo()
    local demo = EML.demo
    if not demo then return false end
    EML.demo = nil
    if demo.roll then demo.roll.finished = true end
    for i = #EML.activeRollResults, 1, -1 do
        if EML.activeRollResults[i].demo then table.remove(EML.activeRollResults, i) end
    end
    EML.UpdateActiveRollBar()
    return true
end

local function AddDemoResult(scene, text, awarded, shown)
    table.insert(EML.activeRollResults, 1, {
        demo = true, item = "|cff33ff99[DEMO]|r " .. scene.item, link = scene.item,
        icon = "Interface\\Icons\\" .. scene.icon, text = text, awarded = awarded,
        expires = GetTime() + EZMasterLootDB.minibarSeconds, shownInMinibar = shown,
    })
end

local function DemoAward(scene, winner)
    local text
    if winner then
        text = "Awarded to " .. ColorPlayerName(winner.name, EML.demo.classes[string.lower(winner.name)])
    elseif scene.send == "Bank" then
        local name = EZMasterLootDB.bankCharacter
        text = "Banked to " .. ColorPlayerName(name ~= "" and name or "Vaultie", PlusClass(RosterClasses(), name))
    else
        local name = EZMasterLootDB.disenchanterCharacter
        text = "Disenchanted by "
            .. ColorPlayerName(name ~= "" and name or "Shardwick", PlusClass(RosterClasses(), name))
    end
    AddDemoResult(scene, text, true)
end

function EML.UpdateDemo(now)
    local demo = EML.demo
    if not demo then return end
    if not EZMasterLootDB.showActiveRollBar then EML.StopDemo(); return end
    local roll = demo.roll
    if roll then
        local scene, changed = demo.scene, false
        local nextRoll = scene.rolls[#roll.rolls + 1]
        if nextRoll and now - demo.started >= nextRoll[1] then
            local player = EML.testPlayers[nextRoll[2]]
            roll.rolls[#roll.rolls + 1] = {name = player.name, kind = nextRoll[3], value = nextRoll[4]}
            changed = true
        end
        local remaining = math.ceil(roll.deadline - now)
        if remaining <= 0 then
            local winner = rollCopies.Leader(roll)
            local text = "|cffb0b0b0No rolls received|r"
            if winner then
                text = "|cff80e699Winner:|r [" .. winner.kind .. "] "
                    .. ColorPlayerName(winner.name, demo.classes[string.lower(winner.name)])
                    .. " (" .. winner.value .. ")"
            end
            local bar = EML.activeRollBar
            roll.finished = true
            demo.roll, demo.winner, demo.awardAt = nil, winner, now + 2.5
            AddDemoResult(scene, text, nil, bar and bar:IsShown() and bar.row.rollSession == roll)
            EML.UpdateActiveRollBar()
            return
        end
        if changed or remaining ~= demo.remaining then
            demo.remaining = remaining
            EML.UpdateActiveRollBar()
        end
        local bar = EML.activeRollBar
        if bar and bar:IsShown() then EML.UpdateCountdownBar(bar.row.progress, roll, now, 200) end
    elseif demo.awardAt then
        if now < demo.awardAt then return end
        demo.awardAt = nil
        demo.nextAt = now + 4
        DemoAward(demo.scene, demo.winner)
        EML.UpdateActiveRollBar()
    elseif now >= demo.nextAt then
        demo.index = demo.index % #EML.demoScenes + 1
        local scene = EML.demoScenes[demo.index]
        demo.scene, demo.started, demo.winner, demo.remaining = scene, now, nil, nil
        if scene.duration then
            demo.roll = {item = scene.item, icon = "Interface\\Icons\\" .. scene.icon, rolls = {},
                duration = scene.duration, deadline = now + scene.duration, demo = true}
        else
            demo.nextAt = now + 4
            DemoAward(scene)
        end
        EML.UpdateActiveRollBar()
    end
end

function EML.ToggleDemo()
    if EML.StopDemo() then
        print("|cff33ff99EZMasterLoot:|r Minibar demo stopped.")
        return
    end
    if not EZMasterLootDB.showActiveRollBar then
        print("|cffff5555EZMasterLoot:|r Turn on Minibar in Settings to run the demo.")
        return
    end
    if #S.trackedRolls > 0 then
        print("|cffff5555EZMasterLoot:|r Reset or distribute tracked rolls before running the demo.")
        return
    end
    local classes = {}
    for _, player in ipairs(EML.testPlayers) do classes[string.lower(player.name)] = player.class end
    EML.demo = {index = 0, nextAt = GetTime(), classes = classes}
    if S.mainFrame then S.mainFrame:Hide() end
    EML.UpdateActiveRollBar()
    EML.UpdateDemo(GetTime())
    print("|cff33ff99EZMasterLoot:|r Minibar demo running. Type /ezml demo again to stop.")
end
