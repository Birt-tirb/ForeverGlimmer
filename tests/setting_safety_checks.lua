-- Isolate failures of individual CVar calls from the normal client mocks.
local count = 0
local plate, range, interact = "SoftTargetNameplateInteract", "SoftTargetInteractRange", "SoftTargetInteract"
local get, set = C_CVar.GetCVar, C_CVar.SetCVar
local function check(name, body)
    local ok, err = pcall(body)
    C_CVar.GetCVar, C_CVar.SetCVar = get, set
    assert(ok, "setting recovery [" .. name .. "] " .. tostring(err))
    count = count + 1
end
local function loseReadback(key, number)
    local remaining = 0
    C_CVar.SetCVar = function(name, value)
        local result = set(name, value)
        if key == name and result then
            remaining = number
            C_CVar.SetCVar = set
        end
        return result
    end
    C_CVar.GetCVar = function(name)
        if name == key and remaining > 0 then
            remaining = remaining - 1
            return nil
        end
        return get(name)
    end
end
local function target(object)
    QA.target(object)
    QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
end
local herb = {kind="object", id=1617, plate=false}
local vendor = {kind="creature", name="Town Vendor", plate=false}

QA.fire("ADDON_LOADED", "ForeverGlimmer")
QA.fire("PLAYER_LOGIN")
for _, action in ipairs({"vendor", "off", "logout"}) do
    check("unreadable plate acquisition followed by " .. action, function()
        loseReadback(plate, 2)
        target(herb)
        assert(get(plate) == "1" and ForeverGlimmerDB.interactionCVars[plate].before == "0")
        if action == "vendor" then target(vendor)
        elseif action == "off" then QA.command("off")
        else QA.fire("PLAYER_LOGOUT") end
        assert(get(plate) == "0" and not ForeverGlimmerDB.interactionCVars[plate])
        if action == "off" then target(nil); QA.command("on") end
    end)
end

-- The remaining checks exercise the settings module without an active target.
check("client clamp and transient read failure", function()
    QA.limits[range:lower()] = 15
    loseReadback(range, 1)
    NS.SetInteractionEnabled(true)
    assert(get(range) == "15")
    NS.SetInteractionEnabled(false)
    assert(get(range) == "10")
    QA.limits[range:lower()] = nil
end)
check("unreadable interaction change", function()
    loseReadback(interact, 2)
    NS.SetInteractionEnabled(true)
    assert(get(interact) == "3")
    NS.RestoreInteraction()
    assert(get(interact) == "0")
end)
check("external changes while readback is missing", function()
    loseReadback(range, 2)
    NS.SetInteractionEnabled(true)
    set(range, "31")
    NS.RestoreInteraction()
    assert(get(range) == "31" and ForeverGlimmerDB.interactionCVars[range] == false)
    NS.SetInteractionEnabled(true)
    assert(get(range) == "31")
    NS.SetInteractionEnabled(false)
    set(range, "10")
end)
check("a missing readback while restoring does not prevent a new acquisition", function()
    NS.SetInteractionEnabled(true)
    NS.SetInteractionPlateWanted(true)
    loseReadback(plate, 2)
    NS.SetInteractionPlateWanted(false)
    assert(get(plate) == "0")
    NS.SetInteractionPlateWanted(true)
    QA.advance(1)
    assert(get(plate) == "1")
    NS.SetInteractionPlateWanted(false)
    assert(get(plate) == "0")
end)
check("denied release retries after the setting becomes writable", function()
    NS.SetInteractionPlateWanted(true)
    QA.readOnly[plate:lower()] = true
    QA.readOnly[range:lower()] = true
    NS.SetInteractionEnabled(false)
    assert(get(plate) == "1" and get(range) == "60")
    QA.readOnly[plate:lower()] = nil
    QA.readOnly[range:lower()] = nil
    QA.advance(1)
    assert(get(plate) == "0" and get(range) == "10")
end)
check("permanent denial does not start a polling loop", function()
    NS.SetInteractionEnabled(true)
    NS.SetInteractionPlateWanted(true)
    QA.readOnly[plate:lower()] = true
    local start = #QA.writes
    NS.SetInteractionPlateWanted(false)
    QA.advance(10)
    assert(#QA.writes == start + 2 and get(plate) == "1")
    QA.readOnly[plate:lower()] = nil
    NS.SetInteractionEnabled(false)
    assert(get(plate) == "0")
end)
for _, initial in ipairs({false, true}) do
    check("reentrant plate writes starting at " .. tostring(initial), function()
        NS.SetInteractionEnabled(true)
        NS.SetInteractionPlateWanted(initial)
        local attempts = 0
        C_CVar.SetCVar = function(name, value)
            local result = set(name, value)
            if name == plate then
                attempts = attempts + 1
                if attempts < 10 then NS.SetInteractionPlateWanted(value == "0") end
            end
            return result
        end
        NS.SetInteractionPlateWanted(not initial)
        QA.advance(1)
        assert(attempts >= 2 and attempts <= 3 and get(plate) == "0")
        assert(not ForeverGlimmerDB.interactionCVars[plate])
    end)
end
return count
