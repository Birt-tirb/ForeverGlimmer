local _, ns = ...
local byID, byTitle, killNames, checked = {}, {}, {}, {}
local incompleteLog = false
local pendingData = {}
local requested = {}

local function restricted(value)
    return (issecretvalue and issecretvalue(value))
        or (type(value) == "table" and issecrettable and issecrettable(value))
end

local function read(fn, ...)
    if not fn then return nil end
    local ok, value = pcall(fn, ...)
    if ok and not restricted(value) then return value end
end

local function plain(text)
    if restricted(text) or type(text) ~= "string" then return end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        :gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("%s+", " ")
        :match("^%s*(.-)%s*$")
    if text ~= "" then return text:lower() end
end

-- The tooltip and journal can put the progress before or after the label.
local function objectiveKey(text)
    local key = plain(text)
    if not key then return end
    key = key:gsub("^%s*[-:]?%s*%d+%s*/%s*%d+%s*[:%-]?%s*", "")
        :gsub("%s*:?%s*%d+%s*/%s*%d+%s*$", "")
        :gsub("^%-%s+", "")
    if key ~= "" then return key end
end

-- Use the client's translated kill wording, including positional format
-- arguments. A count and name alone describe other kinds of credit as well.
local function localizedKillPattern()
    if type(QUEST_MONSTERS_KILLED) ~= "string" then return end
    local sample = QUEST_MONSTERS_KILLED:gsub("%%%d*%$?s", "glimmernpc")
        :gsub("%%%d*%$?d", "17")
    local key = objectiveKey(sample)
    if not key or key == "glimmernpc" or not key:find("glimmernpc", 1, true) then return end
    local pattern = key:gsub("([^%w%s])", "%%%1"):gsub("glimmernpc", "(.+)")
    return "^" .. pattern .. "$"
end
local localizedKill = localizedKillPattern()
local locale = read(GetLocale) or "enUS"
local english = locale == "enUS" or locale == "enGB"
local killWords = { slain=true, killed=true, defeated=true, destroyed=true, eliminated=true }
local killVerbs = { kill=true, slay=true, defeat=true, destroy=true, eliminate=true }
-- Some quests grant monster credit for using an item on a hostile unit.
-- Those rows can occur in the very same tooltip as a real kill objective.
local interactionWords = {}
for word in ("mark marked tag tagged feed fed speak spoken talk talked challenge challenged "
    .."rescue rescued free freed release released save saved heal healed revive revived "
    .."capture captured catch caught tame tamed subdue subdued calm calmed pacify pacified "
    .."soothe soothed mend mended weaken weakened sample sampled collect collected loot looted steal stolen "
    .."use used cast administer administered test tested inoculate inoculated cure cured "
    .."escort escorted interrogate interrogated investigate investigated"):gmatch("%a+") do
    interactionWords[word] = true
end

local function namedKill(key)
    local name = localizedKill and key:match(localizedKill)
    if name or not english then return name end
    local target, word = key:match("^(.+) (%a+)$")
    if killWords[word] then return target end
    local verb, rest = key:match("^(%a+) (.+)$")
    if killVerbs[verb] then return rest end
end

local function scriptedCredit(key)
    if english then
        for word in key:gmatch("%a+") do
            if interactionWords[word] then return true end
        end
    end
    return false
end

local function incomplete(done, have, need)
    if restricted(done) or restricted(have) or restricted(need) or done then return false end
    return not (type(need) == "number" and need > 0 and type(have) == "number" and have >= need)
end

local function cacheQuest(info, fromTooltip)
    local id = info.questID
    if restricted(id) or type(id) ~= "number" or id <= 0 then return end
    local log = C_QuestLog
    if checked[id] then return end
    checked[id] = true
    if read(log.IsComplete, id) or read(log.IsFailed, id) then return end
    local objectives = read(log.GetQuestObjectives, id)
    if type(objectives) ~= "table" then
        -- Wait for quest data to arrive without repeatedly asking per plate.
        incompleteLog = true
        pendingData[id] = true
        checked[id] = fromTooltip == true
        if log.RequestLoadQuestByID and not requested[id] then
            requested[id] = true
            pcall(log.RequestLoadQuestByID, id)
        end
        return
    end
    pendingData[id] = nil
    ns.CacheQuestObjects(info, objectives)
    local monster = Enum and Enum.QuestObjectiveType and Enum.QuestObjectiveType.Monster or 0
    local matches = {}
    for _, obj in ipairs(objectives) do
        if not restricted(obj) and type(obj) == "table" and not restricted(obj.type)
            and not restricted(obj.objectiveType) then
            local kind, exact = obj.type, obj.objectiveType
            if (kind == "monster" or (kind == nil and exact == monster))
                and (exact == nil or exact == monster)
                and incomplete(obj.finished, obj.numFulfilled, obj.numRequired) then
                local key = objectiveKey(obj.text)
                if key then
                    local name = namedKill(key)
                    -- Generic credits such as "Wolf pack thinned" encompass
                    -- different creature names. Require a typed objective on
                    -- this NPC's own tooltip to match them.
                    if name or not scriptedCredit(key) then
                        matches[key] = true
                        if name then killNames[name] = true end
                    end
                end
            end
        end
    end
    if next(matches) then byID[id] = matches end
    local title = plain(info.title)
    if title then
        -- Duplicate localized titles must be resolved by the actual quest ID.
        if byTitle[title] == nil then byTitle[title] = byID[id] or false else byTitle[title] = false end
    end
