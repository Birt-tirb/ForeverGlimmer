local addonName, ns = ...
local events = CreateFrame("Frame")
local marker = CreateFrame("Frame", "ForeverGlimmerMarker", UIParent)
local defaultSize, minimumSize, maximumSize = 56, 16, 96
local icon = marker:CreateTexture(nil, "ARTWORK")
local nearby = marker:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
marker:EnableMouse(false)
marker:SetFrameStrata("HIGH")
icon:SetAllPoints(marker)
nearby:SetPoint("TOP", marker, "BOTTOM", 0, -2)
nearby:SetTextColor(0.88, 0.85, 0.74)
marker:Hide()

ns.categories = {
    { key = "quest", label = "Quest" },
    { key = "interact", label = "Interact" },
    { key = "treasure", label = "Treasure" },
    { key = "herb", label = "Herb" },
    { key = "ore", label = "Ore" },
    { key = "loot", label = "Loot" },
    { key = "fish", label = "Fishing" },
    { key = "mail", label = "Mail" },
}
local labels = {}
for _, category in ipairs(ns.categories) do
    labels[category.key] = category.label
end

local suffix = {Badge = "-badge", Gem = "-gem"}
function ns.IconPath(key)
    local style = ns.db and ns.db.iconStyles and ns.db.iconStyles[key]
    key = key .. (suffix[style] or "")
    return "Interface\\AddOns\\" .. addonName .. "\\Art\\" .. key
end

local function clamp(value, low, high, default)
    value = tonumber(value)
    if not value or value ~= value then return default end
    return math.max(low, math.min(high, math.floor(value + 0.5)))
end

local function initialize()
    if type(ForeverGlimmerDB) ~= "table" then ForeverGlimmerDB = {} end
    local db = ForeverGlimmerDB
    db.enabled = db.enabled ~= false
    if db.sizeRevision == nil and tonumber(db.size) == 26 then
        db.size = defaultSize
    end
    db.size = clamp(db.size, minimumSize, maximumSize, defaultSize)
    db.sizeRevision = 2
    db.opacity = clamp(db.opacity, 20, 100, 85)
    ns.InitSounds(db)
    if type(db.iconStyles) ~= "table" then db.iconStyles = {} end
    for key, style in pairs(db.iconStyles) do
        if not labels[key] or not suffix[style] then db.iconStyles[key] = nil end
    end
    if type(db.categories) ~= "table" then db.categories = {} end
    if type(db.categorySizes) ~= "table" then db.categorySizes = {} end
    if type(db.categoryHeights) ~= "table" then db.categoryHeights = {} end
    if type(db.hideNativeIcons) ~= "table" then db.hideNativeIcons = {} end
    -- Mailboxes used the hand before 0.2.10. Respect the previous native
    -- icon choice on upgrade, including a saved "Hide WoW icons" for all.
    if db.categories.mail == nil and db.hideNativeIcons.mail == nil then
        db.hideNativeIcons.mail = db.hideNativeIcons.interact
    end
    for _, category in ipairs(ns.categories) do
        db.categories[category.key] = db.categories[category.key] ~= false
        db.categorySizes[category.key] = clamp(db.categorySizes[category.key], minimumSize, maximumSize, nil)
        db.categoryHeights[category.key] = clamp(db.categoryHeights[category.key], -120, 120, nil)
        if type(db.hideNativeIcons[category.key]) ~= "boolean" then db.hideNativeIcons[category.key] = nil end
    end
    ns.db = db
end

function ns.GetIconSize(key)
    return ns.db.categorySizes[key] or ns.db.size
end

function ns.GetIconHeight(key)
    return ns.db.categoryHeights[key] or 0
end

function ns.ShouldHideNativeIcon(key)
    local saved = ns.db.hideNativeIcons[key]
    if saved ~= nil then return saved end
    return key == "herb"
end

function ns.GetNativeIconSummary()
    local hidden = 0
    for _, category in ipairs(ns.categories) do
        if ns.ShouldHideNativeIcon(category.key) then hidden = hidden + 1 end
    end
    if hidden == 0 then return "Off" end
    if hidden == #ns.categories then return "On" end
    return "Mixed"
end

local loggedIn, inWorld, currentCategory, currentAnchor, currentPlateUnit
local layoutRegion, layoutPoint, layoutOffset
local recheckAfter, pendingRefresh, unplated
local quietMailbox, quietPlate

