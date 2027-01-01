-- The Minibar, plus the window effects it shares with the other windows.
local _, EML = ...
local S = EML.private
local IsReadable, ItemAccent = S.IsReadable, S.ItemAccent
local RosterClasses, ColorPlayerName, PlusClass = S.RosterClasses, S.ColorPlayerName, S.PlusClass
local rollCopies = S.rollCopies
local GetActiveRoll, RollPlus, SortRolls = S.GetActiveRoll, S.RollPlus, S.SortRolls
local MIN_WINDOW_SCALE, MAX_WINDOW_SCALE = S.MIN_WINDOW_SCALE, S.MAX_WINDOW_SCALE

EML.activeRollResults = {}
EML.MEDIA = "Interface\\AddOns\\EZMasterLoot\\media\\"
EML.minibarFadeSeconds = 0.25

-- Gives a flat texture rounded corners; clients without sliced textures keep the square look.
-- SetColorTexture would replace the artwork, so it tints the art instead.
function EML.RoundTexture(texture)
    if not texture.SetTextureSliceMargins then return false end
    texture:SetTexture(EML.MEDIA .. "button.tga")
    texture:SetTextureSliceMargins(8, 8, 8, 8)
    texture:SetTextureSliceMode(0)
    texture.SetColorTexture = function(self, red, green, blue, alpha)
        self.tintAlpha = alpha or 1
        self:SetVertexColor(red, green, blue, self.tintAlpha)
    end
    return true
end

function EML.CreateFade(region, fromAlpha, toAlpha, duration)
    local group = region:CreateAnimationGroup()
    local alpha = group:CreateAnimation("Alpha")
    alpha:SetFromAlpha(fromAlpha)
    alpha:SetToAlpha(toAlpha)
    alpha:SetDuration(duration)
    alpha:SetSmoothing("OUT")
    return group
end

-- Recent awards stay in the shared state long enough to survive a retried message.
EML.sharedAwards, EML.sharedAwardCount = {}, 0

function EML.ShowAwardCard(name, simulated, requested, item, icon)
    table.insert(EML.activeRollResults, 1, {
        item = (simulated and "|cff33ff99[TEST]|r " or "") .. EML.DisplayItem(item),
        link = item,
        awarded = true,
        icon = icon,
        text = (requested and "Award requested: " or "Awarded to ")
            .. ColorPlayerName(name, PlusClass(RosterClasses(), name)),
        expires = GetTime() + EZMasterLootDB.minibarSeconds,
    })
    EML.UpdateActiveRollBar()
end

function EML.AddMinibarAwardResult(name, simulated, requested, item, icon)
    for i = #EML.sharedAwards, 1, -1 do
        if GetTime() >= EML.sharedAwards[i].expires then table.remove(EML.sharedAwards, i) end
    end
    EML.sharedAwardCount = EML.sharedAwardCount + 1
    table.insert(EML.sharedAwards, {id = EML.sharedAwardCount, name = name, simulated = simulated,
        requested = requested, item = item, icon = icon, expires = GetTime() + 60})
    EML.ShowAwardCard(name, simulated, requested, item, icon)
end

EML.escapePopups = {}

-- Escape closes every listed window at once, so unlist the main window while a popup is over it.
function EML.UpdateEscapeTargets()
    if not EML.escapeMain then return end
    local blocked, listed = false, nil
    for _, popup in ipairs(EML.escapePopups) do
        if popup:IsShown() then blocked = true end
    end
    for index, name in ipairs(UISpecialFrames) do
        if name == EML.escapeMain then listed = index end
    end
    if blocked and listed then
        table.remove(UISpecialFrames, listed)
    elseif not blocked and not listed then
        table.insert(UISpecialFrames, EML.escapeMain)
    end
end

-- Call after the frame's OnShow/OnHide scripts are set, or SetScript will drop these hooks.
function EML.CloseOnEscape(frame, isPopup)
    if not UISpecialFrames then return end
    if isPopup then
        table.insert(UISpecialFrames, frame:GetName())
        table.insert(EML.escapePopups, frame)
        frame:HookScript("OnShow", EML.UpdateEscapeTargets)
        frame:HookScript("OnHide", function()
            -- Wait a frame so the Escape press that closed the popup cannot also close the main window.
            if C_Timer then
                C_Timer.After(0, EML.UpdateEscapeTargets)
            else
                EML.UpdateEscapeTargets()
            end
        end)
    else
        EML.escapeMain = frame:GetName()
    end
    EML.UpdateEscapeTargets()
