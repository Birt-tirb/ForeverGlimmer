local _, ns = ...

-- World-object interaction and its plate are independent of friend/enemy targeting.
local interactionRange = "SoftTargetInteractRange"
local objectPlateRange = "nameplateGameObjectMaxDistance"
local settings = {
    { name = "SoftTargetInteract", value = "3" },
    { name = "SoftTargetIconGameObject", value = "1" },
    { name = "SoftTargetNameplateInteract", value = "1" },
    { name = interactionRange, value = "60", minimum = true },
    { name = objectPlateRange, value = "60", minimum = true },
    { name = "SoftTargetInteractOnlyInRange", value = "0" },
    { name = "SoftTargetInteractRangeIsHard", value = "0" },
    { name = "SoftTargetInteractArc", value = "2" },
}

local requested, deferred, clearOverrides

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
    if not set then return nil end
    local ok = pcall(set, name, value)
    if ok then return readSetting(name) end
end

local function applySetting(setting, current)
    if sameValue(current, setting.value) then return current end
    if setting.minimum and (tonumber(current) or 0) > tonumber(setting.value) then return current end
    local applied = writeSetting(setting.name, setting.value)
    -- A limited build may accept 15 when asked for 60. Own and restore the
    -- value actually written. A rejected or ignored write creates no record.
    if applied and not sameValue(current, applied) then return applied end
end

local function reconcile()
    if InCombatLockdown and InCombatLockdown() then
        deferred = true
        return
    end
    deferred = false
    if type(ForeverGlimmerDB) ~= "table" then return end
    if type(ForeverGlimmerDB.interactionCVars) ~= "table" then
        ForeverGlimmerDB.interactionCVars = {}
    end
    local records = ForeverGlimmerDB.interactionCVars

    for _, setting in ipairs(settings) do
        local name = setting.name
        local record = records[name]
        if record ~= false and (type(record) ~= "table" or
            type(record.before) ~= "string" or type(record.applied) ~= "string") then
            record = nil
            records[name] = nil
        end
        local current = readSetting(name)
        if record and current and not sameValue(current, record.applied) then
            -- The player or another addon took ownership. Keep yielding across reloads.
            record = false
            records[name] = false
        end

        if requested then
            if record == nil and current then
                local applied = applySetting(setting, current)
                if applied then
                    records[name] = { before = current, applied = applied }
                end
            end
        elseif record and current then
            if sameValue(current, record.before) then
                records[name] = nil
            else
                local restored = writeSetting(name, record.before)
                if sameValue(restored, record.before) then
                    records[name] = nil
                elseif restored then
                    record.applied = restored
                end
            end
        elseif record == false and clearOverrides then
            records[name] = nil
        end
    end
end

-- Called after the SavedVariables table is ready, and when the user toggles markers.
function ns.SetInteractionEnabled(enabled)
    enabled = enabled == true
    if requested == enabled and not deferred then return end
    requested = enabled
    clearOverrides = not enabled
    reconcile()
end

-- Combat can defer a toggle. Only the last requested state needs applying.
function ns.ApplyDeferredInteraction()
    if deferred then reconcile() end
end

-- Called on PLAYER_LOGOUT (also fired on /reload). If the client still has a
-- combat lock, the saved originals carry over to the next login.
function ns.RestoreInteraction()
    requested = false
    clearOverrides = false
    reconcile()
end
