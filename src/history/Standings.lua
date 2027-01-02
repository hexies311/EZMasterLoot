-- +1 standings controls and the Loot Rules cards.
local ADDON, EML = ...
local S = EML.private
local SetClassTextColor, PlusPlayers = S.SetClassTextColor, S.PlusPlayers
local AcquireRow, AddHint, AddActionButton = S.AcquireRow, S.AddHint, S.AddActionButton
local CreateDeleteButton, CreateActionButton = S.CreateDeleteButton, S.CreateActionButton
local ConfigureActionButton = S.ConfigureActionButton

local function AddPlusDeleteControls(y, player)
    local request = S.confirmDeletePlus
    if not request or request.player ~= player then return y end
    AddHint("Delete this player's +1 record? Loot history is kept.", y)
    y = y - 22
    local delete = AddActionButton("plusDelete", {"DELETE", nil, 1, 0.47, 0.40}, 70, 22,
        "Delete this player's +1 record", function()
            if S.confirmDeletePlus ~= request or S.activeTab ~= "plus" or not S.mainFrame:IsShown()
                or not EZMasterLootDB.plusEnabled or PlusPlayers() ~= request.players
                or request.players[request.key] ~= request.player
                or request.player.name ~= request.name or request.player.count ~= request.count then
                print("|cffff5555EZMasterLoot:|r This player entry is no longer available or has changed.")
                if S.confirmDeletePlus == request then
                    S.confirmDeletePlus = nil
                    EML.Refresh()
                end
                return
            end
            request.players[request.key] = nil
            S.confirmDeletePlus = nil
            EML.Refresh()
        end)
    delete:SetPoint("TOPLEFT", S.rowsFrame, "TOPLEFT", 4, y)
    local cancel = AddActionButton("plusDeleteCancel", {"CANCEL", nil, 0.65, 0.68, 0.72}, 70, 22,
        "Cancel deleting this player record", function()
            if S.confirmDeletePlus == request then
                S.confirmDeletePlus = nil
                EML.Refresh()
            end
        end)
    cancel:SetPoint("TOPLEFT", S.rowsFrame, "TOPLEFT", 80, y)
    return y - 29
end

function EML.raid.PlusMenu(y, player, reset, run, remove)
    local resetButton = AddActionButton("plusReset", {"RESET", nil, 0.65, 0.68, 0.72}, 70, 22, reset[7], function()
        EML.raid.plusMenu = nil
        run(player, reset)
        EML.Refresh()
    end)
    resetButton:SetPoint("TOPLEFT", S.rowsFrame, "TOPLEFT", 179, y)
    local removeButton = AddActionButton("plusRemove", {"REMOVE", nil, 1, 0.47, 0.40}, 75, 22,
        "Delete this player's +1 record (loot history is kept)", remove)
    removeButton:SetPoint("TOPLEFT", S.rowsFrame, "TOPLEFT", 254, y)
    return y - 29
end

