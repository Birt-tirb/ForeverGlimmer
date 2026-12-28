local _, ns = ...

-- World-object interaction and its plate are independent of friend/enemy targeting.
local interactionRange = "SoftTargetInteractRange"
local objectPlateRange = "nameplateGameObjectMaxDistance"
local interactPlate = { name = "SoftTargetNameplateInteract", value = "1" }
local targeting = { name = "SoftTargetInteract", value = "3" }
local settings = {
    targeting,
    { name = "SoftTargetIconGameObject", value = "1" },
    { name = interactionRange, value = "60", minimum = true },
    { name = objectPlateRange, value = "60", minimum = true },
    { name = "SoftTargetInteractOnlyInRange", value = "0" },
    { name = "SoftTargetInteractRangeIsHard", value = "0" },
    { name = "SoftTargetInteractArc", value = "2" },
}

local requested, deferred, clearOverrides
local plateWanted, reconcilingPlate, deferredPlate = false, false, false

local function readSetting(name)
    local get = C_CVar and C_CVar.GetCVar or GetCVar
    if not get then return nil end
    local ok, value = pcall(get, name)
    if not ok or (issecretvalue and issecretvalue(value)) then return nil end
    if type(value) == "string" or type(value) == "number" then
        return tostring(value)
    end
end

-- These are the client's configuration values. Individual objects can be
-- reported at shorter distances even when the client accepts the full request.
function ns.GetInteractionRanges()
    local interaction, plate = readSetting(interactionRange), readSetting(objectPlateRange)
    return tonumber(interaction), tonumber(plate)
end

local function sameValue(a, b)
    if a == b then return true end
    local number = tonumber(a)
    return number ~= nil and number == tonumber(b)
end

local function writeSetting(name, value)
    local set = C_CVar and C_CVar.SetCVar or SetCVar
    if not set then return end
    local ok, result = pcall(set, name, value)
    if not ok or (not (issecretvalue and issecretvalue(result)) and result == false) then return end
    -- One immediate retry also catches a client-clamped value when the first
    -- read is temporarily unavailable. The second return distinguishes a
    -- successful but unreadable write from a rejected one.
    return readSetting(name) or readSetting(name), true
end

local function applySetting(records, setting, current)
    local record = {before = current, applied = current}
    records[setting.name] = record
    if sameValue(current, setting.value) then return end
    if setting.minimum and (tonumber(current) or 0) > tonumber(setting.value) then return end
    -- Save the original before writing. If both reads fail, reclaim the
    -- setting only when a later read matches the exact value we requested.
    record.applied = setting.value
    local applied, accepted = writeSetting(setting.name, setting.value)
    if not accepted or sameValue(current, applied) then
        records[setting.name] = nil
    elseif applied then
        record.applied = applied
    end
end

local function savedSettings()
    if type(ForeverGlimmerDB) ~= "table" then return end
    if type(ForeverGlimmerDB.interactionCVars) ~= "table" then
        ForeverGlimmerDB.interactionCVars = {}
    end
    return ForeverGlimmerDB.interactionCVars
end

function ns.InteractionDisabled()
    return requested == true and tonumber(readSetting(targeting.name)) == 0
end

function ns.RepairInteraction()
    if InCombatLockdown() then return "Leave combat before repairing interaction targeting." end
    if not ns.InteractionDisabled() then return "Interaction targeting is no longer off. Nothing changed." end
    local records = savedSettings()
    if not records then return "Settings unavailable. Try again after login." end
    -- Explicit consent applies only to targeting. Preserve other overrides.
    applySetting(records, targeting, "0")
    if not sameValue(readSetting(targeting.name), targeting.value) then
        return "Could not verify the repair. Check Enable Interact Key in WoW settings."
    end
    return "Interaction targeting restored.", true
end

