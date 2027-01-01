local _, ns = ...
local events = CreateFrame("Frame")
local units, unusedMarkers = {}, {}
local markerCount, elapsedLayout = 0, 0
local inWorld, enabled, journalQueued = false, false, false
local journalDirty = false

local function public(value)
    if issecretvalue and issecretvalue(value) then return nil end
    if type(value) == "table" and issecrettable and issecrettable(value) then return nil end
    return value
end

local function nameplateToken(value)
    value = public(value)
    if type(value) == "string" and value:match("^nameplate%d+$") then return value end
end

local function plateToken(plate)
    if not public(plate) or public(plate:IsForbidden()) ~= false then return end
    local unit = nameplateToken(plate.GetUnit and plate:GetUnit()) or nameplateToken(plate.unitToken)
        or nameplateToken(plate.namePlateUnitToken)
    if unit then return unit end
    local frame = public(plate.UnitFrame)
    if frame and public(frame:IsForbidden()) == false then return nameplateToken(frame.unit) end
end

local function currentPlate(unit)
    local plate = public(C_NamePlate.GetNamePlateForUnit(unit))
    if not plate or public(plate:IsForbidden()) ~= false or public(plate:IsVisible()) ~= true then return end
    local assigned = plateToken(plate)
    if not assigned or assigned == unit then return plate end
end

local function acquireMarker()
    local marker = table.remove(unusedMarkers)
    if marker then return marker end
    markerCount = markerCount + 1
    marker = CreateFrame("Frame", "ForeverGlimmerQuestKillMarker" .. markerCount, UIParent)
    marker:Hide()
    marker:EnableMouse(false)
    marker:SetFrameStrata("MEDIUM")
    local image = marker:CreateTexture(nil, "ARTWORK")
    image:SetAllPoints()
    marker.image = image
    return marker
end

