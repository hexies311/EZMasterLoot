-- Builds the Minibar and keeps its roll and award cards up to date.
local _, EML = ...
local S = EML.private
local IsReadable, rollCopies, GetActiveRoll = S.IsReadable, S.rollCopies, S.GetActiveRoll
local RosterClasses, ColorPlayerName, PlusClass = S.RosterClasses, S.ColorPlayerName, S.PlusClass
local MIN_WINDOW_SCALE, MAX_WINDOW_SCALE = S.MIN_WINDOW_SCALE, S.MAX_WINDOW_SCALE

-- Applies the saved scale and position, replacing anything invalid with the default.
local function RestorePlacement(frame)
    local scale = EZMasterLootDB.activeRollBarScale
    if type(scale) ~= "number" or scale ~= scale then
        print("|cffff5555EZMasterLoot:|r Invalid saved Minibar scale; using the default.")
        scale = 1
    end
    scale = math.max(MIN_WINDOW_SCALE, math.min(MAX_WINDOW_SCALE, scale))
    EZMasterLootDB.activeRollBarScale = scale
    frame:SetScale(scale)
    local position = EZMasterLootDB.activeRollBarPosition
    if position ~= nil and (type(position) ~= "table" or type(position.x) ~= "number"
        or type(position.y) ~= "number" or position.x ~= position.x or position.y ~= position.y
        or math.abs(position.x) > 1000000 or math.abs(position.y) > 1000000) then
        print("|cffff5555EZMasterLoot:|r Invalid saved active-roll bar position; using the default.")
        EZMasterLootDB.activeRollBarPosition, position = nil, nil
    end
    if position then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", position.x, position.y)
    else
        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 50, -220)
    end
end

local function SavePosition(frame)
    local left, top = frame:GetLeft(), frame:GetTop()
    if not IsReadable(left) or not IsReadable(top)
        or type(left) ~= "number" or type(top) ~= "number" then
        print("|cffff5555EZMasterLoot:|r Could not save the active-roll bar position.")
        return
    end
    EZMasterLootDB.activeRollBarPosition = {x = left, y = top}
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end

local function AddShortcut(frame, name, offset, texture, tooltip, action)
    local button = CreateFrame("Button", nil, frame.header)
    frame[name] = button
    button:SetSize(20, 20)
    button:SetPoint("RIGHT", frame.header, "RIGHT", offset, 0)
    button.key = button:CreateTexture(nil, "BACKGROUND")
    button.key:SetAllPoints()
    EML.RoundTexture(button.key)
    button.key:SetColorTexture(0.165, 0.18, 0.215, 1)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(14, 14)
    button.icon:SetPoint("CENTER")
    button.icon:SetTexture(texture)
    button.icon:SetVertexColor(0.82, 0.84, 0.88)
    button:SetScript("OnEnter", function(self)
        self.icon:SetVertexColor(1, 0.78, 0.43)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(tooltip)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function(self)
        self.icon:SetVertexColor(0.82, 0.84, 0.88)
        GameTooltip:Hide()
    end)
    button:SetScript("OnClick", function()
        if not EZMasterLootDB.showActiveRollBar or not frame:IsShown() then
            print("|cffff5555EZMasterLoot:|r The active-roll bar is not visible.")
            return
        end
        GameTooltip:Hide()
        action()
    end)
end

-- The draggable title strip with its shortcuts.
local function CreateHeader(frame)
    local header = CreateFrame("Frame", nil, frame)
    frame.header = header
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(24)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    local background = header:CreateTexture(nil, "BACKGROUND")
    header.background = background
    background:SetAllPoints()
    EML.RoundTexture(background)
    background:SetColorTexture(0.059, 0.063, 0.078, 0.94)
    local title = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.title = title
    title:SetPoint("LEFT", 24, 0)
    title:SetWidth(115)
    title:SetJustifyH("LEFT")
    title:SetText("|cffffc66dEZ|rMasterLoot")
    AddShortcut(frame, "rulesButton", -88, EML.MEDIA .. "megaphone.tga",
        "Announce loot rules in raid chat", function() EML.AnnounceInfo("lootRules", "loot rules") end)
    AddShortcut(frame, "discordButton", -66, EML.MEDIA .. "discord.tga",
        "Announce Discord link in raid chat",
        function() EML.AnnounceInfo("discordLink", "the Discord link") end)
    AddShortcut(frame, "settingsButton", -44, EML.MEDIA .. "settings.tga",
        "Settings", function() EML.ToggleSettings() end)
    AddShortcut(frame, "openButton", -22, EML.MEDIA .. "expand.tga",
        "Expand EZMasterLoot", function() EML.ExpandMinibar() end)
    frame.liveDot = EML.AddLiveDot(header, "LEFT", 4, 0)
    local dragging = false
    local function stopMoving()
        if not dragging then return end
        dragging = false
        frame:StopMovingOrSizing()
        SavePosition(frame)
    end
    header:SetScript("OnDragStart", function()
        dragging = true
        frame:StartMoving()
    end)
    header:SetScript("OnDragStop", stopMoving)
    frame:SetScript("OnHide", stopMoving)
    EML.CreateResizeGrip(frame, header, "Drag to resize the Minibar", function()
        EZMasterLootDB.activeRollBarScale = frame:GetScale()
        SavePosition(frame)
    end, false, frame:GetWidth())
