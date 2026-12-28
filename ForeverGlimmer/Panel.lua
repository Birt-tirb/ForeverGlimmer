local _, ns = ...
local panel, master, allNativeState, sizeValue, opacityValue
local sampleIcon, sampleCaption, sampleCategory
local slider, scope, allSizes, resetSize
local controls, placement, heightSlider, heightValue, heightReset, nativeState
local volumeSlider, volumeValue
local soundRows = {}
local styleLabel
local soundHeight = 114
local selected, syncing
local rows = {}

local function fill(parent, layer, r, g, b, a)
    local texture = parent:CreateTexture(nil, layer)
    texture:SetAllPoints()
    texture:SetColorTexture(r, g, b, a)
    return texture
end

local function label(parent, font, value, point, x, y)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    text:SetPoint(point, parent, point, x, y)
    text:SetText(value)
    return text
end

local function flatButton(parent, width, height, name)
    local button = CreateFrame("Button", name, parent)
    button:SetSize(width, height)
    fill(button, "BACKGROUND", 0.13, 0.16, 0.17, 1)
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(0.78, 0.70, 0.45, 0.17)
    return button
end

local function showSample(category)
    sampleCategory = category
    sampleIcon:SetTexture(ns.IconPath(category.key))
    local size = ns.GetIconSize(selected and selected.key)
    sampleIcon:SetSize(size, size)
    sampleIcon:SetAlpha(ns.db.opacity / 100)
    if not selected and ns.db.categorySizes[category.key] then
        sampleCaption:SetText("Default size preview")
    else
        sampleCaption:SetText(category.label .. " preview")
    end
end

local function createRow(index, category)
    local row = flatButton(panel, 173, 39)
    local column = (index - 1) % 2
    local line = math.floor((index - 1) / 2)
    row:SetPoint("TOPLEFT", panel, "TOPLEFT", 20 + column * 230, -86 - line * 44)
    local texture = row:CreateTexture(nil, "ARTWORK")
    texture:SetTexture(ns.IconPath(category.key))
    texture:SetSize(28, 28)
    texture:SetPoint("CENTER", row, "LEFT", 23, 0)
    local title = label(row, "GameFontHighlight", category.label, "LEFT", 47, 0)
    local status = label(row, "GameFontNormalSmall", "", "RIGHT", -9, 0)
    local edit = flatButton(panel, 43, 39, "ForeverGlimmerSize_" .. category.key)
    edit:SetPoint("LEFT", row, "RIGHT", 2, 0)
    local editText = label(edit, "GameFontHighlightSmall", "Edit", "CENTER", 0, 0)
    rows[category.key] = { texture = texture, title = title, status = status, editText = editText }
    edit:SetScript("OnClick", function()
        selected = category
        ns.RefreshPanel()
    end)
    row:SetScript("OnEnter", function()
        if not selected then showSample(category) end
    end)
    row:SetScript("OnClick", function()
        if not selected then showSample(category) end
        ns.SetCategory(category.key, not ns.db.categories[category.key])
    end)
end

local function createOpacityStepper()
    local group = CreateFrame("Frame", nil, controls)
    group:SetSize(302, 50)
    group:SetPoint("BOTTOMLEFT", controls, "BOTTOMLEFT", 166, 14)
    label(group, "GameFontNormalSmall", "Opacity", "TOPLEFT", 0, 0)
    local value = label(group, "GameFontHighlight", "", "BOTTOM", 0, 9)
    for _, delta in ipairs({ -5, 5 }) do
        local amount = delta
        local button = flatButton(group, 38, 26)
        local edge = amount < 0 and "BOTTOMLEFT" or "BOTTOMRIGHT"
        button:SetPoint(edge, group, edge, 0, 3)
        label(button, "GameFontHighlight", amount < 0 and "−" or "+", "CENTER", 0, 0)
        button:SetScript("OnClick", function()
            ns.SetOpacity(ns.db.opacity + amount)
        end)
    end
    return value