local function plateToken(plate)
    local unit = plate.unitToken
    if plate.GetUnit then unit = plate:GetUnit() end
    if not (issecretvalue and issecretvalue(unit)) and type(unit) == "string"
        and unit:match("^nameplate%d+$") then return unit end
end

local function clearMarker(silenceMail, plate)
    currentCategory, currentAnchor, currentPlateUnit = nil, nil, nil
    layoutRegion, layoutPoint, layoutOffset = nil, nil, nil
    recheckAfter = nil
    quietMailbox, quietPlate = silenceMail, silenceMail and plate
    if quietMailbox then
        if plate then
            local ok, unit = pcall(plateToken, plate)
            if ok then currentPlateUnit = unit end
        end
        ns.UpdateNativeIcon("mail", plate, true)
    else
        ns.RestoreNativeIcon()
    end
    marker:Hide()
    marker:ClearAllPoints()
end

local function clearInteraction(recheck, silenceMail, plate)
    clearMarker(silenceMail, plate)
    recheckAfter = recheck
    ns.SetInteractionPlateWanted(false)
end

-- Nameplates are pooled, and some plates or their anchors can be inaccessible.
-- A screen cue always says "Nearby"; it never claims to be the object's position.
local function raiseOver(frame)
    local strata, level = frame:GetFrameStrata(), frame:GetFrameLevel()
    if issecretvalue and (issecretvalue(strata) or issecretvalue(level)) then return end
    if type(strata) == "string" and type(level) == "number" then
        marker:SetFrameStrata(strata)
        marker:SetFrameLevel(level + 1)
    end
end

local function attachToPlate(plate, category)
    if plate.IsForbidden and plate:IsForbidden() then return false end
    if not plate:IsVisible() then return false end
    local unit = plateToken(plate)
    local region, from, to, offset = ns.MarkerPlacement(plate, category, marker, ns.GetIconSize(category), ns.GetIconHeight(category))
    if region ~= layoutRegion or from ~= layoutPoint or offset ~= layoutOffset then
        marker:ClearAllPoints()
        marker:SetPoint(from, region, to, 0, offset)
        pcall(raiseOver, region == plate and plate or region:GetParent())
        layoutRegion, layoutPoint, layoutOffset = region, from, offset
    end
    return true, unit
end

local function syncNativeIcon()
    if currentAnchor and marker:IsVisible() then
        ns.UpdateNativeIcon(currentCategory, currentAnchor, ns.ShouldHideNativeIcon(currentCategory))
    else
        ns.RestoreNativeIcon()
    end
end

-- Follow WoW's minimap signal. A missing or unreadable signal is never
-- evidence of new mail. Inbox counts can be stale away from a mailbox.
local function canShow(key)
    if not ns.db.categories[key] then return false end
    if key ~= "mail" then return true end
    if type(HasNewMail) ~= "function" then return false end
    local ok, value = pcall(HasNewMail)
    if not ok or (issecretvalue and issecretvalue(value)) then return false end
    return value == true or value == 1
end

-- A borrowed plate can be the only source of a category. Releasing it must
-- not turn a disabled chest back into a hand and request the plate again.
-- Capture the fallback *before* requesting a plate. While it is visible even
-- the softinteract tooltip can carry information that vanishes on release.
local function markerCategory()
    local key, plate, name, _, guid = ns.Detect()
    if unplated and ns.TargetIdentity() ~= unplated.identity then unplated = nil end
    if unplated and unplated.hidden then
        -- A mail notification can change without the target changing. Use
        -- the identified mailbox directly while its plate is released.
        if unplated.hidden == "mail" and not plate and key == unplated.key and name == unplated.name then
            return "mail", nil, guid, name, canShow("mail")
        elseif ns.db.categories[unplated.hidden] then
            unplated.hidden = nil
        elseif not plate and key == unplated.key and name == unplated.name then
            return unplated.hidden
        elseif key and key ~= unplated.hidden then
            unplated = nil
        end
    end
    local visible = canShow(key)
    if not plate and key and visible then
        unplated = {key=key, name=name, identity=ns.TargetIdentity()}
    elseif plate and key and key ~= "interact" and not visible then
        if not unplated then
            local fallback, _, fallbackName = ns.Detect(true)
            if fallback and fallback ~= key then
                unplated = {key=fallback, name=fallbackName, identity=ns.TargetIdentity()}
            end
        end
        if unplated and not unplated.hidden and key ~= unplated.key then
            unplated.hidden, unplated.released = key, GetTime()
        end
    end
    return key, plate, guid, name, visible