end

-- The card for the roll in progress.
local function CreateRollCard(frame)
    local row = CreateFrame("Frame", nil, frame)
    frame.row = row
    row.slideIn = EML.CreateMinibarSlide(row)
    row.fadeOut = EML.CreateFade(row, 1, 0, EML.minibarFadeSeconds)
    row.fadeOut:SetToFinalAlpha(true)
    row:SetPoint("TOPLEFT", frame.header, "BOTTOMLEFT", 0, -3)
    row:SetPoint("TOPRIGHT", frame.header, "BOTTOMRIGHT", 0, -3)
    EML.CreateMinibarCard(row)
    row.item:SetWidth(166)
    row.timer = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    row.timer:SetPoint("TOPRIGHT", -9, -9)
    row.specBox = row:CreateTexture(nil, "BORDER")
    row.specBox:SetSize(22, 13)
    row.specBox:SetPoint("BOTTOMLEFT", 42, 7)
    EML.RoundTexture(row.specBox)
    row.specBox:SetColorTexture(0.055, 0.06, 0.075, 1)
    row.spec = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.spec:SetPoint("CENTER", row.specBox, "CENTER", 0, 0)
    row.leader = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.leader:SetJustifyH("LEFT")
    row.leader:SetWordWrap(false)
    row.leader:SetTextColor(0.55, 0.58, 0.64)
    row.progressTrack = row:CreateTexture(nil, "BORDER")
    row.progressTrack:SetPoint("BOTTOMLEFT", 42, 4)
    row.progressTrack:SetSize(200, 2)
    row.progressTrack:SetColorTexture(0.2, 0.22, 0.27, 1)
    row.progress = row:CreateTexture(nil, "ARTWORK")
    row.progress:SetPoint("BOTTOMLEFT", 42, 4)
    row.progress:SetSize(200, 2)
end

local function CreateActiveRollBar()
    local frame = CreateFrame("Frame", "EZMasterLootActiveRollBar", UIParent)
    EML.activeRollBar = frame
    frame:SetSize(250, 24)
    frame:SetFrameStrata("MEDIUM")
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    RestorePlacement(frame)
    CreateHeader(frame)
    CreateRollCard(frame)
    frame.resultRows = {}
    EML.AddWindowFades(frame)
    frame:Hide()
    return frame
end