end

local function editSize(value)
    if selected then
        ns.SetCategorySize(selected.key, value)
    else
        ns.SetSize(value)
    end
end

local function createSlider(parent, name, width, low, high, setter, step)
    local control = CreateFrame("Slider", name, parent)
    control:SetSize(width, 24)
    control:SetOrientation("HORIZONTAL")
    control:SetMinMaxValues(low, high)
    control:SetValueStep(step or 1)
    control:SetObeyStepOnDrag(true)
    control:EnableMouse(true)
    local track = control:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT", control, "LEFT", 0, 0)
    track:SetPoint("RIGHT", control, "RIGHT", 0, 0)
    track:SetHeight(4)
    track:SetColorTexture(0.33, 0.37, 0.35, 1)
    local thumb = control:CreateTexture(nil, "ARTWORK")
    thumb:SetSize(12, 22)
    thumb:SetColorTexture(0.87, 0.71, 0.42, 1)
    control:SetThumbTexture(thumb)
    control:SetScript("OnValueChanged", function(_, value)
        if not syncing then setter(math.floor(value + 0.5)) end
    end)
    return control
end

local function createSoundRow(parent, key, title, x)
    local toggle = flatButton(parent, 144, 32, "ForeverGlimmerSound_" .. key)
    toggle:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -40)
    local icon = toggle:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ns.IconPath(key))
    icon:SetSize(24, 24)
    icon:SetPoint("CENTER", toggle, "LEFT", 19, 0)
    label(toggle, "GameFontHighlight", title, "LEFT", 38, 0)
    local state = label(toggle, "GameFontNormalSmall", "", "RIGHT", -9, 0)
    toggle:SetScript("OnClick", function()
        ns.SetSoundEnabled(key, not ns.db.sounds[key])
    end)
    local test = flatButton(parent, 144, 24, "ForeverGlimmerTest_" .. key)
    test:SetPoint("TOPLEFT", toggle, "BOTTOMLEFT", 0, -2)
    label(test, "GameFontHighlightSmall", "Test " .. title:lower(), "CENTER", 0, 0)
    test:SetScript("OnClick", function() ns.PreviewSound(key) end)
    soundRows[key] = {state = state, icon = icon, test = test}
end

local function createSoundEditor()
    local group = CreateFrame("Frame", nil, panel)
    group:SetSize(448, soundHeight)
    group:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 20, 0)
    local rule = group:CreateTexture(nil, "BORDER")
    rule:SetPoint("TOPLEFT")
    rule:SetPoint("TOPRIGHT")
    rule:SetHeight(1)
    rule:SetColorTexture(0.33, 0.37, 0.35, 1)
    label(group, "GameFontNormal", "Alert sounds", "TOPLEFT", 0, -15)
    label(group, "GameFontHighlightSmall", "Volume", "TOPLEFT", 146, -16)
    volumeSlider = createSlider(group, "ForeverGlimmerVolumeSlider", 185, 0, 100, ns.SetSoundVolume, 10)
    volumeSlider:SetPoint("TOPLEFT", group, "TOPLEFT", 205, -10)
    volumeValue = label(group, "GameFontHighlight", "", "TOPRIGHT", 0, -15)
    createSoundRow(group, "herb", "Herb", 0)
    createSoundRow(group, "ore", "Ore", 152)
    createSoundRow(group, "treasure", "Treasure", 304)
end

