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
local neededNames, felixState, felixLocalNames = {}, {}, {}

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
    local have, need, name = label:match("^%-?%s*(%d+)%s*/%s*(%d+)%s*[:%-]?%s*(.+)$")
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
    neededNames, felixState, felixLocalNames = {}, {}, {}
end

-- Called during the journal scan shared with the NPC quest markers. Only
-- names of unfinished collection/object objectives can add a world marker.
function ns.CacheQuestObjects(info, objectives)
    for index, obj in ipairs(objectives) do
        if not restricted(obj) and type(obj) == "table" and isPickup(obj) then
            local key, have, need = objectiveLabel(obj.text)
            local needed = remaining(obj, have, need)
            if needed and key then neededNames[key] = true end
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
function ns.MatchQuestObject(id, ...)
    if not restricted(id) and isFelix[id] then return felixResult(id) end
    for index = 1, select("#", ...) do
        local key = ns.QuestObjectCaptionKey(select(index, ...))
        if key then
            local source = felixNames[key] or felixLocalNames[key]
            if source then return felixResult(source) end
            if neededNames[key] then return true, true end
        end
    end
    return false, false
end
