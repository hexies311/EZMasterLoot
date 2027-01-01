-- The minimap button and its test/live menu.
local _, EML = ...
local S = EML.private
local CreateShell, CreateActionButton = S.CreateShell, S.CreateActionButton
local ConfigureActionButton = S.ConfigureActionButton
local EnableTestMode, DisableTestMode = S.EnableTestMode, S.DisableTestMode

local function CreateMinimapButton()
    if not Minimap then
        print("|cffff5555EZMasterLoot:|r Minimap is unavailable; the minimap button could not be created.")
        return
    end
    local button = CreateFrame("Button", "EZMasterLootMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetPoint("TOPLEFT", Minimap, "TOPRIGHT", -28, -28)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local backdrop = button:CreateTexture(nil, "BACKGROUND")
    backdrop:SetSize(20, 20)
    backdrop:SetPoint("TOPLEFT", 7, -5)
    backdrop:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(20, 20)
    button.icon:SetPoint("TOPLEFT", 7, -5)
    button.icon:SetTexture(EML.MEDIA .. "icon.tga")
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("EZMasterLoot")
        GameTooltip:AddLine("Left-click: Show addon")
        GameTooltip:AddLine("Right-click: Choose test or live mode")
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnClick", function(self, mouseButton)
        GameTooltip:Hide()
        if mouseButton == "LeftButton" then
            if self.menu then self.menu:Hide() end
            EML.ShowMainWindow()
        elseif mouseButton == "RightButton" then
            if not self.menu then
                local menu = CreateFrame("Frame", "EZMasterLootMinimapMenu", UIParent)
                self.menu = menu
                menu:SetSize(176, 90)
                menu:SetPoint("TOPRIGHT", self, "BOTTOMLEFT", -2, 0)
                menu:SetFrameStrata("DIALOG")
                menu:SetClampedToScreen(true)
                menu:EnableMouse(true)
                CreateShell(menu)
                local title = menu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                title:SetPoint("TOPLEFT", 10, -8)
                title:SetText("EZMasterLoot")
                menu.testButton = CreateActionButton(menu)
                menu.testButton:SetPoint("TOPLEFT", 8, -32)
                menu.liveButton = CreateActionButton(menu)
                menu.liveButton:SetPoint("TOPLEFT", 8, -60)
                menu:SetScript("OnUpdate", function(frame)
                    local down = IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")
                    if down and not frame.mouseDown and not frame:IsMouseOver() and not self:IsMouseOver() then
                        frame:Hide()
                    end
                    frame.mouseDown = down
                end)
                menu:Hide()
                EML.AddWindowFades(menu)
                EML.CloseOnEscape(menu, true)
            end
            local menu = self.menu
            if menu:IsShown() then
                menu:Hide()
                return
            end
            ConfigureActionButton(menu.testButton, {S.testMode and "TEST MODE  ON" or "TEST MODE  OFF",
                nil, 1, 0.78, 0.43}, 160, 24, "Use simulated loot; no real items move", function()
                menu:Hide()
                if not S.testMode then EnableTestMode() end
            end)
            ConfigureActionButton(menu.liveButton, {S.testMode and "LIVE MODE  OFF" or "LIVE MODE  ON",
                nil, 1, 0.78, 0.43}, 160, 24, "Use live loot", function()
                menu:Hide()
                if S.testMode then DisableTestMode() end
            end)
            menu.mouseDown = false
            menu:Show()
        end
    end)
end

S.CreateMinimapButton = CreateMinimapButton
