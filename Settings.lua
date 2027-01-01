-- The Settings window, its toggles and the sharing status dot.
local _, EML = ...
local S = EML.private
local CleanName, IsReadable, SetClassTextColor = S.CleanName, S.IsReadable, S.SetClassTextColor
local RosterClasses, PlusClass = S.RosterClasses, S.PlusClass
local ValidRollSeconds, ValidRecentLootLimit = S.ValidRollSeconds, S.ValidRecentLootLimit
local MIN_WINDOW_SCALE, MAX_WINDOW_SCALE = S.MIN_WINDOW_SCALE, S.MAX_WINDOW_SCALE
local CreateShell, CreateCloseButton, StyleScrollBar = S.CreateShell, S.CreateCloseButton, S.StyleScrollBar
local SaveWindowPosition = S.SaveWindowPosition
local CreateActionButton, ConfigureActionButton = S.CreateActionButton, S.ConfigureActionButton

function EML.CreateCard(frame, x, y, width, height, r, g, b)
    local card = frame:CreateTexture(nil, "ARTWORK", nil, -1)
    card:SetPoint("TOPLEFT", x, y)
    card:SetSize(width, height)
    EML.RoundTexture(card)
    card:SetColorTexture(r or 0.11, g or 0.115, b or 0.14, 1)
    return card
end

EML.liveDots = {}

function EML.UpdateLiveDots()
    local status = EML.Sync and EML.Sync.Status()
    for _, dot in ipairs(EML.liveDots) do
        if not status then
            dot:Hide()
        else
            local r, g, b = 1, 0.36, 0.36
            if status == "on" then
                r, g, b = 0.35, 0.86, 0.55
            elseif status == "waiting" then
                r, g, b = 1, 0.82, 0.2
            end
            dot.core:SetVertexColor(r, g, b, 1)
            for i, ring in ipairs(dot.halo.rings) do ring:SetVertexColor(r, g, b, i == 1 and 0.18 or 0.32) end
            if not dot.pulse:IsPlaying() then dot.pulse:Play() end
            dot:Show()
        end
    end
end

-- The circle in a header that shows the state of sharing, and turns it off or on.
function EML.AddLiveDot(parent, point, x, y)
    local dot = CreateFrame("Button", nil, parent)
    dot:SetSize(18, 18)
    dot:SetPoint(point, parent, point, x, y)
    local function circle(owner, size, layer)
        local texture = owner:CreateTexture(nil, layer)
        texture:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
        texture:SetSize(size, size)
        texture:SetPoint("CENTER", dot, "CENTER", 0, 0)
        return texture
    end
    dot.halo = CreateFrame("Frame", nil, dot)
    dot.halo:SetAllPoints()
    dot.halo.rings = {circle(dot.halo, 17, "BACKGROUND"), circle(dot.halo, 12, "BORDER")}
    dot.core = circle(dot, 8, "OVERLAY")
    dot.pulse = dot.halo:CreateAnimationGroup()
    dot.pulse:SetLooping("BOUNCE")
    local fade = dot.pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.25)
    fade:SetDuration(0.9)
    dot:SetScript("OnEnter", function(self)
        local text = "Sharing is off. Click to turn it on."
        if EZMasterLootDB.sharing then
            local connection = "Sharing is on, but no one is connected"
            if EML.Sync.Status() == "on" then
                connection = EML.Sync.Active()
                    and "Viewing " .. CleanName(EML.Sync.Leader()) .. "'s loot"
                    or "Sharing your loot with the group"
            end
            text = connection .. ". Click to turn sharing off."
        end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(text)
        GameTooltip:Show()
    end)
    dot:SetScript("OnLeave", function() GameTooltip:Hide() end)
    dot:SetScript("OnClick", function()
        GameTooltip:Hide()
        EZMasterLootDB.sharing = not EZMasterLootDB.sharing
        if S.mainFrame then EML.Refresh() end
        if S.settingsFrame and S.settingsFrame:IsShown() then S.settingsFrame.updateSharingButton() end
        EML.UpdateLiveDots()
    end)
    EML.liveDots[#EML.liveDots + 1] = dot
    EML.UpdateLiveDots()
    return dot
end

function EML.CreateToggle(parent)
    local toggle = CreateFrame("Button", nil, parent)
    toggle:SetSize(40, 22)
    toggle.track = {}
    for i, x in ipairs({0, 20, 10}) do
        local part = toggle:CreateTexture(nil, "BACKGROUND")
        part:SetPoint("TOPLEFT", x, -1)
        part:SetSize(20, 20)
        if i < 3 then part:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask") end
        toggle.track[i] = part
    end
    toggle.knob = toggle:CreateTexture(nil, "ARTWORK")
    toggle.knob:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
    toggle.knob:SetSize(16, 16)
    toggle.text = toggle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    toggle.text:Hide()
    return toggle
end

function EML.SetToggle(toggle, on, tooltip, onClick)
    toggle.text:SetText(on and "ON" or "OFF")
    for i, part in ipairs(toggle.track) do
        local r, g, b = 0.23, 0.25, 0.30
        if on then r, g, b = 0.79, 0.59, 0.25 end
        -- The caps are circle art and the middle is a flat fill.
        if i < 3 then part:SetVertexColor(r, g, b, 1) else part:SetColorTexture(r, g, b, 1) end
    end
    toggle.knob:ClearAllPoints()
    toggle.knob:SetPoint("TOPLEFT", on and 22 or 2, -3)
    if on then
        toggle.knob:SetVertexColor(1, 0.96, 0.88, 1)
    else
        toggle.knob:SetVertexColor(0.62, 0.65, 0.71, 1)
    end
    toggle:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(tooltip)
        GameTooltip:Show()
    end)
    toggle:SetScript("OnLeave", function() GameTooltip:Hide() end)
    toggle:SetScript("OnClick", function()
        GameTooltip:Hide()
        onClick()
    end)
