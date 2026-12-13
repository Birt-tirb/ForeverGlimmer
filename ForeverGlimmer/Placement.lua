local _, ns = ...
local gap = 6

local function secret(value)
    return issecretvalue and issecretvalue(value)
end

local function number(value)
    if not secret(value) and type(value) == "number" then return value end
end

local function visible(region, keepSuppressedIcon)
    if secret(region) or not region or region:IsForbidden() then return false end
    local shown = region:IsVisible()
    if secret(shown) or not shown then return false end
    if keepSuppressedIcon and ns.IsSuppressedNativeIcon and ns.IsSuppressedNativeIcon(region) then return true end
    local opacity = region.GetEffectiveAlpha and number(region:GetEffectiveAlpha())
        or (region.GetAlpha and number(region:GetAlpha()))
    return opacity == nil or opacity > 0
end

local function scale(region)
    local frame = region.GetEffectiveScale and region or region:GetParent()
    if frame and frame.GetEffectiveScale then return number(frame:GetEffectiveScale()) end
end

-- Compare visible rectangles in a shared screen coordinate system. Names
-- and health bars can use different effective scales from the addon marker.
local function bounds(region)
    local s = scale(region)
    if not s or not region.GetRect then return end
    local x, y, w, h = region:GetRect()
    if not (number(x) and number(y) and number(w) and number(h)) or w <= 0 or h <= 0 then return end
    return x*s, y*s, (x+w)*s, (y+h)*s
end

local function center(region)
    local x, y = region:GetCenter()
    local s = scale(region)
    if s and number(x) and number(y) then return x*s, y*s end
end

local function fallbackPlacement(plate, height)
    if height < 0 then return plate, "TOP", "BOTTOM", height - 22 end
    return plate, "BOTTOM", "TOP", height + 22
end

local function aboveQuestPlate(topRegion, top, bottomRegion, bottom, scaleFactor, size, height)
    local aboveLimit, belowLimit = math.huge, math.huge
    local _, screenBottom, _, screenTop = bounds(UIParent)
    if screenTop and scaleFactor and scaleFactor > 0 then
        aboveLimit = (screenTop - top) / scaleFactor - size
        belowLimit = (bottom - screenBottom) / scaleFactor - size
    end

    -- Height is measured from the usual position above the NPC. If it would
    -- cross the name and bar, move the entire icon below their lower edge.
    local offset = gap + height
    local below = offset < 0
    if aboveLimit < 0 or belowLimit < 0 then below = belowLimit > aboveLimit end
    if below then
        local span = scaleFactor and scaleFactor > 0 and (top - bottom) / scaleFactor or 0
        local clearance = math.max(gap, -offset - span - size)
        return bottomRegion, "TOP", "BOTTOM", -math.max(0, math.min(belowLimit, clearance))
    end
    return topRegion, "BOTTOM", "TOP", math.max(0, math.min(aboveLimit, offset >= 0 and offset or gap))
end

local function safePlacement(plate, category, marker, size, height)
    local frame = plate.UnitFrame
    if not visible(frame) then frame = nil end
    local questKill = category == "questkill"
    local softFrame = not questKill and frame and frame.SoftTargetFrame
    local native = visible(softFrame) and softFrame.Icon
    if not visible(native, true) then native = nil end
    local candidate = native or plate
    local cx, cy
    if not questKill then cx, cy = center(candidate) end
    local markerScale = scale(marker)
    local half = markerScale and size * markerScale / 2
    local offset = height
    local screenBottom, screenTop
    if cy and markerScale and markerScale > 0 then
        local _, low, _, high = bounds(UIParent)
        screenBottom, screenTop = low, high
        local requestedY = cy + height * markerScale
        if high and high - low >= 2 * half then
            local visibleY = math.max(low + half, math.min(high - half, requestedY))
            offset = height + (visibleY - requestedY) / markerScale
        end
        cy = cy + offset * markerScale
    end
    local name = frame and (frame.name or frame.Name)
    if visible(name) and name.GetText then
        local ok, text = pcall(name.GetText, name)
        if ok and not secret(text) and (text == nil or text == "") then name = nil end
    end
    local container = frame and frame.HealthBarsContainer
    local health = frame and (frame.healthBar or frame.HealthBar)
    if not health and visible(container) then health = container.healthBar or container end

    local topRegion, bottomRegion, top, bottom
    local obstructed, uncertain
    local function consider(region)
        if not visible(region) then return end
        local ok, left, low, right, high = pcall(bounds, region)
        if not ok or not left then
            uncertain = uncertain or region
            return
        end
        if not top or high > top then topRegion, top = region, high end
        if not bottom or low < bottom then bottomRegion, bottom = region, low end
        if not cx or not half or (cx + half > left and cx - half < right
            and cy + half > low and cy - half < high) then obstructed = true end
    end
    consider(name)
    consider(health)
    if container ~= health and visible(health) then consider(container) end
    if questKill and not topRegion and not uncertain then consider(plate) end

    if uncertain then
        -- With an unreadable rectangle an upward relative anchor can still
        -- keep the full marker above the label. Avoid moving down onto it.
        return visible(name) and name or uncertain, "BOTTOM", "TOP", gap + math.max(0, height)
    end
    if questKill then
        if topRegion then
            return aboveQuestPlate(topRegion, top, bottomRegion, bottom, markerScale, size, height)
        end
        return plate, "BOTTOM", "TOP", gap + math.max(0, height)
    end
    if obstructed or (not native and topRegion and height == 0) then
        if not screenTop then
            local _, low, _, high = bounds(UIParent)
            screenBottom, screenTop = low, high
        end
        local roomAbove = not screenTop or not markerScale or top + (size + gap) * markerScale <= screenTop
        local roomBelow = not screenBottom or not markerScale or bottom - (size + gap) * markerScale >= screenBottom
        if roomBelow and (height < 0 or not roomAbove) then
            return bottomRegion, "TOP", "BOTTOM", -gap
        end
        return topRegion, "BOTTOM", "TOP", gap
    end
    -- A corpse with an unrecognised nameplate skin can still have a title
    -- above the plate. Reserve headroom when the skin exposes no label or bar.
    if category == "loot" and not topRegion then
        local _, low, _, high = bounds(plate)
        if high and screenTop and markerScale and markerScale > 0 then
            local above = (screenTop - high) / markerScale - size
            local below = (low - screenBottom) / markerScale - size
            local space = 22 + math.abs(height)
            if (height < 0 and below >= space) or (above < space and below > above) then
                return plate, "TOP", "BOTTOM", -math.max(0, math.min(space, below))
            end
            return plate, "BOTTOM", "TOP", math.max(0, math.min(space, above))
        end
        return fallbackPlacement(plate, height)
    end
    return candidate, "CENTER", "CENTER", offset
end

function ns.MarkerPlacement(plate, category, marker, size, height)
    height = number(height) or 0
    local ok, region, from, to, offset = pcall(safePlacement, plate, category, marker, size, height)
    if ok and region then return region, from, to, offset end
    return fallbackPlacement(plate, height)
end