end

function EML.AddWindowFades(frame)
    frame.fadeIn = EML.CreateFade(frame, 0, 1, 0.15)
    frame.fadeOut = EML.CreateFade(frame, 1, 0, 0.12)
    frame.fadeOut.ezMasterLootCloseFade = true
    local function cancelClose()
        frame.closing = nil
        frame.fadeOut:Stop()
    end
    frame.fadeOut:SetScript("OnFinished", function()
        cancelClose()
        frame:Hide()
    end)
    frame:HookScript("OnShow", function() frame.fadeIn:Play() end)
    frame:HookScript("OnHide", function()
        cancelClose()
        frame.fadeIn:Stop()
    end)
    -- Showing a window that is still fading out does not fire OnShow.
    hooksecurefunc(frame, "Show", cancelClose)
end

function EML.FadeOut(frame)
    if not frame.fadeOut or not frame:IsShown() then
        frame:Hide()
    elseif not frame.closing then
        if frame.awardConfirmation then frame.awardConfirmation:Hide() end
        frame.closing = true
        frame.fadeIn:Stop()
        frame.fadeOut:Play()
    end
end

function EML.AddPressFeedback(button)
    button.hoverPolish = true
    button.highlight:SetAlpha(0)
    local function release() button.text:SetPoint("CENTER") end
    button:HookScript("OnMouseDown", function(self)
        if self:IsEnabled() then self.text:SetPoint("CENTER", 0, -1) end
    end)
    button:HookScript("OnMouseUp", release)
    button:HookScript("OnHide", function()
        release()
        button:SetScript("OnUpdate", nil)
        button.highlight:SetAlpha(0)
    end)
end

function EML.FadeHighlightOnHover(button)
    if not button.hoverPolish then return end
    local function transition(target)
        local start, started = button.highlight:GetAlpha(), GetTime()
        button:SetScript("OnUpdate", function(self)
            local fraction = math.min(1, math.max(0, (GetTime() - started) / 0.12))
            self.highlight:SetAlpha(start + (target - start) * fraction)
            if fraction == 1 then self:SetScript("OnUpdate", nil) end
        end)
    end
    button:HookScript("OnEnter", function() transition(1) end)
    button:HookScript("OnLeave", function() transition(0) end)
end

-- Amber until five seconds remain, then blending to red by three.
function EML.CountdownColor(remaining)
    local urgency = math.max(0, math.min(1, (5 - remaining) / 2))
    return 0.86 + 0.09 * urgency, 0.65 - 0.37 * urgency, 0.32 - 0.08 * urgency
end

function EML.UpdateCountdownBar(bar, roll, now, width)
    local remaining = roll.finished and 0 or math.max(0, roll.deadline - now)
    bar:SetWidth(math.max(0.01, width * math.min(1, remaining / roll.duration)))
    local red, green, blue = EML.CountdownColor(roll.finished and roll.duration or remaining)
    bar:SetColorTexture(red, green, blue, 1)
    bar:SetAlpha(remaining > 0 and remaining <= 3
        and 0.55 + 0.45 * math.abs(math.cos(remaining * math.pi)) or 1)
end

function EML.CreateMinibarSlide(row)
    local group = row:CreateAnimationGroup()
    local start = group:CreateAnimation("Translation")
    start:SetOffset(0, 10)
    start:SetDuration(0)
    start:SetOrder(1)
    local slide = group:CreateAnimation("Translation")
    slide:SetOffset(0, -10)
    slide:SetDuration(0.20)
    slide:SetSmoothing("OUT")
    slide:SetOrder(2)
    local fade = group:CreateAnimation("Alpha")
    fade:SetFromAlpha(0)
    fade:SetToAlpha(1)
    fade:SetDuration(0.20)
    fade:SetOrder(2)
    return group
end

EML.MIN_WINDOW_HEIGHT = 260