local function ShowRoll(row, roll)
    if row.fadeUntil then
        row.fadeOut:Stop()
        row.fadeUntil = nil
        row:SetAlpha(1)
    end
    local leader, ties = rollCopies.Leader(roll)
    row.icon:SetTexture(roll.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    EML.UpdateCountdownBar(row.progress, roll, GetTime(), 200)
    row.item:SetText((roll.demo and "|cff33ff99[DEMO]|r " or roll.testMode and "|cff33ff99[TEST]|r " or "")
        .. EML.DisplayItem(roll.item))
    EML.StyleMinibarCard(row, roll.item)
    row.timer:SetText(tostring(math.max(0, math.ceil(roll.deadline - GetTime()))))
    row.timer:SetTextColor(EML.CountdownColor(roll.finished and roll.duration
        or math.ceil(roll.deadline - GetTime())))
    local kind
    if roll.trackingInterrupted then
        row.leader:SetText("|cffff7777Tracking interrupted - verify rolls|r")
    elseif ties > 1 then
        row.leader:SetText("Tied lead (" .. ties .. ")  -  " .. leader.value)
    elseif leader then
        kind = leader.kind
        row.leader:SetText(ColorPlayerName(leader.name, PlusClass(RosterClasses(), leader.name))
            .. "  |cffffffff" .. leader.value .. "|r")
    elseif roll.awarded then
        row.leader:SetText("All rollers awarded")
    else
        row.leader:SetText("Waiting for rolls")
    end
    row.leader:ClearAllPoints()
    row.leader:SetPoint("BOTTOMLEFT", kind and 69 or 42, 8)
    row.leader:SetWidth(kind and 143 or 170)
    if kind then
        row.spec:SetText(kind)
        if kind == "MS" then
            row.spec:SetTextColor(0.50, 0.85, 0.60)
        else
            row.spec:SetTextColor(0.53, 0.73, 0.93)
        end
        row.spec:Show()
        row.specBox:Show()
    else
        row.spec:Hide()
        row.specBox:Hide()
    end
    row:Show()
    if row.rollSession ~= roll then
        row.rollSession = roll
        row.slideIn:Stop()
        row:SetAlpha(1)
        row.slideIn:Play()
    end
end

-- With no roll, fades out a cancelled one. Returns whether the card still takes up space.
local function ClearRoll(row, wasShown)
    if row.rollSession and not row.rollSession.finished and wasShown and not row.fadeUntil then
        row.slideIn:Stop()
        row.fadeUntil = GetTime() + EML.minibarFadeSeconds
        row.fadeOut:Play()
    end
    row.rollSession = nil
    if row.fadeUntil and wasShown and GetTime() < row.fadeUntil then
        return true
    end
    row.fadeUntil = nil
    row.slideIn:Stop()
    row:Hide()
    row.fadeOut:Stop()
    return false
end

local function CreateResultRow(frame)
    local row = CreateFrame("Frame", nil, frame)
    row.slideIn = EML.CreateMinibarSlide(row)
    row.fadeOut = EML.CreateFade(row, 1, 0, EML.minibarFadeSeconds)
    row.fadeOut:SetToFinalAlpha(true)
    EML.CreateMinibarCard(row)
    row.item:SetWidth(178)
    row.winner = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.winner:SetPoint("BOTTOMLEFT", 42, 7)
    row.winner:SetWidth(178)
    row.winner:SetJustifyH("LEFT")
    row.winner:SetWordWrap(false)
    row.winner:SetTextColor(0.55, 0.58, 0.64)
    row.check = row:CreateTexture(nil, "ARTWORK")
    row.check:SetSize(16, 16)
    row.check:SetPoint("RIGHT", -11, 0)
    row.check:SetTexture(EML.MEDIA .. "check.tga")
    row.check:SetVertexColor(0.50, 0.85, 0.60)
    return row
end

-- The row for the award at this position: its own if it has one, else a spare or a new one.
local function ClaimResultRow(frame, index, result, presentResults)
    local rowIndex
    for j = index, #frame.resultRows do
        if frame.resultRows[j].result == result then rowIndex = j; break end
    end
    if not rowIndex then
        for j = index, #frame.resultRows do
            if not presentResults[frame.resultRows[j].result] then rowIndex = j; break end
        end
    end
    local row = rowIndex and table.remove(frame.resultRows, rowIndex) or CreateResultRow(frame)
    table.insert(frame.resultRows, index, row)
    return row
end

local function FillResultRow(row, result)
    row.icon:SetTexture(result.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    row.item:SetText(result.item)
    row.winner:SetText(result.text)
    EML.StyleMinibarCard(row, result.link, result.awarded)
    if result.awarded then row.check:Show() else row.check:Hide() end
    if row.result ~= result then
        row.slideIn:Stop()
        row.fadeOut:Stop()
        row:SetAlpha(1)
        row.result = result
        row.fadingResult = nil
        row:Show()
        if not result.shownInMinibar then
            result.shownInMinibar = true
            row.slideIn:Play()
        end
    else
        row:Show()
    end
    if result.fadeUntil and row.fadingResult ~= result then
        row.slideIn:Stop()
        row.fadingResult = result
        row.fadeOut:Play()
    end
end

-- Lists recent awards below the first "count" cards and returns the new card count.
local function ShowResults(frame, count)
    local presentResults = {}
    for _, result in ipairs(EML.activeRollResults) do presentResults[result] = true end
    for i, result in ipairs(EML.activeRollResults) do
        local row = ClaimResultRow(frame, i, result, presentResults)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", frame.header, "BOTTOMLEFT", 0, -3 - count * 43)
        row:SetPoint("TOPRIGHT", frame.header, "BOTTOMRIGHT", 0, -3 - count * 43)
        FillResultRow(row, result)
        count = count + 1
    end
    for i = #EML.activeRollResults + 1, #frame.resultRows do
        local row = frame.resultRows[i]
        row.slideIn:Stop()
        row.result = nil
        row.fadingResult = nil
        row:Hide()
        row.fadeOut:Stop()
    end
    return count
end

function EML.UpdateActiveRollBar()
    local frame = EML.activeRollBar
    local enabled = EZMasterLootDB.showActiveRollBar
    if S.mainFrame then
        S.mainFrame.closeButton.icon:SetTexture(EML.MEDIA .. (enabled and "collapse.tga" or "close.tga"))
    end
    -- The full window is the expanded Minibar, so the bar rests while it is open.
    if not enabled or (S.mainFrame and S.mainFrame:IsShown()) then
        if frame then frame:Hide() end
        return
    end
    frame = frame or CreateActiveRollBar()
    local wasShown = frame:IsShown()
    frame:Show()
    local viewing = EML.Sync and EML.Sync.Active()
    -- Announcing the rules or Discord link is the loot master's job.
    for _, button in ipairs({frame.rulesButton, frame.discordButton}) do
        if viewing then button:Hide() else button:Show() end
    end
    local roll
    if EML.demo then
        roll = EML.demo.roll
    elseif viewing then
        roll = EML.MirrorActiveRoll()
    end
    roll = roll or GetActiveRoll()
    local count = 0
    if roll then
        ShowRoll(frame.row, roll)
        count = 1
    elseif ClearRoll(frame.row, wasShown) then
        count = 1
    end
    count = ShowResults(frame, count)
    frame:SetHeight(24 + count * 43)
end
