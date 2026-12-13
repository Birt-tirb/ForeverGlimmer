local _, ns = ...
local felixQuest = 3361
-- GameObject templates, in journal objective order for A Refugee's Quandary.
-- The items inside these containers have different IDs.
local felixSlots = { 148499, 178084, 178085 }
local felixNames = {
    ["felix's box"] = 148499,
    ["felix's chest"] = 178084,
    ["felix's bucket of bolts"] = 178085,
}
local isFelix = { [148499] = true, [178084] = true, [178085] = true }
local pickups, felixState, felixLocalNames = {}, {}, {}

local function restricted(value)
    return (issecretvalue and issecretvalue(value))
        or (type(value) == "table" and issecrettable and issecrettable(value))
end

local function read(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn, ...)
    if ok and not restricted(value) then return value end
end

-- A generic caption can't establish that the selected box is a quest box.
local generic = {
    box=true, chest=true, crate=true, barrel=true, bucket=true, sack=true, bag=true,
    container=true, door=true, lever=true, button=true, switch=true, object=true,
    interact=true, open=true, loot=true, use=true, unknown=true,
}

local function plain(value)
    if restricted(value) or type(value) ~= "string" then return end
    return value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        :gsub("|H.-|h%[?(.-)%]?|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", "")
        :gsub("’", "'"):gsub("‘", "'"):gsub(" ", " "):gsub("%s+", " ")
        :match("^%s*(.-)%s*$"):lower()
end

function ns.QuestObjectCaptionKey(value)
    local key = plain(value)
    if key and key ~= "" and not generic[key] and not key:match("^[%p%d%s]+$") then return key end
end

local function objectiveLabel(value)
    local label = plain(value)
    if not label then return end
    label = label:gsub("^%-%s*", "")
    local have, need, name = label:match("^(%d+)%s*/%s*(%d+)%s*[:%-]?%s*(.*)$")
    if not name then
        name, have, need = label:match("^(.-)%s*:?%s*(%d+)%s*/%s*(%d+)%s*$")
    end
    return ns.QuestObjectCaptionKey(name or label), tonumber(have), tonumber(need)
end

local function isPickup(obj)
    if restricted(obj.type) or restricted(obj.objectiveType) then return false end
    local kind = obj.type
    if kind ~= nil then return kind == "item" or kind == "object" end
    local types = Enum and Enum.QuestObjectiveType or {}
    return obj.objectiveType == (types.Item or 1) or obj.objectiveType == (types.GameObject or 2)
end

local function remaining(obj, textHave, textNeed)
    if restricted(obj.finished) or restricted(obj.numFulfilled) or restricted(obj.numRequired) then return end
    if obj.finished == true then return false end
    local have, need = obj.numFulfilled, obj.numRequired
    if type(have) == "number" and type(need) == "number" and need > 0 then return have < need end
    if textHave and textNeed and textNeed > 0 then return textHave < textNeed end
    if obj.finished == false then return true end
end

function ns.ResetQuestObjects()
    pickups, felixState, felixLocalNames = {}, {}, {}
end

-- Called during the journal scan shared with the NPC quest markers. Only
-- names of unfinished collection/object objectives can add a world marker.
function ns.CacheQuestObjects(info, objectives)
    for index, obj in ipairs(objectives) do
        if not restricted(obj) and type(obj) == "table" and isPickup(obj) then
            local key, have, need = objectiveLabel(obj.text)
            local needed = remaining(obj, have, need)
            -- Keep finished objectives too. The same item can still be
            -- needed by a second quest, so a caption alone cannot veto it.
            if key and needed ~= nil then
                local states = pickups[key] or {}
                pickups[key] = states
                states[info.questID] = states[info.questID] or needed
            end
            if info.questID == felixQuest then
                local source = felixNames[key] or felixSlots[index]
                if source then
                    felixState[source] = needed
                    if key then felixLocalNames[key] = source end
                end
            end
        end
    end
end

local function full(have, need)
    return type(have) == "number" and type(need) == "number" and need > 0 and have >= need
end

-- A tooltip may finish before the journal, or lag behind it. Remember the
-- combined result for this object only, without modifying the journal cache.
function ns.NotePickupRow(hints, questID, line)
    if restricted(line.completed) or restricted(line.numFulfilled) or restricted(line.numRequired)
        or restricted(line.leftText) or restricted(line.rightText) then return end
    local key, have, need = objectiveLabel(line.leftText)
    local _, rightHave, rightNeed = objectiveLabel(line.rightText)
    local done = line.completed == true or full(line.numFulfilled, line.numRequired)
        or full(have, need) or full(rightHave, rightNeed)
    local states = pickups[key]
    if states and not questID then
        local first = next(states)
        if not next(states, first) then questID = first end
    end
    if states and states[questID] ~= nil then
        hints.pickupRows = hints.pickupRows or {}
        local rows = hints.pickupRows[states] or {}
        hints.pickupRows[states] = rows
        rows[questID] = rows[questID] ~= false and states[questID] and not done
    elseif not done then
        -- Clients without journal data still provide useful quest rows.
        hints.quest = true
        if questID then
            hints.openQuests = hints.openQuests or {}
            hints.openQuests[questID] = true
        end
    end
end

local function felixResult(source)
    local state = felixState[source]
    if state ~= nil then return state, true end
    local log = C_QuestLog
    if log and (read(log.IsOnQuest, felixQuest) == false or read(log.IsComplete, felixQuest) == true
        or read(log.IsFailed, felixQuest) == true) then return false, true end
    return false, false
end

-- The second result only vetoes stale client quest hints for a positively
-- identified pickup whose individual objective or quest has a known state.
function ns.MatchQuestObject(id, hints, ...)
    if not restricted(id) and isFelix[id] then return felixResult(id) end
    -- A container may have a different name from the item inside it.
    if hints.pickupRows then
        for _, rows in pairs(hints.pickupRows) do
            for _, needed in pairs(rows) do
                if needed then return true, true end
            end
        end
    end
    local resolved = false
    for index = 1, select("#", ...) do
        local key = ns.QuestObjectCaptionKey(select(index, ...))
        if key then
            local source = felixNames[key] or felixLocalNames[key]
            if source then return felixResult(source) end
            local states = pickups[key]
            if states then
                resolved = true
                local rows = hints.pickupRows and hints.pickupRows[states]
                for questID, needed in pairs(states) do
                    if needed and (not rows or rows[questID] ~= false) then return true, true end
                end
                -- Finishing a pickup does not invalidate a different quest's
                -- explicit interaction objective on the same object.
                if hints.openQuests then
                    for questID in pairs(hints.openQuests) do
                        if states[questID] == nil then return true, true end
                    end
                end
            end
        end
    end
    return false, resolved
end
