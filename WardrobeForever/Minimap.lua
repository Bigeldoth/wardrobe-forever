local _, WF = ...

local MinimapButton = {}
WF.Minimap = MinimapButton

local L = WF.Localize
local clickHint = L("Cliquer pour ouvrir les réglages.", "Click to open settings.")
local dragHint = L("Faire glisser pour déplacer le bouton.", "Drag to move the button.")
local defaultAngle = math.rad(195)
local edgeOffset = 5

local function GetEdgeRadii()
    local width, height = Minimap:GetSize()
    if width > 0 and height > 0 then
        return width / 2 + edgeOffset, height / 2 + edgeOffset
    end
end

local function PlaceButton(button)
    local radiusX, radiusY = GetEdgeRadii()
    if not radiusX then return end

    local angle = WF.db.minimapAngle
    if type(angle) ~= "number" then angle = defaultAngle end
    local x, y = math.cos(angle), math.sin(angle)
    if GetMinimapShape and GetMinimapShape() == "SQUARE" then
        local edge = math.max(math.abs(x), math.abs(y))
        x, y = x / edge, y / edge
    end

    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x * radiusX, y * radiusY)
end

local function DragToCursor(button)
    local centerX, centerY = Minimap:GetCenter()
    local radiusX, radiusY = GetEdgeRadii()
    if not centerX or not centerY or not radiusX then return end

    local x, y = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    local offsetX, offsetY = x / scale - centerX, y / scale - centerY
    if offsetX == 0 and offsetY == 0 then return end
    WF.db.minimapAngle = math.atan2(offsetY / radiusY, offsetX / radiusX)
    PlaceButton(button)
end

local function HideTooltip(button)
    if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
end

function MinimapButton:Refresh()
    if self.button then
        self.button:SetShown(not WF.db.hideMinimapButton)
    end
end

function MinimapButton:OnLogin()
    if self.button or not Minimap then return end

    local button = CreateFrame("Button", "WardrobeForeverMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetClampedToScreen(true)
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    button:RegisterForClicks("LeftButtonUp")
    button:RegisterForDrag("LeftButton")

    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetSize(24, 24)
    background:SetPoint("CENTER")
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetPoint("CENTER")
    icon:SetTexture(WF.icon)
    icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(50, 50)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    button:SetScript("OnClick", function() WF.UI:Toggle() end)
    button:SetScript("OnDragStart", function(owner)
        HideTooltip(owner)
        owner:SetScript("OnUpdate", DragToCursor)
        DragToCursor(owner)
    end)
    button:SetScript("OnDragStop", function(owner)
        if owner:GetScript("OnUpdate") then
            DragToCursor(owner)
            owner:SetScript("OnUpdate", nil)
        end
    end)
    button:SetScript("OnEnter", function(owner)
        if owner:GetScript("OnUpdate") then return end
        GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
        GameTooltip:SetText("Wardrobe Forever")
        GameTooltip:AddLine(clickHint, 1, 1, 1, true)
        GameTooltip:AddLine(dragHint, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", HideTooltip)
    button:SetScript("OnHide", function(owner)
        owner:SetScript("OnUpdate", nil)
        HideTooltip(owner)
    end)

    self.button = button
    PlaceButton(button)
    Minimap:HookScript("OnSizeChanged", function() PlaceButton(button) end)
    self:Refresh()
end