end

local function updateMarker()
    if not loggedIn or not inWorld or not ns.db.enabled or InCombatLockdown() then
        unplated = nil
        clearInteraction()
        return
    end
    local key, plate, guid, name, visible = markerCategory()
    ns.ObserveMarkerSound(key, guid, name)
    -- The selected object's name, tooltip or loot status can change without
    -- its GUID changing. Keep checking just this target, even if filtered.
    local interval = key == "interact" and 0.30 or key == "loot" and 0.50 or 1.50
    if not labels[key] or not visible then
        clearInteraction(key and interval, key == "mail" and ns.db.categories.mail, plate)
        return
    end
    quietMailbox, quietPlate = nil, nil
    local anchor, plateUnit
    if plate then
        local succeeded, attached, unit = pcall(attachToPlate, plate, key)
        if succeeded and attached then anchor, plateUnit = plate, unit end
    end
    if not anchor then
        layoutRegion, layoutPoint, layoutOffset = nil, nil, nil
        marker:ClearAllPoints()
        marker:SetFrameStrata("MEDIUM")
        marker:SetFrameLevel(2)
        marker:SetPoint("CENTER", UIParent, "CENTER", 0, -106)
        nearby:SetText("Nearby  ·  " .. labels[key])
        nearby:Show()
    else
        nearby:Hide()
    end
    recheckAfter = anchor and interval or math.min(interval, 0.5)
    if key ~= currentCategory then icon:SetTexture(ns.IconPath(key)) end
    currentCategory, currentAnchor, currentPlateUnit = key, anchor, plateUnit
    local size = ns.GetIconSize(key)
    marker:SetSize(size, size)
    marker:SetAlpha(ns.db.opacity / 100)
    marker:Show()
    syncNativeIcon()
    -- A living NPC never reaches this point. Borrow the shared interaction
    -- plate only for a world object or a lootable corpse with its marker on.
    ns.SetInteractionPlateWanted(true)
end

-- Quest events can settle on the next frame or after a journal data load.
-- Reclassify the object already in front of the player after the cache changes.
function ns.RefreshInteractionMarker()
    if unplated and unplated.hidden == "quest" then unplated = nil end
    updateMarker()
end

-- Object type, quest information and an anchor can arrive on different frames.
local retryTimes = { 0.05, 0.15, 0.35, 0.75 }
local age, nextRetry, probeAge, lastIdentity = 0, nil, 0, false
local layoutAge, classificationAge = 0, 0
local function beginTarget()
    pendingRefresh = nil
    age, nextRetry, layoutAge, classificationAge = 0, 1, 0, 0
    updateMarker()
end

local function watchTarget(_, elapsed)
    probeAge = probeAge + elapsed
    if probeAge >= 0.10 then
        probeAge = 0
        local identity = ns.TargetIdentity()
        if identity ~= lastIdentity then
            lastIdentity = identity
            beginTarget()
            return
        end
    end
    if pendingRefresh then
        pendingRefresh = nil
        classificationAge = 0
        updateMarker()
        return
    end
    if nextRetry then
        age = age + elapsed
        if age >= retryTimes[nextRetry] then
            repeat
                nextRetry = nextRetry + 1
            until not retryTimes[nextRetry] or retryTimes[nextRetry] > age
            if not retryTimes[nextRetry] then nextRetry = nil end
            updateMarker()
        end
    else
        if recheckAfter then
            classificationAge = classificationAge + elapsed
            if classificationAge >= recheckAfter then
                classificationAge = 0
                updateMarker()
                return
            end
        end
        if not currentAnchor and not quietMailbox then return end
        -- A nameplate addon can reveal or move the name after the initial
        -- interaction has settled. Only inspect the currently attached plate.
        layoutAge = layoutAge + elapsed
        if layoutAge >= 0.20 then
            layoutAge = 0
            if quietMailbox then
                ns.UpdateNativeIcon("mail", quietPlate, true)
                return
            end
            local ok, attached = pcall(attachToPlate, currentAnchor, currentCategory)
            if ok and attached then syncNativeIcon() else updateMarker() end
        end
    end
end

local function refreshTarget()
    if not loggedIn or not inWorld or not ns.db.enabled or InCombatLockdown() then
        events:SetScript("OnUpdate", nil)
        unplated = nil
        clearInteraction()
        return
    end
    probeAge, lastIdentity = 0, ns.TargetIdentity()
    events:SetScript("OnUpdate", watchTarget)
    beginTarget()