end

function ns.RefreshQuestKills()
    byID, byTitle, killNames, checked, pendingData = {}, {}, {}, {}, {}
    ns.ResetQuestObjects()
    incompleteLog = false
    local log = C_QuestLog
    if not log or not log.GetNumQuestLogEntries then return end
    for id in pairs(requested) do
        if read(log.IsOnQuest, id) == false then requested[id] = nil end
    end
    local ok, count, total = pcall(log.GetNumQuestLogEntries)
    if not ok or restricted(count) or type(count) ~= "number" then return end
    local seen = 0
    for i = 1, count do
        local info = read(log.GetInfo, i)
        if type(info) == "table" and not restricted(info.isHeader) and not info.isHeader then
            seen = seen + 1
            if not restricted(info.isHidden) and not info.isHidden then cacheQuest(info) end
        end
    end
    if not restricted(total) and type(total) == "number" and seen < total then
        incompleteLog = true
        -- A collapsed journal can omit Felix's three ground pickups from the
        -- indexed list. Its known quest ID still supports a membership check.
        if not checked[3361] and read(log.IsOnQuest, 3361) == true then cacheQuest({questID=3361}, true) end
    end
end

function ns.HasQuestKills()
    return incompleteLog or next(byID) ~= nil
end

function ns.QuestKillDataPending(id)
    if not incompleteLog or restricted(id) or type(id) ~= "number" then return false end
    return pendingData[id] == true or (not checked[id] and read(C_QuestLog.IsOnQuest, id) == true)
end

function ns.IsOwnQuestTooltipPlayer(line)
    local label = plain(line.leftText)
    local name = plain(read(UnitName, "player"))
    if not name or not label then return false end
    label = label:gsub(":$", "")
    if label == name or label:sub(1, #name + 1) == name .. " " then return true end
    -- Other realms can have a character with the same first name.
    local full = read(GetUnitName, "player", true)
    return label == plain(full)
end

local function titleObjectives(line)
    if restricted(line.id) or restricted(line.questID) then return nil end
    local id = line.id or line.questID
    if type(id) == "number" then
        if incompleteLog and not checked[id] and id > 0 then
            -- Collapsing a journal heading can omit some indexed entries.
            -- Check membership before reading a tooltip-supplied quest ID.
            if read(C_QuestLog.IsOnQuest, id) == true then
                cacheQuest({questID=id, title=line.leftText}, true)
            else
                checked[id] = true
            end
        end
        return byID[id]
    end
    return byTitle[plain(line.leftText)]
end

local function questTooltip(lines)
    local types = Enum and Enum.TooltipDataLineType
    if not types then return false, false end
    local matches, own, hadQuest = nil, true, false
    for _, line in ipairs(lines) do
        if restricted(line) or type(line) ~= "table" or restricted(line.type) then return false, true end
        if line.type == types.QuestTitle then
            matches, own, hadQuest = titleObjectives(line), true, true
        elseif line.type == types.QuestPlayer then
            own, hadQuest = ns.IsOwnQuestTooltipPlayer(line), true
        elseif line.type == types.QuestObjective then
            hadQuest = true
            if matches and own and incomplete(line.completed, line.numFulfilled, line.numRequired) then
                local key = objectiveKey(line.leftText)
                if matches[key] then return true, true end
            end
        end
    end
    return false, hadQuest
end

function ns.IsQuestKillUnit(unit)
    if not ns.HasQuestKills() or restricted(unit) or type(unit) ~= "string" then return false end
    if read(UnitExists, unit) ~= true or read(UnitIsPlayer, unit) ~= false
        or read(UnitIsDeadOrGhost or UnitIsDead, unit) ~= false
        or read(UnitCanAttack, "player", unit) ~= true then return false end
    if read(UnitPlayerControlled, unit) == true or read(UnitIsGameObject, unit) == true then return false end

    local name = plain(read(UnitName, unit))
    local info = read(C_TooltipInfo and C_TooltipInfo.GetUnit, unit)
    if type(info) == "table" then
        if restricted(info.lines) then return false end
        if type(info.lines) == "table" then
            local matches, found = questTooltip(info.lines)
            if found then return matches end
        end
    end
    -- An outdoor nameplate can arrive before its quest lines. Only use a
    -- complete, explicit kill name together with the client's own quest flag.
    if name and killNames[name] and read(IsInInstance) == false then
        return read(C_QuestLog.UnitIsRelatedToActiveQuest, unit) == true
    end
    return false
end
