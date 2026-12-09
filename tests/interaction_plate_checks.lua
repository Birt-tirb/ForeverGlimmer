local key = "SoftTargetNameplateInteract"
local count = 0
local function check(name, body)
    local ok, err = pcall(body)
    assert(ok, "interaction plates [" .. name .. "] " .. tostring(err))
    count = count + 1
end
local function target(options)
    QA.target(options)
    QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
end
local function writesSince(index)
    local matching = 0
    for i = index + 1, #QA.writes do
        if QA.writes[i][1]:lower() == key:lower() then matching = matching + 1 end
    end
    return matching
end
local function setting() return GetCVar(key) end
local function saved() return ForeverGlimmerDB.interactionCVars[key] end
local herb = {kind="object", id=1617, plate=false}
local vendor = {kind="creature",name="Town Vendor",plate=false}
local corpse = {kind="creature",dead=true,lootable=true,plate=false}

check("upgrade restores the old forced plate with an ordinary NPC nearby", function()
    QA.cv[key:lower()] = "1"
    QA.cv.nameplateshowfriends = "0"
    QA.cv.nameplateshowenemies = "1"
    ForeverGlimmerDB = {interactionCVars={[key]={before="0",applied="1"}}}
    QA.target(vendor)
    QA.fire("ADDON_LOADED","ForeverGlimmer")
    QA.fire("PLAYER_LOGIN")
    QA.fire("PLAYER_ENTERING_WORLD")
    assert(setting() == "0" and not saved())
    assert(not ForeverGlimmerMarker:IsVisible())
end)

check("missing plate bootstraps for a gatherable and releases immediately on a vendor", function()
    local start = #QA.writes
    target(herb)
    assert(setting()=="1" and saved().before=="0")
    QA.advance(1.5)
    target({kind="object",id=1731,plate=false})
    assert(setting()=="1" and writesSince(start)==1,"repeated probes and object swaps must not churn the setting")
    target(vendor)
    assert(setting()=="0" and not saved() and not ForeverGlimmerMarker:IsVisible())
    target({kind="player",plate=false})
    target({kind="creature",dead=true,lootable=false,plate=false})
    target(nil)
    assert(writesSince(start)==2,"ordinary NPCs, players, and unlootable corpses must not borrow a plate")
end)

check("a disabled category never requests a plate and enabled loot does", function()
    NS.SetCategory("herb",false)
    local start = #QA.writes
    target(herb); QA.advance(1.2)
    assert(setting()=="0" and writesSince(start)==0)
    NS.SetCategory("herb",true); assert(setting()=="1")
    NS.SetCategory("herb",false); assert(setting()=="0")
    target(corpse); assert(setting()=="1")
    NS.SetEnabled(false); assert(setting()=="0")
    target(vendor); NS.SetCategory("herb",true); NS.SetEnabled(true)
    assert(setting()=="0")
end)

check("a reused plate cannot turn a living vendor into the previous herb or corpse", function()
    local guid, object, dead, loot, same, friend = UnitGUID, UnitIsGameObject, UnitIsDead, CanLootUnit, UnitIsUnit, UnitIsFriend
    local oldGUID
    UnitIsUnit=function() return nil end
    UnitGUID=function(unit) if unit=="nameplate5" then return oldGUID end return guid(unit) end
    UnitIsGameObject=function(unit) return unit=="nameplate5" and oldGUID:match("^GameObject")~=nil or object(unit) end
    UnitIsDead=function(unit) return unit=="nameplate5" or dead(unit) end
    UnitIsFriend=function(_,unit) return unit=="softinteract" end
    CanLootUnit=function(id) if id==oldGUID then return true,true end return loot(id) end
    for _,previous in ipairs({"GameObject-0-1-99-123-1617-001","Creature-0-1-99-123-1001-002"}) do
        oldGUID=previous
        target({kind="creature",id=78901,name="Town Vendor"})
        QA.advance(.5)
        assert(NS.Detect()==nil and setting()=="0" and not ForeverGlimmerMarker:IsVisible(),previous)
    end
    UnitGUID, UnitIsGameObject, UnitIsDead, CanLootUnit, UnitIsUnit, UnitIsFriend = guid, object, dead, loot, same, friend
    target(nil)
end)

check("a second soft target during a plate write uses the newest target", function()
    local set = C_CVar.SetCVar
    local triggered = false
    C_CVar.SetCVar=function(name,value)
        local result=set(name,value)
        if name==key and tostring(value)=="1" and not triggered then
            triggered=true
            target(vendor)
        end
        return result
    end
    target(herb)
    C_CVar.SetCVar=set
    assert(triggered and setting()=="0" and not saved())
    assert(not ForeverGlimmerMarker:IsVisible(), "outer object update resurrected a stale herb")
end)

check("world transitions release the old object without enabling a plate for a new NPC", function()
    target(herb); assert(setting()=="1")
    QA.fire("PLAYER_LEAVING_WORLD"); assert(setting()=="0")
    QA.target(vendor); QA.fire("PLAYER_ENTERING_WORLD"); QA.advance(1.2)
    assert(setting()=="0" and not ForeverGlimmerMarker:IsVisible())
end)

check("combat transitions safely release a borrowed plate and never reacquire for a vendor", function()
    for _,writable in ipairs({true,false}) do
        C_CVar.GetCVarInfo=function(name)
            return GetCVar(name),"0",false,false,not writable,false,false
        end
        QA.combatWritablePlate=writable
        target(herb); assert(setting()=="1")
        local before=QA.blockedWrites
        QA.setCombat(true); QA.fire("PLAYER_REGEN_DISABLED"); target(vendor)
        if writable then assert(setting()=="0","explicitly writable plate should release in combat") end
        assert(before==QA.blockedWrites,"tried a protected combat write")
        QA.setCombat(false); QA.fire("PLAYER_REGEN_ENABLED")
        assert(setting()=="0" and not saved() and not ForeverGlimmerMarker:IsVisible())
    end
    QA.combatWritablePlate=nil; C_CVar.GetCVarInfo=nil
end)

check("a client-denied combat restore is retried once the fight ends", function()
    C_CVar.GetCVarInfo=function(name) return GetCVar(name),"0",false,false,false,false,false end
    QA.combatWritablePlate=true
    target(herb)
    QA.readOnly[key:lower()]=true
    QA.setCombat(true); QA.fire("PLAYER_REGEN_DISABLED"); target(vendor)
    assert(setting()=="1" and saved().before=="0","must retain the outstanding restoration")
    QA.readOnly[key:lower()]=nil; QA.setCombat(false); QA.fire("PLAYER_REGEN_ENABLED")
    assert(setting()=="0" and not saved() and not ForeverGlimmerMarker:IsVisible())
    QA.combatWritablePlate=nil; C_CVar.GetCVarInfo=nil
end)

check("a pre-existing enabled plate and the player's friendly/enemy preferences are preserved", function()
    SetCVar(key,"1")
    local start = #QA.writes
    target(herb); target(vendor); NS.SetEnabled(false)
    assert(setting()=="1" and writesSince(start)==0 and not saved())
    assert(GetCVar("nameplateShowFriends")=="0" and GetCVar("nameplateShowEnemies")=="1")
    SetCVar(key,"0"); NS.SetEnabled(true)
end)

check("changing a plate owned by Glimmer yields to the player on subsequent targets", function()
    target(herb); assert(setting()=="1")
    SetCVar(key,"0")
    target(vendor); target(herb); QA.advance(1.2)
    assert(setting()=="0" and saved()==false)
    QA.fire("PLAYER_LOGOUT")
    assert(setting()=="0")
end)
return count