-- Dragging zooms the frame, or with heightOnly stretches it downwards.
function EML.CreateResizeGrip(frame, anchor, tooltip, save, heightOnly, dragHeight)
    local grip = CreateFrame("Button", nil, anchor or frame)
    frame.resizeGrip = grip
    grip:SetSize(18, 18)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip.icon = grip:CreateTexture(nil, "OVERLAY")
    grip.icon:SetAllPoints()
    grip.icon:SetTexture(EML.MEDIA .. "resize.tga")
    grip.icon:SetVertexColor(0.33, 0.36, 0.43)
    grip:SetScript("OnEnter", function(self)
        self.icon:SetVertexColor(1, 0.78, 0.43)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(tooltip)
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function(self)
        self.icon:SetVertexColor(0.33, 0.36, 0.43)
        GameTooltip:Hide()
    end)
    local resizing = false
    local function stopResize()
        if not resizing then return end
        resizing = false
        grip:SetScript("OnUpdate", nil)
        save(frame)
    end
    grip:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        local left, top = frame:GetLeft(), frame:GetTop()
        if not IsReadable(left) or not IsReadable(top)
            or type(left) ~= "number" or type(top) ~= "number" then
            print("|cffff5555EZMasterLoot:|r Cannot resize until the window position is available.")
            return
        end
        GameTooltip:Hide()
        local startX, startY = GetCursorPosition()
        local startScale = frame:GetScale()
        local parentScale = UIParent:GetEffectiveScale()
        resizing = true
        if heightOnly then
            local startHeight = frame:GetHeight()
            local maxHeight = math.max(startHeight, top)
            -- Anchor the top edge so the window only grows downwards.
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
            grip:SetScript("OnUpdate", function()
                if not IsMouseButtonDown("LeftButton") then stopResize(); return end
                local _, y = GetCursorPosition()
                local height = startHeight + (startY - y) / (startScale * parentScale)
                frame:SetHeight(math.max(EML.MIN_WINDOW_HEIGHT, math.min(maxHeight, height)))
            end)
            return
        end
        local maxWidthScale = (UIParent:GetWidth() - left * startScale) / frame:GetWidth()
        local maxHeightScale = top * startScale / frame:GetHeight()
        local maxScale = math.min(MAX_WINDOW_SCALE, math.max(startScale, maxWidthScale),
            math.max(startScale, maxHeightScale))
        grip:SetScript("OnUpdate", function()
            if not IsMouseButtonDown("LeftButton") then stopResize(); return end
            local x, y = GetCursorPosition()
            local dx = (x - startX) / (frame:GetWidth() * parentScale)
            local dy = (startY - y) / ((dragHeight or frame:GetHeight()) * parentScale)
            local change = math.abs(dx) >= math.abs(dy) and dx or dy
            local newScale = math.max(MIN_WINDOW_SCALE, math.min(maxScale, startScale + change))
            if newScale ~= frame:GetScale() then
                frame:SetScale(newScale)
                frame:ClearAllPoints()
                frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT",
                    left * startScale / newScale, top * startScale / newScale)
            end
        end)
    end)
    grip:SetScript("OnMouseUp", stopResize)
    grip:SetScript("OnHide", stopResize)
    frame:HookScript("OnHide", stopResize)
    return grip
end

-- Shared card shell for the active roll and result rows.
function EML.CreateMinibarCard(row)
    row:SetHeight(40)
    row.background = row:CreateTexture(nil, "BACKGROUND")
    row.background:SetAllPoints()
    EML.RoundTexture(row.background)
    row.background:SetColorTexture(0.059, 0.063, 0.078, 0.94)
    row.panel = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    row.panel:SetPoint("TOPLEFT", 3, -3)
    row.panel:SetPoint("BOTTOMRIGHT", -3, 3)
    EML.RoundTexture(row.panel)
    row.stripe = row:CreateTexture(nil, "ARTWORK")
    row.stripe:SetPoint("TOPLEFT", 3, -3)
    row.stripe:SetPoint("BOTTOMLEFT", 3, 3)
    row.stripe:SetWidth(3)
    row.iconBorder = row:CreateTexture(nil, "BORDER")
    row.iconBorder:SetSize(28, 28)
    row.iconBorder:SetPoint("TOPLEFT", 9, -6)
    EML.RoundTexture(row.iconBorder)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(24, 24)
    row.icon:SetPoint("CENTER", row.iconBorder, "CENTER", 0, 0)
    row.item = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.item:SetPoint("TOPLEFT", 42, -6)
    row.item:SetJustifyH("LEFT")
    row.item:SetWordWrap(false)
    row:EnableMouse(true)
    row:SetScript("OnEnter", function(self)
        self.hovered = true
        EML.ShowMinibarTooltip(self)
    end)
    local function leave(self)
        if not self.hovered then return end
        self.hovered = false
        GameTooltip:Hide()
    end
    row:SetScript("OnLeave", leave)
    row:SetScript("OnHide", leave)