end

local function updateSettings()
    updateMarker()
    ns.RefreshQuestPlates()
    if ns.RefreshPanel then ns.RefreshPanel() end
end

local warned = false
local function checkInteraction()
    local off = ns.InteractionDisabled()
    if off and not warned and loggedIn and inWorld and not InCombatLockdown() then
        print("|cffd7b875Forever Glimmer|r  Interaction targeting is off. Object markers may be missing. Type /fglow and click Repair Interaction Settings.")
        warned = true
    elseif not off then
        warned = false
    end
    if ns.RefreshInteractionWarning then ns.RefreshInteractionWarning() end
end

function ns.SetEnabled(enabled)
    ns.db.enabled = enabled == true
    ns.SetInteractionEnabled(ns.db.enabled)
    checkInteraction()
    refreshTarget()
    ns.RefreshQuestPlates()
    if ns.RefreshPanel then ns.RefreshPanel() end
end

function ns.CycleIconStyle(key)
    if not labels[key] then return end
    local style = ns.db.iconStyles[key]
    ns.db.iconStyles[key] = not style and "Badge" or style == "Badge" and "Gem" or nil
    if currentCategory == key then icon:SetTexture(ns.IconPath(key)) end
    updateSettings()
end

function ns.SetCategory(key, enabled)
    if not labels[key] then return end
    ns.db.categories[key] = enabled == true
    updateSettings()
end

function ns.SetSize(size)
    ns.db.size = clamp(size, minimumSize, maximumSize, ns.db.size)
    updateSettings()
end

function ns.SetCategorySize(key, size)
    if not labels[key] then return end
    ns.db.categorySizes[key] = clamp(size, minimumSize, maximumSize, nil)
    updateSettings()
end

function ns.SetIconHeight(key, value)
    if not labels[key] then return end
    local height = clamp(value, -120, 120, 0)
    ns.db.categoryHeights[key] = height ~= 0 and height or nil
    updateSettings()
end

function ns.SetHideNativeIcon(key, hide)
    if not labels[key] or (hide ~= nil and type(hide) ~= "boolean") then return end
    ns.db.hideNativeIcons[key] = hide
    updateSettings()
end

function ns.SetAllHideNativeIcons(hide)
    if type(hide) ~= "boolean" then return end
    for _, category in ipairs(ns.categories) do
        ns.db.hideNativeIcons[category.key] = hide
    end
    updateSettings()
end

function ns.SetOpacity(opacity)
    ns.db.opacity = clamp(opacity, 20, 100, ns.db.opacity)
    updateSettings()
end

local function say(message)
    print("|cffd7b875Forever Glimmer|r  " .. message)
end

function ns.RepairFromPanel()
    local message, restored = ns.RepairInteraction()
    say(message)
    checkInteraction()
    if restored then refreshTarget() end
end