local function createSizeEditor()
    local group = CreateFrame("Frame", nil, controls)
    group:SetSize(302, 91)
    group:SetPoint("BOTTOMLEFT", controls, "BOTTOMLEFT", 166, 78)
    label(group, "GameFontNormalSmall", "Icon size", "TOPLEFT", 0, 0)
    scope = label(group, "GameFontHighlightSmall", "", "TOPLEFT", 58, 0)
    sizeValue = label(group, "GameFontHighlight", "", "TOPRIGHT", 0, 0)
    slider = createSlider(group, "ForeverGlimmerSizeSlider", 220, 16, 96, editSize)
    slider:SetPoint("TOP", group, "TOP", 0, -23)
    for _, delta in ipairs({ -2, 2 }) do
        local amount = delta
        local button = flatButton(group, 30, 24)
        local edge = amount < 0 and "TOPLEFT" or "TOPRIGHT"
        button:SetPoint(edge, group, edge, 0, -23)
        label(button, "GameFontHighlight", amount < 0 and "-" or "+", "CENTER", 0, 0)
        button:SetScript("OnClick", function()
            editSize(ns.GetIconSize(selected and selected.key) + amount)
        end)
    end
    allSizes = flatButton(group, 106, 26, "ForeverGlimmerSizeAll")
    allSizes:SetPoint("BOTTOMLEFT", group, "BOTTOMLEFT", 0, 4)
    label(allSizes, "GameFontHighlightSmall", "Edit all icons", "CENTER", 0, 0)
    allSizes:SetScript("OnClick", function()
        selected = nil
        ns.RefreshPanel()
    end)
    resetSize = flatButton(group, 106, 26, "ForeverGlimmerSizeReset")
    resetSize:SetPoint("LEFT", allSizes, "RIGHT", 7, 0)
    label(resetSize, "GameFontHighlightSmall", "Use default", "CENTER", 0, 0)
    resetSize:SetScript("OnClick", function()
        if selected then ns.SetCategorySize(selected.key, nil) end
    end)
end

local function createPlacementEditor()
    placement = CreateFrame("Frame", nil, panel)
    placement:SetSize(448, 98)
    placement:SetPoint("TOPLEFT", controls, "BOTTOMLEFT", 20, 0)
    label(placement, "GameFontNormalSmall", "World icon height", "TOPLEFT", 0, 0)
    heightValue = label(placement, "GameFontHighlight", "", "TOPLEFT", 130, 0)
    label(placement, "GameFontHighlightSmall", "Lower", "TOPLEFT", 0, -28)
    heightSlider = createSlider(placement, "ForeverGlimmerHeightSlider", 241, -120, 120, function(value)
        if selected then ns.SetIconHeight(selected.key, value) end
    end)
    heightSlider:SetPoint("TOPLEFT", placement, "TOPLEFT", 48, -21)
    label(placement, "GameFontHighlightSmall", "Higher", "TOPLEFT", 303, -28)
    heightReset = flatButton(placement, 83, 24, "ForeverGlimmerHeightReset")
    heightReset:SetPoint("TOPRIGHT", placement, "TOPRIGHT", 0, -21)
    label(heightReset, "GameFontHighlightSmall", "Reset height", "CENTER", 0, 0)
    heightReset:SetScript("OnClick", function()
        if selected then ns.SetIconHeight(selected.key, 0) end
    end)
    local native = flatButton(placement, 286, 28, "ForeverGlimmerHideNativeButton")
    local style = flatButton(placement, 150, 28, "ForeverGlimmerStyle")
    style:SetPoint("TOPRIGHT", placement, "TOPRIGHT", 0, -56)
    styleLabel = label(style, "GameFontHighlightSmall", "", "CENTER", 0, 0)
    style:SetScript("OnClick", function()
        if selected then ns.CycleIconStyle(selected.key) end
    end)
    native:SetPoint("TOPLEFT", placement, "TOPLEFT", 0, -56)
    label(native, "GameFontHighlightSmall", "Hide WoW icon while Glimmer is shown", "LEFT", 9, 0)
    nativeState = label(native, "GameFontHighlightSmall", "", "RIGHT", -9, 0)
    native:SetScript("OnClick", function()
        if selected then ns.SetHideNativeIcon(selected.key, not ns.ShouldHideNativeIcon(selected.key)) end
    end)
end

