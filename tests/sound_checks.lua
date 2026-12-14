-- Exercise the actual marker and settings paths in one simulated session.
local count, played = 0, {}
local function check(name, body)
    local ok, err = pcall(body)
    assert(ok, name .. ": " .. tostring(err))
    count = count + 1
end
local function selectTarget(info)
    local plate = QA.target(info)
    QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
    return plate
end
local function click(button)
    assert(button:IsVisible() and button:IsEnabled())
    button:GetScript("OnClick")(button)
end
local function expect(key, value)
    local entry = played[#played]
    assert(entry and entry.path == "Interface\\AddOns\\ForeverGlimmer\\Sounds\\" .. key .. "-" .. value .. ".ogg")
    assert(entry.channel == "SFX")
end
local function record(path, channel)
    table.insert(played, {path = path, channel = channel})
    return true, #played
end
PlaySoundFile = record
ForeverGlimmerDB = {sizeRevision=2, size=64, opacity=70, categoryHeights={ore=10}}
QA.fire("ADDON_LOADED", "ForeverGlimmer")
QA.fire("PLAYER_LOGIN")
QA.fire("PLAYER_ENTERING_WORLD")
QA.advance(1)
local db = ForeverGlimmerDB
local herb = {kind="object",id=1617}
local copper = {kind="object",id=1731}
check("existing profiles get sound controls without changing icon settings", function()
    assert(db.size == 64 and db.opacity == 70 and db.categoryHeights.ore == 10)
    assert(db.soundVolume == 60 and db.sounds.herb and db.sounds.ore and #played == 0)
end)
check("herb alerts once despite plate, journal, layout and target events", function()
    local plate = selectTarget(herb)
    expect("herb",60)
    QA.fire("NAME_PLATE_UNIT_ADDED","nameplate5")
    QA.fire("QUEST_LOG_UPDATE")
    QA.fire("UNIT_NAME_UPDATE","softinteract")
    QA.fire("PLAYER_SOFT_INTERACT_CHANGED")
    QA.advance(15)
    plate:Hide()
    QA.advance(1)
    plate:Show()
    QA.advance(1)
    assert(#played == 1)
end)
check("nearby ore alerts before plate arrives and a quick return stays quiet", function()
    selectTarget({kind="object",id=1731,plate=false})
    expect("ore",60)
    selectTarget(copper)
    selectTarget(nil)
    selectTarget(herb)
    selectTarget(copper)
    assert(#played == 2)
end)
check("two different spawns with the same template both alert", function()
    local original = UnitGUID
    UnitGUID = function(u)
        local id = original(u)
        if id then return id:gsub("001$", "002") end
    end
    selectTarget(copper)
    assert(#played == 3)
    UnitGUID = original
end)
check("a fresh approach after the repeat delay alerts again", function()
    selectTarget(nil)
    QA.advance(9)
    selectTarget(copper)
    QA.advance(10)
    assert(#played == 4)
end)
check("late gathering evidence upgrades an ordinary hand once", function()
    local plant = {kind="object",id=99001,cursor="cursor_interact_32"}
    selectTarget(plant)
    QA.advance(2)
    assert(#played == 4)
    plant.lines = {{type=0,leftText="Unknown plant"},{type=0,leftText="Requires Herbalism (15)"}}
    QA.advance(3)
    assert(#played == 5)
    expect("herb",60)
end)
check("a missing or late GUID does not repeat an alert", function()
    local original = UnitGUID
    UnitGUID = function() return {_mockSecret=true} end
    selectTarget({kind="object",id=1732,name="Tin Vein"})
    QA.advance(2)
    UnitGUID = original
    QA.advance(3)
    assert(#played == 6)
    expect("ore",60)
end)
check("other markers and quest-priority objects are silent", function()
    for _, info in ipairs({{kind="object",id=626718},{kind="object",id=35591},
        {kind="object",id=1618,quest=true},{kind="creature",dead=true,lootable=true},
        {kind="creature"},{kind="object",name="Lever"}}) do
        selectTarget(info)
        QA.advance(1)
    end
    assert(#played == 6)
end)
check("slider and size edits never preview automatically or write sound CVars", function()
    QA.command("")
    local slider = ForeverGlimmerVolumeSlider
    local low, high = slider:GetMinMaxValues()
    assert(slider:IsVisible() and low==0 and high==100 and slider.step==10)
    local writes = #QA.writes
    for value=0,100,10 do slider:SetValue(value); assert(db.soundVolume==value) end
    click(ForeverGlimmerSize_ore)
    assert(slider:IsVisible() and ForeverGlimmerHeightSlider:IsVisible())
    ForeverGlimmerSizeSlider:SetValue(82)
    assert(#QA.writes==writes and #played==6)
end)
check("preview buttons choose every requested file at the selected volume", function()
    local writes = #QA.writes
    for level=10,100,10 do
        ForeverGlimmerVolumeSlider:SetValue(level)
        click(ForeverGlimmerTest_herb)
        expect("herb",level)
        click(ForeverGlimmerTest_ore)
        expect("ore",level)
    end
    assert(#played==26 and #QA.writes==writes)
end)
check("Herb and Ore sound toggles are independent of icons and each other", function()
    click(ForeverGlimmerSound_herb)
    assert(not db.sounds.herb and db.sounds.ore and db.categories.herb)
    selectTarget({kind="object",id=1618})
    assert(ForeverGlimmerMarker:IsVisible() and #played==26)
    click(ForeverGlimmerSound_herb)
    QA.advance(2)
    selectTarget({kind="object",id=1733})
    assert(#played==27)
    expect("ore",100)
    click(ForeverGlimmerSound_ore)
    selectTarget({kind="object",id=1734})
    assert(#played==27 and db.sounds.herb and not db.sounds.ore)
    click(ForeverGlimmerTest_ore)
    assert(#played==28)
    click(ForeverGlimmerSound_ore)
end)
check("zero mutes both alerts and explicit previews", function()
    QA.command("volume 0")
    assert(not ForeverGlimmerTest_herb:IsEnabled() and not ForeverGlimmerTest_ore:IsEnabled())
    NS.PreviewSound("herb")
    selectTarget({kind="object",id=1619})
    selectTarget({kind="object",id=1735})
    QA.command("volume 42")
    QA.advance(2)
    assert(#played==28 and db.soundVolume==40 and ForeverGlimmerVolumeSlider:GetValue()==40)
end)
check("invalid settings and slash arguments are safe", function()
    QA.command("volume")
    QA.command("volume loud")
    assert(db.soundVolume==40)
    QA.command("volume 120")
    assert(db.soundVolume==100)
    QA.command("volume -30")
    assert(db.soundVolume==0)
    QA.command("volume 60")
    NS.PreviewSound("quest")
    local broken={soundVolume="loud",sounds=true}
    NS.InitSounds(broken)
    assert(broken.soundVolume==60 and broken.sounds.herb and broken.sounds.ore and #played==28)
end)
check("disabled category, combat and disabled addon block automatic sounds", function()
    NS.SetCategory("herb",false)
    selectTarget({kind="object",id=1620})
    NS.SetCategory("herb",true)
    QA.setCombat(true)
    QA.fire("PLAYER_REGEN_DISABLED")
    selectTarget({kind="object",id=2040})
    QA.advance(2)
    selectTarget(nil)
    QA.setCombat(false)
    QA.fire("PLAYER_REGEN_ENABLED")
    QA.command("off")
    selectTarget({kind="object",id=1621})
    QA.advance(3)
    assert(#played==28)
    selectTarget(nil)
    QA.command("on")
end)
check("missing or failing sound API leaves the marker working", function()
    PlaySoundFile = nil
    selectTarget({kind="object",id=1622})
    assert(ForeverGlimmerMarker:IsVisible())
    PlaySoundFile = function() error("audio unavailable") end
    selectTarget({kind="object",id=2047})
    assert(ForeverGlimmerMarker:IsVisible() and #played==28)
    PlaySoundFile = record
end)
return count