local function release(entry)
    if entry.marker then
        entry.marker:Hide()
        entry.marker:ClearAllPoints()
        unusedMarkers[#unusedMarkers + 1] = entry.marker
        entry.marker, entry.region, entry.plate = nil, nil, nil
    end
end

local function position(entry, plate)
    local marker = entry.marker
    local style = ns.db.iconStyles.quest or "Original"
    if marker.style ~= style then
        marker.image:SetTexture(ns.IconPath("quest"))
        marker.style = style
    end
    local size = ns.GetIconSize("quest")
    local region, from, to, offset = ns.MarkerPlacement(plate, "questkill", marker, size, ns.GetIconHeight("quest"))
    if not region then return false end
    if region ~= entry.region or from ~= entry.from or to ~= entry.to or offset ~= entry.offset then
        marker:ClearAllPoints()
        marker:SetPoint(from, region, to, 0, offset)
        entry.region, entry.from, entry.to, entry.offset = region, from, to, offset
    end
    if marker:GetWidth() ~= size then marker:SetSize(size, size) end
    local alpha = ns.db.opacity / 100
    if marker:GetAlpha() ~= alpha then marker:SetAlpha(alpha) end
    if not marker:IsShown() then marker:Show() end
    return true
end

local function classify(unit, entry)
    entry.recheck = nil
    local ok, plate = pcall(currentPlate, unit)
    if ok and plate then
        local matched, isKill, eligible = pcall(ns.IsQuestKillUnit, unit)
        if matched and eligible and not InCombatLockdown() then entry.recheck = 1.5 end
        if matched and public(isKill) == true then
            entry.plate = plate
            entry.marker = entry.marker or acquireMarker()
            local placed, shown = pcall(position, entry, plate)
            if placed and shown then return end
        end
    end
    release(entry)
end

local function isAlive(unit)
    local ok, dead = pcall(UnitIsDeadOrGhost or UnitIsDead, unit)
    return ok and public(dead) == false
end

local function layoutTick(self, elapsed)
    elapsedLayout = elapsedLayout + elapsed
    if elapsedLayout < 0.20 then return end
    local dt = elapsedLayout
    elapsedLayout = 0
    local work = false
    local first, second
    for unit, entry in pairs(units) do
        if entry.retry then
            -- Names, tooltips and the nameplate itself can arrive after ADDED.
            entry.retry = entry.retry - dt
            if entry.retry <= 0 then
                entry.retry = entry.firstRetry and 0.85 or nil
                entry.firstRetry = nil
                classify(unit, entry)
            end
        elseif entry.marker then
            local ok, plate = pcall(currentPlate, unit)
            if not ok or plate ~= entry.plate or not isAlive(unit) then
                release(entry)
            else
                -- Anchoring follows movement automatically. Recheck label/bar
                -- clearance as other UI changes, without reading quest tooltips.
                local placed, shown = pcall(position, entry, plate)
                if not placed or not shown then release(entry) end
            end
        end
        -- A mob's item progress can change without another plate or journal
        -- event. Revisit the two most overdue NPCs per tick, even if they
        -- have no marker yet. A crowded pull can't starve later entries.
        if entry.recheck and not entry.retry then
            entry.recheck = entry.recheck - dt
            if entry.recheck <= 0 then
                if not first or entry.recheck < units[first].recheck then
                    second, first = first, unit
                elseif not second or entry.recheck < units[second].recheck then
                    second = unit
                end
            end
        end
        if entry.retry or entry.marker or entry.recheck then work = true end
    end
    if first and not InCombatLockdown() then
        classify(first, units[first])
        if second then classify(second, units[second]) end
    end
    if not work then self:SetScript("OnUpdate", nil) end
end

local function refreshUnit(unit, entry)
    classify(unit, entry)
    entry.retry, entry.firstRetry = 0.25, true
    events:SetScript("OnUpdate", layoutTick)
end

local function clearMarkers()
    events:SetScript("OnUpdate", nil)
    for _, entry in pairs(units) do
        release(entry)
        entry.retry, entry.firstRetry, entry.recheck = nil, nil, nil
    end
end

local function configured()
    return inWorld and ns.db ~= nil and ns.db.enabled and ns.db.categories.quest and ns.HasQuestKills()
end

local function refreshAll()
    enabled = configured()
    if not enabled then
        clearMarkers()
        return
    end
    if C_NamePlate and C_NamePlate.GetNamePlates then
        local ok, plates = pcall(C_NamePlate.GetNamePlates)
        if ok and type(public(plates)) == "table" then
            for _, plate in ipairs(plates) do
                local read, unit = pcall(plateToken, plate)
                if read and unit then units[unit] = units[unit] or {} end
            end
        end
    end
    for unit, entry in pairs(units) do refreshUnit(unit, entry) end
end

local function refreshJournal()
    journalQueued = false
    if not inWorld or not ns.db then return end
    journalDirty = not ns.db.enabled
    if journalDirty then return end
    ns.RefreshQuestKills()
    ns.RefreshInteractionMarker()
    refreshAll()
end

function ns.QueueQuestRefresh()
    if not inWorld or journalQueued then return end
    if not ns.db or not ns.db.enabled then
        journalDirty = true
        return
    end
    journalQueued = true
    C_Timer.After(0, refreshJournal)
end

-- Settings changes such as dragging the size slider can occur every frame.
-- Only an enable transition needs to rediscover and reclassify nearby NPCs.
function ns.RefreshQuestPlates()
    if journalDirty and inWorld and ns.db and ns.db.enabled then
        refreshJournal()
    elseif configured() ~= enabled then
        refreshAll()
    elseif enabled then
        for _, entry in pairs(units) do
            if entry.marker then
                local ok, shown = pcall(position, entry, entry.plate)
                if not ok or not shown then release(entry) end
            end
        end
    end
end

events:SetScript("OnEvent", function(_, event, unit, success)
    if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        inWorld = true
        refreshJournal()
    elseif event == "PLAYER_LEAVING_WORLD" or event == "PLAYER_LOGOUT" then
        inWorld, enabled = false, false
        clearMarkers()
        units = {}
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        unit = nameplateToken(unit)
        if unit and units[unit] then
            release(units[unit])
            units[unit] = nil
        end
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        unit = nameplateToken(unit)
        if not inWorld or not unit then return end
        local entry = units[unit] or {}
        units[unit] = entry
        release(entry)
        if enabled then refreshUnit(unit, entry) end
    elseif event == "UNIT_HEALTH" or event == "UNIT_FLAGS" or event == "UNIT_NAME_UPDATE"
        or event == "UNIT_FACTION" then
        unit = nameplateToken(unit)
        local entry = unit and units[unit]
        if not enabled or not entry then return end
        if event == "UNIT_HEALTH" then
            -- Health events are frequent. Only a life-state transition can
            -- change whether the quest marker applies.
            if not isAlive(unit) then
                release(entry)
                entry.recheck = nil
                entry.wasDead = true
            elseif entry.wasDead then
                entry.wasDead = nil
                refreshUnit(unit, entry)
            end
        else
            refreshUnit(unit, entry)
        end
    elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        if inWorld then refreshAll() end
    elseif inWorld and not journalQueued then
        if event == "QUEST_DATA_LOAD_RESULT" and
            (public(success) ~= true or not ns.QuestKillDataPending(public(unit))) then return end
        ns.QueueQuestRefresh()
    end
end)

for _, event in ipairs({
    "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT",
    "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UNIT_HEALTH", "UNIT_FLAGS",
    "UNIT_NAME_UPDATE", "UNIT_FACTION", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "QUEST_WATCH_UPDATE",
    "QUEST_DATA_LOAD_RESULT",
}) do
    events:RegisterEvent(event)
end