function EML.raid.CreateRulesCard(key, title)
    local card = CreateFrame("Frame", nil, S.rowsFrame)
    card.rulesCard = "own"
    card:SetSize(329, 164)
    card:EnableMouse(true)
    EML.CreateCard(card, 0, 0, 329, 164)
    local box = card:CreateTexture(nil, "ARTWORK")
    box:SetPoint("TOPLEFT", 8, -30)
    box:SetSize(313, 92)
    EML.RoundTexture(box)
    box:SetColorTexture(0.055, 0.06, 0.075, 1)
    local heading = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    heading:SetPoint("TOPLEFT", 10, -10)
    heading:SetText(title)
    local counter = card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    counter:SetPoint("TOPRIGHT", -10, -12)
    local edit = CreateFrame("EditBox", nil, card)
    card.edit = edit
    edit:SetPoint("TOPLEFT", 16, -36)
    edit:SetSize(297, 80)
    edit:SetMultiLine(true)
    edit:SetFontObject("GameFontHighlight")
    edit:SetAutoFocus(false)
    edit:EnableMouse(true)
    edit:SetScript("OnTextChanged", function(self)
        local text = self:GetText()
        -- Chat announcements are a single line, so pasted line breaks become spaces.
        if text:find("[\r\n]") then
            self:SetText((text:gsub("[\r\n]+", " ")))
            return
        end
        EZMasterLootDB[key] = text
        counter:SetText((#text > 255 and "|cffff5555" or "") .. #text .. " / 255")
    end)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    card:SetScript("OnMouseDown", function() edit:SetFocus() end)
    local hint = card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    card.hint = hint
    hint:SetPoint("BOTTOMLEFT", 10, 15)
    hint:SetText("Posts to raid chat")
    card.announce = CreateActionButton(card)
    card.announce:SetPoint("BOTTOMRIGHT", -8, 8)
    return card
end

function EML.RenderLootRules(y)
    local function addField(key, title, announceName)
        local card = AcquireRow(key .. "Card", function() return EML.raid.CreateRulesCard(key, title) end)
        card:SetPoint("TOPLEFT", S.rowsFrame, "TOPLEFT", 0, y)
        local input, announce = card.edit, card.announce
        S.mainFrame[key .. "Edit"] = input
        S.mainFrame[key .. "AnnounceButton"] = announce
        if input:GetText() ~= EZMasterLootDB[key] then input:SetText(EZMasterLootDB[key]) end
        ConfigureActionButton(announce, {"Announce", nil, 0.08, 0.07, 0.05}, 80, 24,
            "Announce " .. announceName .. " in raid chat", function()
                if S.activeTab ~= "rules" or not S.mainFrame:IsShown() then
                    print("|cffff5555EZMasterLoot:|r Open Loot Rules before announcing.")
                    return
                end
                EML.AnnounceInfo(key, announceName)
            end)
        announce.background:SetColorTexture(0.79, 0.59, 0.25, 1)
        -- The font's default black shadow smears dark text on the gold fill.
        announce.text:SetShadowColor(0, 0, 0, 0)
        announce.highlight:SetColorTexture(1, 1, 1, 0.15)
        y = y - 172
    end

    addField("lootRules", "Loot rules", "loot rules")
    addField("discordLink", "Discord", "the Discord link")
    AddHint("Saved automatically. Announcements: 255 bytes maximum.", y)
    return y - 20
end

function EML.raid.CreatePlusRow()
    local r = CreateFrame("Frame", nil, S.rowsFrame)
    r.background = r:CreateTexture(nil, "BACKGROUND")
    r.background:SetAllPoints()
    r.background:SetColorTexture(0.11, 0.12, 0.145, 0.95)
    r.stripe = r:CreateTexture(nil, "ARTWORK")
    r.stripe:SetPoint("TOPLEFT")
    r.stripe:SetPoint("BOTTOMLEFT")
    r.stripe:SetWidth(3)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.text:SetPoint("LEFT", 12, 0)
    r.text:SetWidth(164)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    r.countBox = r:CreateTexture(nil, "ARTWORK")
    r.countBox:SetPoint("LEFT", 188, 0)
    r.countBox:SetSize(98, 24)
    EML.RoundTexture(r.countBox)
    r.countBox:SetColorTexture(0.055, 0.06, 0.075, 1)
    r.plus = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.plus:SetPoint("CENTER", r.countBox, "CENTER", 0, 0)
    r.plus:SetWidth(40)
    r.plus:SetWordWrap(false)
    r.iconButtons = {}
    -- name, texture, left edge, width, icon size
    for _, spec in ipairs({
        {"-", "minus", 190, 26, 14},
        {"+", "plus", 258, 26, 14},
        {"MENU", "more", 300, 20, 16},
    }) do
        local button = CreateDeleteButton(r)
        button:SetSize(spec[4], 20)
        button:SetPoint("RIGHT", r, "LEFT", spec[3] + spec[4], 0)
        button.icon:SetSize(spec[5], spec[5])
        button.icon:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\media\\" .. spec[2] .. ".tga")
        if spec[1] ~= "MENU" then
            button.key = button:CreateTexture(nil, "BACKGROUND")
            button.key:SetAllPoints()
            EML.RoundTexture(button.key)
            button.key:SetColorTexture(0.165, 0.18, 0.215, 1)
            button.color = {0.91, 0.92, 0.93}
            button.icon:SetVertexColor(unpack(button.color))
        end
        button.hoverColor = {1, 0.78, 0.43}
        r.iconButtons[spec[1]] = button
    end
    r:SetSize(329, 30)
    return r
end

function EML.raid.FillPlusRow(row, player, class)
    row.text:SetText(player.name)
    SetClassTextColor(row.text, class, 1, 0.82, 0)
    local color = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
    if color then
        row.stripe:SetColorTexture(color.r, color.g, color.b, 1)
    else
        row.stripe:SetColorTexture(1, 0.82, 0, 1)
    end
    row.plus:SetText("+" .. player.count)
    if player.count > 0 then
        row.plus:SetTextColor(1, 0.78, 0.43)
    else
        row.plus:SetTextColor(0.42, 0.45, 0.50)
    end
end

-- Standings heading and its controls, pinned above the scrolling player list.
function EML.raid.StandingsHeader(hasPlayers, shared)
    local header = S.mainFrame.plusHeader
    if not header then
        header = CreateFrame("Frame", nil, S.mainFrame)
        header:SetPoint("TOPLEFT", S.mainFrame, "TOPLEFT", 12, -82)
        header.name = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        header.name:SetPoint("TOPLEFT", 4, 0)
        header.detail = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        header.detail:SetPoint("TOPLEFT", 4, -20)
        header.detail:SetTextColor(0.61, 0.64, 0.68)
        header.divider = header:CreateTexture(nil, "ARTWORK")
        header.divider:SetColorTexture(0.86, 0.65, 0.32, 0.55)
        header.divider:SetSize(329, 1)
        header.divider:SetPoint("TOPLEFT", 0, -37)
        header.reset = CreateDeleteButton(header)
        header.reset.icon:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\media\\reset.tga")
        header.reset.tooltip = "Reset all +1 counts to 0"
        header.clear = CreateDeleteButton(header)
        header.clear.tooltip = "Clear all +1 records"
        for button, x in pairs({[header.reset] = 282, [header.clear] = 306}) do
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", header, "TOPLEFT", x, -7)
        end
        header.prompt = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        header.prompt:SetPoint("TOPLEFT", 4, -51)
        header.prompt:SetTextColor(0.61, 0.64, 0.68)
        header.confirm = CreateActionButton(header)
        header.confirm:SetPoint("TOPLEFT", header, "TOPLEFT", 179, -46)
        header.cancel = CreateActionButton(header)
        header.cancel:SetPoint("TOPLEFT", header, "TOPLEFT", 259, -46)
        S.mainFrame.plusHeader = header
    end

    if shared then
        header.name:SetText(shared.name)
        header.detail:SetText(shared.detail)
        for _, control in ipairs({header.reset, header.clear, header.prompt, header.confirm, header.cancel}) do
            control:Hide()
        end
        header:SetSize(329, 42)
        header:Show()
        S.mainFrame.scroll:SetPoint("TOPLEFT", 12, -124)
        return
    end

    local raid = EML.raid.active
    header.name:SetText(S.testMode and "|cffffc66dTEST MODE|r" or raid and raid.name or "Global")
    header.detail:SetText(S.testMode and "Simulated standings" or raid and EML.raid.FormatDate(raid)
        or "Not tied to a raid")

    local displayedPlayers = PlusPlayers()
    local function Blocked()
        if not EZMasterLootDB.plusEnabled then
            print("|cffff5555EZMasterLoot:|r MS>OS+1 is disabled in Settings.")
            return true
        end
        if PlusPlayers() ~= displayedPlayers then
            S.confirmClearPlus = false
            print("|cffff5555EZMasterLoot:|r Standings changed; select the icon again.")
            EML.Refresh()
            return true
        end
    end
    for button, reset in pairs({[header.reset] = true, [header.clear] = false}) do
        button:SetScript("OnClick", function()
            if Blocked() then return end
            S.confirmDeletePlus, EML.raid.plusMenu = nil, nil
            S.confirmClearPlus, EML.raid.confirmReset = displayedPlayers, reset
            EML.Refresh()
        end)
        if hasPlayers then button:Show() else button:Hide() end
    end

    local height = 42
    if hasPlayers and S.confirmClearPlus then
        local reset = EML.raid.confirmReset
        header.prompt:SetText(reset and "Reset all counts to +0?" or "Clear all +1 records?")
        ConfigureActionButton(header.confirm, {"CONFIRM", nil, 1, 0.47, 0.40}, 75, 22,
            reset and "Set every player's +1 count to 0" or "Permanently clear all +1 records", function()
                if Blocked() or not S.confirmClearPlus or EML.raid.confirmReset ~= reset then return end
                if reset then
                    for _, player in pairs(displayedPlayers) do player.count = 0 end
                elseif S.testMode then
                    S.testPlusPlayers = {}
                elseif EML.raid.active then
                    EML.raid.active.plusPlayers = {}
                else
                    EZMasterLootDB.plusPlayers = {}
                end
                S.confirmClearPlus = false
                EML.Refresh()
            end)
        ConfigureActionButton(header.cancel, {"CANCEL", nil, 0.8, 0.8, 0.8}, 70, 22, "Keep these records", function()
            S.confirmClearPlus = false
            EML.Refresh()
        end)
        header.prompt:Show()
        header.confirm:Show()
        header.cancel:Show()
        height = 74
    else
        header.prompt:Hide()
        header.confirm:Hide()
        header.cancel:Hide()
    end
    header:SetSize(329, height)
    header:Show()
    S.mainFrame.scroll:SetPoint("TOPLEFT", 12, -(82 + height))
end

S.AddPlusDeleteControls = AddPlusDeleteControls
