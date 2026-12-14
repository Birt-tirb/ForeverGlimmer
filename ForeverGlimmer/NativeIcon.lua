local _, ns = ...
local worldtextSize = "SoftTargetWorldtextSize"
local activePlate, activeCategory, checkedWorldtext, checkedTexture, wantedWorldtext
local worldtextEdited, sharedWorldtext
local suppressed = {}

local function public(value)
    if issecretvalue and issecretvalue(value) then return end
    if type(value) == "table" and issecrettable and issecrettable(value) then return end
    return value
end

local function accessible(region)
    if not public(region) then return false end
    if not region.IsForbidden then return true end
    return public(region:IsForbidden()) == false
end

local function readSetting(name)
    local get = C_CVar and C_CVar.GetCVar or GetCVar
    if not get then return end
    local ok, value = pcall(get, name)
    if ok and public(value) and tonumber(value) then return tostring(value) end
end

local function writeWorldtext(value)
    local set = C_CVar and C_CVar.SetCVar or SetCVar
    if set then pcall(set, worldtextSize, value) end
    return readSetting(worldtextSize)
end

local function canRestoreWorldtextInCombat()
    local info = C_CVar and C_CVar.GetCVarInfo or GetCVarInfo
    if not info then return false end
    local ok, _, _, _, _, locked, secure, readOnly = pcall(info, worldtextSize)
    return ok and public(locked) == false and public(secure) == false and public(readOnly) == false
end

-- World text has one size for all soft targets. Keep it visible if a
-- different friend or enemy also has a native icon to display.
local function otherSoftIcon(unit, setting)
    local enabled = readSetting(setting)
    if not enabled or tonumber(enabled) == 0 or not UnitExists then return false end
    local ok, exists = pcall(UnitExists, unit)
    if not ok or public(exists) ~= true then return false end
    if not UnitIsUnit then return true end
    local resolved, same = pcall(UnitIsUnit, unit, "softinteract")
    return not resolved or public(same) ~= true
end

local function restoreWorldtext(db, original)
    local restored = writeWorldtext(original)
    if tonumber(restored) == tonumber(original) then
        db.nativeWorldtextOriginal, db.nativeWorldtextApplied = nil, nil
    elseif restored then
        db.nativeWorldtextApplied = restored
    end
end

-- Only the size of the engine-drawn glyph is borrowed. The game can keep
-- reporting the object's plate and the herb/ore cursor while its size is 0.
local function updateWorldtext(replace)
    local db = ns.db
    if not db then return end
    local original = db.nativeWorldtextOriginal
    if original ~= nil and (type(original) ~= "string" or not tonumber(original)) then
        db.nativeWorldtextOriginal = nil
        original = nil
    end
    if not original then db.nativeWorldtextApplied = nil end
    if not original and (not replace or checkedWorldtext or worldtextEdited) then return end
    local current = readSetting(worldtextSize)
    if not current then return end
    if original then
        checkedWorldtext = true
        local applied = tonumber(db.nativeWorldtextApplied) or 0
        if tonumber(current) ~= applied then
            -- A changed setting belongs to the player or another addon.
            worldtextEdited = true
            db.nativeWorldtextOriginal, db.nativeWorldtextApplied = nil, nil
        elseif not replace or applied ~= 0 then
            restoreWorldtext(db, original)
        end
    elseif replace then
        checkedWorldtext = true
        if sharedWorldtext and tonumber(sharedWorldtext) ~= tonumber(current) then
            worldtextEdited = true
            return
        end
        if tonumber(current) == 0 then return end
        -- Record first so even an unavailable readback can be recovered.
        db.nativeWorldtextOriginal = current
        local applied = writeWorldtext("0")
        if applied and tonumber(applied) ~= 0 then
            if tonumber(applied) == tonumber(current) then
                db.nativeWorldtextOriginal = nil
            else
                -- A client can clamp a requested size. Return the partial
                -- write to its original size and retain it if recovery fails.
                db.nativeWorldtextApplied = applied
                restoreWorldtext(db, current)
            end
        end
    end
end

