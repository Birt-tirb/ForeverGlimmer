local count = 0
local marker = ForeverGlimmerMarker
local function check(name, body)
    local ok, err = pcall(body)
    assert(ok, name .. ": " .. tostring(err))
    count = count + 1
end
local function selectTarget(world)
    local plate = QA.target(world)
    QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
    return plate
end
local function visible(key)
    return marker:IsVisible() and marker.children[1]:GetTexture() == NS.IconPath(key)
end
QA.fire("ADDON_LOADED", "ForeverGlimmer")
QA.fire("PLAYER_LOGIN")
QA.advance(2)

check("idle plate bursts do not cause full plate scans", function()
    local scans, original = 0, C_NamePlate.GetNamePlates
    C_NamePlate.GetNamePlates = function()
        scans = scans + 1
        return original()
    end
    for i = 1, 40 do
        QA.fire("NAME_PLATE_UNIT_ADDED", "nameplate"..i)
        QA.fire("UNIT_NAME_UPDATE", "nameplate"..i)
        QA.fire("NAME_PLATE_UNIT_REMOVED", "nameplate"..i)
    end
    QA.advance(2)
    C_NamePlate.GetNamePlates = original
    assert(scans == 0, "scanned all plates "..scans.." times")
end)

local setting = "SoftTargetNameplateInteract"
local function enabled() return GetCVar(setting) == "1" end
for _, mode in ipairs({"event", "synchronous", "anonymous", "both", "mail"}) do
    check("filtered plate-only object settles with "..mode.." events", function()
        selectTarget(nil)
        local key = mode == "mail" and "mail" or "treasure"
        local function setVisible(show)
            if mode == "mail" then
                QA.newMail = show
                QA.fire("UPDATE_PENDING_MAIL")
            else
                NS.SetCategory(key, show)
            end
        end
        setVisible(false)
        local plate = QA.target({kind="object",id=93001,cursor="cursor_interact_32"})
        local find, all = C_NamePlate.GetNamePlateForUnit, C_NamePlate.GetNamePlates
        local get, set, guid = C_TooltipInfo.GetUnit, C_CVar.SetCVar, UnitGUID
        C_NamePlate.GetNamePlateForUnit = function() if enabled() then return plate end end
        C_NamePlate.GetNamePlates = function() return enabled() and {plate} or {} end
        C_TooltipInfo.GetUnit = function(unit)
            if mode ~= "anonymous" and (unit == "nameplate5" or mode == "both") and enabled() then
                return {lines={{type=0, leftText=mode == "mail" and "Mailbox" or "Dented Chest"}}}
            end
        end
        if mode == "anonymous" then
            UnitGUID = function(unit)
                if unit == "nameplate5" and enabled() then return "GameObject-0-1-99-123-626752-001" end
            end
        end
        local writes = 0
        C_CVar.SetCVar = function(k,v)
            local before = enabled()
            local result = set(k,v)
            if k == setting and enabled() ~= before then
                writes = writes + 1
                if writes <= 20 then
                    if mode == "event" then
                        local event = enabled() and "NAME_PLATE_UNIT_ADDED" or "NAME_PLATE_UNIT_REMOVED"
                        C_Timer.After(0, function() QA.fire(event, "nameplate5") end)
                    elseif mode == "both" then
                        C_Timer.After(0, function() QA.fire("PLAYER_SOFT_INTERACT_CHANGED") end)
                    else
                        QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
                    end
                end
            end
            return result
        end
        QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
        QA.advance(6)
        assert(writes == 2 and not enabled() and not marker:IsVisible(), "plate writes "..writes)
        setVisible(true)
        QA.advance(1)
        assert(visible(key) and enabled() and writes == 3)
        setVisible(false)
        QA.advance(1)
        assert(not enabled() and not marker:IsVisible() and writes == 4)
        C_NamePlate.GetNamePlateForUnit, C_NamePlate.GetNamePlates = find, all
        C_TooltipInfo.GetUnit, C_CVar.SetCVar = get, set
        selectTarget({kind="object",id=93002,plate=false})
        assert(visible("interact") and enabled(), "suppression leaked to the next target")
        UnitGUID = guid
        NS.SetCategory("treasure", true)
    end)
