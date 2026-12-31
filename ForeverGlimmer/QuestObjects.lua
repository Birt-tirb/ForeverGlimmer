local _, ns = ...
local catchingWind, windstone = 92840, 697118
local felixQuest = 3361
local warmthQuest, fallenLog = 99159, 694934
local stoutQuest, shimmerBasket = 315, 276
-- GameObject templates in journal objective order, not inventory item IDs.
-- A Fallen Log provides Mostly Dry Firewood (286339) in Finding Warmth.
ns.PickupSources = {
    [catchingWind] = { windstone },
    [felixQuest] = { 148499, 178084, 178085 },
    [warmthQuest] = { fallenLog },
    [stoutQuest] = { shimmerBasket },
}
local sourceQuest = {}
for questID, sources in pairs(ns.PickupSources) do
    for _, source in ipairs(sources) do sourceQuest[source] = questID end
end
local felixNames = {
    ["felix's box"] = 148499,
    ["felix's chest"] = 178084,
    ["felix's bucket of bolts"] = 178085,
}
local pickups, sourceState, felixLocalNames = {}, {}, {}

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

local function pickupKind(obj)
    if restricted(obj.type) or restricted(obj.objectiveType) then return false end
    local kind = obj.type
    if kind ~= nil then
        if kind == "item" or kind == "object" then return kind end
        return
    end
    local types = Enum and Enum.QuestObjectiveType or {}
    if obj.objectiveType == (types.Item or 1) then return "item" end
    if obj.objectiveType == (types.GameObject or 2) then return "object" end
end

local function remaining(obj, textHave, textNeed)
    if restricted(obj.finished) or restricted(obj.numFulfilled) or restricted(obj.numRequired) then return end
    if obj.finished == true then return false end
    local have, need = obj.numFulfilled, obj.numRequired
    if type(have) == "number" and type(need) == "number" and need > 0 then return have < need end
    if textHave and textNeed and textNeed > 0 then return textHave < textNeed end
    if obj.finished == false then return true end
end

local activeSources = {}
function ns.ResetQuestObjects()
    activeSources = {}
    pickups, sourceState, felixLocalNames = {}, {}, {}
end

-- Share the NPC journal scan. Cache both item names and known world sources.
function ns.CacheQuestObjects(info, objectives)
    local sources = ns.PickupSources[info.questID]
    -- Hand-checked exceptions take precedence over imported slot ordering.
    local slots = not sources and ns.QuestSources and ns.QuestSources[info.questID]
    for index, obj in ipairs(objectives) do
        local kind = not restricted(obj) and type(obj) == "table" and pickupKind(obj)
        -- Catching Wind grants monster credit for using a formation.
        if info.questID == catchingWind and index == 1 and not restricted(obj)
            and type(obj) == "table" and not restricted(obj.type) and not restricted(obj.objectiveType)
            and not restricted(obj.numRequired) and obj.numRequired == 6 then
            kind = "object"
        end
        if kind then
            local key, have, need = objectiveLabel(obj.text)
            local needed = remaining(obj, have, need)
            -- Keep finished objectives too. The same item can still be
            -- needed by a second quest, so a caption alone cannot veto it.
            if key and needed ~= nil then
                local states = pickups[key] or {}
                pickups[key] = states
                states[info.questID] = states[info.questID] or needed
            end
            local slot = slots and slots[index]
            if slot and needed ~= nil and slot[1] == kind then
                local count = obj.numRequired
                if type(count) ~= "number" or count <= 0 then count = need end
                if slot[2] == 0 or not count or slot[2] == count then
                    local record = {quest=info.questID, needed=needed, states=pickups[key]}
                    for j = 3, #slot do
                        local id = slot[j]
                        local records = activeSources[id] or {}
                        records[#records+1] = record
                        activeSources[id] = records
                    end
                end
            end
            if sources and needed ~= nil then
                local source = (info.questID == felixQuest and felixNames[key]) or sources[index]
                if source then
                    sourceState[source] = { needed=needed, states=pickups[key] }
                    if info.questID == felixQuest and key then felixLocalNames[key] = source end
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

local function sourceResult(source, hints)
    local questID = sourceQuest[source]
    -- A separate, explicit quest on this object can still require it.
    if hints.openQuests then
        for other in pairs(hints.openQuests) do
            if other ~= questID then return true, true end
        end
    end
    local state = sourceState[source]
    if state then
        -- A matching tooltip can already show the final pickup while the
        -- journal still has the previous count. Don't change other objects.
        local rows = hints.pickupRows and hints.pickupRows[state.states]
        return state.needed and (not rows or rows[questID] ~= false), true
    end
    local log = C_QuestLog
    if ns.IsHiddenQuest(questID) or (log and (read(log.IsOnQuest, questID) == false
        or read(log.IsComplete, questID) == true or read(log.IsFailed, questID) == true)) then
        return false, true
    end
    return false, false
end

-- The second result only vetoes stale client quest hints for a positively
-- identified pickup whose individual objective or quest has a known state.
function ns.MatchQuestObject(id, hints, ...)
    if restricted(id) then id = nil end
    local knownQuest = sourceQuest[id]
    -- A container may have a different name from the item inside it.
    if hints.pickupRows then
        for _, rows in pairs(hints.pickupRows) do
            for questID, needed in pairs(rows) do
                if needed and questID ~= knownQuest then return true, true end
            end
        end
    end
    if knownQuest then return sourceResult(id, hints) end
    local resolved = false
    local records = activeSources[id]
    if records then
        for _, record in ipairs(records) do
            local rows = hints.pickupRows and hints.pickupRows[record.states]
            if record.needed and (not rows or rows[record.quest] ~= false) then return true, true end
        end
        resolved = true
        for quest in pairs(hints.openQuests or {}) do
            local matched = false
            for _, record in ipairs(records) do
                if record.quest == quest then matched = true break end
            end
            if not matched then return true, true end
        end
    end
    for index = 1, select("#", ...) do
        local key = ns.QuestObjectCaptionKey(select(index, ...))
        if key then
            local source = felixNames[key] or felixLocalNames[key]
            if not id and key == "windstone formation" and sourceState[windstone] then source = windstone end
            if not id and key == "fallen log" and sourceState[fallenLog] then source = fallenLog end
            if not id and key == "shimmerweed basket" and sourceState[shimmerBasket] then source = shimmerBasket end
            if source then return sourceResult(source, hints) end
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