local function getTexture(plate)
    if not accessible(plate) then return end
    local frame = plate.UnitFrame
    if not accessible(frame) then return end
    local softFrame = frame.SoftTargetFrame
    if not accessible(softFrame) then return end
    local icon = softFrame.Icon
    if accessible(icon) and icon.GetAlpha and icon.SetAlpha then return icon, frame, softFrame end
end

local function usableAlpha(icon)
    local alpha = public(icon:GetAlpha())
    if type(alpha) == "number" and alpha >= 0 and alpha <= 1 then return alpha end
end

local function canRestoreRegion(region, combat)
    if not accessible(region) then return false end
    return not combat or (region.IsProtected and public(region:IsProtected()) == false)
end

local function releaseTexture(icon, record, combat)
    if not canRestoreRegion(record.plate, combat) or not canRestoreRegion(record.frame, combat)
        or not canRestoreRegion(record.softFrame, combat) or not canRestoreRegion(icon, combat) then return end
    local current = usableAlpha(icon)
    if current == nil then return end
    if current == 0 then
        icon:SetAlpha(record.original)
        if usableAlpha(icon) ~= record.original then return end
    end
    suppressed[icon] = nil
end

local function releaseExcept(keep, combat)
    for icon, record in pairs(suppressed) do
        if icon ~= keep then pcall(releaseTexture, icon, record, combat) end
    end
end

local function suppressTexture(icon, plate, frame, softFrame)
    local alpha = usableAlpha(icon)
    if alpha == nil then return end
    if suppressed[icon] then
        if alpha ~= 0 then suppressed[icon] = nil end
        checkedTexture = icon
    elseif checkedTexture ~= icon then
        checkedTexture = icon
        if alpha == 0 then return end
        suppressed[icon] = { plate = plate, frame = frame, softFrame = softFrame, original = alpha }
        -- Keep the region shown: detection can still read its native cursor
        -- and placement can still use its center as the marker anchor.
        icon:SetAlpha(0)
        local applied = usableAlpha(icon)
        if applied and applied ~= 0 then suppressed[icon] = nil end
    end
end

function ns.IsSuppressedNativeIcon(icon)
    return public(icon) ~= nil and suppressed[icon] ~= nil
end

-- Also called after login or combat to finish a pending restoration.
function ns.RestoreNativeIcon()
    activePlate, activeCategory, checkedWorldtext, checkedTexture, wantedWorldtext = nil, nil, nil, nil, nil
    local combat = InCombatLockdown and InCombatLockdown()
    releaseExcept(nil, combat)
    if not combat or (ns.db and ns.db.nativeWorldtextOriginal and canRestoreWorldtextInCombat()) then
        updateWorldtext(false)
    end
    worldtextEdited, sharedWorldtext = nil, nil
end

ns.RecoverNativeIcon = ns.RestoreNativeIcon

function ns.UpdateNativeIcon(category, plate, shouldHide)
    local ok, allowed = pcall(accessible, plate)
    -- A quiet mailbox releases its nameplate. The engine can still draw
    -- its world glyph, so retain the shared-target checks even without one.
    local mailWithoutPlate = category == "mail" and plate == nil
    if not shouldHide or not category or not ok or (not allowed and not mailWithoutPlate)
        or (InCombatLockdown and InCombatLockdown()) then
        ns.RestoreNativeIcon()
        return
    end
    if activePlate ~= plate or activeCategory ~= category then
        activePlate, activeCategory = plate, category
        checkedWorldtext, checkedTexture, worldtextEdited, sharedWorldtext = false, nil, nil, nil
    end
    local found, icon, frame, softFrame = pcall(getTexture, plate)
    if not found then icon = nil end
    releaseExcept(icon)
    if icon then pcall(suppressTexture, icon, plate, frame, softFrame) end
    local replaceWorldtext = not otherSoftIcon("softenemy", "SoftTargetIconEnemy")
        and not otherSoftIcon("softfriend", "SoftTargetIconFriend")
    local changed = wantedWorldtext ~= replaceWorldtext
    if changed then wantedWorldtext, checkedWorldtext = replaceWorldtext, false end
    updateWorldtext(replaceWorldtext)
    if changed and not replaceWorldtext then sharedWorldtext = readSetting(worldtextSize) end
end