local help, warning, repair
function ns.RefreshInteractionWarning()
    if not repair then return end
    local off = ns.InteractionDisabled()
    help:SetShown(not off)
    warning:SetShown(off)
    repair:SetShown(off)
end

function ns.RefreshPanel()
    if not panel then return end
    ns.RefreshInteractionWarning()
    master:SetText(ns.db.enabled and "Markers on" or "Markers off")
    master:SetTextColor(0.75, ns.db.enabled and 0.88 or 0.68, 0.66)
    local summary = ns.GetNativeIconSummary()
    allNativeState:SetText(summary)
    if summary == "Mixed" then
        allNativeState:SetTextColor(0.94, 0.78, 0.48)
    else
        allNativeState:SetTextColor(0.75, summary == "On" and 0.88 or 0.68, 0.66)
    end
    local key = selected and selected.key
    local value = ns.GetIconSize(key)
    styleLabel:SetText("Style: " .. (ns.db.iconStyles[key] or "Original") .. "  >")
    local overridden = key and ns.db.categorySizes[key] ~= nil
    sizeValue:SetText(value .. " px")
    scope:SetText(selected and (selected.label .. (overridden and "" or " (default)")) or "All icons")
    syncing = true
    slider:SetValue(value)
    local volume = ns.db.soundVolume
    volumeSlider:SetValue(volume)
    volumeValue:SetText(volume == 0 and "Muted" or volume .. "%")
    for soundKey, row in pairs(soundRows) do
        local enabled = ns.db.sounds[soundKey]
        row.icon:SetTexture(ns.IconPath(soundKey))
        row.icon:SetAlpha(enabled and 1 or 0.28)
        row.state:SetText(enabled and "On" or "Off")
        row.state:SetTextColor(0.67, enabled and 0.82 or 0.64, 0.68)
        row.test:SetEnabled(volume > 0)
        row.test:SetAlpha(volume > 0 and 1 or 0.45)
    end
    placement:SetShown(selected ~= nil)
    local height = (selected and 549 or 444) + soundHeight
    if panel:GetHeight() ~= height then panel:SetHeight(height) end
    panel:SetScale(math.min(1, UIParent:GetWidth() / panel:GetWidth(), UIParent:GetHeight() / height))
    if selected then
        local offset = ns.GetIconHeight(key)
        heightSlider:SetValue(offset)
        heightValue:SetText(offset == 0 and "0 px" or string.format("%+d px", offset))
        heightReset:SetShown(offset ~= 0)
        local hide = ns.ShouldHideNativeIcon(key)
        nativeState:SetText(hide and "On" or "Off")
        nativeState:SetTextColor(.75, hide and .88 or .68, .66)
    end
    syncing = false
    allSizes:SetShown(selected ~= nil)
    resetSize:SetShown(overridden == true)
    opacityValue:SetText(ns.db.opacity .. "%")
    showSample(selected or sampleCategory or ns.categories[1])
    for key, row in pairs(rows) do
        local enabled = ns.db.categories[key]
        row.texture:SetTexture(ns.IconPath(key))
        row.texture:SetAlpha(enabled and 1 or 0.28)
        row.title:SetTextColor(enabled and 0.95 or 0.6, enabled and 0.91 or 0.6, enabled and 0.81 or 0.6)
        row.status:SetText(enabled and "On" or "Off")
        row.status:SetTextColor(0.67, enabled and 0.82 or 0.64, 0.68)
        local editing = selected and selected.key == key
        row.editText:SetTextColor(0.94, editing and 0.73 or 0.89, editing and 0.40 or 0.82)
    end
end