end

function EML.SetWindowScale(scale)
    EZMasterLootDB.windowScale = scale
    if S.settingsFrame then S.settingsFrame:SetScale(scale) end
    if not S.mainFrame then return end
    local left, top, oldScale = S.mainFrame:GetLeft(), S.mainFrame:GetTop(), S.mainFrame:GetScale()
    S.mainFrame:SetScale(scale)
    if IsReadable(left) and IsReadable(top) and type(left) == "number" and type(top) == "number" then
        S.mainFrame:ClearAllPoints()
        S.mainFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * oldScale / scale, top * oldScale / scale)
        SaveWindowPosition(S.mainFrame)
    end
end

local function CreateSettings()
    if S.settingsFrame then return end
    S.settingsFrame = CreateFrame("Frame", "EZMasterLootSettings", UIParent)
    S.settingsFrame:SetSize(416, 540)
    S.settingsFrame:SetPoint("CENTER")
    S.settingsFrame:SetFrameStrata("DIALOG")
    S.settingsFrame:EnableMouse(true)
    CreateShell(S.settingsFrame)
    S.settingsFrame.closeButton = CreateCloseButton(S.settingsFrame)
    -- Centred on the title, with the same margin from the edge.
    S.settingsFrame.closeButton:ClearAllPoints()
    S.settingsFrame.closeButton:SetPoint("TOPRIGHT", -16, -12)

    S.settingsFrame.title = S.settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    S.settingsFrame.title:SetPoint("TOPLEFT", 16, -15)
    S.settingsFrame.title:SetText("|cffffc66dEZ|rMasterLoot  Settings")

    -- The options scroll between the fixed title and footer.
    local scroll = CreateFrame("ScrollFrame", "EZMasterLootSettingsScrollFrame", S.settingsFrame,
        "UIPanelScrollFrameTemplate")
    S.settingsFrame.scroll = scroll
    scroll:SetPoint("TOPLEFT", 0, -48)
    scroll:SetSize(400, 458)
    StyleScrollBar(scroll)
    local content = CreateFrame("Frame", nil, scroll)
    S.settingsFrame.content = content
    content:SetSize(400, 600)
    scroll:SetScrollChild(content)
    local function closeLooterMenu()
        if S.settingsFrame.looterMenu then S.settingsFrame.looterMenu:Hide() end
    end
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        closeLooterMenu()
        self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(),
            self:GetVerticalScroll() - delta * 38)))
    end)
    scroll:HookScript("OnVerticalScroll", closeLooterMenu)

    local function settingsSection(label, y, cardHeight)
        local title = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        title:SetPoint("TOPLEFT", 18, y)
        title:SetTextColor(1, 0.78, 0.43)
        title:SetText(label)
        EML.CreateCard(content, 10, y - 16, 380, cardHeight)
    end
    settingsSection("LOOTING", -6, 190)
    settingsSection("ROLLS", -224, 66)
    settingsSection("GROUP", -320, 102)
    settingsSection("DISPLAY", -452, 126)

    local function settingsLabel(label, y, detail)
        local title = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        title:SetPoint("TOPLEFT", 18, detail and y or y - 6)
        title:SetText(label)
        if detail then
            local sub = content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            sub:SetPoint("TOPLEFT", 18, y - 13)
            sub:SetText(detail)
        end
        return title
    end

    local inputs = {}
    local function styleInput(input)
        input:SetFontObject("GameFontHighlight")
        input:SetTextInsets(8, 8, 0, 0)
        input:SetAutoFocus(false)
        input:EnableMouse(true)
        input.border = input:CreateTexture(nil, "BACKGROUND")
        input.border:SetAllPoints()
        EML.RoundTexture(input.border)
        input.border:SetColorTexture(0.055, 0.06, 0.075, 1)
        local background = input:CreateTexture(nil, "BACKGROUND", nil, 1)
        background:SetPoint("TOPLEFT", 1, -1)
        background:SetPoint("BOTTOMRIGHT", -1, 1)
        EML.RoundTexture(background)
        background:SetColorTexture(0.055, 0.06, 0.075, 1)
        input:SetScript("OnEditFocusGained", function(self)
            self.border:SetColorTexture(0.72, 0.52, 0.25, 1)
        end)
        inputs[#inputs + 1] = input
    end

    -- Every field saves itself: on focus loss or Enter, while Escape discards the edit.
    local function autoSave(input, commit, restore)
        input:SetScript("OnEditFocusLost", function(self)
            self.border:SetColorTexture(0.055, 0.06, 0.075, 1)
            commit()
        end)
        input:SetScript("OnEnterPressed", function(self)
            commit()
            self:ClearFocus()
        end)
        input:SetScript("OnEscapePressed", function(self)
            restore()
            self:ClearFocus()
        end)
    end

    local function settingsField(label, x, y, width)
        if label then settingsLabel(label, y) end
        local input = CreateFrame("EditBox", nil, content)
        input:SetSize(width, 24)
        input:SetPoint("TOPLEFT", x, y)
        styleInput(input)
        return input
    end

    local function characterField(label, key, y)
        local input = settingsField(label, 188, y, 194)
        input.placeholder = input:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        input.placeholder:SetPoint("LEFT", 8, 0)
        input.placeholder:SetText("Choose a Name")
        autoSave(input, function()
            EZMasterLootDB[key] = input:GetText()
            if S.mainFrame then EML.Refresh() end
        end, function() input:SetText(EZMasterLootDB[key] or "") end)
        return input
    end
    local bank = characterField("Bank Character", "bankCharacter", -28)
    local de = characterField("Disenchanter", "disenchanterCharacter", -58)
    local function updateCharacterColors()
        local classes = RosterClasses()
        for _, input in ipairs({bank, de}) do
            SetClassTextColor(input, PlusClass(classes, input:GetText()), 1, 1, 1)
            if input:GetText() == "" then input.placeholder:Show() else input.placeholder:Hide() end
        end
    end
    bank:SetScript("OnTextChanged", updateCharacterColors)
    de:SetScript("OnTextChanged", updateCharacterColors)
    S.settingsFrame.updateCharacterColors = updateCharacterColors

    settingsLabel("Roll Timer", -246)
    -- The minus, value and plus read as one segmented control.
    local function stepper(y, key, unitText, isValid, invalid, maximum, lessTip, moreTip, changed, options)
        options = options or {}
        local minimum, increment = options.minimum or 1, options.increment or 1
        local read = options.read or function() return EZMasterLootDB[key] end
        local write = options.write or function(value) EZMasterLootDB[key] = value end
        EML.CreateCard(content, 272, y, 110, 24, 0.055, 0.06, 0.075)
        local field = settingsField(nil, 302, y, 50)
        field:SetJustifyH("CENTER")
        field.border:SetAlpha(0)
        field:HookScript("OnEditFocusGained", function(self) self.border:SetAlpha(1) end)
        if unitText then
            local unit = field:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            unit:SetPoint("LEFT", field, "CENTER", options.unitOffset or 10, 0)
            unit:SetText(unitText)
        end
        local function show()
            field:SetText(tostring(read()))
        end
        local function save(value)
            if not isValid(value) then
                print("|cffff5555EZMasterLoot:|r " .. invalid)
                show()
                return
            end
            local differs = value ~= read()
            if differs then write(value) end
            show()
            if differs and changed then changed() end
        end
        local function typed()
            local text = field:GetText()
            return text:match("^%s*%d+%s*$") and tonumber(text)
        end
        autoSave(field, function() save(typed()) end, show)
        field:HookScript("OnEditFocusLost", function(self) self.border:SetAlpha(0) end)

        local function stepButton(icon, x, step, tooltip)
            local button = CreateActionButton(content)
            ConfigureActionButton(button, {"", nil, 1, 1, 1}, 28, 24, tooltip, function()
                local value = (typed() or read()) + step * increment
                save(math.max(minimum, math.min(maximum, value)))
                field:ClearFocus()
            end)
            button.background:SetColorTexture(0, 0, 0, 0)
            button.icon = button:CreateTexture(nil, "OVERLAY")
            button.icon:SetPoint("CENTER")
            button.icon:SetSize(12, 12)
            button.icon:SetTexture(EML.MEDIA .. icon .. ".tga")
            button.icon:SetVertexColor(0.72, 0.75, 0.80)
            button:SetPoint("TOPLEFT", x, y)
            return button
        end
        show()
        return field, stepButton("minus", 272, -1, lessTip), stepButton("plus", 354, 1, moreTip)
    end
    local duration
    duration, S.settingsFrame.durationMinus, S.settingsFrame.durationPlus = stepper(-246, "rollSeconds", "s",
        ValidRollSeconds, "Roll timer must be a whole number between 1 and 2147483647 seconds.", 2147483647,
        "One second less", "One second more")

    settingsLabel("Master Looter", -342)
    local masterButton = CreateActionButton(content)
    S.settingsFrame.masterLooterButton = masterButton
    masterButton:SetPoint("TOPLEFT", 188, -342)
    masterButton.text:ClearAllPoints()
    masterButton.text:SetPoint("LEFT", 10, 0)
    masterButton.text:SetJustifyH("LEFT")
    masterButton.text:SetWidth(160)
    masterButton.text:SetWordWrap(false)
    masterButton.chevron = masterButton:CreateTexture(nil, "OVERLAY")
    masterButton.chevron:SetPoint("RIGHT", -9, 0)
    masterButton.chevron:SetSize(9, 9)
    masterButton.chevron:SetTexture(EML.MEDIA .. "chevron.tga")
    masterButton.chevron:SetRotation(-math.pi / 2)
    masterButton.chevron:SetVertexColor(0.55, 0.58, 0.65)

    local thresholdLabel = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    thresholdLabel:SetPoint("TOPLEFT", 18, -378)
    thresholdLabel:SetText("Threshold")

    local thresholds = {
        {name = "Poor", value = 0, r = 0.62, g = 0.62, b = 0.62},
        {name = "Common", value = 1, r = 1, g = 1, b = 1},
        {name = "Uncommon", value = 2, r = 0.12, g = 1, b = 0},
        {name = "Rare", value = 3, r = 0.25, g = 0.58, b = 1},
        {name = "Epic", value = 4, r = 0.76, g = 0.40, b = 0.96},
    }

    EML.CreateCard(content, 96, -372, 290, 24, 0.055, 0.06, 0.075)
    S.settingsFrame.thresholdButtons = {}
    local function updateThreshold()
        local current = GetLootThreshold and GetLootThreshold()
        for i, button in ipairs(S.settingsFrame.thresholdButtons) do
            if current == thresholds[i].value then
                button.background:SetColorTexture(0.165, 0.175, 0.2, 1)
            else
                button.background:SetColorTexture(0.09, 0.095, 0.11, 1)
            end
        end
    end
    for i, threshold in ipairs(thresholds) do
        local selected = threshold
        local btn = CreateActionButton(content)
        ConfigureActionButton(btn, {selected.name, nil, selected.r, selected.g, selected.b}, 55, 20,
            "Set the minimum master loot quality to " .. selected.name .. " for the group", function()
            if SetLootThreshold then
                local ok, err = pcall(SetLootThreshold, selected.value)
                if ok then
                    print("|cff33ff99EZMasterLoot:|r Loot threshold set to " .. selected.name)
                    updateThreshold()
                else
                    print("|cffff5555EZMasterLoot:|r Could not set threshold: " .. tostring(err))
                end
            else
                print("|cffff5555EZMasterLoot:|r SetLootThreshold API not available")
            end
        end)
        btn:SetPoint("TOPLEFT", 98 + (i - 1) * 57, -374)
        S.settingsFrame.thresholdButtons[i] = btn
    end

    S.settingsFrame.updateMasterLooter = function()
        ConfigureActionButton(masterButton, {EML.CurrentMasterLooter(), nil, 1, 0.78, 0.43}, 194, 24,
            "Choose a group member and switch to master loot", function()
                if S.settingsFrame.looterMenu and S.settingsFrame.looterMenu:IsShown() then
                    S.settingsFrame.looterMenu:Hide()
                else
                    EML.OpenMasterLooterMenu(masterButton)
                end
            end)
        masterButton.background:SetColorTexture(0.055, 0.06, 0.075, 1)
        updateThreshold()
    end
    S.settingsFrame.updateMasterLooter()

    local function toggleSetting(field, updater, label, y, isOn, tooltip, flip, detail)
        local toggle = EML.CreateToggle(content)
        S.settingsFrame[field] = toggle
        toggle:SetPoint("TOPLEFT", 342, y)
        local function update()
            EML.SetToggle(toggle, isOn(), tooltip, function()
                if flip() ~= false then update() end
            end)
        end
        S.settingsFrame[updater] = update
        settingsLabel(label, y, detail)
        update()
    end

    local function simpleToggle(field, updater, label, y, key, tooltip, changed, detail)
        toggleSetting(field, updater, label, y, function() return EZMasterLootDB[key] end, tooltip, function()
            EZMasterLootDB[key] = not EZMasterLootDB[key]
            if changed then changed() end
        end, detail)
    end

    simpleToggle("confirmAwardsButton", "updateConfirmButton", "Confirm Awards", -92,
        "confirmAwards", "Toggle confirmation before GIVE, BANK, or DE", nil, "Ask Before Give, Bank or Disenchant")
    toggleSetting("plusEnabledButton", "updatePlusButton", "MS > OS +1", -278,
        function() return EZMasterLootDB.plusEnabled end, "Toggle MS>OS+1 tracking and priority", function()
            if #S.trackedRolls > 0 or next(S.pendingAwards)
                or (S.mainFrame and S.mainFrame.awardConfirmation and S.mainFrame.awardConfirmation:IsShown()) then
                print("|cffff5555EZMasterLoot:|r Award or reset active rolls and resolve pending awards before changing MS>OS+1.")
                return false
            end
            EZMasterLootDB.plusEnabled = not EZMasterLootDB.plusEnabled
            S.confirmClearPlus = false
            if S.mainFrame then EML.Refresh() end
        end, "Track Priority for Main Spec Wins")
    settingsLabel("Window Size", -474)
    local windowSize
    windowSize, S.settingsFrame.sizeMinus, S.settingsFrame.sizePlus = stepper(-474, "windowScale", "%",
        function(value)
            return value and value >= MIN_WINDOW_SCALE * 100 and value <= MAX_WINDOW_SCALE * 100
        end,
        "Window size must be a whole number between 65 and 150 percent.", MAX_WINDOW_SCALE * 100,
        "Make the window smaller", "Make the window bigger", nil, {
            minimum = MIN_WINDOW_SCALE * 100, increment = 5, unitOffset = 13,
            read = function() return math.floor(EZMasterLootDB.windowScale * 100 + 0.5) end,
            write = function(value) EML.SetWindowScale(value / 100) end,
        })

    simpleToggle("showOnLootButton", "updateShowOnLootButton", "Open When Looting", -126,
        "showOnLoot", "Automatically show the addon window when master loot opens")
    simpleToggle("showOnMenuRollButton", "updateShowOnMenuRollButton", "Open When Rolling", -154,
        "showOnMenuRoll", "Show the addon window when starting a roll from the default loot menu")
    toggleSetting("keepOpenButton", "updateKeepOpenButton", "Close After Looting", -182,
        function() return not EZMasterLootDB.keepOpenAfterLoot end, "Close the addon window when looting ends",
        function() EZMasterLootDB.keepOpenAfterLoot = not EZMasterLootDB.keepOpenAfterLoot end)

    simpleToggle("sharingButton", "updateSharingButton", "Sharing", -408, "sharing",
        "Share your loot data when you are loot master, and see the loot master's when you aren't",
        function() if S.mainFrame then EML.Refresh() end end, "With Other EZMasterLoot Users")

    simpleToggle("activeRollBarButton", "updateActiveRollBarButton", "Minibar", -504,
        "showActiveRollBar", "Show the movable active-roll bar", function() EML.UpdateActiveRollBar() end)

    settingsLabel("Minibar Fade After", -532)
    local minibarSeconds
    minibarSeconds, S.settingsFrame.minibarMinus, S.settingsFrame.minibarPlus = stepper(-532, "minibarSeconds", "s",
        EML.ValidMinibarSeconds, "Minibar fade delay must be a whole number between 1 and 60 seconds.", 60,
        "Finished cards fade one second sooner", "Finished cards stay one second longer")

    settingsLabel("Recent Loot Shown", -562)
    local recentLimit
    recentLimit, S.settingsFrame.recentMinus, S.settingsFrame.recentPlus = stepper(-562,  "recentLootLimit", nil,
        ValidRecentLootLimit, "Recent loot listings must be a whole number between 1 and 200.", 200,
        "Show one fewer recent award", "Show one more recent award",
        function() if S.mainFrame then EML.Refresh() end end)

    local saveHelp = S.settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    saveHelp:SetPoint("BOTTOM", 0, 13)
    saveHelp:SetText("Changes Save Automatically")

    S.settingsFrame.bankEdit = bank
    S.settingsFrame.deEdit = de
    S.settingsFrame.durationEdit = duration
    S.settingsFrame.minibarSecondsEdit = minibarSeconds
    S.settingsFrame.recentLimitEdit = recentLimit
    S.settingsFrame.windowSizeEdit = windowSize
    S.settingsFrame:Hide()
    EML.AddWindowFades(S.settingsFrame)
    EML.CloseOnEscape(S.settingsFrame, true)
    -- A hidden field that keeps focus would never save.
    S.settingsFrame:HookScript("OnHide", function()
        for _, input in ipairs(inputs) do input:ClearFocus() end
    end)
end

function EML.ToggleSettings()
    CreateSettings()
    if S.mainFrame then S.settingsFrame:SetScale(S.mainFrame:GetScale()) end
    -- Closing must not overwrite a field that is still waiting to save.
    if S.settingsFrame:IsShown() and not S.settingsFrame.closing then
        EML.FadeOut(S.settingsFrame)
        return
    end
    S.settingsFrame.bankEdit:SetText(EZMasterLootDB.bankCharacter or "")
    S.settingsFrame.deEdit:SetText(EZMasterLootDB.disenchanterCharacter or "")
    S.settingsFrame.durationEdit:SetText(tostring(EZMasterLootDB.rollSeconds))
    S.settingsFrame.minibarSecondsEdit:SetText(tostring(EZMasterLootDB.minibarSeconds))
    S.settingsFrame.recentLimitEdit:SetText(tostring(EZMasterLootDB.recentLootLimit))
    S.settingsFrame.windowSizeEdit:SetText(tostring(math.floor(EZMasterLootDB.windowScale * 100 + 0.5)))
    S.settingsFrame.updateConfirmButton()
    S.settingsFrame.updateShowOnLootButton()
    S.settingsFrame.updateShowOnMenuRollButton()
    S.settingsFrame.updateKeepOpenButton()
    S.settingsFrame.updateActiveRollBarButton()
    S.settingsFrame.updateSharingButton()
    S.settingsFrame.updatePlusButton()
    S.settingsFrame.updateMasterLooter()
    S.settingsFrame.scroll:SetVerticalScroll(0)
    S.settingsFrame:Show()
end

S.CreateSettings = CreateSettings
