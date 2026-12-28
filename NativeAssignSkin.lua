local _, EML = ...

local skin, installed, skinnedFrame
local skinnedButtons = setmetatable({}, {__mode = "k"})

local function CanModify(frame, loot)
    if not frame or (frame.IsForbidden and frame:IsForbidden()) then return false end
    if loot and loot.IsForbidden and loot:IsForbidden() then return false end
    if InCombatLockdown and InCombatLockdown() then
        if (frame.IsProtected and frame:IsProtected()) or (loot and loot.IsProtected and loot:IsProtected()) then
            return false
        end
    end
    return true
end

local function SkinPlayers(frame)
    if not skin then return end
    for i = 1, 40 do
        local button = frame["player" .. i]
        if button and not skinnedButtons[button] then
            skin.Button(button)
            if button.Name then skin.Font(button.Name) end
            skinnedButtons[button] = true
        end
    end
end

local function SkinFrame(frame)
    if not skin then return end
    if skinnedFrame ~= frame then
        skin.Shell(frame)
        if frame.NineSlice then skin.FadeNineSlice(frame.NineSlice) end
        if frame.CloseButton then skin.CloseButton(frame.CloseButton) end
        local title = frame.TitleContainer and frame.TitleContainer.TitleText
        if title then skin.Font(title); skin.White(title) end
        local item = frame.Item
        if item then
            for _, key in ipairs({"NameBorderLeft", "NameBorderMid", "NameBorderRight"}) do
                if item[key] then item[key]:SetAlpha(0) end
            end
            if item.Icon and skin.SquareIcon then skin.SquareIcon(item.Icon) end
            if item.ItemName then skin.Font(item.ItemName) end
        end
        skinnedFrame = frame
    end
    SkinPlayers(frame)
end

local function ReadableNumber(value)
    return type(value) == "number" and not (issecretvalue and issecretvalue(value))
end

local function AnchorFrame(frame, loot)
    if not loot or not UIParent then return end
    local side = "RIGHT"
    local left, right, edgeLeft, edgeRight = loot:GetLeft(), loot:GetRight(), UIParent:GetLeft(), UIParent:GetRight()
    local lootScale, uiScale, frameScale, width = loot:GetEffectiveScale(), UIParent:GetEffectiveScale(),
        frame:GetEffectiveScale(), frame:GetWidth()
    if ReadableNumber(left) and ReadableNumber(right) and ReadableNumber(edgeLeft) and ReadableNumber(edgeRight)
        and ReadableNumber(lootScale) and ReadableNumber(uiScale) and ReadableNumber(frameScale)
        and ReadableNumber(width) then
        local leftSpace = left * lootScale - edgeLeft * uiScale
        local rightSpace = edgeRight * uiScale - right * lootScale
        if rightSpace < (width + 4) * frameScale and leftSpace > rightSpace then side = "LEFT" end
    end
    frame:ClearAllPoints()
    if side == "LEFT" then
        frame:SetPoint("TOPRIGHT", loot, "TOPLEFT", -4, 0)
    else
        frame:SetPoint("TOPLEFT", loot, "TOPRIGHT", 4, 0)
    end
end

local function Refresh(anchor)
    local frame, loot = _G.MasterLooterFrame, _G.LootFrame
    if not CanModify(frame, loot) then return end
    SkinFrame(frame)
    if anchor and frame:IsShown() then AnchorFrame(frame, loot) end
end

local function InstallHooks()
    if installed or type(hooksecurefunc) ~= "function"
        or type(MasterLooterFrame_Show) ~= "function"
        or type(MasterLooterFrame_UpdatePlayers) ~= "function" then return end
    hooksecurefunc("MasterLooterFrame_Show", function() Refresh(true) end)
    hooksecurefunc("MasterLooterFrame_UpdatePlayers", function() Refresh(true) end)
    installed = true
    Refresh(true)
end

function EML.ApplyNativeAssignSkin(api)
    skin = api
    Refresh(true)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    if event ~= "PLAYER_REGEN_ENABLED" then InstallHooks() end
    Refresh(true)
end)