SLASH_FOREVERGLIMMER1 = "/fglow"
SLASH_FOREVERGLIMMER2 = "/foreverglimmer"
SlashCmdList.FOREVERGLIMMER = function(input)
    local command, value = (input or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if command == "" or command == "preview" then
        ns.OpenPanel()
    elseif command == "on" or command == "off" then
        ns.SetEnabled(command == "on")
        say(ns.db.enabled and "Markers on." or "Markers off.")
    elseif command == "size" and tonumber(value) then
        ns.SetSize(tonumber(value))
        say("Icon size " .. ns.db.size .. ".")
    elseif command == "size" then
        local key, setting = value:match("^(%a+)%s+(%S+)$")
        if labels[key] and (setting == "default" or tonumber(setting)) then
            ns.SetCategorySize(key, tonumber(setting))
            say(("%s size %d px%s."):format(labels[key], ns.GetIconSize(key),
                setting == "default" and " (using default)" or ""))
        else
            say("Use /fglow size 56, /fglow size loot 40, or /fglow size loot default.")
        end
    elseif command == "opacity" and tonumber(value) then
        ns.SetOpacity(tonumber(value))
        say("Icon opacity " .. ns.db.opacity .. "%.")
    elseif command == "volume" then
        if value ~= "" and not tonumber(value) then
            say("Use /fglow volume 60, or /fglow volume 0 to mute.")
            return
        end
        if value ~= "" then ns.SetSoundVolume(value) end
        say("Alert volume " .. ns.db.soundVolume .. "%.")
    elseif command == "inspect" then
        say(ns.InspectTarget())
    elseif command == "status" then
        local state = ns.db.enabled and "On" or "Off"
        local target = currentCategory and (labels[currentCategory] .. (currentAnchor and " (at object)" or " (nearby cue)")) or "no marker"
        say(("%s  |  %d px  |  %d%%  |  %s"):format(state, ns.GetIconSize(currentCategory), ns.db.opacity, target))
        local interaction, plate = ns.GetInteractionRanges()
        say(("Range settings in yards: interaction %s, object nameplates %s."):format(
            tostring(interaction or "unavailable"), tostring(plate or "unavailable")))
    else
        say("/fglow opens settings. Commands: preview, on, off, size 16-96, opacity 20-100, volume 0-100, status, inspect.")
    end
end

events:SetScript("OnEvent", function(self, event, unit)
    if event == "ADDON_LOADED" then
        if unit == addonName then
            initialize()
            self:UnregisterEvent("ADDON_LOADED")
        end
    elseif event == "PLAYER_LOGIN" then
        if not ns.db then initialize() end
        loggedIn, inWorld = true, true
        ns.RecoverNativeIcon()
        ns.SetInteractionEnabled(ns.db.enabled)
        ns.RegisterOptions()
        ns.RegisterMinimap()
        refreshTarget()
    elseif event == "CVAR_UPDATE" then
        if loggedIn and not (issecretvalue and issecretvalue(unit)) and type(unit) == "string"
            and unit:lower() == "softtargetinteract" then checkInteraction() end
    elseif event == "PLAYER_LOGOUT" then
        loggedIn, inWorld = false, false
        self:SetScript("OnUpdate", nil)
        clearMarker()
        ns.RestoreInteraction()
    elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_LEAVING_WORLD" then
        if event == "PLAYER_LEAVING_WORLD" then inWorld = false end
        unplated = nil
        self:SetScript("OnUpdate", nil)
        clearInteraction()
    elseif event == "PLAYER_REGEN_ENABLED" then
        ns.RecoverNativeIcon()
        ns.ApplyDeferredInteraction()
        checkInteraction()
        refreshTarget()
    elseif event == "PLAYER_ENTERING_WORLD" then
        inWorld = true
        checkInteraction()
        refreshTarget()
    elseif event == "PLAYER_SOFT_INTERACT_CHANGED" then
        -- Without a GUID two consecutive objects may look identical. Keep
        -- the suppression only through the plate write and its queued event.
        if unplated and type(unplated.identity) ~= "string" and unplated.hidden
            and GetTime() - unplated.released > 0.15 then unplated = nil end
        refreshTarget()
    elseif event == "NAME_PLATE_UNIT_ADDED" or event == "UNIT_NAME_UPDATE" then
        if (event == "UNIT_NAME_UPDATE" or not currentAnchor) and not pendingRefresh
            and loggedIn and inWorld and ns.db.enabled and not InCombatLockdown()
            and ns.IsInteractionUnit(unit) then pendingRefresh = true end
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        if not currentAnchor and not quietPlate then return end
        -- The old plate can be handed to another object on the same frame.
        if currentPlateUnit and not (issecretvalue and issecretvalue(unit)) and currentPlateUnit ~= unit then return end
        clearMarker(quietMailbox)
        -- During the removal event the old, pooled plate can still be resolvable.
        -- Recheck next frame after the client has released its association.
        age, nextRetry = 0, 1
    elseif event == "UPDATE_PENDING_MAIL" or event == "MAIL_SHOW"
        or event == "MAIL_INBOX_UPDATE" or event == "MAIL_CLOSED" then
        -- Coalesce inbox bursts and let the client finish updating its flag.
        if quietMailbox or currentCategory == "mail" then pendingRefresh = true end
    elseif event == "LOOT_CLOSED" and currentCategory == "loot" then
        beginTarget()
    elseif event == "QUEST_LOG_UPDATE" and currentCategory then
        -- Reconcile the live tooltip immediately. QuestPlates handles the
        -- coalesced journal scan and rechecks after the journal settles.
        updateMarker()
    end
end)

for _, event in ipairs({
    "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD",
    "PLAYER_LEAVING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "PLAYER_SOFT_INTERACT_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
    "UNIT_NAME_UPDATE", "QUEST_LOG_UPDATE", "LOOT_CLOSED", "CVAR_UPDATE",
    "UPDATE_PENDING_MAIL", "MAIL_SHOW", "MAIL_INBOX_UPDATE", "MAIL_CLOSED",
}) do
    events:RegisterEvent(event)
end