local function reconcileSetting(records, setting, wanted)
    local name = setting.name
    local record = records[name]
    if record ~= false and (type(record) ~= "table" or
        type(record.before) ~= "string" or type(record.applied) ~= "string") then
        record = nil
        records[name] = nil
    end
    local current = readSetting(name)
    if record and current and record.restoring and sameValue(current, record.before) then
        -- A previously unreadable restoration succeeded.
        record, records[name] = nil, nil
    end
    if record and current and not sameValue(current, record.applied) then
        -- The player or another addon took ownership. Keep yielding across reloads.
        record = false
        records[name] = false
    end

    if wanted then
        if record == nil and current then applySetting(records, setting, current) end
    elseif record and current then
        if sameValue(current, record.before) then
            records[name] = nil
        else
            local restored, accepted = writeSetting(name, record.before)
            if sameValue(restored, record.before) then
                records[name] = nil
            elseif restored and not sameValue(restored, record.applied) then
                records[name] = false
            else
                record.restoring = accepted and not restored or nil
            end
        end
    elseif record == false and clearOverrides then
        records[name] = nil
    end
    return not wanted and type(records[name]) == "table"
end

-- One delayed retry per failed release. Keep the guard up during the
-- callback so a permanently locked setting never starts a polling loop.
local retryScheduled
local function retryOnce()
    if retryScheduled or not C_Timer or not C_Timer.After then return end
    retryScheduled = true
    C_Timer.After(0.25, function()
        ns.ApplyDeferredInteraction()
        retryScheduled = false
    end)
end

local function reconcile()
    if InCombatLockdown and InCombatLockdown() then
        deferred = true
        return
    end
    deferred = false
    local records = savedSettings()
    if records then
        for _, setting in ipairs(settings) do
            if reconcileSetting(records, setting, requested) then deferred = true end
        end
        if deferred then retryOnce() end
    end
end

local function canRestorePlateInCombat()
    local info = C_CVar and C_CVar.GetCVarInfo or GetCVarInfo
    if not info then return false end
    local ok, _, _, _, _, locked, secure, readOnly = pcall(info, interactPlate.name)
    if not ok or (issecretvalue and (issecretvalue(locked) or issecretvalue(secure) or issecretvalue(readOnly))) then
        return false
    end
    return locked == false and secure == false and readOnly == false
end

local function reconcilePlate()
    local records = savedSettings()
    if not records or reconcilingPlate then return end
    reconcilingPlate = true
    -- Allow one synchronous target change. If writing the plate repeatedly
    -- reverses the request, release it and wait for the next external update.
    for pass = 1, 3 do
        if pass == 3 then plateWanted = false end
        local wanted = requested and plateWanted
        local combat = InCombatLockdown and InCombatLockdown()
        deferredPlate = false
        if combat and (wanted or (records[interactPlate.name] and not canRestorePlateInCombat())) then
            deferredPlate = true
            break
        end
        deferredPlate = reconcileSetting(records, interactPlate, wanted)
        if deferredPlate and not combat then retryOnce() end
        if pass == 3 then plateWanted = false end
        if wanted == (requested and plateWanted) then break end
    end
    reconcilingPlate = false
end

function ns.SetInteractionPlateWanted(wanted)
    wanted = wanted == true
    if plateWanted == wanted then return end
    plateWanted = wanted
    reconcilePlate()
end

-- Called after the SavedVariables table is ready, and when the user toggles markers.
function ns.SetInteractionEnabled(enabled)
    enabled = enabled == true
    if requested == enabled and not deferred and not deferredPlate then return end
    requested = enabled
    clearOverrides = not enabled
    if not enabled then plateWanted = false end
    -- On startup this also returns any still-owned, always-on value from 0.2.5.
    reconcilePlate()
    reconcile()
end

-- Combat can defer a toggle. Only the last requested state needs applying.
function ns.ApplyDeferredInteraction()
    if deferred then reconcile() end
    if deferredPlate then reconcilePlate() end
end

-- Called on PLAYER_LOGOUT (also fired on /reload). If the client still has a
-- combat lock, the saved originals carry over to the next login.
function ns.RestoreInteraction()
    requested = false
    plateWanted = false
    clearOverrides = false
    reconcilePlate()
    reconcile()
end