end

for _, event in ipairs({true, false}) do
    check("delayed corpse loot clears with LOOT_CLOSED "..tostring(event), function()
        local corpse = {kind="creature",dead=true,lootable=true}
        selectTarget(corpse)
        QA.advance(2)
        assert(visible("loot") and enabled())
        if event then QA.fire("LOOT_CLOSED") end
        QA.advance(.2)
        corpse.lootable = false
        QA.advance(.8)
        assert(not marker:IsVisible() and not enabled())
    end)
end

check("late mailbox names replace the hand and use independent marker settings", function()
    QA.newMail = true
    local box = {kind="object",id=93003,cursor="cursor_interact_32"}
    selectTarget(box)
    QA.advance(2)
    assert(visible("interact"))
    box.name = "Mailbox"
    QA.advance(.5)
    assert(visible("mail"))
    QA.command("size mail 42")
    assert(marker:GetWidth() == 42 and NS.GetIconSize("interact") == NS.db.size)
    NS.SetCategory("mail", false)
    QA.advance(2)
    assert(not marker:IsVisible() and not enabled())
    selectTarget({kind="object",name="Lever"})
    assert(visible("interact"))
    NS.SetCategory("mail", true)
    NS.SetCategory("interact", false)
    selectTarget({kind="object",id=659816})
    assert(visible("mail") and marker:GetWidth() == 42)
    NS.SetCategory("interact", true)
end)

-- A reused plate can already refer to the new target while its texture
-- still belongs to the previous interaction.
local function selectWithPlateIcon(id, atlas, cursor)
    local plate = QA.target({kind="object", id=id, cursor=cursor or "cursor_interact_32"})
    plate.UnitFrame.SoftTargetFrame.Icon:SetAtlas(atlas)
    QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
    return plate
end
for _, example in ipairs({
    {626718, "cursor_mail_32"},
    {626752, "cursor_mine_32"},
    {74447, "crosshair_gatherherbs_32"},
}) do
    check("known treasure ignores leftover "..example[2].." without a gathering alert", function()
        local savedSound, plays = PlaySoundFile, 0
        PlaySoundFile = function() plays = plays + 1 end
        QA.newMail = false
        QA.fire("UPDATE_PENDING_MAIL")
        local plate = selectWithPlateIcon(example[1], example[2])
        local immediate = visible("treasure")
        QA.advance(2)
        PlaySoundFile = savedSound
        assert(immediate and visible("treasure"), "expected treasure, got "..tostring(NS.Detect()))
        assert(plays == 0, "unexpected gathering sound")
        plate.UnitFrame.SoftTargetFrame.Icon:SetAtlas("cursor_interact_32")
        QA.advance(2)
        assert(visible("treasure"))
    end)
end
check("a quest icon on a known chest still takes priority", function()
    selectWithPlateIcon(626718, "cursor_questinteract_32")
    assert(visible("quest"))
end)
check("the game can still signal gathering directly on an ambiguous template", function()
    selectWithPlateIcon(74447, "cursor_mail_32", "cursor_mine_32")
    assert(visible("ore"))
end)
check("an unknown object can still use a plate-only gathering icon", function()
    selectWithPlateIcon(9999999, "cursor_gatherherbs_32")
    assert(visible("herb"))
end)
check("turning off Treasure keeps a known chest with a stale icon hidden", function()
    NS.SetCategory("treasure", false)
    selectWithPlateIcon(626752, "cursor_mine_32")
    QA.advance(2)
    assert(not marker:IsVisible())
    NS.SetCategory("treasure", true)
    assert(visible("treasure"))
end)
check("settled treasure reattaches to the same plate after a temporary hide", function()
    local plate = selectTarget({kind="object", id=626718})
    QA.advance(2)
    plate:Hide()
    QA.advance(.6)
    assert(visible("treasure") and select(2,marker:GetPoint()) == UIParent)
    plate:Show()
    QA.advance(.7)
    assert(visible("treasure") and select(2,marker:GetPoint()) == plate.UnitFrame.SoftTargetFrame.Icon)
end)
return count