function ns.OpenPanel()
    if panel then
        ns.RefreshPanel()
        panel:Show()
        return
    end
    panel = CreateFrame("Frame", "ForeverGlimmerPanel", UIParent)
    panel:SetFrameStrata("DIALOG")
    panel:SetSize(490, 444 + soundHeight)
    panel:SetPoint("CENTER")
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    panel:SetMovable(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", function(self) self:StartMoving() end)
    panel:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    fill(panel, "BACKGROUND", 0.057, 0.078, 0.087, 0.98)
    local rule = panel:CreateTexture(nil, "BORDER")
    rule:SetPoint("TOPLEFT")
    rule:SetPoint("TOPRIGHT")
    rule:SetHeight(2)
    rule:SetColorTexture(0.77, 0.64, 0.39, 1)
    label(panel, "GameFontNormalLarge", "Forever Glimmer", "TOPLEFT", 20, -20)
    help = label(panel, "GameFontHighlightSmall", "Toggle a category, or click Edit for its size, height and WoW icon.", "TOPLEFT", 20, -59)
    warning = label(panel, "GameFontNormal", "Interaction targeting is off", "TOPLEFT", 20, -58)
    warning:SetTextColor(1, 0.68, 0.3)
    repair = flatButton(panel, 192, 26, "ForeverGlimmerRepairButton")
    repair:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -22, -49)
    label(repair, "GameFontHighlightSmall", "Repair Interaction Settings", "CENTER", 0, 0)
    repair:SetScript("OnClick", ns.RepairFromPanel)
    local toggle = flatButton(panel, 84, 26)
    toggle:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -48, -16)
    master = label(toggle, "GameFontHighlightSmall", "", "CENTER", 0, 0)
    toggle:SetScript("OnClick", function() ns.SetEnabled(not ns.db.enabled) end)
    local hideAll = flatButton(panel, 150, 26, "ForeverGlimmerHideAllNativeButton")
    hideAll:SetPoint("RIGHT", toggle, "LEFT", -8, 0)
    label(hideAll, "GameFontHighlightSmall", "Hide WoW icons", "LEFT", 9, 0)
    allNativeState = label(hideAll, "GameFontHighlightSmall", "", "RIGHT", -9, 0)
    hideAll:SetScript("OnClick", function()
        ns.SetAllHideNativeIcons(ns.GetNativeIconSummary() ~= "On")
    end)
    hideAll:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Hide WoW icons")
        GameTooltip:AddLine("Toggle WoW's interaction icons for all categories while Glimmer shows a replacement.", 1, 1, 1, true)
        GameTooltip:AddLine("Mixed means the categories have different settings.", 0.85, 0.85, 0.85, true)
        GameTooltip:Show()
    end)
    hideAll:SetScript("OnLeave", function(self)
        if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
    end)
    local close = flatButton(panel, 26, 26)
    close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -13, -16)
    label(close, "GameFontHighlight", "X", "CENTER", 0, 0)
    close:SetScript("OnClick", function() panel:Hide() end)
    controls = CreateFrame("Frame", nil, panel)
    controls:SetSize(490, 178)
    controls:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -266)
    local sample = CreateFrame("Frame", nil, controls)
    sample:SetSize(128, 128)
    sample:SetPoint("BOTTOMLEFT", controls, "BOTTOMLEFT", 20, 43)
    fill(sample, "BACKGROUND", 0.09, 0.12, 0.13, 1)
    sampleIcon = sample:CreateTexture(nil, "ARTWORK")
    sampleIcon:SetPoint("CENTER", sample, "CENTER", 0, 8)
    sampleCaption = label(sample, "GameFontNormalSmall", "", "BOTTOM", 0, 6)
    for index, category in ipairs(ns.categories) do createRow(index, category) end
    createSizeEditor()
    createPlacementEditor()
    opacityValue = createOpacityStepper()
    createSoundEditor()
    table.insert(UISpecialFrames, "ForeverGlimmerPanel")
    ns.RefreshPanel()
    panel:Show()
end

function ns.OpenSizePanel()
    selected = nil
    sampleCategory = ns.categories[1]
    ns.OpenPanel()
    if panel.Raise then panel:Raise() end
end