end

function EML.ShowMinibarTooltip(row)
    if not row.link then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if row.link:find("|Hitem:", 1, true) and GameTooltip.SetHyperlink then
        GameTooltip:SetHyperlink(row.link)
    else
        GameTooltip:SetText(row.link)
    end
    GameTooltip:Show()
end

function EML.StyleMinibarCard(row, item, awarded)
    -- A card can take on another item while the pointer is still over it.
    if row.link ~= item then
        row.link = item
        if row.hovered then EML.ShowMinibarTooltip(row) end
    end
    local red, green, blue = ItemAccent(item)
    row.stripe:SetColorTexture(red, green, blue, 1)
    row.iconBorder:SetColorTexture(red, green, blue, 1)
    if awarded then
        row.panel:SetColorTexture(0.18, 0.165, 0.133, 0.96)
    else
        row.panel:SetColorTexture(0.118, 0.122, 0.145, 0.96)
    end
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
    if not frame then
        frame = CreateFrame("Frame", "EZMasterLootActiveRollBar", UIParent)
        EML.activeRollBar = frame
        frame:SetSize(250, 24)
        frame:SetFrameStrata("MEDIUM")
        frame:SetMovable(true)
        frame:SetClampedToScreen(true)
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
        local function addShortcut(name, offset, texture, tooltip, action)
            local button = CreateFrame("Button", nil, header)
            frame[name] = button
            button:SetSize(20, 20)
            button:SetPoint("RIGHT", header, "RIGHT", offset, 0)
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
        addShortcut("rulesButton", -88, "Interface\\AddOns\\EZMasterLoot\\media\\megaphone.tga",
            "Announce loot rules in raid chat", function() EML.AnnounceInfo("lootRules", "loot rules") end)
        addShortcut("discordButton", -66, "Interface\\AddOns\\EZMasterLoot\\media\\discord.tga",
            "Announce Discord link in raid chat",
            function() EML.AnnounceInfo("discordLink", "the Discord link") end)
        addShortcut("settingsButton", -44, "Interface\\AddOns\\EZMasterLoot\\media\\settings.tga",
            "Settings", function() EML.ToggleSettings() end)
        addShortcut("openButton", -22, "Interface\\AddOns\\EZMasterLoot\\media\\expand.tga",
            "Expand EZMasterLoot", function() EML.ExpandMinibar() end)
        frame.liveDot = EML.AddLiveDot(header, "LEFT", 4, 0)
        local function savePosition()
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
        local dragging = false
        local function stopMoving()
            if not dragging then return end
            dragging = false
            frame:StopMovingOrSizing()
            savePosition()
        end
        header:SetScript("OnDragStart", function()
            dragging = true
            frame:StartMoving()
        end)
        header:SetScript("OnDragStop", stopMoving)
        frame:SetScript("OnHide", stopMoving)
        EML.CreateResizeGrip(frame, header, "Drag to resize the Minibar", function()
            EZMasterLootDB.activeRollBarScale = frame:GetScale()
            savePosition()
        end, false, frame:GetWidth())

        local row = CreateFrame("Frame", nil, frame)
        frame.row = row
        row.slideIn = EML.CreateMinibarSlide(row)
        row.fadeOut = EML.CreateFade(row, 1, 0, EML.minibarFadeSeconds)
        row.fadeOut:SetToFinalAlpha(true)
        row:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -3)
        row:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -3)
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
        frame.resultRows = {}
        EML.AddWindowFades(frame)
        frame:Hide()
    end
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
        if frame.row.fadeUntil then
            frame.row.fadeOut:Stop()
            frame.row.fadeUntil = nil
            frame.row:SetAlpha(1)
        end
        local leader, ties = rollCopies.Leader(roll)
        frame.row.icon:SetTexture(roll.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        EML.UpdateCountdownBar(frame.row.progress, roll, GetTime(), 200)
        frame.row.item:SetText((roll.demo and "|cff33ff99[DEMO]|r " or roll.testMode and "|cff33ff99[TEST]|r " or "")
            .. EML.DisplayItem(roll.item))
        EML.StyleMinibarCard(frame.row, roll.item)
        frame.row.timer:SetText(tostring(math.max(0, math.ceil(roll.deadline - GetTime()))))
        frame.row.timer:SetTextColor(EML.CountdownColor(roll.finished and roll.duration
            or math.ceil(roll.deadline - GetTime())))
        local kind
        if roll.trackingInterrupted then
            frame.row.leader:SetText("|cffff7777Tracking interrupted - verify rolls|r")
        elseif ties > 1 then
            frame.row.leader:SetText("Tied lead (" .. ties .. ")  -  " .. leader.value)
        elseif leader then
            kind = leader.kind
            frame.row.leader:SetText(ColorPlayerName(leader.name, PlusClass(RosterClasses(), leader.name))
                .. "  |cffffffff" .. leader.value .. "|r")
        elseif roll.awarded then
            frame.row.leader:SetText("All rollers awarded")
        else
            frame.row.leader:SetText("Waiting for rolls")
        end
        frame.row.leader:ClearAllPoints()
        frame.row.leader:SetPoint("BOTTOMLEFT", kind and 69 or 42, 8)
        frame.row.leader:SetWidth(kind and 143 or 170)
        if kind then
            frame.row.spec:SetText(kind)
            if kind == "MS" then
                frame.row.spec:SetTextColor(0.50, 0.85, 0.60)
            else
                frame.row.spec:SetTextColor(0.53, 0.73, 0.93)
            end
            frame.row.spec:Show()
            frame.row.specBox:Show()
        else
            frame.row.spec:Hide()
            frame.row.specBox:Hide()
        end
        frame.row:Show()
        if frame.row.rollSession ~= roll then
            frame.row.rollSession = roll
            frame.row.slideIn:Stop()
            frame.row:SetAlpha(1)
            frame.row.slideIn:Play()
        end
        count = 1
    else
        local row = frame.row
        if row.rollSession and not row.rollSession.finished and wasShown and not row.fadeUntil then
            row.slideIn:Stop()
            row.fadeUntil = GetTime() + EML.minibarFadeSeconds
            row.fadeOut:Play()
        end
        row.rollSession = nil
        if row.fadeUntil and wasShown and GetTime() < row.fadeUntil then
            count = 1
        else
            row.fadeUntil = nil
            row.slideIn:Stop()
            row:Hide()
            row.fadeOut:Stop()
        end
    end
    local presentResults = {}
    for _, result in ipairs(EML.activeRollResults) do presentResults[result] = true end
    for i, result in ipairs(EML.activeRollResults) do
        local rowIndex
        for j = i, #frame.resultRows do
            if frame.resultRows[j].result == result then rowIndex = j; break end
        end
        if not rowIndex then
            for j = i, #frame.resultRows do
                if not presentResults[frame.resultRows[j].result] then rowIndex = j; break end
            end
        end
        local row
        if rowIndex then
            row = table.remove(frame.resultRows, rowIndex)
            table.insert(frame.resultRows, i, row)
        end
        if not row then
            row = CreateFrame("Frame", nil, frame)
            table.insert(frame.resultRows, i, row)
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
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", frame.header, "BOTTOMLEFT", 0, -3 - count * 43)
        row:SetPoint("TOPRIGHT", frame.header, "BOTTOMRIGHT", 0, -3 - count * 43)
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
    frame:SetHeight(24 + count * 43)
end

function EML.ClearFadingMinibarItem()
    local frame = EML.activeRollBar
    if frame and frame.row.fadeUntil then
        frame.row.fadeUntil = nil
        frame.row:Hide()
        frame.row.fadeOut:Stop()
        EML.UpdateActiveRollBar()
    end
end

S.SnapshotRoll = function(session)
    if not session then return nil end
    SortRolls(session)
    local snapshot = {
        kind = session.kind, finished = session.finished == true, plusEnabled = session.plusEnabled,
        trackingInterrupted = session.trackingInterrupted == true, entries = {}
    }
    local classes = RosterClasses()
    for _, entry in ipairs(session.rolls) do
        snapshot.entries[#snapshot.entries + 1] = {
            name = entry.name, value = entry.value, kind = entry.kind,
            plus = session.plusEnabled and entry.kind == "MS" and RollPlus(session, entry) or nil,
            class = PlusClass(classes, entry.name, session.raidContext)
        }
    end
    return snapshot
end
