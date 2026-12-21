local _, ns = ...
local optionsCategory

function ns.RegisterOptions()
    if optionsCategory or not Settings or not Settings.RegisterCanvasLayoutCategory
        or not Settings.RegisterAddOnCategory then return end

    local canvas = CreateFrame("Frame")
    canvas:Hide()
    local title = canvas:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetPoint("TOPRIGHT", -16, -16)
    title:SetJustifyH("LEFT")
    title:SetText("Forever Glimmer")

    local description = canvas:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    description:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -12)
    description:SetPoint("TOPRIGHT", title, "BOTTOMRIGHT", 0, -12)
    description:SetJustifyH("LEFT")
    description:SetText("Adjust marker size, height and visibility. Turn herb, ore and treasure sounds on or off, set their volume and test each alert.")

    local open = CreateFrame("Button", "ForeverGlimmerOpenIconSettings", canvas, "UIPanelButtonTemplate")
    open:SetPoint("TOPLEFT", description, "BOTTOMLEFT", 0, -16)
    open:SetSize(175, 28)
    open:SetText("Open Glimmer settings")
    open:SetScript("OnClick", function()
        if SettingsPanel and SettingsPanel:IsShown() then
            HideUIPanel(SettingsPanel)
        end
        ns.OpenPanel()
    end)

    optionsCategory = Settings.RegisterCanvasLayoutCategory(canvas, "Forever Glimmer")
    Settings.RegisterAddOnCategory(optionsCategory)
end
