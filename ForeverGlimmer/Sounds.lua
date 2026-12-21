local addonName, ns = ...
local folder = "Interface\\AddOns\\" .. addonName .. "\\Sounds\\"
local defaultVolume, repeatDelay = 60, 8
local soundKeys = {herb = true, ore = true, treasure = true}
local activeKey, activeGUID, activeName
local recent = {}

local function volumeStep(value)
    value = tonumber(value)
    if not value or value ~= value then return defaultVolume end
    return math.max(0, math.min(100, math.floor(value / 10 + .5) * 10))
end

function ns.InitSounds(db)
    db.soundVolume = volumeStep(db.soundVolume)
    if type(db.sounds) ~= "table" then db.sounds = {} end
    db.sounds.herb = db.sounds.herb ~= false
    db.sounds.ore = db.sounds.ore ~= false
    db.sounds.treasure = db.sounds.treasure == true
end

function ns.SetSoundVolume(value)
    ns.db.soundVolume = volumeStep(value)
    ns.RefreshPanel()
end

function ns.SetSoundEnabled(key, enabled)
    if not soundKeys[key] then return end
    ns.db.sounds[key] = enabled == true
    ns.RefreshPanel()
end

-- The selected recording controls Glimmer's volume. Never change a shared
-- WoW audio setting. Player-initiated tests honour mute and bypass deduplication.
local function play(key)
    local volume = ns.db.soundVolume
    if volume == 0 or type(PlaySoundFile) ~= "function" then return end
    pcall(PlaySoundFile, folder .. key .. "-" .. volume .. ".ogg", "SFX")
end

function ns.PreviewSound(key)
    if soundKeys[key] then play(key) end
end

-- Called from marker detection, including delayed classifications. A stable
-- GUID distinguishes two nearby spawns of the same herb. If identity arrives
-- late or briefly disappears, treat it as the same ongoing sighting.
function ns.ObserveMarkerSound(key, guid, name)
    if not soundKeys[key] and key ~= "quest" then
        activeKey, activeGUID, activeName = nil, nil, nil
        return
    end
    -- Completing an objective can turn the current quest marker back into
    -- a treasure marker. That is still the same sighting.
    local same = key == activeKey or (key == "treasure" and activeKey == "quest")
    if guid and activeGUID then
        same = same and guid == activeGUID
    elseif name and activeName then
        same = same and name == activeName
    end
    if same then
        guid = guid or activeGUID
        name = name or activeName
    end
    activeKey, activeGUID, activeName = key, guid, name
    if key == "quest" then return end
    local now = GetTime()
    local identity = guid or (name and key .. "/" .. name or key)
    local previous = recent[identity]
    if not same then
        for id, lastSeen in pairs(recent) do
            if now - lastSeen >= repeatDelay then recent[id] = nil end
        end
    end
    -- Remember muted sightings too. Changing settings or losing the plate
    -- briefly should not play a sound for a node already in front of us.
    recent[identity] = now
    if same or (previous and now - previous < repeatDelay) then return end
    if ns.db.enabled and ns.db.categories[key] and ns.db.sounds[key] then play(key) end
end
