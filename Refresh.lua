-- Redraws the main window for the selected tab.
local _, EML = ...
local S = EML.private
local CleanName, RosterClasses, PlayerClass = S.CleanName, S.RosterClasses, S.PlayerClass
local ColorPlayerName, PlusPlayers, PlusClass = S.ColorPlayerName, S.PlusPlayers, S.PlusClass
local plusActions, RunPlusAction = S.plusActions, S.RunPlusAction
local CreateMainWindow, SetHeaderTabSelected = S.CreateMainWindow, S.SetHeaderTabSelected
local ClearRows, AcquireRow, AddHint = S.ClearRows, S.AcquireRow, S.AddHint
local RefreshHistory, AddPlusDeleteControls = S.RefreshHistory, S.AddPlusDeleteControls

-- Asks before a saved player is removed from the standings.
local function ConfirmRemovePlayer(selected)
    local players = PlusPlayers()
    local key = string.lower(CleanName(selected.name))
    if S.activeTab ~= "plus" or not S.mainFrame:IsShown() or not EZMasterLootDB.plusEnabled
        or players[key] ~= selected then
        print("|cffff5555EZMasterLoot:|r This player entry is no longer available.")
        return
    end
    EML.raid.plusMenu = nil
    S.confirmClearPlus = false
    S.confirmDeletePlus = {
        players = players, key = key, player = selected,
        name = selected.name, count = selected.count,
    }
    EML.Refresh()
end

local function AddStandingsRow(y, selected, classes)
    local row = AcquireRow("plusPlayer", EML.raid.CreatePlusRow)
    row:SetPoint("TOPLEFT", 0, y)
    EML.raid.FillPlusRow(row, selected, PlayerClass(classes, selected.name, selected))
    for _, action in ipairs(plusActions) do
        local selectedAction = action
        local button = row.iconButtons[action[1]]
        if button then
            button.tooltip = action[7]
            button:SetScript("OnClick", function()
                RunPlusAction(selected, selectedAction)
            end)
        end
    end
    local menu = row.iconButtons.MENU
    menu.tooltip = "Reset or remove this player"
    menu:SetScript("OnClick", function()
        S.confirmClearPlus, S.confirmDeletePlus = false, nil
        EML.raid.plusMenu = EML.raid.plusMenu ~= selected and selected or nil
        EML.Refresh()
    end)
    y = y - 33
    if EML.raid.plusMenu == selected then
        y = EML.raid.PlusMenu(y, selected, plusActions[3], RunPlusAction, function()
            ConfirmRemovePlayer(selected)
        end)
    end
    return AddPlusDeleteControls(y, selected)
end

local function RenderStandings(y, classes)
    local players = {}
    for _, player in pairs(PlusPlayers()) do players[#players + 1] = player end
    table.sort(players, function(a, b) return string.lower(a.name) < string.lower(b.name) end)
    EML.raid.StandingsHeader(#players > 0)
    if #players == 0 then
        AddHint("No players recorded yet. Rolls and MS awards add players.", y)
        return y - 24
    end
    for _, player in ipairs(players) do
        y = AddStandingsRow(y, player, classes)
    end
    return y
end

-- Draws the selected tab, or the loot master's copy of it while sharing.
local function RenderActiveTab(y, classes)
    local viewing = EML.Sync and EML.Sync.Active()
    if S.activeTab == "rules" then
        if viewing then return EML.RenderMirrorRules(y) end
        return EML.RenderLootRules(y)
    elseif S.activeTab == "plus" then
        if viewing then return EML.RenderMirrorStandings(y, classes) end
        if not S.testMode and EML.raid.zone and not EML.raid.active then
            AddHint("Select or start a raid in History to use raid standings.", y)
            return y - 24
        end
        if not EZMasterLootDB.plusEnabled then
            AddHint("Enable MS > OS +1 in Settings to use saved records.", y)
            return y - 24
        end
        return RenderStandings(y, classes)
    elseif S.activeTab == "history" then
        if viewing then return EML.RenderMirrorHistory(y, classes) end
        EML.raid.readOnly = false
        return RefreshHistory(y, classes)
    end
    if viewing then return EML.RenderMirror(y, classes) end
    return EML.RenderLootTab(y, classes)
end

function EML.Refresh()
    if not S.mainFrame then CreateMainWindow() end
    EML.UpdateActiveRollBar()
    if S.confirmClearPlus and S.confirmClearPlus ~= PlusPlayers() then S.confirmClearPlus = false end
    if S.activeTab ~= "history" then S.historyDelete = nil end
    if S.activeTab ~= "plus" or not EZMasterLootDB.plusEnabled then
        S.confirmDeletePlus, EML.raid.plusMenu = nil, nil
    end
    ClearRows()
    if S.mainFrame.plusHeader and S.mainFrame.plusHeader:IsShown() then
        S.mainFrame.plusHeader:Hide()
        S.mainFrame.scroll:SetPoint("TOPLEFT", 12, -78)
    end
    SetHeaderTabSelected(S.mainFrame.lootTab, S.activeTab == "loot")
    SetHeaderTabSelected(S.mainFrame.historyTab, S.activeTab == "history")
    SetHeaderTabSelected(S.mainFrame.plusTab, S.activeTab == "plus")
    SetHeaderTabSelected(S.mainFrame.rulesTab, S.activeTab == "rules")
    local classes = RosterClasses()
    local dialog = S.mainFrame.awardConfirmation
    if dialog and dialog:IsShown() then
        dialog.recipient:SetText("To: "
            .. ColorPlayerName(dialog.recipientName, PlusClass(classes, dialog.recipientName)))
    end

    local y = RenderActiveTab(-4, classes)
    S.rowsFrame:SetHeight(math.max(1, -y + 10))
end
