local _, ns = ...
local button
local defaultAngle = 180

local function positive(value)
    return not (issecretvalue and issecretvalue(value)) and type(value) == "number" and value > 0
end

local function radii()
    local w, h = Minimap:GetWidth(), Minimap:GetHeight()
    if positive(w) and positive(h) then return w / 2 + 2, h / 2 + 2 end
    return 72, 72
end

local function place()
    local a = math.rad(ns.db.minimapAngle)
    local x, y = math.cos(a), math.sin(a)
    local w, h = radii()
    if GetMinimapShape and GetMinimapShape() == "SQUARE" then
        local edge = math.max(math.abs(x), math.abs(y))
        x, y = x / edge, y / edge
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x * w, y * h)
end

local function followCursor()
    local cx, cy = Minimap:GetCenter()
    local x, y = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    if issecretvalue and (issecretvalue(cx) or issecretvalue(cy)
        or issecretvalue(x) or issecretvalue(y)) then return end
    if not cx or not cy or not x or not y or not positive(scale) then return end
    local w, h = radii()
    local dx, dy = (x / scale - cx) / w, (y / scale - cy) / h
    if dx == 0 and dy == 0 then return end
    ns.db.minimapAngle = math.deg(math.atan2(dy, dx)) % 360
    place()
end

local function hideTooltip(self)
    if GameTooltip and GameTooltip:GetOwner() == self then GameTooltip:Hide() end
end

function ns.RegisterMinimap()
    if button or not Minimap then return end
    local angle = tonumber(ns.db.minimapAngle)
    ns.db.minimapAngle = angle and angle > -math.huge and angle < math.huge and angle % 360 or defaultAngle
    button = CreateFrame("Button", "ForeverGlimmerMinimapButton", Minimap)
    button:SetSize(32, 32)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    button:EnableMouse(true)
    button:SetMovable(true)
    button:RegisterForClicks("LeftButtonUp")
    button:RegisterForDrag("LeftButton")

    local back = button:CreateTexture(nil, "BACKGROUND")
    back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    back:SetSize(24, 24)
    back:SetPoint("CENTER")
    local symbol = button:CreateTexture(nil, "ARTWORK")
    symbol:SetTexture(ns.IconPath("quest"))
    symbol:SetSize(24, 24)
    symbol:SetPoint("CENTER")
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", 0, 0)
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local dragged = false
    button:SetScript("OnMouseDown", function() dragged = false end)
    button:SetScript("OnDragStart", function(self)
        dragged = true
        hideTooltip(self)
        followCursor()
        self:SetScript("OnUpdate", followCursor)
    end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        followCursor()
    end)
    button:SetScript("OnHide", function(self)
        self:SetScript("OnUpdate", nil)
        hideTooltip(self)
    end)
    button:SetScript("OnClick", function(_, mouseButton)
        if not dragged and mouseButton == "LeftButton" then ns.OpenSizePanel() end
    end)
    button:SetScript("OnEnter", function(self)
        if not GameTooltip or self:GetScript("OnUpdate") then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Forever Glimmer")
        GameTooltip:AddLine("Click to adjust icon sizes.", 1, 1, 1)
        GameTooltip:AddLine("Drag to move around the minimap.", 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", hideTooltip)
    Minimap:HookScript("OnSizeChanged", place)
    place()
    button:Show()
end
