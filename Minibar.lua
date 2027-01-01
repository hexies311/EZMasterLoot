-- The Minibar, plus the window effects it shares with the other windows.
local _, EML = ...
local S = EML.private
local IsReadable, ItemAccent = S.IsReadable, S.ItemAccent
local RosterClasses, ColorPlayerName, PlusClass = S.RosterClasses, S.ColorPlayerName, S.PlusClass
local RollPlus, SortRolls = S.RollPlus, S.SortRolls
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
